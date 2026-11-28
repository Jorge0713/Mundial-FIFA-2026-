// Datos inventados de la venta de boletos (no hay datos públicos). Todo sale de un generador
// con semilla fija, así que cada corrida del scraper produce exactamente los mismos datos.
// Reglas simuladas (decididas con el usuario):
// - Solo se vende en la "Venta de última hora", con asiento exacto.
// - Cada asiento existe una vez por estadio; su disponibilidad en un partido la da el boleto.
// - Bloque_categoria: una categoría por bloque y partido.
// - Máximo 4 boletos por cuenta y partido, y 40 por cuenta en todo el torneo.
// - Movimiento solo registra transferencias y reventas entre cuentas (los boletos de
//   hospitalidad no se transfieren ni se revenden).

const FILAS = 20, ASIENTOS_POR_FILA = 25, POR_BLOQUE = FILAS * ASIENTOS_POR_FILA;
const ZONAS = ['Lateral principal', 'Lateral opuesta', 'Cabecera norte', 'Cabecera sur'];
const INGRESO = { 'Lateral principal': 'A/B', 'Lateral opuesta': 'E/F', 'Cabecera norte': 'C/D', 'Cabecera sur': 'G/H' };
const GRADAS = [['Baja', 1, 0.40], ['Media', 2, 0.25], ['Alta', 3, 0.35]];
// Categoría de cada bloque según grada y lado (laterales más caras que cabeceras)
const CATEGORIA_BLOQUE = { Baja: [1, 2], Media: [2, 3], Alta: [3, 4] };
// Precios en USD (precio de la categoría 4 por ronda, y multiplicador por categoría)
const PRECIO_RONDA = { 1: 120, 2: 220, 3: 330, 4: 550, 5: 950, 6: 420, 7: 1600 };
const FACTOR_CATEGORIA = { 1: 3.0, 2: 2.0, 3: 1.4, 4: 1.0 };
// Hospitalidad: precio por persona de "Partido individual" en fase de grupos, por nivel
const PRECIO_NIVEL = { 'Pitchside Lounge': 3500, 'VIP': 2800, 'Trophy Lounge': 2200, 'Champions Club': 1800, 'FIFA Pavilion': 1350 };
const FACTOR_RONDA_HOSP = { 1: 1, 2: 1.3, 3: 1.6, 4: 2.2, 5: 3.2, 6: 1.8, 7: 4.5 };
const CUENTAS = 400, ORDENES = 1500, MOVIMIENTOS = 250;
const INICIO_VENTA = Date.UTC(2026, 3, 1, 10, 0, 0); // 1 de abril de 2026, 10:00

const NOMBRES = ['José', 'María', 'Juan', 'Ana', 'Luis', 'Sofía', 'Carlos', 'Valeria', 'Miguel', 'Fernanda', 'Diego', 'Camila',
  'Jorge', 'Daniela', 'Ricardo', 'Gabriela', 'Alejandro', 'Mariana', 'Andrés', 'Paola', 'James', 'Emily', 'Michael', 'Olivia',
  'David', 'Emma', 'Daniel', 'Ava', 'Matthew', 'Mia', 'Liam', 'Chloe', 'Noah', 'Sarah', 'Ethan', 'Jessica', 'Kevin', 'Laura', 'Brian', 'Megan'];
const APELLIDOS = ['García', 'Hernández', 'López', 'Martínez', 'González', 'Pérez', 'Rodríguez', 'Sánchez', 'Ramírez', 'Torres',
  'Flores', 'Rivera', 'Gómez', 'Díaz', 'Cruz', 'Morales', 'Reyes', 'Jiménez', 'Ruiz', 'Vargas', 'Smith', 'Johnson', 'Williams',
  'Brown', 'Jones', 'Miller', 'Davis', 'Wilson', 'Anderson', 'Taylor', 'Thomas', 'Moore', 'Martin', 'Thompson', 'White', 'Clark',
  'Lewis', 'Walker', 'Young', 'Tremblay'];
const CALLES = ['Avenida Juárez', 'Calle Hidalgo', 'Avenida Reforma', 'Calle Morelos', 'Avenida Insurgentes', 'Calle Madero',
  'Main Street', 'Oak Avenue', 'Maple Street', 'Sunset Boulevard', 'Elm Street', 'Queen Street', 'King Street', 'Pine Road'];
// [ciudad, lada, prefijo del código postal o formato canadiense]
const CIUDADES = [['Ciudad de México', '+52 55', '0'], ['Guadalajara', '+52 33', '44'], ['Monterrey', '+52 81', '64'],
  ['Puebla', '+52 222', '72'], ['Xalapa', '+52 228', '91'], ['Los Ángeles', '+1 213', '900'], ['Houston', '+1 713', '770'],
  ['Dallas', '+1 214', '752'], ['Miami', '+1 305', '331'], ['Nueva York', '+1 212', '100'], ['Toronto', '+1 416', 'M5V'],
  ['Vancouver', '+1 604', 'V6B']];

function generador(semilla) { // mulberry32
  let a = semilla >>> 0;
  return () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}

const redondear5 = v => Math.round(v / 5) * 5;
const fechaHora = ms => new Date(ms).toISOString().slice(0, 19).replace('T', ' ');
const sinAcentos = s => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z]/g, '');

// estadios: [{ id, nombre_fifa, capacidad_fifa }]; partidos: [{ id, fecha 'AAAA-MM-DD', estadio_id, ronda_id }]
// catalogos: { categorias: [nombre], niveles: [nombre], paquetes: [nombre], fases: [nombre], versiones: { nivel: [version] } }
function simular({ estadios, partidos, catalogos }) {
  const azar = generador(2026);
  const entero = (a, b) => a + Math.floor(azar() * (b - a + 1));
  const elegir = lista => lista[Math.floor(azar() * lista.length)];
  const idDe = (lista, nombre) => { const i = lista.indexOf(nombre); if (i < 0) throw new Error(`No existe "${nombre}" en el catálogo`); return i + 1; };
  const faseUltimaHora = idDe(catalogos.fases, 'Venta de última hora');

  // Bloque: grada baja (1xx), media (2xx) y alta (3xx); los lados se reparten en orden
  const bloque = [], bloquesDe = new Map();
  for (const e of estadios) {
    const n = Math.floor(e.capacidad_fifa / POR_BLOQUE);
    const cuenta = [Math.round(n * GRADAS[0][2]), Math.round(n * GRADAS[1][2])];
    cuenta.push(n - cuenta[0] - cuenta[1]);
    const suyos = [];
    GRADAS.forEach(([grada, nivel], g) => {
      for (let k = 0; k < cuenta[g]; k++) {
        const zona = ZONAS[k % ZONAS.length];
        const id = bloque.length + 1;
        bloque.push([id, e.id, String(nivel * 100 + k + 1), INGRESO[zona], zona, grada]);
        suyos.push({ id, zona, grada, categoria: CATEGORIA_BLOQUE[grada][zona.startsWith('Lateral') ? 0 : 1] });
      }
    });
    bloquesDe.set(e.id, suyos);
  }
  const asientoId = (bloqueId, fila, numero) => (bloqueId - 1) * POR_BLOQUE + (fila - 1) * ASIENTOS_POR_FILA + numero;
  const asientoSql = [
    'INSERT INTO asiento (asiento_id, bloque_id, fila, numero)',
    `SELECT (b.bloque_id - 1) * ${POR_BLOQUE} + (f.n - 1) * ${ASIENTOS_POR_FILA} + a.n, b.bloque_id, chr(64 + f.n), a.n`,
    'FROM bloque b',
    `CROSS JOIN generate_series(1, ${FILAS}) AS f(n)`,
    `CROSS JOIN generate_series(1, ${ASIENTOS_POR_FILA}) AS a(n)`,
    'ORDER BY 1;',
    '',
    "SELECT setval(pg_get_serial_sequence('asiento', 'asiento_id'), (SELECT MAX(asiento_id) FROM asiento));",
    '',
  ].join('\n');

  // Bloque_categoria: cada bloque del estadio, en cada partido que se juega ahí
  const bloque_categoria = [], bcDe = new Map(); // partido -> [{ id, bloque, categoria, zona, grada }]
  for (const p of partidos) {
    const lista = [];
    for (const b of bloquesDe.get(p.estadio_id)) {
      const id = bloque_categoria.length + 1;
      bloque_categoria.push([id, b.id, p.id, b.categoria]);
      lista.push({ id, bloque: b.id, categoria: b.categoria, zona: b.zona, grada: b.grada });
    }
    bcDe.set(p.id, lista);
  }

  // Producto, Lista_precio (categorías 1 a 4 de cada partido) y Hospitalidad
  const producto = [], lista_precio = [], hospitalidad = [], hospitalidad_partido = [], prod = new Map();
  const nuevoProducto = (precio, datos) => { const id = producto.length + 1; producto.push([id, precio]); prod.set(id, { id, precio, ...datos }); return id; };
  for (const p of partidos)
    for (let c = 1; c <= 4; c++) {
      const id = nuevoProducto(redondear5(PRECIO_RONDA[p.ronda_id] * FACTOR_CATEGORIA[c]), { tipo: 'boleto', partidos: [p.id], categoria: c });
      lista_precio.push([id, p.id, c, faseUltimaHora, false]);
    }
  const precioHosp = (nivel, p) => redondear5(PRECIO_NIVEL[nivel] * FACTOR_RONDA_HOSP[p.ronda_id]);
  const hospedar = (nivel, paquete, version, nombre, lista, precio) => {
    const id = nuevoProducto(precio, { tipo: 'hospitalidad', partidos: lista.map(p => p.id) });
    hospitalidad.push([id, idDe(catalogos.niveles, nivel), idDe(catalogos.paquetes, paquete), version, nombre]);
    for (const p of lista) hospitalidad_partido.push([id, p.id]);
  };
  const final = partidos.find(p => p.ronda_id === 7);
  for (const p of partidos.filter(p => p !== final))
    for (const nivel of catalogos.niveles)
      for (const version of catalogos.versiones[nivel])
        hospedar(nivel, 'Partido individual', version, `${nivel}${version === 'plus' ? ' Plus' : ''} - Partido individual - M${p.id}`, [p],
          redondear5(precioHosp(nivel, p) * (version === 'plus' ? 1.25 : 1)));
  for (const e of estadios) {
    const suyos = partidos.filter(p => p.estadio_id === e.id);
    hospedar('Champions Club', 'Serie de sede', 'estandar', `Champions Club - Serie de sede - ${e.nombre_fifa}`, suyos,
      redondear5(suyos.reduce((s, p) => s + precioHosp('Champions Club', p), 0) * 0.9));
  }
  const camino = partidos.filter(p => p.ronda_id === 5 || p.ronda_id === 7);
  hospedar('Pitchside Lounge', 'Camino a la final', 'estandar', 'Pitchside Lounge - Camino a la final', camino,
    redondear5(camino.reduce((s, p) => s + precioHosp('Pitchside Lounge', p), 0) * 0.9));

  // Cuenta
  const cuenta = [];
  for (let i = 1; i <= CUENTAS; i++) {
    const nombre = elegir(NOMBRES), apellido = elegir(APELLIDOS), [ciudad, lada, cp] = elegir(CIUDADES);
    const codigo = /^[A-Z]/.test(cp) ? `${cp} ${entero(1, 9)}${String.fromCharCode(65 + entero(0, 25))}${entero(1, 9)}` : (cp + String(entero(0, 10 ** (5 - cp.length) - 1)).padStart(5 - cp.length, '0'));
    const nacimiento = new Date(Date.UTC(1958, 0, 1) + Math.floor(azar() * (Date.UTC(2007, 11, 31) - Date.UTC(1958, 0, 1)))).toISOString().slice(0, 10);
    cuenta.push([i, `${sinAcentos(nombre)}.${sinAcentos(apellido)}${i}@correo.com`, nombre, apellido, nacimiento,
      `${lada} ${entero(100, 999)} ${entero(1000, 9999)}`, `${elegir(CALLES)} ${entero(1, 2999)}`, codigo, ciudad]);
  }

  // Orden, Detalle_orden y Boleto
  const fechaDe = new Map(partidos.map(p => [p.id, Date.UTC(...p.fecha.split('-').map((v, i) => (i === 1 ? +v - 1 : +v)))]));
  const ocupado = new Set(); // `${bloque_categoria_id}-${asiento_id}`
  const porCuentaPartido = new Map(), porCuenta = new Map();
  const productos = [...prod.values()];
  const boletosProd = productos.filter(p => p.tipo === 'boleto'), hospProd = productos.filter(p => p.tipo === 'hospitalidad');
  // Busca `k` asientos juntos (misma fila) libres en un bloque de la categoría pedida
  const buscarAsientos = (partido, categoria, k, soloPrincipal) => {
    const lista = bcDe.get(partido).filter(b => b.categoria === categoria && (!soloPrincipal || (b.grada === 'Baja' && b.zona === 'Lateral principal')));
    for (let intento = 0; intento < 40 && lista.length; intento++) {
      const bc = elegir(lista), fila = entero(1, FILAS), inicio = entero(1, ASIENTOS_POR_FILA - k + 1);
      const ids = [];
      for (let n = inicio; n < inicio + k; n++) ids.push(asientoId(bc.bloque, fila, n));
      if (ids.every(a => !ocupado.has(`${bc.id}-${a}`))) return ids.map(a => ({ bc: bc.id, asiento: a }));
    }
    return null;
  };
  const ordenes = [];
  for (let i = 0; i < ORDENES; i++) {
    const cu = entero(1, CUENTAS);
    const primero = azar() < 0.12 ? elegir(hospProd) : elegir(boletosProd);
    const limite = Math.min(...primero.partidos.map(p => fechaDe.get(p))) - 24 * 3600e3;
    if (limite <= INICIO_VENTA) continue;
    const momento = INICIO_VENTA + Math.floor(azar() * (limite - INICIO_VENTA));
    const lineas = [primero];
    if (azar() < 0.2) {
      const otros = boletosProd.filter(p => p !== primero && fechaDe.get(p.partidos[0]) - 24 * 3600e3 > momento);
      if (otros.length) lineas.push(elegir(otros));
    }
    const detalles = [];
    for (const pr of lineas) {
      const k = pr.tipo === 'hospitalidad' ? entero(1, 2) : elegir([1, 1, 2, 2, 2, 3, 4, 4]);
      const total = k * pr.partidos.length;
      if ((porCuenta.get(cu) || 0) + total > 40) continue;
      if (pr.partidos.some(pt => (porCuentaPartido.get(`${cu}-${pt}`) || 0) + k > 4)) continue;
      const asignados = [];
      let ok = true;
      for (const pt of pr.partidos) {
        const sitios = pr.tipo === 'hospitalidad' ? buscarAsientos(pt, 1, k, true) : buscarAsientos(pt, pr.categoria, k, false);
        if (!sitios) { ok = false; break; }
        asignados.push(...sitios);
      }
      if (!ok) continue;
      for (const s of asignados) ocupado.add(`${s.bc}-${s.asiento}`);
      porCuenta.set(cu, (porCuenta.get(cu) || 0) + total);
      for (const pt of pr.partidos) porCuentaPartido.set(`${cu}-${pt}`, (porCuentaPartido.get(`${cu}-${pt}`) || 0) + k);
      detalles.push({ producto: pr, cantidad: k, asientos: asignados });
    }
    if (detalles.length) ordenes.push({ cuenta: cu, momento, detalles });
  }
  ordenes.sort((a, b) => a.momento - b.momento);
  const orden = [], detalle_orden = [], boleto = [], boletoInfo = [];
  for (const o of ordenes) {
    const oid = orden.length + 1;
    orden.push([oid, o.cuenta, fechaHora(o.momento), `FWC26-${String(oid).padStart(6, '0')}`]);
    for (const d of o.detalles) {
      const did = detalle_orden.length + 1;
      detalle_orden.push([did, oid, d.producto.id, d.cantidad, d.producto.precio]);
      for (const s of d.asientos) {
        const bid = boleto.length + 1;
        boleto.push([bid, did, s.bc, s.asiento]);
        const pv = bloque_categoria[s.bc - 1][2];
        boletoInfo.push({ id: bid, cuenta: o.cuenta, momento: o.momento, partido: pv, tipo: d.producto.tipo, precio: d.producto.precio });
      }
    }
  }

  // Movimiento: transferencias y reventas de boletos normales, antes del partido
  const movs = [], usados = new Set();
  const candidatos = boletoInfo.filter(b => b.tipo === 'boleto');
  const otraCuenta = c => { let d; do d = entero(1, CUENTAS); while (d === c); return d; };
  for (let intento = 0; movs.length < MOVIMIENTOS && intento < MOVIMIENTOS * 20; intento++) {
    const b = elegir(candidatos);
    if (usados.has(b.id)) continue;
    const limite = fechaDe.get(b.partido) - 24 * 3600e3;
    let desde = b.momento + 3600e3, origen = b.cuenta;
    if (limite - desde < 3600e3) continue;
    usados.add(b.id);
    for (let paso = 0; paso < 2; paso++) {
      const momento = desde + Math.floor(azar() * (limite - desde));
      const tipo = azar() < 0.7 ? 'transferencia' : 'reventa';
      const estado = azar() < 0.85 ? 'aceptada' : 'rechazada';
      const destino = otraCuenta(origen);
      movs.push({ boleto: b.id, origen, destino, tipo, estado, monto: tipo === 'reventa' ? Math.round(b.precio * (0.9 + azar() * 0.7) * 100) / 100 : null, momento });
      if (estado !== 'aceptada' || azar() > 0.25 || limite - momento < 2 * 3600e3) break;
      origen = destino; desde = momento + 3600e3;
    }
  }
  movs.sort((a, b) => a.momento - b.momento);
  const movimiento = movs.map((m, i) => [i + 1, m.boleto, m.origen, m.destino, m.tipo, m.estado, m.monto, fechaHora(m.momento)]);

  return { bloque, asientoSql, totalAsientos: bloque.length * POR_BLOQUE, bloque_categoria, producto, lista_precio, hospitalidad,
    hospitalidad_partido, cuenta, orden, detalle_orden, boleto, movimiento };
}

module.exports = { simular };
