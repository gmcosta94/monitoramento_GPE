// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/dim_escola.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_dim_escola.sql», null, [EnableFolding=true])
in
    Fonte
