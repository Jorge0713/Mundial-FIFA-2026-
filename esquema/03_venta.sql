DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, timestamp, metodo_pago, integer);
DROP PROCEDURE IF EXISTS comprar(integer, integer, integer, integer, timestamp, metodo_pago, varchar, integer);
DROP PROCEDURE IF EXISTS transferir(integer, integer, timestamp, integer);
DROP PROCEDURE IF EXISTS revender(integer, integer, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS registrar_movimiento(integer, integer, tipo_movimiento, numeric, timestamp, integer);
DROP PROCEDURE IF EXISTS responder_movimiento(integer, boolean);
DROP FUNCTION IF EXISTS dueno_boleto(integer);

DROP INDEX IF EXISTS ix_asiento_disponible;
CREATE INDEX ix_asiento_disponible ON asiento (bloque_categoria_id, asiento_id) WHERE estado = 'disponible';
CREATE INDEX IF NOT EXISTS ix_boleto_detalle_orden ON boleto (detalle_orden_id);
CREATE INDEX IF NOT EXISTS ix_movimiento_boleto ON movimiento (boleto_id);

CREATE PROCEDURE comprar(
    p_cuenta_id         integer,
    p_paquete_id        integer,
    p_oferta_boleto_id  integer,
    p_cantidad          integer,
    p_fecha_hora        timestamp,
    p_metodo_pago       metodo_pago,
    p_numero_operacion  varchar,
    INOUT p_orden_id integer DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_nacimiento   date;
    v_tipo         varchar(50);
    v_oferta       record;
    v_orden        record;
    v_partido      record;
    v_detalle      integer;
    v_asientos     integer[];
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

    SELECT tb.nombre INTO v_tipo
    FROM paquete pq
    JOIN tipo_boleto tb ON tb.tipo_boleto_id = pq.tipo_boleto_id
    WHERE pq.paquete_id = p_paquete_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'El paquete % no existe', p_paquete_id;
    END IF;

    SELECT ob.partido_venta_id, ob.categoria_id, ob.fase_venta_id, c.nombre AS categoria, c.hospitalidad,
           fv.nombre AS fase, fv.fecha_inicio, fv.fecha_fin
    INTO v_oferta
    FROM oferta_boleto ob
    JOIN categoria c ON c.categoria_id = ob.categoria_id
    JOIN fase_venta fv ON fv.fase_venta_id = ob.fase_venta_id
    WHERE ob.oferta_boleto_id = p_oferta_boleto_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La oferta % no existe', p_oferta_boleto_id;
    END IF;

    IF v_oferta.hospitalidad <> (v_oferta.fase = 'Hospitalidad') THEN
        RAISE EXCEPTION 'La categoría % no se vende en la fase %', v_oferta.categoria, v_oferta.fase;
    END IF;
    IF v_oferta.fase = 'Aficionados de federaciones clasificadas de última hora' THEN
        RAISE EXCEPTION 'No se vende en la fase %', v_oferta.fase;
    END IF;
    IF (v_tipo = 'estadio' AND v_oferta.fase NOT IN ('Sorteo preferente de Visa', 'Sorteo anticipado'))
       OR (v_tipo = 'equipo' AND v_oferta.fase NOT IN ('Sorteo preferente de Visa', 'Sorteo anticipado', 'Hospitalidad'))
       OR (v_tipo IN ('serie de sede', 'serie multipartido', 'camino a la final') AND v_oferta.fase <> 'Hospitalidad') THEN
        RAISE EXCEPTION 'El tipo % no se vende en la fase %', v_tipo, v_oferta.fase;
    END IF;
    IF v_tipo IN ('estadio', 'equipo') AND NOT v_oferta.hospitalidad
       AND v_oferta.categoria NOT IN ('Categoría 1', 'Categoría 2', 'Categoría 3') THEN
        RAISE EXCEPTION 'El tipo % no se vende en %', v_tipo, v_oferta.categoria;
    END IF;
    IF v_tipo = 'equipo' AND v_oferta.hospitalidad AND EXISTS (
        SELECT 1
        FROM detalle_paquete dp
        JOIN partido p ON p.partido_venta_id = dp.partido_venta_id
        JOIN seleccion s ON s.seleccion_id IN (p.local_id, p.visitante_id)
        JOIN pais pa ON pa.codigo = s.codigo
        JOIN anfitrion a ON a.pais_id = pa.pais_id
        WHERE dp.paquete_id = p_paquete_id
        GROUP BY s.seleccion_id
        HAVING count(*) = (SELECT count(*) FROM detalle_paquete x WHERE x.paquete_id = p_paquete_id)
    ) THEN
        RAISE EXCEPTION 'El paquete % es de un anfitrión y no se vende con hospitalidad', p_paquete_id;
    END IF;
    IF p_fecha_hora::date NOT BETWEEN v_oferta.fecha_inicio AND v_oferta.fecha_fin THEN
        RAISE EXCEPTION 'La oferta % es de la fase % (% a %), no se compra el %',
            p_oferta_boleto_id, v_oferta.fase, v_oferta.fecha_inicio, v_oferta.fecha_fin, p_fecha_hora::date;
    END IF;
    IF v_oferta.fase = 'Sorteo preferente de Visa' AND p_metodo_pago <> 'visa' THEN
        RAISE EXCEPTION 'En la fase % solo se paga con Visa', v_oferta.fase;
    END IF;
    IF v_tipo <> 'individual' AND NOT EXISTS (
        SELECT 1 FROM detalle_paquete
        WHERE paquete_id = p_paquete_id AND partido_venta_id = v_oferta.partido_venta_id
    ) THEN
        RAISE EXCEPTION 'El partido de la oferta % no es del paquete %', p_oferta_boleto_id, p_paquete_id;
    END IF;

    IF p_orden_id IS NULL THEN
        p_orden_id := nextval(pg_get_serial_sequence('orden', 'orden_id'));
        INSERT INTO orden (orden_id, cuenta_id, fecha_hora, folio, metodo_pago, numero_operacion)
        VALUES (p_orden_id, p_cuenta_id, p_fecha_hora, 'FWC26-' || lpad(p_orden_id::text, 8, '0'), p_metodo_pago, p_numero_operacion);
    ELSE
        SELECT cuenta_id, fecha_hora, metodo_pago, numero_operacion INTO v_orden FROM orden WHERE orden_id = p_orden_id;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'La orden % no existe', p_orden_id;
        END IF;
        IF v_orden.cuenta_id <> p_cuenta_id OR v_orden.fecha_hora <> p_fecha_hora OR v_orden.metodo_pago <> p_metodo_pago
           OR v_orden.numero_operacion IS DISTINCT FROM p_numero_operacion THEN
            RAISE EXCEPTION 'La orden % es de la cuenta % del % con % y la operación %', p_orden_id, v_orden.cuenta_id, v_orden.fecha_hora, v_orden.metodo_pago, v_orden.numero_operacion;
        END IF;
    END IF;

    FOR v_partido IN
        SELECT x.partido_venta_id, ob.oferta_boleto_id, pv.fecha + p.hora_inicio AS inicio
        FROM (SELECT v_oferta.partido_venta_id AS partido_venta_id WHERE v_tipo = 'individual'
              UNION ALL
              SELECT dp.partido_venta_id FROM detalle_paquete dp WHERE dp.paquete_id = p_paquete_id AND v_tipo <> 'individual') x
        JOIN partido_venta pv ON pv.partido_venta_id = x.partido_venta_id
        JOIN partido p ON p.partido_venta_id = x.partido_venta_id
        LEFT JOIN oferta_boleto ob ON ob.partido_venta_id = x.partido_venta_id
             AND ob.categoria_id = v_oferta.categoria_id AND ob.fase_venta_id = v_oferta.fase_venta_id
        ORDER BY x.partido_venta_id
    LOOP
        IF v_partido.oferta_boleto_id IS NULL THEN
            RAISE EXCEPTION 'El partido % no tiene oferta de % en la fase %', v_partido.partido_venta_id, v_oferta.categoria, v_oferta.fase;
        END IF;
        IF p_fecha_hora >= v_partido.inicio THEN
            RAISE EXCEPTION 'El partido % ya empezó el %', v_partido.partido_venta_id, p_fecha_hora;
        END IF;

        SELECT detalle_orden_id INTO v_detalle
        FROM detalle_orden
        WHERE orden_id = p_orden_id AND paquete_id = p_paquete_id AND oferta_boleto_id = v_partido.oferta_boleto_id;
        IF NOT FOUND THEN
            INSERT INTO detalle_orden (orden_id, paquete_id, oferta_boleto_id)
            VALUES (p_orden_id, p_paquete_id, v_partido.oferta_boleto_id)
            RETURNING detalle_orden_id INTO v_detalle;
        END IF;

        SELECT array_agg(asiento_id) INTO v_asientos
        FROM (SELECT a.asiento_id
              FROM asiento a
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              WHERE bc.partido_venta_id = v_partido.partido_venta_id AND bc.categoria_id = v_oferta.categoria_id
                AND a.estado = 'disponible'
              ORDER BY a.asiento_id
              LIMIT p_cantidad
              FOR UPDATE OF a SKIP LOCKED) s;
        IF coalesce(cardinality(v_asientos), 0) < p_cantidad THEN
            RAISE EXCEPTION 'No hay % asientos disponibles de % en el partido %',
                p_cantidad, v_oferta.categoria, v_partido.partido_venta_id;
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
    SELECT o.fecha_hora, pv.fecha + p.hora_inicio, c.hospitalidad
    INTO v_compra, v_inicio, v_hosp
    FROM boleto b
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN orden o ON o.orden_id = d.orden_id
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
