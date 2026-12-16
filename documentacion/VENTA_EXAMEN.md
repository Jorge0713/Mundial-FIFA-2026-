# Función de venta para el examen

Ejemplo de una función que vende boletos de **cualquiera de los 6 tipos**, sin usar `comprar` ni `pagar`. La función hace todo ella misma, incluido buscar los asientos, y vende igual con los triggers prendidos o apagados. Prendidos, además revisan las reglas de la FIFA ([TRIGGERS.md](TRIGGERS.md)). Si algo está mal, sale un error y se cancela toda la venta.

El código está en [consultas/vender_boleto.sql](../consultas/vender_boleto.sql).

## Parámetros

| Parámetro | Qué es |
|---|---|
| `p_cuenta_id` | Quien compra |
| `p_tipo_boleto_id` | 1 Individual, 2 Boleto de estadio, 3 Boleto de equipo, 4 Single Match, 5 Venue Series, 6 Follow My Team |
| `p_partido_id` | El partido (Individual y Single Match) o cualquier partido de la sede (Boleto de estadio y Venue Series) |
| `p_seleccion_id` | La selección (Boleto de equipo y Follow My Team); en los demás va `NULL` |
| `p_categoria_id` | 1 a 7 normales (Cat 1 a 4 y Delanteras), 8 a 12 hospitalidad |
| `p_fase_venta_id` | 1 Visa, 2 anticipado, 3 aleatorio, 4 última hora, 5 hospitalidad |
| `p_cantidad` | Boletos por partido |
| `p_metodo_pago_id` | Fila de `metodo_pago` (Visa, Mastercard, Apple Pay o Google Pay con su banco) |
| `p_fecha_hora` | Fecha y hora de la compra |

Regresa el folio de la orden (`FWC26-...`).

## Cómo sabe qué partidos lleva cada tipo

Un paquete no tiene id: son las filas de `detalle_catalogo` de ese tipo que comparten sede o selección. La función las busca con un `CASE` en el `WHERE`:

| Tipo | Partidos que vende |
|---|---|
| Individual, Single Match | Solo `p_partido_id` |
| Boleto de estadio, Venue Series | Los del mismo estadio que `p_partido_id` |
| Boleto de equipo, Follow My Team | Donde juega `p_seleccion_id` (local o visitante) |

## A puro INSERT

Los triggers llenan folio, asiento, precio, monto y número de operación, y ponen la orden en `pagada`. Tú das cuenta, fecha, precio del catálogo y método de pago:

```sql
BEGIN;
INSERT INTO orden (cuenta_id, fecha_hora) VALUES (3, '2026-04-02 17:00') RETURNING orden_id;
INSERT INTO detalle_orden (orden_id, catalogo_precio_id) VALUES (1530277, 2816);
INSERT INTO transaccion (orden_id, metodo_pago_id) VALUES (1530277, 3) RETURNING transaccion_id;
INSERT INTO boleto (asiento_id, transaccion_id)
SELECT asiento_id, 1622199 FROM detalle_orden WHERE orden_id = 1530277;
ROLLBACK;
```

Cambia 1530277 y 1622199 por los ids que te regresen los `RETURNING`. El 2816 es la final (M104), Individual, Categoría 1, última hora: 8,075 USD. Para un paquete, un `detalle_orden` por partido y por persona. Si quieres un asiento en particular, agrega `asiento_id`.

## El código

```sql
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
```

## Paso a paso

1. **Tipo y estadio:** lee el nombre del tipo y el estadio de `p_partido_id` (se usa en los paquetes por sede).
2. **Orden:** arma el folio `FWC26-` con el id más alto más 1 e inserta la orden `pendiente`. `RETURNING` guarda su id.
3. **Partidos:** el `FOR ... IN SELECT` recorre los precios del tipo en esa categoría y fase. El `CASE` escoge los partidos. Revisa que la fecha caiga en la fase y que el partido no haya empezado.
4. **Asiento:** adentro, `FOR i IN 1..p_cantidad` da una vuelta por persona. En cada una toma el primer asiento `disponible` de ese partido y categoría (`FOR UPDATE` lo aparta). Si no hay, error. Inserta el detalle con su precio, pone el asiento en `reservado` y suma el precio a `v_total`.
5. **Si no hubo partidos:** `v_total` se queda en 0 y da error.
6. **Pago:** inserta la transacción `aprobada` con el total, un número de operación de 12 dígitos y, con Visa o Mastercard, la terminación de la tarjeta.
7. **Pagada:** pone la orden en `pagada`.
8. **Boletos:** otro `FOR` recorre los asientos de la orden, pone cada uno en `ocupado` e inserta su boleto con folio `BOL26-`.
9. Regresa el folio de la orden.

**Por qué no hace falta `COMMIT` ni "deshacer":** una función de PostgreSQL corre dentro de una sola transacción. Si un trigger lanza error en el paso 8, también se deshacen la orden, los detalles y el pago.

## Ejemplos (probados en la base)

```sql
SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00');
```
Individual de la final (M104), Categoría 1, venta de última hora, 2 boletos, Visa. Resultado: 2 boletos por 16,150 USD.

```sql
SELECT vender_boleto(8, 3, NULL, 2, 1, 2, 2, 1, '2025-10-28 12:00');
```
Boleto de equipo de México (`seleccion_id` 2), Categoría 1, sorteo anticipado, 2 por partido. Resultado: los 3 partidos de México en grupos (M1, M28 y M53), 6 boletos.

```sql
SELECT vender_boleto(5, 5, 104, NULL, 8, 5, 1, 3, '2026-03-01 12:00');
```
Venue Series de Nueva York/Nueva Jersey (la sede de M104), Pitchside Lounge, hospitalidad, 1 persona, Mastercard. Resultado: los 8 partidos de esa sede, 8 boletos.

**Lo que se rechaza:**

```sql
SELECT vender_boleto(3, 1, 1, NULL, 1, 1, 1, 3, '2025-09-12 12:00');
```
`ERROR: La orden ... es de la preventa de Visa y solo se paga con Visa` (lo lanzó `validar_transaccion`).

```sql
SELECT vender_boleto(1, 1, 1, NULL, 1, 4, 1, 1, '2026-07-01 12:00');
```
`ERROR: El partido 1 ya empezó` (lo lanzó la función, antes de que el trigger lo revisara).

## Ver lo que se vendió

Cambia el folio por el que te regresó la función.

```sql
SELECT o.folio, tb.nombre AS tipo, dc.partido_id, c.nombre AS categoria, count(*) AS boletos, sum(d.precio) AS importe
FROM orden o
JOIN detalle_orden d ON d.orden_id = o.orden_id
JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
JOIN categoria c ON c.categoria_id = cp.categoria_id
WHERE o.folio = 'FWC26-01469132'
GROUP BY o.folio, tb.nombre, dc.partido_id, c.nombre
ORDER BY dc.partido_id;
```

## Para practicar sin ensuciar tu base

```sql
BEGIN;
SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00');
ROLLBACK;
```

El `ROLLBACK` borra la venta, pero las secuencias sí avanzan y quedan huecos en los folios. Para regresarlas:

```sql
SELECT setval('orden_orden_id_seq', (SELECT max(orden_id) FROM orden));
SELECT setval('detalle_orden_detalle_orden_id_seq', (SELECT max(detalle_orden_id) FROM detalle_orden));
SELECT setval('transaccion_transaccion_id_seq', (SELECT max(transaccion_id) FROM transaccion));
SELECT setval('boleto_boleto_id_seq', (SELECT max(boleto_id) FROM boleto));
```
