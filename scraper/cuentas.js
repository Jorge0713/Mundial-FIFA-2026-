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

function generarCuentas(C) {
  const azar = generador(C.semilla);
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
    for (let k = 0; k < n; k++) {
      const id = filas.length + 1;
      const nombre = elige(p.nombres);
      const apellido = p.dos_apellidos ? `${elige(p.apellidos)} ${elige(p.apellidos)}` : elige(p.apellidos);
      const [ciudad, codigoPostal, lada] = elige(p.ciudades);
      const correo = `${sinAcentos(nombre)}.${sinAcentos(apellido.split(' ')[0])}${id}@${elige(C.dominios)}`;
      const nacimiento = new Date(desde + entre(0, dias) * 86400000).toISOString().slice(0, 10);
      const digitos = 10 - lada.length; // números de 10 dígitos con la lada
      const local = String(entre(2, 9)) + String(entre(0, 10 ** (digitos - 1) - 1)).padStart(digitos - 1, '0');
      const telefono = `${p.telefono} ${lada} ${local.slice(0, digitos - 4)} ${local.slice(-4)}`;
      const calle = elige(p.calles), numero = entre(1, 9999);
      const direccion = p.colonias.length
        ? `${calle} ${numero}, Col. ${elige(p.colonias)}`
        : `${numero} ${calle}`;
      filas.push([id, correo, nombre, apellido, nacimiento, telefono, direccion, codigoPostal, ciudad, p.pais]);
    }
  }
  return filas;
}

module.exports = { generarCuentas };
