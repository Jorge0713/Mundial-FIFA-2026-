BEGIN;

CREATE TEMP TABLE resultado (caso text, esperado text, obtenido text, detalle text) ON COMMIT DROP;

CREATE FUNCTION pg_temp.probar(p_caso text, p_esperado text, p_compras integer[][], p_compra timestamp, p_pago timestamp)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_orden   integer;
    v_trans   integer;
    v_metodo  integer;
    v_compra  integer[];
    v_obtenido text;
    v_detalle  text;
BEGIN
    SELECT metodo_pago_id INTO v_metodo FROM metodo_pago WHERE nombre = 'Mastercard' ORDER BY metodo_pago_id LIMIT 1;
    BEGIN
        FOREACH v_compra SLICE 1 IN ARRAY p_compras LOOP
            CALL comprar(1, v_compra[1], v_compra[2], v_compra[3], v_compra[4], v_compra[5], p_compra, v_orden);
        END LOOP;
        CALL pagar(v_orden, v_metodo, p_pago, '999999999999', '1234', true, v_trans);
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

SELECT pg_temp.probar('a) Boleto de equipo de México y de Sudáfrica en la misma orden (se enfrentan en M1)', 'pasa',
    ARRAY[[3,1,5,2,1],[3,28,5,2,1],[3,53,5,2,1],[3,1,5,2,1],[3,25,5,2,1],[3,54,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('b) Individual en M1 más Boleto de equipo de México', 'pasa',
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

SELECT pg_temp.probar('f) Dos boletos de equipo de México y uno de Sudáfrica (3 en M1)', 'pasa',
    ARRAY[[3,1,5,2,2],[3,28,5,2,2],[3,53,5,2,2],[3,1,5,2,1],[3,25,5,2,1],[3,54,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT pg_temp.probar('g) México con 2 en M1 y 1 en M28 y M53, sin paquete de Sudáfrica', 'error',
    ARRAY[[3,1,5,2,2],[3,28,5,2,1],[3,53,5,2,1]],
    '2025-10-28 10:00', '2025-10-28 10:10');

SELECT caso, esperado, obtenido, CASE WHEN esperado = obtenido THEN 'OK' ELSE 'REVISAR' END AS resultado, detalle
FROM resultado;

ROLLBACK;
