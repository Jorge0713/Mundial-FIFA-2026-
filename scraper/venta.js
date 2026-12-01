// Plan de la venta de la rama modulo_ventas (idea del usuario): los casos de casos_venta.js traducidos a
// ofertas (oferta_precio, con sus subtipos oferta_boleto y oferta_hospitalidad). Cada asiento se pone a
// la venta con una oferta (asiento.oferta_precio_id, su precio base): el script de asientos le da una
// oferta inicial y este script aparta, en el orden de compra, los asientos de cada oferta vendida.
// comprar (esquema/03_venta.sql) toma los asientos de la oferta comprada. Lo usa scrapear.js.
const { generarCasos, catalogoCasos } = require('./casos_venta');

const lit = v => (v === null || v === undefined ? 'NULL'
  : typeof v === 'number' ? String(v) : `'${String(v).replace(/'/g, "''")}'`);
const valores = filas => filas.map(f => `    (${f.map(lit).join(', ')})`).join(',\n') + ';';
const clavePartidos = l => [...l].sort((a, b) => a - b).join(',');

// partidos: los de casos_venta.js; precios: salida de generarPrecios; ids: mapas nombre -> id de categoria,
// fase, nivel y paquete; fases: catálogo fase_venta; cuentas: filas de generarCuentas
function generarVenta(V, partidos, precios, ids, fases, cuentas, anfitriones) {
  const { ordenes, movimientos } = generarCasos(V, partidos, fases, cuentas, anfitriones);
  const nombreDe = mapa => new Map([...mapa].map(([n, i]) => [i, n]));
  const cat = nombreDe(ids.categoria), fase = nombreDe(ids.fase), nivel = nombreDe(ids.nivel), paquete = nombreDe(ids.paquete);
  const partidosDe = new Map();
  for (const [id, num] of precios.listaPartido.concat(precios.hospPartido))
    (partidosDe.get(id) || partidosDe.set(id, []).get(id)).push(num);
  const oferta = new Map();
  for (const [id, tipo, catId, faseId] of precios.listas)
    oferta.set(`${tipo}|${cat.get(catId)}|${fase.get(faseId)}|${clavePartidos(partidosDe.get(id))}`, id);
  for (const [id, nivelId, paqueteId, version] of precios.hospitalidades)
    oferta.set(`hospitalidad|${paquete.get(paqueteId)}|${nivel.get(nivelId)}|${version}|${clavePartidos(partidosDe.get(id))}`, id);
  const ofertaDe = l => {
    const k = l.tipo === 'hospitalidad'
      ? `hospitalidad|${l.paquete}|${l.nivel}|${l.version}|${clavePartidos(l.partidos)}`
      : `${l.tipo}|${l.categoria}|${l.fase}|${clavePartidos(l.partidos)}`;
    if (!oferta.has(k)) throw new Error('No hay oferta para ' + k);
    return oferta.get(k);
  };

  const hospitalidad = ids.categoria.get('Hospitalidad');
  const filas = [], asignacion = [];
  for (const o of ordenes)
    o.lineas.forEach((l, i) => {
      const id = ofertaDe(l);
      filas.push([filas.length + 1, o.orden, o.cuenta, id, l.cantidad, o.fecha, o.metodo]);
      for (const num of [...l.partidos].sort((a, b) => a - b))
        asignacion.push([o.orden, i + 1, num, l.tipo === 'hospitalidad' ? hospitalidad : ids.categoria.get(l.categoria), id, l.cantidad]);
    });
  const boletos = ordenes.reduce((s, o) => s + o.lineas.reduce((a, l) => a + l.cantidad * l.partidos.length, 0), 0);
  return { ordenes, movimientos, filas, asignacion, boletos, catalogo: catalogoCasos(ordenes, movimientos) };
}

// Script que aparta los asientos de cada oferta vendida, compra cada línea del plan con comprar (las líneas
// de una misma orden van a la misma orden) y registra los movimientos con transferir, revender y
// responder_movimiento
function scriptVenta(venta) {
  const movs = venta.movimientos.map(m => [m.movimiento, m.orden, m.partido, m.boleto, m.tipo, m.destino, m.monto, m.fecha, m.respuesta]);
  return `CREATE TEMP TABLE plan_asignacion (orden integer, linea integer, partido_venta_id integer, categoria_id integer,
    oferta_precio_id integer, cantidad integer);

INSERT INTO plan_asignacion (orden, linea, partido_venta_id, categoria_id, oferta_precio_id, cantidad) VALUES
${valores(venta.asignacion)}

WITH demanda AS (
    SELECT partido_venta_id, categoria_id, oferta_precio_id, cantidad,
           sum(cantidad) OVER (PARTITION BY partido_venta_id, categoria_id ORDER BY orden, linea) AS hasta
    FROM plan_asignacion
),
lugar AS (
    SELECT a.asiento_id, bc.partido_venta_id, bc.categoria_id,
           row_number() OVER (PARTITION BY bc.partido_venta_id, bc.categoria_id ORDER BY a.asiento_id) AS k
    FROM asiento a
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
)
UPDATE asiento a SET oferta_precio_id = d.oferta_precio_id
FROM lugar l
JOIN demanda d ON d.partido_venta_id = l.partido_venta_id AND d.categoria_id = l.categoria_id
              AND l.k > d.hasta - d.cantidad AND l.k <= d.hasta
WHERE a.asiento_id = l.asiento_id;

DROP TABLE plan_asignacion;

DO $$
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
        CALL comprar(r.cuenta_id, r.oferta_precio_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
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
