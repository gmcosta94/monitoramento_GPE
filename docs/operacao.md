# Operação

## Publicar o modelo unificado

1. No Desktop, **atualize tudo**, não só as tabelas alteradas. Se cada tabela tiver uma foto diferente, a data de referência sai antes do último acesso.
2. Salve o `.pbip` e publique no workspace de monitoramento.
3. No serviço, dispare uma atualização e espere terminar.
4. Abra os três relatórios e confira a data de referência e alguns números.
5. Traga a mudança para o repositório ([CONTRIBUTING](../CONTRIBUTING.md)).

Coluna ou tabela nova só aparece nos relatórios depois disso. Neles, use **Atualizar** no Desktop para recarregar a estrutura.

## Publicar um relatório

Os relatórios leem o modelo publicado. Publicar um relatório não muda nenhum dado do modelo. Depois de publicar, confira a credencial da conexão com o modelo unificado (ver abaixo).

## Editar arquivos do `.pbip` direto na pasta

Funciona para mudanças grandes, como dezenas de visuais. Cuidados:

- **Feche o arquivo no Desktop antes.** Ao salvar, ele sobrescreve o que foi editado por fora.
- Faça uma cópia da pasta antes.
- O TMDL usa tabulação como indentação e pode vir com fim de linha do Windows.

## Problemas conhecidos

| Sintoma | Causa | Solução |
|---|---|---|
| Todos os visuais do Boletim ou dos Grids falham no serviço, mas funcionam no Desktop | A conexão com o modelo unificado está com autenticação *Workspace identity*, e o workspace não tem identidade | Configurações do modelo do relatório → credenciais da fonte de dados → trocar para OAuth2 e entrar com uma conta que tenha acesso |
| O mesmo erro logo depois de alguém assumir o modelo unificado | Mudou o dono do modelo (*Take over*) | Reassumir o modelo e revisar gateway e credenciais das planilhas |
| Leitor vê erro de permissão | O relatório consulta o modelo com a identidade do leitor | Dar permissão de leitura ou *Build* no modelo unificado |
| Atualização do Desktop trava | Há uma caixa de aprovação de consulta nativa aberta, às vezes atrás da janela | Aprovar a consulta |
| Atualização falha no serviço | Gateway fora do ar ou credencial vencida (Redshift ou Google) | Conferir em "Gerenciar conexões e gateways" |
| Uma métrica mostra o número de logins, ou uma média mostra 1,0 | Filtro em `fato_gpe[cd_metrica]` em vez de `dim_metrica[cd_metrica]` | [Arquitetura](../modelo-unificado/README.md#por-que-existe-a-fato_login) |
| Erro "dim_rede com co_rede duplicado" | Município repetido na Gestao_Prog-GPE | Corrigir a planilha |
| No lugar das barras da movimentação aparece texto começando com `data:image` | A medida perdeu a categoria "URL da imagem" | Reaplicar a categoria em `Mov SVG Desfechos` e `Mov SVG Outras` |
| A dica do gráfico mostra código em vez de números | O gráfico perdeu o vínculo com a página de dica | Gráfico → Geral → Dicas → Página de relatório → página "Dica - …" |
| Erro de conexão com o banco | Túnel fechado | Abrir o túnel |

## Conferir se os números estão certos

Com a mesma extração, estas igualdades devem valer. Conferidas em 21/12/2026, por volta das 17h25, com a regra de cada consulta aplicada direto no banco, em todas as redes.

| Igualdade | Vale para | Em 21/12/2026 |
|---|---|---|
| `_gpe` + `_sgp` = `_total` | profissionais | 120.936 + 130.718 = 251.654 ✅ |
| | estudantes | 353.817 + 1.517.585 = 1.871.402 ✅ |
| | matrículas | 436.565 + 1.639.864 = 2.076.429 ✅ |
| Infantil + Fundamental + Médio + EJA + Profissional + AEE + não mapeada = `matriculas_ativas` | matrículas por etapa | 2.076.519 ✅ |
| `matriculas_ativas` − `matriculas_cadastradas_total` = matrículas sem histórico | carga anterior ao histórico | 90 ✅ (as mesmas 90 de 05/11) |
| `matriculas_etapa_nao_mapeada` = 0 | item novo no catálogo se for maior | 0 ✅ |
| Soma de `frequencias_enviadas` na `fato_escola` = `fato_gpe` | frequência por escola × por rede | 13.552.422 ✅ |
| `matriculas_movimentadas_planilha` = `[Matrículas Movimentadas]` | dois cálculos da mesma regra | 6.683 ✅ |
| `fato_rede_ano` com ano 0 = `fato_gpe` | métricas com o mesmo nome | Frequências, matrículas e estudantes com frequência, e estudantes com desempenho: iguais ✅. As demais usam os mesmos filtros nos dois SQL e não foram medidas uma a uma |

**Nos relatórios abertos no Desktop** (extração de 21/12): as três roscas do Boletim fecham com o centro, e os totais de acessos do Boletim e dos Grids são iguais (364.579). Em uma rede do Boletim Redes, escolas, estudantes, matrículas por etapa, enturmados, turmas e registros cadastrados na integração bateram com o banco.

O Boletim mostra números um pouco menores que os da tabela acima, porque filtra adesão e rede de teste.

Nunca compare extrações de momentos diferentes: o banco muda em minutos.
