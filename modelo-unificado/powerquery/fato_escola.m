// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/fato_escola.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_fato_escola.sql», null, [EnableFolding=true]),
    Tipos = Table.TransformColumnTypes(Fonte, {{"co_escola", Int64.Type}, {"cd_metrica", type text}, {"vl_acumulado", Int64.Type}, {"vl_d30", Int64.Type}, {"vl_d60", Int64.Type}, {"vl_d90", Int64.Type}, {"nu_semanas_d28", Int64.Type}, {"dt_ultima_ocorrencia", type date}})
in
    Tipos
