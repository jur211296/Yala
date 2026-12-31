// Qué hace cada toque. Una sola función, `tocar`, para todas las pantallas: por eso se comportan igual.
const tel = document.getElementById('tel');
const JER = ['cat','sub','com'];

let tocado = null; // lo último que se tocó: la D no lo mueve de sitio al redibujar
function pinta({arriba=false, ancla=false, queda=null}={}){
  const cu = tel.querySelector('.cuerpo'), y = cu ? cu.scrollTop : 0;
  const hc = tel.querySelector('.hcu'), hy = hc && !arriba ? hc.scrollTop : 0;
  REG = {}; nReg = 0;
  const st = E.pest==='stats';
  tel.dataset.tema = E.tema; tel.dataset.prop = E.prop; tel.dataset.mov = E.sentido>0?'baja':E.sentido<0?'sube':'';
  tel.innerHTML = `<div class="hora"><span>9:41</span><span class="sis"><i></i><i></i><i></i><i></i><b></b></span></div>
    <div class="barraA">${st?'':`<span class="redondo gl">${ic('tray.fill')}<em>2</em></span>`}<span class="esp"></span><span class="redondo gl">${ic('line.3.horizontal.decrease')}${E.ruta.length||E.ocultos.length?'<em class="pt"></em>':''}</span><span class="redondo gl yo">${ic('person.fill')}</span></div>
    <div class="cuerpo" tabindex="-1">${st?estadisticas():panel()}<div class="colchon"></div></div>
    <div class="mas"><span class="gotita">${GOTA}</span><span class="fab">${ic('plus')}</span></div>
    <div class="pest">${[['panel','Panel','square.grid.2x2.fill'],['stats','Estadísticas','chart.bar.fill'],['x','Planificación','calendar'],['x','Más','ellipsis'],['x','Buscar','magnifyingglass']].map(([k,n,i])=>bt('pest',ic(i)+`<span>${n}</span>`,{k,c:E.pest===k?'si':'',al:n})).join('')}</div>
    <div class="aviso" role="status" aria-live="polite"></div>${hojas()}`;
  const nu = tel.querySelector('.cuerpo');
  nu.scrollTop = arriba ? 0 : y;
  if (ancla){ // al bajar, que la ruta y el nivel nuevo queden a la vista
    const a = nu.querySelector('.ruta') || nu.querySelector('.capsulas') || nu.querySelector('.nivel');
    if (a){ const t = a.offsetTop - 12; if (nu.scrollTop > t || E.prop==='A') nu.scrollTop = Math.min(nu.scrollTop, t) ; if (E.prop==='A' && nu.scrollTop < t-120 && E.pest==='panel') nu.scrollTop = t; }
  }
  const tr = nu.querySelector('.tramos'); if (tr){ tr.scrollLeft = 9999; tr.classList.toggle('corr', tr.scrollLeft>2); tr.addEventListener('scroll', () => tr.classList.toggle('corr', tr.scrollLeft>2), {passive:true}); }
  const nh = tel.querySelector('.hcu'); if (nh) nh.scrollTop = hy;
  const ca = tel.querySelector('[data-carr]'); if (ca){ ca.scrollLeft = (E.pag||0)*ca.clientWidth; let tm; ca.addEventListener('scroll', () => { clearTimeout(tm); tm = setTimeout(() => { const p = Math.round(ca.scrollLeft/ca.clientWidth); if (p!==E.pag){ E.pag = p; tel.querySelectorAll('.ptos button').forEach((b,i)=>b.classList.toggle('si',i===p)); if (E.prop==='D' && E.ruta.length) pinta(); } }, 80); }, {passive:true}); }
  if (queda) acomoda(nu, queda);
  E.sentido = 0;
  document.dispatchEvent(new CustomEvent('maqueta'));
}
function aviso(t){ const a = tel.querySelector('.aviso'); a.textContent = t; a.classList.add('si'); clearTimeout(aviso.t); aviso.t = setTimeout(() => a.classList.remove('si'), 2400); }

// Un paso nuevo cae en su sitio: baja si es más fino, reemplaza si es del mismo nivel y se lleva lo que colgaba de él.
function con(r, g){
  const p = paso(g);
  if (p.dim==='sub' && !r.some(x=>x.dim==='cat')){ const [c] = g.id.split('/'); if (c!==SIN) r = r.concat({dim:'cat', id:c, nombre:c}); }
  if (p.dim==='otros') return r.filter(x => !(x.dim==='otros' && x.de===p.de)).concat(p);
  const n = JER.indexOf(p.dim);
  r = r.filter(x => { const d = x.dim==='otros' ? x.de : x.dim; if (n<0) return d!==p.dim; const m = JER.indexOf(d); return m<0 || m<n; });
  return r.concat(p);
}
function sin(r, i){ // quitar una cápsula: se va ese filtro y lo que era más fino que él
  const q = r[i], n = JER.indexOf(q.dim==='otros'?q.de:q.dim);
  return r.filter((x,j) => { if (j===i) return false; const m = JER.indexOf(x.dim==='otros'?x.de:x.dim); return !(n>=0 && m>n); });
}
function tocar(g){
  if (E.hoja?.tipo==='explora'){ E.hoja.ruta = E.hoja.ruta.concat(paso(g)); E.hoja.ver = null; E.hoja.mov = 1; return pinta({arriba:false}); }
  if (E.prop==='D') return tocarD(g);
  if (E.prop==='A'){ E.ruta = con(E.ruta, g); E.pag = 0; E.sentido = 1; return pinta({ancla:true}); }
  if (E.prop==='B'){
    if (E.ocultos.length) return menu(g, true); // hoy ya pregunta cuando hay algo oculto
    E.ruta = puesto(g) ? sin(E.ruta, E.ruta.findIndex(p=>mismo(p,paso(g)))) : con(E.ruta, g);
    return pinta({ancla:false});
  }
  const herm = g.dim==='otros' ? null : grupos(ahora(), g.dim).filter(x=>x.monto>0).slice(0,12).map(x=>({id:x.id,nombre:x.nombre,dim:x.dim}));
  const r = con(E.ruta, g);
  E.hoja = {tipo:'explora', ruta:r, base:r.length-1, herm:herm?.some(x=>x.id===g.id)?herm:null, ver:null, entra:true};
  pinta();
}
const pone = (r,g) => E.prop==='D' ? conD(r,g) : con(r,g), saca = (r,i) => E.prop==='D' ? sinD(r,i) : sin(r,i);
function menu(g, pregunta=false){
  const p = paso(g), ya = E.ruta.some(x=>mismo(x,p)), l = ahora(pone(E.ruta,g)), puede = !['otros','dia','sem'].includes(g.dim);
  const ops = [ya ? ['mQuita','Quitar el filtro',''] : ['mSolo',`Ver solo ${g.nombre}`,'']];
  if (puede) ops.push(['mOculta',`Ocultar ${g.nombre}`,'rojo']);
  if (!pregunta) ops.push(['mReg','Ver en Registros','']);
  E.hoja = {tipo:'menu', g:{...g}, lista:l, ops}; pinta();
}
function oculta(g){
  const p = paso(g); if (!E.ocultos.some(x=>mismo(x,p))) E.ocultos.push(p);
  const i = E.ruta.findIndex(x=>mismo(x,p)); if (i>=0) E.ruta = E.prop==='D' ? sinD(E.ruta,i) : E.ruta.filter(x=>!mismo(x,p)); E.hoja = null; E.sentido = -1; pinta({ancla:true}); aviso(`Ocultaste ${g.nombre}. Lo ves arriba, en «Sin ${g.nombre}».`);
}
const HACE = {
  tocar:k => tocar(REG[k]),
  subir:k => { E.ruta = E.ruta.slice(0,+k); E.pag = 0; E.sentido = -1; pinta({ancla:true}); },
  limpiar:k => { E.ruta = []; if (k!=='ruta') E.ocultos = []; E.pag = 0; E.sentido = -1; pinta({ancla:true}); },
  quitaPaso:k => { E.hoja = null; E.ruta = saca(E.ruta,+k); pinta(); },
  mostrar:k => { E.ocultos.splice(+k,1); pinta(); },
  periodo:k => { const d = E.ruta.find(p=>p.dim==='dia'); E.periodo = k; if (d) E.ruta = E.ruta.filter(p=>p.dim!=='dia'); pinta(); if (d) aviso('Quité el día elegido: era de otro período.'); },
  lista:k => { E.lista = k; E.en = null; pinta(); },
  gasto:k => { E.gasto = k; pinta(); },
  nada:() => aviso('El reparto por cuenta se prueba en la propuesta D.'),
  elige:k => { E.hoja = {tipo:'elige', dim:k}; pinta(); },
  eligeYa:k => { const g = REG[k]; E.hoja = null; E.en = null; E.ruta = pone(E.ruta, g); pinta(); },
  menuEl:k => { const u = elegido(k); menu({dim:u.dim, id:u.id, nombre:u.nombre, de:u.de, ids:u.ids}); },
  ojo:() => { E.ojo = !E.ojo; pinta(); },
  modo:k => { E.modo = k; pinta(); },
  pagina:k => { const c = tel.querySelector('[data-carr]'); E.pag = +k; c.scrollTo({left:+k*c.clientWidth, behavior:'smooth'}); tel.querySelectorAll('.ptos button').forEach((b,i)=>b.classList.toggle('si',i===+k)); },
  sub:k => { E.sub = k; pinta({arriba:true}); },
  pest:k => { if (k==='x') return aviso('En esta maqueta van Panel y Estadísticas.'); E.pest = k; pinta({arriba:true}); },
  irDist:() => { E.pest='stats'; E.sub='distribucion'; pinta({arriba:true}); },
  verRegistros:() => { E.pest='stats'; E.sub='registros'; pinta({arriba:true}); },
  registro:k => { E.regAbierto = +k; pinta(); },
  cerrarReg:() => { E.regAbierto = null; pinta(); },
  cerrar:() => { E.hoja = null; pinta(); },
  nivelMenu:() => { const u = E.ruta[E.ruta.length-1]; E.hoja = {tipo:'menu', g:{dim:u.dim,id:u.id,nombre:u.nombre,de:u.de,ids:u.ids}, lista:ahora(), ops:[['verRegistrosM','Ver en Registros','']].concat(u.dim==='otros'?[]:[['mOculta',`Ocultar ${u.nombre}`,'rojo']]).concat([['mTodo','Quitar el filtro','']])}; pinta(); },
  verRegistrosM:() => { E.hoja=null; HACE.verRegistros(); },
  mSolo:() => { const g = E.hoja.g; E.hoja=null; E.ruta = pone(E.ruta,g); E.sentido=1; pinta({ancla:true}); },
  mQuita:() => { const g = E.hoja.g; E.hoja=null; E.ruta = saca(E.ruta, E.ruta.findIndex(p=>mismo(p,paso(g)))); pinta(); },
  mTodo:() => { E.hoja=null; E.ruta=[]; E.sentido=-1; pinta({ancla:true}); },
  mOculta:() => oculta(E.hoja.g),
  mReg:() => { const g = E.hoja.g; E.hoja=null; E.ruta = pone(E.ruta,g); HACE.verRegistros(); },
  hSubir:() => { E.hoja.ruta = E.hoja.ruta.slice(0,-1); E.hoja.ver=null; E.hoja.mov=-1; pinta(); },
  hVer:k => { E.hoja.ver = k; pinta(); },
  hHerm:k => { const h = E.hoja, i = (h.herm.findIndex(x=>x.id===h.ruta[h.base].id)+ +k+h.herm.length)%h.herm.length, x = h.herm[i]; h.ruta = h.ruta.slice(0,h.base).concat({dim:x.dim,id:x.id,nombre:x.nombre}); h.mov=+k; pinta(); },
  hSolo:() => { const h = E.hoja; E.ruta = h.ruta; E.hoja=null; pinta({arriba:true}); aviso(`Toda la app muestra solo ${E.ruta[E.ruta.length-1].nombre}.`); },
  hOculta:() => { const h = E.hoja, u = h.ruta[h.ruta.length-1]; oculta(u); },
};
// Toque normal o mantener presionado (menú «Ver solo / Ocultar»); con el ratón, también el botón derecho.
let largo = null, saltar = false, p0 = null;
tel.addEventListener('pointerdown', e => {
  const b = e.target.closest('[data-a="tocar"]'); saltar = false; if (!b) return; p0 = [e.clientX,e.clientY];
  largo = setTimeout(() => { largo = null; saltar = true; if (REG[b.dataset.k] && E.hoja?.tipo!=='explora') menu({...REG[b.dataset.k]}); }, 480);
});
const suelta = () => { clearTimeout(largo); largo = null; };
tel.addEventListener('pointermove', e => { if (largo && p0 && Math.hypot(e.clientX-p0[0],e.clientY-p0[1])>9) suelta(); });
['pointerup','pointercancel','pointerleave'].forEach(n => tel.addEventListener(n, suelta));
tel.addEventListener('contextmenu', e => { const b = e.target.closest('[data-a="tocar"]'); if (!b) return; e.preventDefault(); suelta(); if (!saltar && E.hoja?.tipo!=='explora' && REG[b.dataset.k]){ saltar = e.pointerType==='touch'; menu({...REG[b.dataset.k]}); } });
tel.addEventListener('click', e => {
  if (saltar){ saltar = false; e.preventDefault(); return; }
  const b = e.target.closest('[data-a]'); if (!b || b.disabled) return;
  tocado = b; HACE[b.dataset.a](b.dataset.k); tocado = null;
});
document.addEventListener('keydown', e => { if (e.key==='Escape'){ if (E.regAbierto!=null) HACE.cerrarReg(); else if (E.hoja) HACE.cerrar(); } });
function reinicia(cambios={}){ Object.assign(E, {ruta:[], ocultos:[], en:null, lista:'cat', gasto:'com', hoja:null, regAbierto:null, caso:null, ojo:false, pag:0, periodo:'mes'}, cambios); pinta({arriba:true}); }
