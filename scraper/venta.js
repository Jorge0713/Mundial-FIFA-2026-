// Plan de la venta de la rama refactorizado: los casos de casos_venta.js traducidos a precios por partido
// (precio_partido) y paquetes. Una línea de un partido se compra con comprar (un detalle); un paquete con
// comprar_paquete, que deja un detalle por cada partido del paquete y los liga en detalle_paquete.
// Lo usa scrapear.js.
const { generarCasos, catalogoCasos } = require('./casos_venta');
const { categoriaHospitalidad, FASE_HOSPITALIDAD } = require('./precios');

const lit = v => (v === null || v === undefined ? 'NULL'
  : typeof v === 'number' ? String(v) : `'${String(v).replace(/'/g, "''")}'`);
const valores = filas => filas.map(f => `    (${f.map(lit).join(', ')})`).join(',\n') + ';';
const clavePartidos = l => [...l].sort((a, b) => a - b).join(',');
const TIPO = { estadio: 'Boleto de estadio', equipo: 'Boleto específico para un equipo' };

// partidos: los de casos_venta.js; precioId: mapa "partido|categoría|fase" -> precio_partido_id;
// paquetes y paquetePartido: salida de generarPrecios; ids: mapas nombre -> id de categoria, fase y tipo_paquete
function generarVenta(V, partidos, precioId, paquetes, paquetePartido, ids, fases, cuentas, anfitriones) {
  const { ordenes, movimientos } = generarCasos(V, partidos, fases, cuentas, anfitriones);
  const tipoDe = new Map([...ids.tipo_paquete].map(([n, i]) => [i, n]));
  const partidosDe = new Map();
  for (const [id, num] of paquetePartido) (partidosDe.get(id) || partidosDe.set(id, []).get(id)).push(num);
  const paquete = new Map(paquetes.map(([id, tipoId]) => [`${tipoDe.get(tipoId)}|${clavePartidos(partidosDe.get(id))}`, id]));
  const precio = k => { if (!precioId.has(k)) throw new Error('No hay precio para ' + k); return precioId.get(k); };
  const paqueteDe = (tipo, lista) => {
    const k = `${tipo}|${clavePartidos(lista)}`;
    if (!paquete.has(k)) throw new Error('No hay paquete para ' + k);
    return paquete.get(k);
  };

  // plan: [id, orden, cuenta, precio_partido_id (una línea de un partido) o paquete_id + categoría + fase, cantidad, fecha, pago]
  const filas = [];
  for (const o of ordenes)
    for (const l of o.lineas) {
      let pp = null, pq = null, cat = null, fase = null;
      if (l.tipo === 'partido_individual') pp = precio(`${l.partidos[0]}|${l.categoria}|${l.fase}`);
      else if (l.tipo === 'hospitalidad' && l.paquete === 'Partido individual') pp = precio(`${l.partidos[0]}|${categoriaHospitalidad(l.nivel, l.version)}|${FASE_HOSPITALIDAD}`);
      else if (l.tipo === 'hospitalidad') {
        pq = paqueteDe(l.paquete, l.partidos);
        cat = ids.categoria.get(categoriaHospitalidad(l.nivel, l.version));
        fase = ids.fase.get(FASE_HOSPITALIDAD);
      } else {
        pq = paqueteDe(TIPO[l.tipo], l.partidos);
        cat = ids.categoria.get(l.categoria);
        fase = ids.fase.get(l.fase);
      }
      filas.push([filas.length + 1, o.orden, o.cuenta, pp, pq, cat, fase, l.cantidad, o.fecha, o.metodo]);
    }
  const boletos = ordenes.reduce((s, o) => s + o.lineas.reduce((a, l) => a + l.cantidad * l.partidos.length, 0), 0);
  return { ordenes, movimientos, filas, boletos, catalogo: catalogoCasos(ordenes, movimientos) };
}

// Script que compra cada línea del plan (las líneas de una misma orden van a la misma orden) y registra
// los movimientos con transferir, revender y responder_movimiento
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
        IF r.paquete_id IS NULL THEN
            CALL comprar(r.cuenta_id, r.precio_partido_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
        ELSE
            CALL comprar_paquete(r.cuenta_id, r.paquete_id, r.categoria_id, r.fase_venta_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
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
    FOR r IN SELECT * FROM plan_movimiento ORDER BY movimiento LOOP
        SELECT x.boleto_id INTO b
        FROM (SELECT bo.boleto_id
              FROM boleto bo
              JOIN detalle_orden d ON d.detalle_orden_id = bo.detalle_orden_id
              JOIN asiento a ON a.asiento_id = bo.asiento_id
              JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
              JOIN categoria_partido cp ON cp.categoria_partido_id = bc.categoria_partido_id
              WHERE d.orden_id = r.orden AND cp.partido_venta_id = r.partido_venta_id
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
