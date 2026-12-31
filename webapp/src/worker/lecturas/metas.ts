/**
 * Metas de ahorro, el cuarto chip de Planificación (lote 13 de la auditoría del 16-dic-2026). Port de la lectura de
 * `MetasServicio.foto` (Yala/App/Logic/Metas24/MetasServicio.swift); los números son de `metasCalculo.ts`.
 *
 * Una meta guarda lo que decidió la persona (objetivo, monto al mes, cuentas, apartado inicial y movimientos en JSON).
 * Lo que lleva se CALCULA con los registros de sus cuentas, igual que en la app.
 *
 * `savings_goals` necesita su permiso de lectura (`webapp/supabase/web4_01_metas_lectura.sql`). Sin él, o sin la tabla,
 * se contesta `disponible: false` y la pantalla dice que Metas aún no está en la web. Sin `annual_yield_rate` o sin
 * `meta_ref`, se lee sin ellos y se avisa.
 */
import { NOT_DELETED, UpstreamError } from "../../../../shared-core/src/data";
import { computeBalances } from "../../../../shared-core/src/logic/balances";
import { dayInZone, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, normalizeCode, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import { categoryOf } from "../../../../shared-core/src/logic/lookup";
import { isIncomeOf } from "../../../../shared-core/src/logic/summary";
import { num, type AccountRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { hexColor, loadLookup, loadPrefs, loadRates, zoneNotice, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import {
  barras as barrasDe,
  baja as bajaDe,
  cents,
  estado as estadoDe,
  importe,
  llegas as llegasDe,
  mesDe,
  necesitasAlMes,
  paraMetas as paraMetasDe,
  ritmo as ritmoDe,
  sinAsignar as sinAsignarDe,
  tasaDeAhorro as tasaDeAhorroDe,
  tasaMensual,
  entradas as entradasDe,
  usos as usosDe,
  type Ajuste,
  type Barra,
  type Fila,
  type Meta,
  type Mes,
  type TipoDeAjuste,
} from "./metasCalculo";

// ─── Lo que contesta ───────────────────────────────────────────────────────────────────────────────────────────

export interface MovimientoDeMeta {
  /** Lo que decidió la persona, o `entro`: lo que la meta recibió en un mes de lo que entró a sus cuentas. */
  tipo: TipoDeAjuste | "entro";
  /** El día del movimiento; en `entro`, el primero del mes. */
  fecha: Day;
  /** `null` en `entro`, que puede venir de varias cuentas. */
  cuenta: string | null;
  divisa: string;
  /** Con signo. */
  monto: number;
}

export interface MetaLeida {
  id: string;
  nombre: string;
  divisa: string;
  color: string | null;
  actual: number;
  objetivo: number;
  /** Lo que recibe al mes de lo que entra. */
  mensual: number;
  fecha: Day | null;
  /** El mes en que llega a su ritmo; `null` si no llega en 20 años. */
  llegas: Mes | null;
  /** Con fecha: cuánto haría falta al mes para llegar a tiempo. */
  necesitas: number | null;
  /** Lo que le entra al mes a su ritmo de ahora, en la divisa de la meta. */
  ritmo: number;
  cumplida: boolean;
  /** Dónde está: lo apartado en cada cuenta, en la divisa de la cuenta. `nombre: null` si la cuenta ya no está. */
  por_cuenta: { id: string; nombre: string | null; divisa: string; monto: number }[];
  /** En céntimos de la meta. */
  barras: Barra[];
  movimientos: MovimientoDeMeta[];
  /** Lo que aparta en cada mes pedido, en la divisa de la meta. */
  aparta?: Record<Mes, number>;
}

export interface CuentaDeMetas {
  id: string;
  nombre: string;
  divisa: string;
  saldo: number;
  /** Negativo si la cuenta bajó por debajo de lo apartado. */
  sin_asignar: number;
  trea: number | null;
  /** Depósito a plazo: el día en que vence. */
  vence: Day | null;
}

export interface Metas {
  hoy: Day;
  /** `false`: la nube aún no deja leer las metas desde la web. */
  disponible: boolean;
  /** Sin archivar, en el orden de la app; las cumplidas, con `cumplida`. */
  metas: MetaLeida[];
  cuentas: CuentaDeMetas[];
  /** La cuenta con más dinero sin meta. */
  sin_asignar: { cuenta: string; divisa: string; monto: number } | null;
  /** La primera cuenta que bajó por debajo de lo apartado. */
  baja: { cuenta: string; divisa: string; faltan: number } | null;
  /** Qué parte de lo que entró este mes fue a las metas. */
  tasa_de_ahorro: number | null;
  /** Lo que faltó leer: `trea` (sin interés) o `usos` (sin «Usar» ni interés registrado). */
  sin: ("trea" | "usos")[];
  /** Hay cuentas de metas sin ninguna cuenta para leer, o las metas pidieron más de lo que la nube da de una vez. */
  incompleto: boolean;
  avisos: string[];
  /** Sin metas y sin ninguna cuenta que pueda llenar una: lo primero es crearla (`MetasListView.emptyState`). */
  sin_cuentas?: true;
}

// ─── Leer ──────────────────────────────────────────────────────────────────────────────────────────────────────

interface MetaRow {
  sync_id: string;
  name: string | null;
  target_amount: number | string | null;
  target_date: string | null;
  monthly_amount: number | string | null;
  currency_code: string | null;
  account_ids_raw: string | null;
  initial_allocations_raw: string | null;
  movements_raw: string | null;
  color_hex: string | null;
  sort_order: number | null;
  is_archived: boolean | null;
  created_at: string | null;
}

type RegistroRow = Pick<TxRow, "sync_id" | "date" | "local_day" | "amount" | "currency_code" | "category_ref" | "account_ref" | "balance_adjustment_type" | "transfer_pair_id"> & {
  created_at: string | null;
  meta_ref?: string | null;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const POR_ID: [string, string] = ["order", "sync_id.asc"];
const ms = (v: string | null | undefined) => (v ? Date.parse(v) : NaN);

/** La nube no deja leer la tabla (42501) o aún no la tiene (PGRST205/42P01): Metas no está disponible, no es un error. */
export function sinPermiso(e: unknown): boolean {
  if (!(e instanceof UpstreamError)) return false;
  return e.status === 403 || e.status === 404 || /42501|PGRST205|42P01/.test(e.message);
}

/** «A,B» → ids en minúsculas, sin repetir, en su orden (`SavingsGoal.accountIDs`). */
export function cuentasDe(raw: string | null): string[] {
  const vistas = new Set<string>();
  for (const p of (raw ?? "").split(",")) {
    const id = p.trim().toLowerCase();
    if (UUID.test(id)) vistas.add(id);
  }
  return [...vistas];
}

/** `{ "<cuenta>": céntimos }`. Un JSON que no se lee da vacío, como en la app. */
export function inicialDe(raw: string | null): Record<string, number> {
  if (!raw) return {};
  try {
    const o = JSON.parse(raw) as unknown;
    if (!o || typeof o !== "object" || Array.isArray(o)) return {};
    const out: Record<string, number> = {};
    for (const [k, v] of Object.entries(o)) if (UUID.test(k) && typeof v === "number" && Number.isInteger(v)) out[k.toLowerCase()] = v;
    return out;
  } catch {
    return {};
  }
}

const TIPOS: readonly TipoDeAjuste[] = ["agregar", "retirar", "usar", "baja", "interes"];

/** `[MetasCalculo.Ajuste]` con fechas en segundos desde 1970. Uno ilegible deja la lista vacía, como `JSONDecoder`. */
export function ajustesDe(raw: string | null): Ajuste[] {
  if (!raw) return [];
  try {
    const lista = JSON.parse(raw) as unknown;
    if (!Array.isArray(lista)) return [];
    const out: Ajuste[] = [];
    for (const x of lista as Record<string, unknown>[]) {
      const { tipo, cuenta, monto, fecha } = x ?? {};
      if (!TIPOS.includes(tipo as TipoDeAjuste) || typeof cuenta !== "string" || !UUID.test(cuenta)) return [];
      if (typeof monto !== "number" || !Number.isInteger(monto) || typeof fecha !== "number" || !Number.isFinite(fecha)) return [];
      out.push({ tipo: tipo as TipoDeAjuste, cuenta: cuenta.toLowerCase(), monto, fecha: fecha * 1000 });
    }
    return out;
  } catch {
    return [];
  }
}

/** Los registros de las cuentas de metas. Sin `meta_ref` en la nube, se leen sin él. */
async function registros(ctx: ToolContext, cuentas: string[]): Promise<{ rows: RegistroRow[]; truncated: boolean; conRef: boolean }> {
  if (!cuentas.length) return { rows: [], truncated: false, conRef: true };
  const base = "sync_id,date,local_day,amount,currency_code,category_ref,account_ref,balance_adjustment_type,transfer_pair_id,created_at";
  const leer = (select: string) => ctx.reader.all<RegistroRow>("tx_items", [["select", select], NOT_DELETED, ["account_ref", `in.(${cuentas.join(",")})`], POR_ID]);
  try {
    return { ...(await leer(`${base},meta_ref`)), conRef: true };
  } catch {
    // Sin la columna (42703) se lee sin ella. Si el fallo era otro, la segunda lectura también falla y se contesta error.
    return { ...(await leer(base)), conRef: false };
  }
}

const PAR = /^[0-9A-Za-z-]{1,64}$/;
const TROZO_DE_PARES = 100;

/**
 * La otra pata de cada transferencia leída (YAL-557, `MetasServicio.patasDeOrigen`). Pasar dinero de tu cuenta de sueldo a
 * la de ahorros guarda dos registros; `registros` solo lee las cuentas de metas, y sin la pata que sale `entradas` no sabe
 * de dónde vino lo que entra y no lo reparte. Solo dicen el origen: no entran en ningún saldo. En trozos, para no pasar
 * el largo de la URL.
 */
async function patasDeOrigen(ctx: ToolContext, leidas: readonly RegistroRow[]): Promise<{ rows: RegistroRow[]; truncated: boolean }> {
  const pares = [...new Set(leidas.filter((r) => r.balance_adjustment_type === "transfer" && r.transfer_pair_id).map((r) => r.transfer_pair_id!))]
    .filter((p) => PAR.test(p))
    .sort();
  if (!pares.length) return { rows: [], truncated: false };
  const ya = new Set(leidas.map((r) => r.sync_id));
  const select = "sync_id,date,local_day,amount,currency_code,category_ref,account_ref,balance_adjustment_type,transfer_pair_id,created_at";
  const trozos: string[][] = [];
  for (let i = 0; i < pares.length; i += TROZO_DE_PARES) trozos.push(pares.slice(i, i + TROZO_DE_PARES));
  const leidos = await Promise.all(
    trozos.map((t) =>
      ctx.reader.all<RegistroRow>("tx_items", [["select", select], NOT_DELETED, ["balance_adjustment_type", "eq.transfer"], ["transfer_pair_id", `in.(${t.join(",")})`], POR_ID]),
    ),
  );
  return { rows: leidos.flatMap((l) => l.rows).filter((r) => !ya.has(r.sync_id)), truncated: leidos.some((l) => l.truncated) };
}

/** Cuándo vence cada depósito a plazo. Sin la columna, ninguno. */
async function vencimientos(ctx: ToolContext, tz: string): Promise<Map<string, Day>> {
  try {
    const { rows } = await ctx.reader.all<{ sync_id: string; term_deposit_maturity: string | null }>("accounts", [["select", "sync_id,term_deposit_maturity"], NOT_DELETED, ["term_deposit_maturity", "not.is.null"], POR_ID]);
    return new Map(rows.filter((r) => r.term_deposit_maturity).map((r) => [r.sync_id.toLowerCase(), dayInZone(r.term_deposit_maturity!, tz)]));
  } catch {
    return new Map();
  }
}

/** La TREA de cada cuenta. Sin la columna, ninguna. */
async function treas(ctx: ToolContext): Promise<Map<string, number> | null> {
  try {
    const { rows } = await ctx.reader.all<{ sync_id: string; annual_yield_rate: number | string | null }>("accounts", [
      ["select", "sync_id,annual_yield_rate"],
      NOT_DELETED,
      ["annual_yield_rate", "not.is.null"],
      POR_ID,
    ]);
    const out = new Map<string, number>();
    for (const r of rows) {
      const v = num(r.annual_yield_rate);
      if (v !== null && Number.isFinite(v) && v > 0) out.set(r.sync_id.toLowerCase(), v);
    }
    return out;
  } catch {
    // Sin la columna, o sin poder leerla: las metas salen sin interés.
    return null;
  }
}

/** El importe de un registro en la divisa de su cuenta (`AccountBalanceCalculator.amountInAccountCurrency`). */
function enLaCuenta(r: RegistroRow, divisa: string | null, rates: RateBook): number | null {
  const raw = num(r.amount);
  if (raw === null) return null;
  const from = normalizeCode(r.currency_code ?? "USD");
  const to = normalizeCode(divisa);
  const key = r.date ? utcDateKey(r.date) : null;
  if (from && to && from !== to && key) return convertOn(raw, from, to, key, rates)?.value ?? raw;
  return raw;
}

/** Con `meses`, cada meta trae además lo que aparta en cada uno (`aparta`): lo pide el Flujo de caja. */
export async function metas(ctx: ToolContext, meses: readonly Mes[] = []): Promise<Metas> {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zonaP = zoneOf(ctx, {}, prefsP);
  const filasP = ctx.reader.all<MetaRow>("savings_goals", [
    ["select", "sync_id,name,target_amount,target_date,monthly_amount,currency_code,account_ids_raw,initial_allocations_raw,movements_raw,color_hex,sort_order,is_archived,created_at"],
    NOT_DELETED,
    POR_ID,
  ]);
  filasP.catch(() => undefined);
  const zona = await zonaP;
  const hoy = dayInZone(ctx.now, zona.tz);
  const vacia: Metas = { hoy, disponible: true, metas: [], cuentas: [], sin_asignar: null, baja: null, tasa_de_ahorro: null, sin: [], incompleto: false, avisos: zoneNotice(zona) };
  let leidas: Awaited<typeof filasP>;
  try {
    leidas = await filasP;
  } catch (e) {
    if (sinPermiso(e)) return { ...vacia, disponible: false };
    throw e;
  }
  return calcular(ctx, leidas.rows, leidas.truncated, zona.tz, vacia, meses);
}

/** ¿No hay ninguna cuenta propia sin archivar? Si no se puede leer, se supone que sí la hay. */
async function sinCuentas(ctx: ToolContext): Promise<boolean> {
  try {
    const { rows } = await ctx.reader.all<Pick<AccountRow, "is_archived" | "is_system_account">>("accounts", [["select", "sync_id,is_archived,is_system_account"], NOT_DELETED, POR_ID]);
    return !rows.some((a) => a.is_archived !== true && a.is_system_account !== true);
  } catch {
    return false;
  }
}

async function calcular(ctx: ToolContext, filas: MetaRow[], cortadas: boolean, tz: string, vacia: Metas, meses: readonly Mes[]): Promise<Metas> {
  const goals = filas
    .filter((r) => r.is_archived !== true)
    .sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0) || (ms(a.created_at) || 0) - (ms(b.created_at) || 0));
  if (!goals.length) return { ...vacia, incompleto: cortadas, ...((await sinCuentas(ctx)) ? { sin_cuentas: true as const } : {}) };

  const lookup = await loadLookup(ctx);
  // Las cuentas que la app lee: sin archivar y sin las de sistema (`MetasServicio.tablasDelAlmacen`).
  const cuentasPorId = new Map<string, AccountRow>();
  for (const a of lookup.accounts.values()) if (a.is_archived !== true && a.is_system_account !== true) cuentasPorId.set(a.sync_id.toLowerCase(), a);
  const cuentasDeMetas = new Set(goals.flatMap((g) => cuentasDe(g.account_ids_raw)).filter((id) => cuentasPorId.has(id)));
  const ids = [...cuentasDeMetas].sort();

  const [regs, tasas, plazos] = await Promise.all([registros(ctx, ids), treas(ctx), vencimientos(ctx, tz)]);
  const origenes = await patasDeOrigen(ctx, regs.rows);
  const nowMs = ctx.now.getTime();
  const todayUtc = utcDateKey(ctx.now)!;
  const desde = regs.rows.reduce((min, r) => {
    const k = r.date ? utcDateKey(r.date) : null;
    return k && k < min ? k : min;
  }, todayUtc);
  const rates = await loadRates(ctx, desde, todayUtc);

  const divisaDe = (id: string) => cuentasPorId.get(id)?.currency_code ?? null;
  // Hasta el final de hoy en la zona: lo fechado después aún no llegó.
  const esFuturo = (r: RegistroRow) => {
    const d = r.date ? dayInZone(r.date, tz) : r.local_day;
    return d !== null && d > vacia.hoy;
  };
  const leidos: Fila[] = [];
  // Las patas de origen van con las demás solo para `entradas`: el saldo sigue saliendo de `regs.rows`.
  for (const r of [...regs.rows, ...origenes.rows]) {
    const cuenta = r.account_ref?.toLowerCase() ?? null;
    const fecha = ms(r.date) || ms(r.local_day ? `${r.local_day}T12:00:00Z` : null);
    const monto = cuenta ? enLaCuenta(r, divisaDe(cuenta), rates) : null;
    // Lo fechado después de hoy aún no llegó: ni entra ni baja una meta (`hasta: finDeHoy` en la app).
    if (!cuenta || monto === null || !Number.isFinite(fecha) || esFuturo(r)) continue;
    leidos.push({
      cuenta,
      monto,
      fecha,
      creado: ms(r.created_at) || fecha,
      esIngreso: isIncomeOf(categoryOf(lookup, r), r),
      tipoAjuste: r.balance_adjustment_type,
      parTransferencia: r.transfer_pair_id,
      metaRef: regs.conRef ? (r.meta_ref ?? null) : null,
    });
  }
  const hasta = Number.POSITIVE_INFINITY;

  // El saldo de hoy de cada cuenta de metas, en céntimos de la cuenta.
  const saldosLeidos = computeBalances(
    ids.map((id) => ({ ...cuentasPorId.get(id)!, sync_id: id })),
    regs.rows.map((r) => ({ account_ref: r.account_ref?.toLowerCase() ?? null, amount: r.amount, currency_code: r.currency_code, date: r.date, local_day: r.local_day })),
    "PEN",
    rates,
    { incluirArchivadas: true, todayUtc, today: vacia.hoy, tz },
  );
  const saldos = new Map(saldosLeidos.cuentas.map((c) => [c.id.toLowerCase(), cents(c.saldo)]));

  // Cuenta → divisa de la meta, con la tasa de hoy (`MetasServicio.factores`).
  const factores = (g: MetaRow) => {
    const out: Record<string, number> = {};
    for (const id of cuentasDe(g.account_ids_raw)) {
      const d = divisaDe(id);
      if (!d || normalizeCode(d) === normalizeCode(g.currency_code)) continue;
      const v = convertOn(1, d, g.currency_code, todayUtc, rates)?.value;
      if (v !== undefined && Number.isFinite(v) && v > 0) out[id] = v;
    }
    return out;
  };
  const base: Meta[] = goals.map((g) => ({
    id: g.sync_id.toLowerCase(),
    objetivo: cents(num(g.target_amount) ?? 0),
    montoMensual: cents(num(g.monthly_amount) ?? 0),
    cuentas: cuentasDe(g.account_ids_raw),
    creada: ms(g.created_at) || 0,
    inicial: inicialDe(g.initial_allocations_raw),
    ajustes: ajustesDe(g.movements_raw),
    factor: factores(g),
  }));
  const usos = usosDe(leidos, base, hasta);
  const lista = base.map((m) => (usos.get(m.id)?.length ? { ...m, ajustes: [...(m.ajustes ?? []), ...usos.get(m.id)!] } : m));
  const entradas = entradasDe(leidos, cuentasDeMetas, hasta);
  const e = estadoDe(lista, entradas, tz);

  const cuentas: CuentaDeMetas[] = [];
  let baja: Metas["baja"] = null;
  let mayor: Metas["sin_asignar"] = null;
  // En el orden en que las metas las nombran, sin repetir (`MetasListView.cuentasDeMetas`).
  const orden = [...new Set(lista.flatMap((m) => m.cuentas))].filter((id) => cuentasDeMetas.has(id));
  for (const id of orden) {
    const a = cuentasPorId.get(id)!;
    const saldo = saldos.get(id) ?? 0;
    const libre = sinAsignarDe(saldo, id, e);
    cuentas.push({ id, nombre: a.name?.trim() ?? "", divisa: a.currency_code ?? "", saldo: importe(saldo), sin_asignar: importe(libre), trea: tasas?.get(id) ?? null, vence: plazos.get(id) ?? null });
    if (libre > 0 && (!mayor || libre > cents(mayor.monto) || (libre === cents(mayor.monto) && id < mayor.cuenta))) mayor = { cuenta: id, divisa: a.currency_code ?? "", monto: importe(libre) };
  }
  // La primera por id, como la app.
  for (const id of [...cuentasDeMetas].sort()) {
    const b = bajaDe(saldos.get(id) ?? 0, id, lista, e);
    if (b) {
      baja = { cuenta: id, divisa: divisaDe(id) ?? "", faltan: importe(b.faltan) };
      break;
    }
  }

  const metas = goals.map((g, i): MetaLeida => {
    const meta = lista[i]!;
    const actual = e.total(meta.id, meta.factor);
    const r = ritmoDe(meta, e, nowMs, tz);
    // La mayor TREA de sus cuentas (`MetasServicio.tasaMensual`).
    const trea = Math.max(0, ...meta.cuentas.map((id) => tasas?.get(id) ?? 0));
    const tasa = tasaMensual(trea);
    const fecha = ms(g.target_date);
    const divisa = g.currency_code ?? "PEN";
    const movs: MovimientoDeMeta[] = (meta.ajustes ?? []).map((a) => ({
      tipo: a.tipo,
      fecha: dayInZone(new Date(a.fecha), tz),
      cuenta: cuentasPorId.get(a.cuenta)?.name?.trim() ?? null,
      divisa: divisaDe(a.cuenta) ?? divisa,
      monto: importe(a.monto),
    }));
    for (const [mes, monto] of e.repartidoPorMes.get(meta.id) ?? []) {
      if (monto > 0) movs.push({ tipo: "entro", fecha: `${mes}-01`, cuenta: null, divisa, monto: importe(monto) });
    }
    movs.sort((a, b) => b.fecha.localeCompare(a.fecha));
    return {
      id: g.sync_id,
      nombre: g.name?.trim() ?? "",
      divisa,
      color: hexColor(g.color_hex),
      actual: importe(actual),
      objetivo: importe(meta.objetivo),
      mensual: importe(meta.montoMensual),
      fecha: Number.isFinite(fecha) ? dayInZone(new Date(fecha), tz) : null,
      llegas: llegasDe(actual, meta.objetivo, r, tasa, nowMs, tz),
      necesitas: Number.isFinite(fecha) ? importe(necesitasAlMes(actual, meta.objetivo, fecha, nowMs, tz)) : null,
      ritmo: importe(r),
      cumplida: meta.objetivo > 0 && actual >= meta.objetivo,
      por_cuenta: meta.cuentas.map((id) => ({
        id,
        nombre: cuentasPorId.get(id)?.name?.trim() ?? null,
        divisa: divisaDe(id) ?? divisa,
        monto: importe(e.apartadoEn(meta.id, id)),
      })),
      barras: barrasDe(meta, e, tasa, nowMs, tz).map((b) => ({ ...b, monto: importe(b.monto) })),
      movimientos: movs,
      ...(meses.length ? { aparta: Object.fromEntries(meses.map((m) => [m, importe(paraMetasDe(m, [meta], e, nowMs, tz))])) } : {}),
    };
  });

  const mes = mesDe(nowMs, tz);
  const ingresos = entradas.filter((x) => mesDe(x.fecha, tz) === mes).reduce((s, x) => s + x.monto, 0);
  return {
    ...vacia,
    metas,
    cuentas,
    sin_asignar: mayor,
    baja,
    tasa_de_ahorro: tasaDeAhorroDe(mes, lista, e, ingresos),
    sin: [...(tasas === null ? (["trea"] as const) : []), ...(regs.conRef ? [] : (["usos"] as const))],
    incompleto: cortadas || regs.truncated || origenes.truncated,
  };
}


/**
 * `GET /api/metas/disponible`: cuánto se puede apartar de cada cuenta al crear una meta, en la divisa de la cuenta
 * (`MetaEditorView.libre`): lo que tiene sin asignar o, si ninguna meta la usa, su saldo de hoy.
 */
export async function disponibleParaMetas(ctx: ToolContext): Promise<{ cuentas: { id: string; divisa: string; disponible: number; en_usd: number | null }[] }> {
  const [foto, lookup] = await Promise.all([metas(ctx), loadLookup(ctx)]);
  const conMeta = new Map(foto.cuentas.map((c) => [c.id, c.sin_asignar]));
  const cuentas = [...lookup.accounts.values()].filter((a) => a.is_archived !== true && a.is_system_account !== true).map((a) => ({ ...a, sync_id: a.sync_id.toLowerCase() }));
  const sinMeta = cuentas.filter((a) => !conMeta.has(a.sync_id));
  const { rows } = await registros(ctx, sinMeta.map((a) => a.sync_id).sort());
  const hoyUtc = utcDateKey(ctx.now)!;
  const desde = rows.reduce((min, r) => {
    const k = r.date ? utcDateKey(r.date) : null;
    return k && k < min ? k : min;
  }, hoyUtc);
  const { tz } = await zoneOf(ctx, {}, loadPrefs(ctx));
  const tasas = await loadRates(ctx, desde, hoyUtc);
  const saldos = computeBalances(
    sinMeta,
    rows.map((r) => ({ account_ref: r.account_ref?.toLowerCase() ?? null, amount: r.amount, currency_code: r.currency_code, date: r.date, local_day: r.local_day })),
    "PEN",
    tasas,
    { incluirArchivadas: true, todayUtc: hoyUtc, today: foto.hoy, tz },
  );
  for (const c of saldos.cuentas) conMeta.set(c.id.toLowerCase(), importe(cents(c.saldo)));
  const enUsd = (divisa: string | null) => convertOn(1, divisa, "USD", hoyUtc, tasas)?.value ?? null;
  return { cuentas: cuentas.map((a) => ({ id: a.sync_id, divisa: (a.currency_code ?? "").toUpperCase(), disponible: Math.max(0, conMeta.get(a.sync_id) ?? 0), en_usd: enUsd(a.currency_code) })) };
}
