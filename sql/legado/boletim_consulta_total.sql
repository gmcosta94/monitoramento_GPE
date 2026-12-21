-- ============================================================
-- PAINEL GPE — TOTAIS POR REDE (Redshift)
-- Uma linha por rede. Contagem de redes (Nº de redes) e rankings
-- saem do Power BI a partir destas colunas (> 0).
-- ============================================================
WITH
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
-- ACESSOS (total + nível escola por função) — um único scan
-- ------------------------------------------------------------
acessos AS (
    SELECT
        vinc.co_instituicao AS co_rede,
        COUNT(*)                                                                    AS acessos_login,
        COUNT(CASE WHEN vinc.co_funcao_id IN (1, 5, 7, 8, 10, 11, 12, 16) THEN 1 END) AS acessos_escola,
        COUNT(CASE WHEN vinc.co_funcao_id IN (10, 16)                     THEN 1 END) AS acessos_diretor_vice,
        COUNT(CASE WHEN vinc.co_funcao_id = 11                            THEN 1 END) AS acessos_coord_pedagogico,
        COUNT(CASE WHEN vinc.co_funcao_id = 12                            THEN 1 END) AS acessos_sec_escolar,
        COUNT(CASE WHEN vinc.co_funcao_id IN (1, 5, 8)                    THEN 1 END) AS acessos_docente,
        COUNT(CASE WHEN vinc.co_funcao_id =  7                           THEN 1 END) AS acessos_monitor
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional prof
        ON hl.co_usuario = prof.co_usuario
    LEFT JOIN public.tb_profissional_vinculo vinc
        ON vinc.co_profissional = prof.co_profissional
    GROUP BY 1
),
-- Redes com atividade anterior ao início do log de login (2025-12-22).
-- Nas consultas originais o UNION já deduplicava co_rede → o valor era sempre 1.
-- Aqui fica explícito como flag.
atividade_pre_log AS (
select co_rede, count(*) AS acessos_antigos
from( 
    SELECT tc.co_instituicao as co_rede, dt_criacao as dia
    FROM tb_calendario tc 
    where tc.dt_criacao < '2025-12-22'
    union 
    select tmc.co_instituicao as co_rede, dt_criacao as dia
    from tb_matriz_curricular tmc 
    where tmc.dt_criacao < '2025-12-22'
    union 
    select cal.co_instituicao          AS co_rede, cal.dt_criacao  as dia
    FROM public.tb_calendario cal
    JOIN public.tb_calendario_evento evt 
    ON evt.co_calendario = cal.co_calendario
    WHERE evt.dt_atualizacao < '2025-12-22'
    union 
    select te.co_instituicao as co_rede, te.dt_criacao as dia
    from tb_escola te
    where DATEDIFF('second', te.dt_criacao, te.dt_atualizacao) > 1 and te.dt_criacao  < '2025-12-22'
    union 
    select
    te.co_instituicao as co_rede, te.dt_criacao  as dia
    from tb_escola te 
    where te.dt_atualizacao < '2025-12-22' or te.dt_criacao < '2025-12-22'
    union
    SELECT 
    tpv.co_instituicao   AS co_rede, tph.dt_criacao as dia
    FROM tb_profissional_historico tph
    INNER JOIN tb_profissional tp 
    ON tp.co_profissional = tph.co_profissional 
    INNER JOIN tb_profissional_vinculo tpv 
    ON tpv.co_profissional = tp.co_profissional
    where tph.dt_criacao <= '2025-12-22'
)
group by 1),
-- ------------------------------------------------------------
-- CONFIGURAÇÕES DA REDE
-- ------------------------------------------------------------
calendarios AS (
    SELECT co_instituicao AS co_rede, COUNT(co_calendario) AS calendarios_cadastrados
    FROM tb_calendario
    WHERE st_calendario = 'publicado'
    GROUP BY 1
),
areas AS (
    SELECT co_instituicao AS co_rede, COUNT(co_area_conhecimento) AS areas_conhec_cadastradas
    FROM tb_area_conhecimento
    GROUP BY 1
),
componentes AS (
    SELECT co_instituicao AS co_rede, COUNT(co_componente_curricular) AS componentes_cadastrados
    FROM tb_componente_curricular
    WHERE co_instituicao IS NOT NULL
    GROUP BY 1
),
matrizes AS (
    SELECT co_instituicao AS co_rede, COUNT(DISTINCT co_matriz_curricular) AS matrizes_cadastradas
    FROM tb_matriz_curricular
    WHERE st_situacao_matriz = 'publicada'
    GROUP BY 1
),
-- ------------------------------------------------------------
-- CADASTROS DE PESSOAS (migrados SGP = total − gpe, no PBI)
-- ------------------------------------------------------------
profissionais AS (
    SELECT
        tpv.co_instituicao AS co_rede,
        COUNT(DISTINCT CASE WHEN COALESCE(tph.source_app, 'SGP') <> 'GPE' THEN tph.co_profissional END) AS profissionais_cadastrados_sgp,
        COUNT(DISTINCT CASE WHEN tph.source_app = 'GPE' THEN tph.co_profissional END) AS profissionais_cadastrados_gpe
    FROM tb_profissional_historico tph
    INNER JOIN tb_profissional_vinculo tpv
        ON tpv.co_profissional = tph.co_profissional
    WHERE tph.tipo_operacao = 'INSERT'
    GROUP BY 1
),
estudantes AS (
    SELECT
        te.co_instituicao AS co_rede,
        COUNT(DISTINCT CASE WHEN COALESCE(tmh.source_app, 'SGP') <> 'GPE' THEN mat.co_estudante END) AS estudantes_cadastrados_sgp,
        COUNT(DISTINCT CASE WHEN tmh.source_app = 'GPE' THEN mat.co_estudante END) AS estudantes_cadastrados_gpe
    FROM tb_matricula_historico tmh
    INNER JOIN tb_matricula mat ON mat.co_matricula = tmh.co_matricula   -- ⚠ original juntava por co_escola
    INNER JOIN tb_escola    te  ON te.co_escola     = mat.co_escola
    WHERE tmh.tipo_operacao = 'INSERT'
    GROUP BY 1
),
-- ------------------------------------------------------------
-- FUNCIONALIDADES NÍVEL ESCOLA
-- ------------------------------------------------------------
estudantes_enturmados AS (
select
	tbe.co_instituicao  as co_rede
	, COUNT(distinct case when ttm.co_turma_id is not null then mat.co_estudante end) as estudantes_enturmados
	from tb_turma_matricula ttm 
	inner join tb_matricula_historico tmh  on ttm.co_matricula_id = tmh.co_matricula
	inner join tb_matricula mat ON tmh.co_escola = mat.co_escola
	inner join tb_escola tbe ON mat.co_escola = tbe.co_escola
	group by co_rede
),
frequencias AS (
    SELECT
        te.co_instituicao AS co_rede,
        COUNT(DISTINCT tfea.co_matricula) AS estudantes_com_frequencia_enviada
    FROM tb_frequencia_estudante_aula tfea
    INNER JOIN tb_matricula mat ON mat.co_matricula = tfea.co_matricula
    INNER JOIN tb_escola    te  ON te.co_escola     = mat.co_escola
    GROUP BY 1
),
desempenhos AS (
    SELECT
        te.co_instituicao AS co_rede,
        COUNT(tdd.co_diario_desempenho) AS desempenhos_registrados
    FROM tb_diario_desempenho tdd
    INNER JOIN tb_turma  tt ON tt.co_turma  = tdd.co_turma
    INNER JOIN tb_escola te ON te.co_escola = tt.co_escola
    GROUP BY 1
),
docentes_alocados AS (
    SELECT
        te.co_instituicao AS co_rede,
        COUNT(DISTINCT ttcp.co_professor) AS docentes_alocados
    FROM tb_turma_componente_professor ttcp
    INNER JOIN tb_turma  tt ON tt.co_turma  = ttcp.co_turma_id
    INNER JOIN tb_escola te ON te.co_escola = tt.co_escola
    GROUP BY 1
),
diario_classe AS (
    SELECT
        te.co_instituicao AS co_rede,
        COUNT(tdcc.co_diario_classe_configuracao) AS diario_classe_configurado
    FROM tb_diario_classe_configuracao tdcc
    INNER JOIN tb_escola te ON te.co_escola = tdcc.co_escola_id
    GROUP BY 1
)
-- ============================================================
SELECT
    r.co_rede,
    -- Acessos
    COALESCE(a.acessos_login, 0) + COALESCE(ap.acessos_antigos,0 )    AS acessos,
    COALESCE(a.acessos_escola,           0)                    AS acessos_escola,
    COALESCE(a.acessos_diretor_vice,     0)                    AS acessos_diretor_vice,
    COALESCE(a.acessos_coord_pedagogico, 0)                    AS acessos_coord_pedagogico,
    COALESCE(a.acessos_docente,          0)                    AS acessos_docente,
    coalesce(a.acessos_sec_escolar,      0)					   as acessos_sec_escolar,
    coalesce(a.acessos_monitor,      0)					   	   as acessos_monitor,
    -- Configurações
    COALESCE(c.calendarios_cadastrados,  0)                    AS calendarios_cadastrados,
    COALESCE(ar.areas_conhec_cadastradas,0)                    AS areas_conhec_cadastradas,
    COALESCE(cc.componentes_cadastrados, 0)                    AS componentes_cadastrados,
    COALESCE(m.matrizes_cadastradas,     0)                    AS matrizes_cadastradas,
    -- Pessoas
    COALESCE(p.profissionais_cadastrados_sgp, 0)             AS profissionais_cadastrados_sgp,
    COALESCE(p.profissionais_cadastrados_gpe,   0)             AS profissionais_cadastrados_gpe,
    COALESCE(e.estudantes_cadastrados_sgp,    0)             AS estudantes_cadastrados_sgp,
    COALESCE(e.estudantes_cadastrados_gpe,      0)             AS estudantes_cadastrados_gpe,
    -- Nível escola
    COALESCE(ee.estudantes_enturmados,             0)          AS estudantes_enturmados,
    COALESCE(f.estudantes_com_frequencia_enviada,  0)          AS estudantes_com_frequencia_enviada,
    COALESCE(d.desempenhos_registrados,            0)          AS desempenhos_registrados,
    COALESCE(da.docentes_alocados,                 0)          AS docentes_alocados,
    COALESCE(dc.diario_classe_configurado,         0)          AS diario_classe_configurado
FROM redes r
LEFT JOIN acessos               a  USING (co_rede)
LEFT JOIN atividade_pre_log     ap USING (co_rede)
LEFT JOIN calendarios           c  USING (co_rede)
LEFT JOIN areas                 ar USING (co_rede)
LEFT JOIN componentes           cc USING (co_rede)
LEFT JOIN matrizes              m  USING (co_rede)
LEFT JOIN profissionais         p  USING (co_rede)
LEFT JOIN estudantes            e  USING (co_rede)
LEFT JOIN estudantes_enturmados ee USING (co_rede)
LEFT JOIN frequencias           f  USING (co_rede)
LEFT JOIN desempenhos           d  USING (co_rede)
LEFT JOIN docentes_alocados     da USING (co_rede)
LEFT JOIN diario_classe         dc USING (co_rede)