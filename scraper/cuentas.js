// Cuentas de compradores generadas a partir de fuentes/cuentas.json (no son personas reales).
// Generador pseudoaleatorio con semilla fija: cada corrida da exactamente las mismas cuentas.
// Lo usa scrapear.js, que las escribe en varios archivos (el total no cabe en uno solo para GitHub).

function generador(semilla) { // mulberry32
  let a = semilla >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const sinAcentos = s => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[^a-z]/g, '');

function eligePorPeso(opciones, pesoTotal, azarAficion) {
  let restante = azarAficion() * pesoTotal;
  for (const [nombre, peso] of opciones) {
    if (restante < peso) return nombre;
    restante -= peso;
  }
  return opciones[opciones.length - 1][0];
}

function generarCuentas(C) {
  for (const { pais, aficionados } of C.paises) {
    if (!Array.isArray(aficionados) || aficionados.length === 0) {
      throw new Error(`cuentas.json: falta una lista no vacía de aficionados para ${pais}`);
    }
    for (const opcion of aficionados) {
      if (!Array.isArray(opcion) || !Number.isFinite(opcion[1]) || opcion[1] <= 0) {
        throw new Error(`cuentas.json: cada selección de aficionados para ${pais} debe tener un peso positivo`);
      }
    }
  }
  const azar = generador(C.semilla);
  const azarAficion = generador(C.semilla + 1);
  const elige = lista => lista[Math.floor(azar() * lista.length)];
  const entre = (a, b) => a + Math.floor(azar() * (b - a + 1));
  const desde = Date.parse(C.nacimiento_desde + 'T00:00:00Z'), hasta = Date.parse(C.nacimiento_hasta + 'T00:00:00Z');
  const dias = Math.floor((hasta - desde) / 86400000);

  // cuántas de cada país en cada lote (la última absorbe el redondeo); los lotes van uno tras otro,
  // así agregar un lote al final no cambia las cuentas que ya existían
  const lotes = C.lotes || [C.total];
  if (lotes.reduce((s, n) => s + n, 0) !== C.total) throw new Error('cuentas.json: los lotes no suman el total');
  const cupos = lotes.flatMap(totalLote => {
    let asignadas = 0;
    return C.paises.map((p, i) => {
      const n = i === C.paises.length - 1 ? totalLote - asignadas : Math.round(totalLote * p.parte);
      asignadas += n;
      return { p, n };
    });
  });

  const filas = [];
  for (const { p, n } of cupos) {
    const pesoTotal = p.aficionados.reduce((suma, [, peso]) => suma + peso, 0);
    for (let k = 0; k < n; k++) {
      const id = filas.length + 1;
      const nombre = elige(p.nombres);
      const apellido = p.dos_apellidos ? `${elige(p.apellidos)} ${elige(p.apellidos)}` : elige(p.apellidos);
      const [ciudad, codigoPostal, lada] = elige(p.ciudades);
      const correo = `${sinAcentos(nombre)}.${sinAcentos(apellido.split(' ')[0])}${id}@${elige(C.dominios)}`;
      const nacimiento = new Date(desde + entre(0, dias) * 86400000).toISOString().slice(0, 10);
      // número nacional de p.digitos dígitos (10 si no se da) contando la lada; sin lada va todo el número
      const digitos = (p.digitos || 10) - lada.length;
      // p.inicial fija el primer dígito del abonado (en Brasil el móvil de 9 dígitos empieza con 9)
      const primero = String(entre(2, 9));
      const local = (p.inicial || primero) + String(entre(0, 10 ** (digitos - 1) - 1)).padStart(digitos - 1, '0');
      const telefono = `${p.telefono}${lada ? ' ' + lada : ''} ${local.slice(0, digitos - 4)} ${local.slice(-4)}`;
      const calle = elige(p.calles), numero = entre(1, 9999);
      // formato del país (calle_numero o numero_calle); sin formato: México "Calle 123, Col. X", EE. UU. y Canadá "123 Calle"
      const barrio = p.colonias.length ? elige(p.colonias) : null;
      const direccion = !p.formato
        ? (barrio ? `${calle} ${numero}, Col. ${barrio}` : `${numero} ${calle}`)
        : (p.formato === 'calle_numero' ? `${calle} ${numero}` : `${numero} ${calle}`) + (barrio ? `, ${barrio}` : '');
      if (telefono.length > 20 || direccion.length > 200 || codigoPostal.length > 10) throw new Error(`cuentas.json: datos muy largos en ${p.pais}`);
      const aficionadoDe = eligePorPeso(p.aficionados, pesoTotal, azarAficion);
      filas.push([id, correo, nombre, apellido, nacimiento, telefono, direccion, codigoPostal, ciudad, p.pais, aficionadoDe]);
    }
  }
  return filas;
}

// Contraseña en texto plano de 8 a 12 letras y dígitos; sale del id con semilla fija, así no se guarda en memoria con la cuenta
const SIMBOLOS = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
function contrasena(id, semilla) {
  const azar = generador(Math.imul(id, 0x9E3779B1) ^ semilla);
  return Array.from({ length: 8 + Math.floor(azar() * 5) }, () => SIMBOLOS[Math.floor(azar() * SIMBOLOS.length)]).join('');
}

// Género del registro de la FIFA: sale del nombre (en cada país los primeros nombres_masculinos son de hombre) salvo
// la parte de "otro" y "prefiero_no_decirlo" de cuentas.json, que se sortea con el id para no mover el resto del generador
function genero(cuenta, C, paises) {
  const azar = generador(Math.imul(cuenta[0], 0x85EBCA6B) ^ (C.semilla + 4))();
  if (azar < C.genero.otro) return 'otro';
  if (azar < C.genero.otro + C.genero.prefiero_no_decirlo) return 'prefiero_no_decirlo';
  const p = paises.get(cuenta[9]);
  const i = p.nombres.indexOf(cuenta[2]);
  if (i < 0) throw new Error(`cuentas.json: el nombre ${cuenta[2]} no está en ${p.pais}`);
  return i < p.nombres_masculinos ? 'masculino' : 'femenino';
}

// Borra n cuentas sin uso (ni órdenes ni movimientos), repartidas por país en proporción a sus cuentas; las demás conservan su id
function borrarSinUso(cuentas, usadas, n, semilla) {
  const azar = generador(semilla);
  const porPais = new Map();
  for (const c of cuentas) { if (!porPais.has(c[9])) porPais.set(c[9], []); porPais.get(c[9]).push(c); }
  // cada país borra su parte proporcional por un factor al azar de 0.5 a 1.5, para que los totales no queden redondos;
  // el primero (el más grande) absorbe la diferencia para que la suma sea exacta
  const paises = [...porPais].sort((a, b) => b[1].length - a[1].length);
  const cuotas = paises.map(([, lista]) => Math.round(n * lista.length / cuentas.length * (0.5 + azar())));
  cuotas[0] += n - cuotas.reduce((s, x) => s + x, 0);
  const borrar = new Set();
  paises.forEach(([pais, lista], i) => {
    const cuota = cuotas[i];
    const libres = lista.filter(c => !usadas.has(c[0]));
    if (libres.length < cuota) throw new Error(`No hay ${cuota} cuentas sin uso en ${pais}`);
    for (let k = 0; k < cuota; k++) {
      const j = k + Math.floor(azar() * (libres.length - k));
      [libres[k], libres[j]] = [libres[j], libres[k]];
      borrar.add(libres[k][0]);
    }
  });
  if (borrar.size !== n) throw new Error(`Se iban a borrar ${borrar.size} cuentas y no ${n}`);
  return cuentas.filter(c => !borrar.has(c[0]));
}

module.exports = { generarCuentas, borrarSinUso, contrasena, genero };
