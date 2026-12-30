/**
 * Lo que «Nuevo registro» deja en la nube (YAL-867), con los ejemplos de los tickets: necesidad, etiquetas y «Mi parte» desde el primer
 * guardado, la hora de ahora en otro día, fechas de hace años, 500 letras y 999,999,999. De punta a punta por `app.ts`, con el
 * Supabase falso de `fakes.ts`.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { registroDeFavorito, type Favorito } from "../../src/client/app/api";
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

const VACACIONES = "ffffffff-0000-4000-8000-000000000001";
const gasto = (mas: Record<string, unknown> = {}) => ({ tipo: "gasto", importe: 80, cuenta: BCP, subcategoria: MERCADO, nota: "Cena", fecha: HOY, ...mas });

describe("los campos de la app en un registro nuevo", () => {
  it("NUEVO-04 · el favorito «Cena», de categoría Esencial y necesidad Opcional, cuenta en Opcional", async () => {
    const { post, guardado } = await montar();
    const cena: Favorito = { id: "f", nombre: "Cena", tipo: "gasto", importe: 80, nota: null, cuenta: BCP, destino: null, subcategoria: MERCADO, etiquetas: [VACACIONES], naturaleza: "opcional", divisa: "PEN", orden: 0 };
    const datos = registroDeFavorito(cena, [{ id: BCP, nombre: "BCP Soles", archivada: false, divisa: "PEN" }], HOY, { transferenciaA: String, transferenciaDe: String });
    expect((await post("/api/movimientos/crear", datos)).status).toBe(201);
    expect(guardado()).toMatchObject({ need_override: "opcional", tag_refs: [VACACIONES] });
  });

  it("NUEVO-06 · S/ 180 entre 4 guarda S/ 45 y de dónde salió", async () => {
    const { post, guardado } = await montar();
    expect((await post("/api/movimientos/crear", gasto({ importe: 45, parte: { tipo: "equal", total: 180, valor: 4, de: null } }))).status).toBe(201);
    const p = guardado();
    expect(p).toMatchObject({ split_type: "equal", split_total_amount: "180.0000", split_my_value: "4.0000" });
    expect(p.amount).toBe("-45.0000");
  });
});

describe("los límites de la app", () => {
  it("NUEVO-19 · un gasto de ayer lleva la hora de ahora, no el mediodía", async () => {
    const { post, guardado } = await montar();
    await post("/api/movimientos/crear", gasto({ fecha: "2027-01-14" }));
    expect(guardado()).toMatchObject({ local_day: "2027-01-14", date: "2027-01-14T08:00:00.000Z" });
  });

  it("NUEVO-20 · el 1 de enero de 2015 se guarda", async () => {
    const { post, guardado } = await montar();
    expect((await post("/api/movimientos/crear", gasto({ fecha: "2015-01-01" }))).status).toBe(201);
    expect(guardado().local_day).toBe("2015-01-01");
  });

  it("NUEVO-22 · 500 letras caben y 501 no", async () => {
    const { post, guardado } = await montar();
    expect((await post("/api/movimientos/crear", gasto({ nota: "ñ".repeat(500) }))).status).toBe(201);
    expect(guardado().note).toBe("ñ".repeat(500));
    const larga = await post("/api/movimientos/crear", gasto({ nota: "ñ".repeat(501) }));
    expect([larga.status, larga.cuerpo]).toEqual([400, { error: "entrada", campo: "nota" }]);
  });

  it("NUEVO-33 · 999,999,999 se guarda y mil millones no", async () => {
    const { post, guardado } = await montar();
    expect((await post("/api/movimientos/crear", gasto({ importe: 999_999_999 }))).status).toBe(201);
    expect(guardado().amount).toBe("-999999999.0000");
    expect((await post("/api/movimientos/crear", gasto({ importe: 1_000_000_000 }))).status).toBe(400);
  });
});
