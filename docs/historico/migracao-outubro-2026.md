# Migração para o modelo unificado: o que mudou nos números

Comparação feita em 23/10/2026, antes de trocar a fonte dos relatórios. Universo: termo aceito, adesão e sem redes de teste (2.735 redes). As consultas antigas estão nas pastas `legado/` do [Boletim](../../boletim-gpe/legado/) e dos [Grids](../../grids-gpe/legado/).

> São números de outubro de 2026 e da primeira versão do modelo. Servem para explicar **por que** mudaram. As regras de acesso, origem e semana ainda mudaram depois ([CHANGELOG](../../CHANGELOG.md)).

## Grids

| Indicador | Antes | Depois | Motivo |
|---|---:|---:|---|
| Acessos | 374.791 | 254.594 | O login era multiplicado pelos vínculos da pessoa, e dias de atividade antiga contavam como acesso |
| Acessos, diretor e vice | 67.630 | 39.130 | Idem, e a função passou a ser a do momento do login |
| Estudantes editados (Grid Escolas) | 581.067 | 156.979 | A junção do histórico pela escola repetia linhas |
| Profissionais editados | 292.688 | 62.008 | Contava edições × vínculos; agora conta pessoas |
| Turmas cadastradas | 8.272 | 7.347 | Incluía turmas excluídas |
| Docentes alocados | 6.832 | 6.361 | Contava vínculos; agora conta pessoas |
| Matrículas, Ed. Infantil | 424.642 | 454.273 | O rótulo dizia matrículas, mas contava estudantes |
| Matrículas, EF anos iniciais | 654.227 | 706.496 | Idem |
| Matrículas, EF anos finais | 379.566 | 410.500 | Idem |
| Desempenhos registrados | 8.175 | 7.996 | Incluía diários e turmas excluídos |
| Estudantes cadastrados, total | 1.562.591 | 1.562.589 | Praticamente igual |
| Estudantes enturmados | 117.407 | 117.407 | Igual |

## Boletim

| Indicador | Antes (21/10) | Depois (22/10) | Motivo |
|---|---:|---:|---|
| Acessos, com atividade antiga | 366.205 | 257.772 | Multiplicação por vínculo |
| Acessos, nível escola | 228.885 | 175.614 | Idem |
| Docentes alocados (vínculos) | 6.745 | 6.575 | Exclusões |
| Taxa de sucesso da integração | 77,9% | 78,1% | Atividade nova |

As duas colunas do Boletim são de dias diferentes; parte da diferença é atividade nova.

## Erros das consultas antigas que o modelo corrigiu

1. **Histórico de matrícula unido pela escola**, em vez da matrícula: cada edição era repetida para todos os estudantes da escola.
2. **Login unido a todos os vínculos da pessoa**: um acesso virava vários, e um vínculo novo inflava o passado.
3. **Atividade antiga contada como acesso**: quase toda rede migrada do SGP aparecia como se tivesse acessado.
4. **Registros excluídos** sem filtro em turmas, diários e alocações.
5. **Rótulo e conta diferentes**: matrículas × estudantes, docentes × vínculos, desempenho × diários.
