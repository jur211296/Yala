/**
 * Los números de las cuotas, como los calcula la app: las compras con tarjeta y los préstamos del banco. Las ventas, que
 * reparten igual, están en `ventasCuotas.ts`. Aquí no se lee nada: todo entra por parámetro (`cuotas.ts` lo trae).
 *
 * Port de `CuotasCalculo`, `CompraEnCuotasLogic`, `CuotasTarjetaLogic`, `PrestamoBancoLogic` y `PrestamoTerminarLogic`
 * (`Yala/App/Logic/Cuotas24` y `Yala/App/Logic`), con los casos de sus tests en `test/cuotas.test.ts`. Falta a propósito lo
 * que solo hace falta para crear o editar: la primera cuota según el corte, la gracia y lo que se guarda.
 *
 * Adelantar cuotas (YAL-598 en el iPhone, YAL-606 aquí): adelantar N cuotas paga las ÚLTIMAS N que faltan, como un
 * prepago con reducción del plazo. Las que quedan conservan su fecha y su monto y el plan termina N meses antes; lo
 * adelantado se paga en capital (su interés se ahorra) y la tarjeta lo cuenta como facturado desde que se adelanta.
 * `installment_prepaid_count` guarda cuántas van adelantadas, acumulado.
 *
 * Todo se suma en céntimos enteros: el interés de cada mes se redondea y la última cuota absorbe lo que sobra. Las fechas
 * son días (`YYYY-MM-DD`) en la zona de la persona, así que una cuota del día 1 es de ese mes y de ningún otro.
 */
import { addMonths, monthEnd, monthStart, type Day } from "../../../../shared-core/src/logic/dates";

// ─── El calendario de unas cuotas (`CuotasCalculo`) ────────────────────────────────────────────────────────────

/** Las cuotas que se pueden elegir en la app: un hipotecario a 30 años son 360. */
export const MAX_CUOTAS = 360;
const cuotasValidas = (n: number) => Number.isInteger(n) && n >= 1 && n <= MAX_CUOTAS;

export interface Fila {
  /** 1…n. */
  numero: number;
  interes: number;
  capital: number;
  /** Capital más interés de este mes. */
  cuota: number;
  /** Lo que queda de capital después de pagarla. */
  saldo: number;
}

export interface Plan {
  /** La cuota de cada mes; la última puede ser otra. */
  cuota: number;
  filas: Fila[];
  interes: number;
  total: number;
}

/** Redondeo de colegio (0,5 se aleja del cero), como Swift: `Math.round` a secas sube los negativos hacia el cero. */
const redondear = (v: number) => (Number.isFinite(v) ? Math.sign(v) * Math.round(Math.abs(v)) : 0);
export const centimos = (v: number) => redondear(v * 100);
export const sumar = (vs: readonly number[]) => vs.reduce((s, v) => s + centimos(v), 0) / 100;

/** La TEM de una TEA en fracción. */
export function tasaMensual(tea: number): number {
  return tea > 0 && Number.isFinite(tea) ? Math.pow(1 + tea, 1 / 12) - 1 : 0;
}

/** Método francés; sin intereses, partes iguales. `null` si los datos no sirven. */
export function plan(monto: number, tea: number, cuotas: number): Plan | null {
  if (!Number.isFinite(monto) || monto <= 0 || !cuotasValidas(cuotas)) return null;
  const principal = centimos(monto);
  if (principal <= 0) return null;
  const i = tasaMensual(tea);
  const base = redondear(i > 0 ? (principal * i) / (1 - Math.pow(1 + i, -cuotas)) : principal / cuotas);
  const filas: Fila[] = [];
  let saldo = principal;
  for (let k = 1; k <= cuotas; k++) {
    const interes = i > 0 ? redondear(saldo * i) : 0;
    const capital = k === cuotas ? saldo : Math.min(saldo, Math.max(0, base - interes));
    saldo -= capital;
    filas.push({ numero: k, interes: interes / 100, capital: capital / 100, cuota: (capital + interes) / 100, saldo: saldo / 100 });
  }
  return { cuota: base / 100, filas, interes: sumar(filas.map((f) => f.interes)), total: sumar(filas.map((f) => f.cuota)) };
}

/**
 * La TCEA de pagar `cuota` cada mes: por bisección sobre la tasa mensual. 0 si la cuota no pasa de lo prestado; `null` si
 * ninguna tasa razonable la explica.
 */
export function tcea(monto: number, cuota: number, cuotas: number): number | null {
  if (!Number.isFinite(monto) || !Number.isFinite(cuota) || monto <= 0 || cuota <= 0 || !cuotasValidas(cuotas)) return null;
  if (cuota * cuotas <= monto + 0.005) return 0;
  const valorPresente = (r: number) => (cuota * (1 - Math.pow(1 + r, -cuotas))) / r;
  let lo = 1e-9;
  let hi = 1;
  if (valorPresente(hi) >= monto) return null;
  for (let n = 0; n < 80; n++) {
    const mid = (lo + hi) / 2;
    if (valorPresente(mid) > monto) lo = mid;
    else hi = mid;
  }
  return Math.pow(1 + (lo + hi) / 2, 12) - 1;
}

/** Lo que dice la cuota del banco sobre la tasa de una compra (`InteresCuotasLogic.DesdeCuota`). */
export type DesdeCuota = { tipo: "sin_intereses" | "no_alcanza" | "muy_alta" | "faltan_datos" } | { tipo: "tea"; tea: number };

/**
 * La TEA de una compra a partir de la cuota que cobra el banco, con el interés incluido. Partes iguales con un céntimo de redondeo
 * es «sin intereses»; una cuota que no llega a pagar la compra no la explica ninguna tasa.
 */
export function teaDesdeCuota(monto: number, cuota: number, cuotas: number): DesdeCuota {
  if (!Number.isFinite(monto) || !Number.isFinite(cuota) || monto <= 0 || cuota <= 0 || !cuotasValidas(cuotas)) return { tipo: "faltan_datos" };
  const sinInteres = plan(monto, 0, cuotas);
  if (sinInteres && Math.abs(centimos(cuota) - centimos(sinInteres.cuota)) <= 1) return { tipo: "sin_intereses" };
  if (centimos(cuota) * cuotas <= centimos(monto)) return { tipo: "no_alcanza" };
  const tea = tcea(monto, cuota, cuotas);
  return tea !== null && tea > 0 && Number.isFinite(tea) ? { tipo: "tea", tea } : { tipo: "muy_alta" };
}

/** Meses de calendario de un mes a otro; puede ser negativo. */
export function meses(desde: Day, hasta: Day): number {
  const n = (d: Day) => Number(d.slice(0, 4)) * 12 + Number(d.slice(5, 7));
  return n(hasta) - n(desde);
}

/** El día de la cuota `numero`: el de la primera, meses después, recortado en un mes corto. */
export function fechaDeCuota(numero: number, primera: Day): Day {
  const mes = addMonths(primera, numero - 1);
  const dia = `${mes.slice(0, 7)}${primera.slice(7)}`;
  const fin = monthEnd(mes);
  return dia < fin ? dia : fin;
}

// ─── Una compra en cuotas con tarjeta (`CompraEnCuotasLogic`) ──────────────────────────────────────────────────

export interface Terminos {
  /** Lo que costó, en positivo. */
  monto: number;
  cuotas: number;
  /** En fracción. 0: sin intereses. */
  tea: number;
  /** El día de pago de la tarjeta en que se paga la primera. */
  primerPago: Day;
  /**
   * Cuántas de las ÚLTIMAS cuotas se adelantaron (0…cuotas). Sin dar, ninguna. Editar el plazo puede dejar guardado un
   * número mayor que las cuotas: `terminos` lo acota.
   */
  adelantadas?: number;
}

/** Las condiciones guardadas en un gasto, o `null` si no es una compra en cuotas válida. */
export function terminos(importe: number | null, cuotas: number | null, tea: number | null, primerPago: Day | null, adelantadas?: number | null): Terminos | null {
  if (importe === null || importe >= 0 || cuotas === null || !cuotasValidas(cuotas) || !primerPago) return null;
  const n = adelantadas !== null && adelantadas !== undefined && Number.isFinite(adelantadas) ? Math.trunc(adelantadas) : 0;
  const acotadas = Math.min(Math.max(0, n), cuotas);
  // Sin adelanto no se pone: las condiciones de siempre siguen siendo las mismas (el conciliador las compara enteras).
  return { monto: -importe, cuotas, tea: Math.max(0, tea ?? 0), primerPago, ...(acotadas > 0 ? { adelantadas: acotadas } : {}) };
}

/** Cuántas van adelantadas, acotado a 0…cuotas. */
export const adelantadasDe = (t: { cuotas: number; adelantadas?: number }): number => Math.min(Math.max(0, t.adelantadas ?? 0), t.cuotas);

/** La última cuota que se paga en su mes: las adelantadas ya no caen en el suyo. */
export const ultimaCuota = (t: { cuotas: number; adelantadas?: number }): number => t.cuotas - adelantadasDe(t);

/** Si la cuota `numero` se adelantó. */
export const esAdelantada = (t: { cuotas: number; adelantadas?: number }, numero: number): boolean => numero > ultimaCuota(t) && numero <= t.cuotas;

export type EstadoCompra =
  | { tipo: "por_empezar"; fecha: Day }
  /** La cuota del pago de este mes, o la siguiente si ese ya pasó. `quedan`: lo que falta después de ella. */
  | { tipo: "en_curso"; numero: number; fecha: Day; cuota: number; quedan: number }
  | { tipo: "terminada" };

/** La cuota que entra en el pago de la tarjeta de ese mes, o `null`. Una cuota adelantada ya no cae en su mes. */
export function numeroDeCuota(t: { primerPago: Day; cuotas: number; adelantadas?: number }, pago: Day): number | null {
  const k = meses(t.primerPago, pago) + 1;
  return k >= 1 && k <= ultimaCuota(t) ? k : null;
}

/** Cuántas cuotas de las que se pagan en su mes se facturan hasta el pago de ese mes, incluido. */
function normalesFacturadas(t: Terminos, pago: Day): number {
  return Math.min(Math.max(meses(t.primerPago, pago) + 1, 0), ultimaCuota(t));
}

/** Cuántas cuotas se facturan hasta el pago de ese mes, incluido. Las adelantadas cuentan siempre. */
export function cuotasFacturadas(t: Terminos, pago: Day): number {
  return normalesFacturadas(t, pago) + adelantadasDe(t);
}

/** Las filas del plan que se pagan en su mes (sin las adelantadas). */
const filasNormales = (t: Terminos) => (plan(t.monto, t.tea, t.cuotas)?.filas ?? []).slice(0, ultimaCuota(t));

export function estadoDeCompra(t: Terminos, hoy: Day): EstadoCompra {
  for (const fila of filasNormales(t)) {
    const fecha = fechaDeCuota(fila.numero, t.primerPago);
    const esteMes = monthStart(fecha) === monthStart(hoy);
    if (fecha < hoy && !esteMes) continue;
    if (fila.numero === 1 && !esteMes) return { tipo: "por_empezar", fecha };
    return { tipo: "en_curso", numero: fila.numero, fecha, cuota: fila.cuota, quedan: faltaDespues(t, fecha) };
  }
  return { tipo: "terminada" };
}

/** Lo que la compra suma al pago de la tarjeta de ese mes. */
export function cuotaEnPago(t: Terminos, pago: Day): number {
  const k = numeroDeCuota(t, pago);
  return k === null ? 0 : (plan(t.monto, t.tea, t.cuotas)?.filas[k - 1]?.cuota ?? 0);
}

/** Lo que falta pagar sin contar la cuota de ese mes ni las anteriores ni las adelantadas. */
export function faltaDespues(t: Terminos, pago: Day): number {
  return sumar(filasNormales(t).slice(normalesFacturadas(t, pago)).map((f) => f.cuota));
}

/**
 * El capital de las cuotas facturadas hasta ese pago: lo que la tarjeta ya cobra de esta compra. Lleva el de las
 * adelantadas, que se facturan al adelantarlas (`CompraEnCuotasLogic.capitalFacturado`).
 */
export function capitalFacturado(t: Terminos, pago: Day): number {
  const n = normalesFacturadas(t, pago);
  const p = plan(t.monto, t.tea, t.cuotas);
  if (!p || n + adelantadasDe(t) === 0) return 0;
  if (n + adelantadasDe(t) === t.cuotas) return t.monto;
  return (p.filas.slice(0, n).reduce((s, f) => s + centimos(f.capital), 0) + centimosAdelantados(t, p)) / 100;
}

// ─── Adelantar cuotas (`CompraEnCuotasLogic`, YAL-598) ─────────────────────────────────────────────────────────

function centimosAdelantados(t: Terminos, p: Plan): number {
  const n = adelantadasDe(t);
  return n === 0 ? 0 : p.filas.slice(t.cuotas - n).reduce((s, f) => s + centimos(f.capital), 0);
}

/**
 * Cuántas cuotas quedan por adelantar con `referencia` (el pago abierto de la tarjeta, o hoy): las que se pagan en su
 * mes y vienen después de ese pago. La del pago abierto ya está facturada o por facturarse y no se adelanta.
 */
export function pendientes(t: Terminos, referencia: Day): number {
  return Math.max(0, ultimaCuota(t) - normalesFacturadas(t, referencia));
}

/** El capital de las cuotas ya adelantadas: lo que se pagó por adelantado. */
export function montoAdelantado(t: Terminos): number {
  const p = plan(t.monto, t.tea, t.cuotas);
  if (!p || adelantadasDe(t) === 0) return 0;
  if (adelantadasDe(t) === t.cuotas) return t.monto;
  return centimosAdelantados(t, p) / 100;
}

/** Lo que pasaría al adelantar `cuotas` más. */
export interface Adelanto {
  cuotas: number;
  /** El capital de esas cuotas: lo que se paga ahora. */
  pagas_ahora: number;
  interes_ahorrado: number;
  /** Las que quedarían por pagar en su mes después de la referencia. */
  quedan: number;
  /** El día de la nueva última cuota; `null` si no quedaría ninguna por pagar. */
  nueva_ultima: Day | null;
}

/** La simulación de adelantar `n` cuotas con `referencia`, o `null` si `n` no está en `1…pendientes`. */
export function adelanto(t: Terminos, n: number, referencia: Day): Adelanto | null {
  const quedanAntes = pendientes(t, referencia);
  const p = plan(t.monto, t.tea, t.cuotas);
  if (!Number.isInteger(n) || n < 1 || n > quedanAntes || !p) return null;
  const filas = p.filas.slice(ultimaCuota(t) - n, ultimaCuota(t));
  const ultima = ultimaCuota(t) - n;
  return {
    cuotas: n,
    pagas_ahora: filas.reduce((s, f) => s + centimos(f.capital), 0) / 100,
    interes_ahorrado: filas.reduce((s, f) => s + centimos(f.interes), 0) / 100,
    quedan: quedanAntes - n,
    nueva_ultima: ultima > 0 ? fechaDeCuota(ultima, t.primerPago) : null,
  };
}

// ─── Las compras por tarjeta (`CuotasTarjetaLogic`) ────────────────────────────────────────────────────────────

/**
 * El pago abierto de una tarjeta: el de su último corte (`CreditCardStatementLogic.cycle`). Con corte el 20 y pago el 5, el
 * 22 de diciembre la tarjeta ya cobra la cuota de enero. `null` sin día de corte y de pago válidos.
 */
export function pagoAbierto(corte: number | null, pago: number | null, hoy: Day): Day | null {
  const valido = (d: number | null): d is number => d !== null && Number.isInteger(d) && d >= 1 && d <= 28;
  if (!valido(corte) || !valido(pago)) return null;
  const mesDelCorte = Number(hoy.slice(8)) >= corte ? hoy : addMonths(hoy, -1);
  const mes = pago > corte ? mesDelCorte : addMonths(mesDelCorte, 1);
  return `${mes.slice(0, 7)}-${String(pago).padStart(2, "0")}`;
}

export interface CompraLeida {
  id: string;
  titulo: string | null;
  tarjetaId: string;
  tarjeta: string;
  divisa: string;
  /** Cuándo se compró. `orden`: el instante, para ordenar dos del mismo día. */
  fecha: Day;
  orden: string;
  terminos: Terminos;
  /** `null`: la tarjeta no tiene día de corte y cuenta el mes de hoy. */
  pagoAbierto: Day | null;
  /** Una parte del saldo inicial de la tarjeta en cuotas: se edita y se devuelve desde el iPhone. */
  parte?: boolean;
}

export interface Compra {
  id: string;
  titulo: string | null;
  tarjeta: string;
  divisa: string;
  fecha: Day;
  monto: number;
  cuotas: number;
  tea: number;
  estado: EstadoCompra;
  /** La cuota de cada mes, el interés de todas y lo que se paga en total. */
  cuota: number;
  interes: number;
  total: number;
  /** El día de la última cuota que se paga en su mes (con cuotas adelantadas, el plan termina antes). */
  termina: Day;
  calendario: { numero: number; fecha: Day; cuota: number; estado: "pagada" | "este_mes" | "por_venir" | "adelantada" }[];
  /** Cuántas de las últimas se adelantaron y su capital. */
  adelantadas: number;
  monto_adelantado: number;
  /**
   * Lo que se puede adelantar hoy, una opción por número de cuotas (1…pendientes), con lo que costaría. Vacío si no
   * queda ninguna o si la compra no se cambia desde aquí (una parte del saldo inicial).
   */
  adelanto: Adelanto[];
  /** Para editarla desde la web: su tarjeta, el pago de la primera cuota y si se puede (una parte del saldo inicial, no). */
  tarjeta_id: string;
  primer_pago: Day;
  editable: boolean;
}

export interface Compras {
  /** Cuántas siguen en curso. */
  cuantas: number;
  este_mes: { divisa: string; importe: number }[];
  grupos: { id: string; tarjeta: string; divisa: string; este_mes: number; por_venir: number; compras: Compra[] }[];
  terminadas: Compra[];
}

function compra(c: CompraLeida, hoy: Day): Compra {
  const { terminos: t } = c;
  const p = plan(t.monto, t.tea, t.cuotas)!;
  // El detalle cuenta con el mes de hoy; la lista, con el pago abierto de la tarjeta. Así lo hace la app.
  const deEsteMes = numeroDeCuota(t, hoy);
  return {
    id: c.id,
    titulo: c.titulo,
    tarjeta: c.tarjeta,
    divisa: c.divisa,
    fecha: c.fecha,
    monto: t.monto,
    cuotas: t.cuotas,
    tea: t.tea,
    estado: estadoDeCompra(t, c.pagoAbierto ?? hoy),
    cuota: p.cuota,
    interes: p.interes,
    total: p.total,
    // Con cuotas adelantadas el plan termina en la última que se paga en su mes (`CuotasTarjetaLogic`).
    termina: fechaDeCuota(Math.max(1, ultimaCuota(t)), t.primerPago),
    calendario: p.filas.map((f) => {
      const fecha = fechaDeCuota(f.numero, t.primerPago);
      return {
        numero: f.numero,
        fecha,
        cuota: f.cuota,
        estado: esAdelantada(t, f.numero) ? "adelantada" : f.numero === deEsteMes ? "este_mes" : fecha < hoy ? "pagada" : "por_venir",
      };
    }),
    adelantadas: adelantadasDe(t),
    monto_adelantado: montoAdelantado(t),
    // Se cuenta desde el pago abierto de la tarjeta, como el iPhone (`CompraEnCuotasService.referenciaDeAdelanto`).
    adelanto: c.parte
      ? []
      : Array.from({ length: pendientes(t, c.pagoAbierto ?? hoy) }, (_, i) => adelanto(t, i + 1, c.pagoAbierto ?? hoy)).filter((a) => a !== null),
    tarjeta_id: c.tarjetaId,
    primer_pago: t.primerPago,
    editable: !c.parte,
  };
}

export function resumenDeCompras(leidas: readonly CompraLeida[], hoy: Day): Compras {
  const recientes = leidas
    .filter((c) => plan(c.terminos.monto, c.terminos.tea, c.terminos.cuotas))
    .sort((a, b) => b.orden.localeCompare(a.orden) || a.id.localeCompare(b.id))
    .map((c) => ({ leida: c, compra: compra(c, hoy) }));
  const vivas = new Map<string, typeof recientes>();
  for (const c of recientes) {
    if (c.compra.estado.tipo !== "terminada") vivas.set(c.leida.tarjetaId, [...(vivas.get(c.leida.tarjetaId) ?? []), c]);
  }
  const grupos = [...vivas].map(([id, filas]) => {
    const pagoDe = (c: CompraLeida) => c.pagoAbierto ?? hoy;
    return {
      id,
      tarjeta: filas[0]!.leida.tarjeta,
      divisa: filas[0]!.leida.divisa,
      este_mes: sumar(filas.map(({ leida }) => cuotaEnPago(leida.terminos, pagoDe(leida)))),
      por_venir: sumar(filas.map(({ leida }) => faltaDespues(leida.terminos, pagoDe(leida)))),
      compras: filas.map((f) => f.compra),
    };
  });
  grupos.sort((a, b) => a.tarjeta.toLowerCase().localeCompare(b.tarjeta.toLowerCase()) || a.id.localeCompare(b.id));
  return {
    cuantas: grupos.reduce((n, g) => n + g.compras.length, 0),
    este_mes: [...new Set(grupos.map((g) => g.divisa))].sort().map((divisa) => ({ divisa, importe: sumar(grupos.filter((g) => g.divisa === divisa).map((g) => g.este_mes)) })),
    grupos,
    terminadas: recientes.filter((c) => c.compra.estado.tipo === "terminada").map((c) => c.compra),
  };
}

// ─── Un préstamo del banco (`PrestamoBancoLogic`) ──────────────────────────────────────────────────────────────

export interface DatosPrestamo {
  monto: number;
  tea: number;
  cuotas: number;
  primerVencimiento: Day;
  /** La que se paga. Si no es la calculada, es la del banco, con seguros o comisiones dentro. */
  cuotaPagada: number;
}

export function datosDePrestamo(monto: number | null, tea: number | null, cuotas: number | null, primerVencimiento: Day | null, importe: number): DatosPrestamo | null {
  if (monto === null || monto <= 0 || cuotas === null || !cuotasValidas(cuotas) || !primerVencimiento) return null;
  return { monto, tea: Math.max(0, tea ?? 0), cuotas, primerVencimiento, cuotaPagada: Math.abs(importe) };
}

/** Lo que el banco cobra cada mes sobre la cuota calculada; 0 si es la misma. */
export function otrosCargos(d: DatosPrestamo): number {
  const calculada = plan(d.monto, d.tea, d.cuotas)?.cuota;
  if (calculada === undefined || Math.abs(calculada - d.cuotaPagada) < 0.005) return 0;
  return (centimos(d.cuotaPagada) - centimos(calculada)) / 100;
}

/** Las que vencen antes de la próxima fecha del pago. Solo mira la fecha: uno en pausa no es uno terminado. */
export function cuotasPagadas(d: DatosPrestamo, proxima: Day): number {
  return Math.min(Math.max(meses(d.primerVencimiento, proxima), 0), d.cuotas);
}

export interface AvancePrestamo {
  pagadas: number;
  /** La que toca, o `null` si ya no queda ninguna. */
  actual: number | null;
  /** El capital que aún se debe. */
  debes: number;
  interes_total: number;
  interes_que_falta: number;
}

export function avanceDePrestamo(d: DatosPrestamo, proxima: Day): AvancePrestamo | null {
  const p = plan(d.monto, d.tea, d.cuotas);
  if (!p) return null;
  const pagadas = cuotasPagadas(d, proxima);
  return {
    pagadas,
    actual: pagadas < d.cuotas ? pagadas + 1 : null,
    debes: pagadas === 0 ? d.monto : p.filas[pagadas - 1]!.saldo,
    interes_total: p.interes,
    interes_que_falta: sumar(p.filas.slice(pagadas).map((f) => f.interes)),
  };
}

export interface CuotaDePrestamo {
  numero: number;
  fecha: Day;
  /** Lo que se paga ese mes, con los otros cargos del banco. */
  pago: number;
  capital: number;
  interes: number;
}

export function calendarioDePrestamo(d: DatosPrestamo): CuotaDePrestamo[] {
  const otros = otrosCargos(d);
  return (plan(d.monto, d.tea, d.cuotas)?.filas ?? []).map((f) => ({
    numero: f.numero,
    fecha: fechaDeCuota(f.numero, d.primerVencimiento),
    pago: sumar([f.cuota, otros]),
    capital: f.capital,
    interes: f.interes,
  }));
}

/** Las filas que se ven sin abrir todas: las dos últimas pagadas, la que toca y la siguiente (`PrestamoTerminarLogic`). */
export function ventana(total: number, pagadas: number, cuantas = 4): [desde: number, hasta: number] {
  const n = Math.min(cuantas, total);
  const desde = Math.min(Math.max(0, pagadas - 2), total - n);
  return [desde, desde + n];
}

export interface Prestamo extends AvancePrestamo {
  id: string;
  nombre: string;
  divisa: string;
  monto: number;
  cuotas: number;
  tea: number;
  /** Lo que se paga cada mes. */
  cuota: number;
  otros_cargos: number;
  /** Solo si el banco cobra otra cuota que la calculada. */
  tcea: number | null;
  cuenta: string | null;
  estado: "activo" | "pausado" | "terminado";
  /** La próxima que toca de verdad: se salta lo pagado y lo saltado. `null` si terminó. */
  proxima: { numero: number; fecha: Day } | null;
  /** Lo pagado en cuotas. */
  pagado: number;
  termina: Day;
  /** Cuándo se terminó, si se terminó. */
  terminado: Day | null;
  calendario: CuotaDePrestamo[];
  /** Para editarlo y terminarlo. `guardada`: la próxima fecha tal como está guardada; con ella se sabe si algo cambió. */
  cuenta_id: string | null;
  subcategoria: string | null;
  primera: Day;
  dia_de_pago: number;
  guardada: Day;
}

// ─── Lo que se pregunta de un préstamo, y terminarlo (`PrestamoBancoLogic`, `PrestamoTerminarLogic`) ────────────

/** La TEA más alta que se acepta, 1000 %: una cifra mayor es un error al escribir. */
export const TEA_MAX_PRESTAMO = 10;

/** El día `d` en el mes de `mes`; un 31 en un mes de 30 cae el 30. */
export function conDiaDePago(d: number, mes: Day): Day {
  const fin = Number(monthEnd(mes).slice(8));
  return conDia(mes, Math.min(Math.max(d, 1), fin));
}

/** Las cuotas que vencieron antes de hoy: lo que se propone en «Ya llevo pagadas». Como mucho n − 1. */
export function pagadasPorFecha(primera: Day, cuotas: number, hoy: Day): number {
  let n = 0;
  while (n < cuotas - 1 && fechaDeCuota(n + 1, primera) < hoy) n += 1;
  return n;
}

/** Las que se guardan: ninguna si la primera cuota aún no pasó (ni se pregunta); si no, entre 0 y n − 1. */
export function pagadasAGuardar(pagadas: number, primera: Day, cuotas: number, hoy: Day): number {
  return primera < hoy ? Math.min(Math.max(pagadas, 0), Math.max(cuotas - 1, 0)) : 0;
}

/** Lo que decide la próxima fecha de un préstamo. */
export interface CalendarioDePago {
  pagadas: number;
  cuotas: number;
  primera: Day;
}

/**
 * La próxima fecha y si queda activo al guardar (`alGuardar`). Si el calendario no cambió, se queda como estaba: cambiarle el
 * nombre no reactiva uno terminado. Si cambió, la fecha es la de la cuota que toca y solo uno en pausa sigue en pausa.
 */
export function alGuardarPrestamo(
  actual: CalendarioDePago,
  previo: { calendario: CalendarioDePago; proxima: Day; activo: boolean; pausado: boolean } | null,
): { proxima: Day; activo: boolean } {
  const a = previo?.calendario;
  if (previo && a && a.pagadas === actual.pagadas && a.cuotas === actual.cuotas && a.primera === actual.primera) return { proxima: previo.proxima, activo: previo.activo };
  return { proxima: fechaDeCuota(actual.pagadas + 1, actual.primera), activo: !previo?.pausado };
}

export interface PlanDeTerminar {
  /** El gasto de hoy: el capital que aún se debe. */
  capital: number;
  /** El interés de las cuotas que ya no vienen. */
  ahorro: number;
  /** La fecha que seguiría a la última cuota: con ella guardada, el préstamo está terminado. */
  proxima: Day;
}

/** Lo que hace «Terminar el préstamo»; `null` si no queda nada que terminar. */
export function planDeTerminar(d: DatosPrestamo, proxima: Day): PlanDeTerminar | null {
  const a = avanceDePrestamo(d, proxima);
  if (!a || a.actual === null || centimos(a.debes) <= 0) return null;
  return { capital: a.debes, ahorro: a.interes_que_falta, proxima: fechaDeCuota(d.cuotas + 1, d.primerVencimiento) };
}

// ─── Crear y editar una compra en cuotas (`CompraEnCuotasLogic`, paridad 6/9) ──────────────────────────────────

/** Las cuotas que se eligen al crear o editar una compra: el selector de la app va de 2 a 60. */
export const CUOTAS_MIN_ALTA = 2;
export const CUOTAS_MAX_ALTA = 60;
/** Meses de gracia que se ofrecen en una compra nueva (0…3); al editar, también los que traiga lo guardado. */
export const GRACIA_MAX = 3;

/** Los días de corte y de pago de la tarjeta; `null` si no los tiene. */
export interface DiasTarjeta {
  corte: number | null;
  pago: number | null;
}

export const diaValido = (d: number | null): number | null => (d !== null && Number.isInteger(d) && d >= 1 && d <= 28 ? d : null);
const conDia = (mes: Day, d: number): Day => `${mes.slice(0, 7)}-${String(d).padStart(2, "0")}`;

/** `n` meses después (o antes) del mismo día, recortado en un mes corto: `Calendar.date(byAdding: .month)`. */
export function sumarMeses(dia: Day, n: number): Day {
  return fechaDeCuota(n + 1, dia);
}

/** El corte del mes `mes` y el pago de lo que factura (`CreditCardStatementLogic.cycle(statementMonth:)`). */
function cicloDelMes(mes: Day, corte: number, pago: number): { corte: Day; pago: Day } {
  return { corte: conDia(mes, corte), pago: conDia(pago > corte ? mes : addMonths(mes, 1), pago) };
}

/** El corte en que entra una compra: el que cierra después de ella; la del mismo día de corte entra en ese corte. */
function cicloDeLaCompra(compra: Day, corte: number, pago: number): { corte: Day; pago: Day } {
  const mes = Number(compra.slice(8)) >= corte ? monthStart(compra) : addMonths(compra, -1);
  const vigente = cicloDelMes(mes, corte, pago);
  return compra <= vigente.corte ? vigente : cicloDelMes(addMonths(mes, 1), corte, pago);
}

/**
 * La primera cuota de una compra hecha en `compra` (`primerPagoPorDefecto`): el pago del corte en que entra. Sin día de
 * corte, el primer día de pago a partir del día siguiente a la compra; sin días, el mismo día del mes siguiente.
 */
export function primerPagoPorDefecto(compra: Day, dias: DiasTarjeta): Day {
  const corte = diaValido(dias.corte);
  const pago = diaValido(dias.pago);
  if (corte !== null && pago !== null) return cicloDeLaCompra(compra, corte, pago).pago;
  if (pago !== null) return conDia(pago > Number(compra.slice(8)) ? compra : addMonths(compra, 1), pago);
  return sumarMeses(compra, 1);
}

/** La primera cuota de un gasto ya guardado que se pasa a cuotas HOY: si su corte ya cerró, desde el siguiente. */
export function primerPagoDesdeHoy(compra: Day, hoy: Day, dias: DiasTarjeta): Day {
  const desdeCompra = primerPagoPorDefecto(compra, dias);
  const desdeHoy = primerPagoPorDefecto(hoy, dias);
  return desdeHoy > desdeCompra ? desdeHoy : desdeCompra;
}

/**
 * Desde dónde cuentan los meses de gracia de unas cuotas ya guardadas: «Ya iba en cuotas en el banco» (desde la compra)
 * o «La paso ahora» (desde el corte que aún no cerró).
 */
export type BaseDeLaPrimeraCuota = "ya_iba" | "la_paso_ahora";

/**
 * La primera cuota con `gracia` meses de gracia. Una compra nueva (`guardada` sin dar) cuenta desde la compra; una ya
 * guardada, sobre su base (`CompraEnCuotasService.primeraCuota`).
 */
export function primeraCuota(compra: Day, dias: DiasTarjeta, gracia: number, guardada?: { hoy: Day; base: BaseDeLaPrimeraCuota }): Day {
  const base = !guardada || guardada.base === "ya_iba" ? primerPagoPorDefecto(compra, dias) : primerPagoDesdeHoy(compra, guardada.hoy, dias);
  return sumarMeses(base, Math.max(0, Math.trunc(gracia)));
}

/** De dónde sale la primera cuota, para decirlo debajo (`CompraEnCuotasLogic.Frase`). `pago` lleva la gracia sumada. */
export type FraseDeLaPrimera =
  | { tipo: "corte"; corte: Day; pago: Day; gracia: number }
  /** El corte de la compra ya cerró y las cuotas empiezan en el siguiente. */
  | { tipo: "corte_cerrado"; compra: Day; corteDeLaCompra: Day; corte: Day; pago: Day }
  /** «Ya iba en cuotas» y la primera ya se pagó. `corte` es `null` sin día de corte. */
  | { tipo: "ya_corre"; corte: Day | null; pago: Day }
  | { tipo: "solo_pago"; pago: Day; desdeHoy: boolean; gracia: number }
  /** La tarjeta no tiene fechas: se cuenta un mes desde `cuenta`, y se ofrece ponerlas. */
  | { tipo: "sin_fechas"; cuenta: Day; desdeHoy: boolean; pago: Day; gracia: number };

/** La frase de `primeraCuota`, con los mismos datos. */
export function fraseDeLaPrimera(compra: Day, dias: DiasTarjeta, gracia: number, guardada?: { hoy: Day; base: BaseDeLaPrimeraCuota }): FraseDeLaPrimera {
  const g = Math.max(0, Math.trunc(gracia));
  const corte = diaValido(dias.corte);
  const diaDePago = diaValido(dias.pago);
  const pago = primeraCuota(compra, dias, g, guardada);
  const desdeCompra = primerPagoPorDefecto(compra, dias);
  const base = guardada?.base === "la_paso_ahora" ? primerPagoDesdeHoy(compra, guardada.hoy, dias) : desdeCompra;
  const desdeHoy = base > desdeCompra;
  const yaSePago = guardada?.base === "ya_iba" && pago < guardada.hoy;
  if (corte !== null && diaDePago !== null) {
    const suyo = cicloDeLaCompra(compra, corte, diaDePago).corte;
    if (yaSePago) return { tipo: "ya_corre", corte: suyo, pago };
    const enQueEntra = desdeHoy ? cicloDeLaCompra(guardada!.hoy, corte, diaDePago).corte : suyo;
    if (desdeHoy && g === 0) return { tipo: "corte_cerrado", compra, corteDeLaCompra: suyo, corte: enQueEntra, pago };
    return { tipo: "corte", corte: enQueEntra, pago, gracia: g };
  }
  if (diaDePago !== null) return yaSePago ? { tipo: "ya_corre", corte: null, pago } : { tipo: "solo_pago", pago, desdeHoy, gracia: g };
  return { tipo: "sin_fechas", cuenta: base, desdeHoy, pago, gracia: g };
}

/**
 * Si pasar a cuotas hoy cambia la primera cuota: el corte de la compra ya cerró (o, sin corte, su día de pago ya pasó). Solo
 * entonces se pregunta si ya iba en cuotas. Sin día de pago no hay banco que copiar: no se pregunta.
 */
export function corteYaCerro(compra: Day, hoy: Day, dias: DiasTarjeta): boolean {
  return diaValido(dias.pago) !== null && primerPagoDesdeHoy(compra, hoy, dias) > primerPagoPorDefecto(compra, dias);
}

/** Cuántas cuotas tienen su día de pago hoy o antes (0…n). */
export function cuotasQueYaCorrieron(primerPago: Day, cuotas: number, hoy: Day): number {
  let n = 0;
  while (n < cuotas && fechaDeCuota(n + 1, primerPago) <= hoy) n += 1;
  return n;
}

/**
 * La base y los meses de gracia de unas cuotas YA GUARDADAS (`CompraEnCuotasLogic.baseGuardada`): así editar sin tocar
 * la primera cuota no la mueve.
 */
export function baseGuardada(primerPago: Day, compra: Day, hoy: Day, dias: DiasTarjeta): { base: BaseDeLaPrimeraCuota; gracia: number } {
  const desdeHoy = primerPagoDesdeHoy(compra, hoy, dias);
  const desdeCompra = primerPagoPorDefecto(compra, dias);
  const mesesDesdeHoy = meses(desdeHoy, primerPago);
  if (mesesDesdeHoy < 0) return { base: "ya_iba", gracia: Math.max(0, meses(desdeCompra, primerPago)) };
  const exacta = (base: Day): number | null => {
    const g = meses(base, primerPago);
    return g >= 0 && sumarMeses(base, g) === primerPago ? g : null;
  };
  const deCompra = exacta(desdeCompra);
  if (exacta(desdeHoy) === null && deCompra !== null) return { base: "ya_iba", gracia: deCompra };
  return { base: "la_paso_ahora", gracia: Math.max(0, mesesDesdeHoy) };
}
