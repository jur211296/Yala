// Lo que hace cada toque.
let reloj;
const di = t => { E.aviso = t; clearTimeout(reloj); reloj = setTimeout(() => { E.aviso = ''; document.querySelector('#tel .aviso')?.classList.remove('si'); }, 2600); };
const yape = id => E.yapes.find(y => y.id === id);
const ACC = {
  nada: t => di(t),
  espera() { E.espera = !E.espera; },
  miparte() { E.hoja = 'miparte'; }, personas() { E.hoja = 'personas'; },
  guardar() { E.gasto = true; E.vista = 'registros'; E.hoja = null; di('Gasto guardado: S/ 100.00 en la Visa'); },
  ve(k) { E.vista = k; E.hoja = null; },
  cerrar() { E.hoja = {yape: E.gasto && yape(E.cual)?.est === 'dentro' ? 'detalle' : null, elegir: 'detalle', borragasto: 'detalle', nomas: 'detalle'}[E.hoja] ?? null; },
  bandeja() { E.banner = ''; E.hoja = 'bandeja'; E.vista = E.vista === 'form' ? 'registros' : E.vista; },
  detalle() { E.hoja = 'detalle'; }, elegir() { E.hoja = 'elegir'; }, nomas() { E.hoja = 'nomas'; }, borragasto() { E.hoja = 'borragasto'; },
  yape(id) { E.cual = id; E.hoja = 'yape'; },
  llega() { const y = E.yapes.find(v => v.est === 'no'); if (!E.gasto) return di('Primero guarda el gasto'); if (!y) return di('Ya llegaron los tres'); y.est = 'bandeja'; if (E.prop === 'E' && E.pila.at(-1) !== 'bandeja') { E.pila = []; E.nuevo = null; E.hoja = null; } E.banner = y.q; E.hoja = E.hoja === 'bandeja' ? 'bandeja' : null; if (E.hoja) E.banner = ''; clearTimeout(E.tb); const e = E; e.tb = setTimeout(() => { e.banner = ''; if (E === e) document.querySelector('#tel .banner')?.remove(); }, 6000); },
  une(id) { const y = yape(id); y.est = 'dentro'; E.hoja = E.hoja === 'bandeja' && enBandeja().length ? 'bandeja' : 'detalle'; di(`${y.q}: ${plano(y.m)} devueltos. ${G.nombre} cuenta ${plano(cuenta())}`); },
  unetodos() { enBandeja().forEach(y => { y.est = 'dentro'; }); E.hoja = 'detalle'; di(`${G.nombre} cuenta ${plano(cuenta())}`); },
  mano(id) { yape(id).est = 'dentro'; E.hoja = 'detalle'; di('Devolución añadida'); },
  suelta(id) { const y = yape(id), era = y.est; y.est = 'suelto'; E.hoja = era === 'bandeja' ? (enBandeja().length ? 'bandeja' : null) : E.gasto ? 'detalle' : null; di(`${y.q} quedó como ingreso, como hoy`); },
  cierra() { E.cerrado = true; E.hoja = 'detalle'; },
  borrayape(id) { const y = yape(id), d = y.est === 'dentro'; y.est = 'no'; E.cerrado = d ? false : E.cerrado; E.hoja = d && E.gasto ? 'detalle' : null; di(`Salieron ${plano(y.m)} de Cuenta sueldo`); },
  mata(q) { E.yapes.forEach(y => { if (y.est === 'dentro') y.est = q === 'todo' ? 'no' : 'suelto'; }); E.gasto = null; E.cerrado = false; E.hoja = null; E.vista = 'registros'; di(q === 'todo' ? 'Se eliminaron el gasto y sus devoluciones' : 'Se eliminó el gasto'); },
};
const haz = s => { if (E.prop === 'E') E.aviso = ''; const i = s.indexOf(':'), a = i < 0 ? s : s.slice(0, i); (E.prop === 'E' && ACC_E[a] || ACC[a])(i < 0 ? undefined : s.slice(i + 1)); const en = document.activeElement?.closest?.('#tel'); pinta(); if (en) document.querySelector(`#tel [data-a="${CSS.escape(s)}"]:not([inert] *)`)?.focus({preventScroll: true}); };
document.getElementById('tel').addEventListener('click', e => { const b = e.target.closest('[data-a]'); if (b) haz(b.dataset.a); });
document.addEventListener('keydown', e => { if (e.key !== 'Escape') return; if (E.hoja) haz('cerrar'); else if (document.body.classList.contains('plena')) document.getElementById('salir').click(); });
