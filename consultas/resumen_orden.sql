WITH linea AS (
    SELECT o.orden_id, o.folio, o.fecha_hora, o.metodo_pago,
           c.nombre || ' ' || c.apellido AS comprador,
           d.detalle_orden_id, d.cantidad, d.precio_unitario,
           coalesce(h.nombre, initcap(replace(lp.tipo_boleto::text, '_', ' '))) AS producto,
           (SELECT count(*) FROM (SELECT partido_venta_id FROM oferta_boleto_partido x WHERE x.precio_producto_id = d.precio_producto_id
                                  UNION ALL
                                  SELECT partido_venta_id FROM hospitalidad_partido x WHERE x.precio_producto_id = d.precio_producto_id) n) AS partidos
    FROM orden o
    JOIN cuenta c ON c.cuenta_id = o.cuenta_id
    JOIN detalle_orden d ON d.orden_id = o.orden_id
    LEFT JOIN oferta_boleto lp ON lp.precio_producto_id = d.precio_producto_id
    LEFT JOIN hospitalidad h ON h.precio_producto_id = d.precio_producto_id
    WHERE o.folio = 'FWC26-00000912'
)
SELECT l.folio, l.fecha_hora, l.comprador, l.metodo_pago,
       'M' || pv.partido_venta_id AS partido, pv.fecha, e.nombre_fifa AS estadio,
       coalesce(sl.nombre, 'Por definir') || ' vs ' || coalesce(sv.nombre, 'Por definir') AS encuentro,
       l.producto, cat.nombre AS categoria,
       count(*) AS boletos,
       round(l.precio_unitario / l.partidos, 2) AS precio_por_boleto,
       round(count(*) * l.precio_unitario / l.partidos, 2) AS subtotal,
       sum(round(count(*) * l.precio_unitario / l.partidos, 2)) OVER () AS total_orden,
       string_agg('Bloque ' || bc.nombre || ' fila ' || a.fila || ' asiento ' || a.numero, ', ' ORDER BY bc.nombre, a.fila, a.numero) AS asientos
FROM linea l
JOIN boleto b ON b.detalle_orden_id = l.detalle_orden_id
JOIN asiento a ON a.asiento_id = b.asiento_id
JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
JOIN categoria cat ON cat.categoria_id = bc.categoria_id
JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
JOIN estadio e ON e.estadio_id = pv.estadio_id
LEFT JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
LEFT JOIN seleccion sl ON sl.seleccion_id = p.local_id
LEFT JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
GROUP BY l.folio, l.fecha_hora, l.comprador, l.metodo_pago, l.detalle_orden_id, l.producto, l.precio_unitario, l.partidos,
         pv.partido_venta_id, pv.fecha, e.nombre_fifa, sl.nombre, sv.nombre, cat.nombre
ORDER BY pv.fecha, pv.partido_venta_id;
