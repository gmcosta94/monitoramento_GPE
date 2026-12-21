# SQL

| Pasta | Conteúdo |
|---|---|
| `modelo/` | Consultas do modelo unificado. Geradas a partir do `.pbip`, idênticas às que rodam na atualização |
| `relatorios/` | Consultas que restaram nos relatórios. Nenhum visual as usa ([pendência D2](../docs/pendencias.md)) |
| `legado/` | Consultas dos painéis antigos, como estavam em 19/10/2026. **Têm erros conhecidos** ([lista](../docs/historico/migracao-outubro-2026.md)): não reutilize |

Todas rodam conectadas ao banco `gpe`, só com SELECT. Para testar uma semana fixa, há uma linha comentada no CTE `params` do `q_fato_gpe.sql`.

| Consulta | Alimenta |
|---|---|
| `q_dim_rede.sql` | `dim_rede`, com as planilhas PAAR e Gestao_Prog-GPE cruzadas no M |
| `q_dim_escola.sql` | `dim_escola` |
| `q_dim_ano_letivo.sql` | `dim_ano_letivo` |
| `q_fato_gpe.sql` + `q_fato_integracao.sql` + `q_fato_gpe_movimentacao.sql` | `fato_gpe` (empilhadas no M) |
| `q_fato_login.sql` | `fato_login` |
| `q_fato_escola.sql` | `fato_escola` |
| `q_fato_rede_ano.sql` | `fato_rede_ano` |
| `q_fato_movimentacao.sql` | `fato_movimentacao` |
| `q_param_extracao.sql` | `q_param_extracao` |

`dim_metrica` e `dim_grupo_acesso` não têm SQL: são listas fixas em M, em [`powerquery/modelo-unificado/`](../powerquery/modelo-unificado/).
