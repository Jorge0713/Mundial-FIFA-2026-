// Productos con precio aproximado (fuentes/precios.json): listas de precios de boletos por partido,
// categoría y fase, y paquetes de hospitalidad. Lo usa scrapear.js.

const redondea = (v, paso) => Math.round(v / paso) * paso;

// partidos: [{ num, ronda, paisSede, local, visitante, estadio }] con local/visitante = { id, codigo, nombre } o null
// ids: { categoria, fase, nivel, paquete } mapas nombre -> id
function generarPrecios(P, partidos, ids, versiones) {
  const B = P.boletos, H = P.hospitalidad;
  const juegaAnfitrion = p => [p.local, p.visitante].some(e => e && B.anfitriones.includes(e.codigo));
  const productos = [], listas = [], hospitalidades = [], hospPartido = [];
  const nuevoProducto = precio => {
    if (!(precio > 0)) throw new Error('Precio inválido: ' + precio);
    productos.push([productos.length + 1, precio]);
    return productos.length;
  };

  // Listas de precios: cada partido x categoría con asientos x fase general
  const categorias = [];
  for (const [cat, f] of Object.entries(B.factor_categoria)) {
    categorias.push([cat, f]);
    if (cat !== 'Categoría 4') categorias.push([cat + ' Delantera', f * B.factor_delantera]);
  }
  for (const p of partidos) {
    const base = (p.num === 1 ? B.inauguracion_categoria_1 : B.categoria_1_por_ronda[p.ronda])
      * B.factor_pais_sede[p.paisSede] * (juegaAnfitrion(p) && p.num !== 1 ? B.factor_anfitrion_juega : 1);
    if (!base) throw new Error(`M${p.num}: sin precio base para ${p.ronda}`);
    for (const [cat, fCat] of categorias)
      for (const [fase, fFase] of Object.entries(B.factor_fase)) {
        if (!ids.categoria.has(cat) || !ids.fase.has(fase)) throw new Error(`Falta ${cat} o ${fase} en el catálogo`);
        const precio = Math.max(B.minimo, redondea(base * fCat * fFase, 5));
        listas.push([nuevoProducto(precio), p.num, ids.categoria.get(cat), ids.fase.get(fase)]);
      }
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
        const suma = lista.reduce((s, p) => s + precioPartido(nivel, version, p), 0);
        const precio = redondea(lista.length > 1 ? suma * H.descuento_serie : suma, 25);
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

  return { productos, listas, hospitalidades, hospPartido };
}

module.exports = { generarPrecios };
