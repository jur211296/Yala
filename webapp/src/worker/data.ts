/**
 * Lo que la web lee de la nube, siempre con el token de SOLO LECTURA de la sesión (rol `yala_mcp_reader`).
 *
 * Los cálculos son los del núcleo compartido tal cual (`shared-core/src/toolCore.ts`): los mismos que usan el conector
 * de Claude y Yala IA, con paridad contra Swift (decisión R1). La web no suma filas por su cuenta: si lo hiciera, sus
 * cifras acabarían sin cuadrar con las del iPhone (divisas, reembolsos, ajustes de grupos).
 *
 * Lecturas propias: la Bandeja (`inbox_drafts`, en `lecturas/bandeja.ts`), y los movimientos
 * enlazados a un pago, para marcar «Ya pagado» con la regla del iPhone (`paid.ts`).
 */
import { NOT_DELETED, YalaReader } from "../../../shared-core/src/data";
import { COLUMNS } from "../../../shared-core/src/data";
import { addDays, addMonths, dayInZone, InvalidInputError, monthStart, zonedDayStartUtc } from "../../../shared-core/src/logic/dates";
import { lineNode, resolveLines } from "../../../shared-core/src/logic/accountLines";
import { skipKey, skippedKeys, upcomingPayments, withLinkedDays, type ScheduleRow } from "../../../shared-core/src/logic/schedule";
import {
  firstWeekday,
  loadLookup,
  loadPrefs,
  loadRates,
  resolvePreferredCurrency,
  todayUtcKey,
  TOOL_CORES,
  zoneOf,
  type ToolContext,
  type ToolCore,
} from "../../../shared-core/src/toolCore";
import { UPCOMING_DAYS } from "../../../shared-core/src/webCore";
import { compartidoDe, paraElSaldo, paraEstadisticas } from "./lecturas/compartido";
import { distribucionDelMes } from "./lecturas/estadisticas";
import { proximoCobro } from "./lecturas/pagos";
import { listaDePresupuestos } from "./lecturas/presupuestos";
import { contarSinCuenta, soloConCuenta } from "./lecturas/sinCuenta";
import { chargeKey, paidCharges, type LinkedTx } from "./paid";
import type { Env } from "./env";
import type { Fetcher } from "./egress";

export { InvalidInputError };

/** Tope de filas por consulta para la web: responde mientras alguien mira la pantalla. */
const WEB_MAX_ROWS = 10_000;

function core(name: string): ToolCore {
  const c = TOOL_CORES.find((t) => t.name === name);
  if (!c) throw new Error(`shared-core: falta ${name}`);
  return c;
}

/**
 * `apariencia`: la web pide además el ícono y el color de cuentas, categorías y subcategorías, y la necesidad de cada
 * registro (lote 2 de «Yala web como la app»). Es la única diferencia con el contexto del conector y del gateway.
 */
export function toolContext(env: Env, fetcher: Fetcher, access: string, now: Date): ToolContext {
  const reader = new YalaReader(env, access, fetcher, WEB_MAX_ROWS);
  return { reader, env, now, apariencia: true };
}

/** El mismo lector, pero lo que se pide igual dos veces se lee una: las piezas del Panel comparten casi todo. */
function sinRepetir(ctx: ToolContext): ToolContext {
  const leidas = new Map<string, Promise<unknown>>();
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.all = ((...args: Parameters<YalaReader["all"]>) => {
    const clave = JSON.stringify(args);
    const p = leidas.get(clave) ?? ctx.reader.all(...args);
    leidas.set(clave, p);
    return p;
  }) as YalaReader["all"];
  return { ...ctx, reader };
}

/**
 * El Panel: saldos de hoy, entradas y salidas del mes, los últimos cinco registros y las primeras categorías de Distribución,
 * con la misma cuenta que Estadísticas. Si esa última falla, el resto sale igual (`null`).
 *
 * Los interruptores de Grupos (`compartido.ts`): con «saldo» apagado sus cuentas siguen en la lista y no en el total; con
 * «Estadísticas» apagado, el mes va sin ellos. `ultimos` va siempre entero: la página solo mira si hay algún registro.
 *
 * `sin_cuenta`: cuántos registros se quedaron sin cuenta, para su aviso (PANEL-34). El mes tampoco los cuenta, como la app. Si no se pueden contar, ninguno.
 */
export async function panel(ctx: ToolContext) {
  const c = sinRepetir(ctx);
  const [cuentas, saldo, mes, ultimos, distribucion, sin_cuenta] = await Promise.all([
    core("listar_cuentas").run(c, {}),
    compartidoDe(c.reader).then((x) => (x.saldo ? null : core("listar_cuentas").run(paraElSaldo(c, x), {}))),
    core("resumen_periodo").run(soloConCuenta(paraEstadisticas(c)), { periodo: "mes_actual", top: 5 }),
    core("buscar_movimientos").run(c, { limite: 5 }),
    distribucionDelMes(c).catch(() => null),
    contarSinCuenta(c).catch(() => 0),
  ]);
  const lista = (await conTarjetas(c, cuentas)) as object;
  return { cuentas: saldo ? { ...lista, total: (saldo as { total: unknown }).total } : lista, mes, ultimos, distribucion, sin_cuenta };
}

/**
 * A cada línea de una tarjeta con varias divisas, `linea_de`: el id de su tarjeta. Con eso Nuevo registro sabe a qué línea lleva
 * elegir dólares. Las cuentas ya se leyeron para los saldos: es la misma lectura.
 */
async function conTarjetas(c: ToolContext, r: unknown): Promise<unknown> {
  const lista = (r as { cuentas?: { id: string }[] }).cuentas;
  if (!lista) return r;
  const { accounts } = await loadLookup(c);
  const roles = resolveLines([...accounts.values()].map(lineNode));
  const cuentas = lista.map((x) => {
    const rol = roles.get(x.id.toLowerCase());
    return rol?.kind === "line" ? { ...x, linea_de: rol.principalId } : x;
  });
  return { ...(r as object), cuentas };
}

/**
 * Pagos planificados (lote 2): próximos cobros de 30 días y suscripciones. Lote 2b: cada cobro dice si ya está pagado
 * (`pagado`, regla del iPhone en `paid.ts`), y «Por pagar» (`total_gastos`) deja fuera lo pagado. `pagados` cuenta los
 * cobros marcados de la lista.
 *
 * «Por pagar» del Panel y de Pagos NO sale de aquí, sino del mes (`lecturas/pagos.ts`, YAL-823): esta lectura queda para las
 * suscripciones de Estadísticas y los avisos al pie.
 *
 * Es `webCore.pagos` con una sola lectura de `scheduled_payments` compartida por la lista y las marcas (dos lecturas
 * podían ver filas distintas si entraba un cambio entre una y otra). «Por pagar» se calcula con el mismo `upcomingPayments`
 * dando lo pagado por saltado: así redondea una sola vez, como antes (restar importes ya redondeados podía mover un
 * céntimo).
 */
export async function pagos(ctx: ToolContext) {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zone = await zoneOf(ctx, {}, prefsP);
  const tz = zone.tz;
  const today = dayInZone(ctx.now, tz);
  const todayUtc = todayUtcKey(ctx);
  const until = addDays(today, UPCOMING_DAYS - 1);
  const months: string[] = [];
  for (let mo = monthStart(today); mo <= until; mo = addMonths(mo, 1)) months.push(mo);
  const from = zonedDayStartUtc(addDays(months[0]!, -1), tz).toISOString();
  const to = zonedDayStartUtc(addDays(addMonths(months[months.length - 1]!, 1), 1), tz).toISOString();
  const [payments, linked, lookup, rates, prefs] = await Promise.all([
    ctx.reader.all<ScheduleRow>("scheduled_payments", [["select", COLUMNS.scheduledCalendar], NOT_DELETED, ["order", "sync_id.asc"]]),
    // Un día de margen a cada lado: el día exacto lo decide `txDay` (con `local_day` si el teléfono lo mandó).
    ctx.reader.all<LinkedTx>("tx_items", [
      ["select", "scheduled_payment_ref,date,local_day"],
      NOT_DELETED,
      ["scheduled_payment_ref", "not.is.null"],
      ["and", `(date.gte."${from}",date.lt."${to}")`],
      ["order", "sync_id.asc"],
    ]),
    loadLookup(ctx),
    loadRates(ctx, todayUtc),
    prefsP,
  ]);
  const fw = firstWeekday(prefs, {});
  const preferred = resolvePreferredCurrency(prefs, payments.rows.map((p) => p.currency_code));
  const sctx = { today, todayUtc, tz, preferredCurrency: preferred.code, rates, days: UPCOMING_DAYS, firstWeekday: fw };
  const filas = withLinkedDays(payments.rows, linked.rows, tz);
  const base = upcomingPayments(filas, lookup, sctx);
  const paid = paidCharges(filas, linked.rows, months, tz, fw);

  // Lo pagado, como si estuviera saltado: lo que queda es «Por pagar».
  const paidDays = new Map<string, string[]>();
  for (const key of paid) {
    const [id, day] = key.split("|") as [string, string];
    paidDays.set(id, [...(paidDays.get(id) ?? []), skipKey(day, tz)]);
  }
  const pendingRows = filas.map((p) => {
    const extra = paidDays.get(p.sync_id.toLowerCase());
    return extra ? { ...p, skipped_dates_raw: [...skippedKeys(p), ...extra] } : p;
  });
  const pending = upcomingPayments(pendingRows, lookup, sctx);

  const proximos = base.proximos.map((c) => ({ ...c, pagado: paid.has(chargeKey(c.id, c.dia)) }));
  // «Próximo» de una suscripción: la primera fecha desde hoy sin saltar ni pagar. El núcleo, sin ninguna en 30 días, caía en
  // `next_due_date`, que puede ser una fecha pasada (una saltada, por ejemplo): lote 8 de la auditoría del 16-dic-2026.
  const porId = new Map(filas.map((p) => [p.sync_id.toLowerCase(), p]));
  const suscripciones = base.suscripciones.map((s) => {
    const p = porId.get(s.id.toLowerCase());
    return p ? { ...s, proximo_cobro: proximoCobro(p, today, tz, fw, paid) } : s;
  });
  return {
    zona_horaria: tz,
    ...base,
    proximos,
    suscripciones,
    total_gastos: pending.total_gastos,
    pagados: proximos.filter((c) => c.pagado).length,
    incompleto: payments.truncated || linked.truncated,
  };
}

/**
 * Presupuestos (lote 2b): todos, activos e inactivos, en su período actual, con `estado_presupuestos` tal cual. Lote 9 de la
 * auditoría del 16-dic-2026: además `hoy` en la zona guardada, favoritos y regla del límite, en el orden de la app
 * (`lecturas/presupuestos.ts`).
 */
export async function presupuestos(ctx: ToolContext, q?: URLSearchParams) {
  return listaDePresupuestos(ctx, q);
}

export async function categorias(ctx: ToolContext) {
  return core("listar_categorias").run(ctx, {});
}
