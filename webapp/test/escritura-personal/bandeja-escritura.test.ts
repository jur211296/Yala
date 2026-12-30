/**
 * Escritura directa, parte 3: aprobar, editar y descartar borradores de la Bandeja desde la web (`escrituraBandeja.ts`),
 * de punta a punta por `app.ts` con las rutas de verdad. La nube es el Supabase falso de `fakes.ts`; las funciones de
 * web6_01 se imitan aquí: se anota lo que llega y se contesta como PostgREST.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

type Llamada = { fn: string; args: Record<string, unknown> };

const SOLES = "aaaaaaaa-0000-4000-8000-000000000001";
const DOLARES = "aaaaaaaa-0000-4000-8000-000000000002";
const ARCHIVADA = "aaaaaaaa-0000-4000-8000-000000000003";
const CAT_COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const CAT_SUELDO = "bbbbbbbb-0000-4000-8000-000000000002";
const CAT_TRF = "bbbbbbbb-0000-4000-8000-000000000003";
const SUB_MERCADO = "cccccccc-0000-4000-8000-000000000001";
const SUB_SUELDO = "cccccccc-0000-4000-8000-000000000002";
const SUB_TRF = "cccccccc-0000-4000-8000-000000000003";
const ETIQUETA = "ffffffff-0000-4000-8000-000000000001";
/** Completo: aviso del BCP con cuenta, importe, subcategoría y etiqueta. */
const LISTO = "dddddddd-0000-4000-8000-000000000001";
/** Le falta la categoría. */
const SIN_CAT = "dddddddd-0000-4000-8000-000000000002";
/** En dólares y sin fecha propia: su día es el de llegada. */
const EN_USD = "dddddddd-0000-4000-8000-000000000003";
const DE_GRUPO = "dddddddd-0000-4000-8000-000000000004";
const APROBADO = "dddddddd-0000-4000-8000-000000000005";

/** El reloj de la sesión: 15-ene-2027 a las 08:00 UTC, en Lima las 03:00 del mismo día. */
const AHORA_MS = 1_800_000_000_000;

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [
    { sync_id: SOLES, name: "BCP", currency_code: "PEN", is_archived: false },
    { sync_id: DOLARES, name: "Ahorro USD", currency_code: "USD", is_archived: false },
    { sync_id: ARCHIVADA, name: "Vieja", currency_code: "PEN", is_archived: true },
  ]);
  sb.seed("categories", ana, [
    { sync_id: CAT_COMIDA, name: "Comida", is_income: false, color_hex: "#F59E0B", icon_name: "fork.knife" },
    { sync_id: CAT_SUELDO, name: "Sueldo", is_income: true },
    { sync_id: CAT_TRF, name: "Transferencias", is_income: false },
  ]);
  sb.seed("subcategories", ana, [
    { sync_id: SUB_MERCADO, name: "Mercado", category_ref: CAT_COMIDA, is_system: false, is_default_seed: true, icon_name: "cart.fill" },
    { sync_id: SUB_SUELDO, name: "Sueldo", category_ref: CAT_SUELDO, is_system: false, is_default_seed: true },
    { sync_id: SUB_TRF, name: "Transferencia entre cuentas", category_ref: CAT_TRF, is_system: true, is_default_seed: true },
  ]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-14", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-14T06:00:00Z" }]);
  const borrador = (o: Record<string, unknown>) => ({
    status_raw: "pending",
    note: null,
    amount: null,
    date: null,
    created_at: "2027-01-14T15:00:00.000Z",
    needs_user_input: [],
    source_type_raw: "voice",
    evidence: null,
    account_ref: null,
    subcategory_ref: null,
    tag_refs: null,
    cached_account_name: null,
    cached_subcategory_name: null,
    cached_currency_code: null,
    split_group_zone_id: null,
    ...o,
  });
  sb.seed("inbox_drafts", ana, [
    borrador({
      sync_id: LISTO,
      note: "Wong",
      amount: -89.9,
      date: "2027-01-14T20:15:00.000Z",
      source_type_raw: "automation",
      evidence: "BCP",
      account_ref: SOLES,
      subcategory_ref: SUB_MERCADO,
      tag_refs: [ETIQUETA],
    }),
    borrador({ sync_id: SIN_CAT, note: "Uber", amount: -14.5, date: "2027-01-14T13:00:00.000Z", needs_user_input: ["subcategory", "account"], account_ref: null }),
    borrador({ sync_id: EN_USD, note: "Hotel", amount: -100, account_ref: DOLARES, subcategory_ref: SUB_MERCADO }),
    borrador({ sync_id: DE_GRUPO, note: "Cena", amount: -30, source_type_raw: "groupExpense", account_ref: SOLES, subcategory_ref: SUB_MERCADO }),
    borrador({ sync_id: APROBADO, note: "Ya", amount: -5, status_raw: "approved", account_ref: SOLES, subcategory_ref: SUB_MERCADO }),
  ]);
}

async function montar(opts: { responder?: (l: Llamada) => Response | undefined } = {}) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = opts.responder?.(l);
      if (propia) return propia;
      if (fn === "web_approve_inbox_draft") return Response.json({ op: "upsert", noop: false, draft_id: l.args.p_draft_id, tx_id: l.args.p_tx_id });
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, noop: false });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    nowMs: () => AHORA_MS,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  sembrar(supabase, ana);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

function plano(campos: unknown): Record<string, unknown> {
  return Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>));
}

const APROBAR_LISTO = { id: LISTO, tipo: "gasto", importe: 89.9, cuenta: SOLES, subcategoria: SUB_MERCADO, fecha: "2027-01-14" };

describe("aprobar un borrador", () => {
  it("crea el registro y marca el borrador en una sola llamada; conserva su hora, su nota y sus etiquetas", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/bandeja/aprobar", APROBAR_LISTO);
    expect(res.status).toBe(200);
    const body = (await res.json()) as { id: string; registro: string };
    expect(body.id).toBe(LISTO);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_update_inbox_draft", "web_approve_inbox_draft", "web_learn_choice"]);
    // Primero las copias para pintar, como `cacheDisplayValues` del iPhone: Archivados las necesita.
    expect(llamadas[0]!.args.p_sync_id).toBe(LISTO);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({
      account_ref: SOLES,
      subcategory_ref: SUB_MERCADO,
      cached_account_name: "BCP",
      cached_currency_code: "PEN",
      cached_subcategory_name: "Mercado",
      cached_subcategory_icon: "cart.fill",
      cached_category_color_hex: "#F59E0B",
    });
    const { fn, args } = llamadas[1]!;
    expect(fn).toBe("web_approve_inbox_draft");
    expect(args.p_draft_id).toBe(LISTO);
    expect(args.p_tx_id).toBe(body.registro);
    const campos = args.p_tx_fields as Record<string, Record<string, unknown>>;
    expect(campos.money).toEqual({
      amount: "-89.9000",
      amount_in_preferred_currency: "-89.9000",
      preferred_currency_code: "PEN",
      exchange_rate: "1.00000000",
      is_exchange_rate_provisional: false,
    });
    expect(plano(campos)).toMatchObject({
      date: "2027-01-14T20:15:00.000Z",
      local_day: "2027-01-14",
      currency_code: "PEN",
      note: "Wong",
      category_ref: CAT_COMIDA,
      subcategory_ref: SUB_MERCADO,
      account_ref: SOLES,
      tag_refs: [ETIQUETA],
      created_at: "2027-01-15T08:00:00.000Z",
    });
    expect(String(args.p_row_hlc)).toMatch(/^2027-01-15T08:00:00\.000Z-0001-0eb[0-9a-f]{13}$/);
  });

  it("si las copias no se guardan, no se aprueba", async () => {
    const { browser, llamadas } = await montar({
      responder: (l) => (l.fn === "web_update_inbox_draft" ? Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }) : undefined),
    });
    const res = await post(browser, "/api/bandeja/aprobar", APROBAR_LISTO);
    expect([res.status, await res.json()]).toEqual([409, { error: "conflicto" }]);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_update_inbox_draft"]);
  });

  it("con lo corregido en la web: otra categoría, otra nota, otro día (a mediodía) y en la divisa de la cuenta", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/bandeja/aprobar", { id: EN_USD, tipo: "gasto", importe: 100, cuenta: DOLARES, subcategoria: SUB_MERCADO, nota: "Hotel Cusco", fecha: "2027-01-13" });
    expect(res.status).toBe(200);
    const campos = llamadas[1]!.args.p_tx_fields as Record<string, Record<string, unknown>>;
    expect(plano(campos)).toMatchObject({ date: "2027-01-13T17:00:00.000Z", local_day: "2027-01-13", currency_code: "USD", note: "Hotel Cusco" });
    expect(campos.money).toMatchObject({ amount: "-100.0000", preferred_currency_code: "PEN" });
    expect(plano(campos)).not.toHaveProperty("tag_refs");
  });

  it("lo que el iPhone no aprobaría tampoco llega a la base: 400 con el campo", async () => {
    const { browser, llamadas } = await montar();
    const casos: [Record<string, unknown>, string][] = [
      [{ ...APROBAR_LISTO, id: "no" }, "id"],
      [{ ...APROBAR_LISTO, tipo: "transferencia", subcategoria: undefined }, "tipo"],
      [{ ...APROBAR_LISTO, importe: 0 }, "importe"],
      [{ ...APROBAR_LISTO, cuenta: ARCHIVADA }, "cuenta"],
      [{ ...APROBAR_LISTO, fecha: "2027-01-16" }, "fecha"],
      [{ ...APROBAR_LISTO, subcategoria: SUB_SUELDO }, "subcategoria"],
      // Marcarlo como transferencia crea dos patas y pide la otra cuenta: eso sigue en el iPhone.
      [{ ...APROBAR_LISTO, subcategoria: SUB_TRF }, "subcategoria"],
      [{ ...APROBAR_LISTO, divisa: "USD" }, "divisa"],
      [{ id: SIN_CAT, tipo: "gasto", importe: 14.5, cuenta: SOLES, fecha: "2027-01-14" }, "subcategoria"],
    ];
    for (const [cuerpo, campo] of casos) {
      const res = await post(browser, "/api/bandeja/aprobar", cuerpo);
      expect([res.status, await res.json()], JSON.stringify(cuerpo)).toEqual([400, { error: "entrada", campo }]);
    }
    expect(llamadas).toHaveLength(0);
  });

  it("ya procesado (409 conflicto), de un grupo (403) y que no existe (404), sin tocar la base", async () => {
    const { browser, llamadas } = await montar();
    const ya = await post(browser, "/api/bandeja/aprobar", { ...APROBAR_LISTO, id: APROBADO });
    expect([ya.status, await ya.json()]).toEqual([409, { error: "conflicto" }]);
    const grupo = await post(browser, "/api/bandeja/aprobar", { ...APROBAR_LISTO, id: DE_GRUPO });
    expect([grupo.status, await grupo.json()]).toEqual([403, { error: "no_permitido" }]);
    const nada = await post(browser, "/api/bandeja/aprobar", { ...APROBAR_LISTO, id: "dddddddd-0000-4000-8000-0000000000ff" });
    expect([nada.status, await nada.json()]).toEqual([404, { error: "no_existe" }]);
    expect(llamadas).toHaveLength(0);
  });

  it("la base dice que otro aparato lo resolvió (409 conflicto), la cuenta vuelve a iCloud (409 cuenta_en_reversa) o la escritura sigue apagada", async () => {
    const otro = await montar({ responder: () => Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }) });
    const r1 = await post(otro.browser, "/api/bandeja/aprobar", APROBAR_LISTO);
    expect([r1.status, await r1.json()]).toEqual([409, { error: "conflicto" }]);
    const reversa = await montar({ responder: () => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }) });
    const r2 = await post(reversa.browser, "/api/bandeja/aprobar", APROBAR_LISTO);
    expect([r2.status, await r2.json()]).toEqual([409, { error: "cuenta_en_reversa" }]);
    const apagada = await montar({ responder: () => Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 }) });
    const r3 = await post(apagada.browser, "/api/bandeja/descartar", { id: LISTO });
    expect([r3.status, await r3.json()]).toEqual([409, { error: "escritura_apagada" }]);
  });
});

describe("editar un borrador", () => {
  it("solo lo que cambia, con las copias para pintar y sin lo ya completado en «falta»", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/bandeja/editar", { id: SIN_CAT, subcategoria: SUB_MERCADO, cuenta: SOLES, nota: "Uber al aeropuerto" });
    expect([res.status, await res.json()]).toEqual([200, { id: SIN_CAT }]);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_update_inbox_draft"]);
    const p = plano(llamadas[0]!.args.p_fields);
    expect(p).toEqual({
      account_ref: SOLES,
      cached_account_name: "BCP",
      cached_currency_code: "PEN",
      subcategory_ref: SUB_MERCADO,
      cached_subcategory_name: "Mercado",
      cached_subcategory_icon: "cart.fill",
      cached_category_color_hex: "#F59E0B",
      note: "Uber al aeropuerto",
      needs_user_input: [],
    });
  });

  it("el importe lleva el signo del tipo; otro día va a mediodía; sin cambios no se llama a la base", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/bandeja/editar", { id: LISTO, importe: 95, fecha: "2027-01-12" });
    expect(res.status).toBe(200);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ amount: "-95.0000", date: "2027-01-12T17:00:00.000Z" });

    const igual = await post(browser, "/api/bandeja/editar", { id: LISTO, tipo: "gasto", importe: 89.9, cuenta: SOLES, subcategoria: SUB_MERCADO, fecha: "2027-01-14", nota: "Wong" });
    expect(await igual.json()).toEqual({ id: LISTO, sin_cambios: true });
    expect(llamadas).toHaveLength(1);
  });

  it("lo que no vale, 400; lo ya procesado, 409; lo de un grupo, 403", async () => {
    const { browser, llamadas } = await montar();
    const casos: [Record<string, unknown>, string][] = [
      [{ id: LISTO, importe: -1 }, "importe"],
      [{ id: LISTO, cuenta: ARCHIVADA }, "cuenta"],
      [{ id: LISTO, subcategoria: SUB_SUELDO }, "subcategoria"],
      [{ id: LISTO, fecha: "2027-01-16" }, "fecha"],
      [{ id: LISTO, nota: "x".repeat(501) }, "nota"],
      [{ id: LISTO, etiquetas: ["no"] }, "etiquetas"],
      [{ id: LISTO, tipo: "regalo" }, "tipo"],
    ];
    for (const [cuerpo, campo] of casos) {
      const res = await post(browser, "/api/bandeja/editar", cuerpo);
      expect([res.status, await res.json()], JSON.stringify(cuerpo)).toEqual([400, { error: "entrada", campo }]);
    }
    const ya = await post(browser, "/api/bandeja/editar", { id: APROBADO, nota: "otra" });
    expect([ya.status, await ya.json()]).toEqual([409, { error: "conflicto" }]);
    const grupo = await post(browser, "/api/bandeja/editar", { id: DE_GRUPO, nota: "otra" });
    expect([grupo.status, await grupo.json()]).toEqual([403, { error: "no_permitido" }]);
    expect(llamadas).toHaveLength(0);
  });
});

describe("descartar un borrador", () => {
  it("lo deja descartado con su propio reloj; lo ya procesado lo dice la base (409)", async () => {
    const { browser, llamadas } = await montar({
      responder: (l) => (l.args.p_sync_id === APROBADO ? Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }) : undefined),
    });
    const res = await post(browser, "/api/bandeja/descartar", { id: SIN_CAT });
    expect([res.status, await res.json()]).toEqual([200, { id: SIN_CAT }]);
    expect(llamadas[0]).toMatchObject({ fn: "web_discard_inbox_draft", args: { p_sync_id: SIN_CAT } });
    expect(String(llamadas[0]!.args.p_row_hlc)).toMatch(/-0eb[0-9a-f]{13}$/);
    const ya = await post(browser, "/api/bandeja/descartar", { id: APROBADO });
    expect([ya.status, await ya.json()]).toEqual([409, { error: "conflicto" }]);
    const mal = await post(browser, "/api/bandeja/descartar", { id: "x" });
    expect([mal.status, await mal.json()]).toEqual([400, { error: "entrada", campo: "id" }]);
  });
});
