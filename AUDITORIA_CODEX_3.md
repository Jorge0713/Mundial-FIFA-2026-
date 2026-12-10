# Auditoría de consistencia de datos · Mundial FIFA 2026 · 10 de diciembre de 2026

| Comprobación | Valor A observado | Valor B de contraste | ¿Cuadra? |
|---|---:|---:|---|
| Q1. Asientos frente a capacidad FIFA | 6.828.969 asientos | 6.828.969 plazas en 104 partidos | Sí, en 104 de 104 |
| Q1. Mismos lugares físicos en todos los partidos de cada estadio | 1.033.829 lugares distintos en 16 estadios | 0 lugares ausentes en algún partido de su estadio | Sí |
| Q1. Un asiento por partido, bloque, fila y número | 0 copias adicionales | 0 esperadas | Sí |
| Q2. Boletos frente a asientos ocupados | 5.724.550 boletos | 5.724.550 ocupados | Sí, 0 diferencias de identidad en los 104 partidos |
| Q3. Reservas frente a detalles pendientes | 0 reservados | 0 detalles pendientes | Sí |
| Q3. Asientos en más de una orden activa | 0 | 0 esperados | Sí |
| Q3. Asientos de órdenes expiradas o canceladas | 303.707 asientos | 100.451 disponibles + 203.256 adquiridos por otra orden pagada | Sí |
| Q4. Órdenes pagadas frente a transacciones aprobadas | 1.395.312 pagadas | 1.395.312 aprobadas | Sí, exactamente una por pagada y cero en las demás |
| Q4/Q8. Intentos de pago | 1.557.190 | 1.395.312 aprobados + 161.878 rechazados | Sí |
| Q5. Detalles pagados frente a boletos de la misma orden y asiento | 5.724.550 detalles | 5.724.550 boletos de la aprobación correspondiente | Sí, en los 104 partidos |
| Q4. Importe de cada intento frente al total de su orden | 1.557.190 intentos | 0 montos distintos de la suma de sus detalles | Sí |
| Q4/Q8. Importe vendido frente a importe aprobado | 4.450.254.590,00 USD en detalles pagados | 4.450.254.590,00 USD aprobados | Sí |
| Q6. Precio del detalle frente al precio de catálogo | 6.028.257 detalles | 0 diferencias de precio | Sí |
| Q6. Partido y categoría del asiento frente a los de la tarifa | 6.028.257 detalles | 0 combinaciones distintas | Sí |
| Q2. Venta por partido y categoría con inventario | 80,76923 % a 89,61676 % | Intervalo de 80 % a 90 % | Sí, en 1.230 de 1.230 combinaciones |
| Q2. Final como partido más vendido | M104, 71.917 boletos y 89,15736 % de ocupación | Segundo en volumen, M92 con 71.290. Ningún partido supera el porcentaje de M104 | Sí, por volumen y por porcentaje |
| Q7. Origen del movimiento y exclusión de hospitalidad | 11 orígenes correctos | 11 movimientos y 0 de hospitalidad | Sí |
| Q8. Cuentas y asientos frente a README y diccionario | 4.256.968 cuentas de 62 países y 6.828.969 asientos | Mismas cifras documentadas | Sí |
| Q8. Órdenes frente a README y diccionario | 1.469.119 | 1.395.312 pagadas + 44.320 expiradas + 29.487 canceladas + 0 pendientes | Sí |
| Q8. Detalles, transacciones, boletos y movimientos frente a ambos documentos | 6.028.257 / 1.557.190 / 5.724.550 / 11 | 6.028.257 / 1.557.190 / 5.724.550 / 11 | Sí |
| Q6/Q8. Fechas, preventa Visa, edad y separación de hospitalidad | 0 compras o pagos fuera de plazo, 0 infracciones de Visa, 0 compras de menores y 0 órdenes mixtas | 0 esperados en cada control | Sí |
| Q8. Folios de orden y boleto | 0 huecos y 0 folios distintos del prefijo más el ID a ocho dígitos | Series completas de 1 a 1.469.119 y de 1 a 5.724.550 | Sí |
| Q9. Asignación de categoría por fila física | 397.149 filas de bloque y partido | 0 filas repartidas entre dos categorías en la carga | Sí |
| Q10. Género frente al catálogo de nombres | 1.566 pares país–nombre en 62 países | 0 pares ausentes, 0 con masculino y femenino a la vez, 0 cuentas binarias en el lado incorrecto del corte | Sí |
| Q10. Opciones sorteadas de género | 1,00621 % `otro` y 3,00601 % `prefiero_no_decirlo` | Probabilidades de generación de 1 % y 3 % | Sí, como distribución simulada |

**Dictamen.** Los cuadres solicitados pasan en la base final. Cada boleto identifica el asiento ocupado y la aprobación que pagó ese asiento. La comprobación de lugares físicos también pasa al comparar las coordenadas completas entre partidos. El hallazgo principal afecta a **altas futuras de inventario**: el nuevo trigger detecta el duplicado visible, pero dos inserciones concurrentes en categorías distintas todavía podrían crear dos registros para una misma plaza.

La conexión fue a `mundial_venta` como `auditor`, en PostgreSQL **18.6**, con codificación de cliente UTF-8 y `transaction_read_only = on`. La evidencia procede de consultas de lectura, del código instalado y del repositorio. Conservé intactos los archivos y la base. Las 93 reglas previas se tomaron como antecedente y los resultados siguientes se obtuvieron de forma independiente.

## Hallazgos por gravedad

### Alta · Dos altas concurrentes pueden duplicar un lugar físico

`validar_asiento` resuelve correctamente una inserción secuencial. Localiza el partido y el nombre del bloque de la parte nueva y busca la misma fila y número en **todas** las partes de ese bloque. En M1, el asiento **1** es bloque `101`, fila `A`, número `1`, parte **1**. La consulta del trigger lo encuentra también al proponer `A-1` en la parte **2**. El asiento **61**, bloque `101`, fila `F`, número `1`, es válido en esa segunda parte porque la fila es distinta. El partido forma parte de la búsqueda, por lo que reutilizar el mapa en otro encuentro es válido. Véase Q9.

La ventana de concurrencia aparece cuando dos sesiones dan de alta una coordenada todavía libre, cada una en una parte diferente del mismo bloque. Ambas pueden comprobar la ausencia antes de que la otra confirme. El índice `uq_asiento_lugar` recibe dos `bloque_categoria_id` distintos y permite ambas claves. El resultado potencial son dos `asiento_id` vendibles para una sola plaza. **Incidencia observada: 0 duplicados.** La conclusión sobre concurrencia procede de la definición instalada y de los índices, sin ejecutar escrituras.

**Corrección propuesta.** Representar el bloque físico por partido con una identidad compartida por sus categorías. Imponer en `asiento` una clave única sobre `(bloque_fisico_id, fila, numero)` y una FK compuesta que obligue a que la parte de categoría pertenezca a ese bloque físico. Así PostgreSQL arbitra dos altas concurrentes mediante el índice único. [Esquema de tablas](esquema/01_esquema.sql) · [Trigger `validar_asiento`](esquema/03_venta.sql#L693) · [Comprobación de unicidad en PostgreSQL 18](https://www.postgresql.org/docs/18/index-unique-checks.html)

### Media · La tabla padre puede cambiar la identidad física y la fila admite una categoría incorrecta

**Cambio directo del asiento.** El `UPDATE` planteado en la solicitud está cubierto. `tg_asiento` se ejecuta antes de actualizar y rechaza cambios de `bloque_categoria_id`, `fila` o `numero`. Las tres columnas son `NOT NULL`. La rama de actualización comprueba la identidad antes de aceptar un cambio de estado.

**Cambio en el bloque padre.** Sigue vigente M6 de la auditoría anterior. Q9 da un ejemplo concreto de su efecto sobre la nueva regla. En M1, el asiento **35.160** pertenece a la parte **294**, bloque `501`, categoría **4**, fila `A`, número `1`. El asiento **1** ya ocupa `101/A/1` en la categoría **2**. Si la parte **294** pasara a llamarse `101`, ambos quedarían en la misma plaza. La categoría **4** está libre en el bloque `101`, por lo que la restricción única del padre admitiría esa combinación. `bloque_categoria` carece de trigger de usuario. **Corrección propuesta:** impedir el cambio de partido o de identidad física de un bloque con asientos asignados. [Esquema de tablas](esquema/01_esquema.sql) · [Triggers de venta](esquema/03_venta.sql)

**Pertenencia de la fila.** En la carga, las **397.149** filas físicas pertenecen cada una a una sola categoría. El trigger comprueba el lugar completo, pero no la asignación de la fila. En M1, la fila `A` del bloque `101` tiene los números **1 a 12** en la parte **1**. Para la propuesta `(parte 2, fila A, número 999)`, el predicado de duplicidad devuelve `false`. El esquema solo exige que `numero > 0`. En consecuencia, esa alta podría añadir una plaza fuera del mapa y atribuir parte de la fila `A` a otra categoría. **Corrección propuesta:** si se admiten altas después de generar el mapa, validar la fila y su intervalo de números contra la plantilla del bloque. [Generador del mapa](scraper/asientos.js) · [Trigger de asiento](esquema/03_venta.sql#L693) · [Descripción del reparto por filas](documentacion/TRIGGERS.md)

### Baja · Dos diferencias de representación que conviene documentar

**Etiquetas físicas.** La comparación de `varchar` distingue `A`, `a` y `A ` en esta base. Sobre el lugar existente `101/A/1`, el predicado devuelve `false` para `101/a/1`. Al recalcular las claves de toda la carga con `upper(btrim(...))`, encontré **0 colisiones**. Si el mapa usa una sola grafía por bloque y fila, conviene exigir esa grafía al ingresar datos o referenciar directamente la etiqueta de la plantilla. [Definición de `asiento` y `bloque_categoria`](esquema/01_esquema.sql) · [Comparación instalada](esquema/03_venta.sql#L708)

**Nombres de uso compartido.** En la revisión de las listas de los 62 países no identifiqué una inversión inequívoca del corte masculino/femenino. Sí hay nombres para los que la elección del generador es convencional. Entre las cuentas con asignación binaria, **Guadalupe** figura como femenino en las **10.166** cuentas mexicanas con ese nombre, y **Camille** como femenino en las **3.091** francesas. Ambos nombres tienen uso compartido. **Andrea** ilustra por qué el país debe conservarse en la comparación: figura como masculino en Italia y femenino en México. Q10 aporta las cuentas de ejemplo. La mejora propuesta es describir `nombres_masculinos` como un corte del catálogo **para la simulación** y conservar los nombres de uso compartido como elecciones explícitas. [Catálogo de cuentas](scraper/fuentes/cuentas.json) · [Generador](scraper/cuentas.js) · [INEGI sobre Guadalupe](https://internet.contenidos.inegi.org.mx/contenidos/Productos/prod_serv/contenidos/espanol/bvinegi/productos/metodologias/est/ENDIREH11_M_Entrevistadora.pdf#page=144) · [Uso de Camille](https://www.behindthename.com/name/camille) · [Uso italiano de Andrea](https://www.behindthename.com/name/andrea-1)

## Consultas y resultados reproducibles

### Q1. Capacidad de los 104 partidos e igualdad exacta del mapa

```sql
WITH n AS (
    SELECT p.partido_id, e.capacidad_fifa, count(a.asiento_id) AS asientos
    FROM partido p
    JOIN estadio e USING (estadio_id)
    LEFT JOIN bloque_categoria bc USING (partido_id)
    LEFT JOIN asiento a USING (bloque_categoria_id)
    GROUP BY 1, 2
)
SELECT count(*) AS partidos, sum(asientos) AS generados,
       sum(capacidad_fifa) AS esperados,
       count(*) FILTER (WHERE asientos <> capacidad_fifa) AS partidos_con_diferencia
FROM n;

WITH n AS (
    SELECT estadio_id, count(*) AS partidos FROM partido GROUP BY 1
), lugares AS (
    SELECT p.estadio_id, bc.nombre, a.fila, a.numero,
           count(*) AS copias, count(DISTINCT p.partido_id) AS presencias
    FROM asiento a
    JOIN bloque_categoria bc USING (bloque_categoria_id)
    JOIN partido p USING (partido_id)
    GROUP BY 1, 2, 3, 4
)
SELECT count(DISTINCT estadio_id) AS estadios, count(*) AS lugares,
       count(*) FILTER (WHERE presencias <> partidos) AS lugares_incompletos,
       sum(copias - presencias) AS copias_duplicadas
FROM lugares JOIN n USING (estadio_id);
```

**Resultados.** Primera consulta: `104 | 6.828.969 | 6.828.969 | 0`. Segunda: `16 | 1.033.829 | 0 | 0`. Contar las presencias de cada coordenada detectaría incluso un asiento faltante compensado por otro sobrante en el mismo partido.

### Q2. Boletos, ocupación, intervalos de venta y posición de la final

```sql
WITH x AS (
    SELECT bc.partido_id, bc.categoria_id, count(*) AS n, count(b.boleto_id) AS v,
           count(*) FILTER (
               WHERE (a.estado = 'ocupado') <> (b.boleto_id IS NOT NULL)
           ) AS diferencias
    FROM asiento a
    JOIN bloque_categoria bc USING (bloque_categoria_id)
    LEFT JOIN boleto b USING (asiento_id)
    GROUP BY GROUPING SETS ((bc.partido_id, bc.categoria_id), (bc.partido_id))
)
SELECT categoria_id IS NULL AS por_partido, count(*) AS grupos,
       sum(n) AS plazas, sum(v) AS boletos, sum(diferencias) AS diferencias,
       count(*) FILTER (WHERE 10*v NOT BETWEEN 8*n AND 9*n) AS fuera,
       round(min(100.0*v/n), 5) AS minimo, round(max(100.0*v/n), 5) AS maximo,
       (array_agg((partido_id,categoria_id,v,n)::text
          ORDER BY 100.0*v/n, partido_id, categoria_id))[1:2] AS menores_porcentajes,
       (array_agg((partido_id,categoria_id,v,n)::text
          ORDER BY 100.0*v/n DESC, partido_id, categoria_id))[1] AS mayor_porcentaje,
       (array_agg((partido_id,categoria_id,v,n)::text
          ORDER BY v DESC, partido_id, categoria_id))[1:2] AS mayores_ventas
FROM x GROUP BY 1 ORDER BY 1;
```

| Nivel | Grupos | Plazas | Boletos | Diferencias asiento–boleto | Fuera de 80–90 % | Mínimo | Máximo |
|---|---:|---:|---:|---:|---:|---:|---:|
| Partido y categoría | 1.230 | 6.828.969 | 5.724.550 | 0 | 0 | 80,76923 % | 89,61676 % |
| Partido completo | 104 | 6.828.969 | 5.724.550 | 0 | 0 | 81,03724 % | 89,15736 % |

El mínimo por categoría se da en **M52**, categorías **10** y **12**, con **168 de 208** en cada una. El máximo corresponde a **M104**, categoría **3**, con **17.538 de 19.570**. Para partidos completos, la final vendió **71.917 de 80.663**. M92 quedó segundo en volumen con **71.290 de 80.824**.

```sql
WITH sin_bloque AS (
    SELECT p.partido_id, p.estadio_id, c.categoria_id
    FROM partido p CROSS JOIN categoria c
    WHERE NOT EXISTS (
        SELECT FROM bloque_categoria bc
        WHERE (bc.partido_id,bc.categoria_id) = (p.partido_id,c.categoria_id)
    )
)
SELECT s.estadio_id, s.categoria_id, count(DISTINCT s.partido_id) AS partidos,
       count(cp.catalogo_precio_id) AS tarifas
FROM sin_bloque s
LEFT JOIN detalle_catalogo dc USING (partido_id)
LEFT JOIN catalogo_precio cp
  ON cp.detalle_catalogo_id = dc.detalle_catalogo_id AND cp.categoria_id = s.categoria_id
GROUP BY 1, 2 ORDER BY 1, 2;
```

**Resultado.** `(estadio, categoría, partidos, tarifas)` devuelve `(7,6,6,0)`, `(8,4,6,0)` y `(9,6,6,0)`. Esto explica las **18** combinaciones que separan las **1.248** teóricas de las **1.230** con inventario. Los tres casos corresponden a categorías delanteras ausentes del mapa de esas sedes y tampoco tienen tarifa. El intervalo se evaluó con números enteros antes de redondear. [Diccionario de `bloque_categoria`](documentacion/BASE_DE_DATOS.md) · [Generación de tarifas](scraper/precios.js)

### Q3. Reservas, órdenes activas y destino de los asientos liberados

```sql
WITH d AS (
    SELECT asiento_id,
           count(*) FILTER (WHERE estado = 'pendiente') AS pendientes,
           count(*) FILTER (WHERE estado = 'pagada') AS pagadas,
           count(*) FILTER (WHERE estado IN ('expirada','cancelada')) AS inactivas
    FROM detalle_orden JOIN orden USING (orden_id) GROUP BY 1
), g AS (
    SELECT bc.partido_id,
           count(*) FILTER (WHERE a.estado = 'reservado') AS reservas,
           sum(coalesce(pendientes,0)) AS detalles_pendientes,
           count(*) FILTER (
               WHERE (a.estado = 'reservado') <> (coalesce(pendientes,0) > 0)
           ) AS reservas_incorrectas,
           count(*) FILTER (WHERE pendientes + pagadas > 1) AS multiples,
           count(*) FILTER (
               WHERE inactivas > 0 AND pagadas = 0 AND a.estado <> 'disponible'
           ) AS mal_liberados,
           count(*) FILTER (WHERE inactivas > 0 AND pagadas > 0) AS comprados,
           count(*) FILTER (
               WHERE inactivas > 0 AND pagadas = 0 AND a.estado = 'disponible'
           ) AS disponibles
    FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
    LEFT JOIN d USING (asiento_id) GROUP BY 1
)
SELECT count(*) AS partidos, sum(reservas), sum(detalles_pendientes),
       sum(reservas_incorrectas), sum(multiples), sum(mal_liberados),
       sum(comprados), sum(disponibles)
FROM g;
```

**Resultado.** `104 | 0 | 0 | 0 | 0 | 0 | 203.256 | 100.451`. Los dos últimos valores explican por completo los **303.707** detalles de órdenes expiradas o canceladas. Los **203.256** asientos que hoy están ocupados tienen una compra pagada.

```sql
WITH h AS (
    SELECT d.asiento_id, o.orden_id, o.estado, o.fecha_hora
    FROM detalle_orden d JOIN orden o USING (orden_id)
)
SELECT i.estado, count(*) AS aperturas_desde_el_pago, min(i.asiento_id) AS ejemplo
FROM h i JOIN h a USING (asiento_id)
JOIN transaccion t ON t.orden_id = a.orden_id AND t.estado = 'aprobada'
WHERE i.estado IN ('expirada','cancelada') AND a.estado = 'pagada'
  AND i.fecha_hora >= t.fecha_hora
GROUP BY 1;
```

**Resultado.** 0 filas. En los asientos reutilizados, ninguna de esas órdenes inactivas se abrió cuando el asiento ya estaba pagado. La tabla `orden` conserva la apertura y el estado final, de modo que esta consulta contrasta la apertura con el pago registrado.

### Q4. Aprobaciones e importe de cada transacción

```sql
WITH s AS (
    SELECT orden_id, sum(precio) AS importe FROM detalle_orden GROUP BY 1
), x AS (
    SELECT o.orden_id, o.estado, s.importe, count(t.transaccion_id) AS intentos,
           count(*) FILTER (WHERE t.estado = 'aprobada') AS aprobadas,
           count(*) FILTER (
               WHERE t.transaccion_id IS NOT NULL AND t.monto IS DISTINCT FROM s.importe
           ) AS mal_monto
    FROM orden o LEFT JOIN s USING (orden_id)
    LEFT JOIN transaccion t USING (orden_id)
    GROUP BY 1, 2, 3
)
SELECT count(*) AS ordenes, count(*) FILTER (WHERE importe IS NULL) AS vacias,
       sum(intentos) AS intentos, sum(aprobadas) AS aprobadas,
       count(*) FILTER (WHERE aprobadas <> (estado = 'pagada')::int) AS mal_estado,
       sum(mal_monto) AS importes_incorrectos,
       sum(importe) FILTER (WHERE estado = 'pagada') AS importe_pagado
FROM x;
```

**Resultado.** `1.469.119 | 0 | 1.557.190 | 1.395.312 | 0 | 0 | 4.450.254.590,00`. El importe se comprobó también en los rechazos y reintentos. La unidad de comparación es la orden completa, ya que una transacción puede cubrir varios partidos.

### Q5. Correspondencia bidireccional entre detalle pagado y boleto

```sql
WITH emitido AS (
    SELECT b.asiento_id, t.orden_id, t.estado
    FROM boleto b JOIN transaccion t USING (transaccion_id)
), pagado AS (
    SELECT d.asiento_id, d.orden_id
    FROM detalle_orden d JOIN orden o USING (orden_id) WHERE o.estado = 'pagada'
), g AS (
    SELECT bc.partido_id, count(p.orden_id) AS detalles, count(e.orden_id) AS boletos,
           count(*) FILTER (
               WHERE p.orden_id IS NULL OR e.orden_id IS NULL OR e.estado <> 'aprobada'
           ) AS errores
    FROM pagado p FULL JOIN emitido e USING (asiento_id, orden_id)
    JOIN asiento a USING (asiento_id)
    JOIN bloque_categoria bc USING (bloque_categoria_id)
    GROUP BY 1
)
SELECT count(*) AS partidos, sum(detalles), sum(boletos), sum(errores),
       count(*) FILTER (WHERE errores > 0) AS partidos_con_error
FROM g;
```

**Resultado.** `104 | 5.724.550 | 5.724.550 | 0 | 0`. El `FULL JOIN` detecta tanto detalles sin boleto como boletos sin detalle de la misma orden. Q4 confirma que la aprobación enlazada es la única de esa orden.

### Q6. Tarifa, partido, categoría, fechas y preventa Visa

```sql
WITH g AS (
    SELECT dc.partido_id, count(*) AS detalles,
           count(*) FILTER (WHERE d.precio <> cp.precio_base) AS mal_precio,
           count(*) FILTER (
               WHERE (bc.partido_id,bc.categoria_id) <> (dc.partido_id,cp.categoria_id)
           ) AS mal_asiento,
           count(*) FILTER (
               WHERE o.fecha_hora::date NOT BETWEEN f.fecha_inicio AND f.fecha_fin
                  OR o.fecha_hora >= p.fecha + p.hora_inicio
           ) AS mal_compra
    FROM detalle_orden d JOIN catalogo_precio cp USING (catalogo_precio_id)
    JOIN detalle_catalogo dc USING (detalle_catalogo_id) JOIN partido p USING (partido_id)
    JOIN fase_venta f USING (fase_venta_id) JOIN orden o USING (orden_id)
    JOIN asiento a USING (asiento_id) JOIN bloque_categoria bc USING (bloque_categoria_id)
    GROUP BY 1
)
SELECT count(*) AS partidos, sum(detalles), sum(mal_precio), sum(mal_asiento), sum(mal_compra)
FROM g;

WITH limites AS (
    SELECT d.orden_id, max(f.fecha_inicio) AS desde, min(f.fecha_fin) AS hasta,
           min(p.fecha + p.hora_inicio) AS primer_partido,
           bool_or(f.nombre ILIKE '%visa%') AS visa
    FROM detalle_orden d JOIN catalogo_precio cp USING (catalogo_precio_id)
    JOIN detalle_catalogo dc USING (detalle_catalogo_id) JOIN partido p USING (partido_id)
    JOIN fase_venta f USING (fase_venta_id) GROUP BY 1
)
SELECT t.estado, count(*) AS intentos,
       count(*) FILTER (WHERE t.fecha_hora::date NOT BETWEEN desde AND hasta) AS fuera_fase,
       count(*) FILTER (WHERE t.fecha_hora >= primer_partido) AS tarde,
       count(*) FILTER (WHERE t.fecha_hora < o.fecha_hora) AS antes_de_orden,
       count(*) FILTER (WHERE visa AND m.nombre <> 'Visa') AS infracciones_visa
FROM limites JOIN transaccion t USING (orden_id) JOIN orden o USING (orden_id)
JOIN metodo_pago m USING (metodo_pago_id) GROUP BY 1 ORDER BY 1;
```

**Resultados.** Primera consulta: `104 | 6.028.257 | 0 | 0 | 0`. Segunda: **1.395.312 aprobadas** y **161.878 rechazadas**, con `0 | 0 | 0 | 0` infracciones en ambos estados. Para órdenes de varios partidos se tomó la intersección de las fases y el inicio del primer encuentro.

### Q7. Dueño del boleto en el momento del movimiento

```sql
SELECT m.movimiento_id, m.boleto_id, m.estado, m.cuenta_origen_id,
       coalesce(anterior.cuenta_destino_id, o.cuenta_id) AS dueno_esperado,
       c.hospitalidad
FROM movimiento m JOIN boleto b USING (boleto_id)
JOIN transaccion t USING (transaccion_id) JOIN orden o USING (orden_id)
JOIN asiento a USING (asiento_id) JOIN bloque_categoria bc USING (bloque_categoria_id)
JOIN categoria c USING (categoria_id)
LEFT JOIN LATERAL (
    SELECT h.cuenta_destino_id FROM movimiento h
    WHERE h.boleto_id = m.boleto_id AND h.estado = 'aceptada'
      AND (h.fecha,h.movimiento_id) < (m.fecha,m.movimiento_id)
    ORDER BY h.fecha DESC, h.movimiento_id DESC LIMIT 1
) anterior ON true
ORDER BY m.movimiento_id;
```

**Resultado.** Los 11 orígenes coinciden y las 11 filas tienen `hospitalidad = false`. El boleto **48** muestra el cambio de dueño: en el movimiento **7** el origen es **2.637.704** y en el **8** ya es **244.557**. El boleto **115** muestra el efecto de un rechazo: el origen sigue siendo **1.417.736** en los movimientos **5** y **6**. La reconstrucción usa únicamente movimientos anteriores aceptados.

### Q8. Totales documentales, compradores mayores de edad, órdenes mixtas y folios

```sql
SELECT count(*) AS cuentas, count(DISTINCT pais) AS paises FROM cuenta;
SELECT estado, count(*), count(*) FILTER (WHERE accesible) AS accesibles
FROM asiento GROUP BY 1 ORDER BY 1;
SELECT estado, count(*) FROM orden GROUP BY 1 ORDER BY 1;
SELECT estado, count(*), sum(monto) FROM transaccion GROUP BY 1 ORDER BY 1;
SELECT count(*) AS detalles FROM detalle_orden;
SELECT count(*) AS boletos FROM boleto;
SELECT tipo_movimiento, estado, count(*) FROM movimiento GROUP BY 1, 2 ORDER BY 1, 2;

SELECT count(*) AS compras_de_menores
FROM orden o JOIN cuenta c USING (cuenta_id)
WHERE o.fecha_hora::date < (c.fecha_nacimiento + interval '18 years')::date;

WITH g AS (
    SELECT d.orden_id, min(c.hospitalidad::int) AS inferior,
           max(c.hospitalidad::int) AS superior
    FROM detalle_orden d JOIN catalogo_precio cp USING (catalogo_precio_id)
    JOIN categoria c USING (categoria_id) GROUP BY 1
)
SELECT count(*) AS ordenes, count(*) FILTER (WHERE inferior <> superior) AS mixtas FROM g;

SELECT 'orden' AS serie, count(*), min(orden_id), max(orden_id),
       count(*) FILTER (WHERE folio <> 'FWC26-' || lpad(orden_id::text,8,'0')) AS errores
FROM orden
UNION ALL
SELECT 'boleto', count(*), min(boleto_id), max(boleto_id),
       count(*) FILTER (WHERE folio <> 'BOL26-' || lpad(boleto_id::text,8,'0'))
FROM boleto;
```

| Consulta | Resultado |
|---|---|
| Cuentas | 4.256.968 de 62 países |
| Asientos | 1.104.419 disponibles, 5.724.550 ocupados y 0 reservados. Accesibles: 6.651 disponibles + 32.375 ocupados = 39.026 |
| Órdenes | 1.395.312 pagadas, 44.320 expiradas, 29.487 canceladas y 0 pendientes |
| Transacciones | 1.395.312 aprobadas por 4.450.254.590 USD y 161.878 rechazadas por 518.875.875 USD en intentos |
| Detalles y boletos | 6.028.257 y 5.724.550 |
| Movimientos | Transferencias: 3 aceptadas, 1 rechazada y 1 pendiente. Reventas: 4 aceptadas, 1 rechazada y 1 pendiente. Total: 11 |
| Edad y hospitalidad | 0 compras de menores al abrir la orden. De 1.469.119 órdenes, 0 mezclan ambos lados |
| Folios | Órdenes de 1 a 1.469.119 y boletos de 1 a 5.724.550. En ambas series, el conteo cubre todo el intervalo de la PK y hay 0 errores de folio |

Los dos documentos coinciden con los totales de venta. El desglose de asientos accesibles y el de movimientos también coincide con el diccionario. [Cifras finales del README](README.md) · [Totales y diccionario](documentacion/BASE_DE_DATOS.md)

### Q9. Trigger instalado, ejemplo físico y comprobación de filas

```sql
SELECT current_database(), current_user, current_setting('server_version'),
       current_setting('transaction_read_only');

SELECT tgrelid::regclass, tgname, tgenabled, pg_get_triggerdef(oid)
FROM pg_trigger
WHERE tgrelid IN ('asiento'::regclass, 'bloque_categoria'::regclass)
  AND NOT tgisinternal;

SELECT pg_get_functiondef('validar_asiento()'::regprocedure);

SELECT indexname, indexdef FROM pg_indexes
WHERE tablename IN ('asiento','bloque_categoria') ORDER BY indexname;

SELECT a.asiento_id, bc.partido_id, bc.bloque_categoria_id, bc.nombre,
       bc.categoria_id, a.fila, a.numero
FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
WHERE a.asiento_id IN (1,61,35160) ORDER BY 1;

SELECT count(*) FROM bloque_categoria
WHERE partido_id = 1 AND nombre = '101' AND categoria_id = 4;
```

**Resultados.** `mundial_venta | auditor | 18.6 | on`. Aparece un único trigger de usuario en las dos tablas consultadas: `tg_asiento`, habilitado en modo ordinario, `BEFORE INSERT OR DELETE OR UPDATE`. El cuerpo instalado contiene la búsqueda por partido, bloque, fila y número y el rechazo de cambios de identidad en `UPDATE`. Los índices únicos relevantes son `uq_asiento_lugar(bloque_categoria_id,fila,numero)` y `uq_bloque_categoria_partido_nombre_categoria(partido_id,nombre,categoria_id)`. La última consulta devuelve **0**.

| Asiento | Partido | Parte | Bloque | Categoría ID | Fila | Número |
|---:|---:|---:|---|---:|---|---:|
| 1 | 1 | 1 | 101 | 2 | A | 1 |
| 61 | 1 | 2 | 101 | 1 | F | 1 |
| 35.160 | 1 | 294 | 501 | 4 | A | 1 |

```sql
SELECT v.*, EXISTS (
    SELECT 1 FROM bloque_categoria nb
    JOIN bloque_categoria ob ON ob.partido_id = nb.partido_id AND ob.nombre = nb.nombre
    JOIN asiento a ON a.bloque_categoria_id = ob.bloque_categoria_id
    WHERE nb.bloque_categoria_id = v.parte AND a.fila = v.fila AND a.numero = v.numero
) AS ya_existe
FROM (VALUES (1,'A',1), (2,'A',1), (2,'A',999), (2,'a',1)) v(parte,fila,numero);

SELECT bc.bloque_categoria_id, a.fila, min(a.numero), max(a.numero), count(*)
FROM bloque_categoria bc JOIN asiento a USING (bloque_categoria_id)
WHERE bc.partido_id = 1 AND bc.nombre = '101' AND a.fila IN ('A','F')
GROUP BY 1, 2 ORDER BY 1, 2;

WITH filas AS (
    SELECT bc.partido_id, bc.nombre, a.fila, count(DISTINCT bc.categoria_id) AS categorias
    FROM bloque_categoria bc JOIN asiento a USING (bloque_categoria_id)
    GROUP BY 1, 2, 3
)
SELECT count(*) AS filas, count(*) FILTER (WHERE categorias > 1) AS compartidas FROM filas;

WITH canon AS (
    SELECT bc.partido_id, upper(btrim(bc.nombre)), upper(btrim(a.fila)), a.numero, count(*) AS n
    FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
    GROUP BY 1, 2, 3, 4
)
SELECT count(*) FILTER (WHERE n > 1) AS colisiones FROM canon;

SELECT 'A'::varchar = 'a'::varchar AS misma_caja,
       'A'::varchar = 'A '::varchar AS mismo_espacio;
```

**Resultados.** El predicado devuelve, en el orden mostrado, `true`, `true`, `false`, `false`. La fila `A` pertenece a la parte **1** y la `F` a la parte **2**, ambas con **12 asientos numerados del 1 al 12**. En el conjunto completo se obtienen **397.149 filas, 0 compartidas y 0 colisiones** tras normalizar bloque y fila. Las dos comparaciones de texto devuelven `false`.

### Q10. Enum, distribución y contraste de cada país y nombre con el JSON

```sql
SELECT enum_range(NULL::genero_cuenta);

SELECT genero, count(*) AS cuentas,
       round(100.0*count(*) / sum(count(*)) OVER (), 5) AS porcentaje
FROM cuenta GROUP BY 1 ORDER BY 1;
```

| `genero` | Cuentas | Porcentaje |
|---|---:|---:|
| `masculino` | 2.042.398 | 47,97776 % |
| `femenino` | 2.043.771 | 48,01002 % |
| `otro` | 42.834 | 1,00621 % |
| `prefiero_no_decirlo` | 127.965 | 3,00601 % |

El enum devolvió esos cuatro valores. Los conteos coinciden exactamente con el diccionario. Frente a las probabilidades del JSON, las diferencias son **+0,00621** y **+0,00601 puntos porcentuales** para las dos opciones sorteadas. El generador toma una decisión pseudoaleatoria por cuenta con semilla fija.

Para reproducir el cruce desde la raíz del repositorio en `psql`, la primera línea lee el JSON en el **cliente**. La codificación hexadecimal conserva los acentos y apóstrofos al pasarlo a SQL.

```sql
\set fuente `node -e "process.stdout.write(require('fs').readFileSync('scraper/fuentes/cuentas.json').toString('hex'))"`

WITH fuente AS (
    SELECT convert_from(decode(:'fuente','hex'),'UTF8')::jsonb AS j
), lista AS (
    SELECT p->>'pais' AS pais, n.nombre,
           n.i <= (p->>'nombres_masculinos')::int AS masculino
    FROM fuente CROSS JOIN LATERAL jsonb_array_elements(j->'paises') p
    CROSS JOIN LATERAL jsonb_array_elements_text(p->'nombres')
         WITH ORDINALITY n(nombre,i)
), c AS (
    SELECT pais, nombre, count(*) AS total,
           count(*) FILTER (WHERE genero = 'masculino') AS m,
           count(*) FILTER (WHERE genero = 'femenino') AS f
    FROM cuenta GROUP BY 1, 2
)
SELECT count(*) AS pares, count(DISTINCT coalesce(c.pais,l.pais)) AS paises,
       count(*) FILTER (WHERE m > 0 AND f > 0) AS mixtos,
       coalesce(sum(CASE WHEN masculino THEN f ELSE m END),0) AS discordantes,
       count(*) FILTER (WHERE c.total IS NULL OR l.nombre IS NULL) AS sin_par
FROM c FULL JOIN lista l USING (pais,nombre);

SELECT pais, nombre, genero, count(*) AS cuentas, min(cuenta_id) AS ejemplo
FROM cuenta
WHERE ((pais IN ('México','Italia') AND nombre = 'Andrea')
    OR (pais = 'México' AND nombre = 'Guadalupe')
    OR (pais = 'Francia' AND nombre = 'Camille'))
  AND genero IN ('masculino','femenino')
GROUP BY 1, 2, 3 ORDER BY 1, 2;
```

**Resultado del cruce completo.** `1.566 pares | 62 países | 0 mixtos | 0 cuentas discordantes | 0 pares sin correspondencia`.

| País | Nombre | Asignación binaria | Cuentas | `cuenta_id` de ejemplo |
|---|---|---|---:|---:|
| Francia | Camille | femenino | 3.091 | 3.246.905 |
| Italia | Andrea | masculino | 434 | 4.180.858 |
| México | Andrea | femenino | 10.348 | 1.713.136 |
| México | Guadalupe | femenino | 10.166 | 1.713.160 |