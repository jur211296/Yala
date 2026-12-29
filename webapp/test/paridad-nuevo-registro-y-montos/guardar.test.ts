/**
 * Lo que guarda «Nuevo registro» en la nube, igual que la app (29-dic-2026, YAL-825): la tasa que escribe la persona, la que ya
 * tenía al editar, la categoría obligatoria y la tasa que se enseña antes de guardar. De punta a punta por `app.ts`, con el
 * Supabase falso de `fakes.ts`.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

const BCP = "aaaaaaaa-0000-4000-8000-000000000001";
const DOLARES = "aaaaaaaa-0000-4000-8000-000000000002";
const EFECTIVO = "aaaaaaaa-0000-4000-8000-000000000003";
const VISA_USD = "aaaaaaaa-0000-4000-8000-000000000004";
const COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const MERCADO = "cccccccc-0000-4000-8000-000000000001";
const TX_USD = "dddddddd-0000-4000-8000-000000000001";
const TX_PROVISIONAL = "dddddddd-0000-4000-8000-000000000002";
const TX_SIN_CATEGORIA = "dddddddd-0000-4000-8000-000000000003";
const HOY = "2027-01-15";
/** 15-ene-2027 a las 08:00 UTC, en Lima las 03:00 del mismo día. */
const AHORA_MS = 1_800_000_000_000;

async function montar() {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  supabase.now = () => AHORA_MS / 1000;
  const llamadas: { fn: string; args: Record<string, unknown> }[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const args = JSON.parse(String(init?.body)) as Record<string, unknown>;
      llamadas.push({ fn, args });
      return Response.json({ op: "upsert", sync_id: args.p_sync_id, pair_id: args.p_pair_id, legs: 2, hlc: args.p_row_hlc, noop: false, created: true });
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
  supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  supabase.seed("accounts", ana, [
    { sync_id: BCP, name: "BCP Soles", currency_code: "PEN", is_archived: false },
    { sync_id: DOLARES, name: "Dólares", currency_code: "USD", is_archived: false },
    { sync_id: EFECTIVO, name: "Efectivo", currency_code: "PEN", is_archived: false },
    { sync_id: VISA_USD, name: "Visa USD", currency_code: "USD", is_archived: false, parent_account_id: BCP },
  ]);
  supabase.seed("categories", ana, [{ sync_id: COMIDA, name: "Comida", is_income: false }]);
  supabase.seed("subcategories", ana, [{ sync_id: MERCADO, name: "Mercado", category_ref: COMIDA, is_system: false }]);
  supabase.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: HOY, base: "USD", rates: { USD: 1, PEN: 3.7 }, timestamp: `${HOY}T06:00:00Z` }]);
  const tx = {
    date: `${HOY}T07:00:00.000Z`, local_day: HOY, amount: -100, currency_code: "USD", note: "Hotel", subcategory_ref: MERCADO, category_ref: COMIDA,
    account_ref: DOLARES, transfer_pair_id: null, balance_adjustment_type: null, preferred_currency_code: "PEN", exchange_rate: 3.8,
    amount_in_preferred_currency: -380, is_exchange_rate_provisional: false,
  };
  supabase.seed("tx_items", ana, [
    { ...tx, sync_id: TX_USD },
    { ...tx, sync_id: TX_PROVISIONAL, is_exchange_rate_provisional: true },
    { ...tx, sync_id: TX_SIN_CATEGORIA, currency_code: "PEN", account_ref: EFECTIVO, subcategory_ref: null, category_ref: null },
  ]);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  const post = async (path: string, body: unknown) => {
    const raw = JSON.stringify(body);
    const r = await browser.request(path, {
      method: "POST",
      body: raw,
      headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
    });
    return { status: r.status, cuerpo: (await r.json()) as Record<string, unknown> };
  };
  const leer = async (path: string) => {
    const r = await browser.request(path);
    return { status: r.status, cuerpo: (await r.json()) as Record<string, unknown> };
  };
  /** Las columnas de la última llamada a la base. */
  const guardado = () => Object.assign({}, ...Object.values(llamadas[llamadas.length - 1]!.args.p_fields as Record<string, Record<string, unknown>>)) as Record<string, unknown>;
  return { llamadas, post, leer, guardado };
}

const gasto = { tipo: "gasto", importe: 100, cuenta: DOLARES, subcategoria: MERCADO, fecha: HOY };

describe("NUEVO-10 · el tipo de cambio de un gasto en otra moneda", () => {
  it("100 USD a 3.80 con la tasa del día en 3.70: quedan S/ 380, con esa tasa y sin marca de provisional", async () => {
    const { post, guardado } = await montar();
    expect((await post("/api/movimientos/crear", { ...gasto, tasa: 3.8 })).status).toBe(201);
    expect(guardado()).toMatchObject({ amount: "-100.0000", amount_in_preferred_currency: "-380.0000", preferred_currency_code: "PEN", is_exchange_rate_provisional: false });
    expect(Number(guardado().exchange_rate)).toBe(3.8);
  });

  it("sin tocar la tasa, la del día: S/ 370", async () => {
    const { post, guardado } = await montar();
    await post("/api/movimientos/crear", gasto);
    expect(guardado()).toMatchObject({ amount_in_preferred_currency: "-370.0000" });
  });

  it("un gasto en tu moneda no usa la tasa aunque llegue", async () => {
    const { post, guardado } = await montar();
    await post("/api/movimientos/crear", { ...gasto, cuenta: BCP, tasa: 3.8 });
    expect(guardado()).toMatchObject({ amount_in_preferred_currency: "-100.0000" });
  });

  it.each([0, -1, "3.8", 1e-12, 1e12])("una tasa que no vale (%s): 400 y no se escribe nada", async (tasa) => {
    const { post, llamadas } = await montar();
    expect(await post("/api/movimientos/crear", { ...gasto, tasa })).toEqual({ status: 400, cuerpo: { error: "entrada", campo: "tasa" } });
    expect(llamadas).toHaveLength(0);
  });

  it("al editar solo el importe se queda la tasa con la que se guardó; si era provisional, la del día", async () => {
    const { post, guardado } = await montar();
    await post("/api/movimientos/editar", { ...gasto, id: TX_USD, nota: "Hotel", importe: 50 });
    expect(guardado()).toMatchObject({ amount: "-50.0000", amount_in_preferred_currency: "-190.0000" });
    await post("/api/movimientos/editar", { ...gasto, id: TX_PROVISIONAL, nota: "Hotel", importe: 50 });
    expect(guardado()).toMatchObject({ amount: "-50.0000", amount_in_preferred_currency: "-185.0000" });
  });

  it("editar solo la tasa guarda el importe convertido otra vez; con la misma, no se escribe nada", async () => {
    const { post, guardado, llamadas } = await montar();
    expect((await post("/api/movimientos/editar", { ...gasto, id: TX_USD, nota: "Hotel", tasa: 3.8 })).cuerpo).toMatchObject({ sin_cambios: true });
    expect(llamadas).toHaveLength(0);
    await post("/api/movimientos/editar", { ...gasto, id: TX_USD, nota: "Hotel", tasa: 3.9 });
    expect(guardado()).toMatchObject({ amount: "-100.0000", amount_in_preferred_currency: "-390.0000" });
  });

  it("la tasa que se enseña es la que usaría el guardado, y la cuenta que se enseña es la misma", async () => {
    const { leer } = await montar();
    expect(await leer(`/api/tasa?de=USD&dia=${HOY}`)).toEqual({ status: 200, cuerpo: { de: "USD", a: "PEN", dia: HOY, tasa: 3.7 } });
    const alReves = (await leer(`/api/tasa?de=PEN&a=USD&dia=${HOY}`)).cuerpo.tasa as number;
    expect(alReves * 380).toBeCloseTo(102.7, 1);
    expect((await leer(`/api/tasa?de=ZZZ&dia=${HOY}`)).status).toBe(400);
    expect((await leer("/api/tasa?de=USD&dia=2027-13-40")).status).toBe(400);
    expect((await leer("/api/tasa?de=USD&dia=2027-02-20")).status).toBe(400);
  });
});

describe("NUEVO-11 · una transferencia guarda lo que se vio que llegaba", () => {
  it("de soles a dólares, S/ 380 con «Llegan» en 100: entran 100 USD", async () => {
    const { post, llamadas } = await montar();
    const r = await post("/api/movimientos/crear", { tipo: "transferencia", importe: 380, cuenta: BCP, cuenta_destino: DOLARES, importe_destino: 100, fecha: HOY });
    expect(r.status).toBe(201);
    expect(JSON.stringify(llamadas[0]!.args)).toContain("100.0000");
  });
});

describe("NUEVO-02 · la categoría es obligatoria", () => {
  it("30 en Efectivo sin categoría: 400 `subcategoria` y no se guarda", async () => {
    const { post, llamadas } = await montar();
    expect(await post("/api/movimientos/crear", { tipo: "gasto", importe: 30, cuenta: EFECTIVO, fecha: HOY })).toEqual({ status: 400, cuerpo: { error: "entrada", campo: "subcategoria" } });
    expect(llamadas).toHaveLength(0);
  });

  it("un registro viejo sin categoría se puede corregir sin ponérsela", async () => {
    const { post } = await montar();
    const r = await post("/api/movimientos/editar", { id: TX_SIN_CATEGORIA, tipo: "gasto", importe: 90, cuenta: EFECTIVO, fecha: HOY });
    expect(r.status).toBe(200);
  });
});

describe("NUEVO-01 · el Panel dice qué cuentas son líneas de una tarjeta", () => {
  it("la línea en dólares lleva el id de su tarjeta; las demás, nada", async () => {
    const { leer } = await montar();
    const { cuentas } = (await leer("/api/panel")).cuerpo.cuentas as { cuentas: { id: string; linea_de?: string }[] };
    expect(cuentas.find((c) => c.id === VISA_USD)?.linea_de).toBe(BCP);
    expect(cuentas.find((c) => c.id === DOLARES)).not.toHaveProperty("linea_de");
    expect(cuentas).toHaveLength(4);
  });
});
