# Changelog

Mudanças no modelo unificado e nos relatórios. As datas até 17/12/2026 foram reconstruídas dos cabeçalhos dos SQL, das datas dos arquivos e do histórico de trabalho. As versões anteriores do código não foram guardadas; os trechos que mudaram a regra da semana estão no fim.

## 21/12/2026: acessos da secretaria

- **`fato_gpe` v1.5 e `fato_login` v0.3:** `acessos_secretaria` passa a somar os perfis 6 a 13, como no Boletim Redes. Antes parava no 11. Nas redes ativas, a soma por rede vai de 99.213 para 107.351.
- **Métrica nova:** `acessos_coord_administrativo_assist` (perfis 12 e 13), com medida e coluna no Grid Secretarias.

## 21/12/2026: repositório

- Pastas reorganizadas por produto: modelo unificado, Boletim GPE, Grids GPE e Boletim Redes.
- Definidos os responsáveis técnicos e pelas regras de negócio.
- Primeira versão do repositório, extraída dos `.pbip` salvos. Nenhuma regra mudou.
- Regras conferidas no banco e nos três relatórios abertos: as somas fecham, e as diferenças de regra entre `fato_gpe`, `fato_escola` e `fato_rede_ano` não mudam nenhum número hoje ([resultados](docs/operacao.md#conferir-se-os-números-estão-certos)).

## Dezembro de 2026

- **17/12 · Boletim GPE:** movimentação em dois gráficos por etapa (desfechos e outras), três cards e páginas de dica com os números.
- **15/12 · `fato_movimentacao` v1.0:** tabela nova, uma linha por alteração feita pela planilha de movimentação.
- **15/12 · `fato_gpe`, bloco movimentação v1.1:** passa a contar matrículas de fato alteradas. A v1.0 contava linhas aceitas (4.802 contra 3.984).
- **08/12 · `fato_gpe`, bloco movimentação v1.0:** métrica `matriculas_movimentadas_planilha`.
- **03/12 · Boletim Redes:** as duas páginas montadas.
- **Até 03/12 · `dim_rede`:** porte do município, vindo da PAAR.

## Novembro de 2026

- **30/11 · `fato_rede_ano` v0.1, `dim_ano_letivo` v0.1 e `dim_grupo_acesso` v0.1:** ano letivo, janelas de 30, 60 e 90 dias e perfis um a um.
- **24/11 · `dim_escola` v0.1 e `fato_escola` v0.1:** grão de escola.
- **05/11 · `fato_gpe` v1.4.1:** métricas `matriculas_cadastradas_sgp` e `escolas_cadastradas_total`. Terceira rosca no Boletim.
- **03/11 · Correção de 13 medidas do modelo:** filtravam a métrica sem passar pela `dim_metrica` e devolviam o número de logins depois da entrada da `fato_login`. Afetou a taxa de integração, as médias por turma e as matrizes do Grid Secretarias.

## Outubro de 2026

- **27/10 · `fato_gpe` v1.4, `fato_login` v0.2, integração v0.3, `q_param_extracao` v0.3:** a semana passa a ser os **últimos 7 dias**, incluindo hoje.
- **27/10 · `fato_gpe` v1.3 e `fato_login` v0.1:** um acesso por pessoa no total; estudante e profissional migrado do SGP deixa de contar como cadastro do GPE; decidido que atividade anterior ao log não é acesso.
- **27/10 · Grids:** coluna "Acessou após migração SGP". **Boletim:** secretário escolar no lugar de coordenador pedagógico.
- **26/10 · `fato_gpe` v1.2, integração v0.2, `q_param_extracao` v0.2:** semana de segunda a domingo, com virada na terça. O acumulado da integração deixa de ser cortado no fim da semana.
- **26/10 · `fato_gpe` v1.1:** a primeira versão de um vínculo passa a valer desde a criação dele, não desde 1900.
- **23/10 · `dim_rede` v0.4:** Belém, Campo Grande e Rio de Janeiro voltam a ter termo de adesão. Dividiam o código IBGE com colégios militares federais e ficavam sem status (cerca de 169 mil estudantes).
- **23/10 · Boletim e Grids:** passam a ler o modelo unificado ([comparação dos números](docs/historico/migracao-outubro-2026.md)).
- **22/10 · Modelo unificado:** primeira versão, com `dim_rede`, `fato_gpe`, `dim_metrica` e `q_param_extracao`.

## Como a regra da semana evoluiu

O início da janela, no CTE `params`:

```sql
-- até 25/10/2026: semana de calendário (segunda 00:00)
DATE_TRUNC('week', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE()))
-- 26/10/2026: semana de calendário, com virada na terça
DATE_TRUNC('week', DATEADD(day, -1, CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))
-- desde 27/10/2026: últimos 7 dias, incluindo hoje
DATEADD(day, -6, DATE_TRUNC('day', CONVERT_TIMEZONE('UTC', 'America/Sao_Paulo', GETDATE())))
```
