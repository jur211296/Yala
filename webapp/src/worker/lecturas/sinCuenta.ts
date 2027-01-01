/**
 * Los registros que se quedaron sin cuenta (PANEL-34), para el aviso del Panel: `OrphanedRecordsLogic.isOrphan` de la app. No suman en
 * el saldo ni en los gastos, y nada más lo dice.
 *
 * Cuentan los que no apuntan a ninguna cuenta y los que apuntan a una ELIMINADA. Una que no existe en la nube todavía no: el iPhone
 * puede estar subiéndola. Los de un grupo se arreglan en el iPhone, que sabe qué parte salió de una cuenta tuya. La misma regla que
 * `web_orphan_inventory` (web9_30), que es la que los mueve (`escrituraSinCuenta.ts`).
 */
import { NOT_DELETED, type YalaReader } from "../../../../shared-core/src/data";
import { loadLookup, type ToolContext } from "../../../../shared-core/src/toolCore";

export async function contarSinCuenta({ reader }: Pick<ToolContext, "reader">): Promise<number> {
  const borradas = (await reader.all<{ sync_id: string }>("accounts", [["select", "sync_id"], ["deleted", "is.true"], ["order", "sync_id.asc"]])).rows.map((a) => a.sync_id);
  const filas = await reader.all<{ sync_id: string }>("tx_items", [
    ["select", "sync_id"],
    NOT_DELETED,
    borradas.length === 0 ? ["account_ref", "is.null"] : ["or", `(account_ref.is.null,account_ref.in.(${borradas.join(",")}))`],
    ["split_expense_id", "is.null"],
    ["split_settlement_id", "is.null"],
    ["split_group_zone_id", "is.null"],
    ["order", "sync_id.asc"],
  ]);
  return filas.rows.length;
}

/**
 * El mismo contexto, sin los movimientos que no tienen una cuenta: lo que entra y sale del Panel los deja fuera, como la app y como
 * Estadísticas (`onScreen`). La unión de un gasto con sus devoluciones se lee entera: no suma, dice cuánto queda del gasto.
 */
export function soloConCuenta(ctx: ToolContext): ToolContext {
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.all = (async (tabla: string, params: [string, string][], max?: number) => {
    if (tabla !== "tx_items" || params.some(([k]) => k === "refund_bag_id")) return ctx.reader.all(tabla, params, max);
    const [r, { accounts }] = await Promise.all([ctx.reader.all<{ account_ref?: string | null }>(tabla, params, max), loadLookup(ctx)]);
    return { ...r, rows: r.rows.filter((t) => t.account_ref === undefined || (t.account_ref !== null && accounts.has(t.account_ref))) };
  }) as YalaReader["all"];
  return { ...ctx, reader };
}
