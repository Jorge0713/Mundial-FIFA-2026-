SELECT c.cuenta_id, c.nombre || ' ' || c.apellido AS comprador,
       count(DISTINCT o.orden_id) AS ordenes,
       count(DISTINCT cp.partido_venta_id) AS partidos,
       sum(d.cantidad) AS boletos
FROM cuenta c
JOIN orden o ON o.cuenta_id = c.cuenta_id
JOIN detalle_orden d ON d.orden_id = o.orden_id
JOIN precio_partido pr ON pr.precio_partido_id = d.precio_partido_id
JOIN categoria_partido cp ON cp.categoria_partido_id = pr.categoria_partido_id
GROUP BY c.cuenta_id, c.nombre, c.apellido
HAVING count(DISTINCT cp.partido_venta_id) >= 2
ORDER BY partidos DESC, boletos DESC;
