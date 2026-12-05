// Plan de la venta: los casos de casos_venta.js traducidos al catálogo (tipo de boleto, categoría y fase) y a pasos en
// orden de fecha: comprar (reserva asientos y crea un detalle por asiento con su catalogo_precio), pagar (transacción aprobada o rechazada; la
// aprobada emite los boletos) y liberar_orden (expirada o cancelada). Los ejecuta el script de genera_venta con los
// procedimientos de esquema/03_venta.sql. Lo usa scrapear.js.
const { generarCasos, catalogoCasos } = require('./casos_venta');

const lit = v => (v === null || v === undefined ? 'NULL'
  : typeof v === 'number' ? String(v) : `'${String(v).replace(/'/g, "''")}'`);
const valores = filas => filas.map(f => `    (${f.map(lit).join(', ')})`).join(',\n') + ';';

// catalogo: salida de catalogoB (claveTipo -> tipo_boleto_id); ids: mapas nombre -> id de categoria, fase y tipo;
// metodos: [{ id, nombre, emisor, pais }]
function generarVenta(V, partidos, catalogo, ids, fases, cuentas, anfitriones, metodos) {
  const { ordenes, movimientos, boletos } = generarCasos(V, partidos, fases, cuentas, anfitriones, metodos);
  const busca = k => { if (!catalogo.claveTipo.has(k)) throw new Error('No existe el tipo de boleto: ' + k); return catalogo.claveTipo.get(k); };
  const idDe = (mapa, n) => { if (!mapa.has(n)) throw new Error('No existe ' + n); return mapa.get(n); };

  const pasos = [];
  for (const o of ordenes) {
    for (const l of o.lineas) {
      const cat = idDe(ids.categoria, l.categoria), fase = idDe(ids.fase, l.fase);
      const tipo = l.tipo === 'individual' ? busca('individual|') : busca(`${l.tipo}|${[...l.partidos].sort((a, b) => a - b).join(',')}`);
      pasos.push({ ms: o.ms, orden: o.orden, fila: ['comprar', o.orden, o.cuenta, tipo, l.tipo === 'individual' ? l.partidos[0] : null, cat, fase, l.cantidad, null, null, null, o.fecha] });
    }
    for (const p of o.pasos)
      pasos.push({ ms: p.ms, orden: o.orden, fila: [p.paso, o.orden, o.cuenta, null, null, null, null, null, p.metodo ? p.metodo.id : null, p.operacion || null, p.terminacion || null, p.fecha] });
  }
  pasos.sort((a, b) => a.ms - b.ms || a.orden - b.orden);
  const filas = pasos.map((p, i) => [i + 1, ...p.fila]);
  const detalleModelo = [
    '- **Detalles**: un detalle_orden por asiento con el catalogo_precio de su partido (tipo de boleto + partido, categoría y fase); un paquete crea un detalle por asiento en cada uno de sus partidos.',
    '- **Boletos**: uno por asiento de una orden pagada, con la transacción aprobada y su folio BOL26-.',
  ];
  return { ordenes, movimientos, filas, boletos, catalogo: catalogoCasos(ordenes, movimientos, detalleModelo) };
}

// Script que ejecuta el plan paso por paso (las compras de una misma orden van a la misma orden) y después registra
// los movimientos con transferir, revender y responder_movimiento
function scriptVenta(venta) {
  const movs = venta.movimientos.map(m => [m.movimiento, m.orden, m.partido, m.boleto, m.tipo, m.destino, m.monto, m.fecha, m.respuesta]);
  return `CREATE TEMP TABLE mapa_orden (orden integer PRIMARY KEY, orden_id integer NOT NULL);

DO $$
DECLARE
    r  record;
    o  integer;
    t  integer;
BEGIN
    FOR r IN SELECT * FROM plan_venta ORDER BY plan_venta_id LOOP
        o := (SELECT orden_id FROM mapa_orden WHERE orden = r.orden);
        IF r.paso = 'comprar' THEN
            CALL comprar(r.cuenta_id, r.tipo_boleto_id, r.partido_venta_id, r.categoria_id, r.fase_venta_id, r.cantidad, r.fecha_hora, o);
            INSERT INTO mapa_orden (orden, orden_id) VALUES (r.orden, o) ON CONFLICT (orden) DO NOTHING;
        ELSIF r.paso IN ('aprobada', 'rechazada') THEN
            t := NULL;
            CALL pagar(o, r.metodo_pago_id, r.fecha_hora, r.numero_operacion, r.terminacion, r.paso = 'aprobada', t);
        ELSE
            CALL liberar_orden(o, r.paso::estado_orden);
        END IF;
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

CREATE TEMP TABLE plan_movimiento (movimiento integer, orden integer, partido_venta_id integer, boleto integer,
    tipo tipo_movimiento, destino integer, monto numeric(10,2), fecha timestamp, respuesta estado_movimiento);

INSERT INTO plan_movimiento (movimiento, orden, partido_venta_id, boleto, tipo, destino, monto, fecha, respuesta) VALUES
${valores(movs)}

DO $$
DECLARE
    r  record;
    b  integer;
    m  integer;
BEGIN
    FOR r IN SELECT pm.*, mo.orden_id FROM plan_movimiento pm JOIN mapa_orden mo ON mo.orden = pm.orden ORDER BY pm.movimiento LOOP
        SELECT x.boleto_id INTO b
        FROM (SELECT bo.boleto_id
              FROM boleto bo
              JOIN transaccion t ON t.transaccion_id = bo.transaccion_id
              JOIN asiento a ON a.asiento_id = bo.asiento_id
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              WHERE t.orden_id = r.orden_id AND bc.partido_venta_id = r.partido_venta_id
              ORDER BY bo.boleto_id
              OFFSET r.boleto - 1 LIMIT 1) x;
        IF b IS NULL THEN
            RAISE EXCEPTION 'La orden % no tiene el boleto % del partido %', r.orden, r.boleto, r.partido_venta_id;
        END IF;
        m := NULL;
        IF r.tipo = 'transferencia' THEN
            CALL transferir(b, r.destino, r.fecha, m);
        ELSE
            CALL revender(b, r.destino, r.monto, r.fecha, m);
        END IF;
        IF r.respuesta <> 'pendiente' THEN
            CALL responder_movimiento(m, r.respuesta = 'aceptada');
        END IF;
    END LOOP;
END;
$$;

DROP TABLE plan_movimiento;
DROP TABLE mapa_orden;
`;
}

const CABECERA_PLAN = 'CREATE TEMP TABLE plan_venta (plan_venta_id integer PRIMARY KEY, paso varchar(10), orden integer, cuenta_id integer, '
  + 'tipo_boleto_id integer, partido_venta_id integer, categoria_id integer, fase_venta_id integer, cantidad integer, metodo_pago_id integer, numero_operacion varchar(20), terminacion char(4), fecha_hora timestamp);';
const COLUMNAS_PLAN = ['plan_venta_id', 'paso', 'orden', 'cuenta_id', 'tipo_boleto_id', 'partido_venta_id', 'categoria_id', 'fase_venta_id', 'cantidad', 'metodo_pago_id', 'numero_operacion', 'terminacion', 'fecha_hora'];

module.exports = { generarVenta, scriptVenta, CABECERA_PLAN, COLUMNAS_PLAN };
