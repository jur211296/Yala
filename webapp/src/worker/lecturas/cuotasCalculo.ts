/**
 * Los números de las cuotas, como los calcula la app: las compras con tarjeta y los préstamos del banco. Las ventas, que
 * reparten igual, están en `ventasCuotas.ts`. Aquí no se lee nada: todo entra por parámetro (`cuotas.ts` lo trae).
 *
 * Port de `CuotasCalculo`, `CompraEnCuotasLogic`, `CuotasTarjetaLogic`, `PrestamoBancoLogic` y `PrestamoTerminarLogic`
 * (`Yala/App/Logic/Cuotas24` y `Yala/App/Logic`), con los casos de sus tests en `test/cuotas.test.ts`. Falta a propósito lo
 * que solo hace falta para crear o editar: la primera cuota según el corte, la gracia y lo que se guarda.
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
}

/** Las condiciones guardadas en un gasto, o `null` si no es una compra en cuotas válida. */
export function terminos(importe: number | null, cuotas: number | null, tea: number | null, primerPago: Day | null): Terminos | null {
  if (importe === null || importe >= 0 || cuotas === null || !cuotasValidas(cuotas) || !primerPago) return null;
  return { monto: -importe, cuotas, tea: Math.max(0, tea ?? 0), primerPago };
}

export type EstadoCompra =
  | { tipo: "por_empezar"; fecha: Day }
  /** La cuota del pago de este mes, o la siguiente si ese ya pasó. `quedan`: lo que falta después de ella. */
  | { tipo: "en_curso"; numero: number; fecha: Day; cuota: number; quedan: number }
  | { tipo: "terminada" };

/** La cuota que entra en el pago de la tarjeta de ese mes, o `null`. */
export function numeroDeCuota(t: { primerPago: Day; cuotas: number }, pago: Day): number | null {
  const k = meses(t.primerPago, pago) + 1;
  return k >= 1 && k <= t.cuotas ? k : null;
}

/** Cuántas cuotas se facturan hasta el pago de ese mes, incluido. */
export function cuotasFacturadas(t: Terminos, pago: Day): number {
  return Math.min(Math.max(meses(t.primerPago, pago) + 1, 0), t.cuotas);
}

export function estadoDeCompra(t: Terminos, hoy: Day): EstadoCompra {
  for (const fila of plan(t.monto, t.tea, t.cuotas)?.filas ?? []) {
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

/** Lo que falta pagar sin contar la cuota de ese mes ni las anteriores. */
export function faltaDespues(t: Terminos, pago: Day): number {
  const filas = plan(t.monto, t.tea, t.cuotas)?.filas ?? [];
  return sumar(filas.slice(cuotasFacturadas(t, pago)).map((f) => f.cuota));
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
  /** El día de la última cuota. */
  termina: Day;
  calendario: { numero: number; fecha: Day; cuota: number; estado: "pagada" | "este_mes" | "por_venir" }[];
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
    termina: fechaDeCuota(t.cuotas, t.primerPago),
    calendario: p.filas.map((f) => {
      const fecha = fechaDeCuota(f.numero, t.primerPago);
      return { numero: f.numero, fecha, cuota: f.cuota, estado: f.numero === deEsteMes ? "este_mes" : fecha < hoy ? "pagada" : "por_venir" };
    }),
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

const diaValido = (d: number | null): number | null => (d !== null && Number.isInteger(d) && d >= 1 && d <= 28 ? d : null);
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
