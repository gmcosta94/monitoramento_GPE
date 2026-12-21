-- ============================================================
-- GPE | MODELO UNIFICADO | param_extracao  v0.3
-- 1 linha: janela da semana de referência (Brasília) e momento da extração.
-- v0.3: janela = últimos 7 dias, incluindo hoje (ex.: terça 27/10 → 21/10 a 27/10).
-- Só para rótulos (“Semana de … a …”, “Atualizado em …”). Sem relacionamento.
-- A janela usa a MESMA expressão do params de q_fato_gpe.sql: manter as duas iguais.
-- ============================================================
SELECT
    DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))::date AS dt_semana_ini,      -- hoje − 6 dias
    DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))::date AS dt_semana_fim,      -- hoje (último dia incluído)
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())                                                 AS dt_extracao
