-- ============================================================
-- GPE | MODELO UNIFICADO | fato_rede_ano  v0.1 (30/11/2026)
-- Grão: co_rede × cd_metrica × cd_grupo × nu_ano_letivo. Formato longo.
--   nu_ano_letivo = 0 → todos os anos (inclui anos residuais); > 0 → só anos com ≥ 10.000 matrículas (anos_validos).
--   Métricas que não dependem de ano (escolas, profissionais, docentes, acessos) só têm a linha 0.
--   cd_grupo = perfil de secretaria / função de escola nas métricas de acesso e cadastro por grupo; '-' nas demais.
-- Colunas de janela (móveis até a referência = amanhã 00:00 BRT, igual a q_fato_gpe e q_fato_escola):
--   vl_d30 = [ref − 30d, ref) · vl_d60 = [ref − 60d, ref − 30d) · vl_d90 = [ref − 90d, ref − 60d)
--   Contagens de EVENTO ou de 1ª ocorrência (matrículas, estudantes novos, escolas, profissionais, frequências, logins):
--     progressão de 90 dias = d30 + d60 + d90.
--   Contagens de ENTIDADE COM ATIVIDADE na janela (profissionais com acesso, docentes com registro):
--     cada coluna é independente; não somar as janelas.
-- Exclusões: igual ao q_fato_gpe (registro ativo no caminho; rede/escola excluída por flag na dim).
-- ============================================================
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_ref_utc
),
j AS (
    SELECT
        dt_ref_utc,
        DATEADD(day, -30, dt_ref_utc) AS dt_d30,
        DATEADD(day, -60, dt_ref_utc) AS dt_d60,
        DATEADD(day, -90, dt_ref_utc) AS dt_d90
    FROM params
),
anos_validos AS (
    SELECT nu_ano_letivo
    FROM public.tb_matricula
    WHERE fl_excluido = 'false'
      AND nu_ano_letivo > 0
    GROUP BY 1
    HAVING COUNT(*) >= 10000
),
vinculo_hist AS (
    SELECT
        h.co_profissional_vinculo, h.co_profissional, h.co_instituicao, h.co_funcao_id, h.co_perfil, h.tipo_operacao, h.history_date,
        ROW_NUMBER() OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id) AS nu_versao,
        LEAD(h.history_date) OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id) AS dt_proxima
    FROM public.tb_profissional_vinculo_historico h
),
vinculo_versoes AS (
    SELECT
        vh.co_profissional, vh.co_instituicao, vh.co_funcao_id, vh.co_perfil,
        CASE WHEN vh.nu_versao = 1
             THEN LEAST(COALESCE(pv.dt_criacao, CASE WHEN vh.tipo_operacao = 'INSERT' THEN vh.history_date ELSE '1900-01-01'::timestamp END), vh.history_date)
             ELSE vh.history_date END AS dt_de,
        COALESCE(vh.dt_proxima, '9999-12-31'::timestamp) AS dt_ate
    FROM vinculo_hist vh
    LEFT JOIN public.tb_profissional_vinculo pv ON pv.co_profissional_vinculo = vh.co_profissional_vinculo
    WHERE vh.tipo_operacao <> 'DELETE'
    UNION ALL
    SELECT v.co_profissional, v.co_instituicao, v.co_funcao_id, v.co_perfil, COALESCE(v.dt_criacao, '1900-01-01'::timestamp), '9999-12-31'::timestamp
    FROM public.tb_profissional_vinculo v
    LEFT JOIN (SELECT DISTINCT co_profissional_vinculo FROM public.tb_profissional_vinculo_historico) x ON x.co_profissional_vinculo = v.co_profissional_vinculo
    WHERE x.co_profissional_vinculo IS NULL
),
grupos AS (
    SELECT 'sec_06_secretario_adjunto' AS cd_grupo, 'P' AS tp_codigo, 6 AS cd_codigo
    UNION ALL SELECT 'sec_07_assistente_secretario', 'P', 7
    UNION ALL SELECT 'sec_08_coord_pedagogico', 'P', 8
    UNION ALL SELECT 'sec_09_assist_coord_pedagogica', 'P', 9
    UNION ALL SELECT 'sec_10_coord_gestao_pessoas', 'P', 10
    UNION ALL SELECT 'sec_11_assist_gestao_pessoas', 'P', 11
    UNION ALL SELECT 'sec_12_coord_administrativo', 'P', 12
    UNION ALL SELECT 'sec_13_assist_coord_administrativa', 'P', 13
    UNION ALL SELECT 'sec_total', 'P', 6
    UNION ALL SELECT 'sec_total', 'P', 7
    UNION ALL SELECT 'sec_total', 'P', 8
    UNION ALL SELECT 'sec_total', 'P', 9
    UNION ALL SELECT 'sec_total', 'P', 10
    UNION ALL SELECT 'sec_total', 'P', 11
    UNION ALL SELECT 'sec_total', 'P', 12
    UNION ALL SELECT 'sec_total', 'P', 13
    UNION ALL SELECT 'esc_diretor_vice', 'F', 10
    UNION ALL SELECT 'esc_diretor_vice', 'F', 16
    UNION ALL SELECT 'esc_docente', 'F', 1
    UNION ALL SELECT 'esc_docente', 'F', 5
    UNION ALL SELECT 'esc_docente', 'F', 8
    UNION ALL SELECT 'esc_sec_escolar', 'F', 12
    UNION ALL SELECT 'esc_monitor', 'F', 7
    UNION ALL SELECT 'esc_coord_pedagogico', 'F', 11
),
login_grupo AS (
    SELECT DISTINCT vv.co_instituicao AS co_rede, g.cd_grupo, hl.id, hl.last_login, vv.co_profissional
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional pr ON pr.co_usuario = hl.co_usuario
    INNER JOIN vinculo_versoes vv ON vv.co_profissional = pr.co_profissional
                                        AND hl.last_login >= vv.dt_de
                                        AND hl.last_login < vv.dt_ate
    INNER JOIN grupos g ON (g.tp_codigo = 'P' AND g.cd_codigo = vv.co_perfil)
                        OR (g.tp_codigo = 'F' AND g.cd_codigo = vv.co_funcao_id)
),
m_grupos AS (
    SELECT lg.co_rede, 'acessos' AS cd_metrica, lg.cd_grupo,
        COUNT(DISTINCT lg.id) AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN lg.last_login >= j.dt_d30 AND lg.last_login < j.dt_ref_utc THEN lg.id END) AS vl_d30,
        COUNT(DISTINCT CASE WHEN lg.last_login >= j.dt_d60 AND lg.last_login < j.dt_d30 THEN lg.id END) AS vl_d60,
        COUNT(DISTINCT CASE WHEN lg.last_login >= j.dt_d90 AND lg.last_login < j.dt_d60 THEN lg.id END) AS vl_d90
    FROM login_grupo lg CROSS JOIN j
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT lg.co_rede, 'profissionais_com_acesso', lg.cd_grupo,
        COUNT(DISTINCT lg.co_profissional),
        COUNT(DISTINCT CASE WHEN lg.last_login >= j.dt_d30 AND lg.last_login < j.dt_ref_utc THEN lg.co_profissional END),
        COUNT(DISTINCT CASE WHEN lg.last_login >= j.dt_d60 AND lg.last_login < j.dt_d30 THEN lg.co_profissional END),
        COUNT(DISTINCT CASE WHEN lg.last_login >= j.dt_d90 AND lg.last_login < j.dt_d60 THEN lg.co_profissional END)
    FROM login_grupo lg CROSS JOIN j
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT v.co_instituicao, 'profissionais_cadastrados', g.cd_grupo,
        COUNT(DISTINCT v.co_profissional), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM public.tb_profissional_vinculo v
    INNER JOIN grupos g ON (g.tp_codigo = 'P' AND g.cd_codigo = v.co_perfil)
                        OR (g.tp_codigo = 'F' AND g.cd_codigo = v.co_funcao_id)
    WHERE v.fl_excluido = 'false'
    GROUP BY 1, 2, 3
),
docente_universo AS (
    SELECT DISTINCT v.co_instituicao AS co_rede, v.co_profissional
    FROM public.tb_profissional_vinculo v
    WHERE v.fl_excluido = 'false'
      AND v.co_funcao_id IN (1, 5, 8)
),
docente_frequencia AS (
    SELECT te.co_instituicao AS co_rede, da.co_profissional, tfea.dt_criacao
    FROM public.tb_frequencia_estudante_aula tfea
    INNER JOIN public.tb_matricula mat ON mat.co_matricula = tfea.co_matricula AND mat.fl_excluido = 'false'
    INNER JOIN public.tb_diario_aula da ON da.co_diario_aula = tfea.co_diario_aula
    INNER JOIN public.tb_escola te ON te.co_escola = mat.co_escola
    WHERE tfea.fl_excluido = 'false'
),
docente_desempenho AS (
    SELECT tt.co_escola, te.co_instituicao AS co_rede, v.co_profissional, edi.dt_criacao
    FROM public.tb_estudante_desempenho_item edi
    INNER JOIN public.tb_estudante_desempenho ed ON ed.co_estudante_desempenho = edi.co_estudante_desempenho AND ed.fl_excluido = 'false'
    INNER JOIN public.tb_diario_desempenho dd ON dd.co_diario_desempenho = ed.co_diario_desempenho AND dd.fl_excluido = 'false'
    INNER JOIN public.tb_turma tt ON tt.co_turma = dd.co_turma AND tt.fl_excluido = 'false'
    INNER JOIN public.tb_escola te ON te.co_escola = tt.co_escola
    INNER JOIN public.tb_turma_componente_professor tcp ON tcp.co_turma_id = dd.co_turma
                                                       AND tcp.co_componente_curricular = dd.co_componente_curricular
                                                       AND tcp.fl_excluido = 'false'
    INNER JOIN public.tb_profissional_vinculo v ON v.co_profissional_vinculo = tcp.co_professor
    WHERE edi.fl_excluido = 'false'
      AND (edi.nu_nota IS NOT NULL OR edi.conceito IS NOT NULL OR edi.ds_diagnostico IS NOT NULL OR edi.co_sistema_avaliacao_opcoes_id IS NOT NULL)
),
m_docentes AS (
    SELECT du.co_rede, 'docentes_cadastrados' AS cd_metrica, '-' AS cd_grupo,
        COUNT(DISTINCT du.co_profissional) AS vl_acumulado, NULL::BIGINT AS vl_d30, NULL::BIGINT AS vl_d60, NULL::BIGINT AS vl_d90
    FROM docente_universo du
    GROUP BY 1
    UNION ALL
    SELECT df.co_rede, 'docentes_com_frequencia', '-',
        COUNT(DISTINCT df.co_profissional),
        COUNT(DISTINCT CASE WHEN df.dt_criacao >= j.dt_d30 AND df.dt_criacao < j.dt_ref_utc THEN df.co_profissional END),
        COUNT(DISTINCT CASE WHEN df.dt_criacao >= j.dt_d60 AND df.dt_criacao < j.dt_d30 THEN df.co_profissional END),
        COUNT(DISTINCT CASE WHEN df.dt_criacao >= j.dt_d90 AND df.dt_criacao < j.dt_d60 THEN df.co_profissional END)
    FROM docente_frequencia df
    INNER JOIN docente_universo du ON du.co_rede = df.co_rede AND du.co_profissional = df.co_profissional
    CROSS JOIN j
    GROUP BY 1
    UNION ALL
    SELECT dd.co_rede, 'docentes_com_desempenho', '-',
        COUNT(DISTINCT dd.co_profissional),
        COUNT(DISTINCT CASE WHEN dd.dt_criacao >= j.dt_d30 AND dd.dt_criacao < j.dt_ref_utc THEN dd.co_profissional END),
        COUNT(DISTINCT CASE WHEN dd.dt_criacao >= j.dt_d60 AND dd.dt_criacao < j.dt_d30 THEN dd.co_profissional END),
        COUNT(DISTINCT CASE WHEN dd.dt_criacao >= j.dt_d90 AND dd.dt_criacao < j.dt_d60 THEN dd.co_profissional END)
    FROM docente_desempenho dd
    INNER JOIN docente_universo du ON du.co_rede = dd.co_rede AND du.co_profissional = dd.co_profissional
    CROSS JOIN j
    GROUP BY 1
),
profissional_insert AS (
    SELECT h.co_profissional, MIN(h.history_date) AS dt_insert
    FROM public.tb_profissional_historico h
    WHERE h.tipo_operacao = 'INSERT'
    GROUP BY 1
),
m_cadastro AS (
    SELECT te.co_instituicao AS co_rede, 'escolas_cadastradas_total' AS cd_metrica, '-' AS cd_grupo,
        COUNT(DISTINCT te.co_escola) AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN te.dt_criacao >= j.dt_d30 AND te.dt_criacao < j.dt_ref_utc THEN te.co_escola END) AS vl_d30,
        COUNT(DISTINCT CASE WHEN te.dt_criacao >= j.dt_d60 AND te.dt_criacao < j.dt_d30 THEN te.co_escola END) AS vl_d60,
        COUNT(DISTINCT CASE WHEN te.dt_criacao >= j.dt_d90 AND te.dt_criacao < j.dt_d60 THEN te.co_escola END) AS vl_d90
    FROM public.tb_escola te CROSS JOIN j
    WHERE te.fl_excluido = 'false' AND te.co_escola <> 0
    GROUP BY 1
    UNION ALL
    SELECT pr.co_rede, 'profissionais_cadastrados_total', '-',
        COUNT(DISTINCT pi.co_profissional),
        COUNT(DISTINCT CASE WHEN pi.dt_insert >= j.dt_d30 AND pi.dt_insert < j.dt_ref_utc THEN pi.co_profissional END),
        COUNT(DISTINCT CASE WHEN pi.dt_insert >= j.dt_d60 AND pi.dt_insert < j.dt_d30 THEN pi.co_profissional END),
        COUNT(DISTINCT CASE WHEN pi.dt_insert >= j.dt_d90 AND pi.dt_insert < j.dt_d60 THEN pi.co_profissional END)
    FROM profissional_insert pi
    INNER JOIN (SELECT DISTINCT co_profissional, co_instituicao AS co_rede FROM vinculo_versoes) pr ON pr.co_profissional = pi.co_profissional
    CROSS JOIN j
    GROUP BY 1
),
matricula_hist AS (
    SELECT h.co_matricula, MIN(CASE WHEN h.tipo_operacao = 'INSERT' THEN h.history_date END) AS dt_insert
    FROM public.tb_matricula_historico h
    GROUP BY 1
),
matricula_base AS (
    SELECT
        m.co_matricula, m.co_estudante, te.co_instituicao AS co_rede, mh.dt_insert,
        CASE WHEN av.nu_ano_letivo IS NOT NULL THEN m.nu_ano_letivo END AS nu_ano_valido,
        CASE
            WHEN m.co_etapa_ensino_item IN (1, 2, 3) THEN 'matriculas_educacao_infantil'
            WHEN m.co_etapa_ensino_item IN (4, 5, 6, 7, 14, 15, 16, 17, 18) THEN 'matriculas_ef_anos_iniciais'
            WHEN m.co_etapa_ensino_item IN (8, 9, 10, 11, 19, 20, 21, 41) THEN 'matriculas_ef_anos_finais'
        END AS cd_etapa
    FROM public.tb_matricula m
    INNER JOIN public.tb_escola te ON te.co_escola = m.co_escola
    LEFT JOIN matricula_hist mh ON mh.co_matricula = m.co_matricula
    LEFT JOIN anos_validos av ON av.nu_ano_letivo = m.nu_ano_letivo
    WHERE m.fl_excluido = 'false'
),
matricula AS (
    SELECT co_matricula, co_estudante, co_rede, dt_insert, cd_etapa, 0 AS nu_ano_letivo FROM matricula_base
    UNION ALL
    SELECT co_matricula, co_estudante, co_rede, dt_insert, cd_etapa, nu_ano_valido FROM matricula_base WHERE nu_ano_valido IS NOT NULL
),
estudante_ano AS (
    SELECT co_rede, nu_ano_letivo, co_estudante, MIN(dt_insert) AS dt_insert
    FROM matricula
    WHERE dt_insert IS NOT NULL
    GROUP BY 1, 2, 3
),
m_matricula AS (
    SELECT mt.co_rede, 'matriculas_ativas' AS cd_metrica, mt.nu_ano_letivo,
        COUNT(DISTINCT mt.co_matricula) AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= j.dt_d30 AND mt.dt_insert < j.dt_ref_utc THEN mt.co_matricula END) AS vl_d30,
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= j.dt_d60 AND mt.dt_insert < j.dt_d30 THEN mt.co_matricula END) AS vl_d60,
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= j.dt_d90 AND mt.dt_insert < j.dt_d60 THEN mt.co_matricula END) AS vl_d90
    FROM matricula mt CROSS JOIN j
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT mt.co_rede, mt.cd_etapa, mt.nu_ano_letivo,
        COUNT(DISTINCT mt.co_matricula),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= j.dt_d30 AND mt.dt_insert < j.dt_ref_utc THEN mt.co_matricula END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= j.dt_d60 AND mt.dt_insert < j.dt_d30 THEN mt.co_matricula END),
        COUNT(DISTINCT CASE WHEN mt.dt_insert >= j.dt_d90 AND mt.dt_insert < j.dt_d60 THEN mt.co_matricula END)
    FROM matricula mt CROSS JOIN j
    WHERE mt.cd_etapa IS NOT NULL
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT ea.co_rede, 'estudantes_cadastrados_total', ea.nu_ano_letivo,
        COUNT(DISTINCT ea.co_estudante),
        COUNT(DISTINCT CASE WHEN ea.dt_insert >= j.dt_d30 AND ea.dt_insert < j.dt_ref_utc THEN ea.co_estudante END),
        COUNT(DISTINCT CASE WHEN ea.dt_insert >= j.dt_d60 AND ea.dt_insert < j.dt_d30 THEN ea.co_estudante END),
        COUNT(DISTINCT CASE WHEN ea.dt_insert >= j.dt_d90 AND ea.dt_insert < j.dt_d60 THEN ea.co_estudante END)
    FROM estudante_ano ea CROSS JOIN j
    GROUP BY 1, 2, 3
),
frequencia_base AS (
    SELECT
        mt.co_rede, mt.nu_ano_letivo, mt.co_matricula, mt.co_estudante,
        tfea.co_frequencia_estudante_aula, tfea.dt_criacao,
        CASE WHEN tt.st_docente_polivalente = 'false' THEN 'mono' ELSE 'poli' END AS tp_docencia,
        COALESCE(CASE WHEN da.dt_aula BETWEEN '2020-01-01' AND '2030-12-31' THEN da.dt_aula END,
                 CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', tfea.dt_criacao)::date) AS dt_dia
    FROM public.tb_frequencia_estudante_aula tfea
    INNER JOIN matricula mt ON mt.co_matricula = tfea.co_matricula
    INNER JOIN public.tb_diario_aula da ON da.co_diario_aula = tfea.co_diario_aula
    INNER JOIN public.tb_turma tt ON tt.co_turma = da.co_turma
    WHERE tfea.fl_excluido = 'false'
),
dias_matricula AS (
    SELECT co_rede, nu_ano_letivo, co_matricula, COUNT(DISTINCT dt_dia) AS nu_dias
    FROM frequencia_base
    GROUP BY 1, 2, 3
),
m_frequencia AS (
    SELECT fb.co_rede, 'frequencias_enviadas' AS cd_metrica, fb.nu_ano_letivo,
        COUNT(DISTINCT fb.co_frequencia_estudante_aula) AS vl_acumulado,
        COUNT(DISTINCT CASE WHEN fb.dt_criacao >= j.dt_d30 AND fb.dt_criacao < j.dt_ref_utc THEN fb.co_frequencia_estudante_aula END) AS vl_d30,
        COUNT(DISTINCT CASE WHEN fb.dt_criacao >= j.dt_d60 AND fb.dt_criacao < j.dt_d30 THEN fb.co_frequencia_estudante_aula END) AS vl_d60,
        COUNT(DISTINCT CASE WHEN fb.dt_criacao >= j.dt_d90 AND fb.dt_criacao < j.dt_d60 THEN fb.co_frequencia_estudante_aula END) AS vl_d90
    FROM frequencia_base fb CROSS JOIN j
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT fb.co_rede, CASE WHEN fb.tp_docencia = 'mono' THEN 'frequencias_monovalentes' ELSE 'frequencias_polivalentes' END, fb.nu_ano_letivo,
        COUNT(DISTINCT fb.co_frequencia_estudante_aula), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM frequencia_base fb
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT fb.co_rede, 'matriculas_com_frequencia_enviada', fb.nu_ano_letivo,
        COUNT(DISTINCT fb.co_matricula), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM frequencia_base fb
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT fb.co_rede, 'matriculas_com_frequencia_mono', fb.nu_ano_letivo,
        COUNT(DISTINCT fb.co_matricula), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM frequencia_base fb
    WHERE fb.tp_docencia = 'mono'
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT fb.co_rede, 'estudantes_com_frequencia_enviada', fb.nu_ano_letivo,
        COUNT(DISTINCT fb.co_estudante), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM frequencia_base fb
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT dm.co_rede, 'soma_dias_frequencia_matricula', dm.nu_ano_letivo,
        SUM(dm.nu_dias), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM dias_matricula dm
    GROUP BY 1, 2, 3
),
m_outros AS (
    SELECT mt.co_rede, 'estudantes_com_desempenho_lancado' AS cd_metrica, mt.nu_ano_letivo,
        COUNT(DISTINCT mt.co_estudante) AS vl_acumulado, NULL::BIGINT AS vl_d30, NULL::BIGINT AS vl_d60, NULL::BIGINT AS vl_d90
    FROM public.tb_estudante_desempenho_item edi
    INNER JOIN public.tb_estudante_desempenho ed ON ed.co_estudante_desempenho = edi.co_estudante_desempenho AND ed.fl_excluido = 'false'
    INNER JOIN public.tb_diario_desempenho dd ON dd.co_diario_desempenho = ed.co_diario_desempenho AND dd.fl_excluido = 'false'
    INNER JOIN public.tb_turma tt ON tt.co_turma = dd.co_turma AND tt.fl_excluido = 'false'
    INNER JOIN matricula mt ON mt.co_matricula = ed.co_matricula
    WHERE edi.fl_excluido = 'false'
      AND (edi.nu_nota IS NOT NULL OR edi.conceito IS NOT NULL OR edi.ds_diagnostico IS NOT NULL OR edi.co_sistema_avaliacao_opcoes_id IS NOT NULL)
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT mt.co_rede, 'estudantes_enturmados', mt.nu_ano_letivo,
        COUNT(DISTINCT mt.co_estudante), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM public.tb_turma_matricula ttm
    INNER JOIN matricula mt ON mt.co_matricula = ttm.co_matricula_id
    INNER JOIN public.tb_turma tt ON tt.co_turma = ttm.co_turma_id AND tt.fl_excluido = 'false'
    WHERE ttm.fl_excluido = 'false'
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT mt.co_rede, 'turmas_com_enturmados', mt.nu_ano_letivo,
        COUNT(DISTINCT ttm.co_turma_id), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM public.tb_turma_matricula ttm
    INNER JOIN matricula mt ON mt.co_matricula = ttm.co_matricula_id
    INNER JOIN public.tb_turma tt ON tt.co_turma = ttm.co_turma_id AND tt.fl_excluido = 'false'
    WHERE ttm.fl_excluido = 'false'
    GROUP BY 1, 2, 3
    UNION ALL
    SELECT tc.co_instituicao, 'calendarios_publicados', 0,
        COUNT(DISTINCT tc.co_calendario), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM public.tb_calendario tc
    WHERE tc.st_calendario = 'publicado' AND tc.fl_excluido = 'false'
    GROUP BY 1
    UNION ALL
    SELECT tc.co_instituicao, 'calendarios_publicados', tc.nu_ano,
        COUNT(DISTINCT tc.co_calendario), NULL::BIGINT, NULL::BIGINT, NULL::BIGINT
    FROM public.tb_calendario tc
    INNER JOIN anos_validos av ON av.nu_ano_letivo = tc.nu_ano
    WHERE tc.st_calendario = 'publicado' AND tc.fl_excluido = 'false'
    GROUP BY 1, 2, 3
),
fato AS (
    SELECT co_rede, cd_metrica, cd_grupo, 0 AS nu_ano_letivo, vl_acumulado, vl_d30, vl_d60, vl_d90 FROM m_grupos
    UNION ALL SELECT co_rede, cd_metrica, cd_grupo, 0, vl_acumulado, vl_d30, vl_d60, vl_d90 FROM m_docentes
    UNION ALL SELECT co_rede, cd_metrica, cd_grupo, 0, vl_acumulado, vl_d30, vl_d60, vl_d90 FROM m_cadastro
    UNION ALL SELECT co_rede, cd_metrica, '-', nu_ano_letivo, vl_acumulado, vl_d30, vl_d60, vl_d90 FROM m_matricula
    UNION ALL SELECT co_rede, cd_metrica, '-', nu_ano_letivo, vl_acumulado, vl_d30, vl_d60, vl_d90 FROM m_frequencia
    UNION ALL SELECT co_rede, cd_metrica, '-', nu_ano_letivo, vl_acumulado, vl_d30, vl_d60, vl_d90 FROM m_outros
)
SELECT co_rede, cd_metrica, cd_grupo, nu_ano_letivo, vl_acumulado, vl_d30, vl_d60, vl_d90
FROM fato
WHERE co_rede IS NOT NULL
  AND vl_acumulado > 0
