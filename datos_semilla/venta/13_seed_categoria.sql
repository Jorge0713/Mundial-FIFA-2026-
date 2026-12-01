INSERT INTO categoria (categoria_id, nombre, descripcion, hospitalidad) VALUES
    (1, 'Categoría 1', 'Los boletos más caros, en las zonas preferentes de la grada inferior.', false),
    (2, 'Categoría 1 Delantera', 'Primeras filas de la categoría 1 (Front Category 1), las más cercanas al campo.', false),
    (3, 'Categoría 2', 'Fuera de la categoría 1, en grada inferior y superior.', false),
    (4, 'Categoría 2 Delantera', 'Primeras filas de la categoría 2 (Front Category 2).', false),
    (5, 'Categoría 3', 'Fuera de las categorías 1 y 2, generalmente en grada superior.', false),
    (6, 'Categoría 3 Delantera', 'Primeras filas de la categoría 3 (Front Category 3).', false),
    (7, 'Categoría 4', 'La más económica, fuera de las categorías 1 a 3, en grada superior.', false),
    (8, 'Pitchside Lounge', 'Salón a nivel de cancha con los asientos más cercanos al campo; el nivel compartido más alto.', true),
    (9, 'Pitchside Lounge Plus', 'Salón a nivel de cancha con los asientos más cercanos al campo; el nivel compartido más alto. Versión Plus: mejores asientos y servicio dentro del mismo nivel.', true),
    (10, 'VIP', 'Salón de lujo con asientos laterales preferentes y vista privilegiada del partido.', true),
    (11, 'VIP Plus', 'Salón de lujo con asientos laterales preferentes y vista privilegiada del partido. Versión Plus: mejores asientos y servicio dentro del mismo nivel.', true),
    (12, 'Trophy Lounge', 'Salón elevado con muy buena vista, gastronomía de alto nivel y servicio premium.', true),
    (13, 'Trophy Lounge Plus', 'Salón elevado con muy buena vista, gastronomía de alto nivel y servicio premium. Versión Plus: mejores asientos y servicio dentro del mismo nivel.', true),
    (14, 'Champions Club', 'Asientos junto a las áreas de hospitalidad, con acceso cercano a las amenidades premium.', true),
    (15, 'Champions Club Plus', 'Asientos junto a las áreas de hospitalidad, con acceso cercano a las amenidades premium. Versión Plus: mejores asientos y servicio dentro del mismo nivel.', true),
    (16, 'FIFA Pavilion', 'Pabellón exclusivo junto al estadio, dentro del perímetro de seguridad; nivel de entrada.', true),
    (17, 'FIFA Pavilion Plus', 'Pabellón exclusivo junto al estadio, dentro del perímetro de seguridad; nivel de entrada. Versión Plus: mejores asientos y servicio dentro del mismo nivel.', true);

SELECT setval(pg_get_serial_sequence('categoria', 'categoria_id'), (SELECT MAX(categoria_id) FROM categoria));
