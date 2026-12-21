# GPE: modelo de dados unificado

Código e documentação do modelo semântico que alimenta os relatórios de monitoramento do **GPE (Gestão Presente na Escola)**, mantido pelo NEES/UFAL.

Um único modelo no Power BI calcula cada indicador uma vez. Três relatórios leem esse modelo:

| Relatório | Para quem | O que mostra | Documentação |
|---|---|---|---|
| **Boletim GPE** | Gestão do programa | Visão nacional: acumulado e avanço dos últimos 7 dias | [boletim-gpe.md](boletim-gpe/README.md) |
| **Grids GPE** | Equipe de monitoramento | Uma linha por rede, em três tabelas: Geral, Escolas e Secretarias | [grids-gpe.md](grids-gpe/README.md) |
| **Boletim Redes** | Cada rede (devolutiva) | Duas páginas A4 sobre uma rede | [boletim-redes.md](boletim-redes/README.md) |

> **Fotografia de 21/12/2026.** O código veio dos arquivos `.pbip` salvos: modelo em 15/12, Boletim GPE em 17/12, Boletim Redes em 03/12 e Grids em 30/11. São as mesmas versões abertas no Desktop em 21/12, quando as somas foram conferidas no banco.

## Por que um modelo unificado

Antes, cada relatório tinha suas próprias consultas. O mesmo indicador era calculado em vários lugares, com regras um pouco diferentes, e os números não batiam. No modelo unificado:

- **Uma métrica, uma definição.** O acumulado e o número da semana saem da mesma consulta, então não divergem.
- **Exclusões são marcas, não cortes.** Redes de teste ou excluídas ficam no modelo com uma marca (`fl_rede_teste`, `fl_rede_excluida`), e cada relatório decide o filtro.
- **Regra geral no modelo, texto no relatório.** Rótulos, cores e textos "+N" ficam no arquivo de cada relatório.

```mermaid
flowchart LR
    RS[("Redshift<br/>banco gpe")] --> M
    SGP[("Redshift<br/>banco sgp2")] -- envios GPE → SGP --> M
    GS["Google Sheets<br/>PAAR e Gestao_Prog-GPE"] -- adesão, termo, porte --> M
    M["Modelo de Dados Unificado<br/>(importação)"] --> B["Boletim GPE"]
    M --> G["Grids GPE"]
    M --> R["Boletim Redes"]
```

## Onde está cada coisa

| Quero… | Vá para |
|---|---|
| Entender o que um número significa | [Dicionário de métricas](modelo-unificado/dicionario-metricas.md) |
| Entender uma regra (semana, acesso, origem GPE × SGP, maturidade) | [Regras de negócio](docs/regras-de-negocio.md) |
| Ver o desenho do modelo e o grão de cada tabela | [Arquitetura](modelo-unificado/README.md) e [dicionário de tabelas](modelo-unificado/dicionario-tabelas.md) |
| Consultar o banco sem cair nas armadilhas conhecidas | [Banco do GPE](docs/banco-gpe.md) |
| Atualizar, publicar ou resolver um erro | [Operação](docs/operacao.md) |
| Mudar uma consulta ou criar uma métrica | [CONTRIBUTING](CONTRIBUTING.md) |
| Registrar ou consultar uma definição | [Definições e decisões](docs/definicoes.md) |
| Ver o que está em aberto | [Pendências](docs/pendencias.md) |
| Saber o que mudou e quando | [CHANGELOG](CHANGELOG.md) |

Cada produto tem a sua pasta, com a documentação no `README.md` dela:

```
modelo-unificado/   o modelo semântico que alimenta os três relatórios, e os dicionários
boletim-gpe/        relatório nacional
grids-gpe/          tabelas por rede
boletim-redes/      devolutiva de cada rede
docs/               o que vale para todos: regras, banco, operação, decisões, pendências
tools/  config/     script que extrai, monta e confere o código, e o exemplo de parâmetros
```

Dentro de cada produto:

```
tmdl/         definição exportada do .pbip (a fonte das pastas abaixo)
sql/          consultas ao banco, prontas para o DBeaver
powerquery/   código M; «arquivo.sql» marca onde o SQL entra
dax/          medidas e tabelas calculadas
fundo/        fundo SVG das páginas
legado/       consultas do painel antigo, só para referência
```

## Regras que evitam erro

1. **Semana = últimos 7 dias, incluindo hoje**, no horário de Brasília.
2. **Acesso = login registrado** desde 22/12/2025. Atividade anterior não conta como acesso.
3. **Filtre a métrica por `dim_metrica[cd_metrica]`**, nunca por `fato_gpe[cd_metrica]`, ao usar `[Valor Acumulado]`. O segundo caminho devolve o total de logins.
4. **Origem GPE + origem SGP = total.** Quem veio da migração do SGP não conta como cadastro do GPE.
5. **O SQL não tem linhas em branco.** O DBeaver e o Power BI tratam a linha em branco como fim da instrução.

## O que não entra no repositório

Endereço do banco, IDs das planilhas, nome do workspace, usuários, senhas e dados de redes, estudantes ou profissionais. No código aparecem marcadores como `{{REDSHIFT_HOST}}`. Os valores reais ficam em `config/parametros.local.json`, que o Git ignora. O comando `python tools/gpe_repo.py verificar` acusa vazamentos.

## Responsáveis

| Papel | Quem |
|---|---|
| Técnico | Gabriel Costa (gabriel.costa@nees.ufal.br) |
| Regras de negócio | Gabriel Costa e Fabíola Peres (fabiola.peres@nees.ufal.br), em conjunto com a equipe do GPE |
