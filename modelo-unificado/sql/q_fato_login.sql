-- ============================================================
-- GPE | MODELO UNIFICADO | fato_login  v0.3  (21/12/2026: perfis 12 e 13, igual a q_fato_gpe v1.5)
-- Grão: login (id) × rede × grupo de acesso (cd_metrica). Só logins do log (desde 22/12/2025).
-- Para contar 1 acesso por CPF no total: DISTINCTCOUNT(id_login) no Power BI (ajuste 2 da coordenação).
--   • Por rede o número é o mesmo da fato_gpe (COUNT DISTINCT por rede).
--   • No total, o login de quem tem vínculo em várias redes conta 1 vez.
--   • Por função/perfil: o grupo vem do vínculo vigente no momento do login (mesma regra da fato_gpe).
-- fl_semana = login nos últimos 7 dias, incluindo hoje (v0.2). Mesmos CTEs de vínculo e janela de q_fato_gpe.sql v1.4: manter iguais.
-- ============================================================
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))))                   AS dt_ini_utc,
        CONVERT_TIMEZONE('America/Sao_Paulo', 'UTC', DATEADD(day, 1, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))) AS dt_fim_utc,
        '2025-12-22 03:00'::timestamp                                                                                                                AS dt_corte_log_utc   -- 22/12/2025 00:00 BRT; 1º login no log: 22/12/2025 09:19 BRT
    -- Semana fixa (UTC), p/ validar: substituir as duas primeiras por '2026-10-13 03:00'::timestamp AS dt_ini_utc, '2026-10-20 03:00'::timestamp AS dt_fim_utc
),
-- ------------------------------------------------------------
-- VÍNCULO VERSIONADO (SCD2 a partir de tb_profissional_vinculo_historico)
--   • 1 linha por estado do vínculo, válida em [dt_de, dt_ate).
--   • O histórico começa em 22/12/2025 sem foto inicial: a 1ª versão vale para trás até a criação do vínculo
--     (tb_profissional_vinculo.dt_criacao; sem a linha, INSERT → history_date, senão 1900).
--     v1.1 (26/10/2026): antes valia desde 1900, e logins anteriores à criação do vínculo eram atribuídos a ele.
--   • Linha DELETE encerra a versão anterior e não vira versão.
--   • Vínculos sem nenhum histórico (≈300) entram com o estado atual e validade infinita.
--   • Vínculo nunca muda de rede (validado 22/10/2026); muda função/perfil/escola.
-- ------------------------------------------------------------
vinculo_hist AS (
    SELECT
        h.co_profissional_vinculo, h.co_profissional, h.co_instituicao, h.co_funcao_id, h.co_perfil, h.tipo_operacao, h.history_date,
        ROW_NUMBER() OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id)  AS nu_versao,
        LEAD(h.history_date) OVER (PARTITION BY h.co_profissional_vinculo ORDER BY h.history_date, h.history_id) AS dt_proxima
    FROM public.tb_profissional_vinculo_historico h
),
vinculo_versoes AS (
    SELECT
        vh.co_profissional, vh.co_instituicao, vh.co_funcao_id, vh.co_perfil,
        CASE WHEN vh.nu_versao = 1
             THEN LEAST(COALESCE(pv.dt_criacao, CASE WHEN vh.tipo_operacao = 'INSERT' THEN vh.history_date ELSE '1900-01-01'::timestamp END), vh.history_date)
             ELSE vh.history_date END                                                       AS dt_de,
        COALESCE(vh.dt_proxima, '9999-12-31'::timestamp)                                   AS dt_ate
    FROM vinculo_hist vh
    LEFT JOIN public.tb_profissional_vinculo pv ON pv.co_profissional_vinculo = vh.co_profissional_vinculo
    WHERE vh.tipo_operacao <> 'DELETE'
    UNION ALL
    SELECT v.co_profissional, v.co_instituicao, v.co_funcao_id, v.co_perfil, COALESCE(v.dt_criacao, '1900-01-01'::timestamp), '9999-12-31'::timestamp
    FROM public.tb_profissional_vinculo v
    LEFT JOIN (SELECT DISTINCT co_profissional_vinculo FROM public.tb_profissional_vinculo_historico) x ON x.co_profissional_vinculo = v.co_profissional_vinculo
    WHERE x.co_profissional_vinculo IS NULL
),
-- login × versão de vínculo vigente no momento do login (1 login pode casar com N vínculos simultâneos)
login_versoes AS (
    SELECT hl.id, hl.last_login, vv.co_instituicao AS co_rede, vv.co_funcao_id, vv.co_perfil
    FROM public.tb_historico_login_usuario hl
    INNER JOIN public.tb_profissional pr ON pr.co_usuario      = hl.co_usuario
    INNER JOIN vinculo_versoes vv        ON vv.co_profissional = pr.co_profissional
                                        AND hl.last_login >= vv.dt_de
                                        AND hl.last_login <  vv.dt_ate
),
grupos_acesso AS (
    SELECT 'acessos_escola' AS cd_metrica, 'F' AS tp_codigo, 1 AS cd_codigo
    UNION ALL SELECT 'acessos_escola', 'F', 5
    UNION ALL SELECT 'acessos_escola', 'F', 7
    UNION ALL SELECT 'acessos_escola', 'F', 8
    UNION ALL SELECT 'acessos_escola', 'F', 10
    UNION ALL SELECT 'acessos_escola', 'F', 11
    UNION ALL SELECT 'acessos_escola', 'F', 12
    UNION ALL SELECT 'acessos_escola', 'F', 16
    UNION ALL SELECT 'acessos_diretor_vice', 'F', 10
    UNION ALL SELECT 'acessos_diretor_vice', 'F', 16
    UNION ALL SELECT 'acessos_coord_pedagogico', 'F', 11
    UNION ALL SELECT 'acessos_docente', 'F', 1
    UNION ALL SELECT 'acessos_docente', 'F', 5
    UNION ALL SELECT 'acessos_docente', 'F', 8
    UNION ALL SELECT 'acessos_sec_escolar', 'F', 12
    UNION ALL SELECT 'acessos_monitor', 'F', 7
    UNION ALL SELECT 'acessos_secretaria', 'P', 6
    UNION ALL SELECT 'acessos_secretaria', 'P', 7
    UNION ALL SELECT 'acessos_secretaria', 'P', 8
    UNION ALL SELECT 'acessos_secretaria', 'P', 9
    UNION ALL SELECT 'acessos_secretaria', 'P', 10
    UNION ALL SELECT 'acessos_secretaria', 'P', 11
    UNION ALL SELECT 'acessos_secretaria', 'P', 12
    UNION ALL SELECT 'acessos_secretaria', 'P', 13
    UNION ALL SELECT 'acessos_sec_adjunto_assistente', 'P', 6
    UNION ALL SELECT 'acessos_sec_adjunto_assistente', 'P', 7
    UNION ALL SELECT 'acessos_coord_geral_assist_coord', 'P', 8
    UNION ALL SELECT 'acessos_coord_geral_assist_coord', 'P', 9
    UNION ALL SELECT 'acessos_coord_gestao_pessoas_assist', 'P', 10
    UNION ALL SELECT 'acessos_coord_gestao_pessoas_assist', 'P', 11
    UNION ALL SELECT 'acessos_coord_administrativo_assist', 'P', 12
    UNION ALL SELECT 'acessos_coord_administrativo_assist', 'P', 13
),
login_grupos AS (
    SELECT lv.id, lv.last_login, lv.co_rede, 'acessos' AS cd_metrica
    FROM login_versoes lv
    UNION ALL
    SELECT lv.id, lv.last_login, lv.co_rede, g.cd_metrica
    FROM login_versoes lv
    INNER JOIN grupos_acesso g ON g.tp_codigo = 'F' AND g.cd_codigo = lv.co_funcao_id
    UNION ALL
    SELECT lv.id, lv.last_login, lv.co_rede, g.cd_metrica
    FROM login_versoes lv
    INNER JOIN grupos_acesso g ON g.tp_codigo = 'P' AND g.cd_codigo = lv.co_perfil
)
SELECT
    lg.id                                                                                                    AS id_login,
    lg.co_rede,
    lg.cd_metrica,
    MAX(CASE WHEN lg.last_login >= p.dt_ini_utc AND lg.last_login < p.dt_fim_utc THEN 1 ELSE 0 END)          AS fl_semana
FROM login_grupos lg
CROSS JOIN params p
WHERE lg.co_rede IS NOT NULL
GROUP BY 1, 2, 3
