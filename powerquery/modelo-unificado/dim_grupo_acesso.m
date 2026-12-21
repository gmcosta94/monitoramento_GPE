// GERADO por tools/gpe_repo.py a partir de powerbi/modelo-unificado/tables/dim_grupo_acesso.tmdl. Não edite aqui.
let
    Fonte = #table(
        type table [cd_grupo = text, no_grupo = text, no_rotulo = text, no_plural = text, ds_nivel = text, nu_ordem = Int64.Type, fl_individual = Int64.Type],
        {
            {"-", "(sem grupo)", "", "", "Rede", 0, 0},
            {"sec_06_secretario_adjunto", "Secretário(a) Adjunto(a)", "Secretário Adjunto", "secretários adjuntos", "Secretaria", 1, 1},
            {"sec_07_assistente_secretario", "Assistente do Secretário", "Assistente Secretário", "assistentes", "Secretaria", 2, 1},
            {"sec_08_coord_pedagogico", "Coordenador(a) Geral Pedagógico", "Coord. Pedagógico", "coordenadores", "Secretaria", 3, 1},
            {"sec_09_assist_coord_pedagogica", "Assistente da Coordenação Pedagógica", "Assistente Coord. Pedag.", "assistentes", "Secretaria", 4, 1},
            {"sec_10_coord_gestao_pessoas", "Coordenador(a) Geral de Gestão de Pessoas", "Coord. Gestão Pessoas", "coordenadores", "Secretaria", 5, 1},
            {"sec_11_assist_gestao_pessoas", "Assistente da Coordenação de Gestão de Pessoas", "Assistente Gestão Pessoas", "assistentes", "Secretaria", 6, 1},
            {"sec_12_coord_administrativo", "Coordenador(a) Geral Administrativo", "Coord. Geral Adm.", "coordenadores", "Secretaria", 7, 1},
            {"sec_13_assist_coord_administrativa", "Assistente da Coordenação Administrativa", "Assistente Coord. Adm.", "assistentes", "Secretaria", 8, 1},
            {"sec_total", "Equipe da secretaria (perfis 6 a 13)", "Secretaria", "profissionais", "Secretaria", 9, 0},
            {"esc_diretor_vice", "Diretor(a) e vice-diretor(a)", "Diretores", "diretores", "Escola", 11, 1},
            {"esc_docente", "Docentes", "Docentes", "docentes", "Escola", 12, 1},
            {"esc_sec_escolar", "Secretário(a) escolar", "Sec. escolares", "secretários", "Escola", 13, 1},
            {"esc_monitor", "Monitor(a)", "Monitores", "monitores", "Escola", 14, 1},
            {"esc_coord_pedagogico", "Coordenador(a) pedagógico(a)", "Coord. pedag.", "coordenadores", "Escola", 15, 1}
        })
in
    Fonte
