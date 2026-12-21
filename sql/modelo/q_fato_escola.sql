-- ============================================================
-- GPE | MODELO UNIFICADO | fato_escola  v0.1 (24/11/2026)
-- Grão: co_escola × cd_metrica. Formato longo (como fato_gpe), só métricas aditivas por escola.
-- Janelas móveis até a data de referência (amanhã 00:00 BRT, igual a q_fato_gpe):
--   vl_d30 = [ref − 30d, ref) · vl_d60 = [ref − 60d, ref − 30d) · vl_d90 = [ref − 90d, ref − 60d)
--   nu_semanas_d28 = blocos de 7 dias com ≥1 ocorrência nos últimos 28 dias (0 a 4) → regra "todas as semanas"
-- Métricas:
--   acessos_escola        logins de usuários com vínculo vigente NA ESCOLA no momento do login, funções escolares
--                         (mesmo grupo F de acessos_escola no q_fato_gpe). 1 login conta 1 vez por escola.
--                         Login de usuário com vínculo vigente em 10+ escolas não entra (ver login_n_escolas).
--   frequencias_enviadas  registros de frequência (escola da matrícula), igual ao q_fato_gpe
--   lancamentos_desempenho lançamentos com conteúdo (escola da turma), igual ao q_fato_gpe
--   cadastro_atualizado   eventos de inclusão/edição feitos no GPE (source_app = 'GPE') de matrícula, estudante
--                         (atribuído às escolas das matrículas ativas dele), vínculo de profissional na escola
--                         e turma (criação e edição). Histórico começa em 22/12/2025.
-- Exclusões: igual ao q_fato_gpe (registro ativo no caminho; escola/rede excluída tratada por flag na dim).
-- ============================================================
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_ref_utc
),
janelas AS (
    SELECT
        dt_ref_utc,
        DATEADD(day, -28, dt_ref_utc) AS dt_d28,
        DATEADD(day, -30, dt_ref_utc) AS dt_d30,
        DATEADD(day, -60, dt_ref_utc) AS dt_d60,
        DATEADD(day, -90, dt_ref_utc) AS dt_d90
    FROM params
),
-- ------------------------------------------------------------
-- vínculo versionado (mesma lógica do q_fato_gpe v1.4.1, + co_escola)
-- ------------------------------------------------------------
vinculo_hist AS (
    SELECT
        h.co_profissional_vinculo, h.co_profissional, h.co_escola, h.co_funcao_id, h.tipo_operacao, h.history_date,
        ROW_NUMBER() OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id)  AS nu_versao,
        LEAD(h.history_date) OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id) AS dt_proxima
    FROM public.tb_profissional_vinculo_historico h
),
vinculo_versoes AS (
    SELECT
        vh.co_profissional, vh.co_escola, vh.co_funcao_id,
        CASE WHEN vh.nu_versao = 1
             THEN LEAST(COALESCE(pv.dt_criacao, CASE WHEN vh.tipo_operacao = 'INSERT' THEN vh.history_date ELSE '1900-01-01'::timestamp END), vh.history_date)
             ELSE vh.history_date END                                                       AS dt_de,
        COALESCE(vh.dt_proxima, '9999-12-31'::timestamp)                                   AS dt_ate
    FROM vinculo_hist vh
    LEFT JOIN public.tb_profissional_vinculo pv ON pv.co_profissional_vinculo = vh.co_profissional_vinculo
    WHERE vh.tipo_operacao <> 'DELETE'
    UNION ALL
    SELECT v.co_profissional, v.co_escola, v.co_funcao_id, COALESCE(v.dt_criacao, '1900-01-01'::timestamp), '9999-12-31'::timestamp
    FROM public.tb_profissional_vinculo v
    LEFT JOIN (SELECT DISTINCT co_profissional_vinculo FROM public.tb_profissional_vinculo_historico) x ON x.co_profissional_vinculo = v.co_profissional_vinculo
    WHERE x.co_profissional_vinculo IS NULL
),
-- ------------------------------------------------------------
-- eventos: 1 linha por (escola, métrica, evento); id_evento é texto para unir fontes diferentes
-- ------------------------------------------------------------
login_escola AS (
    SELECT DISTINCT vv.co_escola, hl.id, hl.last_login
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional pr ON pr.co_usuario      = hl.co_usuario
    INNER JOIN vinculo_versoes vv        ON vv.co_profissional = pr.co_profissional
                                        AND hl.last_login >= vv.dt_de
                                        AND hl.last_login <  vv.dt_ate
    WHERE vv.co_escola IS NOT NULL
      AND vv.co_funcao_id IN (1, 5, 7, 8, 10, 11, 12, 16)
),
login_n_escolas AS (
    SELECT id, COUNT(*) AS n_escolas
    FROM login_escola
    GROUP BY 1
),
-- login de quem tinha vínculo vigente em 10+ escolas não é atribuído a nenhuma escola (perfil de secretaria
-- cadastrado como diretor/secretário em todas as escolas; ex.: 1 usuário em 16 escolas). Continua contando na rede.
ev_acessos AS (
    SELECT le.co_escola, 'acessos_escola' AS cd_metrica, le.id::varchar(30) AS id_evento, le.last_login AS dt_evento_utc
    FROM login_escola le
    INNER JOIN login_n_escolas n ON n.id = le.id
    WHERE n.n_escolas < 10
),
ev_frequencia AS (
    SELECT mat.co_escola, 'frequencias_enviadas' AS cd_metrica, tfea.co_frequencia_estudante_aula::varchar(30) AS id_evento, tfea.dt_criacao AS dt_evento_utc
    FROM public.tb_frequencia_estudante_aula tfea
    INNER JOIN public.tb_matricula mat ON mat.co_matricula = tfea.co_matricula AND mat.fl_excluido = 'false'
    WHERE tfea.fl_excluido = 'false'
),
ev_desempenho AS (
    SELECT tt.co_escola, 'lancamentos_desempenho' AS cd_metrica, edi.co_estudante_desempenho_item::varchar(30) AS id_evento, edi.dt_criacao AS dt_evento_utc
    FROM public.tb_estudante_desempenho_item edi
    INNER JOIN public.tb_estudante_desempenho ed ON ed.co_estudante_desempenho = edi.co_estudante_desempenho AND ed.fl_excluido = 'false'
    INNER JOIN public.tb_diario_desempenho    dd ON dd.co_diario_desempenho    = ed.co_diario_desempenho    AND dd.fl_excluido = 'false'
    INNER JOIN public.tb_turma               tt ON tt.co_turma                = dd.co_turma                AND tt.fl_excluido = 'false'
    INNER JOIN public.tb_matricula          mat ON mat.co_matricula           = ed.co_matricula
    WHERE edi.fl_excluido = 'false'
      AND (edi.nu_nota IS NOT NULL OR edi.conceito IS NOT NULL OR edi.ds_diagnostico IS NOT NULL OR edi.co_sistema_avaliacao_opcoes_id IS NOT NULL)
),
estudante_escola AS (
    SELECT DISTINCT co_estudante, co_escola
    FROM public.tb_matricula
    WHERE fl_excluido = 'false'
),
ev_cadastro AS (
    -- matrícula incluída/editada no GPE (escola do registro de histórico)
    SELECT h.co_escola, 'cadastro_atualizado' AS cd_metrica, ('m' || h.history_id)::varchar(30) AS id_evento, h.history_date AS dt_evento_utc
    FROM public.tb_matricula_historico h
    WHERE h.source_app = 'GPE' AND h.tipo_operacao IN ('INSERT', 'UPDATE') AND h.co_escola IS NOT NULL
    UNION ALL
    -- estudante incluído/editado no GPE → escolas das matrículas ativas dele
    SELECT ee.co_escola, 'cadastro_atualizado', ('e' || h.history_id)::varchar(30), h.history_date
    FROM public.tb_estudante_historico h
    INNER JOIN estudante_escola ee ON ee.co_estudante = h.co_estudante
    WHERE h.source_app = 'GPE' AND h.tipo_operacao IN ('INSERT', 'UPDATE')
    UNION ALL
    -- vínculo de profissional na escola incluído/editado no GPE
    SELECT h.co_escola, 'cadastro_atualizado', ('v' || h.history_id)::varchar(30), h.history_date
    FROM public.tb_profissional_vinculo_historico h
    WHERE h.source_app = 'GPE' AND h.tipo_operacao IN ('INSERT', 'UPDATE') AND h.co_escola IS NOT NULL
    UNION ALL
    -- turma criada
    SELECT tt.co_escola, 'cadastro_atualizado', ('tc' || tt.co_turma)::varchar(30), tt.dt_criacao
    FROM public.tb_turma tt
    WHERE tt.fl_excluido = 'false'
    UNION ALL
    -- turma editada (só a última edição fica registrada)
    SELECT tt.co_escola, 'cadastro_atualizado', ('ta' || tt.co_turma)::varchar(30), tt.dt_atualizacao
    FROM public.tb_turma tt
    WHERE tt.fl_excluido = 'false'
      AND DATEDIFF('second', tt.dt_criacao, tt.dt_atualizacao) > 1
),
eventos AS (
    SELECT * FROM ev_acessos
    UNION ALL SELECT * FROM ev_frequencia
    UNION ALL SELECT * FROM ev_desempenho
    UNION ALL SELECT * FROM ev_cadastro
)
SELECT
    e.co_escola,
    e.cd_metrica,
    COUNT(DISTINCT e.id_evento)                                                                                         AS vl_acumulado,
    COUNT(DISTINCT CASE WHEN e.dt_evento_utc >= j.dt_d30 AND e.dt_evento_utc < j.dt_ref_utc THEN e.id_evento END)        AS vl_d30,
    COUNT(DISTINCT CASE WHEN e.dt_evento_utc >= j.dt_d60 AND e.dt_evento_utc < j.dt_d30     THEN e.id_evento END)        AS vl_d60,
    COUNT(DISTINCT CASE WHEN e.dt_evento_utc >= j.dt_d90 AND e.dt_evento_utc < j.dt_d60     THEN e.id_evento END)        AS vl_d90,
    COUNT(DISTINCT CASE WHEN e.dt_evento_utc >= j.dt_d28 AND e.dt_evento_utc < j.dt_ref_utc
                        THEN FLOOR(DATEDIFF('second', e.dt_evento_utc, j.dt_ref_utc) / 604800.0) END)                     AS nu_semanas_d28,
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', MAX(CASE WHEN e.dt_evento_utc < j.dt_ref_utc THEN e.dt_evento_utc END))::date AS dt_ultima_ocorrencia
FROM eventos e
CROSS JOIN janelas j
WHERE e.co_escola IS NOT NULL
  AND e.co_escola <> 0
GROUP BY 1, 2
