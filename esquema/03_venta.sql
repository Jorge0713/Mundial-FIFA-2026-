DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS pagar(integer, integer, timestamp, varchar, char, boolean, integer);
DROP PROCEDURE IF EXISTS liberar_orden(integer, estado_orden);
DROP PROCEDURE IF EXISTS transferir(integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS revender(integer, integer, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS registrar_movimiento(integer, integer, tipo_movimiento, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS responder_movimiento(integer, boolean);
DROP FUNCTION IF EXISTS dueno_boleto(integer);

DROP INDEX IF EXISTS ix_asiento_disponible;
CREATE INDEX ix_asiento_disponible ON asiento (bloque_categoria_id, asiento_id) WHERE estado = 'disponible';
CREATE INDEX IF NOT EXISTS ix_detalle_orden_orden ON detalle_orden (orden_id);
CREATE INDEX IF NOT EXISTS ix_movimiento_boleto ON movimiento (boleto_id);

CREATE PROCEDURE comprar(
    p_cuenta_id         integer,
    p_tipo_boleto_id    integer,
    p_partido_venta_id  integer,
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
    IF v_tipo = 'Individual' THEN
        IF p_partido_venta_id IS NULL OR NOT EXISTS (
            SELECT 1 FROM detalle_catalogo WHERE tipo_boleto_id = p_tipo_boleto_id AND partido_venta_id = p_partido_venta_id
        ) THEN
            RAISE EXCEPTION 'El partido % no se vende como boleto individual', p_partido_venta_id;
        END IF;
    ELSIF p_partido_venta_id IS NOT NULL THEN
        RAISE EXCEPTION 'El tipo % se compra completo, sin elegir partido', v_tipo;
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
        SELECT dc.partido_venta_id, cp.catalogo_precio_id, pv.fecha + p.hora_inicio AS inicio
        FROM detalle_catalogo dc
        JOIN partido_venta pv ON pv.partido_venta_id = dc.partido_venta_id
        JOIN partido p ON p.partido_venta_id = dc.partido_venta_id
        LEFT JOIN catalogo_precio cp ON cp.detalle_catalogo_id = dc.detalle_catalogo_id
             AND cp.categoria_id = p_categoria_id AND cp.fase_venta_id = p_fase_venta_id
        WHERE dc.tipo_boleto_id = p_tipo_boleto_id
          AND (p_partido_venta_id IS NULL OR dc.partido_venta_id = p_partido_venta_id)
        ORDER BY dc.partido_venta_id
    LOOP
        IF v_partido.catalogo_precio_id IS NULL THEN
            RAISE EXCEPTION 'El partido % de % no tiene precio en la categoría % y la fase %', v_partido.partido_venta_id, v_tipo, p_categoria_id, v_fase.nombre;
        END IF;
        IF p_fecha_hora >= v_partido.inicio THEN
            RAISE EXCEPTION 'El partido % ya empezó el %', v_partido.partido_venta_id, p_fecha_hora;
        END IF;

        SELECT array_agg(asiento_id) INTO v_asientos
        FROM (SELECT a.asiento_id
              FROM asiento a
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              WHERE bc.partido_venta_id = v_partido.partido_venta_id AND bc.categoria_id = p_categoria_id
                AND a.estado = 'disponible'
              ORDER BY a.asiento_id
              LIMIT p_cantidad
              FOR UPDATE OF a SKIP LOCKED) s;
        IF coalesce(cardinality(v_asientos), 0) < p_cantidad THEN
            RAISE EXCEPTION 'No hay % asientos disponibles de la categoría % en el partido %',
                p_cantidad, p_categoria_id, v_partido.partido_venta_id;
        END IF;

        UPDATE asiento SET estado = 'reservado' WHERE asiento_id = ANY (v_asientos);
        INSERT INTO detalle_orden (orden_id, catalogo_precio_id, asiento_id)
        SELECT p_orden_id, v_partido.catalogo_precio_id, x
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

    SELECT sum(cp.precio_unitario) INTO v_monto
    FROM detalle_orden d
    JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
    WHERE d.orden_id = p_orden_id;
    IF v_monto IS NULL THEN
        RAISE EXCEPTION 'La orden % no tiene detalles', p_orden_id;
    END IF;

    INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado, terminacion)
    VALUES (p_orden_id, p_metodo_pago_id, p_fecha_hora, p_numero_operacion, v_monto,
            CASE WHEN p_aprobada THEN 'aprobada'::estado_transaccion ELSE 'rechazada'::estado_transaccion END, p_terminacion)
    RETURNING transaccion_id INTO p_transaccion_id;

    IF p_aprobada THEN
        UPDATE orden SET estado = 'pagada' WHERE orden_id = p_orden_id;
        UPDATE asiento SET estado = 'ocupado'
        WHERE asiento_id IN (SELECT asiento_id FROM detalle_orden WHERE orden_id = p_orden_id);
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
    UPDATE asiento SET estado = 'disponible'
    WHERE asiento_id IN (SELECT asiento_id FROM detalle_orden WHERE orden_id = p_orden_id) AND estado = 'reservado';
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
    SELECT t.fecha_hora, pv.fecha + p.hora_inicio, c.hospitalidad
    INTO v_compra, v_inicio, v_hosp
    FROM boleto b
    JOIN transaccion t ON t.transaccion_id = b.transaccion_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN categoria c ON c.categoria_id = bc.categoria_id
    JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
    JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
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
