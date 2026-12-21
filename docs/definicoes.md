# Definições e decisões

Espaço da equipe para combinar o que cada termo significa e registrar quem decidiu o quê. Mudou uma regra? Registre aqui e atualize o [CHANGELOG](../CHANGELOG.md).

## Glossário

| Termo | Definição |
|---|---|
| **GPE** | Gestão Presente na Escola: plataforma de gestão escolar das redes municipais |
| **SGP** | Sistema para o qual o GPE envia dados e do qual foi migrada a carga inicial |
| **Rede** | Uma secretaria de educação no GPE (`tb_instituicao.co_instituicao`, chamada `co_rede` no modelo) |
| **Adesão** | A rede consta com `GPE_Adesao = "SIM"` na planilha PAAR |
| **Termo de adesão** | Situação na planilha Gestao_Prog-GPE. "Termo Aceito" = adesão vigente |
| **Acesso** | Um login registrado, desde 22/12/2025 |
| **Semana** | Os últimos 7 dias, incluindo hoje |
| **Data de referência** | Momento da extração do modelo, em Brasília |
| **Migrado do SGP** | Registro cuja entrada no GPE não veio do próprio GPE |
| **Enturmado** | Estudante com matrícula ativa ligada a uma turma ativa |
| **Vínculo** | Ligação de um profissional a uma rede ou escola, com função e perfil |
| **Heavy user** | Escola que enviou frequência em todas as 4 últimas semanas |
| **PAAR** | _preencher: significado da sigla e quem mantém a planilha_ |
| **Classificação IU** | Classificação do Instituto Unibanco, vinda da PAAR. _preencher: critério_ |
| **SIM** (origem) | _preencher: o que é a origem `source_app = 'SIM'`_ |

## Registro de decisões

| Data | Decisão | Motivo |
|---|---|---|
| 22/10/2026 | Manter estudantes **e** matrículas, pessoas **e** vínculos como métricas separadas | Cada painel usava uma contagem com o mesmo rótulo |
| 22/10/2026 | Não filtrar ano letivo no `fato_gpe` | O Boletim é o acumulado desde o início |
| 22/10/2026 | Multietapa e correção de fluxo entram em "EF outros" | Não há regra para dividir entre iniciais e finais |
| 27/10/2026 | Acesso conta só a partir do início do log (dez/2025). Decidido pela coordenação | Dados migrados do SGP apareciam como acesso |
| 27/10/2026 | Um acesso por pessoa no total; por perfil, só o que ela tinha na época | Logins eram multiplicados pelo número de vínculos |
| 27/10/2026 | Estudante migrado do SGP não conta como cadastro do GPE | Para GPE + SGP fechar com o total |
| 27/10/2026 | Coluna "Acessou após migração SGP" nos Grids | Separar redes que só têm dados migrados |
| 27/10/2026 | Secretário escolar no lugar de coordenador pedagógico nos acessos do Boletim | Pedido da coordenação |
| 27/10/2026 | "+N" = últimos 7 dias. Confirmado em dez/2026: não muda sem instrução expressa | Substitui a semana de segunda a domingo |
| nov/2026 | O modelo guarda só medidas gerais; as específicas ficam no relatório | Governança |
| nov/2026 | Dados por escola entram no modelo unificado, não em consulta local | Evitar um segundo cálculo do mesmo número |
| nov/2026 | Boletim Redes: ano letivo como segmentação e janelas móveis de 30, 60 e 90 dias | Comparação justa entre redes |
| nov/2026 | Boletim Redes usa perfis de secretaria 6 a 13 | Os perfis 12 e 13 tinham 408 profissionais e ficavam de fora |
| 15/12/2026 | Movimentação conta matrículas de fato alteradas, não linhas aceitas | Reenvio sem mudança inflava o número |
| 17/12/2026 | Movimentação em dois gráficos por etapa, com os dois últimos anos, e cards de matrículas, redes e escolas | Boletim precisa caber no PDF |
| 21/12/2026 | Boletim Redes mantém o rótulo "cadastrados **no SGP** via integração". O número é o de estudantes e profissionais que vieram **do SGP** para o GPE | O texto foi pedido assim, e quem usa conhece o significado |
| 21/12/2026 | "Acessos da secretaria" soma os perfis 6 a 13 também nos Grids | Os perfis 12 e 13 são cargos da secretaria, e o Boletim Redes já os contava |

### Modelo para nova decisão

```
| dd/mm/aaaa | O que foi decidido. Quem decidiu | Por quê, e o que muda no número |
```
