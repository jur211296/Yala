/**
 * «Tu saldo» y «Tu dinero» de un período, para la cifra grande de Estadísticas y Registros (PANEL-14). Port de `StatsMoneyTodayLogic`:
 * los de hoy o, si el período ya terminó, los de su cierre: lo que había en las cuentas ese día, al tipo de cambio de hoy.
 *
 * Solo los mueve el filtro de cuentas (`cuenta`, `no_cuenta`), y son los de `/api/cuentas`: con un período que corre dan lo mismo.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { computeBalances, sumsInBalance, type BalanceTx } from "../../../../shared-core/src/logic/balances";
import { InvalidInputError, type Day } from "../../../../shared-core/src/logic/dates";
import type { AccountRow } from "../../../../shared-core/src/logic/types";
import { loadRates, resolvePreferredCurrency, todayUtcKey, type ToolContext } from "../../../../shared-core/src/toolCore";
import { compartidoDe, sumaEnElSaldo } from "./compartido";
import { eleccionesDe, esDinero } from "./cuentas";
import { filtroDeCuentas } from "./panel";
import { leerPeriodo, limites } from "./periodos";
import { calendarioDe } from "./registros";

export interface CifraDeCuentas {
  divisa: string;
  /** Hasta qué día cuenta: hoy o el último del período. */
  al: Day;
  /** El período ya terminó: es lo que había al cierre. */
  cerrado: boolean;
  saldo: { importe: number; aproximado: boolean };
  /** `null`: ninguna cuenta queda fuera y es el mismo importe. */
  dinero: { importe: number; aproximado: boolean } | null;
  incompleto: boolean;
}

const POR_ID: [string, string] = ["order", "sync_id.asc"];

/** `GET /api/cuentas/cifra?periodo=…&cuenta=…&no_cuenta=…`. */
export async function cifraDeCuentas(ctx: ToolContext, q: URLSearchParams): Promise<CifraDeCuentas> {
  const periodo = leerPeriodo(q.get("periodo") || "mes");
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const [cal, filas, txs, rates, { elegidas }, compartido] = await Promise.all([
    calendarioDe(ctx),
    ctx.reader.all<AccountRow>("accounts", [["select", COLUMNS.accountsLook], NOT_DELETED, POR_ID]),
    ctx.reader.all<BalanceTx>("tx_items", [["select", COLUMNS.txBalance], NOT_DELETED, ["account_ref", "not.is.null"], POR_ID]),
    loadRates(ctx, todayUtcKey(ctx)),
    eleccionesDe(ctx.reader),
    compartidoDe(ctx.reader),
  ]);
  const todas = filas.rows;
  const divisa = resolvePreferredCurrency(cal.prefs, todas.map((a) => a.currency_code)).code;
  const { hasta } = limites(periodo, cal);
  const cerrado = hasta < cal.hoy;
  const al = cerrado ? hasta : cal.hoy;
  const de = (cuentas: AccountRow[]) => {
    const { importe, aproximado } = computeBalances(cuentas, txs.rows, divisa, rates, { incluirArchivadas: true, todayUtc: todayUtcKey(ctx), today: al, tz: cal.tz }).total;
    return { importe, aproximado };
  };
  const vale = filtroDeCuentas(q, todas);
  const suma = sumaEnElSaldo(compartido, q);
  const suman = todas.filter((a) => sumsInBalance(a) && suma(a) && vale(a.sync_id));
  const usables = suman.filter((a) => esDinero(a, todas, elegidas));
  return { divisa, al, cerrado, saldo: de(suman), dinero: usables.length === suman.length ? null : de(usables), incompleto: txs.truncated };
}
