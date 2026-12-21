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
	, count(case when tf.co_funcao  in (10, 16) then hl.co_usuario end) as acessos_diretor_vice
	, count(case when tf.co_funcao in (12) then hl.co_usuario end) as acessos_sec_escolar
	, count(case when tf.co_funcao in (11) then hl.co_usuario end) as acessos_coord_pedagogico
    , count(case when tf.co_funcao in (1, 5, 8) then hl.co_usuario end) as acessos_docente
	, count(case when tf.co_funcao in (7) then hl.co_usuario end) as acessos_monitor
	FROM public.tb_historico_login_usuario hl
	INNER JOIN public.tb_profissional prof ON hl.co_usuario = prof.co_usuario 
	INNER JOIN public.tb_usuario usu ON usu.co_usuario = prof.co_usuario
	LEFT JOIN public.tb_profissional_vinculo vinc ON vinc.co_profissional = prof.co_profissional
	LEFT JOIN public.tb_funcao tf ON vinc.co_funcao_id = tf.co_funcao
	WHERE tf.co_funcao in (1, 5, 7, 8, 10, 11, 12, 16)
	group by co_rede
),
estudantes as ( 
  SELECT 
  tbe.co_instituicao as co_rede
  , COUNT(DISTINCT case when tmh.tipo_operacao = 'INSERT' then mat.co_estudante end) as estudantes_cadastrados
  , COUNT(DISTINCT case when tmh.tipo_operacao = 'UPDATE' then mat.co_estudante end) as estudantes_editados
  FROM tb_matricula_historico tmh 
  INNER JOIN tb_matricula mat ON tmh.co_escola = mat.co_escola
  INNER JOIN tb_escola tbe ON mat.co_escola = tbe.co_escola
  where tmh.source_app = 'GPE'
  GROUP BY co_rede
),
turmas as ( 
	select 
	te.co_instituicao as co_rede, 
	count(tt.co_turma) as turmas_cadastradas
	from tb_turma tt 
	inner join tb_escola te using (co_escola)
	group by co_rede
),
estudantes_enturmados as(
	select
	tbe.co_instituicao  as co_rede
	, COUNT(distinct case when ttm.co_turma_id is not null then mat.co_estudante end) as estudantes_enturmados
	from tb_turma_matricula ttm 
	inner join tb_matricula_historico tmh  on ttm.co_matricula_id = tmh.co_matricula
	inner join tb_matricula mat ON tmh.co_escola = mat.co_escola
	inner join tb_escola tbe ON mat.co_escola = tbe.co_escola
	group by co_rede
),
docentes_alocados as(
	select 
	te.co_instituicao as co_rede
	, count(distinct ttcp.co_professor) as docentes_alocados
	from tb_turma_componente_professor ttcp 
	inner join tb_turma tt on ttcp.co_turma_id = tt.co_turma 
	inner join tb_escola te using(co_escola)
	group by co_rede
),
quadro_horarios as (
	select 
	te.co_instituicao as co_rede
	, count(case when tqh.st_quadro_horario = 2 then tqh.co_quadro_horario end) as quadro_horario_definido
	, count(tqh.co_quadro_horario) as quadro_horario_criado
	, count(distinct co_turma) as turmas
	, round(cast(quadro_horario_criado as decimal(10,2)) / NULLIF(turmas, 0), 1) as quadro_horario_por_turma
	from tb_quadro_horario tqh 
	inner join tb_escola te using (co_escola)
	group by co_rede
),
frequencias as (
	select
	tbe.co_instituicao as co_rede
	, count(tfea.co_frequencia_estudante_aula) as frequencias_enviadas
	, count(case when DATEDIFF('second', tfea.dt_criacao, tfea.dt_atualizacao) > 1 then tfea.co_frequencia_estudante_aula end) as frequencias_editadas 
	, count(distinct tfea.co_matricula) as estudantes_com_frequencia_enviada
	, count(distinct case when DATEDIFF('second', tfea.dt_criacao, tfea.dt_atualizacao) > 1 then tfea.co_matricula end) as estudantes_com_frequencia_editada 	
	from tb_frequencia_estudante_aula tfea 
  	inner join tb_matricula mat using(co_matricula)  
  	inner join tb_escola tbe ON mat.co_escola = tbe.co_escola
  	group by co_rede
),
desempenhos as (
	select 
	te.co_instituicao as co_rede
	, count(tdd.co_diario_desempenho) as desempenhos_registrados
	from tb_diario_desempenho tdd 
	inner join tb_turma tt using(co_turma)
	inner join tb_escola te using (co_escola)
	group by co_rede
),
diario_classe as (
	select 
	te.co_instituicao as co_rede
	, count(tdcc.co_diario_classe_configuracao) as diario_classe_configurado
	from tb_diario_classe_configuracao tdcc 
	inner join tb_escola te on tdcc.co_escola_id = te.co_escola 
	group by co_rede
),
acessos_antigos AS(
select co_rede, count(*) AS acessos_antigos
from( 
	SELECT tc.co_instituicao as co_rede
    FROM tb_calendario tc 
    where tc.dt_criacao < '2025-12-22'
    union 
    select tmc.co_instituicao as co_rede
    from tb_matriz_curricular tmc 
    where tmc.dt_criacao < '2025-12-22'
    union 
    select cal.co_instituicao          AS co_rede
    FROM public.tb_calendario cal
    JOIN public.tb_calendario_evento evt 
    ON evt.co_calendario = cal.co_calendario
    WHERE evt.dt_atualizacao < '2025-12-22'
    union 
    select te.co_instituicao as co_rede
    from tb_escola te
    where DATEDIFF('second', te.dt_criacao, te.dt_atualizacao) > 1 and te.dt_atualizacao < '2025-12-22'
   )
group by 1
)
select 
r.* 
, coalesce(a.acessos, 0) + coalesce(aa.acessos_antigos,0) as acessos 
, coalesce(a.acessos_diretor_vice, 0) as acessos_diretor_vice
, coalesce(a.acessos_sec_escolar , 0) as acessos_sec_escolar
, coalesce(a.acessos_coord_pedagogico , 0) as acessos_coord_pedagogico
, coalesce(a.acessos_docente , 0) as acessos_docente
, coalesce(a.acessos_monitor , 0) as acessos_monitor
, coalesce(e.estudantes_editados , 0) as estudantes_editados
, coalesce(t.turmas_cadastradas , 0) as turmas_cadastradas
, coalesce(ee.estudantes_enturmados , 0) as estudantes_enturmados
, coalesce(da.docentes_alocados , 0) as docentes_alocados
, coalesce(qh.quadro_horario_definido , 0) as quadro_horario_definido
, coalesce(qh.quadro_horario_por_turma, 0) as quadro_horario_por_turma
, coalesce(f.estudantes_com_frequencia_enviada, 0) as estudantes_com_frequencia_enviada
, coalesce(f.estudantes_com_frequencia_editada, 0) as estudantes_com_frequencia_editada
, coalesce(d.desempenhos_registrados , 0) as desempenhos_registrados
, coalesce(dc.diario_classe_configurado , 0) as diario_classe_configurado
from redes r
left join acessos a using(co_rede)
left join estudantes e using(co_rede)
left join turmas t using(co_rede)
left join estudantes_enturmados ee using(co_rede)
left join quadro_horarios qh using(co_rede)
left join frequencias f using(co_rede)
left join desempenhos d using(co_rede)
left join diario_classe dc using(co_rede)
left join docentes_alocados da using(co_rede)
LEFT JOIN acessos_antigos aa using(co_rede)
where r.co_rede NOT IN (0, 2802, 3296)