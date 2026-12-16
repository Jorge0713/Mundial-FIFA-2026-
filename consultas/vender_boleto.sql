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
    v_tipo varchar(50);
    v_estadio integer;
    v_precio record;
    v_asiento integer;
    v_orden integer;
    v_folio varchar(20);
    v_total numeric(10,2) := 0;
    v_operacion varchar(20);
    v_transaccion integer;
BEGIN
    SELECT nombre INTO v_tipo FROM tipo_boleto WHERE tipo_boleto_id = p_tipo_boleto_id;
    SELECT estadio_id INTO v_estadio FROM partido WHERE partido_id = p_partido_id;

    SELECT 'FWC26-' || lpad((MAX(orden_id) + 1)::text, 8, '0') INTO v_folio FROM orden;

    INSERT INTO orden (cuenta_id, fecha_hora, folio, estado)
    VALUES (p_cuenta_id, p_fecha_hora, v_folio, 'pendiente')
    RETURNING orden_id INTO v_orden;

    FOR v_precio IN
        SELECT cp.catalogo_precio_id, cp.categoria_id, cp.precio_base, dc.partido_id
        FROM catalogo_precio cp
        JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
        JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
        JOIN partido p ON p.partido_id = dc.partido_id
        WHERE dc.tipo_boleto_id = p_tipo_boleto_id
            AND cp.categoria_id = p_categoria_id
            AND cp.fase_venta_id = p_fase_venta_id
            AND p_fecha_hora::date BETWEEN fv.fecha_inicio AND fv.fecha_fin
            AND CASE
                    WHEN v_tipo IN ('Individual', 'Single Match') THEN p.partido_id = p_partido_id
                    WHEN v_tipo IN ('Boleto de estadio', 'Venue Series') THEN p.estadio_id = v_estadio
                    ELSE p_seleccion_id IN (p.local_id, p.visitante_id)
                END
        ORDER BY dc.partido_id
    LOOP
        IF p_fecha_hora >= (SELECT fecha + hora_inicio FROM partido WHERE partido_id = v_precio.partido_id) THEN
            RAISE EXCEPTION 'El partido % ya empezó', v_precio.partido_id;
        END IF;

        FOR i IN 1..p_cantidad LOOP
            SELECT a.asiento_id INTO v_asiento
            FROM asiento a
            JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
            WHERE bc.partido_id = v_precio.partido_id
                AND bc.categoria_id = v_precio.categoria_id
                AND a.estado = 'disponible'
            ORDER BY a.bloque_categoria_id, a.asiento_id
            LIMIT 1
            FOR UPDATE OF a;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'No hay asiento disponible en el partido % y la categoría %', v_precio.partido_id, v_precio.categoria_id;
            END IF;

            INSERT INTO detalle_orden (orden_id, catalogo_precio_id, asiento_id, precio)
            VALUES (v_orden, v_precio.catalogo_precio_id, v_asiento, v_precio.precio_base);

            UPDATE asiento SET estado = 'reservado' WHERE asiento_id = v_asiento;

            v_total := v_total + v_precio.precio_base;
        END LOOP;
    END LOOP;

    IF v_total = 0 THEN
        RAISE EXCEPTION 'No se vende ese tipo en esa categoría, fase y fecha para ese partido o selección';
    END IF;

    SELECT lpad((MAX(transaccion_id) + 1)::text, 12, '0') INTO v_operacion FROM transaccion;

    INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado, terminacion)
    VALUES (v_orden, p_metodo_pago_id, p_fecha_hora, v_operacion, v_total, 'aprobada',
            (SELECT CASE WHEN nombre IN ('Visa', 'Mastercard') THEN right(v_operacion, 4) END
             FROM metodo_pago WHERE metodo_pago_id = p_metodo_pago_id))
    RETURNING transaccion_id INTO v_transaccion;

    UPDATE orden SET estado = 'pagada' WHERE orden_id = v_orden;

    FOR v_asiento IN SELECT asiento_id FROM detalle_orden WHERE orden_id = v_orden LOOP
        UPDATE asiento SET estado = 'ocupado' WHERE asiento_id = v_asiento;

        INSERT INTO boleto (asiento_id, transaccion_id, folio)
        SELECT v_asiento, v_transaccion, 'BOL26-' || lpad((MAX(boleto_id) + 1)::text, 8, '0')
        FROM boleto;
    END LOOP;

    RETURN v_folio;
END;
$$;
