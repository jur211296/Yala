/**
 * Tus divisas y sus tasas (lote 23 de la auditoría del 16-dic-2026): la divisa principal, las secundarias, la tabla de
 * tasas de «Moneda y tipo de cambio» (`ExchangeRatesSheet` de la app) y la tarjeta «Tipo de cambio» del Panel
 * (`ExchangeRateWidget`).
 *
 * - **La tasa de la tabla es la del saldo.** `convertOn(1, divisa, principal, hoy UTC)`: la misma función, el mismo día y
 *   las mismas filas con las que el núcleo convierte «Tu saldo hoy» (`computeBalances`). Si la tabla dice 3,75, el saldo
 *   en dólares de hoy se convirtió a 3,75.
 * - **Por qué «≈».** Una tasa es aproximada cuando la fila del día UTC de hoy no traía alguna de las dos divisas: entonces
 *   salió de una fila anterior (hasta 30 filas atrás, como la app) o de la tabla fija de la app. `motivoAproximado` dice
 *   cuál, divisa por divisa, con el mismo recorrido que `resolveRates`.
 * - **Por debajo de 0,01 la tasa se lee al revés** («1 PEN = 2.183,00 PYG»), como `ExchangeRateRowLogic`. Lo decide la
 *   página; aquí va la tasa tal cual.
 * - **La tarjeta del Panel** enseña las secundarias (hasta 2, como la app) o, sin ellas, las divisas de tus cuentas. Con una
 *   sola divisa no hay tarjeta. La gráfica es la de la app: tramos de un día, una semana o un mes desde el inicio del
 *   período, cada uno con la media de las tasas de sus días con fila (`ExchangeRateWidgetHelper.buildChartPoints`).
 *
 * Si las preferencias o las cuentas no se pueden leer, la tabla sale igual, con la principal deducida.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { addDays, addMonths, daysInclusive, type Day } from "../../../../shared-core/src/logic/dates";
import { CARRY_FORWARD_LOOKBACK, convertOn, normalizeCode, type RateBook, type RateQuality } from "../../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { sumsInBalance } from "../../../../shared-core/src/logic/balances";
import { InvalidInputError } from "../../../../shared-core/src/logic/dates";
import type { AccountRow, ExchangeRateRow, PreferenceRow } from "../../../../shared-core/src/logic/types";
import { loadRates, resolvePreferredCurrency, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import { leerPeriodo, limites, type TipoPeriodo } from "./periodos";
import { calendarioDe } from "./registros";

/** Como mucho, las secundarias que enseña la tarjeta del Panel (`selectedComparisonCurrencies`). */
export const MAX_EN_TARJETA = 2;

/** Por qué una divisa no tenía la tasa del día: de qué día salió la que se usó, o `null` si de la tabla fija de la app. */
export interface Motivo {
  divisa: string;
  /** El día UTC cuya tasa faltaba. */
  dia: string;
  desde: string | null;
}

/** Recorre las filas como `resolveRates` y dice, de cada divisa sin tasa ese día, de dónde salió la usada. */
export function motivoAproximado(book: RateBook, dia: string, divisas: readonly string[]): Motivo[] {
  const delDia = book.byDay.get(dia);
  const out: Motivo[] = [];
  const antes = book.days.filter((d) => d < dia);
  for (const divisa of [...new Set(divisas.map((d) => d.toUpperCase()))]) {
    if (delDia?.has(divisa)) continue;
    let desde: string | null = null;
    for (let i = antes.length - 1, vistas = 0; i >= 0 && vistas < CARRY_FORWARD_LOOKBACK; i--) {
      vistas += book.rowsPerDay.get(antes[i] as string) ?? 1;
      if (book.byDay.get(antes[i] as string)?.has(divisa)) {
        desde = antes[i] as string;
        break;
      }
    }
    out.push({ divisa, dia, desde });
  }
  return out;
}

export interface Tasa {
  divisa: string;
  /** Unidades de la principal por una de esta divisa: lo que usa el saldo de hoy. */
  tasa: number;
  calidad: RateQuality;
  /** Solo si no es exacta: qué faltaba y de dónde salió. */
  motivo: Motivo[] | null;
}

/** La tasa de hoy de una divisa en la principal, como la usa el saldo. `null` si alguna no es de las que la app conoce. */
export function tasaDeHoy(divisa: string, principal: string, book: RateBook, hoyUtc: string): Tasa | null {
  const c = convertOn(1, divisa, principal, hoyUtc, book);
  if (!c || !(c.value > 0)) return null;
  return {
    divisa: divisa.toUpperCase(),
    tasa: c.value,
    calidad: c.quality,
    motivo: c.quality === "exact" ? null : motivoAproximado(book, hoyUtc, [divisa, principal]),
  };
}

/** Las 53 divisas que la app conoce, menos la principal, con su tasa de hoy. En el orden de la tabla fija. */
export function tablaDeTasas(principal: string, book: RateBook, hoyUtc: string): Tasa[] {
  return Object.keys(STATIC_RATES_PER_USD)
    .filter((c) => c !== principal.toUpperCase())
    .map((c) => tasaDeHoy(c, principal, book, hoyUtc))
    .filter((t): t is Tasa => t !== null);
}

/** Las divisas de la tarjeta: las secundarias o, sin ellas, las de tus cuentas; nunca la principal, como mucho dos. */
export function divisasDeLaTarjeta(principal: string, secundarias: readonly string[], deTusCuentas: readonly string[]): string[] {
  const p = principal.toUpperCase();
  const validas = (l: readonly string[]) => [...new Set(l.map((c) => normalizeCode(c)).filter((c): c is string => c !== null && c !== p))];
  const sec = validas(secundarias);
  return (sec.length > 0 ? sec : validas(deTusCuentas)).slice(0, MAX_EN_TARJETA);
}

export type Agrupacion = "dia" | "semana" | "mes";

/**
 * Como la app (`calculateExchangeRateData`): día en las semanas, semana en los meses y en 30 días, mes en lo demás. Un rango
 * propio, que la app agrupa por mes, aquí va por su largo: con una semana elegida, un solo punto no dice nada.
 */
export function agrupacionDe(tipo: TipoPeriodo, dias: number): Agrupacion {
  if (tipo === "semana" || tipo === "7dias") return "dia";
  if (tipo === "mes" || tipo === "pasado" || tipo === "cobro" || tipo === "cobro_pasado" || tipo === "30dias") return "semana";
  if (tipo === "rango") return dias <= 14 ? "dia" : dias <= 62 ? "semana" : "mes";
  return "mes";
}

export interface Punto {
  /** El primer día del tramo. */
  dia: Day;
  /** La media de las tasas de los días del tramo con fila; sin ninguna, la divisa no sale. */
  tasas: Record<string, number>;
}

/** Los tramos desde `desde` hasta `hasta`, con la media de las tasas de cada uno. Los tramos sin filas no salen. */
export function puntosDeLaSerie(book: RateBook, principal: string, divisas: readonly string[], desde: Day, hasta: Day, agrupacion: Agrupacion): Punto[] {
  const p = principal.toUpperCase();
  const out: Punto[] = [];
  for (let inicio = desde; inicio <= hasta; ) {
    const sig = agrupacion === "dia" ? addDays(inicio, 1) : agrupacion === "semana" ? addDays(inicio, 7) : addMonths(inicio, 1);
    const fin = addDays(sig, -1) < hasta ? addDays(sig, -1) : hasta;
    const tasas: Record<string, number> = {};
    for (const d of divisas) {
      let suma = 0;
      let n = 0;
      for (const dia of book.days) {
        if (dia < inicio || dia > fin) continue;
        const fila = book.byDay.get(dia);
        const rd = d === "USD" ? (fila?.get("USD") ?? 1) : fila?.get(d);
        const rp = p === "USD" ? (fila?.get("USD") ?? 1) : fila?.get(p);
        if (rd === undefined || rp === undefined) continue;
        suma += rp / rd;
        n += 1;
      }
      if (n > 0) tasas[d] = suma / n;
    }
    if (Object.keys(tasas).length > 0) out.push({ dia: inicio, tasas });
    inicio = sig;
  }
  return out;
}

// ─── Lo que se lee de la nube ────────────────────────────────────────────────────────────────────────────────

interface Base {
  principal: string;
  /** La principal no está guardada: es la más frecuente entre tus cuentas, como el saldo. */
  deducida: boolean;
  secundarias: string[];
  /** Las divisas de las cuentas que suman en «Tu saldo hoy». */
  deTusCuentas: string[];
  /** Algo no se pudo leer (preferencias o cuentas): lo demás sale igual. */
  incompleto: boolean;
}

async function base(ctx: ToolContext): Promise<Base> {
  let incompleto = false;
  const [prefs, cuentas] = await Promise.all([
    ctx.reader
      .all<PreferenceRow>("user_preferences", [["select", "key,value"], ["key", "in.(defaultCurrencyCode,secondaryCurrencies)"], ["order", "key.asc"]])
      .then((r) => r.rows)
      .catch(() => {
        incompleto = true;
        return [] as PreferenceRow[];
      }),
    ctx.reader
      .all<AccountRow>("accounts", [["select", "sync_id,currency_code,exclude_from_statistics,is_archived,is_system_account"], NOT_DELETED, ["order", "sync_id.asc"]])
      .then((r) => r.rows)
      .catch(() => {
        incompleto = true;
        return [] as AccountRow[];
      }),
  ]);
  const m = new Map(prefs.filter((r) => typeof r.value === "string").map((r) => [r.key, r.value as string]));
  const principal = resolvePreferredCurrency(m, cuentas.map((c) => c.currency_code));
  const secundarias = [...new Set((m.get("secondaryCurrencies") ?? "").split(",").map((s) => s.trim().toUpperCase()).filter((c) => normalizeCode(c) !== null && c !== principal.code))];
  const deTusCuentas = [...new Set(cuentas.filter(sumsInBalance).map((c) => normalizeCode(c.currency_code)).filter((c): c is string => c !== null))];
  return { principal: principal.code, deducida: principal.inferred, secundarias, deTusCuentas, incompleto };
}

/** La última fila de tasas: su hora si la trae, si no su día. `null` si no hay ninguna. */
async function ultimaActualizacion(ctx: ToolContext): Promise<string | null> {
  const filas = await ctx.reader.one<Pick<ExchangeRateRow, "date_key" | "timestamp">>("exchange_rates", [["select", "date_key,timestamp"], NOT_DELETED, ["order", "date_key.desc,timestamp.desc.nullslast"]], 1);
  const f = filas[0];
  if (!f) return null;
  return f.timestamp && Number.isFinite(Date.parse(f.timestamp)) ? f.timestamp : (f.date_key ?? null);
}

export interface Divisas extends Base {
  /** El día UTC de «hoy» con el que se convierte el saldo. */
  hoy: string;
  actualizada: string | null;
  tasas: Tasa[];
}

/** `GET /api/divisas`: la principal, las secundarias y la tabla de tasas de hoy. */
export async function divisas(ctx: ToolContext): Promise<Divisas> {
  const hoy = todayUtcKey(ctx);
  const [b, book, actualizada] = await Promise.all([base(ctx), loadRates(ctx, hoy), ultimaActualizacion(ctx).catch(() => null)]);
  return { ...b, hoy, actualizada, tasas: tablaDeTasas(b.principal, book, hoy) };
}

export interface SerieDivisas {
  principal: string;
  /** Vacío: una sola divisa, la tarjeta no sale. */
  divisas: string[];
  /** Salen de tus secundarias. Si no, de tus cuentas, y la tarjeta dice dónde se eligen (como la app sin secundarias). */
  deSecundarias: boolean;
  actuales: Tasa[];
  actualizada: string | null;
  agrupacion: Agrupacion;
  limites: { desde: Day; hasta: Day };
  puntos: Punto[];
}

/** `GET /api/divisas/serie?periodo=…`: la tarjeta «Tipo de cambio» del Panel. */
export async function serieDivisas(ctx: ToolContext, q: URLSearchParams): Promise<SerieDivisas> {
  const periodo = leerPeriodo(q.get("periodo") ?? "mes");
  if (!periodo) throw new InvalidInputError("periodo no válido");
  const [b, cal] = await Promise.all([base(ctx), calendarioDe(ctx)]);
  const lista = divisasDeLaTarjeta(b.principal, b.secundarias, b.deTusCuentas);
  const l = limites(periodo, cal);
  const hoy = todayUtcKey(ctx);
  if (lista.length === 0) return { principal: b.principal, divisas: [], deSecundarias: false, actuales: [], actualizada: null, agrupacion: "mes", limites: l, puntos: [] };
  let desde = l.desde;
  if (periodo.tipo === "todo") {
    // «Todo»: desde la primera fila guardada, como la app (`getStoredDateRange`).
    const primera = await ctx.reader.one<Pick<ExchangeRateRow, "date_key">>("exchange_rates", [["select", "date_key"], NOT_DELETED, ["order", "date_key.asc"]], 1);
    const d = primera[0]?.date_key;
    if (d && /^\d{4}-\d{2}-\d{2}$/.test(d)) desde = d as Day;
  }
  const hasta = l.hasta;
  const [book, actualizada] = await Promise.all([loadRates(ctx, desde < hoy ? desde : hoy, hasta > hoy ? hasta : hoy), ultimaActualizacion(ctx).catch(() => null)]);
  const agrupacion = agrupacionDe(periodo.tipo, daysInclusive(desde, hasta));
  return {
    principal: b.principal,
    divisas: lista,
    deSecundarias: b.secundarias.length > 0,
    actuales: lista.map((d) => tasaDeHoy(d, b.principal, book, hoy)).filter((t): t is Tasa => t !== null),
    actualizada,
    agrupacion,
    limites: { desde, hasta },
    puntos: puntosDeLaSerie(book, b.principal, lista, desde, hasta, agrupacion),
  };
}
