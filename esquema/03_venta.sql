DROP PROCEDURE IF EXISTS comprar(integer, integer, smallint, timestamp, metodo_pago, integer);
DROP PROCEDURE IF EXISTS comprar_paquete(integer, integer, integer, integer, smallint, timestamp, metodo_pago, integer);
DROP PROCEDURE IF EXISTS agregar_detalle(integer, integer, smallint, numeric, integer);
DROP PROCEDURE IF EXISTS abrir_orden(integer, timestamp, metodo_pago, integer);
DROP PROCEDURE IF EXISTS transferir(integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS revender(integer, integer, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS registrar_movimiento(integer, integer, tipo_movimiento, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS responder_movimiento(integer, boolean);
DROP FUNCTION IF EXISTS dueno_boleto(integer);

CREATE INDEX IF NOT EXISTS ix_asiento_disponible ON asiento (bloque_categoria_id, asiento_id) WHERE estado = 'disponible';
CREATE INDEX IF NOT EXISTS ix_boleto_detalle_orden ON boleto (detalle_orden_id);
CREATE INDEX IF NOT EXISTS ix_movimiento_boleto ON movimiento (boleto_id);

CREATE PROCEDURE abrir_orden(
    p_cuenta_id    integer,
    p_fecha_hora   timestamp,
    p_metodo_pago  metodo_pago,
    INOUT p_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nacimiento  date;
    v_orden       record;
BEGIN
    SELECT fecha_nacimiento INTO v_nacimiento FROM cuenta WHERE cuenta_id = p_cuenta_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La cuenta % no existe', p_cuenta_id;
    END IF;
    IF age(p_fecha_hora::date, v_nacimiento) < INTERVAL '18 years' THEN
        RAISE EXCEPTION 'La cuenta % es menor de edad en %', p_cuenta_id, p_fecha_hora;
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
    END IF;
END;
$$;

CREATE PROCEDURE agregar_detalle(
    p_orden_id           integer,
    p_precio_partido_id  integer,
    p_cantidad           smallint,
    p_precio_unitario    numeric,
    INOUT p_detalle_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_categoria_partido  integer;
    v_bloque             integer;
    v_faltan             integer;
    v_tomados            integer[];
    v_asientos           integer[] := '{}';
BEGIN
    SELECT categoria_partido_id INTO v_categoria_partido FROM precio_partido WHERE precio_partido_id = p_precio_partido_id;
    INSERT INTO detalle_orden (orden_id, precio_partido_id, cantidad, precio_unitario)
    VALUES (p_orden_id, p_precio_partido_id, p_cantidad, p_precio_unitario)
    RETURNING detalle_orden_id INTO p_detalle_orden_id;

    v_faltan := p_cantidad;
    FOR v_bloque IN
        SELECT bloque_categoria_id FROM bloque_categoria
        WHERE categoria_partido_id = v_categoria_partido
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
        RAISE EXCEPTION 'No hay % asientos disponibles en la categoría del partido %', p_cantidad, v_categoria_partido;
    END IF;

    UPDATE asiento SET estado = 'ocupado' WHERE asiento_id = ANY (v_asientos);
    INSERT INTO boleto (detalle_orden_id, asiento_id)
    SELECT p_detalle_orden_id, unnest(v_asientos);
END;
$$;

CREATE PROCEDURE comprar(
    p_cuenta_id          integer,
    p_precio_partido_id  integer,
    p_cantidad           smallint,
    p_fecha_hora         timestamp,
    p_metodo_pago        metodo_pago,
    INOUT p_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v          record;
    v_detalle  integer;
BEGIN
    IF p_cantidad NOT BETWEEN 1 AND 4 THEN
        RAISE EXCEPTION 'Cantidad % fuera de 1 a 4', p_cantidad;
    END IF;
    SELECT pr.precio, fv.nombre AS fase, fv.fecha_inicio, fv.fecha_fin, c.nombre AS categoria, c.hospitalidad,
           r.nombre AS ronda, pv.fecha + p.hora_inicio AS inicio
    INTO v
    FROM precio_partido pr
    JOIN fase_venta fv ON fv.fase_venta_id = pr.fase_venta_id
    JOIN categoria_partido cp ON cp.categoria_partido_id = pr.categoria_partido_id
    JOIN categoria c ON c.categoria_id = cp.categoria_id
    JOIN partido_venta pv ON pv.partido_venta_id = cp.partido_venta_id
    JOIN ronda r ON r.ronda_id = pv.ronda_id
    JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
    WHERE pr.precio_partido_id = p_precio_partido_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El precio % no existe', p_precio_partido_id;
    END IF;
    IF v.fase = 'Aficionados de federaciones clasificadas de última hora' THEN
        RAISE EXCEPTION 'No se vende en la fase %', v.fase;
    END IF;
    IF p_fecha_hora::date NOT BETWEEN v.fecha_inicio AND v.fecha_fin THEN
        RAISE EXCEPTION 'El precio % es de la fase % (% a %), no se compra el %',
            p_precio_partido_id, v.fase, v.fecha_inicio, v.fecha_fin, p_fecha_hora::date;
    END IF;
    IF v.fase = 'Sorteo preferente de Visa' AND p_metodo_pago <> 'visa' THEN
        RAISE EXCEPTION 'En la fase % solo se paga con Visa', v.fase;
    END IF;
    IF v.hospitalidad AND v.ronda = 'Final' THEN
        RAISE EXCEPTION 'La hospitalidad de la final solo se vende en serie (Serie multipartido o Camino a la final)';
    END IF;
    IF p_fecha_hora >= v.inicio THEN
        RAISE EXCEPTION 'El partido del precio % ya empezó el %', p_precio_partido_id, p_fecha_hora;
    END IF;

    CALL abrir_orden(p_cuenta_id, p_fecha_hora, p_metodo_pago, p_orden_id);
    IF EXISTS (SELECT 1 FROM detalle_orden d
               WHERE d.orden_id = p_orden_id AND d.precio_partido_id = p_precio_partido_id
                 AND NOT EXISTS (SELECT 1 FROM detalle_paquete dp WHERE dp.detalle_orden_id = d.detalle_orden_id)) THEN
        RAISE EXCEPTION 'La orden % ya tiene el precio %', p_orden_id, p_precio_partido_id;
    END IF;
    CALL agregar_detalle(p_orden_id, p_precio_partido_id, p_cantidad, v.precio, v_detalle);
END;
$$;

CREATE PROCEDURE comprar_paquete(
    p_cuenta_id      integer,
    p_paquete_id     integer,
    p_categoria_id   integer,
    p_fase_venta_id  integer,
    p_cantidad       smallint,
    p_fecha_hora     timestamp,
    p_metodo_pago    metodo_pago,
    INOUT p_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_tipo       varchar(50);
    v_descuento  numeric(4,2);
    v_categoria  record;
    v_fase       record;
    v_partido    record;
    v_detalle    integer;
BEGIN
    IF p_cantidad NOT BETWEEN 1 AND 4 THEN
        RAISE EXCEPTION 'Cantidad % fuera de 1 a 4', p_cantidad;
    END IF;
    SELECT tp.nombre, pq.descuento INTO v_tipo, v_descuento
    FROM paquete pq
    JOIN tipo_paquete tp ON tp.tipo_paquete_id = pq.tipo_paquete_id
    WHERE pq.paquete_id = p_paquete_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El paquete % no existe', p_paquete_id;
    END IF;
    SELECT nombre, hospitalidad INTO v_categoria FROM categoria WHERE categoria_id = p_categoria_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La categoría % no existe', p_categoria_id;
    END IF;
    SELECT nombre, fecha_inicio, fecha_fin INTO v_fase FROM fase_venta WHERE fase_venta_id = p_fase_venta_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La fase % no existe', p_fase_venta_id;
    END IF;
    IF v_tipo IN ('Boleto de estadio', 'Boleto específico para un equipo') THEN
        IF v_categoria.nombre NOT IN ('Categoría 1', 'Categoría 2', 'Categoría 3')
           OR v_fase.nombre NOT IN ('Sorteo preferente de Visa', 'Sorteo anticipado') THEN
            RAISE EXCEPTION 'El % se vende en Categorías 1 a 3 en la preventa Visa o el sorteo anticipado', v_tipo;
        END IF;
    ELSIF NOT v_categoria.hospitalidad THEN
        RAISE EXCEPTION 'El paquete % es de hospitalidad y la categoría % no', p_paquete_id, v_categoria.nombre;
    END IF;
    IF p_fecha_hora::date NOT BETWEEN v_fase.fecha_inicio AND v_fase.fecha_fin THEN
        RAISE EXCEPTION 'La fase % es del % al %, no se compra el %', v_fase.nombre, v_fase.fecha_inicio, v_fase.fecha_fin, p_fecha_hora::date;
    END IF;
    IF v_fase.nombre = 'Sorteo preferente de Visa' AND p_metodo_pago <> 'visa' THEN
        RAISE EXCEPTION 'En la fase % solo se paga con Visa', v_fase.nombre;
    END IF;
    IF EXISTS (
        SELECT 1
        FROM paquete_partido pp
        JOIN partido_venta pv ON pv.partido_venta_id = pp.partido_venta_id
        JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
        WHERE pp.paquete_id = p_paquete_id AND p_fecha_hora >= pv.fecha + p.hora_inicio
    ) THEN
        RAISE EXCEPTION 'El paquete % tiene un partido que ya empezó el %', p_paquete_id, p_fecha_hora;
    END IF;

    CALL abrir_orden(p_cuenta_id, p_fecha_hora, p_metodo_pago, p_orden_id);
    IF EXISTS (SELECT 1 FROM detalle_paquete dp JOIN detalle_orden d ON d.detalle_orden_id = dp.detalle_orden_id
               WHERE d.orden_id = p_orden_id AND dp.paquete_id = p_paquete_id) THEN
        RAISE EXCEPTION 'La orden % ya tiene el paquete %', p_orden_id, p_paquete_id;
    END IF;

    FOR v_partido IN
        SELECT pq.partido_venta_id, pr.precio_partido_id, pr.precio
        FROM paquete_partido pq
        LEFT JOIN categoria_partido cp ON cp.partido_venta_id = pq.partido_venta_id AND cp.categoria_id = p_categoria_id
        LEFT JOIN precio_partido pr ON pr.categoria_partido_id = cp.categoria_partido_id AND pr.fase_venta_id = p_fase_venta_id
        WHERE pq.paquete_id = p_paquete_id
        ORDER BY pq.partido_venta_id
    LOOP
        IF v_partido.precio_partido_id IS NULL THEN
            RAISE EXCEPTION 'El partido % del paquete % no tiene precio en esa categoría y fase', v_partido.partido_venta_id, p_paquete_id;
        END IF;
        v_detalle := NULL;
        CALL agregar_detalle(p_orden_id, v_partido.precio_partido_id, p_cantidad, round(v_partido.precio * (1 - v_descuento), 2), v_detalle);
        INSERT INTO detalle_paquete (detalle_orden_id, paquete_id) VALUES (v_detalle, p_paquete_id);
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
    SELECT o.fecha_hora, pv.fecha + p.hora_inicio, c.hospitalidad
    INTO v_compra, v_inicio, v_hosp
    FROM boleto b
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN orden o ON o.orden_id = d.orden_id
    JOIN precio_partido pr ON pr.precio_partido_id = d.precio_partido_id
    JOIN categoria_partido cp ON cp.categoria_partido_id = pr.categoria_partido_id
    JOIN categoria c ON c.categoria_id = cp.categoria_id
    JOIN partido_venta pv ON pv.partido_venta_id = cp.partido_venta_id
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
