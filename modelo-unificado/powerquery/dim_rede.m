// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/dim_rede.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_dim_rede.sql», null, [EnableFolding=true]),
    // ---------- PAAR: chave = Código da Rede (= co_instituicao do GPE)
    PAAR_src   = GoogleSheets.Contents("https://docs.google.com/spreadsheets/d/{{PLANILHA_PAAR_ID}}/edit"),
    PAAR_nav   = PAAR_src{[name = "PAAR", ItemKind = "Table"]}[Data],
    PAAR_hdr   = Table.PromoteHeaders(PAAR_nav, [PromoteAllScalars = true]),
    PAAR_sel   = Table.SelectColumns(PAAR_hdr, {"Código da Rede", "Classificação IU", "Prioridade", "GPE_Adesao", "Regiao", "Porte segundo IBGE"}),
    PAAR_typ   = Table.TransformColumnTypes(PAAR_sel, {{"Código da Rede", Int64.Type}, {"Classificação IU", type text}, {"Prioridade", type text}, {"GPE_Adesao", type text}, {"Regiao", type text}, {"Porte segundo IBGE", type text}}),
    PAAR_ok    = Table.SelectRows(PAAR_typ, each [Código da Rede] <> null),
    // ---------- Gestao_Prog-GPE: só tem IBGE → chave = co_ibge_chave
    GP_src     = GoogleSheets.Contents("https://docs.google.com/spreadsheets/d/{{PLANILHA_GESTAO_PROG_ID}}/edit"),
    GP_nav     = GP_src{[name = "Gestao_Prog-GPE", ItemKind = "Table"]}[Data],
    GP_hdr     = Table.PromoteHeaders(GP_nav, [PromoteAllScalars = true]),
    GP_sel     = Table.SelectColumns(GP_hdr, {"Cod. IBGE", "Status Atual"}),
    GP_typ     = Table.RemoveRowsWithErrors(Table.TransformColumnTypes(GP_sel, {{"Cod. IBGE", Int64.Type}, {"Status Atual", type text}}), {"Cod. IBGE"}),
    GP_ok      = Table.SelectRows(GP_typ, each [Cod. IBGE] <> null),
    // ---------- merges
    M1         = Table.NestedJoin(Fonte, {"co_rede"}, PAAR_ok, {"Código da Rede"}, "paar", JoinKind.LeftOuter),
    E1         = Table.ExpandTableColumn(M1, "paar", {"Classificação IU", "Prioridade", "GPE_Adesao", "Regiao", "Porte segundo IBGE"}, {"ds_classificacao_iu", "ds_prioridade", "ds_gpe_adesao", "no_regiao", "porte_ibge"}),
    M2         = Table.NestedJoin(E1, {"co_ibge_chave"}, GP_ok, {"Cod. IBGE"}, "gp", JoinKind.LeftOuter),
    E2         = Table.ExpandTableColumn(M2, "gp", {"Status Atual"}, {"ds_status_termo"}),
    Flag       = Table.AddColumn(E2, "fl_adesao_gpe", each if [ds_gpe_adesao] = "SIM" then 1 else 0, Int64.Type),
    Guarda     = if Table.RowCount(Flag) <> Table.RowCount(Table.Distinct(Flag, {"co_rede"}))
                 then error "dim_rede com co_rede duplicado: verificar duplicidade de Cod. IBGE na Gestao_Prog-GPE"
                 else Flag
in
    Guarda
