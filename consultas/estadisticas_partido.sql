SELECT c.cronologia_id, c.periodo, c.minuto, c.tiempo_agregado, e.nombre AS evento,
       s.nombre AS seleccion, pe.nombre AS jugador, pe.apellido AS apellido_jugador,
       ps.nombre AS sale, ps.apellido AS apellido_sale
FROM cronologia c
JOIN evento e ON e.evento_id = c.evento_id
LEFT JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.sale_id
LEFT JOIN seleccion s ON s.seleccion_id = pe.seleccion_id
WHERE c.partido_id = 1
ORDER BY c.cronologia_id;

SELECT estadistica_id, nombre
FROM estadistica
ORDER BY estadistica_id;

SELECT evento_id, nombre
FROM evento
ORDER BY evento_id;

WITH equipos AS (
    SELECT local_id AS seleccion_id, visitante_id AS rival_id
    FROM partido
    WHERE partido_id = 1
    UNION ALL
    SELECT visitante_id, local_id
    FROM partido
    WHERE partido_id = 1
),
jugadas AS (
    SELECT e.nombre AS evento, pe.seleccion_id,
           CASE WHEN j.personal_seleccion_id IS NULL THEN 0 ELSE 1 END AS es_jugador
    FROM cronologia c
    JOIN evento e ON e.evento_id = c.evento_id
    JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = pe.personal_seleccion_id
    WHERE c.partido_id = 1
      AND c.periodo <> 'tanda_penales'
),
conteo AS (
    SELECT q.seleccion_id,
           sum(CASE WHEN g.evento IN ('Gol', 'Gol de penal') AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS goles_jugadores,
           sum(CASE WHEN g.evento IN ('Gol', 'Gol de penal') AND g.seleccion_id = q.seleccion_id THEN 1
                    WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.rival_id THEN 1 ELSE 0 END) AS goles,
           sum(CASE WHEN g.evento IN ('Gol', 'Gol de penal') AND g.seleccion_id = q.rival_id THEN 1
                    WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS encajados,
           sum(CASE WHEN g.evento = 'Gol en propia puerta' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS autogoles,
           sum(CASE WHEN g.evento = 'Gol de penal' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS penales,
           sum(CASE WHEN g.evento = 'Asistencia' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS asistencias,
           sum(CASE WHEN g.evento = 'Tarjeta amarilla' AND g.seleccion_id = q.seleccion_id AND g.es_jugador = 1 THEN 1 ELSE 0 END) AS amarillas,
           sum(CASE WHEN g.evento = 'Segunda tarjeta amarilla' AND g.seleccion_id = q.seleccion_id THEN 1
                    WHEN g.evento = 'Tarjeta roja' AND g.seleccion_id = q.seleccion_id AND g.es_jugador = 1 THEN 1 ELSE 0 END) AS rojas,
           sum(CASE WHEN g.evento = 'Fuera de juego' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS fueras_juego,
           sum(CASE WHEN g.evento = 'Saque de esquina' AND g.seleccion_id = q.seleccion_id THEN 1 ELSE 0 END) AS corners
    FROM equipos q
    CROSS JOIN jugadas g
    GROUP BY q.seleccion_id
),
guardadas AS (
    SELECT ep.seleccion_id, e.nombre AS estadistica, ep.valor
    FROM estadistica_partido ep
    JOIN estadistica e ON e.estadistica_id = ep.estadistica_id
    WHERE ep.partido_id = 1
),
calculadas AS (
    SELECT seleccion_id, 'Goles' AS estadistica, goles AS valor, 'Gol y Gol de penal propios + Gol en propia puerta del rival' AS como_se_calcula FROM conteo
    UNION ALL SELECT seleccion_id, 'Encajados', encajados, 'Gol y Gol de penal del rival + Gol en propia puerta propio' FROM conteo
    UNION ALL SELECT seleccion_id, 'Autogoles', autogoles, 'Eventos Gol en propia puerta' FROM conteo
    UNION ALL SELECT seleccion_id, 'Penales marcados', penales, 'Eventos Gol de penal' FROM conteo
    UNION ALL SELECT seleccion_id, 'Asistencias', asistencias, 'Eventos Asistencia' FROM conteo
    UNION ALL SELECT seleccion_id, 'Tarjetas amarillas', amarillas, 'Eventos Tarjeta amarilla de jugadores' FROM conteo
    UNION ALL SELECT seleccion_id, 'Tarjetas rojas', rojas, 'Segunda tarjeta amarilla + Tarjeta roja de jugadores' FROM conteo
    UNION ALL SELECT seleccion_id, 'Fueras de juego', fueras_juego, 'Eventos Fuera de juego' FROM conteo
    UNION ALL SELECT seleccion_id, 'Saques de esquina', corners, 'Eventos Saque de esquina' FROM conteo
    UNION ALL
    SELECT c.seleccion_id, 'Goles fuera del área', c.goles_jugadores - d.valor, 'Goles de sus jugadores - Goles dentro del área'
    FROM conteo c
    JOIN guardadas d ON d.seleccion_id = c.seleccion_id AND d.estadistica = 'Goles dentro del área'
    UNION ALL
    SELECT r.seleccion_id, 'Remates fuera del área', r.valor - d.valor, 'Remates - Remates dentro del área'
    FROM guardadas r
    JOIN guardadas d ON d.seleccion_id = r.seleccion_id AND d.estadistica = 'Remates dentro del área'
    WHERE r.estadistica = 'Remates'
),
todas AS (
    SELECT seleccion_id, estadistica, valor, 'Guardada' AS origen, 'estadistica_partido (FIFA Data Hub)' AS como_se_calcula
    FROM guardadas
    UNION ALL
    SELECT seleccion_id, estadistica, valor, 'Calculada', como_se_calcula
    FROM calculadas
)
SELECT t.origen, t.estadistica, s.nombre AS seleccion, t.valor, t.como_se_calcula
FROM todas t
JOIN seleccion s ON s.seleccion_id = t.seleccion_id
ORDER BY t.origen, t.estadistica, s.nombre;
