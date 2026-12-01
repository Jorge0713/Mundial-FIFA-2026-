INSERT INTO tipo_paquete (tipo_paquete_id, nombre, descripcion) VALUES
    (1, 'Boleto de estadio', 'Los partidos de fase de grupos de un estadio, menos el debut de cada anfitrión, más su primera eliminatoria; Categorías 1 a 3, en la preventa Visa y el sorteo anticipado.'),
    (2, 'Boleto específico para un equipo', 'Los 3 partidos de fase de grupos de una selección; Categorías 1 a 3, en la preventa Visa y el sorteo anticipado.'),
    (3, 'Serie de sede', 'Todos los partidos de un mismo estadio, de 4 a 9 según la sede.'),
    (4, 'Sigue a tu selección', 'Los partidos de una selección no anfitriona en la primera fase, en cualquier sede.'),
    (5, 'Serie multipartido', 'De 4 a 5 partidos elegidos por etapas; da acceso a partidos de Estados Unidos y a la final.'),
    (6, 'Camino a la final', 'Las dos semifinales y la final.'),
    (7, 'Suite privada', 'Suite para el grupo con entrada preferente, acceso directo al asiento y servicio dedicado.'),
    (8, 'Platinum Access', 'La oferta más exclusiva, personalizada y solo por solicitud.');

SELECT setval(pg_get_serial_sequence('tipo_paquete', 'tipo_paquete_id'), (SELECT MAX(tipo_paquete_id) FROM tipo_paquete));
