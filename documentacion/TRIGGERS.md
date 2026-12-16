# Triggers de la venta

Los triggers están en `esquema/03_venta.sql`. Se quedan en la base aunque se borren los procedimientos con `esquema/04_quitar_funciones.sql`: son los que revisan que una venta esté bien hecha y los que llenan lo que falte.

**Regla del llenado:** un trigger solo llena lo que venga vacío. Si das el valor, se respeta y se valida.

## Qué es un trigger en PostgreSQL

Un trigger tiene dos partes:

1. **`CREATE TRIGGER`**: dice *cuándo* se dispara. Por ejemplo, antes de cada `INSERT`, `UPDATE` o `DELETE` en `orden`, una vez por fila.
2. **La función de trigger** (`RETURNS trigger`): dice *qué hace*. Revisa la fila y, si algo está mal, lanza `RAISE EXCEPTION`, que cancela la operación completa.

```sql
CREATE TRIGGER tg_orden
BEFORE INSERT OR UPDATE OR DELETE ON orden
FOR EACH ROW EXECUTE FUNCTION validar_orden();
```

PostgreSQL no permite escribir la lógica dentro del `CREATE TRIGGER`. Siempre llama a una función, y sin esa función el trigger no existe. Nadie llama estas funciones con `SELECT` o `CALL`: las ejecuta PostgreSQL solo.

**Dentro de la función:**
- `NEW` es la fila nueva (en `INSERT` y `UPDATE`) y `OLD` la fila anterior (en `UPDATE` y `DELETE`).
- `TG_OP` dice qué operación fue: `'INSERT'`, `'UPDATE'` o `'DELETE'`.

**`BEFORE` contra `AFTER`:**
- **`BEFORE`** corre antes de guardar la fila. Sirve para validar (si lanza error, la fila no se guarda) y para llenar datos con `NEW.columna := valor`. Los `NOT NULL` se revisan después del trigger, por eso puedes dejar vacío un dato obligatorio si el trigger lo llena.
- **`AFTER`** corre después de guardarla. Sirve para hacer algo como consecuencia, por ejemplo cambiar el estado de los asientos.

## Resumen

| # | Trigger | Tabla | Cuándo | Función | Para qué |
|---|---|---|---|---|---|
| 1 | `tg_orden` | `orden` | BEFORE INSERT, UPDATE, DELETE | `validar_orden()` | Poner el folio; que la orden nazca pendiente, la cuenta sea mayor de edad y el estado avance bien |
| 2 | `tg_orden_asientos` | `orden` | AFTER UPDATE OF estado | `actualizar_asientos_orden()` | Ocupar los asientos al pagar y liberarlos al cancelar o expirar |
| 3 | `tg_detalle_orden` | `detalle_orden` | BEFORE INSERT, UPDATE, DELETE | `validar_detalle_orden()` | Escoger el asiento y poner el precio si faltan; que cada boleto sea del partido, categoría, fase y precio correctos; Boleto de equipo de una sola selección por cuenta y, antes del sorteo final, sin Boleto de estadio ni individuales de grupos; un partido por día por cuenta |
| 4 | `tg_detalle_orden_reserva` | `detalle_orden` | AFTER INSERT | `reservar_asiento_detalle()` | Apartar el asiento en cuanto entra a una orden |
| 5 | `tg_transaccion` | `transaccion` | BEFORE INSERT, UPDATE, DELETE | `validar_transaccion()` | Poner monto, número de operación, fecha y estado si faltan; que el pago cobre el total, caiga dentro de la fase y antes del partido, use un método válido y el paquete esté completo |
| 6 | `tg_transaccion_orden` | `transaccion` | AFTER INSERT (aprobada) | `pagar_orden_transaccion()` | Marcar la orden como `pagada` |
| 7 | `tg_boleto` | `boleto` | BEFORE INSERT, UPDATE, DELETE | `validar_boleto()` | Poner el folio; que solo se emita boleto de un asiento pagado |
| 8 | `tg_asiento` | `asiento` | BEFORE INSERT, UPDATE, DELETE | `validar_asiento()` | Que el asiento solo cambie de estado en el orden correcto |
| 9 | `tg_movimiento` | `movimiento` | BEFORE INSERT, UPDATE, DELETE | `validar_movimiento()` | Que transferencias y reventas sean del dueño y en fechas válidas; tope de reventa en México y Toronto |
| 10 | `tg_catalogo_precio` | `catalogo_precio` | BEFORE UPDATE, DELETE | `validar_catalogo_precio()` | Que no se borre ni se cambie un precio que ya está en órdenes |

Además hay dos funciones que no son de trigger pero que los triggers llaman, así que también se quedan:

| Función | La llama | Qué devuelve |
|---|---|---|
| `paquete_completo(orden_id)` | `validar_transaccion()` | `true` si cada paquete de la orden trae todos sus partidos con los mismos boletos |
| `dueno_boleto(boleto_id)` | `validar_movimiento()` | La cuenta dueña actual: el último destino aceptado o, si no hay, quien lo compró |

---

## 1. `tg_orden` → `validar_orden()`

**Cuándo:** antes de insertar, cambiar o borrar una orden.

**Qué llena:** `folio` = `FWC26-` + el id a 8 dígitos.

**Qué revisa:**
- **Al borrar:** nunca deja. Una orden no se borra; se cancela o expira.
- **Al insertar:**
  - la orden empieza en `pendiente`;
  - la cuenta tiene 18 años o más en la fecha de la orden (`age(fecha, fecha_nacimiento)`).
- **Al actualizar:**
  - solo puede cambiar `estado`; cuenta, fecha y folio no se tocan;
  - solo una orden `pendiente` cambia de estado;
  - pasa a `pagada` solo si ya tiene una transacción `aprobada`;
  - no pasa a `expirada` ni `cancelada` si ya tiene un pago aprobado.

**Por qué se necesita:** sin él se podría vender a menores, marcar como pagada una orden sin pago o "despagar" una orden ya cobrada.

## 2. `tg_orden_asientos` → `actualizar_asientos_orden()`

**Cuándo:** después de cambiar el `estado` de una orden, solo si de verdad cambió (`WHEN (OLD.estado IS DISTINCT FROM NEW.estado)`).

**Qué hace:**
- Si la orden quedó `pagada`, pone en `ocupado` todos sus asientos.
- Si quedó `expirada` o `cancelada`, regresa a `disponible` sus asientos que estaban `reservado`.

**Por qué se necesita:** así el estado del asiento siempre coincide con el de su orden, y tu función de venta no tiene que hacer ese `UPDATE` a mano. Es `AFTER` porque necesita la orden ya actualizada.

## 3. `tg_detalle_orden` → `validar_detalle_orden()`

**Cuándo:** antes de insertar, cambiar o borrar un renglón de orden (un asiento).

**Qué llena:**
- `asiento_id`: el primer asiento `disponible` del partido **y la categoría** que trae tu `catalogo_precio_id`. Si ya no quedan, lanza error. Se salta los que otra compra está tomando en ese momento.
- `precio`: el `precio_base` del catálogo.

**Qué revisa:**
- **Al borrar o cambiar:** nunca deja. Un detalle no se modifica; se cancela su orden.
- **Al insertar:**
  - la orden está `pendiente` y todavía no tiene ningún intento de pago;
  - el asiento es del mismo partido y la misma categoría que el `catalogo_precio`;
  - el asiento está `disponible`;
  - la fecha de la orden cae dentro de las fechas de la fase de venta;
  - el partido no ha empezado;
  - `precio` es igual al `precio_base` del catálogo (el precio se congela al comprar);
  - la orden no mezcla hospitalidad con boletos normales;
  - **Boleto de equipo de una sola selección:** la FIFA solo vendía a cada persona el Boleto de equipo de una selección ([centro de ayuda de boletos de la FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30067198563869-1-What-are-the-FIFA-World-Cup-2026-ticket-products-available-to-the-general-public)). Si el detalle es de Boleto de equipo, junta sus partidos con los de Boleto de equipo de la misma cuenta en órdenes pendientes o pagadas, y debe haber una selección que juegue todos. Así se rechazan México y Sudáfrica en la misma orden, o uno pagado y el otro en otra orden. Otro paquete de la misma selección sí se puede.
  - **Boleto de equipo antes del sorteo final:** en las fases donde se vende el Boleto de equipo (preventa Visa y sorteo anticipado, las dos antes del sorteo final del 5 de diciembre de 2025), la FIFA no dejaba combinarlo con Boleto de estadio ni con individuales de fase de grupos, ni en el carrito ni en la cuenta, porque podían tocar dos partidos el mismo día ([artículo 4](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30706229144349) y [artículo 5](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/31066137860509) del centro de ayuda). El trigger marca el detalle como lado `equipo` (Boleto de equipo) o lado `grupos` (Boleto de estadio, o Individual de fase de grupos) y lo rechaza si la cuenta ya tiene, en esas fases y en órdenes pendientes o pagadas, un detalle del otro lado. Individuales de eliminatoria y todo lo comprado después del sorteo final no cuentan.
  - **Un partido por día:** la FIFA solo dejaba comprar boletos para un partido por día; para ver dos partidos el mismo día recomendaba la hospitalidad ([centro de ayuda de boletos de la FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/articles/30198809508509)). Si el detalle es de un boleto normal, el trigger lo rechaza cuando la cuenta ya tiene, en órdenes pendientes o pagadas (la misma orden incluida), un boleto normal de otro partido con la misma fecha. Otro boleto del mismo partido sí se puede, y la hospitalidad no cuenta.

| Combinación en la misma orden (fase 1 o 2) | ¿Se puede? |
|---|---|
| Boleto de equipo + otro de la misma selección | Sí |
| Boleto de equipo + Boleto de equipo de otra selección | No |
| Boleto de equipo + Boleto de estadio | No |
| Boleto de equipo + individual de fase de grupos | No |
| Boleto de equipo + individual de eliminatoria | Sí |
| Boleto de estadio + otro Boleto de estadio o individuales | Sí, si no quedan dos partidos el mismo día |

Lo que no puede ir en la misma orden tampoco puede ir en dos órdenes de la misma cuenta en esas fases. En las fases 3 y 4 solo hay individuales; ahí solo aplica la regla de un partido por día.

**Por qué se necesita:** es el que más protege la venta. Sin él se podría cobrar otro precio, vender un asiento de otro partido o categoría, o vender fuera de la fase o después del partido.

## 4. `tg_detalle_orden_reserva` → `reservar_asiento_detalle()`

**Cuándo:** después de insertar un detalle de orden.

**Qué hace:** pasa el asiento de `disponible` a `reservado`. Si ya no estaba disponible, lanza error.

**Por qué se necesita:** aparta el asiento mientras la orden está pendiente, para que nadie más lo compre. También evita que dos órdenes tomen el mismo asiento al mismo tiempo.

## 5. `tg_transaccion` → `validar_transaccion()`

**Cuándo:** antes de insertar, cambiar o borrar un pago.

**Qué llena:** `monto` (suma de los detalles), `numero_operacion` (su id a 12 dígitos), `fecha_hora` (la de la orden) y `estado` (`aprobada`).

**Qué revisa:**
- **Al cambiar o borrar:** nunca deja.
- **Al insertar:**
  - la orden está `pendiente` y el pago no es anterior a la orden;
  - el pago cae dentro de la fase de venta de los boletos de la orden (no después de su `fecha_fin`);
  - el pago es antes de que empiece cualquiera de los partidos de la orden (una orden abierta a las 12:59 no se paga a las 13:01 si el partido empieza a las 13:00);
  - la orden tiene detalles y `monto` es igual a la suma de `detalle_orden.precio`;
  - la terminación de tarjeta solo va con Visa o Mastercard;
  - si la orden tiene boletos de la fase "Sorteo preferente de Visa", solo se paga con Visa (en las demás fases Visa es un método más).
- **Si el pago es `aprobada`:**
  - la orden no tiene otro pago aprobado;
  - `paquete_completo(orden)` es verdadero: un Boleto de estadio, Boleto de equipo, Venue Series o Follow My Team trae todos los partidos de su sede o selección, con la misma cantidad de boletos en cada uno.

**Por qué se necesita:** garantiza que se cobre exactamente lo que suma la orden y que no se venda medio paquete.

### Cómo decide `paquete_completo`

No revisa los boletos Individual ni Single Match: esos no son paquete. Cada tipo de paquete se revisa aparte, así que una orden puede llevar Individual y Boleto de equipo juntos. Lo que no puede es mezclar hospitalidad con boletos normales, y eso lo frena antes `tg_detalle_orden`.

- **Por sede (Boleto de estadio, Venue Series):** cada partido es de un solo estadio. Por cada estadio comprado, todos los partidos del catálogo de ese tipo en ese estadio deben estar en la orden, con la misma cantidad de boletos.
- **Por selección (Boleto de equipo, Follow My Team):** dos selecciones del mismo grupo comparten un partido. Por eso no basta contar boletos por partido: con un paquete de México y otro de Sudáfrica, M1 lleva 2 boletos y los demás partidos 1. En Boleto de equipo eso ya no pasa, porque `tg_detalle_orden` solo deja una selección por cuenta, pero en Follow My Team sí (la FIFA no le pone ese límite). La función calcula cuántos paquetes lleva cada selección:
  - Toma dos rivales Y y Z del grupo de la selección X (el grupo es un todos contra todos de 4).
  - Sea n(A, B) la cantidad de boletos de ese tipo en el partido A contra B (0 si no se compró). Entonces **paquetes de X = (n(X, Y) + n(X, Z) − n(Y, Z)) / 2**.
  - La orden es válida si:
    - ese número es entero y no negativo;
    - en Follow My Team los anfitriones tienen 0, porque no se venden;
    - **cada partido del catálogo de ese tipo** lleva exactamente los paquetes de su local más los de su visitante. Eso incluye el partido de dieciseisavos de Follow My Team.

| Orden | n(M1) | n(M28) | n(M53) | n(M25) | n(M54) | México | Sudáfrica | Resultado |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| Boleto de equipo de México y de Sudáfrica | 2 | 1 | 1 | 1 | 1 | 1 | 1 | `paquete_completo` la acepta, pero `tg_detalle_orden` la frena antes (una sola selección) |
| México ×2 (2 personas) | 2 | 2 | 2 | 0 | 0 | 2 | 0 | válida |
| México sin M53 | 1 | 1 | 0 | 0 | 0 | no cuadra | no cuadra | paquete incompleto |
| México con 2 en M1 y sin Sudáfrica | 2 | 1 | 1 | 0 | 0 | no cuadra | no cuadra | paquete incompleto (para 2 en M1 haría falta Sudáfrica en M25 y M54) |

Las pruebas de `pruebas/prueba_paquetes.sql` corren estos casos y otros (hospitalidad con individual, pago fuera de fase, México pagado seguido de otra orden con Sudáfrica o con México otra vez, y las combinaciones con Boleto de estadio e individuales de grupos o de eliminatoria antes y después del sorteo final, y dos partidos el mismo día en la misma orden o en órdenes distintas): 16 casos dentro de una transacción que se deshace.

## 6. `tg_transaccion_orden` → `pagar_orden_transaccion()`

**Cuándo:** después de insertar una transacción, solo si quedó `aprobada`.

**Qué hace:** pasa la orden de `pendiente` a `pagada`. Ese cambio dispara `tg_orden_asientos`, que pone los asientos en `ocupado`. Una transacción rechazada no cambia nada: la orden sigue pendiente y se puede volver a intentar.

**Por qué se necesita:** ya no tienes que hacer el `UPDATE orden` a mano. Si lo haces de todos modos, no pasa nada. Es `AFTER` porque `tg_orden` revisa que la transacción aprobada ya exista.

## 7. `tg_boleto` → `validar_boleto()`

**Cuándo:** antes de insertar, cambiar o borrar un boleto.

**Qué llena:** `folio` = `BOL26-` + el id a 8 dígitos. El boleto no se emite solo: lo insertas tú, uno por asiento.

**Qué revisa:**
- **Al cambiar o borrar:** nunca deja.
- **Al insertar:**
  - la transacción está `aprobada` y su orden está `pagada`;
  - el asiento está en esa orden;
  - el asiento ya está `ocupado`.

**Por qué se necesita:** un boleto solo existe si se pagó. Por eso en la venta los boletos se insertan después de la transacción aprobada.

## 8. `tg_asiento` → `validar_asiento()`

**Cuándo:** antes de insertar, cambiar o borrar un asiento.

**Qué revisa:**
- **Al insertar:** el asiento nace `disponible`, y su fila y número no existen ya en otra categoría del mismo bloque y partido. Un bloque puede venir partido en dos categorías por filas (por ejemplo, el 101 de M1 en Categoría 2 y Categoría 1); `uq_asiento_lugar` solo impide repetir el lugar dentro de una misma parte, y esta revisión impide que el mismo lugar físico exista en las dos.
- **Al borrar:** solo si está `disponible`.
- **Al actualizar:** solo cambia `estado`, y solo por estos caminos:

| De | A | Condición |
|---|---|---|
| `disponible` | `reservado` | Está en una orden `pendiente` |
| `reservado` | `ocupado` | Su orden está `pagada` |
| `reservado` | `disponible` | Ya no está en ninguna orden pendiente ni pagada |

Cualquier otro cambio, por ejemplo de `disponible` directo a `ocupado`, da error.

**Por qué se necesita:** el asiento no puede marcarse vendido a mano sin una orden pagada detrás. Revisa también los cambios que hacen los triggers 2 y 4.

## 9. `tg_movimiento` → `validar_movimiento()`

**Cuándo:** antes de insertar, cambiar o borrar una transferencia o reventa.

**Qué revisa:**
- **Al borrar:** nunca deja.
- **Al actualizar:** solo cambia `estado`, y solo de `pendiente` a `aceptada` o `rechazada`.
- **Al insertar:**
  - el movimiento nace `pendiente`;
  - una transferencia tiene monto 0 y una reventa un monto mayor a 0;
  - el boleto no es de hospitalidad;
  - la fecha es después de la compra y antes del partido;
  - el boleto no tiene otro movimiento pendiente;
  - la fecha es posterior a su último movimiento;
  - `cuenta_origen_id` es el dueño actual (`dueno_boleto`);
  - **tope de reventa:** si quien revende es residente de México (`cuenta.pais`) o el partido es en Toronto, el monto no pasa del precio que se pagó por el boleto ([centro de ayuda de boletos de la FIFA](https://gpcustomersupportfwc2026.tickets.fifa.com/hc/en-gb/sections/30546469442077-FIFA-Resale-Exchange-Marketplace): el Mercado de Intercambio de México y la ley de Ontario solo dejan revender al precio original o menos).

**Por qué se necesita:** evita que alguien transfiera un boleto que no es suyo, que se revenda la hospitalidad o que se mueva un boleto después del partido.

## 10. `tg_catalogo_precio` → `validar_catalogo_precio()`

**Cuándo:** antes de cambiar o borrar un precio del catálogo.

**Qué revisa:** si el precio ya está en alguna orden, no deja borrarlo ni cambiarle el partido, la categoría o la fase. Sí deja cambiar `precio_base`. Las órdenes viejas no se afectan porque guardan su propio `precio`.

**Por qué se necesita:** las órdenes ya vendidas siguen apuntando a un precio que existe y que dice lo mismo que cuando se vendieron.

---

## Qué triggers se disparan en una venta

En orden, con la función de [VENTA_EXAMEN.md](VENTA_EXAMEN.md):

| Paso de la venta | Sentencia | Triggers que se disparan |
|---|---|---|
| 1. Crear la orden | `INSERT INTO orden` | `tg_orden`: folio, pendiente y mayor de edad |
| 2. Agregar cada asiento | `INSERT INTO detalle_orden` | `tg_detalle_orden`: escoge asiento y precio si faltan; revisa partido, categoría, fase, fecha, precio, un solo lado y Boleto de equipo de una sola selección. Después `tg_detalle_orden_reserva`, que pone el asiento en `reservado` y dispara `tg_asiento` |
| 3. Cobrar | `INSERT INTO transaccion` | `tg_transaccion`: llena monto y número de operación; revisa monto = total, pago dentro de la fase y antes del partido, Visa en su preventa, paquete completo. Después `tg_transaccion_orden` pone la orden en `pagada`, y `tg_orden_asientos` los asientos en `ocupado` |
| 4. Emitir boletos | `INSERT INTO boleto` | `tg_boleto`: pago aprobado, orden pagada, asiento ocupado |

Si cualquier trigger lanza error, se cancela toda la venta: la orden, los detalles, el pago y los boletos. Nada queda a medias.
