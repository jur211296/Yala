// Propuesta E: el ingreso se marca como devolución y se busca su gasto. Todo sale de GASTOS (datos-e.js) y de lo que se une.
const HOY = '2026-12-30', NOM_E = 'Devolución de gasto', VDEV = '#0E7C5A';
const MES = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const CATS = {'Alimentación': ['cart.fill', '#22C55E'], Compras: ['bag.fill', '#F59E0B'], Transporte: ['car.fill', '#0EA5E9'], Entretenimiento: ['sparkles', '#FF0080'], Hogar: ['house.fill', '#475569'], 'Vehículo': ['fuelpump.fill', '#64748B']};
const SUBS = {
  'Supermercados y tiendas': ['Alimentación', 'basket.fill', 'Esencial'], Restaurantes: ['Alimentación', 'fork.knife', 'Opcional'], Delivery: ['Alimentación', 'takeoutbag.and.cup.and.straw.fill', 'Opcional'],
  'Taxis y apps': ['Transporte', 'car.fill', 'Prioritaria'], 'Espectáculos y eventos': ['Entretenimiento', 'ticket.fill', 'Opcional'], 'Viajes y vacaciones': ['Entretenimiento', 'airplane', 'Opcional'],
  'Servicios del hogar': ['Hogar', 'bolt.fill', 'Esencial'], 'Alquiler o hipoteca': ['Hogar', 'key.fill', 'Esencial'], 'Farmacia y botiquín': ['Compras', 'cross.case.fill', 'Esencial'], 'Regalos y detalles': ['Compras', 'gift.fill', 'Opcional'], Combustible: ['Vehículo', 'fuelpump.fill', 'Esencial'],
};
const NECS = {Esencial: '#F59E0B', Prioritaria: '#8B5CF6', Opcional: '#EF4444'};
const CTAS = {'Cuenta sueldo': ['building.columns.fill', '#6063F1'], Visa: ['creditcard.fill', '#3D36B3']};
const INGR = [['Alquileres recibidos', 'building.2.fill'], ['Ayudas y subvenciones', 'hand.raised.fill'], ['Facturación y freelance', 'doc.text.fill'], ['Intereses y dividendos', 'chart.line.uptrend.xyaxis'], ['Reembolsos', 'arrow.uturn.backward.circle.fill'], ['Regalos y otros ingresos', 'giftcard.fill'], ['Salario', 'briefcase.fill'], ['Ventas', 'dollarsign.circle.fill']];
const PERS = {ana: 'Ana Torres', luis: 'Luis Rojas', marta: 'Marta Díaz'};
const MAS = [['Carla Vega', 20, '#8B5CF6'], ['Pedro Ríos', 45, '#10B981'], ['Rosa León', 15, '#EF4444']];
const quien = y => PERS[y.id] || y.q;
const gst = id => GASTOS.find(g => g.id === id);
const devs = id => E.yapes.filter(y => y.est === 'dentro' && y.gasto === id);
const mon = n => n < 0 ? plano(n).replace('-', '').replace(/(\d)/, '-$1') : plano(n);
const parte = id => cent(gst(id).m - suma(devs(id)));
const lista = () => GASTOS.filter(g => g.id !== 'delivery' || E.gasto);
const mesDe = f => { const [a, m] = f.split('-'); return `${MES[m - 1]} de ${a}`; };
const Mayus = s => s[0].toUpperCase() + s.slice(1);
const fecha = f => { const [a, m, d] = f.split('-').map(Number); return new Date(a, m - 1, d); };
const diaC = f => `${['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb'][fecha(f).getDay()]}, ${+f.slice(8)} ${MES[f.slice(5, 7) - 1].slice(0, 3)}`;
const corta = f => `${+f.slice(8)} ${MES[f.slice(5, 7) - 1].slice(0, 3)}`;
const fy = y => y.mes === 'ene' ? '2027-01-04' : HOY;

// ---------- el buscador ----------
const nuevoB = () => ({q: '', per: 'todo', desde: '', hasta: '', ctas: [], cats: [], nec: [], mt: '', ma: '', mb: ''});
const sinT = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
const restaD = n => { const d = fecha(HOY); d.setDate(d.getDate() - n); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`; };
const PERI = {todo: ['Todo el tiempo', '', ''], hoy: ['Hoy', HOY, HOY], d7: ['Últimos 7 días', restaD(6), HOY], d30: ['Últimos 30 días', restaD(29), HOY], anio: ['Este año', '2026-01-01', '2026-12-31']};
const tramo = b => b.per === 'rango' ? [b.desde, b.hasta] : b.per.startsWith('m:') ? [b.per.slice(2) + '-01', b.per.slice(2) + '-31'] : PERI[b.per].slice(1);
const nomPer = b => b.per === 'rango' ? (b.desde && b.hasta ? `${corta(b.desde)} – ${corta(b.hasta)}` : b.desde ? `Desde ${corta(b.desde)}` : b.hasta ? `Hasta ${corta(b.hasta)}` : 'Elige fechas') : b.per.startsWith('m:') ? (b.per === 'm:2026-12' ? 'Este mes' : Mayus(MES[b.per.slice(7) - 1])) : PERI[b.per][0];
const num = s => { const n = parseFloat(String(s).replace(/[^\d.]/g, '')); return Number.isFinite(n) ? n : null; };
const topes = b => { const a = num(b.ma), c = num(b.mb); if (!b.mt || a === null && !(b.mt === 'entre' && c !== null)) return null; return b.mt === 'cerca' ? [cent(a * .9), cent(a * 1.1)] : b.mt === 'mayor' ? [cent(a + .01), Infinity] : b.mt === 'menor' ? [0, cent(a - .01)] : [Math.min(a ?? 0, c ?? Infinity), Math.max(a ?? 0, c ?? Infinity)]; };
const nomMonto = b => { const t = topes(b), p = n => 'S/\u00a0' + (Number.isInteger(+n) ? +n : (+n).toFixed(2)); return !t ? '' : b.mt === 'cerca' ? `Cerca de ${p(num(b.ma))}` : b.mt === 'mayor' ? `Más de ${p(num(b.ma))}` : b.mt === 'menor' ? `Menos de ${p(num(b.ma))}` : t[1] === Infinity ? `Desde ${p(t[0])}` : `${p(t[0])} a ${p(t[1])}`; };
const activos = b => [b.per !== 'todo' && (b.per !== 'rango' || b.desde || b.hasta) && ['per', nomPer(b)], b.ctas.length && ['ctas', b.ctas.length > 1 ? `${b.ctas.length} cuentas` : b.ctas[0]], b.cats.length && ['cats', b.cats[0] + (b.cats.length > 1 ? ` y ${b.cats.length - 1} más` : '')], topes(b) && ['monto', nomMonto(b)], b.nec.length && ['nec', b.nec[0] + (b.nec.length > 1 ? ` y ${b.nec.length - 1} más` : '')]].filter(Boolean);
function halla(b, l = lista()) {
  const pal = sinT(b.q).replace(/s\/\s*/g, '').split(/\s+/).filter(Boolean), [d, h] = tramo(b), t = topes(b);
  return l.filter(g => {
    const tx = sinT(`${g.n} ${g.sub} ${SUBS[g.sub][0]} ${g.cuenta}`), m = g.m.toFixed(2);
    return pal.every(p => tx.includes(p) || /^\d[\d.,]*$/.test(p) && m.startsWith(p.replace(/,/g, ''))) && (!d || g.f >= d) && (!h || g.f <= h) && (!b.ctas.length || b.ctas.includes(g.cuenta))
      && (!b.cats.length || b.cats.includes(SUBS[g.sub][0])) && (!b.nec.length || b.nec.includes(SUBS[g.sub][2])) && (!t || g.m >= t[0] && g.m <= t[1]);
  }).sort((x, y) => (y.f + y.h).localeCompare(x.f + x.h));
}
const ENV = {a: 'data-a', w: 'data-w'};
const cuantos = n => n === 1 ? '1 gasto' : `${n} gastos`;
const icoG = g => redondo(SUBS[g.sub][1], CATS[SUBS[g.sub][0]][1]);
const marcaP = g => E.prop === 'E' && devs(g.id).length ? `<span class="marca ok">Mi parte ${mon(parte(g.id))}</span>` : nec(SUBS[g.sub][2], NECS[SUBS[g.sub][2]]);
const filaG = (g, a, at = 'data-a') => fila({icono: icoG(g), t: g.n, s: `${g.sub} • ${g.cuenta}`, m: din(-g.m), extra: marcaP(g), a}).replace('data-a=', at + '=');
// Fichas: vacía abre su filtro; puesta enseña su valor y se quita con la X.
function fichas(b, k = 'a') {
  const on = Object.fromEntries(activos(b)), f = (id, n, abre) => on[id] ? `<span class="fc si"><button type="button" ${ENV[k]}="abre:${abre}">${on[id]}</button><button type="button" class="x" ${ENV[k]}="quita:${id}" aria-label="Quitar ${on[id]}">${ic('xmark')}</button></span>` : `<button type="button" class="fc" ${ENV[k]}="abre:${abre}">${n}${ic('chevron.down')}</button>`;
  if (k === 'w') return activos(b).map(([id]) => f(id, '', '')).join('');
  return f('per', 'Período', 'fper') + f('ctas', 'Cuenta', 'fcta') + f('cats', 'Categoría', 'fcat') + f('monto', 'Monto', 'fmonto') + (on.nec ? f('nec', '', 'filtros') : '');
}
function resultados(b, m, k = 'a') {
  const r = halla(b), at = ENV[k], n = activos(b).length, solo = !b.q.trim() && !n;
  const sug = solo ? lista().filter(g => g.f >= restaD(29) && g.m >= m).sort((x, y) => (y.f + y.h).localeCompare(x.f + x.h)).slice(0, 3) : [];
  if (!r.length) return `<div class="vacio">${ic('magnifyingglass')}<b>Ningún gasto coincide</b><p>${b.q.trim() ? `Buscaste «${esc(b.q.trim())}»${n ? ` con ${n === 1 ? 'un filtro' : n + ' filtros'}` : ''}.` : 'Prueba con menos filtros.'}</p>${n ? `<button type="button" class="bpri" ${at}="limpia">Quitar ${n === 1 ? 'el filtro' : 'los filtros'}</button>` : ''}${b.q.trim() ? `<button type="button" class="${n ? 'enl' : 'bpri'}" ${at}="borraq">Borrar el texto</button>` : ''}</div>`;
  const meses = [...new Set(r.map(g => g.f.slice(0, 7)))];
  return `${sug.length ? `<div class="sugs"><h4>Pueden ser estos</h4><p>Gastos recientes de ${plano(m)} o más. Ninguno está elegido.</p><div class="lista">${sug.map(g => filaG(g, 'elige:' + g.id, at).replace(g.sub, corta(g.f))).join('')}</div></div>` : ''}
  <div class="rescab"><b>${solo ? 'Todos tus gastos' : cuantos(r.length)}</b>${n || b.q.trim() ? `<button type="button" class="enl" ${at}="todofuera">Limpiar todo</button>` : `<span>${r.length}</span>`}</div>
  ${meses.map(me => { const l = r.filter(g => g.f.startsWith(me)); return `<div class="mesc"><b>${Mayus(mesDe(me))}</b><span>${cuantos(l.length)}</span></div>${[...new Set(l.map(g => g.f))].map(f => `<div class="dia"><span>${diaC(f)}</span></div><div class="lista">${l.filter(g => g.f === f).map(g => filaG(g, 'elige:' + g.id, at)).join('')}</div>`).join('')}`; }).join('')}`;
}
const op = (t, si, a, k = 'a', pre = '') => `<button type="button" class="opf ${si ? 'si' : ''}" aria-pressed="${!!si}" ${ENV[k]}="${a}">${pre}${t}</button>`;
const fPeriodo = (b, k = 'a') => `<div class="opfs">${Object.entries(PERI).map(([i, p]) => op(p[0], b.per === i, 'per:' + i, k)).join('')}</div><h5>Un mes</h5><div class="opfs">${['2026-12', '2026-11', '2026-10', '2026-09', '2026-08'].map(m => op(m === '2026-12' ? 'Este mes' : Mayus(MES[m.slice(5) - 1]), b.per === 'm:' + m, 'per:m:' + m, k)).join('')}</div><h5>Elige las fechas</h5><div class="dosc"><label>Desde<input type="date" data-in="desde" data-k="${k}" value="${b.desde}" max="${HOY}"></label><label>Hasta<input type="date" data-in="hasta" data-k="${k}" value="${b.hasta}" max="${HOY}"></label></div>`;
const fCuentas = (b, k = 'a') => `<div class="opfs">${Object.entries(CTAS).map(([n, c]) => op(n, b.ctas.includes(n), 'ctas:' + n, k, `<i class="pto" style="background:${c[1]}"></i>`)).join('')}</div>`;
const fCats = (b, k = 'a') => `<div class="opfs">${Object.entries(CATS).map(([n, c]) => op(n, b.cats.includes(n), 'cats:' + n, k, `<i class="pto" style="background:${c[1]}"></i>`)).join('')}</div>`;
const fNec = (b, k = 'a') => `<div class="opfs">${Object.entries(NECS).map(([n, c]) => op(n, b.nec.includes(n), 'nec:' + n, k, `<i class="pto" style="background:${c}"></i>`)).join('')}</div>`;
const rangoT = b => { const t = topes(b); return !b.mt ? 'Se ven gastos de cualquier monto.' : !t ? 'Escribe un monto.' : b.mt === 'cerca' ? `Se ven gastos de ${plano(t[0])} a ${plano(t[1])}.` : `${nomMonto(b)}.`; };
const fMonto = (b, k = 'a') => `<div class="opfs">${[['', 'Cualquiera'], ['cerca', 'Cerca de'], ['mayor', 'Mayor a'], ['menor', 'Menor a'], ['entre', 'Entre']].map(([i, n]) => op(n, b.mt === i, 'mt:' + i, k)).join('')}</div>${b.mt ? `<div class="dosc"><label>${b.mt === 'entre' ? 'Desde' : 'Monto'}<span class="mon"><i>S/</i><input inputmode="decimal" autocomplete="off" data-in="ma" data-k="${k}" value="${esc(b.ma)}" placeholder="100"></span></label>${b.mt === 'entre' ? `<label>Hasta<span class="mon"><i>S/</i><input inputmode="decimal" autocomplete="off" data-in="mb" data-k="${k}" value="${esc(b.mb)}" placeholder="200"></span></label>` : ''}</div>` : ''}<p class="nota" data-rango="${k}">${rangoT(b)}</p>`;
// Lo que cambia un filtro, igual en el teléfono y en la web.
const TOCA = {
  per(b, v) { b.per = v; b.desde = b.hasta = ''; }, mt(b, v) { b.mt = v; if (!v) b.ma = b.mb = ''; },
  ctas: (b, v) => alterna(b.ctas, v), cats: (b, v) => alterna(b.cats, v), nec: (b, v) => alterna(b.nec, v),
  quita(b, v) { if (v === 'per') TOCA.per(b, 'todo'); else if (v === 'monto') TOCA.mt(b, ''); else b[v] = []; },
  limpia(b) { Object.assign(b, nuevoB(), {q: b.q}); }, borraq(b) { b.q = ''; }, todofuera(b) { Object.assign(b, nuevoB()); },
};
const alterna = (l, v) => { const i = l.indexOf(v); if (i < 0) l.push(v); else l.splice(i, 1); };
const caja = (b, k = 'a') => `<div class="busq">${ic('magnifyingglass')}<input type="search" data-in="q" data-k="${k}" value="${esc(b.q)}" placeholder="Nombre, nota o monto" aria-label="Buscar un gasto" autocomplete="off" autocapitalize="off" spellcheck="false"><button type="button" class="x" ${ENV[k]}="borraq" aria-label="Borrar el texto" ${b.q ? '' : 'hidden'}>${ic('xmark.circle.fill')}</button></div>`;

// ---------- cifras de E ----------
const netoM = (me, f = () => true) => suma(lista().filter(g => g.f.startsWith(me) && f(g)).map(g => ({m: parte(g.id)})));
const enCat = c => g => SUBS[g.sub][0] === c;
function cifrasE() {
  const l = lista(), ys = E.yapes.filter(y => ['dentro', 'suelto'].includes(y.est)), so = ys.filter(y => y.est === 'suelto');
  return {visa: suma(l.filter(g => g.cuenta === 'Visa')), sueldo: cent(20000 - suma(l.filter(g => g.cuenta !== 'Visa')) + suma(ys)), ing: cent(20000 + suma(so)), ingDic: cent(4000 + suma(so.filter(y => y.mes === 'dic'))), hoyIng: cent(4000 + suma(ys.filter(y => y.mes === 'dic'))), gasto: suma(l.map(g => ({m: parte(g.id)}))), ene: suma(ys.filter(y => y.mes === 'ene'))};
}

// ---------- pantallas ----------
const filaI = y => y.est === 'suelto'
  ? fila({icono: redondo((INGR.find(i => i[0] === y.cat) || INGR[4])[1], TEAL), t: quien(y), s: `${y.cat || 'Reembolsos'} • Cuenta sueldo`, m: din(y.m), cls: 'entra', a: 'ir:ing:' + y.id})
  : fila({icono: redondo('arrow.uturn.backward', VDEV), t: quien(y), s: `${NOM_E} • ${gst(y.gasto).n}`, m: din(y.m), cls: 'entra dv1', a: 'ir:ing:' + y.id});
const VISTAS_E = {
  registros() {
    const c = cifrasE(), it = [...lista().map(g => ({f: g.f, h: g.h, v: -g.m, t: filaG(g, 'ir:gasto:' + g.id)})), ...E.yapes.filter(y => ['dentro', 'suelto'].includes(y.est)).map((y, i) => ({f: fy(y), h: '09:' + (10 + i), v: y.m, t: filaI(y)})),
      ...['12', '11', '10', '09', '08'].map(m => ({f: `2026-${m}-01`, h: '09:00', v: 4000, t: fila({icono: redondo('briefcase.fill', TEAL), t: 'Sueldo', s: 'Salario • Cuenta sueldo', m: din(4000), cls: 'entra'})}))].sort((a, b) => (b.f + b.h).localeCompare(a.f + a.h));
    return cab('Registros') + `<div class="hero"><div class="izq"><span class="rot">Tu saldo hoy</span><span class="cifra">${din(cent(c.sueldo - c.visa))}</span><span class="flujo">${ic('arrow.down.left', 'fl ent')} ${plano(c.ing)} &nbsp;${ic('arrow.down.left', 'fl sal gira')} ${plano(c.gasto)}</span></div><div class="periodo"><span class="pildora">${ic('calendar')} Todo el tiempo</span></div></div>
    ${[...new Set(it.map(x => x.f.slice(0, 7)))].map(me => { const l = it.filter(x => x.f.startsWith(me)); return `<div class="mesc"><b>${Mayus(mesDe(me))}</b><span>${l.length === 1 ? '1 registro' : l.length + ' registros'}</span></div>${[...new Set(l.map(x => x.f))].map(f => dia(diaC(f), '') + `<div class="lista">${l.filter(x => x.f === f).map(x => x.t).join('')}</div>`).join('')}`; }).join('')}`;
  },
  stats() {
    const ms = ['2026-08', '2026-09', '2026-10', '2026-11', '2026-12'], i = ms.indexOf(E.mes), tot = netoM(E.mes), foco = gst(E.foco);
    const l = Object.entries(CATS).map(([n, [ico, co]]) => ({n, ico, co, m: netoM(E.mes, enCat(n)), p: i ? netoM(ms[i - 1], enCat(n)) : 0})).filter(x => x.m || x.p && x.m).sort((a, b) => b.m - a.m), tope = Math.max(...l.map(x => x.m), 1);
    const hay = lista().filter(g => g.f.startsWith(E.mes) && devs(g.id).length), abre = foco.f.startsWith(E.mes) ? SUBS[foco.sub][0] : 'Alimentación';
    const v = (n, p) => { if (!p) return ''; const x = (n - p) / p * 100; return `<span class="var ${x > 0 ? 'sube' : 'baja'}">${x > 0 ? '+' : ''}${x.toFixed(1)}%</span>`; };
    return cab('Estadísticas') + `<div class="chips"><button type="button" class="si" data-a="nada:Esta maqueta enseña solo Distribución">${ic('chart.pie')} Distribución</button></div>
    <div class="hero"><div class="izq"><span class="rot">Gasto del mes</span><span class="cifra">${din(tot)}</span></div><div class="periodo"><span class="mesn"><button type="button" class="redondo" data-a="mes:-1" aria-label="Mes anterior" ${i ? '' : 'disabled'}>${ic('chevron.left')}</button><span class="pildora">${Mayus(MES[E.mes.slice(5) - 1])}</span><button type="button" class="redondo" data-a="mes:1" aria-label="Mes siguiente" ${i < 4 ? '' : 'disabled'}>${ic('chevron.right')}</button></span></div></div>
    <div class="tit"><h3>Categorías principales</h3></div>
    <div class="tarj filas">${l.map(x => `<div><div class="fila">${redondo(x.ico, x.co)}<span class="cu"><span class="l1"><b>${x.n}</b>${din(x.m)}</span><span class="l2"><small>${(x.m / tot * 100).toFixed(1)}% del gasto</small>${v(x.m, x.p)}</span><span class="barra"><i style="width:${Math.max(0, x.m) / tope * 100}%;background:${x.co}"></i></span></span></div>${x.n === abre ? `<div class="subs">${Object.keys(SUBS).filter(s => SUBS[s][0] === x.n && lista().some(g => g.sub === s && g.f.startsWith(E.mes))).map(s => `<div class="fila subf">${redondo(SUBS[s][1], x.co, 'mi')}<span class="cu"><span class="l1"><b>${s}</b>${din(netoM(E.mes, g => g.sub === s))}</span></span></div>`).join('')}</div>` : ''}</div>`).join('')}</div>
    ${hay.map(g => `<p class="nota c">De ${g.n} cuenta tu parte: ${mon(parte(g.id))}.</p>`).join('')}`;
  },
  plan() {
    const c = netoM('2026-12', enCat('Alimentación')), p = c / 400;
    return cab('Planificación') + `<div class="chips"><button type="button" class="si" data-a="nada:Esta maqueta enseña solo Presupuestos">${ic('chart.pie')} Presupuestos</button></div><div class="tit"><h3>Activos · 2 días</h3><span class="g">Te quedan</span></div>
    <div class="tarj"><div class="fila">${redondo('cart.fill', VERDE)}<span class="cu"><span class="l1"><b>Comida</b>${din(cent(400 - c))}</span><span class="l2"><small>${plano(c)} de ${plano(400)}</small></span></span></div><span class="barra g" style="margin-top:12px"><i style="width:${Math.min(1, p) * 100}%;background:${p > .9 ? '#FF9330' : 'var(--ac)'}"></i></span><p class="nota">${p > .9 ? 'En el límite' : 'Vas bien'}. Cuenta lo mismo que tus categorías.</p></div>`;
  },
  panel() {
    const c = cifrasE(), cta = (n, s, m) => `<div class="fila">${redondo(...CTAS[n])}<span class="cu"><span class="l1"><b>${n}</b>${din(m)}</span><span class="l2"><small>${s}</small></span></span></div>`;
    return `<div class="hero"><div class="izq"><span class="rot">Tu saldo hoy</span><span class="cifra">${din(cent(c.sueldo - c.visa))}</span></div></div><div class="tit"><h3>Tus finanzas</h3></div>
    <div class="tarj filas">${cta('Cuenta sueldo', E.yapes.some(y => ['dentro', 'suelto'].includes(y.est)) ? 'Con los yapes que llegaron' : 'Aquí llegan los yapes', c.sueldo)}${cta('Visa', E.gasto ? `Incluye los ${plano(100)} del delivery` : 'Lo que debes', -c.visa)}</div>
    <div class="tit"><h3>Este mes</h3></div><div class="tarj">${[['Ingresos', c.ingDic], ['Gastos', netoM('2026-12')], ['Alimentación', netoM('2026-12', enCat('Alimentación'))]].map(([a, b]) => `<div class="campo"><span>${a}</span><b>${plano(b)}</b></div>`).join('')}</div>`;
  },
};

// ---------- hojas ----------
const cabH = (t, der = '') => `<div class="hcab"><button type="button" class="redondo" data-a="cerrar" aria-label="Cerrar">${ic('xmark')}</button><span class="tith">${t}</span>${der || '<span class="redondo x0"></span>'}</div>`;
const caj = (cls, t, cu, pie = '', der = '') => `<div class="hoja ${cls}" role="dialog" aria-label="${t}">${cabH(t, der)}<div class="hcu">${cu}</div>${pie ? `<div class="hpie">${pie}</div>` : ''}</div>`;
const ver = () => `<button type="button" class="bpri" data-a="cerrar" data-cuenta="a">${verN(E.b)}</button>`;
const verN = b => { const n = halla(b).length; return n ? `Ver ${cuantos(n)}` : 'Sin resultados'; };
const limpiaB = (id, on) => `<button type="button" class="enl ${on ? '' : 'x0'}" data-a="quita:${id}">Limpiar</button>`;
function unidoA(id, y, k = 'a') {
  const g = gst(id), otros = devs(id).filter(o => o.id !== y.id), antes = cent(g.m - suma(otros)), queda = cent(antes - y.m);
  return `<div class="une">${icoG(g)}<button type="button" class="cu" ${ENV[k]}="buscar" aria-label="Cambiar el gasto. Ahora: ${g.n}"><b>${g.n}</b><small>${corta(g.f)} • ${g.cuenta} • ${plano(g.m)}</small></button><button type="button" class="redondo peq" ${ENV[k]}="desune" aria-label="Quitar ${g.n}">${ic('xmark')}</button><p>Tu parte pasa de ${mon(antes)} a <b>${mon(queda)}</b>${queda < 0 ? `<span>Son ${plano(-queda)} más de lo que pagaste. Puedes guardarlo igual.</span>` : ''}</p></div>`;
}
const HOJAS_E = {
  bandeja() {
    const l = enBandeja();
    return caj('alta', 'Bandeja de Entrada', l.length ? `<p class="nota c" style="margin:0 0 12px">Toca uno para revisarlo.</p><div class="lista">${l.map(y => `<button type="button" class="borr ancho100" data-a="revisa:${y.id}"><span class="fila">${redondo('arrow.uturn.backward.circle.fill', TEAL)}<span class="cu"><span class="l1"><b>${quien(y)}</b><span class="entra">${din(y.m)}</span></span><span class="l2"><small>Reembolsos • Cuenta sueldo</small><small>Hoy</small></span><small class="g">Aviso de Yape</small></span></span></button>`).join('')}</div>` : `<div class="vacio">${ic('tray.fill')}<b>Nada por revisar</b><p>Aquí llegan los yapes que la app lee de tus avisos.</p></div>`);
  },
  ingreso() {
    const n = E.nuevo, y = yape(n.id), dv = n.cat === 'dev', i = INGR.find(v => v[0] === n.cat), listo = n.cat && (!dv || n.gasto);
    return `<div class="hoja llena" role="dialog" aria-label="${n.de === 'mano' ? 'Nuevo ingreso' : 'Editar ingreso'}"><div class="hcab"><button type="button" class="redondo" data-a="cerrar" aria-label="Cerrar">${ic('xmark')}</button><span class="tith gtit">${n.de === 'mano' ? 'Nuevo' : 'Editar'} ingreso ${ic('chevron.down', 'mini')}</span><span class="redondo">${ic('ellipsis')}</span></div>
    <div class="formu ing"><b class="nom">${quien(y)}</b><small>¿Cuánto recibiste?</small><div class="montaza"><span class="pildora">S/</span><strong>${y.m.toFixed(2)}</strong></div>
    ${dv ? `<button type="button" class="catch dv" data-a="abre:catsel">${ic('arrow.uturn.backward')} ${NOM_E}</button><small class="pieg">No cuenta como ingreso</small>${n.gasto ? unidoA(n.gasto, y) : ''}` : i ? `<button type="button" class="catch in" data-a="abre:catsel">${ic(i[1])} ${i[0]}</button><small class="pieg"><i class="pto" style="background:${TEAL}"></i> Ingresos</small>` : `<button type="button" class="pildora falta1" data-a="abre:catsel">${ic('tag')} Categoría</button>`}
    ${n.de === 'bandeja' ? '<span class="origen">Aviso de Yape</span>' : ''}</div>
    <div class="fpie"><div class="fch"><span class="pildora">${ic('calendar')} ${y.mes === 'ene' ? '4 ene' : 'Hoy'}</span><span class="pildora">${ic('creditcard')} Cuenta sueldo</span><span class="pildora">${ic('number')}</span></div>${listo ? '' : '<p class="pista c">Para guardar, falta la categoría</p>'}<div class="dosb"><button type="button" class="bsec" data-a="${n.de === 'mano' ? 'nada:Igual que hoy' : 'cerrar'}">${n.de === 'mano' ? 'Agregar otro' : n.de === 'bandeja' ? 'Dejar para después' : 'Cancelar'}</button><button type="button" class="bpri" data-a="guardaing" ${listo ? '' : 'disabled'}>Guardar ${plano(y.m)}</button></div></div></div>`;
  },
  catsel() {
    const c = ([n, i]) => `<button type="button" class="celda ${E.nuevo.cat === n ? 'si' : ''}" data-a="cat:${n}"><span class="ico">${ic(i)}</span><small>${n}</small></button>`;
    return caj('cats', 'Categoría', `<div class="rotc">${ic('clock.arrow.circlepath')} Recientes</div><div class="celdas">${c(INGR[6])}</div><div class="rotc"><i class="pto" style="background:${TEAL}"></i> Ingresos</div><div class="celdas">${INGR.map(c).join('')}</div>`,
      `<button type="button" class="granb" data-a="buscar"><span class="ico">${ic('arrow.uturn.backward')}</span><span class="cu"><b>Devolución de un gasto registrado</b><small>Busca el gasto. No cuenta como ingreso.</small></span>${ic('chevron.right')}</button>`);
  },
  buscador() {
    const b = E.b, y = yape(E.nuevo.id), n = activos(b).length;
    return `<div class="hoja toda" role="dialog" aria-label="Elige el gasto">${cabH('Elige el gasto')}<p class="ctx">Para ${quien(y)}, ${plano(y.m)}</p><div class="busf">${caja(b)}<button type="button" class="redondo ffil" data-a="abre:filtros" aria-label="Todos los filtros${n ? `, ${n} puestos` : ''}">${ic('line.3.horizontal.decrease')}${n ? `<em>${n}</em>` : ''}</button></div><div class="fcs" data-fichas="a">${fichas(b)}</div><div class="hcu" data-res="a">${resultados(b, y.m)}</div></div>`;
  },
  fper: () => caj('media', 'Período', fPeriodo(E.b), ver(), limpiaB('per', E.b.per !== 'todo')),
  fcta: () => caj('media', 'Cuenta', fCuentas(E.b), ver(), limpiaB('ctas', E.b.ctas.length)),
  fcat: () => caj('media', 'Categoría', fCats(E.b), ver(), limpiaB('cats', E.b.cats.length)),
  fmonto: () => caj('media', 'Monto', fMonto(E.b), ver(), limpiaB('monto', E.b.mt)),
  filtros() {
    const b = E.b, s = (i, t, v, h) => `<section class="sf"><h4>${ic(i)} ${t}<small>${v}</small></h4>${h}</section>`;
    return caj('alta', 'Filtros', `<div class="tarj">${s('calendar', 'Período', b.per === 'todo' ? '' : nomPer(b), fPeriodo(b))}${s('creditcard', 'Cuentas', b.ctas.length ? '' : 'Todas las cuentas', fCuentas(b))}${s('tag', 'Categorías', b.cats.length ? '' : 'Todas las categorías', fCats(b))}${s('chart.bar.fill', 'Necesidad', b.nec.length ? '' : 'Todas las necesidades', fNec(b))}${s('banknote.fill', 'Monto', '', fMonto(b))}</div><p class="nota c">En la app también están Etiquetas, Moneda, Nota y «Ocultar», como en Registros.</p>`, ver(), `<button type="button" class="enl ${activos(b).length ? '' : 'x0'}" data-a="limpia">Limpiar</button>`);
  },
  gasto(id) {
    const g = gst(id), ds = devs(id), p = parte(id), f = (a, b, k = '') => `<div class="campo ${k}"><span>${a}</span><b>${b}</b></div>`;
    return caj('alta', 'Detalle', `<div class="gran compacto">${icoG(g)}<span class="cifra m">${din(-g.m)}</span><span>${g.n} · ${corta(g.f)} 2026</span></div>
    ${ds.length ? miParte(g, ds, p, 'a') : ''}
    <div class="tarj">${f('Tipo', 'Gasto')}${f('Cuenta', g.cuenta)}${f('Categoría', g.sub)}${f('Necesidad', SUBS[g.sub][2])}</div>`,
    `<button type="button" class="bsec" data-a="nada2">${ic('doc.on.doc')} Duplicar</button><button type="button" class="bsec" data-a="nada2">${ic('repeat')} Recurrente</button><button type="button" class="bsec rojo2" data-a="abre:borra:${id}">${ic('trash')} Eliminar</button>`, `<button type="button" class="pildora edt" data-a="nada2">Editar</button>`);
  },
  devs(id) {
    const g = gst(id), l = devs(id);
    return caj('alta', 'Te devolvieron', `<div class="gran compacto"><span class="cifra m entra">${din(suma(l))}</span><span>de ${g.n}</span></div><div class="lista">${l.map(y => fila({icono: redondo('arrow.uturn.backward', VDEV), t: quien(y), s: `${corta(fy(y))} • Cuenta sueldo${y.usd ? ` • US$ ${y.usd.toFixed(2)}` : ''}`, m: din(y.m), cls: 'entra', a: 'abre:ing:' + y.id})).join('')}</div><p class="nota c">Para añadir otra, registra el ingreso y elige este gasto.</p>`);
  },
  ing(id) {
    const y = yape(id), d = y.est === 'dentro', g = d && gst(y.gasto);
    return caj('alta', 'Detalle', `<div class="gran compacto">${redondo(d ? 'arrow.uturn.backward' : 'arrow.uturn.backward.circle.fill', d ? VDEV : TEAL)}<span class="cifra m entra">${din(y.m)}</span><span>${quien(y)} · ${corta(fy(y))} ${fy(y).slice(0, 4)}</span></div>
    ${d ? `<div class="tarj bolsa"><button type="button" class="campo campob" data-a="abre:gasto:${g.id}"><span>Del gasto</span><b>${g.n}</b>${ic('chevron.right', 'ch')}</button><p class="nota" style="margin-top:0">Baja ese gasto en ${mesDe(g.f)}. No cuenta como ingreso.</p><button type="button" class="enl" data-a="suelta:${id}">Quitar de este gasto</button></div>` : ''}
    <div class="tarj"><div class="campo"><span>Tipo</span><b>${d ? 'Devolución' : 'Ingreso'}</b></div><div class="campo"><span>Cuenta</span><b>Cuenta sueldo</b></div><div class="campo"><span>Categoría</span><b>${d ? NOM_E : y.cat || 'Reembolsos'}</b></div></div>${d ? '' : `<p class="nota c">¿Era de un gasto? Toca Editar y cambia la categoría.</p>`}`,
    `<button type="button" class="bsec" data-a="nada2">${ic('doc.on.doc')} Duplicar</button><button type="button" class="bsec rojo2" data-a="borraing:${id}">${ic('trash')} Eliminar</button>`, `<button type="button" class="pildora edt" data-a="edita:${id}">Editar</button>`);
  },
  borra(id) {
    const g = gst(id), n = devs(id).length;
    const p = n ? pregunta(`<b>${g.n} tiene ${n === 1 ? 'una devolución' : n + ' devoluciones'}</b><br>Ese dinero sí llegó a tu cuenta. Si eliminas solo el gasto, queda como ingreso en «Reembolsos».`, [['Eliminar solo el gasto', 'mata:solo', 1], ['Eliminar también las devoluciones', 'mata:todo', 1]]) : pregunta(`¿Eliminar ${g.n}?`, [['Eliminar', 'mata:solo', 1]]);
    return p.replace('<div class="velo" data-a="cerrar"></div>', '');
  },
};
function miParte(g, ds, p, k) {
  const d = Math.min(suma(ds), g.m), m = Math.max(0, p);
  return `<div class="tarj bolsa mp"><div class="cab"><h4>Mi parte</h4><b>${mon(p)}</b></div><div class="tres" role="img" aria-label="De ${plano(g.m)}, ${plano(m)} es tu parte y ${plano(d)} te devolvieron"><i class="mio" style="flex-grow:${m}"></i><i class="dev" style="flex-grow:${d}"></i></div>
  <div class="campo"><span>Total pagado con ${g.cuenta}</span><b>${plano(g.m)}</b></div><button type="button" class="campo campob" ${ENV[k]}="abre:devs:${g.id}"><span>Te devolvieron<small>${ds.length === 1 ? '1 devolución' : ds.length + ' devoluciones'}</small></span><b class="entra">${plano(suma(ds))}</b>${ic('chevron.right', 'ch')}</button>
  ${p < 0 ? `<p class="nota ojo2">${ic('exclamationmark.triangle.fill')} Te devolvieron ${plano(-p)} más de lo que pagaste.</p>` : ''}<p class="nota">Tu parte es lo que cuenta en ${g.sub}, en ${MES[g.f.slice(5, 7) - 1]}.</p></div>`;
}
// Cada hoja va en su capa: al cerrar una se ve la de debajo, con su scroll.
const capas = () => E.pila.map((h, i) => { const [a, ...r] = h.split(':'); return `<div class="capa" data-k="${h}" style="z-index:${11 + i}" ${i < E.pila.length - 1 ? 'inert' : ''}><div class="velo" data-a="cerrar"></div>${HOJAS_E[a](r.join(':'))}</div>`; }).join('');

// ---------- toques ----------
const listaFiltros = new Set(Object.keys(TOCA));
const ACC_E = {
  cerrar() { const h = E.pila.pop(); if (h === 'ingreso') E.nuevo = null; if (h === 'buscador') E.b = nuevoB(); },
  abre(h) { E.pila.push(h); }, ir(h) { E.pila = [h]; }, ve(k) { E.vista = k; E.pila = []; }, nada2() { di('Igual que hoy'); },
  bandeja() { E.banner = ''; if (E.vista === 'form') E.vista = 'registros'; E.pila = ['bandeja']; },
  mas() { let y = E.yapes.find(v => v.est === 'no'); if (!y) { const [q, m, color] = MAS[(E.yapes.length - 3) % MAS.length]; y = {id: 'x' + E.yapes.length, q, m, color, est: 'no', mes: 'dic', usd: 0}; E.yapes.push(y); } E.nuevo = {id: y.id, de: 'mano', cat: null, gasto: null}; E.pila = ['ingreso']; },
  revisa(id) { E.nuevo = {id, de: 'bandeja', cat: 'Reembolsos', gasto: null}; E.pila.push('ingreso'); },
  edita(id) { const y = yape(id); E.nuevo = {id, de: 'edita', cat: y.est === 'dentro' ? 'dev' : y.cat || 'Reembolsos', gasto: y.gasto || null}; E.pila.push('ingreso'); },
  cat(n) { E.nuevo.cat = n; E.nuevo.gasto = null; E.pila.pop(); },
  buscar() { E.b = nuevoB(); E.vio = true; E.pila.push('buscador'); },
  elige(id) { E.nuevo.cat = 'dev'; E.nuevo.gasto = id; E.pila = E.pila.slice(0, E.pila.indexOf('ingreso') + 1); E.b = nuevoB(); },
  desune() { E.nuevo.cat = E.nuevo.de === 'mano' ? null : 'Reembolsos'; E.nuevo.gasto = null; },
  guardaing() {
    const n = E.nuevo, y = yape(n.id), dv = n.cat === 'dev';
    y.est = dv ? 'dentro' : 'suelto'; y.gasto = dv ? n.gasto : null; y.cat = dv ? null : n.cat; if (dv) { E.foco = n.gasto; E.mes = gst(n.gasto).f.slice(0, 7); }
    E.nuevo = null; E.pila = n.de === 'bandeja' && enBandeja().length ? ['bandeja'] : []; if (n.de !== 'bandeja' || !E.pila.length) E.vista = 'registros';
    di(dv ? `Tu parte de ${gst(y.gasto).n}: ${mon(parte(y.gasto))}` : `Guardado en ${y.cat}, como ingreso`);
  },
  suelta(id) { const y = yape(id); y.est = 'suelto'; y.gasto = null; y.cat = 'Reembolsos'; E.pila = []; E.vista = 'registros'; di(`${quien(y)} quedó como ingreso en «Reembolsos»`); },
  borraing(id) { const y = yape(id); y.est = 'fuera'; y.gasto = null; E.pila = []; di(`Salieron ${plano(y.m)} de Cuenta sueldo`); },
  mata(q) {
    const id = E.pila.at(-1).split(':')[1]; if (id !== 'delivery') { E.pila = []; return di('En la maqueta solo se elimina el delivery'); }
    devs(id).forEach(y => { y.est = q === 'todo' ? 'fuera' : 'suelto'; y.gasto = null; y.cat = 'Reembolsos'; }); E.gasto = null; E.pila = []; E.vista = 'registros'; di(q === 'todo' ? 'Se eliminaron el gasto y sus devoluciones' : 'Se eliminó el gasto. El dinero quedó como ingreso');
  },
  mes(n) { const ms = ['2026-08', '2026-09', '2026-10', '2026-11', '2026-12']; E.mes = ms[ms.indexOf(E.mes) + +n]; },
};
for (const k of listaFiltros) ACC_E[k] = v => { TOCA[k](E.b, v ?? ''); E.filtro = true; };
// Escribir no rehace la pantalla: solo lo que depende del texto, para no perder el teclado.
const refresca = k => {
  if (k === 'w') return comoW(() => refresca2(k)); refresca2(k);
};
const refresca2 = k => {
  const b = k === 'a' ? E.b : W.b, m = k === 'a' ? yape(E.nuevo.id).m : W.m, en = (s, f) => document.querySelectorAll(s).forEach(f);
  en(`[data-res=${k}]`, x => { x.innerHTML = resultados(b, m, k); x.scrollTop = 0; }); en(`[data-fichas=${k}]`, x => { x.innerHTML = fichas(b, k); });
  en(`[data-cuenta=${k}]`, x => { x.textContent = verN(b); }); en(`[data-rango=${k}]`, x => { x.textContent = rangoT(b); });
  en(`[data-in=q][data-k=${k}] ~ .x`, x => { x.hidden = !b.q; });
};
document.addEventListener('input', e => {
  const i = e.target.dataset.in, k = e.target.dataset.k; if (!i) return; const b = k === 'a' ? E.b : W.b; if (!b) return;
  b[i] = e.target.value; if (i === 'desde' || i === 'hasta') { b.per = b.desde || b.hasta ? 'rango' : 'todo'; e.target.closest('.hoja,.wfil').querySelectorAll('[data-a^="per:"],[data-w^="per:"]').forEach(x => { x.classList.remove('si'); x.setAttribute('aria-pressed', 'false'); }); }
  if (k === 'a') E.filtro = true; refresca(k);
});

// ---------- cifras al lado del teléfono, recorrido y casos ----------
function tableroE(f) {
  const c = cifrasE(), g = gst(E.foco), puesto = E.foco !== 'delivery' || E.gasto, n = puesto ? devs(g.id).length : 0, me = g.f.slice(0, 7);
  return f(`Mi parte de ${g.n}`, mon(puesto ? parte(g.id) : 0), n ? `Hoy contaría ${plano(g.m)}` : '', 'clave') + f('Te devolvieron', plano(puesto ? suma(devs(g.id)) : 0), n ? (n === 1 ? '1 devolución' : `${n} devoluciones`) : '')
    + f(g.sub, plano(netoM(me, x => x.sub === g.sub)), Mayus(mesDe(me))) + f('Presupuesto Comida', plano(netoM('2026-12', enCat('Alimentación'))), `Diciembre, de ${plano(400)}`)
    + f('Ingresos de diciembre', plano(c.ingDic), c.hoyIng !== c.ingDic ? `Hoy saldrían ${plano(c.hoyIng)}` : '') + f('Debes en la Visa', plano(c.visa), E.gasto ? 'Con los S/ 100.00 completos' : '') + f('Cuenta sueldo', plano(c.sueldo), c.ene ? `Incluye ${plano(c.ene)} que llegaron en enero` : '');
}
const dejaE = (ids, o = {}, cambia = {}) => { E.gasto = true; E.vista = 'registros'; Object.assign(yape('marta'), cambia); ids.forEach(i => Object.assign(yape(i), {est: 'dentro', gasto: 'delivery'})); Object.assign(E, o); };
const CASOS_E = [
  ['Buscar un gasto de octubre', () => { dejaE([], {nuevo: {id: 'ana', de: 'mano', cat: null, gasto: null}, pila: ['ingreso', 'catsel', 'buscador']}); Object.assign(E.b, {per: 'm:2026-10', ctas: ['Visa'], mt: 'cerca', ma: '100'}); }],
  ['Búsqueda sin resultados', () => { dejaE([], {nuevo: {id: 'ana', de: 'mano', cat: null, gasto: null}, pila: ['ingreso', 'catsel', 'buscador']}); Object.assign(E.b, {q: 'delivery', ctas: ['Cuenta sueldo']}); }],
  ['Te devuelven de más', () => dejaE(['ana', 'luis', 'marta'], {pila: ['gasto:delivery']}, {m: 50})],
  ['Un yape llega en enero', () => dejaE(['ana', 'luis', 'marta'], {}, {mes: 'ene'})],
  ['Marta paga en dólares', () => dejaE(['ana', 'luis', 'marta'], {pila: ['devs:delivery']}, {m: 24.5, usd: 7})],
  ['Ya lo guardaste como ingreso', () => { dejaE(['ana'], {pila: ['ing:luis']}); Object.assign(yape('luis'), {est: 'suelto', cat: 'Reembolsos'}); }],
  ['Quitas una devolución', () => dejaE(['ana', 'luis'], {pila: ['ing:luis']})],
  ['Eliminas el gasto', () => dejaE(['ana', 'luis'], {pila: ['gasto:delivery', 'borra:delivery']})],
];
const PASOS_E = [
  ['Guarda el gasto de S/ 100.00, igual que hoy', () => E.gasto],
  ['Toca «+» y abre Categoría en el ingreso', () => E.pila.includes('catsel')],
  ['Toca el botón grande y busca el gasto', () => E.vio && (E.filtro || E.nuevo?.gasto)],
  ['Elígelo y guarda', () => dentro().length > 0],
  ['Abre el gasto y mira «Mi parte»', () => String(E.pila.at(-1)).startsWith('gasto:') && dentro().length > 0],
  ['Haz que llegue un yape y revísalo en la Bandeja', () => E.nuevo?.de === 'bandeja'],
  ['Mira la categoría en Estadísticas', () => dentro().length > 0 && E.vista === 'stats'],
];

// ---------- la misma E en la web ----------
let W = {paso: 'form', cat: null, gasto: null, b: nuevoB(), m: 30, abre: null};
const iniW = () => { W = {paso: 'form', cat: null, gasto: null, b: nuevoB(), m: 30, abre: null}; };
const ACC_W = {
  cat(n) { W.cat = n; W.gasto = null; }, buscar() { W.paso = 'buscar'; W.b = nuevoB(); }, volver() { W.paso = 'form'; }, elige(id) { W.gasto = id; W.cat = 'dev'; W.paso = 'form'; }, desune() { W.gasto = W.cat = null; },
  guarda() { W.paso = 'listo'; }, otra() { iniW(); }, abre(p) { const t = document.querySelector(`#web [data-sec="${p}"]`); t?.scrollIntoView({block: 'nearest', behavior: 'smooth'}); t?.querySelector('button,input')?.focus({preventScroll: true}); },
};
for (const k of listaFiltros) ACC_W[k] = v => TOCA[k](W.b, v ?? '');
// La web usa su propia copia: el delivery ya está guardado y sin devoluciones.
function comoW(f) { const antes = E; E = {...E, prop: 'E', gasto: true, yapes: []}; try { return f(); } finally { E = antes; } }
function pintaW() { comoW(pintaW2); }
function pintaW2() {
  const w = document.getElementById('web'), s = (id, t, h) => `<section data-sec="${id}"><h5>${t}</h5>${h}</section>`, g = W.gasto && gst(W.gasto), sc = w.querySelector('.wfil')?.scrollTop || 0;
  const y = {id: 'ana', q: 'Ana', m: 30};
  w.innerHTML = W.paso === 'buscar' ? `<div class="wdial ancho2" role="dialog" aria-label="Elige el gasto"><header><b>Elige el gasto</b><span>Para Ana Torres, ${plano(30)}</span><button type="button" class="redondo" data-w="volver" aria-label="Volver al ingreso">${ic('xmark')}</button></header><div class="wcols"><div class="wfil">${s('fper', 'Período', fPeriodo(W.b, 'w'))}${s('fcta', 'Cuenta', fCuentas(W.b, 'w'))}${s('fcat', 'Categoría', fCats(W.b, 'w'))}${s('fmonto', 'Monto', fMonto(W.b, 'w'))}${s('filtros', 'Necesidad', fNec(W.b, 'w'))}</div><div class="wres">${caja(W.b, 'w')}<div class="fcs" data-fichas="w">${fichas(W.b, 'w')}</div><div class="wsc" data-res="w">${resultados(W.b, 30, 'w')}</div></div></div></div>`
    : W.paso === 'form' ? `<div class="wdial" role="dialog" aria-label="Nuevo registro"><header><b>Nuevo registro</b></header><div class="wcu"><div class="seg3"><span>Gasto</span><span class="si">Ingreso</span><span>Transferencia</span></div><p class="wmon"><small>S/</small> 30.00</p><div class="wcam">Ana Torres</div><h5>Categoría</h5>${W.cat === 'dev' ? `<span class="catch dv">${ic('arrow.uturn.backward')} ${NOM_E}</span>${unidoA(W.gasto, y, 'w')}` : `<div class="opfs">${INGR.map(([n, i]) => op(n, W.cat === n, 'cat:' + n, 'w', ic(i))).join('')}</div><button type="button" class="granb" data-w="buscar"><span class="ico">${ic('arrow.uturn.backward')}</span><span class="cu"><b>Devolución de un gasto registrado</b><small>Busca el gasto. No cuenta como ingreso.</small></span>${ic('chevron.right')}</button>`}<h5>Cuenta</h5><div class="wcam">Cuenta sueldo · PEN</div><button type="button" class="bpri ancho100" data-w="guarda" ${W.cat ? '' : 'disabled'}>Guardar ${plano(30)}</button></div></div>`
      : `<div class="wdial" role="dialog" aria-label="Detalle"><header><b>${g ? 'Detalle del gasto' : 'Guardado'}</b><button type="button" class="redondo" data-w="otra" aria-label="Empezar otra vez">${ic('xmark')}</button></header><div class="wcu">${g ? `<div class="gran compacto">${icoG(g)}<span class="cifra m">${din(-g.m)}</span><span>${g.n} · ${corta(g.f)} 2026</span></div>${miParte(g, [y], cent(g.m - 30), 'w').replace(/ data-w="abre:devs[^"]*"/, ' disabled').replace(ic('chevron.right', 'ch'), '')}` : `<p class="nota c">Ana Torres quedó como ingreso en ${W.cat}.</p>`}<button type="button" class="bsec ancho100" data-w="otra">Empezar otra vez</button></div></div>`;
  const f = w.querySelector('.wfil'); if (f) f.scrollTop = sc;
}
document.addEventListener('click', e => {
  const x = e.target.closest('#web [data-w]'); if (!x) return; const s = x.dataset.w, i = s.indexOf(':'), a = i < 0 ? s : s.slice(0, i);
  const paso = W.paso; ACC_W[a](i < 0 ? '' : s.slice(i + 1)); pintaW();
  (document.querySelector(`#web [data-w="${CSS.escape(s)}"]`) || document.querySelector(W.paso === 'buscar' && paso !== 'buscar' ? '#web [type=search]' : '#web button'))?.focus({preventScroll: true});
});
