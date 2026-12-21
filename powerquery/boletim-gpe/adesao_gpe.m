// GERADO por tools/gpe_repo.py a partir de powerbi/boletim-gpe/expressions.tmdl. Não edite aqui.
let
  Source = GoogleSheets.Contents("https://docs.google.com/spreadsheets/d/{{PLANILHA_GESTAO_PROG_ID}}/edit?pli=1&gid=570689423#gid=570689423"),
  #"Navigation 1" = Source{[name = "Gestao_Prog-GPE", ItemKind = "Table"]}[Data],
    #"Promoted Headers" = Table.PromoteHeaders(#"Navigation 1", [PromoteAllScalars=true]),
    #"Changed Type" = Table.TransformColumnTypes(#"Promoted Headers",{{"Cod. IBGE", type any}, {"Estado", type text}, {"Município", type text}, {"Redes Federais", type text}, {"Esfera/Dependência", type text}, {"Resposta", type text}, {"Data do Aceite", type any}, {"CPF", type text}, {"Assinado por:", type text}, {"Status Atual", type text}}),
    #"Removed Other Columns" = Table.SelectColumns(#"Changed Type",{"Status Atual", "Cod. IBGE"}),
    #"Filtered Rows1" = Table.SelectRows(#"Removed Other Columns", each ([Cod. IBGE] <> "-"))
in
    #"Filtered Rows1"
