# Banco do GPE: referência técnica

Referência do schema `gpe.public` no Redshift: joins, dicionários, regras e armadilhas. A numeração das seções é fixa, porque os comentários dos SQL citam "Base §x".

- **Confiança:** ✅ validado no banco em 19/10/2026 · 🟡 vindo de conversa, não revalidado · ❓ em aberto.
- **Volumes são a foto de 19/10/2026.** O banco é carregado em tempo real. Registre sempre o momento da extração e não compare números de momentos diferentes.
- As métricas do modelo atual estão no [dicionário de métricas](../modelo-unificado/dicionario-metricas.md). A §5 descreve as consultas antigas e fica como histórico.

---

## 0. Regras de ouro (ler antes de qualquer query)

1. **Filtro de registro ativo:** `fl_excluido = 'false'` — é **string** (`character varying`), não boolean. Valores possíveis: `'true'`/`'false'`. ✅
2. **Filtrar exclusão em TODAS as tabelas do caminho, não só na tabela-fato.** 466.970 matrículas ativas estão em escolas excluídas de redes excluídas (ver §6.1). ✅
3. **Sempre filtrar `nu_ano_letivo`** em `tb_matricula`: a base mistura 2025 (~1,23M) e 2026 (~663K) + lixo (0, 2014–2024, 2027, NULL). ✅
4. **Timestamps estão em UTC.** Janela semanal em horário de Brasília = `segunda 03:00 UTC → segunda seguinte 03:00 UTC`. ✅
5. **`tb_turma_componente_professor.co_professor` = `co_profissional_vinculo`**, não `co_profissional` (ver §6.2). ✅
6. **`NULL <> 'GPE'` não é TRUE.** Para separar origem, usar `COALESCE(source_app, 'SGP')`. ✅
7. **SQL sem linhas em branco** dentro da query (DBeaver/Power BI tratam linha em branco como fim de statement).
8. **Grão:** montar CTEs em 1 linha por entidade (matrícula, profissional) e só então agregar por rede. `COUNT(DISTINCT)` escondendo fan-out é sinal de grão errado.

---

## 1. Acesso e infraestrutura

| Item | Valor |
|---|---|
| Engine | Amazon Redshift |
| Bancos | `gpe` e `sgp2` no **mesmo cluster** |
| Schema GPE | apenas `public` (164 tabelas em 19/10/2026) ✅. Não existe `monitoramento` no `gpe` |
| Porta | 5439 |
| Acesso | Por túnel. Endereço, usuário e procedimento ficam fora do repositório: peça à equipe |

**Gotchas de ferramenta (Redshift):**
- `LISTAGG` / funções sobre `information_schema` falham com "not supported on Redshift tables" (são leader-node). Listar tabelas com `SELECT tablename FROM pg_tables WHERE schemaname='public'` e colunas com `information_schema.columns` **sem** LISTAGG.
- Busca de colunas por padrão: `SELECT table_name, column_name FROM information_schema.columns WHERE column_name ILIKE '%x%'`.
- Power BI: conector nativo Redshift não tem campo "SQL statement" → usar `Value.NativeQuery(..., [EnableFolding=true])` no Advanced Editor, com nomes qualificados (`public.tabela`). Erro `42501 permission denied` = usuário/`search_path` diferente do DBeaver; `DROP/CREATE` de tabela revoga grants.

### Cross-database `gpe` ↔ `sgp2` ✅
**Funciona** com nome em 3 partes a partir de uma conexão no `gpe`:
```sql
SELECT COUNT(*) AS n, COUNT(g.co_instituicao_sgp) AS com_sgp, COUNT(s.co_instituicao) AS match_sgp2
FROM public.tb_instituicao g
LEFT JOIN sgp2.institucional.tb_instituicao s ON s.co_instituicao = g.co_instituicao_sgp
```
Resultado: 2.967 redes, 2.964 com `co_instituicao_sgp`, 2.964 casando no SGP2.
> A consulta roda conectada ao `gpe`, com nome em 3 partes.

---

## 2. Mapa do modelo (principais entidades)

```
tb_instituicao (REDE)  ← co_instituicao
   └── tb_escola (co_instituicao)                      67.613 ativas / 77.885
         ├── tb_matricula (co_escola)                  1.897.791 ativas
         │     ├── tb_estudante (co_estudante)
         │     ├── tb_matricula_historico (co_matricula)
         │     ├── tb_frequencia_estudante_aula (co_matricula)
         │     └── tb_turma_matricula (co_matricula_id) ─┐
         └── tb_turma (co_escola)                        │  7.247 ativas
               ├── tb_turma_matricula (co_turma_id) ◄────┘  115.733 ativas
               ├── tb_turma_componente_curricular (co_turma)
               ├── tb_turma_componente_professor (co_turma_id, co_componente_curricular, co_professor→vínculo)
               └── tb_diario_desempenho (co_turma)
tb_profissional (co_usuario) ── tb_profissional_vinculo (co_profissional, co_instituicao, co_escola, co_funcao_id)
tb_historico_login_usuario (id, co_usuario, last_login)
```

### 2.1 Chaves e joins validados

| De | Para | Join |
|---|---|---|
| `tb_escola` | rede | `tb_escola.co_instituicao = tb_instituicao.co_instituicao` |
| `tb_matricula` | escola | `co_escola` (0 matrículas órfãs ✅) |
| `tb_matricula_historico` | matrícula | **`co_matricula`** (nunca `co_escola` — gera produto cartesiano; bug real que inflou 238K→349K) |
| `tb_turma_matricula` | matrícula / turma | `co_matricula_id = tb_matricula.co_matricula` / `co_turma_id = tb_turma.co_turma` |
| `tb_turma_componente_professor` | turma | `co_turma_id = tb_turma.co_turma` |
| `tb_turma_componente_professor` | vínculo | **`co_professor = tb_profissional_vinculo.co_profissional_vinculo`** ✅ |
| `tb_turma_componente_curricular` × professor | — | por `co_turma` **e** `co_componente_curricular` |
| `tb_frequencia_estudante_aula` | matrícula | `co_matricula` (também tem `co_diario_aula`) |
| `tb_diario_classe_configuracao` | escola | `co_escola_id` |
| `tb_historico_login_usuario` | profissional | `co_usuario = tb_profissional.co_usuario` → vínculo por `co_profissional` |
| `tb_instituicao` | SGP2 | `co_instituicao_sgp = sgp2.institucional.tb_instituicao.co_instituicao` |
| geografia da rede | — | `tb_instituicao.co_endereco → tb_endereco.co_municipio → tb_municipio.co_uf → tb_uf` |

> ⚠️ **Não existe `co_rede` em nenhuma tabela do GPE.** "Rede" = `co_instituicao` (alias `co_rede` nas queries). `nu_identificacao_matricula_rede` é número de matrícula, não rede.

### 2.2 Rede (`tb_instituicao`) ✅
- 2.968 registros; 2.661 ativos, **307 excluídos** (21/12/2026). Em 19/10 eram 2.967, com 238 excluídos.
- Todos com `co_tipo_instituicao = 2` ("Outros"); dependência: 2.957 Municipal, 10 Federal.
- `tb_tipo_instituicao`: 1 = MEC, 2 = Outros. (Diferente do SGP2, onde 2 = Secretaria e 3 = Escola.)

---

## 3. Dicionários de domínio

### 3.1 Funções (`tb_funcao`, ligada por `tb_profissional_vinculo.co_funcao_id`) ✅

| co_funcao | Nome | tp_funcao |
|---|---|---|
| 0 | Não aplicável | escola |
| 1 | Docente | escola |
| 2 | Tradutor(a) e Intérprete de Libras | escola |
| 3 | Guia-Intérprete | escola |
| 4 | Auxiliar/assistente educacional | escola |
| 5 | Docente titular – coord. de tutoria EaD | escola |
| 6 | Profissional de apoio (Lei 13.146/2015) | escola |
| 7 | Profissional/monitor de atividade complementar | escola |
| 8 | Docente tutor(a) – auxiliar EaD | escola |
| 9 | Instrutor(a) de educação profissional | escola |
| 10 | Diretor(a) | escola |
| 11 | Coordenador(a) Pedagógico(a) | escola |
| 12 | Secretário(a) Escolar | escola |
| 14 | Gestor(a) | **secretaria** |
| 15 | Merendeira | escola |
| 16 | Vice Diretor(a) | escola |
| 17 | Auxiliar na escola | escola |
| 20 | Outros | escola |
| 99 | Outros | **secretaria** |

**Agrupamentos usados no painel de acessos** (definidos nas queries originais do time):
- Gestão escolar: `IN (1, 5, 7, 8, 10, 11, 12, 16)`
- Diretor + vice: `IN (10, 16)` · Coord. pedagógico: `= 11` · Docentes: `IN (1, 5, 8)`
- ❓ "Gestão escolar" inclui docentes e monitor (1,5,7,8) — confirmar se é intencional.

### 3.2 Etapa de ensino ✅

Modelo previsto: `tb_matricula.co_etapa_ensino_item → tb_etapa_ensino_item_relacao → tb_etapa_ensino`. **A ponte está quebrada** (estado em 19/10/2026):

| co_etapa_ensino | Nome | Excluída | Itens na ponte |
|---|---|---|---|
| 1 | Educação Infantil | não | só 56 (faltam 1, 2, 3) |
| 2 | EF – Anos Iniciais | não | 4–7, 12–17, 22–24, 43, 46, 51, 56, 65, 69, 72, 73 |
| 3 | EF – Anos Finais | não | 8–13, **18 (5º ano — errado)**, 19–24, 41, 43, 46, 51, 56, 65, 70, 72, 73 |
| 4–8 | Ensino Médio (várias) / EJA EM | **sim** | nenhum |

Problemas: EI sem creche/pré (~500K matrículas somem); EM inexistente (itens 25–38 sem etapa); 5º ano em Anos Finais; itens multi (12, 13, 22, 23, 24, 56, EJA combinados) duplicam em 2–3 etapas. JOIN ingênuo: ~64K linhas duplicadas e ~567K matrículas perdidas.
> ❌ A orientação recebida de que "etapas 4 a 8 = Ensino Médio" **não funciona**: estão excluídas e sem itens.

**Solução validada — CASE direto no item (usar sempre, de preferência como `dim_etapa_ensino_item` no PBI ou view):**
```sql
CASE
    WHEN m.co_etapa_ensino_item IN (1, 2, 3)                                            THEN 'EI'          -- creche, pré, unificada
    WHEN m.co_etapa_ensino_item IN (14, 15, 16, 17, 18, 4, 5, 6, 7)                     THEN 'AI'          -- EF9 1º-5º | EF8 1ª-4ª
    WHEN m.co_etapa_ensino_item IN (19, 20, 21, 41, 8, 9, 10, 11)                       THEN 'AF'          -- EF9 6º-9º (41=9º ano) | EF8 5ª-8ª
    WHEN m.co_etapa_ensino_item IN (12, 13, 22, 23, 24, 56)                             THEN 'EF_MULTI'    -- multi, correção de fluxo, multietapa
    WHEN m.co_etapa_ensino_item BETWEEN 25 AND 38                                       THEN 'EM'          -- regular, técnico integrado, normal
    WHEN m.co_etapa_ensino_item IN (43, 44, 46, 47, 51, 58, 60, 61, 65, 69, 70, 72, 73) THEN 'EJA_FUND'
    WHEN m.co_etapa_ensino_item IN (45, 48, 62, 63, 67, 71, 74)                         THEN 'EJA_MEDIO'
    WHEN m.co_etapa_ensino_item IN (39, 40, 64, 68)                                     THEN 'EDU_PROF'
    WHEN m.co_etapa_ensino_item = 0                                                     THEN 'AEE_ATIV_COMPL'
    ELSE 'OUTROS'                                                                                          -- inclui 75-86 (superior/pós)
END AS sg_grupo_etapa
```
- Itens 75–86 (superior/pós/residência) existem no catálogo — provavelmente para escolaridade de profissional, não matrícula.
- Correção a pedir ao time GPE: incluir 1, 2, 3 na etapa 1; mover 18 para etapa 2; reativar uma etapa de EM e ligar 25–38. Mesmo corrigida, itens multi continuariam duplicando.
- `EF_MULTI`: alocar a Iniciais/Finais é decisão de negócio — não distribuir sem regra.

---

## 4. Histórico, origem e datas (crítico para "novos na semana" e GPE vs SGP)

### 4.1 Composição de `tb_matricula_historico` e `tb_profissional_historico` ✅

| Tabela | source_app | Operação | history_change_reason | Linhas | Período (`history_date`, UTC) |
|---|---|---|---|---|---|
| matrícula | NULL | INSERT | Sincronização inicial do histórico | 1.032.035 | 29/12/2025 (~7 min) |
| matrícula | SGP | INSERT | sincronizando histórico | 604.860 | 29/01 → 21/09/2026 |
| matrícula | GPE | INSERT | — | 262.032 | 24/12/2025 → hoje |
| matrícula | GPE | UPDATE | — | 238.429 | 22/12/2025 → hoje |
| profissional | NULL | INSERT | Sincronização inicial do histórico | 67.363 | 29/12/2025 |
| profissional | SGP | INSERT | sincronizando histórico | 59.427 | 29/01 → 21/09/2026 |
| profissional | GPE | INSERT | — | 101.142 | 23/12/2025 → hoje |
| profissional | GPE | UPDATE | — | 211.861 | 22/12/2025 → hoje |
| profissional | SIM | INSERT | — | 2.906 | 21/09 → 08/10/2026 |

Leituras:
- **UPDATE só existe com `source_app = 'GPE'`** → "editadas GPE" = "editadas total". - **NULL = carga inicial vinda do SGP.** Na prática é SGP. Usar `COALESCE(source_app, 'SGP')`. Esse foi o bug dos 67.363 profissionais "sumindo" da soma GPE + não-GPE.
- 2 profissionais têm INSERT em GPE e SGP ao mesmo tempo → soma GPE + SGP passa o total em 2; para fechar exato, regra de prioridade (ex.: GPE ganha).
- `SIM` é uma origem nova (set–out/2026). ❓ Confirmar o que é.

### 4.2 Qual data usar
- **`history_date`** = data real de entrada no GPE. Usar para "cadastrados na semana".
- **`dt_criacao` no histórico de migrados guarda a data original do SGP** (ex.: 2024) — não usar para entrada no GPE.
- `tb_turma_matricula`, `tb_turma_componente_professor`, `tb_frequencia_estudante_aula`, `tb_area_conhecimento`, `tb_componente_curricular`, `tb_diario_*`: usar `dt_criacao`.
- `tb_calendario`: usar **`dt_publicacao`** (só conta `st_calendario = 'publicado'`).
- `tb_matriz_curricular`: não tem data de publicação → `dt_criacao` + `st_situacao_matriz = 'publicada'`.
- **Login começa em 22/12/2025** (`tb_historico_login_usuario.last_login` mín.). Por isso as queries têm o bloco `atividade_pre_log` com corte `< '2025-12-22'`.
  - ⚠️ Esse bloco marca praticamente toda rede migrada do SGP (escolas/profissionais têm `dt_criacao` antiga) — indica "migrada antes de dez/25", não "acessou".

### 4.3 Semana
> **Mudou em 27/10/2026.** Nos relatórios, "semana" passou a ser os últimos 7 dias, incluindo hoje. Ver [regras de negócio §2](regras-de-negocio.md#2-janelas-de-tempo). O texto abaixo vale só para as consultas antigas.
- Semana = segunda 00:00 → segunda seguinte, horário de Brasília. Como o banco está em UTC: `dt_ini = '<segunda> 03:00'::timestamp`, `dt_fim = dt_ini + 7 dias`.
- Duas lógicas distintas no painel semanal:
  - **(A) Volume da semana** — registros/entidades com atividade na janela.
  - **(B) "+N redes"** — redes cuja **primeira ocorrência** (`MIN(data)`) caiu na janela.
- Cálculo com CTE `params` + `CROSS JOIN params p`.

---

## 5. Métricas do Painel GPE (por rede) — definições validadas

> **Histórico.** Esta seção descreve as consultas dos painéis antigos ([Boletim](../boletim-gpe/legado/) e [Grids](../grids-gpe/legado/)). O modelo unificado mudou várias destas regras: acessos por vínculo vigente, enturmados em estudantes, docentes em pessoas, origem com precedência do SGP. Vale o [dicionário de métricas](../modelo-unificado/dicionario-metricas.md).

| Métrica | Fonte / regra |
|---|---|
| `acessos*` | `tb_historico_login_usuario` → `tb_profissional` (co_usuario) → `tb_profissional_vinculo`; filtro por `co_funcao_id` (§3.1) |
| `calendarios_cadastrados` | `tb_calendario` com `st_calendario = 'publicado'` |
| `areas_conhec_cadastradas` | `tb_area_conhecimento` |
| `componentes_cadastrados` | `tb_componente_curricular` com `co_instituicao IS NOT NULL` |
| `matrizes_cadastradas` | `COUNT(DISTINCT co_matriz_curricular)` com `st_situacao_matriz = 'publicada'` |
| `profissionais_cadastrados_total/gpe` | `tb_profissional_historico` INSERT × vínculo; GPE = `source_app = 'GPE'` |
| `estudantes_cadastrados_total/gpe` | `tb_matricula_historico` INSERT → `tb_matricula` por **co_matricula** → escola |
| `estudantes_enturmados` | `tb_turma_matricula.co_matricula_id = tb_matricula.co_matricula` (direto) |
| `estudantes_com_frequencia_enviada` | `COUNT(DISTINCT tfea.co_matricula)` — conta matrículas, não estudantes |
| `desempenhos_registrados` | `tb_diario_desempenho` → turma → escola |
| `docentes_alocados` | `tb_turma_componente_professor` → turma → escola (**ver §6.2**) |
| `diario_classe_configurado` | `tb_diario_classe_configuracao` → escola por `co_escola_id` |
| Nível da rede (G1–G7) | fonte externa ao banco (PBI) |
| Ranking "Frequência" | = `estudantes_com_frequencia_enviada` |

**Frequência — padrões:**
- `frequencias_editadas`: `DATEDIFF('second', dt_criacao, dt_atualizacao) > 1`.
- Estudantes **sem** frequência: âncora em `tb_matricula` + `LEFT JOIN tb_frequencia_estudante_aula ... WHERE tfea.co_matricula IS NULL`. Regra: aluno com várias matrículas conta como "sem frequência" se ao menos uma não tiver registro.
- Ao trocar `INNER` por `LEFT JOIN`, envolver contagens com `CASE WHEN tfea.co_matricula IS NOT NULL`.
- Redshift resolve alias no mesmo SELECT (ex.: `frequencias_enviadas / NULLIF(estudantes_com_frequencia_enviada, 0)`).

**Ciclo completo de turma** (jul/2026):
- Turma com ciclo completo = `componentes_vinculados > 0 AND componentes_com_professor = componentes_vinculados`.
- `componentes_vinculados` = componentes em `tb_turma_componente_curricular`; `componentes_com_professor` = os que têm linha em `tb_turma_componente_professor` (join por `co_turma` + `co_componente_curricular`, ambos `fl_excluido = 'false'`).
- Variantes: `turmas_ciclo_completo`, `..._com_alunos` (≥1 enturmado), `..._com_freq` (≥1 enturmado com frequência).
- ~21% de `tb_turma_componente_professor` está soft-deleted (59.283 → 46.573 ativos) ✅.

**CTE de redes padrão:**
```sql
redes AS (
    SELECT
        tbi.co_instituicao                AS co_rede,
        dep.no_dependencia_administrativa AS dep_adm,
        tbi.co_instituicao_sgp            AS co_rede_sgp,
        tbi.no_instituicao                AS no_rede,
        uf.no_uf                          AS uf,
        tbm.no_municipio                  AS municipio
    FROM public.tb_instituicao tbi
    INNER JOIN public.tb_dependencia_administrativa dep ON tbi.co_dependencia_administrativa = dep.co_dependencia_administrativa
    LEFT JOIN public.tb_endereco  tbe ON tbi.co_endereco  = tbe.co_endereco
    LEFT JOIN public.tb_municipio tbm ON tbe.co_municipio = tbm.co_municipio
    LEFT JOIN public.tb_uf        uf  ON tbm.co_uf        = uf.co_uf
    WHERE tbi.fl_excluido = 'false'   -- ❓ não estava nas versões anteriores; ver §6.1
)
```

**Matrículas por rede × etapa (padrão de grão correto):**
```sql
WITH mat AS (
    SELECT
        m.co_matricula,
        m.co_estudante,
        e.co_instituicao AS co_rede,
        CASE
            WHEN m.co_etapa_ensino_item IN (1, 2, 3)                        THEN 'EI'
            WHEN m.co_etapa_ensino_item IN (14, 15, 16, 17, 18, 4, 5, 6, 7) THEN 'AI'
            WHEN m.co_etapa_ensino_item IN (19, 20, 21, 41, 8, 9, 10, 11)   THEN 'AF'
            WHEN m.co_etapa_ensino_item IN (12, 13, 22, 23, 24, 56)         THEN 'EF_MULTI'
            WHEN m.co_etapa_ensino_item BETWEEN 25 AND 38                   THEN 'EM'
            ELSE 'OUTROS'
        END AS sg_grupo_etapa
    FROM public.tb_matricula m
    INNER JOIN public.tb_escola e ON e.co_escola = m.co_escola AND e.fl_excluido = 'false'
    WHERE m.fl_excluido = 'false'
      AND m.nu_ano_letivo = 2026
),
hist AS (
    SELECT
        co_matricula,
        MAX(CASE WHEN tipo_operacao = 'INSERT' AND source_app = 'GPE' THEN 1 ELSE 0 END) AS fl_insert_gpe,
        MAX(CASE WHEN tipo_operacao = 'UPDATE' AND source_app = 'GPE' THEN 1 ELSE 0 END) AS fl_update_gpe,
        MAX(CASE WHEN tipo_operacao = 'INSERT' THEN 1 ELSE 0 END)                        AS fl_insert,
        MAX(CASE WHEN tipo_operacao = 'UPDATE' THEN 1 ELSE 0 END)                        AS fl_update
    FROM public.tb_matricula_historico
    GROUP BY co_matricula
)
SELECT
    mat.co_rede,
    SUM(h.fl_insert_gpe)                                                    AS matriculas_cadastradas_gpe,
    SUM(h.fl_update_gpe)                                                    AS matriculas_editadas_gpe,
    COUNT(DISTINCT CASE WHEN h.fl_insert_gpe = 1 THEN mat.co_estudante END) AS estudantes_cadastrados_gpe,
    SUM(h.fl_insert)                                                        AS matriculas_cadastradas_total,
    COUNT(DISTINCT CASE WHEN h.fl_insert = 1 THEN mat.co_estudante END)     AS estudantes_cadastrados_total,
    SUM(CASE WHEN mat.sg_grupo_etapa = 'EI'       THEN 1 ELSE 0 END)        AS matriculas_ed_infantil,
    SUM(CASE WHEN mat.sg_grupo_etapa = 'AI'       THEN 1 ELSE 0 END)        AS matriculas_anos_iniciais,
    SUM(CASE WHEN mat.sg_grupo_etapa = 'AF'       THEN 1 ELSE 0 END)        AS matriculas_anos_finais,
    SUM(CASE WHEN mat.sg_grupo_etapa = 'EF_MULTI' THEN 1 ELSE 0 END)        AS matriculas_ef_multi_correcao,
    SUM(CASE WHEN mat.sg_grupo_etapa = 'EM'       THEN 1 ELSE 0 END)        AS matriculas_ensino_medio,
    SUM(CASE WHEN mat.sg_grupo_etapa = 'OUTROS'   THEN 1 ELSE 0 END)        AS matriculas_outras,
    COUNT(*)                                                                AS matriculas_total   -- soma das etapas deve fechar aqui
FROM mat
LEFT JOIN hist h ON h.co_matricula = mat.co_matricula
GROUP BY mat.co_rede
```
Notas: etapa vem da matrícula **atual** (18.161 matrículas mudaram de item no histórico); rede vem da escola atual (transferências são atribuídas à rede de hoje); `editadas` = matrículas com ≥1 edição, não nº de edições.

---

## 6. Achados novos da revalidação (19/10/2026) — impactam queries já entregues

### 6.1 Matrículas ativas em escolas/redes excluídas ✅
| Ano letivo | Escola/rede excluída? | Matrículas | Escolas | Redes |
|---|---|---|---|---|
| 2025 | não | 881.184 | 5.771 | 380 |
| 2025 | **sim** | 346.274 | 1.156 | 62 |
| 2026 | não | 543.171 | 3.878 | 468 |
| 2026 | **sim** | 120.169 | 546 | 49 |

Em todos os casos a escola excluída pertence a rede excluída. Nenhuma das queries anteriores filtrava `tb_escola.fl_excluido` nem `tb_instituicao.fl_excluido` — **as contagens por rede incluem ~467K matrículas de redes excluídas.** No nível por rede o efeito é isolado (essas redes aparecem como linhas próprias e podem ser filtradas no PBI), mas **totais nacionais/cards estão inflados**.
**Em 21/12/2026:** 480.746 matrículas ativas em 86 redes excluídas.
- **Duplicidade está descartada:** das 298 redes municipais excluídas, só 5 têm outra rede municipal ativa no município, e nenhuma dessas tem matrícula.
- **A marca acompanha a revogação do termo.** Quase toda rede com termo revogado na Gestao_Prog-GPE está excluída no GPE.
- **Exceção:** 43 redes excluídas constam com termo aceito. Todas as matrículas delas vieram do SGP. ❓ Confirmar o motivo com o time.
- **Parece gravação em lote.** Em 304 das 307 redes, `dt_exclusao` tem o mesmo valor, `1900-01-01 03:06:28` (1900-01-01 00:00 no fuso antigo de São Paulo). É um valor padrão, não a data da exclusão. As outras 3 têm `dt_exclusao` nula. **Não use essa coluna.**

### 6.2 `co_professor` aponta para vínculo, não para profissional ✅
- `tb_turma_componente_professor.co_professor` casa 100% (59.283/59.283) com `tb_profissional_vinculo.co_profissional_vinculo`, e 99,8% com o vínculo na **mesma escola** da turma.
- Casar com `tb_profissional.co_profissional` dá 51.554 matches, mas só **12** na mesma escola — são colisões de ID, não relação real.
- Impacto: `COUNT(DISTINCT co_professor)` ("docentes alocados") conta **vínculos**, não pessoas. Para pessoas:
```sql
SELECT te.co_instituicao AS co_rede, COUNT(DISTINCT v.co_profissional) AS docentes_alocados
FROM public.tb_turma_componente_professor ttcp
INNER JOIN public.tb_profissional_vinculo v ON v.co_profissional_vinculo = ttcp.co_professor
INNER JOIN public.tb_turma  tt ON tt.co_turma  = ttcp.co_turma_id
INNER JOIN public.tb_escola te ON te.co_escola = tt.co_escola
WHERE ttcp.fl_excluido = 'false'
GROUP BY 1
```

### 6.3 Existe enturmação, sim ✅
`tb_turma_matricula` existe e liga matrícula ↔ turma; `tb_turma` tem `co_etapa_ensino_item` e `co_etapa_ensino`. Porém a cobertura é baixa: **115.732 matrículas enturmadas** vs ~1,9M ativas — então a etapa via turma não substitui o CASE na matrícula. Só 1 matrícula está em mais de 1 turma.

### 6.4 Outros
- `tb_historico_login_usuario` tem PK `id` (0 duplicados) → para não multiplicar acessos por vínculo, usar `COUNT(DISTINCT hl.id)` em vez de `COUNT(*)`.
- `tb_frequencia_estudante_aula`: 6,59M linhas, nenhuma soft-deleted hoje (o filtro continua por segurança).
- 170.808 estudantes têm >1 matrícula ativa → diferença relevante entre contar `co_matricula` e `co_estudante`.
- Item 9 tem typo no nome ("6ª Sériee").

---

## 7. Integração GPE → SGP e tabelas auxiliares

- **O GPE não tem log da integração GPE → SGP.** Busca em todas as 164 tabelas/colunas (`sgp`, `integr`, `envio`, `erro`, `status`) sem resultado.
- `django_celery_results_taskresult`: só a task `profissionais.adiciona_profissional_sgp` (~42K sucesso / ~919 falha em out/2026) — não cobre estudantes/matrículas/instituições nem separa cadastro × atualização. 🟡
- `tb_planilha`, `tb_planilha_lote`, `tb_planilha_lote_erro`: planilhas importadas **para dentro** do GPE, não envio ao SGP.
- **Fonte correta:** `sgp2.monitoramento.ft_envios_planilhas` com `source = 'GPE'` (uma linha por envio: `co_rede`, `rede`, `uf`, `municipio`, `tipo_planilha`, `dt_envio`, `qt_cadastrados`, `qt_atualizados`, `qt_erros`, `qt_processados`, `qt_ignorados`). `dt_envio` já em horário de Brasília.
  - Taxa de sucesso (conferida com o print do painel): `(cad + atu) / (cad + atu + erros)`.
  - "+N redes" = redes com primeiro envio na semana; "−x p.p." = taxa acumulada agora − taxa acumulada no início da semana.
- Outras tabelas técnicas presentes: `awsdms_*` (replicação DMS), `alembic_version`, `django_*`, `token_blacklist_*`, `bkp_backfill_id_sgp_20261015` (backup de backfill de IDs SGP de 15/10/2026 — ❓ verificar se mudou `co_*_sgp`).
- Colunas `co_*_sgp` (ponte de IDs para o SGP2): `tb_instituicao.co_instituicao_sgp`, `tb_escola.co_escola_sgp`, `tb_matricula.co_matricula_sgp`, `tb_estudante.co_estudante_sgp`, `tb_profissional.co_profissional_sgp`, `tb_profissional_vinculo.co_profissional_vinculo_sgp`.

---

## 8. Contexto SGP2 (referência, para não confundir com o GPE)

| Aspecto | GPE (`gpe.public`) | SGP2 |
|---|---|---|
| Exclusão lógica | `fl_excluido = 'false'` (string) | `deleted_at IS NULL` |
| Rede | `tb_instituicao` (todas tipo 2) | `institucional.tb_instituicao` tipo 2 = Secretaria; escola = tipo 3, ligada por `co_instituicao_pai` |
| Schemas | só `public` | `academico`, `pessoa`, `institucional`, `funcao`, `endereco`, `formacao`, `monitoramento` |
| Fonte confiável p/ painel | tabelas `public` + regras deste doc | `monitoramento`: prioridade `int_*` → `planilha_sgp_*` → outras; evitar `pdm_*` (Painel Gestor MEC) |

---

## 9. Pendências ❓

Movidas para [pendencias.md](pendencias.md).

---

## 10. Achados posteriores a 19/10/2026

- **Vínculo versionado.** `tb_profissional_vinculo_historico` permite saber a função e o perfil no momento do login. O histórico começa em 22/12/2025, sem foto inicial. Um vínculo nunca muda de rede (22/10/2026).
- **Login não guarda o vínculo usado.** `tb_historico_login_usuario` só tem `id`, `co_usuario` e `last_login`. Quem tem dois vínculos vigentes conta nos dois grupos.
- **Frequência não tem edição.** `dt_atualizacao − dt_criacao` é de no máximo 1 s em todas as linhas (22/10/2026).
- **`dt_aula` tem lixo.** Há aulas com ano de 0001 a 9226. Use `dt_criacao` para agrupar por período.
- **Polivalência.** `tb_turma.st_docente_polivalente`: `true` = professor único, `false` = por componente, nulo = só Educação Infantil.
- **Desempenho.** Cadeia: `tb_diario_classe_configuracao` → `tb_diario_desempenho` → `tb_estudante_desempenho` → `tb_estudante_desempenho_item`. Itens vazios são criados antes: conte só os preenchidos. Não há registro de quem lançou a nota.
- **Exclusão física.** Cerca de 5,5 mil diários de aula criados antes de 19/10 não existiam mais em 14/12/2026. 🟡
- **Planilha de movimentação.** É `tb_planilha.co_tipo_planilha = 3`, importada para dentro do GPE. Primeiro uso em 02/12/2026. O processamento gera UPDATE em `tb_matricula_historico` com `history_user_id` nulo; edição na tela sempre tem usuário (15/12/2026).
- **Situação de matrícula** (`tb_situacao_matricula`): 10 = aprovação, 11 = conclusão, 12 = reprovação, 2/3/4/5/13 = transferência, 6/7 = evasão ou abandono, 1 = correção (informação incorreta).
- **`dt_envio`** em `ft_envios_planilhas` é só data, sem hora, já em horário de Brasília.
- **Origem com erro de digitação.** Há 1 UPDATE de matrícula com `source_app = 'GPR'` (30/10/2026). Não afeta as métricas, que contam UPDATE sem olhar a origem.
- **Frequência sem aula.** Nenhum registro ativo de frequência aponta para aula ou turma inexistente (21/12/2026), apesar da exclusão física de diários.
