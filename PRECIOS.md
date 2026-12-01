# Precios de boletos y hospitalidad (Mundial FIFA 2026)

## 1. Introducción

> **Rama refactorizado (01/12/2026).** Este documento describe las fórmulas de precio, que no cambian. El modelo sí: ya no hay `precio_producto`, `oferta_boleto`, `oferta_boleto_partido`, `hospitalidad`, `hospitalidad_partido` ni `nivel`. Cada categoría de cada partido es una fila de `categoria_partido` (de ahí cuelgan los bloques con sus asientos y los precios) y `precio_partido` guarda el precio de esa categoría en cada fase (3,900 filas: 2,860 de boletos en las 4 fases generales y 1,040 de hospitalidad en la fase Venta de hospitalidad). La hospitalidad son 10 categorías (5 niveles x estándar y Plus) con sus amenidades (`categoria_amenidad`) y sus suites. Los paquetes de la FIFA son grupos de partidos (`paquete` y `paquete_partido`, 127): Boleto de estadio y Boleto específico para un equipo sin descuento (cuestan la suma de sus partidos) y las series de hospitalidad con 10 % de descuento. Al comprar un paquete queda un `detalle_orden` por partido, ligado en `detalle_paquete`.


Los precios cargados en la base de datos son **aproximados en dólares estadounidenses (USD)** y no corresponden a una tarifa oficial publicada íntegramente por la FIFA. Se utilizó USD porque es la moneda en la que la FIFA cobró a nivel internacional (el manejo de múltiples monedas fue descartado del modelo).

Para que los montos reflejen proporciones realistas entre rondas, categorías, sedes y paquetes, las fórmulas definidas en [precios.json](scraper/fuentes/precios.json) y [precios.js](scraper/precios.js) se calibraron contra precios reales observados (documentados en `_fuentes.referencias` de [precios.json](scraper/fuentes/precios.json)):

- **Boletos individuales**:
  - Cuartos de final en Los Ángeles (sorteo aleatorio): Categoría 1 en $1,775, Categoría 2 en $1,220 y Categoría 3 en $800.
  - Semifinal en Atlanta: $2,650.
  - Final en Categoría 1: hasta ~$6,730.
  - Fase de grupos en Guadalajara: $215.
  - Inauguración en Ciudad de México: entre $19,000 y $44,000 MXN.
  - Entradas generales desde $60 USD.
- **Hospitalidad (On Location)**:
  - Paquetes desde ~$1,350 USD por persona.
  - Pitchside Lounge: $4,750 a $5,500 USD.
  - Follow My Team (*Sigue a tu selección*): desde ~$6,750 USD.
  - Venue Series (*Serie de sede*): desde ~$8,275 USD.

Para mantener cifras limpias, los boletos se redondean a múltiplos de **5 USD** (con un mínimo de **60 USD**) y los paquetes de hospitalidad a múltiplos de **25 USD**.

## 2. Modelo de datos

En [01_esquema.sql](esquema/01_esquema.sql), la tabla `precio_producto` funciona como un **supertipo** que concentra el identificador (`precio_producto_id`) y el `precio` (`numeric(10,2)`, siempre mayor a 0). De ella heredan mediante relación 1 a 1 (`precio_producto_id` como `PRIMARY KEY` y `FOREIGN KEY` con `ON DELETE CASCADE`) dos **subtipos** excluyentes:

- `oferta_boleto`: representa el precio de un boleto por `tipo_boleto` (enum con los nombres de la FIFA: `partido_individual` = Boleto para un partido individual, `estadio` = Boleto de estadio, `equipo` = Boleto específico para un equipo), `categoria_id` y `fase_venta_id`. Los partidos que cubre van en la tabla asociativa `oferta_boleto_partido` (`precio_producto_id`, `partido_venta_id`): uno para el individual, varios para los abonos.
- `hospitalidad`: representa un producto de hospitalidad identificado por `nivel_id`, `paquete_id`, `version` (`estandar` o `plus`) y un `nombre` único.

De la misma forma, como un paquete de hospitalidad puede incluir desde uno hasta nueve partidos, la tabla intermedia `hospitalidad_partido` (`precio_producto_id`, `partido_venta_id`) registra exactamente a qué partidos da acceso cada producto. Al momento de la compra, `detalle_orden` apunta a `precio_producto(precio_producto_id)` y conserva el costo pagado en `precio_unitario`.

```text
+--------------------------+
|     precio_producto      |
|--------------------------|
| PK precio_producto_id    |
|    precio                |
+------------+-------------+
             |
             +-----------------------------------+
             | 1:1                               | 1:1
             v                                   v
+--------------------------+       +--------------------------+
|      oferta_boleto       |       |       hospitalidad       |
|--------------------------|       |--------------------------|
| PK,FK precio_producto_id |       | PK,FK precio_producto_id |
|    tipo_boleto           |       | FK nivel_id              |
| FK categoria_id          |       | FK paquete_id            |
| FK fase_venta_id         |       |    version               |
+------------+-------------+       |    nombre                |
             | 1:N                 +------------+-------------+
             v                                  | 1:N
+--------------------------+                    v
|  oferta_boleto_partido   |       +--------------------------+
|--------------------------|       |   hospitalidad_partido   |
| PK,FK precio_producto_id |       |--------------------------|
| PK,FK partido_venta_id   |       | PK,FK precio_producto_id |
+--------------------------+       | PK,FK partido_venta_id   |
                                   +--------------------------+
```

## 3. Ofertas de boletos

### Fórmula de cálculo

El precio de un boleto de un partido se calcula en [precios.js](scraper/precios.js) multiplicando el precio base de Categoría 1 según la ronda (o el precio especial de inauguración para el partido 1) por los factores de país sede, participación de anfitrión, categoría, zona delantera y fase de venta. El resultado se redondea al múltiplo de 5 más cercano y se acota a un mínimo de 60 USD:

```text
precio = max(60, redondear_a_5(
    precio_Cat1_por_ronda
    * factor_pais_sede
    * factor_si_juega_anfitrion
    * factor_categoria
    * factor_delantera
    * factor_fase
))
```

En el **partido 1** (inauguración en el Estadio Ciudad de México, donde juega México) se utiliza el precio base específico de inauguración ($2,450 USD) y **no** se vuelve a aplicar el `factor_anfitrion_juega` (1.5). En todos los demás partidos (2 al 104), dicho factor sí se aplica cuando al menos uno de los equipos es `MEX`, `CAN` o `USA`.

### Factores utilizados

**Precio base de Categoría 1 por ronda:**

| Ronda | Precio base Cat 1 (USD) |
|---|---:|
| Fase de grupos (general) | 450 |
| Partido 1 (Inauguración) | 2,450 |
| Dieciseisavos de final | 700 |
| Octavos de final | 1,000 |
| Cuartos de final | 1,775 |
| Semifinales | 2,650 |
| Partido por el tercer lugar | 1,100 |
| Final | 6,730 |

**Factor por categoría y zona delantera:**

El `factor_delantera` es **1.25** y aplica únicamente a las categorías 1, 2 y 3 (equivalentes a *Front Category 1, 2 y 3* de la FIFA). La Categoría 4 no tiene variante delantera.

| Categoría | Factor base | Factor delantera | Factor efectivo |
|---|---:|---:|---:|
| Categoría 1 | 1.00 | 1.00 | 1.0000 |
| Categoría 1 Delantera | 1.00 | 1.25 | 1.2500 |
| Categoría 2 | 0.69 | 1.00 | 0.6900 |
| Categoría 2 Delantera | 0.69 | 1.25 | 0.8625 |
| Categoría 3 | 0.45 | 1.00 | 0.4500 |
| Categoría 3 Delantera | 0.45 | 1.25 | 0.5625 |
| Categoría 4 | 0.18 | — | 0.1800 |

**Factor por país sede y participación de anfitrión:**

| Concepto | Valor | Factor |
|---|---|---:|
| País sede: México | `MEX` | 0.80 |
| País sede: Canadá | `CAN` | 0.90 |
| País sede: Estados Unidos | `USA` | 1.00 |
| Juega un anfitrión (`MEX`, `CAN` o `USA`), excepto partido 1 | Sí | 1.50 |
| No juega un anfitrión (o es el partido 1) | No | 1.00 |

**Factor por fase de venta:**

| Fase de venta | Periodo | Factor |
|---|---|---:|
| Sorteo preferente de Visa | 2025-09-10 a 2025-09-19 | 0.85 |
| Sorteo anticipado | 2025-10-27 a 2025-10-31 | 0.92 |
| Sorteo aleatorio | 2025-12-11 a 2026-01-13 | 1.00 |
| Venta de última hora | 2026-04-01 a 2026-07-19 | 1.20 |

### Tipos de boleto

Se modelan 3 tipos de boleto (`investigacion/compra_boletos_notas.md`, sección 3.1). Cada uno es un valor del enum `tipo_boleto` y sus reglas están en `boletos.tipos` de [precios.json](scraper/fuentes/precios.json). Un abono cuesta la suma de los precios de sus partidos en esa categoría y fase (la FIFA los vendía al precio de cada partido). El boleto condicional de la FIFA (para aficionados de una selección en eliminatorias) se descartó junto con las categorías de aficionados.

| Tipo | Partidos que cubre | Categorías | Fases | Productos | Desde (USD) | Hasta (USD) |
|---|---|---|---|---:|---:|---:|
| `partido_individual` | 1 partido (los 104) | Las que tienen bloques en ese partido (de las 7 con asientos) | Las 4 generales | 2,860 | 60 | 10,095 |
| `estadio` | Partidos de grupos del estadio menos el debut de cada anfitrión, más su primera eliminatoria (Guadalajara no tiene) | 1 a 3 | Visa y anticipado | 96 | 625 | 3,040 |
| `equipo` | Los 3 partidos de grupos de una selección (las 48) | 1 a 3 | Visa y anticipado | 288 | 450 | 2,795 |

En total son **3,244 ofertas de boleto** y **4,228 filas en `oferta_boleto_partido`**.

### Cobertura en `oferta_boleto`

De las 8 categorías y 5 fases registradas en [catalogos.json](scraper/fuentes/catalogos.json), los boletos individuales cubren cada partido x las categorías con bloques en su estadio x 4 fases generales = **2,860 filas**. Son 7 categorías en casi todos los estadios; BMO Field (Toronto) no tiene bloques de Categoría 2 Delantera ni Gillette Stadium (Boston) de Categoría 3 Delantera, así que esos partidos llevan 6.

- **Categoría sin `oferta_boleto`**:
  - La categoría `Hospitalidad`, porque sus lugares se comercializan a través de productos propios en la tabla `hospitalidad`.
- **Fase sin `oferta_boleto`**:
  - `Aficionados de federaciones clasificadas de última hora` (2026-04-01 a 2026-04-21), debido a que corresponde a asignaciones gestionadas por federaciones nacionales y no a las zonas de venta general.

### Ejemplos de precios por partido (fase Sorteo aleatorio)

Con factor de fase `1.00`, los precios generados en [27_seed_precio_producto.sql](datos_semilla/venta/27_seed_precio_producto.sql) y [28_seed_oferta_boleto.sql](datos_semilla/venta/28_seed_oferta_boleto.sql) para tres partidos representativos son:

| Categoría | Partido 1 (Inauguración, CDMX) | Partido 98 (Cuartos, Los Ángeles) | Partido 104 (Final, NY/NJ) |
|---|---:|---:|---:|
| Categoría 1 Delantera | 2,450 | 2,220 | 8,415 |
| Categoría 1 | 1,960 | 1,775 | 6,730 |
| Categoría 2 Delantera | 1,690 | 1,530 | 5,805 |
| Categoría 2 | 1,350 | 1,225 | 4,645 |
| Categoría 3 Delantera | 1,105 | 1,000 | 3,785 |
| Categoría 3 | 880 | 800 | 3,030 |
| Categoría 4 | 355 | 320 | 1,210 |

## 4. Hospitalidad

### Niveles y versiones

La oferta pública de hospitalidad combina **5 niveles** con **2 versiones** (`estandar` y `plus`), lo que produce **10 variantes** por cada paquete o partido elegible. El factor de la versión `estandar` es `1.00` y el de `plus` es `1.15`.

| Nivel | Precio base por persona (USD) | Versiones disponibles |
|---|---:|---|
| Pitchside Lounge | 4,750 | Estándar, Plus |
| VIP | 3,000 | Estándar, Plus |
| Trophy Lounge | 2,250 | Estándar, Plus |
| Champions Club | 1,650 | Estándar, Plus |
| FIFA Pavilion | 1,350 | Estándar, Plus |

### Paquetes con producto y alcance de partidos

De los 7 paquetes del catálogo (`paquete`), **5 generan productos** en `hospitalidad` y `hospitalidad_partido`:

1. **Partido individual**: un producto por partido (10 variantes cada uno) para los 103 partidos del torneo, excluyendo la final (1,030 productos).
2. **Serie de sede**: un producto por cada uno de los 16 estadios con todos sus partidos excepto la final, lo que equivale a entre 4 y 9 partidos según la sede (160 productos).
3. **Sigue a tu selección**: un producto por cada una de las 45 selecciones no anfitrionas con sus 3 partidos de fase de grupos (450 productos).
4. **Serie multipartido**: el paquete *"Estados Unidos y la final"*, que agrupa los 3 partidos de fase de grupos de Estados Unidos más la final, es decir, 4 partidos (10 productos).
5. **Camino a la final**: el paquete *"Semifinales y final"*, que incluye las 2 semifinales y la final, es decir, 3 partidos (10 productos).

### Paquetes sin producto

Los otros 2 paquetes del catálogo no generan filas en `precio_producto` ni en `hospitalidad`:

- **Suite privada**: se contrata por grupo y bajo solicitud directa.
- **Platinum Access**: es la oferta personalizada más exclusiva, también disponible únicamente por solicitud y sin precio público.

### Fórmula del precio por persona

Para calcular el precio de un paquete, primero se determina el precio por persona de cada partido incluido:

```text
precio_partido = base_nivel * factor_version * factor_ronda * factor_pais_sede * factor_anfitrion
```

Donde `factor_version` es `1.00` (`estandar`) o `1.15` (`plus`), `factor_pais_sede` es el mismo que en boletos (`0.80` México, `0.90` Canadá, `1.00` Estados Unidos) y `factor_anfitrion` es `1.50` si juega `MEX`, `CAN` o `USA` (en hospitalidad sí aplica en todos los partidos, incluido el partido 1). Los multiplicadores por ronda son:

| Ronda | Factor ronda (hospitalidad) |
|---|---:|
| Fase de grupos | 1.0 |
| Dieciseisavos de final | 1.2 |
| Octavos de final | 1.5 |
| Cuartos de final | 2.2 |
| Semifinales | 3.5 |
| Partido por el tercer lugar | 1.6 |
| Final | 6.0 |

Cuando el paquete incluye más de un partido, se suman los precios individuales de sus partidos y se aplica un **10 % de descuento** (`suma * 0.9`). Finalmente, el monto se redondea al múltiplo de **25 USD** más cercano.

### Resumen por paquete y ejemplos

De acuerdo con [27_seed_precio_producto.sql](datos_semilla/venta/27_seed_precio_producto.sql), [30_seed_hospitalidad.sql](datos_semilla/venta/30_seed_hospitalidad.sql) y [31_seed_hospitalidad_partido.sql](datos_semilla/venta/31_seed_hospitalidad_partido.sql), los resultados por paquete son:

| Paquete | Productos | Partidos por producto | Desde (USD) | Hasta (USD) |
|---|---:|---:|---:|---:|
| Partido individual | 1,030 | 1 | 1,075 | 19,125 |
| Sigue a tu selección | 450 | 3 | 3,150 | 17,200 |
| Serie de sede | 160 | 4 a 9 | 4,075 | 60,950 |
| Serie multipartido | 10 | 4 | 12,750 | 51,625 |
| Camino a la final | 10 | 3 | 15,800 | 63,900 |

Ejemplos de los productos de mayor precio en el catálogo generado:

- `Pitchside Lounge Plus · Camino a la final · Semifinales y final`: **63,900 USD** (3 partidos).
- `Pitchside Lounge Plus · Serie de sede · Estadio Dallas`: **60,950 USD** (9 partidos).
- `Pitchside Lounge Plus · Serie multipartido · Estados Unidos y la final`: **51,625 USD** (4 partidos).

## 5. Totales

| Tabla | Filas generadas | Precio mínimo (USD) | Precio máximo (USD) |
|---|---:|---:|---:|
| `oferta_boleto` | 3,244 | 60 | 10,095 |
| `oferta_boleto_partido` | 4,228 | — | — |
| `hospitalidad` | 1,660 | 1,075 | 63,900 |
| `precio_producto` | 4,904 | 60 | 63,900 |
| `hospitalidad_partido` | 3,480 | — | — |

## 6. Notas de operación en el modelo

- **Asientos de hospitalidad en los mapas**: los lugares reservados para hospitalidad corresponden a los bloques de `bloque_categoria` etiquetados con la categoría `Hospitalidad` (las suites y palcos sin color de categoría en los mapas oficiales de los estadios).
- **Fase de venta de los boletos**: la venta simulada usa las 4 fases generales (no la de aficionados de federaciones). Cada orden se compra con el precio de la fase en la que cae su fecha, siempre con un asiento exacto, por medio del procedimiento `comprar` (`esquema/03_venta.sql`).
- **Precio histórico en la orden**: la columna `precio` de `detalle_orden` guarda el precio vigente del producto al momento de la compra, por lo que las órdenes registradas conservan su monto original independientemente de otras fases o de movimientos posteriores de transferencia o reventa.
