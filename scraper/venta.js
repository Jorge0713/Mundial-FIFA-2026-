// Plan de la venta simulada (fuentes/venta.json): órdenes con una o varias líneas (detalle_orden), qué
// cuenta compra, qué productos, cuántas unidades, cuándo y cómo paga. No asigna asientos: eso lo hace el
// procedimiento comprar en la base (esquema/03_venta.sql), que también valida cada compra. Recorte del
// 30/11/2026: solo unas miles de órdenes y sin pasar del tope de los asientos de la muestra.
// Generador pseudoaleatorio con semilla fija: cada corrida da el mismo plan. Lo usa scrapear.js.

function generador(semilla) { // mulberry32, igual que cuentas.js
  let a = semilla >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const DIA = 86400000, HORA = 3600000;
const HOSP = 'Hospitalidad', VISA = 'Sorteo preferente de Visa';
const textoFecha = ms => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');

// partidos: [{ num, inicio (ms, hora local escrita como UTC), grupos, selecciones: [código], asientos: Map categoría -> asientos }]
// precios: salida de generarPrecios; nombres: { categoria: Map id -> nombre }
// fases: catálogo fase_venta (id = posición + 1); cuentas: filas de generarCuentas
function generarVenta(V, partidos, precios, nombres, fases, cuentas) {
  const azar = generador(V.semilla);
  const elige = lista => lista[Math.floor(azar() * lista.length)];
  const pesado = obj => {
    const e = Object.entries(obj).filter(([k]) => !k.startsWith('_'));
    let x = azar();
    for (const [k, w] of e) if ((x -= w) < 0) return k;
    return e[e.length - 1][0];
  };
  const porNum = new Map(partidos.map(p => [p.num, p]));

  // Tope por partido y categoría: el profe pidió no vender todos los asientos
  const libres = new Map(partidos.map(p => [p.num, new Map([...p.asientos].map(([c, n]) => [c, Math.floor(n * V.tope_vendido)]))]));
  const cabe = lineas => {
    const pide = new Map();
    for (const l of lineas) for (const num of l.partidos) { const k = num + '|' + l.cat; pide.set(k, (pide.get(k) || 0) + l.cantidad); }
    return [...pide].every(([k, n]) => { const [num, cat] = k.split('|'); return (libres.get(+num).get(cat) || 0) >= n; });
  };
  const aparta = lineas => { for (const l of lineas) for (const num of l.partidos) libres.get(num).set(l.cat, libres.get(num).get(l.cat) - l.cantidad); };

  const partidosDe = new Map();
  for (const [id, num] of precios.listaPartido.concat(precios.hospPartido))
    (partidosDe.get(id) || partidosDe.set(id, []).get(id)).push(num);
  const faseDe = new Map(fases.map(f => [f.nombre, f]));
  const lista = new Map(precios.listas.map(([id, tipo, catId, faseId]) => [id, { tipo, cat: nombres.categoria.get(catId), fase: fases[faseId - 1].nombre }]));
  const deTipo = { hospitalidad: precios.hospitalidades.map(h => h[0]) };
  for (const [id, x] of lista) if (x.tipo !== 'partido_individual' || V.fases_individual[x.fase]) (deTipo[x.tipo] = deTipo[x.tipo] || []).push(id);
  const individual = new Map();
  for (const [id, x] of lista) if (x.tipo === 'partido_individual') {
    const k = partidosDe.get(id)[0] + '|' + x.fase;
    (individual.get(k) || individual.set(k, []).get(k)).push(id);
  }
  const linea = id => ({ id, cat: lista.has(id) ? lista.get(id).cat : HOSP, partidos: partidosDe.get(id), cantidad: 1 + Math.floor(azar() * 4) });

  // Ventana de fechas de una orden: dentro de la fase de cada línea (la hospitalidad desde su inicio) y antes
  // del primer partido (1 hora antes; la hospitalidad 1 día antes)
  const ventana = lineas => {
    let desde = -Infinity, hasta = Infinity;
    for (const l of lineas) {
      const primero = Math.min(...l.partidos.map(n => porNum.get(n).inicio));
      const x = lista.get(l.id);
      if (x) {
        const f = faseDe.get(x.fase);
        desde = Math.max(desde, Date.parse(f.fecha_inicio + 'T00:00:00Z'));
        hasta = Math.min(hasta, Date.parse(f.fecha_fin + 'T23:59:59Z'), primero - HORA);
      } else {
        desde = Math.max(desde, Date.parse(V.hospitalidad_desde + 'T00:00:00Z'));
        hasta = Math.min(hasta, primero - DIA);
      }
    }
    return [desde, hasta];
  };

  // Orden de varias líneas: como el ejemplo del profe, varios partidos de grupos de una misma selección,
  // en la misma fase, cada uno con su categoría y su cantidad
  const seleccionesGrupos = new Map();
  for (const p of partidos) if (p.grupos) for (const c of p.selecciones) (seleccionesGrupos.get(c) || seleccionesGrupos.set(c, []).get(c)).push(p.num);
  const codigos = [...seleccionesGrupos.keys()].sort();
  const proponer = k => {
    if (k === 1) return [linea(elige(deTipo[pesado(V.tipo_producto)]))];
    const nums = [...seleccionesGrupos.get(elige(codigos))];
    for (let i = nums.length - 1; i > 0; i--) { const j = Math.floor(azar() * (i + 1)); [nums[i], nums[j]] = [nums[j], nums[i]]; }
    const fase = pesado(V.fases_individual);
    return nums.slice(0, k).sort((a, b) => a - b).map(n => linea(elige(individual.get(n + '|' + fase))));
  };

  const nacimiento = cuentas.map(c => Date.parse(c[4] + 'T00:00:00Z'));
  const mayorEn = (i, ms) => { const d = new Date(nacimiento[i]); d.setUTCFullYear(d.getUTCFullYear() + 18); return d.getTime() <= ms; };
  const ordenes = [];
  for (let intentos = 0; ordenes.length < V.ordenes; intentos++) {
    if (intentos > V.ordenes * 50) throw new Error(`Solo caben ${ordenes.length} órdenes en los asientos de la muestra`);
    const lineas = proponer(+pesado(V.lineas_por_orden));
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta || !cabe(lineas)) continue;
    aparta(lineas);
    const ms = Math.floor((desde + azar() * (hasta - desde)) / 1000) * 1000;
    let i;
    do i = Math.floor(azar() * cuentas.length); while (!mayorEn(i, ms));
    const visa = lineas.some(l => lista.has(l.id) && lista.get(l.id).fase === VISA);
    ordenes.push({ cuenta: cuentas[i][0], ms, metodo: visa ? 'visa' : pesado(V.metodo_pago), lineas });
  }
  ordenes.sort((a, b) => a.ms - b.ms || a.cuenta - b.cuenta);
  const filas = [];
  ordenes.forEach((o, k) => o.lineas.forEach(l => filas.push([filas.length + 1, k + 1, o.cuenta, l.id, l.cantidad, textoFecha(o.ms), o.metodo])));
  const boletos = ordenes.reduce((s, o) => s + o.lineas.reduce((a, l) => a + l.cantidad * l.partidos.length, 0), 0);
  const asientos = partidos.reduce((s, p) => s + [...p.asientos.values()].reduce((a, b) => a + b, 0), 0);
  return { filas, ordenes: ordenes.length, boletos, asientos };
}

// Script que ejecuta la venta: compra cada línea del plan con el procedimiento comprar (las líneas de una
// misma orden del plan van a la misma orden de la base) y después genera
// las transferencias y reventas (al azar con setseed) con transferir, revender y responder_movimiento
function scriptVenta(V, totalCuentas) {
  const M = V.movimientos;
  const parte = M.parte_transferencia + M.parte_reventa;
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
        CALL comprar(r.cuenta_id, r.precio_producto_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

SET max_parallel_workers_per_gather = 0;
SELECT setseed(${(V.semilla % 1000) / 1000});

CREATE TEMP TABLE elegido AS
SELECT boleto_id, r FROM (SELECT boleto_id, random() AS r FROM boleto ORDER BY boleto_id) x
WHERE r < ${parte};

CREATE TEMP TABLE plan_movimiento AS
SELECT x.boleto_id,
       CASE WHEN x.r < ${M.parte_transferencia} THEN 'transferencia' ELSE 'reventa' END::tipo_movimiento AS tipo,
       x.compra, x.inicio, x.precio, x.comprador,
       random() AS a1, random() AS a2, random() AS a3, random() AS a4,
       random() AS b1, random() AS b2, random() AS b3, random() AS b4, random() AS b5
FROM (
    SELECT e.boleto_id, e.r, o.fecha_hora AS compra, pv.fecha + p.hora_inicio AS inicio, o.cuenta_id AS comprador,
           d.precio_unitario / (SELECT count(*) FROM oferta_boleto_partido lpp WHERE lpp.precio_producto_id = d.precio_producto_id) AS precio
    FROM elegido e
    JOIN boleto b ON b.boleto_id = e.boleto_id
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN orden o ON o.orden_id = d.orden_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
    JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
    WHERE NOT EXISTS (SELECT 1 FROM hospitalidad h WHERE h.precio_producto_id = d.precio_producto_id)
    ORDER BY e.boleto_id
) x;

ALTER TABLE plan_movimiento ADD COLUMN destino integer, ADD COLUMN fecha timestamp, ADD COLUMN monto numeric(10,2),
    ADD COLUMN estado estado_movimiento, ADD COLUMN segundo boolean, ADD COLUMN destino2 integer,
    ADD COLUMN fecha2 timestamp, ADD COLUMN monto2 numeric(10,2), ADD COLUMN estado2 estado_movimiento;

UPDATE plan_movimiento SET
    destino = 1 + floor(a1 * ${totalCuentas})::integer,
    fecha = date_trunc('second', compra + (inicio - compra) * (0.05 + 0.6 * a2)),
    monto = CASE WHEN tipo = 'reventa' THEN round(precio * (${M.reventa_desde} + ${M.reventa_hasta - M.reventa_desde} * a3::numeric), 2) ELSE 0 END,
    estado = CASE WHEN a4 < ${M.aceptada} THEN 'aceptada' WHEN a4 < ${M.aceptada + M.rechazada} THEN 'rechazada' ELSE 'pendiente' END::estado_movimiento,
    segundo = b1 < ${M.parte_segundo_movimiento},
    destino2 = 1 + floor(b2 * ${totalCuentas})::integer,
    monto2 = round(precio * (${M.reventa_desde} + ${M.reventa_hasta - M.reventa_desde} * b3::numeric), 2),
    estado2 = CASE WHEN b4 < ${M.aceptada} THEN 'aceptada' WHEN b4 < ${M.aceptada + M.rechazada} THEN 'rechazada' ELSE 'pendiente' END::estado_movimiento;
UPDATE plan_movimiento SET destino = destino % ${totalCuentas} + 1 WHERE destino = comprador;
UPDATE plan_movimiento SET destino2 = destino2 % ${totalCuentas} + 1 WHERE destino2 = destino;
UPDATE plan_movimiento SET destino2 = destino2 % ${totalCuentas} + 1 WHERE destino2 = destino;
UPDATE plan_movimiento SET fecha2 = date_trunc('second', fecha + (inicio - fecha) * (0.1 + 0.8 * b5)) + interval '1 second';

DO $$
DECLARE
    r  record;
    m  integer;
BEGIN
    FOR r IN SELECT * FROM plan_movimiento ORDER BY boleto_id LOOP
        IF r.tipo = 'transferencia' THEN
            CALL transferir(r.boleto_id, r.destino, r.fecha, m);
        ELSE
            CALL revender(r.boleto_id, r.destino, r.monto, r.fecha, m);
        END IF;
        IF r.estado <> 'pendiente' THEN
            CALL responder_movimiento(m, r.estado = 'aceptada');
        END IF;
        IF r.segundo AND r.estado = 'aceptada' THEN
            CALL revender(r.boleto_id, r.destino2, r.monto2, r.fecha2, m);
            IF r.estado2 <> 'pendiente' THEN
                CALL responder_movimiento(m, r.estado2 = 'aceptada');
            END IF;
        END IF;
    END LOOP;
END;
$$;

DROP TABLE elegido;
DROP TABLE plan_movimiento;
RESET max_parallel_workers_per_gather;
`;
}

module.exports = { generarVenta, scriptVenta };
