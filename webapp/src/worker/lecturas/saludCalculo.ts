/**
 * La nota de salud financiera, en puro (lote 21 de la auditoría del 16-dic-2026). Port de `FinancialScoreCalculator`
 * (`Yala/App/Logic/Calculators/FinancialScoreCalculator.swift`), `FinancialScoreAlertsLogic`, `FinancialScoreCopy` y la
 * parte por reglas de `SaludFinancieraDetalleLogica`. Los casos de `FinancialScoreCalculatorTests` y
 * `FinancialScoreFewDataAndAlertsTests` están en `test/salud-financiera.test.ts` con los mismos números.
 *
 * Aquí se cuenta en DÍAS (`YYYY-MM-DD`), como todo `periodos.ts`: el período acaba el día `hasta` a las 23:59:59 y «ahora»
 * es algún momento de `hoy`. Las equivalencias con los instantes de la app:
 * - Un ciclo de presupuesto dura `hasta − desde + 1` días, lleva `hoy − desde` días andados y está cerrado si `hasta < hoy`.
 * - El hueco del ritmo es la diferencia de días menos uno; el de «hasta hoy», `hoy − último − 1`, nunca negativo.
 *
 * Nada de aquí lee la nube: lo carga `saludFinanciera.ts`.
 */
import { addDays, addMonths, monthEnd, monthStart, weekStart, yearEnd, yearStart, type Day } from "../../../../shared-core/src/logic/dates";
import { payCycle } from "../../../../shared-core/src/logic/payCycle";
import type { TipoPeriodo } from "./periodos";

// ─── Pesos y constantes (las de la app) ──────────────────────────────────────────────────────────────────────────

export const PESOS = { budget: 0.32, activity: 0.2, bills: 0.28, savings: 0.2 } as const;
export type Parte = keyof typeof PESOS;
/** Las tres partes de siempre: las que cuentan para el mínimo de la nota. «Lo que te queda» no la desbloquea. */
export const PARTES_BASE = ["budget", "activity", "bills"] as const;
export const MINIMO_DE_PARTES = 2;

const PRESUPUESTO_CERCA_Y_TARDE = 3;
const CURVA_EXCESO = 70;
const SUELO_PRESUPUESTO = 30;
const GRACIA_RITMO = 3;
const PENDIENTE_RITMO = 8;
const TASA_COMPLETA = 0.2;
const SUELO_TE_QUEDA = 30;

const clamp = (v: number, min = 0, max = 100) => Math.max(min, Math.min(max, v));
/** `Double.rounded()` de Swift: a la mitad, lejos del cero (`Math.round` lleva −2,5 a −2). */
export const redondear = (v: number) => Math.sign(v) * Math.round(Math.abs(v));
/** Días de `a` a `b` (b − a). */
export const dias = (a: Day, b: Day) => Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000);

/** El peso de una parte en %, tal como se enseña: en «Solo gastos» el 100 % se reparte entre las tres de siempre. */
export function pesoVisible(parte: Parte, soloGastos: boolean): number {
  const base = soloGastos ? PESOS.budget + PESOS.activity + PESOS.bills : 1;
  return redondear((PESOS[parte] / base) * 100);
}

export interface Intervalo {
  desde: Day;
  hasta: Day;
}

// ─── Presupuestos ────────────────────────────────────────────────────────────────────────────────────────────────

export interface PresupuestoDeLaNota {
  /** `monthly`, `weekly`, `yearly` o `unique`; otro valor no da ciclos, como `BudgetPeriodType(rawValue:)`. */
  tipo: string;
  /** El día en que se creó. `null` si la nube no lo dice: entonces cuentan todos sus ciclos. */
  creado: Day | null;
  /** Solo `unique`: su rango, en días enteros. */
  desde?: Day | null;
  hasta?: Day | null;
}

/** Los ciclos del presupuesto que tocan el período, sin los que acabaron antes del día en que se creó. */
export function ciclosDelPresupuesto(p: PresupuestoDeLaNota, periodo: Intervalo, primerDia: 1 | 2): Intervalo[] {
  if (p.tipo === "unique") {
    if (!p.desde || !p.hasta || p.desde > p.hasta) return [];
    return p.desde <= periodo.hasta && p.hasta >= periodo.desde ? [{ desde: p.desde, hasta: p.hasta }] : [];
  }
  const ciclo = (dia: Day): Intervalo | null => {
    switch (p.tipo) {
      case "monthly":
        return { desde: monthStart(dia), hasta: monthEnd(dia) };
      case "weekly": {
        const d = weekStart(dia, primerDia);
        return { desde: d, hasta: addDays(d, 6) };
      }
      case "yearly":
        return { desde: yearStart(dia), hasta: yearEnd(dia) };
      default:
        return null;
    }
  };
  const out: Intervalo[] = [];
  for (let c = ciclo(periodo.desde); c && c.desde <= periodo.hasta; c = ciclo(addDays(c.hasta, 1))) {
    // `bucket.end > startOfDay(createdAt)`: el ciclo en que se creó cuenta; los enteros de antes, no.
    if (!p.creado || c.hasta >= p.creado) out.push(c);
  }
  return out;
}

/** Pasarse pesa según cuánto: `100 − 70 × exceso²`, con el exceso topado en 1 y la nota en 30. */
export function overspendScore(ratio: number): number {
  const exceso = Math.min(Math.max(ratio - 1, 0), 1);
  return Math.max(SUELO_PRESUPUESTO, clamp(redondear(100 - CURVA_EXCESO * exceso * exceso)));
}

/** La nota de un ciclo: hasta el límite 100; del 90 % al 100 % con menos del 30 % del ciclo por delante, 97. */
export function notaDelCiclo(gastado: number, limite: number, ciclo: Intervalo, hoy: Day): number {
  const ratio = gastado / limite;
  if (ratio > 1) return overspendScore(ratio);
  const total = Math.max(1, dias(ciclo.desde, ciclo.hasta) + 1);
  const cerrado = ciclo.hasta < hoy;
  const andados = Math.max(0, dias(ciclo.desde, hoy));
  const quedan = Math.max(0, total - andados);
  const fraccion = cerrado ? 0 : quedan / total;
  return ratio >= 0.9 && fraccion < 0.3 ? 100 - PRESUPUESTO_CERCA_Y_TARDE : 100;
}

/**
 * La parte de presupuestos: el promedio ENTERO de las notas de todos los ciclos de todos los presupuestos. `limite(i, c)`
 * es el límite del presupuesto `i` en el ciclo `c` (un ciclo con límite 0 o menos no cuenta) y `gastado(i, c)`, lo gastado.
 * `null` sin presupuestos o sin ningún ciclo que cuente.
 */
export function notaPresupuestos(
  presupuestos: readonly PresupuestoDeLaNota[],
  periodo: Intervalo,
  hoy: Day,
  primerDia: 1 | 2,
  limite: (i: number, c: Intervalo) => number,
  gastado: (i: number, c: Intervalo) => number,
): number | null {
  const notas: number[] = [];
  presupuestos.forEach((p, i) => {
    for (const c of ciclosDelPresupuesto(p, periodo, primerDia)) {
      const l = limite(i, c);
      if (!(l > 0)) continue;
      notas.push(notaDelCiclo(gastado(i, c), l, c, hoy));
    }
  });
  if (notas.length === 0) return null;
  return clamp(Math.trunc(notas.reduce((s, n) => s + n, 0) / notas.length));
}

// ─── Ritmo ───────────────────────────────────────────────────────────────────────────────────────────────────────

/** 3 días de gracia y luego 8 puntos por día. */
export function rhythmScore(gap: number): number {
  return clamp(redondear(100 - Math.max(0, gap - GRACIA_RITMO) * PENDIENTE_RITMO));
}

/** El mayor hueco (días sin registrar) entre días consecutivos con registro. */
export function maxGap(diasConRegistro: Iterable<Day>): number {
  const u = [...new Set(diasConRegistro)].sort();
  let m = 0;
  for (let i = 1; i < u.length; i++) m = Math.max(m, dias(u[i - 1]!, u[i]!) - 1);
  return m;
}

/** Meses enteros de `desde` a las 23:59:59 de `hasta` (`dateComponents([.month])`). */
export function mesesEntre(desde: Day, hasta: Day): number {
  const [y1, m1, d1] = desde.split("-").map(Number) as [number, number, number];
  const [y2, m2, d2] = hasta.split("-").map(Number) as [number, number, number];
  const m = (y2 - y1) * 12 + (m2 - m1);
  // Un mes se completa el mismo día del mes siguiente a las 00:00, que cae antes de las 23:59:59 de ese día.
  const dia = Math.min(d1, Number(monthEnd(hasta).slice(8, 10)));
  return d2 >= dia ? m : m - 1;
}

/** Períodos de varios meses: promedio de los huecos de cada mes (un hueco viejo no aplasta la nota). */
function promedioMensual(tipo: TipoPeriodo, periodo: Intervalo): boolean {
  if (tipo === "anio" || tipo === "anio_pasado" || tipo === "todo") return true;
  return tipo === "rango" && mesesEntre(periodo.desde, periodo.hasta) >= 2;
}

/**
 * La parte de ritmo. `diasConRegistro`: los días del período con algún movimiento que no sea un ajuste de saldo ni una
 * transferencia. `ultimoRegistro`: el último día con uno, en TODO el historial, hasta el fin del período y hasta hoy.
 * `null` si no hay registros en el período ni hueco hasta hoy.
 */
export function notaRitmo(diasConRegistro: readonly Day[], ultimoRegistro: Day | null, tipo: TipoPeriodo, periodo: Intervalo, hoy: Day): number | null {
  const enCurso = periodo.desde <= hoy && hoy <= periodo.hasta;
  const hastaHoy = enCurso && ultimoRegistro ? Math.max(0, dias(ultimoRegistro, hoy) - 1) : null;
  if (diasConRegistro.length === 0 && hastaHoy === null) return null;
  let gap: number;
  if (promedioMensual(tipo, periodo)) {
    const porMes = new Map<string, Day[]>();
    for (const d of new Set(diasConRegistro)) porMes.set(d.slice(0, 7), [...(porMes.get(d.slice(0, 7)) ?? []), d]);
    const huecos = new Map([...porMes].map(([k, ds]) => [k, maxGap(ds)] as const));
    if (hastaHoy !== null) huecos.set(hoy.slice(0, 7), Math.max(huecos.get(hoy.slice(0, 7)) ?? 0, hastaHoy));
    if (huecos.size === 0) return null;
    gap = [...huecos.values()].reduce((s, h) => s + h, 0) / huecos.size;
  } else {
    gap = Math.max(maxGap(diasConRegistro), hastaHoy ?? 0);
  }
  return rhythmScore(gap);
}

// ─── Compromisos ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Compromisos no cuenta en los períodos cortos: los pagos son típicamente mensuales. */
export const esPeriodoCorto = (tipo: TipoPeriodo) => tipo === "semana" || tipo === "7dias";

/** El ciclo natural completo: «Este mes» mira el mes entero (lo que falta pagar hasta el 30 cuenta), «Este año», el año. */
export function intervaloDeCompromisos(tipo: TipoPeriodo, periodo: Intervalo, hoy: Day, diaDeCobro?: number | null): Intervalo {
  if (tipo === "mes") return { desde: monthStart(hoy), hasta: monthEnd(hoy) };
  if (tipo === "cobro") return payCycle(hoy, diaDeCobro);
  if (tipo === "anio") return { desde: yearStart(hoy), hasta: yearEnd(hoy) };
  return periodo;
}

/** Los meses (primer día) que toca el intervalo. */
export function mesesDe({ desde, hasta }: Intervalo): Day[] {
  const out: Day[] = [];
  for (let m = monthStart(desde); m <= hasta; m = addMonths(m, 1)) out.push(m);
  return out;
}

/**
 * Las fechas que faltan pagar de un pago en el intervalo: sin las saltadas y descontando las primeras `pagadas` (lo pagado
 * con un movimiento enlazado paga las primeras fechas). `fechas`: las del pago en el intervalo, ordenadas.
 */
export function pendientesDelPago(fechas: readonly Day[], saltada: (d: Day) => boolean, pagadas: number): Day[] {
  let quedan = pagadas;
  const out: Day[] = [];
  for (const d of fechas) {
    if (saltada(d)) continue;
    if (quedan > 0) {
      quedan -= 1;
      continue;
    }
    out.push(d);
  }
  return out;
}

function cobertura(saldo: number, pendiente: number): number {
  if (pendiente <= 0) return 100;
  const proyectado = saldo - pendiente;
  const ratio = proyectado / pendiente;
  if (proyectado < 0) return Math.max(0, 50 + ratio * 50);
  return Math.min(100, 70 + Math.min(ratio, 1) * 30);
}

function carga(pendiente: number, ingresos: number): number {
  if (!(ingresos > 0)) return 50;
  const r = pendiente / ingresos;
  if (r < 0.3) return 100 - (r / 0.3) * 20;
  if (r < 0.5) return 80 - ((r - 0.3) / 0.2) * 20;
  if (r < 0.7) return 60 - ((r - 0.5) / 0.2) * 30;
  if (r < 1) return 30 - ((r - 0.7) / 0.3) * 30;
  return 0;
}

/**
 * La parte de compromisos: si «Tu dinero hoy» (con lo apuntado a futuro) cubre lo pendiente, y cuánto de lo que entró se
 * va en ello. `pendiente`, `saldo` e `ingresos` en la divisa principal.
 */
export function notaCompromisos(pendiente: number, saldo: number, ingresos: number): number {
  return clamp(redondear((cobertura(saldo, pendiente) + carga(pendiente, ingresos)) / 2));
}

// ─── Lo que te queda ─────────────────────────────────────────────────────────────────────────────────────────────

/** 20 % o más de lo que entró → 100; de 0 a 20 %, de 50 a 100; salir más de lo que entra baja de 50 hasta 30. */
export function savingsScore(rate: number): number {
  if (!Number.isFinite(rate)) return SUELO_TE_QUEDA;
  if (rate >= TASA_COMPLETA) return 100;
  if (rate >= 0) return clamp(redondear(50 + (50 * rate) / TASA_COMPLETA));
  return Math.max(SUELO_TE_QUEDA, clamp(redondear(50 + 100 * rate)));
}

// ─── La nota ─────────────────────────────────────────────────────────────────────────────────────────────────────

export interface Partes {
  budget: number | null;
  activity: number | null;
  bills: number | null;
  savings: number | null;
}

/** Con datos en menos de dos de las tres de siempre no hay nota; si no, el promedio con los pesos de las que tienen. */
export function notaTotal(p: Partes): number | null {
  if (PARTES_BASE.filter((k) => p[k] !== null).length < MINIMO_DE_PARTES) return null;
  let suma = 0;
  let peso = 0;
  for (const k of ["budget", "activity", "bills", "savings"] as const) {
    const v = p[k];
    if (v === null) continue;
    suma += v * PESOS[k];
    peso += PESOS[k];
  }
  return peso > 0 ? clamp(redondear(suma / peso)) : null;
}

/** Las de siempre sin datos, en el orden de la app. */
export const partesSinDatos = (p: Partes): Parte[] => PARTES_BASE.filter((k) => p[k] === null);

/** La parte que más sube el total si llega a 100: lo que le falta, por su peso; a igualdad, la de nota más baja. */
export function parteDebil(p: Partes): Parte | null {
  let mejor: { k: Parte; v: number; gana: number } | null = null;
  for (const k of ["budget", "activity", "bills", "savings"] as const) {
    const v = p[k];
    if (v === null || v >= 90) continue;
    const gana = (100 - v) * PESOS[k];
    if (!mejor || gana > mejor.gana || (gana === mejor.gana && v < mejor.v)) mejor = { k, v, gana };
  }
  return mejor?.k ?? null;
}

// ─── Lo que la nota no ve ────────────────────────────────────────────────────────────────────────────────────────

export interface Alertas {
  /** Presupuestos activos cuyo período en curso ya se pasó del límite, por nombre. */
  presupuestosPasados: string[];
  /** Cuentas en negativo hoy, por nombre. */
  cuentasEnNegativo: string[];
}

export const SIN_ALERTAS: Alertas = { presupuestosPasados: [], cuentasEnNegativo: [] };

/** Una cuenta que se vigila: suma en el saldo, no es del sistema, ni línea de tarjeta, ni tarjeta de crédito. */
export function cuentaVigilada(c: { suma: boolean; sistema: boolean; linea: boolean; tarjeta: boolean }): boolean {
  return c.suma && !c.sistema && !c.linea && !c.tarjeta;
}

/** En negativo y sin enseñarse como 0 (−0,004 se ve 0,00). */
export const enNegativo = (saldo: number) => saldo < 0 && Math.round(Math.abs(saldo) * 100) > 0;

/** Solo en un período que incluye hoy: mirar el mes pasado no avisa de lo de hoy. Sin duplicados y ordenadas. */
export function alertasDe(enCurso: boolean, presupuestosPasados: readonly string[], cuentasEnNegativo: readonly string[]): Alertas {
  if (!enCurso) return SIN_ALERTAS;
  const orden = (l: readonly string[]) => [...new Set(l)].sort((a, b) => a.localeCompare(b, "es"));
  return { presupuestosPasados: orden(presupuestosPasados), cuentasEnNegativo: orden(cuentasEnNegativo) };
}

/** Lo que la nota no ve y la tarjeta dice: las cuentas en negativo, salvo en «Solo gastos». */
export const noVe = (a: Alertas, soloGastos: boolean): string[] => (soloGastos ? [] : a.cuentasEnNegativo);
export const hayAlertas = (a: Alertas, soloGastos: boolean) => a.presupuestosPasados.length > 0 || noVe(a, soloGastos).length > 0;

// ─── Los textos (`FinancialScoreCopy`): qué clave toca ───────────────────────────────────────────────────────────

export type Titular = "high" | "highWithAlerts" | "mid" | "low" | "notYet" | "empty";

export function titular(total: number | null, sinDatos: number, alertas: boolean): Titular {
  if (total === null) return sinDatos < 3 ? "notYet" : "empty";
  if (total >= 90) return alertas ? "highWithAlerts" : "high";
  return total >= 70 ? "mid" : "low";
}

/** Por qué aún no hay nota: con dos partes sin datos, cuáles; si no, que hacen falta dos de tres. `null` con nota. */
export function faltan(total: number | null, sinDatos: readonly Parte[]): { cuales: [Parte, Parte] } | "todas" | null {
  if (total !== null) return null;
  return sinDatos.length === 2 ? { cuales: [sinDatos[0]!, sinDatos[1]!] } : "todas";
}

export type Mensaje = "startActivity" | "startBudget" | "startBills" | "stepActivity" | "stepBudget" | "stepBills" | "stepSavings" | "stepGood" | "highWithAlerts";

/** El paso concreto de la tarjeta. Sin nota, qué empezar; con nota, la parte que más la sube. */
export function mensajeDeLaTarjeta(p: Partes, total: number | null, alertas: boolean): Mensaje {
  if (total === null) {
    if (p.activity === null) return "startActivity";
    if (p.budget === null) return "startBudget";
    return "startBills";
  }
  switch (parteDebil(p)) {
    case "budget":
      return "stepBudget";
    case "activity":
      return "stepActivity";
    case "bills":
      return "stepBills";
    case "savings":
      return "stepSavings";
    default:
      return alertas ? "highWithAlerts" : "stepGood";
  }
}

// ─── La hoja (`SaludFinancieraDetalleLogica`, la parte por reglas) ───────────────────────────────────────────────

export type Seccion = "budgets" | "commitments" | "rhythm" | "teQueda";
export type Estado = "good" | "review" | "noData";

export interface DatosDeLaHoja {
  partes: Partes;
  soloGastos: boolean;
  hayPresupuestos: boolean;
  /** Presupuestos cuyo período en curso se pasó del límite o llegó a él. */
  presupuestosAlLimite: number;
  presupuestosPasados: string[];
  hayPagos: boolean;
  pendiente: number;
  saldo: number;
  /** Pagos con una fecha ya vencida, por fecha. */
  vencidos: { nombre: string; dia: Day }[];
}

/** El orden de la hoja; «Lo que te queda» no sale en «Solo gastos». */
export const seccionesDe = (soloGastos: boolean): Seccion[] => (soloGastos ? ["budgets", "commitments", "rhythm"] : ["budgets", "commitments", "rhythm", "teQueda"]);

/** Lo pendiente no alcanza con «Tu dinero hoy». En «Solo gastos» la hoja no habla del saldo. */
export const noAlcanza = (d: DatosDeLaHoja) => !d.soloGastos && d.pendiente > 0 && d.saldo < d.pendiente;

export function estadoDe(s: Seccion, d: DatosDeLaHoja): Estado {
  switch (s) {
    case "budgets":
      return d.partes.budget === null ? "noData" : d.presupuestosAlLimite > 0 ? "review" : "good";
    case "commitments":
      return !d.hayPagos ? "noData" : d.vencidos.length > 0 || noAlcanza(d) ? "review" : "good";
    case "rhythm":
      return d.partes.activity === null ? "noData" : d.partes.activity >= 70 ? "good" : "review";
    case "teQueda":
      return d.partes.savings === null ? "noData" : d.partes.savings >= 50 ? "good" : "review";
  }
}

export type Consejo =
  | { tipo: "noAlcanza" }
  | { tipo: "presupuestoPasado"; nombre: string }
  | { tipo: "variosPasados"; n: number }
  | { tipo: "pagoVencido"; nombre: string }
  | { tipo: "creaPresupuesto" }
  | { tipo: "agregaPagos" }
  | { tipo: "registraMasSeguido" }
  | { tipo: "todoBien" };

/** Lo primero que la hoja recomienda, por prioridad. */
export function consejoDe(d: DatosDeLaHoja): Consejo {
  if (noAlcanza(d)) return { tipo: "noAlcanza" };
  if (d.presupuestosPasados.length === 1) return { tipo: "presupuestoPasado", nombre: d.presupuestosPasados[0]! };
  if (d.presupuestosPasados.length > 1) return { tipo: "variosPasados", n: d.presupuestosPasados.length };
  if (d.vencidos.length > 0) return { tipo: "pagoVencido", nombre: d.vencidos[0]!.nombre };
  if (!d.hayPresupuestos) return { tipo: "creaPresupuesto" };
  if (!d.hayPagos) return { tipo: "agregaPagos" };
  if (d.partes.activity === null || d.partes.activity < 70) return { tipo: "registraMasSeguido" };
  return { tipo: "todoBien" };
}

/** Lo que dice la cápsula de una sección sin nota. */
export type Motivo = "createOne" | "addPayments" | "recordToday" | "noData" | "teQuedaEmpty";

export function motivoSinNota(s: Seccion, d: DatosDeLaHoja): Motivo {
  switch (s) {
    case "budgets":
      return d.hayPresupuestos ? "noData" : "createOne";
    case "commitments":
      return d.hayPagos ? "noData" : "addPayments";
    case "rhythm":
      return "recordToday";
    case "teQueda":
      return "teQuedaEmpty";
  }
}

/** Días seguidos con registro hasta hoy, o hasta ayer si hoy aún no hay. */
export function racha(diasConRegistro: ReadonlySet<Day>, hoy: Day): number {
  let d = diasConRegistro.has(hoy) ? hoy : addDays(hoy, -1);
  let n = 0;
  while (diasConRegistro.has(d)) {
    n += 1;
    d = addDays(d, -1);
  }
  return n;
}

/** La tira de la racha: los últimos `n` días, del más viejo a hoy, con o sin registro. */
export function tira(diasConRegistro: ReadonlySet<Day>, hoy: Day, n = 14): { dia: Day; registro: boolean }[] {
  return Array.from({ length: n }, (_, i) => {
    const dia = addDays(hoy, i - n + 1);
    return { dia, registro: diasConRegistro.has(dia) };
  });
}
