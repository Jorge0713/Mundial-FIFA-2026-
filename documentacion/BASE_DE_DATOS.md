# Base de datos Mundial FIFA 2026 (PostgreSQL)

Documentación completa de la base de datos del proyecto escolar. La fuente de verdad es `esquema/01_esquema.sql` (tablas, tipos y constraints), `esquema/03_venta.sql` (procedimientos y triggers de la venta) y `esquema/02_funciones.sql` (funciones de consulta). Los conteos y ejemplos salen de la base local `mundial_venta` (consultas de solo lectura).

## Contenido

1. [Introducción](#1-introducción)
2. [Diagramas de relaciones](#2-diagramas-de-relaciones)
3. [Tipos enumerados](#3-tipos-enumerados)
4. [Tablas](#4-tablas) (38: 22 del torneo y 16 de la venta)
5. [Procedimientos y triggers de la venta](#5-procedimientos-y-triggers-de-la-venta)
6. [Funciones de consulta](#6-funciones-de-consulta)
7. [Datos derivados que no se guardan](#7-datos-derivados-que-no-se-guardan)

---

## 1. Introducción

### Qué es

Base de datos del Mundial de la FIFA 2026 (11 de junio al 19 de julio de 2026; Canadá, México y Estados Unidos). Tiene dos módulos que comparten la tabla `partido`:

| Módulo | Qué cubre | Tablas |
|---|---|---|
| Torneo (partidos) | Países, selecciones, grupos, sedes y estadios, plantillas, los 104 partidos, formaciones, estadísticas, cronología, alineaciones y árbitros. | 22 |
| Venta | Categorías de asiento, bloques y asientos de cada partido, catálogo y precios de boletos, cuentas, órdenes, pagos, boletos y reventas o transferencias. | 16 |

El modelo de venta vigente es la "Versión B" del drawio (`main`). Un boleto se vende por asiento: cada asiento de un partido pertenece a un bloque de una categoría (`asiento` → `bloque_categoria` → `partido`).

### Cómo se carga

```bash
createdb -U postgres mundial
psql -U postgres -d mundial -v ON_ERROR_STOP=1 -f datos_semilla/00_cargar_todo.sql
```

`datos_semilla/00_cargar_todo.sql` ejecuta, en orden:

1. `esquema/01_esquema.sql`: borra y crea tipos y tablas, y al final agrega PK, UNIQUE, FK y CHECK.
2. `datos_semilla/partidos/*.sql` y `datos_semilla/venta/*.sql` (catálogos, partidos, bloques, cuentas, catálogo y precios, plan de venta y `37_genera_asiento.sql`, que crea los asientos con `generate_series`).
3. `esquema/03_venta.sql`: índices `ix_`, procedimientos y triggers. Va después de los asientos y antes de la venta simulada.
4. `datos_semilla/venta/38_genera_venta.sql`: los 36 casos explícitos de `pruebas/casos_venta.md`, que pasan por `comprar`, `pagar`, `liberar_orden`, `transferir`, `revender` y `responder_movimiento`.
5. `datos_semilla/venta/39_genera_venta_masiva.sql`: el relleno de la venta, en una transacción con `session_replication_role = replica` (sin triggers), quitando y recreando FK, únicas e índices. Las reglas que los triggers cuidarían se revisan después con `pruebas/validaciones.sql` (99 reglas, todas deben dar 0).
6. `esquema/02_funciones.sql`: funciones de consulta.

La carga completa tarda unos 30 minutos y la base pesa unos 4.5 GB.

### De dónde salen los datos

Los seeds **no se editan a mano**: los genera `scraper/scrapear.js` (Node 18+) y se regeneran con `node scraper/scrapear.js`.

| Origen | Datos |
|---|---|
| API de la FIFA (`api.fifa.com/api/v3`, competición 17, temporada 285023) | Selecciones, grupos, convocatorias, cuerpo técnico, estadios y ciudades, calendario de los 104 partidos (`partido_id` = número de partido, M1 a M104), formaciones, cronologías (eventos), árbitros y su rol, alineaciones. |
| FIFA Data Hub (`fdh-api.fifa.com`) | Estadísticas por equipo y partido (39), posesión, goles esperados y los power rankings de cada jugador. |
| `scraper/fuentes/*.json` (scrapeados con navegador, con fuente y fecha dentro de cada archivo) | `estadios.json` (capacidad, dirección), `catalogos.json` (tipos de boleto, categorías, amenidades, fases de venta, métodos de pago), `bloques.json` y `filas.json` (mapas oficiales de bloques y filas), `precios.json` (fórmula de precios), `premios.json` (premios del torneo), `cuentas.json` y `venta.json` (reparto de la venta simulada). |
| Generados con semilla fija | `cuenta` (compradores inventados), `bloque_categoria` en parte (el reparto de suites entre las 5 categorías de hospitalidad es inventado), `asiento`, `orden`, `detalle_orden`, `transaccion`, `boleto` y `movimiento`. |

### Totales principales (base local `mundial_venta`)

| Dato | Total |
|---|---:|
| Selecciones / grupos / sedes / estadios | 48 / 12 / 16 / 16 |
| Partidos | 104 |
| Jugadores / cuerpo técnico | 1,248 / 511 |
| Eventos de cronología | 9,789 |
| Categorías / bloques de categoría | 12 / 49,602 |
| Asientos | 6,828,969 (cada partido tiene su propio juego de asientos: la capacidad FIFA de su estadio) |
| Catálogo: `detalle_catalogo` / `catalogo_precio` | 555 / 5,251 |
| Cuentas | 4,256,968 |
| Órdenes (pagadas / expiradas / canceladas) | 1,530,274 (1,453,481 / 46,156 / 30,637) |
| Detalles de orden (uno por asiento) | 6,028,542 |
| Transacciones (aprobadas / rechazadas) | 1,622,197 (1,453,481 / 168,716) |
| Boletos | 5,724,550 |
| Movimientos (transferencias y reventas) | 11 |
| Monto aprobado | 4,451,225,440 USD |

Los asientos por partido suman la capacidad FIFA de su estadio; cada categoría de cada partido queda vendida entre 80 % y 90 %. Los precios son aproximados en USD (ver `PRECIOS.md` para la fórmula).

---

## 2. Diagramas de relaciones

### 2.1 Modelo relacional completo

Página "Relacional Versión B" de `Mundial.drawio`: venta a la izquierda y torneo a la derecha. Haz clic en la imagen para verla en tamaño completo.

[![Modelo relacional](diagrama_relacional.png)](diagrama_relacional.png)

Los cuatro diagramas siguientes son el mismo modelo, partido por tema y generado de `esquema/01_esquema.sql`. GitHub y VS Code los dibujan solos, con zoom.

**Cómo leerlos:**
- Cada tabla trae todas sus columnas: tipo, nombre y llave (PK, FK o UK = UNIQUE). `NULL` marca las columnas que aceptan nulos.
- La etiqueta de cada línea es la columna FK. El extremo `||` es "uno" y la pata de gallo `o{` es "cero o muchos"; `o|` es "cero o uno" (un asiento tiene a lo más un boleto, una persona es a lo más un jugador).
- Una tabla que solo muestra su PK es de otro diagrama: está ahí para dibujar la relación.

### 2.2 Torneo: sedes, selecciones y personas

```mermaid
erDiagram
    pais ||--o| anfitrion : "pais_id"
    grupo ||--o{ seleccion : "grupo_id"
    confederacion ||--o{ seleccion : "confederacion_id"
    anfitrion ||--o{ ciudad_sede : "anfitrion_id"
    ciudad_sede ||--o{ estadio : "ciudad_sede_id"
    seleccion ||--o{ personal_seleccion : "seleccion_id"
    personal_seleccion ||--o| jugador : "personal_seleccion_id"
    personal_seleccion ||--o| cuerpo_tecnico : "personal_seleccion_id"
    pais ||--o{ cuerpo_tecnico : "pais_id"
    pais ||--o{ arbitro : "pais_id"

    pais {
        SERIAL pais_id PK
        CHAR(3) codigo UK
        VARCHAR(100) nombre
    }
    anfitrion {
        SERIAL anfitrion_id PK
        INT pais_id FK, UK
    }
    ciudad_sede {
        SERIAL ciudad_sede_id PK
        VARCHAR(100) nombre UK
        INT anfitrion_id FK
    }
    estadio {
        SERIAL estadio_id PK
        VARCHAR(100) nombre UK
        VARCHAR(100) nombre_fifa UK
        INT capacidad
        INT capacidad_fifa
        VARCHAR(200) direccion
        VARCHAR(100) municipio
        VARCHAR(100) estado
        VARCHAR(10) codigo_postal
        INT ciudad_sede_id FK
    }
    confederacion {
        SERIAL confederacion_id PK
        VARCHAR(100) nombre UK
        VARCHAR(10) codigo UK
    }
    grupo {
        SERIAL grupo_id PK
        CHAR(1) nombre UK
    }
    seleccion {
        SERIAL seleccion_id PK
        VARCHAR(100) nombre UK
        CHAR(3) codigo UK
        INT grupo_id FK
        INT confederacion_id FK
    }
    personal_seleccion {
        SERIAL personal_seleccion_id PK
        VARCHAR(100) nombre
        VARCHAR(100) apellido "NULL"
        DATE fecha_nacimiento
        INT seleccion_id FK
    }
    jugador {
        INT personal_seleccion_id PK, FK
        POSICION_JUGADOR posicion
        SMALLINT dorsal
    }
    cuerpo_tecnico {
        INT personal_seleccion_id PK, FK
        INT pais_id FK
        CARGO_CUERPO_TECNICO cargo
    }
    arbitro {
        SERIAL arbitro_id PK
        VARCHAR(100) nombre
        VARCHAR(100) apellido "NULL"
        INT pais_id FK
    }
```

### 2.3 Torneo: el partido

```mermaid
erDiagram
    seleccion ||--o{ personal_seleccion : "seleccion_id"
    personal_seleccion ||--o| jugador : "personal_seleccion_id"
    estadio ||--o{ partido : "estadio_id"
    ronda ||--o{ partido : "ronda_id"
    seleccion |o--o{ partido : "local_id"
    seleccion |o--o{ partido : "visitante_id"
    partido ||--o{ formacion_partido : "partido_id"
    seleccion ||--o{ formacion_partido : "seleccion_id"
    formacion ||--o{ formacion_partido : "formacion_id"
    partido ||--o{ estadistica_partido : "partido_id"
    estadistica ||--o{ estadistica_partido : "estadistica_id"
    seleccion ||--o{ estadistica_partido : "seleccion_id"
    partido ||--o{ cronologia : "partido_id"
    evento ||--o{ cronologia : "evento_id"
    personal_seleccion |o--o{ cronologia : "entra_id"
    personal_seleccion |o--o{ cronologia : "sale_id"
    partido ||--o{ alineacion : "partido_id"
    jugador ||--o{ alineacion : "personal_seleccion_id"
    partido ||--o{ arbitraje : "partido_id"
    arbitro ||--o{ arbitraje : "arbitro_id"
    rol ||--o{ arbitraje : "rol_id"

    ronda {
        SERIAL ronda_id PK
        VARCHAR(50) nombre UK
    }
    estadio {
        SERIAL estadio_id PK
    }
    seleccion {
        SERIAL seleccion_id PK
    }
    partido {
        SERIAL partido_id PK
        DATE fecha
        TIME hora_inicio
        TIME hora_termino "NULL"
        DEFINICION_PARTIDO definicion "NULL"
        INT estadio_id FK
        INT ronda_id FK
        INT local_id FK "NULL"
        INT visitante_id FK "NULL"
    }
    personal_seleccion {
        SERIAL personal_seleccion_id PK
    }
    jugador {
        INT personal_seleccion_id PK, FK
    }
    formacion {
        SERIAL formacion_id PK
        VARCHAR(10) nombre UK
    }
    formacion_partido {
        INT partido_id PK, FK
        INT seleccion_id PK, FK
        INT formacion_id FK
    }
    estadistica {
        SERIAL estadistica_id PK
        VARCHAR(50) nombre UK
    }
    estadistica_partido {
        INT partido_id PK, FK
        INT estadistica_id PK, FK
        INT seleccion_id PK, FK
        NUMERIC(6_2) valor
    }
    evento {
        SERIAL evento_id PK
        VARCHAR(50) nombre UK
    }
    cronologia {
        SERIAL cronologia_id PK
        INT partido_id FK
        INT evento_id FK
        PERIODO_PARTIDO periodo
        SMALLINT minuto "NULL"
        SMALLINT tiempo_agregado "NULL"
        INT entra_id FK "NULL"
        INT sale_id FK "NULL"
    }
    alineacion {
        INT partido_id PK, FK
        INT personal_seleccion_id PK, FK
        BOOLEAN titular
        BOOLEAN capitan
        NUMERIC(4_2) ataque
        NUMERIC(4_2) creatividad
        NUMERIC(4_2) defensa
        NUMERIC(4_2) defensa_porteria
        NUMERIC(4_2) con_posesion
    }
    rol {
        SERIAL rol_id PK
        VARCHAR(50) nombre UK
    }
    arbitro {
        SERIAL arbitro_id PK
    }
    arbitraje {
        INT partido_id PK, FK
        INT arbitro_id PK, FK
        INT rol_id FK
    }
```

### 2.4 Venta: catálogo, precios y asientos

```mermaid
erDiagram
    categoria ||--o{ categoria_amenidad : "categoria_id"
    amenidad ||--o{ categoria_amenidad : "amenidad_id"
    tipo_boleto ||--o{ detalle_catalogo : "tipo_boleto_id"
    partido ||--o{ detalle_catalogo : "partido_id"
    detalle_catalogo ||--o{ catalogo_precio : "detalle_catalogo_id"
    categoria ||--o{ catalogo_precio : "categoria_id"
    fase_venta ||--o{ catalogo_precio : "fase_venta_id"
    partido ||--o{ bloque_categoria : "partido_id"
    categoria ||--o{ bloque_categoria : "categoria_id"
    bloque_categoria ||--o{ asiento : "bloque_categoria_id"

    partido {
        SERIAL partido_id PK
    }
    tipo_boleto {
        SERIAL tipo_boleto_id PK
        VARCHAR(50) nombre UK
    }
    detalle_catalogo {
        SERIAL detalle_catalogo_id PK
        INT tipo_boleto_id FK
        INT partido_id FK
    }
    categoria {
        SERIAL categoria_id PK
        VARCHAR(50) nombre UK
        VARCHAR(300) descripcion
        BOOLEAN hospitalidad
    }
    amenidad {
        SERIAL amenidad_id PK
        VARCHAR(100) nombre UK
    }
    categoria_amenidad {
        INT categoria_id PK, FK
        INT amenidad_id PK, FK
    }
    fase_venta {
        SERIAL fase_venta_id PK
        VARCHAR(100) nombre UK
        DATE fecha_inicio
        DATE fecha_fin
    }
    catalogo_precio {
        SERIAL catalogo_precio_id PK
        INT detalle_catalogo_id FK
        INT categoria_id FK
        INT fase_venta_id FK
        NUMERIC(10_2) precio_base
    }
    bloque_categoria {
        SERIAL bloque_categoria_id PK
        INT partido_id FK
        INT categoria_id FK
        VARCHAR(10) nombre
        VARCHAR(20) ingreso
    }
    asiento {
        SERIAL asiento_id PK
        INT bloque_categoria_id FK
        VARCHAR(5) fila
        INT numero
        ESTADO_ASIENTO estado
        BOOLEAN accesible
    }
```

### 2.5 Venta: la compra

```mermaid
erDiagram
    cuenta ||--o{ orden : "cuenta_id"
    orden ||--o{ transaccion : "orden_id"
    metodo_pago ||--o{ transaccion : "metodo_pago_id"
    orden ||--o{ detalle_orden : "orden_id"
    catalogo_precio ||--o{ detalle_orden : "catalogo_precio_id"
    asiento ||--o{ detalle_orden : "asiento_id"
    asiento ||--o| boleto : "asiento_id"
    transaccion ||--o{ boleto : "transaccion_id"
    boleto ||--o{ movimiento : "boleto_id"
    cuenta ||--o{ movimiento : "cuenta_origen_id"
    cuenta ||--o{ movimiento : "cuenta_destino_id"

    catalogo_precio {
        SERIAL catalogo_precio_id PK
    }
    asiento {
        SERIAL asiento_id PK
    }
    cuenta {
        SERIAL cuenta_id PK
        VARCHAR(150) correo UK
        VARCHAR(100) contrasena
        VARCHAR(100) nombre
        VARCHAR(100) apellido
        DATE fecha_nacimiento
        VARCHAR(20) telefono
        VARCHAR(200) direccion
        VARCHAR(10) codigo_postal
        VARCHAR(100) ciudad
        VARCHAR(100) pais
        VARCHAR(100) aficionado_de
        GENERO_CUENTA genero
    }
    orden {
        SERIAL orden_id PK
        INT cuenta_id FK
        TIMESTAMP fecha_hora
        VARCHAR(20) folio UK
        ESTADO_ORDEN estado
    }
    detalle_orden {
        SERIAL detalle_orden_id PK
        INT orden_id FK
        INT catalogo_precio_id FK
        INT asiento_id FK
        NUMERIC(10_2) precio
    }
    metodo_pago {
        SERIAL metodo_pago_id PK
        VARCHAR(30) nombre
        VARCHAR(30) emisor
    }
    transaccion {
        SERIAL transaccion_id PK
        INT orden_id FK
        INT metodo_pago_id FK
        TIMESTAMP fecha_hora
        VARCHAR(20) numero_operacion UK
        NUMERIC(10_2) monto
        ESTADO_TRANSACCION estado
        CHAR(4) terminacion "NULL"
    }
    boleto {
        SERIAL boleto_id PK
        INT asiento_id FK, UK
        INT transaccion_id FK
        VARCHAR(20) folio UK
    }
    movimiento {
        SERIAL movimiento_id PK
        INT boleto_id FK
        INT cuenta_origen_id FK
        INT cuenta_destino_id FK
        TIPO_MOVIMIENTO tipo_movimiento
        ESTADO_MOVIMIENTO estado
        NUMERIC(10_2) monto
        TIMESTAMP fecha
    }
```

### 2.6 Lectura rápida de la venta

```text
tipo_boleto ─┐
             ├─> detalle_catalogo (tipo + partido, UNIQUE) ─> catalogo_precio (+ categoría + fase_venta, precio_base)
partido ─────┘                                                        │
partido ─> bloque_categoria (+ categoría) ─> asiento                  │
                                              │                       ▼
cuenta ─> orden ─> detalle_orden (catalogo_precio_id, asiento_id, precio congelado)
            │                    │
            └─> transaccion ─> boleto (asiento_id UNIQUE) ─> movimiento (transferencia o reventa)
```

---

## 3. Tipos enumerados

Son 10 tipos `ENUM`. No existen enums para método de pago ni tipo de boleto: son tablas (`metodo_pago`, `tipo_boleto`).

| Tipo | Valores | Dónde se usa |
|---|---|---|
| `posicion_jugador` | arquero, defensor, mediocampista, delantero | `jugador.posicion` |
| `cargo_cuerpo_tecnico` | director_tecnico, auxiliar_tecnico, entrenador_porteros, preparador_fisico, fisioterapeuta, masajista, jefe_de_equipo, otro | `cuerpo_tecnico.cargo` |
| `periodo_partido` | antes_del_partido, primer_tiempo, descanso, segundo_tiempo, antes_de_prorroga, prorroga_primer_tiempo, descanso_prorroga, prorroga_segundo_tiempo, antes_de_penales, tanda_penales, fin_del_partido | `cronologia.periodo` |
| `definicion_partido` | tiempo_regular, prorroga, penales | `partido.definicion` |
| `estado_asiento` | disponible, reservado, ocupado | `asiento.estado` |
| `estado_orden` | pendiente, pagada, expirada, cancelada | `orden.estado` |
| `estado_transaccion` | aprobada, rechazada | `transaccion.estado` |
| `tipo_movimiento` | transferencia, reventa | `movimiento.tipo_movimiento` |
| `estado_movimiento` | pendiente, aceptada, rechazada | `movimiento.estado` |
| `genero_cuenta` | masculino, femenino, otro, prefiero_no_decirlo | `cuenta.genero` |

Transiciones válidas (las vigilan los triggers):

- `estado_asiento`: disponible → reservado → ocupado; reservado → disponible (si su orden expira o se cancela). Un asiento nuevo siempre empieza disponible.
- `estado_orden`: pendiente → pagada | expirada | cancelada. Los otros tres estados ya no cambian.
- `estado_movimiento`: pendiente → aceptada | rechazada. Un movimiento nuevo siempre empieza pendiente.

---

## 4. Tablas

Convenciones: ids `serial` (secuencia, `nextval` como default); los seeds insertan el id explícito y luego hacen `setval`. Los nombres de constraints llevan prefijo `pk_`, `uq_`, `fk_`, `ck_`; los índices extra, `ix_`. En las tablas se escribe **Nulo = No** cuando la columna es `NOT NULL`.

### 4.1 Módulo Torneo

#### 4.1.1 `pais`

**Qué guarda.** Las 211 asociaciones miembro de la FIFA, con su código FIFA de 3 letras y su nombre en español. Ahí están los 48 de las selecciones y todas las nacionalidades de árbitros y cuerpo técnico. La lista de miembros está en `scraper/fuentes/miembros_fifa.json` (con su fuente); el nombre sale del catálogo `/countries` de la API de la FIFA, que trae 235 entradas porque incluye países que ya no existen (Unión Soviética, Yugoslavia) y territorios que no son miembros (Martinica, Mónaco), y esos se dejan fuera. **Contexto.** Se relaciona con `anfitrion` (los 3 países sede), `cuerpo_tecnico.pais_id` y `arbitro.pais_id`. `seleccion` no tiene `pais_id`: se enlaza por `codigo` (la función `paquete_completo` lo usa para saber si una selección es anfitriona). Datos de la API de la FIFA. **Filas:** 211.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| pais_id | serial (integer) | No | nextval | PK | Identificador. |
| codigo | char(3) | No | | UQ | Código de 3 letras mayúsculas (ARG, MEX). |
| nombre | varchar(100) | No | | | Nombre en español. |

Constraints: `pk_pais`; `uq_pais_codigo`; `ck_pais_codigo` (codigo ~ '^[A-Z]{3}$').

Ejemplo: `(10, 'ARG', 'Argentina')`.

#### 4.1.2 `anfitrion`

**Qué guarda.** Los 3 países anfitriones. **Contexto.** Cuelga de `pais` y es el padre de `ciudad_sede`: así cada sede sabe en qué país está. **Filas:** 3 (Canadá, EEUU, México).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| anfitrion_id | serial | No | nextval | PK | Identificador. |
| pais_id | integer | No | | FK→pais, UQ | País anfitrión. |

Constraints: `pk_anfitrion`; `uq_anfitrion_pais`; `fk_anfitrion_pais`.

Ejemplo: `(1, 37)` (Canadá).

#### 4.1.3 `grupo`

**Qué guarda.** Los 12 grupos de la fase de grupos (A a L). **Contexto.** `seleccion.grupo_id`; `clasificacion_grupo` lo usa para la tabla de posiciones. **Filas:** 12.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| grupo_id | serial | No | nextval | PK | Identificador. |
| nombre | char(1) | No | | UQ | Letra del grupo. |

Constraints: `pk_grupo`; `uq_grupo_nombre`; `ck_grupo_nombre` (nombre entre 'A' y 'L').

Ejemplo: `(1, 'A')`.

#### 4.1.4 `ronda`

**Qué guarda.** Las 7 rondas: Fase de grupos, Dieciseisavos de final, Octavos de final, Cuartos de final, Semifinales, Partido por el tercer lugar, Final. **Contexto.** `partido.ronda_id`. Los partidos por ronda son 72, 16, 8, 4, 2, 1 y 1. **Filas:** 7.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| ronda_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(50) | No | | UQ | Nombre de la ronda. |

Constraints: `pk_ronda`; `uq_ronda_nombre`.

Ejemplo: `(7, 'Final')`.

#### 4.1.5 `confederacion`

**Qué guarda.** Las 6 confederaciones: AFC, CAF, CONCACAF, CONMEBOL, OFC, UEFA. **Contexto.** `seleccion.confederacion_id`. Datos de la API de la FIFA. **Filas:** 6.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| confederacion_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | UQ | Nombre completo. |
| codigo | varchar(10) | No | | UQ | Siglas. |

Constraints: `pk_confederacion`; `uq_confederacion_codigo`; `uq_confederacion_nombre`; `ck_confederacion_codigo` (3 a 8 letras mayúsculas).

Ejemplo: `(3, 'Confederación de Fútbol de Norteamérica, Centroamérica y el Caribe', 'CONCACAF')`.

#### 4.1.6 `seleccion`

**Qué guarda.** Las 48 selecciones del torneo. **Contexto.** Cada una está en un grupo y en una confederación. Es local o visitante en `partido`, tiene su personal en `personal_seleccion` y aparece en `formacion_partido` y `estadistica_partido`. En `Boleto de equipo` y `Follow My Team` el "paquete" se arma con los partidos de una selección. **Filas:** 48.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| seleccion_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | UQ | Nombre en español. |
| codigo | char(3) | No | | UQ | Código FIFA de 3 letras (coincide con `pais.codigo`). |
| grupo_id | integer | No | | FK→grupo | Grupo de la fase de grupos. |
| confederacion_id | integer | No | | FK→confederacion | Confederación. |

Constraints: `pk_seleccion`; `uq_seleccion_codigo`; `uq_seleccion_nombre`; `fk_seleccion_grupo`; `fk_seleccion_confederacion`; `ck_seleccion_codigo` (3 letras mayúsculas).

Ejemplo: `(2, 'México', 'MEX', 1, 3)`.

#### 4.1.7 `ciudad_sede`

**Qué guarda.** Las 16 ciudades sede. **Contexto.** Cuelga de `anfitrion` (país) y es la ciudad de `estadio`. **Filas:** 16.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| ciudad_sede_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | UQ | Nombre de la ciudad (por ejemplo "Área de la Bahía de San Francisco"). |
| anfitrion_id | integer | No | | FK→anfitrion | País anfitrión. |

Constraints: `pk_ciudad_sede`; `uq_ciudad_sede_nombre`; `fk_ciudad_sede_anfitrion`.

Ejemplo: `(6, 'Filadelfia', 2)`.

#### 4.1.8 `estadio`

**Qué guarda.** Los 16 estadios con su nombre comercial, el nombre que usa la FIFA, capacidades y dirección. **Contexto.** `partido.estadio_id`. La sede de un "Boleto de estadio" o "Venue Series" sale del estadio del partido. `capacidad_fifa` es la que usa la venta: la suma de los asientos de cada partido iguala esa capacidad. Datos de `fuentes/estadios.json`. **Filas:** 16.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| estadio_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | UQ | Nombre real del estadio. |
| nombre_fifa | varchar(100) | No | | UQ | Nombre que usa la FIFA en el torneo. |
| capacidad | integer | No | | | Capacidad permanente. |
| capacidad_fifa | integer | No | | | Capacidad oficial del torneo. |
| direccion | varchar(200) | No | | | Calle y número. |
| municipio | varchar(100) | No | | | Municipio. |
| estado | varchar(100) | No | | | Estado o provincia. |
| codigo_postal | varchar(10) | No | | | Código postal. |
| ciudad_sede_id | integer | No | | FK→ciudad_sede | Ciudad sede. |

Constraints: `pk_estadio`; `uq_estadio_nombre`; `uq_estadio_nombre_fifa`; `fk_estadio_ciudad_sede`; `ck_estadio_capacidad` (> 0); `ck_estadio_capacidad_fifa` (> 0).

Ejemplo: `(6, 'Levi''s Stadium', 'Estadio de la Bahía de San Francisco', 68500, 68827, '4900 Marie P. DeBartolo Way', 'Santa Clara', 'California', '95054', 1)`.

#### 4.1.9 `personal_seleccion`

**Qué guarda.** Supertipo de las personas de una selección (jugadores y cuerpo técnico). **Contexto.** `jugador` y `cuerpo_tecnico` usan su misma llave (`personal_seleccion_id`). `cronologia` y `alineacion` apuntan a personas por aquí. Convocatorias de la API de la FIFA. **Filas:** 1,759 (1,248 jugadores + 511 de cuerpo técnico).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| personal_seleccion_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | | Nombre(s). Se guarda normal; la función `nombre_fifa` pone el apellido en mayúsculas al consultar. |
| apellido | varchar(100) | Sí | | | Apellido. Nunca queda nulo: los 26 que la FIFA registra con un solo nombre (Alisson, Casemiro, Gavi, Rodri, Pedri...) llevan los apellidos de su nombre completo, tomados de `scraper/fuentes/apellidos.json` con su fuente; el `nombre` se queda como lo registra la FIFA. |
| fecha_nacimiento | date | No | | | Fecha de nacimiento. |
| seleccion_id | integer | No | | FK→seleccion | Selección que lo convoca. |

Constraints: `pk_personal_seleccion`; `fk_personal_seleccion_seleccion`; `ck_personal_fecha_nacimiento` (entre 1940-01-01 y 2012-12-31).

Ejemplo: `(6, 'Stepan', 'Chaloupek', '2003-03-08', 1)`.

#### 4.1.10 `jugador`

**Qué guarda.** Subtipo de `personal_seleccion` para jugadores: posición y dorsal. **Contexto.** Solo los jugadores entran a `alineacion`. 26 por selección. **Filas:** 1,248.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| personal_seleccion_id | integer | No | | PK, FK→personal_seleccion | Persona (ON DELETE CASCADE). |
| posicion | posicion_jugador | No | | | arquero, defensor, mediocampista o delantero. |
| dorsal | smallint | No | | | Número de camiseta. |

Constraints: `pk_jugador`; `fk_jugador_personal_seleccion` (ON DELETE CASCADE); `ck_jugador_dorsal` (1 a 26).

Ejemplo: `(6, 'defensor', 6)`.

#### 4.1.11 `cuerpo_tecnico`

**Qué guarda.** Subtipo de `personal_seleccion` para el cuerpo técnico, con su cargo y nacionalidad. **Filas:** 511.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| personal_seleccion_id | integer | No | | PK, FK→personal_seleccion | Persona (ON DELETE CASCADE). |
| pais_id | integer | No | | FK→pais | Nacionalidad. |
| cargo | cargo_cuerpo_tecnico | No | | | Cargo dentro del cuerpo técnico. |

Constraints: `pk_cuerpo_tecnico`; `fk_cuerpo_tecnico_personal_seleccion` (ON DELETE CASCADE); `fk_cuerpo_tecnico_pais`.

Ejemplo: `(58, 129, 'auxiliar_tecnico')` (nacionalidad México).

#### 4.1.12 `evento`

**Qué guarda.** Catálogo de 31 tipos de evento de la cronología: Gol, Gol en propia puerta, Gol de penal, Asistencia, Penal señalado, Penal fallado, Tarjeta amarilla, Segunda tarjeta amarilla, Tarjeta roja, Falta, Saque de esquina, Fuera de juego, Remate, Parada, Sustitución, Revisión del VAR, Sorteo de campos, Inicio de periodo, Fin de periodo, Retraso, Reanudación, Final de partido, y los premios (Jugador del partido, Balón de Oro/Plata/Bronce, Bota de Oro/Plata/Bronce, Guante de Oro, Mejor Jugador Joven). **Contexto.** `cronologia.evento_id`. Los nombres salen de las cronologías de la API de la FIFA; los premios, de `fuentes/premios.json`. **Filas:** 31.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| evento_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(50) | No | | UQ | Nombre del evento. |

Constraints: `pk_evento`; `uq_evento_nombre`.

Ejemplo: `(1, 'Gol')`.

#### 4.1.13 `rol`

**Qué guarda.** Rol de un oficial en un partido: Árbitro, Primer árbitro asistente, Segundo árbitro asistente, Cuarto árbitro, Árbitro asistente de video (VAR), Árbitro de reserva, Asistente del VAR, Asistente de apoyo. **Contexto.** `arbitraje.rol_id`. **Filas:** 8.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| rol_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(50) | No | | UQ | Nombre del rol. |

Constraints: `pk_rol`; `uq_rol_nombre`.

Ejemplo: `(1, 'Árbitro')`.

#### 4.1.14 `partido`

**Qué guarda.** Los 104 partidos. `partido_id` es el número oficial (M1 a M104, entero de 1 a 104). **Contexto.** Es el centro de los dos módulos: del torneo cuelgan formaciones, estadísticas, cronología, alineaciones y árbitros; de la venta cuelgan `detalle_catalogo` y `bloque_categoria`. `fecha` y `hora_inicio` son hora local del estadio. `hora_termino` es el evento "Final de partido" de la cronología (nulo si aún no se juega; hoy los 104 tienen). `local_id` y `visitante_id` pueden ser nulos si aún no se conocen (hoy están los 104 completos). `definicion`: 95 en tiempo regular, 5 en prórroga, 4 en penales. UNIQUE (estadio, fecha): un estadio no tiene dos partidos el mismo día. **Filas:** 104 (del 11/06/2026 al 19/07/2026).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| partido_id | serial | No | nextval | PK | Número de partido (1 a 104). |
| fecha | date | No | | UQ (con estadio_id) | Fecha local. |
| hora_inicio | time | No | | | Hora programada local. |
| hora_termino | time | Sí | | | Hora en que terminó; nulo si no se ha jugado. |
| definicion | definicion_partido | Sí | | | tiempo_regular, prorroga o penales; nulo si no se ha jugado. |
| estadio_id | integer | No | | FK→estadio, UQ (con fecha) | Estadio. |
| ronda_id | integer | No | | FK→ronda | Ronda. |
| local_id | integer | Sí | | FK→seleccion | Selección local. |
| visitante_id | integer | Sí | | FK→seleccion | Selección visitante. |

Constraints: `pk_partido`; `uq_partido_estadio_fecha` (estadio_id, fecha); `fk_partido_estadio`; `fk_partido_ronda`; `fk_partido_local`; `fk_partido_visitante`; `ck_partido_selecciones` (local_id <> visitante_id).

El marcador no se guarda: se calcula con la cronología (ver sección 7).

Ejemplo: `(6, '2026-06-13', '21:00', '23:01:36', 'tiempo_regular', 2, 1, 13, 16)`.

#### 4.1.15 `formacion`

**Qué guarda.** Esquemas tácticos (13): 3-4-1-2, 3-4-3, 3-5-2, 4-1-2-3, 4-1-3-2, 4-1-4-1, 4-2-1-3, 4-2-3-1, 4-3-3, 4-4-2, 5-2-3, 5-3-2, 5-4-1. **Contexto.** `formacion_partido.formacion_id`. **Filas:** 13.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| formacion_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(10) | No | | UQ | Esquema, por ejemplo `4-3-3`. |

Constraints: `pk_formacion`; `uq_formacion_nombre`; `ck_formacion_nombre` (patrón `^[1-9](-[1-9]){2,4}$`).

Ejemplo: `(9, '4-3-3')`.

#### 4.1.16 `formacion_partido`

**Qué guarda.** La formación que usó cada selección en cada partido. **Contexto.** Tabla asociativa partido–selección–formación; `alineacion_partido` la muestra junto a los titulares. **Filas:** 208 (104 partidos x 2 equipos).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| partido_id | integer | No | | PK, FK→partido | Partido. |
| seleccion_id | integer | No | | PK, FK→seleccion | Selección. |
| formacion_id | integer | No | | FK→formacion | Formación usada. |

Constraints: `pk_formacion_partido` (partido_id, seleccion_id); `fk_formacion_partido_partido`; `fk_formacion_partido_seleccion`; `fk_formacion_partido_formacion`.

Ejemplo: `(3, 6, 10)` (partido 3, selección 6, 4-4-2).

#### 4.1.17 `estadistica`

**Qué guarda.** Catálogo de 39 estadísticas del FIFA Data Hub (Posesión, Goles dentro del área, Remates, Remates dentro del área, Goles esperados, Internadas por carril, Líneas de pase, Rupturas de línea, Faltas recibidas y cometidas, Pases, Centros, Paradas, etc.). Son las de la pestaña Estadísticas del centro de partidos que no salen de la cronología ni de otra estadística, más remates de cabeza y goles esperados, y 7 más que completan las pestañas Distribución, Defensa, Disciplina y Portería de Estadísticas del Equipo del torneo (presiones defensivas directas, tiempo de recuperación del balón, cambios de orientación intentados, faltas cometidas, paradas y acciones del portero dentro y fuera del área). No se guardan (se calculan): asistencias y tarjetas amarillas (eventos de jugadores en la cronología), goles fuera del área (goles de sus jugadores menos goles dentro) y remates fuera del área (remates menos remates dentro). **Contexto.** `estadistica_partido.estadistica_id`. **Filas:** 39.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| estadistica_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(50) | No | | UQ | Nombre de la estadística. |

Constraints: `pk_estadistica`; `uq_estadistica_nombre`.

Ejemplo: `(1, 'Posesión')`.

#### 4.1.18 `estadistica_partido`

**Qué guarda.** El valor de una estadística de una selección en un partido. **Contexto.** Datos del FIFA Data Hub (`/v1/stats/match/{id}/teams.json`). El M16 no trae las de seguimiento y esas filas no existen. La posesión se guarda en porcentaje y no suma 100: la FIFA deja aparte el balón disputado (`estadisticas_partido` lo muestra como "En disputa"). Las estadísticas que se pueden contar de la cronología (goles, encajados, autogoles, rojas, fueras de juego, córners, penales marcados, asistencias y amarillas) no se guardan, ni las que salen de restar otras dos (goles y remates fuera del área): las calcula `valores_partido`. **Filas:** 8,068.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| partido_id | integer | No | | PK, FK→partido | Partido. |
| estadistica_id | integer | No | | PK, FK→estadistica | Estadística. |
| seleccion_id | integer | No | | PK, FK→seleccion | Selección a la que corresponde. |
| valor | numeric(6,2) | No | | | Valor (0 o más). |

Constraints: `pk_estadistica_partido` (partido_id, estadistica_id, seleccion_id); `fk_estadistica_partido_partido`; `fk_estadistica_partido_estadistica`; `fk_estadistica_partido_seleccion`; `ck_estadistica_partido_valor` (>= 0).

Ejemplo: `(1, 1, 4, 36.09)` (partido 1, Posesión, selección 4).

#### 4.1.19 `cronologia`

**Qué guarda.** Cada evento de un partido en orden de ocurrencia (el orden lo da `cronologia_id`). **Contexto.** Es la tabla de la que se derivan los goles y otras estadísticas. Contiene los 9,675 eventos de la API de la FIFA, 2 tarjetas rojas por doble amarilla y 112 premios al final (jugador de cada partido y 8 premios del torneo, ligados a la final; `fuentes/premios.json`). La FIFA manda la doble amonestación como un solo evento; aquí son dos seguidos, `Segunda tarjeta amarilla` y `Tarjeta roja` (Embolo en M100 y Enzo Fernández en M104). `minuto` es nulo en eventos sin minuto (periodos, descanso, premios); `tiempo_agregado` es el minuto de añadido (nulo si no aplica). `entra_id` es la persona principal del evento (quien anota, recibe tarjeta, entra en una sustitución); `sale_id` solo se usa en sustituciones (quien sale). En los goles en propia puerta `entra_id` es el jugador que anotó en contra. **Filas:** 9,789.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| cronologia_id | serial | No | nextval | PK | Identificador; su orden es el orden cronológico. |
| partido_id | integer | No | | FK→partido | Partido. |
| evento_id | integer | No | | FK→evento | Tipo de evento. |
| periodo | periodo_partido | No | | | Periodo del partido en que ocurrió. |
| minuto | smallint | Sí | | | Minuto (0 a 150). |
| tiempo_agregado | smallint | Sí | | | Minutos de añadido (> 0). |
| entra_id | integer | Sí | | FK→personal_seleccion | Persona principal del evento. |
| sale_id | integer | Sí | | FK→personal_seleccion | Quien sale en una sustitución. |

Constraints: `pk_cronologia`; `fk_cronologia_partido`; `fk_cronologia_evento`; `fk_cronologia_entra`; `fk_cronologia_sale`; `ck_cronologia_minuto` (0 a 150); `ck_cronologia_tiempo_agregado` (> 0); `ck_cronologia_personas` (si hay `sale_id`, debe haber `entra_id` y ser distinto).

Ejemplo: `(23, 1, 7, 'primer_tiempo', 23, NULL, 56, NULL)` (tarjeta amarilla al jugador 56 en el minuto 23 del partido 1).

#### 4.1.20 `alineacion`

**Qué guarda.** Cada jugador que figuró en un partido (titular o suplente) con las puntuaciones del power ranking de la FIFA. **Contexto.** `ataque`, `creatividad` y `defensa` aplican a jugadores de campo; `defensa_porteria` y `con_posesion`, a arqueros (FIFA Data Hub, `/v1/powerranking/match/{id}.json`). Lo que no aplica y los suplentes que no entraron van en 0. El power ranking del torneo no se guarda: lo calcula `power_ranking_torneo` con el promedio de los partidos. **Filas:** 5,323 (2,288 titulares: 22 por partido).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| partido_id | integer | No | | PK, FK→partido | Partido. |
| personal_seleccion_id | integer | No | | PK, FK→jugador | Jugador. |
| titular | boolean | No | | | `true` si empezó como titular. |
| capitan | boolean | No | | | `true` si fue capitán. |
| ataque | numeric(4,2) | No | 0 | | Puntuación de ataque (0 a 10). |
| creatividad | numeric(4,2) | No | 0 | | Puntuación de creatividad (0 a 10). |
| defensa | numeric(4,2) | No | 0 | | Puntuación de defensa (0 a 10). |
| defensa_porteria | numeric(4,2) | No | 0 | | Defensa de la portería (arqueros, 0 a 10). |
| con_posesion | numeric(4,2) | No | 0 | | Con la posesión del balón (arqueros, 0 a 10). |

Constraints: `pk_alineacion` (partido_id, personal_seleccion_id); `fk_alineacion_partido`; `fk_alineacion_jugador`; `ck_alineacion_capitan` (el capitán es titular); `ck_alineacion_puntuacion` (las 5 puntuaciones entre 0 y 10).

Ejemplo: `(1, 36, true, false, 5.00, 6.09, 6.60, 0.00, 0.00)`.

#### 4.1.21 `arbitro`

**Qué guarda.** Los 169 oficiales que participaron. **Contexto.** `arbitraje`. Sin gafete FIFA. **Filas:** 169.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| arbitro_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | | Nombre(s). |
| apellido | varchar(100) | Sí | | | Apellido. |
| pais_id | integer | No | | FK→pais | Nacionalidad. |

Constraints: `pk_arbitro`; `fk_arbitro_pais`.

Ejemplo: `(6, 'Abdulrahman', 'Al Jassim', 155)` (Qatar).

#### 4.1.22 `arbitraje`

**Qué guarda.** Qué oficial tuvo qué rol en cada partido (8 por partido). **Contexto.** Tabla asociativa partido–árbitro–rol; `ficha_partido` la lista. **Filas:** 832 (104 x 8).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| partido_id | integer | No | | PK, FK→partido | Partido. |
| arbitro_id | integer | No | | PK, FK→arbitro | Oficial. |
| rol_id | integer | No | | FK→rol | Rol que cumplió. |

Constraints: `pk_arbitraje` (partido_id, arbitro_id); `fk_arbitraje_partido`; `fk_arbitraje_arbitro`; `fk_arbitraje_rol`.

Ejemplo: `(1, 85, 7)`.

### 4.2 Módulo Venta

#### 4.2.1 `categoria`

**Qué guarda.** Las 12 categorías de asiento: 7 normales (Categoría 1, 1 Delantera, 2, 2 Delantera, 3, 3 Delantera, 4) y 5 de hospitalidad (Pitchside Lounge, VIP, Trophy Lounge, Champions Club, FIFA Pavilion). **Contexto.** `hospitalidad = true` marca las 5 de hospitalidad. Esa bandera decide que una orden no mezcle hospitalidad con boletos normales y que los boletos de hospitalidad no se transfieran ni se revendan. Se usa en `bloque_categoria` (dónde está cada categoría en un partido) y en `catalogo_precio` (a qué precio). Fuente: `fuentes/catalogos.json` (soporte de boletos de la FIFA y On Location). **Filas:** 12.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| categoria_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(50) | No | | UQ | Nombre. |
| descripcion | varchar(300) | No | | | Descripción de la zona. |
| hospitalidad | boolean | No | false | | `true` si es de hospitalidad. |

Constraints: `pk_categoria`; `uq_categoria_nombre`.

Ejemplo: `(8, 'Pitchside Lounge', 'Salón a nivel de cancha con los asientos más cercanos al campo; el nivel compartido más alto.', true)`.

#### 4.2.2 `amenidad`

**Qué guarda.** 16 servicios de hospitalidad (Asiento preferente, Salón climatizado, Comida regional de chefs locales, Bebidas ilimitadas con y sin alcohol, Filtro de seguridad exclusivo, Concierge en el estadio, Regalo conmemorativo oficial, Menú halal y kosher a solicitud, Estaciones de cocina en vivo, Visita de exjugadores, Servicio de bebidas guiado por sumiller, Estaciones de menú temático, Menú de chef con ingredientes locales, Comida callejera regional, Programación antes y después del partido, Entretenimiento en vivo). **Contexto.** Se asignan a categorías con `categoria_amenidad`. **Filas:** 16.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| amenidad_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | UQ | Nombre de la amenidad. |

Constraints: `pk_amenidad`; `uq_amenidad_nombre`.

Ejemplo: `(2, 'Salón climatizado')`.

#### 4.2.3 `categoria_amenidad`

**Qué guarda.** Qué amenidades incluye cada categoría de hospitalidad (10, 11, 8, 9 y 11 amenidades en Pitchside Lounge, VIP, Trophy Lounge, Champions Club y FIFA Pavilion; en total 49 filas). Las categorías normales no tienen amenidades. **Filas:** 49.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| categoria_id | integer | No | | PK, FK→categoria | Categoría. |
| amenidad_id | integer | No | | PK, FK→amenidad | Amenidad. |

Constraints: `pk_categoria_amenidad` (categoria_id, amenidad_id); `fk_categoria_amenidad_categoria`; `fk_categoria_amenidad_amenidad`.

Ejemplo: `(8, 1)` (Pitchside Lounge incluye Asiento preferente).

#### 4.2.4 `tipo_boleto`

**Qué guarda.** Los 6 tipos de boleto base. No existe un tipo por sede o selección: la sede sale del estadio del partido y la selección, de quien lo juega. **Contexto.** Con `detalle_catalogo` define qué partidos se venden como cada tipo. **Filas:** 6.

| tipo_boleto_id | nombre | Qué es | Categorías | Fases |
|---:|---|---|---|---|
| 1 | Individual | Un partido. | 1 a 7 (normales) | 1 a 4 |
| 2 | Boleto de estadio | Paquete: los partidos de un estadio que trae el catálogo. | 1, 2 y 3 (sin Delantera) | Visa y anticipado (1 y 2) |
| 3 | Boleto de equipo | Paquete: los 3 partidos de grupos de una selección. | 1, 2 y 3 | Visa y anticipado |
| 4 | Single Match | Hospitalidad de un partido. | 5 de hospitalidad | Hospitalidad (5) |
| 5 | Venue Series | Paquete de hospitalidad con los partidos de un estadio. | 5 de hospitalidad | Hospitalidad |
| 6 | Follow My Team | Paquete de hospitalidad con los partidos de una selección (sin anfitriones). | 5 de hospitalidad | Hospitalidad |

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| tipo_boleto_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(50) | No | | UQ | Nombre del tipo. |

Constraints: `pk_tipo_boleto`; `uq_tipo_boleto_nombre`.

Ejemplo: `(5, 'Venue Series')`.

#### 4.2.5 `fase_venta`

**Qué guarda.** Las 5 fases de venta con su ventana de fechas. **Contexto.** `catalogo_precio.fase_venta_id`. `comprar` y `tg_detalle_orden` exigen que la fecha de la orden caiga dentro de la fase. La fase "Sorteo preferente de Visa" solo se paga con Visa (lo revisan `pagar` y `tg_transaccion`). **Filas:** 5.

| fase_venta_id | nombre | fecha_inicio | fecha_fin |
|---:|---|---|---|
| 1 | Sorteo preferente de Visa | 2025-09-10 | 2025-09-19 |
| 2 | Sorteo anticipado | 2025-10-27 | 2025-10-31 |
| 3 | Sorteo aleatorio | 2025-12-11 | 2026-01-13 |
| 4 | Venta de última hora | 2026-04-01 | 2026-07-19 |
| 5 | Hospitalidad | 2025-05-06 | 2026-07-19 |

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| fase_venta_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(100) | No | | UQ | Nombre de la fase. |
| fecha_inicio | date | No | | | Primer día de venta. |
| fecha_fin | date | No | | | Último día de venta. |

Constraints: `pk_fase_venta`; `uq_fase_venta_nombre`; `ck_fase_venta_fechas` (fecha_fin >= fecha_inicio).

Ejemplo: `(3, 'Sorteo aleatorio', '2025-12-11', '2026-01-13')`.

#### 4.2.6 `detalle_catalogo`

**Qué guarda.** Qué partidos se venden con cada tipo de boleto: una fila por tipo y partido. **Contexto.** Es el catálogo: `comprar` rechaza un partido que no esté aquí para el tipo pedido. Un "paquete" no tiene id propio: son las filas de su tipo que comparten estadio (Boleto de estadio, Venue Series) o selección (Boleto de equipo, Follow My Team). **Filas:** 555.

| tipo_boleto | filas |
|---|---:|
| Individual | 104 |
| Boleto de estadio | 84 |
| Boleto de equipo | 72 |
| Single Match | 103 |
| Venue Series | 104 |
| Follow My Team | 88 |

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| detalle_catalogo_id | serial | No | nextval | PK | Identificador. |
| tipo_boleto_id | integer | No | | FK→tipo_boleto, UQ (con partido_id) | Tipo de boleto. |
| partido_id | integer | No | | FK→partido, UQ (con tipo_boleto_id) | Partido. |

Constraints: `pk_detalle_catalogo`; `uq_detalle_catalogo_tipo_partido` (tipo_boleto_id, partido_id); `fk_detalle_catalogo_tipo_boleto`; `fk_detalle_catalogo_partido`.

Ejemplo: `(6, 1, 6)` (Individual, partido 6).

#### 4.2.7 `catalogo_precio`

**Qué guarda.** El precio de lista de un partido en una categoría y una fase para un tipo de boleto. **Contexto.** `detalle_orden.catalogo_precio_id` apunta aquí. `precio_base` es de lista; al comprar se copia a `detalle_orden.precio` (precio congelado). Los precios son aproximados en USD, calculados por `scraper/precios.js` con `fuentes/precios.json` (ver `PRECIOS.md`; el modelo de datos de ese archivo describe tablas anteriores). El trigger `tg_catalogo_precio` permite cambiar `precio_base` aunque haya órdenes, pero no borrar la fila ni cambiar su detalle de catálogo, categoría o fase si ya está en órdenes. **Filas:** 5,251 (Individual 2,840; Boleto de estadio 504; Boleto de equipo 432; Single Match 515; Venue Series 520; Follow My Team 440). Precio mínimo 60 y máximo 40,800 USD.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| catalogo_precio_id | serial | No | nextval | PK | Identificador. |
| detalle_catalogo_id | integer | No | | FK→detalle_catalogo, UQ | Tipo y partido. |
| categoria_id | integer | No | | FK→categoria, UQ | Categoría. |
| fase_venta_id | integer | No | | FK→fase_venta, UQ | Fase de venta. |
| precio_base | numeric(10,2) | No | | | Precio de lista en USD. |

Constraints: `pk_catalogo_precio`; `uq_catalogo_precio_detalle_categoria_fase` (detalle_catalogo_id, categoria_id, fase_venta_id); `fk_catalogo_precio_detalle_catalogo`; `fk_catalogo_precio_categoria`; `fk_catalogo_precio_fase_venta`; `ck_catalogo_precio_precio` (precio_base > 0).

Trigger: `tg_catalogo_precio` (BEFORE UPDATE OR DELETE, función `validar_catalogo_precio`).

Ejemplo: `(6, 1, 2, 2, 2255.00)` (Individual, partido 1, Categoría 1 Delantera, Sorteo anticipado).

#### 4.2.8 `bloque_categoria`

**Qué guarda.** Un bloque (sección) de un estadio en un partido, con su categoría y la puerta de ingreso. **Contexto.** Los bloques salen de los mapas oficiales de cada estadio (`fuentes/bloques.json`); la puerta de ingreso es inferida; el reparto de las suites entre las 5 categorías de hospitalidad es inventado. Un mismo bloque puede cambiar de categoría de un partido a otro (`validar_bloques_partido` lo audita). Es la liga entre `asiento` y `partido`. **Filas:** 49,602 (cada categoría tiene bloques en los 104 partidos, salvo Categoría 2 Delantera en 98 y Categoría 3 Delantera en 92: Toronto no tiene la primera y Seattle y Filadelfia no tienen la segunda).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| bloque_categoria_id | serial | No | nextval | PK | Identificador. |
| partido_id | integer | No | | FK→partido, UQ | Partido. |
| categoria_id | integer | No | | FK→categoria, UQ | Categoría del bloque en ese partido. |
| nombre | varchar(10) | No | | UQ | Código del bloque (por ejemplo `103`). |
| ingreso | varchar(20) | No | | | Puerta de ingreso (Puerta A a D, u otras; "Hospitalidad" para las suites). |

Constraints: `pk_bloque_categoria`; `uq_bloque_categoria_partido_nombre_categoria` (partido_id, nombre, categoria_id); `fk_bloque_categoria_partido`; `fk_bloque_categoria_categoria`.

Índice: `ix_bloque_categoria_partido_categoria` (partido_id, categoria_id).

Ejemplo: `(6, 1, 1, '103', 'Puerta A')`.

#### 4.2.9 `asiento`

**Qué guarda.** Cada asiento de cada partido (filas y números dentro de un bloque). **Contexto.** `37_genera_asiento.sql` los crea con `generate_series` a partir de plantillas de filas (`fuentes/filas.json`): por cada estadio la suma de los asientos de un partido iguala `capacidad_fifa`. Su estado cambia con la venta: `reservado` mientras la orden está pendiente, `ocupado` cuando se paga, de vuelta a `disponible` si la orden expira o se cancela. Hoy: 5,724,550 ocupados y 1,104,419 disponibles (ninguno reservado, porque no hay órdenes pendientes). 39,026 son accesibles. **Filas:** 6,828,969.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| asiento_id | serial | No | nextval | PK | Identificador. |
| bloque_categoria_id | integer | No | | FK→bloque_categoria, UQ | Bloque del partido. |
| fila | varchar(5) | No | | UQ | Fila (letra o número según el estadio). |
| numero | integer | No | | UQ | Número de asiento (> 0). |
| estado | estado_asiento | No | 'disponible' | | disponible, reservado u ocupado. |
| accesible | boolean | No | false | | `true` si es accesible. |

Constraints: `pk_asiento`; `uq_asiento_lugar` (bloque_categoria_id, fila, numero); `fk_asiento_bloque_categoria`; `ck_asiento_numero` (numero > 0).

Índice: `ix_asiento_disponible` (bloque_categoria_id, asiento_id) parcial `WHERE estado = 'disponible'`, para que `comprar` encuentre asientos libres rápido.

Triggers: `tg_asiento` (BEFORE INSERT/UPDATE/DELETE, `validar_asiento`).

Ejemplo: `(100, 2, 'I', 4, 'disponible', false)`.

#### 4.2.10 `cuenta`

**Qué guarda.** Compradores (cuentas de aficionados). **Contexto.** Son datos generados con semilla (`scraper/cuentas.js`, `fuentes/cuentas.json`), **no son personas reales**: se generan 4,500,000 de 62 países, se borran 243,032 que no compraron ni recibieron boletos y las demás se renumeran de 1 a 4,256,968 sin huecos. La contraseña va en texto plano (8 a 12 letras y dígitos, decisión de diseño del proyecto escolar). `pais` usa los nombres de la tabla `pais` y `aficionado_de` es una de las 48 selecciones. `genero` tiene las 4 opciones del registro de la FIFA: sale del nombre (masculino o femenino) salvo un supuesto de 1 % "otro" y 3 % "prefiero no decirlo" (hoy 2,041,945 masculino, 2,044,224 femenino, 42,834 otro y 127,965 prefiero no decirlo). Los procedimientos exigen que la cuenta sea mayor de 18 años a la fecha de la compra o del movimiento (`age(fecha, fecha_nacimiento)`), y el CHECK obliga a haber nacido antes del 01/04/2008. **Filas:** 4,256,968.

Formato (sin datos reales): `correo` con forma `nombre.apellido<id>@dominio`, contraseña alfanumérica de 8 a 12 caracteres, `nombre` y `apellido` según el país, `telefono` con lada del país, `direccion`, `codigo_postal` y `ciudad` coherentes con el país, `pais` (por ejemplo "EEUU") y `aficionado_de` (por ejemplo "Inglaterra").

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| cuenta_id | serial | No | nextval | PK | Identificador (1 a 4,256,968). |
| correo | varchar(150) | No | | UQ | Correo de acceso (generado). |
| contrasena | varchar(100) | No | | | Contraseña en texto plano, 8 a 12 letras y dígitos. |
| nombre | varchar(100) | No | | | Nombre. |
| apellido | varchar(100) | No | | | Apellido. |
| fecha_nacimiento | date | No | | | Fecha de nacimiento. |
| telefono | varchar(20) | No | | | Teléfono con lada. |
| direccion | varchar(200) | No | | | Calle y número. |
| codigo_postal | varchar(10) | No | | | Código postal. |
| ciudad | varchar(100) | No | | | Ciudad. |
| pais | varchar(100) | No | | | País de residencia (nombre como en `pais`). |
| aficionado_de | varchar(100) | No | | | Selección de la que es aficionado. |
| genero | genero_cuenta | No | | | Género, con las 4 opciones del registro de la FIFA: masculino, femenino, otro o prefiero no decirlo. |

Constraints: `pk_cuenta`; `uq_cuenta_correo`; `ck_cuenta_correo` (`correo LIKE '%_@_%._%'`); `ck_cuenta_contrasena` (`^[A-Za-z0-9]{8,12}$`); `ck_cuenta_mayor_de_edad` (fecha_nacimiento <= 2008-04-01).

Ejemplo: no se muestra una fila (son datos personales generados); el formato es el de arriba.

#### 4.2.11 `metodo_pago`

**Qué guarda.** Forma de pago y banco emisor: 22 combinaciones (Visa, Mastercard, Apple Pay, Google Pay con bancos de México, EEUU y Canadá, y HSBC). **Contexto.** `transaccion.metodo_pago_id`. Visa y Mastercard llevan `terminacion` (últimos 4 dígitos); Apple Pay y Google Pay, no. La preventa de Visa exige un método con `nombre = 'Visa'`. Fuente: `catalogos.json`. **Filas:** 22.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| metodo_pago_id | serial | No | nextval | PK | Identificador. |
| nombre | varchar(30) | No | | UQ (con emisor) | Visa, Mastercard, Apple Pay o Google Pay. |
| emisor | varchar(30) | No | | UQ (con nombre) | Banco emisor. |

Constraints: `pk_metodo_pago`; `uq_metodo_pago_nombre_emisor` (nombre, emisor).

Ejemplo: `(1, 'Visa', 'BBVA México')`.

#### 4.2.12 `orden`

**Qué guarda.** El carrito de una cuenta: una orden agrupa uno o varios detalles. **Contexto.** `comprar` la crea en `pendiente` con folio `FWC26-` + 8 dígitos (el `orden_id` con ceros a la izquierda). Pasa a `pagada` solo con una transacción aprobada; a `expirada` o `cancelada` con `liberar_orden`. Una orden es de un solo lado: solo boletos normales o solo hospitalidad. Solo cambia su `estado`; no se borra. El total no se guarda: es la suma de `detalle_orden.precio`. Las ventas reales son las órdenes 'pagada'. **Filas:** 1,530,274 (pagadas 1,453,481; expiradas 46,156; canceladas 30,637; sin pendientes). Rango de fechas: 2025-05-06 a 2026-07-19.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| orden_id | serial | No | nextval | PK | Identificador. |
| cuenta_id | integer | No | | FK→cuenta | Cuenta compradora. |
| fecha_hora | timestamp | No | | | Momento de la orden. |
| folio | varchar(20) | No | | UQ | Folio `FWC26-NNNNNNNN`. |
| estado | estado_orden | No | 'pendiente' | | pendiente, pagada, expirada o cancelada. |

Constraints: `pk_orden`; `uq_orden_folio`; `fk_orden_cuenta`; `ck_orden_folio` (`^FWC26-[0-9]{8}$`).

Índice: `ix_orden_cuenta` (cuenta_id, lo usa `tg_detalle_orden` para buscar los Boletos de equipo de la cuenta). Triggers: `tg_orden` (BEFORE INSERT/UPDATE/DELETE, `validar_orden`); `tg_orden_asientos` (AFTER UPDATE OF estado, `actualizar_asientos_orden`).

Ejemplo: `(74, 1935432, '2025-05-06 04:09:58', 'FWC26-00000074', 'pagada')`.

#### 4.2.13 `transaccion`

**Qué guarda.** Un intento de pago de una orden (`monto` = total de la orden). **Contexto.** Se crea con `pagar`. Un rechazo no cierra la orden: se puede reintentar con otro método (30 % de las órdenes sin pagar tuvieron antes un pago rechazado). Solo una puede estar aprobada por orden. No se modifica ni se borra. **Filas:** 1,622,197 (aprobadas 1,453,481; rechazadas 168,716). Suma aprobada: 4,451,225,440 USD.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| transaccion_id | serial | No | nextval | PK | Identificador. |
| orden_id | integer | No | | FK→orden | Orden que se paga. |
| metodo_pago_id | integer | No | | FK→metodo_pago | Método y banco. |
| fecha_hora | timestamp | No | | | Momento del pago (no antes de la orden). |
| numero_operacion | varchar(20) | No | | UQ | Número de operación de 12 dígitos. |
| monto | numeric(10,2) | No | | | Total cobrado; debe ser la suma de los detalles de la orden. |
| estado | estado_transaccion | No | | | aprobada o rechazada. |
| terminacion | char(4) | Sí | | | Últimos 4 dígitos de la tarjeta; nulo en Apple Pay y Google Pay (583,971 filas). |

Constraints: `pk_transaccion`; `uq_transaccion_numero_operacion`; `fk_transaccion_orden`; `fk_transaccion_metodo_pago`; `ck_transaccion_numero_operacion` (`^[0-9]{12}$`); `ck_transaccion_monto` (> 0); `ck_transaccion_terminacion` (`^[0-9]{4}$`).

Índice: `ix_transaccion_orden` (orden_id). Triggers: `tg_transaccion` (BEFORE INSERT/UPDATE/DELETE, `validar_transaccion`); `tg_transaccion_orden` (AFTER INSERT, `pagar_orden_transaccion`).

Ejemplo: `(74, 75, 1, '2025-05-06 04:17:34', '553317692932', 5200.00, 'aprobada', '9524')`.

#### 4.2.14 `detalle_orden`

**Qué guarda.** Una fila por asiento comprado en una orden, con el precio congelado. **Contexto.** El partido sale del `detalle_catalogo` del `catalogo_precio`. `precio` se copia de `catalogo_precio.precio_base` al comprar y el trigger lo revisa (si el precio de lista cambia después, el detalle no cambia). El total de la orden es la suma de estas filas. Un paquete (por ejemplo, un Boleto de estadio) se compra partido por partido: aquí queda un detalle por asiento en cada partido. No se modifica ni se borra (se cancela o expira la orden). **Filas:** 6,028,542 (5,724,550 de órdenes pagadas y 303,992 de expiradas o canceladas).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| detalle_orden_id | serial | No | nextval | PK | Identificador. |
| orden_id | integer | No | | FK→orden, UQ (con asiento_id) | Orden. |
| catalogo_precio_id | integer | No | | FK→catalogo_precio | Precio de lista (define partido, categoría y fase). |
| asiento_id | integer | No | | FK→asiento, UQ (con orden_id) | Asiento comprado. |
| precio | numeric(10,2) | No | | | Precio cobrado por el asiento (congelado). |

Constraints: `pk_detalle_orden`; `uq_detalle_orden_asiento` (orden_id, asiento_id); `fk_detalle_orden_orden`; `fk_detalle_orden_catalogo_precio`; `fk_detalle_orden_asiento`; `ck_detalle_orden_precio` (> 0).

Índices: `ix_detalle_orden_orden` (orden_id), `ix_detalle_orden_asiento` (asiento_id). Triggers: `tg_detalle_orden` (BEFORE, `validar_detalle_orden`); `tg_detalle_orden_reserva` (AFTER INSERT, `reservar_asiento_detalle`).

Ejemplo: `(228, 71, 4263, 6409138, 5725.00)`.

#### 4.2.15 `boleto`

**Qué guarda.** El boleto emitido por cada asiento de una orden pagada. **Contexto.** `pagar` lo inserta (uno por detalle) al aprobar el pago. El asiento es UNIQUE: un asiento solo tiene un boleto. No lleva dueño: el comprador es la cuenta de la orden y los cambios de dueño están en `movimiento` (ver `dueno_boleto`). No se modifica ni se borra. **Filas:** 5,724,550.

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| boleto_id | serial | No | nextval | PK | Identificador. |
| asiento_id | integer | No | | FK→asiento, UQ | Asiento del boleto. |
| transaccion_id | integer | No | | FK→transaccion | Pago aprobado que lo emitió. |
| folio | varchar(20) | No | | UQ | Folio `BOL26-NNNNNNNN`. |

Constraints: `pk_boleto`; `uq_boleto_asiento`; `uq_boleto_folio`; `fk_boleto_asiento`; `fk_boleto_transaccion`; `ck_boleto_folio` (`^BOL26-[0-9]{8}$`).

Índice: `ix_boleto_transaccion` (transaccion_id). Trigger: `tg_boleto` (BEFORE INSERT/UPDATE/DELETE, `validar_boleto`).

Ejemplo: `(212, 5461501, 71, 'BOL26-00000212')`.

#### 4.2.16 `movimiento`

**Qué guarda.** Transferencias (gratis) y reventas (con monto) de un boleto entre cuentas. **Contexto.** Se crea `pendiente` con `transferir` o `revender` y el destinatario la acepta o rechaza con `responder_movimiento`. Reglas: no aplica a hospitalidad, debe ocurrir después de la compra y antes del partido, solo un movimiento pendiente por boleto, y la cuenta de origen debe ser la dueña actual. Solo cambia `estado`. **Filas:** 11 (transferencias: 3 aceptadas, 1 rechazada, 1 pendiente; reventas: 4 aceptadas, 1 rechazada, 1 pendiente).

| Columna | Tipo | Nulo | Default | Llave | Descripción |
|---|---|---|---|---|---|
| movimiento_id | serial | No | nextval | PK | Identificador. |
| boleto_id | integer | No | | FK→boleto | Boleto que se mueve. |
| cuenta_origen_id | integer | No | | FK→cuenta | Dueño actual que cede el boleto. |
| cuenta_destino_id | integer | No | | FK→cuenta | Cuenta que lo recibe. |
| tipo_movimiento | tipo_movimiento | No | | | transferencia o reventa. |
| estado | estado_movimiento | No | | | pendiente, aceptada o rechazada. |
| monto | numeric(10,2) | No | | | 0 en transferencias; mayor a 0 en reventas. |
| fecha | timestamp | No | | | Momento del movimiento. |

Constraints: `pk_movimiento`; `fk_movimiento_boleto`; `fk_movimiento_cuenta_origen`; `fk_movimiento_cuenta_destino`; `ck_movimiento_cuentas` (origen <> destino); `ck_movimiento_monto` (reventa: monto > 0; transferencia: monto = 0).

Índice: `ix_movimiento_boleto` (boleto_id). Trigger: `tg_movimiento` (BEFORE INSERT/UPDATE/DELETE, `validar_movimiento`).

Ejemplo: `(1, 71, 949979, 1902427, 'transferencia', 'aceptada', 0.00, '2026-01-08 17:10:48')`.

---

## 5. Procedimientos y triggers de la venta

Toda compra y todo movimiento de los casos explícitos pasa por estos procedimientos (`esquema/03_venta.sql`) para que los datos sean congruentes. Los triggers son una segunda barrera: aunque alguien inserte directo, no se rompen las reglas. El relleno masivo (`39_genera_venta_masiva.sql`) se carga sin triggers y se revisa con `pruebas/validaciones.sql`.

### 5.1 Flujo de compra

```text
comprar(...)  ──> orden 'pendiente' + detalle_orden por asiento ──> asientos 'reservado'
     │
     ├── pagar(..., aprobada = true)  ──> transacción 'aprobada' ─> orden 'pagada' ─> asientos 'ocupado' ─> boletos
     ├── pagar(..., aprobada = false) ──> transacción 'rechazada' (la orden sigue pendiente; se reintenta)
     └── liberar_orden(orden, 'expirada' | 'cancelada') ──> asientos de vuelta a 'disponible'
```

### 5.2 `comprar`

`CALL comprar(p_cuenta_id, p_tipo_boleto_id, p_partido_id, p_categoria_id, p_fase_venta_id, p_cantidad, p_fecha_hora, INOUT p_orden_id)`

Compra boletos de **un** partido (un paquete se compra partido por partido, con el mismo `p_orden_id`). Pasos:

1. Verifica que la cuenta exista y sea mayor de 18 años en `p_fecha_hora`.
2. Verifica `p_cantidad >= 1`. No hay límite de boletos por orden.
3. Verifica que existan el tipo de boleto y la fase, y que la fecha caiga dentro de la fase.
4. Verifica que el partido esté en `detalle_catalogo` para ese tipo.
5. Si `p_orden_id` es nulo, crea la orden `pendiente` con folio `FWC26-` + id a 8 dígitos. Si no, reutiliza esa orden (debe ser de la misma cuenta, misma fecha y estar pendiente).
6. Busca el `catalogo_precio` del partido, categoría y fase; si no existe, falla. Verifica que el partido no haya empezado.
7. Toma los primeros `p_cantidad` asientos `disponible` de la categoría en ese partido (por bloque y `asiento_id`, con `FOR UPDATE SKIP LOCKED` para no chocar con otras compras); si no alcanzan, falla.
8. Inserta un `detalle_orden` por asiento con `precio = precio_base`. El trigger `tg_detalle_orden_reserva` pasa cada asiento a `reservado`.

### 5.3 `pagar`

`CALL pagar(p_orden_id, p_metodo_pago_id, p_fecha_hora, p_numero_operacion, p_terminacion, p_aprobada, INOUT p_transaccion_id)`

1. Verifica que la orden exista y esté `pendiente`, y que el pago no sea anterior a la orden.
2. Verifica que el método exista; si algún detalle es de la fase "Sorteo preferente de Visa", el método debe ser Visa.
3. Calcula el monto: `sum(detalle_orden.precio)` de la orden; si no hay detalles, falla.
4. Inserta la `transaccion` (aprobada o rechazada). Su trigger revisa el monto, la terminación y, si es aprobada, que no haya otra aprobada y que `paquete_completo` sea verdadero.
5. Si es aprobada: el trigger `tg_transaccion_orden` pasa la orden a `pagada` y `tg_orden_asientos` los asientos a `ocupado`; el procedimiento emite un `boleto` por detalle con folio `BOL26-` + id a 8 dígitos.
6. Si es rechazada: no cambia nada más; la orden sigue pendiente.

### 5.4 `liberar_orden`

`CALL liberar_orden(p_orden_id, p_estado)`. Solo acepta `expirada` o `cancelada`. Cambia la orden pendiente a ese estado (si no existe o no está pendiente, falla). `tg_orden_asientos` regresa a `disponible` los asientos `reservado` de sus detalles. Una orden con pago aprobado no se puede expirar ni cancelar.

### 5.5 `paquete_completo`

`paquete_completo(p_orden_id) → boolean`. Revisa que cada paquete de la orden esté completo. Considera los detalles de tipos distintos de Individual y Single Match:

- Boleto de estadio y Venue Series: el paquete es un estadio. Debe traer **todos** los partidos que el catálogo ofrece en ese tipo para ese estadio.
- Boleto de equipo y Follow My Team: el paquete es una selección. Debe traer todos los partidos del catálogo de esa selección en ese tipo. En Follow My Team no se cuentan las selecciones anfitrionas (México, Canadá, EEUU; se reconocen cruzando `seleccion.codigo` con `pais.codigo` y `anfitrion`).
- Además, todos los partidos del paquete deben llevar la misma cantidad de boletos.

La llama `validar_transaccion` al aprobar un pago.

### 5.6 `dueno_boleto`

`dueno_boleto(p_boleto_id) → integer`. Cuenta dueña actual: el `cuenta_destino_id` del último movimiento `aceptada` del boleto (por `fecha` y `movimiento_id`); si no hay, la cuenta de la orden (boleto → transaccion → orden).

### 5.7 `registrar_movimiento`, `transferir`, `revender`, `responder_movimiento`

- `registrar_movimiento(p_boleto_id, p_destino_id, p_tipo, p_monto, p_fecha, INOUT p_movimiento_id)`: auxiliar que usan `transferir` y `revender`. Valida que el boleto exista y **no sea de hospitalidad**, que `p_fecha` esté entre la compra y el inicio del partido, que no haya otro movimiento pendiente en el boleto, que la fecha sea posterior al último movimiento, que la cuenta destino exista y que sea distinta de la dueña actual. Inserta el movimiento `pendiente` con `cuenta_origen_id = dueno_boleto(boleto)`.
- `transferir(p_boleto_id, p_destino_id, p_fecha, INOUT p_movimiento_id)`: llama a `registrar_movimiento` con tipo `transferencia` y monto 0.
- `revender(p_boleto_id, p_destino_id, p_monto, p_fecha, INOUT p_movimiento_id)`: igual con tipo `reventa`; el monto debe ser mayor a 0.
- `responder_movimiento(p_movimiento_id, p_aceptar)`: pasa un movimiento `pendiente` a `aceptada` o `rechazada`. Si no existe o ya no está pendiente, falla. Al aceptarse, `dueno_boleto` devuelve la cuenta destino.

### 5.8 Triggers y funciones `validar_<tabla>`

| Trigger | Tabla y momento | Función | Qué hace |
|---|---|---|---|
| `tg_orden` | orden, BEFORE INSERT/UPDATE/DELETE | `validar_orden` | Si no trae `folio`, lo arma con su id. No se borra. Una orden nueva empieza `pendiente` y su cuenta debe ser mayor de edad en la fecha. De una orden solo cambia el estado; las órdenes no pendientes ya no cambian. Para pasar a `pagada` necesita una transacción aprobada; para `expirada` o `cancelada`, no debe tener una aprobada. |
| `tg_orden_asientos` | orden, AFTER UPDATE OF estado | `actualizar_asientos_orden` | Orden `pagada`: sus asientos pasan a `ocupado`. `expirada` o `cancelada`: los `reservado` vuelven a `disponible`. |
| `tg_detalle_orden` | detalle_orden, BEFORE INSERT/UPDATE/DELETE | `validar_detalle_orden` | Si no trae `asiento_id`, toma el primero disponible del partido y la categoría de su `catalogo_precio`; si no trae `precio`, pone el `precio_base`. No se borra ni modifica. La orden debe estar `pendiente` y sin intentos de pago. El asiento debe ser del partido y la categoría de su `catalogo_precio` y estar `disponible`. La fecha de la orden debe caer dentro de la fase y antes del inicio del partido. `precio` debe ser igual al `precio_base`. La orden no mezcla hospitalidad con boletos normales. Una cuenta solo tiene Boleto de equipo de una selección (en sus órdenes pendientes o pagadas), y en las fases del Boleto de equipo (antes del sorteo final) no lo combina con Boleto de estadio ni con individuales de fase de grupos, como en la venta de la FIFA. En boletos normales, una cuenta solo tiene un partido por día (la hospitalidad no cuenta). |
| `tg_detalle_orden_reserva` | detalle_orden, AFTER INSERT | `reservar_asiento_detalle` | Pasa el asiento de `disponible` a `reservado`; si ya no está disponible, falla. |
| `tg_transaccion` | transaccion, BEFORE INSERT/UPDATE/DELETE | `validar_transaccion` | Llena lo que venga nulo: `monto` (suma de los detalles), `numero_operacion` (su id a 12 dígitos), `fecha_hora` (la de la orden) y `estado` (`aprobada`). Solo se inserta (no se modifica ni borra). La orden debe estar pendiente y el pago no ser anterior a ella, ni posterior al cierre de su fase o al inicio de alguno de sus partidos. `monto` debe ser igual a la suma de `detalle_orden.precio`. Solo Visa y Mastercard llevan `terminacion`. La fase de Visa exige método Visa. Si es aprobada: no puede haber otra aprobada y `paquete_completo` debe ser verdadero. |
| `tg_transaccion_orden` | transaccion, AFTER INSERT | `pagar_orden_transaccion` | Si la transacción es aprobada, pasa su orden a `pagada`. |
| `tg_boleto` | boleto, BEFORE INSERT/UPDATE/DELETE | `validar_boleto` | Si no trae `folio`, lo arma con su id. Solo se inserta. Necesita una transacción aprobada de una orden pagada, que el asiento esté en esa orden y que esté `ocupado`. |
| `tg_asiento` | asiento, BEFORE INSERT/UPDATE/DELETE | `validar_asiento` | Un asiento nuevo empieza `disponible` y su fila y número no existen ya en otra categoría del mismo bloque y partido; solo se borra si está disponible. De un asiento solo cambia el estado: disponible → reservado (desde una orden pendiente), reservado → ocupado (su orden está pagada), reservado → disponible (ninguna orden pendiente o pagada lo retiene). Otras transiciones fallan. |
| `tg_movimiento` | movimiento, BEFORE INSERT/UPDATE/DELETE | `validar_movimiento` | No se borra; en UPDATE solo cambia el estado (pendiente → aceptada o rechazada). Un movimiento nuevo empieza `pendiente`; revisa monto según tipo, que no sea hospitalidad, fecha entre compra y partido, un solo pendiente, fecha posterior al último movimiento y que el origen sea el dueño actual. Una reventa de un residente de México o de un partido en Toronto no pasa del precio original. |
| `tg_catalogo_precio` | catalogo_precio, BEFORE UPDATE/DELETE | `validar_catalogo_precio` | Si el precio ya está en alguna orden, no se borra ni cambia su detalle de catálogo, categoría o fase; el `precio_base` sí se puede cambiar. |

Índices del módulo (`03_venta.sql`): `ix_asiento_disponible`, `ix_detalle_orden_orden`, `ix_movimiento_boleto`, `ix_bloque_categoria_partido_categoria`, `ix_detalle_orden_asiento`, `ix_transaccion_orden`, `ix_boleto_transaccion`, `ix_orden_cuenta`.

### 5.9 Reglas de negocio resumidas

- Una orden es de un solo lado: solo boletos normales o solo hospitalidad.
- Hospitalidad no se transfiere ni se revende, y se vende como Single Match y Venue Series (y Follow My Team) en la fase Hospitalidad.
- No hay límite de boletos por orden ni Match Series.
- Fase "Sorteo preferente de Visa": solo se paga con Visa; en las demás fases Visa es un método más (como en la venta real de la FIFA).
- El pago, igual que la orden, cae dentro de la fase de venta de sus boletos y antes de que empiece cualquiera de sus partidos.
- Un asiento tiene a lo más un boleto; un asiento de una orden expirada o cancelada vuelve a comprarse después de cerrarse esa orden.
- Mayoría de edad: 18 años a la fecha de la orden.

---

## 6. Funciones de consulta

Definidas en `esquema/02_funciones.sql` (se cargan al final). El detalle de verificación contra el sitio de la FIFA está en `datos_semilla/documentacion/FUNCIONES.md`. `p_partido_id` es el número de partido (1 a 104).

| Función | Devuelve |
|---|---|
| `nombre_fifa(nombre, apellido)` | `text`: nombre con el apellido en mayúsculas (`Lionel MESSI`); si no hay apellido, todo el nombre en mayúsculas. |
| `minuto_evento(minuto, tiempo_agregado)` | `text`: minuto como `90'` o `90'+2'`. |
| `goles_seleccion(partido_id, seleccion_id)` | `integer`: goles de una selección en un partido, desde la cronología (sin tanda de penales). |
| `valores_partido(partido_id)` | tabla `(seleccion_id, nombre, valor)`: las estadísticas guardadas de `estadistica_partido` más 7 calculadas de la cronología (Goles, Encajados, Autogoles, Penales marcados, Tarjetas rojas, Fueras de juego, Saques de esquina). |
| `cronologia_partido(partido_id)` | tabla `(minuto, evento, detalle, seleccion)`: eventos del partido del más reciente al más antiguo, como el sitio de la FIFA. |
| `ficha_partido(partido_id)` | tabla `(dato, valor)`: partido (grupo o ronda y número), fecha y hora, resultado (con prórroga o penales), competición, estadio, ciudad y los árbitros por rol. |
| `estadisticas_partido(partido_id)` | tabla `(seccion, estadistica, local, valor_local, visitante, valor_visitante)`: las estadísticas del partido por sección (Ataque, Gol, Remates a puerta, Internadas, Líneas de pase, Ruptura de líneas, Disciplina, Distribución, Jugadas a balón parado, Defensa), con posesión y "En disputa". |
| `power_ranking_partido(partido_id)` | tabla `(puesto, jugador, seleccion, ataque, creatividad, defensa)`: jugadores de campo ordenados por ataque. |
| `power_ranking_guardametas_partido(partido_id)` | tabla `(puesto, jugador, seleccion, defensa_porteria, con_posesion)`: arqueros ordenados por defensa de la portería. |
| `alineacion_partido(partido_id, titulares = true)` | tabla `(seleccion, formacion, linea, dorsal, jugador, capitan, tarjetas, cambio)`: titulares o suplentes con su formación, tarjetas y sustituciones. |
| `clasificacion_grupo(grupo = NULL)` | tabla `(grupo, puesto, equipo, pj, g, e, p, gf, gc, dg, pcd, pts, resultados)`: tabla de posiciones de la fase de grupos (un grupo o todos); usa partidos terminados. |
| `power_ranking_torneo(seleccion = NULL)` | tabla `(puesto, jugador, seleccion, partidos, ataque, creatividad, defensa)`: promedio de los partidos del jugador (mínimo 2 partidos); opcionalmente de una selección. |
| `power_ranking_guardametas_torneo(seleccion = NULL)` | tabla de arqueros con el promedio de `defensa_porteria` y `con_posesion` en el torneo. |
| `estadisticas_equipo_torneo(seleccion = NULL)` | tabla `(puesto, equipo, goles, asistencias, remates, remates_a_puerta, tiros_fuera, efectividad, tiros_dentro_area, tiros_fuera_area, remates_de_cabeza, goles_esperados)`: suma de las estadísticas de cada equipo en sus partidos. |
| `validar_bloques_partido(estadio_id = NULL)` | tabla `(estadio, partido, bloques, bloques_estadio, faltan, sobran, cambios_categoria, resultado)`: audita que los bloques de cada partido de un estadio sean los del estadio y que cambien de categoría de forma razonable; `resultado` es `OK` o `REVISAR`. |

Funciones de la venta (en `03_venta.sql`): `dueno_boleto` y `paquete_completo` (sección 5), además de las funciones de trigger `validar_orden`, `validar_detalle_orden`, `reservar_asiento_detalle`, `actualizar_asientos_orden`, `validar_transaccion`, `pagar_orden_transaccion`, `validar_boleto`, `validar_asiento`, `validar_movimiento` y `validar_catalogo_precio`.

---

## 7. Datos derivados que no se guardan

| Dato | Cómo se calcula |
|---|---|
| Goles de una selección en un partido | Con `cronologia`: eventos `Gol` y `Gol de penal` cuyo `entra_id` pertenece a esa selección (`personal_seleccion.seleccion_id`), más `Gol en propia puerta` cuyo `entra_id` pertenece al rival. No se cuenta el periodo `tanda_penales`. Es `goles_seleccion(partido_id, seleccion_id)`. |
| Marcador de un partido | `goles_seleccion` del local y del visitante (así lo arma `ficha_partido`). Los penales de la tanda no entran al marcador; `partido.definicion` indica si se definió en prórroga o penales. |
| Goles encajados, autogoles, rojas, fueras de juego, córners, penales marcados | También de la cronología (`valores_partido`): exactos en los 208 equipo-partido. Las rojas cuentan `Tarjeta roja` solo de jugadores (la doble amarilla ya trae la suya). |
| Estado del partido (jugado o no) | `partido.hora_termino IS NOT NULL` (la cronología trae el evento "Final de partido"). |
| Tabla de posiciones | `clasificacion_grupo`: puntos = 3 x ganados + empatados; diferencia de goles = gf - gc; se calcula con los marcadores de los partidos de grupos terminados. |
| Power ranking del torneo | Promedio de `alineacion` por jugador (mínimo 2 partidos); no hay tabla. |
| Estadísticas del equipo en el torneo | Suma de `estadistica_partido` por selección (`estadisticas_equipo_torneo`). |
| Total de una orden | `sum(detalle_orden.precio)` de la orden. Es el `monto` que debe tener la transacción aprobada. |
| Boletos por orden | Uno por detalle; los boletos de una orden son los de su transacción aprobada (`boleto.transaccion_id`). |
| Dueño actual de un boleto | `dueno_boleto(boleto_id)`: destino del último movimiento `aceptada`; si no hay, la cuenta de la orden. |
| Partido, categoría y fase de un detalle | Del `catalogo_precio` (fase y categoría) y de su `detalle_catalogo` (partido y tipo). |
| Paquete (estadio o selección) | No tiene id. Son las filas de `detalle_catalogo` de un tipo que comparten estadio (partido → estadio) o selección (partido → local o visitante). |
| Asientos libres de una categoría y partido | `asiento` con `estado = 'disponible'` unido a `bloque_categoria` por partido y categoría. |
| Porcentaje vendido de una categoría | Asientos `ocupado` entre total de asientos de sus bloques en el partido (entre 80 % y 90 % por diseño). |
| Hospitalidad de un boleto | `categoria.hospitalidad` de la categoría de su bloque (boleto → asiento → bloque_categoria → categoria). |
