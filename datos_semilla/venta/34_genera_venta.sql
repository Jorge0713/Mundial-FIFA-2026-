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
        CALL comprar(r.cuenta_id, r.precio_producto_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

SET max_parallel_workers_per_gather = 0;
SELECT setseed(0.026);

CREATE TEMP TABLE elegido AS
SELECT boleto_id, r FROM (SELECT boleto_id, random() AS r FROM boleto ORDER BY boleto_id) x
WHERE r < 0.08;

CREATE TEMP TABLE plan_movimiento AS
SELECT x.boleto_id,
       CASE WHEN x.r < 0.05 THEN 'transferencia' ELSE 'reventa' END::tipo_movimiento AS tipo,
       x.compra, x.inicio, x.precio, x.comprador,
       random() AS a1, random() AS a2, random() AS a3, random() AS a4,
       random() AS b1, random() AS b2, random() AS b3, random() AS b4, random() AS b5
FROM (
    SELECT e.boleto_id, e.r, o.fecha_hora AS compra, pv.fecha + p.hora_inicio AS inicio, o.cuenta_id AS comprador,
           d.precio_unitario / (SELECT count(*) FROM oferta_boleto_partido lpp WHERE lpp.precio_producto_id = d.precio_producto_id) AS precio
    FROM elegido e
    JOIN boleto b ON b.boleto_id = e.boleto_id
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN orden o ON o.orden_id = d.orden_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
    JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
    WHERE NOT EXISTS (SELECT 1 FROM hospitalidad h WHERE h.precio_producto_id = d.precio_producto_id)
    ORDER BY e.boleto_id
) x;

ALTER TABLE plan_movimiento ADD COLUMN destino integer, ADD COLUMN fecha timestamp, ADD COLUMN monto numeric(10,2),
    ADD COLUMN estado estado_movimiento, ADD COLUMN segundo boolean, ADD COLUMN destino2 integer,
    ADD COLUMN fecha2 timestamp, ADD COLUMN monto2 numeric(10,2), ADD COLUMN estado2 estado_movimiento;

UPDATE plan_movimiento SET
    destino = 1 + floor(a1 * 2000)::integer,
    fecha = date_trunc('second', compra + (inicio - compra) * (0.05 + 0.6 * a2)),
    monto = CASE WHEN tipo = 'reventa' THEN round(precio * (0.8 + 2.2 * a3::numeric), 2) ELSE 0 END,
    estado = CASE WHEN a4 < 0.85 THEN 'aceptada' WHEN a4 < 0.95 THEN 'rechazada' ELSE 'pendiente' END::estado_movimiento,
    segundo = b1 < 0.2,
    destino2 = 1 + floor(b2 * 2000)::integer,
    monto2 = round(precio * (0.8 + 2.2 * b3::numeric), 2),
    estado2 = CASE WHEN b4 < 0.85 THEN 'aceptada' WHEN b4 < 0.95 THEN 'rechazada' ELSE 'pendiente' END::estado_movimiento;
UPDATE plan_movimiento SET destino = destino % 2000 + 1 WHERE destino = comprador;
UPDATE plan_movimiento SET destino2 = destino2 % 2000 + 1 WHERE destino2 = destino;
UPDATE plan_movimiento SET destino2 = destino2 % 2000 + 1 WHERE destino2 = destino;
UPDATE plan_movimiento SET fecha2 = date_trunc('second', fecha + (inicio - fecha) * (0.1 + 0.8 * b5)) + interval '1 second';

DO $$
DECLARE
    r  record;
    m  integer;
BEGIN
    FOR r IN SELECT * FROM plan_movimiento ORDER BY boleto_id LOOP
        IF r.tipo = 'transferencia' THEN
            CALL transferir(r.boleto_id, r.destino, r.fecha, m);
        ELSE
            CALL revender(r.boleto_id, r.destino, r.monto, r.fecha, m);
        END IF;
        IF r.estado <> 'pendiente' THEN
            CALL responder_movimiento(m, r.estado = 'aceptada');
        END IF;
        IF r.segundo AND r.estado = 'aceptada' THEN
            CALL revender(r.boleto_id, r.destino2, r.monto2, r.fecha2, m);
            IF r.estado2 <> 'pendiente' THEN
                CALL responder_movimiento(m, r.estado2 = 'aceptada');
            END IF;
        END IF;
    END LOOP;
END;
$$;

DROP TABLE elegido;
DROP TABLE plan_movimiento;
RESET max_parallel_workers_per_gather;
