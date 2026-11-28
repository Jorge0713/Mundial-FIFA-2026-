INSERT INTO ciudad_sede (ciudad_sede_id, nombre, anfitrion_id) VALUES
    (1, 'Área de la Bahía de San Francisco', 2),
    (2, 'Atlanta', 2),
    (3, 'Boston', 2),
    (4, 'Ciudad de México', 3),
    (5, 'Dallas', 2),
    (6, 'Filadelfia', 2),
    (7, 'Guadalajara', 3),
    (8, 'Houston', 2),
    (9, 'Kansas City', 2),
    (10, 'Los Ángeles', 2),
    (11, 'Miami', 2),
    (12, 'Monterrey', 3),
    (13, 'Nueva Jersey', 2),
    (14, 'Seattle', 2),
    (15, 'Toronto', 1),
    (16, 'Vancouver', 1);

SELECT setval(pg_get_serial_sequence('ciudad_sede', 'ciudad_sede_id'), (SELECT MAX(ciudad_sede_id) FROM ciudad_sede));
