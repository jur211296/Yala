/**
 * El gasto del que un ingreso es devolución, para `apuntar_movimiento` con `devolucion_de` (propuesta E, YAL-932): «registra que
 * Ana me yapeó 30 del delivery». Lo nombra la persona, por su id o con palabras; aquí no se adivina nada por el monto ni por la
 * fecha, y con varios que encajan decide ella.
 *
 * Se ofrecen los mismos gastos que en «Elige el gasto» de la app (`ElegirGastoLogic.seOfrece`) y de la web
 * (`webapp/src/worker/lecturas/elegirGasto.ts`): dinero que salió de una cuenta propia, sin ajustes, transferencias, grupos,
 * préstamos ni ventas que se están devolviendo. La app lo vuelve a comprobar al recoger el borrador.
 */
import { COLUMNS, NOT_DELETED } from "./data";
import { InvalidInputError, txDay, type Day } from "./logic/dates";
import { categoryOf, type Lookup } from "./logic/lookup";
import { txKindOf } from "./logic/summary";
import { num, round2, type TxRow } from "./logic/types";
import { loadRepaymentSales, sanitizeSearch, txTitle, type ToolContext } from "./toolCore";

/** Un gasto entre los que elegir. */
export interface ExpenseOption {
  id: string;
  nombre: string | null;
  fecha: Day | null;
  /** En positivo, en su divisa. */
  importe: number;
  divisa: string;
  categoria: string | null;
  cuenta: string | null;
}

/** Los que se enseñan para elegir, los más recientes. */
export const MAX_EXPENSE_OPTIONS = 10;
/** Cuántos se leen: los que no son gastos corrientes (una venta, una cuenta de grupo) se quitan después. */
const READ = 50;

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ORDINARY: [string, string][] = ["balance_adjustment_type", "transfer_pair_id", "split_expense_id", "split_settlement_id", "split_group_zone_id"].map(
  (c) => [c, "is.null"],
);

const plain = (text: string) => text.normalize("NFD").replace(/\p{M}/gu, "").toLocaleLowerCase("es");

/** Los ids de las filas cuyo nombre contiene el texto, sin mirar tildes ni mayúsculas. */
function named(rows: Iterable<{ sync_id: string; name: string | null }>, text: string): string[] {
  return [...rows].filter((r) => plain(r.name ?? "").includes(plain(text))).map((r) => r.sync_id);
}

/**
 * Los gastos que encajan con lo que dijo la persona, del más reciente al más antiguo; `more` si hay más de los que se enseñan.
 * Ninguno es un error de entrada: nunca devuelve una lista vacía.
 */
export async function findRefundedExpense(ctx: ToolContext, lookup: Lookup, mention: string, tz: string): Promise<{ options: ExpenseOption[]; more: boolean }> {
  const byId = UUID_RE.test(mention);
  const params: [string, string][] = [["select", COLUMNS.tx], NOT_DELETED, ["date", "not.is.null"], ["amount", "lt.0"], ...ORDINARY, ["order", "date.desc,sync_id.desc"]];
  if (byId) {
    params.push(["sync_id", `eq.${mention.toLowerCase()}`]);
  } else {
    const text = sanitizeSearch(mention);
    if (!text) throw new InvalidInputError("devolucion_de tiene que ser el id de un gasto o palabras de su nota o su categoría.");
    const categories = named(lookup.categories.values(), text);
    const subcategories = named(lookup.subcategories.values(), text);
    const any = [`note.ilike."*${text}*"`];
    if (categories.length > 0) any.push(`category_ref.in.(${categories.join(",")})`);
    if (subcategories.length > 0) any.push(`subcategory_ref.in.(${subcategories.join(",")})`);
    params.push(["or", `(${any.join(",")})`]);
  }
  const [rows, sales] = await Promise.all([ctx.reader.one<TxRow>("tx_items", params, READ), loadRepaymentSales(ctx)]);
  const lent = new Set(sales.map((s) => s.sync_id));
  const expenses = rows.filter((t) => {
    const amount = num(t.amount);
    if (amount === null || amount >= 0 || txKindOf(t, categoryOf(lookup, t)) !== "gasto") return false;
    if (t.account_ref && lookup.accounts.get(t.account_ref)?.is_system_account === true) return false;
    return !(t.scheduled_payment_ref && lent.has(t.scheduled_payment_ref));
  });
  if (expenses.length === 0) {
    throw new InvalidInputError(
      byId
        ? "Ese id no es de un gasto que pueda recibir devoluciones. No valen los ingresos, las transferencias, los préstamos ni los gastos de grupo."
        : `No hay ningún gasto que encaje con «${mention}». Búscalo con buscar_movimientos y usa su id en devolucion_de.`,
    );
  }
  const options = expenses.slice(0, MAX_EXPENSE_OPTIONS).map((t): ExpenseOption => ({
    id: t.sync_id,
    nombre: txTitle(t, lookup),
    fecha: txDay(t, tz),
    importe: round2(-(num(t.amount) ?? 0)),
    divisa: (t.currency_code ?? "USD").toUpperCase(),
    categoria: categoryOf(lookup, t)?.name ?? null,
    cuenta: (t.account_ref && lookup.accounts.get(t.account_ref)?.name) || null,
  }));
  return { options, more: expenses.length > MAX_EXPENSE_OPTIONS || rows.length === READ };
}
