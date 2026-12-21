// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/dim_ano_letivo.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_dim_ano_letivo.sql», null, [EnableFolding=true]),
    Tipos = Table.TransformColumnTypes(Fonte, {{"nu_ano_letivo", Int64.Type}, {"no_ano_letivo", type text}, {"nu_matriculas", Int64.Type}})
in
    Tipos
