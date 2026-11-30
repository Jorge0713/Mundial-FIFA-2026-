INSERT INTO anfitrion (anfitrion_id, pais_id) VALUES
    (1, 14),
    (2, 24),
    (3, 48);

SELECT setval(pg_get_serial_sequence('anfitrion', 'anfitrion_id'), (SELECT MAX(anfitrion_id) FROM anfitrion));
