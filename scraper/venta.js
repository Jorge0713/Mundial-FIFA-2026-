// Venta (fuentes/venta.json): los casos explícitos y el relleno por demanda hasta que cada partido y categoría llega a
// su meta (entre 80 % y 90 % de sus asientos). Arma las órdenes con las reglas de la venta (decisión del usuario,
// 07/12/2026): una orden es solo de boletos normales o solo de hospitalidad, los boletos de hospitalidad no tienen
// movimientos y no se maneja el límite de boletos por partido. Tipos: normales Individual, Boleto de estadio y Boleto
// de equipo; hospitalidad Single Match, Venue Series y Follow My Team. Los casos salen como pasos en orden de fecha
// (comprar, pagar, liberar_orden) que ejecuta genera_venta con los procedimientos de esquema/03_venta.sql; el relleno
// sale como órdenes, líneas y pagos que genera_venta_masiva carga en bloque. Lo usa scrapear.js.

function generador(semilla) {
  let a = semilla >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const DIA = 86400000, HORA = 3600000, MIN = 60000;
const VISA = 'Sorteo preferente de Visa', ANT = 'Sorteo anticipado', ALE = 'Sorteo aleatorio', ULT = 'Venta de última hora', HOSP = 'Hospitalidad';
const NIVELES = ['Pitchside Lounge', 'VIP', 'Trophy Lounge', 'Champions Club', 'FIFA Pavilion'];
const CORTA = { [VISA]: 'Visa', [ANT]: 'anticipado', [ALE]: 'aleatorio', [ULT]: 'última hora', [HOSP]: 'hospitalidad' };
const NOMBRE_TIPO = {
  individual: 'Individual', estadio: 'Boleto de estadio', equipo: 'Boleto de equipo',
  single: 'Single Match', venue: 'Venue Series', sigue: 'Follow My Team',
};
const textoFecha = ms => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');
const E = {
  ATL: 'Estadio Atlanta', BOS: 'Estadio Boston', DAL: 'Estadio Dallas', GDL: 'Estadio Guadalajara', HOU: 'Estadio Houston',
  KC: 'Estadio Kansas City', LA: 'Estadio Los Angeles', CDMX: 'Estadio Ciudad de México', MIA: 'Estadio Miami', MTY: 'Estadio Monterrey',
  NY: 'Estadio Nueva York/Nueva Jersey', PHI: 'Estadio Filadelfia', SF: 'Estadio de la Bahía de San Francisco', SEA: 'Estadio de Seattle',
  TOR: 'Estadio de Toronto', VAN: 'Estadio BC Place Vancouver',
};

const lit = v => (v === null || v === undefined ? 'NULL'
  : typeof v === 'number' ? String(v) : `'${String(v).replace(/'/g, "''")}'`);
const valores = filas => filas.map(f => `    (${f.map(lit).join(', ')})`).join(',\n') + ';';

// partidos: [{ num, inicio (ms, hora local escrita como UTC), ronda, estadio, local, visitante, asientos: Map categoría -> asientos }]
function generarOrdenes(V, partidos, fases, cuentas, anfitriones, metodos) {
  const azar = generador(V.semilla);
  const porNum = new Map(partidos.map(p => [p.num, p]));
  const faseDe = new Map(fases.map(f => [f.nombre, f]));

  // Partidos de cada paquete, con las mismas reglas que precios.js
  const grupos = partidos.filter(p => p.ronda === 'Fase de grupos');
  const juega = (p, nombre) => [p.local, p.visitante].some(e => e && e.nombre === nombre);
  const deSeleccion = nombre => {
    const l = grupos.filter(p => juega(p, nombre)).map(p => p.num);
    if (l.length !== 3) throw new Error(`${nombre}: ${l.length} partidos de grupos`);
    return l;
  };
  const debuts = new Set(anfitriones.map(c => grupos.find(p => [p.local, p.visitante].some(e => e && e.codigo === c)).num));
  const final = partidos.find(p => p.ronda === 'Final').num;
  const abonoEstadio = estadio => {
    const l = grupos.filter(p => p.estadio === estadio && !debuts.has(p.num)).map(p => p.num);
    const elim = partidos.find(p => p.estadio === estadio && p.ronda !== 'Fase de grupos');
    if (elim) l.push(elim.num);
    return l;
  };
  const serieSede = estadio => partidos.filter(p => p.estadio === estadio).map(p => p.num);
  const sigueSeleccion = nombre => {
    const r32 = partidos.find(p => p.ronda === 'Dieciseisavos de final' && juega(p, nombre));
    return r32 ? [...deSeleccion(nombre), r32.num] : deSeleccion(nombre);
  };
  const semis = partidos.filter(p => p.ronda === 'Semifinales').map(p => p.num);
  const en = (clave, k, ronda = 'Fase de grupos') => {
    const l = partidos.filter(p => p.estadio === E[clave] && p.ronda === ronda).map(p => p.num);
    if (k >= l.length) throw new Error(`${E[clave]} no tiene ${k + 1} partidos de ${ronda}`);
    return l[k];
  };
  const deRonda = (ronda, k) => partidos.filter(p => p.ronda === ronda)[k].num;

  // Líneas: tipo del catálogo (catalogos.json), clave corta del tipo para el texto, partidos,
  // categoría, fase y cantidad de personas
  const linea = (tipo, real, clave, lista, categoria, fase, cantidad) => ({ tipo, real, clave, partidos: lista, categoria, fase, cantidad, hosp: fase === HOSP });
  const ind = (num, categoria, fase, cantidad) => linea('individual', 'individual', `M${num}`, [num], categoria, fase, cantidad);
  const equipo = (sel, categoria, fase, cantidad) => linea('equipo', 'equipo', sel, deSeleccion(sel), categoria, fase, cantidad);
  const estadio = (clave, categoria, fase, cantidad) => linea('estadio', 'estadio', E[clave], abonoEstadio(E[clave]), categoria, fase, cantidad);
  const single = (num, nivel, cantidad) => linea('single match', 'single', `M${num}`, [num], nivel, HOSP, cantidad);
  const venue = (clave, nivel, cantidad) => linea('venue series', 'venue', E[clave], serieSede(E[clave]), nivel, HOSP, cantidad);
  const sigue = (sel, nivel, cantidad) => linea('follow my team', 'sigue', sel, sigueSeleccion(sel), nivel, HOSP, cantidad);
  const boletosDe = lineas => lineas.reduce((s, l) => s + l.cantidad * l.partidos.length, 0);
  const unLado = lineas => new Set(lineas.map(l => l.hosp)).size === 1;

  // Ventana de fechas: dentro de la fase de cada línea (hasta 1 hora antes de su cierre, para que los pagos también
  // caigan dentro de la fase) y antes del primer partido (1 hora antes; la hospitalidad 1 día)
  const ventana = lineas => {
    let desde = -Infinity, hasta = Infinity;
    for (const l of lineas) {
      const primero = Math.min(...l.partidos.map(n => porNum.get(n).inicio));
      const f = faseDe.get(l.fase);
      if (!f) throw new Error('Fase desconocida: ' + l.fase);
      desde = Math.max(desde, Date.parse(f.fecha_inicio + 'T00:00:00Z'));
      hasta = Math.min(hasta, Date.parse(f.fecha_fin + 'T23:59:59Z') - HORA, primero - (l.hosp ? DIA : HORA));
    }
    return [desde, hasta];
  };

  // Demanda de cada partido (0 a 1): peso de la ronda (la inauguración tiene el suyo) y popularidad de sus dos
  // selecciones, más un extra si juega un anfitrión. Meta de cada categoría del partido: meta_min + meta_rango × demanda,
  // con un poco de ruido, siempre arriba del 80 % y abajo del 90 % de sus asientos (decisión del usuario, 07/12/2026)
  const D = V.demanda;
  const pop = e => {
    if (!e) return 0;
    if (D.popularidad[e.nombre] === undefined) throw new Error('venta.json: falta la popularidad de ' + e.nombre);
    return D.popularidad[e.nombre];
  };
  const demanda = new Map(partidos.map(p => {
    const ronda = p.num === 1 ? D.inauguracion : D.ronda[p.ronda];
    if (ronda === undefined) throw new Error('venta.json: falta el peso de la ronda ' + p.ronda);
    const anfitrion = [p.local, p.visitante].some(e => e && anfitriones.includes(e.codigo)) ? D.anfitrion : 0;
    return [p.num, Math.min(1, Math.max(0, 0.5 * ronda + 0.5 * (pop(p.local) + pop(p.visitante)) / 2 + anfitrion))];
  }));
  const azarMeta = generador(V.semilla + 2);
  const meta = new Map(), libres = new Map(), muerta = new Map();
  for (const p of partidos) {
    const base = D.meta_min + D.meta_rango * demanda.get(p.num);
    for (const [c, n] of p.asientos) {
      const o = Math.min(D.limite[1], Math.max(D.limite[0], base + (azarMeta() * 2 - 1) * D.ruido));
      const m = Math.min(Math.ceil(n * 0.9) - 1, Math.max(Math.floor(n * 0.8) + 1, Math.floor(n * o)));
      if (m <= n * 0.8 || m >= n * 0.9) throw new Error(`M${p.num} ${c}: ${n} asientos no dejan vender entre 80 y 90 %`);
      const k = `${p.num}|${c}`;
      meta.set(k, m); libres.set(k, m); muerta.set(k, n - m);
    }
  }
  // libres: lo que falta vender para llegar a la meta; muerta: el margen libre, que usan las órdenes que expiran o se
  // cancelan (sus asientos vuelven a quedar disponibles)
  const llave = (l, n) => `${n}|${l.categoria}`;
  const cabe = (lineas, mapa = libres) => {
    const pide = new Map();
    for (const l of lineas) for (const n of l.partidos) pide.set(llave(l, n), (pide.get(llave(l, n)) || 0) + l.cantidad);
    return [...pide].every(([k, c]) => (mapa.get(k) ?? 0) >= c);
  };
  const aparta = (lineas, mapa = libres) => { for (const l of lineas) for (const n of l.partidos) mapa.set(llave(l, n), mapa.get(llave(l, n)) - l.cantidad); };
  const muere = pagos => ['expirada', 'cancelada'].includes(pagos[pagos.length - 1]);

  // Cuentas mayores de edad en la fecha; los casos usan cuentas distintas salvo las que se repiten a propósito
  const nacimiento = new Map(cuentas.map(c => [c[0], c[4]]));
  const paisDe = new Map(cuentas.map(c => [c[0], c[9]]));
  const mayorEn = (id, ms) => { const d = new Date(nacimiento.get(id) + 'T00:00:00Z'); d.setUTCFullYear(d.getUTCFullYear() + 18); return d.getTime() <= ms; };
  const usadas = new Set();
  const cuentaNueva = ms => {
    for (let i = 0; i < 10000; i++) {
      const id = cuentas[Math.floor(azar() * cuentas.length)][0];
      if (!usadas.has(id) && mayorEn(id, ms)) { usadas.add(id); return id; }
    }
    throw new Error('No encontré una cuenta libre mayor de edad');
  };
  // Boleto de equipo (centro de ayuda de boletos de la FIFA): solo el de una selección por cuenta, y antes del sorteo
  // final (preventa Visa y sorteo anticipado, las fases del Boleto de equipo) no se combina con Boleto de estadio ni
  // con individuales de fase de grupos. Cada cuenta guarda su selección y su lado ('equipo' o 'grupos') en esas fases
  const equipoDe = new Map(), ladoDe = new Map();
  const ANTES_SORTEO = [VISA, ANT];
  const ladoLinea = l => !ANTES_SORTEO.includes(l.fase) ? null : l.tipo === 'equipo' ? 'equipo'
    : l.tipo === 'estadio' || (l.tipo === 'individual' && porNum.get(l.partidos[0]).ronda === 'Fase de grupos') ? 'grupos' : null;
  const ladoOrden = lineas => { const s = new Set(lineas.map(ladoLinea).filter(Boolean)); return s.size > 1 ? 'choque' : [...s][0]; };
  // Un partido por día (centro de ayuda de boletos de la FIFA: «one match per day»; decisión del usuario, 11/12/2026):
  // una cuenta no tiene boletos normales de dos partidos distintos el mismo día. La hospitalidad no cuenta. Cada cuenta
  // guarda día → partido de todas sus órdenes, también las que expiran o se cancelan
  const diaDe = n => new Date(porNum.get(n).inicio).toISOString().slice(0, 10);
  const diasDe = new Map();
  const diasOrden = lineas => {
    const m = new Map();
    for (const l of lineas) if (!l.hosp) for (const n of l.partidos) { const d = diaDe(n); if (m.has(d) && m.get(d) !== n) return null; m.set(d, n); }
    return m;
  };
  const diasLibres = (id, dias) => { const t = diasDe.get(id); if (!t || !dias) return true; for (const [d, n] of dias) if (t.has(d) && t.get(d) !== n) return false; return true; };
  const anotaDias = (id, dias) => { if (!dias || !dias.size) return; const t = diasDe.get(id) || diasDe.set(id, new Map()).get(id); for (const [d, n] of dias) t.set(d, n); };
  const libre = (id, eq, lado, dias) => (!eq || !equipoDe.has(id) || equipoDe.get(id) === eq) && (!lado || !ladoDe.has(id) || ladoDe.get(id) === lado) && diasLibres(id, dias);
  const cuentaCualquiera = (ms, eq, lado, dias) => {
    for (;;) { const id = cuentas[Math.floor(azar() * cuentas.length)][0]; if (mayorEn(id, ms) && libre(id, eq, lado, dias)) { usadas.add(id); return id; } }
  };
  const fechaEn = lineas => {
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta) throw new Error('Sin fechas posibles para ' + JSON.stringify(lineas.map(l => l.clave)));
    return Math.floor((desde + (0.15 + 0.7 * azar()) * (hasta - desde)) / 1000) * 1000;
  };

  // Casos explícitos: id, grupo, descripción, líneas, pagos, cuenta compartida y, si se da, fecha relativa a otro caso
  const C1 = 'Categoría 1', C2 = 'Categoría 2', C3 = 'Categoría 3', C4 = 'Categoría 4';
  const R32 = 'Dieciseisavos de final', R16 = 'Octavos de final';
  const mx = deSeleccion('México');
  const c = (id, grupo, desc, lineas, pagos = ['aprobada'], compartida = null, despues = null) => ({ id, grupo, desc, lineas, pagos, compartida, despues });
  const casos = [
    c('inauguracion', 'Individual', 'Inauguración, 2 boletos Cat 1 en la preventa Visa', [ind(1, C1, VISA, 2)]),
    c('mexico', 'Varios partidos y sedes', 'Ejemplo del profe: los 3 partidos de México (Ciudad de México y Guadalajara) con 2, 2 y 3 boletos',
      [ind(mx[0], C2, ANT, 2), ind(mx[1], C2, ANT, 2), ind(mx[2], C1, ANT, 3)]),
    c('costa_oeste', 'Varios partidos y sedes', 'Tres sedes de la costa oeste (Los Ángeles, San Francisco y Seattle), 2 boletos Cat 3 en cada una',
      [ind(en('LA', 1), C3, ALE, 2), ind(en('SF', 0), C3, ALE, 2), ind(en('SEA', 2), C3, ALE, 2)]),
    c('canada', 'Varios partidos y sedes', 'Las dos sedes de Canadá: 1 boleto Cat 2 en Toronto y 3 Cat 4 en Vancouver',
      [ind(en('TOR', 1), C2, ALE, 1), ind(en('VAN', 2), C4, ALE, 3)]),
    c('cuatro_sedes', 'Varios partidos y sedes', 'Boston, Filadelfia, Nueva York y Miami, una categoría distinta en cada una',
      [ind(en('BOS', 0), C1, ULT, 1), ind(en('PHI', 1), C2, ULT, 2), ind(en('NY', 2), C3, ULT, 1), ind(en('MIA', 3), C4, ULT, 2)]),
    c('texas', 'Varios partidos y sedes', 'El mismo partido de Houston en dos categorías y otro partido en Dallas',
      [ind(en('HOU', 0), C1, ALE, 2), ind(en('HOU', 0), C3, ALE, 2), ind(en('DAL', 1), C2, ALE, 2)]),
    c('eliminatorias', 'Varios partidos y sedes', 'Dieciseisavos en Monterrey y octavos en Atlanta, 2 boletos Cat 2 en cada uno',
      [ind(en('MTY', 0, R32), C2, ULT, 2), ind(en('ATL', 0, R16), C2, ULT, 2)]),
    c('final', 'Individual', 'La final, 2 boletos Cat 1 en última hora', [ind(final, C1, ULT, 2)]),
    c('semis_final', 'Varios partidos y sedes', 'Una semifinal y la final, 1 boleto Cat 3 en cada una', [ind(semis[0], C3, ULT, 1), ind(final, C3, ULT, 1)]),
    c('kansas', 'Individual', '4 boletos Cat 4 de un partido en Kansas City', [ind(en('KC', 2), C4, ALE, 4)]),
    c('delantera', 'Individual', '2 boletos Cat 1 Delantera en Guadalajara', [ind(en('GDL', 3), 'Categoría 1 Delantera', ANT, 2)]),
    c('argentina', 'Paquetes', 'Boleto de equipo Argentina Cat 3, 2 personas (tres partidos en sedes distintas)', [equipo('Argentina', C3, ANT, 2)]),
    c('eeuu', 'Paquetes', 'Boleto de equipo Estados Unidos Cat 1, 1 persona, preventa Visa', [equipo('EE. UU.', C1, VISA, 1)]),
    c('toronto', 'Paquetes', 'Boleto de estadio Toronto Cat 2, 1 persona', [estadio('TOR', C2, ANT, 1)]),
    c('cdmx', 'Paquetes', 'Boleto de estadio Ciudad de México Cat 1, 1 persona, preventa Visa', [estadio('CDMX', C1, VISA, 1)]),
    c('francia', 'Paquetes', 'Boleto de equipo Francia en dos categorías: 1 persona Cat 1 y 1 persona Cat 2 (la FIFA solo vende el de una selección)', [equipo('Francia', C1, ANT, 1), equipo('Francia', C2, ANT, 1)]),
    c('japon', 'Paquetes', 'Boleto de equipo Japón y un boleto individual de dieciseisavos', [equipo('Japón', C2, ANT, 1), ind(deRonda(R32, 5), C3, ANT, 1)]),
    c('estadio_individual', 'Paquetes', 'Boleto de estadio Seattle y dos boletos individuales en Houston', [estadio('SEA', C3, ANT, 1), ind(en('HOU', 2), C2, ANT, 2)]),
    c('pitchside', 'Hospitalidad', 'Single Match Pitchside Lounge en Miami, 2 personas', [single(en('MIA', 0), 'Pitchside Lounge', 2)]),
    c('venue_ny', 'Hospitalidad', 'Venue Series Nueva York/Nueva Jersey con la final, FIFA Pavilion, 1 persona', [venue('NY', 'FIFA Pavilion', 1)]),
    c('dos_single', 'Hospitalidad', 'Dos Single Match en una orden: Los Ángeles y San Francisco, VIP, 1 persona', [single(en('LA', 0), 'VIP', 1), single(en('SF', 1), 'VIP', 1)]),
    c('sigue_brasil', 'Hospitalidad', 'Follow My Team Brasil, VIP, 1 persona', [sigue('Brasil', 'VIP', 1)]),
    c('venue_kc', 'Hospitalidad', 'Venue Series Kansas City, Champions Club, 1 persona', [venue('KC', 'Champions Club', 1)]),
    c('single_venue', 'Hospitalidad', 'Single Match en Atlanta y Venue Series Toronto, Trophy Lounge, 1 persona', [single(en('ATL', 1), 'Trophy Lounge', 1), venue('TOR', 'Trophy Lounge', 1)]),
    c('partido_hosp', 'Misma cuenta, varias órdenes', 'Cuenta C, 1.ª orden: hospitalidad VIP en Filadelfia, 2 personas', [single(en('PHI', 0), 'VIP', 2)], ['aprobada'], 'C'),
    c('partido_normal', 'Misma cuenta, varias órdenes', 'Cuenta C, 2.ª orden: el mismo partido con 2 boletos Cat 1 (hospitalidad y boletos normales van en órdenes separadas)',
      [ind(en('PHI', 0), C1, ULT, 2)], ['aprobada'], 'C'),
    c('rechazo_aprobado', 'Pagos', 'Tarjeta rechazada y aprobada con otra: Atlanta y Houston, 2 boletos Cat 2 en cada uno',
      [ind(en('ATL', 2), C2, ALE, 2), ind(en('HOU', 1), C2, ALE, 2)], ['rechazada', 'aprobada']),
    c('dos_rechazos', 'Pagos', 'Dos pagos rechazados y el tercero aprobado: 3 boletos Cat 3 en Seattle', [ind(en('SEA', 0), C3, ULT, 3)], ['rechazada', 'rechazada', 'aprobada']),
    c('expirada', 'Pagos', 'Orden sin pagar que expira: sus asientos vuelven a estar disponibles', [ind(en('BOS', 1), C1, ALE, 2)], ['expirada'], 'B'),
    c('expirada_rechazo', 'Pagos', 'Pago rechazado y la orden expira: boleto de equipo Colombia', [equipo('Colombia', C3, ANT, 1)], ['rechazada', 'expirada']),
    c('cancelada', 'Pagos', 'Orden cancelada por el comprador antes de pagar', [ind(en('VAN', 0), C2, ULT, 4)], ['cancelada']),
    c('hosp_cancelada', 'Pagos', 'Hospitalidad cancelada antes de pagar: Single Match en Monterrey', [single(en('MTY', 1), 'VIP', 2)], ['cancelada']),
    c('recompra', 'Pagos', 'La cuenta de la orden expirada compra el mismo partido una hora después y le tocan los asientos liberados',
      [ind(en('BOS', 1), C1, ALE, 2)], ['aprobada'], 'B', ['expirada', HORA]),
    c('cuenta_a1', 'Misma cuenta, varias órdenes', 'Cuenta A, 1.ª orden: preventa Visa en Dallas', [ind(en('DAL', 0), C2, VISA, 2)], ['aprobada'], 'A'),
    c('cuenta_a2', 'Misma cuenta, varias órdenes', 'Cuenta A, 2.ª orden: sorteo aleatorio en Monterrey', [ind(en('MTY', 1), C3, ALE, 2)], ['aprobada'], 'A'),
    c('cuenta_a3', 'Misma cuenta, varias órdenes', 'Cuenta A, 3.ª orden: última hora en Los Ángeles', [ind(en('LA', 2), C1, ULT, 1)], ['aprobada'], 'A'),
  ];

  const ordenes = [];
  const compartidas = new Map();
  for (const caso of casos) {
    if (!unLado(caso.lineas)) throw new Error('El caso mezcla hospitalidad y boletos normales: ' + caso.desc);
    if (boletosDe(caso.lineas) > V.relleno.max_asientos_orden) throw new Error('El caso pasa de ' + V.relleno.max_asientos_orden + ' asientos: ' + caso.desc);
    const mapa = muere(caso.pagos) ? muerta : libres;
    if (!cabe(caso.lineas, mapa)) throw new Error('No caben los asientos del caso: ' + caso.desc);
    aparta(caso.lineas, mapa);
    let ms;
    if (caso.despues) {
      const base = ordenes.find(o => o.id === caso.despues[0]);
      ms = base.ms + caso.despues[1];
      const [desde, hasta] = ventana(caso.lineas);
      if (ms < desde || ms > hasta) throw new Error('Fecha relativa fuera de la ventana: ' + caso.desc);
    } else ms = fechaEn(caso.lineas);
    let cuenta;
    if (caso.compartida) {
      if (!compartidas.has(caso.compartida)) {
        const fechas = casos.filter(x => x.compartida === caso.compartida && !x.despues).map(x => ventana(x.lineas)[0]);
        compartidas.set(caso.compartida, cuentaNueva(Math.min(...fechas)));
      }
      cuenta = compartidas.get(caso.compartida);
    } else cuenta = cuentaNueva(ms);
    ordenes.push({ ...caso, caso: casos.indexOf(caso) + 1, cuenta, ms });
  }
  for (const o of ordenes) {
    const lado = ladoOrden(o.lineas);
    if (lado === 'choque') throw new Error('Boleto de equipo con Boleto de estadio o individuales de grupos antes del sorteo final: ' + o.desc);
    for (const l of o.lineas)
      if (l.tipo === 'equipo') {
        if (!libre(o.cuenta, l.clave)) throw new Error('Cuenta con Boleto de equipo de dos selecciones: ' + o.desc);
        equipoDe.set(o.cuenta, l.clave);
      }
    if (lado) {
      if (!libre(o.cuenta, null, lado)) throw new Error('Cuenta con Boleto de equipo y boletos de grupos antes del sorteo final: ' + o.desc);
      ladoDe.set(o.cuenta, lado);
    }
    const dias = diasOrden(o.lineas);
    if (!dias) throw new Error('El caso tiene dos partidos el mismo día: ' + o.desc);
    if (!diasLibres(o.cuenta, dias)) throw new Error('La cuenta del caso ya tiene otro partido ese día: ' + o.desc);
    anotaDias(o.cuenta, dias);
  }
  for (const id of compartidas.values()) {
    const suyas = ordenes.filter(o => o.cuenta === id).sort((a, b) => casos.findIndex(x => x.id === a.id) - casos.findIndex(x => x.id === b.id));
    suyas.forEach((o, i) => { if (i > 0 && o.ms <= suyas[i - 1].ms) throw new Error('Fechas de la cuenta compartida fuera de orden'); });
  }

  // Relleno por demanda (semilla fija). Primero los paquetes por cuota de boletos (V.cuotas): Venue Series de Nueva
  // York/Nueva Jersey hasta llenar la hospitalidad de la final (la final no se vende como Single Match), las demás Venue
  // Series, Follow My Team, Boleto de equipo y Boleto de estadio, con más peso a las sedes y selecciones con más demanda.
  // Algunos paquetes se combinan con boletos Individual o con un Single Match. Luego Single Match e Individual hasta
  // la meta de cada partido y categoría, escogiendo el partido según lo que le falta. Cada orden la compra un aficionado
  // de una de sus selecciones, un residente del país de la sede, alguien de otro país con selección o de uno sin ella.
  const R = V.relleno;
  const pesos = obj => { const e = Object.entries(obj).filter(([k]) => !k.startsWith('_')); let x = azar(); for (const [k, w] of e) if ((x -= w) < 0) return k; return e[e.length - 1][0]; };
  const elige = lista => lista[Math.floor(azar() * lista.length)];
  const eligePeso = lista => { const t = lista.reduce((a, [, w]) => a + w, 0); let x = azar() * t; for (const [v, w] of lista) if ((x -= w) < 0) return v; return lista[lista.length - 1][0]; };
  const cantidad = max => 1 + Math.floor(azar() * max);
  const CATS_PAQUETE = [C1, C2, C3], FASES_PAQUETE = [VISA, ANT];
  const selecciones = [...new Map(grupos.flatMap(p => [p.local, p.visitante]).filter(Boolean).map(e => [e.nombre, e])).values()];
  const noAnfitrionas = selecciones.filter(e => !anfitriones.includes(e.codigo));
  const ny = partidos.filter(p => p.estadio === E.NY).map(p => p.num);

  // Compradores: índices de cuentas por afición, por país y de países sin selección. La afición del partido se elige
  // con más peso para la selección más popular, y las otras aficiones con peso de popularidad al cuadrado
  const nombresSel = new Set(selecciones.map(e => e.nombre));
  const selDePais = pais => V.compradores.seleccion_de_pais[pais] || pais;
  const fans = new Map(), residentes = new Map(), sinSel = [];
  for (const c of cuentas) {
    (fans.get(c[10]) || fans.set(c[10], []).get(c[10])).push(c[0]);
    (residentes.get(c[9]) || residentes.set(c[9], []).get(c[9])).push(c[0]);
    if (!nombresSel.has(selDePais(c[9]))) sinSel.push(c[0]);
  }
  const otrasPeso = selecciones.map(e => [e.nombre, pop(e) ** 2]);
  const comprador = (p, ms, equipo, eq, lado, dias) => {
    const g = pesos(V.compradores.reparto);
    const juegan = [p.local, p.visitante].filter(Boolean);
    const lista = g === 'aficion' ? fans.get(equipo || (juegan.length ? eligePeso(juegan.map(e => [e.nombre, pop(e) + 0.05])) : eligePeso(otrasPeso)))
      : g === 'sede' ? residentes.get(V.compradores.pais_sede[p.paisSede] || p.paisSede)
      : g === 'otras' ? fans.get(eligePeso(otrasPeso)) : sinSel;
    if (lista && lista.length)
      for (let i = 0; i < 50; i++) { const id = lista[Math.floor(azar() * lista.length)]; if (mayorEn(id, ms) && libre(id, eq, lado, dias)) return id; }
    return cuentaCualquiera(ms, eq, lado, dias);
  };

  // Una orden de relleno: si expira o se cancela toma asientos del margen libre; si no caben, no se hace
  // Algunas órdenes que expiran o se cancelan tuvieron antes un pago rechazado (generador aparte para no mover el resto)
  const azarRechazo = generador(V.semilla + 5);
  const cierre = () => { const x = azar(); return x < R.expirada ? 'expirada' : x < R.expirada + R.cancelada ? 'cancelada' : null; };
  const vendidos = { individual: 0, estadio: 0, equipo: 0, 'single match': 0, 'venue series': 0, 'follow my team': 0 };
  // Tope de asientos por orden (decisión del usuario, 10/12/2026): si se pasa, se quitan los últimos renglones y, si
  // el paquete solo ya se pasa, se le bajan las personas
  const ajusta = lineas => {
    while (boletosDe(lineas) > R.max_asientos_orden && lineas.length > 1) lineas.pop();
    const l = lineas[0];
    if (boletosDe(lineas) > R.max_asientos_orden) l.cantidad = Math.floor(R.max_asientos_orden / l.partidos.length);
    return l.cantidad > 0;
  };
  const intenta = (lineas, ref, equipo) => {
    if (!ajusta(lineas)) return 0;
    if (ladoOrden(lineas) === 'choque') return 0;
    const dias = diasOrden(lineas);
    if (!dias) return 0;
    if (new Set(lineas.map(l => l.partidos.map(n => n + '|' + l.categoria)).flat()).size < lineas.reduce((a, l) => a + l.partidos.length, 0)) return 0;
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta) return 0;
    let fin = cierre();
    if (fin && !cabe(lineas, muerta)) fin = null;
    const mapa = fin ? muerta : libres;
    if (!cabe(lineas, mapa)) return 0;
    aparta(lineas, mapa);
    const ms = Math.floor((desde + azar() * (hasta - desde)) / 1000) * 1000;
    const pagos = fin ? (azarRechazo() < R.rechazo_sin_pago ? ['rechazada', fin] : [fin]) : azar() < R.rechazo ? ['rechazada', 'aprobada'] : ['aprobada'];
    const eq = (lineas.find(l => l.tipo === 'equipo') || {}).clave, lado = ladoOrden(lineas);
    const cuenta = comprador(porNum.get(ref), ms, equipo, eq, lado, dias);
    anotaDias(cuenta, dias);
    if (eq) equipoDe.set(cuenta, eq);
    if (lado) ladoDe.set(cuenta, lado);
    ordenes.push({ id: null, caso: null, grupo: 'Relleno', desc: null, lineas, cuenta, ms, pagos });
    if (fin) return 0;
    for (const l of lineas) vendidos[l.tipo] += l.cantidad * l.partidos.length;
    return boletosDe(lineas);
  };

  // Escoge un partido y categoría según lo que le falta para su meta (pesos recalculados cada 256 escogidas)
  const escogedor = filtro => {
    const claves = [...libres.keys()].filter(filtro);
    let acum = [], total = 0, usos = 0;
    const rehace = () => { acum = []; total = 0; for (const k of claves) { total += Math.max(0, libres.get(k)); acum.push(total); } usos = 0; };
    rehace();
    return () => {
      if (++usos > 256) rehace();
      if (total <= 0) { rehace(); if (total <= 0) return null; }
      const x = azar() * total;
      let a = 0, b = acum.length - 1;
      while (a < b) { const m = (a + b) >> 1; if (acum[m] > x) b = m; else a = m + 1; }
      const k = claves[a];
      if (libres.get(k) <= 0) { rehace(); return total > 0 ? claves[acum.findIndex(v => v > azar() * total)] : null; }
      return k;
    };
  };
  const esHosp = k => NIVELES.includes(k.slice(k.indexOf('|') + 1));
  const normal = escogedor(k => !esHosp(k));
  const hospSuelta = escogedor(k => esHosp(k) && Number(k.split('|')[0]) !== final);
  const lineaDe = (k, fase, max, hacer) => {
    const [n, cat] = [Number(k.split('|')[0]), k.slice(k.indexOf('|') + 1)];
    return hacer(n, cat, fase, Math.max(1, Math.min(cantidad(max), libres.get(k))));
  };
  const normalElim = escogedor(k => !esHosp(k) && porNum.get(Number(k.split('|')[0])).ronda !== 'Fase de grupos');
  const combina = (lineas, fase, soloElim) => {
    if (azar() < R.combinadas.paquete_individual)
      for (let i = 0, n = cantidad(2); i < n; i++) { const k = (soloElim ? normalElim : normal)(); if (k) lineas.push(lineaDe(k, fase, R.max_boletos, ind)); }
    return lineas;
  };
  const cuota = (tipo, arma) => {
    let fallas = 0;
    while (vendidos[tipo] < V.cuotas[tipo] && fallas < 100000) { if (arma() > 0) fallas = 0; else fallas++; }
  };
  const minLibre = (nums, cat) => Math.min(...nums.map(n => libres.get(`${n}|${cat}`) ?? 0));

  // Venue Series NY/NJ: llena la hospitalidad de la final hasta lo que permita el partido de NY con menos lugar
  for (const nivel of NIVELES) {
    let falla = 0;
    while (minLibre(ny, nivel) > 0 && falla < 2000) {
      const k = Math.min(cantidad(R.max_hospitalidad), minLibre(ny, nivel));
      if (intenta([venue('NY', nivel, k)], final) === 0) falla++;
    }
  }
  const pesoSede = clave => serieSede(E[clave]).reduce((a, n) => a + demanda.get(n), 0) / serieSede(E[clave]).length;
  const otrasSedes = Object.keys(E).filter(c => c !== 'NY');
  cuota('venue series', () => {
    const clave = eligePeso(otrasSedes.map(c => [c, pesoSede(c)])), nivel = elige(NIVELES), nums = serieSede(E[clave]);
    if (nums.some(n => (libres.get(`${n}|${nivel}`) ?? 0) < (meta.get(`${n}|${nivel}`) ?? 0) * (1 - R.combinadas.venue_max))) return 0;
    const lineas = [venue(clave, nivel, cantidad(R.max_hospitalidad))];
    if (azar() < R.combinadas.venue_single) { const k = hospSuelta(); if (k && !nums.includes(Number(k.split('|')[0]))) lineas.push(lineaDe(k, HOSP, R.max_hospitalidad, (n, c, f, q) => single(n, c, q))); }
    return intenta(lineas, nums[0]);
  });
  cuota('follow my team', () => {
    const e = eligePeso(noAnfitrionas.map(x => [x, pop(x)]));
    return intenta([sigue(e.nombre, elige(NIVELES), cantidad(R.max_hospitalidad))], deSeleccion(e.nombre)[0], e.nombre);
  });
  cuota('equipo', () => {
    const e = eligePeso(selecciones.map(x => [x, pop(x)])), fase = elige(FASES_PAQUETE);
    return intenta(combina([equipo(e.nombre, elige(CATS_PAQUETE), fase, cantidad(R.max_boletos))], fase, true), deSeleccion(e.nombre)[0], e.nombre);
  });
  const pesoEstadio = clave => abonoEstadio(E[clave]).reduce((a, n) => a + demanda.get(n), 0) / abonoEstadio(E[clave]).length;
  cuota('estadio', () => {
    const clave = eligePeso(Object.keys(E).map(c => [c, pesoEstadio(c)])), fase = elige(FASES_PAQUETE);
    return intenta(combina([estadio(clave, elige(CATS_PAQUETE), fase, cantidad(R.max_boletos))], fase), abonoEstadio(E[clave])[0]);
  });

  // Single Match y luego Individual hasta la meta de cada partido y categoría
  for (;;) {
    const lineas = [];
    for (let i = 0, n = azar() < R.single_dos ? 2 : 1; i < n; i++) { const k = hospSuelta(); if (k) lineas.push(lineaDe(k, HOSP, R.max_hospitalidad, (num, c, f, q) => single(num, c, q))); }
    if (!lineas.length) break;
    intenta(lineas, lineas[0].partidos[0]);
  }
  for (;;) {
    const fase = pesos(R.fases), lineas = [];
    for (let i = 0, n = Number(pesos(R.lineas)); i < n; i++) { const k = normal(); if (k) lineas.push(lineaDe(k, fase, R.max_boletos, ind)); }
    if (!lineas.length) break;
    intenta(lineas, lineas[0].partidos[0]);
  }
  const pendientes = [...libres].filter(([k, v]) => v > 0 && !(esHosp(k) && Number(k.split('|')[0]) === final));
  if (pendientes.length) throw new Error(`Quedaron ${pendientes.length} partidos y categorías sin llegar a su meta: ${pendientes.slice(0, 5).map(x => x.join('=')).join(', ')}`);
  const total = ordenes.filter(o => o.pagos[o.pagos.length - 1] === 'aprobada').reduce((t, o) => t + boletosDe(o.lineas), 0);
  const ocupacion = new Map();
  for (const p of partidos) {
    let n = 0, v = 0;
    for (const [c, asientos] of p.asientos) { n += asientos; v += meta.get(`${p.num}|${c}`) - libres.get(`${p.num}|${c}`); }
    ocupacion.set(p.num, { vendidos: v, asientos: n });
  }

  // Número de orden = orden de llegada (fecha); los casos explícitos y el relleno se numeran aparte (el relleno se
  // carga en bloque después de los casos y su orden_id sigue al último de ellos)
  ordenes.sort((a, b) => a.ms - b.ms || a.cuenta - b.cuenta);
  let nc = 0, nr = 0;
  for (const o of ordenes) { o.orden = o.caso ? ++nc : ++nr; o.fecha = textoFecha(o.ms); o.hosp = o.lineas[0].hosp; }

  // Pasos de pago: cada intento es una transacción con un método de los bancos del país de la cuenta (en la preventa
  // Visa solo Visa) y número de operación de 12 dígitos sin repetir; un rechazo se reintenta con otra tarjeta. La orden
  // expira 20 minutos después de su último paso y el comprador la cancela de 3 a 7 minutos después.
  const azarOp = generador(V.semilla + 1), operaciones = new Set();
  const cachePago = new Map();
  const opcionesPago = (pais, visa) => {
    const k = pais + '|' + visa;
    if (!cachePago.has(k)) {
      const propio = metodos.some(m => m.pais === pais) ? pais : 'Internacional';
      cachePago.set(k, metodos.filter(m => m.pais === propio && (!visa || m.nombre === 'Visa')));
    }
    return cachePago.get(k);
  };
  const doce = () => { let x; do x = String(Math.floor(azarOp() * 1e6)).padStart(6, '0') + String(Math.floor(azarOp() * 1e6)).padStart(6, '0'); while (operaciones.has(x)); operaciones.add(x); return x; };
  for (const o of ordenes) {
    const visa = o.lineas.some(l => l.fase === VISA);
    const opciones = opcionesPago(paisDe.get(o.cuenta), visa);
    if (!opciones.length) throw new Error(`Sin método de pago para la cuenta ${o.cuenta}`);
    let ms = o.ms, k = Math.floor(azarOp() * opciones.length);
    o.pasos = o.pagos.map(r => {
      if (r === 'expirada') { ms += 20 * MIN; return { paso: r, ms }; }
      if (r === 'cancelada') { ms += (3 + Math.floor(azarOp() * 5)) * MIN; return { paso: r, ms }; }
      ms += (2 + Math.floor(azarOp() * 6)) * MIN + Math.floor(azarOp() * 60) * 1000;
      const m = opciones[k++ % opciones.length];
      const tarjeta = m.nombre === 'Visa' || m.nombre === 'Mastercard';
      return { paso: r, ms, metodo: m, operacion: doce(), terminacion: tarjeta ? String(Math.floor(azarOp() * 10000)).padStart(4, '0') : null };
    });
    for (const p of o.pasos) {
      p.fecha = textoFecha(p.ms);
      if (p.ms >= ventana(o.lineas)[1] + HORA) throw new Error(`Orden ${o.orden}: pago después del partido`);
      if (p.metodo && o.lineas.some(l => p.ms >= Date.parse(faseDe.get(l.fase).fecha_fin + 'T00:00:00Z') + DIA)) throw new Error(`Orden ${o.orden}: pago después del cierre de su fase`);
    }
    o.estado = { aprobada: 'pagada', expirada: 'expirada', cancelada: 'cancelada' }[o.pagos[o.pagos.length - 1]];
    if (!o.estado) throw new Error(`Orden ${o.orden}: termina sin pago aprobado ni cierre`);
  }
  const deCaso = new Map(ordenes.filter(o => o.id).map(o => [o.id, o]));

  // Movimientos, solo sobre boletos normales: [descripción, caso, línea (su primer partido), n.º de boleto de esa orden
  // en ese partido, pasos: [tipo, monto, días después del pago o del paso anterior, respuesta]]
  const movimientos = [];
  const planMov = [
    ['Transferencia aceptada', 'costa_oeste', 0, 1, [['transferencia', 0, 20, 'aceptada']]],
    ['Transferencia rechazada', 'costa_oeste', 0, 2, [['transferencia', 0, 25, 'rechazada']]],
    ['Transferencia pendiente', 'cuatro_sedes', 1, 1, [['transferencia', 0, 15, 'pendiente']]],
    ['Reventa aceptada', 'final', 0, 1, [['reventa', 9500, 15, 'aceptada']]],
    ['Reventa rechazada y después transferencia aceptada', 'final', 0, 2, [['reventa', 11000, 10, 'rechazada'], ['transferencia', 0, 5, 'aceptada']]],
    ['Reventa aceptada y segunda reventa aceptada (tres dueños)', 'mexico', 2, 1, [['reventa', 750, 30, 'aceptada'], ['reventa', 1100, 40, 'aceptada']]],
    ['Reventa aceptada de un boleto de paquete (boleto de equipo, un partido)', 'argentina', 0, 1, [['reventa', 400, 60, 'aceptada']]],
    ['Transferencia aceptada y después reventa pendiente', 'texas', 2, 1, [['transferencia', 0, 12, 'aceptada'], ['reventa', 380, 8, 'pendiente']]],
  ];
  for (const [desc, id, ln, boleto, pasos] of planMov) {
    const o = deCaso.get(id);
    if (!o || o.estado !== 'pagada' || !o.lineas[ln]) throw new Error(`Movimiento sin boleto: ${desc}`);
    if (o.hosp) throw new Error(`Movimiento sobre hospitalidad: ${desc}`);
    const num = o.lineas[ln].partidos[0];
    const inicio = porNum.get(num).inicio;
    // Tope de reventa (centro de ayuda de boletos de la FIFA): un residente de México y cualquier partido en Toronto se
    // revenden a lo más al precio original; las reventas de aquí van arriba del precio, así que el que revende no es
    // residente de México y el partido no es en Toronto
    const toronto = porNum.get(num).estadio === E.TOR;
    let dueno = o.cuenta, ms = o.pasos[o.pasos.length - 1].ms;
    for (const [i, [tipo, monto, dias, respuesta]] of pasos.entries()) {
      ms += dias * DIA;
      if (ms >= inicio - HORA) throw new Error(`Movimiento después del partido: ${desc}`);
      if (tipo === 'reventa' && (toronto || paisDe.get(dueno) === 'México')) throw new Error(`Reventa arriba del precio en México o Toronto: ${desc}`);
      const revende = pasos[i + 1] && pasos[i + 1][0] === 'reventa';
      let destino;
      do destino = cuentaCualquiera(ms); while (destino === dueno || (revende && paisDe.get(destino) === 'México'));
      movimientos.push({ movimiento: movimientos.length + 1, desc, orden: o.orden, partido: num, boleto, tipo, monto, fecha: textoFecha(ms), destino, respuesta });
      if (respuesta === 'aceptada') dueno = destino;
    }
  }

  return { ordenes, movimientos, boletos: total, vendidos, ocupacion, demanda };
}

function describirLinea(l) {
  const partidos = l.partidos.map(n => 'M' + n).join(', ');
  if (l.partidos.length === 1) return `${l.cantidad} × ${NOMBRE_TIPO[l.real]} ${l.categoria} M${l.partidos[0]} (${CORTA[l.fase]})`;
  return `${l.cantidad} × ${NOMBRE_TIPO[l.real]} ${l.clave.replace('Estadio ', '')}, ${l.categoria} (${CORTA[l.fase]}; ${partidos})`;
}

function catalogoOrdenes(ordenes, movimientos) {
  const folio = n => 'FWC26-' + String(n).padStart(8, '0');
  const fila = c => `| ${c.join(' | ')} |`;
  const pago = p => (p.metodo ? `${p.paso} (${p.metodo.nombre} ${p.metodo.emisor}${p.terminacion ? ' ···' + p.terminacion : ''})` : p.paso);
  const lineas = [
    '# Órdenes de prueba de la venta',
    '',
    'Generado por `node scraper/scrapear.js` (scraper/venta.js).',
    '',
    `Venta: ${ordenes.length.toLocaleString('en-US')} órdenes (${ordenes.filter(o => o.estado === 'pagada').length.toLocaleString('en-US')} pagadas, ${ordenes.filter(o => o.lineas[0].hosp).length.toLocaleString('en-US')} de hospitalidad). Aquí solo van los casos explícitos; las demás son relleno al azar con semilla fija.`,
    '',
    '- **Un solo lado**: cada orden es solo de boletos normales (Individual, Boleto de estadio, Boleto de equipo) o solo de hospitalidad (Single Match, Venue Series, Follow My Team).',
    '- **Boleto de equipo de una sola selección**: la FIFA solo vendía el Boleto de equipo de una selección por persona, así que una cuenta no puede tener (en órdenes pendientes o pagadas) Boletos de equipo de dos selecciones. Lo revisa el trigger de detalle_orden.',
    '- **Boleto de equipo antes del sorteo final**: en la preventa Visa y el sorteo anticipado (las fases del Boleto de equipo, antes del sorteo final) una cuenta con Boleto de equipo no tiene Boleto de estadio ni individuales de fase de grupos, y al revés; sí puede tener individuales de eliminatoria. Lo revisa el trigger de detalle_orden.',
    '- **Un partido por día**: la FIFA solo dejaba comprar boletos para un partido por día; una cuenta no tiene (en órdenes pendientes o pagadas) boletos normales de dos partidos distintos el mismo día, ni en la misma orden ni en órdenes distintas. La hospitalidad no cuenta (la FIFA la recomendaba para ver varios partidos el mismo día). Lo revisa el trigger de detalle_orden.',
    '- **Máximo 10 asientos por orden**: decisión del usuario para que las órdenes sean de tamaño normal; un paquete con muchos partidos va con menos personas (una Venue Series de 9 partidos, con 1).',
    '- **Detalles**: un detalle_orden por asiento con el catalogo_precio de su partido; un paquete crea un detalle por asiento en cada uno de sus partidos.',
    '- **Pagos**: cada intento es una transacción; un rechazo se reintenta con otra tarjeta. Una orden sin pago aprobado expira o se cancela y sus asientos vuelven a estar disponibles.',
    '- **Boletos**: uno por asiento de una orden pagada. Los de hospitalidad no tienen movimientos.',
    '',
    fila(['Orden', 'Folio', 'Caso', 'Grupo', 'Lado', 'Cuenta', 'Fecha', 'Estado', 'Pagos', 'Boletos', 'Qué se compró']),
    fila(['---:', '---', '---:', '---', '---', '---:', '---', '---', '---', '---:', '---']),
  ];
  for (const o of ordenes.filter(x => x.caso)) {
    const bol = o.estado === 'pagada' ? o.lineas.reduce((s, l) => s + l.cantidad * l.partidos.length, 0) : 0;
    const que = (o.desc ? `**${o.desc}.** ` : '') + o.lineas.map(describirLinea).join('; ');
    lineas.push(fila([o.orden, folio(o.orden), o.caso ?? '', o.grupo, o.hosp ? 'hospitalidad' : 'normal', o.cuenta, o.fecha, o.estado, o.pasos.map(pago).join(' → '), bol, que]));
  }
  lineas.push('', '## Movimientos de prueba', '',
    fila(['Movimiento', 'Orden', 'Partido', 'Boleto de la orden en ese partido', 'Tipo', 'Monto', 'Fecha', 'Cuenta destino', 'Respuesta', 'Caso']),
    fila(['---:', '---:', '---', '---:', '---', '---:', '---', '---:', '---', '---']));
  for (const m of movimientos)
    lineas.push(fila([m.movimiento, m.orden, 'M' + m.partido, m.boleto, m.tipo, m.monto, m.fecha, m.destino, m.respuesta, m.desc]));
  return lineas.join('\n') + '\n';
}

// catalogo: salida de catalogoB (claveTipo: clave del tipo -> tipo_boleto_id, uno de los 6 tipos base). Un paquete se
// compra partido por partido con su tipo base; al pagar se revisa que la orden traiga todos los de su sede o selección.
// ids: mapas nombre -> id de categoria y fase. Los casos explícitos salen como pasos (plan_venta) y el relleno como
// plan_orden, plan_linea (una fila por partido de cada línea) y plan_pago (los intentos de pago).
function generarVenta(V, partidos, catalogo, ids, fases, cuentas, anfitriones, metodos, ajustarCuentas) {
  const { ordenes, movimientos, boletos, vendidos, ocupacion, demanda } = generarOrdenes(V, partidos, fases, cuentas, anfitriones, metodos);
  // scrapear.js borra aquí las cuentas sin uso y renumera las demás, antes de armar los planes
  if (ajustarCuentas) ajustarCuentas(ordenes, movimientos);
  const busca = k => { if (!catalogo.claveTipo.has(k)) throw new Error('No existe el tipo de boleto: ' + k); return catalogo.claveTipo.get(k); };
  const idDe = (mapa, n) => { if (!mapa.has(n)) throw new Error('No existe ' + n); return mapa.get(n); };

  const pasos = [], planOrden = [], planLinea = [], planPago = [];
  for (const o of ordenes) {
    if (o.caso) {
      for (const l of o.lineas) {
        const cat = idDe(ids.categoria, l.categoria), fase = idDe(ids.fase, l.fase), tipo = busca(l.tipo);
        for (const num of [...l.partidos].sort((a, b) => a - b))
          pasos.push({ ms: o.ms, orden: o.orden, fila: ['comprar', o.orden, o.cuenta, tipo, num, cat, fase, l.cantidad, null, null, null, o.fecha] });
      }
      for (const p of o.pasos)
        pasos.push({ ms: p.ms, orden: o.orden, fila: [p.paso, o.orden, o.cuenta, null, null, null, null, null, p.metodo ? p.metodo.id : null, p.operacion || null, p.terminacion || null, p.fecha] });
      continue;
    }
    planOrden.push([o.orden, o.cuenta, o.fecha, o.estado]);
    let k = 0;
    for (const l of o.lineas) {
      const cat = idDe(ids.categoria, l.categoria), fase = idDe(ids.fase, l.fase), tipo = busca(l.tipo);
      for (const num of [...l.partidos].sort((a, b) => a - b)) planLinea.push([o.orden, ++k, tipo, num, cat, fase, l.cantidad]);
    }
    let i = 0;
    for (const p of o.pasos) if (p.metodo) planPago.push([o.orden, ++i, p.paso, p.metodo.id, p.operacion, p.terminacion || null, p.fecha]);
  }
  pasos.sort((a, b) => a.ms - b.ms || a.orden - b.orden);
  const filas = pasos.map((p, i) => [i + 1, ...p.fila]);
  return { ordenes, movimientos, filas, planOrden, planLinea, planPago, boletos, vendidos, ocupacion, demanda, catalogo: catalogoOrdenes(ordenes, movimientos) };
}

// Script de la venta. Hace COMMIT cada 1,000 pasos: en una sola transacción las entradas de los asientos ya vendidos
// se quedan en ix_asiento_disponible y cada compra se vuelve más lenta.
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
            CALL comprar(r.cuenta_id, r.tipo_boleto_id, r.partido_id, r.categoria_id, r.fase_venta_id, r.cantidad, r.fecha_hora, o);
            INSERT INTO mapa_orden (orden, orden_id) VALUES (r.orden, o) ON CONFLICT (orden) DO NOTHING;
        ELSIF r.paso IN ('aprobada', 'rechazada') THEN
            t := NULL;
            CALL pagar(o, r.metodo_pago_id, r.fecha_hora, r.numero_operacion, r.terminacion, r.paso = 'aprobada', t);
        ELSE
            CALL liberar_orden(o, r.paso::estado_orden);
        END IF;
        IF r.plan_venta_id % 1000 = 0 THEN
            COMMIT;
        END IF;
    END LOOP;
END;
$$;

DROP TABLE plan_venta;

CREATE TEMP TABLE plan_movimiento (movimiento integer, orden integer, partido_id integer, boleto integer,
    tipo tipo_movimiento, destino integer, monto numeric(10,2), fecha timestamp, respuesta estado_movimiento);

INSERT INTO plan_movimiento (movimiento, orden, partido_id, boleto, tipo, destino, monto, fecha, respuesta) VALUES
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
              WHERE t.orden_id = r.orden_id AND bc.partido_id = r.partido_id
              ORDER BY bo.boleto_id
              OFFSET r.boleto - 1 LIMIT 1) x;
        IF b IS NULL THEN
            RAISE EXCEPTION 'La orden % no tiene el boleto % del partido %', r.orden, r.boleto, r.partido_id;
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
  + 'tipo_boleto_id integer, partido_id integer, categoria_id integer, fase_venta_id integer, cantidad integer, metodo_pago_id integer, numero_operacion varchar(20), terminacion char(4), fecha_hora timestamp);';
const COLUMNAS_PLAN = ['plan_venta_id', 'paso', 'orden', 'cuenta_id', 'tipo_boleto_id', 'partido_id', 'categoria_id', 'fase_venta_id', 'cantidad', 'metodo_pago_id', 'numero_operacion', 'terminacion', 'fecha_hora'];

// Carga en bloque del relleno (va después de genera_venta). Quita los triggers (session_replication_role), las llaves
// foráneas, las únicas y los índices secundarios de las tablas de la venta; asigna asientos disponibles por partido y
// categoría (los asientos se recorren en tramos de 8 seguidos de cada bloque, con los tramos revueltos por hash para
// que cada bloque quede vendido en parte; las órdenes pagadas toman los tramos en orden de fecha. Las expiradas o
// canceladas toman, si hay, asientos que una orden pagada compra más de una hora después (se liberaron y se volvieron
// a vender) y si no, asientos del margen libre, del último hacia atrás), inserta órdenes, detalles, transacciones y
// boletos, ocupa los asientos de las pagadas y vuelve a crear todo lo quitado: si quedara un asiento repetido o una
// referencia rota, falla al recrearlo.
function scriptMasiva() {
  return `SET synchronous_commit = off;
SET maintenance_work_mem = '1GB';
SET work_mem = '256MB';

BEGIN;

SET LOCAL session_replication_role = replica;

CREATE TEMP TABLE quitado AS
SELECT 1 AS paso, format('ALTER TABLE %s DROP CONSTRAINT %I', c.conrelid::regclass, c.conname) AS quitar,
       format('ALTER TABLE %s ADD CONSTRAINT %I %s', c.conrelid::regclass, c.conname, pg_get_constraintdef(c.oid)) AS crear
FROM pg_constraint c
WHERE c.conrelid::regclass::text IN ('orden', 'detalle_orden', 'transaccion', 'boleto', 'asiento') AND c.contype = 'f'
UNION ALL
SELECT 2, format('ALTER TABLE %s DROP CONSTRAINT %I', c.conrelid::regclass, c.conname),
       format('ALTER TABLE %s ADD CONSTRAINT %I %s', c.conrelid::regclass, c.conname, pg_get_constraintdef(c.oid))
FROM pg_constraint c
WHERE c.conrelid::regclass::text IN ('orden', 'detalle_orden', 'transaccion', 'boleto', 'asiento') AND c.contype = 'u'
UNION ALL
SELECT 3, format('DROP INDEX %s', i.indexrelid::regclass), pg_get_indexdef(i.indexrelid)
FROM pg_index i
WHERE i.indrelid::regclass::text IN ('orden', 'detalle_orden', 'transaccion', 'boleto', 'asiento')
  AND NOT i.indisprimary
  AND NOT EXISTS (SELECT 1 FROM pg_constraint c WHERE c.conindid = i.indexrelid AND c.conrelid = i.indrelid);

DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT quitar FROM quitado ORDER BY paso LOOP
        EXECUTE r.quitar;
    END LOOP;
END;
$$;

CREATE TEMP TABLE base AS
SELECT (SELECT coalesce(max(orden_id), 0) FROM orden) AS orden_id,
       (SELECT coalesce(max(boleto_id), 0) FROM boleto) AS boleto_id,
       (SELECT coalesce(max(detalle_orden_id), 0) FROM detalle_orden) AS detalle_orden_id;

CREATE TEMP TABLE libre AS
SELECT s.asiento_id, s.partido_id, s.categoria_id,
       row_number() OVER (PARTITION BY s.partido_id, s.categoria_id ORDER BY hashtext(s.bloque_categoria_id || ':' || s.tramo), s.bloque_categoria_id, s.tramo, s.asiento_id) AS rk,
       count(*) OVER (PARTITION BY s.partido_id, s.categoria_id) AS n
FROM (SELECT a.asiento_id, a.bloque_categoria_id, bc.partido_id, bc.categoria_id,
             (row_number() OVER (PARTITION BY a.bloque_categoria_id ORDER BY a.asiento_id) - 1) / 8 AS tramo
      FROM asiento a
      JOIN bloque_categoria bc ON bc.bloque_categoria_id = a.bloque_categoria_id
      WHERE a.estado = 'disponible'
        AND NOT EXISTS (SELECT 1 FROM detalle_orden d WHERE d.asiento_id = a.asiento_id)) s;

CREATE INDEX ON libre (partido_id, categoria_id, rk);
ANALYZE libre;

CREATE TEMP TABLE linea_rango AS
SELECT l.*, o.estado = 'pagada' AS viva, o.fecha_hora,
       sum(l.cantidad) OVER (PARTITION BY l.partido_id, l.categoria_id, o.estado = 'pagada' ORDER BY o.fecha_hora, l.orden, l.linea) - l.cantidad AS desde
FROM plan_linea l
JOIN plan_orden o ON o.orden = l.orden;

CREATE TEMP TABLE asiento_vivo AS
SELECT l.orden, l.linea, g.k, x.asiento_id, x.partido_id, x.categoria_id, x.rk, l.fecha_hora
FROM linea_rango l
CROSS JOIN LATERAL generate_series(1, l.cantidad) AS g(k)
JOIN libre x ON x.partido_id = l.partido_id AND x.categoria_id = l.categoria_id AND x.rk = l.desde + g.k
WHERE l.viva;

CREATE INDEX ON asiento_vivo (partido_id, categoria_id, rk);
CREATE INDEX ON asiento_vivo (asiento_id);
ANALYZE asiento_vivo;

CREATE TEMP TABLE vendido_pc AS
SELECT partido_id, categoria_id, count(*) AS nv
FROM asiento_vivo
GROUP BY partido_id, categoria_id;

CREATE TEMP TABLE linea_muerta AS
SELECT l.*, coalesce(v.nv, 0) AS nv,
       (l.orden % 10 < 7
        AND l.desde + l.cantidad <= coalesce(v.nv, 0)
        AND (SELECT a.fecha_hora FROM asiento_vivo a
             WHERE a.partido_id = l.partido_id AND a.categoria_id = l.categoria_id
               AND a.rk = v.nv - l.desde - l.cantidad + 1) > l.fecha_hora + interval '1 hour') IS TRUE AS reusa
FROM linea_rango l
LEFT JOIN vendido_pc v ON v.partido_id = l.partido_id AND v.categoria_id = l.categoria_id
WHERE NOT l.viva;

ANALYZE linea_muerta;

CREATE TEMP TABLE asiento_linea AS
SELECT orden, linea, k, asiento_id, true AS viva
FROM asiento_vivo
UNION ALL
SELECT l.orden, l.linea, g.k, x.asiento_id, false
FROM linea_muerta l
CROSS JOIN LATERAL generate_series(1, l.cantidad) AS g(k)
JOIN libre x ON x.partido_id = l.partido_id AND x.categoria_id = l.categoria_id AND x.rk = l.nv - l.desde - g.k + 1
WHERE l.reusa
UNION ALL
SELECT r.orden, r.linea, g.k, x.asiento_id, false
FROM (SELECT l.*, sum(l.cantidad) OVER (PARTITION BY l.partido_id, l.categoria_id ORDER BY l.fecha_hora, l.orden, l.linea) - l.cantidad AS desde_libre
      FROM linea_muerta l
      WHERE NOT l.reusa) r
CROSS JOIN LATERAL generate_series(1, r.cantidad) AS g(k)
JOIN libre x ON x.partido_id = r.partido_id AND x.categoria_id = r.categoria_id AND x.rk = x.n - r.desde_libre - g.k + 1;

CREATE INDEX ON asiento_linea (asiento_id);
ANALYZE asiento_linea;

DO $$
BEGIN
    IF (SELECT count(*) FROM asiento_linea) <> (SELECT sum(cantidad) FROM plan_linea) THEN
        RAISE EXCEPTION 'No alcanzan los asientos disponibles: % de % boletos', (SELECT count(*) FROM asiento_linea), (SELECT sum(cantidad) FROM plan_linea);
    END IF;
    IF EXISTS (SELECT 1 FROM asiento_linea GROUP BY asiento_id, viva HAVING count(*) > 1) THEN
        RAISE EXCEPTION 'Un asiento quedó en dos líneas vivas o en dos líneas muertas del relleno';
    END IF;
    IF EXISTS (SELECT 1 FROM linea_muerta l
               CROSS JOIN LATERAL generate_series(1, l.cantidad) AS g(k)
               JOIN asiento_vivo a ON a.partido_id = l.partido_id AND a.categoria_id = l.categoria_id AND a.rk = l.nv - l.desde - g.k + 1
               WHERE l.reusa AND a.fecha_hora <= l.fecha_hora + interval '1 hour') THEN
        RAISE EXCEPTION 'Un asiento liberado se volvió a vender antes de cerrarse la orden que lo tenía';
    END IF;
    IF EXISTS (SELECT 1 FROM asiento_linea m JOIN asiento_vivo a ON a.asiento_id = m.asiento_id
               JOIN linea_muerta l ON l.orden = m.orden AND l.linea = m.linea
               WHERE NOT m.viva AND NOT l.reusa) THEN
        RAISE EXCEPTION 'Una orden muerta del margen libre tomó un asiento vendido';
    END IF;
END;
$$;

INSERT INTO orden (orden_id, cuenta_id, fecha_hora, folio, estado)
SELECT b.orden_id + o.orden, o.cuenta_id, o.fecha_hora, 'FWC26-' || lpad((b.orden_id + o.orden)::text, 8, '0'), o.estado
FROM plan_orden o
CROSS JOIN base b
ORDER BY o.orden;

INSERT INTO detalle_orden (detalle_orden_id, orden_id, catalogo_precio_id, asiento_id, precio)
SELECT b.detalle_orden_id + row_number() OVER (ORDER BY x.orden, x.linea, x.k), b.orden_id + x.orden, cp.catalogo_precio_id, x.asiento_id, cp.precio_base
FROM asiento_linea x
JOIN plan_linea l ON l.orden = x.orden AND l.linea = x.linea
JOIN detalle_catalogo dc ON dc.tipo_boleto_id = l.tipo_boleto_id AND dc.partido_id = l.partido_id
JOIN catalogo_precio cp ON cp.detalle_catalogo_id = dc.detalle_catalogo_id AND cp.categoria_id = l.categoria_id AND cp.fase_venta_id = l.fase_venta_id
CROSS JOIN base b;

DO $$
BEGIN
    IF (SELECT count(*) FROM detalle_orden WHERE orden_id > (SELECT orden_id FROM base)) <> (SELECT count(*) FROM asiento_linea) THEN
        RAISE EXCEPTION 'Hay líneas del plan sin precio en el catálogo';
    END IF;
END;
$$;

CREATE TEMP TABLE total_orden AS
SELECT d.orden_id, sum(d.precio) AS total
FROM detalle_orden d
WHERE d.orden_id > (SELECT orden_id FROM base)
GROUP BY d.orden_id;

INSERT INTO transaccion (orden_id, metodo_pago_id, fecha_hora, numero_operacion, monto, estado, terminacion)
SELECT b.orden_id + p.orden, p.metodo_pago_id, p.fecha_hora, p.numero_operacion, t.total, p.paso::estado_transaccion, p.terminacion
FROM plan_pago p
CROSS JOIN base b
JOIN total_orden t ON t.orden_id = b.orden_id + p.orden
ORDER BY p.fecha_hora, p.orden, p.intento;

INSERT INTO boleto (boleto_id, asiento_id, transaccion_id, folio)
SELECT x.boleto_id, x.asiento_id, x.transaccion_id, 'BOL26-' || lpad(x.boleto_id::text, 8, '0')
FROM (SELECT b.boleto_id + row_number() OVER (ORDER BY d.detalle_orden_id) AS boleto_id, d.asiento_id, t.transaccion_id
      FROM detalle_orden d
      CROSS JOIN base b
      JOIN orden o ON o.orden_id = d.orden_id AND o.estado = 'pagada'
      JOIN transaccion t ON t.orden_id = d.orden_id AND t.estado = 'aprobada'
      WHERE d.orden_id > b.orden_id) x;

UPDATE asiento a
SET estado = 'ocupado'
FROM boleto bo
WHERE bo.asiento_id = a.asiento_id AND bo.boleto_id > (SELECT boleto_id FROM base);

DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT crear FROM quitado ORDER BY paso DESC LOOP
        EXECUTE r.crear;
    END LOOP;
END;
$$;

SELECT setval(pg_get_serial_sequence('orden', 'orden_id'), (SELECT max(orden_id) FROM orden));
SELECT setval(pg_get_serial_sequence('detalle_orden', 'detalle_orden_id'), (SELECT max(detalle_orden_id) FROM detalle_orden));
SELECT setval(pg_get_serial_sequence('transaccion', 'transaccion_id'), (SELECT max(transaccion_id) FROM transaccion));
SELECT setval(pg_get_serial_sequence('boleto', 'boleto_id'), (SELECT max(boleto_id) FROM boleto));

DROP TABLE quitado, base, libre, linea_rango, asiento_vivo, vendido_pc, linea_muerta, asiento_linea, total_orden, plan_orden, plan_linea, plan_pago;

COMMIT;

VACUUM ANALYZE asiento;
VACUUM ANALYZE orden;
VACUUM ANALYZE detalle_orden;
VACUUM ANALYZE transaccion;
VACUUM ANALYZE boleto;
`;
}

const CABECERA_ORDEN = 'CREATE TEMP TABLE plan_orden (orden integer PRIMARY KEY, cuenta_id integer, fecha_hora timestamp, estado estado_orden);';
const COLUMNAS_ORDEN = ['orden', 'cuenta_id', 'fecha_hora', 'estado'];
const CABECERA_LINEA = 'CREATE TEMP TABLE plan_linea (orden integer, linea integer, tipo_boleto_id integer, partido_id integer, categoria_id integer, '
  + 'fase_venta_id integer, cantidad integer, PRIMARY KEY (orden, linea));';
const COLUMNAS_LINEA = ['orden', 'linea', 'tipo_boleto_id', 'partido_id', 'categoria_id', 'fase_venta_id', 'cantidad'];
const CABECERA_PAGO = 'CREATE TEMP TABLE plan_pago (orden integer, intento integer, paso varchar(10), metodo_pago_id integer, '
  + 'numero_operacion varchar(20), terminacion char(4), fecha_hora timestamp, PRIMARY KEY (orden, intento));';
const COLUMNAS_PAGO = ['orden', 'intento', 'paso', 'metodo_pago_id', 'numero_operacion', 'terminacion', 'fecha_hora'];

module.exports = { generarVenta, scriptVenta, scriptMasiva, CABECERA_PLAN, COLUMNAS_PLAN,
  CABECERA_ORDEN, COLUMNAS_ORDEN, CABECERA_LINEA, COLUMNAS_LINEA, CABECERA_PAGO, COLUMNAS_PAGO };
