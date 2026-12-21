// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/q_param_extracao.tmdl. Não edite aqui.
let
    Source = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_param_extracao.sql», null, [EnableFolding=true])
in
    Source
