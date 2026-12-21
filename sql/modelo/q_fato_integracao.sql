-- ============================================================
-- GPE | MODELO UNIFICADO | fato_rede_metrica (bloco INTEGRAÇÃO GPE → SGP)  v0.3
-- Mesmas 7 colunas de q_fato_gpe.sql → Append no Power Query.
-- Fonte: sgp2.monitoramento.ft_envios_planilhas, source = 'GPE' (1 linha por envio).
-- Roda na conexão do banco gpe (cross-db em 3 partes). co_rede do SGP → rede do GPE via co_instituicao_sgp (1:1).
-- dt_envio JÁ está em horário de Brasília → semana sem conversão de fuso.
-- v0.3 (27/10/2026): “semana” = últimos 7 dias, incluindo hoje (igual a q_fato_gpe v1.4).
-- v0.2 (26/10/2026): virada da semana na terça (igual a q_fato_gpe v1.2). O acumulado deixa de ser
--   cortado em dt_fim (na segunda pararia no domingo); a semana tem os dois limites em cada CASE.
-- Taxa de sucesso = (cadastrados + atualizados) / (cadastrados + atualizados + erros) → medida DAX.
-- Taxa no início da semana = mesma conta com (acumulado − semana) → medida DAX.
-- Validado em 22/10/2026 12:4x BRT: 29.415 envios, 587 redes, 0 envios sem rede no GPE.
-- ============================================================
WITH params AS (
    SELECT
        DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))                   AS dt_ini_brt,
        DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))) AS dt_fim_brt
),
envios AS (
    SELECT
        r.co_instituicao                 AS co_rede,
        f.dt_envio,
        COALESCE(f.qt_cadastrados, 0)    AS qt_cadastrados,
        COALESCE(f.qt_atualizados, 0)    AS qt_atualizados,
        COALESCE(f.qt_erros, 0)          AS qt_erros
    FROM sgp2.monitoramento.ft_envios_planilhas f
    INNER JOIN public.tb_instituicao r ON r.co_instituicao_sgp = f.co_rede
    WHERE f.source   = 'GPE'
),
m_integracao AS (
    -- envios: dt_primeira = 1º envio da rede (“+N redes”)
    SELECT
        e.co_rede,
        'integracao_envios'                                                  AS cd_metrica,
        COUNT(*)                                                             AS vl_acumulado,
        SUM(CASE WHEN e.dt_envio >= p.dt_ini_brt AND e.dt_envio < p.dt_fim_brt THEN 1 ELSE 0 END)          AS vl_semana,
        MIN(e.dt_envio)                                                      AS dt_primeira_brt,
        MAX(e.dt_envio)                                                      AS dt_ultima_brt
    FROM envios e
    CROSS JOIN params p
    GROUP BY 1
    UNION ALL
    SELECT e.co_rede, 'integracao_registros_cadastrados',
        SUM(e.qt_cadastrados),
        SUM(CASE WHEN e.dt_envio >= p.dt_ini_brt AND e.dt_envio < p.dt_fim_brt THEN e.qt_cadastrados ELSE 0 END),
        MIN(CASE WHEN e.qt_cadastrados > 0 THEN e.dt_envio END),
        MAX(CASE WHEN e.qt_cadastrados > 0 THEN e.dt_envio END)
    FROM envios e
    CROSS JOIN params p
    GROUP BY 1
    HAVING SUM(e.qt_cadastrados) > 0
    UNION ALL
    SELECT e.co_rede, 'integracao_registros_atualizados',
        SUM(e.qt_atualizados),
        SUM(CASE WHEN e.dt_envio >= p.dt_ini_brt AND e.dt_envio < p.dt_fim_brt THEN e.qt_atualizados ELSE 0 END),
        MIN(CASE WHEN e.qt_atualizados > 0 THEN e.dt_envio END),
        MAX(CASE WHEN e.qt_atualizados > 0 THEN e.dt_envio END)
    FROM envios e
    CROSS JOIN params p
    GROUP BY 1
    HAVING SUM(e.qt_atualizados) > 0
    UNION ALL
    SELECT e.co_rede, 'integracao_registros_com_erro',
        SUM(e.qt_erros),
        SUM(CASE WHEN e.dt_envio >= p.dt_ini_brt AND e.dt_envio < p.dt_fim_brt THEN e.qt_erros ELSE 0 END),
        MIN(CASE WHEN e.qt_erros > 0 THEN e.dt_envio END),
        MAX(CASE WHEN e.qt_erros > 0 THEN e.dt_envio END)
    FROM envios e
    CROSS JOIN params p
    GROUP BY 1
    HAVING SUM(e.qt_erros) > 0
)
SELECT
    m.co_rede,
    m.cd_metrica,
    m.vl_acumulado,
    m.vl_semana,
    CASE WHEN m.dt_primeira_brt >= p.dt_ini_brt AND m.dt_primeira_brt < p.dt_fim_brt THEN 1 ELSE 0 END    AS fl_nova_na_semana,
    m.dt_primeira_brt::date                                                                                 AS dt_primeira_ocorrencia,
    m.dt_ultima_brt::date                                                                                   AS dt_ultima_ocorrencia
FROM m_integracao m
CROSS JOIN params p
