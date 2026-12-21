-- ============================================================
-- GPE | MODELO UNIFICADO | fato_rede_metrica (bloco MOVIMENTAÇÃO DE MATRÍCULA)  v1.1 (15/12/2026)
-- v1.1: vl_acumulado passa a ser MATRÍCULAS EFETIVAMENTE ALTERADAS, mesma regra de q_fato_movimentacao.sql.
--   v1.0 somava linhas aceitas (qt_linhas_processadas_sucesso), que inclui linhas sem alteração (4.802 vs 3.984 em 15/12).
-- Movimentação = UPDATE em tb_matricula_historico com history_user_id NULL, de estudante presente em planilha
--   tipo 3, dentro da janela de processamento (envio → fim do último lote + 5 min).
-- vl_semana = matrículas cuja 1ª movimentação caiu nos últimos 7 dias incluindo hoje (Brasília) → acumulado − semana = antes.
-- Datas pela movimentação (history_date, UTC) e rede pela escola da matrícula.
-- ============================================================
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_ini_utc,
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_fim_utc
),
planilhas AS (
    SELECT p.co_planilha, p.dt_criacao AS dt_ini_proc_utc, DATEADD(minute, 5, MAX(l.dt_atualizacao)) AS dt_fim_proc_utc
    FROM public.tb_planilha p
    INNER JOIN public.tb_planilha_lote l ON l.co_planilha = p.co_planilha AND l.fl_excluido = 'false'
    WHERE p.co_tipo_planilha = 3
      AND p.fl_excluido = 'false'
    GROUP BY 1, 2
),
planilha_estudantes AS (
    SELECT DISTINCT pl.dt_ini_proc_utc, pl.dt_fim_proc_utc, e.co_estudante
    FROM planilhas pl
    INNER JOIN public.tb_planilha_estudante e ON e.co_planilha = pl.co_planilha AND e.fl_excluido = 'false'
),
movimentacoes AS (
    SELECT DISTINCT h.history_id, h.co_matricula, h.co_escola, h.history_date
    FROM public.tb_matricula_historico h
    INNER JOIN planilha_estudantes pe ON pe.co_estudante = h.co_estudante AND h.history_date BETWEEN pe.dt_ini_proc_utc AND pe.dt_fim_proc_utc
    WHERE h.tipo_operacao = 'UPDATE'
      AND h.history_user_id IS NULL
),
matriculas AS (
    -- 1 linha por rede × matrícula: 1ª e última movimentação
    SELECT e.co_instituicao AS co_rede, m.co_matricula, MIN(m.history_date) AS dt_primeira_utc, MAX(m.history_date) AS dt_ultima_utc
    FROM movimentacoes m
    INNER JOIN public.tb_escola e ON e.co_escola = m.co_escola AND e.fl_excluido = 'false'
    GROUP BY 1, 2
),
m_movimentacao AS (
    SELECT
        mt.co_rede,
        'matriculas_movimentadas_planilha' AS cd_metrica,
        COUNT(*) AS vl_acumulado,
        SUM(CASE WHEN mt.dt_primeira_utc >= p.dt_ini_utc AND mt.dt_primeira_utc < p.dt_fim_utc THEN 1 ELSE 0 END) AS vl_semana,
        MIN(mt.dt_primeira_utc) AS dt_primeira_utc,
        MAX(mt.dt_ultima_utc) AS dt_ultima_utc
    FROM matriculas mt
    CROSS JOIN params p
    GROUP BY 1
)
SELECT
    m.co_rede,
    m.cd_metrica,
    m.vl_acumulado,
    m.vl_semana,
    CASE WHEN m.dt_primeira_utc >= p.dt_ini_utc AND m.dt_primeira_utc < p.dt_fim_utc THEN 1 ELSE 0 END AS fl_nova_na_semana,
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', m.dt_primeira_utc)::date AS dt_primeira_ocorrencia,
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', m.dt_ultima_utc)::date AS dt_ultima_ocorrencia
FROM m_movimentacao m
CROSS JOIN params p
