WITH 
-- ============================================================
-- FATOS — agrupados por (co_rede, dia)
-- ============================================================
-- CALENDÁRIOS
fato_calendario AS (
    SELECT 
        tc.co_instituicao           AS co_rede,
        COUNT(tc.co_calendario)     AS cadastros
    FROM tb_calendario tc
    where tc.st_calendario  = 'publicado'
    GROUP BY co_rede
),
-- EVENTOS
fato_eventos AS (
    SELECT 
        cal.co_instituicao          AS co_rede,
        COUNT(DISTINCT CASE 
            WHEN DATEDIFF('second', evt.dt_criacao, evt.dt_atualizacao) > 1  -- ✅ Redshift: DATEDIFF
            THEN evt.co_calendario_evento 
        END)                        AS atualizados
    FROM public.tb_calendario cal
    JOIN public.tb_calendario_evento evt 
        ON evt.co_calendario = cal.co_calendario
    WHERE evt.dt_atualizacao IS NOT null and cal.st_calendario  = 'publicado'
    GROUP BY co_rede
),
-- ÁREAS DE CONHECIMENTO
fato_areas AS (
    SELECT 
        tac.co_instituicao              AS co_rede,
        COUNT(tac.co_area_conhecimento) AS cadastros
    FROM tb_area_conhecimento tac
    GROUP BY co_rede
),
-- COMPONENTES CURRICULARES
fato_componentes AS (
    SELECT 
        tcc.co_instituicao                  AS co_rede,
        COUNT(tcc.co_componente_curricular) AS cadastros
    FROM tb_componente_curricular tcc
    WHERE tcc.co_instituicao IS NOT NULL
    GROUP BY co_rede
),
-- ATIVIDADES COMPLEMENTARES
fato_ativ_complementares AS (
    SELECT 
      tac.co_instituicao                   AS co_rede,
        COUNT(tac.co_atividade_complementar) AS cadastros
    FROM tb_atividade_complementar tac
    WHERE tac.co_instituicao IS NOT NULL
    GROUP BY co_rede
),
-- MATRIZES CURRICULARES
fato_matrizes AS (
    SELECT 
        tmc.co_instituicao                       AS co_rede,
        COUNT(DISTINCT tmc.co_matriz_curricular) AS cadastros
    FROM tb_matriz_curricular tmc
    where tmc.st_situacao_matriz = 'publicada'
    GROUP BY co_rede
),
-- PROFISSIONAIS
fato_profissionais AS (
    SELECT 
        tpv.co_instituicao   AS co_rede,
        COUNT(DISTINCT CASE WHEN tph.tipo_operacao = 'INSERT' and tph.source_app = 'GPE' THEN tph.co_profissional END) AS profissionais_cadastrados_gpe,
        COUNT(          CASE WHEN tph.tipo_operacao = 'UPDATE' and tph.source_app = 'GPE'  THEN tph.co_profissional END) AS profissionais_atualizados_gpe,
        COUNT(DISTINCT CASE WHEN tph.tipo_operacao = 'INSERT' THEN tph.co_profissional END) AS profissionais_cadastrados_total,
        COUNT(          CASE WHEN tph.tipo_operacao = 'UPDATE' THEN tph.co_profissional END) AS profissionais_atualizados_total
    FROM tb_profissional_historico tph
    INNER JOIN tb_profissional tp 
        ON tp.co_profissional = tph.co_profissional 
    INNER JOIN tb_profissional_vinculo tpv 
        ON tpv.co_profissional = tp.co_profissional 
    GROUP BY co_rede
),
-- ESCOLAS — CADASTROS (data de criação)
fato_escolas_cadastros AS (
    SELECT 
        te.co_instituicao   AS co_rede,
        COUNT(CASE 
            WHEN te.co_escola_sgp IS NULL AND te.co_escola <> 0 
            THEN te.co_escola 
        END)                AS cadastros
    FROM tb_escola te
    GROUP BY co_rede
),
-- MATRICULAS E ESTUDANTES CADASTRADOS
fato_matriculas AS(
  SELECT 
  tbe.co_instituicao as co_rede,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'INSERT' and tmh.source_app = 'GPE' then mat.co_matricula end) as matriculas_cadastradas_gpe,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'UPDATE' and tmh.source_app = 'GPE' then mat.co_matricula end) as matriculas_editadas_gpe,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'INSERT' and tmh.source_app = 'GPE' then mat.co_estudante end) as estudantes_cadastrados_gpe,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'UPDATE' and tmh.source_app = 'GPE' then mat.co_estudante end) as estudantes_editados_gpe,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'INSERT' then mat.co_matricula end) as matriculas_cadastradas_total,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'UPDATE' then mat.co_matricula end) as matriculas_editadas_total,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'INSERT' then mat.co_estudante end) as estudantes_cadastrados_total,
  COUNT(DISTINCT case when tmh.tipo_operacao = 'UPDATE' then mat.co_estudante end) as estudantes_editados_total,
  COUNT(DISTINCT case when mat.co_etapa_ensino_item IN (1, 2, 3)  then mat.co_estudante end) as matriculas_ed_infantil,
  COUNT(DISTINCT case when mat.co_etapa_ensino_item IN (14, 15, 16, 17, 18, 4, 5, 6, 7) then mat.co_estudante  end) as matriculas_anos_iniciais,
  COUNT(DISTINCT case when mat.co_etapa_ensino_item IN (19, 20, 21, 41, 8, 9, 10, 11) then mat.co_estudante  end)  as matriculas_anos_finais,
  COUNT(DISTINCT case when mat.co_etapa_ensino_item BETWEEN 25 AND 38 then mat.co_estudante end) as matriculas_ensino_medio
  FROM tb_matricula_historico tmh 
  INNER JOIN tb_matricula mat ON mat.co_matricula = tmh.co_matricula 
  LEFT JOIN tb_etapa_ensino_item_relacao teer ON tmh.co_etapa_ensino_item = teer.co_etapa_ensino_item
  INNER JOIN tb_escola tbe ON mat.co_escola = tbe.co_escola
  GROUP BY tbe.co_instituicao 
),
-- ESCOLAS — ATUALIZAÇÕES (data de atualização)
fato_escolas_atualizacoes AS (
    SELECT 
        te.co_instituicao       AS co_rede,
        COUNT(CASE 
            WHEN DATEDIFF('second', te.dt_criacao, te.dt_atualizacao) > 1  -- ✅ Redshift: DATEDIFF
             AND te.co_escola_situacao = 1 
            THEN te.co_escola 
        END)                    AS atualizacoes
    FROM tb_escola te
    WHERE te.dt_atualizacao IS NOT NULL
    GROUP BY co_rede
),
fato_acessos AS(
	select 
	vinc.co_instituicao as co_rede
	, count(hl.*) as acessos
	, max(hl.last_login::date) as ultimo_acesso
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional prof ON hl.co_usuario = prof.co_usuario 
    INNER JOIN public.tb_usuario usu ON usu.co_usuario = prof.co_usuario
    LEFT JOIN public.tb_profissional_vinculo vinc ON vinc.co_profissional = prof.co_profissional
    LEFT JOIN public.tb_funcao tf ON vinc.co_funcao_id = tf.co_funcao
    group by co_rede
),
acessos_antigos AS(
select co_rede, count(*) AS acessos_antigos, max(dia::date) as ultimo_acesso_antigo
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
redes AS (
    SELECT 
    tbi.co_instituicao as co_rede,
    dep.no_dependencia_administrativa as dep_adm,
    tbi.co_instituicao_sgp as co_rede_sgp,
    no_instituicao as no_rede,
    uf.no_uf as uf,
    tbm.no_municipio as municipio
    FROM tb_instituicao tbi
    INNER JOIN tb_dependencia_administrativa dep on tbi.co_dependencia_administrativa = dep.co_dependencia_administrativa
    LEFT JOIN tb_endereco tbe on tbi.co_endereco = tbe.co_endereco
    LEFT JOIN tb_municipio tbm on tbe.co_municipio = tbm.co_municipio
    LEFT JOIN tb_uf uf ON tbm.co_uf = uf.co_uf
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
	, count(distinct ttm.co_turma_id) as turmas
	, round(cast(estudantes_enturmados as decimal(10,1)) / NULLIF(turmas, 0), 1) as estudantes_por_turma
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
	    tbe.co_instituicao AS co_rede
	    , count(tfea.co_frequencia_estudante_aula) AS frequencias_enviadas
	    , count(CASE WHEN DATEDIFF('second', tfea.dt_criacao, tfea.dt_atualizacao) > 1 THEN tfea.co_frequencia_estudante_aula END) AS frequencias_editadas
	    , count(DISTINCT CASE WHEN tfea.co_matricula IS NOT NULL THEN tfea.co_matricula END) AS estudantes_com_frequencia_enviada
	    , count(DISTINCT CASE WHEN DATEDIFF('second', tfea.dt_criacao, tfea.dt_atualizacao) > 1 THEN tfea.co_matricula END) AS estudantes_com_frequencia_editada
	    , round(CAST(frequencias_enviadas AS DECIMAL(10,2)) / NULLIF(estudantes_com_frequencia_enviada, 0), 1) AS media_frequencias_por_estudante
	    , count(DISTINCT CASE WHEN tfea.co_matricula IS NULL THEN mat.co_estudante END) AS estudantes_sem_frequencia
	from tb_matricula mat
	left join tb_frequencia_estudante_aula tfea using (co_matricula)
	inner join tb_escola tbe on mat.co_escola = tbe.co_escola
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
)
SELECT 
    s.*,
    COALESCE(fa.acessos,0) + coalesce(aa.acessos_antigos, 0) as acessos,
    COALESCE(fa.ultimo_acesso, ultimo_acesso_antigo) as ultimo_acesso,
    COALESCE(fc.cadastros,     0) AS calendarios_cadastrados,
    COALESCE(fev.atualizados,  0) AS eventos_editados,
    COALESCE(far.cadastros,     0) AS areas_conhec_cadastrados,
    COALESCE(ftc.cadastros,    0) AS componentes_cadastrados,
    COALESCE(fac.cadastros,    0) AS ativ_complement_cadastradas,
    COALESCE(fm.cadastros,     0) AS matrizes_cadastradas,
    COALESCE(fp.profissionais_cadastrados_gpe,     0) AS profissionais_cadastrados_gpe,
    COALESCE(fp.profissionais_atualizados_gpe,  0) AS profissionais_atualizados_gpe,
    COALESCE(fp.profissionais_cadastrados_total,     0) AS profissionais_cadastrados_total,
    COALESCE(fp.profissionais_atualizados_total,  0) AS profissionais_atualizados_total,
    COALESCE(fec.cadastros,    0) AS escolas_cadastradas,
    COALESCE(fea.atualizacoes, 0) AS escolas_atualizadas,
    COALESCE(fmat.estudantes_cadastrados_gpe, 0) as estudantes_cadastrados_gpe,
    COALESCE(fmat.estudantes_editados_gpe, 0) as estudantes_editados_gpe,
    COALESCE(fmat.matriculas_cadastradas_gpe, 0) as matriculas_cadastradas_gpe,
    COALESCE(fmat.matriculas_editadas_gpe, 0) as matriculas_editadas_gpe,
    COALESCE(fmat.estudantes_cadastrados_total, 0) as estudantes_cadastrados_total,
    COALESCE(fmat.estudantes_editados_total, 0) as estudantes_editados_total,
    COALESCE(fmat.matriculas_cadastradas_total, 0) as matriculas_cadastradas_total,
    COALESCE(fmat.matriculas_editadas_total, 0) as matriculas_editadas_total,
    COALESCE(fmat.matriculas_ed_infantil , 0) as matriculas_ed_infantil,
    COALESCE(fmat.matriculas_anos_iniciais , 0) as matriculas_anos_iniciais,
    COALESCE(fmat.matriculas_anos_finais , 0) as matriculas_anos_finais,
    COALESCE(fmat.matriculas_ensino_medio  , 0) as matriculas_ensino_medio, 
    COALESCE(t.turmas_cadastradas, 0) as turmas_cadastradas,
    COALESCE(ee.estudantes_enturmados,  0) as estudantes_enturmados,
    COALESCE(ee.estudantes_por_turma, 0) as estudantes_por_turma,
   	COALESCE(da.docentes_alocados , 0) as docentes_alocados,
    COALESCE(qh.quadro_horario_definido , 0) as quadros_horarios_definidos, 
    COALESCE(f.estudantes_com_frequencia_enviada , 0) as estudantes_com_frequencia_enviada, 
    COALESCE(f.estudantes_sem_frequencia, 0) as estudantes_sem_frequencia, 
    COALESCE(f.media_frequencias_por_estudante, 0) as media_frequencias_por_estudante,     
	COALESCE(d.desempenhos_registrados , 0) as desempenhos_registrados
FROM redes s
LEFT JOIN fato_calendario fc  using(co_rede) 
LEFT JOIN fato_eventos fev using(co_rede) 
LEFT JOIN fato_areas far  using(co_rede) 
LEFT JOIN fato_componentes ftc using(co_rede) 
LEFT JOIN fato_ativ_complementares fac using(co_rede) 
LEFT JOIN fato_matrizes fm using(co_rede) 
LEFT JOIN fato_profissionais fp using(co_rede) 
LEFT JOIN fato_escolas_cadastros fec using(co_rede) 
LEFT JOIN fato_escolas_atualizacoes fea using(co_rede) 
LEFT JOIN fato_matriculas fmat using(co_rede) 
LEFT JOIN fato_acessos fa using(co_rede) 
LEFT join turmas t using(co_rede)
LEFT join estudantes_enturmados ee using(co_rede)
LEFT join quadro_horarios qh using(co_rede)
LEFT join frequencias f using(co_rede)
LEFT join desempenhos d using(co_rede)
left join docentes_alocados da using(co_rede)
LEFT JOIN acessos_antigos aa using(co_rede)
WHERE s.co_rede is not null and s.co_rede NOT IN (0, 2802, 3296)