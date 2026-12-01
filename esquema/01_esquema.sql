DROP TABLE IF EXISTS puntuacion_jugador, estadistica_partido, movimiento, boleto, detalle_orden, orden, cuenta,
    hospitalidad_partido, oferta_hospitalidad, hospitalidad, oferta_boleto_partido, oferta_boleto, oferta_precio, precio_producto, bloque_categoria, asiento, bloque,
    arbitraje, arbitro, alineacion, cronologia, partido, partido_venta,
    cuerpo_tecnico, jugador, personal_seleccion, estadio, ciudad_sede, anfitrion,
    seleccion, ronda, grupo, pais,
    nivel_amenidad, nivel_version,
    nivel, amenidad, paquete, categoria, fase_venta, evento, rol CASCADE;
DROP TYPE IF EXISTS posicion_jugador, cargo_cuerpo_tecnico, version_nivel, periodo_partido, definicion_partido,
    tipo_movimiento, estado_movimiento, estado_asiento, metodo_pago, tipo_boleto;

CREATE TYPE posicion_jugador AS ENUM ('arquero', 'defensor', 'mediocampista', 'delantero');
CREATE TYPE cargo_cuerpo_tecnico AS ENUM ('director_tecnico', 'auxiliar_tecnico', 'entrenador_porteros', 'preparador_fisico',
    'fisioterapeuta', 'masajista', 'jefe_de_equipo', 'otro');
CREATE TYPE version_nivel AS ENUM ('estandar', 'plus');
CREATE TYPE periodo_partido AS ENUM ('antes_del_partido', 'primer_tiempo', 'descanso', 'segundo_tiempo',
    'antes_de_prorroga', 'prorroga_primer_tiempo', 'descanso_prorroga', 'prorroga_segundo_tiempo',
    'antes_de_penales', 'tanda_penales', 'fin_del_partido');
CREATE TYPE definicion_partido AS ENUM ('tiempo_regular', 'prorroga', 'penales');
CREATE TYPE tipo_movimiento AS ENUM ('transferencia', 'reventa');
CREATE TYPE estado_movimiento AS ENUM ('pendiente', 'aceptada', 'rechazada');
CREATE TYPE estado_asiento AS ENUM ('disponible', 'ocupado');
CREATE TYPE metodo_pago AS ENUM ('visa', 'mastercard', 'apple_pay', 'google_pay');
CREATE TYPE tipo_boleto AS ENUM ('partido_individual', 'estadio', 'equipo');

CREATE TABLE pais (
    pais_id     serial,
    codigo      char(3)      NOT NULL,
    nombre      varchar(100) NOT NULL
);

CREATE TABLE anfitrion (
    anfitrion_id  serial,
    pais_id       integer NOT NULL
);

CREATE TABLE grupo (
    grupo_id  serial,
    nombre    char(1) NOT NULL
);

CREATE TABLE ronda (
    ronda_id         serial,
    nombre           varchar(50) NOT NULL,
    orden            smallint    NOT NULL,
    es_eliminatoria  boolean     NOT NULL
);

CREATE TABLE seleccion (
    seleccion_id  serial,
    nombre        varchar(100) NOT NULL,
    codigo        char(3)      NOT NULL,
    grupo_id      integer      NOT NULL
);

CREATE TABLE ciudad_sede (
    ciudad_sede_id  serial,
    nombre          varchar(100) NOT NULL,
    anfitrion_id    integer      NOT NULL
);

CREATE TABLE estadio (
    estadio_id      serial,
    nombre          varchar(100) NOT NULL,
    nombre_fifa     varchar(100) NOT NULL,
    capacidad       integer      NOT NULL,
    capacidad_fifa  integer      NOT NULL,
    direccion       varchar(200) NOT NULL,
    municipio       varchar(100) NOT NULL,
    estado          varchar(100) NOT NULL,
    codigo_postal   varchar(10)  NOT NULL,
    ciudad_sede_id  integer      NOT NULL
);

CREATE TABLE personal_seleccion (
    personal_seleccion_id  serial,
    nombre                 varchar(100) NOT NULL,
    apellido               varchar(100),
    fecha_nacimiento       date         NOT NULL,
    seleccion_id           integer      NOT NULL
);

CREATE TABLE jugador (
    personal_seleccion_id  integer          NOT NULL,
    posicion               posicion_jugador NOT NULL,
    dorsal                 smallint         NOT NULL
);

CREATE TABLE cuerpo_tecnico (
    personal_seleccion_id  integer              NOT NULL,
    pais_id                integer              NOT NULL,
    cargo                  cargo_cuerpo_tecnico NOT NULL
);

CREATE TABLE nivel (
    nivel_id     serial,
    nombre       varchar(50)  NOT NULL,
    descripcion  varchar(300) NOT NULL
);

CREATE TABLE amenidad (
    amenidad_id  serial,
    nombre       varchar(100) NOT NULL
);

CREATE TABLE nivel_amenidad (
    nivel_id     integer NOT NULL,
    amenidad_id  integer NOT NULL
);

CREATE TABLE paquete (
    paquete_id   serial,
    nombre       varchar(50)  NOT NULL,
    descripcion  varchar(300) NOT NULL
);

CREATE TABLE categoria (
    categoria_id  serial,
    nombre        varchar(50)  NOT NULL,
    descripcion   varchar(300) NOT NULL
);

CREATE TABLE fase_venta (
    fase_venta_id  serial,
    nombre         varchar(100) NOT NULL,
    fecha_inicio   date         NOT NULL,
    fecha_fin      date         NOT NULL
);

CREATE TABLE evento (
    evento_id  serial,
    nombre     varchar(50) NOT NULL
);

CREATE TABLE rol (
    rol_id  serial,
    nombre  varchar(50) NOT NULL
);

CREATE TABLE partido_venta (
    partido_venta_id  serial,
    fecha             date    NOT NULL,
    estadio_id        integer NOT NULL,
    ronda_id          integer NOT NULL
);

CREATE TABLE partido (
    partido_id           serial,
    partido_venta_id     integer     NOT NULL,
    hora_inicio          time        NOT NULL,
    hora_termino         time,
    definicion           definicion_partido,
    asistencia           integer,
    local_id             integer,
    visitante_id         integer,
    plantilla_local      varchar(10),
    plantilla_visitante  varchar(10),
    posesion_local       numeric(5,2),
    posesion_visitante   numeric(5,2)
);

CREATE TABLE cronologia (
    cronologia_id    serial,
    partido_id       integer         NOT NULL,
    evento_id        integer         NOT NULL,
    periodo          periodo_partido NOT NULL,
    minuto           smallint,
    tiempo_agregado  smallint,
    entra_id         integer,
    sale_id          integer
);

CREATE TABLE alineacion (
    partido_id             integer NOT NULL,
    personal_seleccion_id  integer NOT NULL,
    titular                boolean      NOT NULL,
    capitan                boolean      NOT NULL,
    ataque                 numeric(4,2) NOT NULL DEFAULT 0,
    creatividad            numeric(4,2) NOT NULL DEFAULT 0,
    defensa                numeric(4,2) NOT NULL DEFAULT 0,
    defensa_porteria       numeric(4,2) NOT NULL DEFAULT 0,
    con_posesion           numeric(4,2) NOT NULL DEFAULT 0
);

CREATE TABLE arbitro (
    arbitro_id  serial,
    nombre      varchar(100) NOT NULL,
    apellido    varchar(100),
    pais_id     integer      NOT NULL
);

CREATE TABLE arbitraje (
    partido_id  integer NOT NULL,
    arbitro_id  integer NOT NULL,
    rol_id      integer NOT NULL
);

CREATE TABLE asiento (
    asiento_id           serial,
    bloque_categoria_id  integer        NOT NULL,
    oferta_precio_id     integer        NOT NULL,
    fila                 varchar(5)     NOT NULL,
    numero               integer        NOT NULL,
    estado               estado_asiento NOT NULL DEFAULT 'disponible',
    accesible            boolean        NOT NULL DEFAULT false
);

CREATE TABLE bloque_categoria (
    bloque_categoria_id  serial,
    partido_venta_id     integer     NOT NULL,
    categoria_id         integer     NOT NULL,
    nombre               varchar(10) NOT NULL
);

CREATE TABLE oferta_precio (
    oferta_precio_id  serial,
    precio            numeric(10,2) NOT NULL
);

CREATE TABLE oferta_boleto (
    oferta_precio_id  integer     NOT NULL,
    tipo_boleto       tipo_boleto NOT NULL,
    categoria_id      integer     NOT NULL,
    fase_venta_id     integer     NOT NULL
);

CREATE TABLE oferta_boleto_partido (
    oferta_precio_id  integer NOT NULL,
    partido_venta_id  integer NOT NULL
);

CREATE TABLE oferta_hospitalidad (
    oferta_precio_id  integer       NOT NULL,
    nivel_id          integer       NOT NULL,
    paquete_id        integer       NOT NULL,
    version           version_nivel NOT NULL,
    nombre            varchar(150)  NOT NULL
);

CREATE TABLE hospitalidad_partido (
    oferta_precio_id  integer NOT NULL,
    partido_venta_id  integer NOT NULL
);

CREATE TABLE cuenta (
    cuenta_id         serial,
    correo            varchar(150) NOT NULL,
    nombre            varchar(100) NOT NULL,
    apellido          varchar(100) NOT NULL,
    fecha_nacimiento  date         NOT NULL,
    telefono          varchar(20)  NOT NULL,
    direccion         varchar(200) NOT NULL,
    codigo_postal     varchar(10)  NOT NULL,
    ciudad            varchar(100) NOT NULL,
    pais              varchar(100) NOT NULL
);

CREATE TABLE orden (
    orden_id    serial,
    cuenta_id   integer     NOT NULL,
    fecha_hora  timestamp   NOT NULL,
    folio       varchar(20) NOT NULL,
    metodo_pago metodo_pago NOT NULL
);

CREATE TABLE detalle_orden (
    detalle_orden_id  serial,
    orden_id          integer       NOT NULL,
    oferta_precio_id  integer       NOT NULL,
    cantidad          smallint      NOT NULL,
    precio_unitario   numeric(10,2) NOT NULL
);

CREATE TABLE boleto (
    boleto_id         serial,
    detalle_orden_id  integer NOT NULL,
    asiento_id        integer NOT NULL
);

CREATE TABLE movimiento (
    movimiento_id      serial,
    boleto_id          integer           NOT NULL,
    cuenta_origen_id   integer           NOT NULL,
    cuenta_destino_id  integer           NOT NULL,
    tipo_movimiento    tipo_movimiento   NOT NULL,
    estado             estado_movimiento NOT NULL,
    monto              numeric(10,2)     NOT NULL,
    fecha              timestamp         NOT NULL
);

ALTER TABLE pais                 ADD CONSTRAINT pk_pais                 PRIMARY KEY (pais_id);
ALTER TABLE anfitrion            ADD CONSTRAINT pk_anfitrion            PRIMARY KEY (anfitrion_id);
ALTER TABLE grupo                ADD CONSTRAINT pk_grupo                PRIMARY KEY (grupo_id);
ALTER TABLE ronda                ADD CONSTRAINT pk_ronda                PRIMARY KEY (ronda_id);
ALTER TABLE seleccion            ADD CONSTRAINT pk_seleccion            PRIMARY KEY (seleccion_id);
ALTER TABLE ciudad_sede          ADD CONSTRAINT pk_ciudad_sede          PRIMARY KEY (ciudad_sede_id);
ALTER TABLE estadio              ADD CONSTRAINT pk_estadio              PRIMARY KEY (estadio_id);
ALTER TABLE personal_seleccion   ADD CONSTRAINT pk_personal_seleccion   PRIMARY KEY (personal_seleccion_id);
ALTER TABLE jugador              ADD CONSTRAINT pk_jugador              PRIMARY KEY (personal_seleccion_id);
ALTER TABLE cuerpo_tecnico       ADD CONSTRAINT pk_cuerpo_tecnico       PRIMARY KEY (personal_seleccion_id);
ALTER TABLE nivel                ADD CONSTRAINT pk_nivel                PRIMARY KEY (nivel_id);
ALTER TABLE amenidad             ADD CONSTRAINT pk_amenidad             PRIMARY KEY (amenidad_id);
ALTER TABLE nivel_amenidad       ADD CONSTRAINT pk_nivel_amenidad       PRIMARY KEY (nivel_id, amenidad_id);
ALTER TABLE paquete              ADD CONSTRAINT pk_paquete              PRIMARY KEY (paquete_id);
ALTER TABLE categoria            ADD CONSTRAINT pk_categoria            PRIMARY KEY (categoria_id);
ALTER TABLE fase_venta           ADD CONSTRAINT pk_fase_venta           PRIMARY KEY (fase_venta_id);
ALTER TABLE evento               ADD CONSTRAINT pk_evento               PRIMARY KEY (evento_id);
ALTER TABLE rol                  ADD CONSTRAINT pk_rol                  PRIMARY KEY (rol_id);
ALTER TABLE partido_venta        ADD CONSTRAINT pk_partido_venta        PRIMARY KEY (partido_venta_id);
ALTER TABLE partido              ADD CONSTRAINT pk_partido              PRIMARY KEY (partido_id);
ALTER TABLE cronologia           ADD CONSTRAINT pk_cronologia           PRIMARY KEY (cronologia_id);
ALTER TABLE alineacion           ADD CONSTRAINT pk_alineacion           PRIMARY KEY (partido_id, personal_seleccion_id);
ALTER TABLE arbitro              ADD CONSTRAINT pk_arbitro              PRIMARY KEY (arbitro_id);
ALTER TABLE arbitraje            ADD CONSTRAINT pk_arbitraje            PRIMARY KEY (partido_id, arbitro_id);
ALTER TABLE asiento              ADD CONSTRAINT pk_asiento              PRIMARY KEY (asiento_id);
ALTER TABLE bloque_categoria     ADD CONSTRAINT pk_bloque_categoria     PRIMARY KEY (bloque_categoria_id);
ALTER TABLE oferta_precio      ADD CONSTRAINT pk_oferta_precio             PRIMARY KEY (oferta_precio_id);
ALTER TABLE oferta_boleto         ADD CONSTRAINT pk_oferta_boleto         PRIMARY KEY (oferta_precio_id);
ALTER TABLE oferta_boleto_partido ADD CONSTRAINT pk_oferta_boleto_partido PRIMARY KEY (oferta_precio_id, partido_venta_id);
ALTER TABLE oferta_hospitalidad  ADD CONSTRAINT pk_oferta_hospitalidad  PRIMARY KEY (oferta_precio_id);
ALTER TABLE hospitalidad_partido ADD CONSTRAINT pk_hospitalidad_partido PRIMARY KEY (oferta_precio_id, partido_venta_id);
ALTER TABLE cuenta               ADD CONSTRAINT pk_cuenta               PRIMARY KEY (cuenta_id);
ALTER TABLE orden                ADD CONSTRAINT pk_orden                PRIMARY KEY (orden_id);
ALTER TABLE detalle_orden        ADD CONSTRAINT pk_detalle_orden        PRIMARY KEY (detalle_orden_id);
ALTER TABLE boleto               ADD CONSTRAINT pk_boleto               PRIMARY KEY (boleto_id);
ALTER TABLE movimiento           ADD CONSTRAINT pk_movimiento           PRIMARY KEY (movimiento_id);

ALTER TABLE pais          ADD CONSTRAINT uq_pais_codigo          UNIQUE (codigo);
ALTER TABLE anfitrion     ADD CONSTRAINT uq_anfitrion_pais       UNIQUE (pais_id);
ALTER TABLE grupo         ADD CONSTRAINT uq_grupo_nombre         UNIQUE (nombre);
ALTER TABLE ronda         ADD CONSTRAINT uq_ronda_nombre         UNIQUE (nombre);
ALTER TABLE ronda         ADD CONSTRAINT uq_ronda_orden          UNIQUE (orden);
ALTER TABLE seleccion     ADD CONSTRAINT uq_seleccion_codigo     UNIQUE (codigo);
ALTER TABLE seleccion     ADD CONSTRAINT uq_seleccion_nombre     UNIQUE (nombre);
ALTER TABLE ciudad_sede   ADD CONSTRAINT uq_ciudad_sede_nombre   UNIQUE (nombre);
ALTER TABLE estadio       ADD CONSTRAINT uq_estadio_nombre       UNIQUE (nombre);
ALTER TABLE estadio       ADD CONSTRAINT uq_estadio_nombre_fifa  UNIQUE (nombre_fifa);
ALTER TABLE nivel         ADD CONSTRAINT uq_nivel_nombre         UNIQUE (nombre);
ALTER TABLE amenidad      ADD CONSTRAINT uq_amenidad_nombre      UNIQUE (nombre);
ALTER TABLE paquete       ADD CONSTRAINT uq_paquete_nombre       UNIQUE (nombre);
ALTER TABLE categoria     ADD CONSTRAINT uq_categoria_nombre     UNIQUE (nombre);
ALTER TABLE fase_venta    ADD CONSTRAINT uq_fase_venta_nombre    UNIQUE (nombre);
ALTER TABLE evento        ADD CONSTRAINT uq_evento_nombre        UNIQUE (nombre);
ALTER TABLE rol           ADD CONSTRAINT uq_rol_nombre           UNIQUE (nombre);
ALTER TABLE partido_venta ADD CONSTRAINT uq_partido_venta_estadio_fecha UNIQUE (estadio_id, fecha);
ALTER TABLE partido       ADD CONSTRAINT uq_partido_partido_venta UNIQUE (partido_venta_id);
ALTER TABLE asiento       ADD CONSTRAINT uq_asiento_lugar        UNIQUE (bloque_categoria_id, fila, numero);
ALTER TABLE bloque_categoria ADD CONSTRAINT uq_bloque_categoria_partido_nombre_categoria UNIQUE (partido_venta_id, nombre, categoria_id);
ALTER TABLE oferta_hospitalidad ADD CONSTRAINT uq_oferta_hospitalidad_nombre UNIQUE (nombre);
ALTER TABLE cuenta        ADD CONSTRAINT uq_cuenta_correo        UNIQUE (correo);
ALTER TABLE orden         ADD CONSTRAINT uq_orden_folio          UNIQUE (folio);
ALTER TABLE boleto        ADD CONSTRAINT uq_boleto_asiento       UNIQUE (asiento_id);

ALTER TABLE anfitrion ADD CONSTRAINT fk_anfitrion_pais
    FOREIGN KEY (pais_id) REFERENCES pais (pais_id);
ALTER TABLE seleccion ADD CONSTRAINT fk_seleccion_grupo
    FOREIGN KEY (grupo_id) REFERENCES grupo (grupo_id);
ALTER TABLE ciudad_sede ADD CONSTRAINT fk_ciudad_sede_anfitrion
    FOREIGN KEY (anfitrion_id) REFERENCES anfitrion (anfitrion_id);
ALTER TABLE estadio ADD CONSTRAINT fk_estadio_ciudad_sede
    FOREIGN KEY (ciudad_sede_id) REFERENCES ciudad_sede (ciudad_sede_id);
ALTER TABLE personal_seleccion ADD CONSTRAINT fk_personal_seleccion_seleccion
    FOREIGN KEY (seleccion_id) REFERENCES seleccion (seleccion_id);
ALTER TABLE jugador ADD CONSTRAINT fk_jugador_personal_seleccion
    FOREIGN KEY (personal_seleccion_id) REFERENCES personal_seleccion (personal_seleccion_id) ON DELETE CASCADE;
ALTER TABLE cuerpo_tecnico ADD CONSTRAINT fk_cuerpo_tecnico_personal_seleccion
    FOREIGN KEY (personal_seleccion_id) REFERENCES personal_seleccion (personal_seleccion_id) ON DELETE CASCADE;
ALTER TABLE cuerpo_tecnico ADD CONSTRAINT fk_cuerpo_tecnico_pais
    FOREIGN KEY (pais_id) REFERENCES pais (pais_id);
ALTER TABLE nivel_amenidad ADD CONSTRAINT fk_nivel_amenidad_nivel
    FOREIGN KEY (nivel_id) REFERENCES nivel (nivel_id);
ALTER TABLE nivel_amenidad ADD CONSTRAINT fk_nivel_amenidad_amenidad
    FOREIGN KEY (amenidad_id) REFERENCES amenidad (amenidad_id);
ALTER TABLE partido ADD CONSTRAINT fk_partido_local
    FOREIGN KEY (local_id) REFERENCES seleccion (seleccion_id);
ALTER TABLE partido ADD CONSTRAINT fk_partido_visitante
    FOREIGN KEY (visitante_id) REFERENCES seleccion (seleccion_id);
ALTER TABLE partido_venta ADD CONSTRAINT fk_partido_venta_estadio
    FOREIGN KEY (estadio_id) REFERENCES estadio (estadio_id);
ALTER TABLE partido_venta ADD CONSTRAINT fk_partido_venta_ronda
    FOREIGN KEY (ronda_id) REFERENCES ronda (ronda_id);
ALTER TABLE partido ADD CONSTRAINT fk_partido_partido_venta
    FOREIGN KEY (partido_venta_id) REFERENCES partido_venta (partido_venta_id);
ALTER TABLE cronologia ADD CONSTRAINT fk_cronologia_partido
    FOREIGN KEY (partido_id) REFERENCES partido (partido_id);
ALTER TABLE cronologia ADD CONSTRAINT fk_cronologia_evento
    FOREIGN KEY (evento_id) REFERENCES evento (evento_id);
ALTER TABLE cronologia ADD CONSTRAINT fk_cronologia_entra
    FOREIGN KEY (entra_id) REFERENCES personal_seleccion (personal_seleccion_id);
ALTER TABLE cronologia ADD CONSTRAINT fk_cronologia_sale
    FOREIGN KEY (sale_id) REFERENCES personal_seleccion (personal_seleccion_id);
ALTER TABLE alineacion ADD CONSTRAINT fk_alineacion_partido
    FOREIGN KEY (partido_id) REFERENCES partido (partido_id);
ALTER TABLE alineacion ADD CONSTRAINT fk_alineacion_jugador
    FOREIGN KEY (personal_seleccion_id) REFERENCES jugador (personal_seleccion_id);
ALTER TABLE arbitro ADD CONSTRAINT fk_arbitro_pais
    FOREIGN KEY (pais_id) REFERENCES pais (pais_id);
ALTER TABLE arbitraje ADD CONSTRAINT fk_arbitraje_partido
    FOREIGN KEY (partido_id) REFERENCES partido (partido_id);
ALTER TABLE arbitraje ADD CONSTRAINT fk_arbitraje_arbitro
    FOREIGN KEY (arbitro_id) REFERENCES arbitro (arbitro_id);
ALTER TABLE arbitraje ADD CONSTRAINT fk_arbitraje_rol
    FOREIGN KEY (rol_id) REFERENCES rol (rol_id);
ALTER TABLE asiento ADD CONSTRAINT fk_asiento_bloque_categoria
    FOREIGN KEY (bloque_categoria_id) REFERENCES bloque_categoria (bloque_categoria_id);
ALTER TABLE asiento ADD CONSTRAINT fk_asiento_oferta_precio
    FOREIGN KEY (oferta_precio_id) REFERENCES oferta_precio (oferta_precio_id);
ALTER TABLE bloque_categoria ADD CONSTRAINT fk_bloque_categoria_partido_venta
    FOREIGN KEY (partido_venta_id) REFERENCES partido_venta (partido_venta_id);
ALTER TABLE bloque_categoria ADD CONSTRAINT fk_bloque_categoria_categoria
    FOREIGN KEY (categoria_id) REFERENCES categoria (categoria_id);
ALTER TABLE oferta_boleto ADD CONSTRAINT fk_oferta_boleto_oferta_precio
    FOREIGN KEY (oferta_precio_id) REFERENCES oferta_precio (oferta_precio_id) ON DELETE CASCADE;
ALTER TABLE oferta_boleto ADD CONSTRAINT fk_oferta_boleto_categoria
    FOREIGN KEY (categoria_id) REFERENCES categoria (categoria_id);
ALTER TABLE oferta_boleto ADD CONSTRAINT fk_oferta_boleto_fase_venta
    FOREIGN KEY (fase_venta_id) REFERENCES fase_venta (fase_venta_id);
ALTER TABLE oferta_boleto_partido ADD CONSTRAINT fk_oferta_boleto_partido_oferta_boleto
    FOREIGN KEY (oferta_precio_id) REFERENCES oferta_boleto (oferta_precio_id);
ALTER TABLE oferta_boleto_partido ADD CONSTRAINT fk_oferta_boleto_partido_partido_venta
    FOREIGN KEY (partido_venta_id) REFERENCES partido_venta (partido_venta_id);
ALTER TABLE oferta_hospitalidad ADD CONSTRAINT fk_oferta_hospitalidad_oferta_precio
    FOREIGN KEY (oferta_precio_id) REFERENCES oferta_precio (oferta_precio_id) ON DELETE CASCADE;
ALTER TABLE oferta_hospitalidad ADD CONSTRAINT fk_oferta_hospitalidad_nivel
    FOREIGN KEY (nivel_id) REFERENCES nivel (nivel_id);
ALTER TABLE oferta_hospitalidad ADD CONSTRAINT fk_oferta_hospitalidad_paquete
    FOREIGN KEY (paquete_id) REFERENCES paquete (paquete_id);
ALTER TABLE hospitalidad_partido ADD CONSTRAINT fk_hospitalidad_partido_oferta_hospitalidad
    FOREIGN KEY (oferta_precio_id) REFERENCES oferta_hospitalidad (oferta_precio_id);
ALTER TABLE hospitalidad_partido ADD CONSTRAINT fk_hospitalidad_partido_partido_venta
    FOREIGN KEY (partido_venta_id) REFERENCES partido_venta (partido_venta_id);
ALTER TABLE orden ADD CONSTRAINT fk_orden_cuenta
    FOREIGN KEY (cuenta_id) REFERENCES cuenta (cuenta_id);
ALTER TABLE detalle_orden ADD CONSTRAINT fk_detalle_orden_orden
    FOREIGN KEY (orden_id) REFERENCES orden (orden_id);
ALTER TABLE detalle_orden ADD CONSTRAINT fk_detalle_orden_oferta_precio
    FOREIGN KEY (oferta_precio_id) REFERENCES oferta_precio (oferta_precio_id);
ALTER TABLE boleto ADD CONSTRAINT fk_boleto_detalle_orden
    FOREIGN KEY (detalle_orden_id) REFERENCES detalle_orden (detalle_orden_id);
ALTER TABLE boleto ADD CONSTRAINT fk_boleto_asiento
    FOREIGN KEY (asiento_id) REFERENCES asiento (asiento_id);
ALTER TABLE movimiento ADD CONSTRAINT fk_movimiento_boleto
    FOREIGN KEY (boleto_id) REFERENCES boleto (boleto_id);
ALTER TABLE movimiento ADD CONSTRAINT fk_movimiento_cuenta_origen
    FOREIGN KEY (cuenta_origen_id) REFERENCES cuenta (cuenta_id);
ALTER TABLE movimiento ADD CONSTRAINT fk_movimiento_cuenta_destino
    FOREIGN KEY (cuenta_destino_id) REFERENCES cuenta (cuenta_id);

ALTER TABLE pais        ADD CONSTRAINT ck_pais_codigo            CHECK (codigo ~ '^[A-Z]{3}$');
ALTER TABLE grupo       ADD CONSTRAINT ck_grupo_nombre           CHECK (nombre BETWEEN 'A' AND 'L');
ALTER TABLE ronda       ADD CONSTRAINT ck_ronda_orden            CHECK (orden > 0);
ALTER TABLE seleccion   ADD CONSTRAINT ck_seleccion_codigo       CHECK (codigo ~ '^[A-Z]{3}$');
ALTER TABLE estadio     ADD CONSTRAINT ck_estadio_capacidad      CHECK (capacidad > 0);
ALTER TABLE estadio     ADD CONSTRAINT ck_estadio_capacidad_fifa CHECK (capacidad_fifa > 0);
ALTER TABLE personal_seleccion ADD CONSTRAINT ck_personal_fecha_nacimiento
    CHECK (fecha_nacimiento BETWEEN DATE '1940-01-01' AND DATE '2012-12-31');
ALTER TABLE jugador     ADD CONSTRAINT ck_jugador_dorsal         CHECK (dorsal BETWEEN 1 AND 26);
ALTER TABLE fase_venta  ADD CONSTRAINT ck_fase_venta_fechas      CHECK (fecha_fin >= fecha_inicio);
ALTER TABLE partido     ADD CONSTRAINT ck_partido_asistencia     CHECK (asistencia > 0);
ALTER TABLE partido     ADD CONSTRAINT ck_partido_selecciones    CHECK (local_id <> visitante_id);
ALTER TABLE partido     ADD CONSTRAINT ck_partido_posesion
    CHECK (posesion_local BETWEEN 0 AND 100 AND posesion_visitante BETWEEN 0 AND 100
        AND posesion_local + posesion_visitante <= 100);
ALTER TABLE partido     ADD CONSTRAINT ck_partido_plantilla_local
    CHECK (plantilla_local ~ '^[1-9](-[1-9]){2,4}$');
ALTER TABLE partido     ADD CONSTRAINT ck_partido_plantilla_visitante
    CHECK (plantilla_visitante ~ '^[1-9](-[1-9]){2,4}$');
ALTER TABLE cronologia  ADD CONSTRAINT ck_cronologia_minuto      CHECK (minuto BETWEEN 0 AND 150);
ALTER TABLE cronologia  ADD CONSTRAINT ck_cronologia_tiempo_agregado CHECK (tiempo_agregado > 0);
ALTER TABLE cronologia  ADD CONSTRAINT ck_cronologia_personas
    CHECK (sale_id IS NULL OR (entra_id IS NOT NULL AND entra_id <> sale_id));
ALTER TABLE alineacion  ADD CONSTRAINT ck_alineacion_capitan     CHECK (NOT capitan OR titular);
ALTER TABLE alineacion  ADD CONSTRAINT ck_alineacion_puntuacion
    CHECK (ataque BETWEEN 0 AND 10 AND creatividad BETWEEN 0 AND 10 AND defensa BETWEEN 0 AND 10
       AND defensa_porteria BETWEEN 0 AND 10 AND con_posesion BETWEEN 0 AND 10);
ALTER TABLE asiento     ADD CONSTRAINT ck_asiento_numero         CHECK (numero > 0);
ALTER TABLE oferta_precio ADD CONSTRAINT ck_oferta_precio_precio        CHECK (precio > 0);
ALTER TABLE cuenta      ADD CONSTRAINT ck_cuenta_correo          CHECK (correo LIKE '%_@_%._%');
ALTER TABLE cuenta      ADD CONSTRAINT ck_cuenta_mayor_de_edad   CHECK (fecha_nacimiento <= DATE '2008-04-01');
ALTER TABLE detalle_orden ADD CONSTRAINT ck_detalle_orden_cantidad CHECK (cantidad BETWEEN 1 AND 4);
ALTER TABLE detalle_orden ADD CONSTRAINT ck_detalle_orden_precio_unitario CHECK (precio_unitario > 0);
ALTER TABLE movimiento  ADD CONSTRAINT ck_movimiento_cuentas     CHECK (cuenta_origen_id <> cuenta_destino_id);
ALTER TABLE movimiento  ADD CONSTRAINT ck_movimiento_monto
    CHECK ((tipo_movimiento = 'reventa' AND monto > 0) OR (tipo_movimiento = 'transferencia' AND monto = 0));
