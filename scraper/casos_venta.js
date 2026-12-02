// Casos de prueba de la venta (fuentes/venta.json). Cada línea dice qué se compra: tipo de boleto, partidos,
// categoría, fase y cantidad. Los casos explícitos cubren las combinaciones de la prueba de escritorio; el resto
// son órdenes al azar con semilla fija. También define los movimientos. Lo usa venta.js.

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
const VISA = 'Sorteo preferente de Visa', ANT = 'Sorteo anticipado', ALE = 'Sorteo aleatorio', ULT = 'Venta de última hora', HOSP = 'Hospitalidad';
const NIVELES = ['Pitchside Lounge', 'VIP', 'Trophy Lounge', 'Champions Club', 'FIFA Pavilion'];
const CORTA = { [VISA]: 'Visa', [ANT]: 'anticipado', [ALE]: 'aleatorio', [ULT]: 'última hora', [HOSP]: 'hospitalidad' };
const textoFecha = ms => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');

// partidos: [{ num, inicio (ms, hora local escrita como UTC), ronda, estadio, local, visitante ({ codigo, nombre } o null),
//              asientos: Map categoría -> asientos de la muestra }]
// fases: catálogo fase_venta; cuentas: filas de generarCuentas; anfitriones: códigos FIFA de los anfitriones
function generarCasos(V, partidos, fases, cuentas, anfitriones) {
  const azar = generador(V.semilla);
  const porNum = new Map(partidos.map(p => [p.num, p]));
  const faseDe = new Map(fases.map(f => [f.nombre, f]));

  // Partidos de cada paquete, con las mismas reglas que precios.js (cada rama comprueba que coincidan)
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
    if (l.length < 2) throw new Error('Abono de estadio sin partidos: ' + estadio);
    return l;
  };
  const serieSede = estadio => partidos.filter(p => p.estadio === estadio && p.num !== final).map(p => p.num);
  const usa = grupos.filter(p => [p.local, p.visitante].some(e => e && e.codigo === 'USA')).map(p => p.num);
  const semis = partidos.filter(p => p.ronda === 'Semifinales').map(p => p.num);

  const ind = (num, categoria, fase, cantidad) => ({ tipo: 'individual', clave: `M${num}`, partidos: [num], categoria, fase, cantidad });
  const equipo = (sel, categoria, fase, cantidad) => ({ tipo: 'equipo', clave: sel, partidos: deSeleccion(sel), categoria, fase, cantidad });
  const estadio = (nombre, categoria, fase, cantidad) => ({ tipo: 'estadio', clave: nombre, partidos: abonoEstadio(nombre), categoria, fase, cantidad });
  const hosp = (num, categoria, cantidad) => ind(num, categoria, HOSP, cantidad);
  const serie = (tipo, clave, categoria, cantidad) => {
    const lista = tipo === 'serie de sede' ? serieSede(clave)
      : tipo === 'equipo' ? deSeleccion(clave)
      : tipo === 'serie multipartido' ? [...usa, final]
      : tipo === 'camino a la final' ? [...semis, final] : null;
    if (!lista) throw new Error('Tipo desconocido: ' + tipo);
    return { tipo, clave, partidos: lista, categoria, fase: HOSP, cantidad };
  };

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
  const rotacion = ['mastercard', 'visa', 'apple_pay', 'google_pay'];
  let turno = 0;
  const metodoPara = lineas => (lineas.some(l => l.fase === VISA) ? 'visa' : rotacion[turno++ % rotacion.length]);
  const fechaEn = lineas => {
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta) throw new Error('Sin fechas posibles para ' + JSON.stringify(lineas.map(l => l.clave)));
    return Math.floor((desde + (0.15 + 0.7 * azar()) * (hasta - desde)) / 1000) * 1000;
  };

  // Casos explícitos: [grupo, descripción, líneas, cuenta compartida opcional]
  const C1 = 'Categoría 1', C2 = 'Categoría 2', C3 = 'Categoría 3', C4 = 'Categoría 4';
  const casos = [
    ['1 línea · boleto de un partido', 'Inauguración, 1 boleto Cat 1 en la preventa Visa', [ind(1, C1, VISA, 1)]],
    ['1 línea · boleto de un partido', '4 boletos Cat 4 en el sorteo aleatorio', [ind(17, C4, ALE, 4)]],
    ['1 línea · boleto de un partido', '2 boletos Cat 1 Delantera en el sorteo anticipado', [ind(7, 'Categoría 1 Delantera', ANT, 2)]],
    ['1 línea · boleto de un partido', 'Octavos México vs Inglaterra, 2 boletos Cat 2 Delantera en última hora', [ind(92, 'Categoría 2 Delantera', ULT, 2)]],
    ['1 línea · boleto de un partido', '3 boletos Cat 3 Delantera en el sorteo aleatorio', [ind(36, 'Categoría 3 Delantera', ALE, 3)]],
    ['1 línea · boleto de un partido', 'La final, 2 boletos Cat 1 en última hora', [ind(104, C1, ULT, 2)]],
    ['1 línea · boleto de un partido', '1 boleto Cat 2 en la preventa Visa', [ind(51, C2, VISA, 1)]],
    ['1 línea · boleto de un partido', 'Dieciseisavos, 1 boleto Cat 3 en última hora', [ind(73, C3, ULT, 1)]],
    ['1 línea · hospitalidad de un partido', 'Pitchside Lounge, 2 personas', [hosp(19, 'Pitchside Lounge', 2)]],
    ['1 línea · hospitalidad de un partido', 'FIFA Pavilion, 1 persona', [hosp(22, 'FIFA Pavilion', 1)]],
    ['1 línea · hospitalidad de un partido', 'Cuartos de final, VIP, 4 personas', [hosp(97, 'VIP', 4)]],
    ['1 línea · hospitalidad de un partido', 'Juega un anfitrión (Canadá), Champions Club, 2 personas', [hosp(3, 'Champions Club', 2)]],
    ['1 línea · paquete de boletos', 'Boleto de equipo México Cat 1, 2 personas, preventa Visa', [equipo('México', C1, VISA, 2)]],
    ['1 línea · paquete de boletos', 'Boleto de equipo Argentina Cat 3, 1 persona, sorteo anticipado', [equipo('Argentina', C3, ANT, 1)]],
    ['1 línea · paquete de boletos', 'Boleto de estadio Ciudad de México Cat 2, 2 personas, preventa Visa', [estadio('Estadio Ciudad de México', C2, VISA, 2)]],
    ['1 línea · paquete de boletos', 'Boleto de estadio Toronto Cat 1, 4 personas, sorteo anticipado', [estadio('Estadio de Toronto', C1, ANT, 4)]],
    ['1 línea · paquete de boletos', 'Boleto de estadio Guadalajara (sin eliminatoria) Cat 3, 1 persona', [estadio('Estadio Guadalajara', C3, ANT, 1)]],
    ['1 línea · paquete de hospitalidad', 'Serie de sede Kansas City, Champions Club, 2 personas', [serie('serie de sede', 'Estadio Kansas City', 'Champions Club', 2)]],
    ['1 línea · paquete de hospitalidad', 'Sigue a tu selección Brasil, VIP, 2 personas', [serie('equipo', 'Brasil', 'VIP', 2)]],
    ['1 línea · paquete de hospitalidad', 'Serie multipartido (Estados Unidos y la final), Trophy Lounge, 1 persona', [serie('serie multipartido', 'Estados Unidos y la final', 'Trophy Lounge', 1)]],
    ['1 línea · paquete de hospitalidad', 'Camino a la final (semifinales y final), Pitchside Lounge, 2 personas', [serie('camino a la final', 'Semifinales y final', 'Pitchside Lounge', 2)]],
    ['2 líneas', 'Dos partidos de Uruguay en Miami, misma categoría y cantidad', [ind(13, C2, ALE, 2), ind(37, C2, ALE, 2)]],
    ['2 líneas', 'Dos partidos en Los Ángeles, distinta categoría y cantidad (1 y 3)', [ind(4, C1, ALE, 1), ind(15, C4, ALE, 3)]],
    ['2 líneas', 'Mismo partido en dos categorías: 2 en Cat 1 y 2 en Cat 3', [ind(66, C1, ALE, 2), ind(66, C3, ALE, 2)]],
    ['2 líneas', 'Mismo partido: 2 boletos Cat 2 y 2 de hospitalidad VIP', [ind(30, C2, ALE, 2), hosp(30, 'VIP', 2)]],
    ['2 líneas', 'Un partido en México (Monterrey) y otro en Canadá (Vancouver), última hora', [ind(12, C3, ULT, 2), ind(27, C3, ULT, 2)]],
    ['2 líneas', 'Boleto de un partido y hospitalidad de otro partido', [ind(9, C4, ANT, 1), hosp(42, 'Trophy Lounge', 1)]],
    ['3 líneas', 'Ejemplo del profe: los 3 partidos de México con 2, 2 y 3 boletos', [ind(1, C2, ANT, 2), ind(28, C2, ANT, 2), ind(53, C1, ANT, 3)]],
    ['3 líneas', 'Tres partidos en Boston, tres categorías y cantidades 1, 3 y 4', [ind(5, C1, ALE, 1), ind(18, C3, ALE, 3), ind(45, C4, ALE, 4)]],
    ['3 líneas', 'Mismo partido en tres categorías (1 boleto en cada una)', [ind(58, C1, ALE, 1), ind(58, C2, ALE, 1), ind(58, C3, ALE, 1)]],
    ['3 líneas', 'Dos boletos de partidos en Houston y hospitalidad de un tercero', [ind(10, C2, ULT, 2), ind(23, C2, ULT, 2), hosp(35, 'Champions Club', 2)]],
    ['3 líneas', 'Boleto de equipo Japón más dos boletos de eliminatoria', [equipo('Japón', C2, ANT, 2), ind(76, C3, ANT, 2), ind(88, C3, ANT, 1)]],
    ['4 líneas', 'Cuatro partidos distintos con 1, 2, 3 y 4 boletos', [ind(2, C1, ALE, 1), ind(39, C2, ALE, 2), ind(63, C3, ALE, 3), ind(84, C4, ALE, 4)]],
    ['4 líneas', 'Mismo partido en las 4 categorías (1 boleto en cada una)', [ind(61, C1, ULT, 1), ind(61, C2, ULT, 1), ind(61, C3, ULT, 1), ind(61, C4, ULT, 1)]],
    ['4 líneas', 'Boleto de equipo, boleto de estadio y dos boletos de un partido', [equipo('EE. UU.', C1, VISA, 1), estadio('Estadio Miami', C3, VISA, 2), ind(6, C2, VISA, 2), ind(20, C4, VISA, 1)]],
    ['4 líneas', 'Hospitalidad y boletos de dos partidos', [hosp(26, 'VIP', 2), hosp(31, 'Pitchside Lounge', 2), ind(26, C1, ULT, 2), ind(31, C1, ULT, 2)]],
    ['Paquetes combinados', 'Dos boletos de equipo en una orden (Francia e Inglaterra)', [equipo('Francia', C1, ANT, 2), equipo('Inglaterra', C2, ANT, 2)]],
    ['Paquetes combinados', 'Serie de hospitalidad (Sigue a Argentina) y boleto de un partido', [serie('equipo', 'Argentina', 'Champions Club', 2), ind(86, C2, ANT, 2)]],
    ['Paquetes combinados', 'Boleto de estadio Nueva York y serie de sede Filadelfia', [estadio('Estadio Nueva York/Nueva Jersey', C1, VISA, 2), serie('serie de sede', 'Estadio Filadelfia', 'FIFA Pavilion', 1)]],
    ['Misma cuenta, varias órdenes', 'Cuenta A, 1.ª orden: preventa Visa', [ind(16, C2, VISA, 2)], 'A'],
    ['Misma cuenta, varias órdenes', 'Cuenta A, 2.ª orden: sorteo aleatorio', [ind(40, C3, ALE, 2)], 'A'],
    ['Misma cuenta, varias órdenes', 'Cuenta A, 3.ª orden: última hora', [ind(82, C1, ULT, 1)], 'A'],
    ['Misma cuenta, varias órdenes', 'Cuenta B, mismo partido y categoría en el sorteo aleatorio', [ind(44, C4, ALE, 2)], 'B'],
    ['Misma cuenta, varias órdenes', 'Cuenta B, mismo partido y categoría otra vez en última hora (otro precio)', [ind(44, C4, ULT, 2)], 'B'],
    ['Paquetes iguales', 'El mismo boleto de equipo dos veces en una orden: se agregan boletos a los mismos detalles', [equipo('Colombia', C1, ANT, 1), equipo('Colombia', C1, ANT, 1)]],
    ['Paquetes iguales', 'El mismo boleto de equipo en dos categorías: detalles distintos', [equipo('España', C1, ANT, 1), equipo('España', C2, ANT, 2)]],
    ['Paquetes iguales', 'Boleto de estadio y boleto suelto del mismo partido, categoría y fase', [estadio('Estadio Monterrey', C2, VISA, 1), ind(abonoEstadio('Estadio Monterrey')[0], C2, VISA, 1)]],
    ['Paquetes iguales', 'El mismo boleto suelto dos veces en una orden', [ind(33, C1, ALE, 1), ind(33, C1, ALE, 2)]],
    ['1 línea · boleto de un partido', '6 boletos Cat 1 de un partido (sin límite de compra)', [ind(52, C1, ALE, 6)]],
    ['1 línea · hospitalidad de un partido', 'La final, FIFA Pavilion, 2 personas', [hosp(104, 'FIFA Pavilion', 2)]],
    ['1 línea · hospitalidad de un partido', 'Inauguración, VIP antes de la preventa Visa, 2 personas', [hosp(1, 'VIP', 2)]],
  ];

  const ordenes = [];
  const compartidas = new Map();
  casos.forEach(([grupo, desc, lineas, compartida], k) => {
    if (!cabe(lineas)) throw new Error('No caben los asientos del caso: ' + desc);
    aparta(lineas);
    const ms = fechaEn(lineas);
    let cuenta;
    if (compartida) {
      if (!compartidas.has(compartida)) {
        const fechas = casos.filter(c => c[3] === compartida).map(c => ventana(c[2])[0]);
        compartidas.set(compartida, cuentaNueva(Math.min(...fechas)));
      }
      cuenta = compartidas.get(compartida);
    } else cuenta = cuentaNueva(ms);
    ordenes.push({ caso: k + 1, grupo, desc, cuenta, ms, metodo: metodoPara(lineas), lineas });
  });
  // Las órdenes de una misma cuenta van en el orden de sus fases
  for (const id of compartidas.values()) {
    const suyas = ordenes.filter(o => o.cuenta === id);
    suyas.forEach((o, i) => { if (i > 0 && o.ms <= suyas[i - 1].ms) throw new Error('Fechas de la cuenta compartida fuera de orden'); });
  }

  // Relleno al azar: 1 o 2 líneas, boletos de un partido y algo de hospitalidad de un partido
  const pesos = obj => { const e = Object.entries(obj).filter(([k]) => !k.startsWith('_')); let x = azar(); for (const [k, w] of e) if ((x -= w) < 0) return k; return e[e.length - 1][0]; };
  const elige = lista => lista[Math.floor(azar() * lista.length)];
  const estadios = [...new Set(partidos.map(p => p.estadio))];
  const equipos = [...new Map(grupos.flatMap(p => [p.local, p.visitante]).filter(Boolean).map(e => [e.nombre, e])).values()];
  // Boleto de estadio o de equipo en las fases que lo venden; en las demás, un paquete de hospitalidad
  const paqueteAzar = fase => {
    const cantidad = 1 + Math.floor(azar() * 2), cat = elige([C1, C2, C3]), nivel = elige(NIVELES), x = azar();
    if (fase === VISA || fase === ANT) return x < 0.5 ? estadio(elige(estadios), cat, fase, cantidad) : equipo(elige(equipos).nombre, cat, fase, cantidad);
    if (x < 0.4) return serie('serie de sede', elige(estadios), nivel, cantidad);
    if (x < 0.8) return serie('equipo', elige(equipos.filter(e => !anfitriones.includes(e.codigo))).nombre, nivel, cantidad);
    return x < 0.9 ? serie('serie multipartido', 'Estados Unidos y la final', nivel, 1) : serie('camino a la final', 'Semifinales y final', nivel, 1);
  };
  for (let k = 0, intentos = 0; k < V.relleno; intentos++) {
    if (intentos > V.relleno * 500) throw new Error(`Solo cupieron ${k} órdenes de relleno`);
    const fase = pesos(V.fases_relleno);
    const lineas = [];
    const n = azar() < V.relleno_dos_lineas ? 2 : 1;
    for (let i = 0; i < n; i++) {
      const x = azar();
      if (x < V.relleno_hospitalidad) lineas.push(hosp(elige(partidos).num, elige(NIVELES), 1 + Math.floor(azar() * 2)));
      else if (x < V.relleno_hospitalidad + V.relleno_paquete) lineas.push(paqueteAzar(fase));
      else {
        const p = elige(partidos);
        const cats = [...p.asientos.keys()].filter(c => c.startsWith('Categoría'));
        lineas.push(ind(p.num, elige(cats), fase, 1 + Math.floor(azar() * 4)));
      }
    }
    if (n === 2 && JSON.stringify([lineas[0].tipo, lineas[0].clave, lineas[0].categoria, lineas[0].fase])
      === JSON.stringify([lineas[1].tipo, lineas[1].clave, lineas[1].categoria, lineas[1].fase])) continue;
    const [desde, hasta] = ventana(lineas);
    if (desde >= hasta || !cabe(lineas)) continue;
    aparta(lineas);
    const ms = Math.floor((desde + azar() * (hasta - desde)) / 1000) * 1000;
    ordenes.push({ caso: null, grupo: 'Relleno', desc: null, cuenta: cuentaCualquiera(ms), ms, metodo: metodoPara(lineas), lineas });
    k++;
  }

  // Número de orden = orden de llegada (fecha); el folio sale de ese número
  ordenes.sort((a, b) => a.ms - b.ms || a.cuenta - b.cuenta);
  ordenes.forEach((o, i) => { o.orden = i + 1; o.fecha = textoFecha(o.ms); });
  // Número de operación del pago: inventado, 12 dígitos sin repetir, con su propio generador para no mover lo demás
  const azarOp = generador(V.semilla + 1), operaciones = new Set();
  for (const o of ordenes) {
    do o.operacion = String(Math.floor(azarOp() * 1e6)).padStart(6, '0') + String(Math.floor(azarOp() * 1e6)).padStart(6, '0'); while (operaciones.has(o.operacion));
    operaciones.add(o.operacion);
  }
  const deCaso = new Map(ordenes.filter(o => o.caso).map(o => [o.caso, o]));

  // Movimientos sobre boletos de los casos: [caso, partido, n.º de boleto de esa orden en ese partido,
  // pasos: [tipo, monto, días después de la compra o del paso anterior, respuesta]]
  const movimientos = [];
  const planMov = [
    ['Transferencia aceptada', 24, 66, 1, [['transferencia', 0, 20, 'aceptada']]],
    ['Transferencia rechazada', 24, 66, 2, [['transferencia', 0, 25, 'rechazada']]],
    ['Transferencia pendiente', 2, 17, 1, [['transferencia', 0, 30, 'pendiente']]],
    ['Reventa aceptada', 6, 104, 1, [['reventa', 5200, 15, 'aceptada']]],
    ['Reventa rechazada y después transferencia aceptada', 6, 104, 2, [['reventa', 6000, 10, 'rechazada'], ['transferencia', 0, 5, 'aceptada']]],
    ['Reventa aceptada y segunda reventa aceptada (tres dueños)', 28, 53, 1, [['reventa', 900, 30, 'aceptada'], ['reventa', 1400, 40, 'aceptada']]],
    ['Reventa aceptada de un boleto de paquete (boleto de equipo, un partido)', 13, 28, 1, [['reventa', 750, 60, 'aceptada']]],
    ['Transferencia aceptada y después reventa pendiente', 29, 45, 2, [['transferencia', 0, 12, 'aceptada'], ['reventa', 380, 8, 'pendiente']]],
  ];
  for (const [desc, caso, num, boleto, pasos] of planMov) {
    const o = deCaso.get(caso);
    if (!o || !o.lineas.some(l => l.partidos.includes(num))) throw new Error(`Movimiento sin boleto: caso ${caso} M${num}`);
    const inicio = porNum.get(num).inicio;
    let dueno = o.cuenta, ms = o.ms;
    for (const [tipo, monto, dias, respuesta] of pasos) {
      ms += dias * DIA;
      if (ms >= inicio - HORA) throw new Error(`Movimiento después del partido: ${desc}`);
      let destino;
      do destino = cuentaCualquiera(ms); while (destino === dueno);
      movimientos.push({ movimiento: movimientos.length + 1, desc, orden: o.orden, partido: num, boleto, tipo, monto, fecha: textoFecha(ms), destino, respuesta });
      if (respuesta === 'aceptada') dueno = destino;
    }
  }

  return { ordenes, movimientos };
}

// Texto corto de una línea (para el catálogo de casos)
function describirLinea(l) {
  const partidos = l.partidos.map(n => 'M' + n).join(', ');
  if (l.tipo === 'individual') return `${l.cantidad} × ${l.categoria} M${l.partidos[0]} (${CORTA[l.fase]})`;
  return `${l.cantidad} × ${l.tipo} ${l.clave.replace('Estadio ', '')}, ${l.categoria} (${CORTA[l.fase]}; ${partidos})`;
}

// Catálogo en Markdown de las órdenes y movimientos de prueba (pruebas/casos_venta.md)
function catalogoCasos(ordenes, movimientos) {
  const folio = n => 'FWC26-' + String(n).padStart(8, '0');
  const fila = c => `| ${c.join(' | ')} |`;
  const lineas = [
    '# Órdenes de prueba de la venta',
    '',
    'Generado por `node scraper/scrapear.js` (scraper/casos_venta.js).',
    '',
    '- **Detalles**: uno por partido, paquete y oferta; repetir la misma compra en una orden agrega boletos al mismo detalle.',
    '- **Boletos**: un boleto por asiento (cantidad x partidos).',
    '',
    fila(['Orden', 'Folio', 'Caso', 'Grupo', 'Cuenta', 'Fecha', 'Pago', 'Operación', 'Detalles', 'Boletos', 'Qué se compró']),
    fila(['---:', '---', '---:', '---', '---:', '---', '---', '---', '---:', '---:', '---']),
  ];
  for (const o of ordenes) {
    const det = new Set(o.lineas.flatMap(l => l.partidos.map(n => [l.tipo, l.tipo === 'individual' ? '' : l.clave, n, l.categoria, l.fase].join('|')))).size;
    const bol = o.lineas.reduce((s, l) => s + l.cantidad * l.partidos.length, 0);
    const que = (o.desc ? `**${o.desc}.** ` : '') + o.lineas.map(describirLinea).join('; ');
    lineas.push(fila([o.orden, folio(o.orden), o.caso ?? '', o.grupo, o.cuenta, o.fecha, o.metodo, o.operacion, det, bol, que]));
  }
  lineas.push('', '## Movimientos de prueba', '',
    fila(['Movimiento', 'Orden', 'Partido', 'Boleto de la orden en ese partido', 'Tipo', 'Monto', 'Fecha', 'Cuenta destino', 'Respuesta', 'Caso']),
    fila(['---:', '---:', '---', '---:', '---', '---:', '---', '---:', '---', '---']));
  for (const m of movimientos)
    lineas.push(fila([m.movimiento, m.orden, 'M' + m.partido, m.boleto, m.tipo, m.monto, m.fecha, m.destino, m.respuesta, m.desc]));
  return lineas.join('\n') + '\n';
}

module.exports = { generarCasos, describirLinea, catalogoCasos, NIVELES };
