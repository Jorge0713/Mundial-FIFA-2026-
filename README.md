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

La carga completa tarda cerca de 1 hora 45 minutos: casi todo es la venta, que compra cada una de las 2,059,523 órdenes con el procedimiento `comprar`.

Revisar la congruencia de los datos (60 reglas que las constraints no cubren; todas deben dar 0 violaciones, tarda unos 2 minutos):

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
- Cronología: los 9,675 eventos de las cronologías de los 104 partidos en la API de la FIFA.
- Niveles de hospitalidad, versiones, amenidades, paquetes, categorías de boleto y fases de venta (`scraper/fuentes/catalogos.json`, scrapeado con navegador): sitio oficial de hospitalidad de On Location (copia archivada), soporte oficial de boletos de la FIFA y worldcupwiki.com.
- Estadios (`scraper/fuentes/estadios.json`, scrapeado con navegador): capacidad FIFA de la nota oficial del 10 de junio de 2026 (inside.fifa.com); nombre real y capacidad permanente de Wikipedia; dirección de Wikipedia/Wikidata y OpenStreetMap.

## Tablas de venta

Bloques y asientos sí tienen datos: `bloque_categoria` (49,190 filas, los bloques de los mapas oficiales de la FIFA en cada partido) y `asiento` (6,828,969, exactos a la capacidad FIFA de cada estadio en cada partido; la carga completa tarda unos 2 minutos y ocupa unos 800 MB). `cuenta` tiene 2,183,490 compradores generados, que no son personas reales: 25 % México, 25 % Canadá y 50 % Estados Unidos, en 10 archivos de 200,000 y uno de 183,490. Con la venta, la base queda de unos 3 GB. Precios aproximados (ver PRECIOS.md): `producto` (4,904), `lista_precio` (3,244 en los 3 tipos de boleto de la FIFA: partido individual, estadio y equipo), `lista_precio_partido` (4,228), `hospitalidad` (1,660 paquetes) y `hospitalidad_partido` (3,480). Venta simulada: se vende el 80 % de cada estadio en cada partido, en todas las fases menos la de aficionados de federaciones, con los 3 tipos de boleto y la hospitalidad. Toda compra pasa por el procedimiento `comprar`, que valida la fase, la fecha, la edad de la cuenta y el método de pago, y asigna los asientos: `orden` y `detalle_orden` (2,059,523 cada una), `boleto` (5,463,175) y `movimiento` (489,470 transferencias y reventas, creadas con `transferir`, `revender` y `responder_movimiento`). Los catálogos de venta (nivel, amenidad, paquete, categoría y fase de venta) sí tienen datos; categoría incluye las "Delantera" (Front Category 1 a 3) y "Hospitalidad".
