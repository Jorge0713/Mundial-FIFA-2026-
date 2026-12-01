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

La carga completa tarda unos segundos: la venta es una muestra (2,000 cuentas, una fila de asientos por categoría de partido y 100 órdenes de prueba; catálogo en pruebas/casos_venta.md). Rama refactorizado: el detalle de la orden apunta a precio_partido (precio de una categoría en un partido y fase) y los paquetes dejan un detalle por partido.

Revisar la congruencia de los datos (61 reglas que las constraints no cubren; todas deben dar 0 violaciones):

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

Bloques y asientos sí tienen datos: `bloque_categoria` (49,190 filas, los bloques de los mapas oficiales de la FIFA en cada partido, completos) y `asiento` (14,747: una muestra, solo la primera fila del primer bloque de cada categoría en cada partido). `cuenta` tiene 2,000 compradores generados, que no son personas reales: 25 % México, 25 % Canadá y 50 % Estados Unidos. Precios aproximados (ver PRECIOS.md): `precio_producto` (4,904), `oferta_boleto` (3,244 en los 3 tipos de boleto de la FIFA: partido individual, estadio y equipo), `oferta_boleto_partido` (4,228), `hospitalidad` (1,660 paquetes) y `hospitalidad_partido` (3,480). Venta simulada: 2,000 órdenes sin pasar del 80 % de los asientos de cada categoría en cada partido, en todas las fases menos la de aficionados de federaciones, con los 3 tipos de boleto y la hospitalidad. Una orden puede tener varias líneas: 439 órdenes compran varios partidos de grupos de una misma selección, cada uno con su categoría y su cantidad. Toda compra pasa por el procedimiento `comprar`, que valida la fase, la fecha, la edad de la cuenta y el método de pago, y asigna los asientos: `orden` (2,000), `detalle_orden` (2,594), `boleto` (7,269) y `movimiento` (586 transferencias y reventas, creadas con `transferir`, `revender` y `responder_movimiento`). Consultas de ejemplo: `consultas/resumen_orden.sql` (resumen de una orden por partido, con precio, subtotal, total y asientos) y `consultas/compras_varios_partidos.sql` (cuentas con boletos para 2 o más partidos). Los catálogos de venta (nivel, amenidad, paquete, categoría y fase de venta) sí tienen datos; categoría incluye las "Delantera" (Front Category 1 a 3) y "Hospitalidad".
