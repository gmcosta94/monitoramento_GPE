-- ============================================================
-- PAINEL GPE — PROGRESSÃO SEMANAL POR REDE (Redshift)
-- Mesma granularidade/colunas da consulta de totais.
-- Semana = segunda 00:00 → segunda seguinte, horário de Brasília.
--
-- Regras:
--   • Todas as métricas = atividade da semana (registros criados / entidades
--     distintas com registro na semana), tenha a rede histórico anterior ou não.
--   • Exceção: rede_nova_acesso_* = 1 só se a rede teve o PRIMEIRO acesso
--     daquela função nesta semana → soma no PBI dá o "+N redes" dos cards.
-- ============================================================
WITH
params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC',
            DATE_TRUNC('week', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))
        )                                         AS dt_ini,
        DATEADD(day, 7,
            CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC',
                DATE_TRUNC('week', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))
            )
        )                                         AS dt_fim
    -- Semana fixa: SELECT '2026-09-21 03:00'::timestamp AS dt_ini, '2026-09-28 03:00'::timestamp AS dt_fim  (UTC)
),
-- ------------------------------------------------------------
-- DIMENSÃO
-- ------------------------------------------------------------
redes AS (
    SELECT
        tbi.co_instituicao                 AS co_rede,
        dep.no_dependencia_administrativa  AS dep_adm,
        tbi.co_instituicao_sgp             AS co_rede_sgp,
        tbi.no_instituicao                 AS no_rede,
        uf.no_uf                           AS uf,
        tbm.no_municipio                   AS municipio
    FROM tb_instituicao tbi
    INNER JOIN tb_dependencia_administrativa dep
        ON tbi.co_dependencia_administrativa = dep.co_dependencia_administrativa
    LEFT JOIN tb_endereco  tbe ON tbi.co_endereco  = tbe.co_endereco
    LEFT JOIN tb_municipio tbm ON tbe.co_municipio = tbm.co_municipio
    LEFT JOIN tb_uf        uf  ON tbm.co_uf        = uf.co_uf
),
-- ------------------------------------------------------------
-- ACESSOS + flags de "rede nova" nos cards (+N redes)
-- tb_historico_login_usuario = 1 linha por login (last_login = momento do login)
-- ------------------------------------------------------------
logins AS (
    SELECT
        vinc.co_instituicao AS co_rede,
        vinc.co_funcao_id,
        hl.last_login
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional prof
        ON hl.co_usuario = prof.co_usuario
    LEFT JOIN public.tb_profissional_vinculo vinc
        ON vinc.co_profissional = prof.co_profissional
),
acessos AS (
    SELECT
        l.co_rede,
        -- logins na semana
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim THEN 1 END)                                                 AS acessos,
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim AND l.co_funcao_id IN (1, 5, 7, 8, 10, 11, 12, 16) THEN 1 END) AS acessos_escola,
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim AND l.co_funcao_id IN (10, 16)  THEN 1 END)                 AS acessos_diretor_vice,
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim AND l.co_funcao_id = 11         THEN 1 END)                 AS acessos_coord_pedagogico,
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim AND l.co_funcao_id IN (1, 5, 8) THEN 1 END)                 AS acessos_docente,
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim AND l.co_funcao_id IN (12) THEN 1 END)                 AS acessos_sec_escolar,
        COUNT(CASE WHEN l.last_login >= p.dt_ini AND l.last_login < p.dt_fim AND l.co_funcao_id IN (7) THEN 1 END)                 AS acessos_monitor,
        -- primeiro login da função na rede (para "+N redes")
        MIN(CASE WHEN l.co_funcao_id IN (1, 5, 7, 8, 10, 11, 12, 16) THEN l.last_login END) AS pri_escola,
        MIN(CASE WHEN l.co_funcao_id IN (10, 16)  THEN l.last_login END)                     AS pri_diretor_vice,
        MIN(CASE WHEN l.co_funcao_id = 11         THEN l.last_login END)                     AS pri_coord_pedagogico,
        MIN(CASE WHEN l.co_funcao_id IN (1, 5, 8) THEN l.last_login END)                     AS pri_docente
    FROM logins l
    CROSS JOIN params p
    GROUP BY 1
),
-- ------------------------------------------------------------
-- CONFIGURAÇÕES DA REDE
-- ------------------------------------------------------------
calendarios AS (
    SELECT tc.co_instituicao AS co_rede, COUNT(tc.co_calendario) AS calendarios_cadastrados
    FROM tb_calendario tc
    CROSS JOIN params p
    WHERE tc.st_calendario = 'publicado'
      AND tc.dt_publicacao >= p.dt_ini AND tc.dt_publicacao < p.dt_fim
    GROUP BY 1
),
areas AS (
    SELECT tac.co_instituicao AS co_rede, COUNT(tac.co_area_conhecimento) AS areas_conhec_cadastradas
    FROM tb_area_conhecimento tac
    CROSS JOIN params p
    WHERE tac.dt_criacao >= p.dt_ini AND tac.dt_criacao < p.dt_fim
    GROUP BY 1
),
componentes AS (
    SELECT tcc.co_instituicao AS co_rede, COUNT(tcc.co_componente_curricular) AS componentes_cadastrados
    FROM tb_componente_curricular tcc
    CROSS JOIN params p
    WHERE tcc.co_instituicao IS NOT NULL
      AND tcc.dt_criacao >= p.dt_ini AND tcc.dt_criacao < p.dt_fim
    GROUP BY 1
),
matrizes AS (
    -- não há dt_publicacao em tb_matriz_curricular: usa dt_criacao das hoje publicadas
    SELECT tmc.co_instituicao AS co_rede, COUNT(DISTINCT tmc.co_matriz_curricular) AS matrizes_cadastradas
    FROM tb_matriz_curricular tmc
    CROSS JOIN params p
    WHERE tmc.st_situacao_matriz = 'publicada'
      AND tmc.dt_criacao >= p.dt_ini AND tmc.dt_criacao < p.dt_fim
    GROUP BY 1
),
-- ------------------------------------------------------------
-- CADASTROS DE PESSOAS — history_date = entrada no GPE
-- (dt_criacao no histórico dos migrados guarda a data original do SGP)
-- ------------------------------------------------------------
profissionais AS (
    SELECT
        tpv.co_instituicao AS co_rede,
        COUNT(DISTINCT CASE WHEN COALESCE(tph.source_app, 'SGP') <> 'GPE' THEN tph.co_profissional END) AS profissionais_cadastrados_sgp,
        COUNT(DISTINCT CASE WHEN tph.source_app = 'GPE' THEN tph.co_profissional END) AS profissionais_cadastrados_gpe
    FROM tb_profissional_historico tph
    INNER JOIN tb_profissional_vinculo tpv
        ON tpv.co_profissional = tph.co_profissional
    CROSS JOIN params p
    WHERE tph.tipo_operacao = 'INSERT'
      AND tph.history_date >= p.dt_ini AND tph.history_date < p.dt_fim
    GROUP BY 1
),
estudantes AS (
    SELECT
        te.co_instituicao AS co_rede,
        COUNT(DISTINCT CASE WHEN COALESCE(tmh.source_app, 'SGP') <> 'GPE' THEN mat.co_estudante END) AS estudantes_cadastrados_sgp,
        COUNT(DISTINCT CASE WHEN tmh.source_app = 'GPE' THEN mat.co_estudante END) AS estudantes_cadastrados_gpe
    FROM tb_matricula_historico tmh
    INNER JOIN tb_matricula mat ON mat.co_matricula = tmh.co_matricula
    INNER JOIN tb_escola    te  ON te.co_escola     = mat.co_escola
    CROSS JOIN params p
    WHERE tmh.tipo_operacao = 'INSERT'
      AND tmh.history_date >= p.dt_ini AND tmh.history_date < p.dt_fim
    GROUP BY 1
),
-- ------------------------------------------------------------
-- FUNCIONALIDADES NÍVEL ESCOLA
-- ------------------------------------------------------------
estudantes_enturmados AS (
    SELECT tbe.co_instituicao AS co_rede, COUNT(distinct case when ttm.co_turma_id is not null then mat.co_estudante end) as estudantes_enturmados
    FROM tb_turma_matricula ttm
	inner join tb_matricula_historico tmh  on ttm.co_matricula_id = tmh.co_matricula
	inner join tb_matricula mat ON tmh.co_escola = mat.co_escola
	inner join tb_escola tbe ON mat.co_escola = tbe.co_escola
    CROSS JOIN params p
    WHERE ttm.dt_criacao >= p.dt_ini AND ttm.dt_criacao < p.dt_fim
    GROUP BY 1
),
frequencias AS (
    SELECT te.co_instituicao AS co_rede, COUNT(DISTINCT tfea.co_matricula) AS estudantes_com_frequencia_enviada
    FROM tb_frequencia_estudante_aula tfea
    INNER JOIN tb_matricula mat ON mat.co_matricula = tfea.co_matricula
    INNER JOIN tb_escola    te  ON te.co_escola     = mat.co_escola
    CROSS JOIN params p
    WHERE tfea.dt_criacao >= p.dt_ini AND tfea.dt_criacao < p.dt_fim
    GROUP BY 1
),
desempenhos AS (
    SELECT te.co_instituicao AS co_rede, COUNT(tdd.co_diario_desempenho) AS desempenhos_registrados
    FROM tb_diario_desempenho tdd
    INNER JOIN tb_turma  tt ON tt.co_turma  = tdd.co_turma
    INNER JOIN tb_escola te ON te.co_escola = tt.co_escola
    CROSS JOIN params p
    WHERE tdd.dt_criacao >= p.dt_ini AND tdd.dt_criacao < p.dt_fim
    GROUP BY 1
),
docentes_alocados AS (
    SELECT te.co_instituicao AS co_rede, COUNT(DISTINCT ttcp.co_professor) AS docentes_alocados
    FROM tb_turma_componente_professor ttcp
    INNER JOIN tb_turma  tt ON tt.co_turma  = ttcp.co_turma_id
    INNER JOIN tb_escola te ON te.co_escola = tt.co_escola
    CROSS JOIN params p
    WHERE ttcp.dt_criacao >= p.dt_ini AND ttcp.dt_criacao < p.dt_fim
    GROUP BY 1
),
diario_classe AS (
    SELECT te.co_instituicao AS co_rede, COUNT(tdcc.co_diario_classe_configuracao) AS diario_classe_configurado
    FROM tb_diario_classe_configuracao tdcc
    INNER JOIN tb_escola te ON te.co_escola = tdcc.co_escola_id
    CROSS JOIN params p
    WHERE tdcc.dt_criacao >= p.dt_ini AND tdcc.dt_criacao < p.dt_fim
    GROUP BY 1
)
-- ============================================================
SELECT
    r.co_rede,
    -- Acessos
    COALESCE(a.acessos,                  0)                    AS acessos,
    COALESCE(a.acessos_escola,           0)                    AS acessos_escola,
    COALESCE(a.acessos_diretor_vice,     0)                    AS acessos_diretor_vice,
    COALESCE(a.acessos_coord_pedagogico, 0)                    AS acessos_coord_pedagogico,
    COALESCE(a.acessos_docente,          0)                    AS acessos_docente,
    COALESCE(a.acessos_sec_escolar,      0)                    AS acessos_sec_escolar,
    COALESCE(a.acessos_monitor,          0)                    AS acessos_monitor,
    -- 1 = rede teve o 1º acesso daquela função nesta semana (somar no PBI → "+N redes")
    CASE WHEN a.pri_escola           >= p.dt_ini AND a.pri_escola           < p.dt_fim THEN 1 ELSE 0 END AS rede_nova_acesso_escola,
    CASE WHEN a.pri_diretor_vice     >= p.dt_ini AND a.pri_diretor_vice     < p.dt_fim THEN 1 ELSE 0 END AS rede_nova_acesso_diretor_vice,
    CASE WHEN a.pri_coord_pedagogico >= p.dt_ini AND a.pri_coord_pedagogico < p.dt_fim THEN 1 ELSE 0 END AS rede_nova_acesso_coord_pedagogico,
    CASE WHEN a.pri_docente          >= p.dt_ini AND a.pri_docente          < p.dt_fim THEN 1 ELSE 0 END AS rede_nova_acesso_docente,
    -- Configurações
    COALESCE(c.calendarios_cadastrados,  0)                    AS calendarios_cadastrados,
    COALESCE(ar.areas_conhec_cadastradas,0)                    AS areas_conhec_cadastradas,
    COALESCE(cc.componentes_cadastrados, 0)                    AS componentes_cadastrados,
    COALESCE(m.matrizes_cadastradas,     0)                    AS matrizes_cadastradas,
    -- Pessoas
    COALESCE(pr.profissionais_cadastrados_sgp, 0)            AS profissionais_cadastrados_sgp,
    COALESCE(pr.profissionais_cadastrados_gpe,   0)            AS profissionais_cadastrados_gpe,
    COALESCE(e.estudantes_cadastrados_sgp,     0)            AS estudantes_cadastrados_sgp,
    COALESCE(e.estudantes_cadastrados_gpe,       0)            AS estudantes_cadastrados_gpe,
    -- Nível escola
    COALESCE(ee.estudantes_enturmados,             0)          AS estudantes_enturmados,
    COALESCE(f.estudantes_com_frequencia_enviada,  0)          AS estudantes_com_frequencia_enviada,
    COALESCE(d.desempenhos_registrados,            0)          AS desempenhos_registrados,
    COALESCE(da.docentes_alocados,                 0)          AS docentes_alocados,
    COALESCE(dc.diario_classe_configurado,         0)          AS diario_classe_configurado
FROM redes r
CROSS JOIN params p
LEFT JOIN acessos               a  USING (co_rede)
LEFT JOIN calendarios           c  USING (co_rede)
LEFT JOIN areas                 ar USING (co_rede)
LEFT JOIN componentes           cc USING (co_rede)
LEFT JOIN matrizes              m  USING (co_rede)
LEFT JOIN profissionais         pr USING (co_rede)
LEFT JOIN estudantes            e  USING (co_rede)
LEFT JOIN estudantes_enturmados ee USING (co_rede)
LEFT JOIN frequencias           f  USING (co_rede)
LEFT JOIN desempenhos           d  USING (co_rede)
LEFT JOIN docentes_alocados     da USING (co_rede)
LEFT JOIN diario_classe         dc USING (co_rede)