# Modelo de dados unificado

O modelo semântico publicado que alimenta o Boletim GPE, os Grids GPE e o Boletim Redes. Veja também o [dicionário de métricas](dicionario-metricas.md), o [dicionário de tabelas](dicionario-tabelas.md) e as [regras de negócio](../docs/regras-de-negocio.md).

## Camadas

| Camada | O que é | Onde |
|---|---|---|
| Origem | Redshift (`gpe` e `sgp2`, no mesmo cluster) e duas planilhas Google | [Banco do GPE](../docs/banco-gpe.md) |
| Consultas | Uma consulta nativa por tabela do modelo | [`sql/`](sql/) |
| Modelo unificado | Modelo semântico em importação, publicado no serviço | [`tmdl/`](tmdl/) |
| Relatórios | Modelos compostos: DirectQuery para o modelo publicado, mais uma tabela local de medidas | [Boletim GPE](../boletim-gpe/), [Grids GPE](../grids-gpe/) e [Boletim Redes](../boletim-redes/) |

Os relatórios leem o modelo **publicado**, não o arquivo aberto no Desktop. Mudou o modelo? Os relatórios só enxergam depois da publicação e da atualização.

## Modelo

```mermaid
erDiagram
    dim_rede ||--o{ fato_gpe : co_rede
    dim_rede ||--o{ fato_login : co_rede
    dim_rede ||--o{ fato_rede_ano : co_rede
    dim_rede ||--o{ fato_movimentacao : co_rede
    dim_rede ||--o{ dim_escola : co_rede
    dim_escola ||--o{ fato_escola : co_escola
    dim_metrica ||--o{ fato_gpe : cd_metrica
    dim_metrica ||--o{ fato_login : cd_metrica
    dim_ano_letivo ||--o{ fato_rede_ano : nu_ano_letivo
    dim_grupo_acesso ||--o{ fato_rede_ano : cd_grupo
```

`q_param_extracao` não se relaciona com nada: guarda a data da extração e os limites da semana, para rótulos.

| Tabela | Uma linha por | Para que serve | Versão do SQL |
|---|---|---|---|
| `dim_rede` | rede, inclusive excluídas e de teste | Filtros, localização, termo de adesão, classificação IU, porte, grau de maturidade | v0.4 |
| `dim_escola` | escola, inclusive excluídas | Nome, INEP, situação, origem do cadastro | v0.1 |
| `dim_metrica` | métrica | Catálogo: nome, grupo, ordem, marca de maturidade | em M |
| `dim_ano_letivo` | ano com 10.000 matrículas ou mais, mais a linha 0 (todos) | Segmentação do Boletim Redes | v0.1 |
| `dim_grupo_acesso` | perfil de secretaria ou grupo de função escolar | Eixo dos gráficos de acesso do Boletim Redes | em M |
| `fato_gpe` | rede × métrica | Acumulado, últimos 7 dias, primeira e última ocorrência | GPE v1.4.1, integração v0.3, movimentação v1.1 |
| `fato_login` | login × rede × grupo de acesso | Contar cada login uma vez nos totais | v0.2 |
| `fato_escola` | escola × métrica | Janelas de 30, 60 e 90 dias por escola | v0.1 |
| `fato_rede_ano` | rede × métrica × grupo × ano letivo | Janelas e recorte por ano para o Boletim Redes | v0.1 |
| `fato_movimentacao` | alteração de matrícula feita pela planilha | Seção de movimentação do Boletim GPE | v1.0 |

Colunas e relacionamentos completos: [dicionário de tabelas](dicionario-tabelas.md).

## Por que o `fato_gpe` é "comprido"

Cada métrica é uma **linha** (`cd_metrica`), não uma coluna. Assim:

- uma métrica nova não muda a estrutura da tabela nem exige medida nova;
- as mesmas quatro medidas servem para todas: `[Valor Acumulado]`, `[Valor Semana]`, `[Redes com Registro]`, `[Redes Novas na Semana]`;
- um visual escolhe a métrica com um filtro em `dim_metrica`.

O custo: só cabem métricas que **somam entre redes**. Médias e percentuais guardam numerador e denominador e são divididos no DAX.

## Por que existe a `fato_login`

Uma pessoa pode ter vínculo em várias redes. Somando o `fato_gpe`, o login dela contaria uma vez por rede. Por isso `[Valor Acumulado]` verifica se há linhas na `fato_login` para o contexto e, havendo, conta logins distintos:

```dax
IF ( ISEMPTY ( fato_login ), SUM ( fato_gpe[vl_acumulado] ), DISTINCTCOUNT ( fato_login[id_login] ) )
```

**Consequência prática:** o filtro de métrica precisa vir de `dim_metrica`, que alcança as duas tabelas. Um filtro direto em `fato_gpe[cd_metrica]` não chega à `fato_login`, e a medida devolve logins no lugar da métrica pedida. Esse erro já aconteceu em 13 medidas ([CHANGELOG, 03/11/2026](../CHANGELOG.md)).

## Planilhas Google na `dim_rede`

| Planilha | Chave | Colunas usadas |
|---|---|---|
| PAAR | Código da Rede = `co_rede` | Classificação IU, Prioridade, GPE_Adesao, Regiao, Porte segundo IBGE |
| Gestao_Prog-GPE | Cod. IBGE = `co_ibge_chave` | Status Atual (termo de adesão) |

A segunda planilha só tem o código do município. A `co_ibge_chave` é preenchida apenas para redes **municipais**: a ativa ou, se não houver ativa, a excluída. Em 23/10/2026 havia 2.952 chaves, todas distintas, em 2.967 redes. O M interrompe a carga com erro se o cruzamento duplicar alguma rede.
