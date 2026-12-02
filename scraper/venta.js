// Plan de la venta: los casos de casos_venta.js traducidos a paquete y oferta_boleto. comprar
// (esquema/03_venta.sql) crea un detalle por partido y toma los asientos del partido y la categoría.
// Lo usa scrapear.js.
const { generarCasos, catalogoCasos } = require('./casos_venta');

const lit = v => (v === null || v === undefined ? 'NULL'
  : typeof v === 'number' ? String(v) : `'${String(v).replace(/'/g, "''")}'`);
const valores = filas => filas.map(f => `    (${f.map(lit).join(', ')})`).join(',\n') + ';';
const clavePartidos = l => [...l].sort((a, b) => a - b).join(',');

// partidos: los de casos_venta.js; precios: salida de generarPrecios; ids: mapas nombre -> id de categoria,
// fase y tipo; fases: catálogo fase_venta; cuentas: filas de generarCuentas
function generarVenta(V, partidos, precios, ids, fases, cuentas, anfitriones) {
  const { ordenes, movimientos } = generarCasos(V, partidos, fases, cuentas, anfitriones);
  const partidosDe = new Map(precios.paquetes.map(p => [p[0], []]));
  for (const [id, num] of precios.detallePaquete) partidosDe.get(id).push(num);
  const paquete = new Map(precios.paquetes.map(([id, tipo]) => [`${tipo}|${clavePartidos(partidosDe.get(id))}`, id]));
  const oferta = new Map(precios.ofertas.map(([id, num, cat, fase]) => [`${num}|${cat}|${fase}`, id]));
  const busca = (mapa, k) => { if (!mapa.has(k)) throw new Error('No existe ' + k); return mapa.get(k); };

  const filas = [];
  for (const o of ordenes)
    for (const l of o.lineas)
      filas.push([filas.length + 1, o.orden, o.cuenta,
        busca(paquete, `${busca(ids.tipo, l.tipo)}|${l.tipo === 'individual' ? '' : clavePartidos(l.partidos)}`),
        busca(oferta, `${Math.min(...l.partidos)}|${busca(ids.categoria, l.categoria)}|${busca(ids.fase, l.fase)}`),
        l.cantidad, o.fecha, o.metodo, o.operacion]);
  const boletos = ordenes.reduce((s, o) => s + o.lineas.reduce((a, l) => a + l.cantidad * l.partidos.length, 0), 0);
  return { ordenes, movimientos, filas, boletos, catalogo: catalogoCasos(ordenes, movimientos) };
}

// Script que compra cada línea del plan con comprar (las líneas de una misma orden van a la misma orden) y
// registra los movimientos con transferir, revender y responder_movimiento
function scriptVenta(venta) {
  const movs = venta.movimientos.map(m => [m.movimiento, m.orden, m.partido, m.boleto, m.tipo, m.destino, m.monto, m.fecha, m.respuesta]);
  return `DO $$
DECLARE
    r       record;
    o       integer;
    actual  integer;
BEGIN
    FOR r IN SELECT * FROM plan_venta ORDER BY plan_venta_id LOOP
        IF actual IS DISTINCT FROM r.orden THEN
            o := NULL;
            actual := r.orden;
        END IF;
        CALL comprar(r.cuenta_id, r.paquete_id, r.oferta_boleto_id, r.cantidad, r.fecha_hora, r.metodo_pago, r.numero_operacion, o);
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
    FOR r IN SELECT * FROM plan_movimiento ORDER BY movimiento LOOP
        SELECT x.boleto_id INTO b
        FROM (SELECT bo.boleto_id
              FROM boleto bo
              JOIN detalle_orden d ON d.detalle_orden_id = bo.detalle_orden_id
              JOIN asiento a ON a.asiento_id = bo.asiento_id
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              WHERE d.orden_id = r.orden AND bc.partido_venta_id = r.partido_venta_id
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
`;
}

module.exports = { generarVenta, scriptVenta };
