// Plan de la venta simulada (fuentes/venta.json): qué cuenta compra qué producto, cuántas unidades,
// cuándo y cómo paga. No asigna asientos: eso lo hace el procedimiento comprar en la base
// (esquema/03_venta.sql), que también valida cada compra. Se vende el 80 % de cada estadio en cada
// partido. Generador pseudoaleatorio con semilla fija: cada corrida da el mismo plan.
// Lo usa scrapear.js.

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

const DIA = 86400000;
const HOSP = 'Hospitalidad';
const textoFecha = ms => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');

// partidos: [{ num, inicio (ms, hora local escrita como UTC), asientos: Map categoría -> asientos }]
// precios: salida de generarPrecios; nombres: { categoria: Map id -> nombre, paquete: Map id -> nombre }
// fases: catálogo fase_venta (id = posición + 1); cuentas: filas de generarCuentas
function generarVenta(V, partidos, precios, nombres, fases, cuentas) {
  const azar = generador(V.semilla);
  const porNum = new Map(partidos.map(p => [p.num, p]));

  // Meta por partido y categoría: 80 % de cada categoría; el redondeo se ajusta para que el partido
  // sume exacto round(0.8 x capacidad)
  const meta = new Map(), resto = new Map();
  for (const p of partidos) {
    const total = [...p.asientos.values()].reduce((s, n) => s + n, 0);
    const objetivo = Math.round(total * V.proporcion_vendida);
    const m = new Map([...p.asientos].map(([c, n]) => [c, Math.floor(n * V.proporcion_vendida)]));
    let falta = objetivo - [...m.values()].reduce((s, n) => s + n, 0);
    const orden = [...p.asientos].sort((a, b) => (b[1] * V.proporcion_vendida % 1) - (a[1] * V.proporcion_vendida % 1) || b[1] - a[1]);
    for (let i = 0; falta > 0; i = (i + 1) % orden.length) {
      const [c, n] = orden[i];
      if (m.get(c) < n) { m.set(c, m.get(c) + 1); falta--; }
    }
    meta.set(p.num, m);
    resto.set(p.num, new Map(m));
  }
  const quita = (num, cat, k) => {
    const r = resto.get(num);
    if (!r.has(cat) || r.get(cat) < k) throw new Error(`M${num}: no quedan ${k} lugares de ${cat}`);
    r.set(cat, r.get(cat) - k);
  };
  const libre = (nums, cat) => Math.min(...nums.map(n => resto.get(n).get(cat) ?? 0));

  // Partidos de cada producto
  const partidosDe = new Map();
  for (const [id, num] of precios.listaPartido.concat(precios.hospPartido))
    (partidosDe.get(id) || partidosDe.set(id, []).get(id)).push(num);

  // Unidades a vender por producto (cada unidad = un boleto en cada partido del producto)
  const unidades = new Map();
  const vende = (id, cat, u) => {
    if (u <= 0) return;
    for (const num of partidosDe.get(id)) quita(num, cat, u);
    unidades.set(id, (unidades.get(id) || 0) + u);
  };
  // Reparte u unidades al azar entre los productos de un conjunto (niveles y versiones de hospitalidad)
  const vendeEntre = (ids, cat, u) => {
    const cuenta = new Map();
    for (let k = 0; k < u; k++) { const id = ids[Math.floor(azar() * ids.length)]; cuenta.set(id, (cuenta.get(id) || 0) + 1); }
    for (const [id, n] of cuenta) vende(id, cat, n);
  };

  // 1. Hospitalidad: conjuntos de productos con los mismos partidos y paquete
  const conjuntos = new Map();
  for (const [id, , paqueteId] of precios.hospitalidades) {
    const paquete = nombres.paquete.get(paqueteId);
    const clave = paquete + '|' + partidosDe.get(id).join(',');
    if (!conjuntos.has(clave)) conjuntos.set(clave, { paquete, partidos: partidosDe.get(id), ids: [] });
    conjuntos.get(clave).ids.push(id);
  }
  const deP = paq => [...conjuntos.values()].filter(c => c.paquete === paq);
  const final = partidos.reduce((a, b) => (a.num > b.num ? a : b)).num;
  const [multi] = deP('Serie multipartido'), [camino] = deP('Camino a la final');
  if (!multi || !camino || !multi.partidos.includes(final) || !camino.partidos.includes(final)) throw new Error('Falta un paquete de la final');
  // La final solo se vende en serie multipartido y camino a la final
  const enFinal = resto.get(final).get(HOSP);
  // mitad y mitad, pero la serie multipartido está limitada por las suites de sus partidos de grupos (Seattle)
  const uMulti = Math.min(Math.floor(enFinal / 2), libre(multi.partidos, HOSP));
  const uCamino = enFinal - uMulti;
  if (uCamino > libre(camino.partidos, HOSP)) throw new Error('No caben los paquetes de la final en sus otros partidos');
  vendeEntre(camino.ids, HOSP, uCamino);
  vendeEntre(multi.ids, HOSP, uMulti);
  for (const [paq, parte] of [['Serie de sede', V.hospitalidad.parte_serie_de_sede], ['Sigue a tu selección', V.hospitalidad.parte_sigue_a_tu_seleccion]])
    for (const c of deP(paq)) {
      const u = Math.min(Math.floor(parte * Math.min(...c.partidos.map(n => meta.get(n).get(HOSP)))), libre(c.partidos, HOSP));
      vendeEntre(c.ids, HOSP, u);
    }
  for (const c of deP('Partido individual')) vendeEntre(c.ids, HOSP, resto.get(c.partidos[0]).get(HOSP));
  for (const p of partidos) if (resto.get(p.num).get(HOSP)) throw new Error(`M${p.num}: quedó hospitalidad sin vender`);

  // 2. Boleto de estadio y boleto de equipo (Cat 1-3, en sus dos fases)
  const lista = new Map(precios.listas.map(([id, tipo, catId, faseId]) => [id, { tipo, cat: nombres.categoria.get(catId), fase: fases[faseId - 1].nombre }]));
  for (const [tipo, parte] of [['estadio', V.abonos.parte_estadio], ['equipo', V.abonos.parte_equipo]]) {
    const grupos = new Map();
    for (const [id, x] of lista) if (x.tipo === tipo) {
      const clave = x.cat + '|' + partidosDe.get(id).join(',');
      (grupos.get(clave) || grupos.set(clave, []).get(clave)).push(id);
    }
    for (const ids of grupos.values()) {
      const nums = partidosDe.get(ids[0]), cat = lista.get(ids[0]).cat;
      const u = Math.min(Math.floor(parte * Math.min(...nums.map(n => meta.get(n).get(cat)))), libre(nums, cat));
      const mitad = Math.floor(u / ids.length);
      ids.forEach((id, i) => vende(id, cat, i === ids.length - 1 ? u - mitad * (ids.length - 1) : mitad));
    }
  }

  // 3. Partido individual: lo que queda de cada categoría, repartido entre las fases
  const individual = new Map();
  for (const [id, x] of lista) if (x.tipo === 'partido_individual') individual.set(`${partidosDe.get(id)[0]}|${x.cat}|${x.fase}`, id);
  const fasesInd = Object.entries(V.fases_individual);
  for (const p of partidos)
    for (const [cat, r] of resto.get(p.num)) {
      if (cat === HOSP || r === 0) continue;
      let asignadas = 0;
      fasesInd.forEach(([fase, parte], i) => {
        const id = individual.get(`${p.num}|${cat}|${fase}`);
        if (!id) throw new Error(`M${p.num}: sin precio individual de ${cat} en ${fase}`);
        const u = i === fasesInd.length - 1 ? r - asignadas : Math.floor(r * parte);
        asignadas += u;
        vende(id, cat, u);
      });
    }
  for (const p of partidos) for (const [cat, r] of resto.get(p.num)) if (r) throw new Error(`M${p.num}: quedaron ${r} de ${cat}`);

  // 4. Órdenes: 1 a 4 unidades del mismo producto, cuenta al azar mayor de edad en la fecha, fecha dentro
  // de la fase (o desde el inicio de la hospitalidad) y antes del primer partido del producto
  const faseDe = new Map(fases.map(f => [f.nombre, f]));
  const metodos = Object.entries(V.metodo_pago);
  const metodo = () => { let x = azar(); for (const [m, w] of metodos) { if ((x -= w) < 0) return m; } return metodos[0][0]; };
  const nacimiento = cuentas.map(c => Date.parse(c[4] + 'T00:00:00Z'));
  const mayorEn = (i, ms) => { const d = new Date(nacimiento[i]); d.setUTCFullYear(d.getUTCFullYear() + 18); return d.getTime() <= ms; };
  const ordenes = [];
  for (const [id, total] of [...unidades].sort((a, b) => a[0] - b[0])) {
    const primero = Math.min(...partidosDe.get(id).map(n => porNum.get(n).inicio));
    const x = lista.get(id);
    let desde, hasta;
    if (x) {
      const f = faseDe.get(x.fase);
      desde = Date.parse(f.fecha_inicio + 'T00:00:00Z');
      hasta = Math.min(Date.parse(f.fecha_fin + 'T23:59:59Z'), primero - 3600000);
    } else {
      desde = Date.parse(V.hospitalidad.desde + 'T00:00:00Z');
      hasta = primero - DIA;
    }
    if (desde >= hasta) throw new Error(`Producto ${id}: no hay fechas para venderlo`);
    for (let quedan = total; quedan > 0;) {
      const cantidad = Math.min(quedan, 1 + Math.floor(azar() * 4));
      quedan -= cantidad;
      const ms = Math.floor((desde + azar() * (hasta - desde)) / 1000) * 1000;
      let i;
      do i = Math.floor(azar() * cuentas.length); while (!mayorEn(i, ms));
      ordenes.push([cuentas[i][0], id, cantidad, ms, x && x.fase === 'Sorteo preferente de Visa' ? 'visa' : metodo()]);
    }
  }
  ordenes.sort((a, b) => a[3] - b[3] || a[1] - b[1] || a[0] - b[0]);
  const boletos = [...unidades].reduce((s, [id, u]) => s + u * partidosDe.get(id).length, 0);
  const esperado = [...meta.values()].reduce((s, m) => s + [...m.values()].reduce((a, b) => a + b, 0), 0);
  if (boletos !== esperado) throw new Error(`El plan vende ${boletos} boletos y se esperaban ${esperado}`);
  return {
    ordenes: ordenes.map((o, k) => [k + 1, o[0], o[1], o[2], textoFecha(o[3]), o[4]]),
    boletos,
  };
}

// Script que ejecuta la venta: compra cada orden del plan con el procedimiento comprar y después genera
// las transferencias y reventas (al azar con setseed) con transferir, revender y responder_movimiento
function scriptVenta(V, totalCuentas) {
  const M = V.movimientos;
  const parte = M.parte_transferencia + M.parte_reventa;
  return `DO $$
DECLARE
    r  record;
    o  integer;
    n  integer := 0;
BEGIN
    FOR r IN SELECT * FROM plan_venta ORDER BY plan_venta_id LOOP
        CALL comprar(r.cuenta_id, r.producto_id, r.cantidad, r.fecha_hora, r.metodo_pago, o);
        n := n + 1;
        IF n % 100000 = 0 THEN
            COMMIT;
            RAISE NOTICE 'Órdenes compradas: %', n;
        END IF;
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
           d.precio_unitario / (SELECT count(*) FROM lista_precio_partido lpp WHERE lpp.producto_id = d.producto_id) AS precio
    FROM elegido e
    JOIN boleto b ON b.boleto_id = e.boleto_id
    JOIN detalle_orden d ON d.detalle_orden_id = b.detalle_orden_id
    JOIN orden o ON o.orden_id = d.orden_id
    JOIN asiento a ON a.asiento_id = b.asiento_id
    JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
    JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id
    JOIN partido p ON p.partido_venta_id = pv.partido_venta_id
    WHERE NOT EXISTS (SELECT 1 FROM hospitalidad h WHERE h.producto_id = d.producto_id)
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
