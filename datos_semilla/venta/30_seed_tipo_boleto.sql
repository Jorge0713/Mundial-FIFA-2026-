INSERT INTO tipo_boleto (tipo_boleto_id, nombre) VALUES
    (1, 'Individual'),
    (2, 'Boleto de estadio'),
    (3, 'Boleto de equipo'),
    (4, 'Single Match'),
    (5, 'Venue Series'),
    (6, 'Follow My Team');

SELECT setval(pg_get_serial_sequence('tipo_boleto', 'tipo_boleto_id'), (SELECT MAX(tipo_boleto_id) FROM tipo_boleto));
