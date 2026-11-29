INSERT INTO categoria (categoria_id, nombre, descripcion) VALUES
    (1, 'Categoría 1', 'Los boletos más caros, en las zonas preferentes de la grada inferior.'),
    (2, 'Categoría 1 Delantera', 'Primeras filas de la categoría 1 (Front Category 1), las más cercanas al campo.'),
    (3, 'Categoría 2', 'Fuera de la categoría 1, en grada inferior y superior.'),
    (4, 'Categoría 2 Delantera', 'Primeras filas de la categoría 2 (Front Category 2).'),
    (5, 'Categoría 3', 'Fuera de las categorías 1 y 2, generalmente en grada superior.'),
    (6, 'Categoría 3 Delantera', 'Primeras filas de la categoría 3 (Front Category 3).'),
    (7, 'Categoría 4', 'La más económica, fuera de las categorías 1 a 3, en grada superior.'),
    (8, 'Accesibilidad', 'Zona para personas con discapacidad y movilidad reducida.'),
    (9, 'Aficionados sección referente', 'Boleto de aficionado de selección, la zona más cercana al campo.'),
    (10, 'Aficionados sección estándar', 'Boleto de aficionado de selección, detrás de la sección referente.'),
    (11, 'Aficionados sección económica', 'Boleto de aficionado de selección, detrás de la sección estándar.'),
    (12, 'Aficionados grada básica', 'Boleto de aficionado asignado directamente por cada federación.'),
    (13, 'Hospitalidad', 'Suites y palcos de los paquetes de hospitalidad; en los mapas de la FIFA son las zonas sin color de categoría.');

SELECT setval(pg_get_serial_sequence('categoria', 'categoria_id'), (SELECT MAX(categoria_id) FROM categoria));
