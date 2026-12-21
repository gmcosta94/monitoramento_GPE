// GERADO por tools/gpe_repo.py a partir de powerbi/boletim-redes/expressions.tmdl. Não edite aqui.
let
    Source = AnalysisServices.Database("powerbi://api.powerbi.com/v1.0/myorg/{{PBI_WORKSPACE}}", "[GPE] Modelo de Dados Unificado"),
    Cubes = Table.Combine(Source[Data]),
    Cube = Cubes{[Id="Model", Kind="Cube"]}[Data]
in
    Cube
