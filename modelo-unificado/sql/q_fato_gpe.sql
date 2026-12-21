-- ============================================================
-- GPE | MODELO UNIFICADO | fato_rede_metrica (bloco GPE)  v1.5 (21/12/2026: acessos_secretaria passa a somar os perfis 6 a 13; + acessos_coord_administrativo_assist)
-- Grão: co_rede × cd_metrica. Formato longo.
-- Cada métrica é UM CTE que calcula acumulado E semana juntos
--   → total e semanal não podem divergir na definição.
-- Para adicionar métrica: novo CTE com as mesmas 6 colunas + 1 linha no UNION ALL
--   + 1 linha na dim_metrica.
-- Datas da extração (semana, momento) ficam em q_param_extracao.sql, não aqui.
-- Convenções:
--   • Comparações de data em UTC (banco); saída de datas em horário de Brasília.
--   • “Semana” (vl_semana, fl_nova_na_semana) = ÚLTIMOS 7 DIAS, incluindo hoje (v1.4, 27/10/2026):
--     de hoje − 6 dias 00:00 até amanhã 00:00, Brasília. Ex.: terça 27/10 → 21/10 a 27/10.
--     Manter igual em q_fato_login, q_fato_integracao e q_param_extracao.
--   • Rede/escola excluída NÃO é filtrada aqui → usar dim_rede[fl_rede_excluida].
--   • Só métricas ADITIVAS entre redes. Razões = numerador e denominador como métricas.
-- ============================================================
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))))                   AS dt_ini_utc,
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_fim_utc,
        '2025-12-22 03:00'::timestamp                                                                                                                AS dt_corte_log_utc   -- 22/12/2025 00:00 BRT; 1º login no log: 22/12/2025 09:19 BRT
    -- Semana fixa (UTC), p/ validar: substituir as duas primeiras por '2026-10-13 03:00'::timestamp AS dt_ini_utc, '2026-10-20 03:00'::timestamp AS dt_fim_utc
),
-- ------------------------------------------------------------
-- VÍNCULO VERSIONADO (SCD2 a partir de tb_profissional_vinculo_historico)
--   • 1 linha por estado do vínculo, válida em [dt_de, dt_ate).
--   • O histórico começa em 22/12/2025 sem foto inicial: a 1ª versão vale para trás até a criação do vínculo
--     (tb_profissional_vinculo.dt_criacao; sem a linha, INSERT → history_date, senão 1900).
--     v1.1 (26/10/2026): antes valia desde 1900, e logins anteriores à criação do vínculo eram atribuídos a ele.
--   • Linha DELETE encerra a versão anterior e não vira versão.
--   • Vínculos sem nenhum histórico (≈300) entram com o estado atual e validade infinita.
--   • Vínculo nunca muda de rede (validado 22/10/2026); muda função/perfil/escola.
-- ------------------------------------------------------------
vinculo_hist AS (
    SELECT
        h.co_profissional_vinculo, h.co_profissional, h.co_instituicao, h.co_funcao_id, h.co_perfil, h.tipo_operacao, h.history_date,
        ROW_NUMBER() OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id)  AS nu_versao,
        LEAD(h.history_date) OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id) AS dt_proxima
    FROM public.tb_profissional_vinculo_historico h
),
vinculo_versoes AS (
    SELECT
        vh.co_profissional, vh.co_instituicao, vh.co_funcao_id, vh.co_perfil,
        CASE WHEN vh.nu_versao = 1
             THEN LEAST(COALESCE(pv.dt_criacao, CASE WHEN vh.tipo_operacao = 'INSERT' THEN vh.history_date ELSE '1900-01-01'::timestamp END), vh.history_date)
             ELSE vh.history_date END                                                       AS dt_de,
        COALESCE(vh.dt_proxima, '9999-12-31'::timestamp)                                   AS dt_ate
    FROM vinculo_hist vh
    LEFT JOIN public.tb_profissional_vinculo pv ON pv.co_profissional_vinculo = vh.co_profissional_vinculo
    WHERE vh.tipo_operacao <> 'DELETE'
    UNION ALL
    SELECT v.co_profissional, v.co_instituicao, v.co_funcao_id, v.co_perfil, COALESCE(v.dt_criacao, '1900-01-01'::timestamp), '9999-12-31'::timestamp
    FROM public.tb_profissional_vinculo v
    LEFT JOIN (SELECT DISTINCT co_profissional_vinculo FROM public.tb_profissional_vinculo_historico) x ON x.co_profissional_vinculo = v.co_profissional_vinculo
    WHERE x.co_profissional_vinculo IS NULL
),
-- login × versão de vínculo vigente no momento do login (1 login pode casar com N vínculos simultâneos)
login_versoes AS (
    SELECT hl.id, hl.last_login, vv.co_instituicao AS co_rede, vv.co_funcao_id, vv.co_perfil
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional pr ON pr.co_usuario      = hl.co_usuario
    INNER JOIN vinculo_versoes vv        ON vv.co_profissional = pr.co_profissional
                                        AND hl.last_login >= vv.dt_de
                                        AND hl.last_login <  vv.dt_ate
),
-- ------------------------------------------------------------
-- ACESSOS (decisão 22/10/2026: componentes separados; a soma fica no Power BI)
--   • acessos: só logins de tb_historico_login_usuario. Conta 1 vez por rede em que o usuário tinha
--     vínculo vigente no momento do login (vínculo excluído depois não importa: vale o histórico).
--   • acessos_antigos_total: 1 por rede por dia (Brasília) com QUALQUER registro antes do início do log,
--     inclusive dados vindos do SGP (migração/integração).
--   • acessos_antigos_gpe: idem, só com eventos de uso do GPE (exclui escolas e profissionais migrados
--     do SGP, identificados por co_escola_sgp / co_profissional_sgp preenchidos).
--   Cada evento é datado pelo dia da própria ação. Registros excluídos depois também contam.
--   Logins e dias antigos não se sobrepõem (corte = 1º dia do log) → somar no PBI é seguro.
-- ------------------------------------------------------------
acessos_antigos_dias AS (
    SELECT u.co_rede, u.dia, MAX(u.fl_gpe) AS fl_gpe
    FROM (
        -- calendário criado (só existe no GPE)
        SELECT tc.co_instituicao AS co_rede, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', tc.dt_criacao)::date AS dia, 1 AS fl_gpe
        FROM public.tb_calendario tc CROSS JOIN params p
        WHERE tc.dt_criacao < p.dt_corte_log_utc
        UNION ALL
        -- matriz curricular criada (só existe no GPE)
        SELECT tmc.co_instituicao, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', tmc.dt_criacao)::date, 1
        FROM public.tb_matriz_curricular tmc CROSS JOIN params p
        WHERE tmc.dt_criacao < p.dt_corte_log_utc
        UNION ALL
        -- evento de calendário criado
        SELECT cal.co_instituicao, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', evt.dt_criacao)::date, 1
        FROM public.tb_calendario_evento evt
        INNER JOIN public.tb_calendario cal ON cal.co_calendario = evt.co_calendario
        CROSS JOIN params p
        WHERE evt.dt_criacao < p.dt_corte_log_utc
        UNION ALL
        -- evento de calendário atualizado
        SELECT cal.co_instituicao, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', evt.dt_atualizacao)::date, 1
        FROM public.tb_calendario_evento evt
        INNER JOIN public.tb_calendario cal ON cal.co_calendario = evt.co_calendario
        CROSS JOIN params p
        WHERE evt.dt_atualizacao < p.dt_corte_log_utc
        UNION ALL
        -- escola criada: GPE só se nativa (lote migrado do SGP em 29/02/2024 entra só no total)
        SELECT te.co_instituicao, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', te.dt_criacao)::date,
            CASE WHEN te.co_escola_sgp IS NULL AND te.co_escola <> 0 THEN 1 ELSE 0 END
        FROM public.tb_escola te CROSS JOIN params p
        WHERE te.dt_criacao < p.dt_corte_log_utc
        UNION ALL
        -- escola editada (datada pela edição; só a última edição fica registrada; edições pré-corte são de ago/2025 em diante)
        SELECT te.co_instituicao, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', te.dt_atualizacao)::date, 1
        FROM public.tb_escola te CROSS JOIN params p
        WHERE te.dt_atualizacao < p.dt_corte_log_utc
          AND DATEDIFF('second', te.dt_criacao, te.dt_atualizacao) > 1
        UNION ALL
        -- profissional criado, na(s) rede(s) de qualquer vínculo que já teve: GPE só se nativo
        SELECT pv.co_instituicao, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', tp.dt_criacao)::date,
            CASE WHEN tp.co_profissional_sgp IS NULL THEN 1 ELSE 0 END
        FROM public.tb_profissional tp
        INNER JOIN (SELECT DISTINCT co_profissional, co_instituicao FROM vinculo_versoes) pv ON pv.co_profissional = tp.co_profissional
        CROSS JOIN params p
        WHERE tp.dt_criacao < p.dt_corte_log_utc
    ) u
    WHERE u.co_rede IS NOT NULL
    GROUP BY 1, 2
),
-- ------------------------------------------------------------
-- GRUPOS DE ACESSO POR FUNÇÃO (F = co_funcao_id) E PERFIL DE SECRETARIA (P = co_perfil)
-- Mesmos códigos das consultas atuais do Boletim e do Grid. Só logins (sem acessos antigos).
-- ------------------------------------------------------------
grupos_acesso AS (
    SELECT 'acessos_escola' AS cd_metrica, 'F' AS tp_codigo, 1 AS cd_codigo
    UNION ALL SELECT 'acessos_escola', 'F', 5
    UNION ALL SELECT 'acessos_escola', 'F', 7
    UNION ALL SELECT 'acessos_escola', 'F', 8
    UNION ALL SELECT 'acessos_escola', 'F', 10
    UNION ALL SELECT 'acessos_escola', 'F', 11
    UNION ALL SELECT 'acessos_escola', 'F', 12
    UNION ALL SELECT 'acessos_escola', 'F', 16
    UNION ALL SELECT 'acessos_diretor_vice', 'F', 10
    UNION ALL SELECT 'acessos_diretor_vice', 'F', 16
    UNION ALL SELECT 'acessos_coord_pedagogico', 'F', 11
    UNION ALL SELECT 'acessos_docente', 'F', 1
    UNION ALL SELECT 'acessos_docente', 'F', 5
    UNION ALL SELECT 'acessos_docente', 'F', 8
    UNION ALL SELECT 'acessos_sec_escolar', 'F', 12
    UNION ALL SELECT 'acessos_monitor', 'F', 7
    UNION ALL SELECT 'acessos_secretaria', 'P', 6
    UNION ALL SELECT 'acessos_secretaria', 'P', 7
    UNION ALL SELECT 'acessos_secretaria', 'P', 8
    UNION ALL SELECT 'acessos_secretaria', 'P', 9
    UNION ALL SELECT 'acessos_secretaria', 'P', 10
    UNION ALL SELECT 'acessos_secretaria', 'P', 11
    UNION ALL SELECT 'acessos_secretaria', 'P', 12
    UNION ALL SELECT 'acessos_secretaria', 'P', 13
    UNION ALL SELECT 'acessos_sec_adjunto_assistente', 'P', 6
    UNION ALL SELECT 'acessos_sec_adjunto_assistente', 'P', 7
    UNION ALL SELECT 'acessos_coord_geral_assist_coord', 'P', 8
    UNION ALL SELECT 'acessos_coord_geral_assist_coord', 'P', 9
    UNION ALL SELECT 'acessos_coord_gestao_pessoas_assist', 'P', 10
    UNION ALL SELECT 'acessos_coord_gestao_pessoas_assist', 'P', 11
    UNION ALL SELECT 'acessos_coord_administrativo_assist', 'P', 12
    UNION ALL SELECT 'acessos_coord_administrativo_assist', 'P', 13
),
login_grupos AS (
    SELECT lv.co_rede, g.cd_metrica, lv.id, lv.last_login
    FROM login_versoes lv
    INNER JOIN grupos_acesso g ON g.tp_codigo = 'F' AND g.cd_codigo = lv.co_funcao_id
    UNION ALL
    SELECT lv.co_rede, g.cd_metrica, lv.id, lv.last_login
    FROM login_versoes lv
    INNER JOIN grupos_acesso g ON g.tp_codigo = 'P' AND g.cd_codigo = lv.co_perfil
),
m_acessos AS (
    -- logins (sem acessos antigos)
    SELECT
        lv.co_rede,
        'acessos'                                                                                                              AS cd_metrica,
        COUNT(DISTINCT lv.id)                                                                                                  AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN lv.last_login >= p.dt_ini_utc AND lv.last_login < p.dt_fim_utc THEN lv.id END)               AS vl_semana,
        MIN(lv.last_login)                                                                                                     AS dt_primeira_utc,
        MAX(lv.last_login)                                                                                                     AS dt_ultima_utc
    FROM login_versoes lv
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- acessos antigos: só existem antes do log → semana sempre 0; datas = dia (00:00 Brasília)
    SELECT ad.co_rede, 'acessos_antigos_total',
        COUNT(DISTINCT ad.dia),
        0,
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', MIN(ad.dia)::timestamp),
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', MAX(ad.dia)::timestamp)
    FROM acessos_antigos_dias ad
    GROUP BY 1
    UNION ALL
    SELECT ad.co_rede, 'acessos_antigos_gpe',
        COUNT(DISTINCT ad.dia),
        0,
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', MIN(ad.dia)::timestamp),
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', MAX(ad.dia)::timestamp)
    FROM acessos_antigos_dias ad
    WHERE ad.fl_gpe = 1
    GROUP BY 1
    UNION ALL
    -- por função/perfil vigente no login; dt_primeira = 1º login do grupo na rede (“+N redes”)
    SELECT
        lg.co_rede,
        lg.cd_metrica,
        COUNT(DISTINCT lg.id),
        COUNT(DISTINCT CASE WHEN lg.last_login >= p.dt_ini_utc AND lg.last_login < p.dt_fim_utc THEN lg.id END),
        MIN(lg.last_login),
        MAX(lg.last_login)
    FROM login_grupos lg
    CROSS JOIN params p
    GROUP BY 1, 2
),
-- ------------------------------------------------------------
-- CALENDÁRIOS PUBLICADOS: semana por dt_publicacao (Base §4.2)
-- ------------------------------------------------------------
m_calendarios AS (
    SELECT
        tc.co_instituicao                                                                                                         AS co_rede,
        'calendarios_publicados'                                                                                                  AS cd_metrica,
        COUNT(DISTINCT tc.co_calendario)                                                                                          AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN tc.dt_publicacao >= p.dt_ini_utc AND tc.dt_publicacao < p.dt_fim_utc THEN tc.co_calendario END)  AS vl_semana,
        MIN(tc.dt_publicacao)                                                                                                     AS dt_primeira_utc,
        MAX(tc.dt_publicacao)                                                                                                     AS dt_ultima_utc
    FROM public.tb_calendario tc
    CROSS JOIN params p
    WHERE tc.st_calendario = 'publicado'
      AND tc.fl_excluido   = 'false'
    GROUP BY 1
),
-- ------------------------------------------------------------
-- ESTUDANTES ENTURMADOS: join direto turma_matricula → matrícula (corrige bug do co_escola)
-- ------------------------------------------------------------
m_enturmados AS (
    SELECT
        te.co_instituicao                                                                                                         AS co_rede,
        'estudantes_enturmados'                                                                                                   AS cd_metrica,
        COUNT(DISTINCT mat.co_estudante)                                                                                          AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN ttm.dt_criacao >= p.dt_ini_utc AND ttm.dt_criacao < p.dt_fim_utc THEN mat.co_estudante END)     AS vl_semana,
        MIN(ttm.dt_criacao)                                                                                                       AS dt_primeira_utc,
        MAX(ttm.dt_criacao)                                                                                                       AS dt_ultima_utc
    FROM public.tb_turma_matricula ttm
    INNER JOIN public.tb_matricula mat ON mat.co_matricula = ttm.co_matricula_id AND mat.fl_excluido = 'false'
    INNER JOIN public.tb_turma     tt  ON tt.co_turma      = ttm.co_turma_id     AND tt.fl_excluido  = 'false'
    INNER JOIN public.tb_escola    te  ON te.co_escola     = mat.co_escola
    CROSS JOIN params p
    WHERE ttm.fl_excluido = 'false'
    GROUP BY 1
),
-- ------------------------------------------------------------
-- CONFIGURAÇÃO DA REDE (semana por dt_criacao; eventos por dt_atualizacao, a única data da edição)
-- ------------------------------------------------------------
m_configuracao AS (
    -- eventos editados em calendários publicados (só a última edição fica registrada)
    SELECT
        cal.co_instituicao                                                                                                                         AS co_rede,
        'eventos_editados'                                                                                                                         AS cd_metrica,
        COUNT(DISTINCT evt.co_calendario_evento)                                                                                                   AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN evt.dt_atualizacao >= p.dt_ini_utc AND evt.dt_atualizacao < p.dt_fim_utc THEN evt.co_calendario_evento END)       AS vl_semana,
        MIN(evt.dt_atualizacao)                                                                                                                    AS dt_primeira_utc,
        MAX(evt.dt_atualizacao)                                                                                                                    AS dt_ultima_utc
    FROM public.tb_calendario_evento evt
    INNER JOIN public.tb_calendario cal ON cal.co_calendario = evt.co_calendario AND cal.st_calendario = 'publicado' AND cal.fl_excluido = 'false'
    CROSS JOIN params p
    WHERE evt.fl_excluido = 'false'
      AND DATEDIFF('second', evt.dt_criacao, evt.dt_atualizacao) > 1
    GROUP BY 1
    UNION ALL
    SELECT tac.co_instituicao, 'areas_conhecimento',
        COUNT(DISTINCT tac.co_area_conhecimento),
        COUNT(DISTINCT CASE WHEN tac.dt_criacao >= p.dt_ini_utc AND tac.dt_criacao < p.dt_fim_utc THEN tac.co_area_conhecimento END),
        MIN(tac.dt_criacao), MAX(tac.dt_criacao)
    FROM public.tb_area_conhecimento tac CROSS JOIN params p
    WHERE tac.fl_excluido = 'false' AND tac.co_instituicao IS NOT NULL
    GROUP BY 1
    UNION ALL
    SELECT tcc.co_instituicao, 'componentes_curriculares',
        COUNT(DISTINCT tcc.co_componente_curricular),
        COUNT(DISTINCT CASE WHEN tcc.dt_criacao >= p.dt_ini_utc AND tcc.dt_criacao < p.dt_fim_utc THEN tcc.co_componente_curricular END),
        MIN(tcc.dt_criacao), MAX(tcc.dt_criacao)
    FROM public.tb_componente_curricular tcc CROSS JOIN params p
    WHERE tcc.fl_excluido = 'false' AND tcc.co_instituicao IS NOT NULL
    GROUP BY 1
    UNION ALL
    SELECT tatc.co_instituicao, 'atividades_complementares',
        COUNT(DISTINCT tatc.co_atividade_complementar),
        COUNT(DISTINCT CASE WHEN tatc.dt_criacao >= p.dt_ini_utc AND tatc.dt_criacao < p.dt_fim_utc THEN tatc.co_atividade_complementar END),
        MIN(tatc.dt_criacao), MAX(tatc.dt_criacao)
    FROM public.tb_atividade_complementar tatc CROSS JOIN params p
    WHERE tatc.fl_excluido = 'false' AND tatc.co_instituicao IS NOT NULL
    GROUP BY 1
    UNION ALL
    -- matrizes separadas por situação: publicadas (Boletim, Grid-Geral) + não publicadas = todas (Grid-Secretaria)
    SELECT tmc.co_instituicao,
        CASE WHEN tmc.st_situacao_matriz = 'publicada' THEN 'matrizes_publicadas' ELSE 'matrizes_nao_publicadas' END,
        COUNT(DISTINCT tmc.co_matriz_curricular),
        COUNT(DISTINCT CASE WHEN tmc.dt_criacao >= p.dt_ini_utc AND tmc.dt_criacao < p.dt_fim_utc THEN tmc.co_matriz_curricular END),
        MIN(tmc.dt_criacao), MAX(tmc.dt_criacao)
    FROM public.tb_matriz_curricular tmc CROSS JOIN params p
    WHERE tmc.fl_excluido = 'false'
    GROUP BY 1, 2
),
-- ------------------------------------------------------------
-- NÍVEL ESCOLA (turma, docentes, quadro de horário, configuração do diário de classe; desempenho → bloco DIÁRIO)
-- Razões (estudantes/turma, quadros/turma) = numerador e denominador aqui, divisão no DAX.
-- ------------------------------------------------------------
m_nivel_escola AS (
    SELECT
        te.co_instituicao                                                                                                         AS co_rede,
        'turmas_cadastradas'                                                                                                      AS cd_metrica,
        COUNT(DISTINCT tt.co_turma)                                                                                               AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN tt.dt_criacao >= p.dt_ini_utc AND tt.dt_criacao < p.dt_fim_utc THEN tt.co_turma END)             AS vl_semana,
        MIN(tt.dt_criacao)                                                                                                        AS dt_primeira_utc,
        MAX(tt.dt_criacao)                                                                                                        AS dt_ultima_utc
    FROM public.tb_turma tt
    INNER JOIN public.tb_escola te ON te.co_escola = tt.co_escola
    CROSS JOIN params p
    WHERE tt.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    -- denominador de “estudantes por turma”
    SELECT te.co_instituicao, 'turmas_com_enturmados',
        COUNT(DISTINCT ttm.co_turma_id),
        COUNT(DISTINCT CASE WHEN ttm.dt_criacao >= p.dt_ini_utc AND ttm.dt_criacao < p.dt_fim_utc THEN ttm.co_turma_id END),
        MIN(ttm.dt_criacao), MAX(ttm.dt_criacao)
    FROM public.tb_turma_matricula ttm
    INNER JOIN public.tb_matricula mat ON mat.co_matricula = ttm.co_matricula_id AND mat.fl_excluido = 'false'
    INNER JOIN public.tb_turma     tt  ON tt.co_turma      = ttm.co_turma_id     AND tt.fl_excluido  = 'false'
    INNER JOIN public.tb_escola    te  ON te.co_escola     = mat.co_escola
    CROSS JOIN params p
    WHERE ttm.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    -- docentes alocados = PESSOAS (co_professor é vínculo, Base §6.2); vínculos na métrica seguinte (decisão 22/10/2026: as duas)
    SELECT te.co_instituicao, 'docentes_alocados',
        COUNT(DISTINCT v.co_profissional),
        COUNT(DISTINCT CASE WHEN ttcp.dt_criacao >= p.dt_ini_utc AND ttcp.dt_criacao < p.dt_fim_utc THEN v.co_profissional END),
        MIN(ttcp.dt_criacao), MAX(ttcp.dt_criacao)
    FROM public.tb_turma_componente_professor ttcp
    INNER JOIN public.tb_profissional_vinculo v ON v.co_profissional_vinculo = ttcp.co_professor
    INNER JOIN public.tb_turma  tt ON tt.co_turma  = ttcp.co_turma_id AND tt.fl_excluido = 'false'
    INNER JOIN public.tb_escola te ON te.co_escola = tt.co_escola
    CROSS JOIN params p
    WHERE ttcp.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    -- mesma alocação contada por VÍNCULO (definição dos painéis atuais)
    SELECT te.co_instituicao, 'vinculos_docentes_alocados',
        COUNT(DISTINCT ttcp.co_professor),
        COUNT(DISTINCT CASE WHEN ttcp.dt_criacao >= p.dt_ini_utc AND ttcp.dt_criacao < p.dt_fim_utc THEN ttcp.co_professor END),
        MIN(ttcp.dt_criacao), MAX(ttcp.dt_criacao)
    FROM public.tb_turma_componente_professor ttcp
    INNER JOIN public.tb_turma  tt ON tt.co_turma  = ttcp.co_turma_id AND tt.fl_excluido = 'false'
    INNER JOIN public.tb_escola te ON te.co_escola = tt.co_escola
    CROSS JOIN params p
    WHERE ttcp.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    SELECT te.co_instituicao, 'quadros_horarios_criados',
        COUNT(DISTINCT tqh.co_quadro_horario),
        COUNT(DISTINCT CASE WHEN tqh.dt_criacao >= p.dt_ini_utc AND tqh.dt_criacao < p.dt_fim_utc THEN tqh.co_quadro_horario END),
        MIN(tqh.dt_criacao), MAX(tqh.dt_criacao)
    FROM public.tb_quadro_horario tqh
    INNER JOIN public.tb_escola te ON te.co_escola = tqh.co_escola
    CROSS JOIN params p
    WHERE tqh.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    -- definido = st_quadro_horario 2; semana pela última atualização (não há data da mudança de status)
    SELECT te.co_instituicao, 'quadros_horarios_definidos',
        COUNT(DISTINCT tqh.co_quadro_horario),
        COUNT(DISTINCT CASE WHEN tqh.dt_atualizacao >= p.dt_ini_utc AND tqh.dt_atualizacao < p.dt_fim_utc THEN tqh.co_quadro_horario END),
        MIN(tqh.dt_atualizacao), MAX(tqh.dt_atualizacao)
    FROM public.tb_quadro_horario tqh
    INNER JOIN public.tb_escola te ON te.co_escola = tqh.co_escola
    CROSS JOIN params p
    WHERE tqh.fl_excluido = 'false'
      AND tqh.st_quadro_horario = 2
    GROUP BY 1
    UNION ALL
    -- denominador de “quadros por turma”
    SELECT te.co_instituicao, 'turmas_com_quadro_horario',
        COUNT(DISTINCT tqh.co_turma),
        COUNT(DISTINCT CASE WHEN tqh.dt_criacao >= p.dt_ini_utc AND tqh.dt_criacao < p.dt_fim_utc THEN tqh.co_turma END),
        MIN(tqh.dt_criacao), MAX(tqh.dt_criacao)
    FROM public.tb_quadro_horario tqh
    INNER JOIN public.tb_escola te ON te.co_escola = tqh.co_escola
    CROSS JOIN params p
    WHERE tqh.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    SELECT te.co_instituicao, 'diarios_classe_configurados',
        COUNT(DISTINCT tdcc.co_diario_classe_configuracao),
        COUNT(DISTINCT CASE WHEN tdcc.dt_criacao >= p.dt_ini_utc AND tdcc.dt_criacao < p.dt_fim_utc THEN tdcc.co_diario_classe_configuracao END),
        MIN(tdcc.dt_criacao), MAX(tdcc.dt_criacao)
    FROM public.tb_diario_classe_configuracao tdcc
    INNER JOIN public.tb_escola te ON te.co_escola = tdcc.co_escola_id
    CROSS JOIN params p
    WHERE tdcc.fl_excluido = 'false'
    GROUP BY 1
),
-- ------------------------------------------------------------
-- FREQUÊNCIA (6,8M linhas). “Editadas” ficou de fora: dt_atualizacao − dt_criacao ≤ 1s em 100% das linhas (22/10/2026).
-- Decisão 22/10/2026: as duas contagens — estudantes (co_estudante) e matrículas (co_matricula).
-- ------------------------------------------------------------
frequencia_base AS (
    SELECT te.co_instituicao AS co_rede, tfea.co_frequencia_estudante_aula, tfea.co_matricula, mat.co_estudante, tfea.dt_criacao
    FROM public.tb_frequencia_estudante_aula tfea
    INNER JOIN public.tb_matricula mat ON mat.co_matricula = tfea.co_matricula AND mat.fl_excluido = 'false'
    INNER JOIN public.tb_escola    te  ON te.co_escola     = mat.co_escola
    WHERE tfea.fl_excluido = 'false'
),
m_frequencia AS (
    SELECT
        fb.co_rede,
        'frequencias_enviadas'                                                                                                                        AS cd_metrica,
        COUNT(DISTINCT fb.co_frequencia_estudante_aula)                                                                                               AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN fb.dt_criacao >= p.dt_ini_utc AND fb.dt_criacao < p.dt_fim_utc THEN fb.co_frequencia_estudante_aula END)             AS vl_semana,
        MIN(fb.dt_criacao)                                                                                                                            AS dt_primeira_utc,
        MAX(fb.dt_criacao)                                                                                                                            AS dt_ultima_utc
    FROM frequencia_base fb
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT fb.co_rede, 'estudantes_com_frequencia_enviada',
        COUNT(DISTINCT fb.co_estudante),
        COUNT(DISTINCT CASE WHEN fb.dt_criacao >= p.dt_ini_utc AND fb.dt_criacao < p.dt_fim_utc THEN fb.co_estudante END),
        MIN(fb.dt_criacao), MAX(fb.dt_criacao)
    FROM frequencia_base fb
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT fb.co_rede, 'matriculas_com_frequencia_enviada',
        COUNT(DISTINCT fb.co_matricula),
        COUNT(DISTINCT CASE WHEN fb.dt_criacao >= p.dt_ini_utc AND fb.dt_criacao < p.dt_fim_utc THEN fb.co_matricula END),
        MIN(fb.dt_criacao), MAX(fb.dt_criacao)
    FROM frequencia_base fb
    CROSS JOIN params p
    GROUP BY 1
),
-- ------------------------------------------------------------
-- PESSOAS — profissionais, estudantes, matrículas, escolas
-- Origem pelo histórico: GPE = source_app 'GPE'; SGP = COALESCE(source_app, 'SGP') <> 'GPE'
--   (inclui a carga inicial NULL e a origem 'SIM'). Data de entrada no GPE = history_date (Base §4.2).
-- Grão: 1 linha por profissional / matrícula antes de agregar por rede (Base §0.8).
-- Sem filtro de ano letivo (decisão 22/10/2026). Matrículas: só fl_excluido = 'false'.
-- ------------------------------------------------------------
profissional_hist AS (
    SELECT
        h.co_profissional,
        MIN(CASE WHEN h.tipo_operacao = 'INSERT' AND h.source_app = 'GPE' THEN h.history_date END)                     AS dt_insert_gpe,
        MIN(CASE WHEN h.tipo_operacao = 'INSERT' AND COALESCE(h.source_app, 'SGP') <> 'GPE' THEN h.history_date END)   AS dt_insert_sgp,
        MIN(CASE WHEN h.tipo_operacao = 'INSERT' THEN h.history_date END)                                              AS dt_insert,
        MIN(CASE WHEN h.tipo_operacao = 'UPDATE' THEN h.history_date END)                                              AS dt_update_min,
        MAX(CASE WHEN h.tipo_operacao = 'UPDATE' THEN h.history_date END)                                              AS dt_update_max,
        MAX(CASE WHEN h.tipo_operacao = 'UPDATE' AND h.history_date >= p.dt_ini_utc AND h.history_date < p.dt_fim_utc THEN 1 ELSE 0 END) AS fl_update_semana
    FROM public.tb_profissional_historico h
    CROSS JOIN params p
    GROUP BY 1
),
-- profissional conta em toda rede em que tem ou teve vínculo (mesma regra dos acessos)
profissional_rede AS (
    SELECT DISTINCT co_profissional, co_instituicao AS co_rede
    FROM vinculo_versoes
),
-- etapa pela tb_etapa_ensino_item (códigos INEP; mesma consolidação de sgp2.academico.tb_etapa_ensino.co_etapa_ensino_consolidado):
--   multi, correção de fluxo e multietapa EI+EF (12, 13, 22, 23, 24, 56) = Ensino Fundamental, subnível “EF outros”.
--   Anos iniciais + anos finais + EF outros = ensino fundamental.
matricula_base AS (
    SELECT
        m.co_matricula,
        m.co_estudante,
        te.co_instituicao AS co_rede,
        CASE
            WHEN m.co_etapa_ensino_item IN (1, 2, 3)                                                                         THEN 'matriculas_educacao_infantil'
            WHEN m.co_etapa_ensino_item BETWEEN 4 AND 24 OR m.co_etapa_ensino_item IN (41, 56)                               THEN 'matriculas_ensino_fundamental'
            WHEN m.co_etapa_ensino_item BETWEEN 25 AND 38                                                                    THEN 'matriculas_ensino_medio'          -- regular, técnico integrado, normal
            WHEN m.co_etapa_ensino_item IN (43, 44, 45, 46, 47, 48, 51, 58, 60, 61, 62, 63, 65, 67, 69, 70, 71, 72, 73, 74)  THEN 'matriculas_eja'
            WHEN m.co_etapa_ensino_item IN (39, 40, 64, 68)                                                                  THEN 'matriculas_educacao_profissional' -- técnico concomitante/subsequente, FIC
            WHEN m.co_etapa_ensino_item = 0                                                                                  THEN 'matriculas_aee_atividade_complementar'
            ELSE 'matriculas_etapa_nao_mapeada'                                                                                                                       -- deve ser 0; se aparecer, item novo no catálogo
        END AS cd_nivel,
        CASE
            WHEN m.co_etapa_ensino_item IN (4, 5, 6, 7, 14, 15, 16, 17, 18)  THEN 'matriculas_ef_anos_iniciais'    -- EF8 1ª-4ª | EF9 1º-5º
            WHEN m.co_etapa_ensino_item IN (8, 9, 10, 11, 19, 20, 21, 41)    THEN 'matriculas_ef_anos_finais'      -- EF8 5ª-8ª | EF9 6º-9º
            WHEN m.co_etapa_ensino_item IN (12, 13, 22, 23, 24, 56)          THEN 'matriculas_ef_outros'           -- multi, correção de fluxo, multietapa EI+EF (decisão 22/10/2026)
        END AS cd_subnivel
    FROM public.tb_matricula m
    INNER JOIN public.tb_escola te ON te.co_escola = m.co_escola
    WHERE m.fl_excluido = 'false'
),
matricula_hist AS (
    SELECT
        h.co_matricula,
        MIN(CASE WHEN h.tipo_operacao = 'INSERT' AND h.source_app = 'GPE' THEN h.history_date END)                     AS dt_insert_gpe,
        MIN(CASE WHEN h.tipo_operacao = 'INSERT' AND COALESCE(h.source_app, 'SGP') <> 'GPE' THEN h.history_date END)   AS dt_insert_sgp,
        MIN(CASE WHEN h.tipo_operacao = 'INSERT' THEN h.history_date END)                                              AS dt_insert,
        MIN(CASE WHEN h.tipo_operacao = 'UPDATE' THEN h.history_date END)                                              AS dt_update_min,
        MAX(CASE WHEN h.tipo_operacao = 'UPDATE' THEN h.history_date END)                                              AS dt_update_max,
        MAX(CASE WHEN h.tipo_operacao = 'UPDATE' AND h.history_date >= p.dt_ini_utc AND h.history_date < p.dt_fim_utc THEN 1 ELSE 0 END) AS fl_update_semana
    FROM public.tb_matricula_historico h
    CROSS JOIN params p
    GROUP BY 1
),
matricula AS (
    SELECT
        mb.co_matricula, mb.co_estudante, mb.co_rede, mb.cd_nivel, mb.cd_subnivel,
        mh.dt_insert_gpe, mh.dt_insert_sgp, mh.dt_insert, mh.dt_update_min, mh.dt_update_max,
        COALESCE(mh.fl_update_semana, 0) AS fl_update_semana
    FROM matricula_base mb
    LEFT JOIN matricula_hist mh ON mh.co_matricula = mb.co_matricula
),
-- estudante × rede: origem do cadastro do CPF (v1.3, ajuste 3 da coordenação, 27/10/2026)
--   SGP tem precedência: estudante com matrícula migrada do SGP na rede não conta como cadastro GPE,
--   mesmo que o GPE tenha cadastrado outra matrícula para ele depois. Assim GPE + SGP = total.
estudante_rede AS (
    SELECT co_rede, co_estudante,
        MIN(dt_insert_gpe) AS dt_insert_gpe,
        MIN(dt_insert_sgp) AS dt_insert_sgp,
        MIN(dt_insert)     AS dt_insert
    FROM matricula
    GROUP BY 1, 2
),
matricula_com_frequencia AS (
    SELECT DISTINCT co_matricula FROM frequencia_base
),
m_pessoas AS (
    -- profissionais: GPE = só quem não tem INSERT do SGP (v1.3, mesma regra dos estudantes) → GPE + SGP = total
    SELECT
        pr.co_rede,
        'profissionais_cadastrados_gpe'                                                                                                     AS cd_metrica,
        COUNT(DISTINCT CASE WHEN ph.dt_insert_gpe IS NOT NULL AND ph.dt_insert_sgp IS NULL THEN ph.co_profissional END)                       AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN ph.dt_insert_gpe >= p.dt_ini_utc AND ph.dt_insert_gpe < p.dt_fim_utc AND ph.dt_insert_sgp IS NULL THEN ph.co_profissional END) AS vl_semana,
        MIN(CASE WHEN ph.dt_insert_sgp IS NULL THEN ph.dt_insert_gpe END)                                                                   AS dt_primeira_utc,
        MAX(CASE WHEN ph.dt_insert_sgp IS NULL THEN ph.dt_insert_gpe END)                                                                   AS dt_ultima_utc
    FROM profissional_hist ph
    INNER JOIN profissional_rede pr ON pr.co_profissional = ph.co_profissional
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT pr.co_rede, 'profissionais_cadastrados_sgp',
        COUNT(DISTINCT CASE WHEN ph.dt_insert_sgp IS NOT NULL THEN ph.co_profissional END),
        COUNT(DISTINCT CASE WHEN ph.dt_insert_sgp >= p.dt_ini_utc AND ph.dt_insert_sgp < p.dt_fim_utc THEN ph.co_profissional END),
        MIN(ph.dt_insert_sgp), MAX(ph.dt_insert_sgp)
    FROM profissional_hist ph
    INNER JOIN profissional_rede pr ON pr.co_profissional = ph.co_profissional
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT pr.co_rede, 'profissionais_cadastrados_total',
        COUNT(DISTINCT CASE WHEN ph.dt_insert IS NOT NULL THEN ph.co_profissional END),
        COUNT(DISTINCT CASE WHEN ph.dt_insert >= p.dt_ini_utc AND ph.dt_insert < p.dt_fim_utc THEN ph.co_profissional END),
        MIN(ph.dt_insert), MAX(ph.dt_insert)
    FROM profissional_hist ph
    INNER JOIN profissional_rede pr ON pr.co_profissional = ph.co_profissional
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- pessoas com ≥1 edição (UPDATE só existe com source_app 'GPE', Base §4.1)
    SELECT pr.co_rede, 'profissionais_editados',
        COUNT(DISTINCT CASE WHEN ph.dt_update_min IS NOT NULL THEN ph.co_profissional END),
        COUNT(DISTINCT CASE WHEN ph.fl_update_semana = 1 THEN ph.co_profissional END),
        MIN(ph.dt_update_min), MAX(ph.dt_update_max)
    FROM profissional_hist ph
    INNER JOIN profissional_rede pr ON pr.co_profissional = ph.co_profissional
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- volume de edições: 1 por linha UPDATE do histórico (sem multiplicar por vínculo; profissional com vínculo em 2 redes conta nas 2)
    SELECT pr.co_rede, 'edicoes_profissionais',
        COUNT(DISTINCT h.history_id),
        COUNT(DISTINCT CASE WHEN h.history_date >= p.dt_ini_utc AND h.history_date < p.dt_fim_utc THEN h.history_id END),
        MIN(h.history_date), MAX(h.history_date)
    FROM public.tb_profissional_historico h
    INNER JOIN profissional_rede pr ON pr.co_profissional = h.co_profissional
    CROSS JOIN params p
    WHERE h.tipo_operacao = 'UPDATE'
    GROUP BY 1
    UNION ALL
    -- estudantes: GPE = só CPFs sem matrícula migrada do SGP na rede (v1.3) → GPE + SGP = total
    SELECT er.co_rede, 'estudantes_cadastrados_gpe',
        COUNT(DISTINCT CASE WHEN er.dt_insert_gpe IS NOT NULL AND er.dt_insert_sgp IS NULL THEN er.co_estudante END),
        COUNT(DISTINCT CASE WHEN er.dt_insert_gpe >= p.dt_ini_utc AND er.dt_insert_gpe < p.dt_fim_utc AND er.dt_insert_sgp IS NULL THEN er.co_estudante END),
        MIN(CASE WHEN er.dt_insert_sgp IS NULL THEN er.dt_insert_gpe END), MAX(CASE WHEN er.dt_insert_sgp IS NULL THEN er.dt_insert_gpe END)
    FROM estudante_rede er
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'estudantes_cadastrados_sgp',
        COUNT(DISTINCT CASE WHEN mt.dt_insert_sgp IS NOT NULL THEN mt.co_estudante END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert_sgp >= p.dt_ini_utc AND mt.dt_insert_sgp < p.dt_fim_utc THEN mt.co_estudante END),
        MIN(mt.dt_insert_sgp), MAX(mt.dt_insert_sgp)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'estudantes_cadastrados_total',
        COUNT(DISTINCT CASE WHEN mt.dt_insert IS NOT NULL THEN mt.co_estudante END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_estudante END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'estudantes_editados',
        COUNT(DISTINCT CASE WHEN mt.dt_update_min IS NOT NULL THEN mt.co_estudante END),
        COUNT(DISTINCT CASE WHEN mt.fl_update_semana = 1 THEN mt.co_estudante END),
        MIN(mt.dt_update_min), MAX(mt.dt_update_max)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- matrículas
    SELECT mt.co_rede, 'matriculas_ativas',
        COUNT(DISTINCT mt.co_matricula),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_matricula END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'matriculas_cadastradas_gpe',
        COUNT(DISTINCT CASE WHEN mt.dt_insert_gpe IS NOT NULL THEN mt.co_matricula END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert_gpe >= p.dt_ini_utc AND mt.dt_insert_gpe < p.dt_fim_utc THEN mt.co_matricula END),
        MIN(mt.dt_insert_gpe), MAX(mt.dt_insert_gpe)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- v1.4.1 (05/11/2026): matrículas migradas do SGP (rosca do Boletim). Uma matrícula tem um único INSERT de origem:
    --   GPE + SGP = matriculas_cadastradas_total (validado 05/11: 0 matrículas com as duas origens; 90 sem histórico ficam fora das três).
    SELECT mt.co_rede, 'matriculas_cadastradas_sgp',
        COUNT(DISTINCT CASE WHEN mt.dt_insert_sgp IS NOT NULL THEN mt.co_matricula END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert_sgp >= p.dt_ini_utc AND mt.dt_insert_sgp < p.dt_fim_utc THEN mt.co_matricula END),
        MIN(mt.dt_insert_sgp), MAX(mt.dt_insert_sgp)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'matriculas_cadastradas_total',
        COUNT(DISTINCT CASE WHEN mt.dt_insert IS NOT NULL THEN mt.co_matricula END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_matricula END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'matriculas_editadas',
        COUNT(DISTINCT CASE WHEN mt.dt_update_min IS NOT NULL THEN mt.co_matricula END),
        COUNT(DISTINCT CASE WHEN mt.fl_update_semana = 1 THEN mt.co_matricula END),
        MIN(mt.dt_update_min), MAX(mt.dt_update_max)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- matrículas por nível (soma dos níveis = matriculas_ativas)
    SELECT mt.co_rede, mt.cd_nivel,
        COUNT(DISTINCT mt.co_matricula),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_matricula END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1, 2
    UNION ALL
    -- subníveis do EF: anos iniciais + anos finais + EF outros = matriculas_ensino_fundamental
    SELECT mt.co_rede, mt.cd_subnivel,
        COUNT(DISTINCT mt.co_matricula),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_matricula END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    WHERE mt.cd_subnivel IS NOT NULL
    GROUP BY 1, 2
    UNION ALL
    -- estudantes por nível/subnível (decisão 22/10/2026: estudantes e matrículas). Estudante com matrículas em 2 etapas conta nas 2.
    SELECT mt.co_rede, REPLACE(mt.cd_nivel, 'matriculas_', 'estudantes_'),
        COUNT(DISTINCT mt.co_estudante),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_estudante END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    GROUP BY 1, 2
    UNION ALL
    SELECT mt.co_rede, REPLACE(mt.cd_subnivel, 'matriculas_', 'estudantes_'),
        COUNT(DISTINCT mt.co_estudante),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= p.dt_ini_utc AND mt.dt_insert < p.dt_fim_utc THEN mt.co_estudante END),
        MIN(mt.dt_insert), MAX(mt.dt_insert)
    FROM matricula mt
    CROSS JOIN params p
    WHERE mt.cd_subnivel IS NOT NULL
    GROUP BY 1, 2
    UNION ALL
    -- sem frequência: estado atual, sem semana (vl_semana nulo). Estudante conta se ≥1 matrícula não tem registro (Base §5)
    SELECT mt.co_rede, 'matriculas_sem_frequencia',
        COUNT(DISTINCT CASE WHEN mf.co_matricula IS NULL THEN mt.co_matricula END),
        CAST(NULL AS BIGINT), CAST(NULL AS TIMESTAMP), CAST(NULL AS TIMESTAMP)
    FROM matricula mt
    LEFT JOIN matricula_com_frequencia mf ON mf.co_matricula = mt.co_matricula
    GROUP BY 1
    UNION ALL
    SELECT mt.co_rede, 'estudantes_sem_frequencia',
        COUNT(DISTINCT CASE WHEN mf.co_matricula IS NULL THEN mt.co_estudante END),
        CAST(NULL AS BIGINT), CAST(NULL AS TIMESTAMP), CAST(NULL AS TIMESTAMP)
    FROM matricula mt
    LEFT JOIN matricula_com_frequencia mf ON mf.co_matricula = mt.co_matricula
    GROUP BY 1
    UNION ALL
    -- escolas criadas no GPE (não migradas)
    SELECT te.co_instituicao, 'escolas_cadastradas_gpe',
        COUNT(DISTINCT te.co_escola),
        COUNT(DISTINCT CASE WHEN te.dt_criacao >= p.dt_ini_utc AND te.dt_criacao < p.dt_fim_utc THEN te.co_escola END),
        MIN(te.dt_criacao), MAX(te.dt_criacao)
    FROM public.tb_escola te
    CROSS JOIN params p
    WHERE te.fl_excluido = 'false'
      AND te.co_escola_sgp IS NULL
      AND te.co_escola <> 0
    GROUP BY 1
    UNION ALL
    -- v1.4.1 (05/11/2026): escolas cadastradas no total (GPE + migradas do SGP), todas as situações, sem excluídas (Grid Geral e Secretaria)
    SELECT te.co_instituicao, 'escolas_cadastradas_total',
        COUNT(DISTINCT te.co_escola),
        COUNT(DISTINCT CASE WHEN te.dt_criacao >= p.dt_ini_utc AND te.dt_criacao < p.dt_fim_utc THEN te.co_escola END),
        MIN(te.dt_criacao), MAX(te.dt_criacao)
    FROM public.tb_escola te
    CROSS JOIN params p
    WHERE te.fl_excluido = 'false'
      AND te.co_escola <> 0
    GROUP BY 1
    UNION ALL
    -- escolas em atividade (situação 1) editadas; só a última edição fica registrada
    SELECT te.co_instituicao, 'escolas_editadas',
        COUNT(DISTINCT te.co_escola),
        COUNT(DISTINCT CASE WHEN te.dt_atualizacao >= p.dt_ini_utc AND te.dt_atualizacao < p.dt_fim_utc THEN te.co_escola END),
        MIN(te.dt_atualizacao), MAX(te.dt_atualizacao)
    FROM public.tb_escola te
    CROSS JOIN params p
    WHERE te.fl_excluido = 'false'
      AND te.co_escola_situacao = 1
      AND DATEDIFF('second', te.dt_criacao, te.dt_atualizacao) > 1
    GROUP BY 1
),
-- ------------------------------------------------------------
-- DIÁRIO DE CLASSE (fluxo da Trilha GPE Docentes):
--   configuração (escola × etapa) → turma × componente (nº de aulas no ano, encerramento da frequência)
--   → aulas cadastradas/lançadas (tb_diario_aula) → frequência por estudante
--   → diário de desempenho (turma × componente) → estudante no diário → lançamento por período.
-- Semana pela data de registro (dt_criacao/dt_atualizacao), nunca por dt_aula: há aulas com ano 0001–9226 (digitação).
-- ------------------------------------------------------------
turma_ativa AS (
    SELECT tt.co_turma, te.co_instituicao AS co_rede, te.co_escola
    FROM public.tb_turma tt
    INNER JOIN public.tb_escola te ON te.co_escola = tt.co_escola
    WHERE tt.fl_excluido = 'false'
),
aula AS (
    SELECT
        ta.co_rede, ta.co_escola, da.co_diario_aula, da.co_turma, da.dt_criacao, da.dt_atualizacao,
        CASE WHEN da.st_aula_lancada = 'true' AND da.fl_aula_nao_realizada = 'false' THEN 1 ELSE 0 END AS fl_lancada,
        CASE WHEN da.fl_aula_nao_realizada = 'true' THEN 1 ELSE 0 END                                 AS fl_nao_realizada
    FROM public.tb_diario_aula da
    INNER JOIN turma_ativa ta ON ta.co_turma = da.co_turma
    WHERE da.fl_excluido = 'false'
),
desempenho_lancamento AS (
    -- 1 linha por lançamento (estudante × período) com conteúdo
    SELECT
        ta.co_rede, ta.co_escola, dd.co_diario_desempenho, ed.co_matricula, mat.co_estudante,
        edi.co_estudante_desempenho_item, edi.dt_criacao
    FROM public.tb_estudante_desempenho_item edi
    INNER JOIN public.tb_estudante_desempenho ed ON ed.co_estudante_desempenho = edi.co_estudante_desempenho AND ed.fl_excluido = 'false'
    INNER JOIN public.tb_diario_desempenho    dd ON dd.co_diario_desempenho    = ed.co_diario_desempenho    AND dd.fl_excluido = 'false'
    INNER JOIN turma_ativa                    ta ON ta.co_turma                = dd.co_turma
    INNER JOIN public.tb_matricula           mat ON mat.co_matricula           = ed.co_matricula
    WHERE edi.fl_excluido = 'false'
      AND (edi.nu_nota IS NOT NULL OR edi.conceito IS NOT NULL OR edi.ds_diagnostico IS NOT NULL OR edi.co_sistema_avaliacao_opcoes_id IS NOT NULL)
),
turma_componente AS (
    SELECT
        ta.co_rede, ta.co_escola, ttc.co_turma, ttc.co_componente_curricular, ttc.co_turma_componente_curricular,
        ttc.dt_criacao, ttc.fl_diario_encerrado, ttc.dt_diario_encerrado,
        CASE WHEN prof.co_turma_id IS NOT NULL THEN 1 ELSE 0 END AS fl_com_professor
    FROM public.tb_turma_componente_curricular ttc
    INNER JOIN turma_ativa ta ON ta.co_turma = ttc.co_turma
    LEFT JOIN (
        SELECT DISTINCT co_turma_id, co_componente_curricular
        FROM public.tb_turma_componente_professor
        WHERE fl_excluido = 'false'
    ) prof ON prof.co_turma_id = ttc.co_turma AND prof.co_componente_curricular = ttc.co_componente_curricular
    WHERE ttc.fl_excluido = 'false'
),
turma_ciclo AS (
    -- ciclo completo (Base §5): ≥1 componente vinculado e todos com professor
    SELECT co_rede, co_escola, co_turma, MAX(dt_criacao) AS dt_ultimo_vinculo
    FROM turma_componente
    GROUP BY 1, 2, 3
    HAVING MIN(fl_com_professor) = 1
),
m_diario AS (
    SELECT
        a.co_rede,
        'aulas_cadastradas'                                                                                                   AS cd_metrica,
        COUNT(DISTINCT a.co_diario_aula)                                                                                      AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN a.dt_criacao >= p.dt_ini_utc AND a.dt_criacao < p.dt_fim_utc THEN a.co_diario_aula END)     AS vl_semana,
        MIN(a.dt_criacao)                                                                                                     AS dt_primeira_utc,
        MAX(a.dt_criacao)                                                                                                     AS dt_ultima_utc
    FROM aula a
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- lançada = frequência registrada; semana pela última atualização (momento do lançamento)
    SELECT a.co_rede, 'aulas_com_frequencia_lancada',
        COUNT(DISTINCT a.co_diario_aula),
        COUNT(DISTINCT CASE WHEN a.dt_atualizacao >= p.dt_ini_utc AND a.dt_atualizacao < p.dt_fim_utc THEN a.co_diario_aula END),
        MIN(a.dt_atualizacao), MAX(a.dt_atualizacao)
    FROM aula a
    CROSS JOIN params p
    WHERE a.fl_lancada = 1
    GROUP BY 1
    UNION ALL
    SELECT a.co_rede, 'aulas_nao_realizadas',
        COUNT(DISTINCT a.co_diario_aula),
        COUNT(DISTINCT CASE WHEN a.dt_atualizacao >= p.dt_ini_utc AND a.dt_atualizacao < p.dt_fim_utc THEN a.co_diario_aula END),
        MIN(a.dt_atualizacao), MAX(a.dt_atualizacao)
    FROM aula a
    CROSS JOIN params p
    WHERE a.fl_nao_realizada = 1
    GROUP BY 1
    UNION ALL
    SELECT tc.co_rede, 'turmas_componentes_vinculados',
        COUNT(DISTINCT tc.co_turma_componente_curricular),
        COUNT(DISTINCT CASE WHEN tc.dt_criacao >= p.dt_ini_utc AND tc.dt_criacao < p.dt_fim_utc THEN tc.co_turma_componente_curricular END),
        MIN(tc.dt_criacao), MAX(tc.dt_criacao)
    FROM turma_componente tc
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT tc.co_rede, 'diarios_frequencia_encerrados',
        COUNT(DISTINCT tc.co_turma_componente_curricular),
        COUNT(DISTINCT CASE WHEN tc.dt_diario_encerrado >= p.dt_ini_utc AND tc.dt_diario_encerrado < p.dt_fim_utc THEN tc.co_turma_componente_curricular END),
        MIN(tc.dt_diario_encerrado), MAX(tc.dt_diario_encerrado)
    FROM turma_componente tc
    CROSS JOIN params p
    WHERE tc.fl_diario_encerrado = 'true'
    GROUP BY 1
    UNION ALL
    SELECT cl.co_rede, 'turmas_ciclo_completo',
        COUNT(DISTINCT cl.co_turma),
        COUNT(DISTINCT CASE WHEN cl.dt_ultimo_vinculo >= p.dt_ini_utc AND cl.dt_ultimo_vinculo < p.dt_fim_utc THEN cl.co_turma END),
        MIN(cl.dt_ultimo_vinculo), MAX(cl.dt_ultimo_vinculo)
    FROM turma_ciclo cl
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    -- diário de desempenho = turma × componente (antes “desempenhos_registrados”)
    SELECT ta.co_rede, 'diarios_desempenho_criados',
        COUNT(DISTINCT dd.co_diario_desempenho),
        COUNT(DISTINCT CASE WHEN dd.dt_criacao >= p.dt_ini_utc AND dd.dt_criacao < p.dt_fim_utc THEN dd.co_diario_desempenho END),
        MIN(dd.dt_criacao), MAX(dd.dt_criacao)
    FROM public.tb_diario_desempenho dd
    INNER JOIN turma_ativa ta ON ta.co_turma = dd.co_turma
    CROSS JOIN params p
    WHERE dd.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    -- encerrado: sem data de encerramento na tabela → semana pela última atualização
    SELECT ta.co_rede, 'diarios_desempenho_encerrados',
        COUNT(DISTINCT dd.co_diario_desempenho),
        COUNT(DISTINCT CASE WHEN dd.dt_atualizacao >= p.dt_ini_utc AND dd.dt_atualizacao < p.dt_fim_utc THEN dd.co_diario_desempenho END),
        MIN(dd.dt_atualizacao), MAX(dd.dt_atualizacao)
    FROM public.tb_diario_desempenho dd
    INNER JOIN turma_ativa ta ON ta.co_turma = dd.co_turma
    CROSS JOIN params p
    WHERE dd.fl_excluido = 'false'
      AND dd.fl_diario_encerrado = 'true'
    GROUP BY 1
    UNION ALL
    -- em uso = ≥1 nota/conceito/diagnóstico lançado
    SELECT dl.co_rede, 'diarios_desempenho_em_uso',
        COUNT(DISTINCT dl.co_diario_desempenho),
        COUNT(DISTINCT CASE WHEN dl.dt_criacao >= p.dt_ini_utc AND dl.dt_criacao < p.dt_fim_utc THEN dl.co_diario_desempenho END),
        MIN(dl.dt_criacao), MAX(dl.dt_criacao)
    FROM desempenho_lancamento dl
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT dl.co_rede, 'lancamentos_desempenho',
        COUNT(DISTINCT dl.co_estudante_desempenho_item),
        COUNT(DISTINCT CASE WHEN dl.dt_criacao >= p.dt_ini_utc AND dl.dt_criacao < p.dt_fim_utc THEN dl.co_estudante_desempenho_item END),
        MIN(dl.dt_criacao), MAX(dl.dt_criacao)
    FROM desempenho_lancamento dl
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT dl.co_rede, 'matriculas_com_desempenho_lancado',
        COUNT(DISTINCT dl.co_matricula),
        COUNT(DISTINCT CASE WHEN dl.dt_criacao >= p.dt_ini_utc AND dl.dt_criacao < p.dt_fim_utc THEN dl.co_matricula END),
        MIN(dl.dt_criacao), MAX(dl.dt_criacao)
    FROM desempenho_lancamento dl
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT dl.co_rede, 'estudantes_com_desempenho_lancado',
        COUNT(DISTINCT dl.co_estudante),
        COUNT(DISTINCT CASE WHEN dl.dt_criacao >= p.dt_ini_utc AND dl.dt_criacao < p.dt_fim_utc THEN dl.co_estudante END),
        MIN(dl.dt_criacao), MAX(dl.dt_criacao)
    FROM desempenho_lancamento dl
    CROSS JOIN params p
    GROUP BY 1
),
-- ------------------------------------------------------------
-- ADOÇÃO POR ESCOLA — numerador/denominador para “% de escolas usando X” (divisão no DAX)
-- ------------------------------------------------------------
m_escolas AS (
    SELECT
        te.co_instituicao                                                                                                 AS co_rede,
        'escolas_ativas'                                                                                                  AS cd_metrica,     -- em atividade (situação 1)
        COUNT(DISTINCT te.co_escola)                                                                                      AS vl_acumulado,
        CAST(NULL AS BIGINT)                                                                                              AS vl_semana,
        CAST(NULL AS TIMESTAMP)                                                                                           AS dt_primeira_utc,
        CAST(NULL AS TIMESTAMP)                                                                                           AS dt_ultima_utc
    FROM public.tb_escola te
    WHERE te.fl_excluido = 'false'
      AND te.co_escola_situacao = 1
    GROUP BY 1
    UNION ALL
    SELECT ta.co_rede, 'escolas_com_turma',
        COUNT(DISTINCT ta.co_escola),
        CAST(NULL AS BIGINT), CAST(NULL AS TIMESTAMP), CAST(NULL AS TIMESTAMP)
    FROM turma_ativa ta
    GROUP BY 1
    UNION ALL
    SELECT te.co_instituicao, 'escolas_com_diario_configurado',
        COUNT(DISTINCT te.co_escola),
        COUNT(DISTINCT CASE WHEN tdcc.dt_criacao >= p.dt_ini_utc AND tdcc.dt_criacao < p.dt_fim_utc THEN te.co_escola END),
        MIN(tdcc.dt_criacao), MAX(tdcc.dt_criacao)
    FROM public.tb_diario_classe_configuracao tdcc
    INNER JOIN public.tb_escola te ON te.co_escola = tdcc.co_escola_id
    CROSS JOIN params p
    WHERE tdcc.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    SELECT a.co_rede, 'escolas_com_frequencia_lancada',
        COUNT(DISTINCT a.co_escola),
        COUNT(DISTINCT CASE WHEN a.dt_atualizacao >= p.dt_ini_utc AND a.dt_atualizacao < p.dt_fim_utc THEN a.co_escola END),
        MIN(a.dt_atualizacao), MAX(a.dt_atualizacao)
    FROM aula a
    CROSS JOIN params p
    WHERE a.fl_lancada = 1
    GROUP BY 1
    UNION ALL
    SELECT dl.co_rede, 'escolas_com_desempenho_lancado',
        COUNT(DISTINCT dl.co_escola),
        COUNT(DISTINCT CASE WHEN dl.dt_criacao >= p.dt_ini_utc AND dl.dt_criacao < p.dt_fim_utc THEN dl.co_escola END),
        MIN(dl.dt_criacao), MAX(dl.dt_criacao)
    FROM desempenho_lancamento dl
    CROSS JOIN params p
    GROUP BY 1
),
-- ============================================================
fato AS (
    SELECT * FROM m_acessos
    UNION ALL SELECT * FROM m_calendarios
    UNION ALL SELECT * FROM m_enturmados
    UNION ALL SELECT * FROM m_configuracao
    UNION ALL SELECT * FROM m_nivel_escola
    UNION ALL SELECT * FROM m_frequencia
    UNION ALL SELECT * FROM m_pessoas
    UNION ALL SELECT * FROM m_diario
    UNION ALL SELECT * FROM m_escolas
)
SELECT
    f.co_rede,
    f.cd_metrica,
    f.vl_acumulado,
    f.vl_semana,
    CASE WHEN f.dt_primeira_utc >= p.dt_ini_utc AND f.dt_primeira_utc < p.dt_fim_utc THEN 1 ELSE 0 END   AS fl_nova_na_semana,        -- 1ª ocorrência da métrica na rede caiu nesta semana (“+N redes”)
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', f.dt_primeira_utc)::date                                  AS dt_primeira_ocorrencia,   -- dia (Brasília)
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', f.dt_ultima_utc)::date                                    AS dt_ultima_ocorrencia      -- “último acesso” = esta coluna em cd_metrica = 'acessos'
FROM fato f
CROSS JOIN params p
WHERE f.vl_acumulado > 0
