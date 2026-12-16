# Proceso de compra

Cómo vender boletos a puro `INSERT` y con funciones, paso a paso. Los triggers llenan lo que falte y revisan las reglas ([TRIGGERS.md](TRIGGERS.md)). La función de los 6 tipos está explicada en [VENTA_EXAMEN.md](VENTA_EXAMEN.md).

## El proceso en 4 inserts

| Paso | Tabla | Tú das | El trigger llena | Cómo quedan la orden y el asiento |
|---|---|---|---|---|
| 1 | `orden` | cuenta y fecha | folio | orden `pendiente` |
| 2 | `detalle_orden` | orden y precio del catálogo | asiento y precio | asiento `reservado` |
| 3 | `transaccion` | orden y método de pago | monto, número de operación, fecha y `aprobada` | orden `pagada`, asiento `ocupado` |
| 4 | `boleto` | asiento y transacción | folio | igual |

El orden no se puede cambiar: sin detalles no hay qué cobrar, y sin pago aprobado no se emiten boletos. No hace falta el `UPDATE` de la orden.

Si tú das un dato que el trigger llena, se respeta el tuyo y se revisa que sea correcto.

## Antes de vender: buscar el precio

El `catalogo_precio_id` junta partido, tipo de boleto, categoría y fase. Es lo único que tienes que buscar.

**De un partido:**

```sql
SELECT 
	cp.catalogo_precio_id
	, tb.nombre tipo_boleto
	, c.nombre categoria
	, fv.nombre fase
	, cp.precio_base
FROM catalogo_precio cp
JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
JOIN categoria c ON c.categoria_id = cp.categoria_id
JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
WHERE dc.partido_id = 104
	AND tb.nombre = 'Individual'
	AND fv.fase_venta_id = 4
ORDER BY c.categoria_id;
```

**De un paquete por selección** (una fila por partido):

```sql
SELECT 
	p.partido_id
	, cp.catalogo_precio_id
	, cp.precio_base
FROM catalogo_precio cp
JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
JOIN tipo_boleto tb ON tb.tipo_boleto_id = dc.tipo_boleto_id
JOIN partido p ON p.partido_id = dc.partido_id
JOIN seleccion s ON s.seleccion_id IN (p.local_id, p.visitante_id)
WHERE tb.nombre = 'Boleto de equipo'
	AND s.nombre = 'México'
	AND cp.fase_venta_id = 2
	AND cp.categoria_id = 1
ORDER BY p.partido_id;
```

**De un paquete por estadio:** la misma, con `JOIN estadio e ON e.estadio_id = p.estadio_id` en lugar de `seleccion`, filtrando por `e.nombre` y por `tb.nombre = 'Boleto de estadio'`.

### Qué se vende en cada fase

| Fase | Fechas de la orden | Tipos | Categorías |
|---|---|---|---|
| 1 Sorteo preferente de Visa | 10/09/2025 a 19/09/2025 | Individual, Boleto de estadio, Boleto de equipo | 1 a 7 (paquetes: 1, 3 y 5) |
| 2 Sorteo anticipado | 27/10/2025 a 31/10/2025 | Individual, Boleto de estadio, Boleto de equipo | 1 a 7 (paquetes: 1, 3 y 5) |
| 3 Sorteo aleatorio | 11/12/2025 a 13/01/2026 | Individual | 1 a 7 |
| 4 Venta de última hora | 01/04/2026 a 19/07/2026 | Individual | 1 a 7 |
| 5 Hospitalidad | 06/05/2025 a 19/07/2026 | Single Match, Venue Series, Follow My Team | 8 a 12 |

La fecha de la orden debe caer en las fechas de la fase y antes del partido.

## Ejemplo 1: un boleto individual

Final (M104), Categoría 1, última hora. Cambia `<orden>` y `<transaccion>` por los ids que te regresa cada `RETURNING`.

```sql
BEGIN;

INSERT INTO orden (cuenta_id, fecha_hora)
VALUES (3, '2026-04-02 17:00')
RETURNING orden_id;

INSERT INTO detalle_orden (orden_id, catalogo_precio_id)
VALUES (<orden>, 2816);

INSERT INTO transaccion (orden_id, metodo_pago_id)
VALUES (<orden>, 3)
RETURNING transaccion_id;

INSERT INTO boleto (asiento_id, transaccion_id)
SELECT asiento_id, <transaccion>
FROM detalle_orden
WHERE orden_id = <orden>;

COMMIT;
```

Resultado: 1 boleto, 8,075 USD. Para practicar sin guardar, termina con `ROLLBACK` en lugar de `COMMIT`.

**Más boletos del mismo partido:** repite la fila del detalle, una por persona.

```sql
INSERT INTO detalle_orden (orden_id, catalogo_precio_id)
VALUES (<orden>, 2816), (<orden>, 2816);
```

## Ejemplo 2: un paquete

Boleto de equipo de México, Categoría 1, sorteo anticipado. Solo cambian la fecha y el paso 2: va **un detalle por cada partido del paquete**.

```sql
INSERT INTO orden (cuenta_id, fecha_hora)
VALUES (3, '2025-10-28 12:00')
RETURNING orden_id;

INSERT INTO detalle_orden (orden_id, catalogo_precio_id)
VALUES (<orden>, 3346), (<orden>, 3508), (<orden>, 3658);
```

Son M1 (1,805), M28 (495) y M53 (495): 2,795 USD. Los pasos 3 y 4 son iguales y salen 3 boletos.

Para 2 personas van las tres filas dos veces: 6 boletos, 5,590 USD. Todos los partidos deben llevar la misma cantidad.

Los otros paquetes funcionan igual; solo cambian sus partidos:

| Tipo | Partidos que lleva |
|---|---|
| Boleto de estadio, Venue Series | Todos los del catálogo en ese estadio |
| Boleto de equipo, Follow My Team | Todos los del catálogo donde juega esa selección |

## Ejemplo 3: combinación en una orden

Boleto de equipo de México más un Individual de la final, los dos en sorteo anticipado:

```sql
INSERT INTO detalle_orden (orden_id, catalogo_precio_id)
VALUES (<orden>, 3346), (<orden>, 3508), (<orden>, 3658), (<orden>, 2814);
```

4 boletos, 8,985 USD, con un solo pago.

**Qué no se puede combinar:**
- Hospitalidad con boletos normales.
- Boletos de equipo de dos selecciones en la misma cuenta.
- En las fases 1 y 2, Boleto de equipo con Boleto de estadio o con individuales de fase de grupos.
- Dos partidos del mismo día en la misma cuenta (la hospitalidad no cuenta).

## Con funciones

Las funciones hacen todo ellas mismas: buscan el asiento, copian el precio, arman los folios, suman el monto y cambian los estados. **No dependen de los triggers:** venden igual con los triggers prendidos o apagados. Si están prendidos, además revisan las reglas de la FIFA que las funciones no revisan (una selección por cuenta, un partido por día, no mezclar hospitalidad, mayoría de edad, Visa en su preventa).

Los pasos de las tres son los mismos:

| Paso | Qué hace |
|---|---|
| 1 | Busca el precio y revisa que la fecha caiga en su fase y antes del partido |
| 2 | Inserta la orden `pendiente`, con su folio |
| 3 | **Busca un asiento `disponible` del partido y la categoría de ese precio**, inserta el detalle y lo pone en `reservado` |
| 4 | Inserta la transacción con el monto total |
| 5 | Pone la orden en `pagada` y el asiento en `ocupado` |
| 6 | Inserta el boleto |

- **Ids:** se guardan en variables con `RETURNING ... INTO`.
- **Folios:** salen del id más alto más 1, rellenado con ceros por `lpad`.
- **`FOR UPDATE OF a`:** aparta el asiento mientras termina la venta, para que otra compra no tome el mismo.
- **`COMMIT`:** no lleva. Si algo falla, se deshace toda la venta.

### Función 1: un boleto

Recibe el `catalogo_precio_id`. El último parámetro es el asiento: si lo das, vende ese; si no, el primero disponible.

```sql
CREATE OR REPLACE FUNCTION vender_individual(
	p_cuenta_id integer
	, p_catalogo_precio_id integer
	, p_metodo_pago_id integer
	, p_fecha_hora timestamp
	, p_asiento_id integer DEFAULT NULL
)
RETURNS varchar
LANGUAGE plpgsql
AS $$
DECLARE
	v_precio record;
	v_asiento integer;
	v_orden integer;
	v_folio varchar(20);
	v_operacion varchar(20);
	v_transaccion integer;
BEGIN
	SELECT dc.partido_id, cp.categoria_id, cp.precio_base INTO v_precio
	FROM catalogo_precio cp
	JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
	JOIN fase_venta fv ON fv.fase_venta_id = cp.fase_venta_id
	JOIN partido p ON p.partido_id = dc.partido_id
	WHERE cp.catalogo_precio_id = p_catalogo_precio_id
		AND p_fecha_hora::date BETWEEN fv.fecha_inicio AND fv.fecha_fin
		AND p_fecha_hora < p.fecha + p.hora_inicio;
	IF NOT FOUND THEN
		RAISE EXCEPTION 'El precio % no existe o no se vende el %', p_catalogo_precio_id, p_fecha_hora;
	END IF;

	SELECT a.asiento_id INTO v_asiento
	FROM asiento a
	JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
	WHERE bc.partido_id = v_precio.partido_id
		AND bc.categoria_id = v_precio.categoria_id
		AND a.estado = 'disponible'
		AND (p_asiento_id IS NULL OR a.asiento_id = p_asiento_id)
	ORDER BY a.bloque_categoria_id, a.asiento_id
	LIMIT 1
	FOR UPDATE OF a;
	IF NOT FOUND THEN
		RAISE EXCEPTION 'No hay asiento disponible en el partido % y la categoría %', v_precio.partido_id, v_precio.categoria_id;
	END IF;

	SELECT 'FWC26-' || lpad((MAX(orden_id) + 1)::text, 8, '0') INTO v_folio FROM orden;

	INSERT INTO orden (cuenta_id, fecha_hora, folio, estado)
	VALUES (p_cuenta_id, p_fecha_hora, v_folio, 'pendiente')
	RETURNING orden_id INTO v_orden;

	INSERT INTO detalle_orden (orden_id, catalogo_precio_id, asiento_id, precio)
	VALUES (v_orden, p_catalogo_precio_id, v_asiento, v_precio.precio_base);

	UPDATE asiento SET estado = 'reservado' WHERE asiento_id = v_asiento;

	SELECT lpad((MAX(transaccion_id) + 1)::text, 12, '0') INTO v_operacion FROM transaccion;

	INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado)
	VALUES (v_orden, p_metodo_pago_id, p_fecha_hora, v_operacion, v_precio.precio_base, 'aprobada')
	RETURNING transaccion_id INTO v_transaccion;

	UPDATE orden SET estado = 'pagada' WHERE orden_id = v_orden;

	UPDATE asiento SET estado = 'ocupado' WHERE asiento_id = v_asiento;

	INSERT INTO boleto (asiento_id, transaccion_id, folio)
	SELECT v_asiento, v_transaccion, 'BOL26-' || lpad((MAX(boleto_id) + 1)::text, 8, '0')
	FROM boleto;

	RETURN v_folio;
END;
$$;
```

```sql
SELECT vender_individual(3, 2816, 3, '2026-04-02 17:00');
SELECT vender_individual(3, 2816, 3, '2026-04-02 17:00', <asiento>);
```

Individual de la final, Categoría 1: 1 boleto, 8,075 USD. Regresa el folio de la orden.

Si el asiento que diste está vendido o es de otro partido o categoría, da error y no vende nada. Para buscar uno, usa la consulta de [Datos opcionales](#datos-opcionales).

### Función 2: cualquier combinación

Recibe una lista de precios y cuántas personas van. Un `FOR` recorre los precios y otro adentro, `FOR i IN 1..p_cantidad`, da una vuelta por persona. En cada vuelta busca un asiento y suma el precio al total.

```sql
CREATE OR REPLACE FUNCTION vender_combinacion(
	p_cuenta_id integer
	, p_precios integer[]
	, p_cantidad integer
	, p_metodo_pago_id integer
	, p_fecha_hora timestamp
)
RETURNS varchar
LANGUAGE plpgsql
AS $$
DECLARE
	v_precio record;
	v_asiento integer;
	v_orden integer;
	v_folio varchar(20);
	v_total numeric(10,2) := 0;
	v_operacion varchar(20);
	v_transaccion integer;
	v_detalles integer;
BEGIN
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
		WHERE cp.catalogo_precio_id = ANY(p_precios)
			AND p_fecha_hora::date BETWEEN fv.fecha_inicio AND fv.fecha_fin
			AND p_fecha_hora < p.fecha + p.hora_inicio
		ORDER BY dc.partido_id
	LOOP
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

	SELECT COUNT(*) INTO v_detalles FROM detalle_orden WHERE orden_id = v_orden;
	IF v_detalles = 0 OR v_detalles <> cardinality(p_precios) * p_cantidad THEN
		RAISE EXCEPTION 'Algún precio no existe, está repetido o no se vende el %', p_fecha_hora;
	END IF;

	SELECT lpad((MAX(transaccion_id) + 1)::text, 12, '0') INTO v_operacion FROM transaccion;

	INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado)
	VALUES (v_orden, p_metodo_pago_id, p_fecha_hora, v_operacion, v_total, 'aprobada')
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

```sql
SELECT vender_combinacion(3, ARRAY[3346, 3508, 3658], 2, 3, '2025-10-28 12:00');
SELECT vender_combinacion(7, ARRAY[3346, 3508, 3658, 2814], 1, 3, '2025-10-28 12:00');
```

- La primera: Boleto de equipo de México para 2 personas, 6 boletos, 5,590 USD.
- La segunda: ese paquete más un Individual de la final, 4 boletos, 8,985 USD.

Tú das los partidos del paquete, así que revisa que vayan todos. Que falte uno solo lo detecta el trigger.

### Función 3: los 6 tipos, sin buscar el precio

`vender_boleto` recibe el tipo, la categoría y la fase, y busca sola los partidos y los asientos. El código está en [consultas/vender_boleto.sql](../consultas/vender_boleto.sql) y explicado en [VENTA_EXAMEN.md](VENTA_EXAMEN.md). Se crea corriendo ese archivo.

Los parámetros van en este orden: cuenta, tipo, partido, selección, categoría, fase, cantidad, método de pago y fecha. El partido o la selección que no se use va en `NULL`.

```sql
SELECT vender_boleto(3, 1, 104, NULL, 1, 4, 2, 1, '2026-05-01 12:00');
SELECT vender_boleto(7, 2, 24, NULL, 1, 2, 1, 1, '2025-10-28 12:00');
SELECT vender_boleto(8, 3, NULL, 2, 1, 2, 2, 1, '2025-10-28 12:00');
SELECT vender_boleto(9, 4, 1, NULL, 8, 5, 1, 3, '2026-03-01 12:00');
SELECT vender_boleto(10, 5, 104, NULL, 8, 5, 1, 3, '2026-03-01 12:00');
SELECT vender_boleto(11, 6, NULL, 30, 8, 5, 1, 5, '2026-03-01 12:00');
```

| Llamada | Qué vende | Boletos | Total USD |
|---|---|---|---|
| 1 | Individual de la final, 2 personas | 2 | 16,150 |
| 2 | Boleto de estadio de la sede de M24 (Ciudad de México) | 3 | 1,600 |
| 3 | Boleto de equipo de México, 2 personas | 6 | 5,590 |
| 4 | Single Match de M1 | 1 | 6,625 |
| 5 | Venue Series de la sede de la final | 8 | 66,975 |
| 6 | Follow My Team de España | 4 | 15,300 |

### Si te lo piden como procedimiento

El cuerpo es el mismo. Cambian tres cosas:

| | Función | Procedimiento |
|---|---|---|
| Se crea con | `CREATE FUNCTION ... RETURNS varchar` | `CREATE PROCEDURE ...`, sin `RETURNS` |
| Regresa algo con | `RETURN v_folio;` | Nada; quita el `RETURN` (o usa un parámetro `INOUT`) |
| Se llama con | `SELECT vender_individual(...)` | `CALL vender_individual(...)` |

Para practicar sin guardar, pon la llamada entre `BEGIN;` y `ROLLBACK;`.

## Datos opcionales

**Escoger el asiento.** Busca uno disponible y ponlo en el detalle. Debe ser del mismo partido y la misma categoría que el precio.

```sql
SELECT 
	a.asiento_id
	, bc.nombre bloque
	, a.fila
	, a.numero
FROM asiento a
JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
WHERE bc.partido_id = 104
	AND bc.categoria_id = 1
	AND a.estado = 'disponible'
ORDER BY a.asiento_id
LIMIT 10;
```

```sql
INSERT INTO detalle_orden (orden_id, catalogo_precio_id, asiento_id)
VALUES (<orden>, 2816, <asiento>);
```

**Terminación de la tarjeta.** Son 4 dígitos entre comillas, y solo va con Visa o Mastercard.

```sql
INSERT INTO transaccion (orden_id, metodo_pago_id, terminacion)
VALUES (<orden>, 3, '1234')
RETURNING transaccion_id;
```

**Pago rechazado.** Con `estado = 'rechazada'` la orden sigue `pendiente` y los asientos `reservado`. Puedes insertar otra transacción, pero ya no agregar detalles.

**Cancelar una orden sin pagar.** Los asientos vuelven a `disponible`.

```sql
UPDATE orden SET estado = 'cancelada' WHERE orden_id = <orden>;
```

## Comprobar la venta

```sql
SELECT 
	o.folio
	, o.estado orden
	, dc.partido_id
	, c.nombre categoria
	, d.precio
	, a.estado asiento
	, b.folio boleto
FROM orden o
JOIN detalle_orden d ON d.orden_id = o.orden_id
JOIN catalogo_precio cp ON cp.catalogo_precio_id = d.catalogo_precio_id
JOIN detalle_catalogo dc ON dc.detalle_catalogo_id = cp.detalle_catalogo_id
JOIN categoria c ON c.categoria_id = cp.categoria_id
JOIN asiento a ON a.asiento_id = d.asiento_id
LEFT JOIN boleto b ON b.asiento_id = a.asiento_id
WHERE o.orden_id = <orden>
ORDER BY dc.partido_id;
```

Todo bien si la orden está `pagada`, cada asiento `ocupado` y ningún `boleto` sale vacío.

## Errores comunes

| Error | Qué pasó |
|---|---|
| `La orden ... es del ... y la fase ... va del ... al ...` | La fecha de la orden no cae en la fase de ese precio |
| `El partido ... empezó el ...` | La orden es posterior al inicio del partido |
| `La cuenta ... es menor de edad` | La cuenta tiene menos de 18 años en la fecha de la orden |
| `El asiento ... no es del partido ... en la categoría ...` | Pusiste un asiento de otro partido o de otra categoría |
| `El asiento ... está reservado` (u `ocupado`) | Ya lo tiene otra orden |
| `No quedan asientos disponibles ...` | Esa categoría se agotó en ese partido |
| `La orden ... ya tiene un intento de pago ...` | Agregaste un detalle después de la transacción |
| `... tiene un paquete incompleto ...` | Falta un partido o no todos llevan la misma cantidad |
| `La transacción cobra ... y la orden ... suma ...` | El monto que pusiste no es el total; no lo pongas y se calcula |
| `... preventa de Visa y solo se paga con Visa` | En la fase 1 el método debe ser Visa |
| `El boleto necesita una transacción aprobada ...` | Insertaste el boleto sin pago aprobado |
| `uq_boleto_asiento` | Ese asiento ya tiene boleto |
