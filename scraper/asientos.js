// Plan de bloques y asientos por estadio, a partir de fuentes/bloques.json (mapas de la FIFA)
// y fuentes/filas.json (filas por anillo, reglas y formato de fila).
// Lo usa scrapear.js para el seed de bloque_categoria y el script que genera los asientos.

// Rango "101..136", "T1-01..T1-38", "106S1..106S7", "LB-2A..LB-2B" o un nombre suelto
function expandir(r) {
  if (!r.includes('..')) return [r];
  const [a, b] = r.split('..');
  const ma = /^(.*?)(\d+)([A-Z]*)$/.exec(a), mb = /^(.*?)(\d+)([A-Z]*)$/.exec(b);
  if (ma && mb && ma[1] === mb[1] && ma[3] === mb[3]) {
    const ancho = ma[2].length > 1 && ma[2].startsWith('0') ? ma[2].length : 0;
    const out = [];
    for (let i = +ma[2]; i <= +mb[2]; i++) out.push(ma[1] + String(i).padStart(ancho, '0') + ma[3]);
    if (out.length) return out;
  }
  const la = /^(.*?)([A-Z])$/.exec(a), lb = /^(.*?)([A-Z])$/.exec(b);
  if (la && lb && la[1] === lb[1]) {
    const out = [];
    for (let c = la[2].charCodeAt(0); c <= lb[2].charCodeAt(0); c++) out.push(la[1] + String.fromCharCode(c));
    return out;
  }
  throw new Error('Rango de bloques inválido: ' + r);
}

// Categorías de hospitalidad. Los mapas no dicen qué suite es de cada una: el reparto es inventado (decisión del
// usuario, 02/12/2026), en partes casi iguales por orden de nombre y el mismo en todos los partidos del estadio
const HOSPITALIDAD = ['Pitchside Lounge', 'VIP', 'Trophy Lounge', 'Champions Club', 'FIFA Pavilion'];

const RANGO_CATEGORIA = ['Categoría 1', 'Categoría 2', 'Categoría 3', 'Categoría 4'];

// Anillo del bloque: el primer dígito de su número de tres cifras, salvo los patrones del estadio
function anilloDe(reglas, bloque) {
  for (const [patron, anillo] of reglas.anillo_por_patron || []) if (new RegExp(patron).test(bloque)) return anillo;
  const m = /(\d)\d\d/.exec(bloque);
  return m ? +m[1] : 1;
}

// Plan de un estadio: partes de bloque (nombre, categoría, filas desde/hasta) y sus asientos.
// La suma de asientos da exacto la capacidad FIFA.
function planEstadio(nombreEstadio, estadio, F, capacidad) {
  const reglas = F.estadios[nombreEstadio];
  if (!reglas) throw new Error('Sin filas en fuentes/filas.json: ' + nombreEstadio);
  const chico = b => (reglas.chicos || []).some(p => new RegExp(p).test(b));
  const cats = {};
  for (const [c, lista] of Object.entries(estadio.categorias))
    for (const b of lista.flatMap(expandir)) (cats[b] = cats[b] || []).push(c);
  const accesibles = new Set(estadio.accesibles.flatMap(expandir));
  const fraccion = estadio.accesible_fraccion || {};
  const suites = Object.values(estadio.hospitalidad).flatMap(v => { if (v === null) throw new Error(`${nombreEstadio}: suite pendiente`); return expandir(v); });

  const bloques = Object.keys(cats).map(b => {
    const anillo = anilloDe(reglas, b);
    const filas = chico(b) ? F.filas_bloque_chico
      : (/^C\d/.test(b) && reglas.club && reglas.club[anillo]) ? reglas.club[anillo]
      : reglas.anillo[anillo];
    if (!filas) throw new Error(`${nombreEstadio}: sin filas para el anillo ${anillo} (bloque ${b})`);
    return { b, filas, cats: cats[b].sort((x, y) => RANGO_CATEGORIA.indexOf(x) - RANGO_CATEGORIA.indexOf(y)) };
  });

  // reparto exacto de la capacidad: asientos base por fila y el sobrante de uno en uno
  const totalFilas = bloques.reduce((s, x) => s + x.filas, 0);
  const disponible = capacidad - suites.length * F.plazas_por_suite;
  const porFila = Math.floor(disponible / totalFilas);
  if (porFila < 4) throw new Error(`${nombreEstadio}: muy pocos asientos por fila`);
  const resto = disponible - porFila * totalFilas;
  bloques.forEach(x => { const ideal = resto * x.filas / totalFilas; x.extra = Math.floor(ideal); x.frac = ideal - x.extra; });
  let sobra = resto - bloques.reduce((s, x) => s + x.extra, 0);
  [...bloques].sort((a, b) => b.frac - a.frac || a.b.localeCompare(b.b)).forEach(x => { if (sobra > 0 && x.extra < x.filas) { x.extra++; sobra--; } });

  const partes = [];
  for (const x of bloques) {
    // filas mitad y mitad entre sus categorías, la más cara al frente
    const k = x.cats.length, base = Math.floor(x.filas / k);
    let desde = 1;
    x.cats.forEach((c, i) => {
      const n = base + (i < x.filas - base * k ? 1 : 0);
      partes.push({ b: x.b, categoria: c, desde, hasta: desde + n - 1, x });
      desde += n;
    });
    // delantera: las primeras filas del bloque, si la categoría del frente es 1, 2 o 3
    const frente = partes[partes.length - k];
    if (x.filas >= F.delantera.minimo_filas_bloque && RANGO_CATEGORIA.indexOf(frente.categoria) <= 2 && frente.hasta - frente.desde + 1 > F.delantera.filas) {
      partes.splice(partes.length - k, 0, { b: x.b, categoria: frente.categoria + ' Delantera', desde: frente.desde, hasta: frente.desde + F.delantera.filas - 1, x });
      frente.desde += F.delantera.filas;
    }
  }
  const salida = partes.map(p => {
    const x = p.x;
    let todoDesde = 0, ultima = false;
    if (fraccion[x.b]) todoDesde = x.filas - Math.round(x.filas * fraccion[x.b]) + 1;
    else if (accesibles.has(x.b)) { if (reglas.chicos_todo_accesible && chico(x.b)) todoDesde = 1; else ultima = true; }
    return { nombre: x.b, categoria: p.categoria, desde: p.desde, hasta: p.hasta, porFila, extraHasta: x.extra, filasBloque: x.filas, todoDesde, ultima };
  });
  suites.sort((a, b) => a.localeCompare(b, 'es', { numeric: true }));
  suites.forEach((s, i) =>
    salida.push({ nombre: s, categoria: HOSPITALIDAD[Math.floor(i * HOSPITALIDAD.length / suites.length)], desde: 1, hasta: 1, porFila: F.plazas_por_suite, extraHasta: 0, filasBloque: 1, todoDesde: 0, ultima: false }));

  const total = salida.reduce((s, p) => {
    let n = 0;
    for (let f = p.desde; f <= p.hasta; f++) n += p.porFila + (f <= p.extraHasta ? 1 : 0);
    return s + n;
  }, 0);
  if (total !== capacidad) throw new Error(`${nombreEstadio}: ${total} asientos contra ${capacidad} de capacidad FIFA`);
  return salida;
}

// Muestra de asientos (filas.json → muestra). Con todos: true van todos los asientos; si no, en cada partido solo los primeros bloques de cada categoría
// (en el orden del plan, que es el de bloque_categoria_id) y solo sus primeras filas. Devuelve las partes
// que llevan asientos, con la fila hasta recortada.
function muestraPlan(plan, M) {
  if (M.todos) return plan;
  const vistos = new Map();
  const out = [];
  for (const p of plan) {
    const k = (vistos.get(p.categoria) || 0) + 1;
    vistos.set(p.categoria, k);
    if (k <= M.bloques_por_categoria) out.push({ ...p, hasta: Math.min(p.hasta, p.desde + M.filas_por_bloque - 1) });
  }
  return out;
}

const asientosParte = p => {
  let n = 0;
  for (let f = p.desde; f <= p.hasta; f++) n += p.porFila + (f <= p.extraHasta ? 1 : 0);
  return n;
};

// Etiqueta SQL de la fila según el formato: 1, 2, 3... o A ... Z, AA, BB...
function etiquetaFila(formato) {
  if (formato === 'numerico') return 'f.f::varchar(5)';
  if (formato === 'letras') return 'CASE WHEN f.f <= 26 THEN chr(64 + f.f) ELSE repeat(chr(38 + f.f), 2) END';
  throw new Error('formato_fila desconocido: ' + formato);
}

// Ingreso (puerta) de cada bloque. Los mapas de la FIFA no marcan puertas: es un reparto inferido (no scrapeado).
// Los bloques de cada anillo se ordenan por nombre y se parten en cuatro tramos seguidos alrededor del estadio,
// Puerta A a Puerta D; las suites y palcos entran por el acceso de hospitalidad. Mismo ingreso en todos los partidos.
const PUERTAS = ['Puerta A', 'Puerta B', 'Puerta C', 'Puerta D'];
function ingresoPlan(nombreEstadio, plan, F) {
  const reglas = F.estadios[nombreEstadio];
  const ingreso = new Map(), anillos = new Map();
  for (const p of plan) {
    if (ingreso.has(p.nombre)) continue;
    if (HOSPITALIDAD.includes(p.categoria)) { ingreso.set(p.nombre, 'Hospitalidad'); continue; }
    ingreso.set(p.nombre, null);
    const a = anilloDe(reglas, p.nombre);
    (anillos.get(a) || anillos.set(a, []).get(a)).push(p.nombre);
  }
  for (const lista of anillos.values()) {
    lista.sort((x, y) => x.localeCompare(y, 'es', { numeric: true }));
    lista.forEach((b, i) => ingreso.set(b, PUERTAS[Math.floor(i * PUERTAS.length / lista.length)]));
  }
  return ingreso;
}

module.exports = { expandir, planEstadio, etiquetaFila, muestraPlan, asientosParte, ingresoPlan };
