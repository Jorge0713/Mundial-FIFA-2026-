# Mundial-FIFA-2026-
Desarrollo de la base de datos basada en el Mundial FIFA 2026 (PostgreSQL).

## Estructura

| Carpeta | Contenido |
|---|---|
| `esquema/` | `01_esquema.sql`: tipos, tablas, y al final todas las constraints (PK, UNIQUE, FK, CHECK). `02_funciones.sql`: funciones de consulta. `03_venta.sql`: procedimientos almacenados de la venta (`comprar`, `transferir`, `revender`, `responder_movimiento`) |
| `datos_semilla/` | `00_cargar_todo.sql` (carga todo en orden) y dos subcarpetas: `partidos/` (seeds de selecciones, partidos, cronología y árbitros) y `venta/` (seeds de catálogos de boletos, bloques, cuentas, precios, generación de asientos y la venta simulada). |
| `scraper/` | `scrapear.js`: descarga los datos de la API pública de la FIFA y regenera los seeds. |

## Uso

```bash
createdb -U postgres mundial
psql -U postgres -d mundial -v ON_ERROR_STOP=1 -f datos_semilla/00_cargar_todo.sql
```

La venta tiene 4,256,968 cuentas de 62 países (se generan 4,500,000, se borran 243,032 que no compraron ni recibieron boletos y las demás se renumeran sin huecos), todos los asientos de cada partido (6,828,969: la capacidad FIFA de su estadio) y 1,469,131 órdenes con 5,724,550 boletos: cada categoría de cada partido queda vendida entre 80 % y 90 %, más cerca del 90 % mientras más demanda tiene el partido (la final es la más vendida). Los 36 casos explícitos (pruebas/casos_venta.md) pasan por los procedimientos y triggers de esquema/03_venta.sql; el resto se carga en bloque (39_genera_venta_masiva.sql) quitando y recreando llaves e índices. La carga completa tarda unos 30 minutos y la base pesa unos 4.5 GB.

Revisar la congruencia de los datos (88 reglas que las constraints no cubren; todas deben dar 0 violaciones, unos 8 minutos):

```bash
psql -U postgres -d mundial -f pruebas/validaciones.sql
```

Cronología de un partido como en el sitio de la FIFA (del evento más reciente al más antiguo):

```sql
SELECT * FROM cronologia_partido(104);
```

Para regenerar los seeds (Node 18 o superior):

```bash
node scraper/scrapear.js
```

## Fuentes

- Selecciones, grupos, convocatorias, cuerpo técnico, estadios y ciudades: API de la FIFA (`api.fifa.com/api/v3`, competición 17, temporada 285023).
- Tipos de evento y roles de árbitro: cronologías y árbitros de los 104 partidos en la API de la FIFA.
- Partidos: calendario de la API de la FIFA (fecha y hora programada en hora local del estadio, asistencia, selecciones, formaciones, estadio y ronda); la hora de término es el evento "Final de partido" de cada cronología. `partido_id` es el número de partido de la FIFA (M1 a M104). Posesión del balón: FIFA Data Hub (`fdh-api.fifa.com`).
- Árbitros: los 8 oficiales de cada partido con su rol (API de la FIFA).
- Alineación: titulares, suplentes y capitán de cada equipo en los 104 partidos (API de la FIFA). Power rankings de la FIFA de cada jugador que jugó (FIFA Data Hub, `fdh-api.fifa.com/v1/powerranking`): ataque, creatividad y defensa para los jugadores de campo, y defensa de la portería y con la posesión del balón para los arqueros. Lo que no aplica, y los suplentes que no entraron, va en 0.
- Cronología: los 9,675 eventos de las cronologías de los 104 partidos en la API de la FIFA, más 112 premios al final (jugador de cada partido y 8 del torneo, ligados a la final; `scraper/fuentes/premios.json`, Wikipedia en inglés, que cita a la FIFA).
- Tipos de boleto, categorías (las normales y las 5 de hospitalidad) y fases de venta (`scraper/fuentes/catalogos.json`): soporte oficial de boletos de la FIFA, sitio oficial de hospitalidad de On Location (copia archivada) y prensa.
- Estadios (`scraper/fuentes/estadios.json`, scrapeado con navegador): capacidad FIFA de la nota oficial del 10 de junio de 2026 (inside.fifa.com); nombre real y capacidad permanente de Wikipedia; dirección de Wikipedia/Wikidata y OpenStreetMap.

## Tablas de venta

- `tipo_boleto` (6): Individual, Boleto de estadio, Boleto de equipo, Single Match, Venue Series y Follow My Team. La sede sale del estadio del partido y la selección de quien lo juega.
- `detalle_catalogo` (555): qué partidos trae cada tipo. `catalogo_precio` (5,271): precio aproximado por partido, categoría y fase (ver PRECIOS.md).
- `bloque_categoria` (49,602) y `asiento` (6,828,969): los bloques de los mapas oficiales en cada partido y todos sus asientos. El reparto de las suites entre las 5 categorías de hospitalidad es inventado.
- `cuenta` (4,256,968): compradores generados, no son personas reales; la contraseña va en texto plano (8 a 12 letras y dígitos).
- `orden` (1,469,131), `detalle_orden` (6,028,286, uno por asiento), `transaccion` (1,535,024), `boleto` (5,724,550) y `movimiento` (11): venta simulada. El precio del detalle se congela al comprar.

Toda compra de los casos explícitos pasa por `comprar` (siempre un partido; un paquete se compra partido por partido y al pagar `paquete_completo` revisa que traiga todos), `pagar` y `liberar_orden`; los movimientos, por `transferir`, `revender` y `responder_movimiento`.

Consultas: `consultas/resumen_orden.sql` (resumen de una orden por partido, con precio, subtotal, total y asientos; ejemplo FWC26-00000074) y `consultas/compras_varios_partidos.sql`.
