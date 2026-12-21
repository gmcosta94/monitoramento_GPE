// GERADO por tools/gpe_repo.py a partir de modelo-unificado/tmdl/tables/fato_movimentacao.tmdl. Não edite aqui.
let
    Fonte = Value.NativeQuery(AmazonRedshift.Database("{{REDSHIFT_HOST}}:5439","gpe",[Implementation="2.0"]), «modelo-unificado/sql/q_fato_movimentacao.sql», null, [EnableFolding=true]),
    Tipos = Table.TransformColumnTypes(Fonte, {{"co_movimentacao", Int64.Type}, {"co_rede", Int64.Type}, {"co_escola", Int64.Type}, {"co_matricula", Int64.Type}, {"nu_ano_letivo", Int64.Type}, {"co_situacao_matricula", Int64.Type}, {"no_situacao_matricula", type text}, {"nu_ordem_tipo", Int64.Type}, {"no_tipo_movimentacao", type text}, {"nu_ordem_etapa", Int64.Type}, {"no_grupo_etapa", type text}, {"dt_movimentacao", type date}, {"fl_semana", Int64.Type}})
in
    Tipos
