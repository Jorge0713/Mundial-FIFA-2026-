INSERT INTO asiento (asiento_id, bloque_id, fila, numero)
SELECT (b.bloque_id - 1) * 500 + (f.n - 1) * 25 + a.n, b.bloque_id, chr(64 + f.n), a.n
FROM bloque b
CROSS JOIN generate_series(1, 20) AS f(n)
CROSS JOIN generate_series(1, 25) AS a(n)
ORDER BY 1;

SELECT setval(pg_get_serial_sequence('asiento', 'asiento_id'), (SELECT MAX(asiento_id) FROM asiento));
