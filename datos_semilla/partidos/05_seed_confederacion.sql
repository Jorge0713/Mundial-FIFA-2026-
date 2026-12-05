INSERT INTO confederacion (confederacion_id, nombre, codigo) VALUES
    (1, 'Confederación Asiática de Fútbol', 'AFC'),
    (2, 'Confederación Africana de Fútbol', 'CAF'),
    (3, 'Confederación de Fútbol de Norteamérica, Centroamérica y el Caribe', 'CONCACAF'),
    (4, 'Confederación Sudamericana de Fútbol', 'CONMEBOL'),
    (5, 'Confederación de Fútbol de Oceanía', 'OFC'),
    (6, 'Confederación Europea de Fútbol', 'UEFA');

SELECT setval(pg_get_serial_sequence('confederacion', 'confederacion_id'), (SELECT MAX(confederacion_id) FROM confederacion));
