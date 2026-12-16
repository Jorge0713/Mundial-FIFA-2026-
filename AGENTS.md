# Base de datos Mundial FIFA 2026 (PostgreSQL)

Proyecto escolar terminado. El usuario diseña el modelo; Claude genera el SQL y los datos. Modelo: página "Relacional Versión B" de Mundial.drawio (carpeta padre). Rama de trabajo: main.

## Archivos
- esquema/01_esquema.sql: DROP, enums, CREATE TABLE sin constraints y al final ALTER TABLE con PK, UNIQUE, FK y CHECK (en ese orden).
- esquema/02_funciones.sql: funciones de consulta del torneo (ficha_partido, cronologia_partido, alineacion_partido, estadisticas_partido, power_ranking_partido, power_ranking_guardametas_partido, clasificacion_grupo, power_ranking_torneo, power_ranking_guardametas_torneo, estadisticas_equipo_torneo; auxiliares nombre_fifa, minuto_evento, goles_seleccion, valores_partido). Explicadas en datos_semilla/documentacion/FUNCIONES.md.
- esquema/03_venta.sql: procedimientos, triggers e índices ix_ de la venta.
- datos_semilla/00_cargar_todo.sql + partidos/ y venta/: seeds generados por scraper/scrapear.js. Nunca se editan a mano: se cambia el scraper y se corre `node scraper/scrapear.js` (se relanza con 8 GB de heap; ~3 min).
- scraper/: scrapear.js, asientos.js, cuentas.js, precios.js, venta.js y fuentes/*.json (datos que la API no trae, con fuente y fecha). scraper/.cache es la caché de la API (ignorada por git, no borrar).
- pruebas/validaciones.sql: 99 reglas de congruencia, todas deben dar 0 (~8 min). pruebas/casos_venta.md: los 36 casos explícitos.
- consultas/, Manual_consultas_Mundial.md (consultas de examen), PRECIOS.md, CARGAR_BD_LOCAL.md, documentacion/BASE_DE_DATOS.md (tablas y diccionario).
- No van a git: las auditorías (AUDITORIA*.md), esquema/Funciones_Para_Estudiar.sql y Funciones.docx (estudio del usuario).

## Torneo (datos reales)
- Fuentes: API de la FIFA (api.fifa.com/api/v3, competición 17, temporada 285023) y FIFA Data Hub (fdh-api.fifa.com: estadísticas y power rankings por IdIFES).
- pais (los 211 miembros de la FIFA, fuentes/miembros_fifa.json), confederacion, grupo, ronda (solo nombre), seleccion (grupo, confederación), anfitrion, ciudad_sede, estadio (capacidad y capacidad_fifa).
- personal_seleccion con subtipos jugador (posicion, dorsal) y cuerpo_tecnico (pais = nacionalidad, cargo; todo el staff).
- partido M1–M104: fecha, hora_inicio, hora_termino, definicion, estadio, ronda, local y visitante (nulos si no se conocen). UNIQUE (estadio_id, fecha). Es también el partido que se vende.
- formacion + formacion_partido; estadistica + estadistica_partido (39 del Data Hub que no salen de la cronología, incluidas las 7 de las pestañas Distribución, Defensa, Disciplina y Portería de Estadísticas del Equipo; asistencias, amarillas y goles y remates fuera del área se calculan).
- evento + cronologia (jugadas, cambios, tarjetas y premios del torneo como eventos). Goles, autogoles, rojas, córners, etc. se calculan de la cronología; no se guardan. Una doble amarilla son dos eventos seguidos, Segunda tarjeta amarilla y Tarjeta roja (la FIFA manda uno y el scraper agrega la roja): las rojas se cuentan solo con Tarjeta roja (16 en el torneo).
- alineacion (titular, capitán, ataque, creatividad, defensa; arqueros: defensa_porteria, con_posesion; 0 cuando no hay dato, sin nulos).
- rol, arbitro, arbitraje (8 oficiales por partido).
- El power ranking del torneo no se guarda: la función promedia los partidos (mínimo 2).

## Venta (simulada)
- categoria (Cat 1–4, Cat 1–3 Delantera, y 5 de hospitalidad con categoria.hospitalidad) + amenidad + categoria_amenidad; fase_venta (Visa, anticipado, aleatorio, última hora, Hospitalidad).
- bloque_categoria (partido, categoría, bloque, ingreso) → asiento (fila, número, estado disponible/reservado/ocupado, accesible). Todos los asientos de cada estadio por partido (capacidad_fifa exacta, 6.8 M).
- tipo_boleto: solo los 6 tipos base (Individual, Boleto de estadio, Boleto de equipo; hospitalidad: Single Match, Venue Series, Follow My Team). Nunca un tipo por sede o selección.
- detalle_catalogo (tipo_boleto, partido) UNIQUE → catalogo_precio (detalle_catalogo, categoria, fase_venta, precio_base) UNIQUE. Un paquete no tiene id: son las filas de su tipo que comparten estadio o selección (Follow My Team sin anfitriones).
- cuenta (4,256,968 de 62 países, generadas con semilla; contrasena en texto plano por decisión del usuario; genero con las 4 opciones del registro de la FIFA, sale del nombre salvo 1 % otro y 3 % prefiero no decirlo) → orden (fecha_hora, folio FWC26-, estado pendiente/pagada/expirada/cancelada) → detalle_orden (catalogo_precio, asiento, precio congelado = precio_base al comprar; una fila por asiento) → transaccion (metodo_pago, monto = total, estado, numero_operacion 12 dígitos) → boleto (asiento UNIQUE, transaccion, folio BOL26-) → movimiento (transferencia o reventa).
- Procedimientos: comprar, pagar (la aprobada emite boletos y revisa paquete_completo), liberar_orden, transferir, revender, responder_movimiento, dueno_boleto. Triggers solo en 03_venta.sql.
- Los triggers llenan lo que venga nulo: folio de orden y boleto, asiento (el primero disponible del partido y la categoría del catalogo_precio) y precio del detalle, y monto, numero_operacion, fecha_hora y estado de la transacción. Una transacción aprobada pone la orden en pagada (tg_transaccion_orden). Los boletos los inserta el usuario (decisión suya: no emitirlos con trigger).
- Reglas: orden de un solo lado (normal u hospitalidad), Boleto de equipo de una sola selección por cuenta y, antes del sorteo final (fases Visa y anticipado), sin Boleto de estadio ni individuales de grupos en la misma cuenta (FIFA), un partido por día por cuenta en boletos normales (FIFA; la hospitalidad no cuenta), máximo 10 asientos por orden (en los datos generados), hospitalidad sin movimiento, reventa a lo más al precio original si revende un residente de México o el partido es en Toronto (FIFA), en la preventa Visa solo se paga con Visa (en las demás fases Visa es un método más), pago dentro de la fase y antes del partido, cuenta mayor de edad, compra antes del partido. Cada categoría de cada partido vende entre 80 % y 90 % según demanda (la final es la más vendida).
- Carga: los 36 casos explícitos pasan por los procedimientos (38_genera_venta.sql); el relleno masivo (39_genera_venta_masiva.sql) va sin triggers ni índices y se valida al recrearlos.
- Resultado: 1,530,274 órdenes (1,453,481 pagadas), 6,028,542 detalles, 1,622,197 transacciones, 5,724,550 boletos, 11 movimientos, base de 4.5 GB.
- Descartado (no proponer otra vez): límite de 4/40 boletos, hogar, Match Series, moneda, zona horaria, registro de ingreso, cruce de eliminatoria, Premio Fair Play.

## Convenciones del SQL
- Ids serial; los seeds insertan el id y luego setval. Subtipos con la llave del supertipo.
- Español, snake_case, singular. Constraints pk_, uq_, fk_, ck_; índices ix_ solo en 03_venta.sql.
- Sin comentarios en ningún script SQL.

## Examen (09/12/2026)
- Le pedirán escribir la función o procedimiento para vender un boleto de cualquier tipo. Los triggers de 03_venta.sql se quedan para validar la venta; lo que se quita son las funciones (decisión del profe).
- Los triggers necesitan sus funciones de trigger (validar_<tabla>, actualizar_asientos_orden, reservar_asiento_detalle, pagar_orden_transaccion) y además paquete_completo (lo llama validar_transaccion) y dueno_boleto (lo llama validar_movimiento): esas no se pueden borrar sin romper los triggers. esquema/04_quitar_funciones.sql (se corre a mano después de cargar, no va en 00_cargar_todo.sql) borra los procedimientos de venta y las funciones de 02_funciones.sql y deja los 10 triggers con sus 12 funciones.
- Consultas de examen: SQL simple, sin FILTER, DENSE_RANK como única función de ventana, CTE en vez de subconsultas anidadas. Manual: Manual_consultas_Mundial.md.

## Forma de trabajar
- Commits con el usuario de git del usuario, sin Co-Authored-By ni ninguna línea de Claude, sin firmar. Commit y push solo cuando lo pida. A GitHub solo sube lo que el usuario diga (09/12/2026: README.md y documentacion/; lo demás pendiente se queda local).
- No editar Mundial.drawio, los .docx ni los .xlsx sin orden explícita; revisar antes si están abiertos.
- Probar SQL en la base local mundial_venta (solo lectura para consultas) o en un PostgreSQL temporal en el puerto 55432.
