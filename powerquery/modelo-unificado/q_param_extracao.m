// GERADO por tools/gpe_repo.py a partir de powerbi/modelo-unificado/tables/q_param_extracao.tmdl. Não edite aqui.
let
    Source = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «sql/modelo/q_param_extracao.sql», null, [EnableFolding=true])
in
    Source
