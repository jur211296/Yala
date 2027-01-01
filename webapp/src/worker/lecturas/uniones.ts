/**
 * Un gasto y sus devoluciones, como los enseñan la fila y el detalle de un registro (YAL-931). Es `UnionDelGasto` del iPhone: el gasto
 * lleva «Mi parte», la devolución nombra su gasto, y las cifras salen del mismo ajuste que Estadísticas (`refundsOnly`).
 *
 * - Un segundo gasto de la misma unión cuenta entero, como uno suelto: sin marca.
 * - Un gasto de grupo se ve como siempre: su «Mi parte» es la del grupo. Su devolución sí lo nombra.
 * - Una devolución cuyo gasto aún no llegó se ve como antes.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { addDays, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { buildGroupAdjustment } from "../../../../shared-core/src/logic/groups";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { num, type TxRow } from "../../../../shared-core/src/logic/types";
import { loadGroupAdjustment, loadRates, type ToolContext } from "../../../../shared-core/src/toolCore";

/** Lo que una fila dice de su unión: una de las dos, o ninguna. */
export interface MarcaDeUnion {
  /** Un gasto con devoluciones: lo que te queda, en su moneda. Negativo, si te devolvieron de más. */
  mi_parte?: { importe: number; aprox: boolean };
  /** Una devolución: de qué gasto es. `nombre` en `null`: el gasto no tiene nota ni categoría. */
  devolucion?: { gasto: string; nombre: string | null };
}

/** Una devolución en la lista de su gasto. */
export interface DevolucionDelGasto {
  id: string;
  nombre: string | null;
  fecha: Day | null;
  cuenta: string | null;
  /** En la moneda del gasto. */
  importe: number;
  aprox: boolean;
  /** Lo que llegó, si fue en otra moneda. */
  original: { importe: number; divisa: string } | null;
}

/** «Mi parte» en el detalle del gasto, en su moneda. */
export interface MiParteDelGasto {
  total: number;
  devuelto: number;
  devuelto_aprox: boolean;
  mi_parte: number;
  mi_parte_aprox: boolean;
  /** Lo que te devolvieron por encima de lo que pagaste; 0 si no se pasa. */
  de_mas: number;
  de_mas_aprox: boolean;
  /** De la más antigua a la más nueva. */
  devoluciones: DevolucionDelGasto[];
}

/** Por debajo de medio céntimo no es de más (`BolsaDelGastoLogic.Resumen.superaElGasto`). */
const MINIMO = 0.005;
const POR_PETICION = 50;
const importeDe = (t: TxRow) => num(t.amount) ?? 0;
const monedaDe = (t: TxRow) => (t.currency_code ?? "USD").toUpperCase();
const esDeUnion = (t: TxRow) => !!t.refund_bag_id && !t.balance_adjustment_type;
const instante = (t: TxRow) => Date.parse(t.date ?? t.local_day ?? "") || Infinity;
/** La nota y, sin nota, la subcategoría o la categoría (`tituloDe` en la página). */
const nombreDe = (t: TxRow, lookup: Lookup): string | null => t.note || (t.subcategory_ref && lookup.subcategories.get(t.subcategory_ref)?.name) || categoryOf(lookup, t)?.name || null;

/** Todas las filas vivas de esas uniones, en todo el historial. */
async function filasDeUniones(ctx: ToolContext, filas: readonly TxRow[]): Promise<TxRow[]> {
  const bolsas = [...new Set(filas.filter(esDeUnion).map((t) => t.refund_bag_id!))];
  const tandas = Array.from({ length: Math.ceil(bolsas.length / POR_PETICION) }, (_, i) => bolsas.slice(i * POR_PETICION, (i + 1) * POR_PETICION));
  const leidas = await Promise.all(
    tandas.map((b) => ctx.reader.all<TxRow>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, ["refund_bag_id", `in.(${b.map((x) => JSON.stringify(x)).join(",")})`], ["order", "sync_id.asc"]])),
  );
  return leidas.flatMap((r) => r.rows).filter(esDeUnion);
}

/** Las uniones de `filas` y el ajuste con que cuentan. `null` si ninguna tiene: no se pide nada. */
async function leer(ctx: ToolContext, filas: readonly TxRow[], lookup: Lookup) {
  const suyas = filas.filter(esDeUnion);
  if (suyas.length === 0) return null;
  const [todas, ajuste] = await Promise.all([filasDeUniones(ctx, suyas), loadGroupAdjustment(ctx, suyas, lookup, buildRateBook([])).then((g) => g.refundsOnly)]);
  return { todas, ajuste, gastos: new Map(todas.filter((t) => ajuste.isRefundedExpense(t)).map((t) => [t.refund_bag_id!, t])) };
}

/** La marca de cada fila que la lleva, por su id. */
export async function marcasDeUnion(ctx: ToolContext, filas: readonly TxRow[], lookup: Lookup): Promise<Map<string, MarcaDeUnion>> {
  const out = new Map<string, MarcaDeUnion>();
  const u = await leer(ctx, filas, lookup);
  if (!u) return out;
  for (const t of filas.filter(esDeUnion)) {
    if (u.ajuste.isRefundedExpense(t)) {
      if (t.split_expense_id) continue;
      const importe = -(u.ajuste.amount(t) ?? 0) || 0;
      out.set(t.sync_id, { mi_parte: { importe, aprox: marksApproximate(u.ajuste.approximateNativeMagnitude(t), importe) } });
    } else if (u.ajuste.isLinkedRefund(t)) {
      const gasto = u.gastos.get(t.refund_bag_id!);
      if (gasto) out.set(t.sync_id, { devolucion: { gasto: gasto.sync_id, nombre: nombreDe(gasto, lookup) } });
    }
  }
  return out;
}

/** Las filas de la página con su marca puesta. `de`: la fila leída de cada una. */
export async function conMarcas<T extends { id: string }>(ctx: ToolContext, movimientos: readonly T[], de: readonly TxRow[], lookup: Lookup): Promise<(T & MarcaDeUnion)[]> {
  const marcas = await marcasDeUnion(ctx, de, lookup);
  return movimientos.map((m) => ({ ...m, ...marcas.get(m.id) }));
}

/** Lo que el detalle enseña de la unión: la cuenta del gasto o, en una devolución, el día de su gasto. `null`: nada. */
export async function unionDelDetalle(ctx: ToolContext, tx: TxRow, lookup: Lookup, tz: string): Promise<{ mi_parte?: MiParteDelGasto; gasto?: { id: string; fecha: Day | null } } | null> {
  const u = await leer(ctx, [tx], lookup);
  const gasto = u?.gastos.get(tx.refund_bag_id!);
  if (!u || !gasto) return null;
  if (u.ajuste.isLinkedRefund(tx)) return { gasto: { id: gasto.sync_id, fecha: txDay(gasto, tz) } };
  if (gasto.sync_id !== tx.sync_id || gasto.split_expense_id) return null;

  const suyas = u.todas.filter((t) => u.ajuste.isLinkedRefund(t)).sort((a, b) => instante(a) - instante(b) || (a.sync_id < b.sync_id ? -1 : 1));
  const dias = suyas.filter((t) => monedaDe(t) !== monedaDe(gasto)).flatMap((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day ?? []).sort();
  const tasas = dias.length > 0 ? await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2)) : buildRateBook([]);
  let duda = 0;
  const devoluciones = suyas.map((t): DevolucionDelGasto => {
    // Cada una sola con su gasto: lo que baja de él es lo que vale en su moneda.
    const sola = buildGroupAdjustment([gasto, t], lookup.accounts, lookup.subcategories, tasas).refundsOnly;
    const aprox = sola.approximateNativeMagnitude(gasto);
    duda += aprox;
    const otra = monedaDe(t) !== monedaDe(gasto);
    return {
      id: t.sync_id,
      nombre: nombreDe(t, lookup),
      fecha: txDay(t, tz),
      cuenta: (t.account_ref && lookup.accounts.get(t.account_ref)?.name) || null,
      importe: otra ? (sola.amount(gasto) ?? 0) - importeDe(gasto) : importeDe(t),
      aprox: aprox > 0,
      original: otra ? { importe: importeDe(t), divisa: monedaDe(t) } : null,
    };
  });
  const total = -importeDe(gasto);
  const mia = -(u.ajuste.amount(gasto) ?? 0) || 0;
  const devuelto = total - mia;
  const deMas = -mia >= MINIMO ? -mia : 0;
  return {
    mi_parte: {
      total,
      devuelto,
      devuelto_aprox: marksApproximate(duda, devuelto),
      mi_parte: mia,
      mi_parte_aprox: marksApproximate(duda, mia),
      de_mas: deMas,
      de_mas_aprox: deMas > 0 && marksApproximate(duda, deMas),
      devoluciones,
    },
  };
}

/** Las devoluciones de los gastos elegidos, para esconderlas con ellos mientras espera su borrado. */
export async function devolucionesDe(ctx: ToolContext, ids: readonly string[], lookup: Lookup): Promise<string[]> {
  const propias: TxRow[] = [];
  for (let i = 0; i < ids.length; i += 200) {
    const { rows } = await ctx.reader.all<TxRow>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, ["sync_id", `in.(${ids.slice(i, i + 200).join(",")})`], ["amount", "lt.0"], ["order", "sync_id.asc"]]);
    propias.push(...rows);
  }
  const u = await leer(ctx, propias, lookup);
  if (!u) return [];
  const elegidos = new Set(ids);
  const bolsas = new Set([...u.gastos].filter(([, g]) => elegidos.has(g.sync_id)).map(([b]) => b));
  return u.todas.filter((t) => bolsas.has(t.refund_bag_id!) && u.ajuste.isLinkedRefund(t) && !elegidos.has(t.sync_id)).map((t) => t.sync_id);
}
