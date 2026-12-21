-- ============================================================
-- GPE | MODELO UNIFICADO | fato_movimentacao  v1.0 (15/12/2026)
-- Grão: 1 linha por movimentação de matrícula feita pela planilha de movimentação (tb_planilha.co_tipo_planilha = 3).
-- Movimentação = UPDATE em tb_matricula_historico com history_user_id NULL (processamento em lote; edição na tela
--   sempre tem usuário), de estudante presente na planilha, dentro da janela de processamento
--   (envio → fim do último lote + 5 min; o commit pode atrasar ~30 s). Validado em 15/12: 3.984 = 3.984 UPDATEs sem usuário.
-- Linha aceita sem mudança (reenvio, lista sem alteração) não gera UPDATE e não entra.
-- Etapa e escola = versão gravada na movimentação; tipo = situação de destino (tb_situacao_matricula).
-- fl_semana = últimos 7 dias incluindo hoje (Brasília), igual ao fato_gpe.
-- ============================================================
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_ini_utc,
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_fim_utc
),
planilhas AS (
    -- janela de processamento de cada planilha de movimentação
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
    -- DISTINCT: janelas de envios próximos da mesma rede se sobrepõem
    SELECT DISTINCT h.history_id, h.co_matricula, h.co_escola, h.history_date, h.co_situacao_matricula, h.co_etapa_ensino_item, h.nu_ano_letivo
    FROM public.tb_matricula_historico h
    INNER JOIN planilha_estudantes pe ON pe.co_estudante = h.co_estudante AND h.history_date BETWEEN pe.dt_ini_proc_utc AND pe.dt_fim_proc_utc
    WHERE h.tipo_operacao = 'UPDATE'
      AND h.history_user_id IS NULL
)
SELECT
    m.history_id AS co_movimentacao,
    e.co_instituicao AS co_rede,
    m.co_escola,
    m.co_matricula,
    m.nu_ano_letivo,
    m.co_situacao_matricula,
    s.no_situacao_matricula,
    CASE
        WHEN m.co_situacao_matricula = 10 THEN 1
        WHEN m.co_situacao_matricula = 12 THEN 2
        WHEN m.co_situacao_matricula = 11 THEN 3
        WHEN m.co_situacao_matricula IN (2, 3, 4, 5, 13) THEN 4
        WHEN m.co_situacao_matricula IN (6, 7) THEN 5
        WHEN m.co_situacao_matricula = 1 THEN 6
        ELSE 7
    END AS nu_ordem_tipo,
    CASE
        WHEN m.co_situacao_matricula = 10 THEN 'Aprovação'
        WHEN m.co_situacao_matricula = 12 THEN 'Reprovação'
        WHEN m.co_situacao_matricula = 11 THEN 'Conclusão'
        WHEN m.co_situacao_matricula IN (2, 3, 4, 5, 13) THEN 'Transferência'
        WHEN m.co_situacao_matricula IN (6, 7) THEN 'Evasão/abandono'
        WHEN m.co_situacao_matricula = 1 THEN 'Correção (informação incorreta)'
        ELSE 'Outras'                                     -- óbito, reclassificação, trancamento, volta a "em andamento"
    END AS no_tipo_movimentacao,
    CASE
        WHEN m.co_etapa_ensino_item IN (1, 2, 3) THEN 1
        WHEN m.co_etapa_ensino_item IN (14, 15, 16, 17, 18, 4, 5, 6, 7) THEN 2
        WHEN m.co_etapa_ensino_item IN (19, 20, 21, 41, 8, 9, 10, 11) THEN 3
        WHEN m.co_etapa_ensino_item IN (12, 13, 22, 23, 24, 56) THEN 4
        WHEN m.co_etapa_ensino_item BETWEEN 25 AND 38 THEN 5
        WHEN m.co_etapa_ensino_item IN (43, 44, 46, 47, 51, 58, 60, 61, 65, 69, 70, 72, 73, 45, 48, 62, 63, 67, 71, 74) THEN 6
        WHEN m.co_etapa_ensino_item IN (39, 40, 64, 68) THEN 7
        ELSE 8
    END AS nu_ordem_etapa,
    CASE                                                  -- CASE validado [Base §3.2]; EJA fund. + médio juntos
        WHEN m.co_etapa_ensino_item IN (1, 2, 3) THEN 'Educação Infantil'
        WHEN m.co_etapa_ensino_item IN (14, 15, 16, 17, 18, 4, 5, 6, 7) THEN 'EF Anos Iniciais'
        WHEN m.co_etapa_ensino_item IN (19, 20, 21, 41, 8, 9, 10, 11) THEN 'EF Anos Finais'
        WHEN m.co_etapa_ensino_item IN (12, 13, 22, 23, 24, 56) THEN 'EF multietapa/correção de fluxo'
        WHEN m.co_etapa_ensino_item BETWEEN 25 AND 38 THEN 'Ensino Médio'
        WHEN m.co_etapa_ensino_item IN (43, 44, 46, 47, 51, 58, 60, 61, 65, 69, 70, 72, 73, 45, 48, 62, 63, 67, 71, 74) THEN 'EJA'
        WHEN m.co_etapa_ensino_item IN (39, 40, 64, 68) THEN 'Educação Profissional'
        ELSE 'Outras etapas'
    END AS no_grupo_etapa,
    CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', m.history_date)::date AS dt_movimentacao,
    CASE WHEN m.history_date >= p.dt_ini_utc AND m.history_date < p.dt_fim_utc THEN 1 ELSE 0 END AS fl_semana
FROM movimentacoes m
INNER JOIN public.tb_escola e ON e.co_escola = m.co_escola AND e.fl_excluido = 'false'
LEFT JOIN public.tb_situacao_matricula s ON s.co_situacao_matricula = m.co_situacao_matricula
CROSS JOIN params p
