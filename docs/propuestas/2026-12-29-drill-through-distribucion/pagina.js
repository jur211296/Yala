{
const $ = s => document.querySelector(s);
const PROPS = {
  A:{n:'Baja en el sitio', corto:'La tarjeta que tocas pasa a mostrar lo que hay dentro.', d:[
    ['Al tocar','La misma tarjeta baja un nivel y toda la app se filtra. Arriba queda la ruta: Todo › Alimentación › Restaurantes.'],
    ['Para volver','Toca cualquier tramo de la ruta. La ✕ lo quita todo.'],
    ['Para ocultar','Mantén presionado un trozo o una fila, o usa «···».'],
    ['La página de detalle de hoy','Se quita. Lo que mostraba queda en la tarjeta y debajo de ella.']]},
  B:{n:'Filtro cruzado', corto:'Todo a la vista: lo que tocas filtra lo demás.', d:[
    ['Al tocar','Se resalta lo elegido y se filtran las tarjetas de abajo. Es lo que hace el Panel hoy, más comercios y registros.'],
    ['Para volver','Toca lo mismo otra vez, o la ✕ de su cápsula.'],
    ['Para ocultar','Mantén presionado. Con algo oculto, cada toque pregunta, como hoy.'],
    ['La página de detalle de hoy','Se quita. Su contenido se reparte entre las tarjetas.']]},
  C:{n:'Hoja para explorar', corto:'Exploras encima, sin mover la página.', d:[
    ['Al tocar','Se abre una hoja con la categoría. Ahí dentro bajas, y pasas a la categoría vecina con las flechas.'],
    ['Para volver','Flecha atrás para subir, o cierra la hoja: la página sigue igual.'],
    ['Para ocultar','Hay un botón fijo al pie de la hoja.'],
    ['La página de detalle de hoy','Se convierte en esta hoja, ahora con todo tocable.']]},
  D:{n:'Resalta y filtra', corto:'Lo que tocas se resalta y sigue con su total. Lo demás se filtra.', d:[
    ['Al tocar','La gráfica no cambia: enciende lo elegido, atenúa el resto y dice su nombre, su monto y su porcentaje. Todo lo demás se filtra.'],
    ['Para bajar','Lo de dentro se abre justo debajo de lo que tocaste: subcategorías, comercios y compras.'],
    ['Para cambiar o volver','Toca otro elemento y lo reemplaza. Toca el mismo otra vez, o la ✕ de su cápsula, y se quita.'],
    ['Para ocultar','Mantén presionado, o usa «···». Tocar nunca pregunta.'],
    ['La página de detalle de hoy','Se quita. Su cifra queda en la gráfica y sus subcategorías se abren debajo.']]},
};
const dib = () => {
  $('#props').innerHTML = Object.entries(PROPS).map(([k,p]) => `<button type="button" role="tab" id="p-${k}" aria-selected="${E.prop===k}" data-p="${k}"><b>${k}</b><span>${p.n}</span>${k==='D'?'<em>Recomendada</em>':''}</button>`).join('');
  $('#abc').innerHTML = Object.keys(PROPS).map(k => `<button type="button" aria-pressed="${E.prop===k}" data-p="${k}" aria-label="Propuesta ${k}">${k}</button>`).join('');
  $('#ficha').innerHTML = `<dl>${PROPS[E.prop].d.map(([a,b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join('')}</dl><button type="button" id="irvoto">Votar por ${E.prop}</button>`;
  $('#irvoto').onclick = () => { elige(E.prop); $('#voto').scrollIntoView({behavior:'smooth'}); };
};
// En el teléfono el marco es corto: arranca con la torta a la vista.
const asoma = () => { if (innerWidth<=840 && !document.body.classList.contains('plena')) $('#tel .cuerpo').scrollTop = $('#tel .seg').offsetTop - 104; };
const pon = k => { hechos.clear(); reinicia({prop:k, pest:'stats', sub:'distribucion', modo:'graficas'}); dib(); asoma(); };
for (const id of ['#props','#abc']) $(id).addEventListener('click', e => { const b = e.target.closest('[data-p]'); if (b) pon(b.dataset.p); });

// ---------- recorrido ----------
const hechos = new Set();
const r = () => E.hoja?.tipo==='explora' ? E.hoja.ruta : E.ruta;
const PASOS_D = {4:'Pasa al Panel: Alimentación sigue resaltada', 5:'Quita los filtros'};
const PASOS = [
  ['Toca Alimentación', () => r().some(p=>p.id==='Alimentación')],
  ['Baja a Restaurantes', () => r().some(p=>p.dim==='sub')],
  ['Baja a Almuerzo', () => r().some(p=>p.dim==='com')],
  ['Abre una compra y ciérrala', () => E.regAbierto!=null],
  ['Pasa al Panel: sigues en el mismo sitio', () => E.pest==='panel' && E.ruta.length>0],
  ['Vuelve al principio', () => hechos.has(1) && E.ruta.length===0 && !E.hoja],
];
const marca = () => {
  PASOS.forEach(([,f],i) => { if (f()) hechos.add(i); });
  $('#pasos').innerHTML = PASOS.map(([t],i) => `<li class="${hechos.has(i)?'ok':''}"><i aria-hidden="true">✓</i><span>${E.prop==='C'&&i===4?'Toca «Ver solo esto en toda la app» y pasa al Panel':E.prop==='D'&&PASOS_D[i]||t}${hechos.has(i)?'<span class="oc"> (hecho)</span>':''}</span></li>`).join('');
  document.querySelectorAll('#casos button').forEach(b => b.setAttribute('aria-pressed', String(CASOS[b.dataset.c].si())));
  document.querySelectorAll('#tema button').forEach(b => b.setAttribute('aria-pressed', String(E.tema===b.dataset.t)));
};
// ---------- casos ----------
const CASOS = [
  {n:'Gastos sin categoría', si:()=>E.caso==='sincat', ir:()=>reinicia({caso:'sincat', pest:'stats', sub:'distribucion', modo:'detalle'})},
  {n:'Hogar oculto', si:()=>E.ocultos.some(o=>o.id==='Hogar'), ir:()=>reinicia({ocultos:[{dim:'cat',id:'Hogar',nombre:'Hogar'}], pest:'stats', sub:'distribucion', modo:'detalle'})},
  {n:'Entrar por una etiqueta', si:()=>E.ruta[0]?.dim==='tag', ir:()=>reinicia({ruta:[{dim:'tag',id:'Vacaciones',nombre:'Vacaciones'}], pest:'stats', sub:'distribucion', modo:'graficas'})},
  {n:'Entrar por una necesidad', si:()=>E.ruta.length===1&&E.ruta[0].dim==='need', ir:()=>reinicia({ruta:[{dim:'need',id:'opcional',nombre:'Opcional'}], pest:'stats', sub:'distribucion', modo:'graficas'})},
  {n:'Dos gráficas a la vez', si:()=>E.ruta.length===2&&E.ruta[0].dim==='need'&&E.ruta[1].dim==='cat', ir:()=>reinicia({ruta:[{dim:'need',id:'opcional',nombre:'Opcional'},{dim:'cat',id:'Entretenimiento',nombre:'Entretenimiento'}], pest:'stats', sub:'distribucion', modo:'graficas'})},
  {n:'Filtro que viene de Registros', si:()=>E.caso==='cuentas'&&E.ruta[0]?.dim==='cta', ir:()=>reinicia({caso:'cuentas', ruta:[{dim:'cta',id:'Tarjeta Visa',nombre:'Tarjeta Visa'}], pest:'stats', sub:'registros'})},
  {n:'Un solo comercio', si:()=>E.ruta[1]?.id==='Hogar/Alquiler o hipoteca', ir:()=>reinicia({ruta:[{dim:'cat',id:'Hogar',nombre:'Hogar'},{dim:'sub',id:'Hogar/Alquiler o hipoteca',nombre:'Alquiler o hipoteca'}], pest:'stats', sub:'distribucion', modo:'graficas'})},
  {n:'Una devolución', si:()=>E.caso==='devolucion', ir:()=>reinicia({caso:'devolucion', ruta:[{dim:'cat',id:'Compras',nombre:'Compras'}], pest:'stats', sub:'distribucion', modo:'detalle'})},
  {n:'Nada en este período', si:()=>E.ruta[0]?.id==='Otros'||E.ruta[1]?.id==='Vehículo/Leasing', ir:()=>reinicia({ruta:[{dim:'cat',id:'Vehículo',nombre:'Vehículo'},{dim:'sub',id:'Vehículo/Leasing',nombre:'Leasing'}], pest:'stats', sub:'distribucion'})},
  {n:'Cuenta recién abierta', si:()=>E.caso==='vacio', ir:()=>reinicia({caso:'vacio', pest:'stats', sub:'distribucion'})},
  {n:'Montos ocultos', si:()=>E.ojo, ir:()=>{ E.ojo=!E.ojo; pinta(); }},
];
$('#casos').innerHTML = CASOS.map((c,i) => `<button type="button" data-c="${i}" aria-pressed="false">${c.n}</button>`).join('');
$('#casos').addEventListener('click', e => { const b = e.target.closest('[data-c]'); if (!b) return; const c = CASOS[b.dataset.c]; if (c.si() && c.n!=='Montos ocultos') reinicia(); else c.ir(); if (innerWidth<=840 && !document.body.classList.contains('plena')) $('.telefono').scrollIntoView({behavior:'smooth', block:'center'}); });
$('#tema').innerHTML = '<button type="button" data-t="claro">Claro</button><button type="button" data-t="oscuro">Oscuro</button>';
$('#tema').addEventListener('click', e => { const b = e.target.closest('[data-t]'); if (b){ E.tema = b.dataset.t; pinta(); } });
$('#agrandar').onclick = () => { document.body.classList.add('plena'); pinta(); };
$('#salir').onclick = () => { document.body.classList.remove('plena'); pinta(); };

// ---------- capturas de hoy ----------
const C = (f,t,x,corte) => `<figure class="${corte?'corte':''}"><img src="capturas/${f}-claro.jpg" data-f="${f}" alt="Captura de la app: ${t}" width="560" height="1218" loading="lazy"><figcaption><b>${t}</b>${x}</figcaption></figure>`;
$('#tira').innerHTML = [
  C('01-panel','Panel, antes de tocar','Dos tortas pequeñas, necesidades y «Tu gasto del mes».'),
  C('02-panel-tras-tocar','Panel, tras tocar Alimentación','La torta de la izquierda ya resalta y atenúa. Es el gesto que la D lleva a todas partes.'),
  C('03-panel-comercios-sin-filtrar','Corte 1: «Dónde gastas» no se entera','Con «Solo Alimentación», el primer comercio sigue siendo Alquiler.',1),
  C('04-distribucion','Distribución','La flecha a la derecha avisa que cada categoría lleva a otra página.'),
  C('05-detalle-categoria','Corte 2: el detalle no se toca','Mismo dato, otra página. Tocar «Restaurantes» no hace nada y no hay filtro puesto.',1),
  C('06-subcategoria-filtrada','Corte 3: la subcategoría sí filtra','En la misma pantalla, otra regla. Y se queda ahí: no hay comercios debajo.',1),
  C('07-comercios-sin-toque','Corte 4: comercios y cuentas no responden','Las listas llegaron a Distribución el 30 de diciembre. Sus filas todavía no se tocan.',1),
  C('08-graficas','Gráficas','Tocar aquí una categoría también abre la página de detalle.'),
].join('');

const temaCap = t => { document.querySelectorAll('#tira img').forEach(i => { i.src = `capturas/${i.dataset.f}-${t}.jpg`; }); document.querySelectorAll('#temacap button').forEach(b => b.setAttribute('aria-pressed', String(b.dataset.t===t))); };
$('#temacap').innerHTML = '<button type="button" data-t="claro" aria-pressed="true">Claro</button><button type="button" data-t="oscuro" aria-pressed="false">Oscuro</button>';
$('#temacap').addEventListener('click', e => { const b = e.target.closest('[data-t]'); if (b) temaCap(b.dataset.t); });

// ---------- referencias ----------
const M = 'https://mobbin.com/';
const REFS = [
  ['fable','Fable','screens/9d3902cd-8728-4942-bccd-d1105f94569b','D','La dona sigue entera y el título nombra la parte elegida. El reparto no se pierde.'],
  ['ynab','YNAB (web)','screens/53c0ef3d-cf2a-4821-b048-cab663e1d119','D','Sobre la barra tocada, tres datos: nombre, monto y porcentaje del total.'],
  ['rocket-money','Rocket Money','screens/221e6dac-80e8-4f72-b47e-3b6f66dc3fff','D','El mes elegido queda en negro entre los demás. Debajo, solo las compras de ese mes.'],
  ['optimal','Optimal Workshop (web)','screens/7248c786-f1c3-45ec-b67d-6e586d0dbd5e','D','En un flujo, el camino elegido lleva color y los demás se quedan en gris.'],
  ['plausible-2','Plausible (web)','screens/27b41027-974d-4228-a30d-7334e1c67074','D','Varios filtros a la vez, cada uno con su ✕. Todas las gráficas responden al mismo conjunto.'],
  ['buddy-2','Buddy','screens/8df06370-a276-4f11-8533-d92ec4b012d1','D','El grupo conserva su cifra y sus partes van justo debajo, en la misma tarjeta.'],
  ['monarch','Monarch','screens/416bd10e-848f-4eb8-b3f4-9ffc64c67c32','D','Las categorías se abren en la misma lista, con sus subcategorías debajo. La pantalla no cambia.'],
  ['artsy','Artsy','screens/550fe06d-7448-4a45-a0b6-9aa050e9c0dd','D','Lo filtrado se ve en cápsulas. Se quita una por una o todo junto.'],
  ['wealthsimple-2','Wealthsimple','screens/f88702a2-436d-4dae-b364-a7b666d0083f','A','El bloque tocado se encoge y, en la misma pantalla, la lista pasa a sus subcategorías.'],
  ['up-1','Up','flows/599b5683-45a9-49fa-816a-bad8659166fa','A','Un nivel por pantalla, con su total y su promedio arriba.'],
  ['up-2','Up','screens/12d9e279-1864-4a92-aeba-463a98c624df','A y B','Los comercios son un nivel más, con el número de compras y la salida a todas.'],
  ['buddy','Buddy','screens/0c525a39-da40-418e-9747-8a6c778f59b5','A','Lo elegido se nombra con su cifra; las filas llevan flecha porque se puede bajar.'],
  ['plausible','Plausible (web)','screens/efd91c15-b39f-4c6b-96cd-4176075f286b','B','Cada toque suma una cápsula y todas las tarjetas responden a la vez.'],
  ['chime','Chime','screens/f35b6d1b-4808-4fc1-846d-4f2febe506d9','C','Los mismos gastos, por categoría o por comercio, con un cambio de pestaña.'],
  ['origin','Origin','screens/93a19bf0-99a9-4ee3-90d8-cd904446cdec','C','El detalle de la categoría es una hoja sobre la página, no otra página.'],
  ['copilot','Copilot','flows/9e95a3e5-bc34-4945-8389-8585e6f8dfea','C','Las partes de la categoría están arriba y se tocan para pasar de una a otra.'],
  ['revolut','Revolut','flows/1840e03a-29bf-48ef-ade4-a6acdbb9a4e2','Las tres','Torta y lista comparten color y orden: tocar una u otra lleva a lo mismo.'],
  ['monzo','Monzo','screens/4790268f-11b6-4f94-b49b-0f3dd208f05e','Las tres','El último nivel son compras por día, bajo la cifra del grupo.'],
  ['starling','Starling','screens/24bc4085-9e2f-4473-b39f-594c7267952a','Las tres','Ocultar categorías se explica como una forma de enfocarse, no como un ajuste.'],
];
$('#galeria').innerHTML = REFS.map(([f,a,u,l,t]) => `<figure class="${['plausible','plausible-2','ynab','optimal'].includes(f)?'ancha':''}"><div class="marcoR"><img src="referencias/${f}.jpg" alt="Pantalla de ${a} en Mobbin" loading="lazy"></div><figcaption><a href="${M+u}">${a}</a><span>${t}</span><span class="ltr">Para ${l==='Las tres'?'las cuatro':l}</span></figcaption></figure>`).join('');

// ---------- voto ----------
let voto = null, doc = null;
const guarda = {get:()=>{ try { return JSON.parse(localStorage.getItem('yala-drill-voto')||'null'); } catch { return null; } }, set:v=>{ try { localStorage.setItem('yala-drill-voto', JSON.stringify(v)); return true; } catch { return false; } }};
const elige = k => { voto = k; $('#urnas').innerHTML = Object.entries(PROPS).map(([q,p]) => `<button type="button" role="radio" aria-checked="${voto===q}" data-v="${q}"><b>${q} · ${p.n}</b><span>${p.corto}</span></button>`).join(''); };
const dice = t => { $('#estado').textContent = t; };
$('#urnas').addEventListener('click', e => { const b = e.target.closest('[data-v]'); if (b){ elige(b.dataset.v); dice(''); $(`[data-v="${voto}"]`).focus(); } });
const texto = () => `Voto por ${voto} · ${PROPS[voto].n}.${$('#coment').value.trim()?' '+$('#coment').value.trim():''}`;
$('#guardar').onclick = async () => {
  if (!voto) return dice('Elige primero una de las cuatro.');
  const v = {opcion:voto, nombre:PROPS[voto].n, comentario:$('#coment').value.trim(), fecha:new Date().toISOString()};
  const local = guarda.set(v);
  if (doc) try { await doc.set(v); return dice(`Guardado: ${voto} · ${PROPS[voto].n}. Puedes cambiarlo cuando quieras.`); } catch {}
  dice(local ? 'Quedó guardado solo en este navegador. Cópialo y mándaselo a Frank.' : 'Aquí no se pudo guardar. Cópialo y mándaselo a Frank.');
};
$('#copiar').onclick = async () => { if (!voto) return dice('Elige primero una de las cuatro.'); try { await navigator.clipboard.writeText(texto()); dice('Copiado.'); } catch { dice(texto()); } };
const repon = v => { if (v && PROPS[v.opcion]){ elige(v.opcion); if (!$('#coment').value) $('#coment').value = String(v.comentario||''); dice(`Tu voto guardado: ${v.opcion} · ${PROPS[v.opcion].n}.`); } };
elige(null); repon(guarda.get());
(async () => {
  try {
    const db = await window.claude?.use?.('db'), user = db && await window.claude.use('user');
    if (!db || !user) return;
    doc = db.doc('votos/' + await user.id());
    const s = await doc.get(); if (s.exists) repon(s.data());
    // Manda lo guardado en la página: una copia local de otro momento no cuenta como voto.
    else if (!s.metadata?.fromCache && guarda.get()){ guarda.set(null); elige(null); dice(''); }
  } catch { doc = null; }
})();

document.addEventListener('maqueta', marca);
for (const c of document.querySelectorAll('.stack td')) c.dataset.l = c.closest('table').rows[0].cells[c.cellIndex].textContent;
const h = location.hash.slice(1);
dib(); pon({a:'A',b:'B',c:'C',d:'D'}[h] || 'D');
}
