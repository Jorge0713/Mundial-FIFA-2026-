// Casos de la venta de prueba (fuentes/venta.json): exactamente V.boletos boletos (200). Los casos explícitos siguen la
// prueba de escritorio del Excel: órdenes con varios partidos de varias sedes, paquetes, hospitalidad, pagos rechazados,
// órdenes expiradas o canceladas y cuentas con varias órdenes. El resto son órdenes al azar (semilla fija) de 2 o 3
// partidos en sedes distintas hasta completar los boletos. Cada orden lleva sus pasos de pago y también se definen los
// movimientos. Lo usa venta.js.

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

const DIA = 86400000, HORA = 3600000, MIN = 60000;
const VISA = 'Sorteo preferente de Visa', ANT = 'Sorteo anticipado', ALE = 'Sorteo aleatorio', ULT = 'Venta de última hora', HOSP = 'Hospitalidad';
const NIVELES = ['Pitchside Lounge', 'VIP', 'Trophy Lounge', 'Champions Club', 'FIFA Pavilion'];
const CORTA = { [VISA]: 'Visa', [ANT]: 'anticipado', [ALE]: 'aleatorio', [ULT]: 'última hora', [HOSP]: 'hospitalidad' };
const textoFecha = ms => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');
const E = {
  ATL: 'Estadio Atlanta', BOS: 'Estadio Boston', DAL: 'Estadio Dallas', GDL: 'Estadio Guadalajara', HOU: 'Estadio Houston',
  KC: 'Estadio Kansas City', LA: 'Estadio Los Angeles', CDMX: 'Estadio Ciudad de México', MIA: 'Estadio Miami', MTY: 'Estadio Monterrey',
  NY: 'Estadio Nueva York/Nueva Jersey', PHI: 'Estadio Filadelfia', SF: 'Estadio de la Bahía de San Francisco', SEA: 'Estadio de Seattle',
  TOR: 'Estadio de Toronto', VAN: 'Estadio BC Place Vancouver',
};

// partidos: [{ num, inicio (ms, hora local escrita como UTC), ronda, estadio, local, visitante ({ codigo, nombre } o null),
//              asientos: Map categoría -> asientos de la muestra }]
// fases: catálogo fase_venta; cuentas: filas de generarCuentas; anfitriones: códigos FIFA de los anfitriones;
// metodos: [{ id, nombre, emisor, pais }] de metodo_pago
function generarCasos(V, partidos, fases, cuentas, anfitriones, metodos) {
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
  const serieSede = estadio => partidos.filter(p => p.estadio === estadio && p.num !== final).map(p => p.num);
  const usa = grupos.filter(p => [p.local, p.visitante].some(e => e && e.codigo === 'USA')).map(p => p.num);
  const semis = partidos.filter(p => p.ronda === 'Semifinales').map(p => p.num);
  // k-ésimo partido de una ronda en un estadio (por número de partido)
  const en = (clave, k, ronda = 'Fase de grupos') => {
    const l = partidos.filter(p => p.estadio === E[clave] && p.ronda === ronda).map(p => p.num);
    if (k >= l.length) throw new Error(`${E[clave]} no tiene ${k + 1} partidos de ${ronda}`);
    return l[k];
  };
  const deRonda = (ronda, k) => partidos.filter(p => p.ronda === ronda)[k].num;

  const ind = (num, categoria, fase, cantidad) => ({ tipo: 'individual', clave: `M${num}`, partidos: [num], categoria, fase, cantidad });
  const equipo = (sel, categoria, fase, cantidad) => ({ tipo: 'equipo', clave: sel, partidos: deSeleccion(sel), categoria, fase, cantidad });
  const estadio = (clave, categoria, fase, cantidad) => ({ tipo: 'estadio', clave: E[clave], partidos: abonoEstadio(E[clave]), categoria, fase, cantidad });
  const hosp = (num, categoria, cantidad) => ind(num, categoria, HOSP, cantidad);
  const serie = (tipo, clave, categoria, cantidad) => {
    const lista = tipo === 'serie de sede' ? serieSede(E[clave])
      : tipo === 'equipo' ? deSeleccion(clave)
      : tipo === 'serie multipartido' ? [...usa, final]
      : tipo === 'camino a la final' ? [...semis, final] : null;
    if (!lista) throw new Error('Tipo desconocido: ' + tipo);
    return { tipo, clave: tipo === 'serie de sede' ? E[clave] : clave, partidos: lista, categoria, fase: HOSP, cantidad };
  };
  const boletosDe = lineas => lineas.reduce((s, l) => s + l.cantidad * l.partidos.length, 0);

  // Ventana de fechas: dentro de la fase de cada línea y antes del primer partido de cada línea
  // (1 hora antes; la hospitalidad 1 día antes)
  const ventana = lineas => {
    let desde = -Infinity, hasta = Infinity;
    for (const l of lineas) {
      const primero = Math.min(...l.partidos.map(n => porNum.get(n).inicio));
      const f = faseDe.get(l.fase);
      if (!f) throw new Error('Fase desconocida: ' + l.fase);
      desde = Math.max(desde, Date.parse(f.fecha_inicio + 'T00:00:00Z'));
      hasta = Math.min(hasta, Date.parse(f.fecha_fin + 'T23:59:59Z'), primero - (l.fase === HOSP ? DIA : HORA));
    }
    return [desde, hasta];
  };

  // Tope: el 80 % de los asientos de la muestra de cada categoría y partido
  const libres = new Map();
  for (const p of partidos)
    for (const [c, n] of p.asientos) libres.set(`${p.num}|${c}`, Math.floor(n * V.tope_vendido));
  const llave = (l, n) => `${n}|${l.categoria}`;
  const cabe = lineas => {
    const pide = new Map();
    for (const l of lineas) for (const n of l.partidos) pide.set(llave(l, n), (pide.get(llave(l, n)) || 0) + l.cantidad);
    return [...pide].every(([k, c]) => (libres.get(k) ?? 0) >= c);
  };
  const aparta = lineas => { for (const l of lineas) for (const n of l.partidos) libres.set(llave(l, n), libres.get(llave(l, n)) - l.cantidad); };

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
  const cuentaCualquiera = ms => {
    for (;;) { const id = cuentas[Math.floor(azar() * cuentas.length)][0]; if (mayorEn(id, ms)) { usadas.add(id); return id; } }
  };
  const fechaEn = lineas => {
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta) throw new Error('Sin fechas posibles para ' + JSON.stringify(lineas.map(l => l.clave)));
    return Math.floor((desde + (0.15 + 0.7 * azar()) * (hasta - desde)) / 1000) * 1000;
  };

  // Casos explícitos: id, grupo, descripción, líneas, pagos (aprobada, rechazada, expirada, cancelada), cuenta compartida
  // y, si se da, la fecha relativa a otro caso
  const C1 = 'Categoría 1', C2 = 'Categoría 2', C3 = 'Categoría 3', C4 = 'Categoría 4';
  const R32 = 'Dieciseisavos de final', R16 = 'Octavos de final';
  const mx = deSeleccion('México');
  const c = (id, grupo, desc, lineas, pagos = ['aprobada'], compartida = null, despues = null) => ({ id, grupo, desc, lineas, pagos, compartida, despues });
  const casos = [
    c('inauguracion', 'Boletos de un partido', 'Inauguración, 2 boletos Cat 1 en la preventa Visa', [ind(1, C1, VISA, 2)]),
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
    c('final', 'Boletos de un partido', 'La final, 2 boletos Cat 1 en última hora', [ind(final, C1, ULT, 2)]),
    c('semis_final', 'Varios partidos y sedes', 'Una semifinal y la final, 1 boleto Cat 3 en cada una', [ind(semis[0], C3, ULT, 1), ind(final, C3, ULT, 1)]),
    c('kansas', 'Boletos de un partido', '4 boletos Cat 4 de un partido en Kansas City', [ind(en('KC', 2), C4, ALE, 4)]),
    c('delantera', 'Boletos de un partido', '2 boletos Cat 1 Delantera en Guadalajara', [ind(en('GDL', 3), 'Categoría 1 Delantera', ANT, 2)]),
    c('argentina', 'Paquetes', 'Boleto de equipo Argentina Cat 3, 2 personas (tres partidos en sedes distintas)', [equipo('Argentina', C3, ANT, 2)]),
    c('eeuu', 'Paquetes', 'Boleto de equipo Estados Unidos Cat 1, 1 persona, preventa Visa', [equipo('EE. UU.', C1, VISA, 1)]),
    c('toronto', 'Paquetes', 'Boleto de estadio Toronto Cat 2, 1 persona', [estadio('TOR', C2, ANT, 1)]),
    c('cdmx', 'Paquetes', 'Boleto de estadio Ciudad de México Cat 1, 1 persona, preventa Visa', [estadio('CDMX', C1, VISA, 1)]),
    c('francia_brasil', 'Paquetes', 'Dos boletos de equipo en una orden: Francia Cat 1 y Brasil Cat 2', [equipo('Francia', C1, ANT, 1), equipo('Brasil', C2, ANT, 1)]),
    c('japon', 'Paquetes', 'Boleto de equipo Japón y un boleto suelto de dieciseisavos', [equipo('Japón', C2, ANT, 1), ind(deRonda(R32, 5), C3, ANT, 1)]),
    c('pitchside', 'Hospitalidad', 'Pitchside Lounge en Miami, 2 personas', [hosp(en('MIA', 0), 'Pitchside Lounge', 2)]),
    c('pavilion_final', 'Hospitalidad', 'La final en FIFA Pavilion, 2 personas', [hosp(final, 'FIFA Pavilion', 2)]),
    c('sigue_brasil', 'Hospitalidad', 'Sigue a tu selección Brasil, VIP, 1 persona', [serie('equipo', 'Brasil', 'VIP', 1)]),
    c('serie_kc', 'Hospitalidad', 'Serie de sede Kansas City, Champions Club, 1 persona', [serie('serie de sede', 'KC', 'Champions Club', 1)]),
    c('camino', 'Hospitalidad', 'Camino a la final (semifinales y final), Trophy Lounge, 1 persona', [serie('camino a la final', 'Semifinales y final', 'Trophy Lounge', 1)]),
    c('multipartido', 'Hospitalidad', 'Serie multipartido (Estados Unidos y la final), VIP, 1 persona', [serie('serie multipartido', 'Estados Unidos y la final', 'VIP', 1)]),
    c('hosp_y_boletos', 'Hospitalidad', 'El mismo partido en Filadelfia: 2 de hospitalidad VIP y 2 boletos Cat 1',
      [hosp(en('PHI', 0), 'VIP', 2), ind(en('PHI', 0), C1, ALE, 2)]),
    c('rechazo_aprobado', 'Pagos', 'Tarjeta rechazada y aprobada con otra: Atlanta y Houston, 2 boletos Cat 2 en cada uno',
      [ind(en('ATL', 2), C2, ALE, 2), ind(en('HOU', 1), C2, ALE, 2)], ['rechazada', 'aprobada']),
    c('dos_rechazos', 'Pagos', 'Dos pagos rechazados y el tercero aprobado: 3 boletos Cat 3 en Seattle', [ind(en('SEA', 0), C3, ULT, 3)], ['rechazada', 'rechazada', 'aprobada']),
    c('expirada', 'Pagos', 'Orden sin pagar que expira: sus asientos vuelven a estar disponibles', [ind(en('BOS', 1), C1, ALE, 2)], ['expirada'], 'B'),
    c('expirada_rechazo', 'Pagos', 'Pago rechazado y la orden expira: boleto de equipo Colombia', [equipo('Colombia', C3, ANT, 1)], ['rechazada', 'expirada']),
    c('cancelada', 'Pagos', 'Orden cancelada por el comprador antes de pagar', [ind(en('VAN', 0), C2, ULT, 4)], ['cancelada']),
    c('recompra', 'Pagos', 'La cuenta de la orden expirada compra el mismo partido una hora después y le tocan los asientos liberados',
      [ind(en('BOS', 1), C1, ALE, 2)], ['aprobada'], 'B', ['expirada', HORA]),
    c('cuenta_a1', 'Misma cuenta, varias órdenes', 'Cuenta A, 1.ª orden: preventa Visa en Dallas', [ind(en('DAL', 0), C2, VISA, 2)], ['aprobada'], 'A'),
    c('cuenta_a2', 'Misma cuenta, varias órdenes', 'Cuenta A, 2.ª orden: sorteo aleatorio en Monterrey', [ind(en('MTY', 1), C3, ALE, 2)], ['aprobada'], 'A'),
    c('cuenta_a3', 'Misma cuenta, varias órdenes', 'Cuenta A, 3.ª orden: última hora en Los Ángeles', [ind(en('LA', 2), C1, ULT, 1)], ['aprobada'], 'A'),
  ];

  const ordenes = [];
  const compartidas = new Map();
  for (const caso of casos) {
    if (!cabe(caso.lineas)) throw new Error('No caben los asientos del caso: ' + caso.desc);
    aparta(caso.lineas);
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
  for (const id of compartidas.values()) {
    const suyas = ordenes.filter(o => o.cuenta === id).sort((a, b) => casos.findIndex(x => x.id === a.id) - casos.findIndex(x => x.id === b.id));
    suyas.forEach((o, i) => { if (i > 0 && o.ms <= suyas[i - 1].ms) throw new Error('Fechas de la cuenta compartida fuera de orden'); });
  }

  // Relleno al azar hasta completar los boletos: 2 o 3 partidos en sedes distintas, en la misma fase, y a veces
  // hospitalidad de otro partido; algunas con un pago rechazado antes del aprobado
  const pagada = o => o.pagos[o.pagos.length - 1] === 'aprobada';
  let total = ordenes.filter(pagada).reduce((s, o) => s + boletosDe(o.lineas), 0);
  if (total > V.boletos) throw new Error(`Los casos explícitos ya dan ${total} boletos (meta ${V.boletos})`);
  const pesos = obj => { const e = Object.entries(obj).filter(([k]) => !k.startsWith('_')); let x = azar(); for (const [k, w] of e) if ((x -= w) < 0) return k; return e[e.length - 1][0]; };
  const elige = lista => lista[Math.floor(azar() * lista.length)];
  const estadios = [...new Set(partidos.map(p => p.estadio))];
  const lineaAzar = (p, fase, max) => {
    const cats = [...p.asientos.keys()].filter(x => x.startsWith('Categoría'));
    return ind(p.num, elige(cats), fase, 1 + Math.floor(azar() * max));
  };
  for (let intentos = 0; total < V.boletos; intentos++) {
    if (intentos > 100000) throw new Error(`El relleno se quedó en ${total} boletos`);
    const falta = V.boletos - total;
    const fase = pesos(V.fases_relleno);
    let lineas;
    if (falta <= 3) lineas = [{ ...lineaAzar(elige(partidos), fase, 1), cantidad: falta }];
    else {
      const n = azar() < V.relleno_tres_partidos ? 3 : 2;
      const sedes = [];
      while (sedes.length < n) { const s = elige(estadios); if (!sedes.includes(s)) sedes.push(s); }
      lineas = sedes.map(s => lineaAzar(elige(partidos.filter(p => p.estadio === s)), fase, 3));
      if (azar() < V.relleno_hospitalidad) lineas.push(hosp(elige(partidos).num, elige(NIVELES), 1 + Math.floor(azar() * 2)));
    }
    if (boletosDe(lineas) > falta) continue;
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta || !cabe(lineas)) continue;
    aparta(lineas);
    const ms = Math.floor((desde + azar() * (hasta - desde)) / 1000) * 1000;
    ordenes.push({ id: null, caso: null, grupo: 'Relleno', desc: null, lineas, cuenta: cuentaCualquiera(ms), ms,
      pagos: azar() < V.relleno_rechazo ? ['rechazada', 'aprobada'] : ['aprobada'] });
    total += boletosDe(lineas);
  }

  // Número de orden = orden de llegada (fecha); el folio sale de ese número
  ordenes.sort((a, b) => a.ms - b.ms || a.cuenta - b.cuenta);
  ordenes.forEach((o, i) => { o.orden = i + 1; o.fecha = textoFecha(o.ms); });

  // Pasos de pago: cada intento es una transacción con su método (de los bancos del país de la cuenta; en la preventa
  // Visa solo Visa) y número de operación de 12 dígitos sin repetir; un rechazo se reintenta con otra tarjeta. La orden
  // expira 20 minutos después de su último paso y el comprador la cancela de 3 a 7 minutos después.
  const azarOp = generador(V.semilla + 1), operaciones = new Set();
  const doce = () => { let x; do x = String(Math.floor(azarOp() * 1e6)).padStart(6, '0') + String(Math.floor(azarOp() * 1e6)).padStart(6, '0'); while (operaciones.has(x)); operaciones.add(x); return x; };
  for (const o of ordenes) {
    const visa = o.lineas.some(l => l.fase === VISA);
    const opciones = metodos.filter(m => m.pais === paisDe.get(o.cuenta) && (!visa || m.nombre === 'Visa'));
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
    }
    o.estado = { aprobada: 'pagada', expirada: 'expirada', cancelada: 'cancelada' }[o.pagos[o.pagos.length - 1]];
    if (!o.estado) throw new Error(`Orden ${o.orden}: termina sin pago aprobado ni cierre`);
  }
  const deCaso = new Map(ordenes.filter(o => o.id).map(o => [o.id, o]));

  // Movimientos sobre boletos de los casos: [descripción, caso, línea (su primer partido), n.º de boleto de esa orden en
  // ese partido, pasos: [tipo, monto, días después del pago o del paso anterior, respuesta]]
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
  for (const [desc, id, linea, boleto, pasos] of planMov) {
    const o = deCaso.get(id);
    if (!o || o.estado !== 'pagada' || !o.lineas[linea]) throw new Error(`Movimiento sin boleto: ${desc}`);
    const num = o.lineas[linea].partidos[0];
    const inicio = porNum.get(num).inicio;
    let dueno = o.cuenta, ms = o.pasos[o.pasos.length - 1].ms;
    for (const [tipo, monto, dias, respuesta] of pasos) {
      ms += dias * DIA;
      if (ms >= inicio - HORA) throw new Error(`Movimiento después del partido: ${desc}`);
      let destino;
      do destino = cuentaCualquiera(ms); while (destino === dueno);
      movimientos.push({ movimiento: movimientos.length + 1, desc, orden: o.orden, partido: num, boleto, tipo, monto, fecha: textoFecha(ms), destino, respuesta });
      if (respuesta === 'aceptada') dueno = destino;
    }
  }

  return { ordenes, movimientos, boletos: total };
}

// Texto corto de una línea (para el catálogo de casos)
function describirLinea(l) {
  const partidos = l.partidos.map(n => 'M' + n).join(', ');
  if (l.tipo === 'individual') return `${l.cantidad} × ${l.categoria} M${l.partidos[0]} (${CORTA[l.fase]})`;
  return `${l.cantidad} × ${l.tipo} ${l.clave.replace('Estadio ', '')}, ${l.categoria} (${CORTA[l.fase]}; ${partidos})`;
}

// Catálogo en Markdown de las órdenes y movimientos de prueba (pruebas/casos_venta.md)
function catalogoCasos(ordenes, movimientos, detalleModelo) {
  const folio = n => 'FWC26-' + String(n).padStart(8, '0');
  const fila = c => `| ${c.join(' | ')} |`;
  const pago = p => (p.metodo ? `${p.paso} (${p.metodo.nombre} ${p.metodo.emisor}${p.terminacion ? ' ···' + p.terminacion : ''})` : p.paso);
  const lineas = [
    '# Órdenes de prueba de la venta',
    '',
    'Generado por `node scraper/scrapear.js` (scraper/casos_venta.js).',
    '',
    ...detalleModelo,
    '- **Pagos**: cada intento es una transacción; un rechazo se reintenta con otra tarjeta. Una orden sin pago aprobado expira o se cancela y sus asientos vuelven a estar disponibles.',
    '',
    fila(['Orden', 'Folio', 'Caso', 'Grupo', 'Cuenta', 'Fecha', 'Estado', 'Pagos', 'Boletos', 'Qué se compró']),
    fila(['---:', '---', '---:', '---', '---:', '---', '---', '---', '---:', '---']),
  ];
  for (const o of ordenes) {
    const bol = o.estado === 'pagada' ? o.lineas.reduce((s, l) => s + l.cantidad * l.partidos.length, 0) : 0;
    const que = (o.desc ? `**${o.desc}.** ` : '') + o.lineas.map(describirLinea).join('; ');
    lineas.push(fila([o.orden, folio(o.orden), o.caso ?? '', o.grupo, o.cuenta, o.fecha, o.estado, o.pasos.map(pago).join(' → '), bol, que]));
  }
  lineas.push('', '## Movimientos de prueba', '',
    fila(['Movimiento', 'Orden', 'Partido', 'Boleto de la orden en ese partido', 'Tipo', 'Monto', 'Fecha', 'Cuenta destino', 'Respuesta', 'Caso']),
    fila(['---:', '---:', '---', '---:', '---', '---:', '---', '---:', '---', '---']));
  for (const m of movimientos)
    lineas.push(fila([m.movimiento, m.orden, 'M' + m.partido, m.boleto, m.tipo, m.monto, m.fecha, m.destino, m.respuesta, m.desc]));
  return lineas.join('\n') + '\n';
}

module.exports = { generarCasos, describirLinea, catalogoCasos, NIVELES };
