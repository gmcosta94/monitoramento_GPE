# Boletim Redes (devolutiva)

Relatório de duas páginas A4 sobre **uma rede**, para devolver à secretaria. O desenho veio de um protótipo no Canva, com as regras comentadas indicador por indicador.

| Item | Valor |
|---|---|
| Arquivo | `[GPE] Boletim Redes.pbip` |
| Páginas | "Secretaria" e "Escola", 794 × 1123 (A4 em pé) |
| Fundos | [`p1_secretaria`](../../assets/fundos/boletim_redes_p1_secretaria.svg) e [`p2_escola`](../../assets/fundos/boletim_redes_p2_escola.svg) |
| Medidas locais | [`medidas_boletim_redes.dax`](../../dax/boletim-redes/medidas_boletim_redes.dax), com o prefixo `Dev` |
| Tabelas locais | [`Dev Linhas Base`](../../dax/boletim-redes/dev_linhas_base.dax) (linhas da base cadastral) e [`Dev Períodos`](../../dax/boletim-redes/dev_periodos.dax) (D-90, D-60, D-30) |
| Segmentações | Rede (`dim_rede[Chave UF-Mun]`, sem as de teste, excluídas ou sem UF) e ano letivo |

A segmentação de rede exige **uma** seleção; a de ano letivo aceita nenhuma, uma ou várias. As duas estão repetidas em cada página.

## Página 1: Secretaria

| Seção | Elemento | Medida | Fonte |
|---|---|---|---|
| Cabeçalho | Rede, código IBGE, porte, referência | `[Dev Rede Subtítulo]`, `[Dev Cód IBGE Texto]`, `[Dev Porte Texto]`, `[Dev Referência Texto]` | `dim_rede`, `q_param_extracao` |
| 1. Situação | Adesão | `[Dev Adesão Status]`, `[Dev Adesão Ícone]` | `ds_status_termo` |
| | Último acesso, acessos | `[Dev Último Acesso]`, `[Dev Acessos da Rede]` | `acessos` |
| | Grau de maturidade e IU | `[Dev Grau de Maturidade]`, `[Dev Diagnóstico IU Texto]` | `dim_rede` |
| 2. Base cadastral | Tabela: total, 30 e 90 dias | `[Dev Base Total]`, `[Dev Base 30 dias]`, `[Dev Base 90 dias]` | `fato_rede_ano` e `fato_escola` |
| | Médias por escola | `[Dev Média Estudantes por Escola]`, `[Dev Média Profissionais por Escola]` | escolas cadastradas |
| | Enturmados, calendários | `[Dev Estudantes Enturmados]`, `[Dev Calendários Escolares]` | `fato_rede_ano`, por ano |
| | Quadros de horário, docentes alocados | `[Dev Quadros de Horário]`, `[Dev Docentes Alocados]` | `fato_gpe` |
| 3. Acessos | Secretaria e % da rede | `[Dev Acessos Secretaria]`, `[Dev % Acessos Secretaria Texto]` | perfis 6 a 13 |
| | Perfil com menor uso | `[Dev Perfil Menor Uso]`, `[Dev Perfil Menor Uso Texto]` | `fato_rede_ano` |
| | Escolas com acesso | `[Dev Escolas com Acesso D-30]` e gráfico com `[Dev Escolas com Acesso (Período)]` | `fato_escola` |
| | Acessos por perfil, 90 dias | `[Dev Acessos Perfil (Período)]` | `dim_grupo_acesso` × `Dev Períodos` |
| 4. Integração | Processados, cadastrados, atualizados, com erro, taxa | `[Dev Integração …]` | `integracao_…` |
| | Último envio | `[Dev Integração Último Envio]` | `integracao_envios` |
| | Estudantes e profissionais "via integração" | `[Dev Estudantes Cadastrados via Integração]`, `[Dev Profissionais Cadastrados via Integração]` | `…_cadastrados_sgp`: **migrados do SGP** ([pendência A1](../pendencias.md)) |

Na base cadastral, "—" significa zero ou sem dado. A linha "Escolas com cadastro atualizado" mostra escolas com atividade na janela, não escolas novas; por isso não tem a seta "▲".

## Página 2: Escola

| Seção | Elemento | Medida | Fonte |
|---|---|---|---|
| 5. Profissionais por perfil | Cadastrados e acessos (5 cards) | `[Dev Cadastrados …]`, `[Dev Acessos … Texto]` | `fato_rede_ano`, grupos `esc_…` |
| 6. Docentes | Universo | `[Dev Docentes Cadastrados]` | funções 1, 5 e 8 |
| | Registrando desempenho e frequência | `[Dev Docentes Registrando …]`, `[Dev % Docentes …]` | últimos 30 dias |
| | Frequências por tipo de turma | `[Dev Frequências Informadas]`, `… Monovalentes`, `… Polivalentes` | por ano |
| | Médias por matrícula | `[Dev Dias com Frequência por Matrícula]`, `[Dev Frequências de Componentes por Matrícula]` | por ano |
| | Estudantes com frequência e desempenho | `[Dev % Estudantes com …]` | por ano |
| 7. Heavy users | 10 escolas com mais registros | `[Dev Heavy User Registros]` | `fato_escola` |
| 8. Pedem atenção | 10 escolas há mais tempo sem acesso | `[Dev Atenção Dias sem Acesso]`, `[Dev Último Acesso (Escola) Texto]` | `fato_escola` |

`99999` em "dias sem acesso" significa que a escola nunca acessou. As regras completas estão em [regras de negócio §10](../regras-de-negocio.md#10-boletim-redes).
