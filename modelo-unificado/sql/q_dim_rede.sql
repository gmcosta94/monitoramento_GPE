-- ============================================================
-- GPE | MODELO UNIFICADO | dim_rede  v0.4
-- Grão: 1 linha por rede (tb_instituicao.co_instituicao), TODAS as redes.
-- Filtros de uso (teste, excluída, adesão) são FLAGS, não WHERE.
-- tb_municipio.co_municipio do GPE = código IBGE (bate 100% com SGP2) → não precisa de cross-db.
-- Último acesso NÃO fica aqui: vem do fato (dt_ultima_ocorrencia de 'acessos').
-- co_ibge_chave (merge com Gestao_Prog-GPE, que só tem IBGE):
--   • só rede MUNICIPAL recebe chave (a planilha é de secretarias municipais; colégios federais ficam sem);
--   • rede municipal ativa → IBGE (1 ativa por município);
--   • rede municipal excluída → IBGE se não houver rede municipal ativa no mesmo município.
--   v0.3 exigia "única rede no IBGE" e perdia Belém (2), Campo Grande (2107) e Rio (1735), que dividem o
--   município com colégios militares federais excluídos (~169 mil estudantes SGP sem status).
-- Validado em 23/10/2026: 2.967 redes; 2.952 com chave, todas distintas.
-- ============================================================
WITH redes AS (
    SELECT
        tbi.co_instituicao,
        tbi.co_instituicao_sgp,
        tbi.no_instituicao,
        tbi.fl_excluido,
        dep.no_dependencia_administrativa,
        uf.sg_uf,
        uf.no_uf,
        tbm.co_municipio,
        tbm.no_municipio,
        SUM(CASE WHEN tbi.fl_excluido = 'false' AND dep.no_dependencia_administrativa = 'Municipal' THEN 1 ELSE 0 END)
            OVER (PARTITION BY tbm.co_municipio)                                                          AS n_municipais_ativas_ibge
    FROM public.tb_instituicao tbi
    LEFT JOIN public.tb_dependencia_administrativa dep ON dep.co_dependencia_administrativa = tbi.co_dependencia_administrativa
    LEFT JOIN public.tb_endereco  tbe ON tbe.co_endereco  = tbi.co_endereco
    LEFT JOIN public.tb_municipio tbm ON tbm.co_municipio = tbe.co_municipio
    LEFT JOIN public.tb_uf        uf  ON uf.co_uf         = tbm.co_uf
)
SELECT
    r.co_instituicao                                                     AS co_rede,
    r.co_instituicao_sgp                                                 AS co_rede_sgp,      -- chave para sgp2 (ft_envios_planilhas.co_rede)
    r.no_instituicao                                                     AS no_rede,
    r.no_dependencia_administrativa                                      AS no_dependencia_adm,
    r.sg_uf,
    r.no_uf,
    r.co_municipio                                                       AS co_ibge,
    r.no_municipio,
    CASE WHEN r.co_municipio IS NULL                              THEN NULL
         WHEN COALESCE(r.no_dependencia_administrativa, '') <> 'Municipal' THEN NULL
         WHEN r.fl_excluido = 'false'                             THEN r.co_municipio
         WHEN r.n_municipais_ativas_ibge = 0                      THEN r.co_municipio
    END                                                                  AS co_ibge_chave,    -- chave 1:1 para o merge com Gestao_Prog-GPE
    CASE WHEN r.fl_excluido = 'true' THEN 1 ELSE 0 END                   AS fl_rede_excluida,
    CASE WHEN r.co_instituicao IN (0, 2802, 3296) THEN 1 ELSE 0 END      AS fl_rede_teste
FROM redes r
