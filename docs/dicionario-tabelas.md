<!-- GERADO por tools/gpe_repo.py. Não edite aqui. -->
# Dicionário de tabelas

Tabelas do modelo unificado, como estão em `powerbi/modelo-unificado/`. As regras de cada métrica estão no [dicionário de métricas](dicionario-metricas.md).

## `dim_ano_letivo`

Anos letivos com ≥10.000 matrículas + linha 0 (todos os anos). Segmentação: filtrar nu_ano_letivo > 0. v0.1 30/11/2026.

Consulta: [`powerquery/modelo-unificado/dim_ano_letivo.m`](../powerquery/modelo-unificado/dim_ano_letivo.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `nu_ano_letivo` | int64 |  |
| `no_ano_letivo` | string |  |
| `nu_matriculas` | int64 | oculta |

## `dim_escola`

1 linha por escola (todas, excluídas por flag). co_rede → dim_rede. v0.1 24/11/2026.

Consulta: [`powerquery/modelo-unificado/dim_escola.m`](../powerquery/modelo-unificado/dim_escola.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `co_escola` | int64 |  |
| `co_rede` | int64 |  |
| `no_escola` | string |  |
| `nu_inep` | string |  |
| `co_escola_situacao` | int64 |  |
| `no_escola_situacao` | string |  |
| `fl_escola_excluida` | int64 |  |
| `fl_em_atividade` | int64 |  |
| `ds_origem_cadastro` | string |  |

## `dim_grupo_acesso`

Perfis de secretaria (6 a 13, um a um + total) e grupos de função de escola usados em fato_rede_ano[cd_grupo]. v0.1 30/11/2026.

Consulta: [`powerquery/modelo-unificado/dim_grupo_acesso.m`](../powerquery/modelo-unificado/dim_grupo_acesso.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `cd_grupo` | string |  |
| `no_grupo` | string |  |
| `no_rotulo` | string |  |
| `no_plural` | string |  |
| `ds_nivel` | string |  |
| `nu_ordem` | int64 |  |
| `fl_individual` | int64 |  |

## `dim_metrica`

Consulta: [`powerquery/modelo-unificado/dim_metrica.m`](../powerquery/modelo-unificado/dim_metrica.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `cd_metrica` | string |  |
| `no_metrica` | string |  |
| `ds_grupo` | string |  |
| `ds_nivel` | string |  |
| `cd_grupo_maturidade` | string |  |
| `nu_ordem` | int64 |  |
| `no_exibicao` | string |  |
| `ds_origem` | string |  |
| `Grid Geral` | boolean |  |
| `Grid Escola` | boolean |  |
| `Grid Secretaria` | boolean |  |

## `dim_rede`

Consulta: [`powerquery/modelo-unificado/dim_rede.m`](../powerquery/modelo-unificado/dim_rede.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `co_rede` | int64 |  |
| `co_rede_sgp` | int64 |  |
| `no_rede` | string |  |
| `no_dependencia_adm` | string |  |
| `sg_uf` | string |  |
| `no_uf` | string |  |
| `co_ibge` | int64 |  |
| `no_municipio` | string |  |
| `fl_rede_excluida` | int64 |  |
| `fl_rede_teste` | int64 |  |
| `ds_classificacao_iu` | string |  |
| `ds_prioridade` | string |  |
| `ds_gpe_adesao` | string |  |
| `no_regiao` | string |  |
| `ds_status_termo` | string |  |
| `fl_adesao_gpe` | int64 |  |
| `co_ibge_chave` | int64 |  |
| `Grau de Maturidade` | DAX | calculada; G1–G7 a partir de dim_metrica[cd_grupo_maturidade]. G3 configurável marcando g1 nas métricas de acesso desejadas. |
| `Último Acesso` | DAX | calculada; Último login; se a rede nunca logou, último dia de acesso antigo (total). |
| `Nome Top 3` | DAX | calculada |
| `Acessou após migração SGP` | DAX | calculada |
| `Chave UF-Mun` | DAX | calculada |
| `porte_ibge` | string |  |

## `fato_escola`

co_escola × cd_metrica: acumulado, janelas móveis D-30/D-60/D-90, semanas com registro nos últimos 28 dias, última ocorrência. v0.1 24/11/2026.

Consulta: [`powerquery/modelo-unificado/fato_escola.m`](../powerquery/modelo-unificado/fato_escola.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `co_escola` | int64 |  |
| `cd_metrica` | string |  |
| `vl_acumulado` | int64 |  |
| `vl_d30` | int64 |  |
| `vl_d60` | int64 |  |
| `vl_d90` | int64 |  |
| `nu_semanas_d28` | int64 |  |
| `dt_ultima_ocorrencia` | dateTime |  |

## `fato_gpe`

Consulta: [`powerquery/modelo-unificado/fato_gpe.m`](../powerquery/modelo-unificado/fato_gpe.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `co_rede` | int64 |  |
| `cd_metrica` | string |  |
| `vl_acumulado` | int64 |  |
| `vl_semana` | int64 |  |
| `dt_primeira_ocorrencia` | dateTime |  |
| `dt_ultima_ocorrencia` | dateTime |  |
| `fl_nova_na_semana` | int64 |  |

## `fato_login` (oculta)

Login (id) × rede × grupo de acesso. Base do total de acessos por CPF (DISTINCTCOUNT). v0.1 27/10/2026.

Consulta: [`powerquery/modelo-unificado/fato_login.m`](../powerquery/modelo-unificado/fato_login.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `id_login` | int64 |  |
| `co_rede` | int64 |  |
| `cd_metrica` | string |  |
| `fl_semana` | int64 |  |

## `fato_movimentacao`

1 linha por movimentação de matrícula feita pela planilha de movimentação (UPDATE sem usuário em tb_matricula_historico, dentro da janela de processamento da planilha tipo 3). Etapa/escola da versão gravada; tipo = situação de destino. fl_semana = últimos 7 dias. v1.0 15/12/2026.

Consulta: [`powerquery/modelo-unificado/fato_movimentacao.m`](../powerquery/modelo-unificado/fato_movimentacao.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `co_movimentacao` | int64 | oculta |
| `co_rede` | int64 |  |
| `co_escola` | int64 |  |
| `co_matricula` | int64 |  |
| `nu_ano_letivo` | int64 |  |
| `co_situacao_matricula` | int64 |  |
| `no_situacao_matricula` | string |  |
| `nu_ordem_tipo` | int64 | oculta |
| `no_tipo_movimentacao` | string |  |
| `nu_ordem_etapa` | int64 | oculta |
| `no_grupo_etapa` | string |  |
| `dt_movimentacao` | dateTime |  |
| `fl_semana` | int64 |  |

## `fato_rede_ano`

co_rede × cd_metrica × cd_grupo × nu_ano_letivo (0 = todos): acumulado e janelas D-30/D-60/D-90. Perfis, docentes, frequência mono/poli, progressões da base cadastral. v0.1 30/11/2026.

Consulta: [`powerquery/modelo-unificado/fato_rede_ano.m`](../powerquery/modelo-unificado/fato_rede_ano.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `co_rede` | int64 |  |
| `cd_metrica` | string |  |
| `cd_grupo` | string |  |
| `nu_ano_letivo` | int64 |  |
| `vl_acumulado` | int64 |  |
| `vl_d30` | int64 |  |
| `vl_d60` | int64 |  |
| `vl_d90` | int64 |  |

## `q_param_extracao`

Consulta: [`powerquery/modelo-unificado/q_param_extracao.m`](../powerquery/modelo-unificado/q_param_extracao.m)

| Coluna | Tipo | Observação |
|---|---|---|
| `dt_semana_ini` | dateTime |  |
| `dt_semana_fim` | dateTime |  |
| `dt_extracao` | dateTime |  |

## Relacionamentos

Todos ativos, muitos para um, filtro em direção única (da dimensão para o fato).

| De (muitos) | Para (um) |
|---|---|
| `fato_gpe.co_rede` | `dim_rede.co_rede` |
| `fato_gpe.cd_metrica` | `dim_metrica.cd_metrica` |
| `fato_login.co_rede` | `dim_rede.co_rede` |
| `fato_login.cd_metrica` | `dim_metrica.cd_metrica` |
| `dim_escola.co_rede` | `dim_rede.co_rede` |
| `fato_escola.co_escola` | `dim_escola.co_escola` |
| `fato_rede_ano.co_rede` | `dim_rede.co_rede` |
| `fato_rede_ano.nu_ano_letivo` | `dim_ano_letivo.nu_ano_letivo` |
| `fato_rede_ano.cd_grupo` | `dim_grupo_acesso.cd_grupo` |
| `fato_movimentacao.co_rede` | `dim_rede.co_rede` |
