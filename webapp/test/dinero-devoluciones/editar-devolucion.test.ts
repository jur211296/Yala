/**
 * Editar una devolución (un importe contrario a su categoría: +30 en Comida) la conserva como devolución. Hasta el
 * 23-dic-2026 el Worker ponía el signo solo por el tipo, y cambiar la nota de una devolución la guardaba como gasto.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

type Llamada = { fn: string; args: Record<string, unknown> };

const SOLES = "aaaaaaaa-0000-4000-8000-000000000001";
const CAT_COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const CAT_SUELDO = "bbbbbbbb-0000-4000-8000-000000000002";
const SUB_MERCADO = "cccccccc-0000-4000-8000-000000000001";
const SUB_SUELDO = "cccccccc-0000-4000-8000-000000000002";
const SUB_CENAS = "cccccccc-0000-4000-8000-000000000003";
const DEVOLUCION = "dddddddd-0000-4000-8000-000000000001";
const GASTO = "dddddddd-0000-4000-8000-000000000002";
const DESCUENTO = "dddddddd-0000-4000-8000-000000000003";
const SIN_CATEGORIA = "dddddddd-0000-4000-8000-000000000004";
const SIN_SUBCATEGORIA = "dddddddd-0000-4000-8000-000000000005";
const AHORA_MS = 1_800_000_000_000;

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [{ sync_id: SOLES, name: "BCP", currency_code: "PEN", is_archived: false }]);
  sb.seed("categories", ana, [
    { sync_id: CAT_COMIDA, name: "Comida", is_income: false },
    { sync_id: CAT_SUELDO, name: "Sueldo", is_income: true },
  ]);
  sb.seed("subcategories", ana, [
    { sync_id: SUB_MERCADO, name: "Mercado", category_ref: CAT_COMIDA, is_system: false, is_default_seed: true },
    { sync_id: SUB_CENAS, name: "Cenas", category_ref: CAT_COMIDA, is_system: false, is_default_seed: true },
    { sync_id: SUB_SUELDO, name: "Sueldo", category_ref: CAT_SUELDO, is_system: false, is_default_seed: true },
  ]);
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-15T06:00:00Z" }]);
  const fila = (sync_id: string, amount: number, subcategory_ref: string | null, category_ref: string | null) => ({
    sync_id,
    date: "2027-01-14T17:00:00.000Z",
    local_day: "2027-01-14",
    amount,
    currency_code: "PEN",
    note: "Nota",
    subcategory_ref,
    category_ref,
    account_ref: SOLES,
    transfer_pair_id: null,
    balance_adjustment_type: null,
  });
  sb.seed("tx_items", ana, [
    fila(DEVOLUCION, 30, SUB_MERCADO, CAT_COMIDA),
    fila(GASTO, -20, SUB_MERCADO, CAT_COMIDA),
    fila(DESCUENTO, -15, SUB_SUELDO, CAT_SUELDO),
    fila(SIN_CATEGORIA, 40, null, null),
    fila(SIN_SUBCATEGORIA, 12, null, CAT_COMIDA),
  ]);
}

async function montar() {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  supabase.now = () => AHORA_MS / 1000;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, hlc: l.args.p_row_hlc, noop: false, created: false });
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
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  const editar = async (cuerpo: Record<string, unknown>) => {
    const raw = JSON.stringify({ cuenta: SOLES, nota: "Nota", fecha: "2027-01-14", ...cuerpo });
    const res = await browser.request("/api/movimientos/editar", {
      method: "POST",
      body: raw,
      headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
    });
    return { status: res.status, body: await res.json() };
  };
  return { editar, llamadas };
}

function plano(l: Llamada | undefined): Record<string, unknown> {
  return Object.assign({}, ...Object.values((l?.args.p_fields ?? {}) as Record<string, Record<string, unknown>>));
}

describe("editar una devolución", () => {
  it("cambiar solo la nota no toca el dinero", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: DEVOLUCION, tipo: "gasto", importe: 30, subcategoria: SUB_MERCADO, nota: "Me devolvieron" })).status).toBe(200);
    expect(plano(llamadas[0])).toEqual({ note: "Me devolvieron" });
  });

  it("abrir y guardar sin tocar nada no escribe", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: DEVOLUCION, tipo: "gasto", importe: 30, subcategoria: SUB_MERCADO })).body).toEqual({ id: DEVOLUCION, sin_cambios: true });
    expect(llamadas).toHaveLength(0);
  });

  it("otro importe u otra subcategoría de gasto: sigue en positivo", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: DEVOLUCION, tipo: "gasto", importe: 45, subcategoria: SUB_CENAS })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ amount: "45.0000", amount_in_preferred_currency: "45.0000", subcategory_ref: SUB_CENAS });
  });

  it("sin subcategoría manda la categoría: también es una devolución", async () => {
    const { editar, llamadas } = await montar();
    // La hoja manda `null` cuando el registro no tiene subcategoría: la categoría se queda.
    expect((await editar({ id: SIN_SUBCATEGORIA, tipo: "gasto", importe: 14, subcategoria: null })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ amount: "14.0000" });
    expect(plano(llamadas[0])).not.toHaveProperty("category_ref");
  });

  it("un importe negativo en una categoría de ingreso también conserva su signo", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: DESCUENTO, tipo: "ingreso", importe: 18, subcategoria: SUB_SUELDO })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ amount: "-18.0000" });
  });
});

describe("lo que no es una devolución guarda como siempre", () => {
  it("un gasto sigue en negativo", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: GASTO, tipo: "gasto", importe: 25, subcategoria: SUB_MERCADO })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ amount: "-25.0000" });
  });

  it("una devolución que pasa a ingreso, con su categoría: positivo; un gasto que pasa a ingreso, también", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: DEVOLUCION, tipo: "ingreso", importe: 30, subcategoria: SUB_SUELDO })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ subcategory_ref: SUB_SUELDO });
    expect(plano(llamadas[0])).not.toHaveProperty("amount");
    expect((await editar({ id: GASTO, tipo: "ingreso", importe: 20, subcategoria: SUB_SUELDO })).status).toBe(200);
    expect(plano(llamadas[1])).toMatchObject({ amount: "20.0000" });
  });

  it("una devolución que se queda sin categoría se guarda como gasto: en positivo contaría como ingreso", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: DEVOLUCION, tipo: "gasto", importe: 30, subcategoria: null })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ amount: "-30.0000", category_ref: null, subcategory_ref: null });
  });

  it("un ingreso sin categoría que pasa a gasto se guarda en negativo: su signo no contradecía nada", async () => {
    const { editar, llamadas } = await montar();
    expect((await editar({ id: SIN_CATEGORIA, tipo: "gasto", importe: 40, subcategoria: SUB_MERCADO })).status).toBe(200);
    expect(plano(llamadas[0])).toMatchObject({ amount: "-40.0000", category_ref: CAT_COMIDA });
  });
});
