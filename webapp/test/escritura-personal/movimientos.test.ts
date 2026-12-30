/**
 * Escritura directa, parte 2: crear, editar y borrar registros desde la web (`escrituraMovimientos.ts`), de punta a punta
 * por `app.ts` con las rutas de verdad (`RUTAS_DE_ESCRITURA`). La nube es el Supabase falso de `fakes.ts`; las 17
 * funciones de web6_01 se imitan aquí: se anota lo que llega y se contesta como PostgREST.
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
const CAT_TRF_GASTO = "bbbbbbbb-0000-4000-8000-000000000003";
const CAT_TRF_INGRESO = "bbbbbbbb-0000-4000-8000-000000000004";
const SUB_MERCADO = "cccccccc-0000-4000-8000-000000000001";
const SUB_SUELDO = "cccccccc-0000-4000-8000-000000000002";
const SUB_TRF_SALE = "cccccccc-0000-4000-8000-000000000003";
const SUB_TRF_ENTRA = "cccccccc-0000-4000-8000-000000000004";
const TX_GASTO = "dddddddd-0000-4000-8000-000000000001";
const TX_PATA = "dddddddd-0000-4000-8000-000000000002";
const TX_OTRA_PATA = "dddddddd-0000-4000-8000-000000000003";
// Una transferencia entre dos cuentas en soles: su conversión no depende del día.
const TX_PATA_PEN = "dddddddd-0000-4000-8000-000000000006";
const TX_OTRA_PEN = "dddddddd-0000-4000-8000-000000000007";
const PAR_PEN = "EEEEEEEE-0000-4000-8000-000000000002";
const CAJA = "aaaaaaaa-0000-4000-8000-000000000004";
const RARA = "aaaaaaaa-0000-4000-8000-000000000005";
const TX_GRUPO = "dddddddd-0000-4000-8000-000000000004";
const TX_AJUSTE = "dddddddd-0000-4000-8000-000000000005";
const PAR = "EEEEEEEE-0000-4000-8000-000000000001";
const ETIQUETA = "ffffffff-0000-4000-8000-000000000001";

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
    { sync_id: CAJA, name: "Caja", currency_code: "PEN", is_archived: false },
    // Una divisa que la web no sabe convertir: no se guarda como si fuera 1:1.
    { sync_id: RARA, name: "Rara", currency_code: "ZZZ", is_archived: false },
  ]);
  sb.seed("categories", ana, [
    { sync_id: CAT_COMIDA, name: "Comida", is_income: false },
    { sync_id: CAT_SUELDO, name: "Sueldo", is_income: true },
    { sync_id: CAT_TRF_GASTO, name: "Transferencias", is_income: false },
    { sync_id: CAT_TRF_INGRESO, name: "Transferencias", is_income: true },
  ]);
  sb.seed("subcategories", ana, [
    { sync_id: SUB_MERCADO, name: "Mercado", category_ref: CAT_COMIDA, is_system: false, is_default_seed: true },
    { sync_id: SUB_SUELDO, name: "Sueldo", category_ref: CAT_SUELDO, is_system: false, is_default_seed: true },
    { sync_id: SUB_TRF_SALE, name: "Transferencia entre cuentas", category_ref: CAT_TRF_GASTO, is_system: true, is_default_seed: true },
    { sync_id: SUB_TRF_ENTRA, name: "Transferencia entre cuentas", category_ref: CAT_TRF_INGRESO, is_system: true, is_default_seed: true },
  ]);
  // Una sola fila de tasas, del día: 1 USD = 3,75 PEN.
  sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-15T06:00:00Z" }]);
  sb.seed("tx_items", ana, [
    {
      sync_id: TX_GASTO,
      date: "2027-01-14T17:00:00.000Z",
      local_day: "2027-01-14",
      amount: -20,
      currency_code: "PEN",
      note: "Pan",
      subcategory_ref: SUB_MERCADO,
      category_ref: CAT_COMIDA,
      account_ref: SOLES,
      transfer_pair_id: null,
      balance_adjustment_type: null,
    },
    {
      sync_id: TX_PATA,
      date: "2027-01-14T17:00:00.000Z",
      local_day: "2027-01-14",
      amount: -100,
      currency_code: "PEN",
      note: "Transferencia a Ahorro USD",
      account_ref: SOLES,
      transfer_pair_id: PAR,
      balance_adjustment_type: "transfer",
    },
    {
      sync_id: TX_OTRA_PATA,
      date: "2027-01-14T17:00:00.000Z",
      local_day: "2027-01-14",
      amount: 26.67,
      currency_code: "USD",
      note: "Transferencia de BCP",
      account_ref: DOLARES,
      transfer_pair_id: PAR,
      balance_adjustment_type: "transfer",
    },
    {
      sync_id: TX_PATA_PEN,
      date: "2027-01-14T17:00:00.000Z",
      local_day: "2027-01-14",
      amount: -50,
      currency_code: "PEN",
      note: "Transferencia a Caja",
      account_ref: SOLES,
      transfer_pair_id: PAR_PEN,
      balance_adjustment_type: "transfer",
    },
    {
      sync_id: TX_OTRA_PEN,
      date: "2027-01-14T17:00:00.000Z",
      local_day: "2027-01-14",
      amount: 50,
      currency_code: "PEN",
      note: "Transferencia de BCP",
      account_ref: CAJA,
      transfer_pair_id: PAR_PEN,
      balance_adjustment_type: "transfer",
    },
    { sync_id: TX_GRUPO, local_day: "2027-01-14", amount: -30, currency_code: "PEN", account_ref: SOLES, split_expense_id: "g1" },
    { sync_id: TX_AJUSTE, local_day: "2027-01-14", amount: 5, currency_code: "PEN", account_ref: SOLES, balance_adjustment_type: "adjustment" },
  ]);
}

/** `retoques`: cambios sobre registros sembrados, por `sync_id`. */
async function montar(opts: { responder?: (l: Llamada) => Response | undefined } = {}, retoques: Record<string, unknown>[] = []) {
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
      if (fn === "web_delete_tx_item") return Response.json({ op: "tombstone", noop: false, deleted: l.args.p_sync_id === TX_PATA ? 2 : 1 });
      if (fn === "web_create_transfer") return Response.json({ op: "upsert", noop: false, pair_id: l.args.p_pair_id, legs: 2 });
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, hlc: l.args.p_row_hlc, noop: false, created: true });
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
  if (retoques.length) {
    const filas = (supabase as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables.get("tx_items") ?? [];
    for (const r of retoques) Object.assign(filas.find((f) => f.sync_id === r.sync_id) ?? {}, r);
  }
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

/** Las unidades de coherencia de una llamada, aplanadas: columna → valor. */
function plano(campos: unknown): Record<string, unknown> {
  return Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>));
}

describe("crear un registro", () => {
  it("un gasto: importe en negativo, `money` entero en su unidad, hoy con la hora de ahora y su día", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/crear", {
      tipo: "gasto",
      importe: 12.5,
      cuenta: SOLES,
      subcategoria: SUB_MERCADO,
      nota: "  Menú\u202E del día ",
      fecha: "2027-01-15",
      etiquetas: [ETIQUETA],
    });
    expect(res.status).toBe(201);
    const { id } = (await res.json()) as { id: string };
    expect(llamadas).toHaveLength(1);
    const { fn, args } = llamadas[0]!;
    expect(fn).toBe("web_upsert_tx_item");
    expect(args.p_sync_id).toBe(id);
    const campos = args.p_fields as Record<string, Record<string, unknown>>;
    expect(campos.money).toEqual({
      amount: "-12.5000",
      amount_in_preferred_currency: "-12.5000",
      preferred_currency_code: "PEN",
      exchange_rate: "1.00000000",
      is_exchange_rate_provisional: false,
    });
    expect(plano(campos)).toMatchObject({
      date: "2027-01-15T08:00:00.000Z",
      local_day: "2027-01-15",
      currency_code: "PEN",
      note: "Menú del día",
      category_ref: CAT_COMIDA,
      subcategory_ref: SUB_MERCADO,
      account_ref: SOLES,
      tag_refs: [ETIQUETA],
      created_at: "2027-01-15T08:00:00.000Z",
    });
    expect(String(args.p_row_hlc)).toMatch(/^2027-01-15T08:00:00\.000Z-0000-0eb[0-9a-f]{13}$/);
  });

  it("un ingreso en otra divisa: positivo, convertido a tu divisa con la tasa del día; otro día va con la hora de ahora, como en la app", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/crear", { tipo: "income", importe: 100, divisa: "usd", cuenta: SOLES, subcategoria: SUB_SUELDO, fecha: "2027-01-13" });
    expect(res.status).toBe(201);
    const campos = llamadas[0]!.args.p_fields as Record<string, Record<string, unknown>>;
    // El 13 no tiene fila de tasas ni ninguna anterior (solo la del 15): la de la tabla estática de la app (3,72), provisional.
    expect(campos.money).toMatchObject({ amount: "100.0000", amount_in_preferred_currency: "372.0000", exchange_rate: "3.72000000", preferred_currency_code: "PEN" });
    expect(campos.money!.is_exchange_rate_provisional).toBe(true);
    // Son las 3:00 en Lima (UTC-5) = 8:00 UTC (NUEVO-19).
    expect(plano(campos)).toMatchObject({ date: "2027-01-13T08:00:00.000Z", local_day: "2027-01-13", currency_code: "USD", category_ref: CAT_SUELDO, note: null });
  });

  it("una transferencia: las dos patas en un paso, salida negativa y entrada positiva en la divisa de cada cuenta", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/crear", {
      tipo: "transferencia",
      importe: 375,
      cuenta: SOLES,
      cuenta_destino: DOLARES,
      fecha: "2027-01-15",
      nota_salida: "Transferencia a Ahorro USD",
      nota_entrada: "Transferencia de BCP",
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as { id: string; ids: string[]; transferencia: string };
    expect(llamadas.map((l) => l.fn)).toEqual(["web_create_transfer"]);
    const a = llamadas[0]!.args;
    expect(a.p_pair_id).toBe(body.transferencia);
    expect(body.transferencia).toMatch(/^[0-9A-F-]{36}$/);
    expect([a.p_out_id, a.p_in_id]).toEqual(body.ids);
    const sale = a.p_out_fields as Record<string, Record<string, unknown>>;
    const entra = a.p_in_fields as Record<string, Record<string, unknown>>;
    expect(sale.money).toMatchObject({ amount: "-375.0000", amount_in_preferred_currency: "-375.0000", is_exchange_rate_provisional: false });
    // 375 PEN a 3,75 = 100 USD, y en tu divisa vuelven a ser 375 PEN.
    expect(entra.money).toMatchObject({ amount: "100.0000", amount_in_preferred_currency: "375.0000", exchange_rate: "3.75000000" });
    expect(plano(sale)).toMatchObject({ account_ref: SOLES, currency_code: "PEN", subcategory_ref: SUB_TRF_SALE, category_ref: CAT_TRF_GASTO, note: "Transferencia a Ahorro USD" });
    expect(plano(entra)).toMatchObject({ account_ref: DOLARES, currency_code: "USD", subcategory_ref: SUB_TRF_ENTRA, category_ref: CAT_TRF_INGRESO, note: "Transferencia de BCP" });
    // Ni la pareja ni el tipo de ajuste los manda la web: los pone la base.
    expect(plano(sale)).not.toHaveProperty("transfer_pair_id");
    expect(plano(sale)).not.toHaveProperty("balance_adjustment_type");
  });

  it("una transferencia con lo que llegó escrito a mano, y una nota propia en las dos patas", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/crear", {
      tipo: "transferencia",
      importe: 375,
      importe_destino: 99.5,
      cuenta: SOLES,
      cuenta_destino: DOLARES,
      nota: "Ahorro",
      nota_salida: "Transferencia a Ahorro USD",
      fecha: "2027-01-15",
    });
    expect(res.status).toBe(201);
    const a = llamadas[0]!.args;
    expect(plano(a.p_in_fields).amount).toBe("99.5000");
    expect([plano(a.p_out_fields).note, plano(a.p_in_fields).note]).toEqual(["Ahorro", "Ahorro"]);
  });

  it("lo que no vale no llega a la base: 400 con el campo", async () => {
    const { browser, llamadas } = await montar();
    const casos: [Record<string, unknown>, string][] = [
      [{ tipo: "regalo", importe: 1, cuenta: SOLES, fecha: "2027-01-15" }, "tipo"],
      [{ tipo: "gasto", importe: 0, cuenta: SOLES, fecha: "2027-01-15" }, "importe"],
      [{ tipo: "gasto", importe: 0.001, cuenta: SOLES, fecha: "2027-01-15" }, "importe"],
      [{ tipo: "gasto", importe: 1, divisa: "XXX", cuenta: SOLES, fecha: "2027-01-15" }, "divisa"],
      [{ tipo: "gasto", importe: 1, cuenta: "no", fecha: "2027-01-15" }, "cuenta"],
      [{ tipo: "gasto", importe: 1, cuenta: ARCHIVADA, fecha: "2027-01-15" }, "cuenta"],
      [{ tipo: "gasto", importe: 1, cuenta: SOLES, fecha: "2026-02-30" }, "fecha"],
      [{ tipo: "gasto", importe: 1, cuenta: SOLES, fecha: "2027-01-17" }, "fecha"],
      [{ tipo: "gasto", importe: 1, cuenta: SOLES, fecha: "2027-01-15", nota: "x".repeat(501) }, "nota"],
      [{ tipo: "gasto", importe: 1, cuenta: SOLES, fecha: "2027-01-15", subcategoria: SUB_SUELDO }, "subcategoria"],
      [{ tipo: "gasto", importe: 1, cuenta: SOLES, fecha: "2027-01-15", etiquetas: ["no"] }, "etiquetas"],
      [{ tipo: "transferencia", importe: 1, cuenta: SOLES, cuenta_destino: SOLES, fecha: "2027-01-15" }, "cuenta_destino"],
      [{ tipo: "transferencia", importe: 1, cuenta: SOLES, cuenta_destino: ARCHIVADA, fecha: "2027-01-15" }, "cuenta_destino"],
      [{ tipo: "transferencia", importe: 1, divisa: "USD", cuenta: SOLES, cuenta_destino: DOLARES, fecha: "2027-01-15" }, "divisa"],
      [{ tipo: "transferencia", importe: 1, cuenta: SOLES, cuenta_destino: DOLARES, fecha: "2027-01-15", subcategoria: SUB_MERCADO }, "subcategoria"],
    ];
    for (const [cuerpo, campo] of casos) {
      const res = await post(browser, "/api/movimientos/crear", cuerpo);
      expect([res.status, await res.json()], JSON.stringify(cuerpo)).toEqual([400, { error: "entrada", campo }]);
    }
    expect(llamadas).toHaveLength(0);
  });

  it("cuenta volviendo a iCloud (409 cuenta_en_reversa) y escritura sin aplicar (409 escritura_apagada)", async () => {
    const reversa = await montar({ responder: () => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }) });
    const r1 = await post(reversa.browser, "/api/movimientos/crear", { tipo: "gasto", importe: 1, cuenta: SOLES, subcategoria: SUB_MERCADO, fecha: "2027-01-15" });
    expect([r1.status, await r1.json()]).toEqual([409, { error: "cuenta_en_reversa" }]);
    const apagada = await montar({ responder: () => Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 }) });
    const r2 = await post(apagada.browser, "/api/movimientos/borrar", { id: TX_GASTO });
    expect([r2.status, await r2.json()]).toEqual([409, { error: "escritura_apagada" }]);
  });
});

describe("editar un registro", () => {
  it("solo lo que cambia; otro importe lleva el grupo `money` entero", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/editar", {
      id: TX_GASTO,
      tipo: "gasto",
      importe: 25,
      cuenta: SOLES,
      subcategoria: SUB_MERCADO,
      nota: "Pan",
      fecha: "2027-01-14",
    });
    expect([res.status, await res.json()]).toEqual([200, { id: TX_GASTO }]);
    const campos = llamadas[0]!.args.p_fields as Record<string, Record<string, unknown>>;
    expect(Object.keys(campos)).toEqual(["money"]);
    expect(campos.money).toMatchObject({ amount: "-25.0000", amount_in_preferred_currency: "-25.0000" });
  });

  it("otro día, otra nota y otra subcategoría; sin cambios no se llama a la base", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/editar", {
      id: TX_GASTO,
      tipo: "ingreso",
      importe: 20,
      cuenta: SOLES,
      subcategoria: SUB_SUELDO,
      nota: "Devolución",
      fecha: "2027-01-12",
    });
    expect(res.status).toBe(200);
    const p = plano(llamadas[0]!.args.p_fields);
    expect(p).toMatchObject({ amount: "20.0000", date: "2027-01-12T08:00:00.000Z", local_day: "2027-01-12", note: "Devolución", subcategory_ref: SUB_SUELDO, category_ref: CAT_SUELDO });
    expect(p).not.toHaveProperty("account_ref");

    const igual = await post(browser, "/api/movimientos/editar", { id: TX_GASTO, tipo: "gasto", importe: 20, cuenta: SOLES, subcategoria: SUB_MERCADO, nota: "Pan", fecha: "2027-01-14" });
    expect(await igual.json()).toEqual({ id: TX_GASTO, sin_cambios: true });
    expect(llamadas).toHaveLength(1);
  });

  it("una pata de transferencia sin cuenta de destino: nota de esa pata y fecha de las dos; importe o cuenta, 403", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/editar", { id: TX_PATA_PEN, tipo: "transferencia", importe: 50, cuenta: SOLES, nota: "A la caja", fecha: "2027-01-13" });
    expect(res.status).toBe(200);
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id])).toEqual([
      ["web_upsert_tx_item", TX_PATA_PEN],
      ["web_upsert_tx_item", TX_OTRA_PEN],
    ]);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ date: "2027-01-13T08:00:00.000Z", local_day: "2027-01-13", note: "A la caja" });
    expect(plano(llamadas[1]!.args.p_fields)).toEqual({ date: "2027-01-13T08:00:00.000Z", local_day: "2027-01-13" });

    const otroImporte = await post(browser, "/api/movimientos/editar", { id: TX_PATA, tipo: "transferencia", importe: 90, cuenta: SOLES, fecha: "2027-01-14" });
    expect([otroImporte.status, await otroImporte.json()]).toEqual([403, { error: "no_permitido" }]);
    expect(llamadas).toHaveLength(2);
  });

  it("si la otra pata no se mueve, esta vuelve a su día: la pareja no queda partida", async () => {
    const { browser, llamadas } = await montar({
      responder: (l) => (l.args.p_sync_id === TX_OTRA_PEN ? Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }) : undefined),
    });
    const res = await post(browser, "/api/movimientos/editar", { id: TX_PATA_PEN, tipo: "transferencia", importe: 50, cuenta: SOLES, fecha: "2027-01-13" });
    expect(res.status).toBe(409);
    expect(llamadas.map((l) => l.args.p_sync_id)).toEqual([TX_PATA_PEN, TX_OTRA_PEN, TX_PATA_PEN]);
    expect(plano(llamadas[2]!.args.p_fields)).toEqual({ date: "2027-01-14T17:00:00.000Z", local_day: "2027-01-14" });
  });

  it("una transferencia entre divisas cambia de nota pero no de día: su conversión es del día en que se hizo", async () => {
    const { browser, llamadas } = await montar();
    const nota = await post(browser, "/api/movimientos/editar", { id: TX_PATA, tipo: "transferencia", importe: 100, cuenta: SOLES, nota: "Ahorro", fecha: "2027-01-14" });
    expect(nota.status).toBe(200);
    expect(llamadas.map((l) => l.args.p_sync_id)).toEqual([TX_PATA]);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ note: "Ahorro" });
    const fecha = await post(browser, "/api/movimientos/editar", { id: TX_PATA, tipo: "transferencia", importe: 100, cuenta: SOLES, fecha: "2027-01-13" });
    expect([fecha.status, await fecha.json()]).toEqual([403, { error: "no_permitido" }]);
    expect(llamadas).toHaveLength(1);
  });

  it("la nota escrita en el iPhone no se reescribe: sin nota no se toca, y la misma nota limpia tampoco", async () => {
    const { browser, llamadas } = await montar({}, [{ sync_id: TX_GASTO, note: "Pan\ny leche " + "x".repeat(510) }]);
    const sinNota = await post(browser, "/api/movimientos/editar", { id: TX_GASTO, tipo: "gasto", importe: 25, cuenta: SOLES, fecha: "2027-01-14" });
    expect(sinNota.status).toBe(200);
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ amount: "-25.0000" });
    expect(plano(llamadas[0]!.args.p_fields)).not.toHaveProperty("note");
    const larga = await post(browser, "/api/movimientos/editar", { id: TX_GASTO, tipo: "gasto", importe: 25, cuenta: SOLES, nota: "y".repeat(501), fecha: "2027-01-14" });
    expect([larga.status, await larga.json()]).toEqual([400, { error: "entrada", campo: "nota" }]);
  });

  it("de gasto a ingreso con la misma categoría de gasto, 400: signo y categoría no se contradicen", async () => {
    const { browser, llamadas } = await montar();
    const sin = await post(browser, "/api/movimientos/editar", { id: TX_GASTO, tipo: "ingreso", importe: 20, cuenta: SOLES, fecha: "2027-01-14" });
    expect([sin.status, await sin.json()]).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
    const misma = await post(browser, "/api/movimientos/editar", { id: TX_GASTO, tipo: "ingreso", importe: 20, cuenta: SOLES, subcategoria: SUB_MERCADO, fecha: "2027-01-14" });
    expect([misma.status, await misma.json()]).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
    const conSueldo = await post(browser, "/api/movimientos/editar", { id: TX_GASTO, tipo: "ingreso", importe: 20, cuenta: SOLES, subcategoria: SUB_SUELDO, fecha: "2027-01-14" });
    expect(conSueldo.status).toBe(200);
    expect(llamadas).toHaveLength(1);
  });

  it("una cuenta en una divisa que la web no conoce: 400 divisa, nada de convertir 1:1", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/crear", { tipo: "gasto", importe: 10, cuenta: RARA, fecha: "2027-01-15" });
    expect([res.status, await res.json()]).toEqual([400, { error: "entrada", campo: "divisa" }]);
    const trf = await post(browser, "/api/movimientos/crear", { tipo: "transferencia", importe: 10, cuenta: SOLES, cuenta_destino: RARA, fecha: "2027-01-15" });
    expect([trf.status, await trf.json()]).toEqual([400, { error: "entrada", campo: "divisa" }]);
    expect(llamadas).toHaveLength(0);
  });

  it("un gasto de grupo y un ajuste de saldo no se editan como un gasto; uno que no está, 404; cambiar de tipo a transferencia, 400", async () => {
    const { browser, llamadas } = await montar();
    const base = { tipo: "gasto", importe: 30, cuenta: SOLES, fecha: "2027-01-14" };
    expect((await post(browser, "/api/movimientos/editar", { ...base, id: TX_GRUPO })).status).toBe(403);
    expect((await post(browser, "/api/movimientos/editar", { ...base, id: TX_AJUSTE, tipo: "ingreso", importe: 5 })).status).toBe(403);
    const no = await post(browser, "/api/movimientos/editar", { ...base, id: "dddddddd-0000-4000-8000-0000000000ff" });
    expect([no.status, await no.json()]).toEqual([404, { error: "no_existe" }]);
    const tipo = await post(browser, "/api/movimientos/editar", { ...base, id: TX_GASTO, tipo: "transferencia" });
    expect([tipo.status, await tipo.json()]).toEqual([400, { error: "entrada", campo: "tipo" }]);
    expect(llamadas).toHaveLength(0);
  });
});

describe("borrar un registro", () => {
  it("lápida con su HLC; una transferencia se va entera", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/movimientos/borrar", { id: TX_PATA.toUpperCase() });
    expect([res.status, await res.json()]).toEqual([200, { id: TX_PATA, borrados: 2 }]);
    expect(llamadas[0]!.fn).toBe("web_delete_tx_item");
    expect(llamadas[0]!.args).toMatchObject({ p_sync_id: TX_PATA });
    expect(String(llamadas[0]!.args.p_row_hlc)).toMatch(/-0eb[0-9a-f]{13}$/);
  });

  it("un gasto de grupo lo protege la base (403) y un id que no lo es no sale (400)", async () => {
    const { browser, llamadas } = await montar({
      responder: (l) => (l.args.p_sync_id === TX_GRUPO ? Response.json({ code: "P0001", message: "yala_not_allowed" }, { status: 400 }) : undefined),
    });
    const grupo = await post(browser, "/api/movimientos/borrar", { id: TX_GRUPO });
    expect([grupo.status, await grupo.json()]).toEqual([403, { error: "no_permitido" }]);
    const malo = await post(browser, "/api/movimientos/borrar", { id: "1; drop" });
    expect([malo.status, await malo.json()]).toEqual([400, { error: "entrada", campo: "id" }]);
    expect(llamadas).toHaveLength(1);
  });
});
