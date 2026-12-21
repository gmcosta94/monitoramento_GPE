SELECT
    g.co_instituicao,
    g.co_instituicao_sgp,
    s.co_municipio
FROM public.tb_instituicao AS g
left JOIN sgp2.institucional.tb_instituicao AS s
    ON s.co_instituicao = g.co_instituicao_sgp
where g.no_instituicao like '%Secretaria Municipal de Educação%'
