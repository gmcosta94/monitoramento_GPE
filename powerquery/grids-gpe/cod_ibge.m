// GERADO por tools/gpe_repo.py a partir de powerbi/grids-gpe/expressions.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}","gpe",[Implementation="2.0"]), «sql/relatorios/grids-gpe/q_cod_ibge.sql», null, [EnableFolding=true])
in
    Fonte
