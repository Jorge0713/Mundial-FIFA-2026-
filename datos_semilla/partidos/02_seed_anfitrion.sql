INSERT INTO anfitrion (anfitrion_id, pais_id) VALUES
    (1, 37),
    (2, 54),
    (3, 129);

SELECT setval(pg_get_serial_sequence('anfitrion', 'anfitrion_id'), (SELECT MAX(anfitrion_id) FROM anfitrion));
