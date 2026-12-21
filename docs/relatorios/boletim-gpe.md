# Boletim GPE

Visão nacional do uso do GPE: acumulado desde o início e avanço dos últimos 7 dias. O uso principal é a exportação em PDF, por isso a página é compacta.

| Item | Valor |
|---|---|
| Arquivo em uso | `[GPE] Boletim GPE.pbip`, com as pastas `[GPE] Boletim GPE - Backup.*` ([pendência D1](../pendencias.md)) |
| Página | "Boletim", 1280 × 2057, mais duas páginas de dica (350 × 200) ocultas |
| Fundo | [`boletim_gpe.svg`](../../assets/fundos/boletim_gpe.svg) |
| Medidas locais | [`medidas_boletim.dax`](../../dax/boletim-gpe/medidas_boletim.dax) |
| Filtros da página | `dim_rede[fl_adesao_gpe] = 1` e `dim_rede[fl_rede_teste] = 0` |
| Segmentação | Termo de adesão (`dim_rede[ds_status_termo]`), salva sem seleção |

A métrica de cada visual é escolhida por um filtro em `dim_metrica`. As medidas são quase sempre as mesmas.

## Acessos

| Elemento | Medida | Métrica |
|---|---|---|
| Data de referência | `[Data Atualização]` | — |
| Total de acessos | `[Valor Acumulado]` | `acessos` |
| "N a nível escola" | `[Texto Nível Escola]` | `acessos_escola` |
| Quatro cards por função | `[Valor Acumulado]` e `[Texto Acessos Card]` | `acessos_escola`, `acessos_diretor_vice`, `acessos_sec_escolar`, `acessos_docente` |
| "+N" da semana | `[Texto Semana]` | a do card |
| "+N novas redes" | `[Texto Novas Redes]` | a do card |

## Dados gerais

| Elemento | Medida | Métrica |
|---|---|---|
| Matriz de funcionalidades: progressão, total, redes | `[Texto Semana]`, `[Valor Acumulado]`, `[Redes com Registro]` | `acessos`, `areas_conhecimento`, `calendarios_publicados`, `componentes_curriculares`, `diarios_classe_configurados`, `diarios_desempenho_criados`, `docentes_alocados`, `estudantes_com_frequencia_enviada`, `estudantes_enturmados`, `matrizes_publicadas` |
| Roscas GPE × SGP | `[Valor Acumulado]` por `dim_metrica[ds_origem]`; no centro, `[Total … Cadastrados]` | `profissionais_…`, `estudantes_…` e `matriculas_cadastradas_gpe` / `_sgp` |
| Números abaixo das roscas | `[Origem Valor]`, `[Origem %]`, `[Texto Origem]` | as mesmas |
| Progressão semanal (barras) | `[Valor Semana]`, com `[Placeholder]` como espaço para o rótulo | as três `…_cadastrados_gpe` / `…_cadastradas_gpe` |

## Redes com maior uso na semana

Quatro gráficos com as 3 redes de maior `[Valor Semana]`: `estudantes_com_frequencia_enviada`, `diarios_desempenho_criados`, `estudantes_enturmados` e `diarios_classe_configurados`. O ranking é dos **últimos 7 dias**, não do acumulado.

## Integração GPE → SGP

| Elemento | Medida | Métrica |
|---|---|---|
| Redes com envio, e novas | `[Integração Redes]`, `[Integração Texto Redes Novas]` | `integracao_envios` |
| Cadastrados, atualizados, com erro, e "+N" | `[Integração Valor]`, `[Integração Texto Semana]` | `integracao_registros_…` |
| Taxa, barra e variação | `[Integração Taxa]`, `[Integração Complemento]`, `[Integração Label Variação]` | — |

Estas medidas usam `REMOVEFILTERS ( dim_rede )`: ignoram os filtros da página e a segmentação.

## Movimentação de matrículas

| Elemento | Medida |
|---|---|
| Cards de matrículas, redes e escolas | `[Movimentação Matrículas]`, `[Movimentação Redes]`, `[Movimentação Escolas]` |
| "+N" de cada card | `[Movimentação Texto Semana]`, `[Movimentação Texto Redes Semana]`, `[Movimentação Texto Escolas Semana]` |
| Desfechos do ciclo por etapa | `'Mov Etapa'[Rótulo]` + `[Mov SVG Desfechos]`: aprovados, concluintes e reprovados em barra de 100% |
| Outras movimentações | `'Mov Etapa'[Rótulo]` + `[Mov SVG Outras]`: transferência, evasão, correção e outras, em escala única |
| Dicas | Páginas "Dica - Desfechos" e "Dica - Outras movimentações" |

As barras são imagens SVG desenhadas por medida e exibidas em uma tabela. Assim há total à direita e linha para etapa sem dado, e o PDF sai igual à tela. A tabela `Mov Etapa` é desconectada: a etapa chega ao fato por `TREATAS` nas medidas.

Estão ocultos, para uso futuro: o card `[Movimentação Total]`, seu "+N" e o seletor `Métrica Movimentação`.
