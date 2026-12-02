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

La carga completa tarda unos segundos: la venta es una muestra (2,000 cuentas, 21,403 asientos y 250 órdenes de prueba; catálogo en pruebas/casos_venta.md).

Revisar la congruencia de los datos (67 reglas que las constraints no cubren; todas deben dar 0 violaciones):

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

- `tipo_boleto` (6) y `paquete` (83): un solo paquete `Individual` para los boletos sueltos, 16 de estadio, 48 de equipo, 16 series de sede, 1 serie multipartido y 1 camino a la final. `detalle_paquete` (338) dice qué partidos trae cada uno; `Individual` no tiene filas, su partido sale de la oferta.
- `oferta_boleto` (3,380): un precio aproximado por partido, categoría y fase (ver PRECIOS.md). Un paquete cuesta la suma de sus partidos.
- `categoria` (12): las 7 normales y 5 de hospitalidad (`hospitalidad = true`), que solo se venden en la fase Hospitalidad.
- `bloque_categoria` (49,190): los bloques de los mapas oficiales en cada partido. El reparto de las suites entre las 5 categorías de hospitalidad es inventado. `asiento` (21,403): una muestra, la primera fila del primer bloque de cada categoría en cada partido.
- `cuenta` (2,000): compradores generados, no son personas reales.
- `orden` (250), `detalle_orden` (537, uno por partido), `boleto` (981) y `movimiento` (11): venta simulada, sin pasar del 80 % de los asientos de cada categoría en cada partido. La cantidad y el total se calculan: `count(boleto_id)` y `oferta_boleto.precio`. El precio de una oferta ya vendida no se modifica.

Toda compra pasa por `comprar(cuenta, paquete, oferta_boleto, cantidad, fecha_hora, metodo_pago, numero_operacion, orden)`. En un paquete la oferta es la de cualquiera de sus partidos: dice la categoría y la fase, y se crea un detalle por partido. Los movimientos se crean con `transferir`, `revender` y `responder_movimiento`.

Consultas: `consultas/resumen_orden.sql` (resumen de una orden por partido, con precio, subtotal, total y asientos; ejemplo FWC26-00000074) y `consultas/compras_varios_partidos.sql`.
