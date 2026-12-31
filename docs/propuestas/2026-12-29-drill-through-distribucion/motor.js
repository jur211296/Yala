// Motor de la maqueta: los mismos registros de muestra para las cuatro propuestas y para todas las pantallas.
// Un «paso» es un tramo del recorrido: {dim:'cat'|'sub'|'com'|'tag'|'need'|'cta'|'dia'|'sem'|'otros', id, nombre}.
// Los pasos son los filtros: la ruta que se ve arriba y lo que suma cada pantalla salen de la misma lista.

const HOY = '2026-12-31';
const PERIODOS = {
  mes:    {nombre:'Este mes',   desde:'2026-12-01', hasta:'2026-12-31', aDesde:'2026-11-01', aHasta:'2026-11-30', rango:'1 – 31 dic', contra:'1 – 30 nov', dias:31, dia1:'dic'},
  pasado: {nombre:'Mes pasado', desde:'2026-11-01', hasta:'2026-11-30', aDesde:'2026-10-01', aHasta:'2026-10-31', rango:'1 – 30 nov', contra:'1 – 31 oct', dias:30, dia1:'nov'},
};
const NECESIDADES = {
  esencial:{nombre:'Esencial',color:'#F59E0B'}, prioritaria:{nombre:'Prioritaria',color:'#8B5CF6'},
  opcional:{nombre:'Opcional',color:'#FB7185'}, sin:{nombre:'Sin clasificar',color:'#94A3B8'},
};
const SIN = '·sin';
const GRIS = '#94A3B8';

const E = {
  prop:'A', tema:'claro', periodo:'mes', pest:'stats', sub:'distribucion', modo:'graficas', lista:'cat', gasto:'com', en:null,
  ruta:[], ocultos:[], ojo:false, soloGastos:false, caso:null,
  hoja:null,      // {tipo:'explora'|'menu'|'registro'|'pregunta'|'periodo', …}
  sentido:0,      // 1 baja, -1 vuelve: solo para el movimiento
};

const norm = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9+ ]/g,' ').replace(/\s+/g,' ').trim();
const esc = s => String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const cat = n => CATS[n] || {color:GRIS, icono:'questionmark', subs:{}};
const necesidad = t => (t.s && cat(t.c).subs[t.s]?.n) || 'sin';

// ---------- registros ----------
const TODOS = TX.map((r,i) => ({i, f:r[0], m:r[1], c:r[2], s:r[3], n:r[4], cta:r[5], tags:r[6]||[], ingreso:!!CATS[r[2]]?.ingreso}));
const EXTRA = [
  {i:9001, f:'2026-12-27', m:-64, c:null, s:null, n:'Yape a Rosa', cta:'Cuenta Principal', ingreso:false, tags:[]},
  {i:9002, f:'2026-12-18', m:-35.5, c:null, s:null, n:null, cta:'Cuenta Principal', ingreso:false, tags:[]},
  {i:9003, f:'2026-12-09', m:-22, c:null, s:null, n:null, cta:'Cuenta Principal', ingreso:false, tags:[]},
];
const DEVOLUCION = [{i:9101, f:'2026-12-26', m:120, c:'Compras', s:'Ropa y calzado', n:'Devolución de zapatillas', cta:'Cuenta Principal', ingreso:false, tags:[], dev:true}];

function registros(){
  if (E.caso === 'vacio') return [];
  let r = TODOS;
  // La siembra gasta desde una sola cuenta: este caso reparte Entretenimiento y Compras a una segunda.
  if (E.caso === 'cuentas') r = r.map(t => t.c==='Entretenimiento'||t.c==='Compras' ? {...t, cta:'Tarjeta Visa'} : t);
  if (E.caso === 'sincat') r = r.concat(EXTRA);
  if (E.caso === 'devolucion') r = r.concat(DEVOLUCION);
  return r;
}
const diaSem = f => { const [a,m,d] = f.split('-').map(Number); return new Date(a,m-1,d).getDay(); };
const SEMANA = ['domingos','lunes','martes','miércoles','jueves','viernes','sábados'];
const clave = {
  cat:t => t.c || SIN,
  sub:t => (t.c||SIN) + '/' + (t.s || SIN),
  com:t => t.n ? norm(t.n) : SIN,
  need:necesidad,
  cta:t => t.cta,
  dia:t => t.f,
  sem:t => String(diaSem(t.f)),
};
function pasa(t, p){
  if (p.dim === 'tag') return t.tags.includes(p.id);
  if (p.dim === 'otros') return p.ids.includes(clave[p.de](t));
  return clave[p.dim](t) === p.id;
}
// Gastos (o ingresos) de un tramo de fechas, sin lo oculto y siguiendo los pasos dados.
function gastos(ruta, desde, hasta, ingresos=false){
  return registros().filter(t => t.f >= desde && t.f <= hasta && t.ingreso === ingresos
    && !E.ocultos.some(o => pasa(t,o)) && ruta.every(p => pasa(t,p)));
}
const P = () => PERIODOS[E.periodo];
const ahora = (ruta=E.ruta) => gastos(ruta, P().desde, P().hasta);
const antes = (ruta=E.ruta) => gastos(ruta, P().aDesde, P().aHasta);
// Un gasto suma y una devolución resta.
const suma = l => l.reduce((a,t) => a - t.m, 0);
const compras = l => l.filter(t => t.m < 0).length;

// ---------- niveles ----------
const SIGUE = {cat:'sub', sub:'com', com:'reg'};
function tras(ruta){
  const u = ruta[ruta.length-1], hay = d => ruta.find(p => p.dim===d);
  if (u && u.dim === 'otros') return u.de;
  if (hay('com')) return 'reg';
  if (hay('sub')) return 'com';
  if (hay('cat')) return hay('cat').id === SIN ? 'com' : 'sub';
  return 'cat';
}
// El nivel que toca enseñar. Un nivel con una sola opción se salta: no hay nada que elegir.
function nivel(ruta=E.ruta){
  let d = tras(ruta), saltado = null;
  const lista = ahora(ruta);
  while (d !== 'reg' && ruta.length && grupos(lista, d).length <= 1){
    const g = grupos(lista, d)[0];
    if (g && g.id !== SIN && !String(g.id).endsWith('/'+SIN)) saltado = {dim:d, nombre:g.nombre};
    d = SIGUE[d];
  }
  return {dim:d, saltado};
}
function tono(hex, k){ // variantes del color de la categoría para sus partes
  const n = parseInt(hex.slice(1),16), c = [n>>16, n>>8&255, n&255];
  const f = [0,.2,-.2,.34,-.36,.44,-.5][k%7];
  return '#' + c.map(v => Math.round(f>=0 ? v+(255-v)*f : v*(1+f)).toString(16).padStart(2,'0')).join('');
}
function grupos(lista, dim, previa){
  const m = new Map();
  const pon = (id, nombre, t) => { let g = m.get(id); if(!g) m.set(id, g = {dim, id, nombre, l:[], mayor:0}); g.l.push(t); if(-t.m > g.mayor && dim==='com'){ g.mayor=-t.m; if(id!==SIN) g.nombre=nombre; } };
  for (const t of lista){
    if (dim==='cat') pon(clave.cat(t), t.c || 'Sin categoría', t);
    else if (dim==='sub') pon(clave.sub(t), t.s || 'Sin subcategoría', t);
    else if (dim==='com') pon(clave.com(t), t.n || 'Sin descripción', t);
    else if (dim==='need') pon(clave.need(t), NECESIDADES[clave.need(t)].nombre, t);
    else if (dim==='cta') pon(t.cta, t.cta, t);
    else if (dim==='dia') pon(t.f, fecha(t.f), t);
    else if (dim==='sem') pon(clave.sem(t), SEMANA[diaSem(t.f)], t);
    else if (dim==='tag') for (const e of t.tags) pon(e, e, t);
  }
  let r = [...m.values()].map(g => ({...g, monto:suma(g.l), n:compras(g.l)}))
    .sort((a,b) => b.monto-a.monto || a.nombre.localeCompare(b.nombre));
  const total = suma(lista);
  const una = new Set(lista.map(t => t.c)).size === 1;
  r.forEach((g,k) => {
    const t = g.l[0];
    g.pct = total > 0 ? g.monto/total*100 : 0;
    if (dim==='cat'){ g.color = t.c ? cat(t.c).color : GRIS; g.icono = t.c ? cat(t.c).icono : 'questionmark'; }
    if (dim==='sub'){ g.icono = t.s ? cat(t.c).subs[t.s]?.i || 'tag.fill' : 'questionmark'; g.color = una ? tono(cat(t.c).color,k) : cat(t.c).color; g.padre = t.c; }
    if (dim==='com'){ g.icono = g.id===SIN ? 'text.badge.xmark' : 'storefront.fill'; g.color = tono(cat(t.c).color,k); }
    if (dim==='need'){ g.color = NECESIDADES[g.id].color; g.icono = 'heart.fill'; }
    if (dim==='cta'){ g.color = g.id==='Tarjeta Visa' ? '#F97316' : '#6366F1'; g.icono = 'creditcard.fill'; }
    if (dim==='dia'||dim==='sem'){ g.color = '#FF0080'; g.icono = 'calendar'; }
    if (dim==='tag'){ g.color = ETIQUETAS[g.id] || GRIS; g.icono = 'tag.fill'; }
    g.antes = previa ? suma(previa.filter(x => pasa(x,{dim,id:g.id}))) : null;
  });
  return r;
}
// Más de siete partes no se distinguen: las seis mayores y «Otros».
function conOtros(gs, tope=6){
  const v = gs.filter(g => g.monto > 0);
  if (v.length <= tope+1) return v;
  const resto = v.slice(tope), l = resto.flatMap(g => g.l);
  return v.slice(0,tope).concat({dim:'otros', de:gs[0].dim, id:'otros', ids:resto.map(g => g.id), nombre:`Otros ${resto.length}`, l,
    monto:resto.reduce((a,g)=>a+g.monto,0), pct:resto.reduce((a,g)=>a+g.pct,0), n:compras(l), color:GRIS, icono:'ellipsis',
    antes:resto.some(g=>g.antes!=null)?resto.reduce((a,g)=>a+(g.antes||0),0):null});
}
const paso = g => g.dim==='otros' ? {dim:'otros', de:g.de, ids:g.ids, id:'otros:'+g.de, nombre:g.nombre} : {dim:g.dim, id:g.id, nombre:g.nombre};
const mismo = (a,b) => a && b && a.dim===b.dim && a.id===b.id;
const puesto = g => E.prop==='D' ? luzD(g) : E.ruta.some(p => mismo(p, paso(g)));

// ---------- dinero ----------
function partes(v){ const [e,d] = Math.abs(v).toFixed(2).split('.'); return [e.replace(/\B(?=(\d{3})+$)/g, ','), d]; }
function dinero(v, {signo=false}={}){
  if (E.ojo) return '<span class="din tapado" aria-label="Monto oculto">••••</span>';
  const [e,d] = partes(v), s = v < -0.004 ? '-' : signo && v > 0 ? '+' : '';
  return `<span class="din"><small>S/</small>${s}${e}<small>.${d}</small></span>`;
}
const plano = v => { const [e,d] = partes(v); return `S/ ${v<0?'-':''}${e}.${d}`; };
const pct = (v, d=1) => v.toFixed(d).replace(/\.0$/, "") + "%";
function variacion(a, b){
  if (b == null || b <= 0) return '<span class="var na">N/D</span>';
  const p = (a-b)/b*100;
  if (Math.abs(p) < .05) return '<span class="var na">= 0%</span>';
  return `<span class="var ${p>0?'sube':'baja'}">${p>0?'+':'-'}${pct(Math.abs(p))}</span>`;
}
const DIAS = ['dom','lun','mar','mié','jue','vie','sáb'], MESES = ['ene','feb','mar','abr','may','jun','jul','ago','set','oct','nov','dic'];
function fecha(f){ const [a,m,d] = f.split('-').map(Number); return `${DIAS[new Date(a,m-1,d).getDay()]}, ${d} ${MESES[m-1]}`; }
const ic = (n, c='') => `<i class="ic s-${n.replace(/\./g,'-')} ${c}" aria-hidden="true"></i>`;
