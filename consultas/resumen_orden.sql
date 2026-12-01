WITH linea AS (
    SELECT o.folio, o.fecha_hora, o.metodo_pago,
           c.nombre || ' ' || c.apellido AS comprador,
           d.detalle_orden_id, d.cantidad, d.precio_unitario,
           cp.partido_venta_id, cat.nombre AS categoria, fv.nombre AS fase,
           coalesce(pq.nombre, CASE WHEN cat.hospitalidad THEN 'Hospitalidad de un partido' ELSE 'Boleto de un partido' END) AS producto
    FROM orden o
    JOIN cuenta c ON c.cuenta_id = o.cuenta_id
    JOIN detalle_orden d ON d.orden_id = o.orden_id
    JOIN precio_partido pr ON pr.precio_partido_id = d.precio_partido_id
    JOIN fase_venta fv ON fv.fase_venta_id = pr.fase_venta_id
    JOIN categoria_partido cp ON cp.categoria_partido_id = pr.categoria_partido_id
    JOIN categoria cat ON cat.categoria_id = cp.categoria_id
    LEFT JOIN detalle_paquete dp ON dp.detalle_orden_id = d.detalle_orden_id
    LEFT JOIN paquete pq ON pq.paquete_id = dp.paquete_id
    WHERE o.folio = 'FWC26-00000025'
)
SELECT l.folio, l.fecha_hora, l.comprador, l.metodo_pago,
       'M' || pv.partido_venta_id AS partido, pv.fecha, e.nombre_fifa AS estadio,
       coalesce(sl.nombre, 'Por definir') || ' vs ' || coalesce(sv.nombre, 'Por definir') AS encuentro,
       l.producto, l.categoria, l.fase,
       l.cantidad AS boletos,
       l.precio_unitario AS precio_por_boleto,
       l.cantidad * l.precio_unitario AS subtotal,
       sum(l.cantidad * l.precio_unitario) OVER () AS total_orden,
       (SELECT string_agg('Bloque ' || bc.nombre || ' fila ' || a.fila || ' asiento ' || a.numero, ', ' ORDER BY bc.nombre, a.fila, a.numero)
        FROM boleto b
        JOIN asiento a ON a.asiento_id = b.asiento_id
        JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
        WHERE b.detalle_orden_id = l.detalle_orden_id) AS asientos
FROM linea l
JOIN partido_venta pv ON pv.partido_venta_id = l.partido_venta_id
JOIN estadio e ON e.estadio_id = pv.estadio_id
LEFT JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
LEFT JOIN seleccion sl ON sl.seleccion_id = p.local_id
LEFT JOIN seleccion sv ON sv.seleccion_id = p.visitante_id
ORDER BY pv.fecha, pv.partido_venta_id, l.detalle_orden_id;
