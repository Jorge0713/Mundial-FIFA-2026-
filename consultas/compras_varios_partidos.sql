SELECT c.cuenta_id, c.nombre || ' ' || c.apellido AS comprador,
       count(DISTINCT o.orden_id) AS ordenes,
       count(DISTINCT bc.partido_id) AS partidos,
       count(DISTINCT p.estadio_id) AS sedes,
       count(*) AS boletos
FROM cuenta c
JOIN orden o ON o.cuenta_id = c.cuenta_id
JOIN transaccion t ON t.orden_id = o.orden_id
JOIN boleto b ON b.transaccion_id = t.transaccion_id
JOIN asiento a ON a.asiento_id = b.asiento_id
JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
JOIN partido p ON p.partido_id = bc.partido_id
GROUP BY c.cuenta_id, c.nombre, c.apellido
HAVING count(DISTINCT bc.partido_id) >= 2
ORDER BY partidos DESC, boletos DESC;
