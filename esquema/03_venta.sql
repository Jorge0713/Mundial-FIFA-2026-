DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS pagar(integer, integer, timestamp, varchar, char, boolean, integer);
DROP PROCEDURE IF EXISTS liberar_orden(integer, estado_orden);
DROP PROCEDURE IF EXISTS transferir(integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS revender(integer, integer, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS registrar_movimiento(integer, integer, tipo_movimiento, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS responder_movimiento(integer, boolean);
DROP FUNCTION IF EXISTS dueno_boleto(integer);
DROP FUNCTION IF EXISTS validar_orden() CASCADE;
DROP FUNCTION IF EXISTS validar_detalle_orden() CASCADE;
DROP FUNCTION IF EXISTS reservar_asiento_detalle() CASCADE;
DROP FUNCTION IF EXISTS actualizar_asientos_orden() CASCADE;
DROP FUNCTION IF EXISTS validar_transaccion() CASCADE;
DROP FUNCTION IF EXISTS pagar_orden_transaccion() CASCADE;
DROP FUNCTION IF EXISTS paquete_completo(integer);
DROP FUNCTION IF EXISTS validar_boleto() CASCADE;
DROP FUNCTION IF EXISTS validar_asiento() CASCADE;
DROP FUNCTION IF EXISTS validar_movimiento() CASCADE;
DROP FUNCTION IF EXISTS validar_catalogo_precio() CASCADE;

DROP INDEX IF EXISTS ix_asiento_disponible;
CREATE INDEX ix_asiento_disponible ON asiento (bloque_categoria_id, asiento_id) WHERE estado = 'disponible';
CREATE INDEX IF NOT EXISTS ix_detalle_orden_orden ON detalle_orden (orden_id);
CREATE INDEX IF NOT EXISTS ix_movimiento_boleto ON movimiento (boleto_id);
CREATE INDEX IF NOT EXISTS ix_bloque_categoria_partido_categoria ON bloque_categoria (partido_id, categoria_id);
CREATE INDEX IF NOT EXISTS ix_detalle_orden_asiento ON detalle_orden (asiento_id);
CREATE INDEX IF NOT EXISTS ix_transaccion_orden ON transaccion (orden_id);
CREATE INDEX IF NOT EXISTS ix_boleto_transaccion ON boleto (transaccion_id);
CREATE INDEX IF NOT EXISTS ix_orden_cuenta ON orden (cuenta_id);
ANALYZE asiento;
ANALYZE bloque_categoria;

CREATE PROCEDURE comprar(
    p_cuenta_id         integer,
    p_tipo_boleto_id    integer,
    p_partido_id  integer,
    p_categoria_id      integer,
    p_fase_venta_id     integer,
    p_cantidad          integer,
    p_fecha_hora        timestamp,
    INOUT p_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nacimiento  date;
    v_tipo        varchar(50);
    v_fase        record;
    v_orden       record;
    v_partido     record;
    v_asientos    integer[];
BEGIN
    SELECT fecha_nacimiento INTO v_nacimiento FROM cuenta WHERE cuenta_id = p_cuenta_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La cuenta % no existe', p_cuenta_id;
    END IF;
    IF age(p_fecha_hora::date, v_nacimiento) < INTERVAL '18 years' THEN
        RAISE EXCEPTION 'La cuenta % es menor de edad en %', p_cuenta_id, p_fecha_hora;
    END IF;
    IF p_cantidad IS NULL OR p_cantidad < 1 THEN
        RAISE EXCEPTION 'Se compra al menos 1 boleto';
    END IF;

    SELECT nombre INTO v_tipo FROM tipo_boleto WHERE tipo_boleto_id = p_tipo_boleto_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El tipo de boleto % no existe', p_tipo_boleto_id;
    END IF;
    SELECT nombre, fecha_inicio, fecha_fin INTO v_fase FROM fase_venta WHERE fase_venta_id = p_fase_venta_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La fase % no existe', p_fase_venta_id;
    END IF;
    IF p_fecha_hora::date NOT BETWEEN v_fase.fecha_inicio AND v_fase.fecha_fin THEN
        RAISE EXCEPTION 'La fase % va del % al %, no se compra el %', v_fase.nombre, v_fase.fecha_inicio, v_fase.fecha_fin, p_fecha_hora::date;
    END IF;
    IF p_partido_id IS NULL OR NOT EXISTS (
        SELECT 1 FROM detalle_catalogo WHERE tipo_boleto_id = p_tipo_boleto_id AND partido_id = p_partido_id
    ) THEN
        RAISE EXCEPTION 'El partido % no se vende como %', p_partido_id, v_tipo;
    END IF;

    IF p_orden_id IS NULL THEN
        p_orden_id := nextval(pg_get_serial_sequence('orden', 'orden_id'));
        INSERT INTO orden (orden_id, cuenta_id, fecha_hora, folio, estado)
        VALUES (p_orden_id, p_cuenta_id, p_fecha_hora, 'FWC26-' || lpad(p_orden_id::text, 8, '0'), 'pendiente');
    ELSE
        SELECT cuenta_id, fecha_hora, estado INTO v_orden FROM orden WHERE orden_id = p_orden_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'La orden % no existe', p_orden_id;
        END IF;
        IF v_orden.cuenta_id <> p_cuenta_id OR v_orden.fecha_hora <> p_fecha_hora OR v_orden.estado <> 'pendiente' THEN
            RAISE EXCEPTION 'La orden % es de la cuenta % del % y está %', p_orden_id, v_orden.cuenta_id, v_orden.fecha_hora, v_orden.estado;
        END IF;
    END IF;

    FOR v_partido IN
        SELECT dc.partido_id, cp.catalogo_precio_id, cp.precio_base, p.fecha + p.hora_inicio AS inicio
        FROM detalle_catalogo dc
        JOIN partido p ON p.partido_id = dc.partido_id
        LEFT JOIN catalogo_precio cp ON cp.detalle_catalogo_id = dc.detalle_catalogo_id
             AND cp.categoria_id = p_categoria_id AND cp.fase_venta_id = p_fase_venta_id
        WHERE dc.tipo_boleto_id = p_tipo_boleto_id
          AND dc.partido_id = p_partido_id
        ORDER BY dc.partido_id
    LOOP
        IF v_partido.catalogo_precio_id IS NULL THEN
            RAISE EXCEPTION 'El partido % de % no tiene precio en la categoría % y la fase %', v_partido.partido_id, v_tipo, p_categoria_id, v_fase.nombre;
        END IF;
        IF p_fecha_hora >= v_partido.inicio THEN
            RAISE EXCEPTION 'El partido % ya empezó el %', v_partido.partido_id, p_fecha_hora;
        END IF;

        SELECT array_agg(asiento_id ORDER BY bloque_categoria_id, asiento_id) INTO v_asientos
        FROM (SELECT bc.bloque_categoria_id, x.asiento_id
              FROM bloque_categoria bc
              CROSS JOIN LATERAL (SELECT a.asiento_id
                                  FROM asiento a
                                  WHERE a.bloque_categoria_id = bc.bloque_categoria_id AND a.estado = 'disponible'
                                  ORDER BY a.asiento_id
                                  LIMIT p_cantidad
                                  FOR UPDATE SKIP LOCKED) x
              WHERE bc.partido_id = v_partido.partido_id AND bc.categoria_id = p_categoria_id
              ORDER BY bc.bloque_categoria_id, x.asiento_id
              LIMIT p_cantidad) s;
        IF coalesce(cardinality(v_asientos), 0) < p_cantidad THEN
            RAISE EXCEPTION 'No hay % asientos disponibles de la categoría % en el partido %',
                p_cantidad, p_categoria_id, v_partido.partido_id;
        END IF;

        INSERT INTO detalle_orden (orden_id, catalogo_precio_id, asiento_id, precio)
        SELECT p_orden_id, v_partido.catalogo_precio_id, x, v_partido.precio_base
        FROM unnest(v_asientos) WITH ORDINALITY AS u(x, k)
        ORDER BY k;
    END LOOP;
END;
$$;

CREATE PROCEDURE pagar(
    p_orden_id          integer,
    p_metodo_pago_id    integer,
    p_fecha_hora        timestamp,
    p_numero_operacion  varchar,
    p_terminacion       char(4),
    p_aprobada          boolean,
    INOUT p_transaccion_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_orden    record;
    v_metodo   varchar(30);
    v_monto    numeric(10,2);
    v_detalle  record;
    v_boleto   integer;
BEGIN
    SELECT fecha_hora, estado INTO v_orden FROM orden WHERE orden_id = p_orden_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La orden % no existe', p_orden_id;
    END IF;
    IF v_orden.estado <> 'pendiente' THEN
        RAISE EXCEPTION 'La orden % está % y ya no se paga', p_orden_id, v_orden.estado;
    END IF;
    IF p_fecha_hora < v_orden.fecha_hora THEN
        RAISE EXCEPTION 'El pago de la orden % es antes de la orden (%)', p_orden_id, v_orden.fecha_hora;
    END IF;
    IF EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
        WHERE d.orden_id = p_orden_id AND p_fecha_hora::date > fv.fecha_fin
    ) THEN
        RAISE EXCEPTION 'El pago de la orden % es del % y su fase de venta ya cerró', p_orden_id, p_fecha_hora::date;
    END IF;
    IF EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
        JOIN partido p ON p.partido_id = dc.partido_id
        WHERE d.orden_id = p_orden_id AND p_fecha_hora >= p.fecha + p.hora_inicio
    ) THEN
        RAISE EXCEPTION 'El pago de la orden % es del % y uno de sus partidos ya empezó', p_orden_id, p_fecha_hora;
    END IF;
    SELECT nombre INTO v_metodo FROM metodo_pago WHERE metodo_pago_id = p_metodo_pago_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El método de pago % no existe', p_metodo_pago_id;
    END IF;
    IF v_metodo <> 'Visa' AND EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
        WHERE d.orden_id = p_orden_id AND fv.nombre = 'Sorteo preferente de Visa'
    ) THEN
        RAISE EXCEPTION 'La orden % es de la preventa de Visa y solo se paga con Visa', p_orden_id;
    END IF;

    SELECT sum(d.precio) INTO v_monto
    FROM detalle_orden d
    WHERE d.orden_id = p_orden_id;
    IF v_monto IS NULL THEN
        RAISE EXCEPTION 'La orden % no tiene detalles', p_orden_id;
    END IF;

    INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado, terminacion)
    VALUES (p_orden_id, p_metodo_pago_id, p_fecha_hora, p_numero_operacion, v_monto,
            CASE WHEN p_aprobada THEN 'aprobada'::estado_transaccion ELSE 'rechazada'::estado_transaccion END, p_terminacion)
    RETURNING transaccion_id INTO p_transaccion_id;

    IF p_aprobada THEN
        FOR v_detalle IN SELECT asiento_id FROM detalle_orden WHERE orden_id = p_orden_id ORDER BY detalle_orden_id LOOP
            v_boleto := nextval(pg_get_serial_sequence('boleto', 'boleto_id'));
            INSERT INTO boleto (boleto_id, asiento_id, transaccion_id, folio)
            VALUES (v_boleto, v_detalle.asiento_id, p_transaccion_id, 'BOL26-' || lpad(v_boleto::text, 8, '0'));
        END LOOP;
    END IF;
END;
$$;

CREATE PROCEDURE liberar_orden(p_orden_id integer, p_estado estado_orden)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_estado NOT IN ('expirada', 'cancelada') THEN
        RAISE EXCEPTION 'Una orden se libera como expirada o cancelada, no como %', p_estado;
    END IF;
    UPDATE orden SET estado = p_estado WHERE orden_id = p_orden_id AND estado = 'pendiente';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La orden % no existe o ya no está pendiente', p_orden_id;
    END IF;
END;
$$;

CREATE FUNCTION dueno_boleto(p_boleto_id integer)
RETURNS integer
LANGUAGE sql STABLE
AS $$
    SELECT coalesce(
        (SELECT m.cuenta_destino_id FROM movimiento m
         WHERE m.boleto_id = p_boleto_id AND m.estado = 'aceptada'
         ORDER BY m.fecha DESC, m.movimiento_id DESC
         LIMIT 1),
        (SELECT o.cuenta_id FROM boleto b
         JOIN transaccion t ON t.transaccion_id = b.transaccion_id
         JOIN orden o ON o.orden_id = t.orden_id
         WHERE b.boleto_id = p_boleto_id));
$$;

CREATE PROCEDURE registrar_movimiento(
    p_boleto_id   integer,
    p_destino_id  integer,
    p_tipo        tipo_movimiento,
    p_monto       numeric,
    p_fecha       timestamp,
    INOUT p_movimiento_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_dueno     integer;
    v_compra    timestamp;
    v_inicio    timestamp;
    v_hosp      boolean;
    v_ultimo    timestamp;
BEGIN
    SELECT t.fecha_hora, p.fecha + p.hora_inicio, c.hospitalidad
    INTO v_compra, v_inicio, v_hosp
    FROM boleto b
    JOIN transaccion t ON t.transaccion_id = b.transaccion_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    JOIN partido p ON p.partido_id = bc.partido_id
    WHERE b.boleto_id = p_boleto_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El boleto % no existe', p_boleto_id;
    END IF;
    IF v_hosp THEN
        RAISE EXCEPTION 'El boleto % es de hospitalidad y no se transfiere ni se revende', p_boleto_id;
    END IF;
    IF p_fecha <= v_compra OR p_fecha >= v_inicio THEN
        RAISE EXCEPTION 'El movimiento del boleto % debe ser entre la compra (%) y el partido (%)', p_boleto_id, v_compra, v_inicio;
    END IF;
    IF EXISTS (SELECT 1 FROM movimiento WHERE boleto_id = p_boleto_id AND estado = 'pendiente') THEN
        RAISE EXCEPTION 'El boleto % ya tiene un movimiento pendiente', p_boleto_id;
    END IF;
    SELECT max(fecha) INTO v_ultimo FROM movimiento WHERE boleto_id = p_boleto_id;
    IF v_ultimo IS NOT NULL AND p_fecha <= v_ultimo THEN
        RAISE EXCEPTION 'El boleto % ya tiene un movimiento del % o después', p_boleto_id, v_ultimo;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM cuenta WHERE cuenta_id = p_destino_id) THEN
        RAISE EXCEPTION 'La cuenta % no existe', p_destino_id;
    END IF;

    v_dueno := dueno_boleto(p_boleto_id);
    IF v_dueno = p_destino_id THEN
        RAISE EXCEPTION 'La cuenta % ya es dueña del boleto %', p_destino_id, p_boleto_id;
    END IF;

    INSERT INTO movimiento (boleto_id, cuenta_origen_id, cuenta_destino_id, tipo_movimiento, estado, monto, fecha)
    VALUES (p_boleto_id, v_dueno, p_destino_id, p_tipo, 'pendiente', p_monto, p_fecha)
    RETURNING movimiento_id INTO p_movimiento_id;
END;
$$;

CREATE PROCEDURE transferir(
    p_boleto_id   integer,
    p_destino_id  integer,
    p_fecha       timestamp,
    INOUT p_movimiento_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    CALL registrar_movimiento(p_boleto_id, p_destino_id, 'transferencia', 0, p_fecha, p_movimiento_id);
END;
$$;

CREATE PROCEDURE revender(
    p_boleto_id   integer,
    p_destino_id  integer,
    p_monto       numeric,
    p_fecha       timestamp,
    INOUT p_movimiento_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_monto IS NULL OR p_monto <= 0 THEN
        RAISE EXCEPTION 'La reventa necesita un monto mayor a 0';
    END IF;
    CALL registrar_movimiento(p_boleto_id, p_destino_id, 'reventa', p_monto, p_fecha, p_movimiento_id);
END;
$$;

CREATE PROCEDURE responder_movimiento(p_movimiento_id integer, p_aceptar boolean)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE movimiento
    SET estado = CASE WHEN p_aceptar THEN 'aceptada'::estado_movimiento ELSE 'rechazada'::estado_movimiento END
    WHERE movimiento_id = p_movimiento_id AND estado = 'pendiente';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El movimiento % no existe o ya no está pendiente', p_movimiento_id;
    END IF;
END;
$$;

CREATE FUNCTION validar_orden()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_nacimiento  date;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'La orden % no se borra; se cancela o expira', OLD.orden_id;
    END IF;
    IF TG_OP = 'INSERT' THEN
        IF NEW.estado <> 'pendiente' THEN
            RAISE EXCEPTION 'Una orden nueva empieza pendiente, no %', NEW.estado;
        END IF;
        IF NEW.folio IS NULL THEN
            NEW.folio := 'FWC26-' || lpad(NEW.orden_id::text, 8, '0');
        END IF;
        SELECT fecha_nacimiento INTO v_nacimiento FROM cuenta WHERE cuenta_id = NEW.cuenta_id;
        IF age(NEW.fecha_hora::date, v_nacimiento) < INTERVAL '18 years' THEN
            RAISE EXCEPTION 'La cuenta % es menor de edad en %', NEW.cuenta_id, NEW.fecha_hora;
        END IF;
        RETURN NEW;
    END IF;
    IF NEW.orden_id <> OLD.orden_id OR NEW.cuenta_id <> OLD.cuenta_id OR NEW.fecha_hora <> OLD.fecha_hora OR NEW.folio <> OLD.folio THEN
        RAISE EXCEPTION 'De la orden % solo cambia el estado', OLD.orden_id;
    END IF;
    IF NEW.estado = OLD.estado THEN
        RETURN NEW;
    END IF;
    IF OLD.estado <> 'pendiente' THEN
        RAISE EXCEPTION 'La orden % está % y ya no cambia de estado', OLD.orden_id, OLD.estado;
    END IF;
    IF NEW.estado = 'pagada' AND NOT EXISTS (
        SELECT 1 FROM transaccion WHERE orden_id = NEW.orden_id AND estado = 'aprobada'
    ) THEN
        RAISE EXCEPTION 'La orden % no tiene una transacción aprobada para quedar pagada', NEW.orden_id;
    END IF;
    IF NEW.estado IN ('expirada', 'cancelada') AND EXISTS (
        SELECT 1 FROM transaccion WHERE orden_id = NEW.orden_id AND estado = 'aprobada'
    ) THEN
        RAISE EXCEPTION 'La orden % ya tiene un pago aprobado y no se puede %', NEW.orden_id, NEW.estado;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_orden
BEFORE INSERT OR UPDATE OR DELETE ON orden
FOR EACH ROW EXECUTE FUNCTION validar_orden();

CREATE FUNCTION actualizar_asientos_orden()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.estado = 'pagada' THEN
        UPDATE asiento SET estado = 'ocupado'
        WHERE asiento_id IN (SELECT asiento_id FROM detalle_orden WHERE orden_id = NEW.orden_id);
    ELSIF NEW.estado IN ('expirada', 'cancelada') THEN
        UPDATE asiento SET estado = 'disponible'
        WHERE asiento_id IN (SELECT asiento_id FROM detalle_orden WHERE orden_id = NEW.orden_id) AND estado = 'reservado';
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER tg_orden_asientos
AFTER UPDATE OF estado ON orden
FOR EACH ROW WHEN (OLD.estado IS DISTINCT FROM NEW.estado)
EXECUTE FUNCTION actualizar_asientos_orden();

CREATE FUNCTION validar_detalle_orden()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_orden     record;
    v_catalogo  record;
    v_asiento   record;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'El detalle % no se borra; se cancela o expira su orden', OLD.detalle_orden_id;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        RAISE EXCEPTION 'El detalle % no se modifica', OLD.detalle_orden_id;
    END IF;

    SELECT cuenta_id, fecha_hora, estado INTO v_orden FROM orden WHERE orden_id = NEW.orden_id FOR UPDATE;
    IF v_orden.estado <> 'pendiente' THEN
        RAISE EXCEPTION 'La orden % está % y ya no acepta boletos', NEW.orden_id, v_orden.estado;
    END IF;
    IF EXISTS (SELECT 1 FROM transaccion t WHERE t.orden_id = NEW.orden_id) THEN
        RAISE EXCEPTION 'La orden % ya tiene un intento de pago y no acepta más boletos', NEW.orden_id;
    END IF;

    SELECT dc.partido_id, tb.nombre AS tipo, cp.categoria_id, cp.precio_base, c.hospitalidad, cp.fase_venta_id,
           fv.nombre AS fase, fv.fecha_inicio, fv.fecha_fin, p.fecha AS dia, p.fecha + p.hora_inicio AS inicio,
           CASE WHEN tb.nombre = 'Boleto de equipo' THEN 'equipo'
                WHEN tb.nombre = 'Boleto de estadio' OR (tb.nombre = 'Individual' AND r.nombre = 'Fase de grupos') THEN 'grupos'
           END AS choque
    INTO v_catalogo
    FROM catalogo_precio cp
    JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
    JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
    JOIN categoria c ON c.categoria_id = cp.categoria_id
    JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
    JOIN partido p ON p.partido_id = dc.partido_id
    JOIN ronda r ON r.ronda_id = p.ronda_id
    WHERE cp.catalogo_precio_id = NEW.catalogo_precio_id
    FOR SHARE OF cp;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El precio de catálogo % no existe', NEW.catalogo_precio_id;
    END IF;
    IF NEW.precio IS NULL THEN
        NEW.precio := v_catalogo.precio_base;
    END IF;
    IF NEW.asiento_id IS NULL THEN
        SELECT a.asiento_id INTO NEW.asiento_id
        FROM asiento a
        JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
        WHERE bc.partido_id = v_catalogo.partido_id
          AND bc.categoria_id = v_catalogo.categoria_id
          AND a.estado = 'disponible'
          AND NOT EXISTS (SELECT 1 FROM detalle_orden d WHERE d.orden_id = NEW.orden_id AND d.asiento_id = a.asiento_id)
        ORDER BY a.bloque_categoria_id, a.asiento_id
        LIMIT 1
        FOR UPDATE OF a SKIP LOCKED;
        IF NEW.asiento_id IS NULL THEN
            RAISE EXCEPTION 'No quedan asientos disponibles del partido % en la categoría %', v_catalogo.partido_id, v_catalogo.categoria_id;
        END IF;
    END IF;

    SELECT a.estado, bc.partido_id, bc.categoria_id INTO v_asiento
    FROM asiento a
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    WHERE a.asiento_id = NEW.asiento_id;

    IF v_asiento.partido_id <> v_catalogo.partido_id OR v_asiento.categoria_id <> v_catalogo.categoria_id THEN
        RAISE EXCEPTION 'El asiento % no es del partido % en la categoría % de su precio',
            NEW.asiento_id, v_catalogo.partido_id, v_catalogo.categoria_id;
    END IF;
    IF v_asiento.estado <> 'disponible' THEN
        RAISE EXCEPTION 'El asiento % está %', NEW.asiento_id, v_asiento.estado;
    END IF;
    IF v_orden.fecha_hora::date NOT BETWEEN v_catalogo.fecha_inicio AND v_catalogo.fecha_fin THEN
        RAISE EXCEPTION 'La orden % es del % y la fase % va del % al %',
            NEW.orden_id, v_orden.fecha_hora::date, v_catalogo.fase, v_catalogo.fecha_inicio, v_catalogo.fecha_fin;
    END IF;
    IF v_orden.fecha_hora >= v_catalogo.inicio THEN
        RAISE EXCEPTION 'El partido % empezó el % y la orden % es del %',
            v_catalogo.partido_id, v_catalogo.inicio, NEW.orden_id, v_orden.fecha_hora;
    END IF;
    IF NEW.precio <> v_catalogo.precio_base THEN
        RAISE EXCEPTION 'El detalle cobra % y el precio base del catálogo es %', NEW.precio, v_catalogo.precio_base;
    END IF;
    IF EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN categoria c ON c.categoria_id = cp.categoria_id
        WHERE d.orden_id = NEW.orden_id AND c.hospitalidad <> v_catalogo.hospitalidad
    ) THEN
        RAISE EXCEPTION 'La orden % no mezcla hospitalidad con boletos normales', NEW.orden_id;
    END IF;
    IF NOT v_catalogo.hospitalidad AND EXISTS (
        SELECT 1
        FROM orden o
        JOIN detalle_orden d ON d.orden_id = o.orden_id
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN categoria c ON c.categoria_id = cp.categoria_id
        JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
        JOIN partido p ON p.partido_id = dc.partido_id
        WHERE o.cuenta_id = v_orden.cuenta_id AND o.estado IN ('pendiente', 'pagada')
          AND NOT c.hospitalidad AND p.fecha = v_catalogo.dia AND p.partido_id <> v_catalogo.partido_id
    ) THEN
        RAISE EXCEPTION 'La cuenta % ya tiene boletos de otro partido el %: solo se compra un partido por día (partido %)',
            v_orden.cuenta_id, v_catalogo.dia, v_catalogo.partido_id;
    END IF;
    IF v_catalogo.tipo = 'Boleto de equipo' AND NOT EXISTS (
        WITH partidos AS (
            SELECT dc.partido_id
            FROM orden o
            JOIN detalle_orden d ON d.orden_id = o.orden_id
            JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
            JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
            JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
            WHERE o.cuenta_id = v_orden.cuenta_id AND o.estado IN ('pendiente', 'pagada') AND tb.nombre = 'Boleto de equipo'
            UNION
            SELECT v_catalogo.partido_id
        )
        SELECT 1
        FROM seleccion s
        WHERE NOT EXISTS (
            SELECT 1
            FROM partidos x
            JOIN partido p ON p.partido_id = x.partido_id
            WHERE s.seleccion_id <> p.local_id AND s.seleccion_id <> p.visitante_id
        )
    ) THEN
        RAISE EXCEPTION 'La cuenta % ya tiene Boleto de equipo de otra selección y solo se compra el de una (partido %)',
            v_orden.cuenta_id, v_catalogo.partido_id;
    END IF;
    IF v_catalogo.choque IS NOT NULL AND EXISTS (
        WITH fases_equipo AS (
            SELECT DISTINCT cp.fase_venta_id
            FROM catalogo_precio cp
            JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
            JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
            WHERE tb.nombre = 'Boleto de equipo'
        ),
        de_la_cuenta AS (
            SELECT CASE WHEN tb.nombre = 'Boleto de equipo' THEN 'equipo'
                        WHEN tb.nombre = 'Boleto de estadio' OR (tb.nombre = 'Individual' AND r.nombre = 'Fase de grupos') THEN 'grupos'
                   END AS choque
            FROM orden o
            JOIN detalle_orden d ON d.orden_id = o.orden_id
            JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
            JOIN fases_equipo f ON f.fase_venta_id = cp.fase_venta_id
            JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
            JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
            JOIN partido p ON p.partido_id = dc.partido_id
            JOIN ronda r ON r.ronda_id = p.ronda_id
            WHERE o.cuenta_id = v_orden.cuenta_id AND o.estado IN ('pendiente', 'pagada')
        )
        SELECT 1
        FROM de_la_cuenta x
        WHERE v_catalogo.fase_venta_id IN (SELECT fase_venta_id FROM fases_equipo)
          AND x.choque IS NOT NULL AND x.choque <> v_catalogo.choque
    ) THEN
        RAISE EXCEPTION 'Antes del sorteo final el Boleto de equipo no se combina con Boleto de estadio ni con boletos individuales de fase de grupos (cuenta %, partido %)',
            v_orden.cuenta_id, v_catalogo.partido_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_detalle_orden
BEFORE INSERT OR UPDATE OR DELETE ON detalle_orden
FOR EACH ROW EXECUTE FUNCTION validar_detalle_orden();

CREATE FUNCTION reservar_asiento_detalle()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE asiento SET estado = 'reservado' WHERE asiento_id = NEW.asiento_id AND estado = 'disponible';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El asiento % ya no está disponible', NEW.asiento_id;
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER tg_detalle_orden_reserva
AFTER INSERT ON detalle_orden
FOR EACH ROW EXECUTE FUNCTION reservar_asiento_detalle();

CREATE FUNCTION paquete_completo(p_orden_id integer) RETURNS boolean LANGUAGE sql STABLE AS $$
    WITH comprado AS (
        SELECT tb.nombre AS tipo, dc.tipo_boleto_id, dc.partido_id, count(*) AS boletos
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
        JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
        WHERE d.orden_id = p_orden_id AND tb.nombre NOT IN ('Individual', 'Single Match')
        GROUP BY tb.nombre, dc.tipo_boleto_id, dc.partido_id
    ),
    sede AS (
        SELECT DISTINCT c.tipo_boleto_id, p.estadio_id
        FROM comprado c
        JOIN partido p ON p.partido_id = c.partido_id
        WHERE c.tipo IN ('Boleto de estadio', 'Venue Series')
    ),
    sede_incompleta AS (
        SELECT s.tipo_boleto_id, s.estadio_id
        FROM sede s
        JOIN detalle_catalogo dc ON dc.tipo_boleto_id = s.tipo_boleto_id
        JOIN partido p ON p.partido_id = dc.partido_id AND p.estadio_id = s.estadio_id
        LEFT JOIN comprado c ON c.tipo_boleto_id = dc.tipo_boleto_id AND c.partido_id = dc.partido_id
        GROUP BY s.tipo_boleto_id, s.estadio_id
        HAVING count(c.partido_id) <> count(*) OR min(c.boletos) <> max(c.boletos)
    ),
    tipo_equipo AS (
        SELECT DISTINCT tipo_boleto_id, tipo
        FROM comprado
        WHERE tipo IN ('Boleto de equipo', 'Follow My Team')
    ),
    cantidad AS (
        SELECT t.tipo_boleto_id, t.tipo, p.partido_id, p.local_id, p.visitante_id, r.nombre AS ronda,
               coalesce(c.boletos, 0) AS boletos
        FROM tipo_equipo t
        JOIN detalle_catalogo dc ON dc.tipo_boleto_id = t.tipo_boleto_id
        JOIN partido p ON p.partido_id = dc.partido_id
        JOIN ronda r ON r.ronda_id = p.ronda_id
        LEFT JOIN comprado c ON c.tipo_boleto_id = dc.tipo_boleto_id AND c.partido_id = dc.partido_id
    ),
    rivales AS (
        SELECT s.seleccion_id, min(r.seleccion_id) AS rival_1, max(r.seleccion_id) AS rival_2,
               EXISTS (SELECT 1 FROM pais pa JOIN anfitrion a ON a.pais_id = pa.pais_id WHERE pa.codigo = s.codigo) AS anfitrion
        FROM seleccion s
        JOIN seleccion r ON r.grupo_id = s.grupo_id AND r.seleccion_id <> s.seleccion_id
        GROUP BY s.seleccion_id, s.codigo
    ),
    paquetes AS (
        SELECT t.tipo_boleto_id, t.tipo, x.seleccion_id, x.anfitrion,
               coalesce(a.boletos, 0) + coalesce(b.boletos, 0) - coalesce(c.boletos, 0) AS doble
        FROM tipo_equipo t
        CROSS JOIN rivales x
        LEFT JOIN cantidad a ON a.tipo_boleto_id = t.tipo_boleto_id AND a.ronda = 'Fase de grupos'
         AND least(a.local_id, a.visitante_id) = least(x.seleccion_id, x.rival_1)
         AND greatest(a.local_id, a.visitante_id) = greatest(x.seleccion_id, x.rival_1)
        LEFT JOIN cantidad b ON b.tipo_boleto_id = t.tipo_boleto_id AND b.ronda = 'Fase de grupos'
         AND least(b.local_id, b.visitante_id) = least(x.seleccion_id, x.rival_2)
         AND greatest(b.local_id, b.visitante_id) = greatest(x.seleccion_id, x.rival_2)
        LEFT JOIN cantidad c ON c.tipo_boleto_id = t.tipo_boleto_id AND c.ronda = 'Fase de grupos'
         AND least(c.local_id, c.visitante_id) = least(x.rival_1, x.rival_2)
         AND greatest(c.local_id, c.visitante_id) = greatest(x.rival_1, x.rival_2)
    )
    SELECT NOT EXISTS (SELECT 1 FROM sede_incompleta)
       AND NOT EXISTS (
           SELECT 1 FROM paquetes
           WHERE doble < 0 OR doble % 2 <> 0 OR (tipo = 'Follow My Team' AND anfitrion AND doble <> 0))
       AND NOT EXISTS (
           SELECT 1
           FROM cantidad c
           LEFT JOIN paquetes l ON l.tipo_boleto_id = c.tipo_boleto_id AND l.seleccion_id = c.local_id
           LEFT JOIN paquetes v ON v.tipo_boleto_id = c.tipo_boleto_id AND v.seleccion_id = c.visitante_id
           WHERE c.boletos <> coalesce(l.doble, 0) / 2 + coalesce(v.doble, 0) / 2);
$$;

CREATE FUNCTION validar_transaccion()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_orden   record;
    v_metodo  varchar(30);
    v_total   numeric(10,2);
BEGIN
    IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'La transacción % no se modifica ni se borra', OLD.transaccion_id;
    END IF;

    SELECT fecha_hora, estado INTO v_orden FROM orden WHERE orden_id = NEW.orden_id FOR UPDATE;
    IF v_orden.estado <> 'pendiente' THEN
        RAISE EXCEPTION 'La orden % está % y ya no se paga', NEW.orden_id, v_orden.estado;
    END IF;
    IF NEW.fecha_hora IS NULL THEN
        NEW.fecha_hora := v_orden.fecha_hora;
    END IF;
    IF NEW.numero_operacion IS NULL THEN
        NEW.numero_operacion := lpad(NEW.transaccion_id::text, 12, '0');
    END IF;
    IF NEW.estado IS NULL THEN
        NEW.estado := 'aprobada';
    END IF;
    IF NEW.fecha_hora < v_orden.fecha_hora THEN
        RAISE EXCEPTION 'El pago de la orden % es antes de la orden (%)', NEW.orden_id, v_orden.fecha_hora;
    END IF;
    IF EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
        WHERE d.orden_id = NEW.orden_id AND NEW.fecha_hora::date > fv.fecha_fin
    ) THEN
        RAISE EXCEPTION 'El pago de la orden % es del % y su fase de venta ya cerró', NEW.orden_id, NEW.fecha_hora::date;
    END IF;
    IF EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
        JOIN partido p ON p.partido_id = dc.partido_id
        WHERE d.orden_id = NEW.orden_id AND NEW.fecha_hora >= p.fecha + p.hora_inicio
    ) THEN
        RAISE EXCEPTION 'El pago de la orden % es del % y uno de sus partidos ya empezó', NEW.orden_id, NEW.fecha_hora;
    END IF;

    SELECT sum(d.precio) INTO v_total
    FROM detalle_orden d
    WHERE d.orden_id = NEW.orden_id;
    IF v_total IS NULL THEN
        RAISE EXCEPTION 'La orden % no tiene detalles', NEW.orden_id;
    END IF;
    IF NEW.monto IS NULL THEN
        NEW.monto := v_total;
    END IF;
    IF NEW.monto <> v_total THEN
        RAISE EXCEPTION 'La transacción cobra % y la orden % suma %', NEW.monto, NEW.orden_id, v_total;
    END IF;

    SELECT nombre INTO v_metodo FROM metodo_pago WHERE metodo_pago_id = NEW.metodo_pago_id;
    IF NEW.terminacion IS NOT NULL AND v_metodo NOT IN ('Visa', 'Mastercard') THEN
        RAISE EXCEPTION 'Solo los pagos con Visa o Mastercard llevan terminación de tarjeta, no %', v_metodo;
    END IF;
    IF v_metodo <> 'Visa' AND EXISTS (
        SELECT 1
        FROM detalle_orden d
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
        WHERE d.orden_id = NEW.orden_id AND fv.nombre = 'Sorteo preferente de Visa'
    ) THEN
        RAISE EXCEPTION 'La orden % es de la preventa de Visa y solo se paga con Visa', NEW.orden_id;
    END IF;

    IF NEW.estado = 'aprobada' THEN
        IF EXISTS (SELECT 1 FROM transaccion WHERE orden_id = NEW.orden_id AND estado = 'aprobada') THEN
            RAISE EXCEPTION 'La orden % ya tiene un pago aprobado', NEW.orden_id;
        END IF;
        IF NOT paquete_completo(NEW.orden_id) THEN
            RAISE EXCEPTION 'La orden % tiene un paquete incompleto: debe llevar todos sus partidos con los mismos boletos', NEW.orden_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_transaccion
BEFORE INSERT OR UPDATE OR DELETE ON transaccion
FOR EACH ROW EXECUTE FUNCTION validar_transaccion();

CREATE FUNCTION pagar_orden_transaccion()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE orden SET estado = 'pagada' WHERE orden_id = NEW.orden_id AND estado = 'pendiente';
    RETURN NULL;
END;
$$;

CREATE TRIGGER tg_transaccion_orden
AFTER INSERT ON transaccion
FOR EACH ROW WHEN (NEW.estado = 'aprobada')
EXECUTE FUNCTION pagar_orden_transaccion();

CREATE FUNCTION validar_boleto()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_pago  record;
BEGIN
    IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'El boleto % no se modifica ni se borra', OLD.boleto_id;
    END IF;
    IF NEW.folio IS NULL THEN
        NEW.folio := 'BOL26-' || lpad(NEW.boleto_id::text, 8, '0');
    END IF;
    SELECT t.estado, t.orden_id, o.estado AS estado_orden INTO v_pago
    FROM transaccion t
    JOIN orden o ON o.orden_id = t.orden_id
    WHERE t.transaccion_id = NEW.transaccion_id;
    IF v_pago.estado <> 'aprobada' OR v_pago.estado_orden <> 'pagada' THEN
        RAISE EXCEPTION 'El boleto necesita una transacción aprobada de una orden pagada (transacción %)', NEW.transaccion_id;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM detalle_orden WHERE orden_id = v_pago.orden_id AND asiento_id = NEW.asiento_id) THEN
        RAISE EXCEPTION 'El asiento % no está en la orden %', NEW.asiento_id, v_pago.orden_id;
    END IF;
    IF (SELECT estado FROM asiento WHERE asiento_id = NEW.asiento_id) <> 'ocupado' THEN
        RAISE EXCEPTION 'El asiento % debe estar ocupado para emitir su boleto', NEW.asiento_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_boleto
BEFORE INSERT OR UPDATE OR DELETE ON boleto
FOR EACH ROW EXECUTE FUNCTION validar_boleto();

CREATE FUNCTION validar_asiento()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.estado <> 'disponible' THEN
            RAISE EXCEPTION 'El asiento % está % y no se borra', OLD.asiento_id, OLD.estado;
        END IF;
        RETURN OLD;
    END IF;
    IF TG_OP = 'INSERT' THEN
        IF NEW.estado <> 'disponible' THEN
            RAISE EXCEPTION 'Un asiento nuevo empieza disponible, no %', NEW.estado;
        END IF;
        IF EXISTS (
            SELECT 1
            FROM bloque_categoria nb
            JOIN bloque_categoria ob ON ob.partido_id = nb.partido_id AND ob.nombre = nb.nombre
            JOIN asiento a ON a.bloque_categoria_id = ob.bloque_categoria_id
            WHERE nb.bloque_categoria_id = NEW.bloque_categoria_id
              AND a.fila = NEW.fila AND a.numero = NEW.numero
        ) THEN
            RAISE EXCEPTION 'La fila % número % ya existe en ese bloque y partido (bloque_categoria %)', NEW.fila, NEW.numero, NEW.bloque_categoria_id;
        END IF;
        RETURN NEW;
    END IF;
    IF NEW.asiento_id <> OLD.asiento_id OR NEW.bloque_categoria_id <> OLD.bloque_categoria_id
       OR NEW.fila <> OLD.fila OR NEW.numero <> OLD.numero OR NEW.accesible <> OLD.accesible THEN
        RAISE EXCEPTION 'Del asiento % solo cambia el estado', OLD.asiento_id;
    END IF;
    IF NEW.estado = OLD.estado THEN
        RETURN NEW;
    END IF;
    IF OLD.estado = 'disponible' AND NEW.estado = 'reservado' THEN
        IF NOT EXISTS (
            SELECT 1 FROM detalle_orden d JOIN orden o ON o.orden_id = d.orden_id
            WHERE d.asiento_id = NEW.asiento_id AND o.estado = 'pendiente'
        ) THEN
            RAISE EXCEPTION 'El asiento % solo se reserva desde una orden pendiente', NEW.asiento_id;
        END IF;
    ELSIF OLD.estado = 'reservado' AND NEW.estado = 'ocupado' THEN
        IF NOT EXISTS (
            SELECT 1 FROM detalle_orden d JOIN orden o ON o.orden_id = d.orden_id
            WHERE d.asiento_id = NEW.asiento_id AND o.estado = 'pagada'
        ) THEN
            RAISE EXCEPTION 'El asiento % solo se ocupa cuando su orden está pagada', NEW.asiento_id;
        END IF;
    ELSIF OLD.estado = 'reservado' AND NEW.estado = 'disponible' THEN
        IF EXISTS (
            SELECT 1 FROM detalle_orden d JOIN orden o ON o.orden_id = d.orden_id
            WHERE d.asiento_id = NEW.asiento_id AND o.estado IN ('pendiente', 'pagada')
        ) THEN
            RAISE EXCEPTION 'El asiento % sigue en una orden pendiente o pagada', NEW.asiento_id;
        END IF;
    ELSE
        RAISE EXCEPTION 'El asiento % no pasa de % a %', NEW.asiento_id, OLD.estado, NEW.estado;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_asiento
BEFORE INSERT OR UPDATE OR DELETE ON asiento
FOR EACH ROW EXECUTE FUNCTION validar_asiento();

CREATE FUNCTION validar_movimiento()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_boleto  record;
    v_ultimo  timestamp;
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'El movimiento % no se borra', OLD.movimiento_id;
    END IF;
    IF TG_OP = 'UPDATE' THEN
        IF NEW.movimiento_id <> OLD.movimiento_id OR NEW.boleto_id <> OLD.boleto_id
           OR NEW.cuenta_origen_id <> OLD.cuenta_origen_id OR NEW.cuenta_destino_id <> OLD.cuenta_destino_id
           OR NEW.tipo_movimiento <> OLD.tipo_movimiento OR NEW.monto <> OLD.monto OR NEW.fecha <> OLD.fecha THEN
            RAISE EXCEPTION 'Del movimiento % solo cambia el estado', OLD.movimiento_id;
        END IF;
        IF NEW.estado <> OLD.estado AND (OLD.estado <> 'pendiente' OR NEW.estado = 'pendiente') THEN
            RAISE EXCEPTION 'El movimiento % está % y ya no cambia', OLD.movimiento_id, OLD.estado;
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.estado <> 'pendiente' THEN
        RAISE EXCEPTION 'Un movimiento nuevo empieza pendiente, no %', NEW.estado;
    END IF;
    IF NEW.tipo_movimiento = 'transferencia' AND NEW.monto <> 0 THEN
        RAISE EXCEPTION 'Una transferencia no lleva monto';
    END IF;
    IF NEW.tipo_movimiento = 'reventa' AND (NEW.monto IS NULL OR NEW.monto <= 0) THEN
        RAISE EXCEPTION 'La reventa necesita un monto mayor a 0';
    END IF;

    SELECT t.fecha_hora AS compra, p.fecha + p.hora_inicio AS inicio, c.hospitalidad INTO v_boleto
    FROM boleto b
    JOIN transaccion t ON t.transaccion_id = b.transaccion_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    JOIN partido p ON p.partido_id = bc.partido_id
    WHERE b.boleto_id = NEW.boleto_id;
    IF v_boleto.hospitalidad THEN
        RAISE EXCEPTION 'El boleto % es de hospitalidad y no se transfiere ni se revende', NEW.boleto_id;
    END IF;
    IF NEW.fecha <= v_boleto.compra OR NEW.fecha >= v_boleto.inicio THEN
        RAISE EXCEPTION 'El movimiento del boleto % debe ser entre la compra (%) y el partido (%)',
            NEW.boleto_id, v_boleto.compra, v_boleto.inicio;
    END IF;
    IF EXISTS (SELECT 1 FROM movimiento WHERE boleto_id = NEW.boleto_id AND estado = 'pendiente') THEN
        RAISE EXCEPTION 'El boleto % ya tiene un movimiento pendiente', NEW.boleto_id;
    END IF;
    SELECT max(fecha) INTO v_ultimo FROM movimiento WHERE boleto_id = NEW.boleto_id;
    IF v_ultimo IS NOT NULL AND NEW.fecha <= v_ultimo THEN
        RAISE EXCEPTION 'El boleto % ya tiene un movimiento del % o después', NEW.boleto_id, v_ultimo;
    END IF;
    IF NEW.cuenta_origen_id <> dueno_boleto(NEW.boleto_id) THEN
        RAISE EXCEPTION 'La cuenta % no es dueña del boleto %', NEW.cuenta_origen_id, NEW.boleto_id;
    END IF;
    IF NEW.tipo_movimiento = 'reventa' AND EXISTS (
        SELECT 1
        FROM boleto b
        JOIN transaccion t ON t.transaccion_id = b.transaccion_id
        JOIN detalle_orden d ON d.orden_id = t.orden_id AND d.asiento_id = b.asiento_id
        JOIN asiento a ON a.asiento_id = b.asiento_id
        JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
        JOIN partido p ON p.partido_id = bc.partido_id
        JOIN estadio e ON e.estadio_id = p.estadio_id
        JOIN ciudad_sede cs ON cs.ciudad_sede_id = e.ciudad_sede_id
        JOIN cuenta c ON c.cuenta_id = NEW.cuenta_origen_id
        WHERE b.boleto_id = NEW.boleto_id AND NEW.monto > d.precio AND (c.pais = 'México' OR cs.nombre = 'Toronto')
    ) THEN
        RAISE EXCEPTION 'La reventa del boleto % pasa de su precio original: un residente de México o un partido en Toronto se revende a lo más al precio pagado', NEW.boleto_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_movimiento
BEFORE INSERT OR UPDATE OR DELETE ON movimiento
FOR EACH ROW EXECUTE FUNCTION validar_movimiento();

CREATE FUNCTION validar_catalogo_precio()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF (TG_OP = 'DELETE' OR (NEW.detalle_catalogo_id, NEW.categoria_id, NEW.fase_venta_id)
                            IS DISTINCT FROM (OLD.detalle_catalogo_id, OLD.categoria_id, OLD.fase_venta_id))
       AND EXISTS (SELECT 1 FROM detalle_orden WHERE catalogo_precio_id = OLD.catalogo_precio_id) THEN
        RAISE EXCEPTION 'El precio % ya está en órdenes: solo cambia su precio base', OLD.catalogo_precio_id;
    END IF;
    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER tg_catalogo_precio
BEFORE UPDATE OR DELETE ON catalogo_precio
FOR EACH ROW EXECUTE FUNCTION validar_catalogo_precio();
