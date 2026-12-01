DROP TABLE IF EXISTS pg_temp.validacion;
CREATE TEMP TABLE validacion (
    grupo        varchar(30)  NOT NULL,
    regla        varchar(120) NOT NULL,
    violaciones  bigint       NOT NULL
);

INSERT INTO validacion SELECT 'Subtipos', 'Cada persona es jugador o cuerpo técnico, nunca los dos ni ninguno', count(*) FROM (
    SELECT ps.personal_seleccion_id
    FROM personal_seleccion ps
    LEFT JOIN jugador j ON j.personal_seleccion_id = ps.personal_seleccion_id
    LEFT JOIN cuerpo_tecnico ct ON ct.personal_seleccion_id = ps.personal_seleccion_id
    WHERE (j.personal_seleccion_id IS NULL) = (ct.personal_seleccion_id IS NULL)
) v;

INSERT INTO validacion SELECT 'Subtipos', 'Cada oferta_precio es oferta de boleto u oferta de hospitalidad, nunca las dos ni ninguna', count(*) FROM (
    SELECT pr.oferta_precio_id
    FROM oferta_precio pr
    LEFT JOIN oferta_boleto lp ON lp.oferta_precio_id = pr.oferta_precio_id
    LEFT JOIN oferta_hospitalidad h ON h.oferta_precio_id = pr.oferta_precio_id
    WHERE (lp.oferta_precio_id IS NULL) = (h.oferta_precio_id IS NULL)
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

INSERT INTO validacion SELECT 'Partidos', 'Partido jugado con local, visitante, término y asistencia', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    WHERE (p.local_id IS NULL) <> (p.visitante_id IS NULL)
       OR (p.definicion IS NOT NULL AND (p.local_id IS NULL OR p.hora_termino IS NULL OR p.asistencia IS NULL))
) v;

INSERT INTO validacion SELECT 'Partidos', 'Local y visitante son selecciones distintas', count(*) FROM (
    SELECT partido_id FROM partido WHERE local_id = visitante_id
) v;

INSERT INTO validacion SELECT 'Partidos', 'Fecha de cada partido dentro del torneo (11 jun a 19 jul 2026)', count(*) FROM (
    SELECT partido_venta_id FROM partido_venta WHERE fecha NOT BETWEEN DATE '2026-06-11' AND DATE '2026-07-19'
) v;

INSERT INTO validacion SELECT 'Partidos', 'En fase de grupos juegan selecciones del mismo grupo', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
    JOIN ronda r ON r.ronda_id = pv.ronda_id
    JOIN seleccion sl ON sl.seleccion_id = p.local_id
    JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
    WHERE NOT r.es_eliminatoria AND sl.grupo_id <> sv.grupo_id
) v;

INSERT INTO validacion SELECT 'Partidos', 'Sin prórroga ni penales en fase de grupos', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
    JOIN ronda r ON r.ronda_id = pv.ronda_id
    WHERE NOT r.es_eliminatoria AND p.definicion IN ('prorroga', 'penales')
) v;

INSERT INTO validacion SELECT 'Partidos', 'Cada selección juega 3 partidos de grupos, sin rivales repetidos', count(*) FROM (
    WITH grupos AS (
        SELECT p.partido_id, p.local_id, p.visitante_id
        FROM partido p
        JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
        JOIN ronda r ON r.ronda_id = pv.ronda_id
        WHERE NOT r.es_eliminatoria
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
    SELECT pv1.partido_venta_id, pv2.partido_venta_id
    FROM partido_venta pv1
    JOIN ronda r1 ON r1.ronda_id = pv1.ronda_id
    JOIN partido_venta pv2 ON pv2.partido_venta_id <> pv1.partido_venta_id
    JOIN ronda r2 ON r2.ronda_id = pv2.ronda_id
    WHERE r1.orden < r2.orden AND pv1.fecha > pv2.fecha
) v;

INSERT INTO validacion SELECT 'Partidos', 'Una selección no juega dos partidos el mismo día', count(*) FROM (
    SELECT x.seleccion_id, pv.fecha
    FROM partido p
    JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
    CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(seleccion_id)
    WHERE x.seleccion_id IS NOT NULL
    GROUP BY x.seleccion_id, pv.fecha
    HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Partidos', 'Asistencia no mayor que la capacidad FIFA del estadio', count(*) FROM (
    SELECT p.partido_id
    FROM partido p
    JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
    JOIN estadio e ON e.estadio_id = pv.estadio_id
    WHERE p.asistencia > e.capacidad_fifa
) v;

INSERT INTO validacion SELECT 'Partidos', 'Posesión de cada equipo entre 0 y 100 y la suma no pasa de 100 (el resto es balón disputado)', count(*) FROM (
    SELECT partido_id FROM partido
    WHERE posesion_local NOT BETWEEN 0 AND 100 OR posesion_visitante NOT BETWEEN 0 AND 100
       OR posesion_local + posesion_visitante > 100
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
    WITH formacion AS (
        SELECT partido_id, local_id AS seleccion_id, plantilla_local AS plantilla FROM partido WHERE plantilla_local IS NOT NULL
        UNION ALL
        SELECT partido_id, visitante_id, plantilla_visitante FROM partido WHERE plantilla_visitante IS NOT NULL
    )
    SELECT f.partido_id, f.seleccion_id
    FROM formacion f
    LEFT JOIN personal_seleccion ps ON ps.seleccion_id = f.seleccion_id
    LEFT JOIN alineacion a ON a.partido_id = f.partido_id AND a.personal_seleccion_id = ps.personal_seleccion_id
    LEFT JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    GROUP BY f.partido_id, f.seleccion_id, f.plantilla
    HAVING (SELECT sum(d::int) FROM unnest(string_to_array(f.plantilla, '-')) d) <> 10
        OR count(*) FILTER (WHERE a.titular AND j.posicion = 'arquero') < 1
) v;

INSERT INTO validacion SELECT 'Alineación', 'Cada equipo de cada partido jugado tiene power rankings (10 jugadores de campo y un arquero por lo menos)', count(*) FROM (
    SELECT p.partido_id, x.seleccion_id
    FROM partido p
    CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(seleccion_id)
    LEFT JOIN personal_seleccion ps ON ps.seleccion_id = x.seleccion_id
    LEFT JOIN alineacion a ON a.partido_id = p.partido_id AND a.personal_seleccion_id = ps.personal_seleccion_id
    WHERE x.seleccion_id IS NOT NULL
    GROUP BY p.partido_id, x.seleccion_id
    HAVING count(*) FILTER (WHERE a.ataque > 0 AND a.creatividad > 0 AND a.defensa > 0) < 10
        OR count(*) FILTER (WHERE a.defensa_porteria > 0 AND a.con_posesion > 0) < 1
) v;

INSERT INTO validacion SELECT 'Alineación', 'Ataque, creatividad y defensa solo de jugadores de campo; defensa de la portería y con la posesión solo de arqueros', count(*) FROM (
    SELECT a.partido_id, a.personal_seleccion_id
    FROM alineacion a
    JOIN jugador j ON j.personal_seleccion_id = a.personal_seleccion_id
    WHERE (j.posicion = 'arquero' AND (a.ataque > 0 OR a.creatividad > 0 OR a.defensa > 0))
       OR (j.posicion <> 'arquero' AND (a.defensa_porteria > 0 OR a.con_posesion > 0))
) v;

INSERT INTO validacion SELECT 'Cronología', 'Las personas de la cronología son de las selecciones del partido', count(*) FROM (
    SELECT c.cronologia_id
    FROM cronologia c
    JOIN partido p ON p.partido_id = c.partido_id
    LEFT JOIN personal_seleccion pe ON pe.personal_seleccion_id = c.entra_id
    LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.sale_id
    WHERE (c.entra_id IS NOT NULL AND pe.seleccion_id IS DISTINCT FROM p.local_id AND pe.seleccion_id IS DISTINCT FROM p.visitante_id)
       OR (c.sale_id IS NOT NULL AND ps.seleccion_id IS DISTINCT FROM p.local_id AND ps.seleccion_id IS DISTINCT FROM p.visitante_id)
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
        SELECT p.partido_id, p.definicion, r.es_eliminatoria,
               count(*) FILTER (WHERE c.periodo <> 'tanda_penales' AND ((e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.local_id) OR (e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = p.visitante_id))) AS gl,
               count(*) FILTER (WHERE c.periodo <> 'tanda_penales' AND ((e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.visitante_id) OR (e.nombre = 'Gol en propia puerta' AND ps.seleccion_id = p.local_id))) AS gv,
               count(*) FILTER (WHERE c.periodo = 'tanda_penales' AND e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.local_id) AS pl,
               count(*) FILTER (WHERE c.periodo = 'tanda_penales' AND e.nombre IN ('Gol', 'Gol de penal') AND ps.seleccion_id = p.visitante_id) AS pvi
        FROM partido p
        JOIN partido_venta pv ON pv.partido_venta_id = p.partido_venta_id
        JOIN ronda r ON r.ronda_id = pv.ronda_id
        LEFT JOIN cronologia c ON c.partido_id = p.partido_id
        LEFT JOIN evento e ON e.evento_id = c.evento_id
        LEFT JOIN personal_seleccion ps ON ps.personal_seleccion_id = c.entra_id
        WHERE p.definicion IS NOT NULL
        GROUP BY p.partido_id, p.definicion, r.es_eliminatoria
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

INSERT INTO validacion SELECT 'Asientos', 'Muestra: asientos solo en el primer bloque de cada categoría y partido, en una sola fila', count(*) FROM (
    SELECT x.bloque_categoria_id
    FROM (SELECT bloque_categoria_id,
                 row_number() OVER (PARTITION BY partido_venta_id, categoria_id ORDER BY bloque_categoria_id) AS k
          FROM bloque_categoria) x
    JOIN asiento a ON a.bloque_categoria_id = x.bloque_categoria_id
    GROUP BY x.bloque_categoria_id, x.k
    HAVING x.k > 1 OR count(DISTINCT a.fila) > 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Toda categoría de cada partido tiene asientos', count(*) FROM (
    SELECT bc.partido_venta_id, bc.categoria_id
    FROM bloque_categoria bc
    LEFT JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
    GROUP BY bc.partido_venta_id, bc.categoria_id
    HAVING count(a.asiento_id) = 0
) v;

INSERT INTO validacion SELECT 'Asientos', 'Las filas de un bloque no se repiten entre sus categorías', count(*) FROM (
    SELECT bc.partido_venta_id, bc.nombre, a.fila
    FROM asiento a
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    GROUP BY bc.partido_venta_id, bc.nombre, a.fila
    HAVING count(DISTINCT bc.categoria_id) > 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Asientos numerados del 1 al último sin huecos en cada fila', count(*) FROM (
    SELECT a.bloque_categoria_id, a.fila
    FROM asiento a
    GROUP BY a.bloque_categoria_id, a.fila
    HAVING max(a.numero) <> count(*) OR min(a.numero) <> 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Las suites de hospitalidad son de una sola fila y no comparten bloque con otra categoría', count(*) FROM (
    SELECT bc.partido_venta_id, bc.nombre
    FROM bloque_categoria bc
    JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
    WHERE EXISTS (SELECT 1 FROM bloque_categoria b2 JOIN categoria c2 ON c2.categoria_id = b2.categoria_id
                  WHERE b2.partido_venta_id = bc.partido_venta_id AND b2.nombre = bc.nombre AND c2.nombre = 'Hospitalidad')
    GROUP BY bc.partido_venta_id, bc.nombre
    HAVING count(DISTINCT bc.categoria_id) > 1 OR count(DISTINCT a.fila) > 1
) v;

INSERT INTO validacion SELECT 'Asientos', 'Todos los partidos de un estadio tienen los mismos bloques y asientos', count(*) FROM (
    WITH plano AS (
        SELECT pv.estadio_id, pv.partido_venta_id, count(DISTINCT bc.nombre) AS bloques, count(a.asiento_id) AS asientos
        FROM partido_venta pv
        JOIN bloque_categoria bc ON bc.partido_venta_id = pv.partido_venta_id
        JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
        GROUP BY pv.estadio_id, pv.partido_venta_id
    )
    SELECT estadio_id FROM plano GROUP BY estadio_id
    HAVING count(DISTINCT bloques) > 1 OR count(DISTINCT asientos) > 1
) v;

INSERT INTO validacion SELECT 'Precios', 'Las ofertas de boleto no usan Hospitalidad ni la fase de aficionados', count(*) FROM (
    SELECT lp.oferta_precio_id
    FROM oferta_boleto lp
    JOIN categoria c ON c.categoria_id = lp.categoria_id
    JOIN fase_venta fv ON fv.fase_venta_id = lp.fase_venta_id
    WHERE c.nombre = 'Hospitalidad' OR fv.nombre = 'Aficionados de federaciones clasificadas de última hora'
       OR (lp.tipo_boleto <> 'partido_individual' AND (c.nombre NOT IN ('Categoría 1', 'Categoría 2', 'Categoría 3')
           OR fv.nombre NOT IN ('Sorteo preferente de Visa', 'Sorteo anticipado')))
) v;

INSERT INTO validacion SELECT 'Precios', 'Partido individual cubre 1 partido; boleto de equipo 3 de grupos de una selección; boleto de estadio un solo estadio', count(*) FROM (
    WITH resumen AS (
        SELECT lp.oferta_precio_id, lp.tipo_boleto,
               count(lpp.partido_venta_id) AS partidos,
               count(DISTINCT pv.estadio_id) AS estadios,
               count(*) FILTER (WHERE r.es_eliminatoria) AS eliminatorias
        FROM oferta_boleto lp
        LEFT JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = lp.oferta_precio_id
        LEFT JOIN partido_venta pv ON pv.partido_venta_id = lpp.partido_venta_id
        LEFT JOIN ronda r ON r.ronda_id = pv.ronda_id
        GROUP BY lp.oferta_precio_id, lp.tipo_boleto
    ),
    seleccion_comun AS (
        SELECT lpp.oferta_precio_id
        FROM oferta_boleto lp
        JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = lp.oferta_precio_id
        JOIN partido p ON p.partido_venta_id = lpp.partido_venta_id
        CROSS JOIN LATERAL (VALUES (p.local_id), (p.visitante_id)) x(seleccion_id)
        WHERE lp.tipo_boleto = 'equipo'
        GROUP BY lpp.oferta_precio_id, x.seleccion_id
        HAVING count(*) = 3
    )
    SELECT r.oferta_precio_id FROM resumen r
    WHERE (r.tipo_boleto = 'partido_individual' AND r.partidos <> 1)
       OR (r.tipo_boleto = 'estadio' AND (r.partidos < 2 OR r.estadios <> 1 OR r.eliminatorias > 1))
       OR (r.tipo_boleto = 'equipo' AND (r.partidos <> 3 OR r.eliminatorias > 0
           OR NOT EXISTS (SELECT 1 FROM seleccion_comun s WHERE s.oferta_precio_id = r.oferta_precio_id)))
) v;

INSERT INTO validacion SELECT 'Precios', 'Cada categoría con bloques tiene precio individual en las 4 fases generales', count(*) FROM (
    SELECT DISTINCT bc.partido_venta_id, bc.categoria_id, fv.fase_venta_id
    FROM bloque_categoria bc
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    CROSS JOIN fase_venta fv
    WHERE c.nombre <> 'Hospitalidad'
      AND fv.nombre <> 'Aficionados de federaciones clasificadas de última hora'
      AND NOT EXISTS (SELECT 1 FROM oferta_boleto lp JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = lp.oferta_precio_id
                      WHERE lp.tipo_boleto = 'partido_individual' AND lp.categoria_id = bc.categoria_id
                        AND lp.fase_venta_id = fv.fase_venta_id AND lpp.partido_venta_id = bc.partido_venta_id)
) v;

INSERT INTO validacion SELECT 'Precios', 'Toda oferta de boleto es de una categoría con bloques en cada uno de sus partidos', count(*) FROM (
    SELECT lp.oferta_precio_id
    FROM oferta_boleto lp
    JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = lp.oferta_precio_id
    WHERE NOT EXISTS (SELECT 1 FROM bloque_categoria bc
                      WHERE bc.partido_venta_id = lpp.partido_venta_id AND bc.categoria_id = lp.categoria_id)
) v;

INSERT INTO validacion SELECT 'Precios', 'El precio de un boleto de estadio o de equipo es la suma de sus partidos en la misma categoría y fase', count(*) FROM (
    SELECT lp.oferta_precio_id
    FROM oferta_boleto lp
    JOIN oferta_precio pa ON pa.oferta_precio_id = lp.oferta_precio_id
    JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = lp.oferta_precio_id
    JOIN oferta_boleto_partido lppi ON lppi.partido_venta_id = lpp.partido_venta_id
    JOIN oferta_boleto lpi ON lpi.oferta_precio_id = lppi.oferta_precio_id AND lpi.tipo_boleto = 'partido_individual'
                         AND lpi.categoria_id = lp.categoria_id AND lpi.fase_venta_id = lp.fase_venta_id
    JOIN oferta_precio pi ON pi.oferta_precio_id = lpi.oferta_precio_id
    WHERE lp.tipo_boleto <> 'partido_individual'
    GROUP BY lp.oferta_precio_id, pa.precio
    HAVING pa.precio <> sum(pi.precio)
) v;

INSERT INTO validacion SELECT 'Precios', 'En un mismo partido y fase, la categoría más cara cuesta más', count(*) FROM (
    WITH precio AS (
        SELECT lpp.partido_venta_id, lp.fase_venta_id, c.nombre, pr.precio
        FROM oferta_boleto lp
        JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = lp.oferta_precio_id
        JOIN categoria c ON c.categoria_id = lp.categoria_id
        JOIN oferta_precio pr ON pr.oferta_precio_id = lp.oferta_precio_id
        WHERE lp.tipo_boleto = 'partido_individual'
    )
    SELECT a.partido_venta_id, a.fase_venta_id, a.nombre, b.nombre
    FROM precio a
    JOIN precio b ON b.partido_venta_id = a.partido_venta_id AND b.fase_venta_id = a.fase_venta_id
    WHERE (a.nombre, b.nombre) IN (('Categoría 1 Delantera', 'Categoría 1'), ('Categoría 1', 'Categoría 2'),
                                   ('Categoría 2', 'Categoría 3'), ('Categoría 3', 'Categoría 4'))
      AND a.precio < b.precio
) v;

INSERT INTO validacion SELECT 'Precios', 'Paquetes de hospitalidad con los partidos correctos', count(*) FROM (
    WITH resumen AS (
        SELECT h.oferta_precio_id, pq.nombre AS paquete,
               count(hp.partido_venta_id) AS partidos,
               count(DISTINCT pv.estadio_id) AS estadios,
               count(*) FILTER (WHERE r.nombre = 'Final') AS finales,
               count(*) FILTER (WHERE r.nombre = 'Semifinales') AS semis,
               count(*) FILTER (WHERE r.es_eliminatoria) AS eliminatorias
        FROM oferta_hospitalidad h
        JOIN paquete pq ON pq.paquete_id = h.paquete_id
        LEFT JOIN hospitalidad_partido hp ON hp.oferta_precio_id = h.oferta_precio_id
        LEFT JOIN partido_venta pv ON pv.partido_venta_id = hp.partido_venta_id
        LEFT JOIN ronda r ON r.ronda_id = pv.ronda_id
        GROUP BY h.oferta_precio_id, pq.nombre
    )
    SELECT oferta_precio_id FROM resumen
    WHERE paquete IN ('Suite privada', 'Platinum Access') OR partidos = 0
       OR (paquete = 'Partido individual' AND (partidos <> 1 OR finales > 0))
       OR (paquete = 'Serie de sede' AND (estadios <> 1 OR finales > 0))
       OR (paquete = 'Sigue a tu selección' AND (partidos <> 3 OR eliminatorias > 0))
       OR (paquete = 'Serie multipartido' AND (partidos <> 4 OR finales <> 1))
       OR (paquete = 'Camino a la final' AND (partidos <> 3 OR semis <> 2 OR finales <> 1))
) v;

INSERT INTO validacion SELECT 'Precios', 'La versión plus cuesta más que la estándar del mismo paquete', count(*) FROM (
    WITH h AS (
        SELECT h.oferta_precio_id, h.nivel_id, h.paquete_id, h.version, p.precio,
               string_agg(hp.partido_venta_id::text, ',' ORDER BY hp.partido_venta_id) AS partidos
        FROM oferta_hospitalidad h
        JOIN oferta_precio p ON p.oferta_precio_id = h.oferta_precio_id
        JOIN hospitalidad_partido hp ON hp.oferta_precio_id = h.oferta_precio_id
        GROUP BY h.oferta_precio_id, h.nivel_id, h.paquete_id, h.version, p.precio
    )
    SELECT e.oferta_precio_id
    FROM h e
    JOIN h p ON p.nivel_id = e.nivel_id AND p.paquete_id = e.paquete_id AND p.partidos = e.partidos AND p.version = 'plus'
    WHERE e.version = 'estandar' AND p.precio <= e.precio
) v;

INSERT INTO validacion SELECT 'Venta', 'Las fases de venta empiezan antes de terminar y antes de la final', count(*) FROM (
    SELECT fase_venta_id FROM fase_venta WHERE fecha_inicio > fecha_fin OR fecha_inicio > DATE '2026-07-19'
) v;

INSERT INTO validacion SELECT 'Venta', 'Cuentas mayores de edad al inicio del torneo y de los 3 países', count(*) FROM (
    SELECT cuenta_id FROM cuenta
    WHERE fecha_nacimiento > DATE '2008-06-11' OR fecha_nacimiento < DATE '1900-01-01'
       OR pais NOT IN ('México', 'Canadá', 'Estados Unidos')
) v;

INSERT INTO validacion SELECT 'Venta', 'Asiento ocupado si y solo si tiene boleto', count(*) FROM (
    SELECT a.asiento_id
    FROM asiento a
    LEFT JOIN boleto b ON b.asiento_id = a.asiento_id
    WHERE (a.estado = 'ocupado') <> (b.boleto_id IS NOT NULL)
) v;

INSERT INTO validacion SELECT 'Venta', 'El asiento del boleto es del partido y la categoría de la oferta comprada', count(*) FROM (
    SELECT b.boleto_id
    FROM boleto b
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    LEFT JOIN oferta_boleto lp ON lp.oferta_precio_id = d.oferta_precio_id
    LEFT JOIN oferta_boleto_partido lpp ON lpp.oferta_precio_id = d.oferta_precio_id AND lpp.partido_venta_id = bc.partido_venta_id
    LEFT JOIN oferta_hospitalidad h ON h.oferta_precio_id = d.oferta_precio_id
    LEFT JOIN hospitalidad_partido hp ON hp.oferta_precio_id = d.oferta_precio_id AND hp.partido_venta_id = bc.partido_venta_id
    WHERE (lp.oferta_precio_id IS NOT NULL AND (bc.categoria_id <> lp.categoria_id OR lpp.partido_venta_id IS NULL))
       OR (h.oferta_precio_id IS NOT NULL AND (c.nombre <> 'Hospitalidad' OR hp.partido_venta_id IS NULL))
) v;

INSERT INTO validacion SELECT 'Venta', 'Cada asiento está a la venta en una oferta de su partido y su categoría', count(*) FROM (
    SELECT a.asiento_id
    FROM asiento a
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    LEFT JOIN oferta_boleto ob ON ob.oferta_precio_id = a.oferta_precio_id AND ob.categoria_id = bc.categoria_id
    LEFT JOIN oferta_boleto_partido obp ON obp.oferta_precio_id = ob.oferta_precio_id AND obp.partido_venta_id = bc.partido_venta_id
    LEFT JOIN oferta_hospitalidad oh ON oh.oferta_precio_id = a.oferta_precio_id AND c.nombre = 'Hospitalidad'
    LEFT JOIN hospitalidad_partido hp ON hp.oferta_precio_id = oh.oferta_precio_id AND hp.partido_venta_id = bc.partido_venta_id
    WHERE obp.oferta_precio_id IS NULL AND hp.oferta_precio_id IS NULL
) v;

INSERT INTO validacion SELECT 'Venta', 'El asiento de cada boleto está en la oferta que se compró en el detalle', count(*) FROM (
    SELECT b.boleto_id
    FROM boleto b
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    WHERE a.oferta_precio_id <> d.oferta_precio_id
) v;

INSERT INTO validacion SELECT 'Venta', 'Cada detalle de orden tiene tantos boletos por partido como su cantidad', count(*) FROM (
    WITH partidos AS (
        SELECT oferta_precio_id, partido_venta_id FROM oferta_boleto_partido
        UNION ALL
        SELECT oferta_precio_id, partido_venta_id FROM hospitalidad_partido
    )
    SELECT d.detalle_orden_id, x.partido_venta_id
    FROM detalle_orden d
    JOIN partidos x ON x.oferta_precio_id = d.oferta_precio_id
    LEFT JOIN boleto b ON b.detalle_orden_id = d.detalle_orden_id
    LEFT JOIN asiento a ON a.asiento_id = b.asiento_id
    LEFT JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id AND bc.partido_venta_id = x.partido_venta_id
    GROUP BY d.detalle_orden_id, x.partido_venta_id, d.cantidad
    HAVING count(bc.bloque_categoria_id) <> d.cantidad
) v;

INSERT INTO validacion SELECT 'Venta', 'Precio cobrado = precio de la oferta, compra en su fase y antes del partido', count(*) FROM (
    SELECT d.detalle_orden_id
    FROM detalle_orden d
    JOIN orden o ON o.orden_id = d.orden_id
    JOIN oferta_precio pr ON pr.oferta_precio_id = d.oferta_precio_id
    LEFT JOIN oferta_boleto lp ON lp.oferta_precio_id = d.oferta_precio_id
    LEFT JOIN fase_venta fv ON fv.fase_venta_id = lp.fase_venta_id
    LEFT JOIN boleto b ON b.detalle_orden_id = d.detalle_orden_id
    LEFT JOIN asiento a ON a.asiento_id = b.asiento_id
    LEFT JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    LEFT JOIN partido p ON p.partido_venta_id = bc.partido_venta_id
    LEFT JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
    WHERE d.precio_unitario <> pr.precio
       OR (fv.fase_venta_id IS NOT NULL AND o.fecha_hora::date NOT BETWEEN fv.fecha_inicio AND fv.fecha_fin)
       OR (pv.partido_venta_id IS NOT NULL AND o.fecha_hora >= pv.fecha + p.hora_inicio)
) v;

INSERT INTO validacion SELECT 'Venta', 'Hospitalidad no se transfiere y cada movimiento sale del dueño del boleto, antes del partido', count(*) FROM (
    WITH m AS (
        SELECT mv.movimiento_id, mv.boleto_id, mv.cuenta_origen_id, mv.estado, mv.fecha,
               o.cuenta_id AS comprador, o.fecha_hora AS compra, pv.fecha + p.hora_inicio AS inicio,
               h.oferta_precio_id IS NOT NULL AS es_hospitalidad
        FROM movimiento mv
        JOIN boleto b ON b.boleto_id = mv.boleto_id
        JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
        JOIN orden o ON o.orden_id = d.orden_id
        LEFT JOIN oferta_hospitalidad h ON h.oferta_precio_id = d.oferta_precio_id
        JOIN asiento a ON a.asiento_id = b.asiento_id
        JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
        JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
        JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
    )
    SELECT m.movimiento_id FROM m
    WHERE m.es_hospitalidad OR m.fecha <= m.compra OR m.fecha >= m.inicio
       OR m.cuenta_origen_id <> coalesce((
            SELECT m2.cuenta_destino_id FROM movimiento m2
            WHERE m2.boleto_id = m.boleto_id AND m2.estado = 'aceptada'
              AND (m2.fecha, m2.movimiento_id) < (m.fecha, m.movimiento_id)
            ORDER BY m2.fecha DESC, m2.movimiento_id DESC LIMIT 1), m.comprador)
) v;

INSERT INTO validacion SELECT 'Venta', 'Ninguna categoría de un partido vendida a más del 80 % de sus asientos', count(*) FROM (
    SELECT bc.partido_venta_id, bc.categoria_id
    FROM bloque_categoria bc
    JOIN asiento a ON a.bloque_categoria_id = bc.bloque_categoria_id
    GROUP BY bc.partido_venta_id, bc.categoria_id
    HAVING count(*) FILTER (WHERE a.estado = 'ocupado') > floor(count(*) * 0.8)
) v;

INSERT INTO validacion SELECT 'Venta', 'Una orden no repite oferta', count(*) FROM (
    SELECT orden_id, oferta_precio_id FROM detalle_orden GROUP BY orden_id, oferta_precio_id HAVING count(*) > 1
) v;

INSERT INTO validacion SELECT 'Venta', 'En la fase de Visa solo se paga con Visa', count(*) FROM (
    SELECT o.orden_id
    FROM orden o
    JOIN detalle_orden d ON d.orden_id = o.orden_id
    JOIN oferta_boleto lp ON lp.oferta_precio_id = d.oferta_precio_id
    JOIN fase_venta fv ON fv.fase_venta_id = lp.fase_venta_id
    WHERE fv.nombre = 'Sorteo preferente de Visa' AND o.metodo_pago <> 'visa'
) v;

INSERT INTO validacion SELECT 'Venta', 'Folio con formato FWC26- y el número de orden', count(*) FROM (
    SELECT orden_id FROM orden WHERE folio <> 'FWC26-' || lpad(orden_id::text, 8, '0')
) v;

INSERT INTO validacion SELECT 'Venta', 'Toda orden tiene al menos un detalle', count(*) FROM (
    SELECT o.orden_id FROM orden o
    WHERE NOT EXISTS (SELECT 1 FROM detalle_orden d WHERE d.orden_id = o.orden_id)
) v;

INSERT INTO validacion SELECT 'Venta', 'La cuenta es mayor de edad en la fecha de la orden', count(*) FROM (
    SELECT o.orden_id FROM orden o JOIN cuenta c ON c.cuenta_id = o.cuenta_id
    WHERE age(o.fecha_hora::date, c.fecha_nacimiento) < INTERVAL '18 years'
) v;

INSERT INTO validacion SELECT 'Venta', 'A lo más un movimiento pendiente por boleto y fechas en orden', count(*) FROM (
    SELECT boleto_id FROM movimiento GROUP BY boleto_id
    HAVING count(*) FILTER (WHERE estado = 'pendiente') > 1
    UNION ALL
    SELECT m.movimiento_id FROM movimiento m
    WHERE EXISTS (SELECT 1 FROM movimiento m2 WHERE m2.boleto_id = m.boleto_id AND m2.movimiento_id > m.movimiento_id AND m2.fecha <= m.fecha)
) v;

SELECT grupo, regla, violaciones, CASE WHEN violaciones = 0 THEN 'OK' ELSE 'REVISAR' END AS resultado
FROM validacion
ORDER BY violaciones = 0, grupo, regla;
