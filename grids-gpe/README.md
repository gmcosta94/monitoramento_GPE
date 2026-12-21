# Grids GPE

Uma linha por rede, para consulta e exportação. Três páginas de 1280 × 720, cada uma com uma tabela.

| Item | Valor |
|---|---|
| Arquivo | `[GPE] Grids GPE.pbip` |
| Fundo | [`grids_gpe.svg`](fundo/grids_gpe.svg) |
| Medidas locais | [`medidas_grid.dax`](dax/medidas_grid.dax), uma por coluna |
| Filtros do relatório | `dim_rede[fl_adesao_gpe] = 1` e `dim_rede[fl_rede_teste] = 0` |
| Segmentações | Termo de adesão, dependência administrativa, UF e município, rede (conferidas na página Geral, salvas sem seleção) |

**Por que uma medida por coluna.** Uma matriz com a métrica nas colunas não permite intercalar atributos, dar nomes diferentes por Grid, ordenar por uma métrica nem exportar uma tabela plana. O padrão devolve 0 em vez de vazio, para nenhuma rede sumir da lista:

```dax
COALESCE ( CALCULATE ( [Valor Acumulado], REMOVEFILTERS ( dim_metrica ), dim_metrica[cd_metrica] = "<cd>" ), 0 )
```

As colunas `Grid Geral`, `Grid Escola` e `Grid Secretaria` da `dim_metrica` são só catálogo. Nenhum visual as usa.

## Geral (37 colunas)

| Bloco | Colunas, na ordem |
|---|---|
| Rede | Código da Rede, Dep. Adm., Código Rede SGP, Rede, Município, Grau de Maturidade, Status Atual, Classificação IU |
| Acesso | Acessos, Último Acesso, Acessou após migração SGP |
| Cadastros | Escolas Cadastradas, Escolas Atualizadas, Profissionais Cadastrados (Total e GPE), Profissionais Editados, Estudantes Cadastrados (Total e GPE), Estudantes Editados |
| Matrículas | Cadastradas (GPE e Total), Ed. Infantil, EF anos iniciais, EF anos finais, Ensino Médio, Editadas |
| Escola | Turmas Cadastradas, Estudantes Enturmados, Média de Estudantes por Turma, Docentes Alocados, Estudantes com Frequência Enviada, Estudantes sem Frequência Registrada, Desempenhos Registrados |
| Configuração | Áreas do Conhecimento, Componentes Curriculares, Atividades Complementares, Matrizes |

## Escolas (27 colunas)

| Bloco | Colunas, na ordem |
|---|---|
| Rede | Código da Rede, Dep. Adm., Código Rede SGP, Rede, UF, Município, Grau de Maturidade, Status Atual, Classificação IU, Acessou após migração SGP |
| Acesso | Escola, Diretor e Vice, Secretário Escolar, Coordenador Pedagógico, Docentes, Monitores |
| Uso | Estudantes Editados, Turmas Cadastradas, Estudantes Enturmados, Docentes Alocados, Quadros Horários Definidos, Quadros Horários Definidos por Turma, Estudantes com Frequência Enviada, Desempenhos Registrados, Diários de Classe Configurados, Calendários Cadastrados, Eventos Editados |

Apesar do nome, a tabela é **por rede**. Não há linha por escola.

## Secretarias (22 colunas)

| Bloco | Colunas, na ordem |
|---|---|
| Rede | as mesmas 10 da página Escolas |
| Acesso | Secretaria, Sec. Adjunto e Assistente, Coord. Geral e Assistente, Coord. Geral de Gestão de Pessoas e Assist., Coord. Geral Administrativo e Assist. |
| Cadastros | Escolas Cadastradas, Escolas Editadas, Profissionais Cadastrados - GPE |
| Configuração | Áreas do Conhecimento, Componentes Curriculares, Atividades Complementares, Matrizes Curriculares |

## Colunas que exigem atenção

| Coluna | O que conta de fato |
|---|---|
| Escolas Cadastradas | Só as criadas no GPE, não as migradas |
| Quadros Horários Definidos por Turma | Quadros **criados** ÷ turmas com quadro. O nome veio do Grid antigo |
| Matrizes Cadastradas (Geral) | Só publicadas |
| Matrizes Curriculares Cadastradas (Secretarias) | Publicadas e não publicadas |
| Desempenhos Registrados | Diários criados, com ou sem nota |
