SET synchronous_commit = off;
SET maintenance_work_mem = '1GB';
SET work_mem = '256MB';

BEGIN;

SET LOCAL session_replication_role = replica;

CREATE TEMP TABLE quitado AS
SELECT 1 AS paso, format('ALTER TABLE %s DROP CONSTRAINT %I', c.conrelid::regclass, c.conname) AS quitar,
       format('ALTER TABLE %s ADD CONSTRAINT %I %s', c.conrelid::regclass, c.conname, pg_get_constraintdef(c.oid)) AS crear
FROM pg_constraint c
WHERE c.conrelid::regclass::text IN ('orden', 'detalle_orden', 'transaccion', 'boleto', 'asiento') AND c.contype = 'f'
UNION ALL
SELECT 2, format('ALTER TABLE %s DROP CONSTRAINT %I', c.conrelid::regclass, c.conname),
       format('ALTER TABLE %s ADD CONSTRAINT %I %s', c.conrelid::regclass, c.conname, pg_get_constraintdef(c.oid))
FROM pg_constraint c
WHERE c.conrelid::regclass::text IN ('orden', 'detalle_orden', 'transaccion', 'boleto', 'asiento') AND c.contype = 'u'
UNION ALL
SELECT 3, format('DROP INDEX %s', i.indexrelid::regclass), pg_get_indexdef(i.indexrelid)
FROM pg_index i
WHERE i.indrelid::regclass::text IN ('orden', 'detalle_orden', 'transaccion', 'boleto', 'asiento')
  AND NOT i.indisprimary
  AND NOT EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conindid = i.indexrelid AND c.conrelid = i.indrelid);

DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT quitar FROM quitado ORDER BY paso LOOP
        EXECUTE r.quitar;
    END LOOP;
END;
$$;

CREATE TEMP TABLE base AS
SELECT (SELECT coalesce(max(orden_id), 0) FROM orden) AS orden_id,
       (SELECT coalesce(max(boleto_id), 0) FROM boleto) AS boleto_id,
       (SELECT coalesce(max(detalle_orden_id), 0) FROM detalle_orden) AS detalle_orden_id;

CREATE TEMP TABLE libre AS
SELECT s.asiento_id, s.partido_id, s.categoria_id,
       row_number() OVER (PARTITION BY s.partido_id, s.categoria_id ORDER BY hashtext(s.bloque_categoria_id || ':' || s.tramo), s.bloque_categoria_id, s.tramo, s.asiento_id) AS rk,
       count(*) OVER (PARTITION BY s.partido_id, s.categoria_id) AS n
FROM (SELECT a.asiento_id, a.bloque_categoria_id, bc.partido_id, bc.categoria_id,
             (row_number() OVER (PARTITION BY a.bloque_categoria_id ORDER BY a.asiento_id) - 1) / 8 AS tramo
      FROM asiento a
      JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
      WHERE a.estado = 'disponible'
        AND NOT EXISTS (SELECT 1 FROM detalle_orden d WHERE d.asiento_id = a.asiento_id)) s;

CREATE INDEX ON libre (partido_id, categoria_id, rk);
ANALYZE libre;

CREATE TEMP TABLE linea_rango AS
SELECT l.*, o.estado = 'pagada' AS viva, o.fecha_hora,
       sum(l.cantidad) OVER (PARTITION BY l.partido_id, l.categoria_id, o.estado = 'pagada' ORDER BY o.fecha_hora, l.orden, l.linea) - l.cantidad AS desde
FROM plan_linea l
JOIN plan_orden o ON o.orden = l.orden;

CREATE TEMP TABLE asiento_vivo AS
SELECT l.orden, l.linea, g.k, x.asiento_id, x.partido_id, x.categoria_id, x.rk, l.fecha_hora
FROM linea_rango l
CROSS JOIN LATERAL generate_series(1, l.cantidad) AS g(k)
JOIN libre x ON x.partido_id = l.partido_id AND x.categoria_id = l.categoria_id AND x.rk = l.desde + g.k
WHERE l.viva;

CREATE INDEX ON asiento_vivo (partido_id, categoria_id, rk);
CREATE INDEX ON asiento_vivo (asiento_id);
ANALYZE asiento_vivo;

CREATE TEMP TABLE vendido_pc AS
SELECT partido_id, categoria_id, count(*) AS nv
FROM asiento_vivo
GROUP BY partido_id, categoria_id;

CREATE TEMP TABLE linea_muerta AS
SELECT l.*, coalesce(v.nv, 0) AS nv,
       (l.orden % 10 < 7
        AND l.desde + l.cantidad <= coalesce(v.nv, 0)
        AND (SELECT a.fecha_hora FROM asiento_vivo a
             WHERE a.partido_id = l.partido_id AND a.categoria_id = l.categoria_id
               AND a.rk = v.nv - l.desde - l.cantidad + 1) > l.fecha_hora + interval '1 hour') IS TRUE AS reusa
FROM linea_rango l
LEFT JOIN vendido_pc v ON v.partido_id = l.partido_id AND v.categoria_id = l.categoria_id
WHERE NOT l.viva;

ANALYZE linea_muerta;

CREATE TEMP TABLE asiento_linea AS
SELECT orden, linea, k, asiento_id, true AS viva
FROM asiento_vivo
UNION ALL
SELECT l.orden, l.linea, g.k, x.asiento_id, false
FROM linea_muerta l
CROSS JOIN LATERAL generate_series(1, l.cantidad) AS g(k)
JOIN libre x ON x.partido_id = l.partido_id AND x.categoria_id = l.categoria_id AND x.rk = l.nv - l.desde - g.k + 1
WHERE l.reusa
UNION ALL
SELECT r.orden, r.linea, g.k, x.asiento_id, false
FROM (SELECT l.*, sum(l.cantidad) OVER (PARTITION BY l.partido_id, l.categoria_id ORDER BY l.fecha_hora, l.orden, l.linea) - l.cantidad AS desde_libre
      FROM linea_muerta l
      WHERE NOT l.reusa) r
CROSS JOIN LATERAL generate_series(1, r.cantidad) AS g(k)
JOIN libre x ON x.partido_id = r.partido_id AND x.categoria_id = r.categoria_id AND x.rk = x.n - r.desde_libre - g.k + 1;

CREATE INDEX ON asiento_linea (asiento_id);
ANALYZE asiento_linea;

DO $$
BEGIN
    IF (SELECT count(*) FROM asiento_linea) <> (SELECT sum(cantidad) FROM plan_linea) THEN
        RAISE EXCEPTION 'No alcanzan los asientos disponibles: % de % boletos', (SELECT count(*) FROM asiento_linea), (SELECT sum(cantidad) FROM plan_linea);
    END IF;
    IF EXISTS (SELECT 1 FROM asiento_linea GROUP BY asiento_id, viva HAVING count(*) > 1) THEN
        RAISE EXCEPTION 'Un asiento quedó en dos líneas vivas o en dos líneas muertas del relleno';
    END IF;
    IF EXISTS (SELECT 1 FROM linea_muerta l
               CROSS JOIN LATERAL generate_series(1, l.cantidad) AS g(k)
               JOIN asiento_vivo a ON a.partido_id = l.partido_id AND a.categoria_id = l.categoria_id AND a.rk = l.nv - l.desde - g.k + 1
               WHERE l.reusa AND a.fecha_hora <= l.fecha_hora + interval '1 hour') THEN
        RAISE EXCEPTION 'Un asiento liberado se volvió a vender antes de cerrarse la orden que lo tenía';
    END IF;
    IF EXISTS (SELECT 1 FROM asiento_linea m JOIN asiento_vivo a ON a.asiento_id = m.asiento_id
               JOIN linea_muerta l ON l.orden = m.orden AND l.linea = m.linea
               WHERE NOT m.viva AND NOT l.reusa) THEN
        RAISE EXCEPTION 'Una orden muerta del margen libre tomó un asiento vendido';
    END IF;
END;
$$;

INSERT INTO orden (orden_id, cuenta_id, fecha_hora, folio, estado)
SELECT b.orden_id + o.orden, o.cuenta_id, o.fecha_hora, 'FWC26-' || lpad((b.orden_id + o.orden)::text, 8, '0'), o.estado
FROM plan_orden o
CROSS JOIN base b
ORDER BY o.orden;

INSERT INTO detalle_orden (detalle_orden_id, orden_id, catalogo_precio_id, asiento_id, precio)
SELECT b.detalle_orden_id + row_number() OVER (ORDER BY x.orden, x.linea, x.k), b.orden_id + x.orden, cp.catalogo_precio_id, x.asiento_id, cp.precio_base
FROM asiento_linea x
JOIN plan_linea l ON l.orden = x.orden AND l.linea = x.linea
JOIN detalle_catalogo dc ON dc.tipo_boleto_id = l.tipo_boleto_id AND dc.partido_id = l.partido_id
JOIN catalogo_precio cp ON cp.detalle_catalogo_id = dc.detalle_catalogo_id AND cp.categoria_id = l.categoria_id AND cp.fase_venta_id = l.fase_venta_id
CROSS JOIN base b;

DO $$
BEGIN
    IF (SELECT count(*) FROM detalle_orden WHERE orden_id > (SELECT orden_id FROM base)) <> (SELECT count(*) FROM asiento_linea) THEN
        RAISE EXCEPTION 'Hay líneas del plan sin precio en el catálogo';
    END IF;
END;
$$;

CREATE TEMP TABLE total_orden AS
SELECT d.orden_id, sum(d.precio) AS total
FROM detalle_orden d
WHERE d.orden_id > (SELECT orden_id FROM base)
GROUP BY d.orden_id;

INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado, terminacion)
SELECT b.orden_id + p.orden, p.metodo_pago_id, p.fecha_hora, p.numero_operacion, t.total, p.paso::estado_transaccion, p.terminacion
FROM plan_pago p
CROSS JOIN base b
JOIN total_orden t ON t.orden_id = b.orden_id + p.orden
ORDER BY p.fecha_hora, p.orden, p.intento;

INSERT INTO boleto (boleto_id, asiento_id, transaccion_id, folio)
SELECT x.boleto_id, x.asiento_id, x.transaccion_id, 'BOL26-' || lpad(x.boleto_id::text, 8, '0')
FROM (SELECT b.boleto_id + row_number() OVER (ORDER BY d.detalle_orden_id) AS boleto_id, d.asiento_id, t.transaccion_id
      FROM detalle_orden d
      CROSS JOIN base b
      JOIN orden o ON o.orden_id = d.orden_id AND o.estado = 'pagada'
      JOIN transaccion t ON t.orden_id = d.orden_id AND t.estado = 'aprobada'
      WHERE d.orden_id > b.orden_id) x;

UPDATE asiento a
SET estado = 'ocupado'
FROM boleto bo
WHERE bo.asiento_id = a.asiento_id AND bo.boleto_id > (SELECT boleto_id FROM base);

DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT crear FROM quitado ORDER BY paso DESC LOOP
        EXECUTE r.crear;
    END LOOP;
END;
$$;

SELECT setval(pg_get_serial_sequence('orden', 'orden_id'), (SELECT max(orden_id) FROM orden));
SELECT setval(pg_get_serial_sequence('detalle_orden', 'detalle_orden_id'), (SELECT max(detalle_orden_id) FROM detalle_orden));
SELECT setval(pg_get_serial_sequence('transaccion', 'transaccion_id'), (SELECT max(transaccion_id) FROM transaccion));
SELECT setval(pg_get_serial_sequence('boleto', 'boleto_id'), (SELECT max(boleto_id) FROM boleto));

DROP TABLE quitado, base, libre, linea_rango, asiento_vivo, vendido_pc, linea_muerta, asiento_linea, total_orden, plan_orden, plan_linea, plan_pago;

COMMIT;

VACUUM ANALYZE asiento;
VACUUM ANALYZE orden;
VACUUM ANALYZE detalle_orden;
VACUUM ANALYZE transaccion;
VACUUM ANALYZE boleto;
