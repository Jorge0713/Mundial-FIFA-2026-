# Mundial FIFA 2026: base de datos en PostgreSQL

Base de datos relacional de la Copa Mundial de la FIFA 2026 con dos módulos:

- **Torneo:** datos reales de los 104 partidos, 48 selecciones, 16 estadios, plantillas, alineaciones, cronologías, estadísticas y árbitros, tomados de la API pública de la FIFA y de FIFA Data Hub.
- **Venta de boletos:** catálogo de boletos, precios aproximados, mapas de los estadios con todos sus asientos y una venta simulada de millones de registros (los compradores y las compras son generados, no son personas reales).

## Cifras finales

Base local `mundial_venta` (PostgreSQL 18, unos 4.5 GB):

| Módulo | Dato | Cantidad |
|---|---|---:|
| Torneo | Partidos | 104 |
| | Selecciones / estadios | 48 / 16 |
| | Jugadores | 1,248 |
| | Eventos de cronología | 9,789 |
| | Filas de alineación | 5,323 |
| | Estadísticas por partido (`estadistica_partido`) | 8,068 |
| | Registros de arbitraje (8 oficiales por partido, 169 árbitros) | 832 |
| Venta | Bloques por categoría y partido (`bloque_categoria`) | 49,602 |
| | Asientos | 6,828,969 |
| | Cuentas de 62 países | 4,256,968 |
| | Tipos de boleto / detalles de catálogo / precios | 6 / 555 / 5,251 |
| | Órdenes | 1,530,274 |
| | Pagadas / expiradas / canceladas | 1,453,481 / 46,156 / 30,637 |
| | Detalles de orden (uno por asiento) | 6,028,542 |
| | Transacciones (aprobadas / rechazadas) | 1,622,197 (1,453,481 / 168,716) |
| | Boletos emitidos | 5,724,550 |
| | Movimientos (transferencias y reventas) | 11 |
| | Monto aprobado | 4,451,225,440 USD |

Cada categoría de cada partido queda vendida entre 80 % y 90 %, más cerca del 90 % mientras más demanda tiene el partido (la final es la más vendida).

## Modelo

La explicación de cada tabla, su diccionario de datos y los diagramas están en [documentacion/BASE_DE_DATOS.md](documentacion/BASE_DE_DATOS.md).

[![Modelo relacional](documentacion/diagrama_relacional.png)](documentacion/diagrama_relacional.png)

 Son 38 tablas en `esquema/01_esquema.sql` (tipos, tablas y, al final, todas las llaves y restricciones).

**Torneo**

| Tabla | Qué guarda |
|---|---|
| `pais`, `anfitrion` | Los 211 países miembros de la FIFA y cuáles son sede (México, Canadá, Estados Unidos). |
| `confederacion`, `grupo`, `ronda` | Confederaciones, grupos A a L y rondas del torneo. |
| `seleccion` | Las 48 selecciones, con su confederación y grupo. |
| `ciudad_sede`, `estadio` | Ciudades sede y estadios, con la capacidad FIFA. |
| `personal_seleccion`, `jugador`, `cuerpo_tecnico` | Convocados de cada selección; subtipos jugador (posición, dorsal) y cuerpo técnico (cargo). |
| `partido` | Los 104 partidos (M1 a M104): fecha, hora, estadio, ronda, local y visitante. |
| `formacion`, `formacion_partido` | Formaciones tácticas y la que usó cada equipo en cada partido. |
| `evento`, `rol`, `cronologia` | Tipos de evento, roles de árbitro y la cronología minuto a minuto. |
| `alineacion` | Titulares, suplentes y capitán, con el power ranking FIFA (ataque, creatividad, defensa; en arqueros, defensa de la portería y con la posesión). |
| `estadistica`, `estadistica_partido` | 39 estadísticas del Data Hub y su valor por equipo y partido (las que no salen de la cronología ni de otra estadística). |
| `arbitro`, `arbitraje` | Árbitros y su rol en cada partido. |

**Venta**

| Tabla | Qué guarda |
|---|---|
| `categoria`, `amenidad`, `categoria_amenidad` | 12 categorías (7 normales y 5 de hospitalidad) y sus amenidades. |
| `fase_venta` | Fases de venta con sus fechas. |
| `tipo_boleto` | Los 6 tipos base: Individual, Boleto de estadio, Boleto de equipo, Single Match, Venue Series y Follow My Team. |
| `detalle_catalogo` | Qué partidos incluye cada tipo de boleto. |
| `catalogo_precio` | Precio de lista por partido, categoría y fase. |
| `bloque_categoria`, `asiento` | Bloques de cada mapa oficial por partido y todos sus asientos (estado: disponible, reservado, ocupado). |
| `cuenta`, `metodo_pago` | Compradores generados y métodos de pago. |
| `orden`, `detalle_orden` | Orden de compra (pendiente, pagada, expirada, cancelada) y una fila por asiento con el precio congelado. |
| `transaccion` | Intento de pago de una orden, aprobado o rechazado. |
| `boleto` | Boleto emitido al aprobarse el pago, con folio único. |
| `movimiento` | Transferencias y reventas de boletos entre cuentas. |

Flujo de la venta: `tipo_boleto` → `detalle_catalogo` → `catalogo_precio` → `detalle_orden` → `orden` → `transaccion` → `boleto` → `movimiento`.

Los procedimientos de `esquema/03_venta.sql` (`comprar`, `pagar`, `liberar_orden`, `transferir`, `revender`, `responder_movimiento`) y sus triggers hacen cumplir las reglas de la compra.

## Estructura del repositorio

```text
esquema/        01_esquema.sql (tipos, tablas, restricciones)
                02_funciones.sql (funciones de consulta del torneo)
                03_venta.sql (procedimientos y triggers de la venta)
datos_semilla/  00_cargar_todo.sql (carga todo en orden)
                partidos/ (seeds del torneo)
                venta/ (catálogos, bloques, cuentas, precios, asientos y venta simulada)
                documentacion/FUNCIONES.md (guía de verificación contra el sitio de la FIFA)
scraper/        scrapear.js (regenera los seeds), venta.js, precios.js, cuentas.js, asientos.js
                fuentes/ (JSON con catálogos, precios, estadios, bloques y parámetros de la venta)
pruebas/        validaciones.sql (99 reglas), casos_venta.md (36 compras de prueba)
consultas/      consultas de ejemplo (resumen de una orden, clasificación de grupos, estadísticas del
                partido y de los equipos del torneo como en fifa.com)
scripts/        generar_dump.ps1 (dump y USB en Windows); restaurar_windows.ps1, restaurar_ubuntu.sh
                y restaurar_macos.sh (cargar el dump en Windows, Ubuntu o Mac)
documentacion/  BASE_DE_DATOS.md (cada tabla con su diccionario de datos), diagrama_relacional.png,
                TRIGGERS.md, PROCESO_COMPRA.md, VENTA_EXAMEN.md, DUMP_Y_RESTAURAR.md (pg_dump a otra PC con Windows),
                DUMP_UBUNTU.md y DUMP_MACOS.md (pg_dump de Windows a Ubuntu o Mac)
Manual_consultas_Mundial.md   manual de consultas
PRECIOS.md                    cómo se calcularon los precios
CARGAR_BD_LOCAL.md            guía paso a paso para cargar la base
AUDITORIA_CODEX.md            revisión de la base y correcciones aplicadas
```

## Requisitos

- PostgreSQL 18 (sirve el 16 o más nuevo) y Git.
- Unos 10 GB libres (la base pesa 4.5 GB).
- Node 18 o superior, solo para regenerar los seeds.

## Cargar la base

```bash
git clone https://github.com/Jorge0713/Mundial-FIFA-2026-.git
cd Mundial-FIFA-2026-
createdb -U postgres mundial_venta
psql -U postgres -d mundial_venta -v ON_ERROR_STOP=1 -q -f datos_semilla/00_cargar_todo.sql
```

Hay que correr el script desde la raíz del repositorio porque usa rutas relativas. Al pedir la contraseña se usa la del usuario `postgres` de cada equipo (`<tu_contraseña>`). La carga tarda entre 15 y 30 minutos según el equipo. Los 36 casos explícitos de `pruebas/casos_venta.md` pasan por los procedimientos de `03_venta.sql`; el resto de la venta se carga en bloque (`39_genera_venta_masiva.sql`), quitando y recreando llaves e índices. Pasos detallados, comprobación de totales y revisión de bloques contra los mapas: [CARGAR_BD_LOCAL.md](CARGAR_BD_LOCAL.md).

## Regenerar los seeds

```bash
node scraper/scrapear.js
```

Descarga los datos de la API de la FIFA (guarda una caché en `scraper/.cache`, ignorada por git) y reescribe todos los archivos de `datos_semilla/`. Tarda unos 3 minutos con la caché; la venta masiva se genera en unos 6 minutos más.

## Validaciones

```bash
psql -U postgres -d mundial_venta -f pruebas/validaciones.sql
```

Son 99 reglas de congruencia que las restricciones no cubren (partidos, selecciones, cronología, alineaciones, arbitraje, catálogo, cuentas, asientos y venta). Todas deben dar 0 violaciones; tarda unos 8 minutos.

## Funciones de consulta

`esquema/02_funciones.sql` define las funciones para revisar el torneo:

```sql
SELECT * FROM ficha_partido(104);
SELECT * FROM cronologia_partido(104);   -- del evento más reciente al más antiguo, como en la FIFA
SELECT * FROM alineacion_partido(104);
SELECT * FROM estadisticas_partido(104);
SELECT * FROM power_ranking_partido(104);
SELECT * FROM clasificacion_grupo();
SELECT * FROM power_ranking_torneo();
SELECT * FROM estadisticas_equipo_torneo();
```

También hay `power_ranking_guardametas_partido`, `power_ranking_guardametas_torneo` y auxiliares (`nombre_fifa`, `minuto_evento`, `goles_seleccion`, `valores_partido`). La guía [datos_semilla/documentacion/FUNCIONES.md](datos_semilla/documentacion/FUNCIONES.md) explica cómo comprobarlas contra el centro de partidos de la FIFA.


## Fuentes de datos

- **API de la FIFA** (`api.fifa.com/api/v3`, competición 17, temporada 285023): selecciones, grupos, convocatorias, cuerpo técnico, calendario y partidos (fecha y hora local, formaciones, estadio, ronda), alineaciones, árbitros y cronologías de los 104 partidos.
- **FIFA Data Hub** (`fdh-api.fifa.com`): posesión, estadísticas de partido y power rankings de cada jugador.
- **Premios:** jugador de cada partido y premios del torneo (`scraper/fuentes/premios.json`, Wikipedia en inglés, que cita a la FIFA).
- **Boletos:** soporte oficial de boletos de la FIFA, sitio oficial de hospitalidad de On Location (copia archivada) y prensa, para tipos de boleto, categorías y fases de venta.
- **Estadios:** capacidad de la nota oficial de la FIFA del 10 de junio de 2026; nombre real y dirección de Wikipedia, Wikidata y OpenStreetMap; mapas de bloques de los PNG oficiales de la FIFA.
- **Precios:** aproximados en USD, calibrados con precios observados; detalle en [PRECIOS.md](PRECIOS.md). No son una tarifa oficial.

## Aviso

Las cuentas, órdenes, pagos y boletos son datos simulados. Las contraseñas de `cuenta` son generadas y de prueba. El reparto de las suites de hospitalidad entre las 5 categorías es inventado.
