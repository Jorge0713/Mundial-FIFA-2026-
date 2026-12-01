CREATE TEMP TABLE plan_asignacion (orden integer, linea integer, partido_venta_id integer, categoria_id integer,
    oferta_precio_id integer, cantidad integer);

INSERT INTO plan_asignacion (orden, linea, partido_venta_id, categoria_id, oferta_precio_id, cantidad) VALUES
    (1, 1, 34, 3, 909, 4),
    (2, 1, 7, 1, 2951, 2),
    (2, 1, 17, 1, 2951, 2),
    (2, 1, 41, 1, 2951, 2),
    (2, 1, 56, 1, 2951, 2),
    (2, 1, 67, 1, 2951, 2),
    (2, 1, 77, 1, 2951, 2),
    (2, 2, 9, 8, 4363, 1),
    (2, 2, 29, 8, 4363, 1),
    (2, 2, 42, 8, 4363, 1),
    (2, 2, 55, 8, 4363, 1),
    (2, 2, 68, 8, 4363, 1),
    (2, 2, 89, 8, 4363, 1),
    (3, 1, 96, 5, 2629, 1),
    (3, 2, 52, 8, 3764, 1),
    (4, 1, 51, 3, 1377, 1),
    (5, 1, 24, 3, 2881, 2),
    (5, 1, 53, 3, 2881, 2),
    (5, 1, 79, 3, 2881, 2),
    (6, 1, 1, 1, 1, 1),
    (7, 1, 16, 3, 421, 2),
    (8, 1, 18, 1, 469, 2),
    (9, 1, 4, 1, 3059, 1),
    (9, 1, 32, 1, 3059, 1),
    (9, 1, 59, 1, 3059, 1),
    (9, 2, 13, 5, 2943, 2),
    (9, 2, 37, 5, 2943, 2),
    (9, 2, 49, 5, 2943, 2),
    (9, 2, 71, 5, 2943, 2),
    (9, 2, 86, 5, 2943, 2),
    (9, 3, 6, 3, 141, 2),
    (9, 4, 20, 7, 545, 1),
    (10, 1, 1, 1, 3137, 2),
    (10, 1, 28, 1, 3137, 2),
    (10, 1, 53, 1, 3137, 2),
    (11, 1, 79, 6, 2161, 2),
    (12, 1, 98, 8, 4223, 1),
    (13, 1, 35, 8, 3589, 1),
    (14, 1, 20, 4, 534, 2),
    (15, 1, 7, 2, 166, 2),
    (16, 1, 19, 5, 2980, 1),
    (16, 1, 43, 5, 2980, 1),
    (16, 1, 70, 5, 2980, 1),
    (17, 1, 2, 5, 2920, 1),
    (17, 1, 28, 5, 2920, 1),
    (17, 1, 48, 5, 2920, 1),
    (17, 1, 66, 5, 2920, 1),
    (18, 1, 53, 5, 1442, 4),
    (18, 2, 42, 7, 1150, 2),
    (19, 1, 29, 6, 790, 3),
    (20, 1, 17, 1, 3084, 2),
    (20, 1, 42, 1, 3084, 2),
    (20, 1, 61, 1, 3084, 2),
    (20, 2, 22, 3, 3104, 2),
    (20, 2, 45, 3, 3104, 2),
    (20, 2, 67, 3, 3104, 2),
    (21, 1, 9, 7, 242, 1),
    (21, 2, 42, 8, 3660, 1),
    (22, 1, 10, 1, 246, 1),
    (23, 1, 21, 1, 2904, 4),
    (23, 1, 33, 1, 2904, 4),
    (23, 1, 46, 1, 2904, 4),
    (23, 1, 62, 1, 2904, 4),
    (23, 1, 83, 1, 2904, 4),
    (24, 1, 42, 4, 1138, 1),
    (25, 1, 1, 3, 10, 2),
    (25, 2, 28, 3, 750, 2),
    (25, 3, 53, 1, 1426, 3),
    (26, 1, 19, 8, 4472, 2),
    (26, 1, 43, 8, 4472, 2),
    (26, 1, 70, 8, 4472, 2),
    (26, 2, 86, 3, 2342, 2),
    (27, 1, 11, 3, 3122, 2),
    (27, 1, 36, 3, 3122, 2),
    (27, 1, 57, 3, 3122, 2),
    (27, 2, 76, 5, 2074, 2),
    (27, 3, 88, 5, 2406, 1),
    (28, 1, 61, 7, 1670, 4),
    (29, 1, 5, 7, 130, 4),
    (29, 2, 41, 6, 1118, 4),
    (30, 1, 19, 8, 4391, 2),
    (30, 1, 34, 8, 4391, 2),
    (30, 1, 58, 8, 4391, 2),
    (30, 1, 69, 8, 4391, 2),
    (30, 1, 87, 8, 4391, 2),
    (30, 1, 100, 8, 4391, 2),
    (31, 1, 97, 8, 4207, 4),
    (32, 1, 77, 8, 4012, 2),
    (33, 1, 24, 2, 635, 1),
    (33, 2, 15, 5, 403, 4),
    (34, 1, 2, 1, 31, 1),
    (34, 2, 39, 3, 1051, 2),
    (34, 3, 63, 5, 1715, 3),
    (34, 4, 84, 7, 2303, 4),
    (35, 1, 4, 1, 83, 1),
    (35, 2, 15, 7, 411, 3),
    (36, 1, 56, 1, 1511, 3),
    (37, 1, 38, 2, 1019, 1),
    (38, 1, 66, 1, 1783, 2),
    (38, 2, 66, 5, 1799, 2),
    (39, 1, 77, 4, 2099, 1),
    (40, 1, 40, 5, 1087, 2),
    (41, 1, 22, 5, 591, 4),
    (41, 2, 71, 2, 1927, 2),
    (42, 1, 15, 7, 411, 3),
    (43, 1, 36, 6, 979, 3),
    (44, 1, 88, 4, 2403, 2),
    (44, 2, 52, 4, 1411, 2),
    (45, 1, 7, 8, 4518, 2),
    (45, 1, 29, 8, 4518, 2),
    (45, 1, 49, 8, 4518, 2),
    (46, 1, 14, 3, 367, 3),
    (47, 1, 5, 1, 111, 1),
    (47, 2, 18, 5, 487, 3),
    (47, 3, 45, 7, 1231, 4),
    (48, 1, 44, 7, 1207, 2),
    (49, 1, 57, 8, 3806, 2),
    (50, 1, 99, 2, 2699, 1),
    (51, 1, 13, 3, 339, 2),
    (51, 2, 37, 3, 995, 2),
    (52, 1, 17, 7, 467, 4),
    (53, 1, 88, 6, 2411, 2),
    (53, 2, 101, 6, 2771, 2),
    (54, 1, 46, 5, 1247, 3),
    (55, 1, 58, 1, 1567, 1),
    (55, 2, 58, 3, 1575, 1),
    (55, 3, 58, 5, 1583, 1),
    (56, 1, 99, 4, 2707, 2),
    (57, 1, 30, 3, 807, 2),
    (57, 2, 30, 8, 3537, 2),
    (58, 1, 45, 3, 1219, 4),
    (59, 1, 90, 5, 2463, 1),
    (59, 2, 4, 3, 91, 1),
    (60, 1, 19, 8, 3425, 2),
    (61, 1, 87, 8, 4107, 1),
    (62, 1, 37, 6, 1007, 4),
    (63, 1, 100, 5, 2739, 1),
    (64, 1, 38, 2, 1019, 1),
    (64, 2, 54, 1, 1455, 2),
    (65, 1, 72, 3, 1959, 4),
    (66, 1, 91, 7, 2499, 4),
    (66, 2, 18, 1, 471, 2),
    (67, 1, 22, 8, 3464, 1),
    (68, 1, 43, 8, 3667, 2),
    (69, 1, 42, 8, 3658, 2),
    (70, 1, 4, 8, 4889, 1),
    (70, 1, 32, 8, 4889, 1),
    (70, 1, 59, 8, 4889, 1),
    (70, 1, 104, 8, 4889, 1),
    (71, 1, 3, 8, 3272, 2),
    (72, 1, 60, 8, 3840, 2),
    (73, 1, 10, 7, 272, 2),
    (74, 1, 36, 8, 3595, 1),
    (74, 2, 2, 6, 52, 2),
    (75, 1, 30, 7, 820, 3),
    (75, 2, 53, 4, 1440, 1),
    (76, 1, 68, 1, 1840, 1),
    (76, 2, 94, 5, 2576, 2),
    (77, 1, 61, 1, 1652, 1),
    (77, 2, 61, 3, 1660, 1),
    (77, 3, 61, 5, 1668, 1),
    (77, 4, 61, 7, 1672, 1),
    (78, 1, 88, 7, 2416, 1),
    (79, 1, 12, 5, 320, 2),
    (79, 2, 27, 5, 732, 2),
    (80, 1, 26, 8, 3498, 2),
    (80, 2, 31, 8, 3545, 2),
    (80, 3, 26, 1, 688, 2),
    (80, 4, 31, 1, 824, 2),
    (81, 1, 104, 1, 2836, 2),
    (82, 1, 73, 5, 1996, 1),
    (83, 1, 98, 2, 2672, 3),
    (83, 2, 65, 8, 3891, 1),
    (84, 1, 65, 2, 1760, 4),
    (84, 2, 29, 1, 772, 1),
    (85, 1, 9, 6, 240, 4),
    (86, 1, 5, 4, 124, 2),
    (87, 1, 3, 3, 68, 4),
    (88, 1, 10, 3, 256, 2),
    (88, 2, 23, 3, 612, 2),
    (88, 3, 35, 8, 3591, 2),
    (89, 1, 61, 5, 1668, 4),
    (90, 1, 45, 4, 1224, 1),
    (91, 1, 73, 3, 1988, 1),
    (91, 2, 53, 3, 1436, 3),
    (92, 1, 101, 8, 4896, 2),
    (92, 1, 102, 8, 4896, 2),
    (92, 1, 104, 8, 4896, 2),
    (93, 1, 82, 1, 2228, 1),
    (94, 1, 92, 4, 2516, 2),
    (95, 1, 21, 3, 560, 1),
    (95, 2, 92, 8, 4161, 1),
    (96, 1, 49, 4, 1328, 2),
    (97, 1, 87, 7, 2388, 3),
    (97, 2, 40, 4, 1084, 3),
    (98, 1, 44, 7, 1208, 2),
    (99, 1, 41, 4, 1112, 4),
    (100, 1, 78, 6, 2136, 1);

WITH demanda AS (
    SELECT partido_venta_id, categoria_id, oferta_precio_id, cantidad,
           sum(cantidad) OVER (PARTITION BY partido_venta_id, categoria_id ORDER BY orden, linea) AS hasta
    FROM plan_asignacion
),
lugar AS (
    SELECT a.asiento_id, bc.partido_venta_id, bc.categoria_id,
           row_number() OVER (PARTITION BY bc.partido_venta_id, bc.categoria_id ORDER BY a.asiento_id) AS k
    FROM asiento a
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
)
UPDATE asiento a SET oferta_precio_id = d.oferta_precio_id
FROM lugar l
JOIN demanda d ON d.partido_venta_id = l.partido_venta_id AND d.categoria_id = l.categoria_id
              AND l.k > d.hasta - d.cantidad AND l.k <= d.hasta
WHERE a.asiento_id = l.asiento_id;

DROP TABLE plan_asignacion;

DO $$
DECLARE
    r       record;
    o       integer;
    actual  integer;
BEGIN
    FOR r IN SELECT * FROM plan_venta ORDER BY plan_venta_id LOOP
        IF actual IS DISTINCT FROM r.orden THEN
            o := NULL;
            actual := r.orden;
        END IF;
        CALL comprar(r.cuenta_id, r.oferta_precio_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

CREATE TEMP TABLE plan_movimiento (movimiento integer, orden integer, partido_venta_id integer, boleto integer,
    tipo tipo_movimiento, destino integer, monto numeric(10,2), fecha timestamp, respuesta estado_movimiento);

INSERT INTO plan_movimiento (movimiento, orden, partido_venta_id, boleto, tipo, destino, monto, fecha, respuesta) VALUES
    (1, 38, 66, 1, 'transferencia', 398, 0, '2026-01-09 10:32:14', 'aceptada'),
    (2, 38, 66, 2, 'transferencia', 155, 0, '2026-01-14 10:32:14', 'rechazada'),
    (3, 52, 17, 1, 'transferencia', 261, 0, '2026-01-30 20:03:10', 'pendiente'),
    (4, 81, 104, 1, 'reventa', 1816, 5200, '2026-05-07 13:05:16', 'aceptada'),
    (5, 81, 104, 2, 'reventa', 272, 6000, '2026-05-02 13:05:16', 'rechazada'),
    (6, 81, 104, 2, 'transferencia', 148, 0, '2026-05-07 13:05:16', 'aceptada'),
    (7, 25, 53, 1, 'reventa', 1347, 900, '2025-11-29 10:29:14', 'aceptada'),
    (8, 25, 53, 1, 'reventa', 139, 1400, '2026-01-08 10:29:14', 'aceptada'),
    (9, 10, 28, 1, 'reventa', 1976, 750, '2025-11-17 02:17:23', 'aceptada'),
    (10, 47, 45, 2, 'transferencia', 950, 0, '2026-01-08 02:09:41', 'aceptada'),
    (11, 47, 45, 2, 'reventa', 1513, 380, '2026-01-16 02:09:41', 'pendiente');

DO $$
DECLARE
    r  record;
    b  integer;
    m  integer;
BEGIN
    FOR r IN SELECT * FROM plan_movimiento ORDER BY movimiento LOOP
        SELECT x.boleto_id INTO b
        FROM (SELECT bo.boleto_id
              FROM boleto bo
              JOIN detalle_orden d ON d.detalle_orden_id = bo.detalle_orden_id
              JOIN asiento a ON a.asiento_id = bo.asiento_id
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              WHERE d.orden_id = r.orden AND bc.partido_venta_id = r.partido_venta_id
              ORDER BY bo.boleto_id
              OFFSET r.boleto - 1 LIMIT 1) x;
        IF b IS NULL THEN
            RAISE EXCEPTION 'La orden % no tiene el boleto % del partido %', r.orden, r.boleto, r.partido_venta_id;
        END IF;
        m := NULL;
        IF r.tipo = 'transferencia' THEN
            CALL transferir(b, r.destino, r.fecha, m);
        ELSE
            CALL revender(b, r.destino, r.monto, r.fecha, m);
        END IF;
        IF r.respuesta <> 'pendiente' THEN
            CALL responder_movimiento(m, r.respuesta = 'aceptada');
        END IF;
    END LOOP;
END;
$$;

DROP TABLE plan_movimiento;
