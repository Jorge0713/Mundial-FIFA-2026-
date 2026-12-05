INSERT INTO amenidad (amenidad_id, nombre) VALUES
    (1, 'Asiento preferente'),
    (2, 'Salón climatizado'),
    (3, 'Comida regional de chefs locales'),
    (4, 'Bebidas ilimitadas con y sin alcohol'),
    (5, 'Filtro de seguridad exclusivo'),
    (6, 'Concierge en el estadio'),
    (7, 'Regalo conmemorativo oficial'),
    (8, 'Menú halal y kosher a solicitud'),
    (9, 'Estaciones de cocina en vivo'),
    (10, 'Visita de exjugadores'),
    (11, 'Servicio de bebidas guiado por sumiller'),
    (12, 'Estaciones de menú temático'),
    (13, 'Menú de chef con ingredientes locales'),
    (14, 'Comida callejera regional'),
    (15, 'Programación antes y después del partido'),
    (16, 'Entretenimiento en vivo');

SELECT setval(pg_get_serial_sequence('amenidad', 'amenidad_id'), (SELECT MAX(amenidad_id) FROM amenidad));
