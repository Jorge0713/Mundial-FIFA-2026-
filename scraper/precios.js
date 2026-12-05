// Paquetes (individual, estadio, equipo y series de hospitalidad) con sus partidos y un precio
// aproximado (fuentes/precios.json) por partido, categoría y fase. Un paquete no tiene precio propio: cuesta la
// suma de sus partidos. Lo usa scrapear.js.

const redondea = (v, paso) => Math.round(v / paso) * paso;

// partidos: [{ num, ronda, paisSede, local, visitante, estadio, categorias }] con local/visitante = { id, codigo, nombre } o null
// ids: { categoria, fase, tipo } mapas nombre -> id
function generarPrecios(P, partidos, ids) {
  const B = P.boletos, H = P.hospitalidad;
  const juegaAnfitrion = p => [p.local, p.visitante].some(e => e && B.anfitriones.includes(e.codigo));
  const ofertas = [], paquetes = [], detallePaquete = [];
  const idDe = (mapa, nombre) => { if (!mapa.has(nombre)) throw new Error('No está en el catálogo: ' + nombre); return mapa.get(nombre); };

  // Precio de un boleto de un partido en una categoría y fase
  const factorCat = {};
  for (const [cat, f] of Object.entries(B.factor_categoria)) {
    factorCat[cat] = f;
    if (cat !== 'Categoría 4') factorCat[cat + ' Delantera'] = f * B.factor_delantera;
  }
  const precioBoleto = (p, cat, fase) => {
    const base = (p.num === 1 ? B.inauguracion_categoria_1 : B.categoria_1_por_ronda[p.ronda])
      * B.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) && p.num !== 1 ? B.factor_anfitrion_juega : 1);
    return Math.max(B.minimo, redondea(base * factorCat[cat] * B.factor_fase[fase], 5));
  };
  const precioHospitalidad = (p, cat) => redondea(H.por_categoria[cat] * H.factor_ronda[p.ronda]
    * H.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) ? B.factor_anfitrion_juega : 1), 25);
  const agregar = (p, cat, fase, precio) => {
    if (!(precio > 0)) throw new Error(`M${p.num} ${cat} ${fase}: precio inválido ${precio}`);
    ofertas.push([ofertas.length + 1, p.num, idDe(ids.categoria, cat), idDe(ids.fase, fase), precio]);
  };
  for (const p of partidos) {
    for (const cat of Object.keys(factorCat).filter(c => p.categorias.has(c)))
      for (const fase of Object.keys(B.factor_fase)) agregar(p, cat, fase, precioBoleto(p, cat, fase));
    for (const cat of Object.keys(H.por_categoria)) {
      if (!p.categorias.has(cat)) throw new Error(`M${p.num} no tiene bloques de ${cat}`);
      agregar(p, cat, 'Hospitalidad', precioHospitalidad(p, cat));
    }
  }

  // El paquete Individual no lleva partidos: su partido es el de la oferta
  const agregarPaquete = (tipo, nombre, lista) => {
    paquetes.push([paquetes.length + 1, idDe(ids.tipo, tipo), nombre]);
    for (const p of lista) detallePaquete.push([paquetes.length, p.num]);
  };
  const porNombre = mapa => [...mapa].sort((a, b) => a[0].localeCompare(b[0], 'es'));
  const grupos = partidos.filter(p => p.ronda === 'Fase de grupos');
  const final = partidos.find(p => p.ronda === 'Final');
  agregarPaquete('individual', 'Individual', []);
  // Estadio: partidos de grupos del estadio menos el debut de cada anfitrión, más su primera eliminatoria
  const debuts = new Set(B.anfitriones.map(c => grupos.find(p => [p.local, p.visitante].some(e => e && e.codigo === c))?.num));
  if (debuts.has(undefined) || debuts.size !== B.anfitriones.length) throw new Error('No encontré el debut de cada anfitrión');
  const porEstadio = new Map();
  for (const p of partidos) (porEstadio.get(p.estadio) || porEstadio.set(p.estadio, []).get(p.estadio)).push(p);
  for (const [estadio, suyos] of porNombre(porEstadio)) {
    const lista = suyos.filter(p => p.ronda === 'Fase de grupos' && !debuts.has(p.num));
    const elim = suyos.find(p => p.ronda !== 'Fase de grupos');
    if (elim) lista.push(elim);
    if (lista.length < 2) throw new Error('Paquete de estadio sin partidos: ' + estadio);
    agregarPaquete('estadio', `Boleto de estadio · ${estadio}`, lista);
  }
  // Equipo: los 3 partidos de grupos de cada selección (con hospitalidad es sigue a tu selección)
  const selecciones = new Map();
  for (const p of grupos) for (const e of [p.local, p.visitante]) if (e) (selecciones.get(e.nombre) || selecciones.set(e.nombre, []).get(e.nombre)).push(p);
  for (const [nombre, lista] of porNombre(selecciones)) {
    if (lista.length !== 3) throw new Error(`${nombre}: ${lista.length} partidos de grupos`);
    agregarPaquete('equipo', `Boleto de equipo · ${nombre}`, lista);
  }
  for (const [estadio, suyos] of porNombre(porEstadio)) agregarPaquete('serie de sede', `Serie de sede · ${estadio}`, suyos.filter(p => p !== final));
  const usa = grupos.filter(p => [p.local, p.visitante].some(e => e && e.codigo === 'USA'));
  if (usa.length !== 3) throw new Error('Estados Unidos no tiene 3 partidos de grupos');
  agregarPaquete('serie multipartido', 'Serie multipartido · Estados Unidos y la final', [...usa, final]);
  const semis = partidos.filter(p => p.ronda === 'Semifinales');
  if (semis.length !== 2) throw new Error('Se esperaban 2 semifinales');
  agregarPaquete('camino a la final', 'Camino a la final · Semifinales y final', [...semis, final]);

  return { ofertas, paquetes, detallePaquete };
}

module.exports = { generarPrecios };

// Versión A (rama asociativa): catalogo_precio = tipo + categoría + fase + nombre, y la asociativa detalle_catalogo
// (catálogo, partido, precio_unitario) con el precio de cada partido. Individual: un catálogo por categoría y fase con
// todos los partidos que la tienen (el partido se elige al comprar). Cada paquete: un catálogo por categoría y fase en
// que se vende, con sus partidos (se compra completo). Estadio y equipo: Cat 1-3 en la preventa Visa y el sorteo
// anticipado; equipo con hospitalidad (sigue a tu selección) salvo los anfitriones; series: solo hospitalidad.
const NIVELES = ['Pitchside Lounge', 'VIP', 'Trophy Lounge', 'Champions Club', 'FIFA Pavilion'];
const FASES_PAQUETE = ['Sorteo preferente de Visa', 'Sorteo anticipado'];
const CATS_PAQUETE = ['Categoría 1', 'Categoría 2', 'Categoría 3'];
function catalogoA(precios, ids, partidos, anfitriones) {
  const nombre = (mapa, id) => { for (const [k, v] of mapa) if (v === id) return k; throw new Error('Sin nombre para ' + id); };
  const precio = new Map(precios.ofertas.map(([, num, cat, fase, p]) => [`${num}|${cat}|${fase}`, p]));
  const porNum = new Map(partidos.map(p => [p.num, p]));
  const catalogo = [], detalle = [], clave = new Map();
  const agregar = (tipo, cat, fase, texto, nums, llave) => {
    const id = catalogo.length + 1;
    const n = `${texto} · ${nombre(ids.categoria, cat)} · ${nombre(ids.fase, fase)}`;
    if (n.length > 150) throw new Error('Nombre de catálogo muy largo: ' + n);
    catalogo.push([id, tipo, cat, fase, n]);
    for (const num of nums) {
      const p = precio.get(`${num}|${cat}|${fase}`);
      if (!(p > 0)) throw new Error(`${n}: M${num} sin precio`);
      detalle.push([id, num, p]);
    }
    clave.set(llave, id);
  };
  const individual = ids.tipo.get('individual');
  const combos = [...new Set(precios.ofertas.map(([, , cat, fase]) => `${cat}|${fase}`))]
    .map(k => k.split('|').map(Number)).sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  for (const [cat, fase] of combos)
    agregar(individual, cat, fase, 'Individual',
      precios.ofertas.filter(o => o[2] === cat && o[3] === fase).map(o => o[1]).sort((a, b) => a - b), `individual|${cat}|${fase}`);
  const partidosDe = new Map(precios.paquetes.map(p => [p[0], []]));
  for (const [id, num] of precios.detallePaquete) partidosDe.get(id).push(num);
  for (const [id, tipo, texto] of precios.paquetes) {
    if (tipo === individual) continue;
    const nums = partidosDe.get(id).sort((a, b) => a - b);
    const t = nombre(ids.tipo, tipo);
    const combos = [];
    if (t === 'estadio' || t === 'equipo')
      for (const c of CATS_PAQUETE) for (const f of FASES_PAQUETE) combos.push([c, f]);
    let hosp = t !== 'estadio';
    if (t === 'equipo') {
      const codigos = nums.map(n => [porNum.get(n).local, porNum.get(n).visitante].filter(Boolean).map(e => e.codigo));
      const suyo = codigos[0].find(c => codigos.every(l => l.includes(c)));
      if (!suyo) throw new Error(texto + ': no encontré la selección común');
      hosp = !anfitriones.includes(suyo);
    }
    if (hosp) for (const nv of NIVELES) combos.push([nv, 'Hospitalidad']);
    for (const [c, f] of combos)
      agregar(tipo, ids.categoria.get(c), ids.fase.get(f), texto, nums, `${t}|${nums.join(',')}|${ids.categoria.get(c)}|${ids.fase.get(f)}`);
  }
  return { catalogo, detalle, clave };
}

module.exports.catalogoA = catalogoA;

// Versión B (rama detalle-del-detalle): tipo_boleto es el boleto concreto (Individual o cada paquete con su nombre),
// detalle_catalogo dice qué partidos trae cada tipo y catalogo_precio (detalle del detalle) guarda el precio unitario
// de cada partido del tipo por categoría y fase. Mismas reglas de categorías y fases que la versión A.
function catalogoB(precios, ids, partidos, anfitriones) {
  const nombre = (mapa, id) => { for (const [k, v] of mapa) if (v === id) return k; throw new Error('Sin nombre para ' + id); };
  const porNum = new Map(partidos.map(p => [p.num, p]));
  const individual = ids.tipo.get('individual');
  const tipos = [], detalle = [], catalogo = [], claveTipo = new Map();
  const partidosDe = new Map(precios.paquetes.map(p => [p[0], []]));
  for (const [id, num] of precios.detallePaquete) partidosDe.get(id).push(num);
  const ofertasDe = new Map();
  for (const o of precios.ofertas) (ofertasDe.get(o[1]) || ofertasDe.set(o[1], []).get(o[1])).push(o);
  for (const [id, kind, largo] of precios.paquetes) {
    // tipo_boleto.nombre es varchar(50): sin la palabra Estadio ("Boleto de estadio · Bahía de San Francisco")
    const texto = largo.replace(/· Estadio (de (la )?)?/, '· ');
    if (texto.length > 50) throw new Error('Nombre de tipo de boleto muy largo: ' + texto);
    tipos.push([id, texto]);
    const t = nombre(ids.tipo, kind);
    const nums = kind === individual ? [...ofertasDe.keys()].sort((a, b) => a - b) : partidosDe.get(id).sort((a, b) => a - b);
    claveTipo.set(kind === individual ? 'individual|' : `${t}|${nums.join(',')}`, id);
    const combos = [];
    if (kind !== individual) {
      if (t === 'estadio' || t === 'equipo')
        for (const c of CATS_PAQUETE) for (const f of FASES_PAQUETE) combos.push([ids.categoria.get(c), ids.fase.get(f)]);
      let hosp = t !== 'estadio';
      if (t === 'equipo') {
        const codigos = nums.map(n => [porNum.get(n).local, porNum.get(n).visitante].filter(Boolean).map(e => e.codigo));
        const suyo = codigos[0].find(c => codigos.every(l => l.includes(c)));
        if (!suyo) throw new Error(texto + ': no encontré la selección común');
        hosp = !anfitriones.includes(suyo);
      }
      if (hosp) for (const nv of NIVELES) combos.push([ids.categoria.get(nv), ids.fase.get('Hospitalidad')]);
    }
    for (const num of nums) {
      const dc = detalle.length + 1;
      detalle.push([dc, id, num]);
      const precio = new Map(ofertasDe.get(num).map(o => [`${o[2]}|${o[3]}`, o[4]]));
      const lista = kind === individual ? ofertasDe.get(num).map(o => [o[2], o[3]]).sort((a, b) => a[0] - b[0] || a[1] - b[1]) : combos;
      for (const [cat, fase] of lista) {
        const p = precio.get(`${cat}|${fase}`);
        if (!(p > 0)) throw new Error(`${texto}: M${num} sin precio en ${cat}/${fase}`);
        catalogo.push([catalogo.length + 1, dc, cat, fase, p]);
      }
    }
  }
  return { tipos, detalle, catalogo, claveTipo };
}

module.exports.catalogoB = catalogoB;
