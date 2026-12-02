# Cambios

## 2 de diciembre de 2026 (módulo de ventas nuevo)

- **Paquetes:** `tipo_boleto` pasa de enum a tabla (6 valores). `paquete` es el abono concreto o el único `Individual`, y `detalle_paquete` sus partidos.
- **Precio:** la nueva `oferta_boleto` guarda un precio por partido, categoría y fase (UNIQUE). Un paquete cuesta la suma de sus partidos; se quita el 10 % de las series de hospitalidad.
- **Hospitalidad como categoría:** 5 categorías con `categoria.hospitalidad`, sin versión plus, y la fase Hospitalidad (06/05/2025 a 19/07/2026). El reparto de las suites entre las 5 es inventado. Precios de hospitalidad ajustados.
- **Salen:** `oferta_precio`, `oferta_hospitalidad`, `hospitalidad_partido`, `oferta_boleto_partido`, `nivel`, `amenidad`, `nivel_amenidad` y el enum `version_nivel`.
- **`asiento`:** sin llave a la oferta. La muestra sube a 21,403 porque cada categoría de hospitalidad tiene asientos.
- **`detalle_orden`:** un detalle por partido, con `paquete_id` y `oferta_boleto_id`; sin `cantidad` ni `precio_unitario` (se calculan) y sin el límite de 1 a 4. UNIQUE (orden, paquete, oferta): repetir la compra agrega boletos al mismo detalle.
- **`comprar`:** nuevos parámetros (paquete y oferta). Cuida las fases y categorías de cada tipo.
- **Venta de prueba:** 250 órdenes, 537 detalles, 981 boletos, 11 movimientos y 1,637,390 USD. El ejemplo del profe es FWC26-00000074.
- **`DROP` inicial:** también borra las tablas de los modelos de venta anteriores (`producto`, `lista_precio`, `lista_precio_partido` y las de `refactorizado`).
- **`orden.numero_operacion`:** varchar(20) NOT NULL UNIQUE, 12 dígitos (CHECK): el número de operación del pago. `comprar` lo recibe; una orden tiene un solo pago. En las órdenes de prueba es inventado.
- **Premios en `evento` y `cronologia`:** 9 eventos nuevos (jugador del partido; Balón y Bota de Oro, Plata y Bronce; Guante de Oro; Mejor Jugador Joven) y 112 filas al final de `cronologia`, sin minuto. Los del torneo van en la final. No hay tablas nuevas; el Fair Play sigue descartado.
- **Validaciones:** 67 reglas, ajustadas al modelo nuevo y a los premios.
- **Seeds:** cambian de número; los datos de partidos y cuentas son los mismos.

## 1 de diciembre de 2026

- **Rama modulo_ventas (idea del usuario):** `precio_producto` pasa a `oferta_precio` y `hospitalidad` a `oferta_hospitalidad` (`oferta_boleto`, `oferta_boleto_partido` y `hospitalidad_partido` igual). Cada asiento tiene su oferta (`asiento.oferta_precio_id`, su precio base): el script de asientos le da una oferta inicial (última hora de su partido y categoría; en hospitalidad, Pitchside Lounge estándar) y la venta aparta los asientos de cada oferta vendida; `comprar` toma los asientos de la oferta comprada. Dos validaciones nuevas (63).
- **Venta de prueba (las dos ramas):** 100 órdenes de `scraper/casos_venta.js` (casos de 1 a 4 líneas, mismo partido en varias categorías, paquetes de boletos y de hospitalidad, cuentas con varias órdenes) y 11 movimientos. Catálogo: `pruebas/casos_venta.md`. El ejemplo del profe (los 3 partidos de México) es la orden FWC26-00000025.
- **Series de hospitalidad:** cada partido a su precio individual (redondeado a 25) y la serie con el 10 % de descuento sobre la suma, sin volver a redondear.

- **`producto` pasa a `precio_producto`** (y `producto_id` a `precio_producto_id` en todas las tablas, constraints y en `plan_venta`): la tabla guarda el precio, no el producto. Sigue siendo el conector entre `detalle_orden` y sus subtipos `oferta_boleto` y `hospitalidad`. Seed `27_seed_precio_producto.sql`. La página "Flujo de venta V5" se perdió al guardar draw.io (estaba abierto); el boceto vigente es la "Página-10" del usuario.
- **Nombres de la venta (revisión del profe):** `lista_precio` pasa a `oferta_boleto` y `lista_precio_partido` a `oferta_boleto_partido`, con sus constraints (guardan la combinación tipo de boleto, categoría y fase; el precio está en `producto`). `detalle_orden.precio` pasa a `precio_unitario` (`ck_detalle_orden_precio_unitario`). `precio_producto` queda como el conector entre `detalle_orden` y sus dos subtipos (`oferta_boleto` y `hospitalidad`). Seeds `28_seed_oferta_boleto.sql` y `29_seed_oferta_boleto_partido.sql`.
- **Diagrama:** páginas nuevas "Modelo Relacional V5" (la V4 con los nombres nuevos) y "Flujo de venta V5" (cajas y flechas: Producto entre Detalle_Orden y sus dos subtipos, Hospitalidad conectada, sin la liga Asiento → Oferta_Boleto).

## 30 de noviembre de 2026

- **Recorte de datos (revisión del profe):** ya no se insertan millones de registros. `cuenta` baja a 2,000 (un archivo, mismo reparto por país). `asiento` baja a 14,747: en cada partido solo la primera fila del primer bloque de cada categoría (`muestra` en `scraper/fuentes/filas.json`); `bloque_categoria` sigue completo. La venta baja a 2,000 órdenes (2,594 líneas, 7,269 boletos, 586 movimientos), sin pasar del 80 % de los asientos de cada categoría en cada partido. La carga completa tarda segundos.
- **Órdenes de varios partidos:** `comprar` ya no crea siempre una orden nueva: si recibe `p_orden_id`, agrega el detalle a esa orden (misma cuenta, fecha y método de pago; sin repetir producto). El plan de venta tiene órdenes de 2 y 3 líneas con partidos de grupos de una misma selección, cada uno con su categoría y su cantidad (439 órdenes). `plan_venta` tiene la columna `orden`.
- **Consultas:** `consultas/resumen_orden.sql` (resumen de la orden por partido: boletos, precio por boleto, subtotal, total y asientos) y `consultas/compras_varios_partidos.sql`.
- **Validaciones:** se cambian las de capacidad completa y 80 % exacto por las de la muestra y el tope de 80 %, y una nueva: una orden no repite producto (61 reglas).
- **Power rankings en `alineacion`:** ataque, creatividad y defensa ya tienen los datos de la FIFA (FIFA Data Hub, `/v1/powerranking/match/{IdIFES}.json`), truncados a 2 decimales como en la página. 2,679 de las 5,323 filas tienen puntuación: los jugadores de campo que jugaron en los 104 partidos. Los suplentes que no entraron siguen en 0.
- **Dos columnas nuevas en `alineacion` para los arqueros:** `defensa_porteria` y `con_posesion` (numeric(4,2), 0 por defecto, CHECK 0 a 10 dentro de `ck_alineacion_puntuacion`), las dos métricas que la FIFA da a los arqueros ("Defensa de la portería" y "Con la posesión del balón"). 213 arqueros con puntuación. Dos validaciones nuevas: cada equipo de cada partido tiene power rankings de 10 jugadores de campo y un arquero por lo menos, y cada métrica es solo de su tipo de jugador (60 reglas). Se actualizaron el diagrama relacional (página Modelo Relacional V4) y el diccionario de datos v2.
- **Venta con procedimientos almacenados:** nuevo `esquema/03_venta.sql` con `comprar`, `transferir`, `revender`, `responder_movimiento` y la función `dueno_boleto`, más 3 índices `ix_` (asientos disponibles, boletos por detalle y movimientos por boleto). Toda compra y todo movimiento pasa por ellos, que validan las reglas que las constraints no cubren.
- **Venta simulada:** se vende el 80 % de cada estadio en cada partido (ya no la asistencia), en todas las fases menos la de aficionados de federaciones, con los 3 tipos de boleto y la hospitalidad. Nuevo `scraper/venta.js` + `fuentes/venta.json`; el plan va en `32_seed_plan_venta_01..11.sql` y `34_genera_venta.sql` lo compra. Datos: 2,059,523 órdenes, 5,463,175 boletos y 489,470 movimientos. El script de asientos pasa a `33_genera_asiento.sql` y la carga completa tarda cerca de 1 h 45 min.
- **Validaciones:** 7 reglas nuevas de venta (58 en total).
- **Nombres de la FIFA en `tipo_boleto`:** `individual` pasa a `partido_individual` (Boleto para un partido individual), `abono_sede` a `estadio` (Boleto de estadio) y `abono_seleccion` a `equipo` (Boleto específico para un equipo).
- **Validaciones:** nuevo `pruebas/validaciones.sql` con 51 reglas que las constraints no cubren (subtipos, partidos, alineación, cronología, arbitraje, asientos, precios y venta). Cada regla cuenta sus violaciones; todas deben dar 0. Las reglas se armaron con ayuda de Antigravity.
- **Se quitan las 4 categorías de aficionados de selección** del catálogo `categoria` (queda con 8) **y el boleto condicional** (era solo para esos aficionados). No tenían bloques en los mapas.
- **Tipos de boleto:** nuevo enum `tipo_boleto` (`individual`, `abono_sede`, `abono_seleccion`) en `lista_precio`, que deja de tener `partido_venta_id`. Los partidos de cada lista de precios van en la nueva tabla asociativa `lista_precio_partido` (`producto_id`, `partido_venta_id`), como `hospitalidad_partido`. Se quita el UNIQUE (partido, categoría, fase) de `lista_precio`.
- **Datos:** `lista_precio` pasa a 3,244 (2,860 individuales, 96 abonos de sede y 288 abonos de selección), `lista_precio_partido` tiene 4,228 y `producto` 4,904. Solo hay precio para las categorías con bloques en cada partido (Toronto no tiene Categoría 2 Delantera ni Boston Categoría 3 Delantera). Los seeds de hospitalidad pasan a 30 y 31, y el script de asientos a `32_genera_asiento.sql`.

## 29 de noviembre de 2026 (el esquema se ajusta al modelo relacional corregido)

- **Bloques y asientos con datos:** `bloque_categoria` tiene 49,190 filas, los bloques de los mapas oficiales de la FIFA de cada estadio en cada uno de sus partidos (`scraper/fuentes/bloques.json`). `asiento` tiene 6,828,969, generados con `generate_series` (`26_genera_asiento.sql`). Cada partido suma exacto la capacidad FIFA de su estadio.
- **Reglas de los asientos** (`scraper/fuentes/filas.json`):
  - Filas por anillo según las guías de asientos de cada estadio.
  - Suites de 16 plazas.
  - Bloques con dos categorías: mitad y mitad, la más cara al frente.
  - Delantera: las 5 primeras filas de los bloques de Categoría 1, 2 y 3 con 15 filas o más.
  - Accesibles: 8 asientos de la última fila.
- **Cuentas:** 2,183,490 compradores generados, que no son personas reales: 25 % México, 25 % Canadá y 50 % Estados Unidos. Van en 10 archivos de 200,000 y uno de 183,490 (`26_seed_cuenta_01.sql` … `_11.sql`); el último lote se agregó al final sin cambiar las cuentas anteriores. Los asientos pasan a `27_genera_asiento.sql`.
- **Boletos (para después):** el profe pidió no vender todos los asientos. Los vendidos por partido serán `partido.asistencia` (6,810,966 en total).
- **Precios (aproximados, en USD):** `producto` (4,572), `lista_precio` (2,912: cada partido, las 7 categorías con asientos y las 4 fases generales) y `hospitalidad` (1,660 paquetes en 5 niveles, 2 versiones y 5 paquetes), con `hospitalidad_partido` (3,480). Las reglas están en `scraper/fuentes/precios.json` y se explican en `PRECIOS.md`. El script de asientos pasa a `31_genera_asiento.sql`.
- **Formato de fila:** uno solo para todos los estadios, numérico (1, 2, 3…) o letras (A … Z, AA, BB…), según `formato_fila`.
- **`estadistica_partido`:** sale del esquema por ahora; se decide el lunes con el profe. La posesión regresa a `partido` (`posesion_local`, `posesion_visitante`). El trabajo hecho quedó respaldado fuera del repo, en `Mundial/respaldo_estadistica_partido`.
- **`asiento`:** nueva columna `estado`, enum `estado_asiento` (`disponible`, `ocupado`), `NOT NULL DEFAULT 'disponible'`. Pasa a `ocupado` cuando se vende.
- **`orden`:** nueva columna `metodo_pago`, enum `metodo_pago` (`visa`, `mastercard`, `apple_pay`, `google_pay`).
- **`cuenta`:** nueva columna `pais varchar(100)`, como atributo y no como FK.
- **`movimiento`:** `monto` ya no admite nulos. En transferencias va en 0 y en reventas debe ser mayor que 0 (CHECK).
- **`lista_precio`:** se quita `zona_delantera`. La zona delantera ahora es una categoría.
- **`bloque_categoria`:** el UNIQUE pasa de (partido_venta_id, nombre) a (partido_venta_id, nombre, categoria_id). Un bloque puede tener varias categorías en el mismo partido: por ejemplo, el 101 con sus primeras filas como "Categoría 1 Delantera" y el resto como "Categoría 1". Que las filas no se repitan entre categorías queda a cargo del generador.
- **`asiento`:** nueva columna `accesible boolean NOT NULL DEFAULT false`. Solo va en asiento; si un bloque tiene lugares accesibles se calcula. Al generar los asientos: los bloques accesibles con nombre propio (como 109A en Toronto) van completos en true; en los bloques normales con ♿ en el mapa se marcan 8 lugares de la última fila (supuesto).
- **`asiento.numero`:** pasa de `smallint` a `integer`, para usarlo en la función de compra de boletos sin castear.
- **Catálogo `categoria`:** queda en 12 filas. Se agregan "Categoría 1 Delantera", "Categoría 2 Delantera", "Categoría 3 Delantera" (las Front Category de la FIFA) y "Hospitalidad" (suites y palcos), y se quita "Accesibilidad" porque la accesibilidad va en `asiento.accesible`.

## 28 de noviembre de 2026 (V4, observaciones del profe)

- **Premio Fair Play:** descartado. La alineación se queda como está.
- **Tabla `bloque`:** eliminada. Los asientos ahora se generan por partido y no por estadio: Boleto → Asiento → Bloque_Categoria → Partido_Venta.
  - `bloque_categoria`: partido_venta_id, categoria_id y nombre del bloque. UNIQUE (partido_venta_id, nombre).
  - `asiento`: bloque_categoria_id, fila y numero. UNIQUE (bloque_categoria_id, fila, numero).
  - `boleto`: detalle_orden_id y asiento_id. UNIQUE (asiento_id).
- **Nueva tabla `estadistica_partido`:** una fila por partido y selección, PK (partido_id, seleccion_id), 208 filas.
  - Solo guarda las estadísticas oficiales del FIFA Data Hub que no se pueden calcular con la cronología (posesión, pases, remates a puerta, internadas, rupturas de línea, presiones, etc.).
  - `posesion_local` y `posesion_visitante` salieron de `partido` y pasaron aquí.
  - Lo que sí se calcula con la cronología no se guarda: goles, tarjetas, córners, fueras de juego, asistencias, remates totales, penales y autogoles.
- **Power rankings:** ataque, creatividad y defensa son columnas de `alineacion`.
  - Primero se propuso una tabla aparte, `puntuacion_jugador`. Se juntó con `alineacion` porque tenía la misma llave (relación 1 a 1).
  - Son `numeric(4,2) NOT NULL DEFAULT 0` con CHECK de 0 a 10. Sin nulos: van en 0 hasta encontrar la fuente de la FIFA, que se scrapeará en una rama aparte.
- **Datos de venta:** no se generan. Las tablas de venta quedan vacías hasta tener los mapas reales de los estadios.
