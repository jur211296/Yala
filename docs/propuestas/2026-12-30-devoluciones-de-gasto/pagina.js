{
const $ = s => document.querySelector(s);
const PROPS = {
  E: {n: 'Desde el ingreso', corto: 'El ingreso dice de qué gasto es. El gasto muestra tu parte.', d: [
    ['Al registrar el gasto', 'Guardas S/ 100.00 igual que hoy. Nada nuevo que llenar.'],
    ['Cuando llega el dinero', 'En Categoría tocas «Devolución de un gasto registrado», buscas el gasto y lo eliges.'],
    ['En el gasto', 'Aparece «Mi parte»: S/ 100.00, S/ 70.00, S/ 40.00 y S/ 15.00. Eso cuenta en tu categoría.']]},
  A: {n: 'La bolsa del gasto', corto: 'Cuenta lo que no ha vuelto. Cada yape lo baja.', d: [
    ['Al registrar', 'Guardas S/ 100.00 como siempre. No calculas nada.'],
    ['Cuando llega un yape', 'La Bandeja pregunta si es de ese gasto. Dices que sí y entra en su bolsa.'],
    ['En tu categoría', 'Empieza en S/ 100.00 y baja con cada yape, hasta S/ 15.00.']]},
  B: {n: 'Lo mío desde el principio', corto: 'Cuenta tu parte desde el primer día.', d: [
    ['Al registrar', 'Dices que lo tuyo son S/ 15.00. De la Visa salen los S/ 100.00.'],
    ['Cuando llega un yape', 'Baja lo que falta recibir. La categoría no se mueve.'],
    ['En tu categoría', 'S/ 15.00 siempre. Si algo no llega, lo cierras y se suma.']]},
  C: {n: 'Por persona', corto: 'Sabes quién te debe y quién ya pagó.', d: [
    ['Al registrar', 'Eliges a Ana, Luis y Marta y cuánto le toca a cada uno. Sin grupo.'],
    ['Cuando llega un yape', 'La Bandeja reconoce a la persona y propone marcarla como pagada.'],
    ['En tu categoría', 'S/ 15.00 siempre, como en un gasto compartido.']]},
};
const dib = () => {
  $('#props').innerHTML = Object.entries(PROPS).map(([k, p]) => `<button type="button" role="tab" aria-selected="${E.prop === k}" data-p="${k}"><b>${k}</b><span>${p.n}</span>${k === 'E' ? '<em>Nueva · Recomendada</em>' : ''}</button>`).join('');
  $('#abc').innerHTML = Object.keys(PROPS).map(k => `<button type="button" aria-pressed="${E.prop === k}" data-p="${k}" aria-label="Propuesta ${k}">${k}</button>`).join('');
  $('#ficha').innerHTML = `<dl>${PROPS[E.prop].d.map(([a, b]) => `<div><dt>${a}</dt><dd>${b}</dd></div>`).join('')}</dl><button type="button" id="irvoto">Votar por ${E.prop}</button>`;
  $('#irvoto').onclick = () => { elige(E.prop); $('#voto').scrollIntoView({behavior: 'smooth'}); };
};
const hechos = new Set();
const pon = k => { hechos.clear(); clearTimeout(E?.tb); inicia(k); dib(); dibCasos(); pinta(); };
for (const id of ['#props', '#abc']) $(id).addEventListener('click', e => { const b = e.target.closest('[data-p]'); if (b) { const id2 = b.parentElement.id; pon(b.dataset.p); $(`#${id2} [data-p="${b.dataset.p}"]`).focus(); } });
document.querySelectorAll('[data-llega]').forEach(b => { b.onclick = () => haz('llega'); });

// ---------- cifras en vivo ----------
const tablero = () => {
  const f = (a, b, s = '', k = '') => `<div class="${k}"><dt>${a}</dt><dd>${b}</dd>${s ? `<small>${s}</small>` : ''}</div>`;
  if (E.prop === 'E') { $('#tablero').innerHTML = tableroE(f); return; }
  const c = cifras(), h = hoySale();
  $('#tablero').innerHTML = f('El delivery cuenta', plano(c.cuenta), E.gasto && c.cuenta !== 100 ? 'Hoy contaría S/ 100.00' : '', 'clave')
    + f('Falta recibir', plano(c.falta))
    + f('Supermercados y tiendas', plano(c.super), 'Este mes, con S/ 180.00 de otra compra')
    + f('Presupuesto Comida', `${plano(c.comida)}`, `De ${plano(c.limite)}`)
    + f('Ingresos del mes', plano(c.ingresos), h.ingresos !== c.ingresos ? `Hoy saldrían ${plano(h.ingresos)}` : '')
    + f('Debes en la Visa', plano(c.visa), E.gasto ? 'Con los S/ 100.00 completos' : '')
    + f('Cuenta sueldo', plano(cent(c.sueldo + c.enero)), c.enero ? `Incluye ${plano(c.enero)} que llegaron en enero` : '');
};
// ---------- recorrido ----------
const PASOS = [
  ['Guarda el gasto de S/ 100.00', () => E.gasto],
  ['Toca «Llega un yape»', () => E.yapes.some(y => y.est !== 'no')],
  ['Abre la Bandeja y añádelo al gasto', () => dentro().length > 0],
  ['Mira la categoría en Estadísticas', () => hechos.has(2) && E.vista === 'stats'],
  ['Añade los otros dos', () => dentro().length === 3],
  ['Abre un yape desde el detalle', () => E.hoja === 'yape'],
];
const marca = () => {
  const PA = E.prop === 'E' ? PASOS_E : PASOS;
  PA.forEach(([, f], i) => { if (f()) hechos.add(i); });
  $('#pasos').innerHTML = PA.map(([t], i) => `<li class="${hechos.has(i) ? 'ok' : ''}"><i aria-hidden="true">✓</i><span>${t}${hechos.has(i) ? '<span class="oc"> (hecho)</span>' : ''}</span></li>`).join('');
  document.querySelectorAll('#casos button').forEach(b => b.setAttribute('aria-pressed', String(E.caso === +b.dataset.c)));
  document.querySelectorAll('#tema button').forEach(b => b.setAttribute('aria-pressed', String(E.tema === b.dataset.t)));
  document.querySelectorAll('[data-llega]').forEach(b => { b.disabled = !E.gasto || !E.yapes.some(y => y.est === 'no'); });
  tablero();
};
// ---------- casos ----------
const deja = (o, ids, cambia = {}) => { E.gasto = true; E.espera = true; E.vista = 'registros'; ids.forEach(i => { yape(i).est = 'dentro'; }); Object.assign(yape('marta'), cambia); Object.assign(E, o); };
const CASOS = [
  ['Marta no paga', () => deja({hoja: 'detalle'}, ['ana', 'luis'])],
  ['Te devuelven de más', () => deja({hoja: 'detalle'}, ['ana', 'luis', 'marta'], {m: 35})],
  ['Un yape llega en enero', () => deja({}, ['ana', 'luis', 'marta'], {mes: 'ene'})],
  ['Marta paga en dólares', () => deja({hoja: 'detalle'}, ['ana', 'luis', 'marta'], {m: 24.5, usd: 7})],
  ['Ya lo habías guardado como ingreso', () => deja({hoja: 'elegir'}, ['ana'], {est: 'suelto'})],
  ['Eliminas el gasto', () => deja({hoja: 'borragasto'}, ['ana', 'luis'])],
  ['Eliminas una devolución', () => deja({hoja: 'yape', cual: 'luis'}, ['ana', 'luis'])],
];
const losCasos = () => E.prop === 'E' ? CASOS_E : CASOS;
const dibCasos = () => { $('#casos').innerHTML = losCasos().map(([n], i) => `<button type="button" data-c="${i}" aria-pressed="false">${n}</button>`).join(''); };
$('#casos').addEventListener('click', e => { const b = e.target.closest('[data-c]'); if (!b) return; const i = +b.dataset.c, ya = E.caso === i; inicia(E.prop); if (!ya) { losCasos()[i][1](); E.caso = i; } pinta(); if (innerWidth <= 840) $('.telefono').scrollIntoView({behavior: 'smooth', block: 'center'}); });
$('#tema').innerHTML = '<button type="button" data-t="claro">Claro</button><button type="button" data-t="oscuro">Oscuro</button>';
$('#tema').addEventListener('click', e => { const b = e.target.closest('[data-t]'); if (b) { E.tema = b.dataset.t; pinta(); } });
$('#agrandar').onclick = () => { document.body.classList.add('plena'); pinta(); };
$('#salir').onclick = () => { document.body.classList.remove('plena'); pinta(); };

// ---------- comparación: sale del mismo cálculo que el teléfono ----------
{
  const prueba = (k, n, cierra) => { const antes = E; inicia(k); E.gasto = true; E.yapes.slice(0, n).forEach(y => { y.est = 'dentro'; }); E.cerrado = !!cierra; const r = cuenta(); E = antes; return plano(r); };
  $('#evo').innerHTML = [['Al pagar', 0], ['Llega el yape de Ana', 1], ['Llega el de Luis', 2], ['Llega el de Marta', 3], ['Si nadie paga y lo cierras', 0, 1]].map(([t, n, c]) => `<tr><td>${t}</td>${'EABC'.split('').map(k => `<td>${prueba(k, n, c)}</td>`).join('')}</tr>`).join('');
}
// ---------- capturas de hoy ----------
const C = (f, t, x, corte) => `<figure class="${corte ? 'corte' : ''}"><img src="capturas/${f}.jpg" alt="Captura de la app: ${t}" width="603" height="1311" loading="lazy"><figcaption><b>${t}</b>${x}</figcaption></figure>`;
$('#tiraE').innerHTML = [
  C('e1-nuevo-ingreso', 'Nuevo ingreso', 'La categoría se elige aquí. Al elegir un gasto, debajo sale una tarjeta con él.'),
  C('e2-categorias-de-ingreso', 'Categoría', 'Aquí entra el botón grande, fijo abajo. La hoja abre a media altura y al final de la lista no se vería.'),
  C('e4-buscar', 'Buscar', 'Busca por nombre, nota y monto. El buscador nuevo usa la misma búsqueda.'),
  C('e5-registros-con-filtro', 'Filtros de Registros', 'El filtro puesto se rellena y muestra su valor. Se copia igual, y se suma una X para quitarlo.'),
  C('e6-periodo', 'Período', 'Se reusa la lista. Faltan «Hoy» y los meses sueltos.'),
  C('e7-filtro-categoria', 'Filtro de categoría', 'Se reusa. En el buscador solo salen categorías de gasto.'),
  C('e8-filtros', 'Todos los filtros', 'Se reusa la hoja completa: cuentas, categorías, etiquetas, necesidad y moneda.'),
  C('e9-filtros-monto', 'Filtro de monto', 'Ya tiene Mayor a, Menor a y Entre. Falta «Cerca de».'),
  C('e10-detalle-del-gasto', 'Detalle del gasto', 'Aquí aparece «Mi parte», solo cuando hay devoluciones. Los botones de abajo no cambian.'),
].join('');
$('#tira').innerHTML = [
  C('01-registros', 'El gasto completo', 'La Visa queda bien. Los S/ 100.00 van enteros a Supermercados y tiendas.'),
  C('02-bandeja', 'Los yapes ya llegan solos', 'La app lee los avisos de Yape y los deja en la Bandeja como ingresos.'),
  C('03-yape-como-ingreso', 'Solo puede ser un ingreso', 'La categoría más cercana es «Reembolsos», que está dentro de Ingresos.'),
  C('05-registros-ingresos', 'Falla 1: tus ingresos se inflan', 'Suben de S/ 8,000.00 a S/ 8,085.00, y nada los une al delivery.', 1),
  C('06-distribucion', 'Falla 2: la categoría no baja', 'Alimentación sigue en S/ 376.00. Deberían ser S/ 291.00.', 1),
  C('10-mi-parte', 'Existe «Mi parte»', 'Calcula que te tocan S/ 15.00 y que los demás ponen S/ 85.00.'),
  C('11-mi-parte-guarda', 'Falla 3: guarda solo S/ 15.00', 'La categoría queda bien, pero a la Visa le faltan S/ 85.00.', 1),
  C('12-personas', 'Existe Compartido', 'Lleva quién te debe, por persona o por grupo. Es mucho para un delivery.'),
  C('08-presupuesto-fallo', 'Falla 4: el presupuesto suma al revés', 'Con los yapes puestos como devolución, dice S/ 461.00. Deberían ser S/ 291.00.', 1),
].join('');

// ---------- referencias ----------
const REFS = [
  ['e01-mercury-buscador-por-fecha', 'Mercury', 'screens/a7432ddf-83b9-4ca1-b451-1704f18afe41', 'E', 'Texto, filtros en fila debajo y resultados agrupados por fecha.'],
  ['e09-monzo-buscador-pantalla-completa', 'Monzo, buscador', 'screens/2c2b2c81-2083-425b-aea7-aa3ea8bd861f', 'E', 'El buscador ocupa toda la pantalla y el botón de filtros lleva la cuenta de los que están puestos.'],
  ['e02-monzo-hoja-filtros', 'Monzo, filtros', 'screens/4bf60775-44a3-41c7-b460-e8ac7ec38935', 'E', 'Una hoja reúne todos los filtros, cada uno con su valor, y un botón muestra los resultados.'],
  ['e03-starling-fichas-activas', 'Starling', 'screens/e74e050d-2144-46a1-8a15-08c29ffcaa79', 'E', 'Cada filtro puesto queda a la vista y se quita con su propia X.'],
  ['e04-monzo-rango-de-monto', 'Monzo, monto', 'screens/b6d947fb-5c51-4311-a848-3a5002de3251', 'E', 'El monto tiene su propia hoja, con opciones rápidas y campos para escribirlo.'],
  ['e05-paypal-periodo-y-rango', 'PayPal, fechas', 'screens/ec7c2103-2698-44d2-bfa7-e9d9c2e84893', 'E', 'Períodos listos, un mes anterior y, debajo, dos fechas libres.'],
  ['e06-wise-sin-resultados', 'Wise, sin resultados', 'screens/0cdba498-dc6c-40a0-97fb-9acb9b7a417f', 'E', 'Los filtros siguen a la vista y un botón los quita.'],
  ['e07-lloyds-antes-de-escribir', 'Lloyds', 'screens/98063cf0-bcac-4f30-991c-a4fc2709c5e1', 'E', 'El campo dice qué se puede escribir: un nombre o un monto. Yala además muestra tus gastos.'],
  ['e08-revolut-vincular-pago', 'Revolut Business, vincular', 'screens/4575be1d-4075-416e-811c-b08258b12563', 'E', 'Se elige un movimiento que ya existe de una lista por día. Tú decides cuál.'],
  ['07-paypal-reembolso-ligado', 'PayPal', 'screens/9fdfc0c4-361f-4550-aca9-2f51b3aeb0ae', 'E y A', 'El reembolso vive dentro del pago: lo pagado, lo devuelto y lo que queda, en tres líneas.'],
  ['08-revolut-vincular-pago', 'Revolut Business', 'flows/dbcb583d-31fa-49ca-bff0-c434890a54d0', 'A', 'Unir un pago que ya existe eligiéndolo de una lista, sin escribirlo de nuevo.'],
  ['06-splitwise-te-pagaron', 'Splitwise', 'screens/1621a1d1-94a4-4c31-8f49-d99215bdfe02', 'todas', 'Quién te pagó aparece como movimiento aparte y se distingue de los gastos.'],
  ['04-venmo-pagado-por-ti', 'Venmo', 'screens/1e049cdb-6556-474c-9a67-c4d9c6d667f2', 'B', 'Tu parte sale ya pagada y el resto queda por cobrar.'],
  ['03-monzo-detalle-division', 'Monzo, detalle', 'screens/dffd4e28-a08a-438c-b73a-c3ff6df582e5', 'B', 'El detalle del gasto muestra tu parte junto a lo que pediste a los demás.'],
  ['01-wise-dividir-cuenta', 'Wise', 'screens/2e45a42f-2609-4eb0-adb0-43d9f78bc064', 'C', 'Cada persona lleva su estado: ya pagó o todavía te debe.'],
  ['02-monzo-dividir-y-pedir', 'Monzo, dividir', 'screens/c6e308a3-8bff-48f8-b6e6-582d6d4008bd', 'C', 'Se divide un gasto ya hecho, sin crear un grupo antes.'],
  ['05-splitwise-quien-pago', 'Splitwise, reparto', 'screens/836c3b1f-c0f0-47c4-8b2a-e5fa9f9f5c27', 'C', 'Una frase resume quién pagó y cómo se reparte.'],
];
$('#galeria').innerHTML = REFS.map(([f, a, u, l, t]) => `<figure><div class="marcoR"><img src="referencias/${f}.jpg" alt="Pantalla de ${a} en Mobbin" loading="lazy"></div><figcaption><a href="https://mobbin.com/${u}">${a}</a><span>${t}</span><span class="ltr">Para ${l}</span></figcaption></figure>`).join('');

// ---------- voto ----------
let voto = null, doc = null;
const guarda = {get:()=>{ try { return JSON.parse(localStorage.getItem('yala-devoluciones-voto')||'null'); } catch { return null; } }, set:v=>{ try { localStorage.setItem('yala-devoluciones-voto', JSON.stringify(v)); return true; } catch { return false; } }};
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
    else if (!s.metadata?.fromCache && guarda.get()){ guarda.set(null); elige(null); $('#coment').value = ''; dice(''); }
  } catch { doc = null; }
})();

document.addEventListener('maqueta', marca);
for (const c of document.querySelectorAll('.stack td')) c.dataset.l = c.closest('table').rows[0].cells[c.cellIndex].textContent;
const h = location.hash.slice(1);
inicia('E'); pon({a: 'A', b: 'B', c: 'C'}[h] || 'E'); pintaW();
}
