SELECT c.cuenta_id, c.nombre || ' ' || c.apellido AS comprador,
       count(DISTINCT o.orden_id) AS ordenes,
       count(DISTINCT d.partido_venta_id) AS partidos,
       count(DISTINCT pv.estadio_id) AS sedes,
       count(*) AS boletos
FROM cuenta c
JOIN orden o ON o.cuenta_id = c.cuenta_id
JOIN detalle_orden d ON d.orden_id = o.orden_id
JOIN boleto b ON b.detalle_orden_id = d.detalle_orden_id
JOIN partido_venta pv ON pv.partido_venta_id = d.partido_venta_id
GROUP BY c.cuenta_id, c.nombre, c.apellido
HAVING count(DISTINCT d.partido_venta_id) >= 2
ORDER BY partidos DESC, boletos DESC;
