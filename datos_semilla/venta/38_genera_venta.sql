CREATE TEMP TABLE mapa_orden (orden integer PRIMARY KEY, orden_id integer NOT NULL);

DO $$
DECLARE
    r  record;
    o  integer;
    t  integer;
BEGIN
    FOR r IN SELECT * FROM plan_venta ORDER BY plan_venta_id LOOP
        o := (SELECT orden_id FROM mapa_orden WHERE orden = r.orden);
        IF r.paso = 'comprar' THEN
            CALL comprar(r.cuenta_id, r.tipo_boleto_id, r.partido_id, r.categoria_id, r.fase_venta_id, r.cantidad, r.fecha_hora, o);
            INSERT INTO mapa_orden (orden, orden_id) VALUES (r.orden, o) ON CONFLICT (orden) DO NOTHING;
        ELSIF r.paso IN ('aprobada', 'rechazada') THEN
            t := NULL;
            CALL pagar(o, r.metodo_pago_id, r.fecha_hora, r.numero_operacion, r.terminacion, r.paso = 'aprobada', t);
        ELSE
            CALL liberar_orden(o, r.paso::estado_orden);
        END IF;
        IF r.plan_venta_id % 1000 = 0 THEN
            COMMIT;
        END IF;
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

CREATE TEMP TABLE plan_movimiento (movimiento integer, orden integer, partido_id integer, boleto integer,
    tipo tipo_movimiento, destino integer, monto numeric(10,2), fecha timestamp, respuesta estado_movimiento);

INSERT INTO plan_movimiento (movimiento, orden, partido_id, boleto, tipo, destino, monto, fecha, respuesta) VALUES
    (1, 19, 15, 1, 'transferencia', 1902392, 0, '2026-01-08 17:10:48', 'aceptada'),
    (2, 19, 15, 2, 'transferencia', 1695283, 0, '2026-01-13 17:10:48', 'rechazada'),
    (3, 30, 29, 1, 'transferencia', 345113, 0, '2026-05-12 05:51:41', 'pendiente'),
    (4, 31, 104, 1, 'reventa', 515698, 9500, '2026-05-16 05:04:47', 'aceptada'),
    (5, 31, 104, 2, 'reventa', 3162126, 11000, '2026-05-11 05:04:47', 'rechazada'),
    (6, 31, 104, 2, 'transferencia', 2703884, 0, '2026-05-16 05:04:47', 'aceptada'),
    (7, 13, 53, 1, 'reventa', 303420, 750, '2025-11-29 00:59:29', 'aceptada'),
    (8, 13, 53, 1, 'reventa', 1802539, 1100, '2026-01-08 00:59:29', 'aceptada'),
    (9, 15, 19, 1, 'reventa', 579225, 400, '2025-12-29 10:44:36', 'aceptada'),
    (10, 17, 22, 1, 'transferencia', 1615880, 0, '2025-12-29 16:18:29', 'aceptada'),
    (11, 17, 22, 1, 'reventa', 3173666, 380, '2026-01-06 16:18:29', 'pendiente');

DO $$
DECLARE
    r  record;
    b  integer;
    m  integer;
BEGIN
    FOR r IN SELECT pm.*, mo.orden_id FROM plan_movimiento pm JOIN mapa_orden mo ON mo.orden = pm.orden ORDER BY pm.movimiento LOOP
        SELECT x.boleto_id INTO b
        FROM (SELECT bo.boleto_id
              FROM boleto bo
              JOIN transaccion t ON t.transaccion_id = bo.transaccion_id
              JOIN asiento a ON a.asiento_id = bo.asiento_id
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              WHERE t.orden_id = r.orden_id AND bc.partido_id = r.partido_id
              ORDER BY bo.boleto_id
              OFFSET r.boleto - 1 LIMIT 1) x;
        IF b IS NULL THEN
            RAISE EXCEPTION 'La orden % no tiene el boleto % del partido %', r.orden, r.boleto, r.partido_id;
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
DROP TABLE mapa_orden;
