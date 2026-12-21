#!/usr/bin/env python3
"""Ferramenta do repositório GPE. Só biblioteca padrão (Python 3.9+).

Comandos
  importar --origem PASTA   copia os TMDL dos .pbip para <produto>/tmdl/ (trocando host, planilhas e workspace por
                            marcadores) e roda `gerar`. PASTA = a que contém "Modelo de Dados Unificado - GPE" etc.
  gerar                     recria sql/, powerquery/ e dax/ de cada produto, e os dicionários, a partir de <produto>/tmdl/
  verificar                 confere se os arquivos gerados estão em dia, se o SQL remonta o M original,
                            se toda métrica tem regra documentada e se não há segredo no repositório
  montar TABELA             imprime o M completo da tabela, com o SQL dentro e os parâmetros reais, pronto para o
                            Editor Avançado do Power Query (precisa de config/parametros.local.json)

Produtos: modelo-unificado, boletim-gpe, grids-gpe e boletim-redes. Em cada um, tmdl/ é a fonte. Não edite à mão
o que está em sql/ (*.sql), powerquery/, dax/ e modelo-unificado/dicionario-*.md.
Para mudar um SQL: edite no modelo, salve o .pbip e rode `importar`.
"""
import argparse, csv, json, re, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
LOCAL = RAIZ / "config" / "parametros.local.json"
EXEMPLO = RAIZ / "config" / "parametros.exemplo.json"

# produto (pasta na raiz) -> (pasta .SemanticModel dentro de --origem, arquivos a versionar)
MODELOS = {
    "modelo-unificado": ("Modelo de Dados Unificado - GPE/[GPE] Modelo de Dados Unificado.SemanticModel", None),
    "boletim-gpe": ("Boletim GPE/[GPE] Boletim GPE - Backup.SemanticModel",
                    ["Medidas Boletim", "Métrica Movimentação", "Mov Etapa", "data_atual"]),
    "grids-gpe": ("Grids GPE/[GPE] Grids GPE.SemanticModel", ["Medidas Grid"]),
    "boletim-redes": ("Boletim Redes/Boletim Redes.SemanticModel",
                      ["Medidas - Boletim Redes", "Dev Linhas Base", "Dev Períodos"]),
}
# (tabela, etapa do M) -> arquivo SQL; o padrão é q_<tabela>.sql
NOME_SQL = {
    ("fato_gpe", "GPE"): "q_fato_gpe.sql",
    ("fato_gpe", "Integracao"): "q_fato_integracao.sql",
    ("fato_gpe", "Movimentacao"): "q_fato_gpe_movimentacao.sql",
}
SEGREDOS = [
    (r"[\w-]+\.[\w-]+\.[\w-]+\.redshift\.amazonaws\.com", "host do Redshift"),
    (r"docs\.google\.com/spreadsheets/d/[A-Za-z0-9_-]{25,}", "ID de planilha"),
    (r"powerbi://api\.powerbi\.com/v1\.0/myorg/[^\"{]", "workspace do Power BI"),
    (r"(?i)\b(password|senha|pwd|secret|token)\s*[:=]\s*[\"']?[^\s\"'<{]{4,}", "credencial"),
    (r"AKIA[0-9A-Z]{16}", "chave AWS"),
    (r"\b\d{3}\.\d{3}\.\d{3}-\d{2}\b", "CPF"),
    (r"[\w.+-]+@[\w-]+\.[a-z]{2,}(\.[a-z]{2})?", "e-mail"),
    (r"/Users/|[A-Z]:\\\\?My Drive", "caminho local"),
]


def ler(p):
    return p.read_text(encoding="utf-8-sig").replace("\r\n", "\n")


# ---------------------------------------------------------------- TMDL
def nome(s):
    s = s.strip()
    return s[1:-1].replace("''", "'") if s.startswith("'") else s


def bloco(linhas, i, ini, tabs):
    """Expressão que começa em `ini` (resto da linha) e segue nas linhas com pelo menos `tabs` tabulações."""
    ini, corpo, j = ini.strip(), [], i + 1
    cerca = ini.endswith("```")
    if cerca:
        ini = ini[:-3].strip()
    while j < len(linhas):
        l = linhas[j]
        if cerca and l.strip() == "```":
            j += 1
            break
        if not cerca and l.strip() and not l.startswith("\t" * tabs):
            break
        corpo.append(l[tabs:] if l.startswith("\t" * tabs) else l.lstrip("\t"))
        j += 1
    while corpo and not corpo[-1].strip():
        corpo.pop()
    while corpo and not corpo[0].strip():
        corpo.pop(0)
    return "\n".join(([ini] if ini else []) + corpo), j


def tabela(txt):
    """Lê um arquivo de tabela: descrição, colunas, medidas e partição."""
    L, i, desc = txt.split("\n"), 0, []
    t = {"nome": None, "desc": "", "oculta": False, "colunas": [], "medidas": [], "tipo": None, "fonte": ""}
    atual = None
    while i < len(L):
        l = L[i]
        s = l.strip()
        n = len(l) - len(l.lstrip("\t"))
        if s.startswith("///"):
            desc.append(s[3:].strip())
        elif n == 0 and s.startswith("table "):
            t["nome"], t["desc"], desc = nome(s[6:]), " ".join(desc), []
        elif n == 1 and s == "isHidden":
            t["oculta"] = True
        elif n == 1 and re.match(r"(measure|column) ", s):
            m = re.match(r"(measure|column) ('(?:[^']|'')+'|[^\s=]+)\s*(=)?(.*)$", s)
            atual = {"nome": nome(m[2]), "desc": " ".join(desc), "expr": "", "props": {}}
            desc = []
            t["medidas" if m[1] == "measure" else "colunas"].append(atual)
            if m[3]:
                atual["expr"], i = bloco(L, i, m[4], 3)
                continue
        elif n == 1 and s.startswith("partition "):
            t["tipo"], atual = s.rsplit("=", 1)[1].strip(), None
        elif n == 2 and s.startswith("source =") and atual is None:
            t["fonte"], i = bloco(L, i, s[8:], 4)
            continue
        elif n == 2 and atual is not None:
            k, _, v = s.partition(":")
            if s == "isHidden":
                atual["props"]["isHidden"] = "sim"
            elif v and not s.startswith("annotation"):
                atual["props"][k] = v.strip()
        i += 1
    return t


# ---------------------------------------------------------------- M / SQL
def literal(m, i):
    """Fim (exclusivo) do texto entre aspas que começa em m[i]."""
    j = i + 1
    while True:
        j = m.index('"', j)
        if m[j + 1:j + 2] == '"':
            j += 2
            continue
        return j + 1


def sqls(m):
    """[(etapa, início, fim)] do segundo argumento de cada Value.NativeQuery."""
    out = []
    for q in re.finditer(r"Value\.NativeQuery\(", m):
        i, prof = q.end(), 0
        while True:
            c = m[i]
            if c == '"':
                i = literal(m, i)
                continue
            if c in "([{":
                prof += 1
            elif c in ")]}":
                prof -= 1
            elif c == "," and prof == 0:
                break
            i += 1
        i = m.index('"', i)
        etapa = re.findall(r"(\w+)\s*=\s*$", m[:q.start()])
        out.append((etapa[0] if etapa else "Fonte", i, literal(m, i)))
    return out


def decodificar(lit):
    return lit[1:-1].replace('""', '"').replace("#(lf)", "\n").replace("#(tab)", "\t")


def codificar(sql):
    return '"' + sql.replace('"', '""').replace("\t", "#(tab)").replace("\n", "#(lf)") + '"'


def separar(tab, m, pasta="modelo-unificado/sql"):
    """M com «caminho.sql» no lugar do SQL, e {caminho: sql}."""
    arqs, out, pos = {}, "", 0
    for etapa, a, b in sqls(m):
        arq = f"{pasta}/{NOME_SQL.get((tab, etapa), ('' if tab.startswith('q_') else 'q_') + tab + '.sql')}"
        arqs[arq] = decodificar(m[a:b])
        out += m[pos:a] + f"«{arq}»"
        pos = b
    return out + m[pos:], arqs


def juntar(m, base):
    return re.sub(r"«(.+?)»", lambda x: codificar(base[x[1]]), m)


# ---------------------------------------------------------------- geração
def cab(marca, origem):
    return f"{marca} GERADO por tools/gpe_repo.py a partir de {origem}. Não edite aqui.\n"


def dax(t, origem):
    o = [cab("//", origem).rstrip(), f"// Tabela: {t['nome']}" + (f" — {t['desc']}" if t["desc"] else "")]
    pastas = {}
    for m in t["medidas"]:
        pastas.setdefault(m["props"].get("displayFolder", "(sem pasta)"), []).append(m)
    for p in sorted(pastas):
        o += ["", "// " + "=" * 70, f"// {p}", "// " + "=" * 70]
        for m in pastas[p]:
            o.append("")
            if m["desc"]:
                o.append(f"// {m['desc']}")
            ex = "; ".join(f"{r}: {m['props'][k]}" for k, r in (("formatString", "formato"), ("dataCategory", "categoria")) if k in m["props"])
            if ex:
                o.append(f"// {ex}")
            o += [f"[{m['nome']}] =", "\n".join("    " + x if x.strip() else x for x in m["expr"].split("\n"))]
    calc = [c for c in t["colunas"] if c["expr"]]
    if calc:
        o += ["", "// " + "=" * 70, "// Colunas calculadas", "// " + "=" * 70]
        for c in calc:
            o.append("")
            if c["desc"]:
                o.append(f"// {c['desc']}")
            o += [f"{t['nome']}[{c['nome']}] =", "\n".join("    " + x if x.strip() else x for x in c["expr"].split("\n"))]
    if t["tipo"] == "calculated":
        o += ["", "// " + "=" * 70, "// Tabela calculada", "// " + "=" * 70, "", f"'{t['nome']}' =",
              "\n".join("    " + x for x in t["fonte"].split("\n"))]
    return "\n".join(o) + "\n"


def slug(s):
    for a, b in zip("áàâãéêíóôõúç", "aaaaeeiooouc"):
        s = s.replace(a, b).replace(a.upper(), b.upper())
    return re.sub(r"[^a-z0-9]+", "_", s.lower()).strip("_")


def metricas(t):
    """Linhas do #table da dim_metrica."""
    cols = re.findall(r"(#\"[^\"]+\"|\w+) = (?:text|logical|Int64\.Type)", t["fonte"].split("{", 1)[0])
    cols = [c.replace('#"', "").replace('"', "") for c in cols]
    out = []
    for l in re.findall(r"^\s*\{(\".*)\},?$", t["fonte"], re.M):
        v = [x[0].replace('""', '"') if x[0] or x[1] == "" else ("" if x[1] == "null" else x[1])
             for x in re.findall(r"\"((?:[^\"]|\"\")*)\"|(null|true|false|\d+)", l)]
        out.append(dict(zip(cols, v)))
    return out


def regras():
    with open(RAIZ / "modelo-unificado" / "metricas_regras.csv", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f, delimiter=";"))


def gerar():
    """{caminho relativo: conteúdo} de tudo que é derivado de <produto>/tmdl/."""
    out, tabs = {}, {}
    for mod in MODELOS:
        d = RAIZ / mod / "tmdl"
        for f in sorted((d / "tables").glob("*.tmdl")):
            t = tabela(ler(f))
            tabs[(mod, t["nome"])] = t
            org = f.relative_to(RAIZ).as_posix()
            if t["tipo"] == "m" and not t["medidas"]:
                m, arqs = separar(t["nome"], t["fonte"], f"{mod}/sql")
                out[f"{mod}/powerquery/{slug(t['nome'])}.m"] = cab("//", org) + m + "\n"
                for a, s in arqs.items():
                    out[a] = s.rstrip("\n") + "\n"
            if t["medidas"] or t["tipo"] == "calculated" or any(c["expr"] for c in t["colunas"]):
                out[f"{mod}/dax/{slug(t['nome'])}.dax"] = dax(t, org)
        ex = d / "expressions.tmdl"
        if ex.exists():
            L, i = ler(ex).split("\n"), 0
            while i < len(L):
                m = re.match(r"expression ('(?:[^']|'')+'|\S+)\s*=(.*)$", L[i])
                if m:
                    e, i = bloco(L, i, m[2], 2)
                    e, arqs = separar(nome(m[1]), e, f"{mod}/sql")
                    out[f"{mod}/powerquery/{slug(nome(m[1]))}.m"] = cab("//", ex.relative_to(RAIZ).as_posix()) + e + "\n"
                    for a, s in arqs.items():
                        out[a] = s.rstrip("\n") + "\n"
                    continue
                i += 1
    # ---- dicionário de tabelas
    o = ["<!-- GERADO por tools/gpe_repo.py. Não edite aqui. -->", "# Dicionário de tabelas", "",
         "Tabelas do modelo unificado, como estão em [`tmdl/`](tmdl/). As regras de cada métrica estão no [dicionário de métricas](dicionario-metricas.md).", ""]
    for (mod, n), t in tabs.items():
        if mod != "modelo-unificado" or n.startswith("Medidas"):
            continue
        o += [f"## `{n}`" + (" (oculta)" if t["oculta"] else ""), ""]
        if t["desc"]:
            o += [t["desc"], ""]
        o += [f"Consulta: [`powerquery/{slug(n)}.m`](powerquery/{slug(n)}.m)", "",
              "| Coluna | Tipo | Observação |", "|---|---|---|"]
        for c in t["colunas"]:
            ob = [x for x in ("calculada" if c["expr"] else "", "oculta" if "isHidden" in c["props"] else "", c["desc"]) if x]
            o.append(f"| `{c['nome']}` | {c['props'].get('dataType', 'DAX')} | {'; '.join(ob)} |")
        o.append("")
    rel = ler(RAIZ / "modelo-unificado/tmdl/relationships.tmdl")
    o += ["## Relacionamentos", "", "Todos ativos, muitos para um, filtro em direção única (da dimensão para o fato).", "", "| De (muitos) | Para (um) |", "|---|---|"]
    o += [f"| `{a}` | `{b}` |" for a, b in re.findall(r"fromColumn: (\S+)\n\ttoColumn: (\S+)", rel)]
    out["modelo-unificado/dicionario-tabelas.md"] = "\n".join(o) + "\n"
    # ---- dicionário de métricas
    R = regras()
    por = {r["cd_metrica"]: r for r in R if r["tabela"] == "fato_gpe"}
    o = ["<!-- GERADO por tools/gpe_repo.py. Regras: metricas_regras.csv. Não edite aqui. -->", "# Dicionário de métricas", "",
         "Uma linha por `cd_metrica`. Nome, grupo e ordem vêm da `dim_metrica`; a regra vem de [`metricas_regras.csv`](metricas_regras.csv), escrita a partir do SQL.", "",
         "- **Semana**: a data que decide se o registro entra no \"+N\" dos últimos 7 dias. \"—\" = métrica de estado, sem número semanal.",
         "- **Usada em**: B = Boletim GPE, G = Grids GPE, R = Boletim Redes (levantado nos visuais em 21/12/2026). Vazio = disponível no modelo, sem visual hoje.",
         "- **Grau**: marca usada no cálculo do [grau de maturidade](../docs/regras-de-negocio.md#8-grau-de-maturidade-g1-a-g7).", ""]
    grupo = None
    for m in sorted(metricas(tabs[("modelo-unificado", "dim_metrica")]), key=lambda x: int(x["nu_ordem"])):
        if m["ds_grupo"] != grupo:
            grupo = m["ds_grupo"]
            o += [f"## {grupo}", "", "| `cd_metrica` | Nome de exibição | O que conta | Fonte principal | Semana | Grau | Usada em |", "|---|---|---|---|---|---|---|"]
        r = por.get(m["cd_metrica"], {})
        o.append(f"| `{m['cd_metrica']}` | {m['no_exibicao']} | {r.get('o_que_conta', '**sem regra**')} | {r.get('fonte', '')} | {r.get('data_semana', '')} | {m['cd_grupo_maturidade']} | {r.get('usada_em', '')} |")
    for tb, tit, tx in (("fato_escola", "Métricas de `fato_escola` (grão escola)", "Colunas: `vl_acumulado`, `vl_d30`, `vl_d60`, `vl_d90`, `nu_semanas_d28`, `dt_ultima_ocorrencia`."),
                        ("fato_rede_ano", "Métricas de `fato_rede_ano` (rede × ano letivo × grupo)", "Colunas: `vl_acumulado`, `vl_d30`, `vl_d60`, `vl_d90`. `nu_ano_letivo = 0` é o total de todos os anos."),):
        o += [f"## {tit}", "", tx, "", "| `cd_metrica` | O que conta | Fonte principal | Varia por | Observação |", "|---|---|---|---|---|"]
        o += [f"| `{r['cd_metrica']}` | {r['o_que_conta']} | {r['fonte']} | {r['data_semana']} | {r['observacao']} |" for r in R if r["tabela"] == tb]
        o.append("")
    txt = "\n".join(o)
    out["modelo-unificado/dicionario-metricas.md"] = re.sub(r"(\|)\n(## )", r"\1\n\n\2", txt).rstrip() + "\n"
    return out


# ---------------------------------------------------------------- comandos
def parametros(obrigatorio=True):
    if not LOCAL.exists():
        if obrigatorio:
            sys.exit(f"Falta {LOCAL.relative_to(RAIZ)}. Copie {EXEMPLO.relative_to(RAIZ)} e preencha (o arquivo não é versionado).")
        return {}
    return {k: v for k, v in json.loads(LOCAL.read_text(encoding="utf-8")).items() if not k.startswith("_")}


def cmd_importar(a):
    P = parametros()
    trocas = json.loads(LOCAL.read_text(encoding="utf-8")).get("_substituir", {})
    for mod, (src, so) in MODELOS.items():
        d = Path(a.origem) / src / "definition"
        if not d.exists():
            sys.exit(f"Não encontrei {d}")
        arqs = [d / "model.tmdl", d / "relationships.tmdl", d / "expressions.tmdl"]
        arqs += sorted((d / "tables").glob("*.tmdl")) if so is None else [d / "tables" / f"{x}.tmdl" for x in so]
        for f in arqs:
            if not f.exists():
                if f.name == "expressions.tmdl":
                    continue
                sys.exit(f"Não encontrei {f}")
            t = ler(f)
            for k, v in sorted(P.items(), key=lambda x: -len(x[1])):
                t = t.replace(v, "{{" + k + "}}")
            for de, para in trocas.items():  # nomes de pessoas em comentários
                t = t.replace(de, para)
            # nomes de arquivo sem acento nem espaço: evitam problema entre Windows, Mac e Git
            dst = RAIZ / mod / "tmdl" / ("tables/" + slug(f.stem) + ".tmdl" if f.parent.name == "tables" else f.name)
            dst.parent.mkdir(parents=True, exist_ok=True)
            dst.write_text(t, encoding="utf-8", newline="\n")
    cmd_gerar(a)


def cmd_gerar(_):
    for p, t in gerar().items():
        f = RAIZ / p
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(t, encoding="utf-8", newline="\n")
        print("gerado", p)


def cmd_verificar(_):
    erros, G = [], gerar()
    for p, t in G.items():
        f = RAIZ / p
        if not f.exists() or ler(f) != t:
            erros.append(f"desatualizado: {p} (rode `gerar`)")
    # ida e volta: M separado + SQL = M do modelo
    n = 0
    for f in RAIZ.glob("*/tmdl/tables/*.tmdl"):
        t = tabela(ler(f))
        if t["tipo"] == "m" and "Value.NativeQuery" in t["fonte"]:
            m, arqs = separar(t["nome"], t["fonte"])
            n += len(arqs)
            if juntar(m, arqs) != t["fonte"]:
                erros.append(f"SQL não remonta o M original: {f.name}")
            for a, s in arqs.items():
                if re.search(r"\n[ \t]*\n", s.strip("\n")):
                    erros.append(f"linha em branco dentro do SQL: {a}")
    # métricas: dim_metrica × regras × SQL
    dim = {m["cd_metrica"] for m in metricas(tabela(ler(RAIZ / "modelo-unificado/tmdl/tables/dim_metrica.tmdl")))}
    reg = {r["cd_metrica"] for r in regras() if r["tabela"] == "fato_gpe"}
    sql = "".join(G[f"modelo-unificado/sql/{a}"] for a in ("q_fato_gpe.sql", "q_fato_integracao.sql", "q_fato_gpe_movimentacao.sql"))
    erros += [f"métrica sem regra em modelo-unificado/metricas_regras.csv: {c}" for c in sorted(dim - reg)]
    erros += [f"regra sem métrica na dim_metrica: {c}" for c in sorted(reg - dim)]
    erros += [f"métrica da dim_metrica que não aparece no SQL: {c}" for c in sorted(dim)
              if f"'{c}'" not in sql and f"'{c.replace('estudantes_', 'matriculas_', 1)}'" not in sql]
    for tb, arq in (("fato_escola", "q_fato_escola.sql"), ("fato_rede_ano", "q_fato_rede_ano.sql")):
        erros += [f"regra de {tb} que não aparece no SQL: {r['cd_metrica']}" for r in regras()
                  if r["tabela"] == tb and f"'{r['cd_metrica']}'" not in G[f"modelo-unificado/sql/{arq}"]]
    # segredos e links
    vals = [v for v in parametros(False).values() if len(v) > 8]
    if LOCAL.exists():
        vals += list(json.loads(LOCAL.read_text(encoding="utf-8")).get("_substituir", {}))
    for f in RAIZ.rglob("*"):
        rel = f.relative_to(RAIZ).as_posix()
        if not f.is_file() or rel.startswith(".git/") or f == LOCAL or f == Path(__file__).resolve() or f.suffix in (".png", ".pyc"):
            continue
        t = f.read_text(encoding="utf-8", errors="replace")
        if f.suffix != ".svg":
            # e-mails institucionais dos responsáveis são permitidos só no README da raiz
            erros += [f"possível {o} em {rel}: {m[0][:60]}" for r, o in SEGREDOS for m in re.finditer(r, t)
                      if not (o == "e-mail" and rel == "README.md" and m[0].endswith("@nees.ufal.br"))]
        erros += [f"valor de parametros.local.json em {rel}" for v in vals if v in t]
        if f.suffix == ".md":
            for l in re.findall(r"\]\(([^)#\s]+)(?:#[^)]*)?\)", t):
                if not re.match(r"https?:", l) and not (f.parent / l.replace("%20", " ")).exists():
                    erros.append(f"link quebrado em {rel}: {l}")
    print("\n".join("ERRO  " + e for e in erros) if erros else
          f"OK: {len(G)} arquivos gerados em dia, {n} consultas SQL idênticas às do modelo, {len(dim)} métricas documentadas, sem segredos, links válidos.")
    sys.exit(1 if erros else 0)


def cmd_montar(a):
    for f in RAIZ.glob("*/tmdl/tables/*.tmdl"):
        t = tabela(ler(f))
        if t["nome"] == a.tabela and t["tipo"] == "m":
            m, arqs = separar(t["nome"], t["fonte"])
            base = {k: ler(RAIZ / k).rstrip("\n") if (RAIZ / k).exists() else v for k, v in arqs.items()}
            m = juntar(m, base)
            for k, v in parametros().items():
                m = m.replace("{{" + k + "}}", v)
            print(m)
            return
    sys.exit(f"Tabela M não encontrada: {a.tabela}")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    s = p.add_subparsers(required=True)
    x = s.add_parser("importar"); x.add_argument("--origem", required=True); x.set_defaults(f=cmd_importar)
    s.add_parser("gerar").set_defaults(f=cmd_gerar)
    s.add_parser("verificar").set_defaults(f=cmd_verificar)
    x = s.add_parser("montar"); x.add_argument("tabela"); x.set_defaults(f=cmd_montar)
    a = p.parse_args()
    a.f(a)
