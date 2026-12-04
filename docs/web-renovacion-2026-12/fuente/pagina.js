// Tema: el botón alterna claro y oscuro para la página, las capturas y las maquetas a la vez.
const raiz = document.documentElement;
const oscuroAhora = () => raiz.dataset.theme ? raiz.dataset.theme === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
document.getElementById('tema').addEventListener('click', () => { raiz.dataset.theme = oscuroAhora() ? 'light' : 'dark'; });

// En escritorio cada maqueta se dibuja a 1040 px y se reduce para caber en su tarjeta; en teléfono va a su ancho real.
const ancho = matchMedia('(min-width: 900px)');
function ajustar() {
  document.querySelectorAll('.mini').forEach((m) => {
    const f = m.firstElementChild;
    if (ancho.matches) { f.style.width = '1040px'; f.style.zoom = m.clientWidth / 1040; } else { f.style.width = ''; f.style.zoom = ''; }
  });
}
ajustar();
addEventListener('resize', ajustar);
addEventListener('load', ajustar);

// «Ver a tamaño real» abre la misma maqueta sin reducir.
const dlg = document.getElementById('dlg');
document.querySelectorAll('.ver').forEach((b) => b.addEventListener('click', () => {
  const alt = b.closest('.alt');
  const copia = alt.querySelector('.fr').cloneNode(true);
  copia.style.width = ''; copia.style.zoom = '';
  document.getElementById('dlg-b').replaceChildren(copia);
  document.getElementById('dlg-t').textContent = alt.querySelector('.alt-h b').textContent;
  dlg.showModal();
}));
document.getElementById('dlg-x').addEventListener('click', () => dlg.close());
dlg.addEventListener('click', (ev) => { if (ev.target === dlg) dlg.close(); });

// En teléfono las alternativas van en fila: los botones ‹ › pasan de una a otra.
document.querySelectorAll('.pas button').forEach((b) => b.addEventListener('click', () => {
  const fila = b.closest('.sec').querySelector('.alts');
  fila.scrollBy({ left: Number(b.dataset.paso) * fila.clientWidth * 0.9, behavior: 'smooth' });
}));

// Decisiones: se guardan en este navegador y, si la página tiene base de datos y quien mira es el dueño, también ahí.
const ALTS = JSON.parse(document.getElementById('alts').textContent);
const estadoDb = document.getElementById('estado-db');
const forms = [...document.querySelectorAll('.sel')];
const clave = (id) => 'yala-web-renovacion-' + id;
const leerLocal = (id) => { try { return JSON.parse(localStorage.getItem(clave(id))); } catch { return null; } };
const guardarLocal = (id, d) => { try { localStorage.setItem(clave(id), JSON.stringify(d)); } catch { /* sin almacenamiento: vive en esta visita */ } };

function rotulo(id, v) {
  if (!v) return 'Sin elegir';
  if (v === 'hoy') return 'Dejar como hoy';
  if (v === 'despues') return 'Después';
  return ALTS[id] && ALTS[id][v] ? v + ' · ' + ALTS[id][v] : 'Sin elegir';
}
function pintar(form, d) {
  const id = form.dataset.id;
  const v = d && typeof d.eleccion === 'string' ? d.eleccion : '';
  form.querySelectorAll('input[type=radio]').forEach((r) => { r.checked = r.value === v; });
  if (d && typeof d.nota === 'string' && document.activeElement !== form.nota) form.nota.value = d.nota;
  document.querySelector('[data-res="' + id + '"]').textContent = rotulo(id, v);
}
function leer(form) {
  const marcado = form.querySelector('input[type=radio]:checked');
  return { eleccion: marcado ? marcado.value : '', nota: form.nota.value.slice(0, 2000), cuando: new Date().toISOString() };
}
forms.forEach((f) => pintar(f, leerLocal(f.dataset.id)));

let db = null;
let soloLectura = false;
const cola = {};
function guardar(form) {
  const id = form.dataset.id;
  const d = leer(form);
  const est = form.querySelector('span.est');
  guardarLocal(id, d);
  document.querySelector('[data-res="' + id + '"]').textContent = rotulo(id, d.eleccion);
  if (!db || soloLectura) { est.textContent = 'Guardado en este navegador.'; return; }
  est.textContent = 'Guardando…';
  cola[id] = (cola[id] || Promise.resolve()).then(() => db.doc('decisiones/' + id).set(d)).then(
    () => { est.textContent = 'Guardado.'; },
    (err) => {
      if (err && err.code === 'invalid_argument') { soloLectura = true; est.textContent = 'Solo Jürgen puede guardar la decisión. La tuya queda en este navegador.'; }
      else est.textContent = 'No se pudo guardar ahora. Queda en este navegador; vuelve a tocar para reintentar.';
    });
}
forms.forEach((f) => {
  f.addEventListener('submit', (ev) => ev.preventDefault());
  f.addEventListener('change', () => guardar(f));
});

(async () => {
  try { db = window.claude && window.claude.use ? await window.claude.use('db') : null; } catch { db = null; }
  if (!db) return;
  estadoDb.textContent = 'Buscando las decisiones guardadas…';
  const aviso = setTimeout(() => { estadoDb.textContent = 'Todavía no llegan las decisiones guardadas. Lo que ves puede ser solo lo de este navegador.'; }, 10000);
  db.collection('decisiones').onSnapshot((snap) => {
    snap.docs.forEach((doc) => {
      const form = forms.find((f) => f.dataset.id === doc.id);
      if (form && !doc.metadata.hasPendingWrites) { const d = doc.data(); pintar(form, d); guardarLocal(doc.id, d); }
    });
    if (!snap.metadata.fromCache) { clearTimeout(aviso); estadoDb.textContent = 'Las decisiones se guardan en esta página. Solo Jürgen puede cambiarlas.'; }
  }, () => { clearTimeout(aviso); estadoDb.textContent = 'Las decisiones guardadas no se pueden leer ahora. Tu elección queda en este navegador.'; });
})();
