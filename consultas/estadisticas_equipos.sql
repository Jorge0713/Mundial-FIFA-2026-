WITH equipos AS (
    SELECT partido_id, local_id AS seleccion_id, visitante_id AS rival_id FROM partido WHERE local_id IS NOT NULL
    UNION ALL
    SELECT partido_id, visitante_id, local_id FROM partido WHERE local_id IS NOT NULL
),
jugadas AS (
    SELECT c.partido_id, e.nombre AS evento, pe.seleccion_id,
           CASE WHEN j.personal_seleccion_id IS NULL THEN 0 ELSE 1 END AS es_jugador
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = pe.personal_seleccion_id
    WHERE c.periodo <> 'tanda_penales'
),
cronologia_equipo AS (
    SELECT q.seleccion_id,
           sum(CASE WHEN g.evento IN ('Gol', 'Gol de penal') AND g.seleccion_id = q.seleccion_id THEN 1
                    WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.rival_id THEN 1 ELSE 0 END) AS goles,
           sum(CASE WHEN g.evento = 'Asistencia' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS asistencias,
           sum(CASE WHEN g.evento = 'Saque de esquina' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS corners
    FROM equipos q
    LEFT JOIN jugadas g ON g.partido_id = q.partido_id
    GROUP BY q.seleccion_id
),
datahub AS (
    SELECT ep.seleccion_id,
           sum(CASE WHEN e.nombre = 'Remates' THEN ep.valor ELSE 0 END) AS remates,
           sum(CASE WHEN e.nombre = 'Remates a puerta' THEN ep.valor ELSE 0 END) AS a_puerta,
           sum(CASE WHEN e.nombre = 'Remates fallidos' THEN ep.valor ELSE 0 END) AS fallidos,
           sum(CASE WHEN e.nombre = 'Remates dentro del área' THEN ep.valor ELSE 0 END) AS dentro,
           sum(CASE WHEN e.nombre = 'Remates de cabeza' THEN ep.valor ELSE 0 END) AS cabeza,
           sum(CASE WHEN e.nombre = 'Goles esperados' THEN ep.valor ELSE 0 END) AS goles_esperados,
           avg(CASE WHEN e.nombre = 'Posesión' THEN ep.valor END) AS posesion
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    GROUP BY ep.seleccion_id
)
SELECT s.nombre AS equipo,
       c.goles AS "Goles",
       c.asistencias AS "Asistencias",
       d.remates AS "Remate",
       d.a_puerta AS "Remate entre los tres palos",
       d.fallidos AS "Tiros fuera",
       round(100 * c.goles / d.remates) AS "Efectividad en los remates (%)",
       d.dentro AS "Tiros dentro del área",
       d.remates - d.dentro AS "Tiros fuera del área",
       d.cabeza AS "Remates de cabeza",
       d.goles_esperados AS "Goles prev.",
       round(c.goles / d.goles_esperados, 2) AS "Efect. en goles prev.",
       c.corners AS "Saque de esquina",
       round(d.posesion) AS "Posesión del balón (%)"
FROM seleccion s
JOIN cronologia_equipo c ON c.seleccion_id = s.seleccion_id
JOIN datahub d ON d.seleccion_id = s.seleccion_id
ORDER BY c.goles DESC, s.nombre;

WITH datahub AS (
    SELECT ep.seleccion_id,
           sum(CASE WHEN e.nombre = 'Pases' THEN ep.valor ELSE 0 END) AS pases,
           sum(CASE WHEN e.nombre = 'Pases completados' THEN ep.valor ELSE 0 END) AS pases_ok,
           sum(CASE WHEN e.nombre = 'Centros' THEN ep.valor ELSE 0 END) AS centros,
           sum(CASE WHEN e.nombre = 'Centros completados' THEN ep.valor ELSE 0 END) AS centros_ok,
           sum(CASE WHEN e.nombre = 'Intentos de ruptura de la línea defensiva' THEN ep.valor ELSE 0 END) AS ruptura,
           sum(CASE WHEN e.nombre = 'Rupturas de la línea defensiva' THEN ep.valor ELSE 0 END) AS ruptura_ok,
           sum(CASE WHEN e.nombre = 'Cambios de orientación intentados' THEN ep.valor ELSE 0 END) AS cambios,
           sum(CASE WHEN e.nombre = 'Cambios de orientación' THEN ep.valor ELSE 0 END) AS cambios_ok
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    GROUP BY ep.seleccion_id
)
SELECT s.nombre AS equipo,
       d.pases AS "Pase",
       round(100 * d.pases_ok / d.pases) AS "Precisión en los pases (%)",
       d.centros AS "Centro",
       round(100 * d.centros_ok / d.centros) AS "Precisión en los centros (%)",
       d.ruptura AS "Intentos de ruptura de líneas",
       round(100 * d.ruptura_ok / d.ruptura) AS "Acierto en las rupturas de líneas (%)",
       d.cambios AS "Cambios de orientación intentados",
       round(100 * d.cambios_ok / d.cambios) AS "Acierto en los cambios de orientación (%)"
FROM seleccion s
JOIN datahub d ON d.seleccion_id = s.seleccion_id
ORDER BY d.pases DESC;

WITH equipos AS (
    SELECT partido_id, local_id AS seleccion_id, visitante_id AS rival_id FROM partido WHERE local_id IS NOT NULL
    UNION ALL
    SELECT partido_id, visitante_id, local_id FROM partido WHERE local_id IS NOT NULL
),
jugadas AS (
    SELECT c.partido_id, e.nombre AS evento, pe.seleccion_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    WHERE c.periodo <> 'tanda_penales'
),
cronologia_equipo AS (
    SELECT q.seleccion_id,
           sum(CASE WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS autogoles,
           sum(CASE WHEN g.evento IN ('Gol', 'Gol de penal') AND g.seleccion_id = q.rival_id THEN 1
                    WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS recibidos
    FROM equipos q
    LEFT JOIN jugadas g ON g.partido_id = q.partido_id
    GROUP BY q.seleccion_id
),
datahub AS (
    SELECT ep.seleccion_id,
           sum(CASE WHEN e.nombre = 'Pérdidas provocadas' THEN ep.valor ELSE 0 END) AS perdidas,
           sum(CASE WHEN e.nombre = 'Tiempo de recuperación del balón' THEN ep.valor ELSE 0 END) AS recuperacion,
           sum(CASE WHEN e.nombre = 'Presiones defensivas' THEN ep.valor ELSE 0 END) AS presiones,
           sum(CASE WHEN e.nombre = 'Presiones defensivas directas' THEN ep.valor ELSE 0 END) AS presiones_directas
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    GROUP BY ep.seleccion_id
)
SELECT s.nombre AS equipo,
       c.autogoles AS "Gol en propia puerta",
       c.recibidos AS "Goles recibidos",
       d.perdidas AS "Pérdidas de balón provocadas",
       d.recuperacion AS "Tiempo de recuperación del balón (s)",
       d.presiones AS "Presiones defensivas",
       d.presiones_directas AS "Presiones defensivas directas"
FROM seleccion s
JOIN cronologia_equipo c ON c.seleccion_id = s.seleccion_id
JOIN datahub d ON d.seleccion_id = s.seleccion_id
ORDER BY c.autogoles DESC, s.nombre;

WITH jugadas AS (
    SELECT e.nombre AS evento, pe.seleccion_id,
           CASE WHEN j.personal_seleccion_id IS NULL THEN 0 ELSE 1 END AS es_jugador
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = pe.personal_seleccion_id
    WHERE c.periodo <> 'tanda_penales'
),
cronologia_equipo AS (
    SELECT seleccion_id,
           sum(CASE WHEN evento = 'Tarjeta amarilla' AND es_jugador = 1 THEN 1
                    WHEN evento = 'Segunda tarjeta amarilla' THEN 1 ELSE 0 END) AS amarillas,
           sum(CASE WHEN evento = 'Tarjeta roja' AND es_jugador = 1 THEN 1
                    WHEN evento = 'Segunda tarjeta amarilla' THEN 1 ELSE 0 END) AS rojas,
           sum(CASE WHEN evento = 'Segunda tarjeta amarilla' THEN 1 ELSE 0 END) AS dobles,
           sum(CASE WHEN evento = 'Fuera de juego' THEN 1 ELSE 0 END) AS fueras_juego
    FROM jugadas
    GROUP BY seleccion_id
),
datahub AS (
    SELECT ep.seleccion_id,
           sum(CASE WHEN e.nombre = 'Faltas recibidas' THEN ep.valor ELSE 0 END) AS faltas_recibidas,
           sum(CASE WHEN e.nombre = 'Faltas cometidas' THEN ep.valor ELSE 0 END) AS faltas_cometidas
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    GROUP BY ep.seleccion_id
)
SELECT s.nombre AS equipo,
       d.faltas_recibidas AS "Faltas recibidas",
       d.faltas_cometidas AS "Faltas cometidas",
       coalesce(c.amarillas, 0) AS "Tarjetas amarillas",
       coalesce(c.rojas, 0) AS "Tarjetas rojas",
       coalesce(c.dobles, 0) AS "Dobles amonestaciones",
       coalesce(c.fueras_juego, 0) AS "Fueras de juego"
FROM seleccion s
JOIN datahub d ON d.seleccion_id = s.seleccion_id
LEFT JOIN cronologia_equipo c ON c.seleccion_id = s.seleccion_id
ORDER BY d.faltas_recibidas DESC, s.nombre;

WITH equipos AS (
    SELECT partido_id, local_id AS seleccion_id, visitante_id AS rival_id FROM partido WHERE local_id IS NOT NULL
    UNION ALL
    SELECT partido_id, visitante_id, local_id FROM partido WHERE local_id IS NOT NULL
),
jugadas AS (
    SELECT c.partido_id, e.nombre AS evento, pe.seleccion_id
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    WHERE c.periodo <> 'tanda_penales'
),
por_partido AS (
    SELECT q.partido_id, q.seleccion_id,
           sum(CASE WHEN g.evento IN ('Gol', 'Gol de penal') AND g.seleccion_id = q.rival_id THEN 1
                    WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS recibidos
    FROM equipos q
    LEFT JOIN jugadas g ON g.partido_id = q.partido_id
    GROUP BY q.partido_id, q.seleccion_id
),
cronologia_equipo AS (
    SELECT seleccion_id,
           sum(CASE WHEN recibidos = 0 THEN 1 ELSE 0 END) AS porterias_cero,
           sum(recibidos) AS recibidos
    FROM por_partido
    GROUP BY seleccion_id
),
datahub AS (
    SELECT ep.seleccion_id,
           sum(CASE WHEN e.nombre = 'Paradas' THEN ep.valor ELSE 0 END) AS paradas,
           sum(CASE WHEN e.nombre = 'Acciones del portero dentro del área' THEN ep.valor ELSE 0 END) AS acciones_dentro,
           sum(CASE WHEN e.nombre = 'Acciones del portero fuera del área' THEN ep.valor ELSE 0 END) AS acciones_fuera
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    GROUP BY ep.seleccion_id
)
SELECT s.nombre AS equipo,
       c.porterias_cero AS "Porterías a cero",
       c.recibidos AS "Goles recibidos",
       d.paradas AS "Paradas de la portera",
       d.acciones_dentro AS "Acciones del portero dentro del área",
       d.acciones_fuera AS "Acciones del portero fuera del área"
FROM seleccion s
JOIN cronologia_equipo c ON c.seleccion_id = s.seleccion_id
JOIN datahub d ON d.seleccion_id = s.seleccion_id
ORDER BY c.porterias_cero DESC, s.nombre;
