// Propuesta D: lo que tocas se señala y sigue con su total; lo demás se filtra. Vive aparte para no mover A, B y C.
// La regla mira qué reparte cada gráfica, no dónde fue el toque: así vale igual si el filtro llega de otra pantalla.

const dimDe = p => p.dim==='otros' ? p.de : p.dim;
const nJer = p => JER.indexOf(dimDe(p));
const padre = id => id.split('/')[0];
// Lo elegido que esta gráfica puede señalar. Una subcategoría sin su categoría señala también a la madre.
function elegido(d){
  const l = E.ruta.filter(p => dimDe(p)===d), u = l.find(p => p.dim!=='otros') || l[0];
  if (u) return u;
  const s = d==='cat' && E.ruta.find(p => p.dim==='sub');
  return s ? {dim:'cat', id:padre(s.id), nombre:padre(s.id)===SIN?'Sin categoría':padre(s.id)} : null;
}
const tiene = d => !!elegido(d);
// La ruta con la que calcula una gráfica: sin lo suyo y sin lo más fino que se eligió después (categoría > subcategoría > comercio).
function base(d){
  const n = JER.indexOf(d); let i = E.ruta.findIndex(p => dimDe(p)===d);
  if (i<0 && d==='cat') i = E.ruta.findIndex(p => p.dim==='sub');
  return E.ruta.filter((p,j) => dimDe(p)!==d && !(n>=0 && i>=0 && nJer(p)>n && j>=i));
}
function luzD(g){
  const d = g.dim==='otros' ? g.de : g.dim, u = elegido(d);
  if (!u) return false;
  if (g.dim==='otros') return u.dim==='otros' || g.ids.includes(u.id);
  return u.dim==='otros' ? u.ids.includes(g.id) : u.id===g.id;
}
// Tocar otro elemento de la misma gráfica reemplaza al anterior y suelta lo que colgaba de él.
function sinD(r, i){ const n = nJer(r[i]); return r.filter((p,j) => j!==i && !(n>=0 && j>i && nJer(p)>=n)); }
function conD(r, g){
  const p = paso(g), d = dimDe(p), n = JER.indexOf(d), dentro = x => x.dim==='otros' && x.de===d && p.dim!=='otros' && x.ids.includes(p.id);
  const i = r.findIndex(x => dimDe(x)===d);
  let q = r.filter((x,j) => dentro(x) || (dimDe(x)!==d && !(n>=0 && i>=0 && j>i && nJer(x)>n)));
  if (d==='cat') q = q.filter(x => x.dim!=='sub');                                    // la madre reemplaza a su subcategoría suelta
  if (p.dim==='sub') q = q.filter(x => x.dim!=='cat' || x.id===padre(p.id));
  return q.concat(p);
}
function tocarD(g){
  const p = paso(g), i = E.ruta.findIndex(x => mismo(x,p)), s = tocado?.closest('[data-s]')?.dataset.s || null;
  const queda = tocado && {s, id:p.dim+p.id, y:tocado.getBoundingClientRect().top, abre:i<0};
  E.en = s;
  E.ruta = i>=0 ? sinD(E.ruta,i) : conD(E.ruta,g);
  E.hoja = null; pinta({queda});
}
// Al redibujar, lo tocado se queda bajo el dedo. Si lo que se abrió no se ve, la página sube lo justo.
function acomoda(cu, q){
  const z = tel.getBoundingClientRect(), k = z.height/tel.offsetHeight || 1, sec = q.s ? cu.querySelector(`[data-s="${q.s}"]`) : cu;
  const el = sec && ([...sec.querySelectorAll('[data-a="tocar"]')].find(x => { const g = REG[x.dataset.k]; return g && (p => p.dim+p.id===q.id)(paso(g)); }) || (q.s ? sec : null));
  if (!el) return;
  cu.scrollTop += (el.getBoundingClientRect().top - q.y)/k;
  const ab = q.abre && (el.nextElementSibling?.matches('.abre') ? el.nextElementSibling : sec.querySelector('.tarj.abre')); if (!ab) return;
  const a = (ab.getBoundingClientRect().top - z.top)/k, falta = a + 190 - (tel.offsetHeight - 90), aire = (el.getBoundingClientRect().top - z.top)/k - 104;
  if (falta>0 && aire>0) cu.scrollTo({top:cu.scrollTop + Math.min(falta, aire), behavior:matchMedia('(prefers-reduced-motion:reduce)').matches?'auto':'smooth'});
}

// ---------- la línea de lo elegido ----------
const deQuien = r => !r.length ? 'del gasto' : r.length===1 || r.every(p => nJer(p)>=0) ? `de ${r[r.length-1].nombre}` : 'de lo filtrado';
function dato(d){ // el elemento elegido, con sus cifras, aunque en este período no tenga nada
  const u = elegido(d), r = base(d), l = ahora(r), a = antes(r), t = suma(l), g = grupos(l,d,a).find(x => x.id===u.id);
  if (u.dim==='otros'){ const m = l.filter(t => pasa(t,u)); return {...u, l:m, monto:suma(m), n:compras(m), pct:t>0?suma(m)/t*100:0, color:GRIS, icono:'ellipsis', antes:suma(a.filter(t => pasa(t,u)))}; }
  const c = d==='cat' ? u.id : d==='sub' ? padre(u.id) : null;
  return g || {...u, l:[], monto:0, n:0, pct:0, antes:suma(a.filter(t => pasa(t,u))), vacia:true,
    color:c&&c!==SIN ? cat(c).color : d==='tag' ? ETIQUETAS[u.id] : d==='need' ? NECESIDADES[u.id].color : GRIS,
    icono:d==='cat'&&c!==SIN ? cat(c).icono : d==='sub' ? cat(c).subs[u.id.split('/')[1]]?.i || 'questionmark' : {tag:'tag.fill',need:'heart.fill',cta:'creditcard.fill',com:'storefront.fill'}[d] || 'calendar'};
}
const NOM = u => u.dim==='sem' ? u.nombre[0].toUpperCase()+u.nombre.slice(1) : u.nombre;
const cuantos = w => Array.from({length:P().dias},(_,i) => diaSem(P().desde.slice(0,8)+String(i+1).padStart(2,'0'))).filter(x => x===w).length || 1;
function linea(d, chica=false){
  if (!tiene(d)) return '';
  const g = dato(d), p = g.vacia ? 'Sin gastos en este período' : `${pct(g.pct)} ${esc(deQuien(base(d)))}`;
  const prom = d==='sem' && !g.vacia && !E.ojo ? ` · <span class="junto">${plano(g.monto/cuantos(+g.id))}</span> cada uno` : '';
  if (chica) return `<div class="linea lch"><b>${esc(NOM(g))}</b>${dinero(g.monto)}<small>${p}</small></div>`;
  return `<div class="linea"><span class="ico" style="background:${g.color}">${ic(g.icono)}</span><span class="cu"><b>${esc(NOM(g))}</b><small>${p}${prom}</small></span><span class="lm">${dinero(g.monto)}${g.antes>0?variacion(g.monto,g.antes):''}</span>${bt('menuEl', ic('ellipsis'), {c:'redondo peq', k:d, al:'Más acciones de '+g.nombre})}</div>`;
}

// ---------- listas que se abren ----------
// Los primeros, y también lo elegido si quedó más abajo o no tiene gastos: nunca desaparece de su propia lista.
function visibles(gs, d, tope){
  const v = tope ? conOtros(gs,tope) : gs.slice();
  if (tiene(d) && !v.some(luzD)) v.push(dato(d));
  return v;
}
function filasD(gs, {r, d, abre=false, prof=0}){
  const max = Math.max(...gs.map(g => g.monto), 1), hay = tiene(d), de = deQuien(r);
  return gs.map(g => {
    const luz = luzD(g), neg = g.monto<0 || (g.monto===0&&g.n>0), sub = neg ? 'Más devoluciones que gastos' : g.vacia ? 'Sin gastos en este período' : `${pct(g.pct)} ${de}`;
    const f = bt('tocar', `<span class="ico" style="background:${g.color}">${ic(g.icono)}</span><span class="cu"><span class="l1"><b>${esc(NOM(g))}</b>${dinero(g.monto)}</span>
      <span class="l2"><small>${esc(sub)}${(d==='com'||g.dim==='otros')&&!g.vacia?` · ${cuenta(g.n,'compra','compras')}`:''}</small>${g.antes?variacion(g.monto,g.antes):''}</span>
      <span class="barra"><i style="width:${g.monto>0?Math.max(1.5,g.monto/max*100):0}%;background:${g.color}"></i></span></span>`,
      {c:'fila'+(hay&&!luz?' tenue':'')+(luz?' puesta':''), k:reg(g), al:`${g.nombre}, ${E.ojo?'monto oculto':plano(g.monto)}, ${sub}`, x:` aria-pressed="${luz}"`});
    return luz && abre ? `<div class="abierta">${f}<div class="abre dentro">${nivelD(r.concat(paso(g)), prof+1)}</div></div>` : f;
  }).join('');
}
let enCompras = false; // la bajada ya enseña las compras: «Últimos registros» no las repite
function nivelD(r, prof=0){
  const l = ahora(r), u = r[r.length-1];
  if (!l.length) return nadaD(u);
  // Un nivel de una sola opción se salta, salvo que ahí esté lo elegido: eso se enseña siempre.
  const d1 = tras(r), nv = d1!=='reg' && tiene(d1) ? {dim:d1, saltado:null} : nivel(r);
  if (nv.dim==='reg'){
    enCompras = true; const n = prof>1 ? 4 : 5;
    return avisoSalto(nv) + (u.id===SIN ? `<p class="nota ar">${u.dim==='cat'?'Ponles una categoría para que cuenten en su sitio.':'Son compras que guardaste sin descripción. Ábrelas para ponerles una.'}</p>` : '')
      + `<div class="lista ll">${l.slice(0,n).map(registro).join('')}</div>` + (l.length>n ? bt('verRegistros', `Ver las ${l.length} en Registros ${ic('chevron.right')}`, {c:'enl'}) : '');
  }
  const gs = visibles(grupos(l, nv.dim, antes(r)), nv.dim, u.dim==='otros' ? 0 : 6);
  return avisoSalto(nv) + `<p class="rotD">${NOMBRE[nv.dim]} de ${esc(NOM(u))}</p><div class="filas">${filasD(gs, {r, d:nv.dim, abre:true, prof})}</div>`;
}
function nadaD(u){
  const i = E.ruta.findIndex(p => mismo(p,u));
  return `<div class="nada"><b>Sin gastos en ${esc(NOM(u))}</b><p>No hay nada en «${P().nombre.toLowerCase()}»${E.ruta.length>1?' con estos filtros':''}.</p>${i>=0?bt('quitaPaso', `Quitar «${esc(u.nombre)}»`, {c:'bsec', k:String(i)}):''}</div>`;
}
// Bajo una gráfica, una sola tarjeta con lo de dentro. Se abre donde tocaste; si el filtro viene de fuera, en la primera que lo señala.
let abierta = null;
function reparteAbierta(cs){ const v = cs.filter(([,d]) => tiene(d)); abierta = v.find(([s]) => s===E.en)?.[0] || (E.en?.startsWith('g-') && cs.some(([s])=>s.startsWith('g-')) ? null : v[0]?.[0]) || null; enCompras = false; }
const bajada = (s, d) => abierta===s ? tarjeta(nivelD(base(d).concat(luzOtros(d))), 'abre') : '';
const luzOtros = d => { const u = elegido(d); return {dim:u.dim, id:u.id, nombre:u.nombre, ...(u.dim==='otros'?{de:u.de, ids:u.ids}:{})}; };
const sec = (s, dentro) => `<div data-s="${s}">${dentro}</div>`;
const ultimosD = (n=4) => { const l = ahora(); return !E.ruta.length || enCompras || !l.length ? '' : ultimos(n); };

// ---------- piezas compartidas ----------
function necD(c=''){
  const r = base('need'), gs = grupos(ahora(r),'need',antes(r)).filter(g => g.monto>0), tot = suma(ahora(r)), hay = tiene('need');
  if (tiene('need') && !gs.some(luzD)) gs.push(dato('need'));
  if (!gs.length) return '';
  const mx = Math.max(...gs.map(x=>x.monto),1);
  return tarjeta(cab('Necesidades', tot, suma(antes(r))) + `<div class="necs">${['esencial','prioritaria','opcional','sin'].map(k => gs.find(g=>g.id===k)).filter(Boolean).map(g => bt('tocar',
    `<span class="l1"><span>${g.nombre}</span><span>${dinero(g.monto)} ${g.antes?variacion(g.monto,g.antes):''}</span></span><span class="barra g"><i style="width:${g.monto/mx*100}%;background:${g.color}"></i></span>${luzD(g)?`<small class="g pn">${pct(g.pct)} ${esc(deQuien(r))}</small>`:''}`,
    {k:reg(g), c:hay&&!luzD(g)?'tenue':'', al:`${g.nombre}, ${E.ojo?'monto oculto':plano(g.monto)}`, x:` aria-pressed="${luzD(g)}"`})).join('')}</div>`, c);
}
function sinResto(){ // nada que repartir en esta gráfica con los otros filtros
  const u = E.ruta[E.ruta.length-1]; return u ? nadaD(u) : '';
}
function pagina(d, nombre, tope){
  const r = base(d), l = ahora(r), a = antes(r), gs = visibles(grupos(l,d,a), d, tope).filter(g => g.monto>0);
  return cab(nombre + (r.length ? ` <span class="g">${esc(deQuien(r))}</span>` : ''), suma(l), suma(a)) + (gs.length ? `<div class="tl">${torta(gs)}${leyenda(gs)}</div>` : sinResto()) + linea(d);
}
function distD(){
  if (!ahora([]).length) return sinNada();
  const graf = E.modo==='graficas', pg = ['cat','sub','tag'][E.pag||0], L = E.lista;
  reparteAbierta(graf ? [['g-'+pg,pg],['flujo','cat'],['need','need']] : [['lista',L],['need','need']]);
  let s;
  if (graf){
    const f = flujo();
    s = titulo('Análisis del gasto') + comparado() + sec('g-'+pg, carrusel([pagina('cat','Categorías'), pagina('sub','Subcategorías',8), etiquetas()+linea('tag')]) + bajada('g-'+pg,pg)) + (f ? sec('flujo', f + bajada('flujo','cat')) : '');
  } else {
    const r = base(L), gs = visibles(grupos(ahora(r),L,antes(r)), L, L==='cat'?12:8);
    s = titulo(r.length ? `${NOMBRE[L]} <span class="g">${esc(deQuien(r))}</span>` : `${NOMBRE[L]} principales`) + chipsLista() + sec('lista', tarjeta(gs.length ? `<div class="filas">${filasD(gs,{r,d:L,abre:abierta==='lista'})}</div>` : sinResto()));
  }
  const n = necD();
  return `<div class="nivel">${modos()}${s}${n ? titulo('Necesidades')+sec('need', n+bajada('need','need')) : ''}${ultimosD()}</div>`;
}

// ---------- panel ----------
function chicaD(d, t){
  const r = base(d), gs = visibles(grupos(ahora(r),d,antes(r)), d, d==='cat'?0:7).filter(g => g.monto>0);
  return tarjeta(`<div class="cab"><h4>${t} ${duda}</h4>${bt('irDist',ic('chevron.right'),{c:'chi',al:'Abrir Distribución'})}</div>${gs.length?torta(gs,{chico:true}):'<p class="nota">Sin gastos aquí</p>'}${linea(d,true)}`, 'chq');
}
function gastoD(){
  const d = E.gasto, r = base(d), l = ahora(r), tot = suma(l), gs = grupos(l,d).filter(g => g.monto>0), con = gs.filter(g => g.id!==SIN), nada = gs.find(g => g.id===SIN), hay = tiene(d);
  const v = con.slice(0,5), resto = con.slice(5), mx = v[0]?.monto || 1, u = hay && con.findIndex(g => g.id===elegido(d).id);
  if (u>=5) v.push(resto.splice(u-5,1)[0]);
  if (hay && !gs.some(luzD)) v.push(dato(d));
  const fila = (g,i) => bt('tocar', `<em>${g.vacia?'':(u>=5&&i===5?u:i)+1}</em><span class="cu"><span class="l1"><b>${esc(g.nombre)}</b>${dinero(g.monto)}</span><span class="barra"><i style="width:${g.monto/mx*100}%;background:var(--ac)"></i></span><small>${g.vacia?'Sin gastos en este período':`${cuenta(g.n,'compra','compras')} · ${pct(g.monto/tot*100,0)} ${esc(deQuien(r))}`}</small></span>`, {k:reg(g), c:hay&&!luzD(g)?'tenue':'', x:` aria-pressed="${luzD(g)}"`});
  const ot = resto.length && {dim:'otros', de:d, ids:resto.map(g=>g.id), nombre:`Otros ${resto.length}`};
  const pie = (g,t) => bt('tocar', `${t} · ${E.ojo?'••••':plano(g.monto ?? suma(resto.flatMap(x=>x.l)))}`, {k:reg(g), c:'resto'+(hay&&!luzD(g)?' tenue':luzD(g)?' es':''), x:` aria-pressed="${luzD(g)}"`});
  return tarjeta(`<div class="cab"><h4>Tu gasto del mes</h4><small class="g">${P().nombre}</small></div><div class="seg s">${bt('gasto','Dónde gastas',{k:'com',c:d==='com'?'si':''})}${bt('gasto','Con qué cuenta',{k:'cta',c:d==='cta'?'si':''})}</div>
    <div class="rank">${v.map(fila).join('')}${ot?pie(ot,`Y otros ${cuenta(resto.length,'comercio','comercios')}`):''}${nada?pie(nada,'Sin descripción'):''}${v.length||nada?'':sinResto()}</div>`);
}
function panelD(){
  const hero = `<div class="hero p"><div class="izq"><span class="rot">Tu saldo hoy ${ic('chevron.down','mini')} ${duda}</span><b class="cifra">${dinero(E.caso==='vacio'?0:99069.40)}${bt('ojo',ic(E.ojo?'eye.slash':'eye'),{c:'ojo',al:E.ojo?'Mostrar montos':'Ocultar montos'})}</b></div><div class="periodo">${bt('periodo', ic('calendar')+P().nombre, {c:'pildora', k:E.periodo==='mes'?'pasado':'mes', al:'Cambiar período, '+P().nombre})}</div></div>${banda()}`;
  const tit = titulo(`Distribución ${bt('irDist',ic('chevron.right'),{c:'redondo peq',al:'Abrir Distribución'})}`);
  if (!ahora([]).length) return hero + `<div class="nivel">${tit}${tarjeta(sinNada())}</div>`;
  abierta = null; enCompras = false;
  const rt = base('cat'), top = visibles(grupos(ahora(rt),'cat',antes(rt)).slice(0,3), 'cat'), l = ahora(), u = E.ruta[E.ruta.length-1];
  return `${hero}<div class="nivel">${tit}${sec('p-torta', `<div class="duo">${chicaD('cat','Categorías')}${chicaD('sub','Subcategorías')}</div>`)}${sec('need',necD())}${sec('p-gasto',gastoD())}
    ${sec('p-top', tarjeta(cab('Top categorías', suma(ahora(rt)), suma(antes(rt)))+`<div class="filas">${filasD(top,{r:rt,d:'cat'})}</div>`))}
    ${titulo('Últimos registros',bt('verRegistros',ic('chevron.right'),{c:'redondo peq',al:'Ver en Registros'}))}${l.length?`<div class="lista">${l.slice(0,u?5:3).map(registro).join('')}</div>`:tarjeta(nadaD(u))}</div>`;
}

// ---------- resumen, tendencias, registros ----------
function resumenD(){
  if (!ahora([]).length) return sinNada();
  const rc = base('cat'), gc = grupos(ahora(rc),'cat')[0], rn = base('need'), ln = ahora(rn), ne = grupos(ln,'need').filter(g=>g.monto>0), hn = tiene('need'), l = ahora();
  const rh = base('com'), h = hormiga(ahora(rh)), th = suma(h.flatMap(g=>g.l)), hh = tiene('com'), dia = suma(l)/P().dias, pre = suma(antes())/P().dias;
  reparteAbierta([['pesa','cat'],['need','need'],['hormiga','com']].filter(([s]) => s!=='hormiga' || h.some(luzD)));
  return `<div class="nivel">${tarjeta(`<div class="salud"><span class="nota91">90</span><div><b>Tu salud financiera</b><small>Lo que más la baja: Presupuestos</small></div></div>`)}
    ${gc?sec('pesa', tarjeta(bt('tocar', `<span>Lo que más pesa${rc.length?' '+esc(deQuien(rc)):''}: <b>${esc(gc.nombre)}</b> · ${pct(gc.pct,0)}</span>${ic('chevron.right','ch')}`, {k:reg(gc), c:'pl'})+linea('cat')) + bajada('pesa','cat')):''}
    ${ne.length?sec('need', tarjeta(`<h4>Necesidades</h4><div class="necbar">${ne.map(g=>`<i class="${hn&&!luzD(g)?'tenue':''}" style="flex:${g.monto};background:${g.color}" data-a="tocar" data-k="${reg(g)}"></i>`).join('')}</div><div class="necley">${ne.map(g=>bt('tocar',`<i class="pto" style="background:${g.color}"></i>${g.nombre} <small>${pct(g.pct,0)}</small>`,{k:reg(g),c:hn&&!luzD(g)?'tenue':'',x:` aria-pressed="${luzD(g)}"`})).join('')}</div>${linea('need')}`) + bajada('need','need')):''}
    <div class="duo">${tarjeta(`<small class="g">Gasto por día</small><b class="med">${dinero(dia)}</b>${variacion(dia,pre)}`)}${tarjeta(`<small class="g">Compras</small><b class="med">${compras(l)}</b>${variacion(compras(l),compras(antes()))}`)}</div>
    ${h.length?sec('hormiga', tarjeta(`<div class="cab"><div class="hor"><span class="ico na">${ic('ant.fill')}</span><h4>Gastos hormiga</h4></div><span class="var hc">${h.reduce((a,g)=>a+g.n,0)} compras</span></div><b class="cifra m">${dinero(th)}</b><small class="g">En compras de hasta S/ 57.00 que repites</small>
      <div class="horf">${h.slice(0,3).map(g=>bt('tocar',`<span>${esc(g.nombre)}</span><i class="bol">${'•'.repeat(Math.min(12,g.n))}</i><b>${dinero(g.monto)}</b>`,{k:reg(g),c:hh&&!luzD(g)?'tenue':'',x:` aria-pressed="${luzD(g)}"`})).join('')}</div>${h.some(luzD)?linea('com'):''}`) + bajada('hormiga','com')):''}${l.length?ultimosD():tarjeta(nadaD(E.ruta[E.ruta.length-1]))}</div>`;
}
function tendenciasD(){
  if (!ahora([]).length) return sinNada();
  const rd = base('dia'), ld = ahora(rd), v = suma(ld), n = P().dias, gd = new Map(grupos(ld,'dia').map(g=>[+g.id.slice(8),g])), mx = Math.max(...[...gd.values()].map(g=>g.monto),1), pr = v/n, hd = tiene('dia');
  const rs = base('sem'), ls = ahora(rs), gs = new Map(grupos(ls,'sem').map(g=>[g.id,g])), sem = semana(ls).map((x,i) => hd ? suma(ls.filter(t => diaSem(t.f)===[1,2,3,4,5,6,0][i])) : x), ms = Math.max(...sem,1), iw = sem.indexOf(ms), hs = tiene('sem');
  const rc = base('cat'), gc = visibles(grupos(ahora(rc),'cat',antes(rc)),'cat',4), W=340, H=120;
  reparteAbierta([['dia','dia'],['detras','cat'],['sem','sem']]);
  const barra = i => { const g = gd.get(i), x = g?.monto||0, k = x>0 ? ` data-a="tocar" data-k="${reg(g)}"` : ''; return `<g${k} opacity="${hd&&!(g&&luzD(g))?.28:1}"><rect x="${(i-1)*W/n}" y="0" width="${W/n}" height="${H}" fill="transparent"/><rect x="${(i-1)*W/n+1.2}" y="${H-Math.max(0,x)/mx*H}" width="${W/n-2.4}" height="${x>0?Math.max(2,x/mx*H):0}" rx="2" fill="#FF0080"/></g>`; };
  const nom = r => r.length ? ` <span class="g">${esc(deQuien(r))}</span>` : '';
  return `<div class="nivel">${titulo('Tendencias')}${comparado()}
    ${sec('dia', tarjeta(cab('Gastos'+nom(rd), v, suma(antes(rd)))+(v>0?`<svg class="barsvg" viewBox="0 0 ${W} ${H+18}" role="img" aria-label="Gasto por día">${Array.from({length:n},(_,i)=>barra(i+1)).join('')}<line x1="0" x2="${W}" y1="${H-pr/mx*H}" y2="${H-pr/mx*H}" class="med"/><text x="0" y="${H+14}">1 ${P().dia1}</text><text x="${W/2}" y="${H+14}" text-anchor="middle">15 ${P().dia1}</text><text x="${W}" y="${H+14}" text-anchor="end">${n} ${P().dia1}</text></svg>${hd?'':`<small class="g">Promedio ${E.ojo?'••••':plano(pr)} al día</small>`}`:sinResto())+linea('dia')) + bajada('dia','dia'))}
    ${gc.length&&!['dia','sem'].includes(abierta)?titulo('Qué hay detrás', bt('irDist',`Distribución ${ic('chevron.right')}`,{c:'enl'}))+sec('detras', tarjeta(`<div class="filas">${filasD(gc,{r:rc,d:'cat',abre:abierta==='detras'})}</div>`)):''}
    ${ls.length?titulo('Gasto por día de la semana')+sec('sem', tarjeta(`<div class="sem">${sem.map((x,i)=>{ const g = gs.get(String([1,2,3,4,5,6,0][i])), luz = g&&luzD(g); return `<button type="button" class="${i===iw?'si':''}${hs&&!luz?' tenue':''}" ${g?`data-a="tocar" data-k="${reg(g)}"`:'disabled'} aria-pressed="${!!luz}" aria-label="${SEMANA[[1,2,3,4,5,6,0][i]]}"><small>${E.ojo?'•••':Math.round(x)}</small><i style="height:${Math.max(3,x/ms*92)}px"></i><em>${['Lu','Ma','Mi','Ju','Vi','Sá','Do'][i]}</em></button>`; }).join('')}</div>${linea('sem')}`) + bajada('sem','sem')):''}${ultimosD()}</div>`;
}
function registrosD(){
  const l = ahora(), pil = (d,i,t) => { const u = E.ruta.find(p=>p.dim===d) || (d==='cat'&&elegido('cat')); return bt('elige', ic(i)+`<span class="cor">${esc(u?u.nombre:t)}</span>`, {k:d, c:'pildora'+(u?' si':''), al:u?`${t}: ${u.nombre}`:`Filtrar por ${t.toLowerCase()}`}); };
  return `<div class="nivel"><div class="rapidos">${pil('cta','creditcard.fill','Cuenta')}${pil('cat','tag','Categoría')}<span class="redondo">${ic('line.3.horizontal.decrease')}</span></div>${l.length?`<div class="lista">${porDias(l,40)}</div>${l.length>40?'<p class="nota c">Siguen más abajo en la app.</p>':''}`:E.ruta.length?tarjeta(nadaD(E.ruta[E.ruta.length-1])):sinNada()}</div>`;
}
// Filtro puesto desde otro control: las gráficas lo señalan igual que si lo hubieras tocado en ellas.
function hojaElige(h){
  const r = base(h.dim), gs = grupos(ahora(r),h.dim).filter(g=>g.monto>0), i = E.ruta.findIndex(p=>p.dim===h.dim);
  return `<div class="corta"><div class="grupoB"><p>${h.dim==='cat'?'Categoría':'Cuenta'}</p>${gs.map(g=>bt('eligeYa', `${ic(luzD(g)?'checkmark':g.icono)} ${esc(g.nombre)}`, {k:reg(g)})).join('')}${i>=0?bt('eligeNo','Quitar el filtro',{k:String(i),c:'rojo'}):''}</div>${bt('cerrar','Cancelar',{c:'canc'})}</div>`;
}
HACE.eligeNo = k => { E.hoja = null; E.ruta = sinD(E.ruta,+k); pinta(); };
