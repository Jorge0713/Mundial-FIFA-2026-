# Auditoría final de Mundial FIFA 2026 · 10 de diciembre de 2026

| Comprobación | Valor A observado | Valor B de contraste | ¿Cuadra? |
|---|---:|---:|---|
| 1. Boleto de equipo de una sola selección | 51.839 cuentas con compra pagada | Las 51.839 tienen exactamente una selección común a todos sus partidos de ese producto | Sí |
| 1. Repetición del paquete | 51.968 órdenes pagadas de Boleto de equipo | 51.839 compradores distintos, 129 con dos órdenes | Sí |
| 1. Cuentas contando también intentos cerrados | 54.662 con algún detalle de Boleto de equipo | 51.839 con compra pagada + 2.823 con ese producto solo en órdenes inactivas | Sí |
| 2. Incompatibilidad anterior al sorteo | 0 cuentas con equipo y estadio, 0 con equipo e individual de grupos | 0 esperadas, tanto por fases como por fecha anterior al sorteo | Sí |
| 2. Combinaciones válidas | Orden 14, Francia en dos categorías. Orden 11, Japón más individual de M78 | Ambas pagadas y con paquete completo | Sí |
| 2. Órdenes expiradas y canceladas | El trigger solo consulta pendientes y pagadas | Una orden cerrada libera la restricción. Una pagada la conserva | Sí |
| 2. Dos compras simultáneas de la misma cuenta | Se bloquea `orden_id` | La regla se aplica a `cuenta_id`, que puede tener dos órdenes distintas | **No queda garantizado** |
| 3. Integridad de paquetes pagados | 86.848 órdenes con algún paquete, agrupadas en 374 composiciones distintas | 0 composiciones rechazadas por `paquete_completo` | Sí |
| 3. Follow My Team | Francia + Noruega pasa, con dos boletos en el M61 compartido | México como anfitrión y Francia sin su cruce de dieciseisavos fallan | Sí |
| 4. Boleto de estadio | 84 partidos repartidos entre 16 sedes | Columna del paquete clásico de FIFA, comparada partido por partido | **Sí, 16 de 16** |
| 5. Países | 211 códigos en `pais` | 211 en el JSON y 211 asociaciones según FIFA. Diferencia de códigos BD–JSON igual a 0 | Sí |
| 5. Países usados | 48 selecciones, 511 técnicos, 169 árbitros, 3 anfitriones y 4.256.968 cuentas | 0 referencias sin país. Las cuentas usan 62 países de residencia | Sí |
| 5. Apellidos | 1.759 personas, 0 apellidos nulos o vacíos | Las 26 correcciones del JSON tienen correspondencia individual en la base. Tres contrastadas además con fuentes públicas | Sí |
| 6. Estadísticas | 39 tipos y 8.068 valores | 206 equipos-partido con 39 valores y los dos de M16 con 17 cada uno | Sí |
| 6. Fuente del M16 | 34 valores guardados | 34 valores de las métricas seleccionadas en la copia del Data Hub, con 0 diferencias de identidad o valor | Sí |
| 6. Consultas de estadísticas de equipos | Ataque, distribución, defensa, disciplina y portería | Cinco consultas ejecutadas, 48 selecciones en cada una | Sí |
| 7. Capacidad e inventario | 6.828.969 asientos | 6.828.969 plazas FIFA, con igualdad individual en los 104 partidos | Sí |
| 7. Ocupación y emisión | 5.724.550 ocupados, 5.724.550 boletos y 5.724.550 detalles pagados | 0 diferencias por asiento y 0 por orden–asiento | Sí |
| 7. Venta por partido y categoría | 1.230 combinaciones con inventario, entre 80,76923 % y 89,61676 % | 80–90 %, comprobado antes de redondear | Sí, todas |
| 7. Final más vendida | M104, 71.917 de 80.663, **89,15736 %** | M92 es segundo en volumen con 71.290. M104 también lidera en porcentaje | Sí |
| 8. Órdenes y pagos | 1.469.119 órdenes, 1.395.313 pagadas | 1.395.313 aprobaciones, exactamente una por pagada y cero en las demás | Sí |
| 8. Importes y precios | 1.557.307 intentos y 6.029.080 detalles | 0 intentos con monto distinto de la orden y 0 detalles con precio distinto del catálogo actual | Sí |
| 8. Venta aprobada | 4.448.398.830 USD en detalles pagados | 4.448.398.830 USD aprobados | Sí |
| 9. Movimientos | 11, incluidos 1 de Boleto de equipo y 0 de hospitalidad | Los 11 orígenes coinciden con el dueño anterior | Sí |
| 10. Totales publicados | README, totales principales del diccionario, guía local y tres restauradores | Coinciden con la base en las cifras que publica cada uno | Sí |
| 10. Detalle del diccionario | Conteos por género y terminación de tarjeta, más ejemplos de país, orden y movimiento | Hay valores de una carga anterior | **No, en esos puntos** |
| 11. Hallazgos de la auditoría 3 | 0 colisiones físicas y 0 filas repartidas entre categorías en la carga | Persisten los huecos de concurrencia, edición del bloque padre y validación del mapa | **Datos correctos, hallazgos vigentes** |

**Dictamen.** La carga final cumple las dos reglas nuevas y los cuadres de venta. El riesgo principal está en una compra futura simultánea: dos órdenes de la misma cuenta pueden superar por separado la comprobación de selección o la de productos incompatibles. El otro hallazgo de gravedad alta sigue siendo la concurrencia al dar de alta asientos de distintas categorías en un mismo bloque físico.

La auditoría se hizo en `mundial_venta`, como `auditor`, con PostgreSQL **18.6**, cliente **UTF8**, aislamiento `read committed` y transacciones de solo lectura. Las 95 reglas con cero violaciones y los 13 de 13 casos son resultados previos comunicados por el proyecto. Las cifras de este informe proceden de consultas independientes. Se respetó la restricción de lectura sobre la base y el repositorio.

## Hallazgos por gravedad

### Alta · Dos órdenes simultáneas de una cuenta pueden admitir compras incompatibles

`validar_detalle_orden` bloquea la fila de la **orden** mediante `FOR UPDATE` y comparte un bloqueo de lectura sobre la tarifa. La búsqueda de partidos y productos recorre todas las órdenes activas de la **cuenta**. `ix_orden_cuenta` acelera esa búsqueda, pero dos órdenes diferentes conservan bloqueos diferentes.

Los paquetes de México, selección **2**, y Sudáfrica, selección **4**, ilustran el efecto. México comprende M1, M28 y M53. Sudáfrica comprende M1, M25 y M54. En secuencia, al reunir ambos paquetes desaparece la selección común y el trigger rechaza la combinación. Con dos órdenes simultáneas, cada transacción puede ver únicamente su propio paquete antes de que confirme la otra. Compartir M1 tampoco obliga a compartir asiento. La misma ventana existe entre un paquete de equipo y un individual de grupos en otra orden. Al pagar, `paquete_completo` vuelve a revisar la composición de **cada orden**. Dos paquetes individualmente completos satisfacen esa revisión.

**Incidencia observada: 0 cuentas infractoras.** El hallazgo de concurrencia se deduce del código instalado y del aislamiento efectivo. La auditoría de lectura no ejecutó compras simultáneas.

**Corrección propuesta.** Serializar las operaciones que deciden la compatibilidad por `cuenta_id`. En el aislamiento usado por el proyecto, una opción es tomar `FOR NO KEY UPDATE` sobre la fila de `cuenta` antes de revisar el historial y hacer la consulta de compatibilidad en una sentencia posterior al bloqueo. Conviene que todas las rutas de compra sigan el mismo orden de bloqueo y que el trigger también cubra la inserción directa. Agregar una prueba en dos sesiones para cada incompatibilidad. [Trigger y procedimientos](esquema/03_venta.sql#L418) · [Índice y reglas documentadas](documentacion/TRIGGERS.md)

### Alta · Sigue abierta la duplicación concurrente de una plaza física

Continúa el hallazgo alto de `AUDITORIA_CODEX_3.md`. La búsqueda de `validar_asiento` abarca todas las partes de un bloque físico, pero la clave única instalada es `(bloque_categoria_id, fila, numero)`. En M1, las partes **1** y **2** pertenecen al bloque `101`. Dos altas concurrentes de una misma coordenada libre, una en cada parte, tendrían claves únicas diferentes. En la carga hay **0 duplicados**, incluso normalizando las etiquetas.

**Corrección propuesta.** Dar al bloque físico por partido una identidad compartida por todas sus categorías e imponer la unicidad de `(bloque_fisico_id, fila, numero)`. La relación con la parte de categoría debe asegurar que ambas identidades pertenecen al mismo bloque. [Esquema de asientos](esquema/01_esquema.sql) · [Trigger instalado en la versión final](esquema/03_venta.sql#L753) · [Auditoría anterior](AUDITORIA_CODEX_3.md)

### Media · La edición del bloque padre y las altas fuera de la plantilla siguen posibles

La identidad de un asiento existente está protegida al actualizar `asiento`. El padre `bloque_categoria` sigue sin trigger de usuario. En M1, el asiento **35.160** es `501/A/1`, parte **294**, categoría **4**. El asiento **1** ya ocupa `101/A/1`, categoría **2**. Renombrar el bloque de la parte 294 a `101` produciría la colisión. En la categoría 4 de ese partido está libre el nombre `101`.

También sigue abierta la pertenencia de la fila al mapa. La parte **2** del bloque `101` contiene el asiento **61**, `F/1`. El lugar `101/A/999` está libre, por lo que la búsqueda de duplicados por sí sola permitiría proponerlo para esa parte. En la carga actual, las **397.149 filas físicas** pertenecen cada una a una sola categoría.

**Corrección propuesta.** Proteger partido e identidad de bloque cuando ya existen asientos y validar las altas contra la fila, categoría e intervalo de números de la plantilla. [Esquema](esquema/01_esquema.sql) · [Generador de asientos](scraper/asientos.js) · [Trigger de inventario](esquema/03_venta.sql#L753)

### Media · Un cambio del catálogo o del calendario puede reinterpretar una compra ya validada

La selección del paquete se deduce de `partido.local_id` y `visitante_id`. Por ejemplo, en la orden **14** la selección común es Francia porque los tres pares son **33–36**, **33–34** y **35–33**. No hay un trigger de usuario sobre `partido` o `detalle_catalogo` que revalide la compra si se cambian esos participantes o se reasigna el partido del detalle de catálogo. La protección de `catalogo_precio` cubre cambios directos de esa tarifa.

Hay además una condición de SQL relevante para un calendario parcial. Con un participante `NULL`, el predicado `s <> local_id AND s <> visitante_id` puede dar `NULL` y dejar pasar una selección ajena. **Los 72 partidos actuales de Boleto de equipo tienen ambos participantes identificados.** La segunda regla también depende del catálogo: identifica las fases anteriores al sorteo por la presencia de alguna tarifa de equipo. Hoy devuelve exactamente las fases **1 y 2**.

**Corrección propuesta.** Para un torneo cerrado, impedir la reasignación de partidos o participantes que ya respaldan ventas. Si se admiten calendarios parciales, exigir participantes conocidos al vender este producto y expresar la pertenencia con comparaciones seguras ante nulos. Si se amplía el catálogo, identificar expresamente las fases sujetas a incompatibilidad. [Reglas de detalle y catálogo](esquema/03_venta.sql) · [Modelo de partido y detalle de catálogo](esquema/01_esquema.sql)

### Baja · El diccionario conserva cifras y ejemplos de la carga anterior

| En `documentacion/BASE_DE_DATOS.md` | Documentado | Observado |
|---|---:|---:|
| Cuentas de género masculino | 2.042.398 | **2.042.229** |
| Cuentas de género femenino | 2.043.771 | **2.043.940** |
| Transacciones con `terminacion IS NULL` | 564.242 | **564.226** |
| Ejemplo de Argentina | `pais_id = 6` | **10**. El 6 es Anguila |
| Ejemplo de Canadá como anfitrión | `anfitrion_id = 1, pais_id = 14` | **1, 37**. El país 14 es Austria |
| Cuenta de la orden 74 | 1.935.400 | **1.935.420** |
| Origen y destino del movimiento 1 | 950.053 → 207.923 | **950.048 → 134.820** |

Los dos primeros desvíos se compensan en el total de cuentas. `otro` y `prefiero_no_decirlo` sí coinciden, con **42.834** y **127.965**. La ampliación de `pais` y la regeneración de la venta hacen que los ID de ejemplos de una carga anterior ya no identifiquen las mismas filas.

**Corrección propuesta.** Actualizar los desgloses y extraer los ejemplos de la misma carga que se usa para publicar los totales. [Diccionario de la base](documentacion/BASE_DE_DATOS.md)

### Baja · Las pruebas negativas pueden pasar por una causa distinta de la esperada

`prueba_paquetes.sql` clasifica como `error` cualquier excepción capturada por `WHEN OTHERS` y compara solo `pasa/error`. Guarda el mensaje en `detalle`, pero la columna de resultado no exige que sea el rechazo esperado. Por ejemplo, el caso **h** quiere demostrar la prohibición de la segunda selección. Un error distinto durante la primera compra también podría satisfacer su expectativa `error`. Además, las dos validaciones masivas nuevas filtran solo órdenes pagadas. Hoy hay **0 pendientes**, de modo que ese filtro no altera el resultado de esta carga.

**Corrección propuesta.** Comprobar la causa y el paso del rechazo. Añadir casos de dos órdenes pendientes, de expiración o cancelación seguida de compra válida y de la combinación de dos selecciones en Follow My Team. Extender el control masivo a pendientes y pagadas cuando se use para auditar carritos abiertos. [Pruebas de paquetes](pruebas/prueba_paquetes.sql) · [Validaciones de ambas reglas](pruebas/validaciones.sql#L858)

### Baja · Siguen las dos observaciones de representación de la auditoría 3

`A`, `a` y `A ` se distinguen al comparar las etiquetas de fila. La carga sigue teniendo **0 colisiones** después de normalizar bloque y fila. Para futuras altas, conviene usar la grafía de la plantilla.

La asignación de género por nombre sigue siendo una convención del simulador. Entre las asignaciones binarias, **Guadalupe** aparece como femenino en **10.202** cuentas mexicanas y **Camille** como femenino en **3.093** francesas. **Andrea** aparece como masculino en **432** cuentas italianas y como femenino en **10.277** mexicanas. La observación anterior sigue vigente con los conteos de la nueva carga. Conviene describir el corte como criterio de generación. [Catálogo de nombres](scraper/fuentes/cuentas.json) · [Auditoría 3](AUDITORIA_CODEX_3.md)

## Consultas y resultados

Los fragmentos se pueden reproducir desde la raíz del repositorio en `psql`. Esta definición inicial guarda en el **cliente** el SQL de los cruces que se repiten. Se usa como `:lineas` en los bloques posteriores.

```sql
SELECT current_database(), current_user, current_setting('server_version'),
       current_setting('client_encoding'), current_setting('transaction_read_only'),
       current_setting('transaction_isolation');

SELECT $q$
  SELECT o.orden_id, o.cuenta_id, o.estado, o.fecha_hora,
         d.asiento_id, d.precio, cp.precio_base, cp.categoria_id, cp.fase_venta_id,
         t.nombre AS tipo, dc.partido_id, p.local_id, p.visitante_id,
         r.nombre AS ronda
  FROM detalle_orden d JOIN orden o USING (orden_id)
  JOIN catalogo_precio cp USING (catalogo_precio_id)
  JOIN detalle_catalogo dc USING (detalle_catalogo_id)
  JOIN tipo_boleto t USING (tipo_boleto_id)
  JOIN partido p USING (partido_id) JOIN ronda r USING (ronda_id)
$q$ AS lineas \gset
```

Resultado de conexión: `mundial_venta | auditor | 18.6 | UTF8 | on | read committed`.

### 1. Selección común de cada cuenta

Se contaron los **partidos distintos** de cada cuenta. Una selección es común cuando aparece en tantos partidos distintos como tiene la cuenta. Esto evita que la repetición de un asiento, una categoría o un partido compartido altere la conclusión.

```sql
WITH l AS (:lineas), g AS (
  SELECT DISTINCT cuenta_id, partido_id, local_id, visitante_id
  FROM l WHERE tipo='Boleto de equipo' AND estado IN ('pendiente','pagada')
), tot AS (
  SELECT cuenta_id, count(*) n FROM g GROUP BY 1
), por_equipo AS (
  SELECT cuenta_id, id, count(*) n
  FROM g CROSS JOIN LATERAL (VALUES(local_id),(visitante_id)) s(id)
  GROUP BY 1,2
), resultado AS (
  SELECT t.cuenta_id, count(e.id) comunes
  FROM tot t LEFT JOIN por_equipo e USING (cuenta_id,n) GROUP BY 1
)
SELECT comunes, count(*) FROM resultado GROUP BY 1;

WITH l AS (:lineas)
SELECT estado, count(DISTINCT cuenta_id), count(DISTINCT orden_id), count(*)
FROM l WHERE tipo='Boleto de equipo' GROUP BY 1;

WITH l AS (:lineas)
SELECT count(DISTINCT cuenta_id) FROM l WHERE tipo='Boleto de equipo';

WITH l AS (:lineas), rep AS (
  SELECT cuenta_id, array_agg(DISTINCT orden_id ORDER BY orden_id) ids
  FROM l WHERE tipo='Boleto de equipo' AND estado='pagada'
  GROUP BY 1 HAVING count(DISTINCT orden_id)>1
)
SELECT count(*), min(cuenta_id), (array_agg(ids::text ORDER BY cuenta_id))[1]
FROM rep;
```

| Estado del Boleto de equipo | Cuentas distintas | Órdenes | Detalles |
|---|---:|---:|---:|
| Pagada | 51.839 | 51.968 | 390.021 |
| Expirada | 1.694 | 1.694 | 12.411 |
| Cancelada | 1.139 | 1.139 | 8.520 |

La primera consulta devuelve una sola fila, `1 selección común | 51.839 cuentas`. Hay **54.662 cuentas distintas** contando todos los estados. Los conteos por estado se solapan. La última consulta devuelve `129 | 11308 | {274043,397586}`. Esa cuenta compró M24, M48 y M71 en ambas órdenes, y añadió un individual de M91 en la primera.

### 2. Compras válidas, rechazos y alcance del trigger

```sql
WITH l AS (:lineas)
SELECT orden_id, cuenta_id, estado, tipo, c.nombre AS categoria,
       array_agg(partido_id ORDER BY partido_id) partidos,
       paquete_completo(orden_id) completo
FROM l JOIN categoria c USING (categoria_id)
WHERE orden_id IN (11,12,14,22)
GROUP BY 1,2,3,4,5 ORDER BY 1,4,5;

WITH caso(n,ids) AS (VALUES
  ('México',ARRAY[1,28,53]), ('Sudáfrica',ARRAY[1,25,54]),
  ('ambas',ARRAY[1,28,53,25,54]), ('solo M1',ARRAY[1]))
SELECT n, ARRAY(
  SELECT s.seleccion_id FROM seleccion s WHERE NOT EXISTS (
    SELECT FROM partido p WHERE p.partido_id=ANY(ids)
      AND s.seleccion_id<>p.local_id AND s.seleccion_id<>p.visitante_id
  ) ORDER BY 1
) AS selecciones_comunes FROM caso;
```

| Orden | Cuenta | Contenido comprobado | Resultado |
|---|---:|---|---|
| 11 | 3.912.525 | Japón, M11/M36/M57 en categoría 2, más individual de M78 en categoría 3 | Pagada, completa |
| 12 | 2.134.897 | Colombia, M24/M48/M71 | Expirada, paquete completo, excluida del historial activo |
| 14 | 3.587.635 | Francia, M17/M42/M61 una vez en categoría 1 y otra en categoría 2 | Pagada, completa, seis detalles |
| 22 | 1.563.572 | Follow My Team Brasil, M7/M29/M49/M76 en VIP | Pagada, completa |

El predicado devuelve `{2}`, `{4}`, `{}` y `{2,4}`, respectivamente. **M1 por sí solo es compatible con cualquiera de sus dos participantes.** Al añadir el resto de los partidos se resuelve la selección. Como el trigger filtra por cuenta y estado, el rechazo secuencial alcanza tanto a dos paquetes de una orden como a dos órdenes diferentes.

FIFA exigía una sola selección por comprador y aplicaba la incompatibilidad en los dos sentidos desde el carrito. El historial de compra sigue perteneciendo al comprador original tras una reventa. FIFA permitía revender individualmente los partidos de un paquete de equipo. El movimiento 9 documentado en el apartado 9 concuerda con esta distinción entre compra del paquete y titularidad posterior de una entrada. [Producto de equipo](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30067198563869-1-What-are-the-FIFA-World-Cup-2026-ticket-products-available-to-the-general-public) · [Equipo seguido de otro producto](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30706229144349-4-If-I-purchase-Team-Specific-Tickets-can-I-still-buy-Single-Match-Tickets-for-group-stage-matches-or-Venue-Specific-Tickets-before-the-FIFA-World-Cup-2026-Final-Draw-takes-place) · [Compra en sentido inverso](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/31066137860509-5-If-I-have-purchased-Single-Match-Tickets-for-group-stage-matches-or-Venue-Specific-Tickets-could-I-still-have-bought-Team-Specific-Tickets-before-the-FIFA-World-Cup-2026-Final-Draw-takes-place) · [Reventa de partidos de un paquete](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30547063404701-23-I-have-purchased-Team-Specific-Tickets-Can-I-list-them-for-resale-exchange-on-the-FIFA-Resale-Exchange-Marketplace)

```sql
SELECT DISTINCT f.fase_venta_id, f.nombre, f.fecha_inicio, f.fecha_fin
FROM catalogo_precio cp JOIN detalle_catalogo dc USING (detalle_catalogo_id)
JOIN tipo_boleto t USING (tipo_boleto_id) JOIN fase_venta f USING (fase_venta_id)
WHERE t.nombre='Boleto de equipo' ORDER BY 1;

WITH l AS (:lineas), g AS (
  SELECT cuenta_id, bool_or(tipo='Boleto de equipo') eq,
         bool_or(tipo='Boleto de estadio') estadio,
         bool_or(tipo='Individual' AND ronda='Fase de grupos') individual
  FROM l WHERE estado IN ('pendiente','pagada') AND fase_venta_id IN (1,2)
  GROUP BY 1
)
SELECT count(*) FILTER (WHERE eq), count(*) FILTER (WHERE eq AND estadio),
       count(*) FILTER (WHERE eq AND individual) FROM g;

WITH l AS (:lineas), g AS (
  SELECT cuenta_id, bool_or(tipo='Boleto de equipo') eq,
         bool_or(tipo='Boleto de estadio'
                 OR (tipo='Individual' AND ronda='Fase de grupos')) incompatible
  FROM l WHERE estado IN ('pendiente','pagada') AND fecha_hora<DATE '2025-12-05'
  GROUP BY 1
)
SELECT count(*) FILTER (WHERE eq AND incompatible) FROM g;
```

Resultados: fase **1**, Sorteo preferente de Visa, del 10 al 19 de septiembre de 2025. Fase **2**, Sorteo anticipado, del 27 al 31 de octubre de 2025. El cruce por fases devuelve `51.839 | 0 | 0`. El cruce independiente por fecha devuelve `0`.

Esta consulta de lectura reproduce la decisión de incompatibilidad usando productos y partidos del catálogo real. `true` significa que corresponde rechazar la combinación.

```sql
WITH oferta AS (
  SELECT DISTINCT t.tipo_boleto_id t, dc.partido_id m, cp.fase_venta_id f,
    CASE WHEN t.nombre='Boleto de equipo' THEN 1
         WHEN t.nombre='Boleto de estadio'
           OR (t.nombre='Individual' AND r.nombre='Fase de grupos') THEN 2 END lado
  FROM catalogo_precio cp JOIN detalle_catalogo dc USING (detalle_catalogo_id)
  JOIN tipo_boleto t USING (tipo_boleto_id) JOIN partido p USING (partido_id)
  JOIN ronda r USING (ronda_id)
), v(caso,t1,m1,f1,estado,t2,m2,f2) AS (VALUES
  ('equipo-estadio',3,1,1,'pendiente',2,24,2),
  ('estadio-equipo',2,24,2,'pagada',3,1,2),
  ('equipo-grupos',3,1,1,'pagada',1,24,2),
  ('grupos-equipo',1,24,1,'pendiente',3,1,2),
  ('eliminatoria',3,1,2,'pagada',1,73,2),
  ('posterior',3,1,2,'pagada',1,24,3),
  ('expirada',3,1,1,'expirada',1,24,2),
  ('cancelada',1,24,1,'cancelada',3,1,2))
SELECT caso, coalesce(estado IN ('pendiente','pagada')
       AND a.f IN (1,2) AND b.f IN (1,2) AND a.lado<>b.lado,false) rechazo
FROM v JOIN oferta a ON (a.t,a.m,a.f)=(t1,m1,f1)
JOIN oferta b ON (b.t,b.m,b.f)=(t2,m2,f2);
```

Las cuatro primeras combinaciones devuelven `true`. Eliminatoria, compra posterior, expirada y cancelada devuelven `false`.

```sql
SELECT tgrelid::regclass, tgname, tgenabled FROM pg_trigger
WHERE NOT tgisinternal ORDER BY 1,2;

SELECT indexdef FROM pg_indexes WHERE indexname='ix_orden_cuenta';

SELECT pg_get_functiondef('validar_detalle_orden()'::regprocedure);
SELECT pg_get_functiondef('validar_orden()'::regprocedure);
SELECT pg_get_functiondef('validar_transaccion()'::regprocedure);

SELECT count(*) FROM detalle_catalogo dc JOIN tipo_boleto t USING (tipo_boleto_id)
JOIN partido p USING (partido_id) WHERE t.nombre='Boleto de equipo'
AND (p.local_id IS NULL OR p.visitante_id IS NULL);

SELECT NOT EXISTS (
  SELECT FROM (VALUES(2,NULL::int)) p(l,v) WHERE 33<>l AND 33<>v
) AS admite_seleccion_ajena;
```

Resultados: **9 triggers habilitados** en modo ordinario. El índice es un B-tree sobre `orden(cuenta_id)`. El bloqueo del detalle se toma sobre `orden`, y el de la tarifa es `FOR SHARE OF cp`. El trigger de orden impide reabrir una orden expirada o cancelada. El de transacción llama a `paquete_completo` al aprobar. Las últimas dos consultas devuelven **0** y **true**. Contrasté los cuerpos instalados con `esquema/03_venta.sql`.

En el generador, `equipoDe` conserva la selección asignada a cada cuenta y `ladoDe` conserva su lado de la incompatibilidad anterior al sorteo. El caso de Francia y la venta masiva usan esos controles. El generador mantiene las asignaciones incluso al producir una orden que termina expirada o cancelada. Por ello la simulación es más restrictiva en la reutilización de esas cuentas que el trigger. [Generador de ventas](scraper/venta.js#L151) · [Casos generados](pruebas/casos_venta.md)

### 3. `paquete_completo` y Follow My Team

La función agrupa por **tipo, partido y cantidad**. Evalué una orden representante de cada composición distinta, conservando todos los tipos de paquete de la orden. Dos órdenes con la misma composición proporcionan exactamente la misma entrada a esta función.

```sql
WITH l AS (:lineas), por_partido AS (
  SELECT orden_id,tipo,partido_id,count(*) n FROM l
  WHERE estado='pagada' AND tipo NOT IN ('Individual','Single Match')
  GROUP BY 1,2,3
), perfil AS (
  SELECT orden_id,string_agg(concat_ws('/',tipo,partido_id,n),','
                             ORDER BY tipo,partido_id) firma
  FROM por_partido GROUP BY 1
), modelos AS (
  SELECT min(orden_id) ejemplo,count(*) n FROM perfil GROUP BY firma
)
SELECT sum(n),count(*),
       coalesce(sum(n) FILTER (WHERE NOT paquete_completo(ejemplo)),0) rechazadas
FROM modelos;
```

Resultado: **86.848 órdenes, 374 composiciones, 0 rechazadas**.

También comprobé entradas inválidas y un Follow My Team múltiple sin insertar detalles. El siguiente SQL de `psql` toma del servidor el cuerpo instalado desde `sede AS (` y sustituye únicamente la entrada `comprado` por cantidades construidas en memoria.

```sql
SELECT rtrim(substr(prosrc,strpos(prosrc,'sede AS (')),E' \r\n\t;') AS resto
FROM pg_proc WHERE oid='paquete_completo(integer)'::regprocedure \gset

WITH casos(caso,tipo,equipos,quitar) AS (VALUES
  ('México y Sudáfrica','Boleto de equipo',ARRAY[2,4],0),
  ('Francia doble','Boleto de equipo',ARRAY[33,33],0),
  ('Francia sin M61','Boleto de equipo',ARRAY[33],61),
  ('Francia y Noruega','Follow My Team',ARRAY[33,35],0),
  ('México anfitrión','Follow My Team',ARRAY[2],0),
  ('Francia sin cruce','Follow My Team',ARRAY[33],-1))
SELECT caso,(WITH comprado AS (
  SELECT t.nombre tipo,t.tipo_boleto_id,p.partido_id,count(*) boletos
  FROM unnest(k.equipos) s(id) JOIN partido p ON s.id IN (p.local_id,p.visitante_id)
  JOIN detalle_catalogo dc USING (partido_id) JOIN tipo_boleto t USING (tipo_boleto_id)
  WHERE t.nombre=k.tipo AND p.partido_id<>k.quitar
    AND (k.quitar<>-1 OR p.partido_id<=72)
  GROUP BY 1,2,3
), :resto ) AS completo FROM casos k;
```

Resultados en el orden indicado: **true, true, false, true, false, false**. El primer `true` es correcto para la pregunta que responde la función: ambos paquetes están completos. El trigger de detalle se encarga de rechazar la segunda selección en venta normal. En Follow My Team, Francia aporta M17/M42/M61/M77 y Noruega M18/M41/M61/M78. El partido compartido lleva dos entradas y ambos cruces de dieciseisavos quedan cubiertos. [Función de paquetes](esquema/03_venta.sql#L569)

### 4. Los 16 Boletos de estadio frente a FIFA

Usé la columna **clásica** de la tabla oficial. La columna *extended* identifica otro alcance. Por ejemplo, el clásico de Ciudad de México termina en M79 y el extendido añade M92. Nueva York/Nueva Jersey excluye M104 incluso del paquete extendido. [Tabla oficial de paquetes por estadio](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30067402444189-3-What-FIFA-World-Cup-2026-matches-are-included-in-the-Venue-Specific-Tickets-products-available-to-the-general-public)

```sql
WITH fifa(id,ms) AS (VALUES
  (1,'14 25 38 50 72 80'), (2,'6 27 40 51 64 85'),
  (3,'5 18 30 45 61 74'), (4,'24 53 79'), (5,'11 22 43 57 70 78'),
  (6,'8 20 31 44 60 81'), (7,'16 32 52 63 82'), (8,'21 33 46 62 83'),
  (9,'9 29 42 55 68 89'), (10,'2 28 48 66'), (11,'10 23 35 47 65 76'),
  (12,'19 34 58 69 87'), (13,'15 26 39 59 73'), (14,'13 37 49 71 86'),
  (15,'12 36 54 75'), (16,'7 17 41 56 67 77')
), bd AS (
  SELECT estadio_id id,string_agg(partido_id::text,' ' ORDER BY partido_id) ms
  FROM detalle_catalogo JOIN tipo_boleto USING (tipo_boleto_id)
  JOIN partido USING (partido_id) WHERE nombre='Boleto de estadio' GROUP BY 1
)
SELECT id,e.nombre_fifa,bd.ms,fifa.ms IS NOT DISTINCT FROM bd.ms AS igual
FROM fifa FULL JOIN bd USING (id) LEFT JOIN estadio e ON e.estadio_id=id ORDER BY id;
```

| ID | Sede | Partidos del catálogo, iguales a los de FIFA |
|---:|---|---|
| 1 | Atlanta | 14, 25, 38, 50, 72, 80 |
| 2 | Vancouver | 6, 27, 40, 51, 64, 85 |
| 3 | Boston | 5, 18, 30, 45, 61, 74 |
| 4 | Ciudad de México | 24, 53, 79 |
| 5 | Dallas | 11, 22, 43, 57, 70, 78 |
| 6 | Bahía de San Francisco | 8, 20, 31, 44, 60, 81 |
| 7 | Seattle | 16, 32, 52, 63, 82 |
| 8 | Toronto | 21, 33, 46, 62, 83 |
| 9 | Filadelfia | 9, 29, 42, 55, 68, 89 |
| 10 | Guadalajara | 2, 28, 48, 66 |
| 11 | Houston | 10, 23, 35, 47, 65, 76 |
| 12 | Kansas City | 19, 34, 58, 69, 87 |
| 13 | Los Ángeles | 15, 26, 39, 59, 73 |
| 14 | Miami | 13, 37, 49, 71, 86 |
| 15 | Monterrey | 12, 36, 54, 75 |
| 16 | Nueva York/Nueva Jersey | 7, 17, 41, 56, 67, 77 |

Resultado del `FULL JOIN`: **16 filas, las 16 con `igual = true`**.

### 5. Asociaciones, nacionalidades y apellidos

FIFA publica **211 asociaciones miembro**. El catálogo representa países y territorios a través de esas asociaciones. Comparé también los códigos de la base con el JSON del proyecto y las nacionalidades y residencias usadas con la tabla `pais`. [Federaciones miembro de FIFA](https://inside.fifa.com/es/about-fifa/associations)

```sql
\set mh `node -e "process.stdout.write(require('fs').readFileSync('scraper/fuentes/miembros_fifa.json').toString('hex'))"`
WITH j AS (
  SELECT jsonb_array_elements_text(
    convert_from(decode(:'mh','hex'),'UTF8')::jsonb->'miembros') codigo
)
SELECT count(j.codigo),count(p.codigo),
       count(*) FILTER (WHERE j.codigo IS NULL OR p.codigo IS NULL)
FROM j FULL JOIN pais p USING (codigo);

WITH a AS (
  SELECT 'técnicos' tipo,pais_id FROM cuerpo_tecnico UNION ALL
  SELECT 'árbitros',pais_id FROM arbitro UNION ALL
  SELECT 'anfitriones',pais_id FROM anfitrion
)
SELECT tipo,count(*),count(DISTINCT a.pais_id),
       count(*) FILTER (WHERE p.pais_id IS NULL)
FROM a LEFT JOIN pais p USING (pais_id) GROUP BY 1;

SELECT count(*),count(*) FILTER (WHERE p.codigo IS NULL)
FROM seleccion s LEFT JOIN pais p USING (codigo);

SELECT count(*),count(DISTINCT c.pais),count(*) FILTER (WHERE p.pais_id IS NULL)
FROM cuenta c LEFT JOIN pais p ON p.nombre=c.pais;

SELECT count(*), count(*) FILTER (WHERE nullif(btrim(apellido),'') IS NULL)
FROM personal_seleccion;
```

Resultados: `211 | 211 | 0`. Técnicos `511 | 60 países | 0 ausentes`, árbitros `169 | 49 | 0`, anfitriones `3 | 3 | 0`, selecciones `48 | 0` y cuentas `4.256.968 | 62 | 0`. Personal `1.759 | 0`. El esquema permite `NULL` en `apellido`. La completitud observada proviene de la carga y de las comprobaciones del scraper. [Carga de personal](scraper/scrapear.js) · [Diccionario](documentacion/BASE_DE_DATOS.md)

Los ID del JSON son los de FIFA. Para comprobar las 26 correcciones extraje los alias de esos ID de las convocatorias y fichas de técnicos en caché. Esta consulta reproduce el cruce contra la base.

```sql
\set ah `node -e "process.stdout.write(require('fs').readFileSync('scraper/fuentes/apellidos.json').toString('hex'))"`
WITH m AS (
  SELECT * FROM unnest(
    string_to_array('63514 182194 185324 214785 297266 297279 308370 308386 318897 332946 335656 363863 364752 394456 395427 396315 411375 423646 431889 433461 433872 441149 447866 463746 475036 495046',' '),
    string_to_array('TAFFAREL RICARDO JUAN BUBISTA STOPIRA HELDON ALISSON CASEMIRO HILARIO MARQUINHOS DANILO TREZEGUET VOZINHA FABINHO EDERSON WEVERTON RODRI PEDRI BREMER ZIZO RAPHINHA VITINHA GAVI ENDRICK RAYAN MAURICIO',' ')
  ) u(id,alias)
), j AS (
  SELECT key id,value->>'apellido' ap
  FROM jsonb_each(convert_from(decode(:'ah','hex'),'UTF8')::jsonb->'apellidos')
), z AS (
  SELECT j.id,count(p.personal_seleccion_id) n FROM j LEFT JOIN m USING (id)
  LEFT JOIN personal_seleccion p ON upper(p.nombre)=m.alias AND p.apellido=j.ap
  GROUP BY 1
)
SELECT count(*),count(*) FILTER (WHERE n=1),count(*) FILTER (WHERE n<>1) FROM z;

SELECT personal_seleccion_id,nombre,apellido,fecha_nacimiento
FROM personal_seleccion WHERE personal_seleccion_id IN (251,873,884) ORDER BY 1;
```

Resultado completo: **26 correcciones, 26 correspondencias únicas, 0 diferencias**. En la muestra externa coincidieron apellido y fecha de nacimiento.

| ID local | Alias | Apellido en la base | Nacimiento | Fuente de contraste |
|---:|---|---|---|---|
| 251 | Raphinha | Dias Belloli | 14/12/1996 | [Ficha del FC Barcelona](https://www.fcbarcelona.com/en/football/first-team/players/24156/raphael-dias-belloli) |
| 873 | Gavi | Páez Gavira | 05/08/2004 | [Ficha biográfica de Gavi](https://en.wikipedia.org/wiki/Gavi_(footballer)) |
| 884 | Pedri | González López | 25/11/2002 | [Ficha biográfica de Pedri](https://en.wikipedia.org/wiki/Pedri) |

### 6. Cobertura de las estadísticas y excepción del M16

```sql
WITH e AS (
  SELECT partido_id,local_id seleccion_id FROM partido UNION ALL
  SELECT partido_id,visitante_id FROM partido
), g AS (
  SELECT e.*,count(ep.estadistica_id) n FROM e
  LEFT JOIN estadistica_partido ep USING (partido_id,seleccion_id) GROUP BY 1,2
)
SELECT n,count(*),min(partido_id),max(partido_id),sum(n) FROM g GROUP BY 1;

SELECT e.estadistica_id,e.nombre,count(ep.valor),
       count(ep.valor) FILTER (WHERE partido_id=16) AS valores_m16
FROM estadistica e LEFT JOIN estadistica_partido ep USING (estadistica_id)
WHERE e.estadistica_id>=33 GROUP BY 1,2 ORDER BY 1;

SELECT seleccion_id,array_agg(estadistica_id ORDER BY estadistica_id)
FROM estadistica_partido WHERE partido_id=16 GROUP BY 1;
```

Resultado: **206 × 39 = 8.034**, más **2 × 17 = 34**, total **8.068**. Faltan 44 de los 8.112 valores teóricos. Todos corresponden a M16. Bélgica, ID **25**, y Egipto, ID **26**, tienen exactamente los mismos 17 indicadores: `1–8, 24–28, 30, 31, 34 y 36`.

| ID | Estadística nueva | Equipos-partido con valor | Valores de M16 |
|---:|---|---:|---:|
| 33 | Presiones defensivas directas | 206 | 0 |
| 34 | Tiempo de recuperación del balón | 208 | 2 |
| 35 | Cambios de orientación intentados | 206 | 0 |
| 36 | Faltas cometidas | 208 | 2 |
| 37 | Paradas | 206 | 0 |
| 38 | Acciones del portero dentro del área | 206 | 0 |
| 39 | Acciones del portero fuera del área | 206 | 0 |

La consulta en vivo al Data Hub no se completó. Para verificar el contenido de M16 usé la respuesta de FIFA conservada en `scraper/.cache`, identificada por **IdIFES 151643**. Comparé claves, selección, escala y valor en ambos sentidos. [Endpoint de M16](https://fdh-api.fifa.com/v1/stats/match/151643/teams.json) · [Correspondencia de métricas y escalas](scraper/fuentes/catalogos.json)

```sql
\set ch `node -e "process.stdout.write(require('fs').readFileSync('scraper/fuentes/catalogos.json').toString('hex'))"`
\set dh `node -e "process.stdout.write(require('fs').readFileSync('scraper/.cache/fdh_v1_stats_match_151643_teams_json.json').toString('hex'))"`
WITH catalogo AS (
  SELECT x->>'clave_fdh' k,(x->>'escala')::numeric escala,x->>'nombre' nombre
  FROM jsonb_array_elements(
    convert_from(decode(:'ch','hex'),'UTF8')::jsonb->'estadistica') x
), fifa AS (
  SELECT s.seleccion_id,e.estadistica_id,round((v->>1)::numeric*c.escala,2) valor
  FROM jsonb_each(convert_from(decode(:'dh','hex'),'UTF8')::jsonb) a
  JOIN (VALUES('43935',25),('43855',26)) s(id,seleccion_id) ON s.id=a.key
  CROSS JOIN LATERAL jsonb_array_elements(a.value) v
  JOIN catalogo c ON c.k=v->>0 JOIN estadistica e USING (nombre)
  WHERE jsonb_typeof(v->1)='number'
), m AS (SELECT * FROM estadistica_partido WHERE partido_id=16)
SELECT count(fifa.valor),count(m.valor),
       count(*) FILTER (WHERE fifa.valor IS DISTINCT FROM m.valor)
FROM fifa FULL JOIN m USING (seleccion_id,estadistica_id);

\i consultas/estadisticas_equipos.sql
```

Resultado del cruce: `34 | 34 | 0`. El archivo de estadísticas se ejecutó completo y devolvió **48 filas en cada una de sus cinco consultas**. Como referencias de salida, Francia obtuvo 20 goles en ataque, España 5.470 pases en distribución, Argentina 100 faltas cometidas en disciplina y España 7 porterías a cero. Los acumulados de Bélgica y Egipto para las métricas ausentes en M16 cubren únicamente sus partidos con dato. [SQL de las cinco consultas](consultas/estadisticas_equipos.sql)

### 7. Inventario, ocupación, porcentaje de venta y boleto emitido

```sql
WITH x AS (
  SELECT bc.partido_id,bc.categoria_id,count(*) n,count(b.boleto_id) v,
         count(*) FILTER (WHERE (a.estado='ocupado')<>(b.boleto_id IS NOT NULL)) err
  FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
  LEFT JOIN boleto b USING (asiento_id) GROUP BY 1,2
), m AS (
  SELECT partido_id,sum(n) n,sum(v) v FROM x GROUP BY 1
)
SELECT (SELECT count(*) FROM x) combinaciones,(SELECT sum(err) FROM x) diferencias,
       (SELECT count(*) FROM x WHERE 10*v NOT BETWEEN 8*n AND 9*n) fuera,
       (SELECT round(min(100.0*v/n),5) FROM x) minimo_categoria,
       (SELECT round(max(100.0*v/n),5) FROM x) maximo_categoria,
       count(*) partidos,sum(n) asientos,sum(capacidad_fifa) capacidad,
       count(*) FILTER (WHERE n<>capacidad_fifa) mal_capacidad,sum(v) vendidos,
       (array_agg(partido_id ORDER BY v DESC))[1:2] lideres_volumen,
       (array_agg(partido_id ORDER BY v/n DESC))[1] lider_porcentaje,
       max(v),round(max(100*v/n),5)
FROM m JOIN partido USING (partido_id) JOIN estadio USING (estadio_id);

WITH pag AS (
  SELECT orden_id,asiento_id FROM detalle_orden JOIN orden USING (orden_id)
  WHERE estado='pagada'
), em AS (
  SELECT orden_id,asiento_id,estado FROM boleto JOIN transaccion USING (transaccion_id)
)
SELECT count(*),count(*) FILTER (
  WHERE pag.orden_id IS NULL OR em.orden_id IS NULL OR em.estado<>'aprobada')
FROM pag FULL JOIN em USING (orden_id,asiento_id);

SELECT estado,count(*),count(*) FILTER (WHERE accesible) FROM asiento GROUP BY 1;
```

Resultados: **1.230 combinaciones, 0 diferencias de identidad, 0 fuera de rango**. En los 104 partidos hay **6.828.969** asientos y la misma capacidad acumulada, con **0 partidos discrepantes**. M104 lidera ambas clasificaciones. El cruce de emisión devuelve `5.724.550 | 0`. Hay **1.104.419 disponibles**, **5.724.550 ocupados** y **0 reservados**. Los accesibles suman **39.026**, de ellos 6.651 disponibles y 32.375 ocupados.

Las 18 combinaciones que separan las 1.230 observadas de `104 × 12` corresponden a seis partidos en cada uno de estos pares `(estadio_id, categoria_id)`: **(7,6), (8,4) y (9,6)**. En ninguno existe una tarifa para la categoría ausente.

```sql
WITH faltan AS (
  SELECT p.partido_id,p.estadio_id,c.categoria_id
  FROM partido p CROSS JOIN categoria c WHERE NOT EXISTS (
    SELECT FROM bloque_categoria b
    WHERE (b.partido_id,b.categoria_id)=(p.partido_id,c.categoria_id))
)
SELECT f.estadio_id,f.categoria_id,count(DISTINCT f.partido_id),count(cp.catalogo_precio_id)
FROM faltan f LEFT JOIN detalle_catalogo dc USING (partido_id)
LEFT JOIN catalogo_precio cp ON cp.detalle_catalogo_id=dc.detalle_catalogo_id
                            AND cp.categoria_id=f.categoria_id
GROUP BY 1,2 ORDER BY 1,2;
```

Resultado: `(7,6,6,0)`, `(8,4,6,0)`, `(9,6,6,0)`.

### 8. Órdenes, transacciones, montos y tarifas

```sql
WITH d AS (
  SELECT orden_id,sum(precio) s,count(*) n FROM detalle_orden GROUP BY 1
), t AS (
  SELECT orden_id,count(*) intentos,count(*) FILTER (WHERE estado='aprobada') ok,
         sum(monto) FILTER (WHERE estado='aprobada') aprobado,
         min(monto) menor,max(monto) mayor FROM transaccion GROUP BY 1
)
SELECT o.estado,count(*) ordenes,sum(n) detalles,sum(intentos) intentos,
       sum(ok) aprobadas,sum(s) importe_detalles,sum(aprobado) importe_aprobado,
       count(*) FILTER (WHERE coalesce(ok,0)<>(o.estado='pagada')::int) mal_estado,
       count(*) FILTER (WHERE menor<>s OR mayor<>s) mal_monto,
       count(*) FILTER (WHERE n IS NULL) vacias
FROM orden o LEFT JOIN d USING (orden_id) LEFT JOIN t USING (orden_id)
GROUP BY 1 ORDER BY 1;

SELECT estado,count(*),sum(monto) FROM transaccion GROUP BY 1 ORDER BY 1;

WITH l AS (:lineas)
SELECT count(*),count(*) FILTER (WHERE precio<>precio_base),
       count(*) FILTER (WHERE (l.partido_id,l.categoria_id)<>(b.partido_id,b.categoria_id))
FROM l JOIN asiento a USING (asiento_id) JOIN bloque_categoria b USING (bloque_categoria_id);
```

| Estado de orden | Órdenes | Detalles | Intentos | Aprobaciones |
|---|---:|---:|---:|---:|
| Pagada | 1.395.313 | 5.724.550 | 1.535.112 | 1.395.313 |
| Expirada | 44.340 | 182.391 | 13.247 | 0 |
| Cancelada | 29.466 | 122.139 | 8.948 | 0 |
| **Total** | **1.469.119** | **6.029.080** | **1.557.307** | **1.395.313** |

En cada estado se obtuvieron **0 órdenes vacías, 0 inconsistencias de aprobación y 0 diferencias de monto**. Comparar el mínimo y el máximo de los intentos con la suma de la orden comprueba también los rechazos y reintentos. Las aprobadas suman **4.448.398.830 USD**. Hubo **161.994** intentos rechazados por **518.540.500 USD**. La consulta de tarifas devuelve `6.029.080 | 0 | 0`.

### 9. Movimientos, comprador y titular posterior

```sql
WITH l AS (:lineas)
SELECT m.movimiento_id,b.boleto_id,l.tipo,m.tipo_movimiento,m.estado,
       m.cuenta_origen_id,coalesce(h.cuenta_destino_id,o.cuenta_id) dueno_previo,
       m.cuenta_destino_id,c.hospitalidad
FROM movimiento m JOIN boleto b USING (boleto_id)
JOIN transaccion t USING (transaccion_id) JOIN orden o USING (orden_id)
JOIN l ON (l.orden_id,l.asiento_id)=(o.orden_id,b.asiento_id)
JOIN categoria c ON c.categoria_id=l.categoria_id
LEFT JOIN LATERAL (
  SELECT a.cuenta_destino_id FROM movimiento a
  WHERE a.boleto_id=m.boleto_id AND a.estado='aceptada'
    AND (a.fecha,a.movimiento_id)<(m.fecha,m.movimiento_id)
  ORDER BY a.fecha DESC,a.movimiento_id DESC LIMIT 1
) h ON true ORDER BY 1;

SELECT tipo_movimiento,estado,count(*) FROM movimiento GROUP BY 1,2 ORDER BY 1,2;
```

Los **11** orígenes coinciden con el dueño previo y las **11** filas corresponden a categorías normales. Hubo **5 transferencias** —3 aceptadas, 1 rechazada y 1 pendiente— y **6 reventas** —4 aceptadas, 1 rechazada y 1 pendiente—.

El movimiento **9** es la reventa aceptada del boleto **57**, M19 del paquete de Argentina, de la cuenta **4.059.826** a la **3.129.609**. Esta última es la titular del boleto. La compra del paquete sigue en la orden **15** de la primera cuenta. Hubo **0 transferencias** de entradas de equipo en la carga. La definición de movimiento admite la transferencia de una entrada normal y opera sobre el boleto individual.

```sql
SELECT m.movimiento_id,m.fecha,m.boleto_id,dueno_boleto(m.boleto_id),bc.partido_id
FROM movimiento m JOIN boleto USING (boleto_id) JOIN asiento USING (asiento_id)
JOIN bloque_categoria bc USING (bloque_categoria_id) WHERE movimiento_id=9;

WITH l AS (:lineas)
SELECT count(*) FROM l WHERE cuenta_id=3129609 AND tipo='Boleto de equipo'
AND estado IN ('pendiente','pagada');
```

Resultados: `9 | 2025-12-29 10:43:48 | 57 | 3129609 | 19` y **0** detalles de compra primaria de equipo en la cuenta receptora.

### 10. Totales contra documentos y scripts

```sql
SELECT (SELECT count(*) FROM partido), (SELECT count(*) FROM cuenta),
       (SELECT count(*) FROM orden), (SELECT count(*) FROM detalle_orden),
       (SELECT count(*) FROM boleto);

SELECT (SELECT count(*) FROM seleccion), (SELECT count(*) FROM grupo),
       (SELECT count(*) FROM ciudad_sede), (SELECT count(*) FROM estadio),
       (SELECT count(*) FROM jugador), (SELECT count(*) FROM cuerpo_tecnico),
       (SELECT count(*) FROM cronologia), (SELECT count(*) FROM alineacion),
       (SELECT count(*) FROM arbitro), (SELECT count(*) FROM arbitraje),
       (SELECT count(*) FROM estadistica_partido);

SELECT (SELECT count(*) FROM categoria), (SELECT count(*) FROM bloque_categoria),
       (SELECT count(*) FROM tipo_boleto), (SELECT count(*) FROM detalle_catalogo),
       (SELECT count(*) FROM catalogo_precio), pg_size_pretty(pg_database_size(current_database()));

SELECT count(*) FROM information_schema.tables
WHERE table_schema='public' AND table_type='BASE TABLE';

SELECT genero,count(*) FROM cuenta GROUP BY 1 ORDER BY 1;
SELECT count(*) FROM transaccion WHERE terminacion IS NULL;
SELECT pais_id,codigo FROM pais WHERE pais_id IN (6,14) OR codigo IN ('ARG','CAN');
SELECT anfitrion_id,pais_id FROM anfitrion ORDER BY 1;
SELECT orden_id,cuenta_id FROM orden WHERE orden_id=74;
SELECT movimiento_id,cuenta_origen_id,cuenta_destino_id FROM movimiento WHERE movimiento_id=1;
```

| Contraste | Resultado |
|---|---|
| Windows, Ubuntu y macOS | Los tres restauradores esperan exactamente `104 4256968 1469119 6029080 5724550`. La primera consulta devuelve esa secuencia |
| Guía de carga local | Coinciden cuentas **4.256.968**, asientos **6.828.969**, órdenes **1.469.119** y boletos **5.724.550** |
| Generador de dump | Coincide su control de **1.469.119 órdenes**. El esquema tiene **38 tablas base**. La comprobación interna de 38 entradas `TABLE DATA` requiere un dump y queda fuera de esta auditoría de lectura de la base |
| README y totales principales del diccionario, torneo | **48 / 12 / 16 / 16** selecciones, grupos, ciudades y estadios. **1.248 / 511** jugadores y técnicos. **9.787 / 5.323** eventos y alineaciones. **169 / 832** árbitros y designaciones. **8.068** estadísticas por equipo y partido |
| README y totales principales del diccionario, venta | **12 / 49.602** categorías y bloques. **6 / 555 / 5.251** tipos, detalles de catálogo y tarifas. Los totales monetarios, movimientos y estados coinciden con los apartados 7 a 9. Tamaño observado **4.601 MB**, aproximadamente 4,5 GiB |
| Desgloses y ejemplos del diccionario | Las seis consultas finales reproducen las discrepancias documentadas en el hallazgo de gravedad baja |

[README](README.md) · [Diccionario](documentacion/BASE_DE_DATOS.md) · [Guía de carga](CARGAR_BD_LOCAL.md) · [Generación del dump](scripts/generar_dump.ps1) · [Restauración Windows](scripts/restaurar_windows.ps1) · [Restauración Ubuntu](scripts/restaurar_ubuntu.sh) · [Restauración macOS](scripts/restaurar_macos.sh)

### 11. Seguimiento de los hallazgos de la auditoría 3

```sql
SELECT indexname,indexdef FROM pg_indexes WHERE indexname IN
 ('uq_asiento_lugar','uq_bloque_categoria_partido_nombre_categoria');

SELECT tgrelid::regclass,tgname FROM pg_trigger WHERE NOT tgisinternal
AND tgrelid IN ('bloque_categoria'::regclass,'partido'::regclass,
                'detalle_catalogo'::regclass,'fase_venta'::regclass);

SELECT a.asiento_id,bc.bloque_categoria_id,bc.nombre,bc.categoria_id,a.fila,a.numero
FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
WHERE asiento_id IN (1,61,35160) ORDER BY 1;

SELECT count(*) FROM bloque_categoria
WHERE partido_id=1 AND nombre='101' AND categoria_id=4;

SELECT count(*) FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id)
WHERE bc.partido_id=1 AND bc.nombre='101' AND a.fila='A' AND a.numero=999;

WITH g AS (
  SELECT bc.partido_id,upper(btrim(bc.nombre)),upper(btrim(a.fila)),a.numero,count(*) n
  FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id) GROUP BY 1,2,3,4
)
SELECT count(*) FILTER (WHERE n>1) FROM g;

WITH g AS (
  SELECT bc.partido_id,bc.nombre,a.fila,count(DISTINCT bc.categoria_id) n
  FROM asiento a JOIN bloque_categoria bc USING (bloque_categoria_id) GROUP BY 1,2,3
)
SELECT count(*),count(*) FILTER (WHERE n>1) FROM g;

SELECT 'A'::varchar='a'::varchar,'A'::varchar='A '::varchar;

SELECT pais,nombre,genero,count(*) FROM cuenta
WHERE (pais,nombre) IN (('México','Guadalupe'),('Francia','Camille'),
                        ('México','Andrea'),('Italia','Andrea'))
  AND genero IN ('masculino','femenino') GROUP BY 1,2,3 ORDER BY 1,2;
```

Los índices únicos siguen siendo **parte–fila–número** y **partido–nombre de bloque–categoría**. La consulta de triggers sobre los cuatro padres devuelve **0 filas**. Los tres asientos devuelven `(1,1,101,2,A,1)`, `(61,2,101,1,F,1)` y `(35160,294,501,4,A,1)`. Las búsquedas de la categoría 4 en `101` y de `101/A/999` devuelven **0**. La normalización encuentra **0 colisiones**. El recuento de filas devuelve **397.149 | 0 compartidas** y las comparaciones de etiquetas dan **false | false**. Los cuatro conteos de nombres figuran en el hallazgo de representación.

**Balance frente a la auditoría 3.** Continúan su hallazgo alto de concurrencia física, sus dos observaciones medias sobre el padre y la plantilla, y sus dos observaciones bajas de representación. La versión final añade un riesgo de concurrencia distinto, ahora en la **compra por cuenta**. En los datos cargados, las dos reglas nuevas, los paquetes clásicos de las 16 sedes y los cuadres económicos pasan.