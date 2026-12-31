/**
 * YAL-675: si la lectura que dice cuántas cuotas se adelantaron se corta, la web no sigue como si fueran cero.
 *
 * - Adelantar, editar y quitar contestan 503 y no escriben nada: con 3 adelantadas, adelantar 1 más guardaría 1 en vez de 4.
 * - La pantalla Cuotas da las compras por no leídas, no como sin adelanto.
 * - Solo si la nube no tiene la columna (42703) o no la deja leer (42501) se lee sin ella.
 *
 * El corte afecta solo a la lectura que pide la columna: la relectura sin ella sí contestaría, que es donde estaba el fallo.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import type { Cuotas } from "../../src/worker/lecturas/cuotas";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

const VISA = "aaaaaaaa-0000-4000-8000-000000000001";
const TELEVISOR = "dddddddd-0000-4000-8000-000000000005";
/** 15-ene-2027 a las 03:00 en Lima. */
const AHORA_MS = 1_800_000_000_000;

type Corte = () => Response;
const CORTES: [string, Corte][] = [
  ["la base contesta 503", () => new Response("upstream connect error", { status: 503 })],
  ["la consulta se pasa de tiempo", () => Response.json({ code: "57014", message: "canceling statement due to statement timeout" }, { status: 500 })],
  ["se cae la red", () => { throw new TypeError("network connection lost"); }],
];
const SIN_COLUMNA: [string, Corte][] = [
  ["no existe (42703)", () => Response.json({ code: "42703", message: "column tx_items.installment_prepaid_count does not exist" }, { status: 400 })],
  ["no se deja leer (42501)", () => Response.json({ code: "42501", message: "permission denied for table tx_items" }, { status: 403 })],
];

/** Una compra de 12 cuotas con 3 adelantadas. `fallo`: lo que contesta la nube a la lectura que pide la columna. */
async function montar(fallo?: Corte) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  supabase.now = () => AHORA_MS / 1000;
  const escrituras: { fn: string; args: Record<string, unknown> }[] = [];
  let cortadas = 0;
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const args = JSON.parse(String(init?.body)) as Record<string, unknown>;
      escrituras.push({ fn, args });
      return Response.json({ op: "upsert", sync_id: args.p_sync_id, hlc: args.p_row_hlc, noop: false, created: false });
    }
    if (fallo && (url.searchParams.get("select") ?? "").includes("installment_prepaid_count")) {
      cortadas += 1;
      return fallo();
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(env, supabase.jwks), appVerify: makeAppVerifier(env, supabase.jwks), nowSec: () => AHORA_MS / 1000, nowMs: () => AHORA_MS });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  supabase.seed("accounts", ana, [
    { sync_id: VISA, name: "Visa", currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false, credit_card_statement_day: 20, credit_card_payment_day: 5 },
  ]);
  supabase.seed("tx_items", ana, [
    {
      sync_id: TELEVISOR,
      date: "2026-09-25T17:00:00.000Z",
      local_day: "2026-09-25",
      amount: -3600,
      currency_code: "PEN",
      note: "Televisor",
      account_ref: VISA,
      installment_count: 12,
      installment_annual_rate: null,
      installment_first_due_date: "2026-11-05T05:00:00.000Z",
      // Sin la columna en la nube, la fila tampoco la trae.
      ...(fallo && SIN_COLUMNA.some(([, f]) => f === fallo) ? {} : { installment_prepaid_count: 3 }),
    },
  ]);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  const post = (path: string, body: unknown) => {
    const raw = JSON.stringify(body);
    return browser.request(path, {
      method: "POST",
      body: raw,
      headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
    });
  };
  const cuotas = async () => {
    const res = await browser.request("/api/cuotas");
    expect(res.status).toBe(200);
    return (await res.json()) as Cuotas;
  };
  return { post, cuotas, escrituras, cortadas: () => cortadas };
}

const compras = (c: Cuotas) => c.compras?.grupos.flatMap((g) => g.compras) ?? null;
const OPERACIONES: [string, string, Record<string, unknown>][] = [
  ["adelantar", "/api/cuotas/adelantar", { id: TELEVISOR, cuotas: 1 }],
  ["editar", "/api/cuotas/guardar", { id: TELEVISOR, cuotas: 18, tea: 0, gracia: 0 }],
  ["quitar", "/api/cuotas/cerrar", { id: TELEVISOR }],
];

describe("si se corta la lectura de las cuotas adelantadas", () => {
  for (const [corte, fallo] of CORTES) {
    it.each(OPERACIONES)(`${corte}: %s contesta 503 y no escribe nada`, async (_nombre, ruta, cuerpo) => {
      const m = await montar(fallo);
      const res = await m.post(ruta, cuerpo);
      expect(res.status).toBe(503);
      expect(m.cortadas()).toBeGreaterThan(0);
      expect(m.escrituras).toEqual([]);
    });

    it(`${corte}: la pantalla Cuotas da las compras por no leídas, no como sin adelanto`, async () => {
      const m = await montar(fallo);
      const c = await m.cuotas();
      expect(m.cortadas()).toBeGreaterThan(0);
      expect(c.compras).toBeNull();
      // Lo demás de la pantalla sale igual.
      expect(c.prestamos).toEqual([]);
      expect(c.tarjetas).toHaveLength(1);
    });
  }
});

describe("sin corte", () => {
  it("con 3 adelantadas, adelantar 1 más guarda 4 y la pantalla enseña las 3", async () => {
    const m = await montar();
    expect(compras(await m.cuotas())).toMatchObject([{ titulo: "Televisor", adelantadas: 3 }]);
    const res = await m.post("/api/cuotas/adelantar", { id: TELEVISOR, cuotas: 1 });
    expect(res.status).toBe(200);
    expect(m.escrituras).toMatchObject([{ fn: "web_adelantar_cuotas", args: { p_sync_id: TELEVISOR, p_prepaid_count: 4 } }]);
  });
});

describe("si la nube no da la columna", () => {
  for (const [motivo, fallo] of SIN_COLUMNA) {
    it(`${motivo}: editar y quitar escriben como siempre, sin nombrarla`, async () => {
      const m = await montar(fallo);
      expect((await m.post("/api/cuotas/guardar", { id: TELEVISOR, cuotas: 18, tea: 0, gracia: 0 })).status).toBe(200);
      expect((await m.post("/api/cuotas/cerrar", { id: TELEVISOR })).status).toBe(200);
      // Cada una la lee antes de escribir y después, para sus intereses (YAL-916).
      expect(m.cortadas()).toBe(4);
      expect(m.escrituras.map((e) => e.fn)).toEqual(["web_upsert_tx_item", "web_upsert_tx_item"]);
      expect(JSON.stringify(m.escrituras)).not.toContain("installment_prepaid_count");
    });

    it(`${motivo}: la pantalla Cuotas enseña la compra sin adelanto`, async () => {
      const m = await montar(fallo);
      const lista = compras(await m.cuotas());
      expect(m.cortadas()).toBe(1);
      expect(lista).toHaveLength(1);
      expect(lista![0]).toMatchObject({ titulo: "Televisor" });
      expect(lista![0]!.adelantadas ?? 0).toBe(0);
    });
  }
});
