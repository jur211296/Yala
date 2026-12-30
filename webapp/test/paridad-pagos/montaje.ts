/** Pagos planificados con los ejemplos de los tickets de paridad (YAL-823), de punta a punta por `app.ts` con la nube falsa. */
import type { ScheduleRow } from "../../../shared-core/src/logic/schedule";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

export type Fila = Record<string, unknown>;
export type Llamada = { fn: string; args: Record<string, unknown> };

export const TZ = "America/Lima";
export const CTA = "aaaaaaaa-0000-4000-8000-000000000001";
export const SUB = "cccccccc-0000-4000-8000-000000000001";
const pid = (n: number) => `99999999-0000-4000-8000-00000000000${n}`;
export const P = { a: pid(1), b: pid(2), c: pid(3), d: pid(4) };

/** Medianoche de Lima, como guarda la app las fechas del pago. */
export const lima = (d: string) => `${d}T05:00:00.000Z`;

export function pago(o: Partial<ScheduleRow> & { sync_id: string } & Fila): ScheduleRow {
  return {
    name: "Pago", note: null, amount: 100, currency_code: "PEN", transaction_type: "expense", account_ref: CTA, subcategory_ref: null, payment_category: "recurring",
    is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1, next_due_date: lima("2026-12-15"), end_date: null, day_of_month: null, selected_weekdays: null,
    yearly_month: null, yearly_day: null, is_active: true, is_variable_amount: false, created_at: lima("2025-01-01"), last_paid_date: null, skipped_dates_raw: [],
    group_zone_id: null, split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null, loan_principal: null, sale_total: null,
    sale_person_zone_id: null, ...o,
  } as ScheduleRow;
}

export const registro = (n: number, ref: string, dia: string, amount = -100): Fila => ({
  sync_id: `eeeeeeee-0000-4000-8000-00000000000${n}`, scheduled_payment_ref: ref, date: `${dia}T17:00:00.000Z`, local_day: dia, amount, currency_code: "PEN", account_ref: CTA, note: null,
});

/** Una sesión el `hoy` que se pida, a mediodía en Lima. */
export async function montar(hoy: string, pagos: ScheduleRow[], registros: Fila[] = [], prefs: Fila[] = [], extra: { env?: Record<string, unknown>; responde?: (url: URL, init: RequestInit | undefined, fn: string | undefined) => Response | undefined } = {}) {
  const ahora = Date.parse(`${hoy}T17:00:00.000Z`);
  const supabase = await FakeSupabase.create();
  const env = makeEnv(extra.env as never);
  supabase.now = () => ahora / 1000;
  // La firma se comprueba con el reloj de verdad: con una hora de vida, estas pruebas fallaban desde el 29-dic-2026 por la tarde.
  supabase.accessTtl = 100 * 365 * 86_400;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    const propia = extra.responde?.(url, init, fn);
    if (propia) return propia;
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, noop: false });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(env, supabase.jwks), appVerify: makeAppVerifier(env, supabase.jwks), nowSec: () => ahora / 1000, nowMs: () => ahora });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: TZ }, ...prefs]);
  supabase.seed("accounts", ana, [{ sync_id: CTA, name: "BCP", currency_code: "PEN", is_archived: false, is_system_account: false }]);
  supabase.seed("categories", ana, [{ sync_id: "bbbbbbbb-0000-4000-8000-000000000001", name: "Hogar", is_income: false, is_visible: true, sort_order: 0 }]);
  supabase.seed("subcategories", ana, [{ sync_id: SUB, name: "Servicios", category_ref: "bbbbbbbb-0000-4000-8000-000000000001", is_visible: true, sort_order: 0 }]);
  supabase.seed("scheduled_payments", ana, pagos as unknown as Fila[]);
  supabase.seed("tx_items", ana, registros);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());

  const leer = async <T>(ruta: string) => (await (await browser.request(ruta)).json()) as T;
  const guardar = (cuerpo: Fila) => mandar("/api/pagos/guardar", cuerpo);
  const mandar = async (ruta: string, cuerpo: Fila) => {
    const raw = JSON.stringify(cuerpo);
    const r = await browser.request(ruta, {
      method: "POST",
      body: raw,
      headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
    });
    return { status: r.status, body: (await r.json()) as Fila };
  };
  /** Las columnas de la última escritura, sin sus unidades. */
  const escrito = (): Fila => Object.assign({}, ...Object.values((llamadas.at(-1)?.args.p_fields ?? {}) as Record<string, Fila>));
  return { leer, guardar, mandar, escrito, llamadas, supabase, ana, pedir: (ruta: string) => browser.request(ruta) };
}
