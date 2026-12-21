# Pendências

Levantadas na montagem do repositório, em 21/12/2026. Ao resolver, mova para o [CHANGELOG](../CHANGELOG.md).

## A. Podem levar a leitura errada

Números medidos no banco em 21/12/2026, entre 17h24 e 17h26 (Brasília).

| # | O que | Onde | Sugestão |
|---|---|---|---|
| A1 | Os cards "Estudantes / Profissionais cadastrados **no SGP** via integração" mostram quem **veio do SGP** para o GPE (`…_cadastrados_sgp`), o sentido contrário do rótulo. Na rede conferida, a mesma seção mostra 1.321 registros cadastrados no SGP e, logo abaixo, 3.864 estudantes "cadastrados no SGP". Os 3.864 são os migrados do SGP | Boletim Redes, página 1, seção 4 | Trocar o rótulo para "Migrados do SGP" ou trocar a medida |
| A2 | "Acessos da secretaria" soma perfis 6 a 11 nos Grids e 6 a 13 no Boletim Redes. Nas redes ativas são **99.213 contra 107.351** acessos (soma por rede, 8,2% a mais). A diferença aparece em 130 redes e chega a 2.447 acessos em uma delas | `q_fato_gpe`, `q_fato_login` × `q_fato_rede_ano` | Alinhar em 6 a 13, se a coordenação concordar |
| A3 | **Boletim e Grids somam redes excluídas do GPE.** São pelo menos 475 mil das 2.071.261 matrículas do Boletim (23%). O filtro dos dois relatórios só olha adesão e rede de teste; o Boletim Redes já tira as excluídas | Filtros do Boletim GPE e dos Grids | Decidir com a coordenação. Se for para tirar, basta incluir `dim_rede[fl_rede_excluida] = 0` no filtro. Ver F2 |
| A4 | "Desempenhos Registrados" conta diários criados, mesmo sem nota. São 14.254 diários, dos quais 487 (3,4%) não têm lançamento, e 856.331 lançamentos | Grids | Renomear a coluna para "Diários de Desempenho Criados", como no Boletim |
| A5 | Os cards de integração não respondem à segmentação de termo de adesão. Eles também não filtram rede de teste, mas hoje isso não muda nada: nenhuma rede de teste tem envio | Boletim GPE | Confirmar se é intencional; se for, avisar na página |
| A6 | "Último Acesso" fica vazio para rede que nunca fez login. A descrição da coluna diz que usa a atividade antiga nesses casos, mas a fórmula não faz isso | `dim_rede[Último Acesso]` | Corrigir a descrição |
| A7 | O separador de milhar muda no mesmo visual: `364,579` ao lado de `+12.543`. O número segue o idioma de quem abre; os textos montados em DAX usam sempre o ponto | Boletim GPE e Boletim Redes, vistos no Desktop em inglês | Conferir no serviço com o navegador em português. Para fixar, usar o idioma no `FORMAT` ou padronizar o do relatório |

## B. Diferenças de regra entre tabelas: medidas, sem efeito hoje

As regras são diferentes no SQL, mas em 21/12/2026 davam o mesmo número. Vale medir de novo se um total parar de bater ([consultas em operação](operacao.md#conferir-se-os-números-estão-certos)).

| # | Diferença | Medido |
|---|---|---|
| B1 | Estudantes com desempenho: `fato_gpe` e `fato_escola` aceitam lançamentos de matrícula excluída; a `fato_rede_ano` não | 36.699 nos dois, sem diferença em nenhuma das 39 redes. Só 16 de 856.324 lançamentos são de matrícula excluída |
| B2 | Frequência: a `fato_rede_ano` exige que a aula e a turma existam; o `fato_gpe` não | 13.552.422 registros nos dois. Nenhum sem aula ou sem turma |
| B3 | Movimentação descarta escolas excluídas no SQL; as demais métricas usam só a marca na dimensão | 6.683 movimentações em 5 redes, nenhuma em escola excluída |

## C. Pedidos que não encontrei nos arquivos salvos

| # | O que | Situação |
|---|---|---|
| C1 | Coluna "Escolas Cadastradas - Total" nos Grids, pedida em nov/2026 | A métrica existe no modelo, mas o `.pbip` dos Grids (salvo em 30/11, aberto e conferido em 21/12) não tem a medida nem a coluna |
| C2 | Coluna UF no Grid Geral | Prevista na migração. Hoje a tabela tem só o município; a UF está na segmentação e nos outros dois Grids |
| C3 | Mês e ano da adesão, e perfil do último acesso, no Boletim Redes | Constam nas regras pedidas; não há dado no modelo |

## D. Limpeza e robustez

| # | O que | Por quê |
|---|---|---|
| D1 | O Boletim GPE em uso (`[GPE] Boletim GPE.pbip`) aponta para as pastas chamadas "… - Backup", e o `.pbip` chamado "Backup" aponta para as pastas sem esse nome | Alguém pode apagar a pasta errada |
| D2 | Restos das versões antigas: `data_atual` e `Adesao_GPE` no Boletim; `Adesao_GPE` e `cod_ibge` nos Grids | Nenhum visual usa, mas podem obrigar o relatório a ter gateway e credencial próprios. A `Adesao_GPE` ainda lê a planilha inteira, com colunas de CPF e de quem assinou, antes de descartá-las |
| D3 | O bloco de movimentação do `fato_gpe` não é usado por nenhum visual | A mesma regra é mantida em dois SQL |
| D4 | O endereço do banco está escrito em cada consulta M | Um parâmetro do Power Query evitaria editar cada consulta |
| D5 | O vínculo versionado está copiado em quatro SQL | Uma view no banco eliminaria a cópia |
| D6 | O card de movimentações e o seletor de métrica estão ocultos no Boletim | Guardados de propósito, caso peçam as outras quebras |

## E. Textos desatualizados dentro do modelo

| Onde | Diz | O certo |
|---|---|---|
| Descrição de `[Valor Semana]` e `[Redes Novas na Semana]` | Semana corrente | Últimos 7 dias |
| Descrição de `[Total Funcionalidade]` | Soma acessos antigos | É igual a `[Valor Acumulado]`, e nenhum visual a usa |
| Descrição de `[Dev Porte Texto]` | Não há base de população | O porte vem da PAAR. Sem valor, o texto sai repetido: "Porte (IBGE): Porte: sem fonte…" |
| `[Texto Acessos Card]`, secretário escolar | "Acessos secretários escolares em N redes" | Falta o "de" |
| Fundo da página 2 do Boletim Redes | "PORMATRÍCULA" | "POR MATRÍCULA" |

## F. Definições em aberto

1. O que é a origem `SIM`. Hoje conta como SGP. São 2.906 inclusões de profissionais, de 21/09 a 08/10/2026, e nenhuma de matrícula.
2. O que significa uma rede excluída. São 307 (eram 238 em 19/10/2026). **Não parece duplicidade:** das 298 municipais, só 5 têm outra rede municipal ativa no mesmo município, e nenhuma dessas 5 tem matrícula. Falta confirmar se são redes desativadas e se devem sair do Boletim (A3).
3. "Nível escola" inclui docentes e monitores. Confirmar se é intencional.
4. Pedir ao time do GPE a correção da tabela de relação de etapas ([detalhes](banco-gpe.md#32-etapa-de-ensino-)).
5. Pedir ao time do GPE que o login registre o vínculo usado.
6. Médias por escola usam escolas cadastradas; "escolas com acesso" usa escolas em atividade. Confirmar as duas bases.
