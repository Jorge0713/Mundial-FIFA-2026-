DROP FUNCTION IF EXISTS validar_bloques_partido(integer);
DROP FUNCTION IF EXISTS cronologia_partido(integer);
DROP FUNCTION IF EXISTS ficha_partido(integer);
DROP FUNCTION IF EXISTS estadisticas_partido(integer);
DROP FUNCTION IF EXISTS power_ranking_partido(integer);
DROP FUNCTION IF EXISTS power_ranking_guardametas_partido(integer);
DROP FUNCTION IF EXISTS alineacion_partido(integer, boolean);
DROP FUNCTION IF EXISTS clasificacion_grupo(char);
DROP FUNCTION IF EXISTS power_ranking_torneo(varchar);
DROP FUNCTION IF EXISTS power_ranking_guardametas_torneo(varchar);
DROP FUNCTION IF EXISTS estadisticas_equipo_torneo(varchar);
DROP FUNCTION IF EXISTS valores_partido(integer);
DROP FUNCTION IF EXISTS goles_seleccion(integer, integer);
DROP FUNCTION IF EXISTS minuto_evento(integer, smallint);
DROP FUNCTION IF EXISTS nombre_fifa(varchar, varchar);

CREATE FUNCTION nombre_fifa(p_nombre varchar, p_apellido varchar)
RETURNS text
LANGUAGE sql IMMUTABLE
AS $$
    SELECT CASE
               WHEN p_apellido IS NULL THEN upper(p_nombre COLLATE "und-x-icu")
               ELSE p_nombre || ' ' || upper(p_apellido COLLATE "und-x-icu")
           END;
$$;

CREATE FUNCTION minuto_evento(p_minuto integer, p_tiempo_agregado smallint)
RETURNS text
LANGUAGE sql IMMUTABLE
AS $$
    SELECT p_minuto || '''' || coalesce('+' || p_tiempo_agregado || '''', '');
$$;

CREATE FUNCTION goles_seleccion(p_partido_id integer, p_seleccion_id integer)
RETURNS integer
LANGUAGE sql STABLE
AS $$
    SELECT count(*)::integer
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
    WHERE c.partido_id = p_partido_id
      AND c.periodo <> 'tanda_penales'
      AND ((e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p_seleccion_id)
        OR (e.nombre = 'Gol en propia puerta' AND ps.seleccion_id <> p_seleccion_id));
$$;

CREATE FUNCTION cronologia_partido(p_partido_id integer)
RETURNS TABLE (
    minuto     text,
    evento     varchar,
    detalle    text,
    seleccion  varchar
)
LANGUAGE sql STABLE
AS $$
    SELECT
        minuto_evento(c.minuto, c.tiempo_agregado),
        e.nombre,
        CASE
            WHEN e.nombre = 'Sustitución'
                THEN nombre_fifa(pe.nombre, pe.apellido) || ' entra por ' || nombre_fifa(ps.nombre, ps.apellido)
            ELSE nombre_fifa(pe.nombre, pe.apellido)
        END,
        s.nombre
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    LEFT JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.sale_id
    LEFT JOIN seleccion s ON s.seleccion_id = pe.seleccion_id
    WHERE c.partido_id = p_partido_id
    ORDER BY c.cronologia_id DESC;
$$;

CREATE FUNCTION ficha_partido(p_partido_id integer)
RETURNS TABLE (
    dato   text,
    valor  text
)
LANGUAGE sql STABLE
AS $$
    WITH p AS (
        SELECT pa.*, r.nombre AS ronda, g.nombre AS grupo, sl.nombre AS local, sv.nombre AS visitante,
               e.nombre_fifa AS estadio, cs.nombre AS ciudad
        FROM partido pa
        JOIN ronda r ON r.ronda_id = pa.ronda_id
        JOIN estadio e ON e.estadio_id = pa.estadio_id
        JOIN ciudad_sede cs ON cs.ciudad_sede_id = e.ciudad_sede_id
        LEFT JOIN seleccion sl ON sl.seleccion_id = pa.local_id
        LEFT JOIN seleccion sv ON sv.seleccion_id = pa.visitante_id
        LEFT JOIN grupo g ON g.grupo_id = sl.grupo_id AND r.nombre = 'Fase de grupos'
        WHERE pa.partido_id = p_partido_id
    )
    SELECT x.dato, x.valor
    FROM p
    CROSS JOIN LATERAL (VALUES
        (1, 'Partido', concat_ws(' • ', CASE WHEN p.grupo IS NOT NULL THEN 'Grupo ' || p.grupo ELSE p.ronda END,
                                       'Partido n.º ' || p.partido_id)),
        (2, 'Fecha y hora', to_char(p.hora_inicio, 'HH24:MI') || ' • ' || to_char(p.fecha, 'DD/MM/YYYY')),
        (3, 'Resultado', coalesce(p.local, 'Por definir') || ' '
                         || coalesce(goles_seleccion(p.partido_id, p.local_id) || ' - ' || goles_seleccion(p.partido_id, p.visitante_id), 'vs')
                         || ' ' || coalesce(p.visitante, 'Por definir')
                         || CASE p.definicion WHEN 'prorroga' THEN ' (prórroga)' WHEN 'penales' THEN ' (penales)' ELSE '' END),
        (4, 'Competición', 'Copa Mundial de la FIFA 2026'),
        (5, 'Lugar', p.estadio),
        (6, 'Ciudad', p.ciudad)
    ) x(orden, dato, valor)
    UNION ALL
    SELECT r.nombre, nombre_fifa(a.nombre, a.apellido)
    FROM arbitraje ar
    JOIN arbitro a ON a.arbitro_id = ar.arbitro_id
    JOIN rol r ON r.rol_id = ar.rol_id
    WHERE ar.partido_id = p_partido_id;
$$;

CREATE FUNCTION valores_partido(p_partido_id integer)
RETURNS TABLE (
    seleccion_id  integer,
    nombre        varchar,
    valor         numeric
)
LANGUAGE sql STABLE
AS $$
    SELECT ep.seleccion_id, e.nombre, ep.valor
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    WHERE ep.partido_id = p_partido_id
    UNION ALL
    SELECT x.sel, y.nombre, y.valor
    FROM partido p
    CROSS JOIN LATERAL (VALUES (p.local_id, p.visitante_id), (p.visitante_id, p.local_id)) x(sel, rival)
    CROSS JOIN LATERAL (
        SELECT
            count(*) FILTER (WHERE e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = x.sel)
          + count(*) FILTER (WHERE e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = x.rival) AS goles,
            count(*) FILTER (WHERE e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = x.rival)
          + count(*) FILTER (WHERE e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = x.sel) AS encajados,
            count(*) FILTER (WHERE e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = x.sel) AS autogoles,
            count(*) FILTER (WHERE e.nombre = 'Gol de penal' AND ps.seleccion_id = x.sel) AS penales,
            count(*) FILTER (WHERE e.nombre = 'Segunda tarjeta amarilla' AND ps.seleccion_id = x.sel)
          + count(*) FILTER (WHERE e.nombre = 'Tarjeta roja' AND ps.seleccion_id = x.sel AND j.personal_seleccion_id IS NOT NULL) AS rojas,
            count(*) FILTER (WHERE e.nombre = 'Fuera de juego' AND ps.seleccion_id = x.sel) AS fueras,
            count(*) FILTER (WHERE e.nombre = 'Saque de esquina' AND ps.seleccion_id = x.sel) AS corners,
            count(*) FILTER (WHERE e.nombre = 'Asistencia' AND ps.seleccion_id = x.sel) AS asistencias,
            count(*) FILTER (WHERE e.nombre = 'Tarjeta amarilla' AND ps.seleccion_id = x.sel AND j.personal_seleccion_id IS NOT NULL) AS amarillas
        FROM cronologia c
        JOIN evento e ON e.evento_id = c.evento_id
        JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
        LEFT JOIN jugador j ON j.personal_seleccion_id = ps.personal_seleccion_id
        WHERE c.partido_id = p.partido_id AND c.periodo <> 'tanda_penales'
    ) t
    CROSS JOIN LATERAL (VALUES
        ('Goles', t.goles), ('Encajados', t.encajados), ('Autogoles', t.autogoles), ('Penales marcados', t.penales),
        ('Tarjetas rojas', t.rojas), ('Fueras de juego', t.fueras), ('Saques de esquina', t.corners),
        ('Asistencias', t.asistencias), ('Tarjetas amarillas', t.amarillas)
    ) y(nombre, valor)
    WHERE p.partido_id = p_partido_id AND x.sel IS NOT NULL
    UNION ALL
    SELECT x.sel, y.nombre, y.valor
    FROM partido p
    CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(sel)
    CROSS JOIN LATERAL (
        SELECT (SELECT count(*) FROM cronologia c JOIN evento ev ON ev.evento_id = c.evento_id
                JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
                WHERE c.partido_id = p.partido_id AND c.periodo <> 'tanda_penales'
                  AND ev.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = x.sel)
             - max(ep.valor) FILTER (WHERE e.nombre = 'Goles dentro del área') AS goles_fuera,
               max(ep.valor) FILTER (WHERE e.nombre = 'Remates') - max(ep.valor) FILTER (WHERE e.nombre = 'Remates dentro del área') AS remates_fuera
        FROM estadistica_partido ep
        JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
        WHERE ep.partido_id = p.partido_id AND ep.seleccion_id = x.sel
    ) t
    CROSS JOIN LATERAL (VALUES ('Goles fuera del área', t.goles_fuera), ('Remates fuera del área', t.remates_fuera)) y(nombre, valor)
    WHERE p.partido_id = p_partido_id AND x.sel IS NOT NULL AND y.valor IS NOT NULL;
$$;

CREATE FUNCTION estadisticas_partido(p_partido_id integer)
RETURNS TABLE (
    seccion          text,
    estadistica      text,
    local            varchar,
    valor_local      text,
    visitante        varchar,
    valor_visitante  text
)
LANGUAGE sql STABLE
AS $$
    WITH p AS (SELECT * FROM partido WHERE partido_id = p_partido_id),
    v AS (SELECT * FROM valores_partido(p_partido_id)),
    lista (orden, seccion, etiqueta, nombre) AS (VALUES
        (1, 'Ataque', 'Posesión del balón', 'Posesión'),
        (3, 'Gol', 'Total', 'Goles'),
        (4, 'Gol', 'Encajados', 'Encajados'),
        (5, 'Gol', 'Dentro del área penal', 'Goles dentro del área'),
        (6, 'Gol', 'Fuera del área penal', 'Goles fuera del área'),
        (7, 'Gol', 'Asistencias', 'Asistencias'),
        (8, 'Remates a puerta', 'Total', 'Remates'),
        (9, 'Remates a puerta', 'A puerta', 'Remates a puerta'),
        (10, 'Remates a puerta', 'Fallidos', 'Remates fallidos'),
        (11, 'Remates a puerta', 'Dentro del área penal', 'Remates dentro del área'),
        (12, 'Remates a puerta', 'Fuera del área penal', 'Remates fuera del área'),
        (13, 'Internadas en el último tercio', 'Carril izquierdo', 'Internadas por el carril izquierdo'),
        (14, 'Internadas en el último tercio', 'Carril interior izquierdo', 'Internadas por el carril interior izquierdo'),
        (15, 'Internadas en el último tercio', 'Carril central', 'Internadas por el carril central'),
        (16, 'Internadas en el último tercio', 'Carril interior derecho', 'Internadas por el carril interior derecho'),
        (17, 'Internadas en el último tercio', 'Carril derecho', 'Internadas por el carril derecho'),
        (18, 'Líneas de pase', 'Total', 'Líneas de pase'),
        (19, 'Líneas de pase', 'Detrás', 'Líneas de pase detrás'),
        (20, 'Líneas de pase', 'En medio', 'Líneas de pase en medio'),
        (21, 'Líneas de pase', 'Delante', 'Líneas de pase delante'),
        (22, 'Líneas de pase', 'Recepciones de pases entre la línea de medios y la defensiva', 'Recepciones entre medios y defensa'),
        (23, 'Líneas de pase', 'Recepciones entre líneas', 'Recepciones entre líneas'),
        (24, 'Ruptura de líneas', 'Intentos de ruptura de líneas', 'Intentos de ruptura de líneas'),
        (25, 'Ruptura de líneas', 'Rupturas de líneas', 'Rupturas de líneas'),
        (26, 'Ruptura de líneas', 'Intentos de ruptura de líneas defensivas', 'Intentos de ruptura de la línea defensiva'),
        (27, 'Ruptura de líneas', 'Rupturas de líneas defensivas', 'Rupturas de la línea defensiva'),
        (28, 'Disciplina', 'Tarjetas amarillas', 'Tarjetas amarillas'),
        (29, 'Disciplina', 'Tarjetas rojas', 'Tarjetas rojas'),
        (30, 'Disciplina', 'Faltas recibidas', 'Faltas recibidas'),
        (31, 'Disciplina', 'Fueras de juego', 'Fueras de juego'),
        (32, 'Distribución', 'Pases', 'Pases'),
        (33, 'Distribución', 'Pases completados', 'Pases completados'),
        (34, 'Distribución', 'Centros', 'Centros'),
        (35, 'Distribución', 'Centros completados', 'Centros completados'),
        (36, 'Distribución', 'Cambios de orientación', 'Cambios de orientación'),
        (37, 'Jugadas a balón parado', 'Saques de esquina', 'Saques de esquina'),
        (38, 'Jugadas a balón parado', 'Lanzamientos de falta', 'Lanzamientos de falta'),
        (39, 'Jugadas a balón parado', 'Penaltis marcados', 'Penales marcados'),
        (40, 'Defensa', 'Autogoles', 'Autogoles'),
        (41, 'Defensa', 'Pérdidas de balón provocadas', 'Pérdidas provocadas'),
        (42, 'Defensa', 'Presiones defensivas', 'Presiones defensivas')
    ),
    fila AS (
        SELECT l.orden, l.seccion, l.etiqueta, l.nombre,
               (SELECT v.valor FROM v WHERE v.nombre = l.nombre AND v.seleccion_id = p.local_id) AS vl,
               (SELECT v.valor FROM v WHERE v.nombre = l.nombre AND v.seleccion_id = p.visitante_id) AS vv
        FROM lista l CROSS JOIN p
    )
    SELECT t.seccion, t.etiqueta,
           CASE WHEN t.orden <> 2 THEN sl.nombre END,
           CASE WHEN t.nombre = 'Posesión' THEN round(t.vl) || '%' ELSE trim_scale(t.vl)::text END,
           CASE WHEN t.orden <> 2 THEN sv.nombre END,
           CASE WHEN t.nombre = 'Posesión' THEN round(t.vv) || '%' ELSE trim_scale(t.vv)::text END
    FROM (
        SELECT orden, seccion, etiqueta, nombre, vl, vv FROM fila
        UNION ALL
        SELECT 2, 'Ataque', 'En disputa', 'Posesión', 100 - vl - vv, NULL
        FROM fila WHERE nombre = 'Posesión' AND vl IS NOT NULL
    ) t
    CROSS JOIN p
    JOIN seleccion sl ON sl.seleccion_id = p.local_id
    JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
    WHERE t.vl IS NOT NULL OR t.vv IS NOT NULL
    ORDER BY t.orden;
$$;

CREATE FUNCTION power_ranking_partido(p_partido_id integer)
RETURNS TABLE (
    puesto       bigint,
    jugador      text,
    seleccion    varchar,
    ataque       numeric,
    creatividad  numeric,
    defensa      numeric
)
LANGUAGE sql STABLE
AS $$
    SELECT rank() OVER (ORDER BY a.ataque DESC), nombre_fifa(ps.nombre, ps.apellido), s.nombre,
           a.ataque, a.creatividad, a.defensa
    FROM alineacion a
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = a.personal_seleccion_id
    JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    JOIN seleccion s ON s.seleccion_id = ps.seleccion_id
    WHERE a.partido_id = p_partido_id AND j.posicion <> 'arquero' AND a.ataque + a.creatividad + a.defensa > 0
    ORDER BY 1, 2;
$$;

CREATE FUNCTION power_ranking_guardametas_partido(p_partido_id integer)
RETURNS TABLE (
    puesto            bigint,
    jugador           text,
    seleccion         varchar,
    defensa_porteria  numeric,
    con_posesion      numeric
)
LANGUAGE sql STABLE
AS $$
    SELECT rank() OVER (ORDER BY a.defensa_porteria DESC), nombre_fifa(ps.nombre, ps.apellido), s.nombre,
           a.defensa_porteria, a.con_posesion
    FROM alineacion a
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = a.personal_seleccion_id
    JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    JOIN seleccion s ON s.seleccion_id = ps.seleccion_id
    WHERE a.partido_id = p_partido_id AND j.posicion = 'arquero' AND a.defensa_porteria + a.con_posesion > 0
    ORDER BY 1, 2;
$$;

CREATE FUNCTION alineacion_partido(p_partido_id integer, p_titulares boolean DEFAULT true)
RETURNS TABLE (
    seleccion  varchar,
    formacion  varchar,
    linea      text,
    dorsal     smallint,
    jugador    text,
    capitan    boolean,
    tarjetas   text,
    cambio     text
)
LANGUAGE sql STABLE
AS $$
    SELECT s.nombre, f.nombre,
           CASE j.posicion WHEN 'arquero' THEN 'Guardameta' WHEN 'defensor' THEN 'Defensa'
                           WHEN 'mediocampista' THEN 'Centrocampista' ELSE 'Delantero' END,
           j.dorsal, nombre_fifa(ps.nombre, ps.apellido), a.capitan,
           (SELECT string_agg(e.nombre || ' ' || minuto_evento(c.minuto, c.tiempo_agregado), ', ' ORDER BY c.cronologia_id)
            FROM cronologia c JOIN evento e ON e.evento_id = c.evento_id
            WHERE c.partido_id = a.partido_id AND c.entra_id = a.personal_seleccion_id
              AND e.nombre IN ('Tarjeta amarilla', 'Segunda tarjeta amarilla', 'Tarjeta roja')),
           (SELECT string_agg(CASE WHEN c.sale_id = a.personal_seleccion_id
                                   THEN 'Sale ' || minuto_evento(c.minuto, c.tiempo_agregado) || ', entra ' || nombre_fifa(pe.nombre, pe.apellido)
                                   ELSE 'Entra ' || minuto_evento(c.minuto, c.tiempo_agregado) || ' por ' || nombre_fifa(px.nombre, px.apellido) END,
                              ', ' ORDER BY c.cronologia_id)
            FROM cronologia c
            JOIN evento e ON e.evento_id = c.evento_id
            JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
            JOIN personal_seleccion px ON px.personal_seleccion_id = c.sale_id
            WHERE c.partido_id = a.partido_id AND e.nombre = 'Sustitución'
              AND a.personal_seleccion_id IN (c.entra_id, c.sale_id))
    FROM alineacion a
    JOIN partido p ON p.partido_id = a.partido_id
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = a.personal_seleccion_id
    JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    JOIN seleccion s ON s.seleccion_id = ps.seleccion_id
    LEFT JOIN formacion_partido fp ON fp.partido_id = a.partido_id AND fp.seleccion_id = ps.seleccion_id
    LEFT JOIN formacion f ON f.formacion_id = fp.formacion_id
    WHERE a.partido_id = p_partido_id AND a.titular = p_titulares
    ORDER BY ps.seleccion_id <> p.local_id, array_position(ARRAY['arquero', 'defensor', 'mediocampista', 'delantero']::posicion_jugador[], j.posicion), j.dorsal;
$$;

CREATE FUNCTION clasificacion_grupo(p_grupo char DEFAULT NULL)
RETURNS TABLE (
    grupo       char,
    puesto      bigint,
    equipo      varchar,
    pj          bigint,
    g           bigint,
    e           bigint,
    p           bigint,
    gf          bigint,
    gc          bigint,
    dg          bigint,
    pcd         bigint,
    pts         bigint,
    resultados  text
)
LANGUAGE sql STABLE
AS $$
    WITH partido_grupo AS (
        SELECT pa.partido_id, pa.fecha, pa.hora_inicio, pa.local_id, pa.visitante_id
        FROM partido pa
        JOIN ronda r ON r.ronda_id = pa.ronda_id
        WHERE r.nombre = 'Fase de grupos' AND pa.hora_termino IS NOT NULL
    ),
    resultado AS (
        SELECT pg.partido_id, pg.fecha, pg.hora_inicio, x.seleccion_id,
               goles_seleccion(pg.partido_id, x.seleccion_id) AS gf,
               goles_seleccion(pg.partido_id, x.rival_id) AS gc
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
                   bool_or(ev.nombre = 'Tarjeta amarilla') AS amarilla,
                   bool_or(ev.nombre = 'Segunda tarjeta amarilla') AS segunda,
                   bool_or(ev.nombre = 'Tarjeta roja') AS roja
            FROM cronologia c
            JOIN evento ev ON ev.evento_id = c.evento_id
            JOIN partido_grupo pg ON pg.partido_id = c.partido_id
            WHERE ev.nombre IN ('Tarjeta amarilla', 'Segunda tarjeta amarilla', 'Tarjeta roja')
            GROUP BY c.partido_id, c.entra_id
        ) t
        JOIN personal_seleccion ps ON ps.personal_seleccion_id = t.entra_id
        GROUP BY ps.seleccion_id
    ),
    tabla AS (
        SELECT gr.nombre AS grupo, s.nombre AS equipo,
               count(r.partido_id) AS pj,
               count(*) FILTER (WHERE r.gf > r.gc) AS g,
               count(*) FILTER (WHERE r.gf = r.gc) AS e,
               count(*) FILTER (WHERE r.gf < r.gc) AS p,
               coalesce(sum(r.gf), 0)::bigint AS gf,
               coalesce(sum(r.gc), 0)::bigint AS gc,
               coalesce(sum(r.gf - r.gc), 0)::bigint AS dg,
               coalesce(c.pcd, 0)::bigint AS pcd,
               3 * count(*) FILTER (WHERE r.gf > r.gc) + count(*) FILTER (WHERE r.gf = r.gc) AS pts,
               string_agg(CASE WHEN r.gf > r.gc THEN 'G' WHEN r.gf = r.gc THEN 'E' ELSE 'P' END, ' ' ORDER BY r.fecha, r.hora_inicio) AS resultados
        FROM seleccion s
        JOIN grupo gr ON gr.grupo_id = s.grupo_id
        LEFT JOIN resultado r ON r.seleccion_id = s.seleccion_id
        LEFT JOIN conducta c ON c.seleccion_id = s.seleccion_id
        WHERE p_grupo IS NULL OR gr.nombre = p_grupo
        GROUP BY gr.nombre, s.nombre, c.pcd
    )
    SELECT grupo,
           row_number() OVER (PARTITION BY grupo ORDER BY pts DESC, dg DESC, gf DESC, pcd DESC, equipo),
           equipo, pj, g, e, p, gf, gc, dg, pcd, pts, resultados
    FROM tabla
    ORDER BY 1, 2;
$$;

CREATE FUNCTION power_ranking_torneo(p_seleccion varchar DEFAULT NULL)
RETURNS TABLE (
    puesto       bigint,
    jugador      text,
    seleccion    varchar,
    partidos     bigint,
    ataque       numeric,
    creatividad  numeric,
    defensa      numeric
)
LANGUAGE sql STABLE
AS $$
    SELECT puesto, jugador, seleccion, partidos, ataque, creatividad, defensa
    FROM (
        SELECT rank() OVER (ORDER BY round(avg(a.ataque), 2) DESC) AS puesto,
               nombre_fifa(ps.nombre, ps.apellido) AS jugador, s.nombre AS seleccion, count(*) AS partidos,
               round(avg(a.ataque), 2) AS ataque, round(avg(a.creatividad), 2) AS creatividad, round(avg(a.defensa), 2) AS defensa
        FROM alineacion a
        JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
        JOIN personal_seleccion ps ON ps.personal_seleccion_id = a.personal_seleccion_id
        JOIN seleccion s ON s.seleccion_id = ps.seleccion_id
        WHERE j.posicion <> 'arquero' AND a.ataque + a.creatividad + a.defensa > 0
        GROUP BY a.personal_seleccion_id, ps.nombre, ps.apellido, s.nombre
        HAVING count(*) >= 2
    ) t
    WHERE p_seleccion IS NULL OR t.seleccion = p_seleccion
    ORDER BY puesto, jugador;
$$;

CREATE FUNCTION power_ranking_guardametas_torneo(p_seleccion varchar DEFAULT NULL)
RETURNS TABLE (
    puesto            bigint,
    jugador           text,
    seleccion         varchar,
    partidos          bigint,
    defensa_porteria  numeric,
    con_posesion      numeric
)
LANGUAGE sql STABLE
AS $$
    SELECT puesto, jugador, seleccion, partidos, defensa_porteria, con_posesion
    FROM (
        SELECT rank() OVER (ORDER BY round(avg(a.defensa_porteria), 2) DESC) AS puesto,
               nombre_fifa(ps.nombre, ps.apellido) AS jugador, s.nombre AS seleccion, count(*) AS partidos,
               round(avg(a.defensa_porteria), 2) AS defensa_porteria, round(avg(a.con_posesion), 2) AS con_posesion
        FROM alineacion a
        JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
        JOIN personal_seleccion ps ON ps.personal_seleccion_id = a.personal_seleccion_id
        JOIN seleccion s ON s.seleccion_id = ps.seleccion_id
        WHERE j.posicion = 'arquero' AND a.defensa_porteria + a.con_posesion > 0
        GROUP BY a.personal_seleccion_id, ps.nombre, ps.apellido, s.nombre
        HAVING count(*) >= 2
    ) t
    WHERE p_seleccion IS NULL OR t.seleccion = p_seleccion
    ORDER BY puesto, jugador;
$$;

CREATE FUNCTION estadisticas_equipo_torneo(p_seleccion varchar DEFAULT NULL)
RETURNS TABLE (
    puesto                bigint,
    equipo                varchar,
    goles                 bigint,
    asistencias           numeric,
    remates               numeric,
    remates_a_puerta      numeric,
    tiros_fuera           numeric,
    efectividad           numeric,
    tiros_dentro_area     numeric,
    tiros_fuera_area      numeric,
    remates_de_cabeza     numeric,
    goles_esperados       numeric
)
LANGUAGE sql STABLE
AS $$
    WITH jugado AS (
        SELECT pa.partido_id, x.seleccion_id
        FROM partido pa
        CROSS JOIN LATERAL (VALUES (pa.local_id), (pa.visitante_id)) x(seleccion_id)
        WHERE pa.hora_termino IS NOT NULL AND x.seleccion_id IS NOT NULL
    ),
    suma AS (
        SELECT s.nombre AS equipo,
               (SELECT sum(goles_seleccion(j.partido_id, j.seleccion_id)) FROM jugado j WHERE j.seleccion_id = s.seleccion_id)::bigint AS goles,
               (SELECT count(*) FROM cronologia c JOIN evento ev ON ev.evento_id = c.evento_id
                JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
                WHERE ev.nombre = 'Asistencia' AND ps.seleccion_id = s.seleccion_id AND c.periodo <> 'tanda_penales')::numeric AS asistencias,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Remates') AS remates,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Remates a puerta') AS remates_a_puerta,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Remates fallidos') AS tiros_fuera,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Remates dentro del área') AS tiros_dentro_area,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Remates') - sum(ep.valor) FILTER (WHERE e.nombre = 'Remates dentro del área') AS tiros_fuera_area,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Remates de cabeza') AS remates_de_cabeza,
               sum(ep.valor) FILTER (WHERE e.nombre = 'Goles esperados') AS goles_esperados
        FROM seleccion s
        JOIN estadistica_partido ep ON ep.seleccion_id = s.seleccion_id
        JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
        GROUP BY s.seleccion_id, s.nombre
    )
    SELECT puesto, equipo, goles, asistencias, remates, remates_a_puerta, tiros_fuera,
           efectividad, tiros_dentro_area, tiros_fuera_area, remates_de_cabeza, goles_esperados
    FROM (
        SELECT rank() OVER (ORDER BY goles DESC) AS puesto, equipo, goles, trim_scale(asistencias) AS asistencias,
               trim_scale(remates) AS remates, trim_scale(remates_a_puerta) AS remates_a_puerta, trim_scale(tiros_fuera) AS tiros_fuera,
               round(100.0 * goles / nullif(remates, 0)) AS efectividad,
               trim_scale(tiros_dentro_area) AS tiros_dentro_area, trim_scale(tiros_fuera_area) AS tiros_fuera_area,
               trim_scale(remates_de_cabeza) AS remates_de_cabeza, goles_esperados
        FROM suma
    ) t
    WHERE p_seleccion IS NULL OR equipo = p_seleccion
    ORDER BY puesto, equipo;
$$;

CREATE FUNCTION validar_bloques_partido(p_estadio_id integer DEFAULT NULL)
RETURNS TABLE (estadio varchar, partido integer, bloques bigint, bloques_estadio bigint,
               faltan text, sobran text, cambios_categoria text, resultado text)
LANGUAGE sql STABLE
AS $$
    WITH nivel_categoria AS (
        SELECT categoria_id, hospitalidad,
               CASE WHEN hospitalidad THEN row_number() OVER (PARTITION BY hospitalidad ORDER BY categoria_id)
                    ELSE substring(nombre FROM '[0-9]+')::integer END AS nivel
        FROM categoria
    ),
    bloque_partido AS (
        SELECT p.estadio_id, bc.partido_id, bc.nombre,
               min(bc.ingreso) AS ingreso, count(DISTINCT bc.ingreso) AS ingresos,
               bool_or(n.hospitalidad) AS hospitalidad,
               min(n.nivel) AS nivel_min, max(n.nivel) AS nivel_max
        FROM bloque_categoria bc
        JOIN partido p ON p.partido_id = bc.partido_id
        JOIN nivel_categoria n ON n.categoria_id = bc.categoria_id
        GROUP BY p.estadio_id, bc.partido_id, bc.nombre
    ),
    partidos_estadio AS (
        SELECT estadio_id, count(*) AS partidos
        FROM partido
        GROUP BY estadio_id
    ),
    bloque_estadio AS (
        SELECT b.estadio_id, b.nombre, count(*) AS veces,
               count(DISTINCT b.ingreso) + max(b.ingresos) - 1 AS ingresos,
               count(DISTINCT b.hospitalidad) AS tipos,
               min(b.nivel_min) AS min_min, max(b.nivel_min) AS max_min,
               min(b.nivel_max) AS min_max, max(b.nivel_max) AS max_max,
               count(*) * 2 > max(pe.partidos) AS del_estadio
        FROM bloque_partido b
        JOIN partidos_estadio pe ON pe.estadio_id = b.estadio_id
        GROUP BY b.estadio_id, b.nombre
    ),
    revision AS (
        SELECT p.estadio_id, p.partido_id,
               (SELECT count(*) FROM bloque_partido b WHERE b.partido_id = p.partido_id) AS bloques,
               (SELECT count(*) FROM bloque_estadio be WHERE be.estadio_id = p.estadio_id AND be.del_estadio) AS bloques_estadio,
               (SELECT string_agg(be.nombre, ', ' ORDER BY be.nombre)
                FROM bloque_estadio be
                WHERE be.estadio_id = p.estadio_id AND be.del_estadio
                  AND NOT EXISTS (SELECT 1 FROM bloque_partido b WHERE b.partido_id = p.partido_id AND b.nombre = be.nombre)) AS faltan,
               (SELECT string_agg(b.nombre, ', ' ORDER BY b.nombre)
                FROM bloque_partido b
                JOIN bloque_estadio be ON be.estadio_id = b.estadio_id AND be.nombre = b.nombre
                WHERE b.partido_id = p.partido_id AND NOT be.del_estadio) AS sobran,
               (SELECT string_agg(b.nombre || ' (' ||
                       CASE WHEN be.tipos > 1 THEN 'hospitalidad en unos partidos y normal en otros'
                            WHEN be.ingresos > 1 THEN 'ingreso distinto entre partidos'
                            ELSE 'nivel ' || b.nivel_min || CASE WHEN b.nivel_max <> b.nivel_min THEN '-' || b.nivel_max ELSE '' END
                                 || ' aquí, de ' || be.min_min || ' a ' || be.max_max || ' en el estadio' END || ')',
                       ', ' ORDER BY b.nombre)
                FROM bloque_partido b
                JOIN bloque_estadio be ON be.estadio_id = b.estadio_id AND be.nombre = b.nombre
                WHERE b.partido_id = p.partido_id
                  AND (be.tipos > 1 OR be.ingresos > 1
                       OR b.nivel_min - be.min_min > 1 OR be.max_min - b.nivel_min > 1
                       OR b.nivel_max - be.min_max > 1 OR be.max_max - b.nivel_max > 1)) AS cambios_categoria
        FROM partido p
        WHERE p_estadio_id IS NULL OR p.estadio_id = p_estadio_id
    )
    SELECT e.nombre, r.partido_id, r.bloques, r.bloques_estadio, r.faltan, r.sobran, r.cambios_categoria,
           CASE WHEN r.bloques = r.bloques_estadio AND r.faltan IS NULL AND r.sobran IS NULL AND r.cambios_categoria IS NULL
                THEN 'OK' ELSE 'REVISAR' END
    FROM revision r
    JOIN estadio e ON e.estadio_id = r.estadio_id
    ORDER BY e.nombre, r.partido_id;
$$;
