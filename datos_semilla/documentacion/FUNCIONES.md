# Guía de verificación de funciones SQL contra FIFA Match Centre

Esta guía sirve para que el equipo revise manualmente que los datos cargados en la base coinciden con la página oficial de la FIFA (`https://www.fifa.com/es/match-centre`, Copa Mundial de la FIFA 2026).

## Carga inicial y referencia de partidos

Para crear el esquema, insertar todos los datos semilla y cargar las funciones de consulta desde la raíz del repositorio, ejecuta:

```bash
psql -f datos_semilla/00_cargar_todo.sql
```

Al final de `datos_semilla/00_cargar_todo.sql` se ejecuta `esquema/02_funciones.sql`, donde viven todas las funciones documentadas aquí.

**Nota para el examen:** `esquema/04_quitar_funciones.sql` borra las 15 funciones de `esquema/02_funciones.sql` y los procedimientos de `esquema/03_venta.sql`, para que se escriban de nuevo en el examen. Al final muestra lo que queda en la base. Para recuperar las funciones, corre otra vez `esquema/02_funciones.sql`.

- **Identificador de partido (`p_partido_id`)**: corresponde al número oficial de partido de la FIFA (`M1` a `M104`), es decir, un entero del `1` al `104` (por ejemplo, `1` es `M1`: México vs. Sudáfrica).

---

## 1. `ficha_partido(p_partido_id)`

### Para qué sirve
Devuelve la ficha técnica del partido: grupo o ronda, número de partido, fecha y hora, marcador final (con prórroga o penales si aplica), competición, estadio, ciudad y el equipo arbitral completo (una fila por árbitro, con su rol en `dato`).

### Cómo llamarla

```sql
SELECT * FROM ficha_partido(1);
```

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `dato` | `text` | Etiqueta del campo o rol arbitral. |
| `valor` | `text` | Valor correspondiente o nombre del árbitro en formato FIFA. |

### De dónde sale cada dato
- **Partido, Fecha y hora, Lugar, Ciudad**: de `partido` (`partido_id`, `fecha`, `hora_inicio`, `definicion`), `ronda`, `grupo` (solo si la ronda es `Fase de grupos`), `estadio.nombre_fifa` y `ciudad_sede.nombre`.
- **Resultado**: nombres de `seleccion` (`local_id`, `visitante_id`), marcador calculado con `goles_seleccion` y sufijo `(prórroga)` o `(penales)` según `partido.definicion`.
- **Competición**: texto fijo `'Copa Mundial de la FIFA 2026'`.
- **Árbitros**: de `arbitraje`, `arbitro` y `rol`, formateados con `nombre_fifa`.

### Ejemplo (partido 1)

```text
               dato               |            valor
----------------------------------+------------------------------
 Partido                          | Grupo A • Partido n.º 1
 Fecha y hora                     | 13:00 • 11/06/2026
 Resultado                        | México 2 - 0 Sudáfrica
 Competición                      | Copa Mundial de la FIFA 2026
 Lugar                            | Estadio Ciudad de México
 Ciudad                           | Ciudad de México
 Árbitro                          | Wilton SAMPAIO
 Primer árbitro asistente         | Bruno PIRES
 Segundo árbitro asistente        | Bruno BOSCHILIA
 Cuarto árbitro                   | Juan Gabriel BENÍTEZ
 Árbitro asistente de video (VAR) | Nicolás Gallo BARRAGÁN
 Árbitro de reserva               | Eduardo CARDOZO
 Asistente del VAR                | Juan LARA
 Asistente de apoyo               | Jerome BRISARD
```

### Qué revisar
- Que el grupo o ronda, número de partido, hora, fecha, marcador, estadio y ciudad coincidan con el encabezado y la ficha inferior de la página del partido.
- Que los nombres y roles del cuerpo arbitral coincidan. Ten en cuenta que la fila `Espectadores` de la página no aparece porque la tabla `partido` no guarda asistencia, y algunos árbitros pueden diferir en mayúsculas del apellido (ver [Diferencias conocidas](#diferencias-conocidas-con-la-página-de-la-fifa)).

---

## 2. `cronologia_partido(p_partido_id)`

### Para qué sirve
Muestra la cronología de eventos del partido en orden cronológico inverso (del evento más reciente al más antiguo), equivalente a la pestaña **Cobertura en directo**.

### Cómo llamarla

```sql
SELECT * FROM cronologia_partido(1);
```

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `minuto` | `text` | Minuto y tiempo agregado formateados con `minuto_evento` (vacío en eventos sin minuto, como `Jugador del partido`). |
| `evento` | `varchar` | Tipo de evento (`evento.nombre`). |
| `detalle` | `text` | Jugador involucrado; en sustituciones muestra `<entra> entra por <sale>`. |
| `seleccion` | `varchar` | Selección asociada al jugador (`entra_id`). |

### De dónde sale cada dato
De `cronologia`, `evento`, `personal_seleccion` (`entra_id` y `sale_id`) y `seleccion`, ordenando por `cronologia.cronologia_id DESC`. Los nombres usan `nombre_fifa`.

### Ejemplo (partido 1)

```text
 minuto |       evento        |      detalle      | seleccion
--------+---------------------+-------------------+-----------
        | Jugador del partido | Julian QUINONES   | México
 98'    | Final de partido    |                   |
 90'+8' | Fin de periodo      |                   |
 90'+7' | Falta               | Jesus GALLARDO    | México
 90'+2' | Tarjeta roja        | Cesar MONTES      | México
 90'    | Falta               | Mbekezeli MBOKAZI | Sudáfrica
 89'    | Falta               | Armando GONZALEZ  | México
 84'    | Tarjeta roja        | Themba ZWANE      | Sudáfrica
```

### Qué revisar
- Que los minutos (incluidos minutos añadidos como `90'+2'`), tipo de evento, jugador y selección coincidan con la pestaña **COBERTURA EN DIRECTO**.
- En sustituciones, confirmar que el jugador que entra y el que sale están en el orden correcto (`X entra por Y`).

---

## 3. `alineacion_partido(p_partido_id, p_titulares)`

### Para qué sirve
Lista la formación y los jugadores de ambos equipos (primero el local y luego el visitante), indicando si son titulares o suplentes, su línea, dorsal, capitanía, tarjetas y sustituciones.

### Cómo llamarla

```sql
-- Titulares (valor por defecto: true)
SELECT * FROM alineacion_partido(1);

-- Suplentes
SELECT * FROM alineacion_partido(1, false);
```

| Parámetro | Tipo | Por defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `p_partido_id` | `integer` | — | Número de partido (`1` a `104`). |
| `p_titulares` | `boolean` | `true` | `true` para titulares, `false` para suplentes. |

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `seleccion` | `varchar` | Nombre de la selección. |
| `formacion` | `varchar` | Esquema táctico (`formacion.nombre`, por ejemplo `4-1-2-3`). |
| `linea` | `text` | `Guardameta`, `Defensa`, `Centrocampista` o `Delantero`. |
| `dorsal` | `smallint` | Número de camiseta (`jugador.dorsal`). |
| `jugador` | `text` | Nombre en formato FIFA (`nombre_fifa`). |
| `capitan` | `boolean` | `t` si fue capitán en el partido, `f` en caso contrario. |
| `tarjetas` | `text` | Tarjetas recibidas en el partido con su minuto, separadas por coma. |
| `cambio` | `text` | Sustituciones del jugador (`Sale ...` o `Entra ...` con el minuto). |

### De dónde sale cada dato
- **Jugadores, titularidad y capitanía**: de `alineacion`, `personal_seleccion`, `jugador` y `seleccion`.
- **Formación**: de `formacion_partido` y `formacion`.
- **Línea**: mapeo desde `jugador.posicion` (`arquero` → `Guardameta`, `defensor` → `Defensa`, `mediocampista` → `Centrocampista`, `delantero` → `Delantero`).
- **Tarjetas y cambios**: subconsultas sobre `cronologia` y `evento` para ese partido y jugador.

### Ejemplo (partido 1, titulares)

```text
 seleccion | formacion |     linea      | dorsal |     jugador      | capitan |       tarjetas       |              cambio
-----------+-----------+----------------+--------+------------------+---------+----------------------+----------------------------------
 México    | 4-1-2-3   | Guardameta     |      1 | Raul RANGEL      | f       |                      |
 México    | 4-1-2-3   | Defensa        |      3 | Cesar MONTES     | t       | Tarjeta roja 90'+2'  |
 México    | 4-1-2-3   | Defensa        |      5 | Johan VASQUEZ    | f       |                      |
 México    | 4-1-2-3   | Defensa        |     15 | Israel REYES     | f       |                      |
 México    | 4-1-2-3   | Defensa        |     23 | Jesus GALLARDO   | f       |                      |
 México    | 4-1-2-3   | Centrocampista |      6 | Erik LIRA        | f       |                      | Sale 76', entra Edson ALVAREZ
 México    | 4-1-2-3   | Centrocampista |      8 | Alvaro FIDALGO   | f       |                      | Sale 66', entra Gilberto MORA
 México    | 4-1-2-3   | Centrocampista |     26 | Brian GUTIERREZ  | f       | Tarjeta amarilla 23' | Sale 66', entra Luis CHAVEZ
 México    | 4-1-2-3   | Delantero      |      9 | Raul JIMENEZ     | f       |                      | Sale 76', entra Armando GONZALEZ
 México    | 4-1-2-3   | Delantero      |     16 | Julian QUINONES  | f       |                      | Sale 79', entra Alexis VEGA
 México    | 4-1-2-3   | Delantero      |     25 | Roberto ALVARADO | f       |                      |
 Sudáfrica | 5-3-2     | Guardameta     |      1 | Ronwen WILLIAMS  | t       |                      |
```

### Qué revisar
- En la pestaña **ALINEACIÓN**, revisar la formación de cada selección, los 11 titulares, los suplentes (con `p_titulares = false`), el dorsal, el distintivo de capitán (`C`), las tarjetas y los minutos de entrada/salida.
- Si un jugador aparece en otra línea (por ejemplo, listado como `Centrocampista` en vez de `Defensa`), verificar su posición registrada en la convocatoria (ver [Diferencias conocidas](#diferencias-conocidas-con-la-página-de-la-fifa)).

---

## 4. `estadisticas_partido(p_partido_id)`

### Para qué sirve
Devuelve la tabla comparativa de estadísticas entre el equipo local y el visitante, organizada en las mismas secciones y etiquetas de la pestaña **Estadísticas** del partido.

### Cómo llamarla

```sql
SELECT * FROM estadisticas_partido(1);
```

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `seccion` | `text` | Bloque de la página (`Ataque`, `Gol`, `Remates a puerta`, `Internadas en el último tercio`, `Líneas de pase`, `Ruptura de líneas`, `Disciplina`, `Distribución`, `Jugadas a balón parado`, `Defensa`). |
| `estadistica` | `text` | Etiqueta de la métrica tal como aparece en la página. |
| `local` | `varchar` | Nombre de la selección local (vacío en `En disputa`). |
| `valor_local` | `text` | Valor de la selección local (o el porcentaje `En disputa`). |
| `visitante` | `varchar` | Nombre de la selección visitante (vacío en `En disputa`). |
| `valor_visitante` | `text` | Valor de la selección visitante (vacío en `En disputa`). |

### De dónde sale cada dato
Combina `partido` (`local_id`, `visitante_id`) con `valores_partido(p_partido_id)`:
- **Calculadas desde `cronologia`** (sin contar la tanda de penales): `Goles` (`Total` en `Gol`), `Encajados`, `Autogoles`, `Penales marcados` (`Penaltis marcados`), `Tarjetas rojas`, `Fueras de juego`, `Saques de esquina`, `Asistencias` y `Tarjetas amarillas` (de jugadores).
- **Calculadas de otra estadística**: `Fuera del área penal` en `Gol` = goles de sus jugadores − `Goles dentro del área`; `Fuera del área penal` en `Remates a puerta` = `Remates` − `Remates dentro del área`.
- **Calculada a partir de `Posesión`**: `En disputa` = `100 - local - visitante`.
- **Leídas de `estadistica_partido`**: el resto de las métricas mostradas (posibilidad de hasta 42 filas en total; solo se muestran las filas donde al menos un equipo tiene valor no nulo).

### Ejemplo (partido 1, primeras 12 filas)

```text
     seccion      |      estadistica      |  local  | valor_local | visitante | valor_visitante
------------------+-----------------------+---------+-------------+-----------+-----------------
 Ataque           | Posesión del balón    | México  | 57%         | Sudáfrica | 36%
 Ataque           | En disputa            |         | 7%          |           |
 Gol              | Total                 | México  | 2           | Sudáfrica | 0
 Gol              | Encajados             | México  | 0           | Sudáfrica | 2
 Gol              | Dentro del área penal | México  | 2           | Sudáfrica | 0
 Gol              | Fuera del área penal  | México  | 0           | Sudáfrica | 0
 Gol              | Asistencias           | México  | 2           | Sudáfrica | 0
 Remates a puerta | Total                 | México  | 16          | Sudáfrica | 3
 Remates a puerta | A puerta              | México  | 4           | Sudáfrica | 2
 Remates a puerta | Fallidos              | México  | 8           | Sudáfrica | 1
 Remates a puerta | Dentro del área penal | México  | 9           | Sudáfrica | 1
 Remates a puerta | Fuera del área penal  | México  | 7           | Sudáfrica | 2
```

### Qué revisar
- Comparar cada sección de la pestaña **ESTADÍSTICAS** de la FIFA con las filas devueltas.
- Prestar atención a `En disputa` (en `M1` sale `7%` y la página muestra `8%`; ver Diferencias conocidas), a tarjetas amarillas/remates/asistencias frente a lo que muestra la cronología y a la ausencia de estadísticas de seguimiento en el partido `M16`.

---

## 5. `power_ranking_partido(p_partido_id)`

### Para qué sirve
Devuelve el ranking de los jugadores de campo en un partido según sus puntuaciones de ataque, creatividad y defensa, ordenado de mayor a menor puntuación de ataque.

### Cómo llamarla

```sql
SELECT * FROM power_ranking_partido(1);
```

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `puesto` | `bigint` | Posición según `rank()` descendente por `ataque`. |
| `jugador` | `text` | Nombre del jugador (`nombre_fifa`). |
| `seleccion` | `varchar` | Selección del jugador. |
| `ataque` | `numeric` | Puntuación en ataque. |
| `creatividad` | `numeric` | Puntuación en creatividad. |
| `defensa` | `numeric` | Puntuación en defensa. |

### De dónde sale cada dato
De `alineacion`, `personal_seleccion`, `jugador` y `seleccion`, filtrando `jugador.posicion <> 'arquero'` y `ataque + creatividad + defensa > 0`.

### Ejemplo (partido 1, primeros 5)

```text
 puesto |     jugador      | seleccion | ataque | creatividad | defensa
--------+------------------+-----------+--------+-------------+---------
      1 | Julian QUINONES  | México    |   9.15 |        7.71 |    4.93
      2 | Raul JIMENEZ     | México    |   7.35 |        5.43 |    5.98
      3 | Aubrey MODIBA    | Sudáfrica |   5.41 |        4.98 |    4.85
      4 | Roberto ALVARADO | México    |   5.23 |        8.87 |    6.49
      5 | Gilberto MORA    | México    |   5.21 |        6.00 |    5.86
```

### Qué revisar
- En la pestaña **POWER RANKINGS** del partido, verificar que el orden por ataque y las tres puntuaciones (`ataque`, `creatividad`, `defensa`) de los jugadores de campo coinciden exactamente con la página.

---

## 6. `power_ranking_guardametas_partido(p_partido_id)`

### Para qué sirve
Devuelve las puntuaciones específicas de los guardametas que participaron en un partido: defensa de la portería y juego con la posesión del balón.

### Cómo llamarla

```sql
SELECT * FROM power_ranking_guardametas_partido(1);
```

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `puesto` | `bigint` | Posición según `rank()` descendente por `defensa_porteria`. |
| `jugador` | `text` | Nombre del guardameta (`nombre_fifa`). |
| `seleccion` | `varchar` | Selección del guardameta. |
| `defensa_porteria` | `numeric` | Puntuación en defensa de la portería. |
| `con_posesion` | `numeric` | Puntuación con la posesión del balón. |

### De dónde sale cada dato
De `alineacion` (`defensa_porteria`, `con_posesion`), `personal_seleccion`, `jugador` (`posicion = 'arquero'`) y `seleccion`, filtrando `defensa_porteria + con_posesion > 0`.

### Ejemplo (partido 1)

```text
 puesto |     jugador     | seleccion | defensa_porteria | con_posesion
--------+-----------------+-----------+------------------+--------------
      1 | Raul RANGEL     | México    |             6.88 |         5.92
      2 | Ronwen WILLIAMS | Sudáfrica |             5.03 |         7.06
```

### Qué revisar
- En la pestaña **POWER RANKINGS** del partido, cambiar a la vista de guardametas y comprobar que `defensa_porteria` y `con_posesion` coinciden con la tabla de la FIFA.

---

## 7. `clasificacion_grupo(p_grupo)`

### Para qué sirve
Calcula la tabla de posiciones de la fase de grupos (un grupo en particular o los 12 grupos si no se pasa parámetro), ordenando por puntos y, en caso de empate, por diferencia de goles, goles a favor y puntos de conducta deportiva.

### Cómo llamarla

```sql
-- Un grupo específico
SELECT * FROM clasificacion_grupo('A');

-- Todos los grupos (valor por defecto: NULL)
SELECT * FROM clasificacion_grupo();
```

| Parámetro | Tipo | Por defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `p_grupo` | `char` | `NULL` | Letra del grupo (`'A'` a `'L'`). Si es `NULL`, devuelve todos los grupos. |

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `grupo` | `char` | Letra del grupo. |
| `puesto` | `bigint` | Posición dentro del grupo (`row_number()`). |
| `equipo` | `varchar` | Nombre de la selección. |
| `pj` | `bigint` | Partidos jugados. |
| `g` | `bigint` | Partidos ganados. |
| `e` | `bigint` | Partidos empatados. |
| `p` | `bigint` | Partidos perdidos. |
| `gf` | `bigint` | Goles a favor. |
| `gc` | `bigint` | Goles en contra. |
| `dg` | `bigint` | Diferencia de goles (`gf - gc`). |
| `pcd` | `bigint` | Puntos de conducta deportiva (tarjetas). |
| `pts` | `bigint` | Puntos totales (`3 * g + e`). |
| `resultados` | `text` | Secuencia cronológica de resultados (`G`, `E`, `P`). |

### De dónde sale cada dato
- **Partidos considerados**: de `partido` donde `ronda.nombre = 'Fase de grupos'` y `hora_termino IS NOT NULL`.
- **Goles (`gf`, `gc`, `dg`) y resultado (`g`, `e`, `p`, `pts`, `resultados`)**: calculados con `goles_seleccion` y ordenados cronológicamente por `fecha` y `hora_inicio`.
- **Puntos de conducta deportiva (`pcd`)**: calculados sobre `cronologia` agrupada por jugador y partido (`Tarjeta amarilla` = `-1`, doble amarilla (`Segunda tarjeta amarilla` con su `Tarjeta roja`) = `-3`, `Tarjeta roja` directa = `-4`, amarilla y roja en el mismo partido = `-5`).
- **Posición (`puesto`)**: ordenada por `pts DESC, dg DESC, gf DESC, pcd DESC, equipo`.
- **Comprobado**: los 12 grupos (48 filas) coinciden con la página de clasificaciones de fifa.com en orden, puntos, goles y PCD. En los 7 empates a puntos (B, C, D, E, G, H y J) el partido directo fue empate o lo ganó el que también tiene mejor diferencia de goles, así que el criterio de enfrentamiento directo daría el mismo orden.

### Ejemplo (grupo A)

```text
 grupo | puesto |       equipo       | pj | g | e | p | gf | gc | dg | pcd | pts | resultados
-------+--------+--------------------+----+---+---+---+----+----+----+-----+-----+------------
 A     |      1 | México             |  3 | 3 | 0 | 0 |  6 |  0 |  6 |  -6 |   9 | G G G
 A     |      2 | Sudáfrica          |  3 | 1 | 1 | 1 |  2 |  3 | -1 | -13 |   4 | P E G
 A     |      3 | República de Corea |  3 | 1 | 0 | 2 |  2 |  3 | -1 |  -4 |   3 | G P P
 A     |      4 | Chequia            |  3 | 0 | 1 | 2 |  2 |  6 | -4 |  -1 |   1 | P E P
```

### Qué revisar
- En la pestaña **CLASIFICACIÓN** de cualquier partido de fase de grupos (o en la sección general de clasificación), verificar que todas las columnas (`PJ`, `G`, `E`, `P`, `GF`, `GC`, `DG`, `PCD`, `PTS` y `RESULTADOS`) coinciden equipo por equipo.

---

## 8. `power_ranking_torneo(p_seleccion)`

### Para qué sirve
Calcula una tabla acumulada de Power Ranking del torneo para jugadores de campo (con al menos 2 partidos puntuados), promediando sus puntuaciones por partido. Permite filtrar por selección conservando el puesto global.

### Cómo llamarla

```sql
-- Todos los jugadores
SELECT * FROM power_ranking_torneo();

-- Filtrado por una selección
SELECT * FROM power_ranking_torneo('México');
```

| Parámetro | Tipo | Por defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `p_seleccion` | `varchar` | `NULL` | Nombre de la selección (por ejemplo `'México'`). Si es `NULL`, lista todas. |

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `puesto` | `bigint` | Posición global según `rank()` descendente por el promedio de `ataque`. |
| `jugador` | `text` | Nombre del jugador (`nombre_fifa`). |
| `seleccion` | `varchar` | Selección del jugador. |
| `partidos` | `bigint` | Cantidad de partidos en los que tuvo puntuación (`>= 2`). |
| `ataque` | `numeric` | Promedio de `ataque` redondeado a 2 decimales. |
| `creatividad` | `numeric` | Promedio de `creatividad` redondeado a 2 decimales. |
| `defensa` | `numeric` | Promedio de `defensa` redondeado a 2 decimales. |

### De dónde sale cada dato
De `alineacion`, `jugador` (`posicion <> 'arquero'`), `personal_seleccion` y `seleccion`, agrupando los partidos donde `ataque + creatividad + defensa > 0` y exigiendo `count(*) >= 2`. El puesto global se calcula antes de aplicar el filtro `p_seleccion`.

### Ejemplos

Global (primeros 5):

```text
 puesto |     jugador     | seleccion | partidos | ataque | creatividad | defensa
--------+-----------------+-----------+----------+--------+-------------+---------
      1 | Kylian MBAPPE   | Francia   |        8 |   7.84 |        7.72 |    4.32
      2 | Vinicius JUNIOR | Brasil    |        5 |   7.40 |        7.54 |    4.73
      3 | Julian QUINONES | México    |        5 |   7.34 |        7.05 |    5.36
      4 | Maxi ARAUJO     | Uruguay   |        3 |   7.30 |        7.47 |    4.81
      5 | Lionel MESSI    | Argentina |        8 |   7.17 |        7.73 |    4.76
```

Filtrado por `'México'` (primeros 5):

```text
 puesto |     jugador      | seleccion | partidos | ataque | creatividad | defensa
--------+------------------+-----------+----------+--------+-------------+---------
      3 | Julian QUINONES  | México    |        5 |   7.34 |        7.05 |    5.36
     39 | Raul JIMENEZ     | México    |        4 |   6.15 |        6.06 |    5.54
    105 | Luis ROMO        | México    |        4 |   5.55 |        6.15 |    5.66
    174 | Obed VARGAS      | México    |        2 |   5.22 |        6.07 |    5.65
    215 | Roberto ALVARADO | México    |        5 |   5.05 |        7.62 |    5.67
```

### Qué revisar
- Verificar que aparecen los jugadores esperados con al menos 2 partidos puntuados y que sus nombres/selecciones existen en la lista de la FIFA.
- **No esperar coincidencia numérica con las puntuaciones acumuladas de la página**: la función calcula el promedio de los partidos y la FIFA usa un modelo propio recalculado tras cada ronda (ver detalle completo y nota para el profesor en [Diferencias conocidas](#diferencias-conocidas-con-la-página-de-la-fifa)).

---

## 9. `power_ranking_guardametas_torneo(p_seleccion)`

### Para qué sirve
Calcula el acumulado del torneo para guardametas (mínimo 2 partidos con puntuación) promediando `defensa_porteria` y `con_posesion`. Permite filtrar por selección manteniendo el puesto global.

### Cómo llamarla

```sql
-- Todos los guardametas
SELECT * FROM power_ranking_guardametas_torneo();

-- Filtrado por selección
SELECT * FROM power_ranking_guardametas_torneo('México');
```

| Parámetro | Tipo | Por defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `p_seleccion` | `varchar` | `NULL` | Nombre de la selección. Si es `NULL`, lista todos los guardametas. |

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `puesto` | `bigint` | Posición global según `rank()` descendente por el promedio de `defensa_porteria`. |
| `jugador` | `text` | Nombre del guardameta (`nombre_fifa`). |
| `seleccion` | `varchar` | Selección del guardameta. |
| `partidos` | `bigint` | Cantidad de partidos con puntuación (`>= 2`). |
| `defensa_porteria` | `numeric` | Promedio de `defensa_porteria` redondeado a 2 decimales. |
| `con_posesion` | `numeric` | Promedio de `con_posesion` redondeado a 2 decimales. |

### De dónde sale cada dato
De `alineacion`, `jugador` (`posicion = 'arquero'`), `personal_seleccion` y `seleccion`, filtrando `defensa_porteria + con_posesion > 0` y `count(*) >= 2`.

### Ejemplo (primeros 3)

```text
 puesto |      jugador       | seleccion  | partidos | defensa_porteria | con_posesion
--------+--------------------+------------+----------+------------------+--------------
      1 | Benjamin ASARE     | Ghana      |        3 |             6.94 |         5.67
      2 | Diogo COSTA        | Portugal   |        5 |             6.92 |         5.15
      3 | Alireza BEIRANVAND | RI de Irán |        3 |             6.84 |         6.29
```

### Qué revisar
- En la sección **Guardameta** de Power Rankings del torneo (y en la pestaña **Guardameta** de la tabla inferior), revisar los nombres y selecciones.
- Al igual que `power_ranking_torneo`, el valor numérico de la función es un promedio simple de los partidos y no coincide con la puntuación recalculada por la FIFA (la FIFA, por ejemplo, muestra a `DIOGO COSTA` como 1.º con `8.44` y todo en mayúsculas).

---

## 10. `estadisticas_equipo_torneo(p_seleccion)`

### Para qué sirve
Reproduce la pestaña **Ataque** de la página **Estadísticas del Equipo** del torneo, sumando los totales de cada selección a lo largo de sus partidos disputados.

### Cómo llamarla

```sql
-- Todas las selecciones
SELECT * FROM estadisticas_equipo_torneo();

-- Una selección específica
SELECT * FROM estadisticas_equipo_torneo('México');
```

| Parámetro | Tipo | Por defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `p_seleccion` | `varchar` | `NULL` | Nombre de la selección. Si es `NULL`, devuelve todas las selecciones. |

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `puesto` | `bigint` | Posición global según `rank()` descendente por `goles`. |
| `equipo` | `varchar` | Nombre de la selección. |
| `goles` | `bigint` | Suma de `goles_seleccion` en los partidos jugados (`hora_termino IS NOT NULL`). |
| `asistencias` | `numeric` | Eventos `Asistencia` de la selección en la cronología (sin la tanda). |
| `remates` | `numeric` | Suma de `Remates`. |
| `remates_a_puerta` | `numeric` | Suma de `Remates a puerta`. |
| `tiros_fuera` | `numeric` | Suma de `Remates fallidos`. |
| `efectividad` | `numeric` | `round(100.0 * goles / nullif(remates, 0))` (porcentaje redondeado). |
| `tiros_dentro_area` | `numeric` | Suma de `Remates dentro del área`. |
| `tiros_fuera_area` | `numeric` | Suma de `Remates` menos suma de `Remates dentro del área`. |
| `remates_de_cabeza` | `numeric` | Suma de `Remates de cabeza`. |
| `goles_esperados` | `numeric` | Suma de `Goles esperados`. |

### De dónde sale cada dato
- `goles`: suma de `goles_seleccion` sobre `partido` (`hora_termino IS NOT NULL`).
- El resto de métricas (excepto `efectividad`, que es calculada): suma de `estadistica_partido` por `seleccion_id` y `estadistica.nombre`.

### Ejemplo (primeros 6)

```text
 puesto |   equipo   | goles | asistencias | remates | remates_a_puerta | tiros_fuera | efectividad | tiros_dentro_area | tiros_fuera_area | remates_de_cabeza | goles_esperados
--------+------------+-------+-------------+---------+------------------+-------------+-------------+-------------------+------------------+-------------------+-----------------
      1 | Francia    |    20 |          18 |     139 |               59 |          59 |          14 |                77 |               62 |                10 |           16.79
      1 | Inglaterra |    20 |          14 |     118 |               52 |          40 |          17 |                88 |               30 |                27 |           15.03
      3 | Argentina  |    19 |          12 |     115 |               46 |          49 |          17 |                66 |               49 |                22 |           15.44
      4 | Bélgica    |    14 |          10 |     112 |               34 |          44 |          13 |                74 |               38 |                15 |           10.61
      4 | España     |    14 |          10 |     140 |               54 |          59 |          10 |                79 |               61 |                22 |           17.48
      6 | Noruega    |    13 |          10 |      65 |               30 |          25 |          20 |                52 |               13 |                13 |            9.94
```

### Qué revisar
- Comparar con la pestaña **Ataque** de **Estadísticas del Equipo** en la web de la FIFA.
- Tener presentes las diferencias esperadas de `0.01` en `goles_esperados` y las diferencias de 1 a 3 remates en Bélgica y Egipto por los datos faltantes del partido `M16`.

---

## 11. `validar_bloques_partido(p_estadio_id)`

### Para qué sirve
Revisa que los bloques de cada partido sean coherentes con los del resto de partidos de su estadio. Sirve para encontrar errores de captura de bloques contra el mapa del estadio. No viene de la página de la FIFA.

### Cómo llamarla

```sql
-- Todos los partidos
SELECT * FROM validar_bloques_partido();

-- Solo los partidos de un estadio
SELECT * FROM validar_bloques_partido(1);

-- Solo los que hay que revisar
SELECT * FROM validar_bloques_partido() WHERE resultado = 'REVISAR';
```

| Parámetro | Tipo | Por defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `p_estadio_id` | `integer` | `NULL` | `estadio_id` del estadio. Si es `NULL`, revisa los 104 partidos. |

### Columnas que devuelve

| Columna | Tipo | Descripción |
| :--- | :--- | :--- |
| `estadio` | `varchar` | Nombre del estadio (`estadio.nombre`). |
| `partido` | `integer` | Número de partido. |
| `bloques` | `bigint` | Bloques distintos (por nombre) que tiene el partido. |
| `bloques_estadio` | `bigint` | Bloques que se consideran del estadio: los que aparecen en más de la mitad de sus partidos. |
| `faltan` | `text` | Bloques del estadio que este partido no tiene (`NULL` si no falta ninguno). |
| `sobran` | `text` | Bloques del partido que casi no aparecen en el resto del estadio (`NULL` si no hay). |
| `cambios_categoria` | `text` | Bloques cuyo nivel de categoría, tipo (normal u hospitalidad) o ingreso cambia mucho frente al resto del estadio (`NULL` si no hay). |
| `resultado` | `text` | `OK` si `bloques = bloques_estadio` y no hay faltantes, sobrantes ni cambios; si no, `REVISAR`. |

### De dónde sale cada dato
De `bloque_categoria`, `categoria`, `partido` y `estadio`. El nivel de una categoría normal sale del número de su nombre (1 a 4); las de hospitalidad se numeran por `categoria_id`.

### Qué revisar
- Que todos los partidos de un estadio salgan en `OK`. Los que salgan en `REVISAR` se comparan contra el mapa del estadio (ver [CARGAR_BD_LOCAL.md](../../CARGAR_BD_LOCAL.md)).

---

## Funciones auxiliares

Estas cuatro funciones auxiliares están definidas en `esquema/02_funciones.sql` como apoyo para las funciones principales anteriores:

| Función | Parámetros | Retorno | Qué hace y de dónde sale |
| :--- | :--- | :--- | :--- |
| `nombre_fifa` | `p_nombre varchar, p_apellido varchar` | `text` | Devuelve `p_nombre \|\| ' ' \|\| upper(p_apellido COLLATE "und-x-icu")`, o `upper(p_nombre COLLATE "und-x-icu")` cuando `p_apellido IS NULL`. |
| `minuto_evento` | `p_minuto integer, p_tiempo_agregado smallint` | `text` | Formatea el minuto como `90'` o `90'+2'` cuando hay `p_tiempo_agregado`. |
| `goles_seleccion` | `p_partido_id integer, p_seleccion_id integer` | `integer` | Cuenta los goles válidos de una selección en un partido desde `cronologia`, `evento` y `personal_seleccion` (`periodo <> 'tanda_penales'`): `Gol` y `Gol de penal` donde `entra_id` pertenece a la selección, más `Gol en propia puerta` donde `entra_id` pertenece al rival. |
| `valores_partido` | `p_partido_id integer` | `TABLE (seleccion_id integer, nombre varchar, valor numeric)` | Une las filas almacenadas en `estadistica_partido` para ese partido con las 7 estadísticas derivadas de `cronologia` (`Goles`, `Encajados`, `Autogoles`, `Penales marcados`, `Tarjetas rojas`, `Fueras de juego`, `Saques de esquina`), excluyendo `tanda_penales` y contando tarjetas rojas solo para jugadores (`JOIN jugador`). |

---

## Diferencias conocidas con la página de la FIFA

Al revisar la base contra `fifa.com/es/match-centre`, estas diferencias están confirmadas y no deben reportarse como errores de captura sin verificar antes si corresponden a uno de estos casos:

1. **Formato de nombres en `nombre_fifa`**:
   - La función pone el apellido en mayúsculas al consultar (por ejemplo, `Julian QUINONES`); en la base de datos se guarda con capitalización normal.
   - Si no hay apellido (`p_apellido IS NULL`), todo el nombre va en mayúsculas. En `personal_seleccion` ya no pasa: los 26 que la FIFA registra con un solo nombre llevan su apellido real desde `scraper/fuentes/apellidos.json` (por ejemplo, `Rodri HERNÁNDEZ CASCANTE`).
   - Usa `COLLATE "und-x-icu"` para que las vocales con acento y la `ñ` también se conviertan a mayúscula.
   - La FIFA escribe algunos nombres completamente en mayúsculas (`DIOGO COSTA`, `VINICIUS JUNIOR`) y algunos árbitros sin mayúsculas en el apellido (`Bruno Boschilia`). En esos casos la función devuelve `Diogo COSTA`, `Vinicius JUNIOR` y `Bruno BOSCHILIA`.

2. **Estadísticas calculadas desde cronología vs. FIFA Data Hub**:
   - `Goles`, `Encajados`, `Autogoles`, `Tarjetas rojas`, `Fueras de juego`, `Saques de esquina` y `Penales marcados` se calculan a partir de `cronologia` y coinciden con la estadística oficial en los 208 equipo-partido.
   - `Asistencias` y `Tarjetas amarillas` también salen de la cronología (decisión del 10/12/2026) y difieren de la página en 4 equipo-partido: M21 asistencias de Ghana (página 1, cronología 0); amarillas de M50 Marruecos (1 / 0) y Haití (2 / 3), M100 Suiza (2 / 1) y M104 Argentina (página 6, cronología 5 de jugadores). Por eso `estadisticas_equipo_torneo` da a Ghana 1 asistencia en vez de 2.
   - `Fuera del área penal` (goles y remates) se calcula como total menos dentro del área: en los 208 equipo-partido dentro + fuera coincide con el total, así que coincide con la página.
   - Las demás estadísticas (32, incluido `Remates`, que no coincide con la cronología en M20, M21, M36 y M62) se guardan en `estadistica_partido` tal como vienen del FIFA Data Hub.

3. **Porcentaje `En disputa` en `estadisticas_partido`**:
   - Se calcula como `100` menos las dos posesiones (`100 - vl - vv`). En el partido `M1` da `7%` (`100 - 57 - 36`), mientras que la página de la FIFA muestra `8%`. La FIFA no publica cómo calcula ese porcentaje y el Data Hub no lo trae, así que no se puede reproducir exacto; revisar solo que la diferencia sea de 1 punto.

4. **Partido M16 (Bélgica vs. Egipto) y remates en `estadisticas_equipo_torneo`**:
   - El partido `M16` (Bélgica-Egipto) no trae en el Data Hub las estadísticas de seguimiento (internadas, líneas de pase, rupturas de líneas, cambios de orientación y presiones), por lo que esas filas no aparecen en `estadisticas_partido(16)`.
   - Por esta razón, en `estadisticas_equipo_torneo`, Bélgica y Egipto difieren de la página en 1 a 3 remates (el total del torneo que publica la FIFA no es igual a la suma de los partidos para estas dos selecciones).

5. **Goles esperados en `estadisticas_equipo_torneo`**:
   - Pueden diferir en `0.01` respecto a la página (por ejemplo, Francia `16.79` en la función frente a `16.78` en la página) porque en cada partido el valor se guarda con 2 decimales.

6. **Power Ranking del torneo (`power_ranking_torneo` y `power_ranking_guardametas_torneo`) — Nota para el profesor**:
   - **Nota para el profesor**: Por decisión del equipo, para no agregar una tabla adicional exclusiva de acumulados, `power_ranking_torneo` y `power_ranking_guardametas_torneo` calculan la puntuación del torneo como el **promedio** de los partidos del jugador con puntuación (con un mínimo de 2 partidos). **No coincide con la página**: la FIFA lo recalcula después de cada ronda con su propio modelo sobre todo lo acumulado (por ejemplo, Mbappé tiene `9.11` de ataque en la página frente a `7.84` de promedio de sus 8 partidos; después de su primer partido, con `9.14`, el ranking del torneo de la FIFA le daba `7.51`, y en la ronda 3 subió aunque sacó `6.17`).
   - En cambio, el power ranking de cada partido (`power_ranking_partido` y `power_ranking_guardametas_partido`) **sí coincide** con la página (por ejemplo, `Julian QUINONES`: `9.15`, `7.71`, `4.93`).

7. **Puntuaciones propias de los arqueros**:
   - Los guardametas tienen sus propias puntuaciones: defensa de la portería y con la posesión del balón (columnas `defensa_porteria` y `con_posesion` de `alineacion`), consultables mediante `power_ranking_guardametas_partido` y `power_ranking_guardametas_torneo`.

8. **Línea de los jugadores en `alineacion_partido`**:
   - La línea (`Guardameta`, `Defensa`, `Centrocampista`, `Delantero`) sale de la posición registrada en la convocatoria (`jugador.posicion`), no de la posición táctica que ocupó el jugador en ese partido específico; puede diferir de la página si jugó en otra línea.

9. **Falta de espectadores en `ficha_partido`**:
   - La función no incluye el dato de espectadores porque la tabla `partido` no almacena asistencia.

10. **Alcance de `estadisticas_equipo_torneo`**:
    - La función solo reproduce la pestaña **Ataque** (no incluye `Distribución`, `Defensa`, `Disciplina`, `Portería`, `Movimiento` ni `Físico`).
    - La columna `efectividad` se calcula como `goles / remates * 100`, redondeado.
