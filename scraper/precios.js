// Paquetes (individual, estadio, equipo y series de hospitalidad) con sus partidos, y la oferta_boleto: un precio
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
