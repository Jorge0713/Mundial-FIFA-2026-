# Auditoría 6 · Mundial FIFA 2026 · Carga del 11/12/2026 a las 05:15

| Comprobación | Valor A observado | Valor B de contraste | ¿Cuadra? |
|---|---:|---:|---|
| 1. Cuentas con dos partidos normales distintos el mismo día | 0 con órdenes pagadas, 0 con pendientes o pagadas, 0 incluyendo expiradas y canceladas | 0 en cada medición | Sí |
| 1. Hospitalidad y venta normal para partidos distintos el mismo día | 2,195 cuentas con ambas compras pagadas. 2,446 al incluir todo el historial | Combinación permitida | Sí |
| 2. Día usado por la regla | 104 fechas iguales al día local de la sede, 0 nulas | 104 fechas locales obligatorias. En 36 partidos el día UTC es distinto | Sí |
| 2. Trigger en la misma orden y entre órdenes | Incluye la orden actual y las demás pendientes o pagadas de la cuenta. Admite repetir partido | Regla solicitada | Sí en operaciones secuenciales. Persiste un hueco de concurrencia |
| 3. Casos explícitos | 36 órdenes, 96 combinaciones de producto, categoría, fase y partido, 137 detalles y 126 boletos | Los 36 desgloses de `pruebas/casos_venta.md` | Sí, 36 de 36. El título del caso 18 sigue contando mal |
| 4. Asientos por orden | Mínimo 1, máximo 10. Hay 29,332 órdenes de 10 asientos | Máximo 10 en todos los estados | Sí |
| 4. Paquetes completos | 119,228 órdenes con paquete, 0 incompletas. Las 504 Venue Series de nueve partidos son de una persona | Todos los partidos de la sede o selección y la misma cantidad por partido | Sí |
| 5. Venta por partido y categoría | 1,230 combinaciones con inventario. Del 80.76923 % al 89.61676 % | Entre 80 % y 90 % en cada combinación | Sí |
| 5. Final más vendida | M104, 71,917 de 80,663 plazas, 89.15736 % | Primer lugar en boletos y en porcentaje | Sí en ambos |
| 5. Cuotas de estadio y equipo | 277,020 y 390,018 boletos | 277,000 y 390,000 ±2 % | Sí |
| 5. Cuotas de Venue Series y Follow My Team | 64,022 y 39,007 boletos | 64,000 y 39,000 ±2 % | Sí |
| 6. Boleto de equipo de una sola selección | 57,588 cuentas. Todas tienen exactamente una selección común a sus partidos | Una selección por cuenta | Sí |
| 6. Incompatibilidades antes del sorteo | 0 cuentas con equipo y estadio, 0 con equipo e individual de grupos | 0 en las fases Visa y anticipada | Sí |
| 7. Aforo por partido | 6,828,969 asientos, 0 diferencias en los 104 partidos | 6,828,969 plazas según `capacidad_fifa` | Sí |
| 7. Emisión y ocupación | 5,724,550 boletos, 5,724,550 ocupados y 5,724,550 detalles pagados | Correspondencia individual por asiento y por orden, 0 diferencias | Sí |
| 8. Órdenes | 1,530,274. Pagadas 1,453,481, expiradas 46,156, canceladas 30,637, pendientes 0 | Las cuatro cifras esperadas y ninguna pendiente | Sí |
| 8. Detalles y pagos | 6,028,542 detalles y 1,622,197 transacciones, de las que 168,716 fueron rechazadas | 6,028,542 / 1,622,197 / 168,716 | Sí |
| 8. Aprobaciones, monto y precio | Una aprobación por pagada. 4,451,225,440 USD aprobados. 0 diferencias en montos, precios o localidades | 4,451,225,440 USD en detalles pagados. Cada intento por el total de su orden | Sí |
| 9. Movimientos | 11, con 5 transferencias y 6 reventas. Los 11 orígenes eran dueños del boleto | 11 filas del anexo, todas de boletos normales | Sí |
| 10. Torneo | 211 países, 0 apellidos nulos en personal y árbitros, 39 estadísticas, 8,068 valores, 104 partidos | Cifras de la auditoría 5 | Sí |
| 10. Cronología y alineaciones | 9,787 eventos y 5,323 filas de alineación. Los 104 partidos tienen cierre y los 208 equipos-partido tienen 11 titulares y un capitán | Cobertura de la auditoría 5 | Sí. M85 conserva dos avisos de final |
| 11. Totales de documentos y restauradores | 104 partidos, 4,256,968 cuentas, 1,530,274 órdenes, 6,028,542 detalles, 5,724,550 boletos | Las cinco cifras de las guías y los tres restauradores | Sí |
| 11. Diccionario | 303,992 detalles de órdenes expiradas o canceladas. Coinciden 28 de 37 ejemplos de fila | El diccionario dice 304,103 y presenta los 37 ejemplos como filas de la base | **Parcial** |
| 12. Respaldo | 378,592,178 bytes, 38 entradas `TABLE DATA`. El bloque `orden` contiene las 1,530,274 órdenes con el reparto correcto | 378,592,178 bytes, 38 tablas y los tres estados de la carga | Sí. La cabecera da las 05:30:00 |

**Dictamen.** La carga final cumple la regla de un partido normal por día, incluso bajo el criterio más estricto del generador, que recuerda también las órdenes cerradas sin pago. Los cuadres económicos cierran por orden, asiento y boleto. El riesgo principal sigue en las compras simultáneas de una misma cuenta. Las discrepancias de cifras detectadas están en la documentación.

La conexión devolvió `mundial_venta | auditor | 18.6 | UTF8 | on` para base, usuario, versión, codificación y transacción de solo lectura. Las 97 reglas con cero violaciones y los 16 de 16 casos de paquetes son resultados previos comunicados por el proyecto. Esta auditoría usó consultas independientes, lectura de código y lectura del respaldo. No se ejecutaron las dos suites, compras ni restauraciones. El repositorio y la base quedaron sin modificaciones.

## Hallazgos por gravedad

### Alta

**La nueva regla hereda el riesgo de concurrencia entre órdenes de una cuenta.** La función instalada bloquea la fila de `orden`. En dos órdenes distintas, esos bloqueos corresponden a filas distintas. Con el aislamiento observado, `read committed`, la consulta de una operación puede no ver el detalle que la otra aún no ha confirmado. La revisión encontró **cero infracciones materializadas** en la carga. La corrección propuesta es serializar las comprobaciones por cuenta antes de consultar sus compras activas, por ejemplo bloqueando la fila de `cuenta` con `FOR NO KEY UPDATE` y haciendo la comprobación en una sentencia posterior bajo `READ COMMITTED`. Conviene cubrir las dos órdenes simultáneas en una prueba específica. El otro hallazgo alto de la auditoría 5, sobre la plaza física, **sigue vigente**. [Trigger de detalle](esquema/03_venta.sql#L434) · [Auditoría 5](AUDITORIA_CODEX_5.md)

### Media

**Siguen los hallazgos anteriores sobre el bloque padre, las altas fuera de la plantilla y la reinterpretación de compras por cambios posteriores en catálogo o calendario.** Para la regla nueva importa en particular `partido.fecha`: una reprogramación posterior a la venta puede hacer coincidir dos partidos que eran compatibles al comprar. En la instalación hay cero triggers de usuario sobre `partido`. Si se permite reprogramar partidos vendidos, la corrección propuesta es comprobar las cuentas afectadas al cambiar la fecha y resolver las incompatibilidades. El calendario auditado tiene fecha en los 104 partidos. [Esquema](esquema/01_esquema.sql) · [Triggers](esquema/03_venta.sql) · [Auditoría 5](AUDITORIA_CODEX_5.md)

### Baja

- **El caso 18 sigue diciendo «un boleto individual en Houston».** La orden **8**, cuenta **174,735**, contiene cinco plazas del Boleto de estadio de Seattle y **dos** individuales de M35, asientos **2,228,977 y 2,228,978**. El desglose y los siete boletos emitidos son correctos. Cambiar el título a «dos boletos individuales en Houston» en el generador y regenerar el documento. [Generador](scraper/venta.js#L210) · [Casos de venta](pruebas/casos_venta.md)
- **El diccionario sobrecuenta en 111 los detalles de órdenes cerradas sin pago.** Publica **304,103**. La carga tiene **182,473** de expiradas y **121,519** de canceladas, en total **303,992**. La cifra publicada es exactamente la de la carga anterior. Nueve ejemplos de fila siguen desactualizados. En cambio, ya coinciden el desglose por género y las **583,971** transacciones sin terminación. Actualizar el subtotal y los nueve ejemplos a partir de esta misma carga. [Diccionario, sección de detalle de orden](documentacion/BASE_DE_DATOS.md#L1073)
- **La validación masiva del día comprueba solo órdenes pagadas.** La regla operativa incluye pendientes y la generación promete además coherencia histórica. Hoy hay cero pendientes y las tres mediciones dan cero. Para conservar esas garantías en cargas futuras, conviene distinguir la comprobación operativa de la histórica. Los casos `n`, `o` y `p` cubren las secuencias previstas. Sigue la observación anterior de que una prueba negativa acepta cualquier excepción. Conviene comprobar también la causa del rechazo. [Validación del día](pruebas/validaciones.sql#L879) · [Pruebas de paquetes](pruebas/prueba_paquetes.sql)
- **M85 conserva los dos avisos de final de la fuente.** Las filas **7,716 y 7,717** marcan el minuto 97. La copia de FIFA contiene los eventos **1145930934** y **640920813** a las `04:58:15.496Z` y `05:24:59.623Z`. Conviene documentarlo junto a `cronologia` y contar partidos distintos al medir cierres. [Diccionario](documentacion/BASE_DE_DATOS.md) · [Cronología de origen](scraper/.cache/_timelines_17_285023_289287_400021527.json)
- **La identificación del respaldo en las guías está sustancialmente corregida.** Windows ya indica el 11/12 y 38 tablas. Sus «361 MB» corresponden a **361.05 MiB**. Ubuntu usa las **05:40** como referencia de vigencia. La cabecera real es de las **05:30:00** y el archivo terminó de escribirse a las **05:31:07**. Para identificar esta copia sin ambigüedad, usar los bytes y la hora de cabecera. La nota de Windows sobre una restauración probada el 10/12 es histórica. [Guía de Windows](documentacion/DUMP_Y_RESTAURAR.md) · [Guía de Ubuntu](documentacion/DUMP_UBUNTU.md)
- **Siguen las dos observaciones anteriores de representación**, sobre mayúsculas y espacios en las etiquetas físicas y la asignación de género por nombre en el simulador. Se mantienen las propuestas de la auditoría 5. [Auditoría 5](AUDITORIA_CODEX_5.md) · [Generador de cuentas](scraper/cuentas.js#L97)

## Consultas y resultados

Los bloques usan `psql`. La variable `:lineas` contiene el siguiente `SELECT` y se expande en el cliente, sin crear objetos en PostgreSQL.

```sql
SELECT current_database(), current_user, current_setting('server_version'),
       current_setting('client_encoding'), current_setting('transaction_read_only');

SELECT $q$
  SELECT o.orden_id, o.cuenta_id, o.fecha_hora, o.estado,
         c.hospitalidad, d.asiento_id, d.precio, cp.precio_base,
         cp.categoria_id, cp.fase_venta_id, t.nombre AS tipo,
         dc.partido_id, p.fecha, p.estadio_id, p.ronda_id,
         p.local_id, p.visitante_id
  FROM orden o JOIN detalle_orden d USING (orden_id)
  JOIN catalogo_precio cp USING (catalogo_precio_id)
  JOIN categoria c USING (categoria_id)
  JOIN detalle_catalogo dc USING (detalle_catalogo_id)
  JOIN tipo_boleto t USING (tipo_boleto_id)
  JOIN partido p USING (partido_id)
$q$ AS lineas \gset
```

### 1. Un partido normal por cuenta y día

La unidad contada es la **cuenta compradora distinta**. Comprar varias plazas del mismo partido cuenta como un partido. Los movimientos posteriores de titularidad no son compras de la cuenta en `orden`. La FIFA describió el límite diario para la compra ordinaria y remitió a hospitalidad para opciones de más de un partido en el mismo día. [Centro de ayuda de la FIFA, artículo 30198809508509](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30198809508509-3-Why-am-I-seeing-a-message-that-a-match-is-not-compatible-with-another-already-in-my-shopping-cart-and-is-it-possible-to-apply-for-FIFA-World-Cup-2026-tickets-to-multiple-matches-occurring-on-the-same-day)

```sql
WITH l AS (:lineas), g AS (
  SELECT cuenta_id, fecha,
    count(DISTINCT partido_id) FILTER
      (WHERE NOT hospitalidad AND estado='pagada') np,
    count(DISTINCT partido_id) FILTER
      (WHERE NOT hospitalidad AND estado IN ('pendiente','pagada')) na,
    count(DISTINCT partido_id) FILTER (WHERE NOT hospitalidad) nt,
    min(partido_id) FILTER (WHERE NOT hospitalidad AND estado='pagada') n,
    min(partido_id) FILTER (WHERE hospitalidad AND estado='pagada') hmin,
    max(partido_id) FILTER (WHERE hospitalidad AND estado='pagada') hmax,
    min(partido_id) FILTER (WHERE NOT hospitalidad) nh,
    min(partido_id) FILTER (WHERE hospitalidad) hminh,
    max(partido_id) FILTER (WHERE hospitalidad) hmaxh
  FROM l GROUP BY cuenta_id, fecha
)
SELECT count(DISTINCT cuenta_id) FILTER (WHERE np>1) dos_normales_pagados,
       count(DISTINCT cuenta_id) FILTER (WHERE na>1) dos_normales_activos,
       count(DISTINCT cuenta_id) FILTER (WHERE nt>1) dos_normales_historicos,
       count(DISTINCT cuenta_id) FILTER
         (WHERE n<>hmin OR n<>hmax) mixtas_pagadas,
       count(DISTINCT cuenta_id) FILTER
         (WHERE nh<>hminh OR nh<>hmaxh) mixtas_historicas
FROM g;
```

**Resultado:** `0 | 0 | 0 | 2195 | 2446`. Como ninguna cuenta tiene dos partidos normales en una fecha, basta comparar su único partido normal con el mínimo y el máximo de hospitalidad. Así también se cuenta correctamente una cuenta que tuviera varios partidos de hospitalidad ese día.

```sql
WITH l AS (:lineas)
SELECT DISTINCT fecha, partido_id, orden_id, hospitalidad, estado
FROM l WHERE cuenta_id=2417 ORDER BY fecha, partido_id;
```

La cuenta **2,417** compró para el **26/06/2026** M63 normal en la orden **1,298,150** y M66 de hospitalidad en la **6,896**. Ambas están pagadas. Las otras filas son M41 normal el 22/06 y M95 de hospitalidad el 07/07.

### 2. Trigger, fecha local, generador y pruebas

```sql
SELECT pg_get_triggerdef(oid) FROM pg_trigger WHERE tgname='tg_detalle_orden';
SELECT pg_get_functiondef('validar_detalle_orden()'::regprocedure);
SELECT current_setting('transaction_isolation');

SELECT format_type(atttypid,atttypmod), attnotnull
FROM pg_attribute WHERE attrelid='partido'::regclass AND attname='fecha';

SELECT count(*) FILTER (WHERE fecha IS NULL) FROM partido;
SELECT partido_id,fecha,hora_inicio FROM partido WHERE partido_id IN (5,6);
```

El trigger instalado es `BEFORE INSERT OR DELETE OR UPDATE ... FOR EACH ROW`. Su cuerpo coincide con el archivo del repositorio. La condición aplicada al insertar es:

```sql
WHERE o.cuenta_id = v_orden.cuenta_id
  AND o.estado IN ('pendiente', 'pagada')
  AND NOT c.hospitalidad
  AND p.fecha = v_catalogo.dia
  AND p.partido_id <> v_catalogo.partido_id
```

La función entra en esa comprobación solo si el detalle nuevo es normal. Busca por cuenta sin excluir `NEW.orden_id`, por lo que ve los detalles previos de la misma orden y los de otras órdenes activas visibles. El último predicado permite volver a comprar M5. La regla independiente de un solo lado sigue impidiendo mezclar normal y hospitalidad **dentro de una orden**.

La columna devuelve **`date | true`**, con **0 fechas nulas**. M5 y M6 devuelven **13/06/2026 21:00** en sus respectivas sedes. La copia del calendario FIFA sitúa sus inicios UTC el **14/06**, a la 01:00 y a las 04:00, respectivamente. Al contrastar los 104 registros de la caché mediante la siguiente consulta, hubo **104 partidos, 0 diferencias con `LocalDate` y 36 con el día UTC**. `:calendario` representa las ternas de número de partido, día de `LocalDate` y día de `Date` leídas de esa copia.

```sql
WITH fuente(id,dia_local,dia_utc) AS (VALUES :calendario)
SELECT count(*),
       count(*) FILTER (WHERE fecha IS DISTINCT FROM dia_local),
       count(*) FILTER (WHERE fecha IS DISTINCT FROM dia_utc)
FROM fuente FULL JOIN partido ON partido_id=id;
```

El generador toma el inicio de `LocalDate`. `diasOrden` detecta partidos normales distintos en la misma fecha dentro de una orden, `diasLibres` comprueba las fechas ya asignadas a la cuenta y `anotaDias` las registra incluso para órdenes que terminarán sin pago. La comparación del trigger entre dos columnas `date` es independiente de la zona horaria de la sesión. [Calendario de la carga](scraper/.cache/_calendar_matches_idCompetition_17_idSeason_285023_count_200.json) · [Carga de la fecha local](scraper/scrapear.js#L543) · [Generador de la venta](scraper/venta.js#L164)

| Caso leído en `prueba_paquetes.sql` | Resultado previsto |
|---|---|
| `n` · M5 y M6 en la misma orden | Rechazo al incorporar el segundo partido |
| `o` · M5 pagado y M6 en otra orden de la cuenta | Rechazo al incorporar M6 |
| `p` · M5 pagado y otro M5 en otra orden | Permitido |

```sql
SELECT catalogo_precio_id, partido_id, precio_base
FROM catalogo_precio JOIN detalle_catalogo USING (detalle_catalogo_id)
WHERE tipo_boleto_id=1 AND partido_id IN (5,6)
  AND categoria_id=5 AND fase_venta_id=3 ORDER BY partido_id;
```

Las tarifas usadas por las pruebas existen: **127 / M5 / 205 USD** y **155 / M6 / 180 USD**. Los resultados de ejecución de estos tres casos están incluidos en los 16 de 16 comunicados por el proyecto.

### 3. Los 36 casos explícitos

```sql
WITH l AS (:lineas), g AS (
  SELECT orden_id,tipo,c.nombre cat,f.nombre fase,partido_id,count(*) n
  FROM l JOIN categoria c USING (categoria_id) JOIN fase_venta f USING (fase_venta_id)
  WHERE orden_id BETWEEN 1 AND 36 GROUP BY 1,2,3,4,5
), pagos AS (
  SELECT orden_id,string_agg(
    concat(t.estado,' (',m.nombre,' ',m.emisor,coalesce(' ···'||terminacion,''),')'),
    ' → ' ORDER BY t.fecha_hora,t.transaccion_id) intentos
  FROM transaccion t JOIN metodo_pago m USING (metodo_pago_id)
  WHERE orden_id BETWEEN 1 AND 36 GROUP BY orden_id
)
SELECT o.orden_id,o.folio,o.cuenta_id,o.fecha_hora,o.estado,p.intentos,
       (SELECT count(*) FROM boleto JOIN transaccion USING (transaccion_id)
        WHERE orden_id=o.orden_id) boletos,
       string_agg(concat_ws('/',tipo,cat,fase,partido_id,n),';'
                  ORDER BY tipo,cat,partido_id) desglose
FROM orden o JOIN g USING (orden_id) LEFT JOIN pagos p USING (orden_id)
GROUP BY o.orden_id,p.intentos ORDER BY o.orden_id;
```

Se cotejaron las **36 filas** contra el documento por folio, cuenta, fecha, estado, secuencia de pagos, método, emisor, terminación, boletos y cada elemento del desglose. Resultado: **36 coincidencias, 0 diferencias, 96 combinaciones, 137 detalles y 126 boletos**. La orden **20** refleja un rechazo y una aprobación. La **34**, dos rechazos y una aprobación. La **12** expiró tras un rechazo. Las órdenes **18, 24 y 36** cerraron sin intento de pago. [Desgloses esperados](pruebas/casos_venta.md)

```sql
WITH l AS (:lineas)
SELECT orden_id,cuenta_id,fecha_hora,estado,partido_id,
       array_agg(asiento_id ORDER BY asiento_id) asientos
FROM l WHERE orden_id IN (24,25) OR (orden_id=8 AND partido_id=35)
GROUP BY 1,2,3,4,5 ORDER BY 1;
```

| Orden | Cuenta | Estado | Partido | Asientos |
|---:|---:|---|---:|---|
| 8 | 174,735 | Pagada | 35 | 2,228,977 y 2,228,978 |
| 24 | 2,553,833 | Expirada | 18 | 1,116,030 y 1,116,031 |
| 25 | 2,553,833 | Pagada | 18 | Los mismos dos, comprados exactamente una hora después |

### 4. Tamaño de las órdenes y paquetes completos

```sql
WITH g AS (
  SELECT o.orden_id,count(d.orden_id) n
  FROM orden o LEFT JOIN detalle_orden d USING (orden_id) GROUP BY 1
)
SELECT n,count(*) ordenes FROM g GROUP BY n ORDER BY n;
```

| Asientos | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Órdenes | 232,256 | 258,713 | 274,510 | 283,741 | 103,381 | 127,025 | 85,139 | 73,575 | 62,602 | 29,332 |

El `LEFT JOIN` incluye las órdenes vacías. No apareció el tamaño cero ni ningún tamaño superior a diez.

```sql
WITH l AS (:lineas), g AS (
  SELECT orden_id,tipo,categoria_id,fase_venta_id,
         CASE WHEN tipo IN ('Boleto de estadio','Venue Series')
              THEN estadio_id END sede, partido_id,count(*) n
  FROM l WHERE tipo NOT IN ('Individual','Single Match') GROUP BY 1,2,3,4,5,6
), compra AS (
  SELECT orden_id,tipo,categoria_id,fase_venta_id,sede,
         array_agg(partido_id ORDER BY partido_id) partidos,min(n) menor,max(n) mayor
  FROM g GROUP BY 1,2,3,4,5
), oferta AS (
  SELECT t.nombre tipo,p.*
  FROM detalle_catalogo JOIN tipo_boleto t USING (tipo_boleto_id)
  JOIN partido p USING (partido_id)
), modelo AS (
  SELECT tipo,estadio_id id,array_agg(partido_id ORDER BY partido_id) partidos
  FROM oferta WHERE tipo IN ('Boleto de estadio','Venue Series') GROUP BY 1,2
  UNION ALL
  SELECT tipo,s.seleccion_id,array_agg(partido_id ORDER BY partido_id)
  FROM oferta JOIN seleccion s ON s.seleccion_id IN (local_id,visitante_id)
  WHERE tipo IN ('Boleto de equipo','Follow My Team')
    AND (tipo<>'Follow My Team' OR NOT EXISTS (
      SELECT FROM anfitrion JOIN pais USING (pais_id) WHERE codigo=s.codigo))
  GROUP BY 1,2
)
SELECT c.tipo,count(*) grupos,
       count(*) FILTER (WHERE menor<>mayor OR m.id IS NULL) incompletos,
       count(*) FILTER (WHERE cardinality(c.partidos)=9) de_nueve,
       max(mayor) FILTER (WHERE cardinality(c.partidos)=9) personas_en_nueve
FROM compra c LEFT JOIN modelo m ON (m.tipo,m.partidos)=(c.tipo,c.partidos)
 AND (c.sede IS NULL OR c.sede=m.id)
GROUP BY 1 ORDER BY 1;
```

| Producto | Grupos de compra, todos los estados | Incompletos |
|---|---:|---:|
| Boleto de equipo | 60,917 | 0 |
| Boleto de estadio | 41,377 | 0 |
| Follow My Team | 7,734 | 0 |
| Venue Series | 9,201 | 0 |

Hay **504** grupos de nueve partidos, todos Venue Series de **una persona**. También se contrastó la función instalada, evaluando una orden por composición idéntica dentro de cada estado.

```sql
WITH l AS (:lineas), perfiles AS (
  SELECT orden_id,estado,
         array_agg(ROW(tipo,categoria_id,fase_venta_id,partido_id)::text
                   ORDER BY tipo,categoria_id,fase_venta_id,partido_id) firma
  FROM l WHERE tipo NOT IN ('Individual','Single Match') GROUP BY 1,2
), g AS (
  SELECT estado,firma,min(orden_id) id,count(*) n FROM perfiles GROUP BY 1,2
)
SELECT estado,sum(n) ordenes,
       coalesce(sum(n) FILTER (WHERE paquete_completo(id) IS DISTINCT FROM true),0)
         incompletas
FROM g GROUP BY estado;
```

Resultado: **112,872 pagadas, 3,856 expiradas y 2,500 canceladas** con paquete. **Cero incompletas en cada estado.** La orden 14 cuenta una vez como orden y dos veces como grupo de compra porque contiene dos categorías.

### 5. Aforo, porcentaje vendido y cuotas

```sql
WITH c AS (
  SELECT partido_id,categoria_id,count(*) n,
         count(*) FILTER (WHERE estado='ocupado') v
  FROM asiento JOIN bloque_categoria USING (bloque_categoria_id) GROUP BY 1,2
), m AS (
  SELECT partido_id,sum(n) n,sum(v) v FROM c GROUP BY 1
)
SELECT (SELECT count(*) FROM c) combinaciones,
       (SELECT count(*) FROM c WHERE 10*v NOT BETWEEN 8*n AND 9*n) fuera,
       (SELECT round(min(100.0*v/n),5) FROM c) minimo_pct,
       (SELECT round(max(100.0*v/n),5) FROM c) maximo_pct,
       count(*) partidos,sum(m.n) asientos,sum(capacidad_fifa) plazas,
       count(*) FILTER (WHERE m.n IS DISTINCT FROM capacidad_fifa) diferencias,
       (array_agg(p.partido_id ORDER BY v DESC))[1:2] primeros_por_boletos,
       (array_agg(v ORDER BY v DESC))[1:2] boletos,
       (array_agg(p.partido_id ORDER BY v/n DESC))[1:2] primeros_por_porcentaje,
       max(round(100.0*v/n,5)) mejor_porcentaje
FROM partido p JOIN estadio USING (estadio_id) LEFT JOIN m USING (partido_id);

SELECT capacidad_fifa FROM partido JOIN estadio USING (estadio_id) WHERE partido_id=104;

WITH l AS (:lineas)
SELECT tipo,count(*) boletos FROM l WHERE estado='pagada' GROUP BY tipo ORDER BY tipo;
```

Las **1,230** combinaciones con asientos están entre **80.76923 % y 89.61676 %**. En **104 de 104** partidos coincide el aforo, con **6,828,969** plazas y asientos. M104 es primero tanto en volumen como en porcentaje. Le sigue **M92** por volumen, con **71,290** boletos, y **M101** por porcentaje.

| Producto | Vendidos | Meta | Diferencia |
|---|---:|---:|---:|
| Boleto de estadio | 277,020 | 277,000 | +20 |
| Boleto de equipo | 390,018 | 390,000 | +18 |
| Venue Series | 64,022 | 64,000 | +22 |
| Follow My Team | 39,007 | 39,000 | +7 |

La mayor desviación relativa es la de Venue Series, **+0.03438 %**, dentro del 2 %. Los otros productos son **4,801,228 Individual** y **153,255 Single Match**. Los seis suman **5,724,550**.

### 6. Selección única e incompatibilidades antes del sorteo

```sql
WITH l AS (:lineas), g AS (
  SELECT DISTINCT cuenta_id,partido_id,local_id,visitante_id FROM l
  WHERE estado IN ('pendiente','pagada') AND tipo='Boleto de equipo'
), total AS (
  SELECT cuenta_id,count(*) n FROM g GROUP BY 1
), equipos AS (
  SELECT cuenta_id,id,count(*) n FROM g
  CROSS JOIN LATERAL (VALUES(local_id),(visitante_id)) s(id)
  WHERE id IS NOT NULL GROUP BY 1,2
), comunes AS (
  SELECT t.cuenta_id,count(e.id) n FROM total t
  LEFT JOIN equipos e USING (cuenta_id,n) GROUP BY 1
)
SELECT n selecciones_comunes,count(*) cuentas FROM comunes GROUP BY n;

WITH l AS (:lineas), g AS (
  SELECT cuenta_id,bool_or(tipo='Boleto de equipo') equipo,
         bool_or(tipo='Boleto de estadio') estadio,
         bool_or(tipo='Individual' AND ronda_id=1) individual_grupos
  FROM l WHERE estado IN ('pendiente','pagada') AND fase_venta_id IN (1,2)
  GROUP BY cuenta_id
)
SELECT count(*) FILTER (WHERE equipo),count(*) FILTER (WHERE equipo AND estadio),
       count(*) FILTER (WHERE equipo AND individual_grupos) FROM g;
```

La primera consulta devolvió una sola fila: **1 selección común / 57,588 cuentas**. La segunda devolvió **57,588 / 0 / 0**. Al sustituir el filtro de fases por `fecha_hora < DATE '2025-12-05'` se obtienen las mismas **57,588** cuentas con equipo y **0** incompatibles. El catálogo de Boleto de equipo solo usa las fases **1 y 2**.

### 7. Asiento ocupado, detalle pagado y boleto emitido

```sql
WITH d AS (
  SELECT orden_id,asiento_id FROM detalle_orden JOIN orden USING (orden_id)
  WHERE estado='pagada'
), b AS (
  SELECT orden_id,asiento_id,t.estado FROM boleto
  JOIN transaccion t USING (transaccion_id)
)
SELECT count(*) FILTER (WHERE d.orden_id IS NULL) boletos_sin_detalle_pagado,
       count(*) FILTER (WHERE b.orden_id IS NULL) detalles_pagados_sin_boleto,
       count(*) FILTER (WHERE b.estado<>'aprobada') boletos_de_rechazos
FROM d FULL JOIN b USING (orden_id,asiento_id);

SELECT count(*) FILTER (WHERE (a.estado='ocupado')<>(b.asiento_id IS NOT NULL))
         diferencias,
       count(b.asiento_id) boletos,
       count(*) FILTER (WHERE a.estado='reservado') reservados,
       count(*) FILTER (WHERE a.accesible) accesibles
FROM asiento a LEFT JOIN boleto b USING (asiento_id);

SELECT estado,count(*) FROM asiento GROUP BY estado;
```

Resultado de emisión: **0 / 0 / 0**. Resultado de inventario: **0 diferencias, 5,724,550 boletos, 0 reservados y 39,026 accesibles**. Hay **5,724,550 ocupados** y **1,104,419 disponibles**.

### 8. Órdenes, aprobaciones, montos y precios

```sql
WITH d AS (
  SELECT orden_id,sum(precio) s,count(*) n FROM detalle_orden GROUP BY 1
), t AS (
  SELECT orden_id,count(*) k,count(*) FILTER (WHERE estado='aprobada') ok,
         min(monto) menor,max(monto) mayor,
         sum(monto) FILTER (WHERE estado='aprobada') aprobado
  FROM transaccion GROUP BY 1
)
SELECT o.estado,count(*) ordenes,sum(n) detalles,sum(k) intentos,sum(ok) aprobaciones,
       sum(s) importe_detalles,sum(aprobado) importe_aprobado,
       count(*) FILTER (WHERE coalesce(ok,0)<>(o.estado='pagada')::int) mal_estado,
       count(*) FILTER (WHERE menor<>s OR mayor<>s) mal_monto,
       count(*) FILTER (WHERE n IS NULL) vacias
FROM orden o LEFT JOIN d USING (orden_id) LEFT JOIN t USING (orden_id)
GROUP BY o.estado ORDER BY o.estado;

SELECT estado,count(*),sum(monto),count(*) FILTER (WHERE terminacion IS NULL)
FROM transaccion GROUP BY estado;

SELECT count(*) detalles,count(*) FILTER (WHERE d.precio<>cp.precio_base) mal_precio,
       count(*) FILTER (WHERE (bc.partido_id,bc.categoria_id)
                            <>(dc.partido_id,cp.categoria_id)) mala_localidad
FROM detalle_orden d JOIN asiento a USING (asiento_id)
JOIN bloque_categoria bc USING (bloque_categoria_id)
JOIN catalogo_precio cp USING (catalogo_precio_id)
JOIN detalle_catalogo dc USING (detalle_catalogo_id);
```

| Estado | Órdenes | Detalles | Intentos | Aprobaciones | USD en detalles |
|---|---:|---:|---:|---:|---:|
| Pagada | 1,453,481 | 5,724,550 | 1,599,063 | 1,453,481 | 4,451,225,440 |
| Expirada | 46,156 | 182,473 | 13,936 | 0 | 142,936,620 |
| Cancelada | 30,637 | 121,519 | 9,198 | 0 | 93,828,720 |

En los tres estados hubo **0 órdenes vacías, 0 diferencias de aprobación y 0 diferencias de monto**. Comparar el menor y el mayor monto con el total comprueba también cada reintento. Las **168,716** transacciones rechazadas suman **519,039,250 USD** en intentos. Las aprobadas suman **4,451,225,440 USD**. El cruce de los **6,028,542** detalles devolvió **0 precios incorrectos y 0 localidades incorrectas**.

### 9. Movimientos y cadena de titularidad

```sql
WITH emitidos AS (
  SELECT o.orden_id,bc.partido_id,b.boleto_id,c.hospitalidad,o.cuenta_id,
         row_number() OVER (
           PARTITION BY o.orden_id,bc.partido_id ORDER BY b.boleto_id
         ) numero_en_partido
  FROM orden o JOIN transaccion t USING (orden_id) JOIN boleto b USING (transaccion_id)
  JOIN asiento a USING (asiento_id) JOIN bloque_categoria bc USING (bloque_categoria_id)
  JOIN categoria c USING (categoria_id)
  WHERE o.orden_id IN (
    SELECT t2.orden_id FROM movimiento JOIN boleto b2 USING (boleto_id)
    JOIN transaccion t2 USING (transaccion_id))
)
SELECT m.movimiento_id,e.orden_id,e.partido_id,e.boleto_id,e.numero_en_partido,
       m.tipo_movimiento,m.monto,m.fecha,m.cuenta_destino_id,m.estado,e.hospitalidad,
       m.cuenta_origen_id,coalesce(h.cuenta_destino_id,e.cuenta_id) dueno_previo
FROM movimiento m JOIN emitidos e USING (boleto_id)
LEFT JOIN LATERAL (
  SELECT a.cuenta_destino_id FROM movimiento a WHERE a.boleto_id=m.boleto_id
    AND a.estado='aceptada' AND (a.fecha,a.movimiento_id)<(m.fecha,m.movimiento_id)
  ORDER BY a.fecha DESC,a.movimiento_id DESC LIMIT 1
) h ON true ORDER BY m.movimiento_id;
```

Las **11 filas** coinciden con el anexo en orden, partido, posición del boleto, tipo, importe, fecha, destino y respuesta. En las 11 coincide el origen con el dueño previo y en las 11 `hospitalidad=false`. Hay **3 transferencias aceptadas, 1 rechazada y 1 pendiente**, además de **4 reventas aceptadas, 1 rechazada y 1 pendiente**. Por ejemplo, los movimientos **7 y 8** conservan el boleto **48** de M53 y forman la cadena **2,637,707 → 303,420 → 1,802,576**. [Movimientos esperados](pruebas/casos_venta.md)

### 10. Torneo

```sql
SELECT (SELECT count(*) FROM pais) paises,
       (SELECT count(*) FROM personal_seleccion WHERE nullif(trim(apellido),'') IS NULL)
         personal_sin_apellido,
       (SELECT count(*) FROM arbitro WHERE apellido IS NULL) arbitros_sin_apellido,
       (SELECT count(*) FROM estadistica) estadisticas,
       (SELECT count(*) FROM estadistica_partido) valores,
       (SELECT count(*) FROM partido) partidos,
       (SELECT count(*) FROM cronologia) eventos,
       (SELECT count(*) FROM alineacion) alineaciones;

WITH s AS (
  SELECT partido_id,seleccion_id,count(*) n FROM estadistica_partido GROUP BY 1,2
)
SELECT n,count(*) equipos_partido,min(partido_id),max(partido_id) FROM s GROUP BY n;

WITH e AS (
  SELECT partido_id,id FROM partido
  CROSS JOIN LATERAL (VALUES(local_id),(visitante_id)) x(id)
), a AS (
  SELECT partido_id,seleccion_id id,count(*) FILTER (WHERE titular) titulares,
         count(*) FILTER (WHERE capitan) capitanes
  FROM alineacion JOIN personal_seleccion USING (personal_seleccion_id) GROUP BY 1,2
)
SELECT count(*) equipos_partido,
       count(*) FILTER (WHERE e.id IS NULL OR titulares IS DISTINCT FROM 11
                        OR capitanes IS DISTINCT FROM 1) diferencias
FROM e FULL JOIN a USING (partido_id,id);

WITH g AS (
  SELECT p.partido_id,count(c.cronologia_id) eventos,
         count(*) FILTER (WHERE e.nombre='Final de partido') finales
  FROM partido p LEFT JOIN cronologia c USING (partido_id)
  LEFT JOIN evento e USING (evento_id) GROUP BY p.partido_id
)
SELECT * FROM g WHERE eventos=0 OR finales<>1;

SELECT cronologia_id,periodo,minuto FROM cronologia JOIN evento USING (evento_id)
WHERE partido_id=85 AND nombre='Final de partido' ORDER BY cronologia_id;
```

Resultados generales: **211 / 0 / 0 / 39 / 8,068 / 104 / 9,787 / 5,323**. Hay **206 equipos-partido con 39 valores** y **dos con 17**, ambos de M16, la excepción de seguimiento documentada en la carga anterior. La alineación devuelve **208 / 0**. La consulta de cierres devuelve únicamente **M85 / 80 eventos / 2 finales**. Sus filas son **7,716 y 7,717**, ambas `fin_del_partido`, minuto **97**.

### 11. Documentación, scripts y seguimiento de la auditoría 5

```sql
SELECT (SELECT count(*) FROM partido),(SELECT count(*) FROM cuenta),
       (SELECT count(*) FROM orden),(SELECT count(*) FROM detalle_orden),
       (SELECT count(*) FROM boleto);

SELECT count(DISTINCT pais) FROM cuenta;
SELECT genero,count(*) FROM cuenta GROUP BY genero ORDER BY genero;
SELECT count(*) FROM transaccion WHERE terminacion IS NULL;

SELECT (SELECT count(*) FROM grupo),(SELECT count(*) FROM seleccion),
       (SELECT count(*) FROM ciudad_sede),(SELECT count(*) FROM estadio),
       (SELECT count(*) FROM jugador),(SELECT count(*) FROM cuerpo_tecnico),
       (SELECT count(*) FROM arbitro),(SELECT count(*) FROM arbitraje),
       (SELECT count(*) FROM categoria),(SELECT count(*) FROM bloque_categoria),
       (SELECT count(*) FROM tipo_boleto),(SELECT count(*) FROM detalle_catalogo),
       (SELECT count(*) FROM catalogo_precio),
       (SELECT count(*) FROM information_schema.tables
        WHERE table_schema='public' AND table_type='BASE TABLE'),
       pg_size_pretty(pg_database_size(current_database()));

SELECT count(*),count(*) FILTER (WHERE tgenabled='O')
FROM pg_trigger WHERE NOT tgisinternal;
```

| Fuente | Resultado del contraste |
|---|---|
| `README.md`, `AGENTS.md` y tabla principal de `BASE_DE_DATOS.md` | Coinciden los totales publicados de venta y torneo. Hay 4,256,968 cuentas de 62 países, 38 tablas y 4,622 MB según PostgreSQL |
| `CARGAR_BD_LOCAL.md` | Coinciden 4,256,968 cuentas, 6,828,969 asientos, 1,530,274 órdenes y 5,724,550 boletos |
| `DUMP_Y_RESTAURAR.md`, `DUMP_UBUNTU.md`, `DUMP_MACOS.md` | Las tres guías publican `104 / 4256968 / 1530274 / 6028542 / 5724550`, exactamente el resultado de la primera consulta |
| `scripts/restaurar_windows.ps1`, `restaurar_ubuntu.sh`, `restaurar_macos.sh` | Los tres exigen esas mismas cinco cifras |
| `scripts/generar_dump.ps1` | Coinciden su condición de 1,530,274 órdenes y su comprobación de 38 entradas `TABLE DATA` |
| `TRIGGERS.md` y `VENTA_EXAMEN.md` | 9 triggers de usuario, los 9 habilitados. Las dos guías recogen la regla diaria. Los ejemplos de catálogo de la guía de examen conservan precio y composición |
| `BASE_DE_DATOS.md`, desgloses | Coinciden 2,041,945 masculino, 2,044,224 femenino, 42,834 otro, 127,965 prefiero no decirlo y 583,971 transacciones sin terminación. El subtotal de detalles sin pago difiere en 111 |

Los conteos complementarios fueron **12 grupos, 48 selecciones, 16 ciudades, 16 estadios, 1,248 jugadores, 511 técnicos, 169 árbitros, 832 designaciones, 12 categorías, 49,602 bloques, 6 tipos, 555 detalles de catálogo y 5,251 tarifas**.

```sql
SELECT 2*precio_base FROM catalogo_precio JOIN detalle_catalogo USING (detalle_catalogo_id)
WHERE (tipo_boleto_id,partido_id,categoria_id,fase_venta_id)=(1,104,1,4);

SELECT tipo_boleto_id,array_agg(partido_id ORDER BY partido_id)
FROM detalle_catalogo JOIN partido USING (partido_id)
WHERE (tipo_boleto_id=3 AND 2 IN (local_id,visitante_id))
   OR (tipo_boleto_id=5 AND estadio_id=(SELECT estadio_id FROM partido WHERE partido_id=104))
GROUP BY tipo_boleto_id;
```

Resultados de los ejemplos de examen: **16,150 USD** por dos individuales de la final, **M1/M28/M53** para el Boleto de equipo de México y **M7/M17/M41/M56/M67/M77/M91/M104** para Venue Series de Nueva York/Nueva Jersey.

Para los 37 ejemplos del diccionario se comparó la tupla completa publicada con la tabla de su sección mediante `IS NOT DISTINCT FROM`. Por ejemplo:

```sql
SELECT EXISTS (
  SELECT FROM transaccion t WHERE t IS NOT DISTINCT FROM
    ROW(74,74,3,'2025-05-06 04:14:11','738399081777',3500.00,
        'aprobada','6459')::transaccion
);

SELECT pais_id,codigo FROM pais WHERE pais_id IN (6,14) OR codigo IN ('ARG','CAN');
SELECT * FROM anfitrion WHERE anfitrion_id=1;
SELECT personal_seleccion_id,pais_id FROM cuerpo_tecnico WHERE personal_seleccion_id=58;
SELECT arbitro_id,pais_id FROM arbitro WHERE arbitro_id=6;
SELECT * FROM orden WHERE orden_id=74;
SELECT * FROM transaccion WHERE transaccion_id=74;
SELECT * FROM detalle_orden WHERE detalle_orden_id=228;
SELECT * FROM boleto WHERE boleto_id=212;
SELECT * FROM movimiento WHERE movimiento_id=1;
```

La consulta del ejemplo de transacción devuelve **`false`**. El contraste completo devuelve **28 coincidencias y 9 diferencias**.

| Ejemplo | Publicado | Observado en esta carga |
|---|---|---|
| País de Argentina | ID 6 | ID **10**. El 6 es Anguila |
| Anfitrión 1, Canadá | País 14 | País **37**. El 14 es Austria |
| Técnico 58 | País 48 | País **129** |
| Árbitro 6 | País 58 | País **155** |
| Orden 74 | Cuenta 1,935,400 | Cuenta **1,935,432** |
| Transacción 74 | Orden 74, 3,500 USD | Orden **75**, **5,200 USD** |
| Detalle 228 | Orden 74, asiento 125,897, 1,750 USD | Orden **71**, asiento **6,409,138**, **5,725 USD** |
| Boleto 212 | Asiento 125,897, transacción 74 | Asiento **5,461,501**, transacción **71** |
| Movimiento 1 | 950,053 → 207,923, a las 17:28:02 | **949,979 → 1,902,427**, a las **17:10:48** |

El seguimiento de los hallazgos anteriores de código se contrastó con las definiciones instaladas y con el inventario.

```sql
SELECT pg_get_functiondef('validar_asiento()'::regprocedure);
SELECT indexdef FROM pg_indexes WHERE indexname='uq_asiento_lugar';
SELECT tgname FROM pg_trigger WHERE NOT tgisinternal
  AND tgrelid IN ('bloque_categoria'::regclass,'partido'::regclass,
                  'detalle_catalogo'::regclass,'fase_venta'::regclass);

SELECT count(*),count(*) FILTER (WHERE local_id IS NULL OR visitante_id IS NULL)
FROM detalle_catalogo JOIN partido USING (partido_id) WHERE tipo_boleto_id=3;

WITH f AS (
  SELECT partido_id,upper(trim(bc.nombre)),upper(trim(a.fila)),
         count(*) plazas,count(DISTINCT a.numero) numeros,
         count(DISTINCT categoria_id) categorias
  FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id) GROUP BY 1,2,3
)
SELECT count(*),sum(plazas-numeros),count(*) FILTER (WHERE categorias>1) FROM f;

SELECT 'A'::varchar='a'::varchar,'A'::varchar='A '::varchar;
```

La clave única sigue siendo `(bloque_categoria_id, fila, numero)`. La consulta sobre los cuatro padres devuelve **0 filas**. El catálogo de equipo devuelve **72 partidos y 0 con participantes desconocidos**. El inventario devuelve **397,149 filas físicas, 0 plazas duplicadas y 0 filas compartidas entre categorías**. Las comparaciones de etiquetas devuelven **`false / false`**.

### 12. Archivo `mundial_venta.dump`

```powershell
$env:PGCLIENTENCODING = 'UTF8'
$dump = 'C:\Users\jorge\Mundial\mundial_venta.dump'
$pgRestore = 'C:\Program Files\PostgreSQL\18\bin\pg_restore.exe'
Get-Item -LiteralPath $dump | Select-Object Length,LastWriteTime
$indice = & $pgRestore -l $dump
$indice | Select-Object -First 15
($indice | Select-String ' TABLE DATA ').Count
```

El archivo tiene **378,592,178 bytes**, formato **CUSTOM**, compresión **gzip**, **383 entradas** de índice y **38 `TABLE DATA`**. La cabecera identifica `mundial_venta`, creada en archivo el **11/12/2026 a las 05:30:00** por `pg_dump` **18.6**. La última escritura registrada es de las **05:31:07**.

Además se leyó en salida estándar el bloque `COPY` de `orden` mediante `pg_restore --data-only --table=orden --file=-`, sin ejecutar su contenido. El conteo del archivo dio **1,453,481 pagadas, 46,156 expiradas y 30,637 canceladas**. Su suma y distribución coinciden con la consulta a la base:

```sql
SELECT estado,count(*) FROM orden GROUP BY estado ORDER BY estado;
```

La verificación del respaldo comprende su índice y las filas archivadas de `orden`. La comprobación de las demás cifras corresponde a la base local auditada.