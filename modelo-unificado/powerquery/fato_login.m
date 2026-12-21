// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/fato_login.tmdl. Não edite aqui.
let
    Conexao = AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]),
    Fonte   = Value.NativeQuery(Conexao, «modelo-unificado/sql/q_fato_login.sql», null, [EnableFolding=true]),
    Tipos   = Table.TransformColumnTypes(Fonte, {{"id_login", Int64.Type}, {"co_rede", Int64.Type}, {"cd_metrica", type text}, {"fl_semana", Int64.Type}})
in
    Tipos
