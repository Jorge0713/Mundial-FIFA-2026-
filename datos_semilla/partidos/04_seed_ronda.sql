INSERT INTO ronda (ronda_id, nombre) VALUES
    (1, 'Fase de grupos'),
    (2, 'Dieciseisavos de final'),
    (3, 'Octavos de final'),
    (4, 'Cuartos de final'),
    (5, 'Semifinales'),
    (6, 'Partido por el tercer lugar'),
    (7, 'Final');

SELECT setval(pg_get_serial_sequence('ronda', 'ronda_id'), (SELECT MAX(ronda_id) FROM ronda));
