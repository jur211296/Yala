/**
 * Lo que le sobra al puente de Grupos en tus registros (YAL-832), como `GroupBridgeLeftoverLogic.plan` de la app: gastos de
 * grupo que ya están con su cuenta y dejaron un borrador «Falta: Cuenta» de más, y «Préstamo a grupos» repetidos del mismo
 * gasto. La web solo los cuenta para avisar: quitarlos lo hace el iPhone, que escribe esas filas.
 *
 * El gasto de cada borrador sale de una columna que abre `web9_06`. Sin ella no se cuentan borradores; los préstamos, sí.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { LOAN_TO_GROUPS_NAMES } from "../../../../shared-core/src/logic/groups";
import { num } from "../../../../shared-core/src/logic/types";
import { loadLookup, type ToolContext } from "../../../../shared-core/src/toolCore";

/** De qué gasto de grupo es cada borrador (`web9_06`). */
export interface GastoDeBorrador {
  sync_id: string;
  split_expense_id: string | null;
  opt_in_personal_only: boolean | null;
  needs_user_input: string[] | null;
}

export interface PataDeGrupo {
  split_expense_id: string | null;
  account_ref: string | null;
  subcategory_ref: string | null;
  split_lines_raw: string | null;
  amount: number | string | null;
  currency_code: string | null;
}

export interface Repetidos {
  borradores: number;
  prestamos: number;
}

/** Los gastos de grupo pendientes, con el gasto del que salen. Falla sin `web9_06`. */
export function gastosDeBorradores(ctx: ToolContext, tope: number): Promise<GastoDeBorrador[]> {
  return ctx.reader.one<GastoDeBorrador>(
    "inbox_drafts",
    [
      ["select", "sync_id,split_expense_id,opt_in_personal_only,needs_user_input"],
      NOT_DELETED,
      ["status_raw", "eq.pending"],
      ["source_type_raw", "eq.groupExpense"],
      ["split_expense_id", "not.is.null"],
      ["order", "created_at.desc,sync_id.asc"],
    ],
    tope,
  );
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Una pata que el puente lleva aparte: la de una línea o la cobrada de una venta (`isDerivedMarker`, `isCollected`). */
export function vaAparte(raw: string | null | undefined): boolean {
  if (!raw) return false;
  try {
    const o = JSON.parse(raw) as Record<string, unknown> | null;
    if (!o || typeof o !== "object" || o.of == null || o.l != null || typeof o.v !== "number" || o.v < 1) return false;
    return o.v > 1 || (typeof o.of === "string" && UUID_RE.test(o.of));
  } catch {
    return false;
  }
}

/** La regla, sin lecturas. `cuentas`: si cada cuenta es de sistema; una pata sin cuenta conocida no participa. */
export function contarRepetidos(patas: readonly PataDeGrupo[], borradores: readonly GastoDeBorrador[], cuentas: ReadonlyMap<string, boolean>, esPrestamo: (subcategoria: string | null) => boolean): Repetidos {
  const conRegistro = new Set<string>();
  const prestamos = new Map<string, Map<string, number>>();
  for (const p of patas) {
    const deSistema = p.account_ref ? cuentas.get(p.account_ref.toLowerCase()) : undefined;
    if (!p.split_expense_id || deSistema === undefined || vaAparte(p.split_lines_raw)) continue;
    const gasto = p.split_expense_id.toLowerCase();
    if (!deSistema) {
      conRegistro.add(gasto);
      continue;
    }
    const importe = num(p.amount);
    if (importe === null || !esPrestamo(p.subcategory_ref)) continue;
    const iguales = prestamos.get(gasto) ?? new Map<string, number>();
    const clave = `${p.account_ref!.toLowerCase()}|${p.currency_code}|${Math.round(importe * 100)}`;
    iguales.set(clave, (iguales.get(clave) ?? 0) + 1);
    prestamos.set(gasto, iguales);
  }
  return {
    borradores: borradores.filter(
      (b) => b.split_expense_id && b.opt_in_personal_only !== true && (b.needs_user_input ?? []).includes("account") && conRegistro.has(b.split_expense_id.toLowerCase()),
    ).length,
    // Con importes distintos no se sabe cuál es el viejo: ese gasto no se cuenta.
    prestamos: [...prestamos.values()].reduce((n, iguales) => n + (iguales.size === 1 ? [...iguales.values()][0]! - 1 : 0), 0),
  };
}

/** `/api/bandeja/repetidos`. */
export async function repetidosDeGrupo(ctx: ToolContext): Promise<Repetidos> {
  const [{ rows }, borradores] = await Promise.all([
    ctx.reader.all<PataDeGrupo & { sync_id: string }>("tx_items", [
      ["select", "sync_id,split_expense_id,account_ref,subcategory_ref,split_lines_raw,amount,currency_code"],
      NOT_DELETED,
      ["split_expense_id", "not.is.null"],
      ["split_settlement_id", "is.null"],
      ["order", "sync_id.asc"],
    ]),
    gastosDeBorradores(ctx, 200).catch(() => [] as GastoDeBorrador[]),
  ]);
  if (rows.length === 0) return { borradores: 0, prestamos: 0 };
  const lookup = await loadLookup(ctx);
  const cuentas = new Map([...lookup.accounts.values()].map((a) => [a.sync_id.toLowerCase(), a.is_system_account === true]));
  const nombres = new Set(LOAN_TO_GROUPS_NAMES);
  const deLoan = new Set([...lookup.subcategories.values()].filter((s) => nombres.has((s.name ?? "").trim().toLowerCase())).map((s) => s.sync_id.toLowerCase()));
  return contarRepetidos(rows, borradores, cuentas, (s) => !!s && deLoan.has(s.toLowerCase()));
}
