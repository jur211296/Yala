/**
 * Lectura de PostgREST con el token del USUARIO: la sesión de Supabase de solo lectura que el Worker guarda cifrada
 * (nunca la de Claude, que no es un token de Supabase). Nunca `service_role`: el filtro por usuario lo pone RLS, y
 * con `role = yala_mcp_reader` PostgREST no deja hacer nada que no sea SELECT.
 *
 * Solo hay GET, y además todo sale por la lista cerrada de `egress.ts`. Este módulo no tiene ninguna forma de
 * escribir, a propósito: la herramienta que escriba (fase 3) irá en otro módulo y en otra herramienta, como pide la
 * revisión de Anthropic.
 */
import type { SupabaseEnv } from "./supabaseEnv";
import { defaultFetch, guardSupabase, type Fetcher } from "./egress";

export type { Fetcher } from "./egress";

export class UpstreamError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message);
  }
}

/** Tope de filas por consulta. Protege la latencia del Worker; si se alcanza, se avisa en la respuesta. */
export const MAX_ROWS = 20_000;
const PAGE = 1000;

export interface ReadResult<T> {
  rows: T[];
  truncated: boolean;
}

export class YalaReader {
  private readonly fetcher: Fetcher;

  /**
   * `maxRows` es el tope por consulta de `all()` cuando el llamador no pasa otro. El conector usa `MAX_ROWS`; el
   * gateway, uno menor, porque responde dentro del tiempo de una pregunta del chat.
   */
  constructor(
    private readonly env: SupabaseEnv,
    private readonly token: string,
    fetcher: Fetcher = defaultFetch,
    private readonly maxRows: number = MAX_ROWS,
  ) {
    this.fetcher = guardSupabase(env, fetcher);
  }

  private url(table: string, params: [string, string][]): string {
    const u = new URL(`${this.env.SUPABASE_URL.replace(/\/+$/, "")}/rest/v1/${table}`);
    for (const [k, v] of params) u.searchParams.append(k, v);
    return u.toString();
  }

  /** Columnas opcionales que esta nube no tiene (42703): se quitan del `select` en las lecturas siguientes. */
  private readonly missing = new Set<string>();

  private withoutMissing(params: [string, string][]): [string, string][] {
    if (this.missing.size === 0) return params;
    return params.map(([k, v]) => (k === "select" ? [k, dropColumns(v, this.missing)] : [k, v]));
  }

  private async page<T>(table: string, params: [string, string][], offset: number, limit: number): Promise<T[]> {
    let asked = this.withoutMissing(params);
    const dropped: string[] = [];
    // Una columna opcional (`OPTIONAL_COLUMNS`) que esta nube no tiene o no deja leer: se lee sin ella, como si viniera
    // nula. Un 42703 nombra solo la primera que falta, así que se repite mientras quede alguna por quitar. Se recuerda solo
    // si la relectura funciona; si no, el error es otro y sale el de la relectura.
    for (;;) {
      try {
        const rows = await this.pageOnce<T>(table, asked, offset, limit);
        for (const c of dropped) this.missing.add(c);
        return rows;
      } catch (e) {
        const select = asked.find(([k]) => k === "select")?.[1] ?? "";
        const drop = e instanceof UpstreamError ? optionalColumnsToDrop(e.message, select) : [];
        if (drop.length === 0) throw e;
        dropped.push(...drop);
        asked = asked.map(([k, v]) => (k === "select" ? [k, dropColumns(v, new Set(drop))] : [k, v]));
      }
    }
  }

  private async pageOnce<T>(table: string, params: [string, string][], offset: number, limit: number): Promise<T[]> {
    const res = await this.fetcher(this.url(table, [...params, ["limit", String(limit)], ["offset", String(offset)]]), {
      method: "GET",
      headers: {
        apikey: this.env.SUPABASE_ANON_KEY,
        Authorization: `Bearer ${this.token}`,
        Accept: "application/json",
      },
    });
    if (!res.ok) {
      const body = await res.text().catch(() => "");
      throw new UpstreamError(res.status, `PostgREST ${table} ${res.status}: ${body.slice(0, 200)}`);
    }
    return (await res.json()) as T[];
  }

  /**
   * Lee todas las filas que casan, por páginas, hasta `max`. Para solo cuando una página llega VACÍA: si el
   * proyecto tuviera un `max_rows` por debajo de `PAGE`, una página corta no significa «ya no hay más».
   */
  async all<T>(table: string, params: [string, string][], max = this.maxRows): Promise<ReadResult<T>> {
    const rows: T[] = [];
    while (rows.length < max) {
      const batch = await this.page<T>(table, params, rows.length, Math.min(PAGE, max - rows.length));
      if (batch.length === 0) return { rows, truncated: false };
      rows.push(...batch);
    }
    return { rows, truncated: true };
  }

  /** Una sola página, para listados paginados por cursor. */
  async one<T>(table: string, params: [string, string][], limit: number): Promise<T[]> {
    return this.page<T>(table, params, 0, limit);
  }
}

/**
 * Columnas que una nube puede no tener todavía (llegan con una migración posterior al conector). Si PostgREST contesta
 * que no existe (42703) o que no se puede leer (42501, un permiso por columnas que no la incluye), `YalaReader` la quita
 * del `select` y relee: la fila llega sin ella y la lógica la trata como nula. `meta_ref`: metas 2.4 (manifest v17), el
 * «Usar» de una meta que no cuenta en el presupuesto. `refund_bag_id`: la unión de un gasto con sus devoluciones (2.4,
 * `qa/cloud/devoluciones_2_4_refund_bag.sql`); sin ella, cada devolución resta por su cuenta, como antes.
 */
export const OPTIONAL_COLUMNS: readonly string[] = Object.freeze(["meta_ref", "refund_bag_id"]);

/**
 * Las columnas opcionales de `select` que pueden explicar el error: la que nombra un 42703, o todas las pedidas ante un
 * 42501 (no dice cuál). Vacío si el error es otro.
 */
export function optionalColumnsToDrop(message: string, select: string): string[] {
  const asked = OPTIONAL_COLUMNS.filter((c) => select.split(",").some((x) => x.trim() === c));
  if (/42703/.test(message)) return asked.filter((c) => new RegExp(`\\b${c}\\b`).test(message));
  if (/42501/.test(message)) return asked;
  return [];
}

function dropColumns(select: string, drop: ReadonlySet<string>): string {
  return select
    .split(",")
    .filter((c) => !drop.has(c.trim()))
    .join(",");
}

export const COLUMNS = {
  accounts: "sync_id,name,currency_code,type,is_archived,exclude_from_statistics,is_system_account,parent_account_id",
  categories: "sync_id,name,is_income,is_visible,sort_order",
  subcategories: "sync_id,name,category_ref,nature_raw_value,is_visible,sort_order,is_system,is_default_seed",
  tags: "sync_id,name",
  tx:
    "sync_id,date,local_day,amount,currency_code,note,category_ref,subcategory_ref,account_ref,tag_refs," +
    "amount_in_preferred_currency,preferred_currency_code,is_exchange_rate_provisional,need_override," +
    "scheduled_payment_ref,balance_adjustment_type,transfer_pair_id,split_expense_id,split_lines_raw,meta_ref,refund_bag_id",
  txBalance: "account_ref,amount,currency_code,date,local_day",
  budgets:
    "sync_id,name,currency_code,limit_amount,period_type,start_date,end_date,natures,subcategory_ids,account_ids,tag_refs," +
    "is_active,include_shared_expenses",
  scheduled:
    "sync_id,name,amount,currency_code,transaction_type,is_recurring,recurrence_type,recurrence_interval,next_due_date,end_date," +
    "payment_category,is_active,last_paid_date,subcategory_ref,account_ref",
  /** Lo de `scheduled` más lo que pide el calendario de cobros (Yala web, `logic/schedule.ts`). */
  scheduledCalendar:
    "sync_id,name,amount,currency_code,transaction_type,is_recurring,recurrence_type,recurrence_interval,next_due_date,end_date," +
    "payment_category,is_active,last_paid_date,subcategory_ref,account_ref,created_at,day_of_month,selected_weekdays," +
    "yearly_month,yearly_day,skipped_dates_raw",
  /**
   * Lo de `accounts`, `categories` y `subcategories` más el ícono (nombre de SF Symbol) y el color. Solo los pide Yala web
   * (`ToolContext.apariencia`): el conector y el gateway siguen con las de arriba, y su contrato byte a byte no cambia.
   */
  accountsLook: "sync_id,name,currency_code,type,is_archived,exclude_from_statistics,is_system_account,parent_account_id,icon_name,color_hex",
  categoriesLook: "sync_id,name,is_income,is_visible,sort_order,icon_name,color_hex,is_system",
  subcategoriesLook: "sync_id,name,category_ref,nature_raw_value,is_visible,sort_order,is_system,is_default_seed,icon_name,color_hex",
  tagsLook: "sync_id,name,color_hex",
  rates: "sync_id,date_key,base,rates,timestamp",
  prefs: "key,value",
} as const;

/** Filtro común: las filas borradas son lápidas del sync (`deleted = true`), no datos. */
export const NOT_DELETED: [string, string] = ["deleted", "is.false"];
