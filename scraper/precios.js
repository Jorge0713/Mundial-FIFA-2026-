// Productos con precio aproximado (fuentes/precios.json): ofertas de boletos (3 tipos: individual,
// abono de sede y abono de selección) por categoría y fase, con sus partidos en oferta_boleto_partido,
// y paquetes de hospitalidad. Lo usa scrapear.js.

const redondea = (v, paso) => Math.round(v / paso) * paso;

// partidos: [{ num, ronda, paisSede, local, visitante, estadio }] con local/visitante = { id, codigo, nombre } o null
// ids: { categoria, fase, nivel, paquete } mapas nombre -> id
function generarPrecios(P, partidos, ids, versiones) {
  const B = P.boletos, H = P.hospitalidad;
  const juegaAnfitrion = p => [p.local, p.visitante].some(e => e && B.anfitriones.includes(e.codigo));
  const productos = [], listas = [], listaPartido = [], hospitalidades = [], hospPartido = [];
  const nuevoProducto = precio => {
    if (!(precio > 0)) throw new Error('Precio inválido: ' + precio);
    productos.push([productos.length + 1, precio]);
    return productos.length;
  };

  // Precio de un boleto de un partido en una categoría y fase
  const factorCat = {};
  for (const [cat, f] of Object.entries(B.factor_categoria)) {
    factorCat[cat] = f;
    if (cat !== 'Categoría 4') factorCat[cat + ' Delantera'] = f * B.factor_delantera;
  }
  const precioBoleto = (p, cat, fase) => {
    const base = (p.num === 1 ? B.inauguracion_categoria_1 : B.categoria_1_por_ronda[p.ronda])
      * B.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) && p.num !== 1 ? B.factor_anfitrion_juega : 1);
    if (!base) throw new Error(`M${p.num}: sin precio base para ${p.ronda}`);
    if (!(cat in factorCat) || !(fase in B.factor_fase)) throw new Error(`Sin factor para ${cat} o ${fase}`);
    return Math.max(B.minimo, redondea(base * factorCat[cat] * B.factor_fase[fase], 5));
  };
  // Una oferta de boleto por tipo, categoría y fase; un abono suma el precio de sus partidos
  const agregarLista = (tipo, lista, cats, fases, factor = 1) => {
    if (tipo !== 'partido_individual') conBloques(lista, cats);
    for (const cat of cats)
      for (const fase of fases) {
        if (!ids.categoria.has(cat) || !ids.fase.has(fase)) throw new Error(`Falta ${cat} o ${fase} en el catálogo`);
        const suma = lista.reduce((s, p) => s + precioBoleto(p, cat, fase), 0);
        const id = nuevoProducto(redondea(suma * factor, 5));
        listas.push([id, tipo, ids.categoria.get(cat), ids.fase.get(fase)]);
        for (const p of lista) listaPartido.push([id, p.num]);
      }
  };
  const T = B.tipos;
  // Individual: cada partido x sus categorías con bloques (de las 7 con asientos) x las 4 fases generales
  for (const p of partidos) agregarLista('partido_individual', [p], Object.keys(factorCat).filter(c => p.categorias.has(c)), Object.keys(B.factor_fase));
  // Los abonos solo usan categorías que tienen bloques en todos sus partidos
  const conBloques = (lista, cats) => { for (const c of cats) for (const p of lista) if (!p.categorias.has(c)) throw new Error(`M${p.num} no tiene bloques de ${c}`); };
  // Abono de sede: partidos de grupos del estadio menos el debut de cada anfitrión, más su primera eliminatoria
  const gruposDe = partidos.filter(p => p.ronda === 'Fase de grupos');
  const debuts = new Set(B.anfitriones.map(c => gruposDe.find(p => [p.local, p.visitante].some(e => e && e.codigo === c))?.num));
  if (debuts.has(undefined) || debuts.size !== B.anfitriones.length) throw new Error('No encontré el debut de cada anfitrión');
  const estadiosV = [...new Set(partidos.map(p => p.estadio))].sort((a, b) => a.localeCompare(b, 'es'));
  for (const estadio of estadiosV) {
    const lista = gruposDe.filter(p => p.estadio === estadio && !debuts.has(p.num));
    const elim = partidos.find(p => p.estadio === estadio && p.ronda !== 'Fase de grupos');
    if (elim) lista.push(elim);
    agregarLista('estadio', lista, T.estadio.categorias, T.estadio.fases, T.estadio.factor);
  }
  // Abono de selección: los 3 partidos de grupos de cada selección
  const selec = new Map();
  for (const p of gruposDe) for (const e of [p.local, p.visitante]) if (e) (selec.get(e.nombre) || selec.set(e.nombre, []).get(e.nombre)).push(p);
  for (const [nombre, lista] of [...selec].sort((a, b) => a[0].localeCompare(b[0], 'es'))) {
    if (lista.length !== 3) throw new Error(`${nombre}: ${lista.length} partidos de grupos`);
    agregarLista('equipo', lista, T.equipo.categorias, T.equipo.fases, T.equipo.factor);
  }

  // Hospitalidad: precio por persona de un partido según nivel, versión, ronda, país y si juega un anfitrión
  const precioPartido = (nivel, version, p) => H.partido_individual_por_nivel[nivel] * (version === 'plus' ? H.factor_plus : 1)
    * H.factor_ronda[p.ronda] * B.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) ? B.factor_anfitrion_juega : 1);
  const nombreVersion = { estandar: 'Estándar', plus: 'Plus' };
  const agregarPaquete = (paquete, etiqueta, lista) => {
    if (!ids.paquete.has(paquete)) throw new Error('Paquete no está en el catálogo: ' + paquete);
    for (const [nivel, vers] of Object.entries(versiones)) {
      if (!ids.nivel.has(nivel)) throw new Error('Nivel no está en el catálogo: ' + nivel);
      for (const version of vers) {
        // Cada partido a su precio de partido individual (redondeado a 25); la serie, la suma con el descuento
        const suma = lista.reduce((s, p) => s + redondea(precioPartido(nivel, version, p), 25), 0);
        const precio = lista.length > 1 ? Math.round(suma * H.descuento_serie * 100) / 100 : suma;
        const id = nuevoProducto(precio);
        hospitalidades.push([id, ids.nivel.get(nivel), ids.paquete.get(paquete), version, `${nivel} ${nombreVersion[version]} · ${paquete} · ${etiqueta}`]);
        for (const p of lista) hospPartido.push([id, p.num]);
      }
    }
  };
  const final = partidos.find(p => p.ronda === 'Final');
  for (const p of partidos) if (p !== final) agregarPaquete('Partido individual', `M${p.num}`, [p]);
  const porEstadio = new Map();
  for (const p of partidos) if (p !== final) (porEstadio.get(p.estadio) || porEstadio.set(p.estadio, []).get(p.estadio)).push(p);
  for (const [estadio, lista] of [...porEstadio].sort((a, b) => a[0].localeCompare(b[0], 'es'))) agregarPaquete('Serie de sede', estadio, lista);
  const grupos = partidos.filter(p => p.ronda === 'Fase de grupos');
  const selecciones = new Map();
  for (const p of grupos) for (const e of [p.local, p.visitante]) if (e && !B.anfitriones.includes(e.codigo)) (selecciones.get(e.nombre) || selecciones.set(e.nombre, []).get(e.nombre)).push(p);
  for (const [nombre, lista] of [...selecciones].sort((a, b) => a[0].localeCompare(b[0], 'es'))) {
    if (lista.length !== 3) throw new Error(`${nombre}: ${lista.length} partidos de grupos`);
    agregarPaquete('Sigue a tu selección', nombre, lista);
  }
  const usa = grupos.filter(p => [p.local, p.visitante].some(e => e && e.codigo === 'USA'));
  if (usa.length !== 3) throw new Error('Estados Unidos no tiene 3 partidos de grupos');
  agregarPaquete('Serie multipartido', 'Estados Unidos y la final', [...usa, final]);
  const semis = partidos.filter(p => p.ronda === 'Semifinales');
  if (semis.length !== 2) throw new Error('Se esperaban 2 semifinales');
  agregarPaquete('Camino a la final', 'Semifinales y final', [...semis, final]);

  return { productos, listas, listaPartido, hospitalidades, hospPartido };
}

module.exports = { generarPrecios };
