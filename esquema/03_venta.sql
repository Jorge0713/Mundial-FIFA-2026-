DROP PROCEDURE IF EXISTS comprar(integer, integer, smallint, timestamp, metodo_pago, integer);
DROP PROCEDURE IF EXISTS transferir(integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS revender(integer, integer, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS registrar_movimiento(integer, integer, tipo_movimiento, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS responder_movimiento(integer, boolean);
DROP FUNCTION IF EXISTS dueno_boleto(integer);

CREATE INDEX IF NOT EXISTS ix_asiento_disponible ON asiento (bloque_categoria_id, asiento_id) WHERE estado = 'disponible';
CREATE INDEX IF NOT EXISTS ix_boleto_detalle_orden ON boleto (detalle_orden_id);
CREATE INDEX IF NOT EXISTS ix_movimiento_boleto ON movimiento (boleto_id);

CREATE PROCEDURE comprar(
    p_cuenta_id    integer,
    p_precio_producto_id  integer,
    p_cantidad     smallint,
    p_fecha_hora   timestamp,
    p_metodo_pago  metodo_pago,
    INOUT p_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nacimiento   date;
    v_precio       numeric(10,2);
    v_categoria    integer;
    v_es_lista     boolean;
    v_fase         varchar(100);
    v_fase_inicio  date;
    v_fase_fin     date;
    v_detalle      integer;
    v_partido      record;
    v_bloque       integer;
    v_faltan       integer;
    v_tomados      integer[];
    v_asientos     integer[];
    v_orden        record;
BEGIN
    SELECT fecha_nacimiento INTO v_nacimiento FROM cuenta WHERE cuenta_id = p_cuenta_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La cuenta % no existe', p_cuenta_id;
    END IF;
    IF age(p_fecha_hora::date, v_nacimiento) < INTERVAL '18 years' THEN
        RAISE EXCEPTION 'La cuenta % es menor de edad en %', p_cuenta_id, p_fecha_hora;
    END IF;
    IF p_cantidad NOT BETWEEN 1 AND 4 THEN
        RAISE EXCEPTION 'Cantidad % fuera de 1 a 4', p_cantidad;
    END IF;

    SELECT precio INTO v_precio FROM precio_producto WHERE precio_producto_id = p_precio_producto_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El producto % no existe', p_precio_producto_id;
    END IF;

    SELECT lp.categoria_id, fv.nombre, fv.fecha_inicio, fv.fecha_fin
    INTO v_categoria, v_fase, v_fase_inicio, v_fase_fin
    FROM oferta_boleto lp
    JOIN fase_venta fv ON fv.fase_venta_id = lp.fase_venta_id
    WHERE lp.precio_producto_id = p_precio_producto_id;
    v_es_lista := FOUND;

    IF v_es_lista THEN
        IF v_fase = 'Aficionados de federaciones clasificadas de última hora' THEN
            RAISE EXCEPTION 'No se vende en la fase %', v_fase;
        END IF;
        IF p_fecha_hora::date NOT BETWEEN v_fase_inicio AND v_fase_fin THEN
            RAISE EXCEPTION 'El producto % es de la fase % (% a %), no se compra el %',
                p_precio_producto_id, v_fase, v_fase_inicio, v_fase_fin, p_fecha_hora::date;
        END IF;
        IF v_fase = 'Sorteo preferente de Visa' AND p_metodo_pago <> 'visa' THEN
            RAISE EXCEPTION 'En la fase % solo se paga con Visa', v_fase;
        END IF;
    ELSE
        SELECT categoria_id INTO v_categoria FROM categoria WHERE nombre = 'Hospitalidad';
        IF NOT EXISTS (SELECT 1 FROM hospitalidad WHERE precio_producto_id = p_precio_producto_id) THEN
            RAISE EXCEPTION 'El producto % no es oferta de boleto ni hospitalidad', p_precio_producto_id;
        END IF;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM (SELECT partido_venta_id FROM oferta_boleto_partido WHERE precio_producto_id = p_precio_producto_id
              UNION ALL
              SELECT partido_venta_id FROM hospitalidad_partido WHERE precio_producto_id = p_precio_producto_id) x
        JOIN partido_venta pv ON pv.partido_venta_id = x.partido_venta_id
        JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
        WHERE p_fecha_hora >= pv.fecha + p.hora_inicio
    ) THEN
        RAISE EXCEPTION 'El producto % tiene un partido que ya empezó el %', p_precio_producto_id, p_fecha_hora;
    END IF;

    IF p_orden_id IS NULL THEN
        p_orden_id := nextval(pg_get_serial_sequence('orden', 'orden_id'));
        INSERT INTO orden (orden_id, cuenta_id, fecha_hora, folio, metodo_pago)
        VALUES (p_orden_id, p_cuenta_id, p_fecha_hora, 'FWC26-' || lpad(p_orden_id::text, 8, '0'), p_metodo_pago);
    ELSE
        SELECT cuenta_id, fecha_hora, metodo_pago INTO v_orden FROM orden WHERE orden_id = p_orden_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'La orden % no existe', p_orden_id;
        END IF;
        IF v_orden.cuenta_id <> p_cuenta_id OR v_orden.fecha_hora <> p_fecha_hora OR v_orden.metodo_pago <> p_metodo_pago THEN
            RAISE EXCEPTION 'La orden % es de la cuenta % del % con %', p_orden_id, v_orden.cuenta_id, v_orden.fecha_hora, v_orden.metodo_pago;
        END IF;
        IF EXISTS (SELECT 1 FROM detalle_orden WHERE orden_id = p_orden_id AND precio_producto_id = p_precio_producto_id) THEN
            RAISE EXCEPTION 'La orden % ya tiene el producto %', p_orden_id, p_precio_producto_id;
        END IF;
    END IF;

    INSERT INTO detalle_orden (orden_id, precio_producto_id, cantidad, precio_unitario)
    VALUES (p_orden_id, p_precio_producto_id, p_cantidad, v_precio)
    RETURNING detalle_orden_id INTO v_detalle;

    FOR v_partido IN
        SELECT partido_venta_id FROM oferta_boleto_partido WHERE precio_producto_id = p_precio_producto_id
        UNION ALL
        SELECT partido_venta_id FROM hospitalidad_partido WHERE precio_producto_id = p_precio_producto_id
    LOOP
        v_asientos := '{}';
        v_faltan := p_cantidad;
        FOR v_bloque IN
            SELECT bloque_categoria_id FROM bloque_categoria
            WHERE partido_venta_id = v_partido.partido_venta_id AND categoria_id = v_categoria
            ORDER BY bloque_categoria_id
        LOOP
            SELECT array_agg(asiento_id) INTO v_tomados
            FROM (SELECT asiento_id FROM asiento
                  WHERE bloque_categoria_id = v_bloque AND estado = 'disponible'
                  ORDER BY asiento_id
                  LIMIT v_faltan
                  FOR UPDATE SKIP LOCKED) s;
            IF v_tomados IS NOT NULL THEN
                v_asientos := v_asientos || v_tomados;
                v_faltan := v_faltan - cardinality(v_tomados);
            END IF;
            EXIT WHEN v_faltan = 0;
        END LOOP;
        IF v_faltan > 0 THEN
            RAISE EXCEPTION 'No hay % asientos disponibles de la categoría % en el partido %',
                p_cantidad, v_categoria, v_partido.partido_venta_id;
        END IF;

        UPDATE asiento SET estado = 'ocupado' WHERE asiento_id = ANY (v_asientos);
        INSERT INTO boleto (detalle_orden_id, asiento_id)
        SELECT v_detalle, unnest(v_asientos);
    END LOOP;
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
         JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
         JOIN orden o ON o.orden_id = d.orden_id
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
    SELECT o.fecha_hora, pv.fecha + p.hora_inicio, h.precio_producto_id IS NOT NULL
    INTO v_compra, v_inicio, v_hosp
    FROM boleto b
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN orden o ON o.orden_id = d.orden_id
    LEFT JOIN hospitalidad h ON h.precio_producto_id = d.precio_producto_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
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
