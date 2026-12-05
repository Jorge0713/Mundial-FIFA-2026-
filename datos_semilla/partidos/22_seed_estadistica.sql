INSERT INTO estadistica (estadistica_id, nombre) VALUES
    (1, 'Posesión'),
    (2, 'Remates a puerta'),
    (3, 'Pases'),
    (4, 'Pases completados'),
    (5, 'Centros'),
    (6, 'Centros completados'),
    (7, 'Faltas recibidas'),
    (8, 'Pérdidas provocadas');

SELECT setval(pg_get_serial_sequence('estadistica', 'estadistica_id'), (SELECT MAX(estadistica_id) FROM estadistica));
