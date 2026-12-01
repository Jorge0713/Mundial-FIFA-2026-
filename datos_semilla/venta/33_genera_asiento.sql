CREATE TEMP TABLE plantilla_asiento (estadio_id integer, nombre varchar(10), categoria_id integer, fila_desde integer,
    fila_hasta integer, por_fila integer, extra_hasta integer, filas_bloque integer, todo_desde integer, ultima_fila boolean);

INSERT INTO plantilla_asiento VALUES
    (1, '101', 2, 1, 1, 21, 29, 30, 0, false),
    (1, '101', 1, 6, 6, 21, 29, 30, 0, false),
    (1, '201', 3, 1, 1, 21, 12, 12, 0, false),
    (1, '301', 6, 1, 1, 21, 25, 26, 0, true),
    (1, '301', 5, 6, 6, 21, 25, 26, 0, true),
    (1, '308', 4, 1, 1, 21, 25, 26, 0, true),
    (1, '309', 7, 14, 14, 21, 25, 26, 0, false),
    (1, 'S101', 8, 1, 1, 16, 0, 1, 0, false),
    (2, '201', 2, 1, 1, 13, 27, 46, 0, true),
    (2, '201', 1, 6, 6, 13, 27, 46, 0, true),
    (2, '401', 6, 1, 1, 13, 18, 30, 0, false),
    (2, '401', 5, 6, 6, 13, 18, 30, 0, false),
    (2, '401', 7, 16, 16, 13, 18, 30, 0, false),
    (2, '406', 4, 1, 1, 13, 17, 30, 0, false),
    (2, '406', 3, 6, 6, 13, 17, 30, 0, false),
    (2, 'S41', 8, 1, 1, 16, 0, 1, 0, false),
    (3, '101', 2, 1, 1, 17, 23, 38, 0, false),
    (3, '101', 1, 6, 6, 17, 23, 38, 0, false),
    (3, '201', 4, 1, 1, 17, 12, 20, 0, false),
    (3, '201', 3, 6, 6, 17, 12, 20, 0, false),
    (3, '301', 5, 14, 14, 17, 15, 25, 0, false),
    (3, '318', 7, 14, 14, 17, 15, 25, 0, false),
    (3, 'B9', 8, 1, 1, 16, 0, 1, 0, false),
    (4, '101', 2, 1, 1, 11, 23, 30, 0, false),
    (4, '101', 1, 6, 6, 11, 23, 30, 0, false),
    (4, '501', 4, 1, 1, 11, 19, 25, 0, false),
    (4, '501', 3, 6, 6, 11, 19, 25, 0, false),
    (4, '601', 7, 1, 1, 11, 15, 20, 0, false),
    (4, '602', 6, 1, 1, 11, 15, 20, 0, false),
    (4, '602', 5, 6, 6, 11, 15, 20, 0, false),
    (4, 'A-01', 8, 1, 1, 16, 0, 1, 0, false),
    (5, '101', 2, 1, 1, 15, 17, 21, 0, false),
    (5, '101', 1, 6, 6, 15, 17, 21, 0, false),
    (5, '301', 4, 1, 1, 15, 13, 16, 0, true),
    (5, '301', 3, 6, 6, 15, 13, 16, 0, true),
    (5, '401', 5, 11, 11, 15, 24, 30, 0, false),
    (5, '401', 7, 21, 21, 15, 24, 30, 0, false),
    (5, '425', 6, 1, 1, 15, 24, 30, 0, false),
    (5, 'OS1', 8, 1, 1, 16, 0, 1, 0, false),
    (6, '101', 2, 1, 1, 18, 7, 37, 0, true),
    (6, '101', 1, 6, 6, 18, 7, 37, 0, true),
    (6, '201', 4, 1, 1, 18, 5, 23, 0, false),
    (6, '201', 3, 6, 6, 18, 5, 23, 0, false),
    (6, '401', 6, 1, 1, 18, 6, 30, 0, false),
    (6, '401', 5, 6, 6, 18, 6, 30, 0, false),
    (6, '401', 7, 16, 16, 18, 6, 30, 0, false),
    (6, 'OC1', 8, 1, 1, 16, 0, 1, 0, false),
    (7, '100', 2, 1, 1, 18, 8, 30, 0, false),
    (7, '100', 1, 6, 6, 18, 8, 30, 0, false),
    (7, '146', 3, 16, 16, 18, 8, 30, 0, true),
    (7, '300', 4, 1, 1, 18, 8, 31, 0, true),
    (7, '300', 5, 12, 12, 18, 8, 31, 0, true),
    (7, '300', 7, 22, 22, 18, 8, 31, 0, true),
    (7, '301', 6, 1, 1, 18, 8, 31, 0, true),
    (7, 'SB01', 8, 1, 1, 16, 0, 1, 0, false),
    (8, '101', 2, 1, 1, 28, 13, 20, 0, false),
    (8, '101', 1, 6, 6, 28, 13, 20, 0, false),
    (8, '201', 6, 1, 1, 28, 14, 23, 0, false),
    (8, '201', 5, 6, 6, 28, 14, 23, 0, false),
    (8, '201', 7, 13, 13, 28, 14, 23, 0, false),
    (8, '204', 3, 13, 13, 28, 14, 23, 0, false),
    (8, 'S2', 8, 1, 1, 16, 0, 1, 0, false),
    (9, '101', 2, 1, 1, 20, 24, 34, 0, false),
    (9, '101', 1, 6, 6, 20, 24, 34, 0, false),
    (9, '201', 4, 1, 1, 20, 22, 30, 0, false),
    (9, '201', 3, 6, 6, 20, 22, 30, 0, false),
    (9, '206', 6, 1, 1, 20, 22, 30, 0, false),
    (9, '206', 5, 6, 6, 20, 22, 30, 0, false),
    (9, '207', 7, 16, 16, 20, 22, 30, 0, false),
    (9, 'CS101', 8, 1, 1, 16, 0, 1, 0, false),
    (10, 'T1-01', 2, 1, 1, 18, 19, 25, 0, false),
    (10, 'T1-01', 1, 6, 6, 18, 19, 25, 0, false),
    (10, 'T2-01', 4, 1, 1, 18, 19, 25, 0, false),
    (10, 'T2-01', 3, 6, 6, 18, 19, 25, 0, false),
    (10, 'T2-09', 6, 1, 1, 18, 19, 25, 0, false),
    (10, 'T2-09', 5, 6, 6, 18, 19, 25, 0, false),
    (10, 'T2-14', 7, 14, 14, 18, 19, 25, 0, false),
    (10, '49', 8, 1, 1, 16, 0, 1, 0, false),
    (11, '101', 2, 1, 1, 14, 21, 36, 0, false),
    (11, '101', 1, 6, 6, 14, 21, 36, 0, false),
    (11, '501', 4, 1, 1, 14, 12, 20, 0, true),
    (11, '501', 3, 6, 6, 14, 12, 20, 0, true),
    (11, '601', 6, 1, 1, 14, 12, 20, 0, false),
    (11, '601', 5, 6, 6, 14, 12, 20, 0, false),
    (11, '617', 7, 1, 1, 14, 12, 20, 0, false),
    (11, 'S201', 8, 1, 1, 16, 0, 1, 0, false),
    (12, '101', 2, 1, 1, 17, 16, 38, 0, false),
    (12, '101', 1, 6, 6, 17, 16, 38, 0, false),
    (12, '301', 4, 1, 1, 17, 18, 44, 0, false),
    (12, '301', 3, 6, 6, 17, 18, 44, 0, false),
    (12, '306', 6, 1, 1, 17, 18, 44, 0, false),
    (12, '306', 5, 6, 6, 17, 18, 44, 0, false),
    (12, '307', 7, 23, 23, 17, 18, 44, 0, false),
    (12, 'S101', 8, 1, 1, 16, 0, 1, 0, false),
    (13, '101', 2, 1, 1, 17, 4, 17, 0, true),
    (13, '101', 1, 6, 6, 17, 4, 17, 0, true),
    (13, '300', 4, 1, 1, 17, 4, 15, 0, false),
    (13, '300', 3, 6, 6, 17, 4, 15, 0, false),
    (13, '504', 6, 1, 1, 17, 6, 22, 0, false),
    (13, '504', 5, 6, 6, 17, 6, 22, 0, false),
    (13, '504', 7, 12, 12, 17, 6, 22, 0, false),
    (13, '2E-1', 8, 1, 1, 16, 0, 1, 0, false),
    (14, '72', 2, 1, 1, 18, 8, 32, 0, false),
    (14, '72', 1, 6, 6, 18, 8, 32, 0, false),
    (14, '301', 6, 1, 1, 18, 8, 30, 0, false),
    (14, '301', 5, 6, 6, 18, 8, 30, 0, false),
    (14, '308', 7, 16, 16, 18, 8, 30, 0, false),
    (14, '311', 4, 1, 1, 18, 8, 30, 0, false),
    (14, '311', 3, 6, 6, 18, 8, 30, 0, false),
    (14, 'S1', 8, 1, 1, 16, 0, 1, 0, false),
    (15, '101', 2, 1, 1, 16, 14, 25, 0, true),
    (15, '101', 1, 6, 6, 16, 14, 25, 0, true),
    (15, '201', 6, 1, 1, 16, 16, 30, 0, false),
    (15, '201', 5, 6, 6, 16, 16, 30, 0, false),
    (15, '203', 4, 1, 1, 16, 16, 30, 0, false),
    (15, '203', 3, 6, 6, 16, 16, 30, 0, false),
    (15, '227', 7, 16, 16, 16, 16, 30, 0, false),
    (15, 'S1', 8, 1, 1, 16, 0, 1, 0, false),
    (16, '101', 2, 1, 1, 19, 4, 37, 0, false),
    (16, '101', 1, 6, 6, 19, 4, 37, 0, false),
    (16, '201', 4, 1, 1, 19, 2, 20, 0, false),
    (16, '201', 3, 6, 6, 19, 2, 20, 0, false),
    (16, '301', 6, 1, 1, 19, 3, 30, 0, false),
    (16, '301', 5, 6, 6, 19, 3, 30, 0, false),
    (16, '306', 7, 16, 16, 19, 3, 30, 0, false),
    (16, '2-01', 8, 1, 1, 16, 0, 1, 0, false);

CREATE TEMP TABLE oferta_inicial AS
SELECT obp.partido_venta_id, ob.categoria_id, ob.oferta_precio_id
FROM oferta_boleto ob
JOIN oferta_boleto_partido obp ON obp.oferta_precio_id = ob.oferta_precio_id
JOIN fase_venta fv ON fv.fase_venta_id = ob.fase_venta_id
WHERE ob.tipo_boleto = 'partido_individual' AND fv.nombre = 'Venta de última hora'
UNION ALL
SELECT * FROM (
    SELECT DISTINCT ON (hp.partido_venta_id) hp.partido_venta_id, c.categoria_id, oh.oferta_precio_id
    FROM oferta_hospitalidad oh
    JOIN hospitalidad_partido hp ON hp.oferta_precio_id = oh.oferta_precio_id
    JOIN paquete pq ON pq.paquete_id = oh.paquete_id
    JOIN nivel n ON n.nivel_id = oh.nivel_id
    JOIN categoria c ON c.nombre = 'Hospitalidad'
    WHERE n.nombre = 'Pitchside Lounge' AND oh.version = 'estandar'
    ORDER BY hp.partido_venta_id, pq.nombre <> 'Partido individual', oh.oferta_precio_id) h;

INSERT INTO asiento (asiento_id, bloque_categoria_id, oferta_precio_id, fila, numero, accesible)
SELECT row_number() OVER (ORDER BY bc.bloque_categoria_id, f.f, n.n), bc.bloque_categoria_id, oi.oferta_precio_id,
    CASE WHEN f.f <= 26 THEN chr(64 + f.f) ELSE repeat(chr(38 + f.f), 2) END, n.n,
    (p.todo_desde > 0 AND f.f >= p.todo_desde) OR (p.ultima_fila AND f.f = p.filas_bloque AND n.n <= 8)
FROM bloque_categoria bc
JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
JOIN plantilla_asiento p ON p.estadio_id = pv.estadio_id AND p.nombre = bc.nombre AND p.categoria_id = bc.categoria_id
JOIN oferta_inicial oi ON oi.partido_venta_id = bc.partido_venta_id AND oi.categoria_id = bc.categoria_id
CROSS JOIN LATERAL generate_series(p.fila_desde, p.fila_hasta) AS f(f)
CROSS JOIN LATERAL generate_series(1, p.por_fila + CASE WHEN f.f <= p.extra_hasta THEN 1 ELSE 0 END) AS n(n);

SELECT setval(pg_get_serial_sequence('asiento', 'asiento_id'), (SELECT MAX(asiento_id) FROM asiento));

DROP TABLE plantilla_asiento;
DROP TABLE oferta_inicial;
