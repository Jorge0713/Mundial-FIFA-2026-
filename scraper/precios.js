// Precios y catálogo de la venta (fuentes/precios.json). Un precio aproximado por partido, categoría y fase, y los
// 6 tipos reales de boleto (decisión del usuario, 07/12/2026): normales Individual, Boleto de estadio y Boleto de
// equipo; hospitalidad Single Match, Venue Series y Follow My Team. Cada tipo es de un solo lado. Un paquete no
// tiene precio propio: cuesta la suma de sus partidos. Lo usa scrapear.js.

// Redondeo al múltiplo de paso, a la mitad hacia arriba. Antes se quitan los errores de los decimales binarios
// (1000 × 0.69 × 1.25 da 862.4999…, que debe redondear a 865 y no a 860)
const redondea = (v, paso) => Math.round(Number((v / paso).toFixed(9))) * paso;
const NIVELES = ['Pitchside Lounge', 'VIP', 'Trophy Lounge', 'Champions Club', 'FIFA Pavilion'];
const FASES_PAQUETE = ['Sorteo preferente de Visa', 'Sorteo anticipado'];
const CATS_PAQUETE = ['Categoría 1', 'Categoría 2', 'Categoría 3'];
const HOSPITALIDAD = 'Hospitalidad';

// partidos: [{ num, ronda, paisSede, local, visitante, estadio, categorias }] con local/visitante = { codigo, nombre } o null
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
    for (const cat of NIVELES) {
      if (!p.categorias.has(cat)) throw new Error(`M${p.num} no tiene bloques de ${cat}`);
      agregar(p, cat, HOSPITALIDAD, precioHospitalidad(p, cat));
    }
  }

  // Tipos con sus partidos. Individual y Single Match traen los 104 (el partido se elige al comprar)
  const agregarPaquete = (tipo, nombre, lista) => {
    paquetes.push([paquetes.length + 1, idDe(ids.tipo, tipo), nombre]);
    for (const p of lista) detallePaquete.push([paquetes.length, p.num]);
  };
  const porNombre = mapa => [...mapa].sort((a, b) => a[0].localeCompare(b[0], 'es'));
  const grupos = partidos.filter(p => p.ronda === 'Fase de grupos');
  const final = partidos.find(p => p.ronda === 'Final');
  const debuts = new Set(B.anfitriones.map(c => grupos.find(p => [p.local, p.visitante].some(e => e && e.codigo === c))?.num));
  if (debuts.has(undefined) || debuts.size !== B.anfitriones.length) throw new Error('No encontré el debut de cada anfitrión');
  const porEstadio = new Map();
  for (const p of partidos) (porEstadio.get(p.estadio) || porEstadio.set(p.estadio, []).get(p.estadio)).push(p);
  const selecciones = new Map();
  for (const p of grupos) for (const e of [p.local, p.visitante]) if (e) (selecciones.get(e.nombre) || selecciones.set(e.nombre, { codigo: e.codigo, lista: [] }).get(e.nombre)).lista.push(p);
  for (const [nombre, s] of selecciones) if (s.lista.length !== 3) throw new Error(`${nombre}: ${s.lista.length} partidos de grupos`);

  agregarPaquete('individual', 'Individual', partidos);
  // Boleto de estadio: partidos de grupos del estadio menos el debut de cada anfitrión, más su primera eliminatoria
  for (const [estadio, suyos] of porNombre(porEstadio)) {
    const lista = suyos.filter(p => p.ronda === 'Fase de grupos' && !debuts.has(p.num));
    const elim = suyos.find(p => p.ronda !== 'Fase de grupos');
    if (elim) lista.push(elim);
    if (lista.length < 2) throw new Error('Boleto de estadio sin partidos: ' + estadio);
    agregarPaquete('estadio', `Boleto de estadio · ${estadio}`, lista);
  }
  // Boleto de equipo: los 3 partidos de grupos de cada una de las 48 selecciones
  for (const [nombre, s] of porNombre(selecciones)) agregarPaquete('equipo', `Boleto de equipo · ${nombre}`, s.lista);
  // Single Match: cualquier partido menos la final (la final solo viene en la Venue Series de Nueva York/Nueva Jersey)
  agregarPaquete('single match', 'Single Match', partidos.filter(p => p !== final));
  // Venue Series: todos los partidos del estadio (de 4 a 9), con la final en Nueva York/Nueva Jersey
  for (const [estadio, suyos] of porNombre(porEstadio)) agregarPaquete('venue series', `Venue Series · ${estadio}`, suyos);
  // Follow My Team: los 3 partidos de grupos y el de dieciseisavos de las selecciones no anfitrionas (las eliminadas
  // en grupos se quedan con 3)
  const dieciseisavos = partidos.filter(p => p.ronda === 'Dieciseisavos de final');
  for (const [nombre, s] of porNombre(selecciones))
    if (!B.anfitriones.includes(s.codigo)) {
      const r32 = dieciseisavos.find(p => [p.local, p.visitante].some(e => e && e.nombre === nombre));
      agregarPaquete('follow my team', `Follow My Team · ${nombre}`, r32 ? [...s.lista, r32] : s.lista);
    }

  return { ofertas, paquetes, detallePaquete };
}

// Catálogo: tipo_boleto con los 6 tipos base (decisión del usuario, 07/12/2026: nada de un tipo por sede o selección),
// detalle_catalogo con los partidos de cada tipo una sola vez y catalogo_precio (precio unitario de cada partido del
// tipo por categoría y fase). Los partidos de un tipo son la unión de sus paquetes: la sede del paquete sale del estadio
// del partido y la selección de quien lo juega. El precio solo depende del partido, la categoría y la fase.
// Individual: los 104 partidos, las categorías normales con bloques en las 4 fases generales. Single Match: los 103
// partidos sin la final, los 5 niveles en la fase de hospitalidad. Boleto de estadio y de equipo: Categorías 1 a 3 en
// la preventa Visa y el sorteo anticipado. Venue Series y Follow My Team: los 5 niveles en la fase de hospitalidad.
const NOMBRE_TIPO = { 'individual': 'Individual', 'estadio': 'Boleto de estadio', 'equipo': 'Boleto de equipo',
  'single match': 'Single Match', 'venue series': 'Venue Series', 'follow my team': 'Follow My Team' };
function catalogoB(precios, ids) {
  const tipos = [], detalle = [], catalogo = [], claveTipo = new Map();
  const tipoDe = new Map(precios.paquetes.map(p => [p[0], p[1]]));
  const partidosDe = new Map();
  for (const [paq, num] of precios.detallePaquete) {
    const t = tipoDe.get(paq);
    (partidosDe.get(t) || partidosDe.set(t, new Set()).get(t)).add(num);
  }
  const ofertasDe = new Map();
  for (const o of precios.ofertas) (ofertasDe.get(o[1]) || ofertasDe.set(o[1], []).get(o[1])).push(o);
  const hosp = ids.fase.get(HOSPITALIDAD);
  const combosPaquete = CATS_PAQUETE.flatMap(c => FASES_PAQUETE.map(f => [ids.categoria.get(c), ids.fase.get(f)]));
  const combosHosp = NIVELES.map(n => [ids.categoria.get(n), hosp]);
  for (const [t, id] of [...ids.tipo].sort((a, b) => a[1] - b[1])) {
    if (!NOMBRE_TIPO[t]) throw new Error('Tipo de boleto desconocido: ' + t);
    tipos.push([id, NOMBRE_TIPO[t]]);
    claveTipo.set(t, id);
    const nums = [...(partidosDe.get(id) || [])].sort((a, b) => a - b);
    if (!nums.length) throw new Error('Tipo de boleto sin partidos: ' + t);
    for (const num of nums) {
      const dc = detalle.length + 1;
      detalle.push([dc, id, num]);
      const precio = new Map(ofertasDe.get(num).map(o => [`${o[2]}|${o[3]}`, o[4]]));
      const lista = t === 'individual' ? ofertasDe.get(num).filter(o => o[3] !== hosp).map(o => [o[2], o[3]]).sort((a, b) => a[0] - b[0] || a[1] - b[1])
        : t === 'estadio' || t === 'equipo' ? combosPaquete : combosHosp;
      for (const [cat, fase] of lista) {
        const p = precio.get(`${cat}|${fase}`);
        if (!(p > 0)) throw new Error(`${NOMBRE_TIPO[t]}: M${num} sin precio en ${cat}/${fase}`);
        catalogo.push([catalogo.length + 1, dc, cat, fase, p]);
      }
    }
  }
  return { tipos, detalle, catalogo, claveTipo };
}

module.exports = { generarPrecios, catalogoB };
