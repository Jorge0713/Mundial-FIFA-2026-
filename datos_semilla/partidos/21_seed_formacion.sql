INSERT INTO formacion (formacion_id, nombre) VALUES
    (1, '3-4-1-2'),
    (2, '3-4-3'),
    (3, '3-5-2'),
    (4, '4-1-2-3'),
    (5, '4-1-3-2'),
    (6, '4-1-4-1'),
    (7, '4-2-1-3'),
    (8, '4-2-3-1'),
    (9, '4-3-3'),
    (10, '4-4-2'),
    (11, '5-2-3'),
    (12, '5-3-2'),
    (13, '5-4-1');

SELECT setval(pg_get_serial_sequence('formacion', 'formacion_id'), (SELECT MAX(formacion_id) FROM formacion));
