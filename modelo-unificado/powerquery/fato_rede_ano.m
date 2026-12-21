// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/fato_rede_ano.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_fato_rede_ano.sql», null, [EnableFolding=true]),
    Tipos = Table.TransformColumnTypes(Fonte, {{"co_rede", Int64.Type}, {"cd_metrica", type text}, {"cd_grupo", type text}, {"nu_ano_letivo", Int64.Type}, {"vl_acumulado", Int64.Type}, {"vl_d30", Int64.Type}, {"vl_d60", Int64.Type}, {"vl_d90", Int64.Type}})
in
    Tipos
