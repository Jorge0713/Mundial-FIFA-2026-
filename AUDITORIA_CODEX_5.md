# Auditoría 5 · Mundial FIFA 2026 · Carga del 11 de diciembre de 2026, 00:18

| Comprobación | Valor A observado | Valor B de contraste | ¿Cuadra? |
|---|---:|---:|---|
| 1. Asientos por orden | 1,514,298 órdenes de 1 a 10 asientos. Ninguna vacía y ninguna por encima de 10 | Máximo 10, en todos los estados | Sí |
| 2. Paquetes completos | 119,373 órdenes con paquete. Ninguna incompleta | Mismos partidos del catálogo y misma cantidad de personas en cada partido | Sí |
| 2. Venue Series de nueve partidos | 504 series de nueve partidos, todas de una persona | Una persona por serie para respetar el tope | Sí |
| 3. Venta por partido y categoría | 1,230 combinaciones con inventario. Mínimo 80.76923 %, máximo 89.61676 % | Entre 80 % y 90 % en cada combinación | Sí |
| 3. Final más vendida | M104, 71,917 de 80,663 asientos, 89.15736 % | Primer lugar tanto en boletos como en porcentaje. M92 es segundo en boletos con 71,290 | Sí |
| 4. Cuotas de estadio y equipo | 277,018 y 390,024 boletos | 277,000 y 390,000, con tolerancia de ±2 % | Sí |
| 4. Cuotas de Venue Series y Follow My Team | 64,022 y 39,007 boletos | 64,000 y 39,000, con tolerancia de ±2 % | Sí |
| 5. Casos explícitos, datos de compra y pago | 36 órdenes, 96 combinaciones de producto, categoría, fase y partido, 137 detalles y 126 boletos | Los 36 desgloses de `pruebas/casos_venta.md` | Sí, 36 de 36 |
| 5. Descripción narrativa de los casos | La orden 8 tiene **dos** individuales de Houston | El título del caso 18 dice **uno** | **35 de 36 coinciden literalmente** |
| 6. Boleto de equipo de una selección | 57,614 cuentas activas con el producto. Todas tienen exactamente una selección común | Una selección por cuenta entre todas sus órdenes pendientes o pagadas | Sí |
| 6. Incompatibilidades anteriores al sorteo | 0 cuentas con equipo y estadio. 0 con equipo e individual de grupos | 0 en preventa Visa y sorteo anticipado | Sí |
| 7. Capacidad e inventario | 6,828,969 asientos | 6,828,969 plazas FIFA. Diferencia cero en cada uno de los 104 partidos | Sí |
| 7. Emisión y ocupación | 5,724,550 boletos, 5,724,550 ocupados y 5,724,550 detalles pagados | 0 diferencias por asiento y por pareja orden–asiento | Sí |
| 8. Órdenes | 1,514,298. Pagadas 1,438,043, expiradas 45,806, canceladas 30,449, pendientes 0 | Mismos totales esperados | Sí |
| 8. Detalles y transacciones | 6,028,653 detalles y 1,605,112 intentos, de los cuales 167,069 fueron rechazados | Mismos totales esperados | Sí |
| 8. Aprobaciones e importe | Una aprobación por pagada. **4,451,304,750 USD** aprobados | 4,451,304,750 USD en detalles pagados. Ningún intento con monto incorrecto | Sí |
| 8. Precio y localidad | 0 diferencias de precio, partido o categoría en 6,028,653 detalles | Tarifa del catálogo y ubicación del asiento | Sí |
| 9. Movimientos | 11, con origen igual al dueño anterior en los 11. Ninguno de hospitalidad | 5 transferencias y 6 reventas, incluidos sus estados y cadenas de titularidad | Sí |
| 10. Torneo | 211 países, 0 apellidos nulos en personal y árbitros, 39 estadísticas y 8,068 valores | Cifras esperadas | Sí |
| 10. Cronología y alineación | 9,787 eventos en 104 partidos. 5,323 alineaciones, con 11 titulares y un capitán en cada uno de los 208 equipos-partido | Cobertura completa. M85 conserva dos avisos de final de la fuente | Sí, con esa particularidad |
| 11. Totales publicados y restauradores | `104 / 4256968 / 1514298 / 6028653 / 5724550` | Partidos, cuentas, órdenes, detalles y boletos que esperan las tres restauraciones | Sí |
| 11. Diccionario y respaldo | Los totales principales coinciden. Hay desgloses, ejemplos y referencias al respaldo anterior | Carga y archivo locales del 11 de diciembre | **Parcial** |

**Dictamen.** La carga cumple el nuevo máximo de diez asientos sin dejar paquetes a medias, perder las metas de venta ni infringir las dos reglas del Boleto de equipo. Los cuadres económicos cierran tanto en el total como por orden y por asiento. La discrepancia del caso 18 está en su descripción: la base, el desglose del caso y la instrucción de compra coinciden en dos individuales.

La conexión devolvió `mundial_venta | auditor | 18.6 | UTF8 | on` para base, usuario, versión, codificación y modo de solo lectura. Las **96 reglas con cero violaciones** y los **13 de 13 casos de paquetes** son resultados previos comunicados por el proyecto. Esta auditoría utilizó consultas independientes. No se ejecutaron compras, restauraciones ni las dos suites completas, y no se modificaron archivos del repositorio.

## Hallazgos por gravedad

### Alta

**Siguen los dos hallazgos de código de la auditoría 4:** concurrencia entre órdenes de una cuenta y concurrencia al registrar una plaza física. En esta carga hay **0 cuentas infractoras, 0 plazas físicas duplicadas y 0 filas físicas compartidas entre categorías**. Se mantienen las correcciones propuestas en la auditoría anterior para ambos casos. [Auditoría 4](AUDITORIA_CODEX_4.md) · [Esquema](esquema/01_esquema.sql) · [Triggers](esquema/03_venta.sql)

### Media

**Siguen los hallazgos anteriores sobre la edición del bloque padre, las altas fuera de la plantilla y la reinterpretación de compras por cambios en el catálogo o en los participantes, incluido el caso de nulos.** Los 72 partidos ofertados como Boleto de equipo tienen identificados a ambos participantes. Las correcciones propuestas en la auditoría 4 siguen aplicando. [Auditoría 4](AUDITORIA_CODEX_4.md) · [Triggers](esquema/03_venta.sql)

### Baja

**El título del caso 18 cuenta mal los individuales de Houston.** En la orden **8**, el Boleto de estadio cubre cinco partidos de Seattle con una plaza por partido. El individual de M35 cubre los asientos **2,228,977 y 2,228,978**, ambos de categoría 2. Se emitieron siete boletos. En `scraper/venta.js`, la misma línea escribe «un boleto individual» y construye la compra con cantidad `2`. La corrección es cambiar el texto a «dos boletos individuales en Houston» en el generador y regenerar el catálogo de casos por la vía habitual. [Generador, línea 198](scraper/venta.js#L198) · [Casos de venta](pruebas/casos_venta.md)

**El diccionario conserva desgloses y ejemplos de otras cargas.** El hallazgo de la auditoría 4 sigue vigente. Las cifras principales del diccionario están actualizadas, pero nueve de sus 37 ejemplos de fila difieren del registro que identifica su llave.

| Dato o ejemplo | En el diccionario | En la carga auditada |
|---|---|---|
| Cuentas masculinas / femeninas | 2,042,398 / 2,043,771 | **2,042,941 / 2,043,228** |
| Transacciones sin terminación de tarjeta | 564,242 | **577,175** |
| Argentina y Canadá | Argentina `pais_id=6`. Canadá, anfitrión 1, `pais_id=14` | Argentina **10**. Canadá **37**. Los IDs 6 y 14 corresponden a Anguila y Austria |
| Técnico 58 / árbitro 6 | País 48 / país 58 | País **129**, México / país **155**, Qatar |
| Orden 74 | Cuenta 1,935,400 | Cuenta **1,935,403** |
| Transacción 74 | Orden 74, monto 3,500 USD | Orden **75**, monto **5,200 USD** |
| Detalle 228 | Orden 74, asiento 125,897, precio 1,750 USD | Orden **71**, asiento **6,409,138**, precio **5,725 USD** |
| Boleto 212 | Asiento 125,897, transacción 74 | Asiento **5,461,501**, transacción **71** |
| Movimiento 1 | 950,053 → 207,923 a las 17:28:02 | **950,010 → 4,015,242 a las 17:13:08** |

Los dos desvíos de género se compensan en el total. `otro` y `prefiero_no_decirlo` sí coinciden, con **42,834** y **127,965**. La corrección propuesta es extraer de la misma carga los desgloses y las filas usadas como ejemplos. [Diccionario](documentacion/BASE_DE_DATOS.md)

**Dos guías identifican el respaldo por una fecha anterior.** La guía de Windows describe `mundial_venta.dump` como un archivo del 10 de diciembre de 371 MB. La de Ubuntu menciona el 10 de diciembre a las 09:25. El archivo local tiene **377,977,916 bytes, 360.47 MiB**, y su cabecera indica **11/12/2026 00:35:19**. Su índice contiene 38 entradas `TABLE DATA`. La lectura del bloque `orden` del propio archivo devuelve los tres conteos de estados de la carga nueva. Conviene actualizar fecha y tamaño y asociar la constancia de restauración al archivo que efectivamente se probó. [Guía de Windows, línea 56](documentacion/DUMP_Y_RESTAURAR.md#L56) · [Guía de Ubuntu, línea 82](documentacion/DUMP_UBUNTU.md#L82)

**M85 conserva dos avisos de final en el minuto 97.** Son las filas **7,716 y 7,717**. La copia local de FIFA trae dos eventos de tipo 26, a las `04:58:15.496Z` y `05:24:59.623Z`. El generador ya toma el primero para la hora de término y conserva ambos en la cronología. Los 104 partidos sí tienen cierre. Para evitar que una consulta cuente dos finales deportivos en M85, basta documentar esta particularidad junto a `cronologia` y contar partidos distintos al medir cobertura. [Tratamiento de la hora de término](scraper/scrapear.js#L492) · [Carga de los eventos](scraper/scrapear.js#L588)

**Seguimiento de las demás observaciones bajas.** Sigue la observación sobre las pruebas negativas que aceptan cualquier excepción. Las validaciones masivas de compatibilidad siguen filtrando pagadas y esta carga tiene cero pendientes. También siguen la distinción de etiquetas por mayúsculas o espacios y la asignación de género por nombre como convención del simulador. Las propuestas de la auditoría 4 siguen vigentes. [Pruebas de paquetes](pruebas/prueba_paquetes.sql) · [Validaciones](pruebas/validaciones.sql) · [Generador de cuentas](scraper/cuentas.js#L97)

## Consultas y resultados

Los bloques siguientes se pueden reproducir en `psql`. `:lineas` expande una consulta guardada en el cliente. Así se reutiliza el cruce de venta sin crear vistas ni tablas temporales.

```sql
SELECT current_database(), current_user, current_setting('server_version'),
       current_setting('client_encoding'), current_setting('transaction_read_only');

SELECT $q$
  SELECT o.orden_id, o.cuenta_id, o.fecha_hora, o.estado,
         d.asiento_id, d.precio, cp.precio_base, cp.categoria_id,
         cp.fase_venta_id, t.nombre AS tipo, dc.partido_id,
         p.estadio_id, p.ronda_id, p.local_id, p.visitante_id
  FROM orden o JOIN detalle_orden d USING (orden_id)
  JOIN catalogo_precio cp USING (catalogo_precio_id)
  JOIN detalle_catalogo dc USING (detalle_catalogo_id)
  JOIN tipo_boleto t USING (tipo_boleto_id) JOIN partido p USING (partido_id)
$q$ AS lineas \gset
```

### 1. Distribución completa de asientos por orden

```sql
WITH g AS (
  SELECT o.orden_id, count(d.orden_id) AS asientos
  FROM orden o LEFT JOIN detalle_orden d USING (orden_id)
  GROUP BY o.orden_id
)
SELECT asientos, count(*) AS ordenes
FROM g GROUP BY asientos ORDER BY asientos;
```

| Asientos | Órdenes | Asientos | Órdenes |
|---:|---:|---:|---:|
| 1 | 226,687 | 6 | 128,159 |
| 2 | 252,403 | 7 | 86,938 |
| 3 | 268,572 | 8 | 75,416 |
| 4 | 277,677 | 9 | 64,252 |
| 5 | 104,064 | 10 | 30,130 |

La distribución suma **1,514,298 órdenes** y, ponderada por asientos, **6,028,653 detalles**. El `LEFT JOIN` incluye cualquier orden vacía. El generador lee `max_asientos_orden = 10`, quita renglones completos del final y, si solo queda un paquete demasiado grande, reduce su cantidad de personas. La regla de validación cuenta órdenes con más de diez detalles. El tope es una propiedad de esta generación. [Configuración](scraper/fuentes/venta.json#L45) · [Función `ajusta`](scraper/venta.js#L310) · [Regla de validación](pruebas/validaciones.sql#L879)

### 2. Integridad de los paquetes después del recorte

La primera consulta contrasta cada grupo comprado con los partidos del catálogo para su sede o selección. Conserva categoría y fase, por lo que detectaría, por ejemplo, una plaza de categoría 1 que faltara en un partido aunque sobrara otra de categoría 2.

```sql
WITH l AS (:lineas), g AS (
  SELECT orden_id, tipo, categoria_id, fase_venta_id,
         CASE WHEN tipo IN ('Boleto de estadio','Venue Series')
              THEN estadio_id END AS sede,
         partido_id, count(*) n
  FROM l WHERE tipo NOT IN ('Individual','Single Match')
  GROUP BY 1,2,3,4,5,6
), perfil AS (
  SELECT orden_id, tipo, categoria_id, fase_venta_id, sede,
         array_agg(partido_id ORDER BY partido_id) ms, min(n) menor, max(n) mayor
  FROM g GROUP BY 1,2,3,4,5
), catalogo AS (
  SELECT t.nombre tipo, dc.partido_id, p.estadio_id, p.local_id, p.visitante_id
  FROM detalle_catalogo dc JOIN tipo_boleto t USING (tipo_boleto_id)
  JOIN partido p USING (partido_id)
), modelos AS (
  SELECT tipo, estadio_id id, array_agg(partido_id ORDER BY partido_id) ms
  FROM catalogo WHERE tipo IN ('Boleto de estadio','Venue Series') GROUP BY 1,2
  UNION ALL
  SELECT tipo, s.seleccion_id, array_agg(partido_id ORDER BY partido_id)
  FROM catalogo c JOIN seleccion s ON s.seleccion_id IN (c.local_id,c.visitante_id)
  WHERE tipo IN ('Boleto de equipo','Follow My Team')
    AND (tipo <> 'Follow My Team' OR NOT EXISTS (
      SELECT FROM anfitrion JOIN pais USING (pais_id) WHERE codigo=s.codigo
    ))
  GROUP BY 1,2
)
SELECT p.tipo, count(*) grupos,
       count(*) FILTER (WHERE menor<>mayor OR m.id IS NULL) incompletos,
       count(*) FILTER (WHERE cardinality(p.ms)=9) de_nueve,
       max(mayor) FILTER (WHERE cardinality(p.ms)=9) personas_en_nueve,
       min(orden_id) FILTER (WHERE cardinality(p.ms)=9) ejemplo
FROM perfil p LEFT JOIN modelos m ON (m.tipo,m.ms)=(p.tipo,p.ms)
 AND (p.sede IS NULL OR p.sede=m.id)
GROUP BY 1 ORDER BY 1;
```

| Tipo | Grupos de compra | Incompletos |
|---|---:|---:|
| Boleto de equipo | 60,953 | 0 |
| Boleto de estadio | 41,486 | 0 |
| Follow My Team | 7,734 | 0 |
| Venue Series | 9,201 | 0 |

**Venue Series** devolvió **504** grupos de nueve partidos, máximo **una persona** y primera orden de ejemplo **447**. La orden 14 ilustra por qué se conservó la categoría: contiene dos grupos completos de Francia, uno en categoría 1 y otro en categoría 2.

La segunda consulta comprueba también el criterio instalado de `paquete_completo`. Evalúa una representante por composición idéntica dentro de cada estado y atribuye el resultado a todas las órdenes que comparten esa composición.

```sql
WITH l AS (:lineas), perfiles AS (
  SELECT orden_id, estado,
         array_agg(ROW(tipo,categoria_id,fase_venta_id,partido_id)::text
                   ORDER BY tipo,categoria_id,fase_venta_id,partido_id) firma
  FROM l WHERE tipo NOT IN ('Individual','Single Match')
  GROUP BY 1,2
), modelos AS (
  SELECT estado, firma, min(orden_id) id, count(*) n
  FROM perfiles GROUP BY 1,2
)
SELECT estado, sum(n) ordenes, count(*) composiciones,
       coalesce(sum(n) FILTER (WHERE paquete_completo(id) IS DISTINCT FROM true),0)
         AS incompletas
FROM modelos GROUP BY 1;
```

| Estado | Órdenes con paquete | Composiciones | Incompletas |
|---|---:|---:|---:|
| Pagada | 112,975 | 1,532 | 0 |
| Expirada | 3,874 | 1,122 | 0 |
| Cancelada | 2,524 | 940 | 0 |

### 3. Capacidad, venta por categoría y posición de la final

```sql
WITH c AS (
  SELECT bc.partido_id, bc.categoria_id, count(*) n,
         count(*) FILTER (WHERE a.estado='ocupado') v
  FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
  GROUP BY 1,2
), m AS (
  SELECT partido_id, sum(n) n, sum(v) v FROM c GROUP BY 1
)
SELECT (SELECT count(*) FROM c) combinaciones,
       (SELECT count(*) FROM c WHERE 10*v NOT BETWEEN 8*n AND 9*n) fuera,
       (SELECT round(min(100.0*v/n),5) FROM c) minimo_pct,
       (SELECT round(max(100.0*v/n),5) FROM c) maximo_pct,
       count(*) partidos, sum(m.n) asientos, sum(capacidad_fifa) plazas,
       count(*) FILTER (WHERE m.n IS DISTINCT FROM capacidad_fifa) aforos_distintos,
       (array_agg(p.partido_id ORDER BY v DESC))[1:2] lideres_en_boletos,
       (array_agg(v ORDER BY v DESC))[1:2] boletos,
       (array_agg(p.partido_id ORDER BY v/n DESC))[1:2] lideres_en_porcentaje,
       max(round(100.0*v/n,5)) mayor_pct
FROM partido p JOIN estadio USING (estadio_id) LEFT JOIN m USING (partido_id);

SELECT capacidad_fifa FROM partido JOIN estadio USING (estadio_id)
WHERE partido_id=104;
```

Resultado de capacidad: **104 partidos, 6,828,969 asientos y 6,828,969 plazas, 0 diferencias individuales**. Resultado de categorías: **1,230 examinadas, 0 fuera**, con extremos **80.76923 % y 89.61676 %**. La prueba del intervalo usa enteros antes de redondear. Por volumen lideran **M104 y M92**, con **71,917 y 71,290**. Por porcentaje lideran **M104 y M101**. La final alcanza **89.15736 %** con un aforo de **80,663**.

### 4. Cuotas de boletos por producto

```sql
WITH l AS (:lineas)
SELECT tipo, count(*) AS boletos
FROM l WHERE estado='pagada' GROUP BY tipo ORDER BY tipo;
```

| Producto | Vendidos | Meta | Diferencia | Desviación |
|---|---:|---:|---:|---:|
| Boleto de estadio | 277,018 | 277,000 | +18 | +0.00650 % |
| Boleto de equipo | 390,024 | 390,000 | +24 | +0.00615 % |
| Venue Series | 64,022 | 64,000 | +22 | +0.03438 % |
| Follow My Team | 39,007 | 39,000 | +7 | +0.01795 % |

Los otros productos devolvieron **4,801,224 Individual** y **153,255 Single Match**. Los seis suman **5,724,550**. El apartado 7 comprueba la correspondencia de cada detalle pagado con su boleto. [Cuotas del generador](scraper/fuentes/venta.json)

### 5. Los 36 casos explícitos

Se compararon folio, cuenta, fecha, estado, secuencia de pagos, método, emisor, terminación, boletos emitidos y cantidades por producto, categoría, fase y partido con cada fila del catálogo de casos.

```sql
WITH l AS (:lineas), g AS (
  SELECT orden_id, tipo, c.nombre cat, f.nombre fase, partido_id, count(*) n
  FROM l JOIN categoria c USING (categoria_id) JOIN fase_venta f USING (fase_venta_id)
  WHERE orden_id BETWEEN 1 AND 36 GROUP BY 1,2,3,4,5
), pagos AS (
  SELECT orden_id,
         string_agg(concat(t.estado,' (',m.nombre,' ',m.emisor,
                     coalesce(' ···'||terminacion,''),')'),
                    ' → ' ORDER BY t.fecha_hora,t.transaccion_id) pagos
  FROM transaccion t JOIN metodo_pago m USING (metodo_pago_id)
  WHERE orden_id BETWEEN 1 AND 36 GROUP BY 1
)
SELECT o.orden_id, o.folio, o.cuenta_id, o.fecha_hora, o.estado, p.pagos,
       (SELECT count(*) FROM boleto JOIN transaccion USING (transaccion_id)
        WHERE orden_id=o.orden_id) boletos,
       string_agg(concat_ws('/',tipo,cat,fase,partido_id,n),';'
                  ORDER BY tipo,cat,partido_id) desglose
FROM orden o JOIN g USING (orden_id) LEFT JOIN pagos p USING (orden_id)
GROUP BY o.orden_id,p.pagos ORDER BY o.orden_id;
```

Cada celda muestra **orden (caso) · detalles/boletos emitidos**. Los 36 desgloses y sus campos de compra y pago coinciden con el documento.

| Órdenes 1–12 | Órdenes 13–24 | Órdenes 25–36 |
|---|---|---|
| 1 (23) · 6/6 | 13 (2) · 7/7 | 25 (33) · 2/2 |
| 2 (24) · 7/7 | 14 (16) · 6/6 | 26 (20) · 8/8 |
| 3 (15) · 3/3 | 15 (12) · 6/6 | 27 (25) · 2/2 |
| 4 (1) · 2/2 | 16 (35) · 2/2 | 28 (21) · 2/2 |
| 5 (13) · 3/3 | 17 (6) · 6/6 | 29 (36) · 1/1 |
| 6 (34) · 2/2 | 18 (32) · 2/0 | 30 (5) · 6/6 |
| 7 (19) · 2/2 | 19 (3) · 6/6 | 31 (8) · 2/2 |
| **8 (18) · 7/7** | 20 (27) · 4/4 | 32 (26) · 2/2 |
| 9 (11) · 2/2 | 21 (10) · 4/4 | 33 (7) · 4/4 |
| 10 (14) · 5/5 | 22 (22) · 4/4 | 34 (28) · 3/3 |
| 11 (17) · 4/4 | 23 (4) · 4/4 | 35 (9) · 2/2 |
| 12 (30) · 3/0 | 24 (29) · 2/0 | 36 (31) · 4/0 |

Las órdenes **6, 16 y 29** corresponden a la cuenta **1,599,145** en tres fases. Las órdenes **27 y 32** corresponden a la cuenta **1,175,019**, con hospitalidad y venta normal de M9 en órdenes separadas. La **20** tiene un rechazo y una aprobación. La **34** tiene dos rechazos y una aprobación. La **12** expiró tras un rechazo. Las **18, 24 y 36** cerraron sin intento de pago.

```sql
WITH l AS (:lineas)
SELECT orden_id, cuenta_id, fecha_hora, estado, partido_id,
       array_agg(asiento_id ORDER BY asiento_id) asientos
FROM l WHERE orden_id IN (24,25) OR (orden_id=8 AND partido_id=35)
GROUP BY 1,2,3,4,5 ORDER BY 1;
```

| Orden | Cuenta | Fecha y hora | Resultado |
|---:|---:|---|---|
| 8 | 174,832 | 28/10/2025 00:32:43 | M35, pagada, asientos **2,228,977 y 2,228,978** |
| 24 | 2,553,826 | 03/01/2026 08:13:37 | M18, expirada, asientos **1,116,030 y 1,116,031** |
| 25 | 2,553,826 | 03/01/2026 09:13:37 | M18, pagada, **los mismos dos asientos una hora después** |

### 6. Reglas del Boleto de equipo por cuenta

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
SELECT n AS selecciones_comunes,count(*) AS cuentas FROM comunes GROUP BY 1;

WITH l AS (:lineas), c AS (
  SELECT cuenta_id, bool_or(tipo='Boleto de equipo') equipo,
         bool_or(tipo='Boleto de estadio') estadio,
         bool_or(tipo='Individual' AND ronda_id=1) individual_grupos
  FROM l WHERE estado IN ('pendiente','pagada') AND fase_venta_id IN (1,2)
  GROUP BY 1
)
SELECT count(*) FILTER (WHERE equipo),count(*) FILTER (WHERE equipo AND estadio),
       count(*) FILTER (WHERE equipo AND individual_grupos) FROM c;

WITH l AS (:lineas), c AS (
  SELECT cuenta_id,bool_or(tipo='Boleto de equipo') equipo,
         bool_or(tipo='Boleto de estadio' OR
                (tipo='Individual' AND ronda_id=1)) incompatible
  FROM l WHERE estado IN ('pendiente','pagada') AND fecha_hora<DATE '2025-12-05'
  GROUP BY 1
)
SELECT count(*) FILTER (WHERE equipo),count(*) FILTER (WHERE equipo AND incompatible)
FROM c;

SELECT DISTINCT f.fase_venta_id,f.nombre FROM catalogo_precio
JOIN detalle_catalogo USING (detalle_catalogo_id) JOIN tipo_boleto t USING (tipo_boleto_id)
JOIN fase_venta f USING (fase_venta_id) WHERE t.nombre='Boleto de equipo' ORDER BY 1;
```

Resultados: **una selección común en 57,614 cuentas**; ninguna cuenta con cero o varias. El cruce por fases devuelve **57,614 / 0 / 0**. El cruce independiente por fecha devuelve **57,614 / 0**. Las fases del catálogo son **1, Sorteo preferente de Visa**, y **2, Sorteo anticipado**. La ronda 1 es `Fase de grupos`.

### 7. Correspondencia individual entre asientos, boletos y detalles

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

SELECT count(*) FILTER (WHERE (a.estado='ocupado')<>(b.asiento_id IS NOT NULL)) diferencias,
       count(b.asiento_id) boletos, count(*) FILTER (WHERE a.estado='reservado') reservados,
       count(*) FILTER (WHERE a.accesible) accesibles
FROM asiento a LEFT JOIN boleto b USING (asiento_id);

SELECT estado,count(*) FROM asiento GROUP BY 1;
```

Resultados: **0 / 0 / 0** en emisión. En el cruce de inventario: **0 diferencias, 5,724,550 boletos, 0 reservados y 39,026 accesibles**. Los estados del inventario son **5,724,550 ocupados** y **1,104,419 disponibles**.

### 8. Órdenes, intentos, importes y precios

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
GROUP BY 1 ORDER BY 1;

SELECT estado,count(*),sum(monto),count(*) FILTER (WHERE terminacion IS NULL)
FROM transaccion GROUP BY 1;

SELECT count(*) detalles,count(*) FILTER (WHERE d.precio<>cp.precio_base) mal_precio,
       count(*) FILTER (WHERE (bc.partido_id,bc.categoria_id)
                            <>(dc.partido_id,cp.categoria_id)) mala_localidad
FROM detalle_orden d JOIN asiento a USING (asiento_id)
JOIN bloque_categoria bc USING (bloque_categoria_id)
JOIN catalogo_precio cp USING (catalogo_precio_id)
JOIN detalle_catalogo dc USING (detalle_catalogo_id);
```

| Estado de orden | Órdenes | Detalles | Intentos | Aprobaciones | USD en detalles |
|---|---:|---:|---:|---:|---:|
| Pagada | 1,438,043 | 5,724,550 | 1,582,157 | 1,438,043 | 4,451,304,750 |
| Expirada | 45,806 | 182,526 | 13,759 | 0 | 143,519,470 |
| Cancelada | 30,449 | 121,577 | 9,196 | 0 | 93,740,075 |

En los tres estados se obtuvieron **0 órdenes vacías, 0 errores de aprobación y 0 diferencias de monto**. El mínimo y el máximo verifican todos los intentos de cada orden, incluidos los reintentos. Las aprobadas suman **4,451,304,750 USD** y las **167,069 rechazadas**, **520,056,880 USD** en intentos. Hubo **516,965** aprobadas y **60,210** rechazadas sin terminación. El cruce de catálogo devolvió **6,028,653 / 0 / 0**.

### 9. Movimientos y titularidad anterior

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
    SELECT t2.orden_id FROM movimiento m2 JOIN boleto b2 USING (boleto_id)
    JOIN transaccion t2 USING (transaccion_id)
  )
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

Las **11 filas** coinciden con el anexo de movimientos en orden, partido, posición del boleto, tipo, monto, fecha, destino y respuesta. Los 11 orígenes coinciden con el dueño anterior y los 11 boletos son normales. Hubo **3 transferencias aceptadas, 1 rechazada y 1 pendiente**, y **4 reventas aceptadas, 1 rechazada y 1 pendiente**.

La cadena de los movimientos **7 y 8** conserva el boleto **48** y pasa por las cuentas **2,637,707 → 3,257,365 → 1,058,153**. El movimiento **9** es la reventa del boleto **57**, M19 de la orden **15**, desde la cuenta **4,059,822** a la **3,503,056**. [Casos y movimientos esperados](pruebas/casos_venta.md)

### 10. Torneo

```sql
SELECT (SELECT count(*) FROM pais) paises,
       (SELECT count(*) FROM personal_seleccion) personal,
       (SELECT count(*) FROM personal_seleccion WHERE nullif(trim(apellido),'') IS NULL)
         apellidos_ausentes,
       (SELECT count(*) FROM arbitro WHERE apellido IS NULL) arbitros_sin_apellido,
       (SELECT count(*) FROM estadistica) estadisticas,
       (SELECT count(*) FROM estadistica_partido) valores,
       (SELECT count(*) FROM partido) partidos,
       (SELECT count(*) FROM cronologia) eventos,
       (SELECT count(*) FROM alineacion) alineaciones;

WITH s AS (
  SELECT partido_id,seleccion_id,count(*) n FROM estadistica_partido GROUP BY 1,2
)
SELECT n,count(*) equipos_partido,min(partido_id),max(partido_id) FROM s GROUP BY 1;

WITH e AS (
  SELECT partido_id,id FROM partido
  CROSS JOIN LATERAL (VALUES(local_id),(visitante_id)) x(id)
), a AS (
  SELECT partido_id,seleccion_id id,count(*) FILTER (WHERE titular) t,
         count(*) FILTER (WHERE capitan) c
  FROM alineacion JOIN personal_seleccion USING (personal_seleccion_id) GROUP BY 1,2
)
SELECT count(*) equipos_partido,
       count(*) FILTER (WHERE e.id IS NULL OR t IS DISTINCT FROM 11
                         OR c IS DISTINCT FROM 1) diferencias
FROM e FULL JOIN a USING (partido_id,id);

WITH g AS (
  SELECT p.partido_id,count(c.cronologia_id) eventos,
         count(*) FILTER (WHERE e.nombre='Final de partido') finales
  FROM partido p LEFT JOIN cronologia c USING (partido_id)
  LEFT JOIN evento e USING (evento_id) GROUP BY 1
)
SELECT * FROM g WHERE eventos=0 OR finales<>1;

SELECT cronologia_id,periodo,minuto FROM cronologia JOIN evento USING (evento_id)
WHERE partido_id=85 AND nombre='Final de partido' ORDER BY 1;
```

Resultado general: **211 / 1,759 / 0 / 0 / 39 / 8,068 / 104 / 9,787 / 5,323**. Hay **206 equipos-partido con 39 valores** y **dos con 17**, ambos de M16, igual que en la auditoría 4. La alineación devuelve **208 equipos-partido y 0 diferencias**. El único resultado de la consulta de cierres es **M85, 80 eventos, 2 finales**. Las filas **7,716 y 7,717** tienen `periodo='fin_del_partido'` y `minuto=97`. [Copia local de la cronología de M85](scraper/.cache/_timelines_17_285023_289287_400021527.json)

### 11. Totales publicados, ejemplos y seguimiento

```sql
SELECT (SELECT count(*) FROM partido),(SELECT count(*) FROM cuenta),
       (SELECT count(*) FROM orden),(SELECT count(*) FROM detalle_orden),
       (SELECT count(*) FROM boleto);

SELECT count(DISTINCT pais) FROM cuenta;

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
```

| Fuente contrastada | Resultado |
|---|---|
| `README.md`, `AGENTS.md`, `BASE_DE_DATOS.md` | Coinciden los totales principales que publica cada archivo. La base tiene **4,256,968 cuentas de 62 países**, **38 tablas** y ocupa **4,616 MB** según PostgreSQL |
| Torneo en el README y el diccionario | **12 grupos, 48 selecciones, 16 ciudades, 16 estadios, 1,248 jugadores, 511 técnicos, 169 árbitros y 832 designaciones** |
| Catálogo en el README y el diccionario | **12 categorías, 49,602 bloques, 6 tipos, 555 detalles de catálogo y 5,251 tarifas** |
| `CARGAR_BD_LOCAL.md` | Coinciden **4,256,968 cuentas, 6,828,969 asientos, 1,514,298 órdenes y 5,724,550 boletos** |
| `DUMP_Y_RESTAURAR.md`, `DUMP_UBUNTU.md`, `DUMP_MACOS.md` y los tres scripts `restaurar_*` | Coinciden los cinco conteos esperados: **104 / 4,256,968 / 1,514,298 / 6,028,653 / 5,724,550** |
| `scripts/generar_dump.ps1` | Coinciden su condición de **1,514,298 órdenes** y sus **38 entradas `TABLE DATA`** con la base y el índice del respaldo |
| `documentacion/TRIGGERS.md` y `documentacion/VENTA_EXAMEN.md` | Coinciden los **9 triggers habilitados** y los tres ejemplos de catálogo revisados abajo |

La fecha y el contenido del respaldo se comprobaron con `pg_restore -l ..\mundial_venta.dump` y con `pg_restore --data-only --table=orden --file=- ..\mundial_venta.dump`, contando en la salida estándar las filas del bloque `COPY`. El archivo contiene **1,438,043 pagadas, 45,806 expiradas y 30,449 canceladas**. Esta lectura verifica los datos archivados de `orden`; la prueba de restauración que cita la guía pertenece a su registro histórico.

```sql
SELECT count(*),count(*) FILTER (WHERE tgenabled='O')
FROM pg_trigger WHERE NOT tgisinternal;

SELECT 2*precio_base FROM catalogo_precio JOIN detalle_catalogo USING (detalle_catalogo_id)
WHERE (tipo_boleto_id,partido_id,categoria_id,fase_venta_id)=(1,104,1,4);

SELECT tipo_boleto_id,array_agg(partido_id ORDER BY partido_id)
FROM detalle_catalogo JOIN partido USING (partido_id)
WHERE (tipo_boleto_id=3 AND 2 IN (local_id,visitante_id))
   OR (tipo_boleto_id=5 AND estadio_id=(SELECT estadio_id FROM partido WHERE partido_id=104))
GROUP BY 1;
```

Resultados: **9 / 9 triggers**, **16,150 USD** por dos individuales de la final, **M1/M28/M53** para el paquete de México —seis boletos con dos personas— y **M7/M17/M41/M56/M67/M77/M91/M104** para Venue Series de Nueva York/Nueva Jersey —ocho boletos con una persona—.

```sql
SELECT genero,count(*) FROM cuenta GROUP BY 1 ORDER BY 1;
SELECT count(*) FROM transaccion WHERE terminacion IS NULL;
SELECT pais_id,codigo FROM pais WHERE pais_id IN (6,14) OR codigo IN ('ARG','CAN');
SELECT * FROM anfitrion WHERE anfitrion_id=1;
SELECT personal_seleccion_id,pais_id,cargo FROM cuerpo_tecnico WHERE personal_seleccion_id=58;
SELECT arbitro_id,nombre,apellido,pais_id FROM arbitro WHERE arbitro_id=6;
SELECT * FROM orden WHERE orden_id=74;
SELECT * FROM transaccion WHERE transaccion_id=74;
SELECT * FROM detalle_orden WHERE detalle_orden_id=228;
SELECT * FROM boleto WHERE boleto_id=212;
SELECT * FROM movimiento WHERE movimiento_id=1;
```

Estas consultas reproducen los valores de la tabla del hallazgo del diccionario. Para los 37 ejemplos se comparó la tupla completa con la fila de su tabla mediante `IS NOT DISTINCT FROM`. **28 coincidieron y 9 difirieron**. Por ejemplo, la siguiente consulta devuelve `false` para la transacción publicada.

```sql
SELECT EXISTS (
  SELECT FROM transaccion t WHERE t IS NOT DISTINCT FROM
  ROW(74,74,3,'2025-05-06 04:14:11','738399081777',3500.00,
      'aprobada','6459')::transaccion
);
```

Por último, se contrastaron las observaciones de código de la auditoría 4 con las definiciones instaladas y el inventario de esta carga.

```sql
SELECT pg_get_functiondef('validar_detalle_orden()'::regprocedure),
       pg_get_functiondef('validar_asiento()'::regprocedure);

SELECT indexdef FROM pg_indexes WHERE indexname='uq_asiento_lugar';

SELECT tgrelid::regclass,tgname FROM pg_trigger WHERE NOT tgisinternal
  AND tgrelid IN ('bloque_categoria'::regclass,'partido'::regclass,
                  'detalle_catalogo'::regclass,'fase_venta'::regclass);

SELECT count(*),count(*) FILTER (WHERE local_id IS NULL OR visitante_id IS NULL)
FROM detalle_catalogo JOIN tipo_boleto USING (tipo_boleto_id)
JOIN partido USING (partido_id) WHERE nombre='Boleto de equipo';

WITH f AS (
  SELECT bc.partido_id,upper(trim(bc.nombre)),upper(trim(a.fila)),
         count(*) plazas,count(DISTINCT a.numero) numeros,
         count(DISTINCT categoria_id) categorias
  FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id) GROUP BY 1,2,3
)
SELECT count(*) filas_fisicas,sum(plazas-numeros) duplicados,
       count(*) FILTER (WHERE categorias>1) filas_compartidas FROM f;

SELECT 'A'::varchar='a'::varchar,'A'::varchar='A '::varchar;
```

La clave única sigue siendo `(bloque_categoria_id, fila, numero)`. La consulta de triggers sobre los cuatro padres devuelve **0 filas**. El catálogo de equipo devuelve **72 partidos y 0 con participantes desconocidos**. El inventario normalizado devuelve **397,149 filas físicas / 0 duplicados / 0 filas compartidas**. Las dos comparaciones de etiquetas devuelven `false / false`. Los riesgos de código anteriores siguen vigentes y sus efectos no aparecen en los datos auditados.