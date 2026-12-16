DROP TABLE IF EXISTS pg_temp.validacion, pg_temp.linea, pg_temp.boleto_linea, pg_temp.ocupacion;
DROP VIEW IF EXISTS pg_temp.oferta;
CREATE TEMP TABLE validacion (
    grupo        varchar(30)  NOT NULL,
    regla        varchar(200) NOT NULL,
    violaciones  bigint       NOT NULL
);

INSERT INTO validacion SELECT 'Subtipos', 'Cada persona es jugador o cuerpo técnico, nunca los dos ni ninguno', count(*) FROM (
    SELECT ps.personal_seleccion_id
    FROM personal_seleccion ps
    LEFT JOIN jugador j ON j.personal_seleccion_id = ps.personal_seleccion_id
    LEFT JOIN cuerpo_tecnico ct ON ct.personal_seleccion_id = ps.personal_seleccion_id
    WHERE (j.personal_seleccion_id IS NULL) = (ct.personal_seleccion_id IS NULL)
) v;

INSERT INTO validacion SELECT 'Selecciones', 'Dorsal sin repetir dentro de una selección', count(*) FROM (
    SELECT ps.seleccion_id, j.dorsal
    FROM jugador j
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = j.personal_seleccion_id
    GROUP BY ps.seleccion_id, j.dorsal
    HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Selecciones', 'Cada selección tiene al menos un arquero y un director técnico', count(*) FROM (
    SELECT s.seleccion_id
    FROM seleccion s
    JOIN personal_seleccion ps ON ps.seleccion_id = s.seleccion_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = ps.personal_seleccion_id
    LEFT JOIN cuerpo_tecnico ct ON ct.personal_seleccion_id = ps.personal_seleccion_id
    GROUP BY s.seleccion_id
    HAVING count(*) FILTER (WHERE j.posicion = 'arquero') = 0
        OR count(*) FILTER (WHERE ct.cargo = 'director_tecnico') = 0
) v;

INSERT INTO validacion SELECT 'Selecciones', 'Cada grupo tiene 4 selecciones', count(*) FROM (
    SELECT g.grupo_id
    FROM grupo g
    LEFT JOIN seleccion s ON s.grupo_id = g.grupo_id
    GROUP BY g.grupo_id
    HAVING count(s.seleccion_id) <> 4
) v;

INSERT INTO validacion SELECT 'Sedes', 'Cada anfitrión tiene ciudad y cada ciudad tiene estadio', count(*) FROM (
    SELECT a.anfitrion_id
    FROM anfitrion a
    LEFT JOIN ciudad_sede cs ON cs.anfitrion_id = a.anfitrion_id
    WHERE cs.ciudad_sede_id IS NULL
    UNION ALL
    SELECT cs.ciudad_sede_id
    FROM ciudad_sede cs
    LEFT JOIN estadio e ON e.ciudad_sede_id = cs.ciudad_sede_id
    WHERE e.estadio_id IS NULL
) v;

INSERT INTO validacion SELECT 'Partidos', 'Partido jugado con local, visitante y término', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    WHERE (p.local_id IS NULL) <> (p.visitante_id IS NULL)
       OR (p.definicion IS NOT NULL AND (p.local_id IS NULL OR p.hora_termino IS NULL))
) v;

INSERT INTO validacion SELECT 'Partidos', 'Local y visitante son selecciones distintas', count(*) FROM (
    SELECT partido_id FROM partido WHERE local_id = visitante_id
) v;

INSERT INTO validacion SELECT 'Partidos', 'Fecha de cada partido dentro del torneo (11 jun a 19 jul 2026)', count(*) FROM (
    SELECT partido_id FROM partido WHERE fecha NOT BETWEEN DATE '2026-06-11' AND DATE '2026-07-19'
) v;

INSERT INTO validacion SELECT 'Partidos', 'En fase de grupos juegan selecciones del mismo grupo', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN ronda r ON r.ronda_id = p.ronda_id
    JOIN seleccion sl ON sl.seleccion_id = p.local_id
    JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
    WHERE r.nombre = 'Fase de grupos' AND sl.grupo_id <> sv.grupo_id
) v;

INSERT INTO validacion SELECT 'Partidos', 'Sin prórroga ni penales en fase de grupos', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN ronda r ON r.ronda_id = p.ronda_id
    WHERE r.nombre = 'Fase de grupos' AND p.definicion IN ('prorroga', 'penales')
) v;

INSERT INTO validacion SELECT 'Partidos', 'Cada selección juega 3 partidos de grupos, sin rivales repetidos', count(*) FROM (
    WITH grupos AS (
        SELECT p.partido_id, p.local_id, p.visitante_id
        FROM partido p
        JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE r.nombre = 'Fase de grupos'
    )
    SELECT s.seleccion_id::text
    FROM seleccion s
    LEFT JOIN grupos g ON s.seleccion_id IN (g.local_id, g.visitante_id)
    GROUP BY s.seleccion_id
    HAVING count(g.partido_id) <> 3
    UNION ALL
    SELECT least(local_id, visitante_id) || '-' || greatest(local_id, visitante_id)
    FROM grupos
    GROUP BY least(local_id, visitante_id), greatest(local_id, visitante_id)
    HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Partidos', 'Las rondas van en orden de fechas', count(*) FROM (
    SELECT pv1.partido_id, pv2.partido_id
    FROM partido pv1
    JOIN ronda r1 ON r1.ronda_id = pv1.ronda_id
    JOIN partido pv2 ON pv2.partido_id <> pv1.partido_id
    JOIN ronda r2 ON r2.ronda_id = pv2.ronda_id
    WHERE r1.ronda_id < r2.ronda_id AND pv1.fecha > pv2.fecha
) v;

INSERT INTO validacion SELECT 'Partidos', 'Una selección no juega dos partidos el mismo día', count(*) FROM (
    SELECT x.seleccion_id, p.fecha
    FROM partido p
    CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(seleccion_id)
    WHERE x.seleccion_id IS NOT NULL
    GROUP BY x.seleccion_id, p.fecha
    HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Partidos', 'Cada partido jugado tiene la formación de sus dos selecciones y cada estadística de las dos o de ninguna (el M16 no trae las de seguimiento), con posesión siempre', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    WHERE p.definicion IS NOT NULL
      AND ((SELECT count(*) FROM formacion_partido f WHERE f.partido_id = p.partido_id) <> 2
        OR (SELECT count(*) FROM estadistica_partido e JOIN estadistica x ON x.estadistica_id = e.estadistica_id
            WHERE e.partido_id = p.partido_id AND x.nombre = 'Posesión') <> 2
        OR EXISTS (SELECT 1 FROM estadistica_partido e WHERE e.partido_id = p.partido_id
                   GROUP BY e.estadistica_id HAVING count(*) <> 2))
) v;

INSERT INTO validacion SELECT 'Partidos', 'Formaciones y estadísticas solo de las selecciones del partido', count(*) FROM (
    SELECT f.partido_id FROM formacion_partido f JOIN partido p ON p.partido_id = f.partido_id
    WHERE f.seleccion_id IS DISTINCT FROM p.local_id AND f.seleccion_id IS DISTINCT FROM p.visitante_id
    UNION ALL
    SELECT e.partido_id FROM estadistica_partido e JOIN partido p ON p.partido_id = e.partido_id
    WHERE e.seleccion_id IS DISTINCT FROM p.local_id AND e.seleccion_id IS DISTINCT FROM p.visitante_id
) v;

INSERT INTO validacion SELECT 'Partidos', 'Posesión de cada equipo entre 0 y 100 y la suma no pasa de 100; pases y centros completados no pasan del total', count(*) FROM (
    WITH v AS (
        SELECT ep.partido_id, ep.seleccion_id, e.nombre, ep.valor
        FROM estadistica_partido ep
        JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    )
    SELECT partido_id FROM v WHERE nombre = 'Posesión' GROUP BY partido_id
    HAVING max(valor) > 100 OR sum(valor) > 100
    UNION ALL
    SELECT a.partido_id FROM v a JOIN v b ON b.partido_id = a.partido_id AND b.seleccion_id = a.seleccion_id
    WHERE (a.nombre, b.nombre) IN (('Pases completados', 'Pases'), ('Centros completados', 'Centros')) AND a.valor > b.valor
) v;

INSERT INTO validacion SELECT 'Partidos', 'Goles dentro del área no pasan de los goles de sus jugadores en la cronología y remates dentro del área no pasan de los remates', count(*) FROM (
    WITH v AS (
        SELECT ep.partido_id, ep.seleccion_id, e.nombre, ep.valor
        FROM estadistica_partido ep
        JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    ),
    goles AS (
        SELECT c.partido_id, ps.seleccion_id, count(*) AS goles
        FROM cronologia c
        JOIN evento e ON e.evento_id = c.evento_id
        JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
        WHERE e.nombre IN ('Gol', 'Gol de penal') AND c.periodo <> 'tanda_penales'
        GROUP BY c.partido_id, ps.seleccion_id
    )
    SELECT d.partido_id FROM v d
    LEFT JOIN goles g ON g.partido_id = d.partido_id AND g.seleccion_id = d.seleccion_id
    WHERE d.nombre = 'Goles dentro del área' AND d.valor > coalesce(g.goles, 0)
    UNION ALL
    SELECT d.partido_id FROM v d JOIN v r ON r.partido_id = d.partido_id AND r.seleccion_id = d.seleccion_id
    WHERE d.nombre = 'Remates dentro del área' AND r.nombre = 'Remates' AND d.valor > r.valor
) v;

INSERT INTO validacion SELECT 'Alineación', '11 titulares y 1 capitán por equipo en cada partido', count(*) FROM (
    SELECT p.partido_id, x.seleccion_id
    FROM partido p
    CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(seleccion_id)
    LEFT JOIN personal_seleccion ps ON ps.seleccion_id = x.seleccion_id
    LEFT JOIN alineacion a ON a.partido_id = p.partido_id AND a.personal_seleccion_id = ps.personal_seleccion_id
    WHERE x.seleccion_id IS NOT NULL
    GROUP BY p.partido_id, x.seleccion_id
    HAVING count(*) FILTER (WHERE a.titular) <> 11 OR count(*) FILTER (WHERE a.capitan) <> 1
) v;

INSERT INTO validacion SELECT 'Alineación', 'Los jugadores alineados son de las selecciones del partido', count(*) FROM (
    SELECT a.partido_id, a.personal_seleccion_id
    FROM alineacion a
    JOIN partido p ON p.partido_id = a.partido_id
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = a.personal_seleccion_id
    WHERE ps.seleccion_id IS DISTINCT FROM p.local_id AND ps.seleccion_id IS DISTINCT FROM p.visitante_id
) v;

INSERT INTO validacion SELECT 'Alineación', 'La formación suma 10 jugadores de campo y hay un arquero titular', count(*) FROM (
    SELECT fp.partido_id, fp.seleccion_id
    FROM formacion_partido fp
    JOIN formacion f ON f.formacion_id = fp.formacion_id
    LEFT JOIN personal_seleccion ps ON ps.seleccion_id = fp.seleccion_id
    LEFT JOIN alineacion a ON a.partido_id = fp.partido_id AND a.personal_seleccion_id = ps.personal_seleccion_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    GROUP BY fp.partido_id, fp.seleccion_id, f.nombre
    HAVING (SELECT sum(d::int) FROM unnest(string_to_array(f.nombre, '-')) d) <> 10
        OR count(*) FILTER (WHERE a.titular AND j.posicion = 'arquero') < 1
) v;

INSERT INTO validacion SELECT 'Alineación', 'Cada equipo de cada partido jugado tiene power rankings (10 jugadores de campo y un arquero por lo menos)', count(*) FROM (
    SELECT p.partido_id, x.seleccion_id
    FROM partido p
    CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(seleccion_id)
    LEFT JOIN personal_seleccion ps ON ps.seleccion_id = x.seleccion_id
    LEFT JOIN alineacion a ON a.partido_id = p.partido_id AND a.personal_seleccion_id = ps.personal_seleccion_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    WHERE x.seleccion_id IS NOT NULL
    GROUP BY p.partido_id, x.seleccion_id
    HAVING count(*) FILTER (WHERE j.posicion <> 'arquero' AND a.ataque > 0 AND a.creatividad > 0 AND a.defensa > 0) < 10
        OR count(*) FILTER (WHERE j.posicion = 'arquero' AND a.defensa_porteria > 0 AND a.con_posesion > 0) < 1
) v;

INSERT INTO validacion SELECT 'Alineación', 'Los arqueros solo tienen defensa de la portería y con la posesión; los de campo, solo ataque, creatividad y defensa', count(*) FROM (
    SELECT a.partido_id, a.personal_seleccion_id
    FROM alineacion a
    JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    WHERE (j.posicion = 'arquero' AND a.ataque + a.creatividad + a.defensa > 0)
       OR (j.posicion <> 'arquero' AND a.defensa_porteria + a.con_posesion > 0)
) v;

INSERT INTO validacion SELECT 'Cronología', 'Las personas de la cronología son de las selecciones del partido (salvo premios del torneo)', count(*) FROM (
    SELECT c.cronologia_id
    FROM cronologia c
    JOIN partido p ON p.partido_id = c.partido_id
    JOIN evento e ON e.evento_id = c.evento_id
    LEFT JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.sale_id
    WHERE e.nombre NOT IN ('Balón de Oro', 'Balón de Plata', 'Balón de Bronce', 'Bota de Oro', 'Bota de Plata', 'Bota de Bronce', 'Guante de Oro', 'Mejor Jugador Joven')
      AND ((c.entra_id IS NOT NULL AND pe.seleccion_id IS DISTINCT FROM p.local_id AND pe.seleccion_id IS DISTINCT FROM p.visitante_id)
       OR (c.sale_id IS NOT NULL AND ps.seleccion_id IS DISTINCT FROM p.local_id AND ps.seleccion_id IS DISTINCT FROM p.visitante_id))
) v;

INSERT INTO validacion SELECT 'Cronología', 'La definición del partido coincide con los periodos jugados', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN cronologia c ON c.partido_id = p.partido_id
    WHERE p.definicion IS NOT NULL
    GROUP BY p.partido_id, p.definicion
    HAVING p.definicion <> CASE
        WHEN bool_or(c.periodo = 'tanda_penales') THEN 'penales'::definicion_partido
        WHEN bool_or(c.periodo IN ('prorroga_primer_tiempo', 'prorroga_segundo_tiempo')) THEN 'prorroga'::definicion_partido
        ELSE 'tiempo_regular'::definicion_partido END
) v;

INSERT INTO validacion SELECT 'Cronología', 'Sustitución: entra un suplente y sale un alineado de la misma selección', count(*) FROM (
    SELECT c.cronologia_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    LEFT JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.sale_id
    LEFT JOIN alineacion ae ON ae.partido_id = c.partido_id AND ae.personal_seleccion_id = c.entra_id
    LEFT JOIN alineacion asa ON asa.partido_id = c.partido_id AND asa.personal_seleccion_id = c.sale_id
    WHERE (e.nombre <> 'Sustitución' AND c.sale_id IS NOT NULL)
       OR (e.nombre = 'Sustitución' AND (c.entra_id IS NULL OR c.sale_id IS NULL
           OR pe.seleccion_id IS DISTINCT FROM ps.seleccion_id
           OR ae.personal_seleccion_id IS NULL OR asa.personal_seleccion_id IS NULL OR ae.titular))
) v;

INSERT INTO validacion SELECT 'Cronología', 'Un jugador no entra ni sale dos veces de cambio en un partido', count(*) FROM (
    SELECT c.partido_id, x.persona, x.rol
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    CROSS JOIN LATERAL (VALUES (c.entra_id, 'entra'), (c.sale_id, 'sale')) x(persona, rol)
    WHERE e.nombre = 'Sustitución' AND x.persona IS NOT NULL
    GROUP BY c.partido_id, x.persona, x.rol
    HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Cronología', 'Goles y asistencias son de jugadores alineados en el partido', count(*) FROM (
    SELECT c.cronologia_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    LEFT JOIN alineacion a ON a.partido_id = c.partido_id AND a.personal_seleccion_id = c.entra_id
    WHERE e.nombre IN ('Gol', 'Gol de penal', 'Gol en propia puerta', 'Asistencia') AND a.personal_seleccion_id IS NULL
) v;

INSERT INTO validacion SELECT 'Cronología', 'Toda segunda amarilla tiene una amarilla antes', count(*) FROM (
    SELECT c2.cronologia_id
    FROM cronologia c2
    JOIN evento e2 ON e2.evento_id = c2.evento_id
    WHERE e2.nombre = 'Segunda tarjeta amarilla'
      AND NOT EXISTS (
          SELECT 1 FROM cronologia c1 JOIN evento e1 ON e1.evento_id = c1.evento_id
          WHERE c1.partido_id = c2.partido_id AND c1.entra_id = c2.entra_id
            AND e1.nombre = 'Tarjeta amarilla' AND c1.cronologia_id < c2.cronologia_id)
) v;

INSERT INTO validacion SELECT 'Cronología', 'Toda segunda amarilla tiene su tarjeta roja en el mismo minuto', count(*) FROM (
    SELECT c2.cronologia_id
    FROM cronologia c2
    JOIN evento e2 ON e2.evento_id = c2.evento_id
    WHERE e2.nombre = 'Segunda tarjeta amarilla'
      AND (SELECT count(*) FROM cronologia c1 JOIN evento e1 ON e1.evento_id = c1.evento_id
           WHERE c1.partido_id = c2.partido_id AND c1.entra_id = c2.entra_id AND e1.nombre = 'Tarjeta roja'
             AND c1.periodo = c2.periodo AND c1.minuto = c2.minuto
             AND c1.tiempo_agregado IS NOT DISTINCT FROM c2.tiempo_agregado) <> 1
) v;

INSERT INTO validacion SELECT 'Cronología', 'Un expulsado no anota, asiste ni entra después', count(*) FROM (
    WITH expulsion AS (
        SELECT c.partido_id, c.entra_id AS persona, min(c.cronologia_id) AS desde
        FROM cronologia c JOIN evento e ON e.evento_id = c.evento_id
        WHERE e.nombre IN ('Tarjeta roja', 'Segunda tarjeta amarilla') AND c.entra_id IS NOT NULL
        GROUP BY c.partido_id, c.entra_id
    )
    SELECT c.cronologia_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN expulsion x ON x.partido_id = c.partido_id AND c.entra_id = x.persona
    WHERE c.cronologia_id > x.desde
      AND c.periodo <> 'tanda_penales'
      AND e.nombre IN ('Gol', 'Gol de penal', 'Gol en propia puerta', 'Asistencia', 'Sustitución')
) v;

INSERT INTO validacion SELECT 'Cronología', 'Eliminatoria sin empate, salvo que se defina en penales con ganador', count(*) FROM (
    WITH marcador AS (
        SELECT p.partido_id, p.definicion, r.nombre <> 'Fase de grupos' AS es_eliminatoria,
               count(*) FILTER (WHERE c.periodo <> 'tanda_penales' AND ((e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.local_id) OR (e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = p.visitante_id))) AS gl,
               count(*) FILTER (WHERE c.periodo <> 'tanda_penales' AND ((e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.visitante_id) OR (e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = p.local_id))) AS gv,
               count(*) FILTER (WHERE c.periodo = 'tanda_penales' AND e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.local_id) AS pl,
               count(*) FILTER (WHERE c.periodo = 'tanda_penales' AND e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.visitante_id) AS pvi
        FROM partido p
        JOIN ronda r ON r.ronda_id = p.ronda_id
        LEFT JOIN cronologia c ON c.partido_id = p.partido_id
        LEFT JOIN evento e ON e.evento_id = c.evento_id
        LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
        WHERE p.definicion IS NOT NULL
        GROUP BY p.partido_id, p.definicion, r.nombre
    )
    SELECT partido_id FROM marcador
    WHERE (es_eliminatoria AND definicion <> 'penales' AND gl = gv)
       OR (definicion = 'penales' AND (gl <> gv OR pl = pvi))
) v;

INSERT INTO validacion SELECT 'Cronología', 'El minuto corresponde a su periodo', count(*) FROM (
    SELECT cronologia_id FROM cronologia
    WHERE (periodo = 'primer_tiempo' AND minuto > 45)
       OR (periodo = 'segundo_tiempo' AND (minuto < 45 OR minuto > 90))
       OR (periodo = 'prorroga_primer_tiempo' AND (minuto < 90 OR minuto > 105))
       OR (periodo = 'prorroga_segundo_tiempo' AND (minuto < 105 OR minuto > 120))
       OR (periodo IN ('descanso', 'descanso_prorroga', 'tanda_penales', 'antes_del_partido', 'antes_de_prorroga', 'antes_de_penales') AND tiempo_agregado IS NOT NULL)
) v;

INSERT INTO validacion SELECT 'Cronología', 'Todo partido jugado tiene el evento Final de partido', count(*) FROM (
    SELECT p.partido_id FROM partido p
    WHERE p.definicion IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM cronologia c JOIN evento e ON e.evento_id = c.evento_id
                      WHERE c.partido_id = p.partido_id AND e.nombre = 'Final de partido')
) v;

INSERT INTO validacion SELECT 'Premios', 'Cada partido jugado tiene un jugador del partido y estaba en la alineación', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    LEFT JOIN (cronologia c JOIN evento e ON e.evento_id = c.evento_id AND e.nombre = 'Jugador del partido') ON c.partido_id = p.partido_id
    LEFT JOIN alineacion a ON a.partido_id = p.partido_id AND a.personal_seleccion_id = c.entra_id
    WHERE p.definicion IS NOT NULL
    GROUP BY p.partido_id
    HAVING count(c.cronologia_id) <> 1 OR count(a.personal_seleccion_id) <> 1
) v;

INSERT INTO validacion SELECT 'Premios', 'Cada premio del torneo se da una vez, en la final y a un jugador', count(*) FROM (
    SELECT e.evento_id
    FROM evento e
    LEFT JOIN cronologia c ON c.evento_id = e.evento_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = c.entra_id
    LEFT JOIN partido p ON p.partido_id = c.partido_id
    LEFT JOIN ronda r ON r.ronda_id = p.ronda_id
    WHERE e.nombre IN ('Balón de Oro', 'Balón de Plata', 'Balón de Bronce', 'Bota de Oro', 'Bota de Plata', 'Bota de Bronce', 'Guante de Oro', 'Mejor Jugador Joven')
    GROUP BY e.evento_id
    HAVING count(c.cronologia_id) <> 1 OR count(j.personal_seleccion_id) <> 1 OR count(*) FILTER (WHERE r.nombre = 'Final') <> 1
) v;

INSERT INTO validacion SELECT 'Premios', 'Los premios van sin minuto y al final; guante a un arquero y joven nacido desde 2005', count(*) FROM (
    SELECT c.cronologia_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
    JOIN jugador j ON j.personal_seleccion_id = c.entra_id
    WHERE (e.nombre = 'Jugador del partido' OR e.nombre IN ('Balón de Oro', 'Balón de Plata', 'Balón de Bronce', 'Bota de Oro', 'Bota de Plata', 'Bota de Bronce', 'Guante de Oro', 'Mejor Jugador Joven'))
      AND (c.minuto IS NOT NULL OR c.sale_id IS NOT NULL OR c.periodo <> 'fin_del_partido'
           OR (e.nombre = 'Guante de Oro' AND j.posicion <> 'arquero')
           OR (e.nombre = 'Mejor Jugador Joven' AND ps.fecha_nacimiento < DATE '2005-01-01'))
) v;

INSERT INTO validacion SELECT 'Premios', 'La Bota de Oro, Plata y Bronce va en orden de goles', count(*) FROM (
    WITH goles AS (
        SELECT c.entra_id, count(*) AS n
        FROM cronologia c
        JOIN evento e ON e.evento_id = c.evento_id
        WHERE e.nombre IN ('Gol', 'Gol de penal') AND c.periodo <> 'tanda_penales'
        GROUP BY c.entra_id
    ),
    bota AS (
        SELECT array_position(ARRAY['Bota de Oro', 'Bota de Plata', 'Bota de Bronce']::varchar[], e.nombre) AS lugar, g.n, c.entra_id
        FROM cronologia c
        JOIN evento e ON e.evento_id = c.evento_id
        JOIN goles g ON g.entra_id = c.entra_id
        WHERE e.nombre LIKE 'Bota de %'
    )
    SELECT a.lugar FROM bota a JOIN bota b ON b.lugar = a.lugar + 1 WHERE a.n < b.n
    UNION ALL
    SELECT g.entra_id FROM goles g
    WHERE g.n > (SELECT min(n) FROM bota) AND g.entra_id NOT IN (SELECT entra_id FROM bota)
) v;

INSERT INTO validacion SELECT 'Arbitraje', 'Ningún árbitro es del país de una selección del partido', count(*) FROM (
    SELECT ab.partido_id, ab.arbitro_id
    FROM arbitraje ab
    JOIN arbitro ar ON ar.arbitro_id = ab.arbitro_id
    JOIN pais pa ON pa.pais_id = ar.pais_id
    JOIN partido p ON p.partido_id = ab.partido_id
    JOIN seleccion sl ON sl.seleccion_id = p.local_id
    JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
    WHERE pa.codigo IN (sl.codigo, sv.codigo)
) v;

INSERT INTO validacion SELECT 'Arbitraje', 'Cada partido jugado tiene exactamente un árbitro central', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    LEFT JOIN arbitraje ab ON ab.partido_id = p.partido_id
    LEFT JOIN rol r ON r.rol_id = ab.rol_id
    WHERE p.definicion IS NOT NULL
    GROUP BY p.partido_id
    HAVING count(*) FILTER (WHERE r.nombre = 'Árbitro') <> 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Los partidos de un estadio tienen los mismos bloques y un bloque sube o baja a lo más una categoría entre partidos', count(*)
FROM validar_bloques_partido() WHERE resultado <> 'OK';

INSERT INTO validacion SELECT 'Asientos', 'Cada partido tiene tantos asientos como la capacidad FIFA de su estadio', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN estadio e ON e.estadio_id = p.estadio_id
    WHERE e.capacidad_fifa <> (SELECT count(*) FROM asiento a
                               JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
                               WHERE bc.partido_id = p.partido_id)
) v;

INSERT INTO validacion SELECT 'Asientos', 'Todo bloque de cada partido tiene asientos', count(*) FROM (
    SELECT bc.bloque_categoria_id
    FROM bloque_categoria bc
    WHERE NOT EXISTS (SELECT 1 FROM asiento a WHERE a.bloque_categoria_id = bc.bloque_categoria_id)
) v;

INSERT INTO validacion SELECT 'Asientos', 'Toda categoría de cada partido tiene asientos', count(*) FROM (
    SELECT bc.partido_id, bc.categoria_id
    FROM bloque_categoria bc
    LEFT JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
    GROUP BY bc.partido_id, bc.categoria_id
    HAVING count(a.asiento_id) = 0
) v;

INSERT INTO validacion SELECT 'Asientos', 'Las filas de un bloque no se repiten entre sus categorías', count(*) FROM (
    SELECT bc.partido_id, bc.nombre, a.fila
    FROM asiento a
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    GROUP BY bc.partido_id, bc.nombre, a.fila
    HAVING count(DISTINCT bc.categoria_id) > 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Asientos numerados del 1 al último sin huecos en cada fila', count(*) FROM (
    SELECT a.bloque_categoria_id, a.fila
    FROM asiento a
    GROUP BY a.bloque_categoria_id, a.fila
    HAVING max(a.numero) <> count(*) OR min(a.numero) <> 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Las suites de hospitalidad son de una sola fila y no comparten bloque con otra categoría', count(*) FROM (
    SELECT bc.partido_id, bc.nombre
    FROM bloque_categoria bc
    JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
    WHERE EXISTS (SELECT 1 FROM bloque_categoria b2 JOIN categoria c2 ON c2.categoria_id = b2.categoria_id
                  WHERE b2.partido_id = bc.partido_id AND b2.nombre = bc.nombre AND c2.hospitalidad)
    GROUP BY bc.partido_id, bc.nombre
    HAVING count(DISTINCT bc.categoria_id) > 1 OR count(DISTINCT a.fila) > 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Todos los partidos de un estadio tienen los mismos bloques y asientos', count(*) FROM (
    WITH plano AS (
        SELECT p.estadio_id, p.partido_id, count(DISTINCT bc.nombre) AS bloques, count(a.asiento_id) AS asientos
        FROM partido p
        JOIN bloque_categoria bc ON bc.partido_id = p.partido_id
        JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
        GROUP BY p.estadio_id, p.partido_id
    )
    SELECT estadio_id FROM plano GROUP BY estadio_id
    HAVING count(DISTINCT bloques) > 1 OR count(DISTINCT asientos) > 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Un bloque de hospitalidad sube o baja a lo más un nivel entre los partidos del estadio', count(*) FROM (
    SELECT p.estadio_id, bc.nombre
    FROM bloque_categoria bc
    JOIN (SELECT categoria_id, row_number() OVER (ORDER BY categoria_id) AS nivel
          FROM categoria WHERE hospitalidad) n ON n.categoria_id = bc.categoria_id
    JOIN partido p ON p.partido_id = bc.partido_id
    GROUP BY p.estadio_id, bc.nombre
    HAVING max(n.nivel) - min(n.nivel) > 1
) v;
CREATE TEMP VIEW oferta AS
SELECT cp.catalogo_precio_id, tb.tipo_boleto_id, tb.nombre AS tipo,
       cp.categoria_id, cp.fase_venta_id, dc.partido_id, cp.precio_base
FROM catalogo_precio cp
JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id;

CREATE TEMP TABLE linea AS
SELECT d.detalle_orden_id, d.orden_id, d.asiento_id, d.precio, o.*
FROM detalle_orden d
JOIN oferta o ON o.catalogo_precio_id = d.catalogo_precio_id;
CREATE INDEX ON linea (orden_id);
CREATE INDEX ON linea (asiento_id, orden_id);
ANALYZE linea;
INSERT INTO validacion SELECT 'Venta', 'El precio de cada detalle es el precio base de su catálogo (ningún precio base ha cambiado después de la venta)', count(*) FROM linea WHERE precio <> precio_base;

CREATE TEMP TABLE boleto_linea AS
SELECT b.boleto_id, b.asiento_id AS asiento_boleto, b.transaccion_id, b.folio, l.*
FROM boleto b
JOIN transaccion t ON t.transaccion_id = b.transaccion_id
JOIN linea l ON l.asiento_id = b.asiento_id AND l.orden_id = t.orden_id;
CREATE INDEX ON boleto_linea (orden_id);
CREATE INDEX ON boleto_linea (boleto_id);
ANALYZE boleto_linea;

INSERT INTO validacion SELECT 'Catálogo', 'Hospitalidad solo en su fase y las demás categorías nunca en ella', count(*) FROM (
    SELECT o.catalogo_precio_id
    FROM oferta o
    JOIN categoria c ON c.categoria_id = o.categoria_id
    JOIN fase_venta fv ON fv.fase_venta_id = o.fase_venta_id
    WHERE c.hospitalidad <> (fv.nombre = 'Hospitalidad')
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Cada categoría con bloques tiene precio suelto (Individual o Single Match, sin Single Match en la final) en todas sus fases', count(*) FROM (
    SELECT DISTINCT bc.partido_id, bc.categoria_id, fv.fase_venta_id
    FROM bloque_categoria bc
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    JOIN fase_venta fv ON c.hospitalidad = (fv.nombre = 'Hospitalidad')
    WHERE NOT (c.hospitalidad AND bc.partido_id IN (SELECT p.partido_id FROM partido p JOIN ronda r ON r.ronda_id = p.ronda_id WHERE r.nombre = 'Final'))
      AND NOT EXISTS (SELECT 1 FROM oferta o
                      WHERE o.tipo = CASE WHEN c.hospitalidad THEN 'Single Match' ELSE 'Individual' END AND o.partido_id = bc.partido_id
                        AND o.categoria_id = bc.categoria_id AND o.fase_venta_id = fv.fase_venta_id)
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Todo precio es de una categoría con bloques en su partido', count(*) FROM (
    SELECT o.catalogo_precio_id
    FROM oferta o
    WHERE NOT EXISTS (SELECT 1 FROM bloque_categoria bc
                      WHERE bc.partido_id = o.partido_id AND bc.categoria_id = o.categoria_id)
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Un partido cuesta lo mismo suelto que dentro de un paquete (misma categoría y fase)', count(*) FROM (
    SELECT p.catalogo_precio_id
    FROM oferta p
    JOIN oferta o ON o.tipo IN ('Individual', 'Single Match') AND o.partido_id = p.partido_id
                 AND o.categoria_id = p.categoria_id AND o.fase_venta_id = p.fase_venta_id
    WHERE p.precio_base <> o.precio_base
) v;

INSERT INTO validacion SELECT 'Catálogo', 'En un mismo partido y fase, la categoría más cara cuesta más', count(*) FROM (
    WITH precio AS (
        SELECT o.partido_id, o.fase_venta_id, c.nombre, o.precio_base AS precio
        FROM oferta o
        JOIN categoria c ON c.categoria_id = o.categoria_id
        WHERE o.tipo IN ('Individual', 'Single Match')
    )
    SELECT a.partido_id, a.fase_venta_id, a.nombre
    FROM precio a
    JOIN precio b ON b.partido_id = a.partido_id AND b.fase_venta_id = a.fase_venta_id
    WHERE (a.nombre, b.nombre) IN (('Categoría 1 Delantera', 'Categoría 1'), ('Categoría 1', 'Categoría 2'),
                                   ('Categoría 2', 'Categoría 3'), ('Categoría 3', 'Categoría 4'),
                                   ('Pitchside Lounge', 'VIP'), ('VIP', 'Trophy Lounge'),
                                   ('Trophy Lounge', 'Champions Club'), ('Champions Club', 'FIFA Pavilion'))
      AND a.precio < b.precio
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Cada tipo de boleto tiene sus partidos una vez y cada partido un precio por categoría y fase', count(*) FROM (
    SELECT tipo_boleto_id::text FROM detalle_catalogo GROUP BY tipo_boleto_id, partido_id HAVING count(*) > 1
    UNION ALL
    SELECT detalle_catalogo_id::text FROM catalogo_precio GROUP BY detalle_catalogo_id, categoria_id, fase_venta_id HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Cada tipo de paquete trae los partidos de su regla (Boleto de estadio, Boleto de equipo, Venue Series y Follow My Team)', count(*) FROM (
    WITH anfitriona AS (
        SELECT s.seleccion_id FROM seleccion s JOIN pais pa ON pa.codigo = s.codigo JOIN anfitrion a ON a.pais_id = pa.pais_id
    ),
    debut AS (
        SELECT min(p.partido_id) AS partido_id
        FROM anfitriona an
        JOIN partido p ON an.seleccion_id IN (p.local_id, p.visitante_id)
        JOIN ronda r ON r.ronda_id = p.ronda_id AND r.nombre = 'Fase de grupos'
        GROUP BY an.seleccion_id
    ),
    esperado AS (
        SELECT 'Boleto de estadio' AS tipo, p.partido_id
        FROM partido p JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE r.nombre = 'Fase de grupos' AND p.partido_id NOT IN (SELECT partido_id FROM debut)
        UNION
        SELECT 'Boleto de estadio', min(p.partido_id)
        FROM partido p JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE r.nombre <> 'Fase de grupos'
        GROUP BY p.estadio_id
        UNION
        SELECT 'Boleto de equipo', p.partido_id
        FROM partido p JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE r.nombre = 'Fase de grupos'
        UNION
        SELECT 'Venue Series', p.partido_id FROM partido p
        UNION
        SELECT 'Follow My Team', p.partido_id
        FROM partido p JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE r.nombre IN ('Fase de grupos', 'Dieciseisavos de final')
          AND (p.local_id NOT IN (SELECT seleccion_id FROM anfitriona) OR p.visitante_id NOT IN (SELECT seleccion_id FROM anfitriona))
    ),
    real AS (
        SELECT tb.nombre::text AS tipo, dc.partido_id
        FROM detalle_catalogo dc JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
        WHERE tb.nombre NOT IN ('Individual', 'Single Match')
    )
    (SELECT * FROM esperado EXCEPT SELECT * FROM real)
    UNION ALL
    (SELECT * FROM real EXCEPT SELECT * FROM esperado)
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Solo los 6 tipos base: Individual, Boleto de estadio, Boleto de equipo, Single Match, Venue Series y Follow My Team', (
    abs((SELECT count(*) FROM tipo_boleto) - 6)
  + (SELECT count(*) FROM tipo_boleto
     WHERE nombre NOT IN ('Individual', 'Boleto de estadio', 'Boleto de equipo', 'Single Match', 'Venue Series', 'Follow My Team'))
);

INSERT INTO validacion SELECT 'Catálogo', 'Cada tipo de boleto es de un solo lado: los normales sin hospitalidad y Single Match, Venue Series y Follow My Team solo con hospitalidad', count(*) FROM (
    SELECT DISTINCT o.tipo_boleto_id
    FROM oferta o
    JOIN categoria c ON c.categoria_id = o.categoria_id
    WHERE c.hospitalidad <> (o.tipo IN ('Single Match', 'Venue Series', 'Follow My Team'))
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Individual trae los 104 partidos y Single Match todos menos la final', count(*) FROM (
    SELECT t.nombre, p.partido_id
    FROM (VALUES ('Individual'), ('Single Match')) t(nombre)
    CROSS JOIN partido p
    JOIN ronda r ON r.ronda_id = p.ronda_id
    WHERE EXISTS (SELECT 1 FROM detalle_catalogo dc JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
                  WHERE tb.nombre = t.nombre AND dc.partido_id = p.partido_id)
       <> (t.nombre = 'Individual' OR r.nombre <> 'Final')
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Todo tipo de boleto trae partidos y cada partido de un tipo tiene precio', count(*) FROM (
    SELECT tb.tipo_boleto_id FROM tipo_boleto tb
    WHERE NOT EXISTS (SELECT 1 FROM detalle_catalogo dc WHERE dc.tipo_boleto_id = tb.tipo_boleto_id)
    UNION ALL
    SELECT dc.detalle_catalogo_id FROM detalle_catalogo dc
    WHERE NOT EXISTS (SELECT 1 FROM catalogo_precio cp WHERE cp.detalle_catalogo_id = dc.detalle_catalogo_id)
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Paquetes normales en Categorías 1 a 3 en la preventa Visa y el sorteo anticipado; de hospitalidad en los 5 niveles', count(*) FROM (
    SELECT o.tipo_boleto_id, o.partido_id
    FROM oferta o
    JOIN categoria c ON c.categoria_id = o.categoria_id
    JOIN fase_venta fv ON fv.fase_venta_id = o.fase_venta_id
    WHERE o.tipo NOT IN ('Individual', 'Single Match')
    GROUP BY o.tipo_boleto_id, o.tipo, o.partido_id
    HAVING count(*) <> CASE WHEN o.tipo LIKE 'Boleto de%' THEN 6 ELSE 5 END
        OR count(*) FILTER (WHERE CASE WHEN o.tipo LIKE 'Boleto de%'
                                       THEN c.nombre IN ('Categoría 1', 'Categoría 2', 'Categoría 3')
                                            AND fv.nombre IN ('Sorteo preferente de Visa', 'Sorteo anticipado')
                                       ELSE c.hospitalidad END) <> count(*)
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Cada selección arma su Boleto de equipo (3 partidos), cada no anfitriona su Follow My Team (3 o 4) y cada estadio su Boleto de estadio (2 o más) y su Venue Series', count(*) FROM (
    WITH cuenta_tipo AS (
        SELECT tb.nombre AS tipo, p.partido_id, p.estadio_id, p.local_id, p.visitante_id
        FROM detalle_catalogo dc
        JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
        JOIN partido p ON p.partido_id = dc.partido_id
    )
    SELECT s.seleccion_id::text FROM seleccion s
    WHERE (SELECT count(*) FROM cuenta_tipo c WHERE c.tipo = 'Boleto de equipo' AND s.seleccion_id IN (c.local_id, c.visitante_id)) <> 3
       OR s.seleccion_id NOT IN (SELECT s.seleccion_id FROM seleccion s JOIN pais pa ON pa.codigo = s.codigo JOIN anfitrion a ON a.pais_id = pa.pais_id)
          AND (SELECT count(*) FROM cuenta_tipo c WHERE c.tipo = 'Follow My Team' AND s.seleccion_id IN (c.local_id, c.visitante_id)) NOT IN (3, 4)
    UNION ALL
    SELECT e.estadio_id::text FROM estadio e
    WHERE (SELECT count(*) FROM cuenta_tipo c WHERE c.tipo = 'Boleto de estadio' AND c.estadio_id = e.estadio_id) < 2
       OR (SELECT count(*) FROM cuenta_tipo c WHERE c.tipo = 'Venue Series' AND c.estadio_id = e.estadio_id)
          <> (SELECT count(*) FROM partido p WHERE p.estadio_id = e.estadio_id)
) v;

INSERT INTO validacion SELECT 'Catálogo', 'En un mismo partido y categoría, una fase más tardía no cuesta menos (Visa, anticipado, aleatorio, última hora)', count(*) FROM (
    WITH precio AS (
        SELECT o.partido_id, o.categoria_id, o.precio_base AS precio,
               array_position(ARRAY['Sorteo preferente de Visa', 'Sorteo anticipado', 'Sorteo aleatorio', 'Venta de última hora'], fv.nombre::text) AS orden
        FROM oferta o
        JOIN fase_venta fv ON fv.fase_venta_id = o.fase_venta_id
        WHERE o.tipo = 'Individual'
    )
    SELECT a.partido_id, a.categoria_id
    FROM precio a
    JOIN precio b ON b.partido_id = a.partido_id AND b.categoria_id = a.categoria_id AND b.orden = a.orden + 1
    WHERE b.precio < a.precio
) v;

INSERT INTO validacion SELECT 'Catálogo', 'Precios redondeados: boletos a múltiplos de 5 y hospitalidad a múltiplos de 25', count(*) FROM (
    SELECT o.catalogo_precio_id
    FROM oferta o
    JOIN categoria c ON c.categoria_id = o.categoria_id
    WHERE o.precio_base % CASE WHEN c.hospitalidad THEN 25 ELSE 5 END <> 0
) v;

INSERT INTO validacion SELECT 'Venta', 'Las fases de venta empiezan antes de terminar y antes de la final', count(*) FROM (
    SELECT fase_venta_id FROM fase_venta WHERE fecha_inicio > fecha_fin OR fecha_inicio > DATE '2026-07-19'
) v;

INSERT INTO validacion SELECT 'Cuentas', 'Cuentas mayores de edad al inicio del torneo, de un país del catálogo y aficionadas a una de las 48 selecciones', count(*) FROM (
    SELECT c.cuenta_id FROM cuenta c
    WHERE c.fecha_nacimiento > DATE '2008-06-11' OR c.fecha_nacimiento < DATE '1900-01-01'
       OR NOT EXISTS (SELECT 1 FROM pais p WHERE p.nombre = c.pais)
       OR NOT EXISTS (SELECT 1 FROM seleccion s WHERE s.nombre = c.aficionado_de)
) v;

INSERT INTO validacion SELECT 'Cuentas', 'Hay 4,256,968 cuentas de 62 países (4,500,000 menos 243,032 sin uso), con ids del 1 al 4,256,968 sin huecos', abs(count(*) - 4256968) + abs(count(DISTINCT pais) - 62) + abs(coalesce(max(cuenta_id), 0) - 4256968) + abs(coalesce(min(cuenta_id), 0) - 1) FROM cuenta;

INSERT INTO validacion SELECT 'Cuentas', 'Un mismo nombre de un país no aparece como masculino y femenino a la vez', count(*) FROM (
    SELECT pais, nombre
    FROM cuenta
    WHERE genero IN ('masculino', 'femenino')
    GROUP BY pais, nombre
    HAVING count(DISTINCT genero) > 1
) v;

INSERT INTO validacion SELECT 'Cuentas', 'Ningún país sin selección tiene más cuentas ni más órdenes que uno con selección', count(*) FROM (
    WITH por_pais AS (
        SELECT c.pais, EXISTS (SELECT 1 FROM pais p JOIN seleccion s ON s.codigo = p.codigo WHERE p.nombre = c.pais) AS con_seleccion,
               count(*) AS cuentas,
               (SELECT count(*) FROM orden o JOIN cuenta x ON x.cuenta_id = o.cuenta_id WHERE x.pais = c.pais) AS ordenes
        FROM cuenta c
        GROUP BY c.pais
    )
    SELECT s.pais
    FROM por_pais s
    JOIN por_pais q ON q.con_seleccion AND NOT s.con_seleccion
    WHERE s.cuentas > q.cuentas OR s.ordenes > q.ordenes
) v;

INSERT INTO validacion SELECT 'Venta', 'La venta tiene 1,530,274 órdenes: 36 casos y 1,530,238 de relleno', abs(count(*) - 1530274) FROM orden;

INSERT INTO validacion SELECT 'Venta', 'Folio de la orden con formato FWC26- y su número; folio del boleto BOL26- y su número', count(*) FROM (
    SELECT orden_id FROM orden WHERE folio <> 'FWC26-' || lpad(orden_id::text, 8, '0')
    UNION ALL
    SELECT boleto_id FROM boleto WHERE folio <> 'BOL26-' || lpad(boleto_id::text, 8, '0')
) v;

INSERT INTO validacion SELECT 'Venta', 'Toda orden tiene al menos un detalle', count(*) FROM (
    SELECT o.orden_id FROM orden o
    WHERE NOT EXISTS (SELECT 1 FROM detalle_orden d WHERE d.orden_id = o.orden_id)
) v;

INSERT INTO validacion SELECT 'Venta', 'Una orden no mezcla hospitalidad con boletos normales', count(*) FROM (
    SELECT d.orden_id
    FROM detalle_orden d
    JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
    JOIN categoria c ON c.categoria_id = cp.categoria_id
    GROUP BY d.orden_id
    HAVING count(DISTINCT c.hospitalidad) > 1
) v;

INSERT INTO validacion SELECT 'Venta', 'La cuenta es mayor de edad en la fecha de la orden', count(*) FROM (
    SELECT o.orden_id FROM orden o JOIN cuenta c ON c.cuenta_id = o.cuenta_id
    WHERE age(o.fecha_hora::date, c.fecha_nacimiento) < INTERVAL '18 years'
) v;

INSERT INTO validacion SELECT 'Venta', 'El asiento de cada detalle es del partido y la categoría de su catálogo', count(*) FROM (
    SELECT l.detalle_orden_id
    FROM linea l
    JOIN asiento a ON a.asiento_id = l.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    WHERE bc.partido_id <> l.partido_id OR bc.categoria_id <> l.categoria_id
) v;

INSERT INTO validacion SELECT 'Venta', 'Un asiento no está en dos órdenes pendientes o pagadas', count(*) FROM (
    SELECT d.asiento_id
    FROM detalle_orden d
    JOIN orden o ON o.orden_id = d.orden_id
    WHERE o.estado IN ('pendiente', 'pagada')
    GROUP BY d.asiento_id
    HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Venta', 'Un asiento de una orden expirada o cancelada solo vuelve a comprarse después de que esa orden se cerró', count(*) FROM (
    SELECT d.asiento_id
    FROM detalle_orden d
    JOIN orden o ON o.orden_id = d.orden_id
    JOIN detalle_orden d2 ON d2.asiento_id = d.asiento_id AND d2.orden_id <> d.orden_id
    JOIN orden o2 ON o2.orden_id = d2.orden_id
    WHERE o.estado IN ('expirada', 'cancelada')
      AND o2.fecha_hora <= o.fecha_hora + interval '30 minutes'
) v;

INSERT INTO validacion SELECT 'Venta', 'Asiento ocupado si y solo si tiene boleto; reservado solo en una orden pendiente', count(*) FROM (
    SELECT a.asiento_id
    FROM asiento a
    LEFT JOIN boleto b ON b.asiento_id = a.asiento_id
    WHERE (a.estado = 'ocupado') <> (b.boleto_id IS NOT NULL)
       OR (a.estado = 'reservado' AND NOT EXISTS (
            SELECT 1 FROM detalle_orden d JOIN orden o ON o.orden_id = d.orden_id
            WHERE d.asiento_id = a.asiento_id AND o.estado = 'pendiente'))
) v;

CREATE TEMP TABLE ocupacion AS
SELECT bc.partido_id, bc.categoria_id, count(*) AS asientos, count(*) FILTER (WHERE a.estado = 'ocupado') AS vendidos
FROM bloque_categoria bc
JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
GROUP BY bc.partido_id, bc.categoria_id;

INSERT INTO validacion SELECT 'Venta', 'Cada categoría de cada partido vendida a más del 80 % y menos del 90 % de sus asientos', count(*) FROM (
    SELECT partido_id, categoria_id FROM ocupacion
    WHERE vendidos <= asientos * 0.8 OR vendidos >= asientos * 0.9
) v;

INSERT INTO validacion SELECT 'Venta', 'La final tiene la ocupación más alta y la mayor cantidad de boletos vendidos', count(*) FROM (
    WITH por_partido AS (
        SELECT o.partido_id, sum(o.vendidos) AS vendidos, sum(o.vendidos)::numeric / sum(o.asientos) AS ocupacion
        FROM ocupacion o GROUP BY o.partido_id
    ),
    final AS (
        SELECT pp.* FROM por_partido pp JOIN partido p ON p.partido_id = pp.partido_id JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE r.nombre = 'Final'
    )
    SELECT pp.partido_id FROM por_partido pp, final f
    WHERE pp.partido_id <> f.partido_id AND (pp.vendidos >= f.vendidos OR pp.ocupacion >= f.ocupacion)
) v;

INSERT INTO validacion SELECT 'Venta', 'La ocupación media sube de ronda en ronda: grupos, dieciseisavos, octavos, cuartos, semifinales y final', count(*) FROM (
    WITH por_ronda AS (
        SELECT array_position(ARRAY['Fase de grupos', 'Dieciseisavos de final', 'Octavos de final', 'Cuartos de final', 'Semifinales', 'Final'], r.nombre::text) AS paso,
               avg(x.ocupacion) AS ocupacion
        FROM (SELECT partido_id, sum(vendidos)::numeric / sum(asientos) AS ocupacion FROM ocupacion GROUP BY partido_id) x
        JOIN partido p ON p.partido_id = x.partido_id
        JOIN ronda r ON r.ronda_id = p.ronda_id
        GROUP BY r.nombre
    )
    SELECT a.paso FROM por_ronda a JOIN por_ronda b ON b.paso = a.paso + 1
    WHERE b.ocupacion <= a.ocupacion
) v;

INSERT INTO validacion SELECT 'Venta', 'Boletos pagados por paquete dentro del 2 % de su cuota: estadio 277,000, equipo 390,000, Venue Series 64,000 y Follow My Team 39,000', count(*) FROM (
    SELECT c.tipo
    FROM (VALUES ('Boleto de estadio', 277000), ('Boleto de equipo', 390000), ('Venue Series', 64000), ('Follow My Team', 39000)) c(tipo, cuota)
    LEFT JOIN (SELECT tipo, count(*) AS boletos FROM boleto_linea GROUP BY tipo) b ON b.tipo = c.tipo
    WHERE coalesce(b.boletos, 0) NOT BETWEEN c.cuota * 0.98 AND c.cuota * 1.02
) v;

INSERT INTO validacion SELECT 'Venta', 'Ningún asiento queda reservado ni hay órdenes pendientes al terminar la carga', count(*) FROM (
    SELECT asiento_id FROM asiento WHERE estado = 'reservado'
    UNION ALL
    SELECT orden_id FROM orden WHERE estado = 'pendiente'
) v;

INSERT INTO validacion SELECT 'Venta', 'Paquete completo en la orden: todos los partidos de su sede o selección, con los mismos boletos en cada uno', count(*) FROM (
    SELECT o.orden_id FROM orden o WHERE o.estado = 'pagada' AND NOT paquete_completo(o.orden_id)
) v;

INSERT INTO validacion SELECT 'Venta', 'Boleto de equipo de una sola selección por cuenta: sus partidos pagados comparten una selección', count(*) FROM (
    WITH partidos AS (
        SELECT DISTINCT o.cuenta_id, l.partido_id
        FROM linea l
        JOIN orden o ON o.orden_id = l.orden_id
        WHERE l.tipo = 'Boleto de equipo' AND o.estado = 'pagada'
    ),
    total AS (
        SELECT cuenta_id, count(*) AS partidos FROM partidos GROUP BY cuenta_id
    ),
    por_seleccion AS (
        SELECT x.cuenta_id, s.seleccion_id, count(*) AS partidos
        FROM partidos x
        JOIN partido p ON p.partido_id = x.partido_id
        JOIN seleccion s ON s.seleccion_id IN (p.local_id, p.visitante_id)
        GROUP BY x.cuenta_id, s.seleccion_id
    )
    SELECT t.cuenta_id FROM total t
    WHERE NOT EXISTS (SELECT 1 FROM por_seleccion s WHERE s.cuenta_id = t.cuenta_id AND s.partidos = t.partidos)
) v;

INSERT INTO validacion SELECT 'Venta', 'Una cuenta no tiene boletos normales de dos partidos distintos el mismo día', count(*) FROM (
    SELECT o.cuenta_id, p.fecha
    FROM linea l
    JOIN orden o ON o.orden_id = l.orden_id
    JOIN categoria c ON c.categoria_id = l.categoria_id
    JOIN partido p ON p.partido_id = l.partido_id
    WHERE o.estado IN ('pendiente', 'pagada') AND NOT c.hospitalidad
    GROUP BY o.cuenta_id, p.fecha
    HAVING count(DISTINCT l.partido_id) > 1
) v;

INSERT INTO validacion SELECT 'Venta', 'Ninguna orden pasa de 10 asientos', count(*) FROM (
    SELECT orden_id FROM detalle_orden GROUP BY orden_id HAVING count(*) > 10
) v;

INSERT INTO validacion SELECT 'Venta', 'Antes del sorteo final una cuenta con Boleto de equipo no tiene Boleto de estadio ni individuales de fase de grupos', count(*) FROM (
    WITH fases_equipo AS (
        SELECT DISTINCT fase_venta_id FROM oferta WHERE tipo = 'Boleto de equipo'
    ),
    lados AS (
        SELECT DISTINCT o.cuenta_id,
               CASE WHEN l.tipo = 'Boleto de equipo' THEN 'equipo'
                    WHEN l.tipo = 'Boleto de estadio' OR (l.tipo = 'Individual' AND r.nombre = 'Fase de grupos') THEN 'grupos'
               END AS lado
        FROM linea l
        JOIN orden o ON o.orden_id = l.orden_id
        JOIN fases_equipo f ON f.fase_venta_id = l.fase_venta_id
        JOIN partido p ON p.partido_id = l.partido_id
        JOIN ronda r ON r.ronda_id = p.ronda_id
        WHERE o.estado = 'pagada'
    )
    SELECT cuenta_id FROM lados
    WHERE lado IS NOT NULL
    GROUP BY cuenta_id
    HAVING count(DISTINCT lado) > 1
) v;

INSERT INTO validacion SELECT 'Venta', 'Compra dentro de la fase de su catálogo y antes del partido', count(*) FROM (
    SELECT l.detalle_orden_id
    FROM linea l
    JOIN orden o ON o.orden_id = l.orden_id
    JOIN fase_venta fv ON fv.fase_venta_id = l.fase_venta_id
    JOIN partido p ON p.partido_id = l.partido_id
    WHERE o.fecha_hora::date NOT BETWEEN fv.fecha_inicio AND fv.fecha_fin
       OR o.fecha_hora >= p.fecha + p.hora_inicio
) v;

INSERT INTO validacion SELECT 'Venta', 'Orden pagada: una transacción aprobada por el total y un boleto por detalle; las demás sin aprobada ni boletos', count(*) FROM (
    SELECT o.orden_id
    FROM orden o
    CROSS JOIN LATERAL (SELECT count(*) AS detalles, sum(l.precio) AS total FROM linea l WHERE l.orden_id = o.orden_id) d
    CROSS JOIN LATERAL (SELECT count(*) AS aprobadas, sum(t.monto) AS cobrado FROM transaccion t WHERE t.orden_id = o.orden_id AND t.estado = 'aprobada') t
    CROSS JOIN LATERAL (SELECT count(*) AS boletos FROM boleto_linea b WHERE b.orden_id = o.orden_id) b
    WHERE (o.estado = 'pagada' AND (t.aprobadas <> 1 OR t.cobrado <> d.total OR b.boletos <> d.detalles))
       OR (o.estado <> 'pagada' AND (t.aprobadas > 0 OR b.boletos > 0))
) v;

INSERT INTO validacion SELECT 'Venta', 'Cada transacción cobra el total de su orden, después de la orden, y ninguna después de la aprobada', count(*) FROM (
    SELECT t.transaccion_id
    FROM transaccion t
    JOIN orden o ON o.orden_id = t.orden_id
    WHERE t.fecha_hora < o.fecha_hora
       OR t.monto <> (SELECT sum(l.precio) FROM linea l WHERE l.orden_id = t.orden_id)
       OR EXISTS (SELECT 1 FROM transaccion a WHERE a.orden_id = t.orden_id AND a.estado = 'aprobada' AND a.fecha_hora < t.fecha_hora)
) v;

INSERT INTO validacion SELECT 'Venta', 'El boleto es del asiento de su detalle y de la transacción aprobada de su orden', count(*) FROM (
    SELECT b.boleto_id
    FROM boleto_linea b
    JOIN transaccion t ON t.transaccion_id = b.transaccion_id
    WHERE b.asiento_boleto <> b.asiento_id OR t.orden_id <> b.orden_id OR t.estado <> 'aprobada'
    UNION ALL
    SELECT b.boleto_id FROM boleto b WHERE NOT EXISTS (SELECT 1 FROM boleto_linea x WHERE x.boleto_id = b.boleto_id)
) v;

INSERT INTO validacion SELECT 'Venta', 'En la preventa de Visa solo se paga con Visa', count(*) FROM (
    SELECT t.transaccion_id
    FROM transaccion t
    JOIN metodo_pago mp ON mp.metodo_pago_id = t.metodo_pago_id
    WHERE mp.nombre <> 'Visa' AND EXISTS (
        SELECT 1 FROM linea l JOIN fase_venta fv ON fv.fase_venta_id = l.fase_venta_id
        WHERE l.orden_id = t.orden_id AND fv.nombre = 'Sorteo preferente de Visa')
) v;

INSERT INTO validacion SELECT 'Venta', 'Cada pago cae dentro de la fase de venta de su orden', count(*) FROM (
    SELECT DISTINCT t.transaccion_id
    FROM transaccion t
    JOIN linea l ON l.orden_id = t.orden_id
    JOIN fase_venta fv ON fv.fase_venta_id = l.fase_venta_id
    WHERE t.fecha_hora::date > fv.fecha_fin
) v;

INSERT INTO validacion SELECT 'Venta', 'Cada pago es antes de que empiece cualquiera de los partidos de su orden', count(*) FROM (
    SELECT DISTINCT t.transaccion_id
    FROM transaccion t
    JOIN linea l ON l.orden_id = t.orden_id
    JOIN partido p ON p.partido_id = l.partido_id
    WHERE t.fecha_hora >= p.fecha + p.hora_inicio
) v;

INSERT INTO validacion SELECT 'Venta', 'Terminación de la tarjeta solo en pagos con Visa o Mastercard', count(*) FROM (
    SELECT t.transaccion_id
    FROM transaccion t
    JOIN metodo_pago mp ON mp.metodo_pago_id = t.metodo_pago_id
    WHERE (t.terminacion IS NULL) = (mp.nombre IN ('Visa', 'Mastercard'))
) v;

INSERT INTO validacion SELECT 'Venta', 'Un residente de México o un partido en Toronto se revende a lo más al precio original', count(*) FROM (
    SELECT m.movimiento_id
    FROM movimiento m
    JOIN boleto b ON b.boleto_id = m.boleto_id
    JOIN transaccion t ON t.transaccion_id = b.transaccion_id
    JOIN detalle_orden d ON d.orden_id = t.orden_id AND d.asiento_id = b.asiento_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN partido p ON p.partido_id = bc.partido_id
    JOIN estadio e ON e.estadio_id = p.estadio_id
    JOIN ciudad_sede cs ON cs.ciudad_sede_id = e.ciudad_sede_id
    JOIN cuenta c ON c.cuenta_id = m.cuenta_origen_id
    WHERE m.tipo_movimiento = 'reventa' AND m.monto > d.precio AND (c.pais = 'México' OR cs.nombre = 'Toronto')
) v;

INSERT INTO validacion SELECT 'Venta', 'A lo más un movimiento pendiente por boleto y fechas en orden', count(*) FROM (
    SELECT boleto_id FROM movimiento GROUP BY boleto_id
    HAVING count(*) FILTER (WHERE estado = 'pendiente') > 1
    UNION ALL
    SELECT m.movimiento_id FROM movimiento m
    WHERE EXISTS (SELECT 1 FROM movimiento m2 WHERE m2.boleto_id = m.boleto_id AND m2.movimiento_id > m.movimiento_id AND m2.fecha <= m.fecha)
) v;

INSERT INTO validacion SELECT 'Venta', 'Hospitalidad no se transfiere y cada movimiento sale del dueño del boleto, después del pago y antes del partido', count(*) FROM (
    WITH m AS (
        SELECT mv.movimiento_id, mv.boleto_id, mv.cuenta_origen_id, mv.estado, mv.fecha,
               o.cuenta_id AS comprador, t.fecha_hora AS compra, p.fecha + p.hora_inicio AS inicio, c.hospitalidad
        FROM movimiento mv
        JOIN boleto_linea b ON b.boleto_id = mv.boleto_id
        JOIN transaccion t ON t.transaccion_id = b.transaccion_id
        JOIN orden o ON o.orden_id = b.orden_id
        JOIN categoria c ON c.categoria_id = b.categoria_id
        JOIN partido p ON p.partido_id = b.partido_id
    )
    SELECT m.movimiento_id FROM m
    WHERE m.hospitalidad OR m.fecha <= m.compra OR m.fecha >= m.inicio
       OR m.cuenta_origen_id <> coalesce((
            SELECT m2.cuenta_destino_id FROM movimiento m2
            WHERE m2.boleto_id = m.boleto_id AND m2.estado = 'aceptada'
              AND (m2.fecha, m2.movimiento_id) < (m.fecha, m.movimiento_id)
            ORDER BY m2.fecha DESC, m2.movimiento_id DESC LIMIT 1), m.comprador)
) v;

SELECT grupo, regla, violaciones, CASE WHEN violaciones = 0 THEN 'OK' ELSE 'REVISAR' END AS resultado
FROM validacion
ORDER BY violaciones = 0, grupo, regla;
