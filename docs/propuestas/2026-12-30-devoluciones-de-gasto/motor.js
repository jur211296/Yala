// El cálculo de la maqueta. Todas las cifras de la página salen de aquí: ninguna está escrita a mano en las pantallas.
// Datos de muestra, los mismos de las capturas de la app.
const BASE = {
  gasto: {total: 100, mio: 15, nombre: 'Delivery en casa', sub: 'Supermercados y tiendas', cat: 'Alimentación', cuenta: 'Visa', dia: '29 dic'},
  superAntes: 180, comidaAntes: 276, limite: 400, ingresos: 4000, visaDebe: 420, sueldo: 3250,
  yapes: [{id: 'ana', q: 'Ana', m: 30, color: '#EC4899'}, {id: 'luis', q: 'Luis', m: 30, color: '#0EA5E9'}, {id: 'marta', q: 'Marta', m: 25, color: '#F59E0B'}],
};
const TC = 3.5; // el dólar de la muestra

const cent = n => Math.round(n * 100) / 100;
let E; // el estado de la maqueta
function inicia(prop, tema) {
  E = {prop, tema: tema || E?.tema || 'claro', vista: 'form', hoja: null, gasto: null, espera: 'BC'.includes(prop), cerrado: false,
    yapes: BASE.yapes.map(y => ({...y, est: 'no', mes: 'dic', usd: 0})), aviso: '', caso: null, listo: new Set(),
    pila: [], sc: {}, b: prop === 'E' ? nuevoB() : null, nuevo: null, foco: 'delivery', mes: '2026-12', vio: false, filtro: false};
}
// est de un yape: no (aún no llega) · bandeja · dentro (devolución de este gasto) · suelto (guardado como ingreso)
const dentro = () => E.yapes.filter(y => y.est === 'dentro');
const enBandeja = () => E.yapes.filter(y => y.est === 'bandeja');
const sueltos = () => E.yapes.filter(y => y.est === 'suelto');
const suma = l => cent(l.reduce((a, y) => a + y.m, 0));
const devuelto = () => suma(dentro());
const porVolver = () => cent(BASE.gasto.total - BASE.gasto.mio);
// Lo que falta recibir. En A solo existe si dijiste que lo esperas.
const falta = () => !E.gasto || E.cerrado || !E.espera ? 0 : Math.max(0, cent(porVolver() - devuelto()));
const deMas = () => E.gasto && E.espera ? Math.max(0, cent(devuelto() - porVolver())) : 0;

// Lo que ESTE gasto cuenta en su categoría: la única cifra que cambia de una opción a otra.
function cuenta() {
  if (!E.gasto) return 0;
  const resto = cent(BASE.gasto.total - devuelto());
  if ('AE'.includes(E.prop)) return resto;                    // lo que no ha vuelto
  return E.cerrado ? resto : cent(resto - falta());      // tu parte; si das algo por perdido, también lo perdido
}
function cifras() {
  const c = cuenta(), sol = l => suma(l.filter(y => y.mes === 'dic'));
  return {
    cuenta: c, super: cent(BASE.superAntes + c), comida: cent(BASE.comidaAntes + c), limite: BASE.limite,
    ingresos: cent(BASE.ingresos + sol(sueltos())),
    visa: cent(BASE.visaDebe + (E.gasto ? BASE.gasto.total : 0)),
    sueldo: cent(BASE.sueldo + sol(dentro()) + sol(sueltos())),
    enero: cent(suma([...dentro(), ...sueltos()].filter(y => y.mes === 'ene'))),
    falta: falta(), devuelto: devuelto(), deMas: deMas(),
  };
}
// Lo que saldría hoy, sin nada de esto: el gasto entero y cada yape como ingreso.
const hoySale = () => ({super: cent(BASE.superAntes + (E.gasto ? 100 : 0)), ingresos: cent(BASE.ingresos + suma([...dentro(), ...sueltos()].filter(y => y.mes === 'dic')))});

const plano = n => (n < 0 ? '-' : '') + 'S/\u00a0' + Math.abs(n).toLocaleString('en-US', {minimumFractionDigits: 2, maximumFractionDigits: 2});
const esc = s => String(s).replace(/[&<>"']/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'}[c]));
const ic = (n, c = '') => `<i class="ic ${c}" style="--m:url(${SIM[n]})" aria-hidden="true"></i>`;
