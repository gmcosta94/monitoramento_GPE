// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/fato_gpe.tmdl. Não edite aqui.
let
    GPE    = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_fato_gpe.sql», null, [EnableFolding=true]),
    Integracao = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_fato_integracao.sql», null, [EnableFolding=true]),
    Movimentacao = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_fato_gpe_movimentacao.sql», null, [EnableFolding=true]),
    Unido      = Table.Combine({GPE, Integracao, Movimentacao}),
    Tipos      = Table.TransformColumnTypes(Unido, {{"co_rede", Int64.Type}, {"cd_metrica", type text}, {"vl_acumulado", Int64.Type}, {"vl_semana", Int64.Type}, {"fl_nova_na_semana", Int64.Type}, {"dt_primeira_ocorrencia", type date}, {"dt_ultima_ocorrencia", type date}})
in
    Tipos
