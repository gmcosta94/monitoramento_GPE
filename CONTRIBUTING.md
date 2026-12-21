# Como alterar o modelo e os relatórios

## Fluxo

1. **Abra uma issue** com a pergunta de negócio, o grão (rede, escola, matrícula, estudante) e o relatório afetado.
2. **Crie uma branch**: `metrica/…`, `correcao/…` ou `relatorio/…`.
3. **Teste o SQL no banco** (DBeaver) antes de levar para o Power BI. Confira linhas × distintos, soma das partes = total e o efeito dos filtros de exclusão.
4. **Altere no Power BI Desktop** e salve o `.pbip`. O arquivo que manda é o do Power BI, não o do repositório.
5. **Traga para o repositório:**
   ```
   python tools/gpe_repo.py importar --origem "<pasta que contém 'Modelo de Dados Unificado - GPE', 'Boletim GPE' etc.>"
   python tools/gpe_repo.py verificar
   ```
6. **Atualize a documentação**: `modelo-unificado/metricas_regras.csv`, o `README.md` do relatório e o [CHANGELOG](CHANGELOG.md). Regra de negócio nova entra em [definições](docs/definicoes.md).
7. **Abra o pull request** com os números antes e depois, e o horário da extração.
8. **Publique** seguindo [operação](docs/operacao.md) e só então faça o merge. A `main` deve refletir o que está publicado.

Na primeira vez, copie `config/parametros.exemplo.json` para `config/parametros.local.json` e preencha. Sem os valores reais, o `importar` não tem como trocá-los por marcadores.

## Criar uma métrica no `fato_gpe`

1. **SQL:** novo CTE com as 6 colunas (`co_rede`, `cd_metrica`, `vl_acumulado`, `vl_semana`, `dt_primeira_utc`, `dt_ultima_utc`) e uma linha no `UNION ALL` do CTE `fato`.
2. **Só métricas que somam entre redes.** Para média ou percentual, crie o numerador e o denominador e divida no DAX.
3. **`dim_metrica`:** uma linha no `#table`, com nome, grupo, ordem e nome de exibição.
4. **`modelo-unificado/metricas_regras.csv`:** uma linha com a regra. O `verificar` falha se faltar.
5. **Relatório:** use `[Valor Acumulado]`, `[Valor Semana]`, `[Redes com Registro]` e `[Redes Novas na Semana]` com filtro em `dim_metrica[cd_metrica]`. Em geral não é preciso criar medida.

## Onde cada lógica mora

| Lógica | Lugar |
|---|---|
| Regra de contagem, filtro de exclusão, janela de tempo | SQL |
| Cruzamento com as planilhas Google | M da `dim_rede` |
| Razões e contagens gerais, úteis a mais de um relatório | `Medidas - Modelo` |
| Texto, cor, rótulo, "+N", formato de um visual | Tabela de medidas do relatório |

Um relatório não deve ter consulta própria ao banco. Isso cria um segundo número e uma dependência extra de gateway.

## Padrão de SQL

- Palavras-chave em maiúsculas; CTEs nomeados pelo conteúdo; um grão por CTE; tabelas com `public.`.
- **Nenhuma linha em branco** dentro da consulta.
- Cabeçalho com nome, versão, data, grão e o que mudou. Suba a versão a cada mudança de regra.
- Comentários com aspas tipográficas (“ ”), porque aspas retas precisam ser duplicadas no M.
- Comparações de data em UTC; datas de saída em horário de Brasília.

## Lógica repetida: mude em todos os lugares

O Redshift não tem uma view para isso ainda, então o mesmo trecho existe em mais de um arquivo:

| Trecho | Arquivos |
|---|---|
| Janela de 7 dias (`params`) | `q_fato_gpe`, `q_fato_login`, `q_fato_integracao`, `q_fato_gpe_movimentacao`, `q_fato_movimentacao`, `q_param_extracao` |
| Vínculo versionado (`vinculo_versoes`) | `q_fato_gpe`, `q_fato_login`, `q_fato_escola`, `q_fato_rede_ano` |
| Grupos de função e perfil | `q_fato_gpe`, `q_fato_login`, `q_fato_escola`, `q_fato_rede_ano`, `dim_grupo_acesso` |
| Etapa de ensino | `q_fato_gpe`, `q_fato_rede_ano`, `q_fato_movimentacao` |
| Movimentação pela planilha | `q_fato_gpe_movimentacao`, `q_fato_movimentacao` |

## Script `tools/gpe_repo.py`

| Comando | O que faz |
|---|---|
| `importar --origem PASTA` | Copia os TMDL dos `.pbip`, troca valores sensíveis por marcadores e gera SQL, M, DAX e dicionários |
| `gerar` | Refaz os arquivos gerados a partir do `tmdl/` de cada produto |
| `verificar` | Confere arquivos em dia, SQL idêntico ao do modelo, métricas documentadas, segredos e links |
| `montar fato_gpe` | Imprime o M completo com o SQL dentro, pronto para o Editor Avançado |

Precisa só do Python 3.9 ou mais novo, sem instalar nada.
