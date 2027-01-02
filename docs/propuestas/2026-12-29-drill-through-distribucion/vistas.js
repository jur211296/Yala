// Las pantallas de la maqueta, dibujadas con las piezas de la app: cabecera, chips, torta con burbujas, filas con barra,
// flujo de dinero, necesidades, filas de registro y barra de pestañas.

let REG = {}, nReg = 0;
const reg = g => { const k = 'g' + nReg++; REG[k] = g; return k; };
const bt = (a, dentro, {c='', k='', al='', x=''}={}) => `<button type="button" class="${c}" data-a="${a}"${k?` data-k="${esc(k)}"`:''}${al?` aria-label="${esc(al)}"`:''}${x}>${dentro}</button>`;
const duda = '<span class="duda" aria-hidden="true">?</span>';
const cuenta = (n, uno, varios) => `${n} ${n===1?uno:varios}`;

// ---------- cabecera ----------
function periodoPildora(){
  return `<div class="periodo"><div class="fila">${bt('periodo', ic('chevron.left'), {c:'redondo', k:'pasado', al:'Período anterior', x:E.periodo==='pasado'?' disabled':''})}
    ${bt('periodo', ic('calendar')+P().nombre, {c:'pildora', k:E.periodo==='mes'?'pasado':'mes', al:'Cambiar período, '+P().nombre})}
    ${bt('periodo', ic('chevron.right'), {c:'redondo', k:'mes', al:'Período siguiente', x:E.periodo==='mes'?' disabled':''})}</div><small>${P().rango}</small></div>`;
}
function hero(){
  const g = suma(ahora([])), ga = suma(antes([])), i = -suma(gastos([], P().desde, P().hasta, true)), ia = -suma(gastos([], P().aDesde, P().aHasta, true));
  if (E.ruta.length || E.soloGastos){ // con un filtro, la cifra es la del filtro (como hoy en Distribución)
    const l = ahora(), v = suma(l);
    return `<div class="hero"><div class="izq"><span class="rot">Gastos del período ${duda}</span><b class="cifra">${dinero(v)}</b>
      <span class="flujo">${variacion(v, suma(antes()))} <span>${cuenta(compras(l),'compra','compras')}</span></span></div>${periodoPildora()}</div>`;
  }
  return `<div class="hero"><div class="izq"><span class="rot">Tu saldo hoy ${ic('chevron.down','mini')} ${duda}</span><b class="cifra">${E.caso==='vacio'?dinero(0):dinero(99069.40)}</b>
    <span class="flujo"><span class="gr"><i class="fl ent">${ic('arrow.up.right')}</i>${dinero(i)} ${i&&ia?variacion(i,ia).replace('sube','xx').replace('baja','sube').replace('xx','baja'):''}</span><span class="gr"><i class="fl sal">${ic('arrow.down.right')}</i>${dinero(g)} ${ga?variacion(g,ga):''}</span></span></div>${periodoPildora()}</div>`;
}
const ICONO_PASO = p => p.dim==='tag' ? 'tag.fill' : p.dim==='need' ? 'heart.fill' : null;
// A: la ruta. Un toque en un tramo sube hasta él; la ✕ quita todo.
function ruta(r, a='subir'){
  const mig = r.map((p,i) => `${ic('chevron.right','sep')}${i===r.length-1
      ? `<span class="aqui" aria-current="true">${esc(p.nombre)}</span>` : bt(a, esc(p.nombre), {k:String(i+1)})}`).join('');
  return `<nav class="ruta" aria-label="Dónde estás">${bt(a, ic('chevron.left'), {c:'atras', k:String(r.length-1), al:'Subir un nivel'})}
    <div class="tramos">${bt(a, 'Todo', {k:'0'})}${mig}</div>${a==='subir'?bt('limpiar', ic('xmark.circle.fill'), {c:'fuera', k:'ruta', al:'Quitar el filtro'}):''}</nav>`;
}
function capsulas(){
  const inc = E.prop==='A' ? [] : E.ruta, n = inc.length + E.ocultos.length;
  if (!n) return '';
  return `<div class="capsulas">${inc.map((p,i) => `<span class="cap solo"><span>Solo ${esc(p.nombre)}</span>${bt('quitaPaso', ic('xmark.circle.fill'), {k:String(i), al:'Quitar '+p.nombre})}</span>`).join('')}
    ${E.ocultos.map((p,i) => `<span class="cap sin"><span>Sin ${esc(p.nombre)}</span>${bt('mostrar', ic('xmark.circle.fill'), {k:String(i), al:'Volver a mostrar '+p.nombre})}</span>`).join('')}
    ${n>1 || E.prop!=='A' ? bt('limpiar', 'Quitar todo', {c:'todo'}) : ''}</div>`;
}
const banda = () => (E.prop==='A' && E.ruta.length ? ruta(E.ruta) : '') + capsulas();

// ---------- piezas ----------
function torta(gs, {chico=false}={}){
  const v = gs.filter(g => g.monto > 0), total = v.reduce((a,g) => a+g.monto, 0);
  if (!total) return '';
  const T = chico?150:200, c = T/2, R = chico?40:62, r = R*.5, B = chico?56:89, sep = v.length>1 ? (chico?.05:.045) : 0;
  const hay = E.prop!=='A' && (v.some(puesto) || E.prop==='D' && tiene(dimDe(paso(v[0]))));
  let a = -Math.PI/2, arcos = '', lin = '', bur = '', ult = -9;
  v.forEach(g => {
    const w = g.monto/total*2*Math.PI, k = reg(g), b = a+w, m = a+w/2, luz = !hay || puesto(g);
    if (v.length===1) arcos += `<circle cx="${c}" cy="${c}" r="${(R+r)/2}" fill="none" stroke="${g.color}" stroke-width="${R-r}" data-a="tocar" data-k="${k}"/>`;
    else {
      const p = (q,ro) => `${(c+Math.cos(q)*ro).toFixed(2)} ${(c+Math.sin(q)*ro).toFixed(2)}`, s = Math.min(sep, w*.3), g1 = a+s, g2 = b-s, h1 = a+s*1.9, h2 = Math.max(h1+.001, b-s*1.9), L = w>Math.PI?1:0;
      arcos += `<path d="M${p(g1,R)}A${R} ${R} 0 ${L} 1 ${p(g2,R)}L${p(h2,r)}A${r} ${r} 0 ${L} 0 ${p(h1,r)}Z" fill="${g.color}" stroke="${g.color}" stroke-width="${w>.2?3:.6}" stroke-linejoin="round" opacity="${luz?1:.3}" data-a="tocar" data-k="${k}"/>`;
    }
    const pc = g.monto/total*100;
    if ((hay ? puesto(g) : pc > 4) && (m-ult)*B > (chico?17:27)){
      ult = m;
      const x = c+Math.cos(m)*B, y = c+Math.sin(m)*B;
      lin += `<line x1="${(c+Math.cos(m)*R).toFixed(1)}" y1="${(c+Math.sin(m)*R).toFixed(1)}" x2="${x.toFixed(1)}" y2="${y.toFixed(1)}"/>`;
      bur += `<span class="bur" style="left:${(x/T*100).toFixed(2)}%;top:${(y/T*100).toFixed(2)}%;background:${g.color}" data-a="tocar" data-k="${k}">${ic(g.icono)}</span>`;
    }
    a = b;
  });
  return `<div class="torta${chico?' chica':''}"><svg viewBox="0 0 ${T} ${T}" role="img" aria-label="${esc(v.map(g => `${g.nombre} ${pct(g.monto/total*100,0)}`).join(', '))}"><g class="lin">${lin}</g>${arcos}</svg>${bur}</div>`;
}
function leyenda(gs){
  const hay = E.prop!=='A' && (gs.some(puesto) || E.prop==='D' && gs.length && tiene(dimDe(paso(gs[0]))));
  return `<div class="leyenda">${gs.filter(g=>g.monto>0).map(g => bt('tocar', `<i class="pto" style="background:${g.color}"></i><span>${esc(g.nombre)}</span><small>${pct(g.pct,0)}</small>`, {k:reg(g), c:hay&&!puesto(g)?'tenue':'', al:`${g.nombre}, ${pct(g.pct,0)}`})).join('')}</div>`;
}
const QUE = {cat:'categoría', sub:'subcategoría', com:'comercio', need:'necesidad', tag:'etiqueta', cta:'cuenta'};
function filas(gs, {de='del gasto', chevron=E.prop!=='B', limpio=false}={}){
  const max = Math.max(...gs.map(g => g.monto), 1), hay = E.prop==='B' && !limpio && gs.some(puesto);
  return gs.map(g => {
    const neg = g.monto <= 0;
    return bt('tocar', `<span class="ico" style="background:${g.color}">${ic(g.icono)}</span><span class="cu"><span class="l1"><b>${esc(g.nombre)}</b>${dinero(g.monto)}</span>
      <span class="l2"><small>${neg?'Más devoluciones que gastos':`${pct(g.pct)} ${de}`}${g.dim==='com'||g.dim==='otros'?` · ${cuenta(g.n,'compra','compras')}`:''}</small>${g.antes!=null?variacion(g.monto,g.antes):''}</span>
      <span class="barra"><i style="width:${Math.max(1.5, g.monto/max*100)}%;background:${g.color}"></i></span></span>${chevron?ic('chevron.right','ch'):''}`,
      {c:'fila'+(hay&&!puesto(g)?' tenue':'')+(hay&&puesto(g)?' puesta':''), k:reg(g), al:`${g.nombre}, ${E.ojo?'monto oculto':plano(g.monto)}, ${pct(g.pct)} ${de}`});
  }).join('');
}
function registro(t){
  const c = cat(t.c), n = NECESIDADES[necesidad(t)], ico = t.s ? c.subs[t.s]?.i : t.c ? c.icono : 'questionmark';
  return bt('registro', `<span class="ico" style="background:${t.c?c.color:GRIS}">${ic(ico||'tag.fill')}</span><span class="cu"><b>${esc(t.n || t.s || t.c || 'Sin categoría')}</b>
    <small>${esc(t.n ? `${t.s||t.c||'Sin categoría'} • ${t.cta}` : t.cta)}</small>${t.tags.length?`<span class="ets">${t.tags.map(e=>`<i class="et" style="--c:${ETIQUETAS[e]}">${esc(e)}</i>`).join('')}</span>`:''}</span>
    <span class="der"><b class="${t.m>0?'entra':''}">${dinero(t.m)}</b>${t.ingreso||necesidad(t)==='sin'?'':`<i class="et nec" style="--c:${n.color}">${n.nombre}</i>`}</span>`, {c:'regi', k:String(t.i)});
}
function porDias(l, max=99){
  const d = new Map(); l.slice(0,max).forEach(t => { if(!d.has(t.f)) d.set(t.f, []); d.get(t.f).push(t); });
  return [...d].map(([f,r]) => `<div class="dia"><span>${fecha(f)}</span><span>${dinero(r.reduce((a,t)=>a+t.m,0))}</span></div>${r.map(registro).join('')}`).join('');
}
const tarjeta = (dentro, c='') => `<section class="tarj ${c}">${dentro}</section>`;
const titulo = (t, x='') => `<div class="tit"><h3>${t}</h3>${x}</div>`;
function cab(t, v, a, extra=''){
  return `<div class="cab"><div><h4>${t} ${duda}</h4><span class="mon">${dinero(v)}${a!=null&&a>0?` <small class="vs">vs ${dinero(a)}</small>`:''}</span></div><div class="cd">${variacion(v,a)}<small>vs ${P().contra}</small></div>${extra}</div>`;
}
const vacio = (t, s, b='') => `<div class="vacio">${ic('chart.pie')}<b>${t}</b><p>${s}</p>${b}</div>`;
const NOMBRE = {cat:'Categorías', sub:'Subcategorías', com:'Comercios', reg:'Registros', tag:'Etiquetas', need:'Necesidades', cta:'Cuentas'};

function necesidades(c=''){
  const sinNeed = E.ruta.filter(p => p.dim!=='need'), base = E.prop==='B' ? sinNeed : E.ruta;
  const gs = grupos(ahora(base), 'need', antes(base)).filter(g => g.monto>0), tot = suma(ahora(base));
  if (!gs.length) return '';
  const hay = E.prop==='B' && gs.some(puesto);
  return tarjeta(cab('Necesidades', tot, suma(antes(base))) + `<div class="necs">${['esencial','prioritaria','opcional','sin'].map(k => gs.find(g=>g.id===k)).filter(Boolean).map(g => bt('tocar',
    `<span class="l1"><span>${g.nombre}</span><span>${dinero(g.monto)} ${variacion(g.monto,g.antes)}</span></span><span class="barra g"><i style="width:${g.monto/Math.max(...gs.map(x=>x.monto))*100}%;background:${g.color}"></i></span>`, {k:reg(g), c:hay&&!puesto(g)?'tenue':'', al:`${g.nombre}, ${plano(g.monto)}`})).join('')}</div>`, c);
}
// Una necesidad o una etiqueta ya elegida no se vuelve a ofrecer: no hay nada que bajar ahí.
const fijo = d => E.prop!=='B' && E.ruta.some(p => p.dim===d);

// ---------- el nivel (A) ----------
function resumenNivel(r=E.ruta){
  const v = suma(ahora(r)), a = suma(antes(r)), arriba = r.slice(0,-1), va = suma(ahora(arriba)), u = r[r.length-1];
  const col = u.dim==='cat' ? (u.id===SIN?GRIS:cat(u.id).color) : u.dim==='need' ? NECESIDADES[u.id].color : u.dim==='tag' ? ETIQUETAS[u.id] : u.dim==='cta' ? '#6366F1' : ahora(r)[0]?.c ? cat(ahora(r)[0].c).color : GRIS;
  const ico = u.dim==='cat' ? (u.id===SIN?'questionmark':cat(u.id).icono) : u.dim==='sub' ? (ahora(r)[0]?.s && cat(ahora(r)[0].c).subs[ahora(r)[0].s]?.i || 'questionmark') : u.dim==='com' ? (u.id===SIN?'text.badge.xmark':'storefront.fill') : u.dim==='need'?'heart.fill':u.dim==='tag'?'tag.fill':u.dim==='cta'?'creditcard.fill':'ellipsis';
  const parte = va>0 ? `${pct(v/va*100)} de ${arriba.length ? esc(arriba[arriba.length-1].nombre) : 'tu gasto'}` : '';
  return {v, a, u, col, ico, parte, n:compras(ahora(r))};
}
function cabNivel(r=E.ruta, a='nivelMenu'){
  const s = resumenNivel(r);
  return `<div class="cab niv"><span class="ico" style="background:${s.col}">${ic(s.ico)}</span><div><h4>${esc(s.u.nombre)}</h4><span class="mon">${dinero(s.v)}${s.a>0?` <small class="vs">vs ${dinero(s.a)}</small>`:''}</span><small class="par">${s.parte}</small></div>
    <div class="cd">${variacion(s.v,s.a)}<small>vs ${P().contra}</small>${a?bt(a, ic('ellipsis'), {c:'redondo peq', al:'Más acciones de '+s.u.nombre}):''}</div></div>`;
}
function avisoSalto(nv){ return nv.saltado ? `<p class="salto">${ic('checkmark')}Todo es de ${QUE[nv.saltado.dim]==='comercio'?'un solo comercio':'una sola '+QUE[nv.saltado.dim]}: <b>${esc(nv.saltado.nombre)}</b></p>` : ''; }
function sinNada(){
  const u = E.ruta[E.ruta.length-1];
  if (!u) return vacio(E.caso==='vacio'?'Aún no hay movimientos':'Sin gastos en este período', 'Cuando registres un gasto, aquí verás en qué se va.');
  return vacio(`Sin gastos en ${esc(u.nombre)}`, `En «${P().nombre.toLowerCase()}» no hay nada aquí. Tu recorrido sigue puesto.`, bt('subir', 'Subir un nivel', {c:'bsec', k:String(E.ruta.length-1)}));
}
function ultimos(n=3){
  const l = ahora(), v = l.length;
  return titulo('Últimos registros', bt('verRegistros', `${v>n?`Ver los ${v}`:'Ver en Registros'} ${ic('chevron.right')}`, {c:'enl'})) + `<div class="lista">${l.slice(0,n).map(registro).join('')}</div>`;
}
function nivelRegistros(){
  const l = ahora(), v = suma(l), n = compras(l), u = E.ruta[E.ruta.length-1];
  return tarjeta(cabNivel() + `<div class="datos"><span><small>Compras</small><b>${n}</b></span><span><small>Promedio</small><b>${dinero(n?v/n:0)}</b></span><span><small>Última</small><b>${fecha(l[0].f).split(', ')[1]}</b></span></div>`
    + (u.id===SIN ? `<p class="nota">${u.dim==='cat'?'Ponles una categoría para que cuenten en su sitio.':'Son compras que guardaste sin descripción. Ábrelas para ponerles una.'}</p>` : ''))
    + avisoSalto(nivel()) + `<div class="lista">${porDias(l)}</div>`;
}

// ---------- flujo de dinero ----------
// Nombres completos en el flujo: los largos van algo más pequeños y, a la izquierda, en dos líneas.
const cabe = (n, max) => n.length>max ? ` style="font-size:${Math.max(8, 11*max/n.length).toFixed(1)}px"` : '';
function dosLineas(n, max, x, y){
  const c = n.length>max ? n.lastIndexOf(' ', max) : -1;
  return c<0 ? `<text x="${x}" y="${y}" class="n"${cabe(n,max)}>${esc(n)}</text>` : `<text x="${x}" y="${y-12}" class="n">${esc(n.slice(0,c))}</text><text x="${x}" y="${y}" class="n"${cabe(n.slice(c+1),max)}>${esc(n.slice(c+1))}</text>`;
}
function flujo(){
  const D = E.prop==='D', B = E.prop==='B'||D, r = D ? base('cat') : E.prop==='B' ? E.ruta.filter(p=>!['cat','sub','com'].includes(p.dim)) : E.ruta , nv = B ? {dim:'cat'} : nivel(), conRuta = D ? r.length>0 : E.ruta.length>0;
  const gs = conOtros(grupos(ahora(r), nv.dim==='reg'?'com':nv.dim), 8), tot = gs.reduce((a,g)=>a+g.monto,0);
  if (!tot) return '';
  const W=370, K=Math.max(210, gs.length*24)/tot, H=gs.reduce((a,g)=>a+Math.max(30,g.monto*K),0), x1=conRuta&&(D||!B)?0:112, x2=218, an=7, sep=6;
  const hay = D ? tiene('cat') : B && gs.some(puesto), centro = conRuta&&!B ? resumenNivel() : null;
  let y=0, yc=0, s='';
  const cen = centro?.col || '#FF0080', nom = centro ? centro.u.nombre : 'Gastos';
  const hc = tot*K, oy=(H-hc)/2;
  const izq = !centro && !(D&&conRuta);
  let ing = '';
  if (izq){
    const is = grupos(gastos([], P().desde, P().hasta, true), 'sub').map(g=>({...g,monto:-g.monto})).filter(g=>g.monto>5).sort((a,b)=>b.monto-a.monto), ti = is.reduce((a,g)=>a+g.monto,0);
    let yi=0; const hi=H-sep*(is.length-1);
    let ya=oy;
    is.forEach(g => { const h=g.monto/ti*hi, h2=g.monto/ti*hc; ing += `<path d="M${an} ${yi}C${x1*.5} ${yi} ${x1*.5} ${ya} ${x1} ${ya}V${ya+h2}C${x1*.5} ${ya+h2} ${x1*.5} ${yi+h} ${an} ${yi+h}Z" fill="#14B8A6" opacity=".26"/><rect x="0" y="${yi}" width="${an}" height="${h}" rx="3" fill="#14B8A6"/>
      ${dosLineas(g.nombre, 14, an+7, yi+h/2-2)}<text x="${an+7}" y="${yi+h/2+11}" class="m">${E.ojo?'••••':plano(g.monto)}</text>`; yi+=h+sep; ya+=h2; });
  }
  gs.forEach(g => { const hh=g.monto*K, slot=Math.max(30,hh), h=Math.max(3,hh-5), k=reg(g), luz=!hay||puesto(g), y1=oy+yc, y0=y; y=y0+(slot-h)/2;
    s += `<g data-a="tocar" data-k="${k}" opacity="${luz?1:.28}"><path d="M${x1+an} ${y1}C${(x1+x2)/2} ${y1} ${(x1+x2)/2} ${y} ${x2} ${y}V${y+h}C${(x1+x2)/2} ${y+h} ${(x1+x2)/2} ${y1+hh} ${x1+an} ${y1+hh}Z" fill="${g.color}" opacity=".24"/><rect x="${x2}" y="${y}" width="${an}" height="${h}" rx="3" fill="${g.color}"/>
      <rect x="${x2}" y="${y+h/2-17}" width="${W-x2}" height="34" fill="transparent"/><text x="${x2+an+7}" y="${y+h/2-1}" class="n"${cabe(g.nombre,22)}>${esc(g.nombre)}</text><text x="${x2+an+7}" y="${y+h/2+12}" class="m">${E.ojo?'••••':plano(g.monto)}</text></g>`;
    y=y0+slot; yc+=hh; });
  return titulo('Flujo de dinero') + tarjeta(`<div class="cab"><div><h4>${centro?`De ${esc(nom)}, a dónde va`:'Distribución del flujo'} ${duda}</h4><span class="mon">${dinero(tot)}</span></div></div>
    <svg class="flujoSvg" viewBox="0 -8 ${W} ${H+16}">${ing}<rect x="${x1}" y="${oy}" width="${an}" height="${hc}" rx="3" fill="${cen}"/>${s}
    <text x="${x1+an+7}" y="${H/2-2}" class="n"${cabe(nom,x1?18:32)}>${esc(nom)}</text><text x="${x1+an+7}" y="${H/2+11}" class="m">${E.ojo?'••••':plano(tot)}</text></svg>${D?linea('cat'):''}`, 'flu');
}

// ---------- distribución ----------
function etiquetas(){
  const rb = E.prop==='B'||E.prop==='D' ? E.ruta.filter(p=>p.dim!=='tag') : E.ruta, l = ahora(rb), gs = grupos(l,'tag',antes(rb)).filter(g=>g.monto>0), v = suma(l.filter(t=>t.tags.length)), a = suma(antes(rb).filter(t=>t.tags.length));
  return cab('Distribución por etiqueta', v, a) + (gs.length ? `<div class="tl">${torta(gs)}${leyenda(gs)}</div>` : vacio('Sin etiquetas aquí','Ninguno de estos gastos lleva etiqueta.'));
}
function carrusel(pags){
  E.pag = Math.min(E.pag||0, pags.length-1);
  return `<div class="carr" data-carr>${pags.map(p=>tarjeta(p,'pag')).join('')}</div><div class="ptos">${pags.map((_,i)=>bt('pagina','',{k:String(i), c:i===E.pag?'si':'', al:`Página ${i+1} de ${pags.length}`})).join('')}</div>`;
}
const comparado = () => `<p class="comp">Comparado con el ${P().contra.replace('nov','de noviembre').replace('oct','de octubre')}</p>`;
// Las cuatro listas de Distribución › Detalle (2.4, YAL-886).
const LISTAS = [['cat','Categorías','square.grid.2x2.fill'],['sub','Subcategorías','list.bullet.rectangle'],['com','Comercios','storefront.fill'],['cta','Cuentas','creditcard.fill']];
const chipsLista = () => `<div class="listas">${LISTAS.map(([k,n,i]) => bt('lista', ic(i)+n, {k, c:E.lista===k?'si':''})).join('')}</div>`;
function modos(){ return `<div class="seg">${[['detalle','Detalle'],['graficas','Gráficas']].map(([k,n])=>bt('modo',n,{k,c:E.modo===k?'si':''})).join('')}</div>`; }
function distribucion(){
  if (E.prop==='D') return distD();
  if (!ahora([]).length || (E.prop!=='B' && !ahora().length)) return sinNada();
  return modos() + (E.prop==='B' ? distB() : distA());
}
function distA(){ // también la usa C, que en la página no baja
  const nv = E.prop==='A' ? nivel() : {dim:tras(E.ruta)}, l = ahora(), dentro = E.ruta.length>0;
  if (nv.dim==='reg') return `<div class="nivel">${nivelRegistros()}</div>`;
  const gs = grupos(l, nv.dim, antes()), v = suma(l), de = dentro ? 'de '+E.ruta[E.ruta.length-1].nombre : 'del gasto';
  let s;
  if (E.modo==='graficas'){
    const g = nv.dim==='com' ? conOtros(gs) : gs, uno = (dentro?cabNivel():cab('Categorías', v, suma(antes()))) + `<div class="tl">${torta(g)}${leyenda(g)}</div>`;
    const pags = [uno];
    if (!dentro){ const ss = grupos(l,'sub',antes()); pags.push(cab('Subcategorías', v, suma(antes())) + `<div class="tl">${torta(conOtros(ss,8))}${leyenda(conOtros(ss,8))}</div>`); }
    if (!fijo('tag')) pags.push(etiquetas());
    s = titulo(dentro?`${NOMBRE[nv.dim]} de ${esc(E.ruta[E.ruta.length-1].nombre)}`:'Análisis del gasto') + (dentro?'':comparado()) + avisoSalto(nv) + carrusel(pags) + (dentro?ultimos():'') + flujo() + (fijo('need')?'':titulo('Necesidades')+necesidades());
  } else {
    const g = nv.dim==='com' ? conOtros(gs,7) : dentro||E.verTodo ? gs : gs;
    s = (dentro ? tarjeta(cabNivel()) : '') + avisoSalto(nv) + titulo(dentro?NOMBRE[nv.dim]:`${NOMBRE[E.lista]} principales`) + (dentro?'':chipsLista()) + tarjeta(`<div class="filas">${filas(dentro?g:conOtros(grupos(l,E.lista,antes()),E.lista==='cat'?12:8),{de})}</div>`) + (dentro?ultimos():'') + (fijo('need')?'':titulo('Necesidades')+necesidades());
  }
  return `<div class="nivel">${s}</div>`;
}
function sinDim(...ds){ return E.ruta.filter(p => !ds.includes(p.dim==='otros'?p.de:p.dim)); }
function distB(){ // cada tarjeta es un nivel; lo elegido en una filtra a las de abajo
  const rc = sinDim('cat','sub','com'), rs = sinDim('sub','com'), rm = sinDim('com');
  const gc = grupos(ahora(rc),'cat',antes(rc)), gs = conOtros(grupos(ahora(rs),'sub',antes(rs)),8), gm = conOtros(grupos(ahora(rm),'com',antes(rm)),6), l = ahora();
  const graf = E.modo==='graficas', T = (t,r,g) => cab(t, suma(ahora(r)), suma(antes(r))) + (graf&&t!=='Comercios' ? `<div class="tl">${torta(g)}${leyenda(g)}</div>` : `<div class="filas">${filas(g,{de:r.length&&r.some(p=>p.dim==='cat')?'de lo elegido':'del gasto'})}</div>`);
  return `<div class="nivel">${titulo(graf?'Análisis del gasto':'En qué se va')}${comparado()}${tarjeta(T('Categorías',rc,gc))}${tarjeta(T('Subcategorías',rs,gs))}${tarjeta(T('Comercios',rm,gm))}
    ${titulo(`${cuenta(l.length,'registro','registros')}`, bt('verRegistros',`Ver en Registros ${ic('chevron.right')}`,{c:'enl'}))}<div class="lista">${l.slice(0,4).map(registro).join('')}</div>${graf?flujo():''}${titulo('Necesidades')}${necesidades()}${graf?tarjeta(etiquetas()):''}</div>`;
}

// ---------- resumen, tendencias, registros ----------
function hormiga(de=ahora()){
  const m = new Map(); de.filter(t => t.n && -t.m>0 && -t.m<=57).forEach(t => { const k=clave.com(t); m.set(k,(m.get(k)||[]).concat(t)); });
  const gs = [...m.values()].filter(l=>l.length>=3).map(l=>({dim:'com', id:clave.com(l[0]), nombre:l[0].n, l, monto:suma(l), n:l.length, color:'#F97316', icono:'storefront.fill'})).sort((a,b)=>b.monto-a.monto);
  return gs;
}
function resumen(){
  if (E.prop==='D') return resumenD();
  const l = ahora(); if (!l.length) return sinNada();
  const nv = E.prop==='B' ? {dim:'cat'} : nivel(), gs = grupos(l, nv.dim==='reg'?'com':nv.dim), top = gs[0], ne = grupos(l,'need').filter(g=>g.monto>0), h = hormiga(), th = h.reduce((a,g)=>a+g.monto,0), dia = suma(l)/P().dias, pre = suma(antes())/P().dias;
  return `<div class="nivel">${tarjeta(`<div class="salud"><span class="nota91">90</span><div><b>Tu salud financiera</b><small>Lo que más la baja: Presupuestos</small></div></div>`)}
    ${tarjeta(`<div class="pesa">${bt('tocar', `<span>Lo que más pesa: <b>${esc(top.nombre)}</b> · ${pct(top.pct,0)}</span>${ic('chevron.right','ch')}`, {k:reg(top), c:'pl'})}
      <div class="necbar">${ne.map(g=>`<i style="flex:${g.monto};background:${g.color}" data-a="tocar" data-k="${reg(g)}"></i>`).join('')}</div><div class="necley">${ne.map(g=>bt('tocar',`<i class="pto" style="background:${g.color}"></i>${g.nombre} <small>${pct(g.monto/suma(l)*100,0)}</small>`,{k:reg(g)})).join('')}</div></div>`)}
    <div class="duo">${tarjeta(`<small class="g">Gasto por día</small><b class="med">${dinero(dia)}</b>${variacion(dia,pre)}`)}${tarjeta(`<small class="g">Compras</small><b class="med">${compras(l)}</b>${variacion(compras(l),compras(antes()))}`)}</div>
    ${h.length?tarjeta(`<div class="cab"><div class="hor"><span class="ico na">${ic('ant.fill')}</span><h4>Gastos hormiga</h4></div><span class="var hc">${h.reduce((a,g)=>a+g.n,0)} compras</span></div><b class="cifra m">${dinero(th)}</b><small class="g">En compras de hasta S/ 57.00 que repites</small>
      <div class="horf">${h.slice(0,3).map(g=>bt('tocar',`<span>${esc(g.nombre)}</span><i class="bol">${'•'.repeat(Math.min(12,g.n))}</i><b>${dinero(g.monto)}</b>${ic('chevron.right','ch')}`,{k:reg(g)})).join('')}</div>`):''}</div>`;
}
// Gasto medio de cada día de la semana, como en la app: lo gastado en sábados entre los sábados del período.
function semana(l){ const v = [1,2,3,4,5,6,0], n = {}; for (let i=0;i<P().dias;i++){ const f = P().desde.slice(0,8)+String(i+1).padStart(2,'0'), w = diaSem(f); n[w] = (n[w]||0)+1; } return v.map(w => suma(l.filter(t => diaSem(t.f)===w))/(n[w]||1)); }
function tendencias(){
  if (E.prop==='D') return tendenciasD();
  const l = ahora(); if (!l.length) return sinNada();
  const v = suma(l), n = P().dias, d = Array.from({length:n},(_,i)=>suma(l.filter(t=>+t.f.slice(8)===i+1))), mx = Math.max(...d,1), pr = v/n, col = E.ruta.length ? resumenNivel().col : '#FF0080';
  const W=340,H=120, sem = semana(l), ms = Math.max(...sem,1), iw = sem.indexOf(ms);
  const nv = E.prop==='B' ? {dim:tras(sinDim('com'))==='reg'?'com':tras(sinDim('com'))} : nivel(), g = conOtros(grupos(l, nv.dim==='reg'?'com':nv.dim, antes()),3);
  return `<div class="nivel">${titulo('Tendencias')}${comparado()}
    ${tarjeta(cab('Gastos', v, suma(antes()))+`<svg class="barsvg" viewBox="0 0 ${W} ${H+18}" role="img" aria-label="Gasto por día">${d.map((x,i)=>`<rect x="${i*W/n+1.2}" y="${H-Math.max(0,x)/mx*H}" width="${W/n-2.4}" height="${Math.max(x>0?2:0,x/mx*H)}" rx="2" fill="${col}"/>`).join('')}<line x1="0" x2="${W}" y1="${H-pr/mx*H}" y2="${H-pr/mx*H}" class="med"/><text x="0" y="${H+14}">1 ${P().dia1}</text><text x="${W/2}" y="${H+14}" text-anchor="middle">15 ${P().dia1}</text><text x="${W}" y="${H+14}" text-anchor="end">${n} ${P().dia1}</text></svg><small class="g">Promedio ${E.ojo?'••••':plano(pr)} al día</small>`)}
    ${titulo('Qué hay detrás', bt('irDist',`Distribución ${ic('chevron.right')}`,{c:'enl'}))}${tarjeta(`<div class="filas">${filas(g,{de:E.ruta.length?'de lo elegido':'del gasto'})}</div>`)}
    ${titulo('Gasto por día de la semana')}${tarjeta(`<div class="sem">${sem.map((x,i)=>`<span class="${i===iw?'si':''}"><small>${E.ojo?'•••':Math.round(x)}</small><i style="height:${Math.max(3,x/ms*92)}px"></i><em>${['Lu','Ma','Mi','Ju','Vi','Sá','Do'][i]}</em></span>`).join('')}</div>`)}</div>`;
}
function registrosPest(){
  if (E.prop==='D') return registrosD();
  const l = ahora(), c = E.ruta.find(p=>p.dim==='cat'), s = E.ruta.find(p=>p.dim==='sub');
  return `<div class="nivel"><div class="rapidos"><span class="pildora">${ic('creditcard.fill')}Cuenta</span><span class="pildora ${c?'si':''}">${ic('tag')}${esc(s?s.nombre:c?c.nombre:'Categoría')}</span><span class="redondo">${ic('line.3.horizontal.decrease')}</span></div>${l.length?`<div class="lista">${porDias(l,40)}</div>${l.length>40?'<p class="nota c">Siguen más abajo en la app.</p>':''}`:sinNada()}</div>`;
}
const PEST = [['resumen','Resumen','sparkles',resumen],['tendencias','Tendencias','chart.line.uptrend.xyaxis',tendencias],['distribucion','Distribución','chart.pie',distribucion],['registros','Registros','list.bullet.rectangle',registrosPest]];
function estadisticas(){
  return `<h2 class="grande">Estadísticas</h2><div class="chips">${PEST.map(([k,n,i])=>bt('sub', ic(i)+(E.sub===k?`<span>${n}</span>`:''), {k, c:E.sub===k?'si':'', al:n})).join('')}</div>${hero()}${banda()}${PEST.find(p=>p[0]===E.sub)[3]()}`;
}

// ---------- panel ----------
function chica(dim, r, t){
  const l = ahora(r), gs = dim==='com'||dim==='sub' ? conOtros(grupos(l,dim),7) : grupos(l,dim);
  return tarjeta(`<div class="cab"><h4>${t} ${duda}</h4>${bt('irDist',ic('chevron.right'),{c:'chi',al:'Abrir Distribución'})}</div>${gs.length?torta(gs,{chico:true}):'<p class="nota">Sin gastos</p>'}`, 'chq');
}
function panel(){
  if (E.prop==='D') return panelD();
  const l = ahora(), B = E.prop==='B', nv = B ? {dim:'cat'} : E.prop==='A' ? nivel() : {dim:tras(E.ruta)}, u = E.ruta[E.ruta.length-1];
  let pareja;
  if (!ahora([]).length) pareja = tarjeta(sinNada());
  else if (B) pareja = `<div class="duo">${chica('cat', sinDim('cat','sub','com'),'Categorías')}${chica('sub', sinDim('sub','com'),'Subcategorías')}</div>`;
  else if (!l.length) pareja = tarjeta(sinNada());
  else if (nv.dim==='reg') pareja = tarjeta(cabNivel()) + avisoSalto(nv);
  else { const sig = SIGUE[nv.dim]; pareja = (u?tarjeta(cabNivel())+avisoSalto(nv):'') + `<div class="duo">${chica(nv.dim, E.ruta, NOMBRE[nv.dim])}${sig!=='reg'?chica(sig, E.ruta, NOMBRE[sig]):tarjeta(`<div class="cab"><h4>Compras</h4></div><b class="cifra m">${compras(l)}</b><small class="g">Promedio</small><b class="med">${dinero(suma(l)/(compras(l)||1))}</b><small class="g">Última: ${fecha(l[0].f)}</small>`,'chq')}</div>`; }
  const rm = B ? sinDim('com') : E.ruta, gm = grupos(ahora(rm),'com').filter(g=>g.monto>0), con = gm.filter(g=>g.id!==SIN), sin = gm.find(g=>g.id===SIN), tm = suma(ahora(rm));
  const hayM = B && gm.some(puesto), dtop = nv.dim==='reg'?null:nv.dim, rt = B ? sinDim('cat','sub','com') : E.ruta, top = dtop ? grupos(ahora(rt), dtop, antes(rt)) : [];
  const donde = con.length||sin ? tarjeta(`<div class="cab"><h4>Tu gasto del mes</h4><small class="g">${P().nombre}</small></div><div class="seg s"><button type="button" class="si" data-a="nada">Dónde gastas</button><button type="button" data-a="nada">Con qué cuenta</button></div><div class="rank">${con.slice(0,5).map((g,i)=>bt('tocar',`<em>${i+1}</em><span class="cu"><span class="l1"><b>${esc(g.nombre)}</b>${dinero(g.monto)}</span><span class="barra"><i style="width:${g.monto/con[0].monto*100}%;background:var(--ac)"></i></span><small>${cuenta(g.n,'compra','compras')} · ${pct(g.monto/tm*100,0)} ${rm.length?'de lo elegido':'del gasto'}</small></span>`,{k:reg(g),c:hayM&&!puesto(g)?'tenue':''})).join('')}
    ${con.length>5?bt('tocar',`Y otros ${cuenta(con.length-5,'comercio','comercios')} · ${E.ojo?'••••':plano(con.slice(5).reduce((a,g)=>a+g.monto,0))}`,{c:'resto',k:reg({dim:'otros',de:'com',ids:con.slice(5).map(g=>g.id),nombre:`Otros ${con.length-5}`})}):''}${sin?bt('tocar',`Sin descripción · ${E.ojo?'••••':plano(sin.monto)}`,{c:'resto',k:reg(sin)}):''}</div>`) : '';
  return `<div class="hero p"><div class="izq"><span class="rot">Tu saldo hoy ${ic('chevron.down','mini')} ${duda}</span><b class="cifra">${dinero(E.caso==='vacio'?0:99069.40)}${bt('ojo',ic(E.ojo?'eye.slash':'eye'),{c:'ojo',al:E.ojo?'Mostrar montos':'Ocultar montos'})}</b></div><div class="periodo">${bt('periodo', ic('calendar')+P().nombre, {c:'pildora', k:E.periodo==='mes'?'pasado':'mes', al:'Cambiar período, '+P().nombre})}</div></div>${banda()}
    <div class="nivel">${titulo(`Distribución ${bt('irDist',ic('chevron.right'),{c:'redondo peq',al:'Abrir Distribución'})}`)}${pareja}${l.length&&!fijo('need')?necesidades():''}${fijo('com')?'':donde}
    ${top.length&&l.length?tarjeta(cab(u&&!B?`${NOMBRE[dtop]} de ${esc(u.nombre)}`:'Top categorías', suma(ahora(rt)), suma(antes(rt)))+`<div class="filas">${filas(top.slice(0,3),{de:u&&!B?'de '+u.nombre:'del gasto'})}</div>`):''}
    ${l.length?titulo('Últimos registros',bt('verRegistros',ic('chevron.right'),{c:'redondo peq',al:'Ver en Registros'}))+`<div class="lista">${l.slice(0,E.ruta.length?5:3).map(registro).join('')}</div>`:''}</div>`;
}

// ---------- hojas ----------
function hojaExplora(h){
  const r = h.ruta, l = ahora(r), a = antes(r), nat = nivel(r), dims = [];
  let d = tras(r); while (d!=='reg'){ dims.push(d); d = SIGUE[d]; } dims.push('reg');
  const v = dims.includes(h.ver) ? h.ver : nat.dim, s = l.length ? resumenNivel(r) : null, k = h.herm ? h.herm.findIndex(g=>g.id===r[h.base]?.id) : -1, enBase = r.length===h.base+1;
  const de = 'de '+r[r.length-1].nombre;
  return `<div class="hcab">${r.length>h.base+1?bt('hSubir',ic('chevron.left'),{c:'redondo',al:'Volver un nivel'}):'<span class="redondo x0"></span>'}<div class="tith">${r.slice(h.base).map(p=>esc(p.nombre)).join(' › ')}</div>${bt('cerrar',ic('xmark'),{c:'redondo',al:'Cerrar'})}</div>
    <div class="hcu">${!l.length?vacio('Sin gastos aquí',`Nada en «${P().nombre.toLowerCase()}».`):`${cabNivel(r,null)}
      ${enBase&&h.herm?.length>1?`<div class="herm">${bt('hHerm',ic('chevron.left')+'<span>'+esc(h.herm[(k-1+h.herm.length)%h.herm.length].nombre)+'</span>',{k:'-1'})}${bt('hHerm','<span>'+esc(h.herm[(k+1)%h.herm.length].nombre)+'</span>'+ic('chevron.right'),{k:'1'})}</div>`:''}
      ${dims.length>1?`<div class="seg">${dims.map(x=>bt('hVer',NOMBRE[x],{k:x,c:x===v?'si':''})).join('')}</div>`:''}
      ${v==='reg'?`<div class="lista">${porDias(l)}</div>`:tarjeta(`<div class="filas">${filas(conOtros(grupos(l,v,a),7),{de,limpio:true})}</div>`)}`}</div>
    <div class="hpie">${bt('hSolo','Ver solo esto en toda la app',{c:'bpri'})}${bt('hOculta',ic('eye.slash')+'Ocultar',{c:'bsec'})}</div>`;
}
function hojaRegistro(h){
  const t = registros().find(x=>x.i===h.i), c = cat(t.c), f = (a,b)=>`<div class="campo"><span>${a}</span><b>${b}</b></div>`;
  return `<div class="hcab"><span class="redondo x0"></span><div class="tith">${t.dev?'Devolución':t.ingreso?'Ingreso':'Gasto'}</div>${bt('cerrarReg',ic('xmark'),{c:'redondo',al:'Cerrar'})}</div><div class="hcu"><div class="gran"><span class="ico" style="background:${t.c?c.color:GRIS}">${ic(t.s?c.subs[t.s]?.i||'tag.fill':t.c?c.icono:'questionmark')}</span><b class="cifra">${dinero(t.m)}</b><span>${esc(t.n||'Sin descripción')}</span></div>
    ${tarjeta(f('Categoría',esc(t.c||'Sin categoría'))+f('Subcategoría',esc(t.s||'—'))+f('Fecha',fecha(t.f))+f('Cuenta',esc(t.cta))+f('Necesidad',NECESIDADES[necesidad(t)].nombre)+(t.tags.length?f('Etiquetas',esc(t.tags.join(', '))):''))}
    ${t.dev?'<p class="nota c">Una devolución resta de lo gastado en su categoría.</p>':''}</div>`;
}
function hojaMenu(h){ // la hoja corta de hoy («Ver solo / Ocultar»), con «Ver en Registros»
  const g = h.g, m = dinero(suma(h.lista));
  return `<div class="corta"><div class="grupoB"><p>${esc(g.nombre)} · ${m}</p>${h.ops.map(([a,t,c])=>bt(a,esc(t),{c})).join('')}</div>${bt('cerrar','Cancelar',{c:'canc'})}</div>`;
}
function hojas(){
  if (!E.hoja && E.regAbierto==null) return '';
  let s = '';
  if (E.hoja) s += `<div class="velo" data-a="cerrar"></div><div class="hoja ${E.hoja.tipo}" role="dialog" aria-modal="true">${E.hoja.tipo==='explora'?hojaExplora(E.hoja):E.hoja.tipo==='elige'?hojaElige(E.hoja):hojaMenu(E.hoja)}</div>`;
  if (E.regAbierto!=null) s += `<div class="velo" data-a="cerrarReg"></div><div class="hoja regis" role="dialog" aria-modal="true">${hojaRegistro({i:E.regAbierto})}</div>`;
  return s;
}
