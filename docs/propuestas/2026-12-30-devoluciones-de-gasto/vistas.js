// Las pantallas del teléfono. Calcan las de la app 2.4 (capturas/) y añaden solo lo que propone cada opción.
const din = (n, sig = '') => { const [a, b] = Math.abs(n).toLocaleString('en-US', {minimumFractionDigits: 2, maximumFractionDigits: 2}).split('.'); return `<span class="din"><small>S/</small> ${n < 0 ? '-' : sig}${a}<small>.${b}</small></span>`; };
const VERDE = '#22C55E', TEAL = '#14B8A6';
const redondo = (icono, color, cls = '') => `<span class="ico ${cls}" style="background:${color}">${ic(icono)}</span>`;
const cara = (y, cls = '') => `<span class="ico cara ${cls}" style="background:${y.color}">${y.q[0]}</span>`;
const G = BASE.gasto;
const nec = (t, c) => `<span class="ets"><span class="et" style="--c:${c}">${t}</span></span>`;

// La barra del gasto: lo tuyo, lo devuelto y lo que falta.
function barraGasto() {
  const d = Math.min(devuelto(), G.total), f = falta(), m = Math.max(0, cent(G.total - d - f));
  return `<div class="tres" role="img" aria-label="De ${plano(G.total)}: ${plano(m)} es tuyo, ${plano(d)} devuelto, ${plano(f)} por recibir"><i class="mio" style="flex-grow:${m}"></i><i class="dev" style="flex-grow:${d}"></i><i class="fal" style="flex-grow:${f}"></i></div><p class="leg" aria-hidden="true"><span><i class="mio"></i>Tuyo</span>${d ? '<span><i class="dev"></i>Devuelto</span>' : ''}${f ? '<span><i class="fal"></i>Falta</span>' : ''}</p>`;
}

// ---------- Nuevo registro ----------
function vForm() {
  const extra = {
    A: `<button type="button" class="opc ${E.espera ? 'si' : ''}" data-a="espera" aria-pressed="${E.espera}">${ic('arrow.uturn.backward')}<span>${E.espera ? `Me van a devolver <b>${plano(porVolver())}</b>` : 'Me van a devolver una parte'}</span>${ic(E.espera ? 'xmark' : 'plus', 'mini')}</button><p class="pista">${E.espera ? 'Te recordaremos lo que falte.' : 'Opcional. También puedes añadir devoluciones después.'}</p>`,
    B: `<button type="button" class="opc si" data-a="miparte">${ic('chart.pie')}<span>Lo mío: <b>${plano(G.mio)}</b> de ${plano(G.total)}</span>${ic('chevron.right', 'mini')}</button><p class="pista">Por recibir: ${plano(porVolver())}</p>`,
    C: `<button type="button" class="opc si" data-a="personas"><span class="caras">${BASE.yapes.map(y => cara(y, 'mi')).join('')}</span><span>Con Ana, Luis y Marta</span>${ic('chevron.right', 'mini')}</button><p class="pista">Tu parte: ${plano(G.mio)}. Te deben ${plano(porVolver())}</p>`,
    E: '',
  }[E.prop];
  return `<div class="hoja llena"><div class="hcab"><button type="button" class="redondo" data-a="nada:Primero guarda el gasto para probar la maqueta" aria-label="Cerrar">${ic('xmark')}</button><span class="tith gtit">Nuevo gasto ${ic('chevron.down', 'mini')}</span><span class="redondo">${ic('ellipsis')}</span></div>
  <div class="formu">${E.prop === 'E' ? `<span class="yo">${ic('person.fill')} Yo</span>` : ''}<b class="nom">${G.nombre}</b><small>¿Cuánto gastaste?</small><div class="montaza"><span class="pildora">S/</span><strong>100.00</strong></div>
  <span class="catch">${ic('basket.fill')} ${G.sub}</span><small class="pieg"><i class="pto" style="background:${VERDE}"></i> ${G.cat}</small>${extra ? `<div class="nuevo">${extra}</div>` : ''}</div>
  <div class="fpie"><div class="fch"><span class="pildora">${ic('calendar')} ${G.dia}</span><span class="pildora">${ic('creditcard.fill')} Visa</span><span class="pildora">${ic('number')}</span></div><button type="button" class="bpri ancho100" data-a="guardar">Guardar S/ 100.00</button></div></div>`;
}

// ---------- Filas de Registros ----------
const fila = ({icono, color, t, s, m, extra = '', cls = '', a = ''}) => {
  const h = `${icono}<span class="cu"><b>${t}</b><small>${s}</small></span><span class="der"><b class="${cls}">${m}</b>${extra}</span>`;
  return a ? `<button type="button" class="regi" data-a="${a}">${h}</button>` : `<div class="regi">${h}</div>`;
};
function filaGasto() {
  const c = cifras(), hay = devuelto() > 0 || E.prop !== 'A';
  const et = falta() ? `<span class="marca falta">Faltan ${plano(falta())}</span>` : hay ? `<span class="marca ok">Cuenta ${plano(c.cuenta)}</span>` : nec('Esencial', '#F59E0B');
  return fila({icono: redondo('basket.fill', VERDE), t: G.nombre, s: `${G.sub} • Visa`, m: din(-G.total), extra: et, a: 'detalle'});
}
const filaYape = y => y.est === 'suelto'
  ? fila({icono: redondo('arrow.uturn.backward.circle.fill', TEAL), t: y.q, s: 'Reembolsos • Cuenta sueldo', m: din(y.m), cls: 'entra', extra: '<span class="marca">Ingreso</span>', a: 'yape:' + y.id})
  : fila({icono: redondo('arrow.uturn.backward', '#0E7C5A'), t: y.q, s: `Devolución de ${G.nombre} • Cuenta sueldo`, m: din(y.m), cls: 'entra', a: 'yape:' + y.id});
const dia = (d, t) => `<div class="dia"><span>${d}</span><span>${t}</span></div>`;

function vRegistros() {
  const c = cifras(), ys = [...dentro(), ...sueltos()], ene = ys.filter(y => y.mes === 'ene'), hoy = ys.filter(y => y.mes === 'dic');
  const gasto = c.comida + 1650 + 80 + 64;
  return cab('Registros') + `<div class="hero"><div class="izq"><span class="rot">Tu saldo hoy</span><span class="cifra">${din(cent(c.sueldo + c.enero - c.visa))}</span><span class="flujo">${ic('arrow.down.left', 'fl ent')} ${plano(c.ingresos)} &nbsp;${ic('arrow.down.left', 'fl sal gira')} ${plano(gasto)}</span></div><div class="periodo"><span class="pildora">${ic('calendar')} ${ene.length ? 'Últimos 30 días' : 'Este mes'}</span></div></div>
  ${ene.length ? dia('lun, 4 ene', '') + `<div class="lista">${ene.map(filaYape).join('')}</div>` : ''}
  ${hoy.length ? dia('mié, 30 dic', '') + `<div class="lista">${hoy.slice().reverse().map(filaYape).join('')}</div>` : ''}
  ${E.gasto ? dia('mar, 29 dic', '') + `<div class="lista">${filaGasto()}</div>` : ''}
  ${dia('mar, 22 dic', '')}<div class="lista">${fila({icono: redondo('sparkles', '#FF0080'), t: 'Cineplanet', s: 'Espectáculos y eventos • Visa', m: din(-80), extra: nec('Opcional', '#EF4444')})}</div>
  ${dia('dom, 20 dic', '')}<div class="lista">${fila({icono: redondo('car.fill', '#0EA5E9'), t: 'Uber', s: 'Taxis y apps • Visa', m: din(-64), extra: nec('Prioritaria', '#8B5CF6')})}</div>`;
}
const cab = t => `<h2 class="grande">${t}</h2>`;

// ---------- Estadísticas › Distribución ----------
function vStats() {
  const c = cifras(), gasto = cent(c.comida + 1650 + 80 + 64);
  const l = [['Hogar', 'house.fill', '#475569', 1650, 1640], ['Alimentación', 'cart.fill', VERDE, c.comida, 293], ['Entretenimiento', 'sparkles', '#FF0080', 80, 0], ['Transporte', 'car.fill', '#0EA5E9', 64, 57]].sort((a, b) => b[3] - a[3]);
  const v = (n, p) => { if (!p) return '<span class="var na">Nueva</span>'; const x = (n - p) / p * 100; return `<span class="var ${x > 0 ? 'sube' : 'baja'}">${x > 0 ? '+' : ''}${x.toFixed(1)}%</span>`; };
  const sub = (n, i, m) => `<div class="fila subf">${redondo(i, VERDE, 'mi')}<span class="cu"><span class="l1"><b>${n}</b>${din(m)}</span></span></div>`;
  return cab('Estadísticas') + `<div class="chips"><button type="button" class="si" data-a="nada:Esta maqueta enseña solo Distribución">${ic('chart.pie')} Distribución</button></div>
  <div class="hero"><div class="izq"><span class="rot">Gasto de este mes</span><span class="cifra">${din(gasto)}</span><span class="flujo">Ingresos ${plano(c.ingresos)}</span></div><div class="periodo"><span class="pildora">${ic('calendar')} Este mes</span><small>1 – 31 dic</small></div></div>
  <div class="tit"><h3>Categorías principales</h3></div>
  <div class="tarj filas">${l.map(([n, i, co, m, p]) => `<div><div class="fila">${redondo(i, co)}<span class="cu"><span class="l1"><b>${n}</b>${din(m)}</span><span class="l2"><small>${(m / gasto * 100).toFixed(1)}% del gasto</small>${v(m, p)}</span><span class="barra"><i style="width:${m / 1650 * 100}%;background:${co}"></i></span></span></div>${n === 'Alimentación' ? `<div class="subs">${sub(G.sub, 'basket.fill', c.super)}${sub('Restaurantes', 'fork.knife', 96)}</div>` : ''}</div>`).join('')}</div>
  ${E.gasto ? `<p class="nota c">De ${G.nombre} cuentan aquí ${plano(c.cuenta)}.</p>` : ''}`;
}

// ---------- Planificación › Presupuestos ----------
function vPlan() {
  const c = cifras(), q = cent(BASE.limite - c.comida), p = c.comida / BASE.limite;
  return cab('Planificación') + `<div class="chips"><button type="button" class="si" data-a="nada:Esta maqueta enseña solo Presupuestos">${ic('chart.pie')} Presupuestos</button></div><div class="tit"><h3>Activos · 2 días</h3><span class="g">Te quedan</span></div>
  <div class="tarj"><div class="fila">${redondo('cart.fill', VERDE)}<span class="cu"><span class="l1"><b>Comida</b>${din(q)}</span><span class="l2"><small>${plano(c.comida)} de ${plano(BASE.limite)}</small></span></span></div><span class="barra g" style="margin-top:12px"><i style="width:${Math.min(1, p) * 100}%;background:${p > .9 ? '#FF9330' : 'var(--ac)'}"></i></span><p class="nota">${p > .9 ? 'En el límite' : 'Vas bien'}. Cuenta lo mismo que tus categorías.</p></div>
  ${falta() ? `<div class="tarj"><div class="fila">${redondo('hourglass', '#C2570C')}<span class="cu"><span class="l1"><b>Por recibir</b>${din(falta())}</span><span class="l2"><small>${G.nombre}</small></span></span></div></div>` : ''}`;
}

// ---------- Panel ----------
function vPanel() {
  const c = cifras();
  const cta = (i, co, n, s, m) => `<div class="fila">${redondo(i, co)}<span class="cu"><span class="l1"><b>${n}</b>${din(m)}</span><span class="l2"><small>${s}</small></span></span></div>`;
  return `<div class="hero"><div class="izq"><span class="rot">Tu saldo hoy</span><span class="cifra">${din(cent(c.sueldo + c.enero - c.visa))}</span></div></div><div class="tit"><h3>Tus finanzas</h3></div>
  <div class="tarj filas">${cta('building.columns.fill', '#6063F1', 'Cuenta sueldo', E.yapes.some(y => ['dentro', 'suelto'].includes(y.est)) ? 'Con los yapes que llegaron' : 'Aquí llegan los yapes', cent(c.sueldo + c.enero))}${cta('creditcard.fill', '#3D36B3', 'Visa', E.gasto ? `Debes. Incluye los ${plano(100)} del delivery` : 'Debes', c.visa)}</div>
  <div class="tit"><h3>Este mes</h3></div><div class="tarj">${[['Ingresos', c.ingresos], ['Alimentación', c.comida], ['· ' + G.sub, c.super]].map(([a, b]) => `<div class="campo"><span>${a}</span><b>${plano(b)}</b></div>`).join('')}</div>
  ${falta() ? `<div class="tarj"><div class="fila">${redondo('hourglass', '#C2570C')}<span class="cu"><span class="l1"><b>Por recibir</b>${din(falta())}</span><span class="l2"><small>${G.nombre}</small></span></span></div></div>` : ''}`;
}

// ---------- Hojas ----------
const hoja = (tit, cu, pie = '', cls = '') => `<div class="velo" data-a="cerrar"></div><div class="hoja ${cls}" role="dialog" aria-label="${tit}"><div class="hcab"><button type="button" class="redondo" data-a="cerrar" aria-label="Cerrar">${ic('xmark')}</button><span class="tith">${tit}</span><span class="redondo x0"></span></div><div class="hcu">${cu}</div>${pie ? `<div class="hpie">${pie}</div>` : ''}</div>`;
const pregunta = (t, bs) => `<div class="velo" data-a="cerrar"></div><div class="hoja corta" role="dialog" aria-label="${esc(t.replace(/<[^>]+>/g, ' '))}"><div class="grupoB"><p>${t}</p>${bs.map(([n, a, r]) => `<button type="button" class="${r ? 'rojo' : ''}" data-a="${a}">${n}</button>`).join('')}</div><button type="button" class="canc" data-a="cerrar">Cancelar</button></div>`;

const HOJAS = {
  bandeja() {
    const l = enBandeja(), cabe = E.gasto;
    const sug = y => !cabe ? '' : `<div class="sug"><span>${ic('link')} ${E.prop === 'C' ? `${y.q} te debe ${plano(BASE.yapes.find(b => b.id === y.id).m)} de <b>${G.nombre}</b>` : `¿Es devolución de <b>${G.nombre}</b>?`}</span><div><button type="button" class="bpri" data-a="une:${y.id}">${E.prop === 'C' ? 'Marcar pagado' : 'Sí, añadir'}</button><button type="button" class="bsec" data-a="suelta:${y.id}">Es otra cosa</button></div></div>`;
    return hoja('Bandeja de Entrada', l.length ? `<div class="lista">${l.map(y => `<div class="borr"><div class="fila">${redondo('arrow.uturn.backward.circle.fill', TEAL)}<span class="cu"><span class="l1"><b>${y.q}</b><span class="entra">${din(y.m)}</span></span><span class="l2"><small>Cuenta sueldo • ${y.usd ? `US$ ${y.usd.toFixed(2)} a ${TC.toFixed(2)}` : 'Aviso de Yape'}</small><small>${y.mes === 'ene' ? '4 ene' : 'Hoy'}</small></span></span></div>${sug(y)}</div>`).join('')}</div>` : `<div class="vacio">${ic('tray.fill')}<b>Nada por revisar</b><p>Aquí llegan los yapes que la app lee de tus avisos.</p></div>`,
      l.length > 1 && cabe ? `<button type="button" class="bpri" data-a="unetodos">Añadir los ${l.length} a ${G.nombre}</button>` : '', 'alta');
  },
  detalle() {
    const c = cifras(), ds = dentro(), hay = ds.length || E.espera;
    const f = (a, b, k = '') => `<div class="campo ${k}"><span>${a}</span><b>${b}</b></div>`;
    const lineas = E.prop === 'C'
      ? E.yapes.map(y => `<div class="dev1">${cara(y, 'mi')}<span><b>${y.q}</b><small>${y.est === 'dentro' ? `Te pagó ${plano(y.m)}` : E.cerrado ? 'Ya no lo esperas' : `Te debe ${plano(BASE.yapes.find(b => b.id === y.id).m)}`}</small></span>${y.est === 'dentro' ? `<button type="button" class="redondo peq" data-a="yape:${y.id}" aria-label="Ver el pago de ${y.q}">${ic('chevron.right')}</button>` : E.cerrado ? '' : `<button type="button" class="enl" data-a="elegir">Marcar pagado</button>`}</div>`).join('')
      : ds.map(y => `<button type="button" class="dev1" data-a="yape:${y.id}">${redondo('arrow.uturn.backward', '#0E7C5A', 'mi')}<span><b>${y.q}</b><small>${y.mes === 'ene' ? '4 ene' : '30 dic'} • Cuenta sueldo${y.usd ? ` • US$ ${y.usd.toFixed(2)}` : ''}</small></span><b class="entra">${din(y.m)}</b>${ic('chevron.right', 'ch')}</button>`).join('');
    return hoja('Detalle', `<div class="gran compacto">${redondo('basket.fill', VERDE)}<span class="cifra m">${din(-G.total)}</span><span>${G.nombre} · 29 dic 2026</span></div>
      <div class="tarj bolsa"><div class="cab"><h4>${E.prop === 'C' ? 'Entre los cuatro' : 'Devoluciones'}</h4>${c.falta ? `<span class="marca falta">Faltan ${plano(c.falta)}</span>` : ds.length && E.espera ? `<span class="marca ok">${E.cerrado ? 'Cerrado' : 'Completo'}</span>` : ''}</div>
      ${hay ? barraGasto() : ''}${f('Pagaste con Visa', plano(G.total))}${ds.length ? f('Te devolvieron', plano(c.devuelto)) : ''}${f(`Cuenta en ${G.sub}`, plano(c.cuenta), 'fuerte')}
      ${c.deMas ? `<p class="nota ojo2">${ic('exclamationmark.triangle.fill')} Te devolvieron ${plano(c.deMas)} de más. Tu gasto baja a ${plano(c.cuenta)}.</p>` : ''}${E.cerrado && c.devuelto < porVolver() ? `<p class="nota ojo2">${ic('checkmark')} Lo diste por cerrado. Los ${plano(cent(porVolver() - c.devuelto))} que no volvieron cuentan como gasto tuyo.</p>` : ''}
      ${lineas ? `<div class="devs">${lineas}</div>` : ''}
      <button type="button" class="bsec ancho100" data-a="elegir">${ic('plus', 'mini')} Añadir devolución</button>${c.falta ? `<button type="button" class="enl cierra" data-a="nomas">Ya no espero lo que falta</button>` : ''}</div>
      <div class="tarj">${f('Tipo', 'Gasto')}${f('Cuenta', 'Visa')}${f('Categoría', G.sub)}</div>`,
      `<button type="button" class="bsec" data-a="nada:Igual que hoy">${ic('doc.on.doc')} Duplicar</button><button type="button" class="bsec rojo2" data-a="borragasto">${ic('trash')} Eliminar</button>`, 'alta');
  },
  elegir() {
    const l = E.yapes.filter(y => ['bandeja', 'suelto'].includes(y.est)), n = E.yapes.find(y => y.est === 'no');
    return hoja('Añadir devolución', `<p class="nota c" style="margin:0 0 14px">Elige el dinero que ya recibiste o anota uno nuevo.</p>${l.length ? `<div class="lista">${l.map(y => fila({icono: redondo('arrow.down.left', TEAL), t: y.q, s: y.est === 'bandeja' ? 'En tu Bandeja • Cuenta sueldo' : 'Guardado como ingreso', m: din(y.m), cls: 'entra', a: 'une:' + y.id})).join('')}</div>` : ''}
      ${n ? `<button type="button" class="regi" data-a="mano:${n.id}">${redondo('plus', '#6063F1')}<span class="cu"><b>Anotar una nueva</b><small>Ejemplo: ${n.q}, ${plano(n.m)} a Cuenta sueldo</small></span></button>` : ''}${!l.length && !n ? '<p class="nota c">Ya añadiste todos los yapes de la muestra.</p>' : ''}`, '', 'alta');
  },
  yape() {
    const y = E.yapes.find(v => v.id === E.cual), d = y.est === 'dentro';
    return hoja(d ? 'Devolución' : 'Ingreso', `<div class="gran compacto">${redondo(d ? 'arrow.uturn.backward' : 'arrow.uturn.backward.circle.fill', d ? '#0E7C5A' : TEAL)}<span class="cifra m entra">${din(y.m)}</span><span>${y.q} · ${y.mes === 'ene' ? '4 ene 2027' : '30 dic 2026'}</span></div><div class="tarj"><div class="campo"><span>${d ? 'Es parte de' : 'Categoría'}</span><b>${d ? G.nombre : 'Reembolsos'}</b></div><div class="campo"><span>Llegó a</span><b>Cuenta sueldo</b></div><div class="campo"><span>Cuenta como ingreso</span><b>${d ? 'No' : 'Sí'}</b></div></div>${E.gasto ? `<button type="button" class="bsec ancho100" data-a="${d ? 'suelta' : 'une'}:${y.id}">${d ? 'Quitar de este gasto' : 'Es devolución de ' + G.nombre}</button>` : ''}`,
      `<button type="button" class="bsec rojo2" data-a="borrayape:${y.id}">${ic('trash')} Eliminar</button>`);
  },
  borragasto() {
    const n = dentro().length;
    return n ? pregunta(`<b>${G.nombre} tiene ${n === 1 ? 'una devolución' : n + ' devoluciones'}</b><br>Ese dinero sí llegó a tu cuenta. Si eliminas solo el gasto, queda como ingreso.`, [[`Eliminar solo el gasto`, 'mata:solo', 1], ['Eliminar también las devoluciones', 'mata:todo', 1]]) : pregunta(`¿Eliminar ${G.nombre}?`, [['Eliminar', 'mata:solo', 1]]);
  },
  nomas: () => pregunta(`<b>¿Ya no esperas ${plano(falta())}?</b><br>Ese monto se queda como gasto tuyo en ${G.sub}. Si llega después, puedes añadirlo igual.`, [['Sí, cerrarlo', 'cierra']]),
  personas: () => hoja('¿Con quién fue?', `<div class="tarj">${BASE.yapes.map(y => `<div class="dev1">${cara(y, 'mi')}<span><b>${y.q}</b><small>Te debe</small></span><b>${plano(y.m)}</b></div>`).join('')}<div class="dev1"><span class="ico mi" style="background:#6063F1">Tú</span><span><b>Tu parte</b></span><b>${plano(G.mio)}</b></div></div><p class="nota c">No hace falta que tengan Yala ni crear un grupo.</p>`, '<button type="button" class="bpri" data-a="cerrar">Listo</button>'),
  miparte: () => hoja('Calcular mi parte', `<div class="tarj"><div class="campo"><span>Monto total</span><b>${plano(G.total)}</b></div><div class="campo fuerte"><span>Tu parte</span><b>${plano(G.mio)}</b></div></div><div class="tarj rosa"><div class="campo"><span>Sale de la Visa</span><b>${plano(G.total)}</b></div><div class="campo"><span>Te deben devolver</span><b>${plano(porVolver())}</b></div></div><p class="nota c">Es la pantalla «Mi parte» de hoy. Lo nuevo: la Visa registra los S/ 100.00 completos.</p>`, '<button type="button" class="bpri" data-a="cerrar">Usar monto</button>'),
};

const PEST = [['panel', 'Panel', 'square.grid.2x2.fill'], ['stats', 'Estadísticas', 'chart.bar.fill'], ['plan', 'Planificación', 'calendar'], ['registros', 'Registros', 'list.bullet.rectangle']];
const VISTAS = {registros: vRegistros, stats: vStats, plan: vPlan, panel: vPanel};
function pinta() {
  const esE = E.prop === 'E', V = esE ? VISTAS_E : VISTAS;
  document.querySelectorAll('#tel .capa').forEach(c => { E.sc[c.dataset.k] = c.querySelector('.hcu')?.scrollTop || 0; });
  if (esE) E.hoja = E.pila.at(-1) || null;
  const t = document.getElementById('tel'), arriba = t.querySelector(E.hoja ? '.hcu' : '.cuerpo')?.scrollTop || 0, misma = t.dataset.v === E.vista + E.hoja;
  t.dataset.tema = E.tema; t.dataset.prop = E.prop; t.dataset.v = E.vista + E.hoja;
  const fondo = E.vista === 'form' ? 'registros' : E.vista, n = enBandeja().length;
  t.innerHTML = `<div class="hora"><span>9:41</span><span class="sis" aria-hidden="true"><i></i><i></i><i></i><i></i><b></b></span></div>
  <div class="barraA" ${E.hoja || E.vista === 'form' ? 'inert' : ''}><span class="esp"></span><button type="button" class="redondo gl" style="pointer-events:auto" data-a="bandeja" aria-label="Bandeja de Entrada${n ? `, ${n} por revisar` : ''}">${ic('tray.fill')}${n ? `<em>${n}</em>` : ''}</button></div>
  <div class="cuerpo" tabindex="0" aria-label="Pantalla de la app" ${E.hoja || E.vista === 'form' ? 'inert' : ''}>${V[fondo]()}<div class="colchon"></div></div>
  <div class="pest" ${E.hoja || E.vista === 'form' ? 'inert' : ''}>${PEST.map(([k, l, i]) => `<button type="button" class="${fondo === k ? 'si' : ''}" ${fondo === k ? 'aria-current="page"' : ''} data-a="ve:${k}">${ic(i)}${l}</button>`).join('')}</div>
  ${E.vista === 'form' ? '<div class="velo"></div>' + vForm() : ''}${esE && !E.hoja && E.vista === 'registros' ? `<div class="mas"><button type="button" class="fab" data-a="mas" aria-label="Nuevo registro">${ic('plus')}</button></div>` : ''}
  ${E.hoja ? esE ? capas() : HOJAS[E.hoja]() : ''}
  ${E.banner ? `<button type="button" class="banner" data-a="bandeja"><span class="ico" style="background:#742284">Y</span><span><b>Aviso de Yape</b><small>${E.banner} te envió un pago. Toca para revisarlo.</small></span></button>` : ''}
   <div class="aviso ${E.aviso && (esE || !E.hoja) ? 'si' : ''}" role="status">${E.aviso}</div>`;
  if (esE) { const vis = new Set(E.pila); t.querySelectorAll('.capa').forEach(c => { const h = c.querySelector('.hcu'); if (h) h.scrollTop = E.sc[c.dataset.k] || 0; }); for (const k in E.sc) if (!vis.has(k)) delete E.sc[k]; }
  if (misma && !(esE && E.hoja)) { const c = t.querySelector(E.hoja ? '.hcu' : '.cuerpo'); if (c) c.scrollTop = arriba; }
  document.dispatchEvent(new Event('maqueta'));
}
