-- ============================================================
-- GPE | MODELO UNIFICADO | dim_ano_letivo  v0.1 (30/11/2026)
-- Anos letivos com ≥ 10.000 matrículas ativas (mesma regra de anos_validos no q_fato_rede_ano) + linha 0 = todos os anos.
-- A linha 0 não vai para a segmentação (filtrar nu_ano_letivo > 0 no visual); as medidas usam 0 quando não há 1 ano selecionado.
-- ============================================================
SELECT 0 AS nu_ano_letivo, 'Todos os anos' AS no_ano_letivo, 0 AS nu_matriculas
UNION ALL
SELECT nu_ano_letivo, CAST(nu_ano_letivo AS VARCHAR(4)), COUNT(*)
FROM public.tb_matricula
WHERE fl_excluido = 'false'
  AND nu_ano_letivo > 0
GROUP BY 1, 2
HAVING COUNT(*) >= 10000
