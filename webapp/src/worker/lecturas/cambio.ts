/**
 * Ganancia o pérdida por tipo de cambio (lote 23 de la auditoría del 16-dic-2026): cuánto cambió de valor, solo por el tipo
 * de cambio, el dinero que la persona tiene HOY en divisas distintas de la suya.
 *
 * Port de `FXPnLLogic` (`Yala/App/Logic/FXPnLLogic.swift`). Los casos de `FXPnLLogicTests` están en `test/divisas.test.ts`
 * con los mismos números. Lo que importa, y por qué:
 *
 * - **Lotes FIFO, no un promedio.** El dinero que sale se lleva el que más tiempo llevaba dentro; lo que queda tiene el coste
 *   de los lotes vivos. Un promedio de todos los movimientos invierte el signo cuando se compran y venden divisas, y un
 *   traspaso entre cuentas propias lo arrastra hacia cero. Por eso un traspaso en la misma divisa no entra en los lotes.
 * - **Un traspaso con otra divisa al otro lado sí:** pasar soles a la cuenta en dólares es comprarlos, a la tasa que salió de
 *   los dos importes. La otra pata se busca en todos los movimientos, también en los de una cuenta que el filtro deja fuera.
 * - **Con una deuda los papeles se invierten:** los cargos abren lote y los pagos lo consumen.
 * - **El coste de cada lote:** el importe guardado en la divisa preferida si se guardó contra la preferida de hoy (un cero
 *   es un importe que nunca se escribió, no «costó cero»); si no, la conversión con la tasa de su día.
 * - **Si los lotes vivos no cubren el saldo, la divisa se descarta**: inventar el coste de lo que no se ve estropea el total.
 * - **«≈» por divisa**, por las dos vías de la app: el coste vino de una tasa provisional, o el valor de hoy no salió de la
 *   tasa de hoy. El total lleva «≈» con el umbral del resto del Panel (`marksApproximate`).
 * - **Cuándo se enseña:** más de un céntimo y más del 0,5 % de lo expuesto (`shouldPresent`).
 *
 * Las cuentas son las de «Tu saldo hoy»: las que suman (`sumsInBalance`, y las de Grupos según su interruptor) y pasan el
 * filtro de cuentas del Panel.
 */
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { sumsInBalance } from "../../../../shared-core/src/logic/balances";
import { dayInZone, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, normalizeCode, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import { num, round2, type AccountRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { loadPrefs, loadRates, resolvePreferredCurrency, todayUtcKey, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import { compartidoDe, sumaEnElSaldo } from "./compartido";
import { motivoAproximado, type Motivo } from "./divisas";
import { filtroDeCuentas } from "./panel";

/** Por debajo de esto una divisa es un resto de redondeo (EUR −0,00), no dinero. `FXPnLLogic.nearZero`. */
export const CASI_CERO = 0.01;
/** Lo que tiene que pesar el resultado sobre lo expuesto para enseñarse: 0,5 %. `presentationThreshold`. */
export const UMBRAL = 0.005;

/** Las columnas de un movimiento que mira el cálculo. */
export type MovCambio = Pick<
  TxRow,
  "account_ref" | "amount" | "currency_code" | "date" | "local_day" | "amount_in_preferred_currency" | "preferred_currency_code" | "is_exchange_rate_provisional" | "balance_adjustment_type"
> & { transfer_pair_id?: string | null };
export const COLUMNAS_CAMBIO =
  "account_ref,amount,currency_code,date,local_day,amount_in_preferred_currency,preferred_currency_code,is_exchange_rate_provisional,balance_adjustment_type,transfer_pair_id";

export interface FilaCambio {
  /** La divisa (nunca la preferida). */
  divisa: string;
  /** Lo que hay hoy en esa divisa. Negativo: una deuda. */
  saldo: number;
  /** Unidades de la preferida por unidad de la divisa, media de los lotes vivos. */
  tasa_entrada: number;
  /** La de hoy, sacada de la conversión del saldo: así el desglose cuadra con el total. */
  tasa_hoy: number;
  /** Lo que vale hoy en la preferida. */
  valor_hoy: number;
  /** Lo que costó en la preferida. */
  coste: number;
  /** `valor_hoy − coste`. */
  resultado: number;
  /** Cuánto cambió la tasa desde la entrada, en tanto por uno. En una deuda, sube cuando la deuda se encarece. */
  variacion: number;
  aproximado: boolean;
  /** Por qué lleva «≈»: alguna tasa de entrada provisional y, si la de hoy no es la del día, de dónde salió. */
  motivo: { entrada_provisional: boolean; hoy: Motivo[] } | null;
}

export interface ResumenCambio {
  divisa: string;
  /** Ordenadas por exposición (|coste|), como el desglose de la app. */
  filas: FilaCambio[];
  total: number;
  /** Σ|coste|: lo expuesto al tipo de cambio. */
  expuesto: number;
  /** El total lleva «≈». */
  aproximado: boolean;
  /** Alguna fila lleva «≈» (la hoja explica el glifo aunque el total no llegue al umbral). */
  alguna_aproximada: boolean;
  /** La divisa que explica el número (mayor |resultado|): la de la frase de la tarjeta. */
  dominante: string | null;
  /** Pasa el umbral de la app: la tarjeta sale. */
  mostrar: boolean;
}

interface Lote {
  cantidad: number;
  tasa: number;
  provisional: boolean;
}

/** A qué tasa entró un movimiento, y si era fiable. `FXPnLLogic.entryRate`. */
function tasaDeEntrada(tx: MovCambio, magnitud: number, divisa: string, preferida: string, tasas: RateBook): { tasa: number; provisional: boolean } | null {
  if ((tx.preferred_currency_code ?? "").toUpperCase() === preferida) {
    const guardado = Math.abs(num(tx.amount_in_preferred_currency) ?? 0);
    if (guardado > 0) return { tasa: guardado / magnitud, provisional: tx.is_exchange_rate_provisional === true };
  }
  const dia = tx.date ? utcDateKey(tx.date) : null;
  if (!dia) return null;
  const c = convertOn(magnitud, divisa, preferida, dia, tasas);
  if (!c || !(c.value > 0)) return null;
  return { tasa: c.value / magnitud, provisional: c.quality !== "exact" };
}

const TRASPASO = "transfer";
const divisaDe = (tx: MovCambio) => (tx.currency_code ?? "USD").toUpperCase();
/** `FXPnLLogic.pairKey`: el identificador que comparten las dos patas. */
const parejaDe = (tx: MovCambio): string | null => (tx.balance_adjustment_type === TRASPASO ? (tx.transfer_pair_id ?? "").trim().toUpperCase() || null : null);

/**
 * La otra pata de un traspaso con otra divisa: lo que se pagó por lo que entró, o lo que dieron por lo que salió. `null`: la
 * misma divisa a los dos lados, o no se sabe cuál es (sin pareja, o con más de una).
 */
function otraPata(tx: MovCambio, patas: ReadonlyMap<string, MovCambio[]>): MovCambio | null {
  const pareja = parejaDe(tx);
  const importe = num(tx.amount) ?? 0;
  const otras = pareja ? (patas.get(pareja) ?? []).filter((p) => num(p.amount)! < 0 !== importe < 0) : [];
  return otras.length === 1 && divisaDe(otras[0]!) !== divisaDe(tx) ? otras[0]! : null;
}

/** A qué tasa entró lo que trajo un traspaso, según lo que salió al otro lado. `FXPnLLogic.transferRate`. */
function tasaDelTraspaso(pata: MovCambio, magnitud: number, preferida: string, tasas: RateBook): { tasa: number; provisional: boolean } | null {
  const movido = Math.abs(num(pata.amount) ?? 0);
  if (!(movido > 0)) return null;
  if (divisaDe(pata) === preferida) return { tasa: movido / magnitud, provisional: false };
  const e = tasaDeEntrada(pata, movido, divisaDe(pata), preferida, tasas);
  return e && { tasa: (e.tasa * movido) / magnitud, provisional: e.provisional };
}

/** Tasa media de los lotes vivos, por FIFO. `null` si no cubren el saldo. `FXPnLLogic.costBasis`. */
interface Mov {
  tx: MovCambio;
  importe: number;
  /** En un traspaso con otra divisa, lo del otro lado. */
  pata: MovCambio | null;
  /** El instante; sin fecha legible, al principio. */
  t: number;
  /** El orden de llegada, para desempatar. */
  i: number;
}

function costeDeLotes(saldo: number, movs: Mov[], divisa: string, preferida: string, tasas: RateBook) {
  const signo = saldo > 0 ? 1 : -1;
  const lotes: Lote[] = [];
  let consumido = 0;
  for (const { tx, importe, pata } of [...movs].sort((a, b) => (a.t === b.t ? 0 : a.t - b.t) || a.i - b.i)) {
    if (importe === 0) continue;
    const magnitud = Math.abs(importe);
    const abre = (importe > 0 && signo === 1) || (importe < 0 && signo === -1);
    if (abre) {
      const e = (pata && tasaDelTraspaso(pata, magnitud, preferida, tasas)) ?? tasaDeEntrada(tx, magnitud, divisa, preferida, tasas);
      if (!e) continue;
      lotes.push({ cantidad: magnitud, tasa: e.tasa, provisional: e.provisional });
    } else {
      // Lo que sale es lo que más tiempo llevaba dentro.
      let falta = magnitud;
      while (falta > 0 && consumido < lotes.length) {
        const lote = lotes[consumido]!;
        if (lote.cantidad > falta) {
          lote.cantidad -= falta;
          falta = 0;
        } else {
          falta -= lote.cantidad;
          lote.cantidad = 0;
          consumido += 1;
        }
      }
    }
  }
  const vivos = lotes.filter((l) => l.cantidad > 0);
  const cantidad = vivos.reduce((s, l) => s + l.cantidad, 0);
  if (!(cantidad > 0)) return null;
  // Un céntimo de margen absorbe el redondeo sin dejar pasar un descuadre de verdad.
  if (Math.abs(cantidad - Math.abs(saldo)) > CASI_CERO + 1e-9) return null;
  const coste = vivos.reduce((s, l) => s + l.cantidad * l.tasa, 0);
  return { tasa: coste / cantidad, provisional: vivos.some((l) => l.provisional) };
}

/**
 * El resumen, con las mismas cuentas y el mismo corte de hoy que el saldo. `vale`: el filtro de cuentas del Panel. `null` sin ninguna divisa extranjera con saldo
 * y coste conocido: no hay nada que explicar.
 */
export function resumenCambio(
  cuentas: Pick<AccountRow, "sync_id" | "exclude_from_statistics" | "is_archived" | "is_system_account">[],
  movimientos: MovCambio[],
  preferida: string,
  tasas: RateBook,
  o: { hoyUtc: string; hoy: Day; tz: string; vale?: (cuenta: string) => boolean },
): ResumenCambio | null {
  const pref = preferida.toUpperCase();
  const suman = new Set(cuentas.filter((c) => sumsInBalance(c) && (o.vale?.(c.sync_id) ?? true)).map((c) => c.sync_id));
  const patas = new Map<string, MovCambio[]>();
  for (const tx of movimientos) {
    const pareja = parejaDe(tx);
    if (pareja && (num(tx.amount) ?? 0) !== 0) patas.set(pareja, [...(patas.get(pareja) ?? []), tx]);
  }
  const saldos = new Map<string, number>();
  const porDivisa = new Map<string, Mov[]>();
  movimientos.forEach((tx, i) => {
    if (!tx.account_ref || !suman.has(tx.account_ref)) return;
    const importe = num(tx.amount);
    if (importe === null) return;
    // El corte del saldo: lo fechado después de hoy no está (`LiveBalanceCalculator.TodayCutoff`).
    let dia: Day | null = null;
    try {
      dia = tx.date && Number.isFinite(Date.parse(tx.date)) ? dayInZone(tx.date, o.tz) : txDay(tx, o.tz);
    } catch {
      dia = null;
    }
    if (dia !== null && dia > o.hoy) return;
    // Sin divisa, la del modelo de la app (`TransactionItem.currencyCode = "USD"`), como el saldo.
    const divisa = divisaDe(tx);
    saldos.set(divisa, (saldos.get(divisa) ?? 0) + importe);
    if (divisa === pref) return;
    const pata = otraPata(tx, patas);
    if (tx.balance_adjustment_type === TRASPASO && !pata) return;
    const t = tx.date ? Date.parse(tx.date) : Number.NaN;
    // Sin fecha legible, al principio: el orden de llegada es lo único que queda.
    const lista = porDivisa.get(divisa) ?? [];
    lista.push({ tx, importe, pata, t: Number.isFinite(t) ? t : Number.NEGATIVE_INFINITY, i });
    porDivisa.set(divisa, lista);
  });

  const filas: FilaCambio[] = [];
  for (const [divisa, movs] of porDivisa) {
    const saldo = saldos.get(divisa) ?? 0;
    if (saldo === 0 || !normalizeCode(divisa)) continue;
    const hoy = convertOn(saldo, divisa, pref, o.hoyUtc, tasas);
    if (!hoy || !(Math.abs(hoy.value) > CASI_CERO)) continue;
    const base = costeDeLotes(saldo, movs, divisa, pref, tasas);
    if (!base || !(base.tasa > 0)) continue;
    const coste = saldo * base.tasa;
    const tasaHoy = hoy.value / saldo;
    const hoyAprox = hoy.quality !== "exact";
    const aproximado = base.provisional || hoyAprox;
    filas.push({
      divisa,
      saldo: round2(saldo),
      tasa_entrada: base.tasa,
      tasa_hoy: tasaHoy,
      valor_hoy: hoy.value,
      coste,
      resultado: hoy.value - coste,
      variacion: base.tasa > 0 ? (tasaHoy - base.tasa) / base.tasa : 0,
      aproximado,
      motivo: aproximado ? { entrada_provisional: base.provisional, hoy: hoyAprox ? motivoAproximado(tasas, o.hoyUtc, [divisa, pref]) : [] } : null,
    });
  }
  if (filas.length === 0) return null;
  filas.sort((a, b) => Math.abs(b.coste) - Math.abs(a.coste));

  const total = filas.reduce((s, f) => s + f.resultado, 0);
  const expuesto = filas.reduce((s, f) => s + Math.abs(f.coste), 0);
  const dudoso = filas.filter((f) => f.aproximado).reduce((s, f) => s + Math.abs(f.resultado), 0);
  const dominante = filas.reduce<FilaCambio | null>((m, f) => (m === null || Math.abs(f.resultado) > Math.abs(m.resultado) ? f : m), null);
  return {
    divisa: pref,
    filas: filas.map((f) => ({ ...f, valor_hoy: round2(f.valor_hoy), coste: round2(f.coste), resultado: round2(f.resultado) })),
    total: round2(total),
    expuesto: round2(expuesto),
    aproximado: marksApproximate(dudoso, total),
    alguna_aproximada: filas.some((f) => f.aproximado),
    dominante: dominante?.divisa ?? null,
    mostrar: seMuestra(total, expuesto),
  };
}

/** `FXPnLLogic.shouldPresent`: con lo expuesto de denominador, no el saldo (que puede rondar cero). */
export function seMuestra(total: number, expuesto: number): boolean {
  if (!(expuesto > CASI_CERO)) return false;
  if (!(Math.abs(total) > CASI_CERO)) return false;
  return Math.abs(total) > UMBRAL * expuesto;
}

/** `GET /api/divisas/cambio?cuenta=…&no_cuenta=…`: el resumen de hoy; `resumen: null` sin dinero en otras divisas. */
export async function cambio(ctx: ToolContext, q: URLSearchParams = new URLSearchParams()): Promise<{ resumen: ResumenCambio | null }> {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zona = await zoneOf(ctx, {}, prefsP);
  const [cuentas, movs, prefs, compartido] = await Promise.all([
    ctx.reader.all<AccountRow>("accounts", [["select", "sync_id,currency_code,exclude_from_statistics,is_archived,is_system_account,parent_account_id"], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<MovCambio>("tx_items", [["select", COLUMNAS_CAMBIO], NOT_DELETED, ["account_ref", "not.is.null"], ["order", "sync_id.asc"]]),
    prefsP,
    compartidoDe(ctx.reader),
  ]);
  const suma = sumaEnElSaldo(compartido, q);
  const preferida = resolvePreferredCurrency(prefs, cuentas.rows.map((c) => c.currency_code)).code;
  const hoyUtc = todayUtcKey(ctx);
  // Las tasas desde el primer movimiento que haya que reconvertir con la de su día: con todas guardadas, solo las de hoy.
  let desde = hoyUtc;
  for (const tx of movs.rows) {
    const divisa = divisaDe(tx);
    if (divisa === preferida || !tx.date) continue;
    const guardado = (tx.preferred_currency_code ?? "").toUpperCase() === preferida && Math.abs(num(tx.amount_in_preferred_currency) ?? 0) > 0;
    const dia = guardado ? null : utcDateKey(tx.date);
    if (dia && dia < desde) desde = dia;
  }
  const tasas = await loadRates(ctx, desde, hoyUtc);
  return { resumen: resumenCambio(cuentas.rows.filter(suma), movs.rows, preferida, tasas, { hoyUtc, hoy: dayInZone(ctx.now, zona.tz), tz: zona.tz, vale: filtroDeCuentas(q, cuentas.rows) }) };
}
