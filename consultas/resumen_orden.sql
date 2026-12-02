SELECT o.folio,
       o.fecha_hora,
       c.nombre || ' ' || c.apellido AS comprador,
       o.metodo_pago,
       o.numero_operacion,
       'M' || pv.partido_venta_id AS partido,
       pv.fecha,
       e.nombre_fifa AS estadio,
       coalesce(sl.nombre, 'Por definir') || ' vs ' || coalesce(sv.nombre, 'Por definir') AS encuentro,
       pq.nombre AS paquete,
       tb.nombre AS tipo_boleto,
       cat.nombre AS categoria,
       count(*) AS boletos,
       ob.precio AS precio_por_boleto,
       count(*) * ob.precio AS subtotal,
       sum(count(*) * ob.precio) OVER () AS total_orden,
       string_agg('Bloque ' || bc.nombre || ' fila ' || a.fila || ' asiento ' || a.numero, ', ' ORDER BY bc.nombre, a.fila, a.numero) AS asientos
FROM orden o
JOIN cuenta c ON c.cuenta_id = o.cuenta_id
JOIN detalle_orden d ON d.orden_id = o.orden_id
JOIN paquete pq ON pq.paquete_id = d.paquete_id
JOIN tipo_boleto tb ON tb.tipo_boleto_id = pq.tipo_boleto_id
JOIN oferta_boleto ob ON ob.oferta_boleto_id = d.oferta_boleto_id
JOIN boleto b ON b.detalle_orden_id = d.detalle_orden_id
JOIN asiento a ON a.asiento_id = b.asiento_id
JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
JOIN categoria cat ON cat.categoria_id = bc.categoria_id
JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
JOIN estadio e ON e.estadio_id = pv.estadio_id
LEFT JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
LEFT JOIN seleccion sl ON sl.seleccion_id = p.local_id
LEFT JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
WHERE o.folio = 'FWC26-00000074'
GROUP BY o.folio, o.fecha_hora, c.nombre, c.apellido, o.metodo_pago, o.numero_operacion,
         d.detalle_orden_id, pq.nombre, tb.nombre, ob.precio,
         pv.partido_venta_id, pv.fecha, e.nombre_fifa, sl.nombre, sv.nombre, cat.nombre
ORDER BY pv.fecha, pv.partido_venta_id, d.detalle_orden_id;
