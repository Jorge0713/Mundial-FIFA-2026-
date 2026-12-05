# Órdenes de prueba de la venta

Generado por `node scraper/scrapear.js` (scraper/casos_venta.js).

- **Detalles**: un detalle_orden por asiento con el catalogo_precio de su partido (tipo de boleto + partido, categoría y fase); un paquete crea un detalle por asiento en cada uno de sus partidos.
- **Boletos**: uno por asiento de una orden pagada, con la transacción aprobada y su folio BOL26-.
- **Pagos**: cada intento es una transacción; un rechazo se reintenta con otra tarjeta. Una orden sin pago aprobado expira o se cancela y sus asientos vuelven a estar disponibles.

| Orden | Folio | Caso | Grupo | Cuenta | Fecha | Estado | Pagos | Boletos | Qué se compró |
| ---: | --- | ---: | --- | ---: | --- | --- | --- | ---: | --- |
| 1 | FWC26-00000001 | 23 | Hospitalidad | 1986 | 2025-07-14 00:27:43 | pagada | aprobada (Google Pay Chase) | 4 | **Serie multipartido (Estados Unidos y la final), VIP, 1 persona.** 1 × serie multipartido Estados Unidos y la final, VIP (hospitalidad; M4, M32, M59, M104) |
| 2 | FWC26-00000002 | 18 | Hospitalidad | 82 | 2025-07-28 11:39:21 | pagada | aprobada (Mastercard Santander México ···9920) | 2 | **Pitchside Lounge en Miami, 2 personas.** 2 × Pitchside Lounge M13 (hospitalidad) |
| 3 | FWC26-00000003 | 15 | Paquetes | 574 | 2025-09-14 09:33:23 | pagada | aprobada (Visa TD Canada Trust ···9555) | 3 | **Boleto de estadio Ciudad de México Cat 1, 1 persona, preventa Visa.** 1 × estadio Ciudad de México, Categoría 1 (Visa; M24, M53, M79) |
| 4 | FWC26-00000004 | 1 | Boletos de un partido | 617 | 2025-09-14 16:30:30 | pagada | aprobada (Visa TD Canada Trust ···5252) | 2 | **Inauguración, 2 boletos Cat 1 en la preventa Visa.** 2 × Categoría 1 M1 (Visa) |
| 5 | FWC26-00000005 |  | Relleno | 1985 | 2025-09-15 18:47:14 | pagada | aprobada (Visa Wells Fargo ···3424) | 5 | 1 × Categoría 1 Delantera M100 (Visa); 3 × Categoría 1 M21 (Visa); 1 × Categoría 1 M14 (Visa) |
| 6 | FWC26-00000006 | 31 | Misma cuenta, varias órdenes | 1536 | 2025-09-17 00:36:15 | pagada | aprobada (Visa Chase ···4133) | 2 | **Cuenta A, 1.ª orden: preventa Visa en Dallas.** 2 × Categoría 2 M11 (Visa) |
| 7 | FWC26-00000007 |  | Relleno | 52 | 2025-09-17 22:04:10 | pagada | aprobada (Visa BBVA México ···2288) | 5 | 2 × Categoría 3 Delantera M23 (Visa); 3 × Categoría 3 Delantera M16 (Visa) |
| 8 | FWC26-00000008 | 13 | Paquetes | 1531 | 2025-09-18 02:17:23 | pagada | aprobada (Visa Wells Fargo ···2379) | 3 | **Boleto de equipo Estados Unidos Cat 1, 1 persona, preventa Visa.** 1 × equipo EE. UU., Categoría 1 (Visa; M4, M32, M59) |
| 9 | FWC26-00000009 | 19 | Hospitalidad | 1547 | 2025-10-21 18:23:57 | pagada | aprobada (Visa Chase ···1564) | 2 | **La final en FIFA Pavilion, 2 personas.** 2 × FIFA Pavilion M104 (hospitalidad) |
| 10 | FWC26-00000010 |  | Relleno | 951 | 2025-10-28 05:53:15 | pagada | aprobada (Mastercard BMO ···1861) | 6 | 3 × Categoría 3 Delantera M40 (anticipado); 3 × Categoría 4 M92 (anticipado) |
| 11 | FWC26-00000011 | 11 | Boletos de un partido | 553 | 2025-10-28 11:07:17 | pagada | aprobada (Visa TD Canada Trust ···6143) | 2 | **2 boletos Cat 1 Delantera en Guadalajara.** 2 × Categoría 1 Delantera M66 (anticipado) |
| 12 | FWC26-00000012 | 14 | Paquetes | 549 | 2025-10-28 17:23:36 | pagada | aprobada (Mastercard CIBC ···3624) | 5 | **Boleto de estadio Toronto Cat 2, 1 persona.** 1 × estadio de Toronto, Categoría 2 (anticipado; M21, M33, M46, M62, M83) |
| 13 | FWC26-00000013 | 17 | Paquetes | 1838 | 2025-10-28 19:17:58 | pagada | aprobada (Visa Wells Fargo ···5583) | 4 | **Boleto de equipo Japón y un boleto suelto de dieciseisavos.** 1 × equipo Japón, Categoría 2 (anticipado; M11, M36, M57); 1 × Categoría 3 M78 (anticipado) |
| 14 | FWC26-00000014 |  | Relleno | 1709 | 2025-10-29 18:22:48 | pagada | aprobada (Visa Chase ···3747) | 5 | 2 × Categoría 1 Delantera M53 (anticipado); 1 × Categoría 2 Delantera M5 (anticipado); 2 × Categoría 2 Delantera M57 (anticipado) |
| 15 | FWC26-00000015 | 2 | Varios partidos y sedes | 1237 | 2025-10-30 01:32:13 | pagada | aprobada (Visa Wells Fargo ···4672) | 7 | **Ejemplo del profe: los 3 partidos de México (Ciudad de México y Guadalajara) con 2, 2 y 3 boletos.** 2 × Categoría 2 M1 (anticipado); 2 × Categoría 2 M28 (anticipado); 3 × Categoría 1 M53 (anticipado) |
| 16 | FWC26-00000016 | 16 | Paquetes | 1685 | 2025-10-30 01:45:26 | pagada | aprobada (Apple Pay Bank of America) | 6 | **Dos boletos de equipo en una orden: Francia Cat 1 y Brasil Cat 2.** 1 × equipo Francia, Categoría 1 (anticipado; M17, M42, M61); 1 × equipo Brasil, Categoría 2 (anticipado; M7, M29, M49) |
| 17 | FWC26-00000017 | 28 | Pagos | 1199 | 2025-10-30 10:29:14 | expirada | rechazada (Mastercard Citibank ···9360) → expirada | 0 | **Pago rechazado y la orden expira: boleto de equipo Colombia.** 1 × equipo Colombia, Categoría 3 (anticipado; M24, M48, M71) |
| 18 | FWC26-00000018 | 12 | Paquetes | 1907 | 2025-10-30 11:21:22 | pagada | aprobada (Google Pay Chase) | 6 | **Boleto de equipo Argentina Cat 3, 2 personas (tres partidos en sedes distintas).** 2 × equipo Argentina, Categoría 3 (anticipado; M19, M43, M70) |
| 19 | FWC26-00000019 |  | Relleno | 1593 | 2025-12-13 19:14:58 | pagada | aprobada (Visa Chase ···0436) | 6 | 2 × Categoría 1 Delantera M74 (aleatorio); 1 × Categoría 1 M69 (aleatorio); 3 × Categoría 3 Delantera M70 (aleatorio) |
| 20 | FWC26-00000020 |  | Relleno | 579 | 2025-12-16 18:21:23 | pagada | aprobada (Google Pay RBC Royal Bank) | 7 | 3 × Categoría 3 Delantera M20 (aleatorio); 1 × Categoría 1 Delantera M21 (aleatorio); 3 × Categoría 4 M84 (aleatorio) |
| 21 | FWC26-00000021 | 6 | Varios partidos y sedes | 1240 | 2025-12-17 16:26:05 | pagada | aprobada (Visa Wells Fargo ···1523) | 6 | **El mismo partido de Houston en dos categorías y otro partido en Dallas.** 2 × Categoría 1 M10 (aleatorio); 2 × Categoría 3 M10 (aleatorio); 2 × Categoría 2 M22 (aleatorio) |
| 22 | FWC26-00000022 |  | Relleno | 457 | 2025-12-17 21:58:00 | pagada | aprobada (Visa Banorte ···3405) | 3 | 1 × Categoría 4 M72 (aleatorio); 2 × Categoría 1 Delantera M59 (aleatorio) |
| 23 | FWC26-00000023 | 3 | Varios partidos y sedes | 444 | 2025-12-19 17:22:56 | pagada | aprobada (Mastercard Citibanamex ···6780) | 6 | **Tres sedes de la costa oeste (Los Ángeles, San Francisco y Seattle), 2 boletos Cat 3 en cada una.** 2 × Categoría 3 M15 (aleatorio); 2 × Categoría 3 M8 (aleatorio); 2 × Categoría 3 M52 (aleatorio) |
| 24 | FWC26-00000024 | 24 | Hospitalidad | 1934 | 2025-12-20 10:32:14 | pagada | aprobada (Google Pay Chase) | 4 | **El mismo partido en Filadelfia: 2 de hospitalidad VIP y 2 boletos Cat 1.** 2 × VIP M9 (hospitalidad); 2 × Categoría 1 M9 (aleatorio) |
| 25 | FWC26-00000025 |  | Relleno | 248 | 2025-12-25 10:36:44 | pagada | aprobada (Visa BBVA México ···6160) | 4 | 2 × Categoría 2 Delantera M70 (aleatorio); 2 × Categoría 1 Delantera M82 (aleatorio) |
| 26 | FWC26-00000026 |  | Relleno | 1045 | 2025-12-28 06:23:11 | pagada | aprobada (Apple Pay Bank of America) | 9 | 3 × Categoría 2 M36 (aleatorio); 3 × Categoría 4 M13 (aleatorio); 3 × Categoría 1 Delantera M70 (aleatorio) |
| 27 | FWC26-00000027 | 10 | Boletos de un partido | 4 | 2025-12-29 13:09:47 | pagada | aprobada (Mastercard Santander México ···6473) | 4 | **4 boletos Cat 4 de un partido en Kansas City.** 4 × Categoría 4 M58 (aleatorio) |
| 28 | FWC26-00000028 | 32 | Misma cuenta, varias órdenes | 1536 | 2025-12-29 19:31:48 | pagada | aprobada (Google Pay Chase) | 2 | **Cuenta A, 2.ª orden: sorteo aleatorio en Monterrey.** 2 × Categoría 3 M36 (aleatorio) |
| 29 | FWC26-00000029 | 27 | Pagos | 1740 | 2025-12-30 09:14:26 | expirada | expirada | 0 | **Orden sin pagar que expira: sus asientos vuelven a estar disponibles.** 2 × Categoría 1 M18 (aleatorio) |
| 30 | FWC26-00000030 | 30 | Pagos | 1740 | 2025-12-30 10:14:26 | pagada | aprobada (Mastercard Capital One ···5414) | 2 | **La cuenta de la orden expirada compra el mismo partido una hora después y le tocan los asientos liberados.** 2 × Categoría 1 M18 (aleatorio) |
| 31 | FWC26-00000031 | 4 | Varios partidos y sedes | 1603 | 2026-01-01 08:26:57 | pagada | aprobada (Visa Chase ···2277) | 4 | **Las dos sedes de Canadá: 1 boleto Cat 2 en Toronto y 3 Cat 4 en Vancouver.** 1 × Categoría 2 M21 (aleatorio); 3 × Categoría 4 M40 (aleatorio) |
| 32 | FWC26-00000032 | 25 | Pagos | 986 | 2026-01-04 21:03:43 | pagada | rechazada (Google Pay RBC Royal Bank) → aprobada (Visa TD Canada Trust ···1491) | 4 | **Tarjeta rechazada y aprobada con otra: Atlanta y Houston, 2 boletos Cat 2 en cada uno.** 2 × Categoría 2 M38 (aleatorio); 2 × Categoría 2 M23 (aleatorio) |
| 33 | FWC26-00000033 | 22 | Hospitalidad | 731 | 2026-01-17 00:00:57 | pagada | aprobada (Mastercard BMO ···6574) | 3 | **Camino a la final (semifinales y final), Trophy Lounge, 1 persona.** 1 × camino a la final Semifinales y final, Trophy Lounge (hospitalidad; M101, M102, M104) |
| 34 | FWC26-00000034 | 20 | Hospitalidad | 790 | 2026-01-30 14:06:30 | pagada | aprobada (Mastercard CIBC ···7828) | 3 | **Sigue a tu selección Brasil, VIP, 1 persona.** 1 × equipo Brasil, VIP (hospitalidad; M7, M29, M49) |
| 35 | FWC26-00000035 |  | Relleno | 176 | 2026-04-06 09:32:57 | pagada | aprobada (Visa Banorte ···2890) | 4 | 2 × Categoría 2 Delantera M41 (última hora); 2 × Categoría 1 M52 (última hora) |
| 36 | FWC26-00000036 | 21 | Hospitalidad | 1353 | 2026-04-06 16:17:41 | pagada | aprobada (Visa Wells Fargo ···2447) | 6 | **Serie de sede Kansas City, Champions Club, 1 persona.** 1 × serie de sede Kansas City, Champions Club (hospitalidad; M19, M34, M58, M69, M87, M100) |
| 37 | FWC26-00000037 |  | Relleno | 1187 | 2026-04-12 06:48:59 | pagada | aprobada (Mastercard Capital One ···6459) | 6 | 1 × Categoría 3 Delantera M3 (última hora); 3 × Categoría 1 Delantera M55 (última hora); 2 × Categoría 2 Delantera M59 (última hora) |
| 38 | FWC26-00000038 |  | Relleno | 198 | 2026-04-13 11:22:57 | pagada | aprobada (Visa BBVA México ···6929) | 3 | 2 × Categoría 2 Delantera M45 (última hora); 1 × Categoría 3 M87 (última hora) |
| 39 | FWC26-00000039 |  | Relleno | 409 | 2026-04-15 11:46:11 | pagada | aprobada (Google Pay Banorte) | 2 | 2 × Categoría 3 M77 (última hora) |
| 40 | FWC26-00000040 |  | Relleno | 1363 | 2026-04-16 18:00:32 | pagada | aprobada (Mastercard Capital One ···2983) | 5 | 2 × Categoría 1 Delantera M61 (última hora); 3 × Categoría 3 Delantera M64 (última hora) |
| 41 | FWC26-00000041 |  | Relleno | 1897 | 2026-04-21 14:34:42 | pagada | aprobada (Mastercard Capital One ···4100) | 5 | 3 × Categoría 3 M1 (última hora); 2 × Categoría 1 M21 (última hora) |
| 42 | FWC26-00000042 | 26 | Pagos | 1953 | 2026-04-21 16:33:53 | pagada | rechazada (Visa Chase ···1239) → rechazada (Visa Wells Fargo ···0285) → aprobada (Mastercard Capital One ···5021) | 3 | **Dos pagos rechazados y el tercero aprobado: 3 boletos Cat 3 en Seattle.** 3 × Categoría 3 M16 (última hora) |
| 43 | FWC26-00000043 | 5 | Varios partidos y sedes | 86 | 2026-04-27 05:49:07 | pagada | aprobada (Apple Pay BBVA México) | 6 | **Boston, Filadelfia, Nueva York y Miami, una categoría distinta en cada una.** 1 × Categoría 1 M5 (última hora); 2 × Categoría 2 M29 (última hora); 1 × Categoría 3 M41 (última hora); 2 × Categoría 4 M71 (última hora) |
| 44 | FWC26-00000044 | 8 | Boletos de un partido | 663 | 2026-05-01 04:56:56 | pagada | aprobada (Mastercard BMO ···4264) | 2 | **La final, 2 boletos Cat 1 en última hora.** 2 × Categoría 1 M104 (última hora) |
| 45 | FWC26-00000045 | 29 | Pagos | 1004 | 2026-05-05 22:34:35 | cancelada | cancelada | 0 | **Orden cancelada por el comprador antes de pagar.** 4 × Categoría 2 M6 (última hora) |
| 46 | FWC26-00000046 | 7 | Varios partidos y sedes | 230 | 2026-05-08 21:20:57 | pagada | aprobada (Apple Pay BBVA México) | 4 | **Dieciseisavos en Monterrey y octavos en Atlanta, 2 boletos Cat 2 en cada uno.** 2 × Categoría 2 M75 (última hora); 2 × Categoría 2 M95 (última hora) |
| 47 | FWC26-00000047 |  | Relleno | 1728 | 2026-05-11 17:29:52 | pagada | aprobada (Google Pay Chase) | 7 | 2 × Categoría 2 M68 (última hora); 2 × Categoría 3 M53 (última hora); 3 × Categoría 2 M33 (última hora) |
| 48 | FWC26-00000048 | 9 | Varios partidos y sedes | 1842 | 2026-05-16 10:38:19 | pagada | aprobada (Mastercard Citibank ···9301) | 2 | **Una semifinal y la final, 1 boleto Cat 3 en cada una.** 1 × Categoría 3 M101 (última hora); 1 × Categoría 3 M104 (última hora) |
| 49 | FWC26-00000049 | 33 | Misma cuenta, varias órdenes | 1536 | 2026-05-19 17:51:36 | pagada | aprobada (Visa Chase ···1538) | 1 | **Cuenta A, 3.ª orden: última hora en Los Ángeles.** 1 × Categoría 1 M26 (última hora) |
| 50 | FWC26-00000050 |  | Relleno | 1669 | 2026-05-20 05:59:49 | pagada | aprobada (Apple Pay Bank of America) | 4 | 3 × Categoría 1 Delantera M104 (última hora); 1 × Categoría 1 M54 (última hora) |
| 51 | FWC26-00000051 |  | Relleno | 1685 | 2026-06-16 07:00:46 | pagada | aprobada (Apple Pay Bank of America) | 4 | 3 × Categoría 3 M20 (última hora); 1 × Categoría 1 M53 (última hora) |

## Movimientos de prueba

| Movimiento | Orden | Partido | Boleto de la orden en ese partido | Tipo | Monto | Fecha | Cuenta destino | Respuesta | Caso |
| ---: | ---: | --- | ---: | --- | ---: | --- | ---: | --- | --- |
| 1 | 23 | M15 | 1 | transferencia | 0 | 2026-01-08 17:27:25 | 308 | aceptada | Transferencia aceptada |
| 2 | 23 | M15 | 2 | transferencia | 0 | 2026-01-13 17:27:25 | 1365 | rechazada | Transferencia rechazada |
| 3 | 43 | M29 | 1 | transferencia | 0 | 2026-05-12 05:53:04 | 1840 | pendiente | Transferencia pendiente |
| 4 | 44 | M104 | 1 | reventa | 9500 | 2026-05-16 05:02:33 | 549 | aceptada | Reventa aceptada |
| 5 | 44 | M104 | 2 | reventa | 11000 | 2026-05-11 05:02:33 | 1197 | rechazada | Reventa rechazada y después transferencia aceptada |
| 6 | 44 | M104 | 2 | transferencia | 0 | 2026-05-16 05:02:33 | 1006 | aceptada | Reventa rechazada y después transferencia aceptada |
| 7 | 15 | M53 | 1 | reventa | 750 | 2025-11-29 01:38:13 | 869 | aceptada | Reventa aceptada y segunda reventa aceptada (tres dueños) |
| 8 | 15 | M53 | 1 | reventa | 1100 | 2026-01-08 01:38:13 | 109 | aceptada | Reventa aceptada y segunda reventa aceptada (tres dueños) |
| 9 | 18 | M19 | 1 | reventa | 400 | 2025-12-29 11:27:25 | 1766 | aceptada | Reventa aceptada de un boleto de paquete (boleto de equipo, un partido) |
| 10 | 21 | M22 | 1 | transferencia | 0 | 2025-12-29 16:28:51 | 775 | aceptada | Transferencia aceptada y después reventa pendiente |
| 11 | 21 | M22 | 1 | reventa | 380 | 2026-01-06 16:28:51 | 808 | pendiente | Transferencia aceptada y después reventa pendiente |
