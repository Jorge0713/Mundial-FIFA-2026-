DROP FUNCTION IF EXISTS vender_boleto(integer, integer, integer, integer, integer, integer, integer, integer, timestamp);

CREATE FUNCTION vender_boleto(
    p_cuenta_id       integer,
    p_tipo_boleto_id  integer,
    p_partido_id      integer,
    p_seleccion_id    integer,
    p_categoria_id    integer,
    p_fase_venta_id   integer,
    p_cantidad        integer,
    p_metodo_pago_id  integer,
    p_fecha_hora      timestamp
)
RETURNS varchar
LANGUAGE plpgsql
AS $$
DECLARE
    v_tipo         varchar(50);
    v_estadio      integer;
    v_orden        integer;
    v_partido      record;
    v_asiento      record;
    v_vendidos     integer;
    v_total        numeric(10,2);
    v_transaccion  integer;
    v_boleto       integer;
BEGIN
    SELECT nombre INTO v_tipo FROM tipo_boleto WHERE tipo_boleto_id = p_tipo_boleto_id;
    IF v_tipo IS NULL THEN
        RAISE EXCEPTION 'El tipo de boleto % no existe', p_tipo_boleto_id;
    END IF;

    SELECT estadio_id INTO v_estadio FROM partido WHERE partido_id = p_partido_id;

    v_orden := nextval('orden_orden_id_seq');
    INSERT INTO orden (orden_id, cuenta_id, fecha_hora, folio, estado)
    VALUES (v_orden, p_cuenta_id, p_fecha_hora, 'FWC26-' || lpad(v_orden::text, 8, '0'), 'pendiente');

    FOR v_partido IN
        SELECT p.partido_id, cp.catalogo_precio_id, cp.precio_base
        FROM detalle_catalogo dc
        JOIN partido p ON p.partido_id = dc.partido_id
        LEFT JOIN catalogo_precio cp ON cp.detalle_catalogo_id = dc.detalle_catalogo_id
                                    AND cp.categoria_id = p_categoria_id
                                    AND cp.fase_venta_id = p_fase_venta_id
        WHERE dc.tipo_boleto_id = p_tipo_boleto_id
          AND CASE
                  WHEN v_tipo IN ('Individual', 'Single Match') THEN p.partido_id = p_partido_id
                  WHEN v_tipo IN ('Boleto de estadio', 'Venue Series') THEN p.estadio_id = v_estadio
                  ELSE p_seleccion_id IN (p.local_id, p.visitante_id)
              END
        ORDER BY p.partido_id
    LOOP
        IF v_partido.catalogo_precio_id IS NULL THEN
            RAISE EXCEPTION 'El partido % no tiene precio en esa categoría y fase', v_partido.partido_id;
        END IF;

        v_vendidos := 0;
        FOR v_asiento IN
            SELECT a.asiento_id
            FROM asiento a
            JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
            WHERE bc.partido_id = v_partido.partido_id
              AND bc.categoria_id = p_categoria_id
              AND a.estado = 'disponible'
            ORDER BY a.bloque_categoria_id, a.asiento_id
            LIMIT p_cantidad
        LOOP
            INSERT INTO detalle_orden (orden_id, catalogo_precio_id, asiento_id, precio)
            VALUES (v_orden, v_partido.catalogo_precio_id, v_asiento.asiento_id, v_partido.precio_base);
            v_vendidos := v_vendidos + 1;
        END LOOP;

        IF v_vendidos < p_cantidad THEN
            RAISE EXCEPTION 'Solo hay % asientos disponibles en el partido %', v_vendidos, v_partido.partido_id;
        END IF;
    END LOOP;

    SELECT sum(precio) INTO v_total FROM detalle_orden WHERE orden_id = v_orden;
    IF v_total IS NULL THEN
        RAISE EXCEPTION 'El tipo % no se vende para ese partido o selección', v_tipo;
    END IF;

    v_transaccion := nextval('transaccion_transaccion_id_seq');
    INSERT INTO transaccion (transaccion_id, orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado, terminacion)
    VALUES (v_transaccion, v_orden, p_metodo_pago_id, p_fecha_hora, lpad(v_transaccion::text, 12, '0'), v_total, 'aprobada',
            (SELECT CASE WHEN nombre IN ('Visa', 'Mastercard') THEN lpad((v_transaccion % 10000)::text, 4, '0') END
             FROM metodo_pago WHERE metodo_pago_id = p_metodo_pago_id));

    UPDATE orden SET estado = 'pagada' WHERE orden_id = v_orden;

    FOR v_asiento IN SELECT asiento_id FROM detalle_orden WHERE orden_id = v_orden ORDER BY detalle_orden_id LOOP
        v_boleto := nextval('boleto_boleto_id_seq');
        INSERT INTO boleto (boleto_id, asiento_id, transaccion_id, folio)
        VALUES (v_boleto, v_asiento.asiento_id, v_transaccion, 'BOL26-' || lpad(v_boleto::text, 8, '0'));
    END LOOP;

    RETURN 'FWC26-' || lpad(v_orden::text, 8, '0');
END;
$$;
