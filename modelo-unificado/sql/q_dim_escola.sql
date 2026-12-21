-- ============================================================
-- GPE | MODELO UNIFICADO | dim_escola  v0.1 (24/11/2026)
-- Grão: 1 linha por escola (tb_escola.co_escola), TODAS as escolas (excluídas por flag, não por WHERE).
-- co_rede = tb_escola.co_instituicao → relação N:1 com dim_rede.
-- co_escola = 0 é registro técnico (não é escola) → fora.
-- ============================================================
SELECT
    te.co_escola,
    te.co_instituicao                                                    AS co_rede,
    te.no_escola,
    te.nu_inep,
    te.co_escola_situacao,
    sit.no_escola_situacao,
    CASE WHEN te.fl_excluido = 'true' THEN 1 ELSE 0 END                  AS fl_escola_excluida,
    CASE WHEN te.fl_excluido = 'false' AND te.co_escola_situacao = 1 THEN 1 ELSE 0 END AS fl_em_atividade,   -- = escolas_ativas no q_fato_gpe
    CASE WHEN te.co_escola_sgp IS NULL THEN 'GPE' ELSE 'SGP' END         AS ds_origem_cadastro
FROM public.tb_escola te
LEFT JOIN public.tb_escola_situacao sit ON sit.co_escola_situacao = te.co_escola_situacao
WHERE te.co_escola <> 0
