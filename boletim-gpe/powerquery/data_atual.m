// GERADO por tools/gpe_repo.py a partir de boletim-gpe/tmdl/tables/data_atual.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}","gpe",[Implementation="2.0"]), «boletim-gpe/sql/q_data_atual.sql», null, [EnableFolding=true])
in
    Fonte
