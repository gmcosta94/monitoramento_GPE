# Regras de negócio

As regras que valem hoje no modelo unificado. Quem decidiu e quando está em [definições e decisões](definicoes.md#registro-de-decisoes).

## 1. Quais redes entram

O modelo carrega todas as redes. Cada relatório filtra:

| Relatório | Filtro fixo | Termo de adesão |
|---|---|---|
| Boletim GPE | adesão ao GPE = SIM na PAAR (`fl_adesao_gpe = 1`) e não é rede de teste | Segmentação na página, salva sem seleção: abre com todos os status |
| Grids GPE | os mesmos dois filtros, no relatório inteiro | Segmentação, salva sem seleção |
| Boletim Redes | não é de teste, não é excluída e tem UF (na segmentação de rede) | Aparece como informação, não filtra |

- **Redes de teste:** códigos 0, 2802 e 3296.
- **Rede ou escola excluída** não é cortada no SQL dos fatos. O corte é pela marca na dimensão. Exceção: a movimentação de matrículas descarta escolas excluídas. **O Boletim GPE e os Grids não usam essa marca: somam as redes excluídas** ([pendência A3](pendencias.md)).
- **Exceção da integração no Boletim GPE:** os cards ignoram qualquer filtro de rede e somam todas, inclusive as de teste.
- **Registro excluído** (`fl_excluido = 'true'`) não conta. As exceções são os acessos, que continuam contando se o vínculo for excluído depois, e os profissionais cadastrados e editados, que contam em toda rede em que têm **ou já tiveram** vínculo.

## 2. Janelas de tempo

| Janela | Definição | Onde |
|---|---|---|
| **Semana ("+N")** | Últimos 7 dias, incluindo hoje: de hoje − 6 às 00:00 até amanhã às 00:00, em Brasília | Boletim GPE |
| **D-30, D-60, D-90** | Blocos de 30 dias que não se sobrepõem, contados da data de referência para trás | Boletim Redes |
| **Heavy user** | Registro em cada um dos 4 blocos de 7 dias dos últimos 28 dias | Boletim Redes |

- O banco grava em UTC. As consultas convertem os limites para UTC e devolvem as datas em Brasília.
- **"+N redes"** conta redes cuja **primeira** ocorrência da métrica caiu na semana. Não é o número de redes ativas na semana.
- Na coluna de 90 dias da base cadastral, somam-se D-30, D-60 e D-90. Isso vale para eventos e primeiros registros. Para "profissionais com acesso" e "docentes com registro", as janelas são independentes e **não podem ser somadas**.

## 3. Acessos

- **Acesso é um login** em `tb_historico_login_usuario`, que começa em 22/12/2025. Atividade anterior não conta.
- **No total, cada login conta uma vez**, mesmo que a pessoa tenha vínculo em várias redes. Por isso a soma das redes pode passar do total.
- **Função e perfil são os do momento do login**, reconstruídos do histórico de vínculos. Quem mudou de função conta na função que tinha na época.
- Quem tinha duas funções vigentes conta nos dois grupos. O banco não registra com qual vínculo a pessoa entrou.
- **Por escola** (Boletim Redes), o login de quem tinha vínculo vigente em 10 ou mais escolas não é atribuído a nenhuma. Continua no total da rede.

| Grupo | Códigos |
|---|---|
| Nível escola | funções 1, 5, 7, 8, 10, 11, 12, 16 |
| Diretor e vice | funções 10 e 16 |
| Secretário escolar | função 12 |
| Coordenador pedagógico | função 11 |
| Docente | funções 1, 5 e 8 |
| Monitor | função 7 |
| Secretaria, nos Grids | perfis 6 a 11 |
| Secretaria, no Boletim Redes | perfis 6 a 13 |

A diferença entre as duas últimas linhas está em [pendências](pendencias.md).

## 4. Origem: GPE ou SGP

- A origem vem do histórico: `source_app = 'GPE'` é GPE. Todo o resto é SGP, inclusive a carga inicial (nulo) e a origem `SIM`.
- **O SGP tem precedência.** Um estudante com matrícula migrada na rede não conta como cadastro do GPE, mesmo que o GPE tenha criado outra matrícula para ele depois. A regra é a mesma para profissionais.
- Assim, GPE + SGP = total para estudantes, profissionais e matrículas.
- A data de entrada no GPE é `history_date`. A `dt_criacao` de um registro migrado guarda a data original do SGP.

## 5. Estudante, matrícula, pessoa, vínculo

| Indicador | Conta |
|---|---|
| Estudantes cadastrados, enturmados, com frequência | Pessoas distintas (`co_estudante`) |
| Matrículas cadastradas, por etapa, movimentadas | Matrículas distintas (`co_matricula`) |
| Docentes alocados | Pessoas distintas, não vínculos |
| Desempenhos registrados | **Diários** criados (turma × componente), com ou sem nota |

O `fato_gpe` soma todos os anos letivos: quem tem matrícula em 2025 e em 2026 aparece com duas matrículas. O recorte por ano só existe na `fato_rede_ano`, usada no Boletim Redes.

## 6. Etapa de ensino

A etapa sai de `tb_matricula.co_etapa_ensino_item` por uma lista fixa de códigos. A tabela de relação do banco está incompleta e não é usada ([detalhes](banco-gpe.md#32-etapa-de-ensino-)).

| Etapa | Itens |
|---|---|
| Educação Infantil | 1, 2, 3 |
| EF anos iniciais | 4 a 7, 14 a 18 |
| EF anos finais | 8 a 11, 19 a 21, 41 |
| EF outros (multietapa, correção de fluxo) | 12, 13, 22, 23, 24, 56 |
| Ensino Médio | 25 a 38 |
| EJA | 43 a 48, 51, 58, 60 a 63, 65, 67, 69 a 74 |
| Educação Profissional | 39, 40, 64, 68 |
| AEE e atividade complementar | 0 |

**As etapas exibidas não somam o total.** Grids e Boletim Redes mostram parte delas; a diferença é EJA, EF outros e demais.

## 7. Integração GPE → SGP

- Fonte: `sgp2.monitoramento.ft_envios_planilhas`, com `source = 'GPE'`.
- **Taxa de sucesso** = (cadastrados + atualizados) ÷ (cadastrados + atualizados + com erro). Registros ignorados ficam fora.
- **Variação em p.p.** = taxa acumulada agora − taxa acumulada antes dos últimos 7 dias.
- Cor da taxa no Boletim Redes: até 50% vermelho, até 70% amarelo, acima de 70% verde.

## 8. Grau de maturidade (G1 a G7)

Calculado por rede, na coluna `dim_rede[Grau de Maturidade]`. A marca de cada métrica está na `dim_metrica`.

| Grau | Condição |
|---|---|
| G7 | G6 e já registrou frequência ou criou diário de desempenho |
| G6 | G5 e já cadastrou turma ou definiu quadro de horário |
| G5 | G4 e já configurou a rede (calendário, evento, área, componente, atividade ou matriz), enturmou estudante ou alocou docente |
| G4 | Já cadastrou no GPE profissional, estudante, matrícula ou escola |
| G3 | Já acessou, sem cadastrar nada |
| G2 | Só tem dados migrados do SGP |
| G1 | Nada |

Os graus G4 a G7 são cumulativos: uma rede com frequência mas sem nenhum cadastro próprio não passa de G3.

## 9. Movimentação de matrículas

- Conta alterações feitas pela **planilha de movimentação**, importada dentro do GPE (tipo 3), em uso desde 02/12/2026. Não é a integração com o SGP.
- Uma movimentação é um UPDATE no histórico da matrícula, sem usuário, de um estudante que estava na planilha, entre o envio e 5 minutos após o fim do último lote.
- **Linha aceita que não altera nada não conta.** Contar linhas aceitas inflava o número: 4.802 contra 3.984 em 15/12/2026.
- Etapa e escola são as da versão gravada na movimentação. O tipo é a situação de destino.
- Redes e escolas não somam entre etapas ou tipos: a mesma rede aparece em várias linhas.
- Os gráficos mostram sempre os dois anos letivos mais recentes.

## 10. Boletim Redes

- **Ano letivo:** segmentação no topo. Com nenhum ou mais de um ano marcado, vale "todos os anos". Escolas, profissionais, docentes e acessos não dependem do ano.
- **Escola em atividade:** não excluída e com situação 1. É a base de "escolas com acesso" e de "escolas que pedem atenção". As médias por escola usam todas as **cadastradas**.
- **Escola com cadastro atualizado:** ao menos uma inclusão ou edição de matrícula, estudante, vínculo ou turma feita no GPE.
- **Pede atenção:** escola em atividade sem login nos últimos 30 dias. As que nunca acessaram vêm primeiro.
- **Docente registrando frequência:** autor da aula. **Registrando desempenho:** docente alocado na turma e no componente, porque o banco não guarda quem lançou.
- **Perfil com menor uso:** entre os perfis com ao menos um profissional cadastrado.

## 11. Apresentação

- Contagens sempre por extenso: sem "mil" ou "mi" e sem casas decimais.
- Textos usam `FORMAT ( …, "pt-BR" )`. O modelo publicado está em `en-US`; sem o terceiro argumento, o separador sai trocado.
