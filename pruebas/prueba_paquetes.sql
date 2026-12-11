BEGIN;

CREATE TEMP TABLE resultado (caso text, esperado text, obtenido text, detalle text) ON COMMIT DROP;

CREATE FUNCTION pg_temp.cuenta_libre() RETURNS integer LANGUAGE sql AS $$
    SELECT min(c.cuenta_id)
    FROM cuenta c
    WHERE NOT EXISTS (
        SELECT 1
        FROM orden o
        JOIN detalle_orden d ON d.orden_id = o.orden_id
        JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
        JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
        JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
        WHERE o.cuenta_id = c.cuenta_id AND tb.nombre = 'Boleto de equipo'
    );
$$;

CREATE FUNCTION pg_temp.probar(p_caso text, p_esperado text, p_compras integer[][], p_compra timestamp, p_pago timestamp,
                               p_segunda integer[][] DEFAULT NULL, p_fecha_segunda timestamp DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_cuenta   integer := pg_temp.cuenta_libre();
    v_orden    integer;
    v_trans    integer;
    v_metodo   integer;
    v_compra   integer[];
    v_obtenido text;
    v_detalle  text;
BEGIN
    SELECT metodo_pago_id INTO v_metodo FROM metodo_pago WHERE nombre = 'Mastercard' ORDER BY metodo_pago_id LIMIT 1;
    BEGIN
        FOREACH v_compra SLICE 1 IN ARRAY p_compras LOOP
            CALL comprar(v_cuenta, v_compra[1], v_compra[2], v_compra[3], v_compra[4], v_compra[5], p_compra, v_orden);
        END LOOP;
        CALL pagar(v_orden, v_metodo, p_pago, '999999999999', '1234', true, v_trans);
        IF p_segunda IS NOT NULL THEN
            v_orden := NULL;
            FOREACH v_compra SLICE 1 IN ARRAY p_segunda LOOP
                CALL comprar(v_cuenta, v_compra[1], v_compra[2], v_compra[3], v_compra[4], v_compra[5], coalesce(p_fecha_segunda, p_pago + interval '1 hour'), v_orden);
            END LOOP;
            CALL pagar(v_orden, v_metodo, coalesce(p_fecha_segunda, p_pago + interval '1 hour') + interval '10 minutes', '999999999998', '1234', true, v_trans);
        END IF;
        v_obtenido := 'pasa';
        v_detalle := 'orden pagada con ' || (SELECT count(*) FROM boleto WHERE transaccion_id = v_trans) || ' boletos';
        RAISE EXCEPTION 'deshacer';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> 'deshacer' THEN
            v_obtenido := 'error';
            v_detalle := SQLERRM;
        END IF;
    END;
    INSERT INTO resultado VALUES (p_caso, p_esperado, v_obtenido, v_detalle);
END;
$$;

SELECT pg_temp.probar('a) Boleto de equipo de México y de Sudáfrica en la misma orden (solo se vende el de una selección)', 'error',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1],[3,1,5,2,1],[3,25,5,2,1],[3,54,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('b) Individual de grupos (M1) más Boleto de equipo de México antes del sorteo final', 'error',
    ARRAY[[1,1,5,2,2],[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('c) Boleto de equipo de México sin M53 (paquete incompleto)', 'error',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('d) Single Match de hospitalidad más Individual en la misma orden', 'error',
    ARRAY[[4,1,8,5,1],[1,1,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('e) Pago después del cierre del Sorteo anticipado (31/10/2025)', 'error',
    ARRAY[[1,1,5,2,1]],
    '2025-10-31 23:50', '2025-11-01 00:05');

SELECT pg_temp.probar('f) Dos boletos de equipo de México en la misma orden (2 personas)', 'pasa',
    ARRAY[[3,1,5,2,2],[3,28,5,2,2],[3,53,5,2,2]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('g) México con 2 en M1 y 1 en M28 y M53', 'error',
    ARRAY[[3,1,5,2,2],[3,28,5,2,1],[3,53,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('h) Boleto de equipo de México pagado y después, en otra orden, el de Sudáfrica', 'error',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10',
    ARRAY[[3,1,5,2,1],[3,25,5,2,1],[3,54,5,2,1]]);

SELECT pg_temp.probar('i) Boleto de equipo de México pagado y después, en otra orden, otro de México', 'pasa',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1]]);

SELECT pg_temp.probar('j) Boleto de equipo de México más un individual de dieciseisavos (M73)', 'pasa',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1],[1,73,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('k) Boleto de equipo de México y Boleto de estadio de Ciudad de México en la misma orden', 'error',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1],[2,24,5,2,1],[2,53,5,2,1],[2,79,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('l) Boleto de estadio pagado y después, en otra orden, Boleto de equipo', 'error',
    ARRAY[[2,24,5,2,1],[2,53,5,2,1],[2,79,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1]]);

SELECT pg_temp.probar('m) Boleto de equipo de México y, después del sorteo final, un individual de grupos (M24)', 'pasa',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10',
    ARRAY[[1,24,5,3,1]], '2025-12-15 10:00');

SELECT pg_temp.probar('n) Individuales de M5 y M6 (los dos el 13/06/2026) en la misma orden', 'error',
    ARRAY[[1,5,5,3,1],[1,6,5,3,1]],
    '2025-12-15 10:00', '2025-12-15 10:10');

SELECT pg_temp.probar('o) Individual de M5 pagado y después, en otra orden, uno de M6 el mismo día', 'error',
    ARRAY[[1,5,5,3,1]],
    '2025-12-15 10:00', '2025-12-15 10:10',
    ARRAY[[1,6,5,3,1]]);

SELECT pg_temp.probar('p) Individual de M5 pagado y después, en otra orden, otro de M5', 'pasa',
    ARRAY[[1,5,5,3,1]],
    '2025-12-15 10:00', '2025-12-15 10:10',
    ARRAY[[1,5,5,3,1]]);

SELECT caso, esperado, obtenido, CASE WHEN esperado = obtenido THEN 'OK' ELSE 'REVISAR' END AS resultado, detalle
FROM resultado;

ROLLBACK;
