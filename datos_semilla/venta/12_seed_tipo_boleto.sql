INSERT INTO tipo_boleto (tipo_boleto_id, nombre) VALUES
    (1, 'individual'),
    (2, 'estadio'),
    (3, 'equipo'),
    (4, 'serie de sede'),
    (5, 'serie multipartido'),
    (6, 'camino a la final');

SELECT setval(pg_get_serial_sequence('tipo_boleto', 'tipo_boleto_id'), (SELECT MAX(tipo_boleto_id) FROM tipo_boleto));
