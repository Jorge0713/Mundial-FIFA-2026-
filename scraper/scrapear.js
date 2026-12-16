// Scraper de la API pública de la FIFA (Copa Mundial 2026) -> scripts de datos semilla
// Uso:  node scraper/scrapear.js
// Genera un .sql por tabla en datos_semilla/. Las respuestas de la API se guardan en
// scraper/.cache para no repetir peticiones; bórrala para volver a descargar.
const fs = require('fs');
const path = require('path');

// 4.5 millones de cuentas y el plan de la venta no caben en la memoria por omisión de Node: se vuelve a lanzar con 8 GB
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('child_process').spawnSync(process.execPath, ['--max-old-space-size=8192', ...process.execArgv, ...process.argv.slice(1)], { stdio: 'inherit' });
  process.exit(r.status === null ? 1 : r.status);
}

const API = 'https://api.fifa.com/api/v3';
const COMP = 17, TEMP = 285023; // Copa Mundial de la FIFA 2026
const CACHE = path.join(__dirname, '.cache');
const SALIDA = path.join(__dirname, '..', 'datos_semilla');
// Mapa de tabla a módulo (subcarpeta dentro de datos_semilla/)
const MODULO = {
  pais: 'partidos', anfitrion: 'partidos', grupo: 'partidos', ronda: 'partidos', confederacion: 'partidos',
  seleccion: 'partidos', ciudad_sede: 'partidos', estadio: 'partidos',
  personal_seleccion: 'partidos', jugador: 'partidos', cuerpo_tecnico: 'partidos',
  evento: 'partidos', rol: 'partidos', partido: 'partidos', formacion: 'partidos', formacion_partido: 'partidos',
  estadistica: 'partidos', estadistica_partido: 'partidos', cronologia: 'partidos',
  alineacion: 'partidos', arbitro: 'partidos', arbitraje: 'partidos',
  tipo_boleto: 'venta', categoria: 'venta', amenidad: 'venta', categoria_amenidad: 'venta',
  fase_venta: 'venta', bloque_categoria: 'venta', cuenta: 'venta',
  metodo_pago: 'venta', catalogo_precio: 'venta', detalle_catalogo: 'venta', plan_venta: 'venta',
  plan_orden: 'venta', plan_linea: 'venta', plan_pago: 'venta',
};

// Datos del estadio que la API no trae (nombre real, capacidades y dirección).
// Se scrapearon con el navegador; fuentes y fecha dentro del archivo.
const ESTADIOS = require('./fuentes/estadios.json');
const DATO_ESTADIO = new Map(ESTADIOS.estadios.map(e => [e.nombre_fifa, e]));
// Rondas del torneo (catálogo fijo; la API devuelve "Bronze final" sin traducir)
const RONDAS = [
  ['Fase de grupos', false], ['Dieciseisavos de final', true], ['Octavos de final', true],
  ['Cuartos de final', true], ['Semifinales', true], ['Partido por el tercer lugar', true], ['Final', true],
];
const CATALOGOS = require('./fuentes/catalogos.json');
const MIEMBROS = require('./fuentes/miembros_fifa.json');
const APELLIDOS = require('./fuentes/apellidos.json').apellidos;
const apellidoUsado = new Set();
// Apellido de quien la FIFA registra con un solo nombre (fuentes/apellidos.json)
function conApellido(idFifa, ap) {
  if (ap || !APELLIDOS[idFifa]) return ap;
  apellidoUsado.add(String(idFifa));
  return APELLIDOS[idFifa].apellido;
}
// Bloques de los mapas de la FIFA, filas por anillo y formato de fila (numerico o letras)
const BLOQUES = require('./fuentes/bloques.json');
const FILAS = require('./fuentes/filas.json');
const { planEstadio, etiquetaFila, muestraPlan, asientosParte, ingresoPlan } = require('./asientos');
// Cuentas de compradores generadas (4,500,000 de 62 países, 07/12/2026)
const CUENTAS = require('./fuentes/cuentas.json');
const { generarCuentas, borrarSinUso, contrasena, genero } = require('./cuentas');
// Paquetes y precios aproximados
const PRECIOS = require('./fuentes/precios.json');
const { generarPrecios, catalogoB } = require('./precios');
// Venta simulada: casos explícitos (los compran y pagan los procedimientos de esquema/03_venta.sql) y relleno por
// demanda (se carga en bloque)
const VENTA = require('./fuentes/venta.json');
const { generarVenta, scriptVenta, scriptMasiva, CABECERA_PLAN, COLUMNAS_PLAN, CABECERA_ORDEN, COLUMNAS_ORDEN,
  CABECERA_LINEA, COLUMNAS_LINEA, CABECERA_PAGO, COLUMNAS_PAGO } = require('./venta');
// Catálogo de eventos: todos los tipos que aparecen en las cronologías de los 104 partidos.
// Nombre limpio y tipos (Type) de la API que le corresponden; la API repite nombres
// ("Sorteo de campos" son 79 a 82, "Retraso" 83 y 85). "Falta" es el tiro libre.
const EVENTOS = [
  ['Gol', [0]], ['Gol en propia puerta', [34]], ['Gol de penal', [41]], ['Asistencia', [1]],
  ['Penal señalado', [6]], ['Penal fallado', [60]],
  ['Tarjeta amarilla', [2]], ['Segunda tarjeta amarilla', [4]], ['Tarjeta roja', [3]],
  ['Falta', [18]], ['Saque de esquina', [16]], ['Fuera de juego', [15]],
  ['Remate', [12]], ['Parada', [57]], ['Sustitución', [5]], ['Revisión del VAR', [71]],
  ['Sorteo de campos', [79, 80, 81, 82]], ['Inicio de periodo', [7]], ['Fin de periodo', [8]],
  ['Retraso', [83, 85]], ['Reanudación', [78]], ['Final de partido', [26]],
];
// Premios: no vienen en la cronología de la API; van en evento y cronologia (fuentes/premios.json)
const PREMIOS = require('./fuentes/premios.json');
EVENTOS.push(['Jugador del partido', []], ...PREMIOS.torneo.map(x => [x.premio, []]));
// Period de /timelines
const PERIODO = { 2: 'antes_del_partido', 3: 'primer_tiempo', 4: 'descanso', 5: 'segundo_tiempo',
  17: 'antes_de_prorroga', 7: 'prorroga_primer_tiempo', 8: 'descanso_prorroga', 9: 'prorroga_segundo_tiempo',
  16: 'antes_de_penales', 11: 'tanda_penales', 10: 'fin_del_partido' };
// OfficialType de /live/football, sin las formas "o/a" de la API
const ROL = { 1: 'Árbitro', 2: 'Primer árbitro asistente', 3: 'Segundo árbitro asistente',
  4: 'Cuarto árbitro', 5: 'Árbitro asistente de video (VAR)', 6: 'Árbitro de reserva',
  8: 'Asistente del VAR', 9: 'Asistente de apoyo' };
const POSICION = ['arquero', 'defensor', 'mediocampista', 'delantero']; // Position 0..3 de la API
const CARGO = { 0: 'director_tecnico', 1: 'auxiliar_tecnico' }; // Role de la API (convocatoria y Coaches)
// Role de los Staffs de /live/football. La FIFA no publica el nombre del cargo (en su sitio solo
// dice "(Staff)"); estos se identificaron con personas conocidas: 2 Saafan El-Saghir (Egipto) y
// Hugo Tocalli (Argentina); 12 Luis Martín (Argentina), Pierre Barrieu (Canadá); 6 Luis García
// (Argentina); 8 Sérgio Luís de Oliveira (Brasil); 16 Ibrahim Hassan (Egipto), Sam Zapatka (EE. UU.).
// Los demás códigos (1, 3, 4, 5, 7, 10, 11, 13, 14, 15 y 9999) no se pudieron identificar: "otro".
const CARGO_STAFF = { 2: 'entrenador_porteros', 12: 'preparador_fisico', 6: 'fisioterapeuta', 8: 'masajista', 16: 'jefe_de_equipo' };
const ORDEN_CARGO = ['director_tecnico', 'auxiliar_tecnico', 'entrenador_porteros', 'preparador_fisico',
  'fisioterapeuta', 'masajista', 'jefe_de_equipo', 'otro'];

async function api(ruta) {
  const archivo = path.join(CACHE, ruta.replace(/[^\w]+/g, '_') + '.json');
  if (fs.existsSync(archivo)) return JSON.parse(fs.readFileSync(archivo, 'utf8'));
  const sep = ruta.includes('?') ? '&' : '?';
  const r = await fetch(`${API}${ruta}${sep}language=es`);
  if (!r.ok) throw new Error(`${r.status} en ${ruta}`);
  const d = await r.json();
  fs.mkdirSync(CACHE, { recursive: true });
  fs.writeFileSync(archivo, JSON.stringify(d));
  return d;
}

// Estadísticas de equipo (posesión) del FIFA Data Hub, por el IdIFES del partido
async function fdh(ruta) {
  const archivo = path.join(CACHE, 'fdh' + ruta.replace(/[^\w]+/g, '_') + '.json');
  if (fs.existsSync(archivo)) return JSON.parse(fs.readFileSync(archivo, 'utf8'));
  const r = await fetch(`https://fdh-api.fifa.com${ruta}`);
  if (!r.ok) throw new Error(`${r.status} en ${ruta}`);
  const d = await r.json();
  fs.mkdirSync(CACHE, { recursive: true });
  fs.writeFileSync(archivo, JSON.stringify(d));
  return d;
}

const txt = arr => (arr && arr[0] ? arr[0].Description : null);
const sql = v => (v === null || v === undefined ? 'NULL'
  : typeof v === 'number' || typeof v === 'boolean' ? String(v)
  : `'${String(v).replace(/'/g, "''")}'`);

// "DE LA FUENTE" -> "de la Fuente", "RANGEL" -> "Rangel"
const PARTICULAS = new Set(['de', 'del', 'la', 'las', 'los', 'van', 'der', 'den', 'von', 'da', 'das', 'do', 'dos', 'di', 'le', 'el', 'al', 'bin', 'ben']);
function titulo(s) {
  return s.toLowerCase().split(' ').map((p, i) => (i > 0 && PARTICULAS.has(p) ? p
    : p.replace(/(^|[-'’])(\p{L})/gu, (m, a, b) => a + b.toUpperCase()))).join(' ');
}
const esMayus = t => /\p{L}/u.test(t) && t === t.toUpperCase() && t.replace(/\P{L}/gu, '').length > 1;

// La FIFA escribe el apellido en mayúsculas ("Raul RANGEL"). Si el nombre viene todo en
// mayúsculas o todo en minúsculas, se usa el nombre corto ("R. RANGEL") para separarlo.
function separar(completo, corto) {
  completo = completo.trim().replace(/\s+/g, ' ');
  const tok = completo.split(' ');
  const mayus = tok.map(esMayus);
  if (mayus.some(Boolean) && !mayus.every(Boolean)) {
    const i = mayus.indexOf(true);
    if (mayus.slice(i).every(Boolean)) // "Raul RANGEL": apellido al final
      return [tok.slice(0, i).join(' '), titulo(tok.slice(i).join(' '))];
    const k = mayus.indexOf(false);     // "LEE Hanbeom": apellido primero (orden asiático)
    if (mayus.slice(0, k).every(Boolean) && !mayus.slice(k).some(Boolean))
      return [tok.slice(k).join(' '), titulo(tok.slice(0, k).join(' '))];
  }
  const m = corto && corto.match(/^\S+\.\s+(.+)$/);
  if (m) {
    const ap = m[1].trim();
    if (completo.toUpperCase().endsWith(' ' + ap.toUpperCase())) {
      const nom = completo.slice(0, completo.length - ap.length).trim();
      return [mayus.every(Boolean) ? titulo(nom) : nom, titulo(ap)];
    }
  }
  // Nombre corto sin inicial ("LO CELSO", "Giovani LO CELSO", "John McGINN"): el apellido empieza en el primer token
  // con dos mayúsculas seguidas y se escribe como viene en el nombre completo ("Lo Celso", "McGinn")
  const ct = corto ? corto.trim().split(/\s+/) : [];
  const j = ct.findIndex(t => /\p{Lu}{2,}/u.test(t));
  if (j >= 0) {
    const ap = ct.slice(j).join(' ');
    if (completo.toUpperCase().endsWith(' ' + ap.toUpperCase())) {
      const nom = completo.slice(0, completo.length - ap.length).trim();
      const original = completo.slice(completo.length - ap.length);
      const mixto = completo !== completo.toUpperCase() && completo !== completo.toLowerCase();
      if (!mixto) { const t = titulo(completo); return [t.slice(0, nom.length), t.slice(nom.length + 1)]; }
      // "Kenny McLEAN": el apellido viene marcado en mayúsculas; se pasa a "McLean"
      if (/\p{Lu}{2,}/u.test(original)) return [nom, titulo(original).replace(/(^|\s)Mc(\p{L})/gu, (m, a, b) => a + 'Mc' + b.toUpperCase())];
      return [nom, original];
    }
  }
  if (tok.length === 1) return [titulo(completo), null];
  // Sin forma de distinguir: último token como apellido
  return [mayus.every(Boolean) ? titulo(tok.slice(0, -1).join(' ')) : tok.slice(0, -1).join(' '),
    titulo(tok[tok.length - 1])];
}

// Nombre de un técnico o miembro del staff. Se usa la variante que marca el apellido en
// mayúsculas ("Walter SAMUEL"); si ninguna lo marca, el alias ("BUBISTA") y luego el nombre completo
function nombreOficial(o) {
  const variantes = [...(o.Name || []), ...(o.Alias || [])].map(v => v.Description.trim());
  const marcada = variantes.find(v => { const m = v.split(/\s+/).map(esMayus); return m.some(Boolean) && !m.every(Boolean); });
  return separar(marcada || txt(o.Alias) || txt(o.Name), null);
}

// Orden de carga de los seeds: el número de cada archivo sale de su posición en esta lista
const ORDEN = ['pais', 'anfitrion', 'grupo', 'ronda', 'confederacion', 'seleccion', 'ciudad_sede', 'estadio',
  'personal_seleccion', 'jugador', 'cuerpo_tecnico', 'categoria', 'amenidad', 'categoria_amenidad',
  'fase_venta', 'evento', 'rol', 'partido', 'formacion', 'formacion_partido', 'estadistica',
  'estadistica_partido', 'cronologia', 'alineacion', 'arbitro', 'arbitraje', 'bloque_categoria', 'cuenta',
  'metodo_pago', 'tipo_boleto', 'detalle_catalogo', 'catalogo_precio', 'plan_venta', 'plan_orden', 'plan_linea', 'plan_pago'];
// Subtipos e intermedias: su primera columna no es una secuencia propia
const SIN_SERIAL = new Set(['jugador', 'cuerpo_tecnico', 'alineacion', 'arbitraje', 'categoria_amenidad', 'formacion_partido',
  'estadistica_partido', 'plan_venta', 'plan_orden', 'plan_linea', 'plan_pago']);
const archivoDe = tabla => {
  const i = ORDEN.indexOf(tabla);
  if (i < 0) throw new Error(`La tabla ${tabla} no está en ORDEN`);
  if (!MODULO[tabla]) throw new Error(`La tabla ${tabla} no tiene módulo en MODULO`);
  return path.join(MODULO[tabla], `${String(i + 1).padStart(2, '0')}_seed_${tabla}.sql`);
};
// Tablas que se reparten en varios archivos: NN_seed_tabla_01.sql, _02...
const PARTES = { cuenta: Math.ceil(CUENTAS.total / CUENTAS.por_archivo) };
const archivosDe = tabla => PARTES[tabla]
  ? Array.from({ length: PARTES[tabla] }, (_, k) => archivoDe(tabla).replace('.sql', `_${String(k + 1).padStart(2, '0')}.sql`))
  : [archivoDe(tabla)];

// Windows a veces rechaza abrir un archivo por un instante (UNKNOWN o EBUSY, con poca memoria o mientras el antivirus lo revisa): se reintenta
function guardar(archivo, texto) {
  for (let intento = 1; ; intento++) {
    try { return fs.writeFileSync(archivo, texto); } catch (e) {
      if (intento >= 20 || !['UNKNOWN', 'EBUSY', 'EPERM'].includes(e.code)) throw e;
      Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 250 * intento);
    }
  }
}

function escribirPartes(tabla, columnas, filas, porArchivo, cabecera = '') {
  const archivos = archivosDe(tabla);
  if (archivos.length * porArchivo < filas.length) throw new Error(`${tabla}: no caben ${filas.length} filas en ${archivos.length} archivos`);
  archivos.forEach((archivo, k) => {
    const parte = filas.slice(k * porArchivo, (k + 1) * porArchivo);
    const lineas = [`INSERT INTO ${tabla} (${columnas.join(', ')}) VALUES`, parte.map(r => `    (${r.map(sql).join(', ')})`).join(',\n') + ';', ''];
    if (k === 0 && cabecera) lineas.unshift(cabecera, '');
    if (k === archivos.length - 1 && !SIN_SERIAL.has(tabla))
      lineas.push(`SELECT setval(pg_get_serial_sequence('${tabla}', '${columnas[0]}'), (SELECT MAX(${columnas[0]}) FROM ${tabla}));`, '');
    guardar(path.join(SALIDA, archivo), lineas.join('\n'));
    console.log(`${archivo}: ${parte.length}`);
  });
}

function escribir(tabla, columnas, filas) {
  const lineas = [
    `INSERT INTO ${tabla} (${columnas.join(', ')}) VALUES`,
    filas.map(f => `    (${f.map(sql).join(', ')})`).join(',\n') + ';',
    '',
  ];
  if (!SIN_SERIAL.has(tabla))
    lineas.push(`SELECT setval(pg_get_serial_sequence('${tabla}', '${columnas[0]}'), (SELECT MAX(${columnas[0]}) FROM ${tabla}));`, '');
  guardar(path.join(SALIDA, archivoDe(tabla)), lineas.join('\n'));
  console.log(`${archivoDe(tabla)}: ${filas.length}`);
}

// Script que genera los asientos con generate_series a partir de plantillas: todos o la muestra de filas.json
// (primer bloque de cada categoría y su primera fila en cada partido).
const ARCHIVO_ASIENTOS = path.join('venta', `${String(ORDEN.length + 1).padStart(2, '0')}_genera_asiento.sql`);
// Script que ejecuta la venta con los procedimientos de esquema/03_venta.sql (va después de los asientos)
const ARCHIVO_VENTA = path.join('venta', `${String(ORDEN.length + 2).padStart(2, '0')}_genera_venta.sql`);
// Script que carga en bloque el relleno de la venta (va después de los casos explícitos)
const ARCHIVO_MASIVA = path.join('venta', `${String(ORDEN.length + 3).padStart(2, '0')}_genera_venta_masiva.sql`);
function escribirAsientos(planes, categoriaId) {
  const valores = [];
  for (const [estadio, partes] of planes)
    for (const p of muestraPlan(partes, FILAS.muestra))
      valores.push([estadio, p.nombre, categoriaId.get(p.categoria), p.desde, p.hasta, p.porFila, p.extraHasta, p.filasBloque, p.todoDesde, p.ultima]);
  const lineas = [
    'CREATE TEMP TABLE plantilla_asiento (estadio_id integer, nombre varchar(10), categoria_id integer, fila_desde integer,',
    '    fila_hasta integer, por_fila integer, extra_hasta integer, filas_bloque integer, todo_desde integer, ultima_fila boolean);',
    '',
    'INSERT INTO plantilla_asiento VALUES',
    valores.map(v => `    (${v.map(sql).join(', ')})`).join(',\n') + ';',
    '',
    'INSERT INTO asiento (asiento_id, bloque_categoria_id, fila, numero, accesible)',
    'SELECT row_number() OVER (ORDER BY bc.bloque_categoria_id, f.f, n.n), bc.bloque_categoria_id,',
    `    ${etiquetaFila(FILAS.formato_fila)}, n.n,`,
    `    (p.todo_desde > 0 AND f.f >= p.todo_desde) OR (p.ultima_fila AND f.f = p.filas_bloque AND n.n <= ${FILAS.accesibles_ultima_fila})`,
    'FROM bloque_categoria bc',
    'JOIN partido pt ON pt.partido_id = bc.partido_id',
    'JOIN plantilla_asiento p ON p.estadio_id = pt.estadio_id AND p.nombre = bc.nombre AND p.categoria_id = bc.categoria_id',
    'CROSS JOIN LATERAL generate_series(p.fila_desde, p.fila_hasta) AS f(f)',
    'CROSS JOIN LATERAL generate_series(1, p.por_fila + CASE WHEN f.f <= p.extra_hasta THEN 1 ELSE 0 END) AS n(n);',
    '',
    "SELECT setval(pg_get_serial_sequence('asiento', 'asiento_id'), (SELECT MAX(asiento_id) FROM asiento));",
    '',
    'DROP TABLE plantilla_asiento;',
    '',
  ];
  guardar(path.join(SALIDA, ARCHIVO_ASIENTOS), lineas.join('\n'));
  console.log(`${ARCHIVO_ASIENTOS}: ${valores.length} plantillas de bloque (filas ${FILAS.formato_fila})`);
}

// 00_cargar_todo.sql: esquema, seeds en orden y funciones; borra seeds de tablas que ya no existen
function escribirCarga() {
  // Crea las subcarpetas de módulos si no existen
  for (const mod of ['partidos', 'venta']) fs.mkdirSync(path.join(SALIDA, mod), { recursive: true });
  // Vigentes: rutas relativas a SALIDA (ej. "partidos/01_seed_pais.sql")
  const vigentes = new Set(ORDEN.flatMap(archivosDe).concat([ARCHIVO_ASIENTOS, ARCHIVO_VENTA, ARCHIVO_MASIVA]));
  // Limpia seeds huérfanos en la raíz y en las subcarpetas
  for (const dir of [SALIDA, path.join(SALIDA, 'partidos'), path.join(SALIDA, 'venta')]) {
    if (!fs.existsSync(dir)) continue;
    const sub = dir === SALIDA ? '' : path.basename(dir) + path.sep;
    for (const f of fs.readdirSync(dir)) {
      const rel = sub + f;
      if ((/^\d\d_seed_.+\.sql$/.test(f) && !vigentes.has(rel)) ||
          (/^\d\d_genera_asiento\.sql$/.test(f) && rel !== ARCHIVO_ASIENTOS) ||
          (/^\d\d_genera_venta\.sql$/.test(f) && rel !== ARCHIVO_VENTA) ||
          (/^\d\d_genera_venta_masiva\.sql$/.test(f) && rel !== ARCHIVO_MASIVA))
        { fs.unlinkSync(path.join(dir, f)); console.log(`borrado: ${rel}`); }
    }
  }
  // Genera \i con la ruta completa desde la raíz del proyecto (separador / para psql)
  const rutas = ORDEN.flatMap(archivosDe).concat([ARCHIVO_ASIENTOS])
    .map(a => `\\i datos_semilla/${a.split(path.sep).join('/')}`);
  const lineas = ['\\i esquema/01_esquema.sql', ...rutas, '\\i esquema/03_venta.sql',
    `\\i datos_semilla/${ARCHIVO_VENTA.split(path.sep).join('/')}`, `\\i datos_semilla/${ARCHIVO_MASIVA.split(path.sep).join('/')}`,
    '\\i esquema/02_funciones.sql', ''];
  guardar(path.join(SALIDA, '00_cargar_todo.sql'), lineas.join('\n'));
}

(async () => {
  fs.mkdirSync(SALIDA, { recursive: true });
  // Crea las subcarpetas de módulos al inicio
  for (const mod of ['partidos', 'venta']) fs.mkdirSync(path.join(SALIDA, mod), { recursive: true });
  const partidos = (await api(`/calendar/matches?idCompetition=${COMP}&idSeason=${TEMP}&count=200`)).Results;
  const paises = (await api('/countries?count=300')).Results;

  // Selecciones y su grupo (sale de sus partidos de la fase de grupos)
  const equipos = new Map();
  for (const p of partidos)
    for (const e of [p.Home, p.Away])
      if (e && e.IdTeam) {
        const q = equipos.get(e.IdTeam) || { id: e.IdTeam, nombre: txt(e.TeamName), codigo: e.Abbreviation };
        if (p.IdGroup) q.grupo = txt(p.GroupName).replace('Grupo ', '');
        equipos.set(e.IdTeam, q);
      }
  for (const q of equipos.values()) {
    q.plantel = await api(`/teams/${q.id}/squad?idCompetition=${COMP}&idSeason=${TEMP}`);
  }
  const sel = [...equipos.values()].sort((a, b) => a.grupo.localeCompare(b.grupo) || a.nombre.localeCompare(b.nombre, 'es'));

  // Staff de cada selección que no viene en la convocatoria: los Staffs que la FIFA publica en
  // cada partido y los técnicos que dirigieron sin estar en la convocatoria (Túnez). Su fecha de
  // nacimiento y país salen de /coaches/{id}.
  const enConvocatoria = new Set(sel.flatMap(q => q.plantel.Officials.map(o => o.IdCoach)));
  const staff = new Map();
  // Árbitros de cada partido (Officials de /live/football): OfficialId, nombre, país y rol
  const arbitros = new Map(), designaciones = [];
  for (const p of partidos) {
    const l = await api(`/live/football/${COMP}/${TEMP}/${p.IdStage}/${p.IdMatch}`);
    for (const o of l.Officials || []) {
      if (!arbitros.has(o.OfficialId)) arbitros.set(o.OfficialId, { id: o.OfficialId, nombre: separar(txt(o.Name), null), pais: o.IdCountry });
      designaciones.push({ partido: p.MatchNumber, arbitro: o.OfficialId, tipo: o.OfficialType });
    }
    for (const t of [l.HomeTeam, l.AwayTeam]) {
      for (const x of t.Staffs || [])
        if (!staff.has(x.IdStaff)) staff.set(x.IdStaff, { id: x.IdStaff, equipo: t.IdTeam, cargo: CARGO_STAFF[x.Role] || 'otro' });
      for (const x of t.Coaches || [])
        if (!enConvocatoria.has(x.IdCoach) && !staff.has(x.IdCoach)) staff.set(x.IdCoach, { id: x.IdCoach, equipo: t.IdTeam, cargo: CARGO[x.Role] });
    }
  }
  for (const x of staff.values()) x.ficha = await api(`/coaches/${x.id}`);

  // Estadios y ciudades
  const estadios = new Map();
  for (const p of partidos) estadios.set(p.Stadium.IdStadium, p.Stadium);

  // 01 País: los 211 miembros de la FIFA (fuentes/miembros_fifa.json)
  const usados = new Set(MIEMBROS.miembros);
  for (const s of estadios.values()) usados.add(s.IdCountry);
  for (const q of sel) for (const o of q.plantel.Officials) usados.add(o.IdCountry);
  for (const x of staff.values()) usados.add(x.ficha.IdCountry);
  for (const a of arbitros.values()) usados.add(a.pais);
  const paisId = new Map();
  const paisFilas = paises.filter(p => usados.has(p.IdCountry))
    .sort((a, b) => txt(a.Alias).localeCompare(txt(b.Alias), 'es'))
    .map((p, i) => { paisId.set(p.IdCountry, i + 1); return [i + 1, p.IdCountry, txt(p.Alias) || p.Name]; });
  const faltan = [...usados].filter(c => !paisId.has(c));
  if (faltan.length) throw new Error('Países sin catálogo: ' + faltan.join(', '));
  if (paisFilas.length !== MIEMBROS.miembros.length) throw new Error('Hay países que no son miembros de la FIFA: ' + [...usados].filter(c => !MIEMBROS.miembros.includes(c)).join(', '));
  escribir('pais', ['pais_id', 'codigo', 'nombre'], paisFilas);

  // Anfitrión: los tres países organizadores (los de los estadios), en orden alfabético
  const anfitriones = [...new Set([...estadios.values()].map(s => s.IdCountry))]
    .sort((a, b) => paisId.get(a) - paisId.get(b));
  const anfitrionId = new Map(anfitriones.map((c, i) => [c, i + 1]));
  escribir('anfitrion', ['anfitrion_id', 'pais_id'], anfitriones.map((c, i) => [i + 1, paisId.get(c)]));

  // 02 Grupo
  const grupos = [...new Set(sel.map(q => q.grupo))].sort();
  const grupoId = new Map(grupos.map((g, i) => [g, i + 1]));
  escribir('grupo', ['grupo_id', 'nombre'], grupos.map((g, i) => [i + 1, g]));

  // 03 Ronda (en el orden del torneo: ronda_id 1 = fase de grupos ... 7 = final)
  escribir('ronda', ['ronda_id', 'nombre'], RONDAS.map(([n], i) => [i + 1, n]));

  // Confederación de cada selección: IdConfederation de /teams/{id} (también es el código); nombre de /confederations
  const confeds = (await api('/confederations')).Results;
  for (const q of sel) q.confederacion = (await api(`/teams/${q.id}`)).IdConfederation;
  const usadasConf = [...new Set(sel.map(q => q.confederacion))].sort();
  const confId = new Map(usadasConf.map((cf, i) => [cf, i + 1]));
  escribir('confederacion', ['confederacion_id', 'nombre', 'codigo'], usadasConf.map((cf, i) => {
    const x = confeds.find(y => y.IdConfederation === cf);
    if (!x) throw new Error('Confederación sin datos: ' + cf);
    return [i + 1, txt(x.Name), cf];
  }));

  // 04 Selección
  const selId = new Map();
  escribir('seleccion', ['seleccion_id', 'nombre', 'codigo', 'grupo_id', 'confederacion_id'],
    sel.map((q, i) => { selId.set(q.id, i + 1); return [i + 1, q.nombre, q.codigo, grupoId.get(q.grupo), confId.get(q.confederacion)]; }));

  // 05 Ciudad sede y 06 Estadio
  const ciudades = new Map();
  for (const s of estadios.values()) ciudades.set(txt(s.CityName), s.IdCountry);
  const ciudadOrden = [...ciudades.keys()].sort((a, b) => a.localeCompare(b, 'es'));
  const ciudadId = new Map(ciudadOrden.map((c, i) => [c, i + 1]));
  escribir('ciudad_sede', ['ciudad_sede_id', 'nombre', 'anfitrion_id'],
    ciudadOrden.map((c, i) => [i + 1, c, anfitrionId.get(ciudades.get(c))]));
  const est = [...estadios.values()].sort((a, b) => txt(a.Name).localeCompare(txt(b.Name), 'es'));
  for (const s of est) if (!DATO_ESTADIO.has(txt(s.Name))) throw new Error('Sin datos en fuentes/estadios.json: ' + txt(s.Name));
  const estadioId = new Map(est.map((s, i) => [s.IdStadium, i + 1]));
  escribir('estadio',
    ['estadio_id', 'nombre', 'nombre_fifa', 'capacidad', 'capacidad_fifa', 'direccion',
      'municipio', 'estado', 'codigo_postal', 'ciudad_sede_id'],
    est.map((s, i) => {
      const e = DATO_ESTADIO.get(txt(s.Name));
      // Formato local: México "Calle 123, Colonia"; Estados Unidos y Canadá "123 Calle, Barrio"
      const via = s.IdCountry === 'MEX' ? `${e.calle} ${e.numero}` : `${e.numero} ${e.calle}`;
      const direccion = e.colonia ? `${via}, ${e.colonia}` : via;
      return [i + 1, e.nombre, txt(s.Name), e.capacidad, e.capacidad_fifa, direccion,
        e.municipio, e.estado, e.codigo_postal, ciudadId.get(txt(s.CityName))];
    }),
    Object.entries(ESTADIOS._fuentes).map(([k, v]) => `${k}: ${v}`).join('\n-- '));

  // 07 Personal, 08 Jugador, 09 Cuerpo técnico
  const personal = [], jugadores = [], tecnicos = [];
  const personaId = new Map(); // IdPlayer / IdCoach de la FIFA -> personal_seleccion_id
  let id = 0;
  for (const q of sel) {
    const pl = [...q.plantel.Players].sort((a, b) => a.JerseyNum - b.JerseyNum);
    for (const j of pl) {
      const [nom, ap] = separar(txt(j.PlayerName), txt(j.ShortName));
      personal.push([++id, nom, conApellido(j.IdPlayer, ap), j.BirthDate.slice(0, 10), selId.get(q.id)]);
      personaId.set(j.IdPlayer, id);
      jugadores.push([id, POSICION[j.Position], j.JerseyNum]);
    }
    const of = [...q.plantel.Officials].sort((a, b) => a.Role - b.Role);
    for (const o of of) {
      const [nom, ap] = nombreOficial(o);
      personal.push([++id, nom, conApellido(o.IdCoach, ap), o.BirthDate.slice(0, 10), selId.get(q.id)]);
      personaId.set(o.IdCoach, id);
      tecnicos.push([id, paisId.get(o.IdCountry), CARGO[o.Role]]);
    }
  }
  // El resto del staff va al final, para no mover los ids de jugadores y convocatoria
  for (const q of sel) {
    const suyos = [...staff.values()].filter(x => x.equipo === q.id).map(x => ({ ...x, nombre: nombreOficial(x.ficha) }))
      .sort((a, b) => ORDEN_CARGO.indexOf(a.cargo) - ORDEN_CARGO.indexOf(b.cargo)
        || (a.nombre[1] || a.nombre[0]).localeCompare(b.nombre[1] || b.nombre[0], 'es'));
    for (const x of suyos) {
      personal.push([++id, x.nombre[0], conApellido(x.id, x.nombre[1]), x.ficha.BirthDate.slice(0, 10), selId.get(q.id)]);
      personaId.set(x.id, id);
      tecnicos.push([id, paisId.get(x.ficha.IdCountry), x.cargo]);
    }
  }
  const sinUsar = Object.keys(APELLIDOS).filter(k => !apellidoUsado.has(k));
  if (sinUsar.length) throw new Error('Apellidos de fuentes/apellidos.json que no se usaron: ' + sinUsar.join(', '));
  const sinApellido = personal.filter(p => !p[2]).map(p => p[1]);
  if (sinApellido.length) throw new Error('Personal sin apellido: ' + sinApellido.join(', '));
  escribir('personal_seleccion',
    ['personal_seleccion_id', 'nombre', 'apellido', 'fecha_nacimiento', 'seleccion_id'], personal,
    'Convocatorias oficiales: jugadores ordenados por dorsal y después el cuerpo técnico de cada selección');
  escribir('jugador', ['personal_seleccion_id', 'posicion', 'dorsal'], jugadores);
  escribir('cuerpo_tecnico', ['personal_seleccion_id', 'pais_id', 'cargo'], tecnicos,
    'La FIFA solo publica dos cargos: director técnico (Role 0) y auxiliar técnico (Role 1)');

  // Catálogos de la venta (scraper/fuentes/catalogos.json)
  const C = CATALOGOS;
  escribir('categoria', ['categoria_id', 'nombre', 'descripcion', 'hospitalidad'], C.categoria.map((x, i) => [i + 1, x.nombre, x.descripcion, x.hospitalidad]));
  // Amenidades de los niveles de hospitalidad (On Location)
  const categoriaNombreId = new Map(C.categoria.map((x, i) => [x.nombre, i + 1]));
  escribir('amenidad', ['amenidad_id', 'nombre'], C.amenidad.map((x, i) => [i + 1, x.nombre]));
  const filasCA = [];
  C.amenidad.forEach((x, i) => x.categorias.forEach(cat => {
    if (!categoriaNombreId.has(cat)) throw new Error(`Amenidad ${x.nombre}: categoría ${cat} no está en el catálogo`);
    filasCA.push([categoriaNombreId.get(cat), i + 1]);
  }));
  filasCA.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  escribir('categoria_amenidad', ['categoria_id', 'amenidad_id'], filasCA);
  escribir('fase_venta', ['fase_venta_id', 'nombre', 'fecha_inicio', 'fecha_fin'],
    C.fase_venta.map((x, i) => [i + 1, x.nombre, x.fecha_inicio, x.fecha_fin]));

  // 17 Evento y 18 Rol: tipos que aparecen en los 104 partidos (cronología y árbitros)
  const tipoRol = new Set(), finPartido = new Map(), cronologias = new Map(), statsEquipo = new Map();
  for (const p of partidos) {
    const ruta = `${COMP}/${TEMP}/${p.IdStage}/${p.IdMatch}`;
    const eventosPartido = (await api(`/timelines/${ruta}`)).Event || [];
    // El primer gol del M94 (De Ketelaere) viene con minuto 0 y periodo previo al partido: se toman los de su
    // remate, que trae la misma hora y el mismo jugador
    for (const e of eventosPartido.filter(x => x.Type === 0 && x.Period === 2)) {
      const remate = eventosPartido.find(x => x.Type === 12 && x.Timestamp === e.Timestamp && x.IdPlayer === e.IdPlayer);
      if (!remate) throw new Error(`M${p.MatchNumber}: gol antes del partido y sin remate a la misma hora`);
      e.MatchMinute = remate.MatchMinute;
      e.Period = remate.Period;
    }
    cronologias.set(p.IdMatch, eventosPartido);
    for (const e of eventosPartido)
      // Tipo 26 "Final de partido". El M85 lo trae dos veces (la segunda 27 minutos
      // después, ya sin juego): se toma el primero
      if (e.Type === 26 && (!finPartido.has(p.IdMatch) || e.Timestamp < finPartido.get(p.IdMatch)))
        finPartido.set(p.IdMatch, e.Timestamp);
    for (const o of (await api(`/live/football/${ruta}`)).Officials || []) tipoRol.add(o.OfficialType);
    // Estadísticas de equipo del FIFA Data Hub (posesión en fracción 0 a 1; el resto es balón en disputa)
    statsEquipo.set(p.IdMatch, await fdh(`/v1/stats/match/${p.Properties.IdIFES}/teams.json`));
  }
  const eventoId = new Map();
  EVENTOS.forEach(([, tipos], i) => tipos.forEach(t => eventoId.set(t, i + 1)));
  for (const lista of cronologias.values()) for (const e of lista) {
    if (!eventoId.has(e.Type)) throw new Error(`Tipo de evento ${e.Type} (${txt(e.TypeLocalized)}) sin nombre en EVENTOS`);
    if (!(e.Period in PERIODO)) throw new Error(`Periodo ${e.Period} sin nombre en PERIODO`);
  }
  escribir('evento', ['evento_id', 'nombre'], EVENTOS.map(([n], i) => [i + 1, n]));
  const tiposRol = [...tipoRol].sort((a, b) => a - b).filter(t => ROL[t]);
  const rolId = new Map(tiposRol.map((t, i) => [t, i + 1]));
  escribir('rol', ['rol_id', 'nombre'], tiposRol.map((t, i) => [i + 1, ROL[t]]));

  // Partido (fecha, estadio, ronda y lo que pasó en la cancha), en orden de número de partido:
  // partido_id = M1..M104 de la FIFA; local y visitante nulos si no se conocen, término nulo si no se ha jugado.
  // Fecha y horas en hora local del estadio. Inicio = hora programada (LocalDate de la API,
  // que viene con "Z" pero ya es hora local); término = evento "Final de partido" (UTC)
  // movido a hora local con la diferencia entre LocalDate y Date.
  const iso = s => {
    if (!/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?Z$/.test(s)) throw new Error('Fecha inesperada: ' + s);
    return new Date(s);
  };
  const local = (p, utc) => new Date(iso(utc).getTime() + iso(p.LocalDate).getTime() - iso(p.Date).getTime());
  const fecha = d => d.toISOString().slice(0, 10);
  const hora = d => d.toISOString().slice(11, 19);
  const porNumero = [...partidos].sort((a, b) => a.MatchNumber - b.MatchNumber);
  porNumero.forEach((p, i) => { if (p.MatchNumber !== i + 1) throw new Error(`Falta el partido ${i + 1}`); });
  // Las rondas de la API se ordenan por su primer partido (grupos M1, dieciseisavos M73...)
  const etapas = [...new Set(porNumero.map(p => p.IdStage))];
  if (etapas.length !== RONDAS.length) throw new Error(`La API trae ${etapas.length} rondas, se esperaban ${RONDAS.length}`);
  const rondaId = new Map(etapas.map((s, i) => [s, i + 1]));
  const equipo = e => (e && e.IdTeam ? selId.get(e.IdTeam) : null);
  // Definición: ResultType de la API (1 tiempo regular, 2 penales, 3 prórroga). Se comprueba con
  // los periodos de la cronología: la prórroga tiene periodos 7/9 y la tanda el periodo 11.
  const DEFINICION = { 1: 'tiempo_regular', 2: 'penales', 3: 'prorroga' };
  const definicion = p => {
    const d = DEFINICION[p.ResultType];
    if (!d) return null;
    const per = new Set((cronologias.get(p.IdMatch) || []).map(e => e.Period));
    const esperado = per.has(11) ? 'penales' : per.has(7) || per.has(9) ? 'prorroga' : 'tiempo_regular';
    if (d !== esperado) throw new Error(`M${p.MatchNumber}: ResultType dice ${d} y la cronología ${esperado}`);
    return d;
  };
  escribir('partido',
    ['partido_id', 'fecha', 'hora_inicio', 'hora_termino', 'definicion', 'estadio_id', 'ronda_id', 'local_id', 'visitante_id'],
    porNumero.map(p => [p.MatchNumber, fecha(iso(p.LocalDate)), hora(iso(p.LocalDate)),
      finPartido.has(p.IdMatch) ? hora(local(p, finPartido.get(p.IdMatch))) : null,
      definicion(p), estadioId.get(p.Stadium.IdStadium), rondaId.get(p.IdStage), equipo(p.Home), equipo(p.Away)]));

  // Formación de cada selección en cada partido (Tactics del calendario: "4-2-3-1"); catálogo ordenado por nombre
  const tacticas = porNumero.flatMap(p => [p.Home, p.Away].filter(e => e && e.IdTeam && e.Tactics).map(e => [p.MatchNumber, selId.get(e.IdTeam), e.Tactics]));
  const formaciones = [...new Set(tacticas.map(t => t[2]))].sort();
  const formacionId = new Map(formaciones.map((f, i) => [f, i + 1]));
  escribir('formacion', ['formacion_id', 'nombre'], formaciones.map((f, i) => [i + 1, f]));
  escribir('formacion_partido', ['partido_id', 'seleccion_id', 'formacion_id'], tacticas.map(([n, s, f]) => [n, s, formacionId.get(f)]));

  // Estadísticas de cada selección en cada partido (FIFA Data Hub), las de catalogos.json
  escribir('estadistica', ['estadistica_id', 'nombre'], C.estadistica.map((x, i) => [i + 1, x.nombre]));
  const filasEst = [], sinDato = new Set();
  for (const p of porNumero) {
    const stats = statsEquipo.get(p.IdMatch);
    for (const e of [p.Home, p.Away]) {
      if (!e || !e.IdTeam) continue;
      const lista = stats[e.IdTeam];
      if (!lista) throw new Error(`M${p.MatchNumber}: el Data Hub no trae estadísticas de ${e.Abbreviation}`);
      C.estadistica.forEach((x, i) => {
        const s = lista.find(y => y[0] === x.clave_fdh);
        if (!s || typeof s[1] !== 'number') { sinDato.add(`M${p.MatchNumber} ${e.Abbreviation}`); return; }
        filasEst.push([p.MatchNumber, i + 1, selId.get(e.IdTeam), Math.round(s[1] * x.escala * 100) / 100]);
      });
    }
  }
  // El M16 no trae las estadísticas de seguimiento (internadas, líneas de pase, rupturas, cambios de orientación y
  // presiones): esas filas no se insertan.
  if (sinDato.size) console.log(`  sin algunas estadísticas en el Data Hub: ${[...sinDato].join(', ')}`);
  escribir('estadistica_partido', ['partido_id', 'estadistica_id', 'seleccion_id', 'valor'], filasEst);


  // 21 Cronología: cada evento de cada partido, en orden de partido y de hora del evento.
  // entra_id = quien hace la jugada (o el jugador que entra en una sustitución);
  // sale_id = el jugador que sale, solo en sustituciones. Las amonestaciones a técnicos
  // vienen en IdPerson; si la persona no está en las convocatorias queda nula.
  const filasCrono = [];
  let sinPersona = 0;
  const persona = fifaId => {
    if (!fifaId) return null;
    if (!personaId.has(fifaId)) { sinPersona++; return null; }
    return personaId.get(fifaId);
  };
  for (const p of porNumero) {
    const lista = [...cronologias.get(p.IdMatch)].sort((a, b) => iso(a.Timestamp) - iso(b.Timestamp));
    for (const e of lista) {
      const m = (e.MatchMinute || '').match(/^(\d+)'(?:\+(\d+)')?$/);
      if (e.MatchMinute && !m) throw new Error(`Minuto inesperado: ${e.MatchMinute}`);
      // La doble amonestación (tipo 4) llega como un solo evento: se guarda además su tarjeta roja (tipo 3)
      for (const tipo of e.Type === 4 ? [4, 3] : [e.Type])
        filasCrono.push([filasCrono.length + 1, p.MatchNumber, eventoId.get(tipo), PERIODO[e.Period],
          m ? Number(m[1]) : null, m && m[2] ? Number(m[2]) : null,
          persona(e.IdPlayer || e.IdPerson), e.Type === 5 ? persona(e.IdSubPlayer) : null]);
    }
  }
  // Premios al final de la cronología: el jugador de cada partido y los del torneo en la final
  const premio = (partido, nombre, x) => {
    if (!personaId.has(x.id_fifa)) throw new Error(`${nombre}: ${x.jugador} no está en las convocatorias`);
    filasCrono.push([filasCrono.length + 1, partido, EVENTOS.findIndex(([n]) => n === nombre) + 1, 'fin_del_partido', null, null, personaId.get(x.id_fifa), null]);
  };
  if (PREMIOS.jugador_del_partido.length !== porNumero.length) throw new Error('Falta el jugador de algún partido');
  for (const x of PREMIOS.jugador_del_partido) premio(x.partido, 'Jugador del partido', x);
  for (const x of PREMIOS.torneo) premio(porNumero[porNumero.length - 1].MatchNumber, x.premio, x);
  escribir('cronologia',
    ['cronologia_id', 'partido_id', 'evento_id', 'periodo', 'minuto', 'tiempo_agregado', 'entra_id', 'sale_id'], filasCrono);
  if (sinPersona) console.log(`  ${sinPersona} personas de la cronología no están en las convocatorias (quedan nulas)`);

  // 22 Alineación: los jugadores de cada equipo en cada partido (Players de /live/football):
  // Status 1 = titular, 2 = suplente; Captain = capitán de ese partido. Se valida que cada
  // equipo tenga 11 titulares y un solo capitán, y que el capitán sea titular. Ataque, creatividad
  // y defensa: power rankings de la FIFA (Data Hub /v1/powerranking/match/{IdIFES}.json,
  // outfieldPlayers), truncados a 2 decimales como en la página. Los arqueros (goalkeepers) traen otras dos
  // métricas: defensa de la portería (defendingTheGoalScore) y con la posesión del balón (inPossessionScore).
  // 0 para quien no tiene puntuación y en las métricas que no son de su tipo.
  const filasAlin = [];
  const dosDecimales = x => Math.trunc(Math.round(x * 1e6) / 1e4) / 100;
  let conPuntuacion = 0, arquerosConPuntuacion = 0;
  for (const p of porNumero) {
    const l = await api(`/live/football/${COMP}/${TEMP}/${p.IdStage}/${p.IdMatch}`);
    const ranking = await fdh(`/v1/powerranking/match/${p.Properties.IdIFES}.json`);
    const puntuacion = new Map();
    const agregar = (r, v) => {
      if (v.some(x => !(x >= 0 && x <= 10))) throw new Error(`M${p.MatchNumber}: power ranking fuera de 0-10 del jugador ${r.playerId}`);
      if (puntuacion.has(String(r.playerId))) throw new Error(`M${p.MatchNumber}: el jugador ${r.playerId} viene dos veces en el power ranking`);
      puntuacion.set(String(r.playerId), v);
    };
    for (const r of ranking.outfieldPlayers || [])
      agregar(r, [r.attackingScore, r.creativityScore, r.defensiveScore, 0, 0].map(dosDecimales));
    for (const r of ranking.goalkeepers || [])
      agregar(r, [0, 0, 0, r.defendingTheGoalScore, r.inPossessionScore].map(dosDecimales));
    arquerosConPuntuacion += (ranking.goalkeepers || []).length;
    const alineados = new Set([l.HomeTeam, l.AwayTeam].flatMap(t => t.Players.map(j => String(j.IdPlayer))));
    for (const id of puntuacion.keys())
      if (!alineados.has(id)) throw new Error(`M${p.MatchNumber}: el jugador ${id} tiene power ranking y no está en la alineación`);
    conPuntuacion += puntuacion.size;
    for (const t of [l.HomeTeam, l.AwayTeam]) {
      const titulares = t.Players.filter(j => j.Status === 1).length;
      const capitanes = t.Players.filter(j => j.Captain);
      if (titulares !== 11 || capitanes.length !== 1 || capitanes[0].Status !== 1)
        throw new Error(`M${p.MatchNumber} ${t.Abbreviation}: ${titulares} titulares y ${capitanes.length} capitanes`);
      const lista = [...t.Players].sort((a, b) => a.Status - b.Status || a.ShirtNumber - b.ShirtNumber);
      for (const j of lista) {
        if (!personaId.has(j.IdPlayer)) throw new Error(`M${p.MatchNumber}: jugador ${j.IdPlayer} fuera de la convocatoria`);
        filasAlin.push([p.MatchNumber, personaId.get(j.IdPlayer), j.Status === 1, !!j.Captain, ...(puntuacion.get(String(j.IdPlayer)) || [0, 0, 0, 0, 0])]);
      }
    }
  }
  console.log(`alineacion: ${conPuntuacion} jugadores con power ranking (${arquerosConPuntuacion} arqueros)`);
  escribir('alineacion', ['partido_id', 'personal_seleccion_id', 'titular', 'capitan', 'ataque', 'creatividad', 'defensa', 'defensa_porteria', 'con_posesion'], filasAlin);

  // 23 Árbitro y 24 Arbitraje: los oficiales de cada partido con su rol (Officials de /live/football)
  const listaArbitros = [...arbitros.values()].sort((a, b) =>
    (a.nombre[1] || a.nombre[0]).localeCompare(b.nombre[1] || b.nombre[0], 'es') || a.nombre[0].localeCompare(b.nombre[0], 'es'));
  const arbitroId = new Map(listaArbitros.map((a, i) => [a.id, i + 1]));
  escribir('arbitro', ['arbitro_id', 'nombre', 'apellido', 'pais_id'],
    listaArbitros.map((a, i) => [i + 1, a.nombre[0], a.nombre[1], paisId.get(a.pais)]));
  const filasArb = [], vistos = new Set();
  for (const d of designaciones.sort((a, b) => a.partido - b.partido || a.tipo - b.tipo)) {
    if (!rolId.has(d.tipo)) throw new Error(`OfficialType ${d.tipo} sin nombre en ROL`);
    const k = `${d.partido}-${d.arbitro}`;
    if (vistos.has(k)) throw new Error(`M${d.partido}: el oficial ${d.arbitro} aparece dos veces`);
    vistos.add(k);
    filasArb.push([d.partido, arbitroId.get(d.arbitro), rolId.get(d.tipo)]);
  }
  escribir('arbitraje', ['partido_id', 'arbitro_id', 'rol_id'], filasArb);

  // 25 Bloque_categoria y asientos: los bloques de cada estadio (mapas de la FIFA) en cada uno de sus
  // partidos. Un bloque puede tener varias categorías (delantera al frente, esquinas de otra categoría).
  // Los asientos de cada estadio suman exacto su capacidad FIFA (lo valida planEstadio).
  const categoriaId = new Map(C.categoria.map((x, i) => [x.nombre, i + 1]));
  const planes = new Map(), ingresos = new Map();
  for (const s of est) {
    const nombre = txt(s.Name);
    if (!BLOQUES[nombre]) throw new Error('Sin bloques en fuentes/bloques.json: ' + nombre);
    const plan = planEstadio(nombre, BLOQUES[nombre], FILAS, DATO_ESTADIO.get(nombre).capacidad_fifa);
    for (const p of plan) if (!categoriaId.has(p.categoria)) throw new Error(`${nombre}: categoría ${p.categoria} no está en el catálogo`);
    planes.set(estadioId.get(s.IdStadium), plan);
    ingresos.set(estadioId.get(s.IdStadium), ingresoPlan(nombre, plan, FILAS));
  }
  const filasBC = [];
  for (const p of porNumero) {
    const e = estadioId.get(p.Stadium.IdStadium);
    for (const parte of planes.get(e))
      filasBC.push([filasBC.length + 1, p.MatchNumber, categoriaId.get(parte.categoria), parte.nombre, ingresos.get(e).get(parte.nombre)]);
  }
  escribir('bloque_categoria', ['bloque_categoria_id', 'partido_id', 'categoria_id', 'nombre', 'ingreso'], filasBC);
  escribirAsientos(planes, categoriaId);

  // 26 Cuenta: compradores generados (no reales); 4,500,000 de 62 países con el reparto de fuentes/cuentas.json
  const cuentas = generarCuentas(CUENTAS);
  const correos = new Set(cuentas.map(c => c[1]));
  if (correos.size !== cuentas.length) throw new Error('Correos de cuenta repetidos');
  if (cuentas.some(c => c[4] > '2008-04-01')) throw new Error('Cuenta menor de edad');

  // Precios aproximados por partido, categoría y fase, y paquetes con sus partidos (fuentes/precios.json)
  const PAIS_SEDE = { MEX: 'México', CAN: 'Canadá', USA: 'Estados Unidos' };
  const equipoDe = e => (e && e.IdTeam && equipos.has(e.IdTeam) ? { codigo: equipos.get(e.IdTeam).codigo, nombre: equipos.get(e.IdTeam).nombre } : null);
  const partidosVenta = porNumero.map(p => ({
    num: p.MatchNumber,
    ronda: RONDAS[rondaId.get(p.IdStage) - 1][0],
    paisSede: PAIS_SEDE[estadios.get(p.Stadium.IdStadium).IdCountry],
    estadio: txt(estadios.get(p.Stadium.IdStadium).Name),
    local: equipoDe(p.Home), visitante: equipoDe(p.Away),
    categorias: new Set(planes.get(estadioId.get(p.Stadium.IdStadium)).map(x => x.categoria)),
  }));
  const mapaNombres = lista => new Map(lista.map((x, i) => [x.nombre, i + 1]));
  const precios = generarPrecios(PRECIOS, partidosVenta,
    { categoria: categoriaId, fase: mapaNombres(C.fase_venta), tipo: mapaNombres(C.tipo_boleto) });
  // Método de pago: forma de pago y banco emisor (catalogos.json)
  const metodos = C.metodo_pago.map((x, i) => ({ id: i + 1, ...x }));
  escribir('metodo_pago', ['metodo_pago_id', 'nombre', 'emisor'], metodos.map(m => [m.id, m.nombre, m.emisor]));

  // Catálogo de precios: tipo_boleto con los 6 tipos base, detalle_catalogo con los partidos de cada tipo una vez
  // y catalogo_precio con el precio unitario por categoría y fase.
  const idsVenta = { categoria: categoriaId, fase: mapaNombres(C.fase_venta), tipo: mapaNombres(C.tipo_boleto) };
  const catalogo = catalogoB(precios, idsVenta);
  escribir('tipo_boleto', ['tipo_boleto_id', 'nombre'], catalogo.tipos);
  escribir('detalle_catalogo', ['detalle_catalogo_id', 'tipo_boleto_id', 'partido_id'], catalogo.detalle);
  escribir('catalogo_precio', ['catalogo_precio_id', 'detalle_catalogo_id', 'categoria_id', 'fase_venta_id', 'precio_base'], catalogo.catalogo);

  // Plan de venta: las órdenes de prueba de venta.js (un solo lado por orden) y el script que las compra, las paga y registra los movimientos
  const partidosPlan = partidosVenta.map((pv, i) => {
    const p = porNumero[i];
    const asientos = new Map();
    for (const x of muestraPlan(planes.get(estadioId.get(p.Stadium.IdStadium)), FILAS.muestra)) asientos.set(x.categoria, (asientos.get(x.categoria) || 0) + asientosParte(x));
    return { ...pv, inicio: iso(p.LocalDate).getTime(), asientos };
  });
  // Se borran las cuentas sin uso que pide cuentas.json (sin órdenes ni movimientos) y las demás se renumeran de 1 en adelante,
  // sin huecos (decisión del usuario, 08/12/2026); las órdenes y movimientos pasan al id nuevo antes de armar los planes
  let quedan;
  const venta = generarVenta(VENTA, partidosPlan, catalogo, idsVenta, C.fase_venta, cuentas, PRECIOS.boletos.anfitriones, metodos, (ordenes, movimientos) => {
    const usadas = new Set(ordenes.map(o => o.cuenta).concat(movimientos.map(m => m.destino)));
    quedan = borrarSinUso(cuentas, usadas, CUENTAS.borrar_sin_uso, CUENTAS.semilla + 3);
    const nuevo = new Map(quedan.map((c, i) => [c[0], i + 1]));
    for (const o of ordenes) o.cuenta = nuevo.get(o.cuenta);
    for (const m of movimientos) m.destino = nuevo.get(m.destino);
    if (ordenes.some(o => !o.cuenta) || movimientos.some(m => !m.destino)) throw new Error('Una orden o un movimiento quedó sin cuenta');
    quedan.forEach((c, i) => { c[0] = i + 1; c[1] = c[1].replace(/\d+@/,`${i + 1}@`); });
    if (new Set(quedan.map(c => c[1])).size !== quedan.length) throw new Error('Correos de cuenta repetidos al renumerar');
  });
  const porArchivo = VENTA.filas_por_archivo;
  const partes = (tabla, columnas, filas, cabecera) => {
    PARTES[tabla] = Math.max(1, Math.ceil(filas.length / porArchivo));
    escribirPartes(tabla, columnas, filas, porArchivo, cabecera);
  };
  partes('plan_venta', COLUMNAS_PLAN, venta.filas, CABECERA_PLAN);
  partes('plan_orden', COLUMNAS_ORDEN, venta.planOrden, CABECERA_ORDEN);
  partes('plan_linea', COLUMNAS_LINEA, venta.planLinea, CABECERA_LINEA);
  partes('plan_pago', COLUMNAS_PAGO, venta.planPago, CABECERA_PAGO);
  guardar(path.join(SALIDA, ARCHIVO_VENTA), scriptVenta(venta));
  guardar(path.join(SALIDA, ARCHIVO_MASIVA), scriptMasiva());
  guardar(path.join(__dirname, '..', 'pruebas', 'casos_venta.md'), venta.catalogo);
  const pagadas = venta.ordenes.filter(o => o.estado === 'pagada').length;
  console.log(`${ARCHIVO_VENTA}: ${venta.ordenes.filter(o => o.caso).length} órdenes de casos, ${venta.filas.length} pasos, ${venta.movimientos.length} movimientos`);
  console.log(`${ARCHIVO_MASIVA}: ${venta.planOrden.length} órdenes, ${venta.planLinea.length} líneas, ${venta.planPago.length} pagos`);
  console.log(`venta: ${venta.ordenes.length} órdenes (${pagadas} pagadas), ${venta.boletos} boletos`);
  console.log('boletos por tipo: ' + Object.entries(venta.vendidos).map(([k, v]) => `${k} ${v}`).join(', '));
  const ocu = [...venta.ocupacion].map(([n, o]) => ({ n, v: o.vendidos, pct: o.vendidos / o.asientos }));
  console.log(`ocupación por partido: mín ${(100 * Math.min(...ocu.map(o => o.pct))).toFixed(2)} %, máx ${(100 * Math.max(...ocu.map(o => o.pct))).toFixed(2)} %`);
  const nombreP = n => { const p = partidosPlan.find(x => x.num === n); return `M${n} ${p.local ? p.local.nombre : '?'}-${p.visitante ? p.visitante.nombre : '?'}`; };
  const orden = [...ocu].sort((a, b) => b.v - a.v);
  console.log('más boletos: ' + orden.slice(0, 8).map(o => `${nombreP(o.n)} ${o.v} (${(100 * o.pct).toFixed(1)} %)`).join('; '));
  console.log('menos boletos: ' + orden.slice(-5).map(o => `${nombreP(o.n)} ${o.v} (${(100 * o.pct).toFixed(1)} %)`).join('; '));
  const porPais = new Map();
  const paisDe = new Map(quedan.map(c => [c[0], c[9]]));
  for (const o of venta.ordenes) porPais.set(paisDe.get(o.cuenta), (porPais.get(paisDe.get(o.cuenta)) || 0) + 1);
  console.log('órdenes por país: ' + [...porPais].sort((a, b) => b[1] - a[1]).map(([p, n]) => `${p} ${n}`).join(', '));
  // Las cuentas se escriben al final, con los planes de venta ya escritos y fuera de memoria; la contraseña y el género se agregan aquí por lo mismo
  venta.filas = venta.planOrden = venta.planLinea = venta.planPago = null;
  const paisCuenta = new Map(CUENTAS.paises.map(p => [p.pais, p]));
  for (const c of quedan) c.push(contrasena(c[0], CUENTAS.semilla + 2), genero(c, CUENTAS, paisCuenta));
  PARTES.cuenta = Math.ceil(quedan.length / CUENTAS.por_archivo);
  escribirPartes('cuenta', ['cuenta_id', 'correo', 'nombre', 'apellido', 'fecha_nacimiento', 'telefono', 'direccion',
    'codigo_postal', 'ciudad', 'pais', 'aficionado_de', 'contrasena', 'genero'], quedan, CUENTAS.por_archivo);
  const generos = new Map();
  for (const c of quedan) generos.set(c[12], (generos.get(c[12]) || 0) + 1);
  console.log('cuentas por género: ' + [...generos].map(([g, n]) => `${g} ${n}`).join(', '));
  console.log(`cuentas: ${quedan.length} (${CUENTAS.borrar_sin_uso} borradas sin uso)`);
  const cuentasPais = new Map();
  for (const c of quedan) cuentasPais.set(c[9], (cuentasPais.get(c[9]) || 0) + 1);
  console.log('cuentas por país: ' + [...cuentasPais].sort((a, b) => b[1] - a[1]).map(([p, n]) => `${p} ${n}`).join(', '));

  escribirCarga();
})().catch(e => { console.error(e.message); process.exit(1); });
