# Órdenes de prueba de la venta

Generado por `node scraper/scrapear.js` (scraper/casos_venta.js). Las mismas órdenes en las ramas `modulo_ventas` y `refactorizado`.

- **Detalles (modulo_ventas)**: un detalle por cada línea comprada (un producto: boleto, boleto de equipo o de estadio, hospitalidad o serie).
- **Detalles (refactorizado)**: un detalle por partido y categoría; un paquete deja un detalle por cada uno de sus partidos.
- **Boletos**: un boleto por asiento (cantidad x partidos); es igual en las dos ramas.

| Orden | Folio | Caso | Grupo | Cuenta | Fecha | Pago | Detalles (modulo_ventas) | Detalles (refactorizado) | Boletos | Qué se compró |
| ---: | --- | ---: | --- | ---: | --- | --- | ---: | ---: | ---: | --- |
| 1 | FWC26-00000001 |  | Relleno | 991 | 2025-09-10 22:48:18 | visa | 1 | 1 | 4 | 4 × Categoría 2 M34 (Visa) |
| 2 | FWC26-00000002 | 39 | Paquetes combinados | 1937 | 2025-09-11 14:40:17 | visa | 2 | 12 | 18 | **Boleto de estadio Nueva York y serie de sede Filadelfia.** 2 × Boleto de estadio Nueva York/Nueva Jersey Categoría 1 (Visa; M7, M17, M41, M56, M67, M77); 1 × Serie de sede Filadelfia, FIFA Pavilion (M9, M29, M42, M55, M68, M89) |
| 3 | FWC26-00000003 |  | Relleno | 1423 | 2025-09-13 05:12:53 | visa | 2 | 2 | 2 | 1 × Categoría 3 M96 (Visa); 1 × Hospitalidad FIFA Pavilion Plus M52 |
| 4 | FWC26-00000004 | 7 | 1 línea · boleto de un partido | 230 | 2025-09-14 05:19:12 | visa | 1 | 1 | 1 | **1 boleto Cat 2 en la preventa Visa.** 1 × Categoría 2 M51 (Visa) |
| 5 | FWC26-00000005 | 15 | 1 línea · paquete de boletos | 574 | 2025-09-14 09:33:23 | visa | 1 | 3 | 6 | **Boleto de estadio Ciudad de México Cat 2, 2 personas, preventa Visa.** 2 × Boleto de estadio Ciudad de México Categoría 2 (Visa; M24, M53, M79) |
| 6 | FWC26-00000006 | 1 | 1 línea · boleto de un partido | 617 | 2025-09-14 16:30:30 | visa | 1 | 1 | 1 | **Inauguración, 1 boleto Cat 1 en la preventa Visa.** 1 × Categoría 1 M1 (Visa) |
| 7 | FWC26-00000007 | 40 | Misma cuenta, varias órdenes | 1770 | 2025-09-15 20:02:27 | visa | 1 | 1 | 2 | **Cuenta A, 1.ª orden: preventa Visa.** 2 × Categoría 2 M16 (Visa) |
| 8 | FWC26-00000008 |  | Relleno | 1385 | 2025-09-16 18:54:41 | visa | 1 | 1 | 2 | 2 × Categoría 1 M18 (Visa) |
| 9 | FWC26-00000009 | 35 | 4 líneas | 348 | 2025-09-17 23:43:25 | visa | 4 | 10 | 16 | **Boleto de equipo, boleto de estadio y dos boletos de un partido.** 1 × Boleto de equipo EE. UU. Categoría 1 (Visa; M4, M32, M59); 2 × Boleto de estadio Miami Categoría 3 (Visa; M13, M37, M49, M71, M86); 2 × Categoría 2 M6 (Visa); 1 × Categoría 4 M20 (Visa) |
| 10 | FWC26-00000010 | 13 | 1 línea · paquete de boletos | 1531 | 2025-09-18 02:17:23 | visa | 1 | 3 | 6 | **Boleto de equipo México Cat 1, 2 personas, preventa Visa.** 2 × Boleto de equipo México Categoría 1 (Visa; M1, M28, M53) |
| 11 | FWC26-00000011 |  | Relleno | 746 | 2025-09-19 23:14:09 | visa | 1 | 1 | 2 | 2 × Categoría 3 Delantera M79 (Visa) |
| 12 | FWC26-00000012 |  | Relleno | 342 | 2025-09-27 03:33:29 | apple_pay | 1 | 1 | 1 | 1 × Hospitalidad FIFA Pavilion M98 |
| 13 | FWC26-00000013 |  | Relleno | 691 | 2025-10-27 14:59:19 | google_pay | 1 | 1 | 1 | 1 × Hospitalidad Trophy Lounge M35 |
| 14 | FWC26-00000014 |  | Relleno | 1171 | 2025-10-28 04:57:17 | google_pay | 1 | 1 | 2 | 2 × Categoría 2 Delantera M20 (anticipado) |
| 15 | FWC26-00000015 | 3 | 1 línea · boleto de un partido | 444 | 2025-10-28 06:47:29 | visa | 1 | 1 | 2 | **2 boletos Cat 1 Delantera en el sorteo anticipado.** 2 × Categoría 1 Delantera M7 (anticipado) |
| 16 | FWC26-00000016 | 14 | 1 línea · paquete de boletos | 549 | 2025-10-28 17:23:36 | apple_pay | 1 | 3 | 3 | **Boleto de equipo Argentina Cat 3, 1 persona, sorteo anticipado.** 1 × Boleto de equipo Argentina Categoría 3 (anticipado; M19, M43, M70) |
| 17 | FWC26-00000017 | 17 | 1 línea · paquete de boletos | 1838 | 2025-10-28 19:17:58 | mastercard | 1 | 4 | 4 | **Boleto de estadio Guadalajara (sin eliminatoria) Cat 3, 1 persona.** 1 × Boleto de estadio Guadalajara Categoría 3 (anticipado; M2, M28, M48, M66) |
| 18 | FWC26-00000018 |  | Relleno | 765 | 2025-10-28 20:55:17 | visa | 2 | 2 | 6 | 4 × Categoría 3 M53 (anticipado); 2 × Categoría 4 M42 (anticipado) |
| 19 | FWC26-00000019 |  | Relleno | 109 | 2025-10-29 04:08:22 | visa | 1 | 1 | 3 | 3 × Categoría 3 Delantera M29 (anticipado) |
| 20 | FWC26-00000020 | 37 | Paquetes combinados | 577 | 2025-10-29 19:27:21 | google_pay | 2 | 6 | 12 | **Dos boletos de equipo en una orden (Francia e Inglaterra).** 2 × Boleto de equipo Francia Categoría 1 (anticipado; M17, M42, M61); 2 × Boleto de equipo Inglaterra Categoría 2 (anticipado; M22, M45, M67) |
| 21 | FWC26-00000021 | 27 | 2 líneas | 1740 | 2025-10-29 20:25:03 | apple_pay | 2 | 2 | 2 | **Boleto de un partido y hospitalidad de otro partido.** 1 × Categoría 4 M9 (anticipado); 1 × Hospitalidad Trophy Lounge Plus M42 |
| 22 | FWC26-00000022 |  | Relleno | 1157 | 2025-10-29 22:51:19 | visa | 1 | 1 | 1 | 1 × Categoría 1 M10 (anticipado) |
| 23 | FWC26-00000023 | 16 | 1 línea · paquete de boletos | 1685 | 2025-10-30 01:45:26 | google_pay | 1 | 5 | 20 | **Boleto de estadio Toronto Cat 1, 4 personas, sorteo anticipado.** 4 × Boleto de estadio de Toronto Categoría 1 (anticipado; M21, M33, M46, M62, M83) |
| 24 | FWC26-00000024 |  | Relleno | 1458 | 2025-10-30 03:05:34 | apple_pay | 1 | 1 | 1 | 1 × Categoría 2 Delantera M42 (anticipado) |
| 25 | FWC26-00000025 | 28 | 3 líneas | 1199 | 2025-10-30 10:29:14 | google_pay | 3 | 3 | 7 | **Ejemplo del profe: los 3 partidos de México con 2, 2 y 3 boletos.** 2 × Categoría 2 M1 (anticipado); 2 × Categoría 2 M28 (anticipado); 3 × Categoría 1 M53 (anticipado) |
| 26 | FWC26-00000026 | 38 | Paquetes combinados | 1799 | 2025-10-31 01:38:14 | mastercard | 2 | 4 | 8 | **Serie de hospitalidad (Sigue a Argentina) y boleto de un partido.** 2 × Sigue a tu selección Argentina, Champions Club Plus (M19, M43, M70); 2 × Categoría 2 M86 (anticipado) |
| 27 | FWC26-00000027 | 32 | 3 líneas | 747 | 2025-10-31 03:19:17 | google_pay | 3 | 5 | 9 | **Boleto de equipo Japón más dos boletos de eliminatoria.** 2 × Boleto de equipo Japón Categoría 2 (anticipado; M11, M36, M57); 2 × Categoría 3 M76 (anticipado); 1 × Categoría 3 M88 (anticipado) |
| 28 | FWC26-00000028 |  | Relleno | 1836 | 2025-10-31 17:39:11 | google_pay | 1 | 1 | 4 | 4 × Categoría 4 M61 (anticipado) |
| 29 | FWC26-00000029 |  | Relleno | 398 | 2025-10-31 23:28:11 | apple_pay | 2 | 2 | 8 | 4 × Categoría 4 M5 (anticipado); 4 × Categoría 3 Delantera M41 (anticipado) |
| 30 | FWC26-00000030 | 18 | 1 línea · paquete de hospitalidad | 82 | 2025-11-06 12:19:25 | visa | 1 | 6 | 12 | **Serie de sede Kansas City, Champions Club estándar, 2 personas.** 2 × Serie de sede Kansas City, Champions Club (M19, M34, M58, M69, M87, M100) |
| 31 | FWC26-00000031 | 11 | 1 línea · hospitalidad de un partido | 553 | 2025-12-07 07:00:16 | mastercard | 1 | 1 | 4 | **Cuartos de final, VIP estándar, 4 personas.** 4 × Hospitalidad VIP M97 |
| 32 | FWC26-00000032 |  | Relleno | 1480 | 2025-12-11 03:27:59 | mastercard | 1 | 1 | 2 | 2 × Hospitalidad Champions Club Plus M77 |
| 33 | FWC26-00000033 |  | Relleno | 334 | 2025-12-14 16:51:13 | mastercard | 2 | 2 | 5 | 1 × Categoría 1 Delantera M24 (aleatorio); 4 × Categoría 3 M15 (aleatorio) |
| 34 | FWC26-00000034 | 33 | 4 líneas | 358 | 2025-12-16 09:53:45 | mastercard | 4 | 4 | 10 | **Cuatro partidos distintos con 1, 2, 3 y 4 boletos.** 1 × Categoría 1 M2 (aleatorio); 2 × Categoría 2 M39 (aleatorio); 3 × Categoría 3 M63 (aleatorio); 4 × Categoría 4 M84 (aleatorio) |
| 35 | FWC26-00000035 | 23 | 2 líneas | 1986 | 2025-12-16 20:11:09 | apple_pay | 2 | 2 | 4 | **Dos partidos en Los Ángeles, distinta categoría y cantidad (1 y 3).** 1 × Categoría 1 M4 (aleatorio); 3 × Categoría 4 M15 (aleatorio) |
| 36 | FWC26-00000036 |  | Relleno | 157 | 2025-12-18 07:19:47 | google_pay | 1 | 1 | 3 | 3 × Categoría 1 M56 (aleatorio) |
| 37 | FWC26-00000037 |  | Relleno | 188 | 2025-12-18 10:35:42 | visa | 1 | 1 | 1 | 1 × Categoría 1 Delantera M38 (aleatorio) |
| 38 | FWC26-00000038 | 24 | 2 líneas | 1934 | 2025-12-20 10:32:14 | google_pay | 2 | 2 | 4 | **Mismo partido en dos categorías: 2 en Cat 1 y 2 en Cat 3.** 2 × Categoría 1 M66 (aleatorio); 2 × Categoría 3 M66 (aleatorio) |
| 39 | FWC26-00000039 |  | Relleno | 998 | 2025-12-20 14:17:37 | visa | 1 | 1 | 1 | 1 × Categoría 2 Delantera M77 (aleatorio) |
| 40 | FWC26-00000040 | 41 | Misma cuenta, varias órdenes | 1770 | 2025-12-21 16:01:56 | visa | 1 | 1 | 2 | **Cuenta A, 2.ª orden: sorteo aleatorio.** 2 × Categoría 3 M40 (aleatorio) |
| 41 | FWC26-00000041 |  | Relleno | 131 | 2025-12-21 19:24:41 | google_pay | 2 | 2 | 6 | 4 × Categoría 3 M22 (aleatorio); 2 × Categoría 1 Delantera M71 (aleatorio) |
| 42 | FWC26-00000042 |  | Relleno | 307 | 2025-12-22 19:21:38 | mastercard | 1 | 1 | 3 | 3 × Categoría 4 M15 (aleatorio) |
| 43 | FWC26-00000043 | 5 | 1 línea · boleto de un partido | 86 | 2025-12-23 02:01:45 | google_pay | 1 | 1 | 3 | **3 boletos Cat 3 Delantera en el sorteo aleatorio.** 3 × Categoría 3 Delantera M36 (aleatorio) |
| 44 | FWC26-00000044 |  | Relleno | 850 | 2025-12-24 17:21:32 | visa | 2 | 2 | 4 | 2 × Categoría 2 Delantera M88 (aleatorio); 2 × Categoría 2 Delantera M52 (aleatorio) |
| 45 | FWC26-00000045 | 19 | 1 línea · paquete de hospitalidad | 1547 | 2025-12-25 02:21:39 | apple_pay | 1 | 3 | 6 | **Sigue a tu selección Brasil, VIP Plus, 2 personas.** 2 × Sigue a tu selección Brasil, VIP Plus (M7, M29, M49) |
| 46 | FWC26-00000046 |  | Relleno | 1685 | 2025-12-25 09:27:15 | mastercard | 1 | 1 | 3 | 3 × Categoría 2 M14 (aleatorio) |
| 47 | FWC26-00000047 | 29 | 3 líneas | 1004 | 2025-12-27 02:09:41 | mastercard | 3 | 3 | 8 | **Tres partidos en Boston, tres categorías y cantidades 1, 3 y 4.** 1 × Categoría 1 M5 (aleatorio); 3 × Categoría 3 M18 (aleatorio); 4 × Categoría 4 M45 (aleatorio) |
| 48 | FWC26-00000048 | 43 | Misma cuenta, varias órdenes | 40 | 2025-12-29 05:38:30 | google_pay | 1 | 1 | 2 | **Cuenta B, mismo partido y categoría en el sorteo aleatorio.** 2 × Categoría 4 M44 (aleatorio) |
| 49 | FWC26-00000049 |  | Relleno | 1182 | 2025-12-29 08:29:30 | mastercard | 1 | 1 | 2 | 2 × Hospitalidad Pitchside Lounge Plus M57 |
| 50 | FWC26-00000050 |  | Relleno | 443 | 2025-12-30 00:48:08 | google_pay | 1 | 1 | 1 | 1 × Categoría 1 Delantera M99 (aleatorio) |
| 51 | FWC26-00000051 | 22 | 2 líneas | 731 | 2025-12-31 01:47:26 | visa | 2 | 2 | 4 | **Dos partidos de Uruguay en Miami, misma categoría y cantidad.** 2 × Categoría 2 M13 (aleatorio); 2 × Categoría 2 M37 (aleatorio) |
| 52 | FWC26-00000052 | 2 | 1 línea · boleto de un partido | 1237 | 2025-12-31 20:03:10 | mastercard | 1 | 1 | 4 | **Máximo de 4 boletos Cat 4 en el sorteo aleatorio.** 4 × Categoría 4 M17 (aleatorio) |
| 53 | FWC26-00000053 |  | Relleno | 975 | 2026-01-01 07:53:37 | google_pay | 2 | 2 | 4 | 2 × Categoría 3 Delantera M88 (aleatorio); 2 × Categoría 3 Delantera M101 (aleatorio) |
| 54 | FWC26-00000054 |  | Relleno | 896 | 2026-01-03 16:30:46 | visa | 1 | 1 | 3 | 3 × Categoría 3 M46 (aleatorio) |
| 55 | FWC26-00000055 | 30 | 3 líneas | 1536 | 2026-01-03 21:15:19 | visa | 3 | 3 | 3 | **Mismo partido en tres categorías (1 boleto en cada una).** 1 × Categoría 1 M58 (aleatorio); 1 × Categoría 2 M58 (aleatorio); 1 × Categoría 3 M58 (aleatorio) |
| 56 | FWC26-00000056 |  | Relleno | 1422 | 2026-01-04 20:49:38 | apple_pay | 1 | 1 | 2 | 2 × Categoría 2 Delantera M99 (aleatorio) |
| 57 | FWC26-00000057 | 25 | 2 líneas | 986 | 2026-01-04 21:03:43 | mastercard | 2 | 2 | 4 | **Mismo partido: 2 boletos Cat 2 y 2 de hospitalidad VIP.** 2 × Categoría 2 M30 (aleatorio); 2 × Hospitalidad VIP M30 |
| 58 | FWC26-00000058 |  | Relleno | 388 | 2026-01-05 18:45:29 | visa | 1 | 1 | 4 | 4 × Categoría 2 M45 (aleatorio) |
| 59 | FWC26-00000059 |  | Relleno | 1080 | 2026-01-07 14:20:26 | visa | 2 | 2 | 2 | 1 × Categoría 3 M90 (aleatorio); 1 × Categoría 2 M4 (aleatorio) |
| 60 | FWC26-00000060 | 9 | 1 línea · hospitalidad de un partido | 1842 | 2026-01-09 04:56:57 | apple_pay | 1 | 1 | 2 | **Pitchside Lounge estándar, 2 personas.** 2 × Hospitalidad Pitchside Lounge M19 |
| 61 | FWC26-00000061 |  | Relleno | 20 | 2026-01-09 05:05:52 | apple_pay | 1 | 1 | 1 | 1 × Hospitalidad VIP M87 |
| 62 | FWC26-00000062 |  | Relleno | 1788 | 2026-01-11 19:21:16 | apple_pay | 1 | 1 | 4 | 4 × Categoría 3 Delantera M37 (aleatorio) |
| 63 | FWC26-00000063 |  | Relleno | 914 | 2026-01-12 05:12:02 | apple_pay | 1 | 1 | 1 | 1 × Categoría 3 M100 (aleatorio) |
| 64 | FWC26-00000064 |  | Relleno | 1302 | 2026-01-12 15:47:16 | apple_pay | 2 | 2 | 3 | 1 × Categoría 1 Delantera M38 (aleatorio); 2 × Categoría 1 M54 (aleatorio) |
| 65 | FWC26-00000065 |  | Relleno | 559 | 2026-01-12 20:42:57 | mastercard | 1 | 1 | 4 | 4 × Categoría 2 M72 (aleatorio) |
| 66 | FWC26-00000066 |  | Relleno | 1122 | 2026-01-13 16:40:18 | mastercard | 2 | 2 | 6 | 4 × Categoría 4 M91 (aleatorio); 2 × Categoría 1 M18 (aleatorio) |
| 67 | FWC26-00000067 | 10 | 1 línea · hospitalidad de un partido | 4 | 2026-02-09 13:08:30 | google_pay | 1 | 1 | 1 | **FIFA Pavilion Plus, 1 persona.** 1 × Hospitalidad FIFA Pavilion Plus M22 |
| 68 | FWC26-00000068 |  | Relleno | 1709 | 2026-02-14 09:02:14 | google_pay | 1 | 1 | 2 | 2 × Hospitalidad VIP M43 |
| 69 | FWC26-00000069 |  | Relleno | 1499 | 2026-03-11 04:20:23 | google_pay | 1 | 1 | 2 | 2 × Hospitalidad VIP Plus M42 |
| 70 | FWC26-00000070 | 20 | 1 línea · paquete de hospitalidad | 790 | 2026-03-12 21:48:39 | google_pay | 1 | 4 | 4 | **Serie multipartido (Estados Unidos y la final), Trophy Lounge estándar, 1 persona.** 1 × Serie multipartido Estados Unidos y la final, Trophy Lounge (M4, M32, M59, M104) |
| 71 | FWC26-00000071 | 12 | 1 línea · hospitalidad de un partido | 1907 | 2026-03-19 18:21:10 | visa | 1 | 1 | 2 | **Juega un anfitrión (Canadá), Champions Club Plus, 2 personas.** 2 × Hospitalidad Champions Club Plus M3 |
| 72 | FWC26-00000072 |  | Relleno | 618 | 2026-03-31 18:11:03 | mastercard | 1 | 1 | 2 | 2 × Hospitalidad Trophy Lounge Plus M60 |
| 73 | FWC26-00000073 |  | Relleno | 928 | 2026-04-02 16:58:41 | google_pay | 1 | 1 | 2 | 2 × Categoría 4 M10 (última hora) |
| 74 | FWC26-00000074 |  | Relleno | 1180 | 2026-04-05 05:36:09 | apple_pay | 2 | 2 | 3 | 1 × Hospitalidad Pitchside Lounge M36; 2 × Categoría 3 Delantera M2 (última hora) |
| 75 | FWC26-00000075 |  | Relleno | 1180 | 2026-04-08 00:10:59 | google_pay | 2 | 2 | 4 | 3 × Categoría 4 M30 (última hora); 1 × Categoría 2 Delantera M53 (última hora) |
| 76 | FWC26-00000076 |  | Relleno | 1593 | 2026-04-08 05:23:55 | google_pay | 2 | 2 | 3 | 1 × Categoría 1 M68 (última hora); 2 × Categoría 3 M94 (última hora) |
| 77 | FWC26-00000077 | 34 | 4 líneas | 1904 | 2026-04-18 19:56:54 | visa | 4 | 4 | 4 | **Mismo partido en las 4 categorías (1 boleto en cada una).** 1 × Categoría 1 M61 (última hora); 1 × Categoría 2 M61 (última hora); 1 × Categoría 3 M61 (última hora); 1 × Categoría 4 M61 (última hora) |
| 78 | FWC26-00000078 |  | Relleno | 447 | 2026-04-20 02:23:43 | mastercard | 1 | 1 | 1 | 1 × Categoría 4 M88 (última hora) |
| 79 | FWC26-00000079 | 26 | 2 líneas | 1953 | 2026-04-21 12:10:39 | visa | 2 | 2 | 4 | **Un partido en México (Monterrey) y otro en Canadá (Vancouver), última hora.** 2 × Categoría 3 M12 (última hora); 2 × Categoría 3 M27 (última hora) |
| 80 | FWC26-00000080 | 36 | 4 líneas | 970 | 2026-04-21 20:50:27 | apple_pay | 4 | 4 | 8 | **Hospitalidad y boletos de dos partidos.** 2 × Hospitalidad VIP Plus M26; 2 × Hospitalidad Pitchside Lounge M31; 2 × Categoría 1 M26 (última hora); 2 × Categoría 1 M31 (última hora) |
| 81 | FWC26-00000081 | 6 | 1 línea · boleto de un partido | 1240 | 2026-04-22 13:05:16 | mastercard | 1 | 1 | 2 | **La final, 2 boletos Cat 1 en última hora.** 2 × Categoría 1 M104 (última hora) |
| 82 | FWC26-00000082 | 8 | 1 línea · boleto de un partido | 663 | 2026-04-25 09:11:47 | visa | 1 | 1 | 1 | **Dieciseisavos, 1 boleto Cat 3 en última hora.** 1 × Categoría 3 M73 (última hora) |
| 83 | FWC26-00000083 |  | Relleno | 326 | 2026-04-28 11:53:02 | apple_pay | 2 | 2 | 4 | 3 × Categoría 1 Delantera M98 (última hora); 1 × Hospitalidad Champions Club M65 |
| 84 | FWC26-00000084 |  | Relleno | 1332 | 2026-04-30 05:21:17 | mastercard | 2 | 2 | 5 | 4 × Categoría 1 Delantera M65 (última hora); 1 × Categoría 1 M29 (última hora) |
| 85 | FWC26-00000085 |  | Relleno | 1043 | 2026-04-30 08:14:45 | visa | 1 | 1 | 4 | 4 × Categoría 3 Delantera M9 (última hora) |
| 86 | FWC26-00000086 |  | Relleno | 262 | 2026-05-01 14:28:43 | visa | 1 | 1 | 2 | 2 × Categoría 2 Delantera M5 (última hora) |
| 87 | FWC26-00000087 |  | Relleno | 923 | 2026-05-05 12:41:02 | visa | 1 | 1 | 4 | 4 × Categoría 2 M3 (última hora) |
| 88 | FWC26-00000088 | 31 | 3 líneas | 1347 | 2026-05-12 04:49:44 | apple_pay | 3 | 3 | 6 | **Dos boletos de partidos en Houston y hospitalidad de un tercero.** 2 × Categoría 2 M10 (última hora); 2 × Categoría 2 M23 (última hora); 2 × Hospitalidad Champions Club M35 |
| 89 | FWC26-00000089 |  | Relleno | 810 | 2026-05-14 22:50:42 | apple_pay | 1 | 1 | 4 | 4 × Categoría 3 M61 (última hora) |
| 90 | FWC26-00000090 |  | Relleno | 833 | 2026-05-16 06:06:33 | apple_pay | 1 | 1 | 1 | 1 × Categoría 2 Delantera M45 (última hora) |
| 91 | FWC26-00000091 |  | Relleno | 1425 | 2026-05-20 21:37:04 | visa | 2 | 2 | 4 | 1 × Categoría 2 M73 (última hora); 3 × Categoría 2 M53 (última hora) |
| 92 | FWC26-00000092 | 21 | 1 línea · paquete de hospitalidad | 1353 | 2026-05-21 14:03:33 | mastercard | 1 | 3 | 6 | **Camino a la final (semifinales y final), Pitchside Lounge Plus, 2 personas.** 2 × Camino a la final Semifinales y final, Pitchside Lounge Plus (M101, M102, M104) |
| 93 | FWC26-00000093 | 42 | Misma cuenta, varias órdenes | 1770 | 2026-05-23 00:55:00 | apple_pay | 1 | 1 | 1 | **Cuenta A, 3.ª orden: última hora.** 1 × Categoría 1 M82 (última hora) |
| 94 | FWC26-00000094 | 4 | 1 línea · boleto de un partido | 1603 | 2026-05-31 03:08:54 | apple_pay | 1 | 1 | 2 | **Octavos México vs Inglaterra, 2 boletos Cat 2 Delantera en última hora.** 2 × Categoría 2 Delantera M92 (última hora) |
| 95 | FWC26-00000095 |  | Relleno | 1296 | 2026-06-03 02:56:41 | mastercard | 2 | 2 | 2 | 1 × Categoría 2 M21 (última hora); 1 × Hospitalidad Champions Club M92 |
| 96 | FWC26-00000096 |  | Relleno | 841 | 2026-06-03 16:38:32 | mastercard | 1 | 1 | 2 | 2 × Categoría 2 Delantera M49 (última hora) |
| 97 | FWC26-00000097 |  | Relleno | 658 | 2026-06-04 17:10:48 | google_pay | 2 | 2 | 6 | 3 × Categoría 4 M87 (última hora); 3 × Categoría 2 Delantera M40 (última hora) |
| 98 | FWC26-00000098 | 44 | Misma cuenta, varias órdenes | 40 | 2026-06-05 05:13:44 | mastercard | 1 | 1 | 2 | **Cuenta B, mismo partido y categoría otra vez en última hora (otro precio).** 2 × Categoría 4 M44 (última hora) |
| 99 | FWC26-00000099 |  | Relleno | 609 | 2026-06-18 20:59:44 | mastercard | 1 | 1 | 4 | 4 × Categoría 2 Delantera M41 (última hora) |
| 100 | FWC26-00000100 |  | Relleno | 1096 | 2026-06-30 09:49:12 | apple_pay | 1 | 1 | 1 | 1 × Categoría 3 Delantera M78 (última hora) |

## Movimientos de prueba

| Movimiento | Orden | Partido | Boleto de la orden en ese partido | Tipo | Monto | Fecha | Cuenta destino | Respuesta | Caso |
| ---: | ---: | --- | ---: | --- | ---: | --- | ---: | --- | --- |
| 1 | 38 | M66 | 1 | transferencia | 0 | 2026-01-09 10:32:14 | 398 | aceptada | Transferencia aceptada |
| 2 | 38 | M66 | 2 | transferencia | 0 | 2026-01-14 10:32:14 | 155 | rechazada | Transferencia rechazada |
| 3 | 52 | M17 | 1 | transferencia | 0 | 2026-01-30 20:03:10 | 261 | pendiente | Transferencia pendiente |
| 4 | 81 | M104 | 1 | reventa | 5200 | 2026-05-07 13:05:16 | 1816 | aceptada | Reventa aceptada |
| 5 | 81 | M104 | 2 | reventa | 6000 | 2026-05-02 13:05:16 | 272 | rechazada | Reventa rechazada y después transferencia aceptada |
| 6 | 81 | M104 | 2 | transferencia | 0 | 2026-05-07 13:05:16 | 148 | aceptada | Reventa rechazada y después transferencia aceptada |
| 7 | 25 | M53 | 1 | reventa | 900 | 2025-11-29 10:29:14 | 1347 | aceptada | Reventa aceptada y segunda reventa aceptada (tres dueños) |
| 8 | 25 | M53 | 1 | reventa | 1400 | 2026-01-08 10:29:14 | 139 | aceptada | Reventa aceptada y segunda reventa aceptada (tres dueños) |
| 9 | 10 | M28 | 1 | reventa | 750 | 2025-11-17 02:17:23 | 1976 | aceptada | Reventa aceptada de un boleto de paquete (boleto de equipo, un partido) |
| 10 | 47 | M45 | 2 | transferencia | 0 | 2026-01-08 02:09:41 | 950 | aceptada | Transferencia aceptada y después reventa pendiente |
| 11 | 47 | M45 | 2 | reventa | 380 | 2026-01-16 02:09:41 | 1513 | pendiente | Transferencia aceptada y después reventa pendiente |
