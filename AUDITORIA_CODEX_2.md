# Auditoría final de `mundial_venta` · 10 de diciembre de 2026

**Los conteos de las 38 tablas coinciden con la documentación y con el dump.** Verifiqué 5.724.550 boletos emitidos. Cada detalle de una orden pagada tiene su boleto y la transacción corresponde a esa misma orden. Los 299 pagos fuera de fase de la auditoría anterior quedaron corregidos. También quedó corregido el rechazo de dos paquetes de equipo que comparten partido.

**Hay cuatro hallazgos de gravedad alta para ventas nuevas.** El más importante para el examen está en `vender_boleto`: si la cantidad llega como `NULL`, el ejemplo puede vender todos los asientos disponibles de la categoría. Para la final, categoría 1, serían **3.455 boletos por 27.899.125 USD**. Los otros tres afectan la hora límite de aprobación, la emisión completa de boletos y los movimientos simultáneos.

Trabajé como `auditor` en PostgreSQL **18.6**, con `transaction_read_only = on`. La evidencia de datos procede de `SELECT`. Para los defectos de escritura examiné las funciones instaladas, los triggers y las restricciones. Los cuerpos de las **33 rutinas instaladas** coinciden con los archivos del repositorio. Tomé los **91 ceros** de `pruebas/validaciones.sql` como resultado previo comunicado. No ejecuté ese archivo, operaciones de venta ni una restauración sobre una base.

## Hallazgos por gravedad

### Alta

| Hallazgo | Evidencia de solo lectura y resultado | Archivo y corrección propuesta |
|---|---|---|
| **A1. La función de examen acepta una cantidad nula como una compra sin límite.** | `SELECT count(*) FROM (SELECT 1 FROM asiento JOIN bloque_categoria USING (bloque_categoria_id) WHERE partido_id=104 AND categoria_id=1 AND estado='disponible' LIMIT NULL) s` → **3.455**. La tarifa individual de última hora es **8.075 USD**. En la función, `LIMIT p_cantidad` toma todas esas filas y `v_vendidos < p_cantidad` da `NULL`, por lo que no dispara la excepción. | `consultas/vender_boleto.sql`, `vender_boleto`. Validar `p_cantidad IS NULL OR p_cantidad < 1` al entrar, antes de abrir la orden. `comprar` ya contiene esa comprobación. |
| **A2. Se puede aprobar el pago después del inicio del partido.** | `SELECT fecha, hora_inicio FROM partido WHERE partido_id=1` → **11/06/2026, 13:00**. `SELECT fecha_fin FROM fase_venta WHERE fase_venta_id=4` → **19/07/2026**. Una orden de M1 abierta a las 12:59 y aprobada a las 13:01 cumple las comprobaciones de hora de la orden y cierre de fase. `validar_transaccion` nunca compara el pago con el inicio del encuentro. En la carga encontré **0 aprobaciones** a partir del inicio. | `esquema/03_venta.sql`, `validar_transaccion`. Al aprobar, exigir que `NEW.fecha_hora` sea anterior al inicio de **cada** partido del detalle. Añadir a las validaciones el caso de una orden abierta a tiempo y pagada al comenzar el partido. |
| **A3. Los triggers permiten confirmar un pago sin terminar la venta.** | `SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgdeferrable` → **0**. En `transaccion` solo existe un trigger `BEFORE`. La aprobación puede quedar confirmada con la orden pendiente. También se puede marcar pagada, ocupar sus asientos y terminar sin emitir todos los boletos. `validar_boleto` examina únicamente los boletos que se intentan insertar. En los datos actuales hay **0 aprobaciones con orden sin pagar** y **0 detalles pagados sin boleto**. | `esquema/03_venta.sql`, `validar_transaccion`, `actualizar_asientos_orden` y `validar_boleto`. Para conservar la escritura por pasos del examen, comprobar **al cierre de la transacción** que cada aprobación tenga una orden pagada y un boleto por asiento. Así se mantiene válido el orden actual de las instrucciones. |
| **A4. Dos movimientos simultáneos pueden dejar dos ofertas pendientes sobre el mismo boleto.** | `SELECT indexname FROM pg_indexes WHERE tablename='movimiento'` → `pk_movimiento`, `ix_movimiento_boleto`. El segundo índice admite duplicados. `validar_movimiento` consulta el pendiente, la fecha y el dueño sin bloquear la fila del boleto. Dos sesiones pueden leer el mismo estado antes de que alguna confirme. Es un defecto de concurrencia identificado en el código. | `esquema/03_venta.sql`, `validar_movimiento`. Serializar por boleto las altas y respuestas, volver a comprobar el dueño bajo ese bloqueo y crear un índice único parcial sobre `movimiento(boleto_id) WHERE estado='pendiente'`. |

### Media

| Hallazgo | Evidencia de solo lectura y resultado | Archivo y corrección propuesta |
|---|---|---|
| **M1. «Líneas de pase» sigue guardada aunque se calcula exactamente.** | La consulta de la sección de estadísticas dio **206 de 206** equipos-partido con `total = detrás + en medio + delante`, diferencia máxima **0**. En los otros dos, ambos de M16, faltan tanto el total como sus componentes. | `scraper/fuentes/catalogos.json`, `scraper/scrapear.js`, `esquema/02_funciones.sql` y diccionario. Derivar el total en `valores_partido` cuando existan las tres partes. Esto dejaría **31** indicadores almacenados y **6.416** filas, conservando la salida de consulta y la ausencia de M16. |
| **M2. Cinco cifras de asistencia o amarillas difieren del Data Hub.** | `SELECT * FROM estadisticas_partido(104) WHERE estadistica='Tarjetas amarillas'` → Argentina **5**, FIFA **6**. Las otras diferencias, en orden **base / FIFA**, son asistencia de Ghana M21 **0/1**, amarillas de Marruecos M50 **0/1**, Haití M50 **3/2** y Suiza M100 **1/2**. Confirmé los valores con el servicio oficial. | `esquema/02_funciones.sql`, `valores_partido`, y `datos_semilla/documentacion/FUNCIONES.md`. La decisión de usar la cronología ya está documentada en `scraper/fuentes/catalogos.json`. Llevar estas cinco excepciones a la guía de la función y precisar el origen de las dos métricas. [Data Hub M21](https://fdh-api.fifa.com/v1/stats/match/151674/teams.json) · [M50](https://fdh-api.fifa.com/v1/stats/match/151623/teams.json) · [M100](https://fdh-api.fifa.com/v1/stats/match/151705/teams.json) · [M104](https://fdh-api.fifa.com/v1/stats/match/151710/teams.json) |
| **M3. El CP argentino y el paraguayo ya tienen el formato correcto, pero se asignan por ciudad.** | `SELECT ciudad,count(DISTINCT codigo_postal),count(DISTINCT direccion) FROM cuenta WHERE pais='Argentina' GROUP BY ciudad` → Buenos Aires **1 CP para 10.078 direcciones**, Mendoza **1 para 10.104**. En Paraguay, Asunción tiene **1 para 2.671**. El generador elige el CP con la ciudad y luego sortea calle, altura y, cuando corresponde, barrio. El CPA argentino de referencia pertenece a una dirección concreta. | `scraper/cuentas.js`, `scraper/fuentes/cuentas.json`. Generar conjuntamente calle, altura y CPA en Argentina, y distrito, barrio y CP en Paraguay. Si solo se busca una simulación de formato, identificar el código como representativo de la ciudad. [Consulta oficial de CPA por calle y altura](https://www.correoargentino.com.ar/formularios/cpa) · [Correo Paraguayo](https://correoparaguayo.gov.py/sitio/el-codigo-postal-es-importante-para-ubicar-las-direcciones-5/) |
| **M4. La mayoría de edad se impone con dos criterios distintos.** | `SELECT pg_get_constraintdef(oid) FROM pg_constraint WHERE conname='ck_cuenta_mayor_de_edad'` → nacimiento `<= '2008-04-01'`. Alguien nacido el **01/05/2008** tiene **18 años, 2 meses y 18 días** el día de la final, pero el `CHECK` impide registrar su cuenta. En sentido inverso, `validar_movimiento` no comprueba la edad del destinatario en la fecha de la operación, aunque el diccionario atribuye esa garantía al sistema. Encontré **0 compradores menores** y **0 destinatarios menores** en las filas cargadas. | `esquema/01_esquema.sql`, `esquema/03_venta.sql`, `documentacion/BASE_DE_DATOS.md`. Aplicar la edad a la fecha de la operación. Conservar el corte fijo en el generador si describe la población simulada. Alinear la regla del destinatario con lo que promete el diccionario. |
| **M5. Una oferta puede seguir pendiente y aceptarse después del partido.** | `SELECT movimiento_id,boleto_id FROM movimiento WHERE estado='pendiente' ORDER BY 1` → **(3,109)** y **(11,69)**. Los partidos fueron M29 el **19/06** y M22 el **17/06**. La fecha se valida al abrir la oferta. La rama de respuesta solo comprueba la transición de estado. | `esquema/03_venta.sql`, `responder_movimiento` y `validar_movimiento`. Registrar o recibir la fecha efectiva de respuesta, verificarla contra el inicio y definir la caducidad. Para los dos casos escolares, indicar la fecha de corte si se muestran como pendientes. |
| **M6. Cambios en los catálogos pueden alterar la interpretación de ventas anteriores.** | `SELECT count(*) FROM pg_trigger WHERE NOT tgisinternal AND tgrelid IN ('detalle_catalogo'::regclass,'fase_venta'::regclass,'bloque_categoria'::regclass)` → **0**. `validar_catalogo_precio` protege referencias directas de una tarifa usada. Un cambio en el partido de su `detalle_catalogo` o en el bloque referenciado puede dejar el precio y el asiento apuntando a partidos distintos. Además, ese trigger cubre `UPDATE` y `DELETE`, y las combinaciones tipo–categoría–fase se revisan en la validación de carga. La base actual tiene **0 combinaciones de hospitalidad incompatibles**. | `esquema/03_venta.sql`. Proteger las claves descriptivas ya utilizadas que determinan partido, categoría y fase. Validar la compatibilidad al dar de alta una tarifa si el catálogo admite mantenimiento después de la carga. |

### Baja

| Hallazgo | Evidencia de solo lectura y resultado | Archivo y corrección propuesta |
|---|---|---|
| **B1. Un doble redondeo cambia dos porcentajes de posesión.** | `SELECT partido_id,valor,round(valor) FROM estadistica_partido JOIN seleccion USING(seleccion_id) WHERE estadistica_id=1 AND (partido_id,codigo) IN ((48,'COL'),(92,'ENG'))` → **58,50 → 59** y **31,50 → 32**. Los porcentajes originales son **58,49639…** y **31,49642…**. Redondeados directamente dan **58 %** y **31 %**. | `scraper/scrapear.js`, `esquema/01_esquema.sql` y `esquema/02_funciones.sql`. Conservar precisión suficiente para la posesión y redondear una sola vez al presentar. [Data Hub M48](https://fdh-api.fifa.com/v1/stats/match/151669/teams.json) · [M92](https://fdh-api.fifa.com/v1/stats/match/151697/teams.json) |
| **B2. Una tarjeta puede quedar sin terminación.** | `SELECT count(*) FROM transaccion JOIN metodo_pago USING(metodo_pago_id) WHERE nombre IN ('Visa','Mastercard') AND terminacion IS NULL` → **0**. `validar_transaccion` prohíbe una terminación en otros métodos, pero acepta `NULL` en Visa y Mastercard. | `esquema/03_venta.sql`, `validar_transaccion`. Exigir que pertenecer a esos dos métodos sea equivalente a tener terminación. |
| **B3. La ficha de los partidos decididos en penales omite el ganador.** | `SELECT valor FROM ficha_partido(96) WHERE dato='Resultado'` → `Suiza 0 - 0 Colombia (penales)`. La cronología da **4–3**. Ocurre en las **cuatro** tandas. Las otras fueron Alemania–Paraguay **3–4**, Países Bajos–Marruecos **2–3** y Australia–Egipto **2–4**. | `esquema/02_funciones.sql`, `ficha_partido`. Mostrar el resultado de la tanda junto al marcador del encuentro, calculándolo a partir de `periodo='tanda_penales'`. |
| **B4. La clasificación coincide hoy, pero el desempate está incompleto.** | `SELECT pg_get_functiondef('clasificacion_grupo(character)'::regprocedure)` muestra `pts, dg, gf, pcd, equipo` como orden de desempate. FIFA 2026 considera primero los enfrentamientos entre los equipos empatados. Contrasté las **48 selecciones** con la clasificación oficial y encontré **0 diferencias** de puesto, puntos, diferencia, goles a favor o conducta en este torneo. | `esquema/02_funciones.sql`, `clasificacion_grupo`. Incorporar los criterios oficiales si la función debe resolver otros resultados posibles. También se puede indicar que la ordenación simplificada coincide con esta edición ya terminada. [Clasificación oficial](https://api.fifa.com/api/v3/calendar/17/285023/289273/standing?language=es&count=100) · [Criterios FIFA 2026](https://www.fifa.com/es/tournaments/mens/worldcup/canadamexicousa2026/articles/grupos-como-funcionan-clasificacion-criterios-desempate) |
| **B5. Subsisten dos detalles de presentación del torneo.** | `SELECT nombre FROM ciudad_sede JOIN estadio USING(ciudad_sede_id) WHERE estadio_id=16`, calificando `ciudad_sede.nombre`, devuelve **Nueva Jersey**. El municipio **East Rutherford** es correcto. `SELECT cronologia_id FROM cronologia JOIN evento USING(evento_id) WHERE partido_id=85 AND nombre='Final de partido'` → **7716 y 7717**. El scraper ya toma el primer cierre para `hora_termino`. | `scraper/scrapear.js` y `esquema/02_funciones.sql`. Distinguir la sede organizadora **Nueva York/Nueva Jersey** del domicilio físico. Presentar un cierre canónico en la cronología de M85 y conservar la procedencia de los dos eventos. [Sedes FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/28784010437021-2-What-are-the-official-addresses-stadium-capacities-and-maps-of-the-FIFA-World-Cup-2026-stadiums) |
| **B6. Parte de la documentación sigue llamando compradores a todas las cuentas.** | `SELECT count(DISTINCT cuenta_id) FROM orden WHERE estado='pagada'` → **1.162.624 compradores**. Hay **4.256.968 cuentas registradas**, **1.213.039** con alguna orden o movimiento y **3.043.929** sin esas actividades. | `documentacion/BASE_DE_DATOS.md`, `scraper/fuentes/cuentas.json` y descripciones del README. Usar «cuentas registradas» para el universo y «compradores» para las cuentas con orden pagada. El cuadro principal del README ya dice «Cuentas». |
| **B7. Persisten 31 FK sin índice completo que empiece por la columna hija.** | El cruce de `pg_constraint` con `pg_index`, exigiendo `indisvalid`, `indpred IS NULL` e `indkey[0]=conkey[1]`, devuelve **31 de 50 FK**. Entre ellas siguen `orden(cuenta_id)`, `detalle_orden(catalogo_precio_id)` y `cronologia(partido_id)`. | `esquema/03_venta.sql`. Priorizar con planes de ejecución el historial por cuenta, la búsqueda de usos de una tarifa y la cronología por partido. Es una observación de rendimiento. |
| **B8. La guía de dump da demasiada confianza a una restauración en PostgreSQL 16 o 17.** | `SHOW server_version` → **18.6**. El archivo también declara origen **18.6**. Su SQL incluye `SET transaction_timeout = 0`. `psql --version`, tal como aparece en la guía, identifica el cliente. Un servidor de versión mayor anterior puede rechazar instrucciones del archivo. | `documentacion/DUMP_Y_RESTAURAR.md`. Verificar el servidor con `SHOW server_version`, indicar 18 como destino probado y usar `pg_restore --exit-on-error` y `psql -v ON_ERROR_STOP=1` para distinguir una restauración completa de una parcial. [Compatibilidad documentada por PostgreSQL](https://www.postgresql.org/docs/18/app-pgdump.html) |

## Estadísticas y contraste con FIFA

Consulté las fichas españolas de **M1 México–Sudáfrica** y **M3 Canadá–Bosnia y Herzegovina**. La página carga las estadísticas con JavaScript y el navegador integrado no estuvo disponible para inspeccionar la pestaña renderizada. Contrasté las dos salidas completas de `estadisticas_partido` con los JSON oficiales obtenidos en línea y comprobé los indicadores principales contra los informes pospartido publicados por FIFA.

**Coincidieron los 83 valores numéricos de cada partido**: 41 filas con valor para ambas selecciones y una fila de balón en disputa. La tabla muestra una selección que permite repetir el contraste.

| Indicador | M1 México / Sudáfrica | M3 Canadá / Bosnia y Herzegovina |
|---|---:|---:|
| Goles | 2 / 0 | 1 / 1 |
| Posesión local / en disputa / visitante | 57 % / 7 % / 36 % | 53 % / 17 % / 30 % |
| Remates | 16 / 3 | 13 / 8 |
| A puerta | 4 / 2 | 4 / 3 |
| Dentro / fuera del área, por selección | 9 + 7 / 1 + 2 | 10 + 3 / 5 + 3 |
| Pases | 547 / 351 | 412 / 279 |
| Pases completados | 495 / 290 | 316 / 186 |
| Asistencias | 2 / 0 | 1 / 1 |
| Amarillas | 1 / 2 | 2 / 3 |

Fuentes de M1. [Ficha del partido](https://www.fifa.com/es/match-centre/match/17/285023/289273/400021443) · [Data Hub](https://fdh-api.fifa.com/v1/stats/match/151600/teams.json) · [Informe pospartido FIFA](https://www.fifatrainingcentre.com/media/native/tournaments/fifa-world-cup/2026/PMSR-M01%20MEX%20V%20RSA.pdf)

Fuentes de M3. [Ficha del partido](https://www.fifa.com/es/match-centre/match/17/285023/289273/400021449) · [Data Hub](https://fdh-api.fifa.com/v1/stats/match/151614/teams.json) · [Informe pospartido FIFA](https://www.fifatrainingcentre.com/media/native/tournaments/fifa-world-cup/2026/PMSR-M03-CAN-V-BIH-V2.pdf)

Amplié el contraste a los **104 partidos** con la caché del Data Hub y volví a consultar en línea los seis partidos con diferencias. Aparecieron las **cinco cifras** de M2 y los **dos redondeos** de B1. En M16, `estadistica_partido` contiene **30 filas** frente a las 64 habituales. Faltan 17 indicadores de seguimiento por selección y la función devuelve **25 filas de presentación**. La ausencia se conserva sin convertirla en cero.

Esta consulta reproduce la redundancia de las líneas de pase:

```sql
WITH lineas AS (
    SELECT partido_id, seleccion_id,
           max(valor) FILTER (WHERE estadistica_id = 14) AS total,
           sum(valor) FILTER (WHERE estadistica_id IN (15, 16, 17)) AS partes,
           count(*) FILTER (WHERE estadistica_id IN (15, 16, 17)) AS componentes
    FROM estadistica_partido
    GROUP BY partido_id, seleccion_id
)
SELECT componentes, count(*) AS equipos_partido,
       count(*) FILTER (WHERE total = partes) AS coincidencias,
       max(abs(total - partes)) AS diferencia_maxima
FROM lineas
GROUP BY componentes
ORDER BY componentes;
```

| Componentes presentes | Equipos-partido | Coincidencias | Diferencia máxima |
|---:|---:|---:|---:|
| 0 | 2 | 0 | `NULL` |
| 3 | 206 | 206 | 0,00 |

Para los **206 equipos-partido con medición completa**, también contrasté los 32 indicadores con los del rival y con conteos por evento y selección. La única dependencia lineal adicional que encontré entre los indicadores almacenados fue la familia **total/detrás/en medio/delante**. Hay evidencia concreta para conservar `Remates`: contar el evento homónimo da Austria M20 **11 frente a 10 oficiales**, Ghana M21 **8 frente a 7**, Japón M36 **11 frente a 10** y Senegal M62 **28 frente a 27**.

## Paquetes de equipo y Follow My Team

Probé el cuerpo de la función instalada mediante consultas que sustituyen únicamente su entrada de detalles comprados por cantidades de prueba. Esto permite examinar órdenes hipotéticas sin insertarlas. La función recupera las plazas de cada selección usando tres encuentros de su grupo y después verifica todos los partidos del catálogo, incluidos los dieciseisavos aplicables a `Follow My Team`.

| Entrada de prueba | Resultado |
|---|---|
| Boleto de equipo de México y de Sudáfrica, con dos plazas en M1 | Acepta |
| La misma compra con una sola plaza en M1 | Rechaza |
| Dos paquetes de México y uno de Sudáfrica | Acepta |
| Una plaza aislada en M1 | Rechaza |
| Follow My Team de Alemania y Ecuador, incluido su encuentro común | Acepta |
| Los mismos paquetes con una plaza menos en su encuentro común | Rechaza |
| Follow My Team siguiendo a México, anfitrión | Rechaza |
| Follow My Team de Alemania omitiendo su eliminatoria | Rechaza |

Verifiqué además las órdenes pagadas con una consulta independiente que agrupó por **orden, tipo, categoría y fase**, construyó la lista esperada de partidos y contrastó las cantidades. Pasaron **51.902** grupos de Boleto de equipo, **21.549** de Boleto de estadio, **7.131** de Follow My Team y **6.138** de Venue Series. En total, **86.720 grupos y 0 discrepancias**. La exclusión de anfitriones se aplica correctamente a la selección seguida. Un rival suyo sí puede incluir ese encuentro en su paquete.

## Script de examen y restauración

**`esquema/04_quitar_funciones.sql` deja las 11 funciones necesarias y los 9 triggers en esta versión final.** Resolví con `to_regprocedure` las **22 firmas** que elimina el archivo. Existen las 22: **7 procedimientos y 15 funciones**. De las 33 rutinas de `public` quedan las **9 funciones de trigger**, `paquete_completo(integer)` y `dueno_boleto(integer)`. `validar_transaccion` usa la primera auxiliar y `validar_movimiento` usa la segunda.

**El dump existente se puede leer y descomprimir completo.** Revisé `C:\Users\jorge\Mundial\mundial_venta.dump`, de **371.559.183 bytes**, creado el 10/12/2026 a la 01:59. `pg_restore --exit-on-error -f NUL` terminó con código **0**. También conté las filas de cada bloque `COPY` y las comparé con `count(*)` en la base local.

| Comprobación | Resultado |
|---|---:|
| Tablas con datos en el archivo | 38 |
| Filas leídas del dump | 25.947.412 |
| Tablas con diferencias de conteo | 0 |
| Estados de secuencia en el dump | 31 |
| Secuencias locales cotejadas con `max(id)` e `is_called` | 31 correctas |
| Triggers de usuario en el archivo y en la base | 9 / 9 |

La guía es coherente para el recorrido probado en **PostgreSQL 18**. Para repetir sus comandos literalmente, el dump y los dos SQL deben copiarse **juntos al directorio desde donde se ejecutan los pasos 7 y 8**. Si se conservan las subcarpetas, las rutas son `esquema/04_quitar_funciones.sql` y `consultas/vender_boleto.sql`. Para la venta de ejemplo confirmé cuenta 1 adulta, tarifa existente, dos asientos de sobra y ausencia de colisión para el próximo número de operación. La restauración y la venta efectivamente ejecutadas constan en la guía como prueba anterior. Esta auditoría verificó el archivo, los conteos y las precondiciones en solo lectura.

## Comprobaciones que quedaron bien

- **Domicilios y apellidos.** Ciudad de México tiene CP **04650**, Guadalajara **Circuito JVC 2800, El Bajío, 45014**, y Houston **1 NRG Parkway, 77054**. Los jugadores del partido en M5 y M70 figuran como **John | McGinn** y **Giovani | Lo Celso**. [Domicilios oficiales FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/28784010437021-2-What-are-the-official-addresses-stadium-capacities-and-maps-of-the-FIFA-World-Cup-2026-stadiums)
- **Formatos de teléfono y CP.** Encontré **0** incumplimientos del formato revisado en **100.340** móviles brasileños, **10.369** números geográficos italianos y **42.104** teléfonos japoneses. Los **85.648** CPA argentinos y los **20.782** CP paraguayos cumplen longitud y patrón. La correspondencia postal con el domicilio queda descrita en M3. Persisten **11.967 teléfonos compartidos por 24.053 cuentas**, máximo cuatro por número. El esquema identifica la cuenta por `cuenta_id` y permite teléfonos familiares compartidos.
- **Visa y cierre de fase.** En el cruce de transacciones con sus detalles obtuve **0 pagos fuera de fase**, **0 pagos con otro método en la preventa Visa** y **0 órdenes asociadas a una transacción abiertas fuera de plazo o después del inicio**. Hay **364.983 aprobaciones Visa en otras fases**, permitidas por la regla vigente.
- **Importes, asientos y boletos.** Encontré **0 órdenes mixtas** en el cruce de detalles, **0 diferencias entre monto y suma de la orden**, **0 detalles pagados sin boleto** y **0 boletos ligados a otra orden** en ese contraste. El precio congelado conserva el importe histórico cuando cambia la tarifa. El estado del asiento se actualiza al reservar, pagar o liberar.
- **Capacidad y demanda.** Los **6.828.969 asientos** reproducen la capacidad FIFA en los **104 partidos**. Las **1.230 combinaciones partido–categoría** están dentro del intervalo de venta de **80 % a 90 %**. Quedan **0 asientos reservados** y M104 tiene la mayor proporción ocupada.
- **Totales de venta.** **1.469.119 órdenes**: 1.395.312 pagadas, 44.320 expiradas y 29.487 canceladas. **6.028.257 detalles**, **1.557.190 transacciones**, **161.878 rechazos**, **5.724.550 boletos**, **11 movimientos** y **4.450.254.590 USD aprobados**. Coinciden con el README.
- **Torneo, nulos y datos derivados.** Coinciden **48 selecciones**, **16 estadios**, **1.248 jugadores**, **511 integrantes del cuerpo técnico**, **9.787 eventos**, **5.323 alineaciones** y **832 designaciones arbitrales**. Los 104 partidos tienen local, visitante, definición y hora de término. Hay **32 indicadores y 6.622 valores almacenados**. Asistencias, amarillas, goles fuera del área y remates fuera del área ya se calculan en `valores_partido`. La tanda queda fuera del marcador de juego y los autogoles del rival quedan fuera del cálculo de goles propios desde fuera del área.
- **Limpieza de esquema.** El `DROP` inicial de `esquema/01_esquema.sql` ya se limita a las **38 tablas y 9 enumeraciones vigentes**. El hallazgo anterior sobre los nombres históricos quedó corregido.