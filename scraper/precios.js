// Precios aproximados (fuentes/precios.json) de la rama refactorizado: un precio por categoría de cada
// partido y fase (precio_partido) y los paquetes de la FIFA como grupos de partidos (paquete y
// paquete_partido): boleto de estadio y de equipo, y las series de hospitalidad con su descuento.
// La hospitalidad son categorías (nivel y versión) con precio en la fase Venta de hospitalidad.
// Lo usa scrapear.js.

const redondea = (v, paso) => Math.round(v / paso) * paso;
const FASE_HOSPITALIDAD = 'Venta de hospitalidad';
const categoriaHospitalidad = (nivel, version) => (version === 'plus' ? `${nivel} Plus` : nivel);

// partidos: [{ num, ronda, paisSede, local, visitante, estadio, categorias: Set }] con local/visitante = { codigo, nombre } o null
// ids: { categoria, fase, tipo_paquete } mapas nombre -> id; versiones: nivel -> ['estandar', 'plus']
function generarPrecios(P, partidos, ids, versiones) {
  const B = P.boletos, H = P.hospitalidad;
  const juegaAnfitrion = p => [p.local, p.visitante].some(e => e && B.anfitriones.includes(e.codigo));
  const precios = [], paquetes = [], paquetePartido = [];

  // Boletos: precio de un partido en una categoría y fase
  const factorCat = {};
  for (const [cat, f] of Object.entries(B.factor_categoria)) {
    factorCat[cat] = f;
    if (cat !== 'Categoría 4') factorCat[cat + ' Delantera'] = f * B.factor_delantera;
  }
  const precioBoleto = (p, cat, fase) => {
    const base = (p.num === 1 ? B.inauguracion_categoria_1 : B.categoria_1_por_ronda[p.ronda])
      * B.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) && p.num !== 1 ? B.factor_anfitrion_juega : 1);
    if (!base) throw new Error(`M${p.num}: sin precio base para ${p.ronda}`);
    return Math.max(B.minimo, redondea(base * factorCat[cat] * B.factor_fase[fase], 5));
  };
  for (const p of partidos)
    for (const cat of Object.keys(factorCat).filter(c => p.categorias.has(c)))
      for (const fase of Object.keys(B.factor_fase)) {
        if (!ids.categoria.has(cat) || !ids.fase.has(fase)) throw new Error(`Falta ${cat} o ${fase} en el catálogo`);
        precios.push([p.num, cat, fase, precioBoleto(p, cat, fase)]);
      }

  // Hospitalidad: precio por persona de un partido según nivel, versión, ronda, país y si juega un anfitrión
  if (!ids.fase.has(FASE_HOSPITALIDAD)) throw new Error('Falta la fase ' + FASE_HOSPITALIDAD);
  const precioHospitalidad = (nivel, version, p) => redondea(H.partido_individual_por_nivel[nivel] * (version === 'plus' ? H.factor_plus : 1)
    * H.factor_ronda[p.ronda] * B.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) ? B.factor_anfitrion_juega : 1), 25);
  for (const p of partidos)
    for (const [nivel, vers] of Object.entries(versiones))
      for (const version of vers) {
        const cat = categoriaHospitalidad(nivel, version);
        if (!p.categorias.has(cat)) throw new Error(`M${p.num} no tiene suites de ${cat}`);
        precios.push([p.num, cat, FASE_HOSPITALIDAD, precioHospitalidad(nivel, version, p)]);
      }

  // Paquetes: grupos de partidos; los de boletos sin descuento (cuestan la suma de sus partidos) y las
  // series de hospitalidad con el descuento de precios.json
  const agregar = (tipo, nombre, lista, descuento) => {
    if (!ids.tipo_paquete.has(tipo)) throw new Error('Tipo de paquete no está en el catálogo: ' + tipo);
    const id = paquetes.length + 1;
    paquetes.push([id, ids.tipo_paquete.get(tipo), nombre, descuento]);
    for (const p of lista) paquetePartido.push([id, p.num]);
  };
  const T = B.tipos;
  const conBloques = (lista, cats) => { for (const c of cats) for (const p of lista) if (!p.categorias.has(c)) throw new Error(`M${p.num} no tiene bloques de ${c}`); };
  const grupos = partidos.filter(p => p.ronda === 'Fase de grupos');
  const debuts = new Set(B.anfitriones.map(c => grupos.find(p => [p.local, p.visitante].some(e => e && e.codigo === c))?.num));
  if (debuts.has(undefined) || debuts.size !== B.anfitriones.length) throw new Error('No encontré el debut de cada anfitrión');
  const estadios = [...new Set(partidos.map(p => p.estadio))].sort((a, b) => a.localeCompare(b, 'es'));
  for (const estadio of estadios) {
    const lista = grupos.filter(p => p.estadio === estadio && !debuts.has(p.num));
    const elim = partidos.find(p => p.estadio === estadio && p.ronda !== 'Fase de grupos');
    if (elim) lista.push(elim);
    conBloques(lista, T.estadio.categorias);
    agregar('Boleto de estadio', `Boleto de estadio · ${estadio}`, lista, 0);
  }
  const selec = new Map();
  for (const p of grupos) for (const e of [p.local, p.visitante]) if (e) (selec.get(e.nombre) || selec.set(e.nombre, []).get(e.nombre)).push(p);
  for (const [nombre, lista] of [...selec].sort((a, b) => a[0].localeCompare(b[0], 'es'))) {
    if (lista.length !== 3) throw new Error(`${nombre}: ${lista.length} partidos de grupos`);
    conBloques(lista, T.equipo.categorias);
    agregar('Boleto específico para un equipo', `Boleto de equipo · ${nombre}`, lista, 0);
  }
  const descuento = Math.round((1 - H.descuento_serie) * 100) / 100;
  const final = partidos.find(p => p.ronda === 'Final');
  const porEstadio = new Map();
  for (const p of partidos) if (p !== final) (porEstadio.get(p.estadio) || porEstadio.set(p.estadio, []).get(p.estadio)).push(p);
  for (const [estadio, lista] of [...porEstadio].sort((a, b) => a[0].localeCompare(b[0], 'es'))) agregar('Serie de sede', `Serie de sede · ${estadio}`, lista, descuento);
  const sigue = new Map();
  for (const p of grupos) for (const e of [p.local, p.visitante]) if (e && !B.anfitriones.includes(e.codigo)) (sigue.get(e.nombre) || sigue.set(e.nombre, []).get(e.nombre)).push(p);
  for (const [nombre, lista] of [...sigue].sort((a, b) => a[0].localeCompare(b[0], 'es'))) agregar('Sigue a tu selección', `Sigue a tu selección · ${nombre}`, lista, descuento);
  const usa = grupos.filter(p => [p.local, p.visitante].some(e => e && e.codigo === 'USA'));
  if (usa.length !== 3) throw new Error('Estados Unidos no tiene 3 partidos de grupos');
  agregar('Serie multipartido', 'Serie multipartido · Estados Unidos y la final', [...usa, final], descuento);
  const semis = partidos.filter(p => p.ronda === 'Semifinales');
  if (semis.length !== 2) throw new Error('Se esperaban 2 semifinales');
  agregar('Camino a la final', 'Camino a la final · Semifinales y final', [...semis, final], descuento);

  return { precios, paquetes, paquetePartido };
}

module.exports = { generarPrecios, categoriaHospitalidad, FASE_HOSPITALIDAD };
