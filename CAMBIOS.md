# Cambios

## 29 de noviembre de 2026 (el esquema se ajusta al modelo relacional corregido)

- **`estadistica_partido`:** sale del esquema por ahora; se decide el lunes con el profe. La posesión regresa a `partido` (`posesion_local`, `posesion_visitante`). El trabajo hecho quedó respaldado fuera del repo, en `Mundial/respaldo_estadistica_partido`.
- **`asiento`:** nueva columna `estado`, enum `estado_asiento` (`disponible`, `ocupado`), `NOT NULL DEFAULT 'disponible'`. Pasa a `ocupado` cuando se vende.
- **`orden`:** nueva columna `metodo_pago`, enum `metodo_pago` (`visa`, `mastercard`, `apple_pay`, `google_pay`).
- **`cuenta`:** nueva columna `pais varchar(100)`, como atributo y no como FK.
- **`movimiento`:** `monto` ya no admite nulos. En transferencias va en 0 y en reventas debe ser mayor que 0 (CHECK).
- **`lista_precio`:** se quita `zona_delantera`. La zona delantera ahora es una categoría.
- **Catálogo `categoria`:** pasa de 9 a 13 filas. Se agregan "Categoría 1 Delantera", "Categoría 2 Delantera", "Categoría 3 Delantera" (las Front Category de la FIFA) y "Hospitalidad" (suites y palcos).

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
