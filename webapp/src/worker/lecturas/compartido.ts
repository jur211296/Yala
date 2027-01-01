/**
 * Los tres interruptores de Grupos de la app («Visibilidad», `GroupsGlobalSettingsView`): si lo compartido cuenta en el saldo,
 * en Estadísticas y en Registros. Encendidos de fábrica. Van aparte porque `loadPrefs` trae solo las tres preferencias del
 * núcleo, y el conector no los conoce: sus cifras no cambian.
 *
 * - **Saldo** (`PanelTotalAccountsLogic`): apagado, las cuentas de Grupos no suman. Solo en el total: con cuentas elegidas
 *   («solo estas») el saldo es el de ellas; ocultar cuentas no cuenta como elegir.
 * - **Estadísticas** (`BridgedTransactionFilter`): apagado, no entra ningún movimiento de un gasto o de un pago de grupo. No
 *   toca saldos ni lo gastado de un presupuesto, que lleva su propio interruptor.
 * - **Registros** (`RecordsViewModel.eligibilityRule`): apagado, esos movimientos no salen en la lista, ni la entrada de la
 *   recarga que se hizo con uno (`GroupSplitLineEntryGroupLogic`: no lleva puntero, solo la pareja).
 *
 * Si no se pueden leer, falla la lectura entera, como `soloGastosDe`: suponerlos encendidos enseñaría otra cifra que la app.
 */
import { NOT_DELETED, type YalaReader } from "../../../../shared-core/src/data";
import type { AccountRow } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";

/** `AppPreferences.Keys`. */
export const CLAVES_DE_COMPARTIDO = {
  saldo: "includeGroupsInPanelTotal",
  estadisticas: "includeGroupTransactionsInStats",
  registros: "includeGroupTransactionsInFeed",
} as const;

/** `true`: lo de tus grupos cuenta ahí. */
export type Compartido = Record<keyof typeof CLAVES_DE_COMPARTIDO, boolean>;

export async function compartidoDe(reader: YalaReader): Promise<Compartido> {
  const claves = Object.values(CLAVES_DE_COMPARTIDO);
  const filas = await reader.one<{ key: string; value: string | null }>("user_preferences", [["select", "key,value"], ["key", `in.(${claves.join(",")})`]], claves.length);
  const enciende = (k: string) => filas.find((f) => f.key === k)?.value !== "false";
  return { saldo: enciende(CLAVES_DE_COMPARTIDO.saldo), estadisticas: enciende(CLAVES_DE_COMPARTIDO.estadisticas), registros: enciende(CLAVES_DE_COMPARTIDO.registros) };
}

/** Las cuentas que suman en el saldo. `q`: el filtro de cuentas, si lo hay. */
export function sumaEnElSaldo(c: Compartido, q?: URLSearchParams): (a: Pick<AccountRow, "is_system_account">) => boolean {
  return (a) => c.saldo || !!q?.get("cuenta") || a.is_system_account !== true;
}

/** Nada que venga de un gasto ni de un pago de grupo. */
const SIN_PUNTERO: readonly [string, string][] = [["split_expense_id", "is.null"], ["split_settlement_id", "is.null"]];

/**
 * El mismo contexto, pero sus lecturas de movimientos llegan sin lo de tus grupos si «Estadísticas» está apagado. Para ingresos y
 * gastos; nunca para un saldo ni para lo gastado de un presupuesto. La unión de un gasto con sus devoluciones se lee entera: el
 * gasto de grupo sigue sin contar, pero su devolución no puede restar sola en su mes.
 */
export function paraEstadisticas(ctx: ToolContext): ToolContext {
  const leido = compartidoDe(ctx.reader);
  leido.catch(() => undefined); // si otra lectura falla antes de esperarlo, que su rechazo no quede suelto
  const con = async (tabla: string, params: [string, string][]): Promise<[string, string][]> =>
    tabla !== "tx_items" || params.some(([k]) => k === "refund_bag_id") || (await leido).estadisticas ? params : [...params, ...SIN_PUNTERO];
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.all = (async (tabla: string, params: [string, string][], max?: number) => ctx.reader.all(tabla, await con(tabla, params), max)) as YalaReader["all"];
  reader.one = (async (tabla: string, params: [string, string][], limite: number) => ctx.reader.one(tabla, await con(tabla, params), limite)) as YalaReader["one"];
  return { ...ctx, reader };
}

/** El mismo contexto, sin las cuentas de Grupos si «Saldo» está apagado: para el total de `listar_cuentas`, no para su lista. */
export function paraElSaldo(ctx: ToolContext, c: Compartido): ToolContext {
  if (c.saldo) return ctx;
  const suma = sumaEnElSaldo(c);
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.all = (async (tabla: string, params: [string, string][], max?: number) => {
    const r = await ctx.reader.all<AccountRow>(tabla, params, max);
    return tabla === "accounts" ? { ...r, rows: r.rows.filter(suma) } : r;
  }) as YalaReader["all"];
  return { ...ctx, reader };
}

/** Las recargas más recientes que se miran: van en la dirección de la consulta, que tiene un largo máximo. */
const RECARGAS = 300;

/** Las condiciones que ocultan en Registros lo de tus grupos, o ninguna si «Registros» está encendido. */
export async function ocultoEnRegistros(ctx: ToolContext): Promise<string[]> {
  if ((await compartidoDe(ctx.reader)).registros) return [];
  const filas = await ctx.reader.one<{ transfer_pair_id: string }>(
    "tx_items",
    [["select", "transfer_pair_id"], NOT_DELETED, ["split_expense_id", "not.is.null"], ["transfer_pair_id", "not.is.null"], ["order", "date.desc,sync_id.desc"]],
    RECARGAS,
  );
  const parejas = [...new Set(filas.map((f) => f.transfer_pair_id))];
  return [
    ...SIN_PUNTERO.map(([columna, vale]) => `${columna}.${vale}`),
    ...(parejas.length > 0 ? [`or(transfer_pair_id.is.null,transfer_pair_id.not.in.(${parejas.join(",")}))`] : []),
  ];
}
