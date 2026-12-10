# Auditoría final de `mundial_venta` · 9 de diciembre de 2026

| Gravedad | Hallazgos | Qué afecta |
|---|---:|---|
| **Alta** | **6** | Direcciones de estadios, teléfonos, códigos postales, apellidos FIFA, validación de paquetes superpuestos y discrepancia sobre Visa |
| **Media** | **6** | Nombre de la sede de la final, pagos tras el cierre de fase, movimientos pendientes, denominador de compradores, teléfonos compartidos y doble cierre de M85 |
| **Baja** | **3** | Garantías que faltan en los triggers, índices de claves foráneas y objetos históricos del `DROP` |
| **Total** | **15** | Se cuenta una vez cada problema, aunque afecte a varios países o tablas |

**El problema de venta que corregiría antes del examen es `paquete_completo`.** Una misma orden puede contener dos paquetes de equipo válidos y el trigger rechazarlos cuando los equipos se enfrentan entre sí. Lo comprobé con México y Sudáfrica usando únicamente `SELECT`. En las órdenes ya pagadas, los **86.720 grupos de paquetes** examinados pasaron una comprobación independiente.

**En CDMX, la repetición de «Ciudad de México» es correcta.** La sede es Ciudad de México, la entidad federativa también y la alcaldía es Coyoacán. El error comprobado es el **CP `04600`**, que debe ser **`04650`**. En Guadalajara y Monterrey los municipios están bien cargados: **Zapopan** y **Guadalupe**. [Domicilios oficiales de FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/28784010437021-2-What-are-the-official-addresses-stadium-capacities-and-maps-of-the-FIFA-World-Cup-2026-stadiums) · [Estadio Banorte](https://www.estadiobanorte.com.mx/estadio/estadio-banorte)

Audité PostgreSQL **18.6** en solo lectura. No modifiqué archivos ni datos, ni ejecuté el script que crea tablas temporales. Tomé los 89 ceros de `pruebas/validaciones.sql` como resultado previo comunicado por ti. Los recuentos nuevos que siguen proceden de la base actual. El sexto hallazgo alto depende de la redacción de la regla de Visa, como se detalla abajo.

## Hallazgos altos

### A1. Tres domicilios difieren de las referencias oficiales del torneo

| Estadio | Dato cargado | Resultado del contraste |
|---|---|---|
| Ciudad de México | Santa Úrsula Coapa, **04600** | FIFA y el propio estadio publican **04650**. Coinciden calle, número y alcaldía. |
| Guadalajara | Circuito JVC 2800, **San Juan de Ocotán, 45019** | FIFA publica **El Bajío, 45014**. El reglamento del estadio también dice **El Bajío**, pero usa **45019**. La colonia merece corrección y el CP necesita una referencia explícita. |
| Houston | **1 Reliant Parkway**, 77054 | FIFA publica **NRG Pkwy** y los Texans dan **1 NRG Parkway**, con el mismo CP. |

**Corrección:** actualizar `scraper/fuentes/estadios.json`. Para Guadalajara, elegir el domicilio FIFA si el campo representa la dirección del torneo y documentar el CP alternativo del operador. [FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/28784010437021-2-What-are-the-official-addresses-stadium-capacities-and-maps-of-the-FIFA-World-Cup-2026-stadiums) · [Reglamento del Akron](https://braingoat-container.s3.us-east-1.amazonaws.com/assets/estadioakron.mx/pdf/reglamento_estadio_akron.pdf) · [Houston Texans](https://www.houstontexans.com/stadium/)

```sql
SELECT estadio_id, nombre_fifa, direccion, municipio, estado, codigo_postal
FROM estadio WHERE estadio_id IN (4,10,11) ORDER BY estadio_id;
```

### A2. Al menos 108.743 teléfonos simulados incumplen el formato del país y tipo de línea

| País y alcance comprobado | Cuentas | Ejemplo de la base | Problema |
|---|---:|---|---|
| Brasil | 87.979 | Cuenta `2881984`, Brasília, `+55 61 6…` | Se generaron nueve dígitos de abonado con inicial distinta de 9. El móvil brasileño de nueve dígitos comienza por 9. |
| Italia | 10.369 | Cuenta `4180853`, Genova, `+39 10…` | La fuente genera números geográficos y les quita el cero que se conserva al marcar desde el extranjero. Para Génova corresponde `+39 010…`. |
| Japón, Tokio y Osaka | 10.395 | Cuenta `3407997`, Osaka, `+81 6…` | Después de `3` o `6` se generaron nueve dígitos de abonado. Corresponden ocho. |

**Corrección:** distinguir línea fija y móvil en `scraper/fuentes/cuentas.json`. En `scraper/cuentas.js`, aplicar por país el prefijo, la longitud del abonado y el primer dígito permitido. La cifra japonesa solo comprende las dos áreas verificadas. [Anatel](https://informacoes.anatel.gov.br/legislacao/resolucoes/2022/1641-resolucao-749) · [Plan italiano comunicado a la UIT](https://www.itu.int/dms_pub/itu-t/oth/02/02/T020200006B0001PDFE.pdf) · [JETRO sobre Tokio y Osaka](https://www.jetro.go.jp/canada/resources/faq/general.html)

```sql
SELECT pais, count(*) AS cuentas, min(cuenta_id) AS ejemplo
FROM cuenta
WHERE (pais='Brasil' AND replace(telefono,' ','') ~ '^\+55[0-9]{2}[2-8][0-9]{8}$')
   OR (pais='Italia' AND replace(telefono,' ','') !~ '^\+390')
   OR (pais='Japón' AND replace(telefono,' ','') ~ '^\+81(3|6)[0-9]{9}$')
GROUP BY pais ORDER BY pais;
```

### A3. Hay 106.430 cuentas con código postal argentino incompleto o paraguayo de formato anterior

| País | Cuentas | Ejemplo |
|---|---:|---|
| Argentina | 85.648 | `3161186`, Mendoza, `M5500`. Al CPA completo le faltan las tres letras finales. |
| Paraguay | 20.782 | `3833566`, Concepción, `8700`. El código vigente tiene seis cifras. |

**Corrección:** sustituir los ejemplos postales en `scraper/fuentes/cuentas.json`. Para Argentina, generar el CPA junto con la dirección a la que corresponde. Para Paraguay, seleccionar departamento, distrito y barrio antes de asignar el código. Completar con caracteres arbitrarios solo arreglaría la longitud. [Correo Argentino](https://www.correoargentino.com.ar/formularios/cpa) · [Correo Paraguayo](https://correoparaguayo.gov.py/sitio/el-codigo-postal-es-importante-para-ubicar-las-direcciones-5/)

```sql
SELECT pais, count(*) AS cuentas, min(cuenta_id) AS ejemplo
FROM cuenta
WHERE (pais='Argentina' AND codigo_postal !~ '^[A-Z][0-9]{4}[A-Z]{3}$')
   OR (pais='Paraguay' AND codigo_postal !~ '^[0-9]{6}$')
GROUP BY pais ORDER BY pais;
```

### A4. Dos apellidos FIFA siguen alterados en la ficha del jugador

| Partido | `nombre` en la base | `apellido` en la base | Fuente local FIFA |
|---|---|---|---|
| M5 | John | Mcginn | **John McGinn** |
| M70 | Giovani Lo | Celso | **Giovani Lo Celso**, nombre corto **LO CELSO** |

Son **dos fichas confirmadas**. Una consulta por `apellido = 'Lo Celso'` pierde al segundo jugador. **Corrección:** en `scraper/scrapear.js`, conservar la grafía del nombre completo y usar el nombre corto cuando identifica un apellido compuesto. Verifiqué ambas convocatorias en la caché y ambos premios en `scraper/fuentes/premios.json`.

```sql
SELECT cr.partido_id, ps.nombre, ps.apellido
FROM cronologia cr JOIN evento e USING (evento_id)
JOIN personal_seleccion ps ON ps.personal_seleccion_id=cr.entra_id
WHERE e.nombre='Jugador del partido' AND cr.partido_id IN (5,70)
ORDER BY cr.partido_id;
```

### A5. El trigger rechaza dos paquetes completos cuando comparten un partido

Un boleto de equipo de México debe aportar una plaza a M1, M28 y M53. Uno de Sudáfrica debe aportar una a M1, M25 y M54. Al comprarlos juntos corresponden **dos plazas en M1** y una en los otros cuatro partidos. `paquete_completo` agrupa los boletos por partido antes de atribuirlos a un paquete. Después exige `min(c.boletos) = max(c.boletos)` para cada equipo.

| Equipo | Partidos | Cantidades que ve el trigger | Resultado de su condición |
|---|---|---|---|
| MEX | 1, 28, 53 | 2, 1, 1 | falso |
| RSA | 1, 25, 54 | 2, 1, 1 | falso |

**Alcance:** un caso reproducible, dos paquetes válidos. **Cero órdenes pagadas identificadas como incorrectas** en el contraste independiente indicado abajo. El defecto afecta a una compra que el sistema debería poder completar.

**Corrección:** en `esquema/03_venta.sql`, validar las cantidades como suma de las plazas aportadas por cada paquete. Si se conserva la selección elegida en la línea de compra, la atribución es directa. Si se conserva el modelo actual, el validador debe comprobar que existe una combinación de paquetes que explica las cantidades. [Función `paquete_completo`](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/esquema/03_venta.sql:490)

```sql
WITH equipos AS (
  SELECT local_id s FROM partido WHERE partido_id=1
  UNION ALL SELECT visitante_id FROM partido WHERE partido_id=1
), lineas AS (
  SELECT p.partido_id, count(*) n
  FROM partido p JOIN equipos e ON e.s IN (p.local_id,p.visitante_id)
  WHERE p.ronda_id=1 GROUP BY p.partido_id
)
SELECT s.codigo, array_agg(p.partido_id ORDER BY p.partido_id) partidos,
       array_agg(l.n ORDER BY p.partido_id) cantidades,
       min(l.n)=max(l.n) pasa_condicion
FROM equipos e JOIN seleccion s ON s.seleccion_id=e.s
JOIN partido p ON e.s IN (p.local_id,p.visitante_id) AND p.ronda_id=1
JOIN lineas l USING (partido_id)
GROUP BY s.codigo ORDER BY s.codigo;

SELECT pg_get_functiondef('paquete_completo(integer)'::regprocedure)
       LIKE '%min(c.boletos) = max(c.boletos)%' AS usa_esa_condicion;
```

### A6. La regla escrita «Visa solo en su preventa» y la implementada dan resultados distintos

**364.775 transacciones aprobadas con Visa** pertenecen a órdenes que no contienen ningún detalle de la preventa Visa. Por ejemplo, la **transacción 7** es Visa aprobada en **Hospitalidad**.

La regla 86, `pagar`, `validar_transaccion` y `BASE_DE_DATOS.md` implementan **«en la preventa Visa únicamente se acepta Visa»**. Esa condición permite usar Visa en las demás fases. La frase de tu encargo impone también la restricción inversa. Clasifiqué la discrepancia como alta respecto de la regla literal del encargo.

**Corrección:** si la política es la del procedimiento y el diccionario, basta corregir la frase en `CLAUDE.md` y en la entrega. Si Visa es exclusiva de esa fase en ambos sentidos, hay que cambiar `scraper/venta.js`, el trigger y la validación antes de regenerar la simulación.

```sql
SELECT count(*) AS aprobadas, min(t.transaccion_id) AS ejemplo
FROM transaccion t JOIN metodo_pago m USING (metodo_pago_id)
WHERE t.estado='aprobada' AND m.nombre='Visa'
  AND NOT EXISTS (
    SELECT 1 FROM detalle_orden d JOIN catalogo_precio cp USING (catalogo_precio_id)
    WHERE d.orden_id=t.orden_id AND cp.fase_venta_id=1
  );

SELECT DISTINCT t.transaccion_id, t.estado, m.nombre, f.nombre AS fase
FROM transaccion t JOIN metodo_pago m USING (metodo_pago_id)
JOIN detalle_orden d USING (orden_id) JOIN catalogo_precio USING (catalogo_precio_id)
JOIN fase_venta f USING (fase_venta_id)
WHERE t.transaccion_id=7;
```

## Hallazgos medios

### M1. MetLife tiene bien el municipio y el estado, pero la etiqueta de sede omite Nueva York

**Una fila.** El estadio 16 tiene sede `Nueva Jersey`, municipio `East Rutherford` y estado `Nueva Jersey`. La API local efectivamente entrega `Stadium.CityName = Nueva Jersey`. El nombre de la sede organizadora que publica FIFA es **New York New Jersey**. La distinción importa cuando se listan las 16 sedes oficiales. [Guía oficial de nombres de FIFA](https://www.fifadigitalarchive.com/welcome_old/markrequest/Common/documents/FIFA_Event_Titles_document_01092025_EN_FR_ES_DE_PT_RU.pdf)

**Corrección:** en `scraper/scrapear.js`, mapear esa etiqueta a `Nueva York/Nueva Jersey` para `ciudad_sede.nombre` si la tabla representa la sede organizadora. Conservar `East Rutherford` y `Nueva Jersey` en el domicilio físico.

```sql
SELECT e.nombre_fifa, cs.nombre AS sede, e.municipio, e.estado, e.codigo_postal
FROM estadio e JOIN ciudad_sede cs USING (ciudad_sede_id)
WHERE e.estadio_id=16;
```

### M2. Se aprobaron 299 pagos después del cierre de fase

Las órdenes se abrieron dentro de plazo. Los pagos suman **748.140 USD**. El mayor exceso fue **13 min 29 s** después de la medianoche que cerró la fase.

| Fase | Pagos | USD | Máxima demora | Transacción de ejemplo |
|---|---:|---:|---:|---|
| Sorteo preferente de Visa | 62 | 164.885 | 13:29 | `213205`, aprobada a las `00:00:05` |
| Sorteo anticipado | 168 | 422.945 | 13:06 | `470323`, aprobada a las `00:00:02` |
| Sorteo aleatorio | 69 | 160.310 | 10:50 | `1106083`, aprobada a las `00:00:03` |

**Corrección:** documentar si basta abrir el carrito dentro de la fase o si también hay una hora límite de aprobación. Si existe una gracia, aplicarla en `validar_transaccion` y en `scraper/venta.js`. Independientemente de esa decisión, encontré **cero pagos aprobados una vez iniciado un partido de la orden**.

```sql
WITH dias AS (SELECT DISTINCT fecha_fin FROM fase_venta),
t AS (
  SELECT t.*, o.fecha_hora apertura
  FROM transaccion t JOIN orden o USING (orden_id)
  WHERE t.estado='aprobada' AND EXISTS (
    SELECT 1 FROM dias f WHERE o.fecha_hora < f.fecha_fin+1
                           AND t.fecha_hora >= f.fecha_fin+1
  )
)
SELECT f.nombre, count(*) pagos, sum(t.monto) usd,
       max(t.fecha_hora-(f.fecha_fin+1)) demora, min(t.transaccion_id) ejemplo
FROM t
JOIN LATERAL (
  SELECT DISTINCT cp.fase_venta_id FROM detalle_orden d
  JOIN catalogo_precio cp USING (catalogo_precio_id) WHERE d.orden_id=t.orden_id
) k ON true
JOIN fase_venta f USING (fase_venta_id)
WHERE t.apertura<f.fecha_fin+1 AND t.fecha_hora>=f.fecha_fin+1
GROUP BY f.nombre;
```

### M3. Dos movimientos continúan pendientes después del partido

| Movimiento | Boleto | Partido | Fecha del partido |
|---:|---:|---|---|
| 3, transferencia | 109 | M29 | 19/06/2026 |
| 11, reventa | 69 | M22 | 17/06/2026 |

Son los dos ejemplos pendientes previstos en `pruebas/casos_venta.md`. Si se presenta la base con corte a diciembre, siguen apareciendo como ofertas pendientes de encuentros de junio. **Corrección:** fijar la fecha de corte de la demostración o incorporar la caducidad al inicio del encuentro en `responder_movimiento` y en el estado del movimiento.

```sql
SELECT m.movimiento_id, m.tipo_movimiento, m.boleto_id, p.partido_id, p.fecha
FROM movimiento m JOIN boleto USING (boleto_id) JOIN asiento USING (asiento_id)
JOIN bloque_categoria USING (bloque_categoria_id) JOIN partido p USING (partido_id)
WHERE m.estado='pendiente' AND p.fecha<DATE '2026-12-09';
```

### M4. El rótulo «compradores» incluye 3.043.903 cuentas sin actividad

De **4.256.968 cuentas**, **1.213.065** tienen alguna orden o aparecen como origen o destino de un movimiento. Las otras **3.043.903**, el **71,50 %**, carecen de ambas cosas. Ejemplos de cuentas sin actividad: `3`, `4` y `5`.

**Corrección:** en `README.md`, `scraper/fuentes/cuentas.json` e informes, usar **cuentas registradas** para el total. Para medir compradores, contar cuentas distintas con al menos una orden pagada. Tampoco las 1.213.065 cuentas activas equivalen automáticamente a compradores.

```sql
WITH u AS (
  SELECT cuenta_id FROM orden
  UNION SELECT cuenta_origen_id FROM movimiento
  UNION SELECT cuenta_destino_id FROM movimiento
)
SELECT (SELECT count(*) FROM cuenta) registradas, count(*) activas,
       (SELECT count(*) FROM cuenta)-count(*) inactivas
FROM u;
```

### M5. Hay 11.962 teléfonos compartidos por 24.042 cuentas

El máximo es **cuatro cuentas por número**. Comparten teléfono las cuentas `346` y `179337`, `502` y `1166775`, y `542` y `588007`. El dato es relevante si se deduplican compradores por teléfono. Un teléfono familiar compartido también es posible.

**Corrección:** conservar `cuenta_id` como identificador. Si la simulación exige una línea exclusiva por cuenta, deduplicar durante la generación en `scraper/cuentas.js`.

```sql
WITH g AS (
  SELECT telefono, count(*) n, min(cuenta_id) a, max(cuenta_id) b
  FROM cuenta GROUP BY telefono HAVING count(*)>1
)
SELECT count(*) grupos, sum(n) cuentas, max(n) maximo,
       (array_agg(ARRAY[a,b] ORDER BY a))[1:3] ejemplos
FROM g;
```

### M6. M85 sigue teniendo dos eventos «Final de partido»

**Un partido, dos filas de cronología:** `7716` y `7717`. El scraper usa el primer cierre para `hora_termino`. Una consulta que cuente los eventos originales sigue obteniendo dos.

**Corrección:** en `scraper/scrapear.js` o en la función de consulta de cronología, identificar el cierre canónico y mantener trazabilidad hacia ambos registros de la fuente.

```sql
SELECT partido_id, array_agg(cronologia_id ORDER BY cronologia_id) finales
FROM cronologia JOIN evento USING (evento_id)
WHERE nombre='Final de partido'
GROUP BY partido_id HAVING count(*)>1;
```

## Hallazgos bajos de esquema

### B1. La terminación es obligatoria para las tarjetas en la validación, pero el trigger solo comprueba la otra dirección

**Dos métodos afectados por la omisión, cero transacciones defectuosas en la carga.** Las **586.078 Visa** y **406.899 Mastercard** tienen terminación. `validar_transaccion` examina el caso `NEW.terminacion IS NOT NULL` para prohibirla en otros métodos. Falta exigirla cuando el método es tarjeta. El `CHECK` de cuatro dígitos permite `NULL`.

**Corrección:** añadir al trigger la equivalencia entre «es Visa/Mastercard» y «tiene terminación». La columna debe seguir admitiendo `NULL` para Apple Pay y Google Pay. Hay otros cuatro campos opcionales de `partido` completos en los 104 encuentros actuales. Su nulabilidad tiene sentido para encuentros por definir. [Trigger de transacción](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/esquema/03_venta.sql:533)

```sql
SELECT m.nombre, count(*) total, count(*) FILTER (WHERE terminacion IS NULL) faltantes
FROM transaccion t JOIN metodo_pago m USING (metodo_pago_id)
WHERE m.nombre IN ('Visa','Mastercard') GROUP BY m.nombre;

SELECT pg_get_functiondef('validar_transaccion()'::regprocedure);

SELECT count(*) partidos, count(*) FILTER (
  WHERE local_id IS NULL OR visitante_id IS NULL
     OR definicion IS NULL OR hora_termino IS NULL
) incompletos FROM partido;
```

### B2. Hay 31 claves foráneas sin índice completo que empiece por la columna hija

Las tres que priorizaría son **`orden(cuenta_id)`**, por el historial de una cuenta entre 1,47 millones de órdenes, **`detalle_orden(catalogo_precio_id)`**, por la consulta de líneas afectadas por una tarifa entre 6,03 millones de detalles, y **`cronologia(partido_id)`**, por las consultas repetidas de goles y eventos. El trigger de cambios de catálogo busca precisamente por `detalle_orden.catalogo_precio_id`.

**Corrección:** incorporar los índices justificados por estas consultas a `esquema/03_venta.sql`. Varias de las otras 28 FK pertenecen a catálogos pequeños y tienen menor prioridad.

```sql
SELECT c.conrelid::regclass tabla, a.attname columna
FROM pg_constraint c JOIN pg_attribute a
  ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1]
WHERE c.contype='f' AND c.connamespace='public'::regnamespace
  AND NOT EXISTS (
    SELECT 1 FROM pg_index i WHERE i.indrelid=c.conrelid
      AND i.indisvalid AND i.indpred IS NULL AND i.indkey[0]=c.conkey[1]
  )
ORDER BY 1,2;
```

### B3. El `DROP` inicial conserva 23 nombres de tabla históricos y tres nombres de tipos antiguos

**23 tablas** de la lista inicial están ausentes y el script vigente tampoco las crea. Ejemplos: `lista_precio_partido`, `producto`, `partido_venta`. En la lista de tipos, `version_nivel` está ausente. `metodo_pago` y `tipo_boleto` existen hoy como tipos de fila de sus tablas, y dejaron de ser enums independientes.

**Corrección:** en `esquema/01_esquema.sql`, separar la limpieza de instalaciones históricas del reinicio del esquema vigente. `IF EXISTS` hace tolerable la ausencia para la carga actual. El motivo para depurarlo es que un script con `CASCADE` identifique con precisión qué objetos pretende retirar.

```sql
SELECT n FROM unnest(ARRAY[
 'lista_precio_partido','lista_precio','producto','paquete_partido',
 'precio_partido','categoria_partido','tipo_paquete','detalle_paquete',
 'oferta_boleto','paquete','puntuacion_jugador','plan_venta',
 'hospitalidad_partido','oferta_hospitalidad','hospitalidad',
 'oferta_boleto_partido','oferta_precio','precio_producto','bloque',
 'partido_venta','nivel_amenidad','nivel_version','nivel'
]) x(n) WHERE to_regclass('public.'||n) IS NULL;

SELECT n, t.typtype FROM unnest(ARRAY['version_nivel','metodo_pago','tipo_boleto']) x(n)
LEFT JOIN pg_type t ON t.typnamespace='public'::regnamespace AND t.typname=n;
```

## Revisión de los 16 estadios

Estos son los valores de la base. La columna «Sede» corresponde a `ciudad_sede.nombre`. El último campo territorial de México se interpreta como entidad federativa, el de Canadá como provincia y el de EE. UU. como estado. **Los 16 países anfitriones y las 16 capacidades FIFA cargadas coinciden con la ficha del torneo**. [Ficha de los 16 estadios de FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/28784010437021-2-What-are-the-official-addresses-stadium-capacities-and-maps-of-the-FIFA-World-Cup-2026-stadiums)

| País | Sede | Dirección en la base | Municipio / alcaldía | Estado / provincia | CP | Dictamen |
|---|---|---|---|---|---|---|
| MEX | Ciudad de México | Calzada de Tlalpan 3465, Santa Úrsula Coapa | Coyoacán | Ciudad de México | `04600` | Alcaldía y entidad correctas. Corregir CP a `04650`. |
| MEX | Guadalajara | Circuito JVC 2800, San Juan de Ocotán | Zapopan | Jalisco | `45019` | Municipio correcto. Corregir colonia y documentar fuente del CP. |
| MEX | Monterrey | Avenida Pablo Livas 2011, La Pastora | Guadalupe | Nuevo León | `67140` | Correcto, incluido Guadalupe. |
| CAN | Vancouver | 777 Pacific Boulevard, Downtown | Vancouver | Columbia Británica | `V6B 4Y8` | Coinciden vía, municipio, provincia y CP. |
| CAN | Toronto | 170 Princes' Boulevard, Fort York-Liberty Village | Toronto | Ontario | `M6K 3C3` | Coinciden vía y CP. El recinto está en Exhibition Place. |
| USA | Atlanta | 1 AMB Drive Northwest | Atlanta | Georgia | `30313` | Correcto. |
| USA | Boston | 1 Patriot Place | Foxborough | Massachusetts | `02035` | Correcto, incluido el cero inicial. |
| USA | Dallas | 1 AT&T Way | Arlington | Texas | `76011` | Correcto. |
| USA | Área de la Bahía de San Francisco | 4900 Marie P. DeBartolo Way | Santa Clara | California | `95054` | Correcto. |
| USA | Seattle | 800 Occidental Avenue South | Seattle | Washington | `98134` | Correcto. |
| USA | Filadelfia | 1020 Pattison Avenue, South Philadelphia | Filadelfia | Pensilvania | `19148` | Dirección válida para GPS. El domicilio postal oficial es One Lincoln Financial Field Way. |
| USA | Houston | 1 Reliant Parkway | Houston | Texas | `77054` | Revisar la vía. El operador publica 1 NRG Parkway. |
| USA | Kansas City | 1 Arrowhead Drive | Kansas City | Misuri | `64129` | Correcto, incluido Misuri. |
| USA | Los Ángeles | 1001 South Stadium Drive, Hollywood Park | Inglewood | California | `90301` | Correcto. El propio estadio usa `S. Stadium Drive`. |
| USA | Miami | 347 Don Shula Drive | Miami Gardens | Florida | `33056` | Correcto. |
| USA | Nueva Jersey | 1 MetLife Stadium Drive | East Rutherford | Nueva Jersey | `07073` | Domicilio correcto. Aclarar el nombre de la sede conjunta. |

Para los casos donde la dirección publicada tiene dos usos, contrasté también al operador del recinto. [Lincoln Financial Field, correo y GPS](https://www.lincolnfinancialfield.com/faqs/) · [SoFi Stadium](https://www.sofistadium.com/connect) · [BMO Field](https://www.bmofield.com/faqs/) · [Estadio BBVA](https://cfm2.rayados.com/es/monterrey/ubicacion_estadio)

```sql
SELECT e.nombre_fifa, cs.nombre sede, e.direccion, e.municipio, e.estado,
       e.codigo_postal, pa.codigo pais, e.capacidad_fifa
FROM estadio e JOIN ciudad_sede cs USING (ciudad_sede_id)
JOIN anfitrion USING (anfitrion_id) JOIN pais pa USING (pais_id)
ORDER BY e.estadio_id;
```

## Comprobaciones adicionales que salieron bien

**Venta y pagos.** Los intentos ocurrieron entre **2 min y 15 min 58 s** después de abrir la orden. Hubo **0** por encima de 30 minutos, **0** rechazos con la misma hora que una aprobación de la orden y **0** aprobaciones al comenzar o después de algún encuentro comprado. El número de operación tiene restricciones vigentes de unicidad y de exactamente doce dígitos. La correspondencia entre orden pagada, monto, detalle, asiento y boleto ya está en las reglas 82–85 actuales. [SQL de las reglas de venta](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:828)

```sql
SELECT min(t.fecha_hora-o.fecha_hora), max(t.fecha_hora-o.fecha_hora),
       count(*) FILTER (WHERE t.fecha_hora-o.fecha_hora>interval '30 minutes') fuera
FROM transaccion t JOIN orden o USING (orden_id);

SELECT count(*) empates FROM transaccion a JOIN transaccion r
  ON r.orden_id=a.orden_id AND r.fecha_hora=a.fecha_hora AND r.estado='rechazada'
WHERE a.estado='aprobada';

SELECT count(DISTINCT t.transaccion_id) pagos_ya_iniciado
FROM transaccion t JOIN detalle_orden d USING (orden_id)
JOIN catalogo_precio USING (catalogo_precio_id) JOIN detalle_catalogo USING (detalle_catalogo_id)
JOIN partido p USING (partido_id)
WHERE t.estado='aprobada' AND t.fecha_hora>=p.fecha+p.hora_inicio;

SELECT conname, pg_get_constraintdef(oid) FROM pg_constraint
WHERE conrelid='transaccion'::regclass AND conname IN
 ('uq_transaccion_numero_operacion','ck_transaccion_numero_operacion');
```

**Cuentas y emisores.** Hubo **0 grupos de correos duplicados** al quitar espacios exteriores y pasar a minúsculas. Hubo **0 transacciones** con emisor fuera del grupo de país definido en `catalogos.json`: México usa los métodos 1–6, EEUU 7–12, Canadá 13–18 y el resto el grupo internacional. Es una verificación de la convención del simulador. Los CP vacíos se concentran en cuatro países, tal como los entrega la fuente: Costa de Marfil **12.651**, Curazao **12.720**, Jamaica **4.308** y Qatar **12.430**. Conviene interpretar `''` como dato sin código en los informes.

```sql
SELECT count(*) grupos FROM (
  SELECT lower(btrim(correo)) FROM cuenta GROUP BY 1 HAVING count(*)>1
) x;

SELECT count(*) emisores_fuera
FROM transaccion t JOIN orden USING (orden_id) JOIN cuenta c USING (cuenta_id)
WHERE CASE WHEN t.metodo_pago_id BETWEEN 1 AND 6 THEN c.pais<>'México'
           WHEN t.metodo_pago_id BETWEEN 7 AND 12 THEN c.pais<>'EEUU'
           WHEN t.metodo_pago_id BETWEEN 13 AND 18 THEN c.pais<>'Canadá'
           ELSE c.pais IN ('EEUU','Canadá','México') END;

SELECT pais,count(*) FROM cuenta WHERE codigo_postal='' GROUP BY pais ORDER BY pais;
```

**Secuencias y folios.** En las **31 secuencias `serial`**, `last_value = max(id)` e `is_called = true`. Ejemplos: `asiento` **6.828.969**, `detalle_orden` **6.028.286**, `boleto` **5.724.550**. La consulta de `psql` genera exclusivamente `SELECT`. El vínculo entre el número de folio y el ID ya lo comprueba la regla 68. [SQL de folios](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:712)

```sql
SELECT string_agg(format(
 'SELECT %L AS tabla,max(%I) AS max_id,(SELECT last_value FROM %s) AS ultimo,
  (SELECT is_called FROM %s) AS usada FROM %I',
 table_name,column_name,s,s,table_name),' UNION ALL ')
FROM (
 SELECT table_name,column_name,
        pg_get_serial_sequence(format('%I.%I',table_schema,table_name),column_name) s
 FROM information_schema.columns
 WHERE table_schema='public' AND column_default LIKE 'nextval(%'
) x
\gexec
```

**Catálogo y fases.** Recalculé las **5.251 tarifas** con los factores de `precios.json` y aritmética decimal. Hubo **0 diferencias**. Los extremos son **60 USD** y **40.800 USD**; este último pertenece a Venue Series. Las cuatro tarifas de M89, M91, M93 y M95 ahora valen **865 USD**. Hay **cuatro solapamientos** de calendario, todos entre Hospitalidad y una fase normal. Ningún par de fases normales se solapa. La existencia de bloques, la correspondencia de tipo, categoría y fase, y la composición del catálogo de paquetes ya están comprobadas en las reglas 48–60. [SQL del catálogo](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:500)

```sql
WITH x AS (
 SELECT cp.*,p.partido_id,p.ronda_id,c.nombre,c.hospitalidad,h.codigo pais,
        l.codigo IN ('MEX','USA','CAN') OR v.codigo IN ('MEX','USA','CAN') anfit
 FROM catalogo_precio cp JOIN detalle_catalogo USING(detalle_catalogo_id)
 JOIN partido p USING(partido_id) JOIN categoria c USING(categoria_id)
 JOIN estadio USING(estadio_id) JOIN ciudad_sede USING(ciudad_sede_id)
 JOIN anfitrion USING(anfitrion_id) JOIN pais h USING(pais_id)
 JOIN seleccion l ON l.seleccion_id=p.local_id JOIN seleccion v ON v.seleccion_id=p.visitante_id
), y AS (
 SELECT x.*, CASE WHEN hospitalidad THEN 25*round(
   (CASE nombre WHEN 'Pitchside Lounge' THEN 3400 WHEN 'VIP' THEN 2600
    WHEN 'Trophy Lounge' THEN 2250 WHEN 'Champions Club' THEN 2200
    WHEN 'FIFA Pavilion' THEN 1350 END)
   *(ARRAY[1,1.2,1.5,2.2,3.5,1.6,12])[ronda_id]
   *(CASE pais WHEN 'MEX' THEN 1.3 WHEN 'CAN' THEN .9 ELSE 1 END)
   *(CASE WHEN anfit THEN 1.5 ELSE 1 END)/25)
 ELSE greatest(60,5*round(
   (CASE WHEN partido_id=1 THEN 2450 ELSE (ARRAY[450,700,1000,1775,2650,1100,6730])[ronda_id] END)
   *(ARRAY[1,.69,.45,.18])[substring(nombre FROM '[1-4]')::int]
   *(CASE WHEN nombre LIKE '%Delantera' THEN 1.25 ELSE 1 END)
   *(CASE pais WHEN 'MEX' THEN .8 WHEN 'CAN' THEN .9 ELSE 1 END)
   *(CASE WHEN anfit AND partido_id<>1 THEN 1.5 ELSE 1 END)
   *(ARRAY[.85,.92,1,1.2])[fase_venta_id]/5)) END esperado FROM x
)
SELECT count(*) tarifas,min(precio_base),max(precio_base),
       count(*) FILTER(WHERE precio_base IS DISTINCT FROM esperado) diferencias FROM y;

SELECT f.nombre,g.nombre FROM fase_venta f JOIN fase_venta g
  ON f.fase_venta_id<g.fase_venta_id
 AND daterange(f.fecha_inicio,f.fecha_fin,'[]') && daterange(g.fecha_inicio,g.fecha_fin,'[]');
```

**Paquetes pagados.** Agrupé por orden, tipo, categoría y fase. Contrasté la lista de partidos y la cantidad de plazas con la sede o selección correspondiente, sin llamar a `paquete_completo`. Pasaron **51.902** grupos de Boleto de equipo, **21.549** de Boleto de estadio, **7.131** de Follow My Team y **6.138** de Venue Series. En Follow My Team la exclusión se aplica a la selección **seguida**. Un partido contra México, Canadá o EE. UU. sí puede pertenecer al paquete de su rival.

```sql
WITH due AS (
 SELECT t.nombre,p.estadio_id titular,array_agg(p.partido_id ORDER BY p.partido_id) ids
 FROM detalle_catalogo d JOIN tipo_boleto t USING(tipo_boleto_id) JOIN partido p USING(partido_id)
 WHERE t.nombre IN ('Boleto de estadio','Venue Series') GROUP BY 1,2
 UNION ALL
 SELECT t.nombre,s.seleccion_id,array_agg(p.partido_id ORDER BY p.partido_id)
 FROM partido p JOIN seleccion s ON s.seleccion_id IN(p.local_id,p.visitante_id)
 CROSS JOIN (VALUES('Boleto de equipo'),('Follow My Team')) t(nombre)
 WHERE (t.nombre='Boleto de equipo' AND p.ronda_id=1)
    OR (t.nombre='Follow My Team' AND p.ronda_id IN(1,2) AND s.codigo NOT IN ('CAN','MEX','USA'))
 GROUP BY 1,2
), n AS (
 SELECT d.orden_id,t.nombre,cp.categoria_id,cp.fase_venta_id,dc.partido_id,count(*) cant
 FROM detalle_orden d JOIN orden o USING(orden_id) JOIN catalogo_precio cp USING(catalogo_precio_id)
 JOIN detalle_catalogo dc USING(detalle_catalogo_id) JOIN tipo_boleto t USING(tipo_boleto_id)
 WHERE o.estado='pagada' AND t.nombre NOT IN('Individual','Single Match') GROUP BY 1,2,3,4,5
), g AS (
 SELECT orden_id,nombre,categoria_id,fase_venta_id,array_agg(partido_id ORDER BY partido_id) ids,
        min(cant) lo,max(cant) hi FROM n GROUP BY 1,2,3,4
)
SELECT nombre,count(*) grupos,count(*) FILTER(
 WHERE lo<>hi OR NOT EXISTS(SELECT 1 FROM due s WHERE s.nombre=g.nombre AND s.ids=g.ids)
) revisar FROM g GROUP BY 1;
```

**Asientos y accesibilidad.** En **35.554 bloques físicos por partido**, encontré **0** con huecos o etiquetas imprevistas en la sucesión de filas, un control distinto del de números de asiento dentro de una fila. Hay **39.026 plazas accesibles**, de las que se vendieron **32.375**. Toronto pasó de **48** a **6.337 de 7.554** accesibles vendidas. El porcentaje de tramos bloque–categoría totalmente llenos o vacíos bajó de **97,58 % a 32,56 %**. La capacidad por partido y el intervalo estricto 80–90 % por categoría ya tienen comprobaciones específicas. [SQL de capacidad](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:406) · [SQL de ocupación](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:780)

```sql
WITH f AS (
 SELECT DISTINCT bc.partido_id,bc.nombre,a.fila
 FROM bloque_categoria bc JOIN asiento a USING(bloque_categoria_id)
), r AS (
 SELECT *,CASE WHEN fila ~ '^[1-9][0-9]*$' THEN fila::int
               WHEN fila ~ '^([A-Z])\1?$' THEN ascii(fila)-64+26*(length(fila)-1) END i
 FROM f
)
SELECT count(*) bloques,count(*) FILTER(WHERE hueco) irregulares FROM (
 SELECT partido_id,nombre,count(*)<>count(i) OR min(i)<>1 OR max(i)<>count(DISTINCT i) hueco
 FROM r GROUP BY 1,2
) b;

WITH t AS (
 SELECT bloque_categoria_id,count(*) n,count(*) FILTER(WHERE estado='ocupado') v,
        count(*) FILTER(WHERE accesible) ac,
        count(*) FILTER(WHERE accesible AND estado='ocupado') av
 FROM asiento GROUP BY 1
)
SELECT e.nombre_fifa,count(*) tramos,count(*) FILTER(WHERE v IN (0,n)) extremos,
       sum(n) plazas,sum(v) ventas,sum(ac) accesibles,sum(av) accesibles_vendidas
FROM t JOIN bloque_categoria USING(bloque_categoria_id) JOIN partido USING(partido_id)
JOIN estadio e USING(estadio_id) GROUP BY GROUPING SETS ((e.nombre_fifa),());
```

**Torneo y cuadro eliminatorio.** Comparé los **104 partidos** con los campos `Home`, `Away`, `HomeTeamScore`, `AwayTeamScore`, resultados de tanda y `LocalDate` del calendario FIFA de la caché. Hubo **0 diferencias** de equipos, marcadores, tandas o inicio local. En los **32 puestos** de M89 a M104 avanzó el ganador correcto o, para M103, el perdedor correcto de cada semifinal. La consulta siguiente reproduce esta segunda prueba con los cruces `PlaceHolderA/B` de la fuente.

```sql
WITH cuadro(dest,a,b) AS (VALUES
 (89,74,77),(90,73,75),(91,76,78),(92,79,80),(93,83,84),(94,81,82),
 (95,86,88),(96,85,87),(97,89,90),(98,93,94),(99,91,92),(100,95,96),
 (101,97,98),(102,99,100),(103,101,102),(104,101,102)
), g AS (
 SELECT p.*,goles_seleccion(partido_id,local_id) gl,goles_seleccion(partido_id,visitante_id) gv,
   (SELECT count(*) FILTER(WHERE s.seleccion_id=p.local_id)
          -count(*) FILTER(WHERE s.seleccion_id=p.visitante_id)
    FROM cronologia c JOIN personal_seleccion s ON s.personal_seleccion_id=c.entra_id
    WHERE c.partido_id=p.partido_id AND c.periodo='tanda_penales' AND c.evento_id=3) pen
 FROM partido p WHERE partido_id BETWEEN 73 AND 102
)
SELECT count(*) enlaces,count(*) FILTER(WHERE x.equipo IS DISTINCT FROM CASE
 WHEN g.gl=g.gv AND g.pen=0 THEN NULL
 WHEN ((g.gl>g.gv OR (g.gl=g.gv AND g.pen>0))<>(cuadro.dest=103)) THEN g.local_id
 ELSE g.visitante_id END) fallos
FROM cuadro JOIN partido d ON d.partido_id=dest
CROSS JOIN LATERAL (VALUES (a,d.local_id),(b,d.visitante_id)) x(origen,equipo)
JOIN g ON g.partido_id=x.origen;
```

**Alineaciones, disciplina, minutos y estadísticas.** Las **15 tarjetas** cuyo destinatario queda fuera de `alineacion` son de integrantes identificados del cuerpo técnico. Hubo **0 jugadores** en ese resultado. Hubo **0 roles arbitrales repetidos** en un partido. La PK `(partido_id, arbitro_id)` impide repetir al mismo árbitro. Las edades de jugadores al inicio abarcan de **17 años, 7 meses y 28 días** a **43 años, 5 meses y 11 días**. M36 cruzó medianoche: `22:00:00 → 00:00:38`, duración **2:00:38**. Hubo **0** casos de tiempo agregado fuera del minuto final de su periodo. Los controles existentes ya cubren los 11 titulares, el capitán, los participantes de sustituciones y la posesión. [SQL de alineaciones](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:156) · [SQL de sustituciones](C:/Users/jorge/Mundial/Mundial-FIFA-2026-/pruebas/validaciones.sql:232)

```sql
SELECT ct.cargo,count(*) tarjetas
FROM cronologia c JOIN evento e USING(evento_id)
LEFT JOIN cuerpo_tecnico ct ON ct.personal_seleccion_id=c.entra_id
WHERE e.nombre ILIKE '%tarjeta%' AND NOT EXISTS (
 SELECT 1 FROM alineacion a
 WHERE a.partido_id=c.partido_id AND a.personal_seleccion_id=c.entra_id
) GROUP BY ct.cargo;

SELECT partido_id,rol_id,count(*) FROM arbitraje GROUP BY 1,2 HAVING count(*)>1;

SELECT min(age(DATE '2026-06-11',fecha_nacimiento)),
       max(age(DATE '2026-06-11',fecha_nacimiento))
FROM jugador JOIN personal_seleccion USING(personal_seleccion_id);

SELECT partido_id,hora_inicio,hora_termino FROM partido WHERE hora_termino<hora_inicio;

SELECT cronologia_id FROM cronologia WHERE tiempo_agregado IS NOT NULL
AND (periodo,minuto) NOT IN (('primer_tiempo',45),('segundo_tiempo',90),
                            ('prorroga_primer_tiempo',105),('prorroga_segundo_tiempo',120));
```

En los **208 equipos–partido**, encontré **0 contradicciones entre valores disponibles** al comparar remates a puerta con totales, remates dentro y fuera del área con el total, y rupturas de línea logradas con intentos. Las estadísticas de seguimiento ausentes de M16 se conservan como ausentes.

```sql
WITH s AS (
 SELECT partido_id,seleccion_id,
  max(valor) FILTER(WHERE nombre='Remates') total,
  max(valor) FILTER(WHERE nombre='Remates a puerta') puerta,
  max(valor) FILTER(WHERE nombre='Remates dentro del área') dentro,
  max(valor) FILTER(WHERE nombre='Remates fuera del área') fuera,
  max(valor) FILTER(WHERE nombre='Intentos de ruptura de líneas') intentos,
  max(valor) FILTER(WHERE nombre='Rupturas de líneas') logradas
 FROM estadistica_partido JOIN estadistica USING(estadistica_id) GROUP BY 1,2
)
SELECT count(*) equipos,count(*) FILTER(
 WHERE puerta>total OR logradas>intentos OR dentro+fuera<>total
) fallos FROM s;
```

## Estado final de `AUDITORIA_CODEX.md`

| Hallazgo del 08/12 | Estado al 09/12 | Evidencia actual |
|---|---|---|
| 1. Cuatro tarifas redondeadas a 860 | **Corregido** | M89, M91, M93 y M95 están en **865 USD**. Las **5.251 tarifas** concilian con la fórmula. |
| 2. Movimientos después del partido | **Persiste en los casos de demostración** | Movimientos **3 y 11** siguen pendientes. Véase M3. |
| 3. Bloques extremos y accesibilidad | **Corregido el sesgo extremo descrito** | **16.150 de 49.602** tramos en los extremos. Toronto vendió **6.337 de 7.554** accesibles. |
| 4. Asiento liberado casi nunca revendido y rechazo casi siempre recuperado | **Corregido el patrón descrito** | **201.882 de 303.736** asientos liberados acabaron con boleto. Tuvieron rechazo previo **13.197** órdenes expiradas y **8.999** canceladas. |
| **5. Pagos después del cierre** | **Abierto, con cifras nuevas** | Pasó de **298 / 747.325 USD** a **299 / 748.140 USD**. Máxima demora **13:29**. Falta decidir la política. |
| 6. Cifras del catálogo en README | **Corregido** | README y `PRECIOS.md` dan **5.251** tarifas y **2.840** individuales. |
| **7. Cuentas sin actividad** | **Persiste** | **3.043.903** sin orden ni movimiento. El README aún usa «Compradores generados». |
| **8. Teléfonos compartidos** | **Persiste** | **11.962 números**, **24.042 cuentas**, máximo **4**. |
| **9. McGinn y Lo Celso** | **Persiste** | `John / Mcginn` y `Giovani Lo / Celso`. |
| **10. Asistencia de público anunciada pero ausente** | **Cerrado en documentación** | El README vigente ya no anuncia asistencia de público. La base conserva **0** campos o indicadores equivalentes. La caché aún tiene `Attendance` en **104/104**, suma **6.810.966**. |
| **11. Doble final de M85** | **Persiste** | Continúan `7716` y `7717`. |

Las dos consultas de recuperación y la de asistencia completan la evidencia del cierre histórico:

```sql
WITH liberado AS (
 SELECT DISTINCT d.asiento_id FROM orden o JOIN detalle_orden d USING(orden_id)
 WHERE o.estado IN ('expirada','cancelada')
)
SELECT count(*) liberados,count(b.boleto_id) con_boleto_final
FROM liberado LEFT JOIN boleto b USING(asiento_id);

WITH rechazo AS (SELECT DISTINCT orden_id FROM transaccion WHERE estado='rechazada')
SELECT o.estado,count(*) ordenes,count(r.orden_id) con_rechazo
FROM orden o LEFT JOIN rechazo r USING(orden_id) GROUP BY o.estado;

SELECT (SELECT count(*) FROM partido) partidos,
 (SELECT count(*) FROM information_schema.columns WHERE table_schema='public'
  AND column_name ~* 'asistencia|espectador|attendance') columnas,
 (SELECT count(*) FROM estadistica
  WHERE nombre ~* 'asistencia al estadio|espectador|público|attendance') indicadores;
```