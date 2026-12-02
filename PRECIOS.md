# Precios de boletos y hospitalidad (Mundial FIFA 2026)

## 1. Introducción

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
  - Ver la sección 4.

Para mantener cifras limpias, los boletos se redondean a múltiplos de **5 USD** (con un mínimo de **60 USD**) y la hospitalidad a múltiplos de **25 USD**.

## 2. Modelo de datos

`oferta_boleto(partido_venta_id, categoria_id, fase_venta_id, precio)` guarda un solo precio por partido, categoría y fase (UNIQUE). `paquete` y `detalle_paquete` no guardan precio: un paquete cuesta la suma de las ofertas de sus partidos en la misma categoría y fase. `detalle_orden` apunta al paquete y a la oferta; el precio de una oferta ya vendida no se modifica.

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

| Tipo | Partidos | Categorías | Fases | Paquetes | Por persona desde (USD) | Hasta (USD) |
|---|---|---|---|---:|---:|---:|
| individual | el de la oferta | todas | 4 generales y Hospitalidad | 1 | 60 | 40,800 |
| estadio | grupos del estadio menos el debut de cada anfitrión, más su primera eliminatoria | 1 a 3 | Visa y anticipado | 16 | 625 | 3,040 |
| equipo | los 3 de grupos de una selección | 1 a 3, o hospitalidad si no es anfitrión | Visa y anticipado, o Hospitalidad | 48 | 450 | 2,795 (sin hospitalidad) |
| serie de sede | todos los del estadio menos la final | hospitalidad | Hospitalidad | 16 | 7,350 | 42,150 |
| serie multipartido | los 3 de Estados Unidos y la final | hospitalidad | Hospitalidad | 1 | 22,275 | 56,100 |
| camino a la final | semifinales y final | hospitalidad | Hospitalidad | 1 | 25,650 | 64,600 |

Las categorías normales tienen **2,860 ofertas** (cada partido x las categorías con bloques x 4 fases; Toronto no tiene Categoría 2 Delantera ni Boston Categoría 3 Delantera). La fase de aficionados de federaciones no lleva ofertas.

### Ejemplos de precios por partido (fase Sorteo aleatorio)

Con factor de fase `1.00`, los precios generados en [26_seed_oferta_boleto.sql](datos_semilla/venta/26_seed_oferta_boleto.sql) para tres partidos representativos son:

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

Cada partido tiene una oferta por categoría de hospitalidad en la fase Hospitalidad: **520 ofertas**.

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
- **Anfitrión:** 1.50 si juega México, Canadá o Estados Unidos.
- **Ronda:** grupos 1.0, dieciseisavos 1.2, octavos 1.5, cuartos 2.2, semifinales 3.5, tercer lugar 1.6 y final 12.0 (de la serie de Nueva York, 73,200 USD, Inside World Football). Las rondas intermedias son supuestos.
- Suite privada y Platinum Access se venden por solicitud, sin precio público: no están en la base.
- El reparto de las suites de los mapas entre las 5 categorías es inventado.
- Los boletos de hospitalidad no se transfieren ni se revenden.

## 5. Totales

| Tabla | Filas | Mínimo (USD) | Máximo (USD) |
|---|---:|---:|---:|
| `oferta_boleto`, categorías normales | 2,860 | 60 | 10,095 |
| `oferta_boleto`, hospitalidad | 520 | 1,225 | 40,800 |
| `paquete` | 83 | — | — |
| `detalle_paquete` | 338 | — | — |
