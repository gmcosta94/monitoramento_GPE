with 
redes as (
SELECT 
    tbi.co_instituicao as co_rede
    ,dep.no_dependencia_administrativa as dep_adm
    ,tbi.co_instituicao_sgp as co_rede_sgp
    ,no_instituicao as no_rede
    ,uf.no_uf as uf
    ,tbm.no_municipio as municipio
    FROM tb_instituicao tbi
    INNER JOIN tb_dependencia_administrativa dep on tbi.co_dependencia_administrativa = dep.co_dependencia_administrativa
    LEFT JOIN tb_endereco tbe on tbi.co_endereco = tbe.co_endereco
    LEFT JOIN tb_municipio tbm on tbe.co_municipio = tbm.co_municipio
    LEFT JOIN tb_uf uf ON tbm.co_uf = uf.co_uf
),
acessos as(
	select 
	vinc.co_instituicao as co_rede
	, count(hl.*) as acessos
	, count(case when tp.co_perfil  in (6, 7) then hl.co_usuario end) as acessos_sec_adjunto_assistente
	, count(case when tp.co_perfil in (8, 9) then hl.co_usuario end) as acessos_coord_geral_assist_coord
	, count(case when tp.co_perfil in (10, 11) then hl.co_usuario end) as acessos_coord_geral_gestao_pessoas_assist_coord
	FROM public.tb_historico_login_usuario hl
	INNER JOIN public.tb_profissional prof ON hl.co_usuario = prof.co_usuario 
	INNER JOIN public.tb_usuario usu ON usu.co_usuario = prof.co_usuario
	LEFT JOIN public.tb_profissional_vinculo vinc ON vinc.co_profissional = prof.co_profissional
	LEFT JOIN public.tb_funcao tf ON vinc.co_funcao_id = tf.co_funcao
	LEFT JOIN public.tb_perfil tp ON vinc.co_perfil = tp.co_perfil 
        where tp.co_perfil BETWEEN 6 and 11
	group by co_rede
),
escolas as(
	SELECT 
	te.co_instituicao   AS co_rede,
	COUNT(CASE 
		WHEN te.co_escola_sgp IS NULL AND te.co_escola <> 0 
		THEN te.co_escola 
		END) AS escolas_cadastradas,
	COUNT(CASE 
	       WHEN DATEDIFF('second', te.dt_criacao, te.dt_atualizacao) > 1  -- ✅ Redshift: DATEDIFF
	       AND te.co_escola_situacao = 1 and te.dt_atualizacao IS NOT NULL
	       THEN te.co_escola END) AS escolas_editadas
	FROM tb_escola te
	GROUP BY co_rede
),
profissionais as (
	SELECT 
	tpv.co_instituicao   AS co_rede,
	COUNT(DISTINCT CASE WHEN tph.tipo_operacao = 'INSERT' THEN tph.co_profissional END) AS profissionais_cadastrados,
	COUNT(          CASE WHEN tph.tipo_operacao = 'UPDATE' THEN tph.co_profissional END) AS profissionais_atualizados
	FROM tb_profissional_historico tph
	INNER JOIN tb_profissional tp ON tp.co_profissional = tph.co_profissional 
	INNER JOIN tb_profissional_vinculo tpv  ON tpv.co_profissional = tp.co_profissional 
	WHERE tph.source_app = 'GPE'
	GROUP BY co_rede
),
areas_conhecimento as (
    SELECT 
   	tac.co_instituicao AS co_rede,
    COUNT(tac.co_area_conhecimento) AS areas_conhec_cadastradas
    FROM tb_area_conhecimento tac
    GROUP BY co_rede
),
areas_conhec as (
    SELECT         
	tac.co_instituicao              AS co_rede,
    COUNT(tac.co_area_conhecimento) AS cadastros
    FROM tb_area_conhecimento tac
    GROUP BY co_rede
),
comp_curriculares as (
    SELECT 
    tcc.co_instituicao AS co_rede,
    COUNT(tcc.co_componente_curricular) AS comp_curriculares_cadastrados
    FROM tb_componente_curricular tcc
    WHERE tcc.co_instituicao IS NOT NULL
    GROUP BY co_rede
),
ativ_complementares as ( 
    SELECT 
    tac.co_instituicao  AS co_rede,
    COUNT(tac.co_atividade_complementar) AS ativ_complementares_cadastradas
    FROM tb_atividade_complementar tac
    WHERE tac.co_instituicao IS NOT NULL
    GROUP BY co_rede
),
matrizes_curric as (
    SELECT 
    tmc.co_instituicao  AS co_rede,
    COUNT(DISTINCT tmc.co_matriz_curricular) AS matrizes_curric_cadastradas
    FROM tb_matriz_curricular tmc
    GROUP BY co_rede
)
select 
r.*
, coalesce(a.acessos, 0) as  acessos
, coalesce(a.acessos_sec_adjunto_assistente, 0) as acessos_sec_adjunto_assistente 
, coalesce(a.acessos_coord_geral_assist_coord, 0) as  acessos_coord_geral_assist_coord
, coalesce(a.acessos_coord_geral_gestao_pessoas_assist_coord, 0) as  acessos_coord_geral_gestao_pessoas_assist_coord
, coalesce(e.escolas_cadastradas, 0) as  escolas_cadastradas
, coalesce(e.escolas_editadas, 0) as  escolas_editadas
, coalesce(p.profissionais_cadastrados, 0) as  profissionais_cadastrados
, coalesce(ac.areas_conhec_cadastradas, 0) as  areas_conhec_cadastradas
, coalesce(cc.comp_curriculares_cadastrados, 0) as  comp_curriculares_cadastrados
, coalesce(atv.ativ_complementares_cadastradas, 0) as ativ_complementares_cadastradas 
, coalesce(mc.matrizes_curric_cadastradas, 0) as matrizes_curric_cadastradas 
from redes r 
left join acessos a using (co_rede)
left join escolas e using (co_rede)
left join profissionais p using (co_rede)
left join areas_conhecimento ac using (co_rede)
left join comp_curriculares cc using (co_rede)
left join ativ_complementares atv using (co_rede)
left join matrizes_curric mc using (co_rede)
where r.co_rede NOT IN (0, 2802, 3296)