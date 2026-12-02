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
        CALL comprar(r.cuenta_id, r.paquete_id, r.oferta_boleto_id, r.cantidad, r.fecha_hora, r.metodo_pago, r.numero_operacion, o);
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

CREATE TEMP TABLE plan_movimiento (movimiento integer, orden integer, partido_venta_id integer, boleto integer,
    tipo tipo_movimiento, destino integer, monto numeric(10,2), fecha timestamp, respuesta estado_movimiento);

INSERT INTO plan_movimiento (movimiento, orden, partido_venta_id, boleto, tipo, destino, monto, fecha, respuesta) VALUES
    (1, 110, 66, 1, 'transferencia', 533, 0, '2026-01-09 10:32:14', 'aceptada'),
    (2, 110, 66, 2, 'transferencia', 1761, 0, '2026-01-14 10:32:14', 'rechazada'),
    (3, 147, 17, 1, 'transferencia', 539, 0, '2026-01-30 20:03:10', 'pendiente'),
    (4, 206, 104, 1, 'reventa', 881, 5200, '2026-05-07 13:05:16', 'aceptada'),
    (5, 206, 104, 2, 'reventa', 790, 6000, '2026-05-02 13:05:16', 'rechazada'),
    (6, 206, 104, 2, 'transferencia', 442, 0, '2026-05-07 13:05:16', 'aceptada'),
    (7, 74, 53, 1, 'reventa', 660, 900, '2025-11-29 10:29:14', 'aceptada'),
    (8, 74, 53, 1, 'reventa', 1698, 1400, '2026-01-08 10:29:14', 'aceptada'),
    (9, 37, 28, 1, 'reventa', 612, 750, '2025-11-17 02:17:23', 'aceptada'),
    (10, 128, 45, 2, 'transferencia', 898, 0, '2026-01-08 02:09:41', 'aceptada'),
    (11, 128, 45, 2, 'reventa', 251, 380, '2026-01-16 02:09:41', 'pendiente');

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
