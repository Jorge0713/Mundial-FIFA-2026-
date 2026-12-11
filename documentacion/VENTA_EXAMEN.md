# Función de venta para el examen

Ejemplo de una función que vende boletos de **cualquiera de los 6 tipos**, sin usar `comprar` ni `pagar`. La función solo hace los `INSERT` y el `UPDATE`; las reglas las revisan los triggers ([TRIGGERS.md](TRIGGERS.md)). Si algo está mal, un trigger lanza el error y se cancela toda la venta.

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
```

## Paso a paso

1. **Tipo de boleto:** lee el nombre del tipo; si no existe, error. Lee el estadio de `p_partido_id` (se usa en los paquetes por sede).
2. **Orden:** saca el siguiente número de `orden_orden_id_seq` con `nextval` para armar el folio `FWC26-` + 8 dígitos e inserta la orden en `pendiente`. *Trigger `tg_orden`:* la cuenta debe ser mayor de edad.
3. **Partidos del paquete:** un `FOR ... IN SELECT` recorre los partidos del tipo, con su `catalogo_precio` de esa categoría y fase. Usa `LEFT JOIN` para detectar el partido sin precio y dar un error claro.
4. **Asientos:** en cada partido, otro `FOR` toma los primeros `p_cantidad` asientos `disponible` de esa categoría (`LIMIT p_cantidad`) e inserta un `detalle_orden` por asiento con `precio = precio_base`. *Triggers:*
   - `tg_detalle_orden` revisa partido, categoría, fase, fecha, precio, que no se mezcle hospitalidad y que la cuenta solo tenga Boleto de equipo de una selección y, antes del sorteo final, no lo junte con Boleto de estadio ni con individuales de grupos, y que en boletos normales la cuenta tenga un solo partido por día;
   - `tg_detalle_orden_reserva` deja el asiento en `reservado`.
5. **Alcanzaron los asientos:** si un partido no tenía suficientes asientos, error.
6. **Total:** `sum(precio)` de los detalles. Si es nulo, el tipo no se vende para ese partido o selección.
7. **Pago:** inserta la transacción `aprobada` con `monto = total`, un número de operación de 12 dígitos y, si el método es Visa o Mastercard, la terminación de la tarjeta (4 dígitos; con Apple Pay o Google Pay va nula, como en la regla de `validaciones.sql`). *Trigger `tg_transaccion`:* monto igual al total, pago dentro de la fase y antes del partido, Visa en la preventa de Visa y paquete completo.
8. **Pagada:** `UPDATE orden SET estado = 'pagada'`. *Triggers:*
   - `tg_orden` revisa que haya pago aprobado;
   - `tg_orden_asientos` pone los asientos en `ocupado`.
9. **Boletos:** un boleto por cada detalle, con folio `BOL26-` + 8 dígitos. *Trigger `tg_boleto`:* pago aprobado y asiento ocupado.
10. Regresa el folio.

**Por qué no hace falta `COMMIT` ni "deshacer":** una función de PostgreSQL corre dentro de una sola transacción. Si un trigger lanza error en el paso 9, también se deshacen la orden, los detalles y el pago.

## Ejemplos (probados en la base)

```sql
SELECT vender_boleto(1, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00');
```
Individual de la final (M104), Categoría 1, venta de última hora, 2 boletos, Visa. Resultado: 2 boletos por 16,150 USD.

```sql
SELECT vender_boleto(1, 3, NULL, 2, 1, 2, 2, 1, '2025-10-28 12:00');
```
Boleto de equipo de México (`seleccion_id` 2), Categoría 1, sorteo anticipado, 2 por partido. Resultado: los 3 partidos de México en grupos (M1, M28 y M53), 6 boletos.

```sql
SELECT vender_boleto(5, 5, 104, NULL, 8, 5, 1, 3, '2026-03-01 12:00');
```
Venue Series de Nueva York/Nueva Jersey (la sede de M104), Pitchside Lounge, hospitalidad, 1 persona, Mastercard. Resultado: los 8 partidos de esa sede, 8 boletos.

**Lo que rechazan los triggers:**

```sql
SELECT vender_boleto(1, 1, 1, NULL, 1, 1, 1, 3, '2025-09-12 12:00');
```
`ERROR: La orden ... es de la preventa de Visa y solo se paga con Visa` (lo lanzó `validar_transaccion`).

```sql
SELECT vender_boleto(1, 1, 1, NULL, 1, 4, 1, 1, '2026-07-01 12:00');
```
`ERROR: El partido 1 empezó el 2026-06-11 13:00:00 y la orden ... es del 2026-07-01` (lo lanzó `validar_detalle_orden`).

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
