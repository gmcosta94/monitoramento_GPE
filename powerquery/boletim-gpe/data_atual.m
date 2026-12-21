// GERADO por tools/gpe_repo.py a partir de powerbi/boletim-gpe/tables/data_atual.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}","gpe",[Implementation="2.0"]), «sql/relatorios/boletim-gpe/q_data_atual.sql», null, [EnableFolding=true])
in
    Fonte
