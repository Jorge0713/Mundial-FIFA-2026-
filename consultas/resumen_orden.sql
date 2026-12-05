SELECT o.folio,
       o.fecha_hora,
       o.estado,
       c.nombre || ' ' || c.apellido AS comprador,
       mp.nombre || ' ' || mp.emisor AS pago,
       t.numero_operacion,
       'M' || pv.partido_venta_id AS partido,
       pv.fecha,
       e.nombre_fifa AS estadio,
       coalesce(sl.nombre, 'Por definir') || ' vs ' || coalesce(sv.nombre, 'Por definir') AS encuentro,
       tb.nombre AS tipo_boleto,
       cat.nombre AS categoria,
       count(*) AS boletos,
       cp.precio_unitario AS precio_por_boleto,
       count(*) * cp.precio_unitario AS subtotal,
       sum(count(*) * cp.precio_unitario) OVER () AS total_orden,
       string_agg('Bloque ' || bc.nombre || ' (' || bc.ingreso || ') fila ' || a.fila || ' asiento ' || a.numero, ', ' ORDER BY bc.nombre, a.fila, a.numero) AS asientos
FROM orden o
JOIN cuenta c ON c.cuenta_id = o.cuenta_id
JOIN detalle_orden d ON d.orden_id = o.orden_id
JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
JOIN asiento a ON a.asiento_id = d.asiento_id
JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
JOIN categoria cat ON cat.categoria_id = cp.categoria_id
JOIN partido_venta pv ON pv.partido_venta_id = dc.partido_venta_id
JOIN estadio e ON e.estadio_id = pv.estadio_id
LEFT JOIN transaccion t ON t.orden_id = o.orden_id AND t.estado = 'aprobada'
LEFT JOIN metodo_pago mp ON mp.metodo_pago_id = t.metodo_pago_id
LEFT JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
LEFT JOIN seleccion sl ON sl.seleccion_id = p.local_id
LEFT JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
WHERE o.folio = (SELECT o2.folio FROM orden o2 JOIN detalle_orden d2 ON d2.orden_id = o2.orden_id JOIN catalogo_precio cp2 ON cp2.catalogo_precio_id = d2.catalogo_precio_id JOIN detalle_catalogo dc2 ON dc2.detalle_catalogo_id = cp2.detalle_catalogo_id JOIN partido p2 ON p2.partido_venta_id = dc2.partido_venta_id JOIN seleccion s2 ON s2.seleccion_id IN (p2.local_id, p2.visitante_id) WHERE s2.codigo = 'MEX' AND o2.estado = 'pagada' GROUP BY o2.folio HAVING count(DISTINCT dc2.partido_venta_id) = 3 LIMIT 1)
GROUP BY o.folio, o.fecha_hora, o.estado, c.nombre, c.apellido, mp.nombre, mp.emisor, t.numero_operacion,
         tb.nombre, cp.precio_unitario, d.catalogo_precio_id,
         pv.partido_venta_id, pv.fecha, e.nombre_fifa, sl.nombre, sv.nombre, cat.nombre
ORDER BY pv.fecha, pv.partido_venta_id;
