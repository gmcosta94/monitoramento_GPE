<!-- GERADO por tools/gpe_repo.py. Regras: metricas_regras.csv. Não edite aqui. -->
# Dicionário de métricas

Uma linha por `cd_metrica`. Nome, grupo e ordem vêm da `dim_metrica`; a regra vem de [`metricas_regras.csv`](metricas_regras.csv), escrita a partir do SQL.

- **Semana**: a data que decide se o registro entra no "+N" dos últimos 7 dias. "—" = métrica de estado, sem número semanal.
- **Usada em**: B = Boletim GPE, G = Grids GPE, R = Boletim Redes (levantado nos visuais em 21/12/2026). Vazio = disponível no modelo, sem visual hoje.
- **Grau**: marca usada no cálculo do [grau de maturidade](../docs/regras-de-negocio.md#8-grau-de-maturidade-g1-a-g7).

## Acessos

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `acessos` | Acessos | Logins registrados no log (desde 22/12/2025). Por rede: 1 por login em cada rede com vínculo vigente. No total: 1 por login (via fato_login) | tb_historico_login_usuario + vínculo versionado | last_login | g1 | B G R |

## Acessos — antigos

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `acessos_antigos_gpe` | Acessos antigos — uso do GPE (dias pré-log) | Dias distintos, antes do log, com ação feita no GPE (calendário, matriz, evento, escola ou profissional nativo). Fora dos relatórios hoje | várias, antes de 22/12/2025 | — |  |  |
| `acessos_antigos_total` | Acessos antigos — total, inclui dados do SGP (dias pré-log) | Idem, incluindo registros vindos da migração do SGP. Fora dos relatórios hoje | várias, antes de 22/12/2025 | — |  |  |

## Acessos por função

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `acessos_escola` | Acessos - Escola | Logins de quem tinha função escolar 1, 5, 7, 8, 10, 11, 12 ou 16 no momento do login | tb_historico_login_usuario + vínculo versionado | last_login |  | B G |
| `acessos_diretor_vice` | Acessos - Diretor e Vice | Logins com função 10 (diretor) ou 16 (vice) | tb_historico_login_usuario + vínculo versionado | last_login |  | B G |
| `acessos_coord_pedagogico` | Acessos - Coord. Pedagógico | Logins com função 11 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |
| `acessos_docente` | Acessos - Docente | Logins com função 1, 5 ou 8 | tb_historico_login_usuario + vínculo versionado | last_login |  | B G |
| `acessos_sec_escolar` | Acessos — secretaria escolar | Logins com função 12 | tb_historico_login_usuario + vínculo versionado | last_login |  | B G |
| `acessos_monitor` | Acessos — monitores | Logins com função 7 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |

## Acessos por perfil

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `acessos_secretaria` | Acessos — equipe da secretaria | Logins com perfil de secretaria 6 a 13 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |
| `acessos_sec_adjunto_assistente` | Acessos — secretário(a) adjunto(a)/assistente | Logins com perfil 6 ou 7 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |
| `acessos_coord_geral_assist_coord` | Acessos — coord. geral/assist. coord. | Logins com perfil 8 ou 9 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |
| `acessos_coord_gestao_pessoas_assist` | Acessos — coord. gestão de pessoas/assist. | Logins com perfil 10 ou 11 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |
| `acessos_coord_administrativo_assist` | Acessos — coord. administrativo/assist. | Logins com perfil 12 ou 13 | tb_historico_login_usuario + vínculo versionado | last_login |  | G |

## Configuração

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `calendarios_publicados` | Calendários Cadastrados | Calendários com situação `publicado` | tb_calendario | dt_publicacao | g5 | B G |
| `eventos_editados` | Eventos de calendário editados | Eventos de calendários publicados, editados após a criação (diferença > 1 s) | tb_calendario_evento | dt_atualizacao | g5 | G |
| `areas_conhecimento` | Áreas do Conhecimento Cadastradas | Áreas do conhecimento da rede | tb_area_conhecimento | dt_criacao | g5 | B G |
| `componentes_curriculares` | Componentes Cadastrados | Componentes curriculares da rede | tb_componente_curricular | dt_criacao | g5 | B G |
| `atividades_complementares` | Atividades complementares | Atividades complementares da rede | tb_atividade_complementar | dt_criacao | g5 | G |
| `matrizes_publicadas` | Matrizes Cadastradas | Matrizes com situação `publicada` | tb_matriz_curricular | dt_criacao | g5 | B G |
| `matrizes_nao_publicadas` | Matrizes curriculares não publicadas | Matrizes em qualquer outra situação. Somada às publicadas no Grid Secretarias | tb_matriz_curricular | dt_criacao |  | G |

## Pessoas

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `profissionais_cadastrados_gpe` | Profissionais Cadastrados (GPE) | Profissionais com INSERT de origem GPE e nenhum INSERT de origem SGP | tb_profissional_historico + vínculo | history_date do INSERT | g4 | B G |
| `profissionais_cadastrados_sgp` | Profissionais Cadastrados (SGP) | Profissionais com INSERT de origem diferente de GPE (SGP, carga inicial, SIM) | tb_profissional_historico + vínculo | history_date do INSERT |  | B R |
| `profissionais_cadastrados_total` | Profissionais cadastrados (total) | Profissionais com qualquer INSERT. Conta em toda rede em que tem ou teve vínculo | tb_profissional_historico + vínculo | history_date do INSERT | g2 | B G R |
| `profissionais_editados` | Profissionais editados | Profissionais distintos com ao menos um UPDATE | tb_profissional_historico + vínculo | history_date do UPDATE |  | G |
| `edicoes_profissionais` | Edições de profissionais (volume) | Volume de UPDATEs (linhas do histórico) | tb_profissional_historico + vínculo | history_date do UPDATE |  |  |
| `estudantes_cadastrados_gpe` | Estudantes Cadastrados (GPE) | Estudantes com matrícula criada no GPE e nenhuma matrícula migrada do SGP naquela rede | tb_matricula + tb_matricula_historico | history_date do INSERT | g4 | B G |
| `estudantes_cadastrados_sgp` | Estudantes Cadastrados (SGP) | Estudantes com ao menos uma matrícula migrada do SGP na rede | tb_matricula + tb_matricula_historico | history_date do INSERT |  | B R |
| `estudantes_cadastrados_total` | Estudantes cadastrados (total) | Estudantes com qualquer INSERT de matrícula. GPE + SGP = total | tb_matricula + tb_matricula_historico | history_date do INSERT | g2 | B G |
| `estudantes_editados` | Estudantes editados | Estudantes distintos com ao menos uma matrícula editada | tb_matricula + tb_matricula_historico | history_date do UPDATE |  | G |
| `matriculas_ativas` | Matrículas ativas | Matrículas não excluídas, todos os anos letivos. Inclui as poucas sem histórico (90 em 05/11/2026) | tb_matricula + tb_matricula_historico | history_date do INSERT |  |  |
| `matriculas_cadastradas_gpe` | Matrículas cadastradas (GPE) | Matrículas não excluídas com INSERT de origem GPE | tb_matricula + tb_matricula_historico | history_date do INSERT | g4 | B G |
| `matriculas_cadastradas_total` | Matrículas cadastradas (total) | Matrículas não excluídas com qualquer INSERT | tb_matricula + tb_matricula_historico | history_date do INSERT |  | B G |
| `matriculas_editadas` | Matrículas editadas | Matrículas distintas com ao menos um UPDATE | tb_matricula + tb_matricula_historico | history_date do UPDATE |  | G |
| `matriculas_cadastradas_sgp` | Matrículas Cadastradas (SGP) | Matrículas não excluídas com INSERT de origem diferente de GPE. GPE + SGP = total | tb_matricula + tb_matricula_historico | history_date do INSERT |  | B |
| `escolas_cadastradas_gpe` | Escolas cadastradas no GPE | Escolas não excluídas criadas no GPE (`co_escola_sgp` nulo) | tb_escola | dt_criacao | g4 | G |
| `escolas_editadas` | Escolas editadas | Escolas em atividade editadas após a criação (diferença > 1 s) | tb_escola | dt_atualizacao |  | G |
| `escolas_cadastradas_total` | Escolas Cadastradas - Total | Escolas não excluídas, GPE + migradas, em qualquer situação | tb_escola | dt_criacao |  | R |

## Matrículas por etapa

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `matriculas_educacao_infantil` | Matrículas — Educação Infantil | Matrículas ativas: itens 1, 2, 3 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  | G |
| `matriculas_ensino_fundamental` | Matrículas — Ensino Fundamental | Matrículas ativas: itens 4 a 24, 41 e 56 (iniciais + finais + outros) | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `matriculas_ef_anos_iniciais` | Matrículas — EF Anos Iniciais | Matrículas ativas: itens 4 a 7 e 14 a 18 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  | G |
| `matriculas_ef_anos_finais` | Matrículas — EF Anos Finais | Matrículas ativas: itens 8 a 11, 19 a 21 e 41 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  | G |
| `matriculas_ef_outros` | Matrículas — EF outros (multi, correção de fluxo, multietapa) | Matrículas ativas: itens 12, 13, 22, 23, 24 e 56 (multi, correção de fluxo, multietapa) | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `matriculas_ensino_medio` | Matrículas — Ensino Médio | Matrículas ativas: itens 25 a 38 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  | G |
| `matriculas_eja` | Matrículas — EJA | Matrículas ativas: itens 43 a 48, 51, 58, 60 a 63, 65, 67, 69 a 74 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `matriculas_educacao_profissional` | Matrículas — Educação Profissional | Matrículas ativas: itens 39, 40, 64 e 68 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `matriculas_aee_atividade_complementar` | Matrículas — AEE/Atividade complementar | Matrículas ativas: item 0 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `matriculas_etapa_nao_mapeada` | Matrículas — etapa não mapeada (deve ser 0) | Matrículas ativas: qualquer outro item. Deve ser 0; se aparecer, há item novo no catálogo | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |

## Estudantes por etapa

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `estudantes_educacao_infantil` | Estudantes — Educação Infantil | Estudantes distintos: itens 1, 2, 3. Quem está em duas etapas conta nas duas | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_ensino_fundamental` | Estudantes — Ensino Fundamental | Estudantes distintos: itens 4 a 24, 41 e 56 (iniciais + finais + outros) | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_ef_anos_iniciais` | Estudantes — EF Anos Iniciais | Estudantes distintos: itens 4 a 7 e 14 a 18 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_ef_anos_finais` | Estudantes — EF Anos Finais | Estudantes distintos: itens 8 a 11, 19 a 21 e 41 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_ef_outros` | Estudantes — EF outros (multi, correção de fluxo, multietapa) | Estudantes distintos: itens 12, 13, 22, 23, 24 e 56 (multi, correção de fluxo, multietapa) | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_ensino_medio` | Estudantes — Ensino Médio | Estudantes distintos: itens 25 a 38 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_eja` | Estudantes — EJA | Estudantes distintos: itens 43 a 48, 51, 58, 60 a 63, 65, 67, 69 a 74 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_educacao_profissional` | Estudantes — Educação Profissional | Estudantes distintos: itens 39, 40, 64 e 68 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_aee_atividade_complementar` | Estudantes — AEE/Atividade complementar | Estudantes distintos: item 0 | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |
| `estudantes_etapa_nao_mapeada` | Estudantes — etapa não mapeada (deve ser 0) | Estudantes distintos: qualquer outro item. Deve ser 0; se aparecer, há item novo no catálogo | tb_matricula.co_etapa_ensino_item | history_date do INSERT |  |  |

## Nível escola

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `turmas_cadastradas` | Turmas cadastradas | Turmas não excluídas | tb_turma | dt_criacao | g6 | G |
| `turmas_com_enturmados` | Turmas com estudantes enturmados | Turmas com ao menos um estudante. Denominador da média de estudantes por turma | tb_turma_matricula | dt_criacao |  | G |
| `estudantes_enturmados` | Estudantes Enturmados | Estudantes distintos em turma ativa, com matrícula ativa | tb_turma_matricula | dt_criacao | g5 | B G |
| `docentes_alocados` | Docentes alocados (pessoas) | Pessoas distintas alocadas em turma × componente | tb_turma_componente_professor + vínculo | dt_criacao | g5 | B G R |
| `vinculos_docentes_alocados` | Docentes Alocados (vínculos) | A mesma alocação contada por vínculo (definição dos painéis antigos) | tb_turma_componente_professor | dt_criacao |  |  |
| `quadros_horarios_criados` | Quadros de horário criados | Quadros de horário não excluídos | tb_quadro_horario | dt_criacao |  | G R |
| `quadros_horarios_definidos` | Quadros de horário definidos | Quadros com `st_quadro_horario = 2` | tb_quadro_horario | dt_atualizacao | g6 | G |
| `turmas_com_quadro_horario` | Turmas com quadro de horário | Turmas com ao menos um quadro. Denominador de quadros por turma | tb_quadro_horario | dt_criacao |  | G |
| `frequencias_enviadas` | Registros de frequência enviados | Registros de frequência de matrículas ativas | tb_frequencia_estudante_aula | dt_criacao |  |  |
| `estudantes_com_frequencia_enviada` | Estudantes com frequência enviada | Estudantes distintos com ao menos um registro | tb_frequencia_estudante_aula | dt_criacao | g7 | B G |
| `matriculas_com_frequencia_enviada` | Matrículas com Frequência Enviada | Matrículas distintas com ao menos um registro (definição dos painéis antigos) | tb_frequencia_estudante_aula | dt_criacao |  |  |
| `estudantes_sem_frequencia` | Estudantes sem frequência (≥1 matrícula sem registro) | Estudantes com ao menos uma matrícula ativa sem nenhum registro | tb_frequencia_estudante_aula (anti-join) | — |  | G |
| `matriculas_sem_frequencia` | Matrículas sem frequência | Matrículas ativas sem nenhum registro | tb_frequencia_estudante_aula (anti-join) | — |  |  |
| `diarios_classe_configurados` | Diários de Classe Configurados | Configurações de diário de classe (escola × etapa) | tb_diario_classe_configuracao | dt_criacao |  | B G R |

## Diário de classe

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `diarios_desempenho_criados` | Diários de Desempenho Criados | Diários de desempenho (turma × componente), com ou sem nota. Rótulo "Desempenhos Registrados" nos Grids | tb_diario_desempenho | dt_criacao | g7 | B G |
| `diarios_desempenho_em_uso` | Diários de desempenho em uso (≥1 lançamento) | Diários com ao menos uma nota, conceito ou diagnóstico lançado | tb_estudante_desempenho_item | dt_criacao |  |  |
| `diarios_desempenho_encerrados` | Diários de desempenho encerrados | Diários com `fl_diario_encerrado = 'true'` | tb_diario_desempenho | dt_atualizacao |  |  |
| `lancamentos_desempenho` | Lançamentos de desempenho (estudante × período) | Lançamentos preenchidos (estudante × período) | tb_estudante_desempenho_item | dt_criacao |  |  |
| `matriculas_com_desempenho_lancado` | Matrículas com desempenho lançado | Matrículas com ao menos um lançamento preenchido | tb_estudante_desempenho_item | dt_criacao |  |  |
| `estudantes_com_desempenho_lancado` | Estudantes com desempenho lançado | Estudantes com ao menos um lançamento preenchido | tb_estudante_desempenho_item | dt_criacao |  |  |
| `turmas_componentes_vinculados` | Componentes vinculados a turmas (turma × componente) | Pares turma × componente | tb_turma_componente_curricular | dt_criacao |  |  |
| `turmas_ciclo_completo` | Turmas com ciclo completo (todos os componentes com docente) | Turmas com ao menos um componente e todos com professor | tb_turma_componente_curricular + professor | dt_criacao do último vínculo |  |  |
| `aulas_cadastradas` | Aulas cadastradas no diário de frequência | Aulas no diário de frequência | tb_diario_aula | dt_criacao |  |  |
| `aulas_com_frequencia_lancada` | Aulas com frequência lançada | Aulas lançadas e realizadas | tb_diario_aula | dt_atualizacao |  |  |
| `aulas_nao_realizadas` | Aulas não realizadas | Aulas marcadas como não realizadas | tb_diario_aula | dt_atualizacao |  |  |
| `diarios_frequencia_encerrados` | Diários de frequência encerrados (turma × componente) | Pares turma × componente com diário encerrado | tb_turma_componente_curricular | dt_diario_encerrado |  |  |

## Integração

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `integracao_envios` | Envios de planilha ao SGP | Envios de planilha do GPE ao SGP. "Redes com envio" = redes com valor > 0 | sgp2.monitoramento.ft_envios_planilhas (source = 'GPE') | dt_envio (já em Brasília) |  | B R |
| `integracao_registros_cadastrados` | Registros cadastrados no SGP | Soma de `qt_cadastrados` | sgp2.monitoramento.ft_envios_planilhas (source = 'GPE') | dt_envio |  | B R |
| `integracao_registros_atualizados` | Registros atualizados no SGP | Soma de `qt_atualizados` | sgp2.monitoramento.ft_envios_planilhas (source = 'GPE') | dt_envio |  | B R |
| `integracao_registros_com_erro` | Registros com erro | Soma de `qt_erros` | sgp2.monitoramento.ft_envios_planilhas (source = 'GPE') | dt_envio |  | B R |

## Movimentação de matrícula

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `matriculas_movimentadas_planilha` | Matrículas movimentadas (planilha) | Matrículas distintas alteradas pela planilha de movimentação. O Boletim usa a fato_movimentacao, não esta linha | tb_matricula_historico + tb_planilha | 1ª movimentação da matrícula |  |  |

## Adoção por escola

| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |
|---|---|---|---|---|---|---|
| `escolas_ativas` | Escolas em atividade | Escolas não excluídas com situação 1 | tb_escola | — |  |  |
| `escolas_com_turma` | Escolas com turma cadastrada | Escolas com ao menos uma turma ativa | tb_turma | — |  |  |
| `escolas_com_diario_configurado` | Escolas com diário de classe configurado | Escolas com ao menos uma configuração de diário | tb_diario_classe_configuracao | dt_criacao |  |  |
| `escolas_com_frequencia_lancada` | Escolas com frequência lançada | Escolas com ao menos uma aula lançada | tb_diario_aula | dt_atualizacao |  |  |
| `escolas_com_desempenho_lancado` | Escolas com desempenho lançado | Escolas com ao menos um lançamento preenchido | tb_estudante_desempenho_item | dt_criacao |  |  |

## Métricas de `fato_escola` (grão escola)

Colunas: `vl_acumulado`, `vl_d30`, `vl_d60`, `vl_d90`, `nu_semanas_d28`, `dt_ultima_ocorrencia`.

| `cd_metrica` | O que conta | Fonte principal | Varia por | Observação |
|---|---|---|---|---|
| `acessos_escola` | Logins de quem tinha vínculo com função escolar vigente na escola | tb_historico_login_usuario + vínculo versionado | escola | Login de quem tem vínculo vigente em 10+ escolas não é atribuído a nenhuma |
| `frequencias_enviadas` | Registros de frequência, pela escola da matrícula | tb_frequencia_estudante_aula | escola | Heavy user = 4 blocos de 7 dias com registro |
| `lancamentos_desempenho` | Lançamentos preenchidos, pela escola da turma | tb_estudante_desempenho_item | escola | Sem visual hoje |
| `cadastro_atualizado` | Inclusões e edições feitas no GPE: matrícula, estudante, vínculo de profissional e turma | históricos + tb_turma | escola | Edição de turma: só a última fica registrada |

## Métricas de `fato_rede_ano` (rede × ano letivo × grupo)

Colunas: `vl_acumulado`, `vl_d30`, `vl_d60`, `vl_d90`. `nu_ano_letivo = 0` é o total de todos os anos.

| `cd_metrica` | O que conta | Fonte principal | Varia por | Observação |
|---|---|---|---|---|
| `acessos` | Logins por perfil ou função vigente no login | tb_historico_login_usuario + vínculo versionado | grupo | Secretaria = perfis 6 a 13 |
| `profissionais_com_acesso` | Profissionais distintos com ao menos um login no grupo | tb_historico_login_usuario + vínculo versionado | grupo | Janelas independentes: não somar |
| `profissionais_cadastrados` | Profissionais com vínculo ativo hoje no grupo | tb_profissional_vinculo | grupo | Sem janelas |
| `docentes_cadastrados` | Profissionais com vínculo ativo e função 1, 5 ou 8 | tb_profissional_vinculo | rede | Universo das porcentagens de docentes |
| `docentes_com_frequencia` | Docentes do universo autores de aula com frequência | tb_frequencia_estudante_aula + tb_diario_aula | rede | Janelas independentes: não somar |
| `docentes_com_desempenho` | Docentes do universo alocados em turma × componente com lançamento | tb_estudante_desempenho_item + professor | rede | O banco não guarda quem lançou a nota |
| `escolas_cadastradas_total` | Escolas não excluídas | tb_escola | rede |  |
| `profissionais_cadastrados_total` | Profissionais com qualquer INSERT | tb_profissional_historico + vínculo | rede |  |
| `matriculas_ativas` | Matrículas não excluídas | tb_matricula + tb_matricula_historico | ano letivo |  |
| `matriculas_educacao_infantil` | Matrículas de Educação Infantil | tb_matricula.co_etapa_ensino_item | ano letivo |  |
| `matriculas_ef_anos_iniciais` | Matrículas de anos iniciais | tb_matricula.co_etapa_ensino_item | ano letivo |  |
| `matriculas_ef_anos_finais` | Matrículas de anos finais | tb_matricula.co_etapa_ensino_item | ano letivo | As três etapas não somam o total: faltam EJA, EF outros e demais |
| `estudantes_cadastrados_total` | Estudantes com INSERT de matrícula | tb_matricula + tb_matricula_historico | ano letivo |  |
| `frequencias_enviadas` | Registros de frequência | tb_frequencia_estudante_aula | ano letivo |  |
| `frequencias_monovalentes` | Registros em turmas com `st_docente_polivalente = 'false'` | tb_frequencia_estudante_aula + tb_turma | ano letivo | Sem janelas |
| `frequencias_polivalentes` | Registros nas demais turmas, inclusive Educação Infantil (campo nulo) | tb_frequencia_estudante_aula + tb_turma | ano letivo | Sem janelas |
| `matriculas_com_frequencia_enviada` | Matrículas distintas com registro | tb_frequencia_estudante_aula | ano letivo | Sem janelas |
| `matriculas_com_frequencia_mono` | Matrículas distintas com registro em turma monovalente | tb_frequencia_estudante_aula | ano letivo | Sem janelas |
| `estudantes_com_frequencia_enviada` | Estudantes distintos com registro | tb_frequencia_estudante_aula | ano letivo | Sem janelas |
| `soma_dias_frequencia_matricula` | Soma, por matrícula, dos dias distintos com registro | tb_frequencia_estudante_aula + tb_diario_aula | ano letivo | Numerador da média de dias por matrícula |
| `estudantes_com_desempenho_lancado` | Estudantes com lançamento preenchido | tb_estudante_desempenho_item | ano letivo | Sem janelas |
| `estudantes_enturmados` | Estudantes distintos enturmados | tb_turma_matricula | ano letivo | Sem janelas |
| `turmas_com_enturmados` | Turmas com estudante | tb_turma_matricula | ano letivo | Sem janelas |
| `calendarios_publicados` | Calendários publicados, pelo `nu_ano` do calendário | tb_calendario | ano letivo | Sem janelas |
