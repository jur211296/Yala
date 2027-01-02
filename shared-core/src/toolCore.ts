/**
 * Núcleo de las seis herramientas de lectura del conector: qué leen y qué calculan, SIN el esquema de entrada.
 *
 * Vive en `shared-core/` porque lo usan tres Workers: el conector (`mcp/src/tools.ts`, que les pone su esquema de `zod`
 * para el SDK de MCP), el gateway de Yala, que las ofrece a Yala IA en modo nube (`gateway/src/ai/explore/`), y Yala web
 * (`webapp/`). Por eso este fichero y todo lo que importa no pueden depender de ningún paquete: se importan por ruta
 * relativa y cada CI solo instala sus propias dependencias. Lo vigilan `gateway/test/ai.explore.test.ts` y
 * `mcp/test/shared-core-parity.test.ts`.
 *
 * Reglas de diseño que vienen de los criterios de revisión de Anthropic y no se relajan:
 * - Devuelven resultados YA CALCULADOS, no volcados de tablas: si el modelo suma filas por su cuenta, sus cifras no
 *   cuadran con las de la app (divisas, signo de los reembolsos, ajustes de grupos).
 * - Las descripciones dicen qué devuelve la herramienta; no dan instrucciones al modelo.
 * - Frugales: `buscar_movimientos` pagina y ninguna respuesta lista miles de filas.
 *
 * `plan` es el punto de extensión para marcar alguna herramienta como Pro más adelante (decisión de Jürgen del
 * 2026-09-26: gratis por defecto). Hoy todas son "gratis" y no hay cobro.
 */
import { COLUMNS, NOT_DELETED, UpstreamError, type YalaReader } from "./data";
import type { SupabaseEnv } from "./supabaseEnv";
import { marksApproximate } from "./logic/approx";
import {
  addDays,
  assertDay,
  assertTimeZone,
  dayInZone,
  InvalidInputError,
  resolvePeriod,
  txDay,
  zonedDayStartUtc,
  type Day,
  type PeriodKind,
} from "./logic/dates";
import { buildRateBook, CARRY_FORWARD_LOOKBACK, utcDateKey, type RateBook } from "./logic/fx";
import { buildGroupAdjustment, isCollectedLeg, saleRepaymentLegIds, type GroupAdjustment, type SaleModeRow } from "./logic/groups";
import { buildLookup, categoryOf, type Lookup } from "./logic/lookup";
import { computeBalances, type BalanceTx } from "./logic/balances";
import { storedConversionMissing, summarize, txKindOf } from "./logic/summary";
import { budgetPeriod, budgetStatuses, isBudgetActive } from "./logic/budgets";
import { listRecurring } from "./logic/recurring";
import {
  num,
  round2,
  type AccountRow,
  type BudgetRow,
  type CategoryRow,
  type ExchangeRateRow,
  type PreferenceRow,
  type ScheduledPaymentRow,
  type SubcategoryRow,
  type TagRow,
  type TxRow,
} from "./logic/types";

export type Plan = "gratis" | "pro";

/** Lo único del entorno que leen las herramientas: dónde está Supabase y la zona por defecto. */
export interface ToolEnv extends SupabaseEnv {
  /** IANA. Se usa cuando no se pasa `zona_horaria`. */
  DEFAULT_TIMEZONE: string;
}

export interface ToolContext {
  reader: YalaReader;
  env: ToolEnv;
  now: Date;
  /**
   * Solo Yala web. Con `true`, `listar_cuentas`, `listar_categorias` y `buscar_movimientos` añaden al final de cada fila
   * el ícono y el color que guardó la app y la necesidad de cada registro (ver «Apariencia» abajo). El conector y el
   * gateway no lo ponen nunca: ni piden esas columnas ni cambia lo que devuelven, y el modelo no ve íconos que no le
   * sirven. Lo pone el código del Worker al construir el contexto, nunca un argumento de la herramienta.
   */
  apariencia?: boolean;
  /**
   * Solo Yala web, en la pantalla de Presupuestos con «Mi mes» puesto: `estado_presupuestos` cuenta los mensuales desde ese
   * día. El conector y el gateway no lo ponen: ahí los mensuales van por mes de calendario, como Yala IA en el iPhone.
   */
  diaDeCobro?: number | null;
  /**
   * Solo Yala web, en la lista de Registros: `buscar_movimientos` ordena como la app (`FilterService.groupByDate`), por día y,
   * dentro del día, primero lo último que se apuntó, tenga la hora que tenga. El conector y el gateway siguen por fecha y hora.
   */
  porDiaYCreacion?: boolean;
  /**
   * Solo Yala web. Los pagos de grupo que son un préstamo entre dos personas o lo devuelven entero, por su id en minúsculas
   * (`PrestamosEnEstadisticas.pagosDePrestamo`). Sus importes van cifrados, así que los saca quien tenga cómo leerlos. Si
   * lanza, no se sabe cuáles son. Sin esto (el conector, el gateway) ninguno se aparta.
   */
  personLoans?: () => Promise<ReadonlySet<string>>;
}

export interface ToolCore {
  name: string;
  title: string;
  description: string;
  plan: Plan;
  run: (ctx: ToolContext, args: Record<string, unknown>) => Promise<unknown>;
}

// ------------------------------------------------------------------ carga común

const ORDER_ID: [string, string] = ["order", "sync_id.asc"];

/** `extra`: las claves de más que pide Yala web (el día de cobro). El conector y el gateway piden siempre las tres. */
export async function loadPrefs(ctx: ToolContext, extra: readonly string[] = []): Promise<Map<string, string>> {
  const { rows } = await ctx.reader.all<PreferenceRow>("user_preferences", [
    ["select", COLUMNS.prefs],
    ["key", `in.(${["defaultCurrencyCode", "firstWeekday", "timeZoneIdentifier", ...extra].join(",")})`],
    ["order", "key.asc"],
  ]);
  return new Map(rows.filter((r) => r.value !== null).map((r) => [r.key, r.value as string]));
}

/**
 * Filas de tasas para convertir con la tasa de los días UTC `[fromKey, toKey]`: las de ese rango y, por debajo, las
 * suficientes para la ventana de 30 días anteriores de la app (ver fx.ts). Hay días con dos o tres filas —una por
 * dispositivo—, así que se leen hasta tres por día de ventana.
 */
export async function loadRates(ctx: ToolContext, fromKey: string, toKey: string = fromKey): Promise<RateBook> {
  const [inRange, before] = await Promise.all([
    ctx.reader.all<ExchangeRateRow>("exchange_rates", [
      ["select", COLUMNS.rates],
      NOT_DELETED,
      ["date_key", `gte.${fromKey}`],
      ["date_key", `lte.${toKey}`],
      ["order", "date_key.desc,sync_id.asc"],
    ]),
    ctx.reader.one<ExchangeRateRow>(
      "exchange_rates",
      [["select", COLUMNS.rates], NOT_DELETED, ["date_key", `lt.${fromKey}`], ["order", "date_key.desc,sync_id.asc"]],
      CARRY_FORWARD_LOOKBACK * 3,
    ),
  ]);
  return buildRateBook([...inRange.rows, ...before]);
}

/** Día UTC de ahora: la clave con la que la app busca «la tasa de hoy». */
export function todayUtcKey(ctx: ToolContext): string {
  return utcDateKey(ctx.now) as string;
}

/**
 * Ajuste de gastos de grupo construido con el conjunto MÁS AMPLIO: los movimientos leídos más las patas hermanas que
 * se quedaron fuera del rango (misma `split_expense_id`), como pide `GroupBridgeStatsAdjustment.build`. Y, de un gasto con
 * devoluciones, su unión entera en todo el historial (`refund_bag_id`): una devolución de enero baja el gasto de diciembre.
 */
export async function loadGroupAdjustment(
  ctx: ToolContext,
  txs: TxRow[],
  lookup: Lookup,
  rates: RateBook,
): Promise<GroupAdjustment> {
  // Primero las uniones: un gasto de grupo que llegue por ahí trae también a sus hermanas.
  const bags = await loadSiblings(ctx, "refund_bag_id", txs);
  const all = [...txs, ...bags, ...(await loadSiblings(ctx, "split_expense_id", [...txs, ...bags]))];
  const [sales, loans, refundRates] = await Promise.all([loadRepaymentSales(ctx), loadPersonLoanLegs(ctx), loadRefundRates(ctx, bags, rates)]);
  const outside = new Set([...saleRepaymentLegIds(all, sales), ...loans]);
  return buildGroupAdjustment(all, lookup.accounts, lookup.subcategories, rates, outside, refundRates);
}

/** Las filas de todo el historial que comparten esa unión con alguna de `txs`. Sin ninguna unión, no se pide nada. */
async function loadSiblings(ctx: ToolContext, column: "split_expense_id" | "refund_bag_id", txs: readonly TxRow[]): Promise<TxRow[]> {
  const ids = [...new Set(txs.map((t) => t[column]).filter((v): v is string => !!v))];
  const siblings: TxRow[] = [];
  for (let i = 0; i < ids.length; i += 50) {
    const chunk = ids.slice(i, i + 50).map(quoteValue).join(",");
    const { rows } = await ctx.reader.all<TxRow>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, [column, `in.(${chunk})`], ORDER_ID]);
    siblings.push(...rows);
  }
  return siblings;
}

/**
 * Las tasas para restar una devolución: la de su día, que puede quedar fuera de lo que cargó quien llama (un presupuesto solo
 * trae la de hoy). Solo se piden si alguna unión las necesita: una devolución en otra moneda sin su importe guardado en la
 * del gasto, o un importe sin convertir.
 */
async function loadRefundRates(ctx: ToolContext, bags: readonly TxRow[], rates: RateBook): Promise<RateBook> {
  const currencyOf = (t: TxRow) => (t.currency_code ?? "USD").toUpperCase();
  const preferredOf = (t: TxRow) => (t.preferred_currency_code ?? "PEN").toUpperCase();
  const expenses = bags.filter((t) => (num(t.amount) ?? 0) < 0);
  const days = bags
    .filter(
      (t) =>
        storedConversionMissing(t) ||
        expenses.some(
          (e) =>
            e.refund_bag_id === t.refund_bag_id &&
            currencyOf(e) !== currencyOf(t) &&
            (preferredOf(t) !== currencyOf(e) || preferredOf(t) !== preferredOf(e)),
        ),
    )
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day)
    .filter((d): d is string => !!d)
    .sort();
  return days.length > 0 ? loadRates(ctx, days[0]!, days[days.length - 1]!) : rates;
}

const loanLegs = new WeakMap<NonNullable<ToolContext["personLoans"]>, Promise<ReadonlySet<string>>>();

/** Los movimientos de un préstamo con una persona (`PrestamosEnEstadisticas.filasDePrestamos`). Se leen una vez por petición. */
function loadPersonLoanLegs(ctx: ToolContext): Promise<ReadonlySet<string>> {
  const ask = ctx.personLoans;
  if (!ask) return Promise.resolve(new Set());
  const known = loanLegs.get(ask) ?? readPersonLoanLegs(ctx, ask);
  loanLegs.set(ask, known);
  return known;
}

async function readPersonLoanLegs(ctx: ToolContext, ask: NonNullable<ToolContext["personLoans"]>): Promise<ReadonlySet<string>> {
  // Sin saber cuáles son, se aparta todo registro de un pago de grupo, como la app sin una lectura buena.
  const loans = await ask().catch(() => null);
  if (loans?.size === 0) return loans;
  const out = new Set<string>();
  const add = (settlement: string | null, tx: string | null) => {
    if (settlement && tx && (!loans || loans.has(settlement.toLowerCase()))) out.add(tx);
  };
  const [legs, marks] = await Promise.all([
    ctx.reader.all<{ sync_id: string; split_settlement_id: string | null }>("tx_items", [
      ["select", "sync_id,split_settlement_id"],
      NOT_DELETED,
      ["split_settlement_id", "not.is.null"],
      ORDER_ID,
    ]),
    loadSettlementMarks(ctx),
  ]);
  for (const t of legs.rows) add(t.split_settlement_id, t.sync_id);
  for (const m of marks) add(m.split_settlement_id, m.approved_transaction_ref);
  return out;
}

/** Lo apuntado desde la Bandeja va sin enlace: su marca aprobada dice de qué pago es. Sin web9_16 (42501) no se lee. */
async function loadSettlementMarks(ctx: ToolContext): Promise<{ split_settlement_id: string | null; approved_transaction_ref: string | null }[]> {
  try {
    const { rows } = await ctx.reader.all<{ split_settlement_id: string | null; approved_transaction_ref: string | null }>("inbox_drafts", [
      ["select", "sync_id,split_settlement_id,approved_transaction_ref"],
      NOT_DELETED,
      ["status_raw", "eq.approved"],
      ["split_settlement_id", "not.is.null"],
      ORDER_ID,
    ]);
    return rows;
  } catch (err) {
    if (err instanceof UpstreamError && /42501|42703/.test(err.message)) return [];
    throw err;
  }
}

/**
 * Las ventas en cuotas en modo «Me están devolviendo» (ventas en cuotas 2.4): sus cobros no son ingreso (ver
 * `saleRepaymentLegIds`). Una nube sin las columnas de la venta (42703) no tiene ninguna.
 */
export async function loadRepaymentSales(ctx: ToolContext): Promise<SaleModeRow[]> {
  try {
    const { rows } = await ctx.reader.all<SaleModeRow>("scheduled_payments", [
      ["select", "sync_id,sale_total,sale_counts_as"],
      NOT_DELETED,
      ["sale_counts_as", "eq.repayment"],
      ["sale_total", "not.is.null"],
      ORDER_ID,
    ]);
    return rows;
  } catch (err) {
    if (err instanceof UpstreamError && /42703/.test(err.message)) return [];
    throw err;
  }
}

/** El título de un movimiento: su nota y, sin nota, su subcategoría o su categoría. */
export function txTitle(tx: TxRow, lookup: Lookup): string | null {
  return tx.note?.trim() || (tx.subcategory_ref && lookup.subcategories.get(tx.subcategory_ref)?.name) || categoryOf(lookup, tx)?.name || null;
}

/** Lo que `buscar_movimientos` añade a un gasto con devoluciones o a una devolución unida a su gasto. */
interface RefundMark {
  tipo?: "devolucion_de_gasto";
  /** En la moneda del gasto. `mi_parte` en negativo: devolvieron de más. `aproximado`: una llegó en otra moneda sin la tasa de su día. */
  devoluciones?: { total: number; devuelto: number; mi_parte: number; aproximado?: true };
  devolucion_de?: { id: string; nombre: string | null; fecha: Day | null };
}

/**
 * Las marcas de devolución de una página de movimientos, por su id, con el mismo ajuste que las estadísticas. Un gasto de grupo
 * no lleva «Mi parte» aquí (la suya es la del grupo), y una devolución cuyo gasto aún no llegó sale como antes. Yala web
 * pinta las suyas (`webapp/src/worker/lecturas/uniones.ts`).
 */
async function refundMarks(ctx: ToolContext, page: readonly TxRow[], lookup: Lookup, tz: string): Promise<Map<string, RefundMark>> {
  const marks = new Map<string, RefundMark>();
  const own = page.filter((t) => t.refund_bag_id && !t.balance_adjustment_type);
  if (own.length === 0) return marks;
  const [bags, groups] = await Promise.all([
    loadSiblings(ctx, "refund_bag_id", own),
    loadGroupAdjustment(ctx, own, lookup, buildRateBook([])).then((g) => g.refundsOnly),
  ]);
  const expenses = new Map(bags.filter((t) => groups.isRefundedExpense(t)).map((t) => [t.refund_bag_id, t]));
  for (const t of own) {
    if (groups.isRefundedExpense(t)) {
      if (t.split_expense_id) continue;
      const total = -(num(t.amount) ?? 0);
      const mine = -(groups.amount(t) ?? 0) || 0;
      const approx = marksApproximate(groups.approximateNativeMagnitude(t), mine);
      marks.set(t.sync_id, {
        devoluciones: { total: round2(total), devuelto: round2(total - mine), mi_parte: round2(mine), ...(approx ? { aproximado: true as const } : {}) },
      });
    } else if (groups.isLinkedRefund(t)) {
      const expense = expenses.get(t.refund_bag_id);
      if (!expense) continue;
      marks.set(t.sync_id, { tipo: "devolucion_de_gasto", devolucion_de: { id: expense.sync_id, nombre: txTitle(expense, lookup), fecha: txDay(expense, tz) } });
    }
  }
  return marks;
}

export async function loadLookup(ctx: ToolContext): Promise<Lookup> {
  const look = ctx.apariencia === true;
  const [accounts, categories, subcategories, tags] = await Promise.all([
    ctx.reader.all<AccountRow>("accounts", [["select", look ? COLUMNS.accountsLook : COLUMNS.accounts], NOT_DELETED, ORDER_ID]),
    ctx.reader.all<CategoryRow>("categories", [["select", look ? COLUMNS.categoriesLook : COLUMNS.categories], NOT_DELETED, ORDER_ID]),
    ctx.reader.all<SubcategoryRow>("subcategories", [
      ["select", look ? COLUMNS.subcategoriesLook : COLUMNS.subcategories],
      NOT_DELETED,
      ORDER_ID,
    ]),
    // Sin permiso sobre el color, los nombres: la fila los pinta con el índigo de siempre.
    look
      ? ctx.reader.all<TagRow>("tags", [["select", COLUMNS.tagsLook], NOT_DELETED, ORDER_ID]).catch(() => ctx.reader.all<TagRow>("tags", [["select", COLUMNS.tags], NOT_DELETED, ORDER_ID]))
      : ctx.reader.all<TagRow>("tags", [["select", COLUMNS.tags], NOT_DELETED, ORDER_ID]),
  ]);
  return buildLookup({ accounts: accounts.rows, categories: categories.rows, subcategories: subcategories.rows, tags: tags.rows });
}

/**
 * Divisa preferida: la preferencia sincronizada `defaultCurrencyCode`. Si el usuario nunca la tocó no viaja
 * (medido en staging: A no la tiene), y entonces se usa la más frecuente entre las candidatas.
 */
export function resolvePreferredCurrency(prefs: Map<string, string>, candidates: (string | null)[]): { code: string; inferred: boolean } {
  const pref = prefs.get("defaultCurrencyCode")?.trim().toUpperCase();
  if (pref && /^[A-Z]{3}$/.test(pref)) return { code: pref, inferred: false };
  const counts = new Map<string, number>();
  for (const c of candidates) if (c) counts.set(c.toUpperCase(), (counts.get(c.toUpperCase()) ?? 0) + 1);
  const best = [...counts.entries()].sort((a, b) => b[1] - a[1])[0];
  return { code: best?.[0] ?? "PEN", inferred: true };
}

/**
 * Primer día de la semana: el que pase Claude; si no, la preferencia sincronizada `firstWeekday` (1 = domingo,
 * 2 = lunes); y si no está, lunes. Ese último caso no es una suposición: la app solo sube la preferencia cuando el
 * usuario la cambia (`PrefSyncKey.firstWeekday`, «ints por presencia»), y sin ella usa lunes
 * (`userConfiguredCalendar`).
 */
export function firstWeekday(prefs: Map<string, string>, args: Record<string, unknown>): 1 | 2 {
  if (args.primer_dia_semana === "domingo") return 1;
  if (args.primer_dia_semana === "lunes") return 2;
  return prefs.get("firstWeekday") === "1" ? 1 : 2;
}

/**
 * La zona que decide qué día es hoy y dónde empieza cada periodo: la que pase Claude (o el gateway, con la del
 * teléfono); si no, la que subió la app (`PrefSyncKey.timeZoneIdentifier`, la zona del teléfono, el último que
 * escribe gana); y si tampoco, `DEFAULT_TIMEZONE`, que es la única que se supone. Una zona guardada que no es IANA
 * válida se ignora, no rompe la herramienta. La de Claude, en cambio, sí se valida con error: la pidió él.
 */
export async function zoneOf(ctx: ToolContext, args: Record<string, unknown>, prefs: Promise<Map<string, string>>): Promise<{ tz: string; assumed: boolean }> {
  const given = typeof args.zona_horaria === "string" && args.zona_horaria ? args.zona_horaria : null;
  if (given) return { tz: assertTimeZone(given), assumed: false };
  const stored = (await prefs).get("timeZoneIdentifier")?.trim();
  if (stored) {
    try {
      return { tz: assertTimeZone(stored), assumed: false };
    } catch {
      // Zona guardada ilegible: se cae a la de por defecto y se avisa.
    }
  }
  return { tz: assertTimeZone(ctx.env.DEFAULT_TIMEZONE), assumed: true };
}

/** Solo se avisa cuando ni Claude ni la app dieron la zona y se ha tenido que suponer. */
export function zoneNotice(zone: { tz: string; assumed: boolean }): string[] {
  return zone.assumed
    ? [`No se indicó zona horaria: se usa ${zone.tz} para decidir qué día es hoy y dónde empieza cada periodo. Si el usuario está en otra, las cifras del borde del periodo pueden cambiar.`]
    : [];
}

// ------------------------------------------------------------------ apariencia (solo Yala web)

/** Lo que la app guarda de ícono y color en cuentas, categorías y subcategorías. Solo viene con `ctx.apariencia`. */
interface Look {
  icon_name?: string | null;
  color_hex?: string | null;
}

/** Necesidad de un registro, con los valores crudos de la app (`SubcategoryNeed`). */
export type Necesidad = "esencial" | "prioritaria" | "opcional" | "sin_clasificacion";

const NEEDS: readonly string[] = ["esencial", "prioritaria", "opcional", "sin_clasificacion"];

/**
 * Color guardado, como «#RRGGBB» en mayúsculas, o `null` si no hay o no es un hex de 6 cifras (con o sin «#», que es lo
 * que escribe la app). Lo que no casa no sale: la página lo pone en un `style`, y un texto libre ahí no tiene sitio.
 */
export function hexColor(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const m = /^#?([0-9a-fA-F]{6})$/.exec(v.trim());
  return m ? `#${m[1]!.toUpperCase()}` : null;
}

/** Nombre de SF Symbol guardado («cart.fill»), o `null` si no hay o no tiene esa forma. La página lo traduce a Lucide. */
export function sfSymbol(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const s = v.trim();
  return s.length > 0 && s.length <= 80 && /^[a-z0-9]+(\.[a-z0-9]+)*$/.test(s) ? s : null;
}

/**
 * La necesidad de un registro, la de `TransactionItem.effectiveNeed`: la que se le puso a mano (`need_override`) y, si no
 * hay, la de su subcategoría (`nature_raw_value`). Un valor que la app no conoce es «sin clasificación», como allí.
 * La fila de la app solo enseña la píldora cuando el registro tiene subcategoría; eso lo decide la página.
 */
export function effectiveNeed(needOverride: string | null | undefined, sub: SubcategoryRow | undefined): Necesidad {
  const raw = needOverride ?? sub?.nature_raw_value ?? "";
  return (NEEDS.includes(raw) ? raw : "sin_clasificacion") as Necesidad;
}

/** Ícono por tipo de cuenta (`iconName(for:)` de la app); el tipo se guarda con el nombre en español del enum. */
const ACCOUNT_TYPE_ICONS: Record<string, string> = {
  General: "creditcard",
  Efectivo: "banknote.fill",
  "Cuenta corriente": "building.columns.fill",
  "Cuenta de ahorros": "banknote",
  "Tarjeta de crédito": "creditcard.fill",
};

/**
 * Ícono de una cuenta, la regla de `displayIconName(for:)`: el suyo, salvo que esté vacío o sea el banco por defecto
 * («building.columns.fill», que la app trata como «sin elegir»); entonces el de su tipo, y si no, el banco.
 */
export function accountIcon(row: AccountRow & Look): string {
  const own = sfSymbol(row.icon_name);
  if (own && own !== "building.columns.fill") return own;
  return (row.type ? ACCOUNT_TYPE_ICONS[row.type] : undefined) ?? "building.columns.fill";
}

export function truncationNotice(truncated: boolean): string[] {
  return truncated ? ["Hay más datos de los que esta versión lee de una vez: la cifra puede quedarse corta."] : [];
}

// ------------------------------------------------------------------ herramientas

const listarCuentas: ToolCore = {
  name: "listar_cuentas",
  title: "Cuentas y saldos",
  plan: "gratis",
  description:
    "Devuelve las cuentas del usuario en Yala con su saldo de hoy en la divisa de cada cuenta, y el total de las cuentas " +
    "que suman en el saldo (ni excluidas de estadísticas ni archivadas) convertido a su divisa preferida. Como en la app, " +
    "lo fechado después de hoy no está en ningún saldo. Las cuentas archivadas solo salen si se piden, y no suman: sus " +
    "movimientos siguen contando en los gastos e ingresos.",
  async run(ctx, args) {
    const prefsP = loadPrefs(ctx);
    prefsP.catch(() => undefined); // si la zona falla antes de esperarla, que su rechazo no quede suelto
    const zone = await zoneOf(ctx, args, prefsP);
    const [accounts, txs, prefs, rates] = await Promise.all([
      ctx.reader.all<AccountRow & Look>("accounts", [
        ["select", ctx.apariencia === true ? COLUMNS.accountsLook : COLUMNS.accounts],
        NOT_DELETED,
        ORDER_ID,
      ]),
      ctx.reader.all<BalanceTx>("tx_items", [
        ["select", COLUMNS.txBalance],
        NOT_DELETED,
        ["account_ref", "not.is.null"],
        ORDER_ID,
      ]),
      prefsP,
      loadRates(ctx, todayUtcKey(ctx)),
    ]);
    const preferred = resolvePreferredCurrency(prefs, accounts.rows.map((a) => a.currency_code));
    const result = computeBalances(accounts.rows, txs.rows, preferred.code, rates, {
      incluirArchivadas: args.incluir_archivadas === true,
      todayUtc: todayUtcKey(ctx),
      today: dayInZone(ctx.now, zone.tz),
      tz: zone.tz,
    });
    const avisos = [...truncationNotice(txs.truncated)];
    if (result.futuros_excluidos > 0) {
      avisos.push(
        `${result.futuros_excluidos === 1 ? "Hay 1 movimiento" : `Hay ${result.futuros_excluidos} movimientos`} con fecha posterior a hoy: no ${result.futuros_excluidos === 1 ? "está" : "están"} en los saldos, igual que en la app.`,
      );
    }
    // Siempre que se supuso: una zona por delante de la del usuario mete en el saldo algo que la app aún deja fuera, y
    // ahí no hay futuros que lo delaten.
    avisos.push(...zoneNotice(zone));
    if (preferred.inferred) avisos.push(`No hay divisa preferida guardada; se usa ${preferred.code}, la más frecuente en tus cuentas.`);
    if (result.total.aproximado) {
      avisos.push("El total es aproximado: alguna divisa se convirtió sin la cotización exacta de hoy. La app lo marca igual, con «≈».");
    }
    if (result.total.sin_convertir.length > 0) avisos.push("Algunas divisas no son de las que la app reconoce y su saldo no está en el total.");
    if (ctx.apariencia === true) {
      const byId = new Map(accounts.rows.map((a) => [a.sync_id, a]));
      const cuentas = result.cuentas.map((c) => {
        const row = byId.get(c.id);
        return { ...c, icono: row ? accountIcon(row) : "building.columns.fill", color: hexColor(row?.color_hex) };
      });
      return { ...result, cuentas, avisos };
    }
    return { ...result, avisos };
  },
};

const listarCategorias: ToolCore = {
  name: "listar_categorias",
  title: "Categorías",
  plan: "gratis",
  description:
    "Devuelve las categorías del usuario con sus subcategorías, indicando cuáles son de ingreso. Las ocultas solo salen si se piden.",
  async run(ctx, args) {
    const lookup = await loadLookup(ctx);
    const includeHidden = args.incluir_ocultas === true;
    const byCategory = new Map<string, SubcategoryRow[]>();
    for (const s of lookup.subcategories.values()) {
      if (!s.category_ref || (!includeHidden && s.is_visible === false)) continue;
      const list = byCategory.get(s.category_ref) ?? [];
      list.push(s);
      byCategory.set(s.category_ref, list);
    }
    const look = ctx.apariencia === true;
    const categorias = [...lookup.categories.values()]
      .filter((c) => includeHidden || c.is_visible !== false)
      .sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0) || (a.name ?? "").localeCompare(b.name ?? "", "es"))
      .map((c) => {
        const subcategorias = (byCategory.get(c.sync_id) ?? [])
          .sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0) || (a.name ?? "").localeCompare(b.name ?? "", "es"))
          .map((s) => {
            const base = { id: s.sync_id, nombre: s.name ?? "(sin nombre)", naturaleza: s.nature_raw_value, oculta: s.is_visible === false };
            // Crudos, sin heredar de la categoría: cada pantalla de la app elige su respaldo y la página hará lo mismo.
            return look ? { ...base, icono: sfSymbol((s as Look).icon_name), color: hexColor((s as Look).color_hex) } : base;
          });
        const base = { id: c.sync_id, nombre: c.name ?? "(sin nombre)", es_ingreso: c.is_income === true, oculta: c.is_visible === false };
        return look
          ? { ...base, de_sistema: c.is_system === true, subcategorias, icono: sfSymbol((c as Look).icon_name), color: hexColor((c as Look).color_hex) }
          : { ...base, subcategorias };
      });
    return { categorias, total: categorias.length };
  },
};

interface Cursor {
  d: string;
  id: string;
}

function encodeCursor(c: Cursor): string {
  return btoa(JSON.stringify(c)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** ISO estricto: `Date.parse` de V8 traga cosas como «2026-01-01 (x\\», que meterían sintaxis en `and=(…)`. */
const ISO_ESTRICTO = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?(Z|[+-]\d{2}:\d{2})$/;

function decodeCursor(raw: string): Cursor {
  try {
    const json = atob(raw.replace(/-/g, "+").replace(/_/g, "/"));
    const c = JSON.parse(json) as Cursor;
    if (typeof c.d !== "string" || typeof c.id !== "string" || !/^[0-9a-f-]{36}$/i.test(c.id)) throw new Error();
    if (!ISO_ESTRICTO.test(c.d)) throw new Error();
    return c;
  } catch {
    throw new InvalidInputError("cursor no válido");
  }
}

// ─── El orden de Registros: por día y, dentro del día, por cuándo se apuntó (`ToolContext.porDiaYCreacion`) ─────────

type TxConCreacion = TxRow & { created_at?: string | null };

/** El último registro de una página: su día, cuándo se apuntó (`null`: no se sabe, va al final de su día) y cuál es. */
interface CursorPorDia {
  dia: Day;
  c: string | null;
  id: string;
}

function encodeCursorPorDia(c: CursorPorDia): string {
  return btoa(JSON.stringify(c)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function decodeCursorPorDia(raw: string): CursorPorDia {
  try {
    const c = JSON.parse(atob(raw.replace(/-/g, "+").replace(/_/g, "/"))) as CursorPorDia;
    if (typeof c.id !== "string" || !/^[0-9a-f-]{36}$/i.test(c.id)) throw new Error();
    if (c.c !== null && (typeof c.c !== "string" || !ISO_ESTRICTO.test(c.c))) throw new Error();
    return { dia: assertDay(c.dia, "cursor"), c: c.c, id: c.id.toLowerCase() };
  } catch {
    throw new InvalidInputError("cursor no válido");
  }
}

/** Un instante en microsegundos, que es la precisión de la base: con milisegundos, dos altas seguidas empatarían. */
function micros(iso: string | null | undefined): number {
  if (!iso) return Number.NEGATIVE_INFINITY;
  const ms = Date.parse(iso);
  if (Number.isNaN(ms)) return Number.NEGATIVE_INFINITY;
  const fraccion = /\.(\d+)/.exec(iso)?.[1] ?? "";
  return Math.floor(ms / 1000) * 1_000_000 + Number(fraccion.padEnd(6, "0").slice(0, 6));
}

/** Negativo si `a` va antes: el día más reciente, lo último que se apuntó y, a igualdad, el identificador mayor. */
function antesPorDia(a: CursorPorDia, b: CursorPorDia): number {
  if (a.dia !== b.dia) return a.dia > b.dia ? -1 : 1;
  const [x, y] = [micros(a.c), micros(b.c)];
  if (x !== y) return x > y ? -1 : 1;
  return a.id === b.id ? 0 : a.id > b.id ? -1 : 1;
}

/**
 * Las `limit + 1` filas que siguen a `cursor` en el orden de Registros. La base ordena por `local_day`, que la app y la web
 * escriben siempre. Las filas viejas que no lo traen no se pueden ordenar ahí (su día depende de la zona de la persona): se
 * leen todas aparte y se intercalan aquí.
 */
async function paginaPorDia(ctx: ToolContext, params: [string, string][], ands: string[], cursor: CursorPorDia | null, limit: number, tz: string): Promise<TxConCreacion[]> {
  const con = (order: string, mas: string[]): [string, string][] => [
    ...params.map(([k, v]): [string, string] => (k === "order" ? [k, order] : k === "select" ? [k, `${v},created_at`] : [k, v])),
    ["and", `(${[...ands, ...mas].join(",")})`],
  ];
  const conDia = ["local_day.not.is.null"];
  const sinDia = ["local_day.is.null"];
  if (cursor) {
    const { dia, id } = cursor;
    const resto = cursor.c
      ? `or(created_at.lt.${quoteValue(cursor.c)},created_at.is.null,and(created_at.eq.${quoteValue(cursor.c)},sync_id.lt.${id}))`
      : `and(created_at.is.null,sync_id.lt.${id})`;
    conDia.push(`or(local_day.lt.${dia},and(local_day.eq.${dia},${resto}))`);
    sinDia.push(`date.lt.${quoteValue(zonedDayStartUtc(addDays(dia, 1), tz).toISOString())}`);
  }
  const [a, b] = await Promise.all([
    ctx.reader.one<TxConCreacion>("tx_items", con("local_day.desc,created_at.desc.nullslast,sync_id.desc", conDia), limit + 1),
    ctx.reader.all<TxConCreacion>("tx_items", con("date.desc,sync_id.desc", sinDia)),
  ]);
  if (b.rows.length === 0) return a;
  const clave = (t: TxConCreacion): CursorPorDia => ({ dia: txDay(t, tz) ?? "0000-00-00", c: t.created_at ?? null, id: t.sync_id });
  const viejas = b.rows.filter((t) => !cursor || antesPorDia(cursor, clave(t)) < 0);
  return [...a, ...viejas].sort((x, y) => antesPorDia(clave(x), clave(y))).slice(0, limit + 1);
}

/** Texto libre para `ilike`: solo letras, dígitos, espacios y puntuación inofensiva. Sin comodines ni sintaxis de PostgREST. */
export function sanitizeSearch(text: string): string {
  return text
    .replace(/[^\p{L}\p{M}\p{N} .'&-]/gu, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, 60);
}

function quoteValue(v: string): string {
  return `"${v.replace(/["\\]/g, "")}"`;
}

function matchIds<T extends { sync_id: string; name: string | null }>(rows: Iterable<T>, needle: string): string[] {
  const n = needle.trim().toLocaleLowerCase("es");
  const all = [...rows];
  const exact = all.filter((r) => (r.name ?? "").toLocaleLowerCase("es") === n).map((r) => r.sync_id);
  if (exact.length > 0) return exact;
  return all.filter((r) => (r.name ?? "").toLocaleLowerCase("es").includes(n)).map((r) => r.sync_id);
}

const buscarMovimientos: ToolCore = {
  name: "buscar_movimientos",
  title: "Buscar movimientos",
  plan: "gratis",
  description:
    "Devuelve movimientos del usuario, del más reciente al más antiguo, filtrados por fechas, cuenta, categoría o texto de la nota. " +
    "Un gasto del que devolvieron dinero trae «devoluciones», con el total pagado, lo devuelto y «mi_parte», que es lo que cuenta " +
    "en categorías y presupuestos. Una devolución sale con tipo «devolucion_de_gasto» (no es un ingreso) y «devolucion_de», su gasto. " +
    "Pagina de hasta 200 en 200: si hay más, la respuesta trae un cursor para la página siguiente.",
  async run(ctx, args) {
    const prefsP = loadPrefs(ctx);
    prefsP.catch(() => undefined); // si la zona falla antes de esperarla, que su rechazo no quede suelto
    const zone = await zoneOf(ctx, args, prefsP);
    const tz = zone.tz;
    const limit = typeof args.limite === "number" ? args.limite : 50;
    const params: [string, string][] = [
      ["select", COLUMNS.tx],
      NOT_DELETED,
      ["date", "not.is.null"],
      ["order", "date.desc,sync_id.desc"],
    ];
    const ands: string[] = [];
    // El día que se filtra es el mismo que se enseña (`txDay`): `local_day` si el teléfono lo mandó, y si no,
    // `date` en la zona pedida. Filtrar solo por `date` enseñaba movimientos con una fecha fuera del rango pedido.
    if (typeof args.desde === "string") {
      const d = assertDay(args.desde, "desde");
      const instant = zonedDayStartUtc(d, tz).toISOString();
      ands.push(`or(local_day.gte.${d},and(local_day.is.null,date.gte.${quoteValue(instant)}))`);
    }
    if (typeof args.hasta === "string") {
      const h = assertDay(args.hasta, "hasta");
      const instant = zonedDayStartUtc(addDays(h, 1), tz).toISOString();
      ands.push(`or(local_day.lte.${h},and(local_day.is.null,date.lt.${quoteValue(instant)}))`);
    }
    const [lookup, prefs] = await Promise.all([loadLookup(ctx), prefsP]);
    const avisos: string[] = [...zoneNotice(zone)];

    if (typeof args.cuenta === "string" && args.cuenta.trim()) {
      const ids = matchIds(lookup.accounts.values(), args.cuenta);
      if (ids.length === 0) return { movimientos: [], siguiente_cursor: null, avisos: [`No hay ninguna cuenta que se llame «${args.cuenta}».`] };
      params.push(["account_ref", `in.(${ids.join(",")})`]);
    }
    if (typeof args.categoria === "string" && args.categoria.trim()) {
      const cats = matchIds(lookup.categories.values(), args.categoria);
      const subs = matchIds(lookup.subcategories.values(), args.categoria);
      if (cats.length === 0 && subs.length === 0) {
        return { movimientos: [], siguiente_cursor: null, avisos: [`No hay ninguna categoría que se llame «${args.categoria}».`] };
      }
      const ors: string[] = [];
      if (cats.length > 0) ors.push(`category_ref.in.(${cats.join(",")})`);
      if (subs.length > 0) ors.push(`subcategory_ref.in.(${subs.join(",")})`);
      ands.push(`or(${ors.join(",")})`);
    }
    if (typeof args.texto === "string") {
      const clean = sanitizeSearch(args.texto);
      if (clean) params.push(["note", `ilike.*${clean}*`]);
    }
    const conCursor = typeof args.cursor === "string" && args.cursor ? args.cursor : null;
    if (conCursor && !ctx.porDiaYCreacion) {
      const c = decodeCursor(conCursor);
      ands.push(`or(date.lt.${quoteValue(c.d)},and(date.eq.${quoteValue(c.d)},sync_id.lt.${c.id}))`);
    }
    let rows: TxConCreacion[];
    if (ctx.porDiaYCreacion) {
      rows = await paginaPorDia(ctx, params, ands, conCursor ? decodeCursorPorDia(conCursor) : null, limit, tz);
    } else {
      if (ands.length > 0) params.push(["and", `(${ands.join(",")})`]);
      rows = await ctx.reader.one<TxRow>("tx_items", params, limit + 1);
    }
    const page = rows.slice(0, limit);
    const last: TxConCreacion | undefined = page[page.length - 1];
    const preferred = resolvePreferredCurrency(prefs, page.map((r) => r.preferred_currency_code));

    const look = ctx.apariencia === true;
    const refunds = look ? null : await refundMarks(ctx, page, lookup, tz);
    const movimientos = page.map((tx) => {
      const sub = tx.subcategory_ref ? lookup.subcategories.get(tx.subcategory_ref) : undefined;
      const cat = categoryOf(lookup, tx);
      // Un 0 guardado con nativo distinto de 0 es una conversión que no se escribió, no un importe
      // (`storedConversionMissing`, la regla de `CashFlowCalculator.storedConversionIsMissing`): sin importe guardado
      // que enseñar, `null`, como cuando se guardó en otra divisa.
      const inPreferred =
        tx.preferred_currency_code?.toUpperCase() === preferred.code && !storedConversionMissing(tx)
          ? num(tx.amount_in_preferred_currency)
          : null;
      const account = tx.account_ref ? lookup.accounts.get(tx.account_ref) : undefined;
      const base = {
        id: tx.sync_id,
        fecha: txDay(tx, tz),
        importe: num(tx.amount),
        divisa: tx.currency_code,
        importe_en_divisa_preferida: inPreferred === null ? null : round2(inPreferred),
        nota: tx.note,
        tipo: txKindOf(tx, cat),
        categoria: cat?.name ?? null,
        subcategoria: sub?.name ?? null,
        cuenta: account?.name ?? null,
        etiquetas: (tx.tag_refs ?? []).map((t) => lookup.tags.get(t)?.name).filter((n): n is string => !!n),
        gasto_de_grupo: tx.split_expense_id !== null,
      };
      if (!look) return { ...base, ...refunds?.get(tx.sync_id) };
      // El círculo de la fila de la app (`RecordRowView.subcategoryIcon`): el ícono de la subcategoría, o el de la
      // categoría; el color, siempre el de la categoría. `null` donde la app pone su respaldo («tag.fill», el índigo).
      return {
        ...base,
        categoria_id: cat?.sync_id ?? null,
        subcategoria_id: sub?.sync_id ?? null,
        cuenta_id: account?.sync_id ?? null,
        icono: sfSymbol((sub as (SubcategoryRow & Look) | undefined)?.icon_name) ?? sfSymbol((cat as (CategoryRow & Look) | null)?.icon_name),
        color: hexColor((cat as (CategoryRow & Look) | null)?.color_hex),
        necesidad: effectiveNeed(tx.need_override, sub),
        // En el orden de `etiquetas`: cada una con el suyo.
        colores_de_etiquetas: (tx.tag_refs ?? []).flatMap((t) => {
          const e = lookup.tags.get(t);
          return e?.name ? [hexColor((e as TagRow & Look).color_hex)] : [];
        }),
        // La venta de un grupo que aún no te pagan, o ya pagada (`RecordRowPresentationLogic.categoryCaption`).
        cobro: tx.balance_adjustment_type === "receivable" ? "por_cobrar" : isCollectedLeg(tx.split_lines_raw) ? "cobrado" : null,
        // La cuenta de Grupos no le dice nada a quien mira la lista: la fila nombra su grupo.
        cuenta_de_sistema: account?.is_system_account === true,
      };
    });
    const siguiente = !last?.date
      ? null
      : ctx.porDiaYCreacion
        ? encodeCursorPorDia({ dia: txDay(last, tz) ?? last.date.slice(0, 10), c: last.created_at ?? null, id: last.sync_id })
        : encodeCursor({ d: last.date, id: last.sync_id });
    return {
      movimientos,
      divisa_preferida: preferred.code,
      siguiente_cursor: rows.length > limit ? siguiente : null,
      zona_horaria: tz,
      avisos,
    };
  },
};

/**
 * Movimientos con fecha de un rango de días, con un día de margen a cada lado: el día exacto lo decide `txDay`.
 * Del más reciente al más antiguo, para que si se alcanza el tope de filas se pierda lo más viejo y no lo de hoy.
 */
export async function loadTxInRange(ctx: ToolContext, from: Day, to: Day, tz: string) {
  return ctx.reader.all<TxRow>("tx_items", [
    ["select", COLUMNS.tx],
    NOT_DELETED,
    ["date", `gte.${zonedDayStartUtc(addDays(from, -1), tz).toISOString()}`],
    ["date", `lt.${zonedDayStartUtc(addDays(to, 2), tz).toISOString()}`],
    ["order", "date.desc,sync_id.desc"],
  ]);
}

const resumenPeriodo: ToolCore = {
  name: "resumen_periodo",
  title: "Resumen de un periodo",
  plan: "gratis",
  description:
    "Devuelve ingresos, gastos, neto, tasa de ahorro y gasto medio diario de un periodo en la divisa preferida del usuario, " +
    "con las categorías y comercios en los que más gastó. Usa las mismas reglas que las estadísticas de la app.",
  async run(ctx, args) {
    const prefsP = loadPrefs(ctx);
    prefsP.catch(() => undefined); // si la zona falla antes de esperarla, que su rechazo no quede suelto
    const zone = await zoneOf(ctx, args, prefsP);
    const tz = zone.tz;
    const today = dayInZone(ctx.now, tz);
    const prefs = await prefsP;
    const fw = firstWeekday(prefs, args);
    const kind = args.periodo as PeriodKind;
    const period = resolvePeriod(kind, today, {
      desde: args.desde as string | undefined,
      hasta: args.hasta as string | undefined,
      firstWeekday: fw,
    });
    // Tasas de los días UTC que pueden tocar los movimientos leídos (`loadTxInRange` lee un día de margen a cada lado).
    const lastKey = addDays(period.hasta, 2) > todayUtcKey(ctx) ? addDays(period.hasta, 2) : todayUtcKey(ctx);
    const [lookup, rates, txs] = await Promise.all([
      loadLookup(ctx),
      loadRates(ctx, addDays(period.desde, -2), lastKey),
      loadTxInRange(ctx, period.desde, period.hasta, tz),
    ]);
    const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
    const preferred = resolvePreferredCurrency(prefs, txs.rows.map((t) => t.preferred_currency_code));
    const result = summarize(txs.rows, lookup, period, {
      today,
      tz,
      preferredCurrency: preferred.code,
      rates,
      groups,
      top: typeof args.top === "number" ? args.top : 5,
    });
    result.avisos.push(...truncationNotice(txs.truncated), ...zoneNotice(zone));
    if (preferred.inferred) result.avisos.push(`No hay divisa preferida guardada; se usa ${preferred.code}.`);
    return result;
  },
};

const estadoPresupuestos: ToolCore = {
  name: "estado_presupuestos",
  title: "Estado de los presupuestos",
  plan: "gratis",
  description:
    "Devuelve cada presupuesto del usuario en su periodo actual: límite, gastado, porcentaje, lo que queda, días restantes " +
    "y si va en camino, en riesgo (desde el 80 %), al límite (gastado justo) o excedido. Los días restantes cuentan hoy.",
  async run(ctx, args) {
    const prefsP = loadPrefs(ctx);
    prefsP.catch(() => undefined); // si la zona falla antes de esperarla, que su rechazo no quede suelto
    const zone = await zoneOf(ctx, args, prefsP);
    const tz = zone.tz;
    const today = dayInZone(ctx.now, tz);
    const todayUtc = todayUtcKey(ctx);
    const [budgets, lookup, rates, prefs] = await Promise.all([
      ctx.reader.all<BudgetRow>("budgets", [["select", COLUMNS.budgets], NOT_DELETED, ORDER_ID]),
      loadLookup(ctx),
      loadRates(ctx, todayUtc),
      prefsP,
    ]);
    const fw = firstWeekday(prefs, args);
    const soloActivos = args.solo_activos !== false;
    // Se leen solo los días que cubren los presupuestos que se van a enseñar: un «único» inactivo de hace años no
    // arrastra años de movimientos. La pantalla de Presupuestos cuenta también lo futuro, así que `hasta` llega al
    // final de cada periodo, no a hoy.
    const shown = budgets.rows.filter((b) => !soloActivos || isBudgetActive(b));
    let from: Day | null = null;
    let to: Day | null = null;
    for (const b of shown) {
      const p = budgetPeriod(b, today, tz, fw, ctx.diaDeCobro);
      if (!from || p.desde < from) from = p.desde;
      if (!to || p.hasta > to) to = p.hasta;
    }
    const txs = from && to ? await loadTxInRange(ctx, from, to, tz) : { rows: [] as TxRow[], truncated: false };
    const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
    const result = budgetStatuses(budgets.rows, txs.rows, lookup, { today, todayUtc, tz, rates, groups, firstWeekday: fw, soloActivos, payday: ctx.diaDeCobro });
    return {
      ...result,
      zona_horaria: tz,
      avisos: [...result.avisos, ...truncationNotice(txs.truncated || budgets.truncated), ...zoneNotice(zone)],
    };
  },
};

const listarRecurrentes: ToolCore = {
  name: "listar_recurrentes",
  title: "Pagos recurrentes",
  plan: "gratis",
  description:
    "Devuelve los pagos recurrentes y programados del usuario con su importe, frecuencia, próximo cobro, último movimiento " +
    "enlazado y equivalente mensual y anual, más los totales de suscripciones y recurrentes. Marca los que conviene revisar: " +
    "sin movimientos recientes enlazados o con la fecha de cobro ya pasada.",
  async run(ctx, args) {
    const prefsP = loadPrefs(ctx);
    prefsP.catch(() => undefined); // si la zona falla antes de esperarla, que su rechazo no quede suelto
    const zone = await zoneOf(ctx, args, prefsP);
    const tz = zone.tz;
    const today = dayInZone(ctx.now, tz);
    const todayUtc = todayUtcKey(ctx);
    const [payments, lookup, rates, prefs, linked] = await Promise.all([
      ctx.reader.all<ScheduledPaymentRow>("scheduled_payments", [["select", COLUMNS.scheduled], NOT_DELETED, ORDER_ID]),
      loadLookup(ctx),
      loadRates(ctx, todayUtc),
      prefsP,
      ctx.reader.all<Pick<TxRow, "scheduled_payment_ref" | "date" | "local_day">>("tx_items", [
        ["select", "scheduled_payment_ref,date,local_day"],
        NOT_DELETED,
        ["scheduled_payment_ref", "not.is.null"],
        ORDER_ID,
      ]),
    ]);
    const lastLinked = new Map<string, Day>();
    for (const t of linked.rows) {
      const day = txDay(t, tz);
      if (!t.scheduled_payment_ref || !day || day > today) continue;
      const prev = lastLinked.get(t.scheduled_payment_ref);
      if (!prev || day > prev) lastLinked.set(t.scheduled_payment_ref, day);
    }
    const preferred = resolvePreferredCurrency(prefs, payments.rows.map((p) => p.currency_code));
    const result = listRecurring(payments.rows, lastLinked, lookup, {
      today,
      todayUtc,
      tz,
      preferredCurrency: preferred.code,
      rates,
      soloActivos: args.solo_activos !== false,
    });
    result.avisos.push(...truncationNotice(payments.truncated || linked.truncated), ...zoneNotice(zone));
    return result;
  },
};

export const TOOL_CORES: ToolCore[] = [listarCuentas, listarCategorias, buscarMovimientos, resumenPeriodo, estadoPresupuestos, listarRecurrentes];

/**
 * Punto de extensión Pro. Hoy no se consulta ningún entitlement: la decisión es gratis por defecto. Cuando una
 * herramienta pase a "pro", aquí se leerá el entitlement del usuario (el gateway ya lo verifica para la IA de la app).
 */
export function planAllows(plan: Plan, entitlement: { pro: boolean }): boolean {
  return plan === "gratis" || entitlement.pro;
}
