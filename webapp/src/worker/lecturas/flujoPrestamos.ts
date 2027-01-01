/**
 * Los préstamos con personas en el Flujo de caja (EST-68). Port de `PrestamosEnFlujo` y de `PrestamosLogic.lineasFlujo`: lo que falta
 * devolver sale en su fecha acordada y deja de salir al saldarse. «Le presté» es dinero que entra; «Me prestó», dinero que sale.
 *
 * - Sin fecha acordada va al final del mes en curso y no suma. Una fecha de un mes ya cerrado no se proyecta. La de hoy, o la de un
 *   día de este mes que ya pasó, se espera mañana.
 * - Si la cuenta de Grupos suma en tu saldo, lo prestado ya está contado ahí y su devolución no mueve el cierre (`ya_en_el_saldo`).
 * - Un préstamo o un abono con fecha por delante mueve el saldo del día en que cae (`fechados`) si su dinero ya está en una cuenta
 *   tuya; si aún espera en la Bandeja, no se proyecta nada de él.
 *
 * Los importes de Grupos van cifrados: los trae `LectorDePrestamos` (`../prestamosDelFlujo.ts`), con la marca `is_loan` que sube la app.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { sumsInBalance } from "../../../../shared-core/src/logic/balances";
import { addDays, dayInZone, monthEnd, monthStart, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { NO_GROUP_ADJUSTMENT } from "../../../../shared-core/src/logic/groups";
import { preferredAmount } from "../../../../shared-core/src/logic/summary";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import type { Leido } from "./flujo";
import { sinPermiso } from "./bandeja";
import { pagosDePrestamo, prestamos, type PagoConElla } from "./personas";

/** Los pagos entre tú y una persona, en el grupo de ustedes dos. */
export interface PagosConPersona {
  nombre: string;
  pagos: PagoConElla[];
}
export type LectorDePrestamos = () => Promise<PagosConPersona[]>;

export interface PrestamosLeidos {
  personas: PagosConPersona[];
  /** Los registros de cada pago, por su id: los que llevan el pago y el que se aprobó desde la Bandeja. */
  registros: ReadonlyMap<string, readonly string[]>;
}

export interface FilaPrestamo {
  id: string;
  persona: string;
  sentido: "lePreste" | "mePresto";
  /** Lo que falta, en positivo y en la divisa del plan. */
  importe: number;
  aproximado: boolean;
  /** El mes en que sale. */
  mes: Day;
  /** La acordada. `null`: sin fecha, no suma. */
  fecha: Day | null;
  /** Tu saldo ya cuenta lo prestado: la devolución no lo mueve. */
  ya_en_el_saldo: boolean;
}

/** `null` si no se pudieron leer: el flujo sale sin ellos y lo dice. */
export async function leerPrestamos(ctx: ToolContext, lector: LectorDePrestamos): Promise<PrestamosLeidos | null> {
  try {
    const personas = (await lector()).filter((p) => p.pagos.some((x) => x.esPrestamo));
    if (!personas.length) return { personas, registros: new Map() };
    const [suyos, marcas] = await Promise.all([
      ctx.reader.all<{ sync_id: string; split_settlement_id: string | null }>("tx_items", [["select", "sync_id,split_settlement_id"], NOT_DELETED, ["split_settlement_id", "not.is.null"], ["order", "sync_id.asc"]]),
      marcasAprobadas(ctx),
    ]);
    const registros = new Map<string, string[]>();
    const sumar = (pago: string | null, registro: string | null) => {
      if (!pago || !registro) return;
      const lista = registros.get(pago.toLowerCase()) ?? [];
      if (!lista.includes(registro)) registros.set(pago.toLowerCase(), [...lista, registro]);
    };
    for (const t of suyos.rows) sumar(t.split_settlement_id, t.sync_id);
    for (const m of marcas) sumar(m.split_settlement_id, m.approved_transaction_ref);
    return { personas, registros };
  } catch {
    return null;
  }
}

/** Lo aprobado desde la Bandeja va sin enlace: su marca dice de qué pago es. Sin permiso para leerla, no se sabe. */
async function marcasAprobadas(ctx: ToolContext): Promise<{ split_settlement_id: string | null; approved_transaction_ref: string | null }[]> {
  try {
    const { rows } = await ctx.reader.all<{ split_settlement_id: string | null; approved_transaction_ref: string | null }>("inbox_drafts", [
      ["select", "split_settlement_id,approved_transaction_ref"],
      NOT_DELETED,
      ["status_raw", "eq.approved"],
      ["split_settlement_id", "not.is.null"],
      ["order", "sync_id.asc"],
    ]);
    return rows;
  } catch (e) {
    if (sinPermiso(e)) return [];
    throw e;
  }
}

/** Lo de cada préstamo del mes de hoy a `ultimo`, y lo que mueve el saldo por delante. */
export function prestamosEnFlujo(l: Leido, enSaldo: ReadonlySet<string> | null, ultimo: Day): { filas: FilaPrestamo[]; fechados: { mes: Day; dia: Day; importe: number }[]; aproximado: boolean } {
  const { hoy, tz, divisa, rates, lookup } = l;
  const leidos = l.prestamos;
  if (!leidos?.personas.length) return { filas: [], fechados: [], aproximado: false };
  const manana = addDays(hoy, 1);
  const fin = monthEnd(ultimo);
  const dia = (instante: string) => dayInZone(instante, tz);
  const cuenta = (ref: string | null) => lookup.accounts.get(ref ?? "");
  const suma = (ref: string | null) => {
    const a = cuenta(ref);
    return a !== undefined && sumsInBalance(a) && (enSaldo === null || enSaldo.has(a.sync_id));
  };
  const porId = new Map(l.txs.map((t) => [t.sync_id, t]));
  const registrosDe = (pago: string) => (leidos.registros.get(pago.toLowerCase()) ?? []).flatMap((id) => porId.get(id) ?? []).filter((t) => !t.balance_adjustment_type);

  const filas: FilaPrestamo[] = [];
  const fechados: { mes: Day; dia: Day; importe: number }[] = [];
  let aproximado = false;
  for (const { nombre, pagos } of leidos.personas) {
    const dePrestamo = pagosDePrestamo(pagos);
    // Por delante y con su dinero ya en una cuenta tuya. El de la cuenta de Grupos, solo, movería el saldo a medias.
    const porDelante = new Map(
      pagos
        .filter((p) => dia(p.fecha) >= manana && dePrestamo.has(p.id))
        .map((p) => [p.id, registrosDe(p.id)] as const)
        .filter(([, suyos]) => suyos.some((t) => cuenta(t.account_ref) !== undefined && cuenta(t.account_ref)!.is_system_account !== true)),
    );
    for (const t of [...porDelante.values()].flat()) {
      const d = t.date ? dia(t.date) : null;
      // Lo que no va suprimido ya está en lo que entra o sale: no se cuenta dos veces. Una devolución unida a un gasto va con las
      // suyas (`devolucionesFechadas`).
      if (d === null || d < manana || d > fin || !suma(t.account_ref) || !l.grupos.isSuppressed(t) || l.grupos.isLinkedRefund(t)) continue;
      fechados.push({ mes: monthStart(d), dia: d, importe: preferredAmount(t, divisa, rates, NO_GROUP_ADJUSTMENT)?.value ?? 0 });
      if (t.currency_code !== divisa) aproximado = true;
    }
    const cuentan = pagos.filter((p) => dia(p.fecha) < manana || !dePrestamo.has(p.id) || porDelante.has(p.id));
    for (const p of prestamos(cuentan)) {
      const presta = dia(p.fecha);
      const acordada = p.fechaAcordada === null ? null : dia(p.fechaAcordada);
      // Lo que aún no prestaste y no tiene fecha de regreso no se enseña como algo que te deben este mes.
      if (p.pendiente <= 0 || (presta >= manana && acordada === null)) continue;
      // Uno por delante no vuelve antes de salir.
      const vuelve = acordada === null ? monthEnd(hoy) : presta >= manana && acordada < presta ? presta : acordada;
      const sale = acordada === null || vuelve > hoy ? vuelve : manana;
      if (vuelve < monthStart(hoy) || vuelve > fin || sale > fin) continue;
      const importe = p.divisa === divisa ? p.pendiente : (convertOn(p.pendiente, p.divisa, divisa, utcDateKey(zonedDayStartUtc(vuelve, tz))!, rates)?.value ?? 0);
      if (acordada !== null && p.divisa !== divisa) aproximado = true;
      filas.push({
        id: p.id,
        persona: nombre,
        sentido: p.sentido,
        importe,
        aproximado: p.divisa !== divisa,
        mes: monthStart(sale),
        fecha: acordada === null ? null : vuelve,
        ya_en_el_saldo: registrosDe(p.id).some((t) => cuenta(t.account_ref)?.is_system_account === true && suma(t.account_ref)),
      });
    }
  }
  const orden = (f: FilaPrestamo) => `${f.fecha === null ? 1 : 0}|${f.fecha ?? ""}|${f.id}`;
  return { filas: filas.sort((a, b) => (orden(a) < orden(b) ? -1 : 1)), fechados, aproximado };
}
