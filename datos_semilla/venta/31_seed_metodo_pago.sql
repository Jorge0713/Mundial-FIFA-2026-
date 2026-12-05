INSERT INTO metodo_pago (metodo_pago_id, nombre, emisor) VALUES
    (1, 'Visa', 'BBVA México'),
    (2, 'Visa', 'Banorte'),
    (3, 'Mastercard', 'Santander México'),
    (4, 'Mastercard', 'Citibanamex'),
    (5, 'Apple Pay', 'BBVA México'),
    (6, 'Google Pay', 'Banorte'),
    (7, 'Visa', 'Chase'),
    (8, 'Visa', 'Wells Fargo'),
    (9, 'Mastercard', 'Capital One'),
    (10, 'Mastercard', 'Citibank'),
    (11, 'Apple Pay', 'Bank of America'),
    (12, 'Google Pay', 'Chase'),
    (13, 'Visa', 'TD Canada Trust'),
    (14, 'Visa', 'RBC Royal Bank'),
    (15, 'Mastercard', 'BMO'),
    (16, 'Mastercard', 'CIBC'),
    (17, 'Apple Pay', 'Scotiabank'),
    (18, 'Google Pay', 'RBC Royal Bank');

SELECT setval(pg_get_serial_sequence('metodo_pago', 'metodo_pago_id'), (SELECT MAX(metodo_pago_id) FROM metodo_pago));
