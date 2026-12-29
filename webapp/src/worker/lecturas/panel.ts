/**
 * Las tarjetas del Panel que no salen de otra pantalla (lote 16 de la auditoría del 16-dic-2026). Las de Tendencias y
 * Distribución las pide el Panel a `/api/estadisticas` y `/api/estadisticas/tendencias` con su período y sus filtros, así
 * que sus cifras son las de la pantalla a la que llevan. Aquí vive «Tu gasto del mes», que en la app solo está en el Panel.
 *
 * Port de `GastoDelMesCalculo` (`Yala/App/Logic/GastoDelMes/GastoDelMesCalculo.swift`): «Dónde gastas» (los comercios del
 * mes, con sus compras y su parte del gasto) y «Con qué cuenta» (de qué cuenta salió). Las dos vistas suman el gasto del
 * mes, con signo: una devolución resta de su comercio y de su cuenta. Comercio = la descripción normalizada
 * (`MerchantCanonicalizer`, `canonicalMerchant` del núcleo); sin descripción, «Sin descripción».
 *
 * Qué movimientos cuentan es la regla de Estadísticas (`filasDe`, la de `summarize`): fuera los ajustes de saldo, las
 * transferencias, lo de cuentas que no guardan historial y las patas de préstamo de Grupos. Así el total es el gasto del mes
 * de Estadísticas con el mismo filtro de cuentas. El mes acaba hoy, como «Este mes» en Estadísticas y Registros y como en la
 * app (decisión de Jürgen del 29-dic-2026): es lo que ya se gastó, y lo que viene tiene su propia tarjeta.
 *
 * Como en la app, solo lo mueve el filtro de cuentas (`cuenta`, `no_cuenta`): el período del Panel no, porque es «del mes».
 * Los casos de `GastoDelMesCalculoTests` están en `test/panel-tarjetas.test.ts` con los mismos números.
 */
import { linesByHead } from "../../../../shared-core/src/logic/accountLines";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { addDays, InvalidInputError } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { canonicalMerchant } from "../../../../shared-core/src/logic/merchant";
import { onScreen, type StatsContext } from "../../../../shared-core/src/logic/stats";
import { storedConversionMissing } from "../../../../shared-core/src/logic/summary";
import { round2, type AccountRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { hexColor, loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, type ToolContext } from "../../../../shared-core/src/toolCore";
import { paraEstadisticas } from "./compartido";
import { filasDe } from "./estadisticas";
import { limites, type Limites } from "./periodos";
import { calendarioDe } from "./registros";

/** Comercios con nombre; el resto va junto en «Y otros N comercios» (`GastoDelMesCalculo.comerciosVisibles`). */
export const COMERCIOS_VISIBLES = 5;
/** Cuentas con nombre; el resto, en «Otras N» (`cuentasVisibles`). */
export const CUENTAS_VISIBLES = 4;

export interface Comercio {
  /** La clave normalizada. */
  id: string;
  /** Como lo escribió la persona: la descripción del gasto más grande de ese comercio. */
  nombre: string;
  /** Cuántos gastos, sin contar devoluciones. */
  compras: number;
  /** Lo gastado, con signo, en la divisa principal. */
  monto: number;
}

export interface CuentaDelGasto {
  id: string;
  nombre: string;
  color: string | null;
  monto: number;
}

export interface GastoDelMes {
  divisa: string;
  /** Los días que cuenta: del 1 a hoy. */
  limites: Limites;
  /** El gasto del mes: la suma de todo lo de abajo. */
  total: number;
  /** Del que más al que menos; a igual monto, por nombre. */
  comercios: Comercio[];
  sin_comercio: number;
  compras_sin_comercio: number;
  /** Las cuentas con gasto, de la que más a la que menos. Una tarjeta con varias divisas es una sola. */
  cuentas: CuentaDelGasto[];
  aproximado: boolean;
  incompleto: boolean;
}

/** Lo que entra en el cálculo: el gasto de un movimiento, ya convertido y con signo. */
export interface GastoSuelto {
  nota: string | null;
  cuenta: string;
  /** Positivo un gasto, negativo su devolución. */
  gasto: number;
  aprox: number;
}

const antes = (a: { monto: number; nombre: string }, b: { monto: number; nombre: string }) => b.monto - a.monto || a.nombre.localeCompare(b.nombre, "es", { numeric: true });

/** `GastoDelMesCalculo.comercio(de:)`: la clave y el nombre, o `null` sin descripción (o si al normalizar no queda nada). */
export function comercioDe(nota: string | null | undefined): { clave: string; nombre: string } | null {
  const limpia = (nota ?? "").trim();
  if (!limpia) return null;
  const clave = canonicalMerchant(limpia);
  return clave ? { clave, nombre: limpia } : null;
}

/** `GastoDelMesCalculo.calcular`, sobre los gastos ya elegidos. `cuentas`: el nombre y el color de cada una. */
export function calcularGasto(gastos: readonly GastoSuelto[], cuentas: (id: string) => { nombre: string; color: string | null } | undefined) {
  const porComercio = new Map<string, { nombre: string; mayor: number; compras: number; monto: number }>();
  const porCuenta = new Map<string, number>();
  let [total, sinComercio, comprasSinComercio, aprox] = [0, 0, 0, 0];
  for (const g of gastos) {
    total += g.gasto;
    aprox += g.aprox;
    const compra = g.gasto > 0;
    porCuenta.set(g.cuenta, (porCuenta.get(g.cuenta) ?? 0) + g.gasto);
    const c = comercioDe(g.nota);
    if (!c) {
      sinComercio += g.gasto;
      if (compra) comprasSinComercio += 1;
      continue;
    }
    const a = porComercio.get(c.clave) ?? { nombre: c.nombre, mayor: 0, compras: 0, monto: 0 };
    a.monto += g.gasto;
    if (compra) a.compras += 1;
    if (g.gasto > a.mayor) {
      a.mayor = g.gasto;
      a.nombre = c.nombre;
    }
    porComercio.set(c.clave, a);
  }
  const comercios: Comercio[] = [...porComercio].map(([id, a]) => ({ id, nombre: a.nombre, compras: a.compras, monto: round2(a.monto) })).sort(antes);
  const lista: CuentaDelGasto[] = [...porCuenta]
    .filter(([, monto]) => Math.abs(monto) >= 0.005)
    .map(([id, monto]) => ({ id, nombre: cuentas(id)?.nombre ?? "(sin nombre)", color: cuentas(id)?.color ?? null, monto: round2(monto) }))
    .sort(antes);
  return { total: round2(total), comercios, sin_comercio: round2(sinComercio), compras_sin_comercio: comprasSinComercio, cuentas: lista, aproximado: marksApproximate(aprox, total) };
}

/** Los que se nombran y lo que queda en «Y otros N» (`comerciosArriba` y `otrosComercios`, `cuentasArriba` y `otrasCuentas`). */
export function arribaYOtros<T extends { monto: number }>(lista: readonly T[], visibles: number): { arriba: T[]; otros: { cantidad: number; monto: number } } {
  const resto = lista.slice(visibles);
  return { arriba: lista.slice(0, visibles), otros: { cantidad: resto.length, monto: round2(resto.reduce((s, x) => s + x.monto, 0)) } };
}

// ─── El filtro de cuentas ──────────────────────────────────────────────────────────────────────────────────────

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;

/** `GastoDelMesCalculo.cuentasElegibles` con el filtro de la consulta: si hay «solo estas», tiene que estar; nunca en «sin estas». */
export function filtroDeCuentas(q: URLSearchParams, cuentas: Iterable<AccountRow>): (id: string) => boolean {
  const lineas = linesByHead(cuentas);
  const lista = (k: string) => {
    const ids = (q.get(k) ?? "").split(",").filter(Boolean);
    if (ids.length > 400 || !ids.every((v) => UUID.test(v))) throw new InvalidInputError(`${k} no es válido`);
    // Una tarjeta con varias divisas se elige entera, como en Estadísticas.
    return new Set(ids.flatMap((id) => [id, ...(lineas.get(id) ?? [])]));
  };
  const [si, no] = [lista("cuenta"), lista("no_cuenta")];
  return (id) => (si.size === 0 || si.has(id)) && !no.has(id);
}

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

/** A qué cuenta va cada movimiento: la línea de una tarjeta con varias divisas, a su principal. */
export function cabezas(lookup: Lookup): (id: string) => string {
  const deLinea = new Map<string, string>();
  for (const [cabeza, lineas] of linesByHead(lookup.accounts.values())) for (const l of lineas) deLinea.set(l, cabeza);
  return (id) => deLinea.get(id) ?? id;
}

/** Los gastos del mes que pasan el filtro de cuentas, listos para `calcularGasto`. */
export function gastosDelMes(txs: readonly TxRow[], lookup: Lookup, lim: Limites, sctx: StatsContext, vale: (cuenta: string) => boolean): GastoSuelto[] {
  const cabeza = cabezas(lookup);
  return filasDe(onScreen([...txs], lookup), lookup, lim, sctx)
    .filter((f) => !f.ingreso && f.tx.account_ref !== null && vale(f.tx.account_ref))
    .map((f) => ({ nota: f.tx.note ?? null, cuenta: cabeza(f.tx.account_ref!), gasto: f.valor, aprox: f.aprox }));
}

/**
 * Los movimientos del mes con lo que hace falta para sumarlos. Es la lectura de `estadisticas.ts` (`preparar`), que no se
 * exporta (`tendencias.ts` la copia igual): si cambia allí, cámbiala aquí.
 */
async function preparar(ctx: ToolContext, lim: Limites, cal: Awaited<ReturnType<typeof calendarioDe>>) {
  const [lookup, txs] = await Promise.all([loadLookup(ctx), loadTxInRange(ctx, lim.desde, lim.hasta, cal.tz)]);
  const { code } = resolvePreferredCurrency(cal.prefs, txs.rows.map((t) => t.preferred_currency_code));
  const dias = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== code)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day ?? cal.hoy)
    .sort();
  const rates = dias.length > 0 ? await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2)) : buildRateBook([]);
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const sctx: StatsContext = { today: cal.hoy, tz: cal.tz, preferredCurrency: code, rates, groups };
  return { lookup, txs, sctx };
}

export async function gastoDelMes(todo: ToolContext, q: URLSearchParams): Promise<GastoDelMes> {
  const ctx = paraEstadisticas(todo);
  const cal = await calendarioDe(ctx);
  const lim = limites({ tipo: "mes" }, cal);
  const { lookup, txs, sctx } = await preparar(ctx, lim, cal);
  const vale = filtroDeCuentas(q, lookup.accounts.values());
  const r = calcularGasto(gastosDelMes(txs.rows, lookup, lim, sctx, vale), (id) => {
    const a = lookup.accounts.get(id);
    return a ? { nombre: a.name ?? "(sin nombre)", color: hexColor((a as { color_hex?: unknown }).color_hex) } : undefined;
  });
  return { divisa: sctx.preferredCurrency, limites: lim, ...r, incompleto: txs.truncated };
}
