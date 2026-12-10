# Precios de boletos y hospitalidad (Mundial FIFA 2026)

## 1. Introducción

Los precios cargados en la base de datos son **aproximados en dólares estadounidenses (USD)** y no corresponden a una tarifa oficial publicada íntegramente por la FIFA. Se usa USD porque es la moneda en la que la FIFA cobró a nivel internacional (el manejo de múltiples monedas se descartó del modelo).

Para que los montos reflejen proporciones realistas entre rondas, categorías y sedes, las fórmulas de [precios.json](scraper/fuentes/precios.json) y [precios.js](scraper/precios.js) se calibraron contra precios reales observados (están en `_fuentes.referencias` de [precios.json](scraper/fuentes/precios.json)):

- **Boletos individuales**:
  - Cuartos de final en Los Ángeles (sorteo aleatorio): Categoría 1 en $1,775, Categoría 2 en $1,220 y Categoría 3 en $800.
  - Semifinal en Atlanta: $2,650.
  - Final en Categoría 1: hasta ~$6,730.
  - Fase de grupos en Guadalajara: $215.
  - Inauguración en Ciudad de México: entre $19,000 y $44,000 MXN.
  - Entradas generales desde $60 USD.
- **Hospitalidad (On Location)**: ver la sección 4.

Los boletos se redondean a múltiplos de **5 USD** (mínimo **60 USD**) y la hospitalidad a múltiplos de **25 USD**. El redondeo es a la mitad hacia arriba (862.50 pasa a 865).

## 2. Cómo queda en la base de datos

```text
tipo_boleto ─> detalle_catalogo (tipo + partido) ─> catalogo_precio (+ categoría + fase, precio_base)
                                                          │
cuenta ─> orden ─> detalle_orden (catalogo_precio_id, asiento_id, precio) ─> transaccion ─> boleto ─> movimiento
```

- `tipo_boleto`: 6 tipos (Individual, Boleto de estadio, Boleto de equipo, Single Match, Venue Series, Follow My Team).
- `detalle_catalogo`: los partidos que se venden en cada tipo, una sola vez (UNIQUE tipo y partido). 555 filas.
- `catalogo_precio`: el precio de lista de un partido de un tipo, en una categoría y una fase (UNIQUE detalle, categoría y fase). Ahí vive `precio_base`. 5,251 filas.
- `detalle_orden`: una fila por asiento comprado. Apunta al `catalogo_precio` y guarda `precio`, la copia de `precio_base` al comprar.

**El precio se congela.** `comprar` copia `catalogo_precio.precio_base` en `detalle_orden.precio` y el trigger lo revisa. Si el `precio_base` cambia después, las órdenes ya hechas conservan su precio. El trigger `tg_catalogo_precio` deja cambiar `precio_base` aunque haya órdenes, pero no permite borrar la fila ni cambiar su detalle, categoría o fase si ya está en una orden. El total de una orden es la suma de sus `detalle_orden.precio`.

**Un tipo es de un solo lado.** Individual, Boleto de estadio y Boleto de equipo son normales; Single Match, Venue Series y Follow My Team son de hospitalidad. Una orden no mezcla los dos lados. Los paquetes (estadio, equipo, Venue Series, Follow My Team) no tienen precio propio: el precio es el de cada partido y se compra partido por partido.

El precio no depende del tipo: el mismo partido en la misma categoría y fase cuesta lo mismo en cualquier tipo que lo incluya. Los tipos solo cambian qué partidos, categorías y fases se ofrecen.

## 3. Boletos normales

### Fórmula

El precio de un partido se calcula en [precios.js](scraper/precios.js) (`precioBoleto`): precio base de Categoría 1 de su ronda (o el de inauguración en el partido 1) por los factores de país sede, anfitrión, categoría, zona delantera y fase de venta. Se redondea a múltiplos de 5 y se acota a un mínimo de 60 USD:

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

En el **partido 1** (inauguración en el Estadio Ciudad de México) se usa el precio base de inauguración ($2,450) y **no** se aplica el factor de anfitrión (1.5). En los demás partidos (2 al 104) ese factor se aplica cuando al menos uno de los equipos es `MEX`, `CAN` o `USA`.

### Factores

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

**Factor por categoría y zona delantera.** El `factor_delantera` es **1.25** y aplica a las categorías 1, 2 y 3 (las *Front Category* de la FIFA). La Categoría 4 no tiene variante delantera. En total son 7 categorías normales.

| Categoría | Factor base | Factor delantera | Factor efectivo |
|---|---:|---:|---:|
| Categoría 1 | 1.00 | 1.00 | 1.0000 |
| Categoría 1 Delantera | 1.00 | 1.25 | 1.2500 |
| Categoría 2 | 0.69 | 1.00 | 0.6900 |
| Categoría 2 Delantera | 0.69 | 1.25 | 0.8625 |
| Categoría 3 | 0.45 | 1.00 | 0.4500 |
| Categoría 3 Delantera | 0.45 | 1.25 | 0.5625 |
| Categoría 4 | 0.18 | n. a. | 0.1800 |

**Factor por país sede y anfitrión:**

| Concepto | Valor | Factor |
|---|---|---:|
| País sede: México | `MEX` | 0.80 |
| País sede: Canadá | `CAN` | 0.90 |
| País sede: Estados Unidos | `USA` | 1.00 |
| Juega un anfitrión (`MEX`, `CAN` o `USA`), excepto partido 1 | Sí | 1.50 |
| No juega un anfitrión (o es el partido 1) | No | 1.00 |

**Factor por fase de venta** (las fechas son las de `fase_venta`):

| Fase de venta | Periodo | Factor |
|---|---|---:|
| Sorteo preferente de Visa | 2025-09-10 a 2025-09-19 | 0.85 |
| Sorteo anticipado | 2025-10-27 a 2025-10-31 | 0.92 |
| Sorteo aleatorio | 2025-12-11 a 2026-01-13 | 1.00 |
| Venta de última hora | 2026-04-01 a 2026-07-19 | 1.20 |

La quinta fase, **Hospitalidad** (2025-05-06 a 2026-07-19), no usa este factor: la hospitalidad tiene su propia fórmula (sección 4).

### Qué se carga en `catalogo_precio` por tipo

| Tipo | Partidos | Categorías | Fases | Filas |
|---|---|---|---|---:|
| Individual | los 104 | las normales con bloques en ese partido (hasta 7) | las 4 generales | 2,840 |
| Boleto de estadio | grupos del estadio menos el debut de cada anfitrión, más su primera eliminatoria | Categoría 1 a 3 (sin Delantera) | Visa y anticipado | 504 |
| Boleto de equipo | los 3 de grupos de una selección (72 partidos en total) | Categoría 1 a 3 | Visa y anticipado | 432 |
| Single Match | los 103 sin la final | las 5 de hospitalidad | Hospitalidad | 515 |
| Venue Series | todos los del estadio (4 a 9); el de Nueva York/Nueva Jersey trae la final | las 5 de hospitalidad | Hospitalidad | 520 |
| Follow My Team | los 3 de grupos y el de dieciseisavos de las selecciones no anfitrionas | las 5 de hospitalidad | Hospitalidad | 440 |

Las 2,840 filas de Individual salen de cada partido por las categorías que tienen bloques, por 4 fases. Toronto no tiene Categoría 2 Delantera, y Seattle y Filadelfia no tienen Categoría 3 Delantera.

Total: **5,251 filas** (cifras de [documentacion/BASE_DE_DATOS.md](documentacion/BASE_DE_DATOS.md)). Rango: de 60 a 40,800 USD.

### Ejemplos (fase Sorteo aleatorio)

Con factor de fase `1.00`. En ninguno de los tres se aplica el factor de anfitrión: el partido 1 por regla, y en el 98 (cuartos, Los Ángeles, España y Bélgica) y el 104 (final, Nueva York/Nueva Jersey) no juega un anfitrión.

| Categoría | Partido 1 (Inauguración, CDMX) | Partido 98 (Cuartos, Los Ángeles) | Partido 104 (Final, NY/NJ) |
|---|---:|---:|---:|
| Categoría 1 Delantera | 2,450 | 2,220 | 8,415 |
| Categoría 1 | 1,960 | 1,775 | 6,730 |
| Categoría 2 Delantera | 1,690 | 1,530 | 5,805 |
| Categoría 2 | 1,350 | 1,225 | 4,645 |
| Categoría 3 Delantera | 1,105 | 1,000 | 3,785 |
| Categoría 3 | 880 | 800 | 3,030 |
| Categoría 4 | 355 | 320 | 1,210 |

Máximo normal: Categoría 1 Delantera de la final en Venta de última hora, 6,730 x 1.25 x 1.20 = 10,095. Mínimo: 60.

## 4. Hospitalidad

Cada partido tiene un precio por cada categoría de hospitalidad en la fase Hospitalidad (104 partidos x 5 categorías = 520 precios). Se calculan en `precioHospitalidad` de [precios.js](scraper/precios.js) y se reparten en `catalogo_precio` según el tipo (Single Match, Venue Series y Follow My Team).

```text
precio = redondear_a_25(base * factor_ronda * factor_pais_sede * factor_anfitrion)
```

| Categoría | Base (USD) | De dónde sale |
|---|---:|---|
| Pitchside Lounge | 3,400 | Un partido en SoFi (TicketNews, julio de 2025) |
| VIP | 2,600 | Estimado con la proporción de México |
| Trophy Lounge | 2,250 | Estimado con la proporción de México |
| Champions Club | 2,200 | Un partido en SoFi |
| FIFA Pavilion | 1,350 | Mínimo publicado |

- **País sede:** México 1.30, Canadá 0.90, Estados Unidos 1.00. El de México sale de precios en pesos (Proyecto Puente, agosto de 2025) a unos 18.7 por dólar, tipo de cambio sin verificar.
- **Anfitrión:** 1.50 si juega México, Canadá o Estados Unidos (el mismo factor de los boletos normales).
- **Ronda:** grupos 1.0, dieciseisavos 1.2, octavos 1.5, cuartos 2.2, semifinales 3.5, tercer lugar 1.6 y final 12.0 (de la serie de Nueva York, 73,200 USD, Inside World Football). Las rondas intermedias son supuestos.
- Suite privada y Platinum Access se venden por solicitud, sin precio público: no están en la base.
- El reparto de las suites de los mapas entre las 5 categorías es inventado.
- Los boletos de hospitalidad no se transfieren ni se revenden.

Rango en hospitalidad: de 1,225 (FIFA Pavilion en Canadá, fase de grupos) a 40,800 (Pitchside Lounge en la final).
