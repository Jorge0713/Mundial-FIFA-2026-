Audité `mundial_venta` en PostgreSQL con la sesión en modo de solo lectura, al **8 de diciembre de 2026**. Leí los dos archivos de esquema, las 88 reglas, el README y los ocho JSON de `scraper/fuentes`. Usé consultas `SELECT` contra la base y lecturas de archivos. No ejecuté el script de validaciones, que crea tablas temporales, ni modifiqué archivos o datos.

**El hallazgo de mayor impacto es de precios.** Cuatro tarifas quedaron 5 USD por debajo del redondeo documentado. Afectan a **8 077 boletos pagados**, con una diferencia de **40 385 USD** en la simulación. La contabilidad interna cuadra al centavo porque el catálogo, el detalle y el cobro reproducen el mismo precio. También encontré dos movimientos pendientes meses después del partido y un sesgo de asignación que deja casi todos los bloques completamente llenos o vacíos.

## 1. Cuatro tarifas se redondearon hacia abajo y llegaron al cobro — Alta

En los octavos de final disputados en Estados Unidos sin una selección anfitriona, el boleto Individual de Categoría 2 Delantera en el Sorteo aleatorio parte de **1 000 × 0,69 × 1,25 = 862,50 USD**. Al redondear al múltiplo de 5 con la convención de mitad hacia arriba del generador, corresponden **865 USD**. Estas cuatro tarifas quedaron en **860 USD**. La regla 47 compara el detalle con el catálogo y la 62 comprueba que el precio sea múltiplo de 5. Ambas condiciones se cumplen a 860 USD. [Fórmula y factores](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/precios.json) · [Implementación del redondeo](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/precios.js)

| Partido | Precio cargado | Precio según fórmula | Boletos pagados | Diferencia |
|---|---:|---:|---:|---:|
| M89 | 860 USD | 865 USD | 2 962 | 14 810 USD |
| M91 | 860 USD | 865 USD | 1 907 | 9 535 USD |
| M93 | 860 USD | 865 USD | 2 514 | 12 570 USD |
| M95 | 860 USD | 865 USD | 694 | 3 470 USD |
| **Total** | | | **8 077** | **40 385 USD** |

```sql
WITH tarifa AS (
  SELECT cp.catalogo_precio_id, p.partido_id, cp.precio_base,
         5 * round(1000 * 0.69 * 1.25 / 5) AS esperado
  FROM catalogo_precio cp JOIN detalle_catalogo dc USING (detalle_catalogo_id)
  JOIN partido p USING (partido_id) JOIN estadio e USING (estadio_id)
  JOIN ciudad_sede cs USING (ciudad_sede_id) JOIN anfitrion h USING (anfitrion_id)
  JOIN pais pa USING (pais_id) JOIN seleccion l ON l.seleccion_id = p.local_id
  JOIN seleccion v ON v.seleccion_id = p.visitante_id
  WHERE p.ronda_id = 3 AND pa.codigo = 'USA' AND cp.categoria_id = 4
    AND cp.fase_venta_id = 3 AND dc.tipo_boleto_id = 1
    AND l.codigo NOT IN ('CAN','MEX','USA') AND v.codigo NOT IN ('CAN','MEX','USA')
)
SELECT x.partido_id, x.precio_base, x.esperado, count(*) AS vendidos,
       sum(x.esperado - d.precio) AS diferencia_usd
FROM tarifa x JOIN detalle_orden d USING (catalogo_precio_id) JOIN orden o USING (orden_id)
WHERE x.precio_base <> x.esperado AND o.estado = 'pagada'
GROUP BY x.partido_id, x.precio_base, x.esperado ORDER BY x.partido_id;
```

1. `tarifa` identifica el país de la sede, la ronda y las dos selecciones. Los filtros eligen el producto al que se aplican exactamente esos factores.
2. Dividir entre 5, redondear y multiplicar por 5 calcula el precio esperado. PostgreSQL hace esta operación con los decimales escritos en la consulta.
3. La segunda parte conserva las tarifas discrepantes y las une a órdenes pagadas. `count(*)` cuenta boletos y `sum` acumula los 5 USD de diferencia por boleto.

**Corrección.** Calcular los precios con aritmética decimal o factores enteros y añadir un caso de prueba para `862,50 → 865`. Corregir el generador y el catálogo de una nueva carga. En el histórico conviene conservar cuánto se cobró realmente.

## 2. Dos movimientos siguen pendientes después del partido — Media

La transferencia del boleto **109** para M29 seguía pendiente **172 días** después del partido. La reventa del boleto **69** para M22, por **380 USD**, llevaba **174 días** en la misma situación. La regla 88 valida cuándo se abre el movimiento. Falta comprobar si una propuesta sigue vigente después de que el boleto perdió su utilidad. Los dos pendientes forman parte de los casos explícitos de prueba. [Casos de venta](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/casos_venta.md)

```sql
SELECT m.movimiento_id, m.tipo_movimiento, m.boleto_id, m.monto,
       p.partido_id, m.fecha::date AS propuesta, p.fecha AS partido,
       DATE '2026-12-08' - p.fecha AS dias_desde_partido
FROM movimiento m JOIN boleto b USING (boleto_id)
JOIN asiento a USING (asiento_id) JOIN bloque_categoria bc USING (bloque_categoria_id)
JOIN partido p USING (partido_id)
WHERE m.estado = 'pendiente' AND p.fecha < DATE '2026-12-08'
ORDER BY m.movimiento_id;
```

1. La cadena de `JOIN` encuentra el partido a partir del boleto ofrecido.
2. `WHERE` selecciona propuestas todavía pendientes cuyo partido ya pasó. La fecha de corte fija hace reproducible el resultado.
3. La resta entre fechas calcula los días transcurridos desde el partido. Los movimientos devueltos son **3 y 11**.

**Corrección.** Definir la caducidad de la propuesta al iniciar el partido, registrar cuándo se cerró e impedir su aceptación posterior. Los casos de prueba pueden comprobar el estado pendiente antes del encuentro y la caducidad después.

## 3. La ocupación por categoría oculta bloques enteros vacíos y un sesgo en plazas accesibles — Media

De **49 602 combinaciones de bloque, categoría y partido**, **40 269** quedaron completamente vendidas, **8 132** completamente vacías y solo **1 201** parcialmente vendidas. El **97,58 %** quedó en uno de los extremos. Los tramos totalmente vacíos concentran **1 022 896 plazas**. La regla 75 mide el porcentaje de la categoría completa y pierde esta distribución interior.

Hay una consecuencia visible por estadio. En **Toronto** se vendieron **213 809 de 258 216 plazas** en sus seis partidos, pero solo **48 de 7 554 plazas accesibles**: **82,80 %** frente a **0,64 %**. En **Ciudad de México** se vendieron **80 de 1 240** accesibles, un **6,45 %**. En **Monterrey**, **800 de 800**. Son plazas acumuladas por partido. La carga masiva asigna las órdenes pagadas desde los primeros `asiento_id` de cada categoría. Ese mecanismo introduce el orden físico de carga en las estadísticas de demanda. [Asignación de asientos de la carga masiva](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/datos_semilla/venta/39_genera_venta_masiva.sql)

```sql
WITH tramo AS (
  SELECT bloque_categoria_id, count(*) AS plazas,
         count(*) FILTER (WHERE estado = 'ocupado') AS vendidos
  FROM asiento GROUP BY bloque_categoria_id
)
SELECT count(*) AS tramos, count(*) FILTER (WHERE vendidos = plazas) AS llenos,
       count(*) FILTER (WHERE vendidos = 0) AS vacios,
       count(*) FILTER (WHERE vendidos BETWEEN 1 AND plazas - 1) AS mixtos,
       sum(plazas) FILTER (WHERE vendidos = 0) AS plazas_en_vacios
FROM tramo;
```

```sql
SELECT e.nombre_fifa, count(*) AS plazas,
       count(*) FILTER (WHERE a.estado = 'ocupado') AS vendidas,
       count(*) FILTER (WHERE a.accesible) AS accesibles,
       count(*) FILTER (WHERE a.accesible AND a.estado = 'ocupado') AS accesibles_vendidas
FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
JOIN partido p USING (partido_id) JOIN estadio e USING (estadio_id)
GROUP BY e.nombre_fifa ORDER BY e.nombre_fifa;
```

1. La primera consulta cuenta plazas y ventas dentro de cada tramo. Después clasifica los tramos según cuántas plazas ocuparon.
2. La segunda agrupa por estadio y obtiene cuatro cantidades con el mismo universo de partidos.
3. Para reproducir los porcentajes de Toronto, se divide `vendidas / plazas` y `accesibles_vendidas / accesibles`.

**Corrección.** Conservar las metas por categoría y distribuir las compras entre varios bloques, con una semilla reproducible. Si se pretende estudiar accesibilidad, modelar explícitamente la solicitud y asignación de esas plazas. Los porcentajes actuales describen el resultado del algoritmo de carga.

## 4. La simulación casi nunca vuelve a vender un asiento liberado ni pierde una venta tras un rechazo — Media

Hay **303 736 asientos distintos** que aparecen en órdenes canceladas o expiradas. Solo **2** acabaron con boleto. El algoritmo reserva extremos opuestos del inventario para órdenes pagadas y fallidas. Esto limita el uso de la base para estudiar recuperación de inventario.

El patrón de pagos también es extremo. **139 703** órdenes pagadas tuvieron algún rechazo previo. Entre las **44 328 expiradas**, solo **1** tuvo rechazo. Entre las **29 484 canceladas**, **0**. En total, de **139 704 órdenes con rechazo**, todas salvo una acabaron pagadas. Es un sesgo de simulación con efecto directo sobre cualquier indicador de recuperación de pagos. [Generación de ventas y reintentos](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/venta.js)

```sql
WITH liberado AS (
  SELECT DISTINCT d.asiento_id
  FROM orden o JOIN detalle_orden d USING (orden_id)
  WHERE o.estado IN ('expirada','cancelada')
)
SELECT count(*) AS liberados, count(b.boleto_id) AS con_boleto_final
FROM liberado l LEFT JOIN boleto b USING (asiento_id);
```

```sql
WITH rechazo AS (
  SELECT DISTINCT orden_id FROM transaccion WHERE estado = 'rechazada'
)
SELECT o.estado, count(*) AS ordenes,
       count(r.orden_id) AS con_rechazo
FROM orden o LEFT JOIN rechazo r USING (orden_id)
GROUP BY o.estado ORDER BY o.estado;
```

1. La primera consulta deduplica los asientos que estuvieron en órdenes fallidas. `LEFT JOIN` los conserva aunque carezcan de boleto. `count(b.boleto_id)` cuenta únicamente los que acabaron con uno.
2. La segunda construye una fila por orden con al menos un rechazo. Así, tres intentos en una orden siguen contando como una sola orden.
3. Al agrupar por estado final se ve qué ocurrió después del rechazo.

**Corrección.** Devolver los asientos liberados al mismo inventario que consumen las compras posteriores. En el generador de pagos, permitir tanto el abandono después de un rechazo como los reintentos exitosos. Si la finalidad es demostrar casos de prueba, documentar estos sesgos antes de usar los datos para calcular tasas comerciales.

## 5. Se aprobaron 298 pagos después del cierre de su fase — Baja, sujeta a la política de cobro

Los **298 pagos** suman **747 325 USD**. Todas las órdenes se habían abierto a tiempo. La mayor demora fue de **12 minutos y 28 segundos** después de la medianoche de cierre. La regla 81 mira la fecha de la orden y la 83 comprueba que el pago sea posterior a la orden. Queda abierta la decisión de negocio sobre los carritos en curso al cerrar una fase.

| Fase | Pagos aprobados después del cierre | Importe | Mayor demora |
|---|---:|---:|---:|
| Sorteo preferente de Visa | 64 | 165 140 USD | 12 min 28 s |
| Sorteo anticipado | 168 | 421 720 USD | 11 min 42 s |
| Sorteo aleatorio | 66 | 160 465 USD | 10 min 43 s |

```sql
WITH tardio AS (
  SELECT DISTINCT t.transaccion_id, t.monto, t.fecha_hora, f.nombre, f.fecha_fin
  FROM transaccion t JOIN orden o USING (orden_id) JOIN detalle_orden d USING (orden_id)
  JOIN catalogo_precio cp USING (catalogo_precio_id) JOIN fase_venta f USING (fase_venta_id)
  WHERE t.estado = 'aprobada' AND o.fecha_hora::date <= f.fecha_fin
    AND t.fecha_hora::date > f.fecha_fin
)
SELECT nombre, count(*) AS pagos, sum(monto) AS usd,
       max(fecha_hora - (fecha_fin + 1)::timestamp) AS demora
FROM tardio GROUP BY nombre ORDER BY nombre;
```

1. Se recupera la fase desde el catálogo de cada detalle y se comparan por separado la fecha de apertura y la de pago.
2. `DISTINCT` evita sumar varias veces el importe de una transacción con varios asientos en la misma fase.
3. `fecha_fin + 1` es la medianoche inmediatamente posterior al último día válido. Restarla del instante de pago mide el exceso.

**Corrección.** Fijar si el cierre aplica a la apertura de la orden o también a la aprobación. Si hay un periodo de gracia, guardarlo y validarlo. Con esa política explícita se podrá determinar cuáles de los 298 casos son válidos.

## 6. El README excede en 20 filas el catálogo de precios — Baja

El README declara **5 271** filas de `catalogo_precio`. La base contiene **5 251**. El desglose da **2 840 Individual**, **504 Boleto de estadio**, **432 Boleto de equipo**, **515 Single Match**, **520 Venue Series** y **440 Follow My Team**.

También hay una pista para corregir la documentación. `PRECIOS.md` declara **2 860** ofertas normales y menciona excepciones en Toronto y Boston. En el plano actual faltan Categoría 2 Delantera en los seis partidos de Toronto, y Categoría 3 Delantera en los seis de Seattle y los seis de Filadelfia. Así se reproducen las **2 840** tarifas Individual: `(104 × 7 − 18) × 4`. [README](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/README.md) · [Documento de precios](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/PRECIOS.md)

```sql
SELECT tb.nombre, count(*) AS tarifas
FROM catalogo_precio cp JOIN detalle_catalogo dc USING (detalle_catalogo_id)
JOIN tipo_boleto tb USING (tipo_boleto_id) GROUP BY tb.nombre ORDER BY tb.nombre;
```

```sql
WITH par AS (
  SELECT p.partido_id, e.nombre_fifa, c.categoria_id, c.nombre
  FROM partido p JOIN estadio e USING (estadio_id)
  CROSS JOIN categoria c WHERE NOT c.hospitalidad
)
SELECT x.nombre_fifa, x.nombre, count(*) AS partidos
FROM par x WHERE NOT EXISTS (
  SELECT 1 FROM bloque_categoria b
  WHERE (b.partido_id,b.categoria_id) = (x.partido_id,x.categoria_id)
)
GROUP BY x.nombre_fifa,x.nombre ORDER BY x.nombre_fifa,x.nombre;
```

1. La primera consulta cuenta cada tarifa una vez y permite sumar los seis tipos.
2. `CROSS JOIN` enumera todas las combinaciones posibles de partido y categoría normal.
3. `NOT EXISTS` conserva aquellas que carecen de bloque. Agrupar por sede y categoría identifica las 18 excepciones.

**Corrección.** Actualizar el total a **5 251**, el subtotal Individual a **2 840** y la lista de excepciones. Obtener estos tres datos de la carga terminada evita que una modificación de los mapas deje obsoleto el README.

## 7. Más de tres millones de “cuentas de compradores” carecen de actividad de venta — Media para informes de clientes

De **4 256 968 cuentas registradas**, **1 213 065** tienen alguna orden o aparecen en un movimiento. Las otras **3 043 903**, el **71,50 %**, carecen de ambas cosas. La depuración descrita en `cuentas.json` elimina una cuota fija de 243 032 cuentas inactivas. El total restante, que comprueba la regla 65, sigue incluyendo millones de registros inactivos. Usar esos 4,26 millones como denominador de *compradores* distorsiona gasto medio y frecuencia de compra. [Definición de las cuentas generadas](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/cuentas.json)

```sql
WITH uso AS (
  SELECT cuenta_id FROM orden
  UNION SELECT cuenta_origen_id FROM movimiento
  UNION SELECT cuenta_destino_id FROM movimiento
)
SELECT (SELECT count(*) FROM cuenta) AS registradas,
       count(*) AS con_actividad,
       (SELECT count(*) FROM cuenta) - count(*) AS sin_actividad
FROM uso;
```

1. La primera rama encuentra a quienes abrieron una orden, incluso si expiró. Las otras dos encuentran a quienes enviaron o recibieron una propuesta.
2. `UNION` elimina repeticiones entre las tres listas.
3. Restar las cuentas con actividad a las registradas da las cuentas sin actividad comercial registrada.

**Corrección.** Distinguir en el README y en los informes entre *cuenta registrada*, *cuenta con actividad*, *comprador con pago aprobado* y *receptor de boleto*. La cifra de 4 256 968 sirve para la primera métrica.

## 8. Hay 11 962 teléfonos compartidos por varias cuentas — Baja

Los **11 962 números repetidos** aparecen en **24 042 cuentas**, con un máximo de **4 cuentas por teléfono**. En **11 954** de esos grupos hay más de un nombre completo y más de una dirección. Esos grupos reúnen **24 026 cuentas**. La generación aleatoria puede producir colisiones. El resultado importa si alguien utiliza el teléfono como identificador único de persona.

```sql
WITH repetido AS (
  SELECT telefono, count(*) AS cuentas, min(nombre || ' ' || apellido)
           <> max(nombre || ' ' || apellido) AS nombres_distintos,
         min(direccion) <> max(direccion) AS direcciones_distintas
  FROM cuenta GROUP BY telefono HAVING count(*) > 1
)
SELECT count(*) AS telefonos, sum(cuentas) AS cuentas, max(cuentas) AS maximo,
       count(*) FILTER (WHERE nombres_distintos AND direcciones_distintas) AS distintos,
       sum(cuentas) FILTER (WHERE nombres_distintos AND direcciones_distintas) AS afectadas
FROM repetido;
```

1. Se agrupan las cuentas por teléfono y se conservan los grupos de al menos dos.
2. Si el mínimo y el máximo de un campo de texto difieren, hay más de un valor en el grupo.
3. La consulta exterior cuenta tanto números como cuentas afectadas, sin exponer datos de contacto.

**Corrección.** Mantener `cuenta_id` como identificador. Si el ejercicio pretende simular teléfonos exclusivos, deduplicarlos durante la generación. Un teléfono compartido, por sí solo, es evidencia insuficiente para fusionar cuentas.

## 9. La carga altera un apellido y separa incorrectamente otro — Baja

Comprobé dos ganadores de *Jugador del partido* contra `premios.json` y las convocatorias locales. Para M5, la fuente escribe **John McGinn** y PostgreSQL devuelve `John | Mcginn`. Para M70, la convocatoria da `PlayerName = Giovani Lo Celso` y `ShortName = LO CELSO`. La base guarda `Giovani Lo | Celso`. Una búsqueda por apellido completo `Lo Celso` pierde al jugador, aunque su nombre concatenado se vea correcto. [Fuente de premios](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/premios.json) · [Separación de nombres en el scraper](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/scrapear.js:128)

```sql
SELECT cr.partido_id, s.codigo, ps.nombre, ps.apellido
FROM cronologia cr JOIN evento e USING (evento_id)
JOIN personal_seleccion ps ON ps.personal_seleccion_id = cr.entra_id
JOIN seleccion s USING (seleccion_id)
WHERE e.nombre = 'Jugador del partido' AND cr.partido_id IN (5,70)
ORDER BY cr.partido_id;
```

1. Se localiza el evento de premio en ambos partidos.
2. `entra_id` enlaza al premiado con su ficha personal.
3. Se leen `nombre` y `apellido` por separado, que es lo que permite detectar la partición incorrecta.

**Corrección.** Conservar la grafía original. Cuando el nombre corto coincide con varias palabras al final del nombre completo, usar el sufijo completo para identificar el apellido. Añadir ambos ejemplos a las pruebas del scraper.

## 10. El README menciona asistencia, pero la base no conserva el dato del calendario — Baja

La copia local del calendario trae `Attendance` en **104 de 104 partidos** y suma **6 810 966 asistentes**. La base contiene los 104 partidos, pero encontré **0 columnas de asistencia de público** y **0 indicadores equivalentes** en `estadistica`. La estadística `Asistencias` corresponde a asistencias de gol. Esto importa porque el número de boletos simulados y el público reportado por la fuente miden cosas diferentes. [Calendario local consultado](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/.cache/_calendar_matches_idCompetition_17_idSeason_285023_count_200.json) · [Descripción del README](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/README.md)

```sql
SELECT (SELECT count(*) FROM partido) AS partidos,
       (SELECT count(*) FROM information_schema.columns
        WHERE table_schema = 'public' AND column_name ~* 'asistencia|espectador|attendance') AS columnas,
       (SELECT count(*) FROM estadistica
        WHERE nombre ~* 'asistencia al estadio|espectador|público|attendance') AS indicadores;
```

1. La primera subconsulta confirma cuántos partidos están cargados.
2. La segunda inspecciona los nombres de las columnas. La tercera comprueba si la asistencia se modeló como indicador en otra tabla.
3. Contrasté el resultado `104 | 0 | 0` con el esquema y con el campo `Attendance` del JSON local.

**Corrección.** Si la asistencia forma parte del alcance, conservarla por partido con su fuente. Si el proyecto solo utiliza ese calendario para otros campos, precisar en el README cuáles se importan.

## 11. M85 tiene dos eventos «Final de partido» — Baja

M85 contiene **dos cierres**, con identificadores de cronología **7716 y 7717**. Es el único partido con más de uno. La regla 31 exige al menos un cierre. El scraper ya documenta que la fuente repite el evento **27 minutos después** y toma el primero para fijar `hora_termino`, que en PostgreSQL es **21:58:15**. La cronología conserva ambos, por lo que dos consumidores pueden elegir cierres distintos. [Tratamiento de M85 en el scraper](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/scrapear.js:461)

```sql
SELECT p.partido_id, p.hora_termino, count(*) AS finales,
       array_agg(c.cronologia_id ORDER BY c.cronologia_id) AS eventos
FROM cronologia c JOIN evento e USING (evento_id) JOIN partido p USING (partido_id)
WHERE e.nombre = 'Final de partido'
GROUP BY p.partido_id, p.hora_termino HAVING count(*) > 1
ORDER BY p.partido_id;
```

1. Se seleccionan únicamente los eventos de cierre y se agrupan por partido.
2. `HAVING count(*) > 1` encuentra cierres repetidos.
3. `array_agg` conserva los identificadores para rastrear ambos registros.

**Corrección.** Preservar la cronología original y marcar el cierre que se considera oficial para las consultas derivadas. Así se mantiene la trazabilidad y se obtiene una sola hora de término.

## Comprobaciones que salieron bien

**1. Cobros, detalles pagados y boletos emitidos concilian por 4 450 205 705,00 USD.** Cada subconsulta calcula el valor desde una relación distinta. Para valorar un boleto, la última exige que coincidan tanto la orden de la transacción como el asiento. Los tres resultados fueron idénticos.

```sql
SELECT (SELECT sum(t.monto) FROM transaccion t WHERE t.estado = 'aprobada') AS cobros,
       (SELECT sum(d.precio) FROM detalle_orden d JOIN orden o USING (orden_id)
        WHERE o.estado = 'pagada') AS detalles_pagados,
       (SELECT sum(d.precio) FROM boleto b JOIN transaccion t USING (transaccion_id)
        JOIN detalle_orden d ON d.orden_id = t.orden_id AND d.asiento_id = b.asiento_id) AS valor_emitido;
```

**2. Cero detalles con pago aprobado al comenzar el partido o después.** Esta comprobación usa la hora de aprobación efectiva. Complementa la regla que revisa la apertura de la orden y distingue el cierre de fase del comienzo del encuentro.

```sql
SELECT count(*) AS detalles_pagados_al_iniciar_o_despues
FROM transaccion t JOIN detalle_orden d USING (orden_id)
JOIN catalogo_precio cp USING (catalogo_precio_id)
JOIN detalle_catalogo dc USING (detalle_catalogo_id) JOIN partido p USING (partido_id)
WHERE t.estado = 'aprobada' AND t.fecha_hora >= p.fecha + p.hora_inicio;
```

**3. Las 19 111 suites-partido tienen exactamente 16 plazas.** La consulta cuenta asientos por bloque de hospitalidad, incluyendo mediante `LEFT JOIN` una eventual suite vacía. Hubo **0 excepciones** a la regla específica de la fuente. [Regla de plazas por suite](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/filas.json)

```sql
SELECT count(*) AS suites_partido, count(*) FILTER (WHERE n <> 16) AS fuera_de_regla
FROM (
  SELECT bc.bloque_categoria_id, count(a.asiento_id) AS n
  FROM categoria c JOIN bloque_categoria bc USING (categoria_id)
  LEFT JOIN asiento a USING (bloque_categoria_id)
  WHERE c.hospitalidad GROUP BY bc.bloque_categoria_id
) s;
```

**4. Los 11 movimientos respetan destinatario e importe.** Hubo **0** operaciones dirigidas a la misma cuenta, transferencias con cargo o reventas con importe nulo o negativo. `monto` es obligatorio en el esquema.

```sql
SELECT count(*) AS movimientos, count(*) FILTER (WHERE cuenta_origen_id = cuenta_destino_id
       OR (tipo_movimiento = 'transferencia' AND monto <> 0)
       OR (tipo_movimiento = 'reventa' AND monto <= 0)) AS anomalias FROM movimiento;
```

**5. La orden 14 contiene dos paquetes de equipo coherentes.** Al revisar categorías y fases por tipo de paquete, esta orden destacó por mezclar dos categorías de `Boleto de equipo`. Al desglosarla aparecen **Francia en Categoría 1** para M17, M42 y M61, y **Brasil en Categoría 2** para M7, M29 y M49. La consulta identifica qué selección se repite en los tres partidos de cada categoría.

```sql
SELECT c.nombre, array_agg(dc.partido_id ORDER BY dc.partido_id) AS partidos,
       s.nombre AS seleccion_comun
FROM detalle_orden d JOIN catalogo_precio cp USING (catalogo_precio_id)
JOIN detalle_catalogo dc USING (detalle_catalogo_id) JOIN categoria c USING (categoria_id)
JOIN partido p USING (partido_id) JOIN seleccion s ON s.seleccion_id IN (p.local_id,p.visitante_id)
WHERE d.orden_id = 14 AND dc.tipo_boleto_id = 3
GROUP BY c.nombre,s.nombre HAVING count(DISTINCT dc.partido_id) = 3 ORDER BY c.nombre;
```

**6. Estadios, fases y amenidades coinciden con sus JSON.** Comparé las filas devueltas por estas tres consultas con las fuentes locales. Coincidieron el nombre FIFA y las dos capacidades de los **16 estadios**, los nombres y ambas fechas de las **5 fases**, y los **49 pares categoría–amenidad**. La última comparación comprueba qué amenidad corresponde a qué nivel de hospitalidad. [Estadios](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/estadios.json) · [Catálogos](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/catalogos.json)

```sql
SELECT nombre_fifa, capacidad, capacidad_fifa FROM estadio ORDER BY nombre_fifa;
```

```sql
SELECT nombre, fecha_inicio, fecha_fin FROM fase_venta ORDER BY fecha_inicio;
```

```sql
SELECT c.nombre, a.nombre FROM categoria_amenidad ca
JOIN categoria c USING (categoria_id) JOIN amenidad a USING (amenidad_id)
ORDER BY c.nombre, a.nombre;
```

**7. Los bloques que la fuente identifica expresamente como no vendibles están fuera del inventario.** Busqué las combinaciones de sede y nombre enumeradas en `no_vendible`. La consulta devolvió **0** bloques. [Mapa de bloques](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/bloques.json)

```sql
SELECT count(*) FROM bloque_categoria bc JOIN partido p USING (partido_id)
JOIN estadio e USING (estadio_id)
WHERE (e.nombre_fifa = 'Estadio Kansas City' AND bc.nombre IN ('VVIP','MEDIA','S1-S2-S3'))
   OR (e.nombre_fifa IN ('Estadio de Toronto','Estadio BC Place Vancouver') AND bc.nombre = 'VVIP');
```

**8. Los campos básicos de las cuentas respetan los límites ensayados.** Sobre **4 256 968 cuentas** encontré **0** nombres o apellidos vacíos o con dígitos, caracteres de control o signos `< >`, y **0** nacimientos fuera del intervalo declarado por el generador. Es una comprobación de formato y rango. [Fuente de cuentas](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/scraper/fuentes/cuentas.json)

```sql
SELECT count(*) AS cuentas,
       count(*) FILTER (WHERE btrim(nombre) = '' OR btrim(apellido) = ''
         OR nombre ~ '[[:digit:][:cntrl:]<>]' OR apellido ~ '[[:digit:][:cntrl:]<>]') AS sospechosos,
       count(*) FILTER (WHERE fecha_nacimiento NOT BETWEEN DATE '1946-01-01' AND DATE '2008-03-31') AS fuera_rango
FROM cuenta;
```