/** Una Bandeja con los ejemplos de los tickets de paridad (YAL-821), de punta a punta por `app.ts` con la nube falsa. */
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import type { Borrador } from "../../src/worker/lecturas/bandeja";
import type { Preguntas } from "../../src/worker/lecturas/bandejaLazos";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

export type Llamada = { fn: string; args: Record<string, unknown> };
export type Fila = Record<string, unknown>;

/** 15-ene-2027 a las 17:00 UTC: mediodía en Lima. */
export const AHORA_MS = Date.parse("2027-01-15T17:00:00.000Z");
export const BCP = "aaaaaaaa-0000-4000-8000-000000000001";
const CAT = "bbbbbbbb-0000-4000-8000-000000000001";
export const SUB = "cccccccc-0000-4000-8000-000000000001";
export const ALQUILER = "99999999-0000-4000-8000-000000000001";
export const NETFLIX = "99999999-0000-4000-8000-000000000002";
const id = (n: string) => `dddddddd-0000-4000-8000-0000000000${n}`;
export const D = {
  alquiler: id("01"),
  wong: id("02"),
  descartado: id("03"),
  guardado: id("04"),
  sinRegistro: id("05"),
  cafePay: id("06"),
  cafeCorreo: id("07"),
  netflix: id("08"),
  unido: id("09"),
  suelto: id("0a"),
};
export const TX = { wong: "eeeeeeee-0000-4000-8000-000000000001", guardado: "eeeeeeee-0000-4000-8000-000000000002" };

export const borrador = (o: Fila): Fila => ({
  status_raw: "pending", note: null, amount: null, date: null, created_at: "2027-01-15T14:00:00.000Z", needs_user_input: [],
  source_type_raw: "voice", evidence: null, account_ref: BCP, subcategory_ref: SUB, tag_refs: null, cached_account_name: null,
  cached_subcategory_name: null, cached_currency_code: null, split_group_zone_id: null, origin_reason_key: null, ...o,
});
export const lazo = (o: Fila): Fila => ({ payment_ref: null, approved_ref: null, joined: false, join_info: null, notice_currency: null, ...o });
const pago = (o: Fila): Fila => ({
  note: null, currency_code: "PEN", is_variable_amount: false, transaction_type: "expense", account_ref: BCP, subcategory_ref: SUB, tag_refs: null,
  payment_category: "recurring", is_recurring: true, is_active: true, recurrence_type: "monthly", recurrence_interval: 1, day_of_month: null,
  selected_weekdays: null, yearly_month: null, yearly_day: null, end_date: null, last_paid_date: null, skipped_dates_raw: null, group_zone_id: null,
  sale_person_zone_id: null, created_at: "2026-01-01T00:00:00Z", ...o,
});

export const REGISTRO_UNIDO = {
  version: 1,
  holderSource: { source: "applePay", currencyCode: "PEN", hasExactTime: true },
  holderBefore: { note: "Tambo", amount: -20, date: Date.parse("2027-01-13T15:00:00.000Z"), accountShortcutID: BCP.toUpperCase() },
  holderAfter: { note: "Tambo", amount: -20.5, date: Date.parse("2027-01-13T15:00:00.000Z"), accountShortcutID: BCP.toUpperCase(), subcategoryShortcutID: SUB.toUpperCase() },
  members: [
    {
      facts: { source: "bankEmail", currencyCode: "PEN", last4: "4321", hasExactTime: false },
      fields: { note: "TAMBO SAC", amount: -20.5, date: Date.parse("2027-01-13T05:00:00.000Z"), subcategoryShortcutID: SUB.toUpperCase() },
      sourceTypeRaw: "emailAlert", evidence: "BCP · ****4321", createdAt: Date.parse("2027-01-13T16:00:00.000Z"), confidenceAmount: 1, joinedAt: 1,
    },
  ],
};

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  sb.seed("accounts", ana, [{ sync_id: BCP, name: "BCP", currency_code: "PEN", is_archived: false }]);
  sb.seed("categories", ana, [{ sync_id: CAT, name: "Casa", is_income: false }]);
  sb.seed("subcategories", ana, [{ sync_id: SUB, name: "Hogar", category_ref: CAT, is_system: false, is_default_seed: true }]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-15T06:00:00Z" }]);
  sb.seed("scheduled_payments", ana, [
    pago({ sync_id: ALQUILER, name: "Alquiler", amount: 1500, next_due_date: "2027-01-15T05:00:00.000Z" }),
    pago({ sync_id: NETFLIX, name: "Netflix", amount: 42, is_variable_amount: true, payment_category: "subscription", next_due_date: "2027-01-16T05:00:00.000Z" }),
  ]);
  const wong = { amount: -89.9, currency_code: "PEN", account_ref: BCP, local_day: "2027-01-14" };
  sb.seed("tx_items", ana, [
    { ...wong, sync_id: TX.wong, note: "Wong", date: "2027-01-14T18:00:00.000Z" },
    { ...wong, sync_id: TX.guardado, amount: -33, note: "Farmacia", date: "2027-01-10T18:00:00.000Z" },
  ]);
  const deFuera = { account_ref: null, subcategory_ref: null };
  sb.seed("inbox_drafts", ana, [
    borrador({ sync_id: D.alquiler, note: "Alquiler", amount: -1500, date: "2027-01-15T05:00:00.000Z", source_type_raw: "scheduledPayment" }),
    borrador({ sync_id: D.wong, note: "Wong", amount: -89.9, date: "2027-01-14T18:05:00.000Z", source_type_raw: "applePay" }),
    borrador({ sync_id: D.suelto, note: "Taxi", amount: -7, date: "2027-01-14T18:05:00.000Z" }),
    borrador({ sync_id: D.cafePay, note: "Cafe Altomayo", amount: -12, date: "2027-01-15T13:00:00.000Z", source_type_raw: "applePay", ...deFuera }),
    borrador({ sync_id: D.cafeCorreo, note: "ALTOMAYO SAC", amount: -12, date: "2027-01-15T05:00:00.000Z", source_type_raw: "emailAlert", evidence: "BCP · ****4321", created_at: "2027-01-15T15:00:00.000Z", cached_currency_code: "PEN", ...deFuera }),
    borrador({ sync_id: D.netflix, note: "NETFLIX.COM", amount: -44.9, date: "2027-01-15T05:00:00.000Z", source_type_raw: "emailAlert", evidence: "BCP · ****4321", created_at: "2027-01-15T15:30:00.000Z", cached_currency_code: "PEN", ...deFuera }),
    borrador({ sync_id: D.unido, note: "Tambo", amount: -20.5, date: "2027-01-13T15:00:00.000Z", source_type_raw: "applePay", join_record_raw: JSON.stringify(REGISTRO_UNIDO) }),
    borrador({ sync_id: D.descartado, note: "Zapatillas", amount: -200, date: "2027-01-12T15:00:00.000Z", status_raw: "rejected", cached_account_name: "BCP" }),
    borrador({ sync_id: D.guardado, note: "Farmacia", amount: -33, date: "2027-01-10T18:00:00.000Z", status_raw: "approved", cached_account_name: "BCP" }),
    borrador({ sync_id: D.sinRegistro, note: "Borrado", amount: -9, date: "2027-01-09T18:00:00.000Z", status_raw: "approved", cached_account_name: "BCP" }),
  ]);
  sb.readerTables.add("inbox_draft_links");
  sb.readerTables.add("inbox_draft_joins");
  sb.seed("inbox_draft_links", ana, [
    lazo({ sync_id: D.alquiler, status_raw: "pending", source_type_raw: "scheduledPayment", payment_ref: ALQUILER }),
    lazo({ sync_id: D.wong, status_raw: "pending", source_type_raw: "applePay" }),
    lazo({ sync_id: D.suelto, status_raw: "pending", source_type_raw: "voice" }),
    lazo({ sync_id: D.cafePay, status_raw: "pending", source_type_raw: "applePay", notice_currency: "PEN" }),
    lazo({ sync_id: D.cafeCorreo, status_raw: "pending", source_type_raw: "emailAlert" }),
    lazo({ sync_id: D.netflix, status_raw: "pending", source_type_raw: "emailAlert" }),
    lazo({ sync_id: D.unido, status_raw: "pending", source_type_raw: "applePay", joined: true, join_info: REGISTRO_UNIDO }),
    lazo({ sync_id: D.descartado, status_raw: "rejected", source_type_raw: "voice" }),
    lazo({ sync_id: D.guardado, status_raw: "approved", source_type_raw: "voice", approved_ref: TX.guardado }),
    lazo({ sync_id: D.sinRegistro, status_raw: "approved", source_type_raw: "voice", approved_ref: "eeeeeeee-0000-4000-8000-0000000000ff" }),
  ]);
}

export async function montar(opts: { sinSql?: boolean; cambiar?: (sb: FakeSupabase) => void; responder?: (l: Llamada) => Response | undefined } = {}) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  supabase.now = () => AHORA_MS / 1000;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    if (opts.sinSql && url.pathname === "/rest/v1/inbox_draft_links") return Response.json({ code: "PGRST205", message: "Could not find the table" }, { status: 404 });
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const nueva = /linked_draft|return_draft|delete_draft|join_drafts|separate_draft/.test(fn);
      if (opts.sinSql && nueva) return Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 });
      return opts.responder?.(l) ?? Response.json({ op: "upsert", noop: false });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => AHORA_MS / 1000,
    nowMs: () => AHORA_MS,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  sembrar(supabase, ana);
  opts.cambiar?.(supabase);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());

  const post = async (path: string, body: unknown) => {
    const raw = JSON.stringify(body);
    const res = await browser.request(path, {
      method: "POST",
      body: raw,
      headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
    });
    return { status: res.status, body: (await res.json()) as Record<string, unknown> };
  };
  const bandeja = async () => (await (await browser.request("/api/bandeja")).json()) as { pendientes: Borrador[]; preguntas: Preguntas };
  const archivados = async () => ((await (await browser.request("/api/bandeja/archivados")).json()) as { archivados: Borrador[] }).archivados;
  return { post, bandeja, archivados, llamadas, browser };
}

/** Cambia una fila ya sembrada. */
export function tocar(tabla: string, fila: string, cambios: Fila) {
  return (sb: FakeSupabase) => {
    const f = (sb as unknown as { tables: Map<string, Fila[]> }).tables.get(tabla)?.find((r) => r.sync_id === fila);
    if (!f) throw new Error(`no hay ${fila} en ${tabla}`);
    Object.assign(f, cambios);
  };
}
