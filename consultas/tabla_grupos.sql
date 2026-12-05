WITH partido_grupo AS (
    SELECT p.partido_id, pv.fecha, p.local_id, p.visitante_id
    FROM partido p
    JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
    JOIN ronda r ON r.ronda_id = pv.ronda_id
    WHERE r.nombre = 'Fase de grupos'
),
gol AS (
    SELECT c.partido_id,
           CASE WHEN e.nombre = 'Gol en propia puerta'
                THEN CASE WHEN ps.seleccion_id = pg.local_id THEN pg.visitante_id ELSE pg.local_id END
                ELSE ps.seleccion_id END AS seleccion_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
    JOIN partido_grupo pg ON pg.partido_id = c.partido_id
    WHERE e.nombre IN ('Gol', 'Gol de penal', 'Gol en propia puerta')
      AND c.periodo <> 'tanda_penales'
),
resultado AS (
    SELECT pg.partido_id, pg.fecha, x.seleccion_id, x.rival_id,
           (SELECT count(*) FROM gol g WHERE g.partido_id = pg.partido_id AND g.seleccion_id = x.seleccion_id) AS gf,
           (SELECT count(*) FROM gol g WHERE g.partido_id = pg.partido_id AND g.seleccion_id = x.rival_id) AS gc
    FROM partido_grupo pg
    CROSS JOIN LATERAL (VALUES (pg.local_id, pg.visitante_id), (pg.visitante_id, pg.local_id)) x(seleccion_id, rival_id)
),
conducta AS (
    SELECT ps.seleccion_id,
           sum(CASE WHEN t.roja AND t.amarilla THEN -5
                    WHEN t.roja THEN -4
                    WHEN t.segunda THEN -3
                    WHEN t.amarilla THEN -1
                    ELSE 0 END) AS pcd
    FROM (
        SELECT c.partido_id, c.entra_id,
               bool_or(e.nombre = 'Tarjeta amarilla') AS amarilla,
               bool_or(e.nombre = 'Segunda tarjeta amarilla') AS segunda,
               bool_or(e.nombre = 'Tarjeta roja') AS roja
        FROM cronologia c
        JOIN evento e ON e.evento_id = c.evento_id
        JOIN partido_grupo pg ON pg.partido_id = c.partido_id
        WHERE e.nombre IN ('Tarjeta amarilla', 'Segunda tarjeta amarilla', 'Tarjeta roja')
        GROUP BY c.partido_id, c.entra_id
    ) t
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = t.entra_id
    GROUP BY ps.seleccion_id
),
tabla AS (
    SELECT g.nombre AS grupo, s.nombre AS equipo,
           count(r.partido_id) AS pj,
           count(*) FILTER (WHERE r.gf > r.gc) AS g,
           count(*) FILTER (WHERE r.gf = r.gc) AS e,
           count(*) FILTER (WHERE r.gf < r.gc) AS p,
           coalesce(sum(r.gf), 0) AS gf,
           coalesce(sum(r.gc), 0) AS gc,
           coalesce(sum(r.gf - r.gc), 0) AS dg,
           coalesce(c.pcd, 0) AS pcd,
           3 * count(*) FILTER (WHERE r.gf > r.gc) + count(*) FILTER (WHERE r.gf = r.gc) AS pts,
           string_agg(CASE WHEN r.gf > r.gc THEN 'G' WHEN r.gf = r.gc THEN 'E' ELSE 'P' END, ' ' ORDER BY r.fecha) AS resultados
    FROM seleccion s
    JOIN grupo g ON g.grupo_id = s.grupo_id
    LEFT JOIN resultado r ON r.seleccion_id = s.seleccion_id
    LEFT JOIN conducta c ON c.seleccion_id = s.seleccion_id
    GROUP BY g.nombre, s.nombre, c.pcd
)
SELECT grupo,
       row_number() OVER (PARTITION BY grupo ORDER BY pts DESC, dg DESC, gf DESC, pcd DESC) AS pos,
       equipo, pj, g, e, p, gf, gc, dg, pcd, pts, resultados
FROM tabla
ORDER BY grupo, pos;
