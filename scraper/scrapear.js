// Scraper de la API pública de la FIFA (Copa Mundial 2026) -> scripts de datos semilla
// Uso:  node scraper/scrapear.js
// Genera un .sql por tabla en datos_semilla/. Las respuestas de la API se guardan en
// scraper/.cache para no repetir peticiones; bórrala para volver a descargar.
const fs = require('fs');
const path = require('path');

const API = 'https://api.fifa.com/api/v3';
const COMP = 17, TEMP = 285023; // Copa Mundial de la FIFA 2026
const CACHE = path.join(__dirname, '.cache');
const SALIDA = path.join(__dirname, '..', 'datos_semilla');
// Mapa de tabla a módulo (subcarpeta dentro de datos_semilla/)
const MODULO = {
  pais: 'partidos', anfitrion: 'partidos', grupo: 'partidos', ronda: 'partidos',
  seleccion: 'partidos', ciudad_sede: 'partidos', estadio: 'partidos',
  personal_seleccion: 'partidos', jugador: 'partidos', cuerpo_tecnico: 'partidos',
  evento: 'partidos', rol: 'partidos', partido: 'partidos', cronologia: 'partidos',
  alineacion: 'partidos', arbitro: 'partidos', arbitraje: 'partidos',
  nivel: 'venta', amenidad: 'venta', nivel_amenidad: 'venta', paquete: 'venta',
  categoria: 'venta', fase_venta: 'venta', partido_venta: 'venta',
  bloque_categoria: 'venta', cuenta: 'venta', oferta_precio: 'venta', oferta_boleto: 'venta', oferta_boleto_partido: 'venta', oferta_hospitalidad: 'venta',
  hospitalidad_partido: 'venta', plan_venta: 'venta',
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
// Bloques de los mapas de la FIFA, filas por anillo y formato de fila (numerico o letras)
const BLOQUES = require('./fuentes/bloques.json');
const FILAS = require('./fuentes/filas.json');
const { planEstadio, etiquetaFila, muestraPlan, asientosParte } = require('./asientos');
// Cuentas de compradores generadas (2,000, recorte del 30/11/2026)
const CUENTAS = require('./fuentes/cuentas.json');
const { generarCuentas } = require('./cuentas');
// Precios aproximados: ofertas de boletos y paquetes de hospitalidad
const PRECIOS = require('./fuentes/precios.json');
const { generarPrecios } = require('./precios');
// Venta simulada: plan de órdenes (las compra el procedimiento comprar en la base)
const VENTA = require('./fuentes/venta.json');
const { generarVenta, scriptVenta } = require('./venta');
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
const ORDEN = ['pais', 'anfitrion', 'grupo', 'ronda', 'seleccion', 'ciudad_sede', 'estadio',
  'personal_seleccion', 'jugador', 'cuerpo_tecnico', 'nivel', 'amenidad', 'nivel_amenidad', 'paquete',
  'categoria', 'fase_venta', 'evento', 'rol', 'partido_venta', 'partido', 'cronologia', 'alineacion',
  'arbitro', 'arbitraje', 'bloque_categoria', 'cuenta', 'oferta_precio', 'oferta_boleto', 'oferta_boleto_partido', 'oferta_hospitalidad', 'hospitalidad_partido', 'plan_venta'];
// Subtipos e intermedias: su primera columna no es una secuencia propia
const SIN_SERIAL = new Set(['jugador', 'cuerpo_tecnico', 'nivel_amenidad', 'alineacion', 'arbitraje', 'oferta_boleto', 'oferta_boleto_partido', 'oferta_hospitalidad', 'hospitalidad_partido', 'plan_venta']);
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

function escribirPartes(tabla, columnas, filas, porArchivo, cabecera = '') {
  const archivos = archivosDe(tabla);
  if (archivos.length * porArchivo < filas.length) throw new Error(`${tabla}: no caben ${filas.length} filas en ${archivos.length} archivos`);
  archivos.forEach((archivo, k) => {
    const parte = filas.slice(k * porArchivo, (k + 1) * porArchivo);
    const lineas = [`INSERT INTO ${tabla} (${columnas.join(', ')}) VALUES`, parte.map(r => `    (${r.map(sql).join(', ')})`).join(',\n') + ';', ''];
    if (k === 0 && cabecera) lineas.unshift(cabecera, '');
    if (k === archivos.length - 1 && !SIN_SERIAL.has(tabla))
      lineas.push(`SELECT setval(pg_get_serial_sequence('${tabla}', '${columnas[0]}'), (SELECT MAX(${columnas[0]}) FROM ${tabla}));`, '');
    fs.writeFileSync(path.join(SALIDA, archivo), lineas.join('\n'));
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
  fs.writeFileSync(path.join(SALIDA, archivoDe(tabla)), lineas.join('\n'));
  console.log(`${archivoDe(tabla)}: ${filas.length}`);
}

// Script que genera los asientos con generate_series a partir de plantillas: solo la muestra de filas.json
// (primer bloque de cada categoría y su primera fila en cada partido). Cada asiento sale con su oferta inicial
// (oferta_inicial): la de última hora de su partido y categoría; en hospitalidad, Pitchside Lounge estándar del
// partido individual o, en la final, de la primera serie. El script de la venta aparta los asientos vendidos.
const ARCHIVO_ASIENTOS = path.join('venta', `${String(ORDEN.length + 1).padStart(2, '0')}_genera_asiento.sql`);
// Script que ejecuta la venta con los procedimientos de esquema/03_venta.sql (va después de los asientos)
const ARCHIVO_VENTA = path.join('venta', `${String(ORDEN.length + 2).padStart(2, '0')}_genera_venta.sql`);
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
    'CREATE TEMP TABLE oferta_inicial AS',
    'SELECT obp.partido_venta_id, ob.categoria_id, ob.oferta_precio_id',
    'FROM oferta_boleto ob',
    'JOIN oferta_boleto_partido obp ON obp.oferta_precio_id = ob.oferta_precio_id',
    'JOIN fase_venta fv ON fv.fase_venta_id = ob.fase_venta_id',
    "WHERE ob.tipo_boleto = 'partido_individual' AND fv.nombre = 'Venta de última hora'",
    'UNION ALL',
    'SELECT * FROM (',
    '    SELECT DISTINCT ON (hp.partido_venta_id) hp.partido_venta_id, c.categoria_id, oh.oferta_precio_id',
    '    FROM oferta_hospitalidad oh',
    '    JOIN hospitalidad_partido hp ON hp.oferta_precio_id = oh.oferta_precio_id',
    '    JOIN paquete pq ON pq.paquete_id = oh.paquete_id',
    '    JOIN nivel n ON n.nivel_id = oh.nivel_id',
    "    JOIN categoria c ON c.nombre = 'Hospitalidad'",
    "    WHERE n.nombre = 'Pitchside Lounge' AND oh.version = 'estandar'",
    "    ORDER BY hp.partido_venta_id, pq.nombre <> 'Partido individual', oh.oferta_precio_id) h;",
    '',
    'INSERT INTO asiento (asiento_id, bloque_categoria_id, oferta_precio_id, fila, numero, accesible)',
    'SELECT row_number() OVER (ORDER BY bc.bloque_categoria_id, f.f, n.n), bc.bloque_categoria_id, oi.oferta_precio_id,',
    `    ${etiquetaFila(FILAS.formato_fila)}, n.n,`,
    `    (p.todo_desde > 0 AND f.f >= p.todo_desde) OR (p.ultima_fila AND f.f = p.filas_bloque AND n.n <= ${FILAS.accesibles_ultima_fila})`,
    'FROM bloque_categoria bc',
    'JOIN partido_venta pv ON pv.partido_venta_id = bc.partido_venta_id',
    'JOIN plantilla_asiento p ON p.estadio_id = pv.estadio_id AND p.nombre = bc.nombre AND p.categoria_id = bc.categoria_id',
    'JOIN oferta_inicial oi ON oi.partido_venta_id = bc.partido_venta_id AND oi.categoria_id = bc.categoria_id',
    'CROSS JOIN LATERAL generate_series(p.fila_desde, p.fila_hasta) AS f(f)',
    'CROSS JOIN LATERAL generate_series(1, p.por_fila + CASE WHEN f.f <= p.extra_hasta THEN 1 ELSE 0 END) AS n(n);',
    '',
    "SELECT setval(pg_get_serial_sequence('asiento', 'asiento_id'), (SELECT MAX(asiento_id) FROM asiento));",
    '',
    'DROP TABLE plantilla_asiento;',
    'DROP TABLE oferta_inicial;',
    '',
  ];
  fs.writeFileSync(path.join(SALIDA, ARCHIVO_ASIENTOS), lineas.join('\n'));
  console.log(`${ARCHIVO_ASIENTOS}: ${valores.length} plantillas de bloque (filas ${FILAS.formato_fila})`);
}

// 00_cargar_todo.sql: esquema, seeds en orden y funciones; borra seeds de tablas que ya no existen
function escribirCarga() {
  // Crea las subcarpetas de módulos si no existen
  for (const mod of ['partidos', 'venta']) fs.mkdirSync(path.join(SALIDA, mod), { recursive: true });
  // Vigentes: rutas relativas a SALIDA (ej. "partidos/01_seed_pais.sql")
  const vigentes = new Set(ORDEN.flatMap(archivosDe).concat([ARCHIVO_ASIENTOS, ARCHIVO_VENTA]));
  // Limpia seeds huérfanos en la raíz y en las subcarpetas
  for (const dir of [SALIDA, path.join(SALIDA, 'partidos'), path.join(SALIDA, 'venta')]) {
    if (!fs.existsSync(dir)) continue;
    const sub = dir === SALIDA ? '' : path.basename(dir) + path.sep;
    for (const f of fs.readdirSync(dir)) {
      const rel = sub + f;
      if ((/^\d\d_seed_.+\.sql$/.test(f) && !vigentes.has(rel)) ||
          (/^\d\d_genera_asiento\.sql$/.test(f) && rel !== ARCHIVO_ASIENTOS) ||
          (/^\d\d_genera_venta\.sql$/.test(f) && rel !== ARCHIVO_VENTA))
        { fs.unlinkSync(path.join(dir, f)); console.log(`borrado: ${rel}`); }
    }
  }
  // Genera \i con la ruta completa desde la raíz del proyecto (separador / para psql)
  const rutas = ORDEN.flatMap(archivosDe).concat([ARCHIVO_ASIENTOS])
    .map(a => `\\i datos_semilla/${a.split(path.sep).join('/')}`);
  const lineas = ['\\i esquema/01_esquema.sql', ...rutas, '\\i esquema/03_venta.sql',
    `\\i datos_semilla/${ARCHIVO_VENTA.split(path.sep).join('/')}`, '\\i esquema/02_funciones.sql', ''];
  fs.writeFileSync(path.join(SALIDA, '00_cargar_todo.sql'), lineas.join('\n'));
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

  // 01 País: solo los que se usan (países sede y nacionalidad del cuerpo técnico)
  const usados = new Set([...estadios.values()].map(s => s.IdCountry));
  for (const q of sel) for (const o of q.plantel.Officials) usados.add(o.IdCountry);
  for (const x of staff.values()) usados.add(x.ficha.IdCountry);
  for (const a of arbitros.values()) usados.add(a.pais);
  const paisId = new Map();
  const paisFilas = paises.filter(p => usados.has(p.IdCountry))
    .sort((a, b) => txt(a.Alias).localeCompare(txt(b.Alias), 'es'))
    .map((p, i) => { paisId.set(p.IdCountry, i + 1); return [i + 1, p.IdCountry, txt(p.Alias) || p.Name]; });
  const faltan = [...usados].filter(c => !paisId.has(c));
  if (faltan.length) throw new Error('Países sin catálogo: ' + faltan.join(', '));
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

  // 03 Ronda
  escribir('ronda', ['ronda_id', 'nombre', 'orden', 'es_eliminatoria'],
    RONDAS.map(([n, e], i) => [i + 1, n, i + 1, e]), 'Catálogo fijo del formato de 48 selecciones');

  // 04 Selección
  const selId = new Map();
  escribir('seleccion', ['seleccion_id', 'nombre', 'codigo', 'grupo_id'],
    sel.map((q, i) => { selId.set(q.id, i + 1); return [i + 1, q.nombre, q.codigo, grupoId.get(q.grupo)]; }));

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
      personal.push([++id, nom, ap, j.BirthDate.slice(0, 10), selId.get(q.id)]);
      personaId.set(j.IdPlayer, id);
      jugadores.push([id, POSICION[j.Position], j.JerseyNum]);
    }
    const of = [...q.plantel.Officials].sort((a, b) => a.Role - b.Role);
    for (const o of of) {
      const [nom, ap] = nombreOficial(o);
      personal.push([++id, nom, ap, o.BirthDate.slice(0, 10), selId.get(q.id)]);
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
      personal.push([++id, x.nombre[0], x.nombre[1], x.ficha.BirthDate.slice(0, 10), selId.get(q.id)]);
      personaId.set(x.id, id);
      tecnicos.push([id, paisId.get(x.ficha.IdCountry), x.cargo]);
    }
  }
  escribir('personal_seleccion',
    ['personal_seleccion_id', 'nombre', 'apellido', 'fecha_nacimiento', 'seleccion_id'], personal,
    'Convocatorias oficiales: jugadores ordenados por dorsal y después el cuerpo técnico de cada selección');
  escribir('jugador', ['personal_seleccion_id', 'posicion', 'dorsal'], jugadores);
  escribir('cuerpo_tecnico', ['personal_seleccion_id', 'pais_id', 'cargo'], tecnicos,
    'La FIFA solo publica dos cargos: director técnico (Role 0) y auxiliar técnico (Role 1)');

  // 10 a 16 Catálogos de hospitalidad y boletos (scraper/fuentes/catalogos.json)
  const C = CATALOGOS;
  escribir('nivel', ['nivel_id', 'nombre', 'descripcion'], C.nivel.map((x, i) => [i + 1, x.nombre, x.descripcion]));
  escribir('amenidad', ['amenidad_id', 'nombre'], C.amenidad.map((x, i) => [i + 1, x.nombre]));
  const idDe = (lista, nombre) => {
    const i = lista.findIndex(x => x.nombre === nombre);
    if (i < 0) throw new Error(`No existe "${nombre}" en catalogos.json`);
    return i + 1;
  };
  const nivelAmenidad = [];
  for (const n of C.nivel)
    for (const a of [...C.nivel_amenidad.todos, ...C.nivel_amenidad[n.nombre]])
      nivelAmenidad.push([idDe(C.nivel, n.nombre), idDe(C.amenidad, a)]);
  escribir('nivel_amenidad', ['nivel_id', 'amenidad_id'], nivelAmenidad);
  // Las versiones de cada nivel (catalogos.json, nivel_version) ya no son tabla: se usan como
  // atributo version de cada oferta de hospitalidad
  escribir('paquete', ['paquete_id', 'nombre', 'descripcion'], C.paquete.map((x, i) => [i + 1, x.nombre, x.descripcion]));
  escribir('categoria', ['categoria_id', 'nombre', 'descripcion'], C.categoria.map((x, i) => [i + 1, x.nombre, x.descripcion]));
  escribir('fase_venta', ['fase_venta_id', 'nombre', 'fecha_inicio', 'fecha_fin'],
    C.fase_venta.map((x, i) => [i + 1, x.nombre, x.fecha_inicio, x.fecha_fin]));

  // 17 Evento y 18 Rol: tipos que aparecen en los 104 partidos (cronología y árbitros)
  const tipoRol = new Set(), finPartido = new Map(), cronologias = new Map(), posesion = new Map();
  for (const p of partidos) {
    const ruta = `${COMP}/${TEMP}/${p.IdStage}/${p.IdMatch}`;
    const eventosPartido = (await api(`/timelines/${ruta}`)).Event || [];
    cronologias.set(p.IdMatch, eventosPartido);
    for (const e of eventosPartido)
      // Tipo 26 "Final de partido". El M85 lo trae dos veces (la segunda 27 minutos
      // después, ya sin juego): se toma el primero
      if (e.Type === 26 && (!finPartido.has(p.IdMatch) || e.Timestamp < finPartido.get(p.IdMatch)))
        finPartido.set(p.IdMatch, e.Timestamp);
    for (const o of (await api(`/live/football/${ruta}`)).Officials || []) tipoRol.add(o.OfficialType);
    // Posesión del balón (fracción 0 a 1 por equipo; el resto es balón en disputa)
    const stats = await fdh(`/v1/stats/match/${p.Properties.IdIFES}/teams.json`);
    const pos = e => { const s = e && (stats[e.IdTeam] || []).find(x => x[0] === 'Possession'); return s ? Math.round(s[1] * 10000) / 100 : null; };
    posesion.set(p.IdMatch, [pos(p.Home), pos(p.Away)]);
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

  // 19 Partido_venta (fecha, estadio, ronda) y 20 Partido (lo que pasó en la cancha), en orden de
  // número de partido: partido_venta_id = partido_id = M1..M104 de la FIFA.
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
  escribir('partido_venta', ['partido_venta_id', 'fecha', 'estadio_id', 'ronda_id'],
    porNumero.map(p => [p.MatchNumber, fecha(iso(p.LocalDate)), estadioId.get(p.Stadium.IdStadium), rondaId.get(p.IdStage)]));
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
    ['partido_id', 'partido_venta_id', 'hora_inicio', 'hora_termino', 'definicion', 'asistencia', 'local_id', 'visitante_id',
      'plantilla_local', 'plantilla_visitante', 'posesion_local', 'posesion_visitante'],
    porNumero.map(p => [p.MatchNumber, p.MatchNumber, hora(iso(p.LocalDate)),
      finPartido.has(p.IdMatch) ? hora(local(p, finPartido.get(p.IdMatch))) : null,
      definicion(p),
      p.Attendance ? Number(p.Attendance) : null,
      equipo(p.Home), equipo(p.Away),
      (p.Home && p.Home.Tactics) || null, (p.Away && p.Away.Tactics) || null,
      ...posesion.get(p.IdMatch)]));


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
      filasCrono.push([filasCrono.length + 1, p.MatchNumber, eventoId.get(e.Type), PERIODO[e.Period],
        m ? Number(m[1]) : null, m && m[2] ? Number(m[2]) : null,
        persona(e.IdPlayer || e.IdPerson), e.Type === 5 ? persona(e.IdSubPlayer) : null]);
    }
  }
  escribir('cronologia',
    ['cronologia_id', 'partido_id', 'evento_id', 'periodo', 'minuto', 'tiempo_agregado', 'entra_id', 'sale_id'], filasCrono);
  if (sinPersona) console.log(`  ${sinPersona} personas de la cronología no están en las convocatorias (quedan nulas)`);

  // 22 Alineación: los jugadores de cada equipo en cada partido (Players de /live/football):
  // Status 1 = titular, 2 = suplente; Captain = capitán de ese partido. Se valida que cada
  // equipo tenga 11 titulares y un solo capitán, y que el capitán sea titular. Ataque, creatividad
  // y defensa: power rankings de la FIFA (Data Hub /v1/powerranking/match/{IdIFES}.json,
  // outfieldPlayers), truncados a 2 decimales como en la página. Defensa de la portería y con la
  // posesión del balón: las dos métricas de los arqueros (goalkeepers). 0 para quien no tiene puntuación.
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
  const planes = new Map();
  for (const s of est) {
    const nombre = txt(s.Name);
    if (!BLOQUES[nombre]) throw new Error('Sin bloques en fuentes/bloques.json: ' + nombre);
    const plan = planEstadio(nombre, BLOQUES[nombre], FILAS, DATO_ESTADIO.get(nombre).capacidad_fifa);
    for (const p of plan) if (!categoriaId.has(p.categoria)) throw new Error(`${nombre}: categoría ${p.categoria} no está en el catálogo`);
    planes.set(estadioId.get(s.IdStadium), plan);
  }
  const filasBC = [];
  for (const p of porNumero)
    for (const parte of planes.get(estadioId.get(p.Stadium.IdStadium)))
      filasBC.push([filasBC.length + 1, p.MatchNumber, categoriaId.get(parte.categoria), parte.nombre]);
  escribir('bloque_categoria', ['bloque_categoria_id', 'partido_venta_id', 'categoria_id', 'nombre'], filasBC);
  escribirAsientos(planes, categoriaId);

  // 26 Cuenta: compradores generados (no reales); 25 % México, 25 % Canadá, 50 % Estados Unidos
  const cuentas = generarCuentas(CUENTAS);
  const correos = new Set(cuentas.map(c => c[1]));
  if (correos.size !== cuentas.length) throw new Error('Correos de cuenta repetidos');
  if (cuentas.some(c => c[4] > '2008-04-01')) throw new Error('Cuenta menor de edad');
  escribirPartes('cuenta', ['cuenta_id', 'correo', 'nombre', 'apellido', 'fecha_nacimiento', 'telefono', 'direccion',
    'codigo_postal', 'ciudad', 'pais'], cuentas, CUENTAS.por_archivo);

  // 27 a 31 Oferta_precio (supertipo con el precio), oferta de boleto (3 tipos) y oferta de hospitalidad: precios aproximados (fuentes/precios.json)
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
    { categoria: categoriaId, fase: mapaNombres(C.fase_venta), nivel: mapaNombres(C.nivel), paquete: mapaNombres(C.paquete) },
    Object.fromEntries(Object.entries(C.nivel_version).filter(([k]) => !k.startsWith('_'))));
  escribir('oferta_precio', ['oferta_precio_id', 'precio'], precios.productos);
  escribir('oferta_boleto', ['oferta_precio_id', 'tipo_boleto', 'categoria_id', 'fase_venta_id'], precios.listas);
  escribir('oferta_boleto_partido', ['oferta_precio_id', 'partido_venta_id'], precios.listaPartido);
  escribir('oferta_hospitalidad', ['oferta_precio_id', 'nivel_id', 'paquete_id', 'version', 'nombre'], precios.hospitalidades);
  escribir('hospitalidad_partido', ['oferta_precio_id', 'partido_venta_id'], precios.hospPartido);

  // 32 Plan de venta: las órdenes de prueba de casos_venta.js traducidas a ofertas, y el script que aparta
  // los asientos de cada oferta vendida, las compra y registra los movimientos
  const partidosPlan = partidosVenta.map((pv, i) => {
    const p = porNumero[i];
    const asientos = new Map();
    for (const x of muestraPlan(planes.get(estadioId.get(p.Stadium.IdStadium)), FILAS.muestra)) asientos.set(x.categoria, (asientos.get(x.categoria) || 0) + asientosParte(x));
    return { ...pv, inicio: iso(p.LocalDate).getTime(), asientos };
  });
  const venta = generarVenta({ ...VENTA, plazas_suite: FILAS.plazas_por_suite }, partidosPlan, precios,
    { categoria: categoriaId, fase: mapaNombres(C.fase_venta), nivel: mapaNombres(C.nivel), paquete: mapaNombres(C.paquete) },
    C.fase_venta, cuentas, PRECIOS.boletos.anfitriones);
  PARTES.plan_venta = Math.ceil(venta.filas.length / VENTA.ordenes_por_archivo);
  escribirPartes('plan_venta', ['plan_venta_id', 'orden', 'cuenta_id', 'oferta_precio_id', 'cantidad', 'fecha_hora', 'metodo_pago'], venta.filas,
    VENTA.ordenes_por_archivo,
    'CREATE TEMP TABLE plan_venta (plan_venta_id integer PRIMARY KEY, orden integer, cuenta_id integer, oferta_precio_id integer, cantidad smallint, fecha_hora timestamp, metodo_pago metodo_pago);');
  fs.writeFileSync(path.join(SALIDA, ARCHIVO_VENTA), scriptVenta(venta));
  fs.writeFileSync(path.join(__dirname, '..', 'pruebas', 'casos_venta.md'), venta.catalogo);
  console.log(`${ARCHIVO_VENTA}: ${venta.ordenes.length} órdenes, ${venta.filas.length} líneas, ${venta.boletos} boletos, ${venta.movimientos.length} movimientos`);

  escribirCarga();
})().catch(e => { console.error(e.message); process.exit(1); });
