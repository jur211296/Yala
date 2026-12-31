/**
 * Paridad de Yala web con iOS, parte 6 de 9: crear, editar y quitar las cuotas de una compra con tarjeta.
 *
 * - El cálculo de la primera cuota (`primerPagoPorDefecto`, `primerPagoDesdeHoy`, `baseGuardada`), con los casos de
 *   `YalaTests/Cuotas24/CompraEnCuotasLogicTests.swift`.
 * - Las dos rutas (`/api/cuotas/guardar` y `/api/cuotas/cerrar`) de punta a punta por `app.ts`, con la nube falsa: lo
 *   que se manda a `web_upsert_tx_item` es UN gasto de la tarjeta con sus tres columnas de cuotas, como la app.
 * - La lectura: cada compra dice su tarjeta, su primera cuota y si se puede editar; y llegan las tarjetas.
 * - La lógica de la hoja (`datosDeCuotas`, `teaDeTexto`) y los textos en los 16 idiomas.
 * - Adelantar cuotas (YAL-606): la ruta `/api/cuotas/adelantar` llama a `web_adelantar_cuotas` (web8_02) con el TOTAL
 *   adelantado, valida 1…pendientes contra el pago abierto de la tarjeta y traduce los errores de la base; la lectura
 *   trae las cuotas adelantadas y las opciones de adelanto; el detalle y la hoja se pintan; los textos, en los 16 idiomas.
 */
import { createElement, type ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { datosDeCuotas, teaDeTexto, type BorradorCuotas } from "../../src/client/app/api";
import { TEXTOS_ADELANTO, TEXTOS_EDICION } from "../../src/client/i18n/areas/cuotas";
import { WEB_RPCS_CUOTAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { RUTAS_DE_ESCRITURA } from "../../src/worker/rutasEscritura";
import type { Cuotas } from "../../src/worker/lecturas/cuotas";
import { baseGuardada, plan, primeraCuota, primerPagoDesdeHoy, primerPagoPorDefecto, sumarMeses } from "../../src/worker/lecturas/cuotasCalculo";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK } from "../fakes";

// ─── El cálculo ────────────────────────────────────────────────────────────────────────────────────────────────

describe("la primera cuota (`CompraEnCuotasLogic`)", () => {
  const corte15 = { corte: 15, pago: 5 };

  it("antes del corte, en el pago de ese corte; el día del corte entra en él; después, en el siguiente", () => {
    expect(primerPagoPorDefecto("2026-10-10", corte15)).toBe("2026-11-05");
    expect(primerPagoPorDefecto("2026-10-15", corte15)).toBe("2026-11-05");
    expect(primerPagoPorDefecto("2026-10-16", corte15)).toBe("2026-12-05");
  });

  it("con el pago después del corte, el pago es del mismo mes del corte", () => {
    expect(primerPagoPorDefecto("2026-10-03", { corte: 5, pago: 25 })).toBe("2026-10-25");
    expect(primerPagoPorDefecto("2026-10-06", { corte: 5, pago: 25 })).toBe("2026-11-25");
  });

  it("sin día de corte, el primer día de pago después de la compra; sin días, un mes después", () => {
    expect(primerPagoPorDefecto("2026-10-03", { corte: null, pago: 20 })).toBe("2026-10-20");
    expect(primerPagoPorDefecto("2026-10-20", { corte: null, pago: 20 })).toBe("2026-11-20");
    expect(primerPagoPorDefecto("2026-01-31", { corte: null, pago: null })).toBe("2026-02-28");
    // Un día fuera de 1…28 no vale: cuenta como sin días.
    expect(primerPagoPorDefecto("2026-10-03", { corte: 31, pago: 40 })).toBe("2026-11-03");
  });

  it("pasar a cuotas con el corte ya cerrado empieza en el corte siguiente", () => {
    expect(primerPagoDesdeHoy("2026-10-10", "2026-10-20", corte15)).toBe("2026-12-05");
    expect(primerPagoDesdeHoy("2026-10-10", "2026-10-12", corte15)).toBe("2026-11-05");
  });

  it("los meses de gracia se suman al pago, recortando en un mes corto", () => {
    expect(primeraCuota("2026-10-10", corte15, 2)).toBe("2027-01-05");
    expect(sumarMeses("2027-01-31", 1)).toBe("2027-02-28");
  });

  it("lo guardado se relee con su base y su gracia, y volver a calcular da la misma fecha", () => {
    const hoy = "2026-12-18";
    // La laptop del 25-sep con primera cuota el 5-nov: iba en cuotas desde la compra, sin gracia.
    const laptop = baseGuardada("2026-11-05", "2026-09-25", hoy, { corte: 20, pago: 5 });
    expect(laptop).toEqual({ base: "ya_iba", gracia: 0 });
    expect(primeraCuota("2026-09-25", { corte: 20, pago: 5 }, laptop.gracia, { hoy, base: laptop.base })).toBe("2026-11-05");
    // Una compra de hoy con 1 mes de gracia: se relee igual.
    const nueva = primeraCuota("2026-12-18", { corte: 20, pago: 5 }, 1);
    const leida = baseGuardada(nueva, "2026-12-18", hoy, { corte: 20, pago: 5 });
    expect(leida.gracia).toBe(1);
    expect(primeraCuota("2026-12-18", { corte: 20, pago: 5 }, leida.gracia, { hoy, base: leida.base })).toBe(nueva);
  });
});

// ─── Las rutas, de punta a punta ───────────────────────────────────────────────────────────────────────────────

type Llamada = { fn: string; args: Record<string, unknown> };

const VISA = "aaaaaaaa-0000-4000-8000-000000000001";
const SIN_DIAS = "aaaaaaaa-0000-4000-8000-000000000002";
const DEBITO = "aaaaaaaa-0000-4000-8000-000000000003";
const ARCHIVADA = "aaaaaaaa-0000-4000-8000-000000000004";
const CAT = "bbbbbbbb-0000-4000-8000-000000000001";
const CAT_INGRESO = "bbbbbbbb-0000-4000-8000-000000000002";
const SUB = "cccccccc-0000-4000-8000-000000000001";
const SUB_INGRESO = "cccccccc-0000-4000-8000-000000000002";
const LAPTOP = "dddddddd-0000-4000-8000-000000000001";
const PARTE = "dddddddd-0000-4000-8000-000000000002";
const NORMAL = "dddddddd-0000-4000-8000-000000000003";
const DE_GRUPO = "dddddddd-0000-4000-8000-000000000004";
const CON_ADELANTO = "dddddddd-0000-4000-8000-000000000005";
const TARJETA = "Tarjeta de crédito";

/** 15-ene-2027 a las 08:00 UTC: en Lima, las 03:00 del 15. */
const AHORA_MS = 1_800_000_000_000;

/** Lo que contesta la base a una función; sin dar, un `upsert` que salió bien. */
type Rpc = (fn: string, args: Record<string, unknown>) => Response | null;

/** `sinColumna`: la nube aún no tiene `installment_prepaid_count` (web8_02 sin aplicar) y contesta 42703 si se pide. */
async function montar(rpc: Rpc = () => null, { sinColumna = false } = {}) {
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
      const propia = rpc(fn, l.args);
      if (propia) return propia;
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, hlc: l.args.p_row_hlc, noop: false, created: true });
    }
    if (sinColumna && /installment_prepaid_count/.test(url.searchParams.get("select") ?? "")) {
      return Response.json({ code: "42703", message: 'column tx_items.installment_prepaid_count does not exist' }, { status: 400 });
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
    { sync_id: VISA, name: "Visa", currency_code: "PEN", type: TARJETA, is_archived: false, credit_card_statement_day: 20, credit_card_payment_day: 5 },
    { sync_id: SIN_DIAS, name: "Oro", currency_code: "USD", type: TARJETA, is_archived: false },
    { sync_id: DEBITO, name: "Ahorros", currency_code: "PEN", type: "Banco", is_archived: false },
    { sync_id: ARCHIVADA, name: "Vieja", currency_code: "PEN", type: TARJETA, is_archived: true },
  ]);
  supabase.seed("categories", ana, [
    { sync_id: CAT, name: "Tecnología", is_income: false },
    { sync_id: CAT_INGRESO, name: "Sueldo", is_income: true },
  ]);
  supabase.seed("subcategories", ana, [
    { sync_id: SUB, name: "Celulares", category_ref: CAT },
    { sync_id: SUB_INGRESO, name: "Sueldo", category_ref: CAT_INGRESO },
  ]);
  supabase.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-15", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-15T06:00:00Z" }]);
  const cuotas = (over: Record<string, unknown>) => ({
    date: "2026-09-25T17:00:00.000Z",
    local_day: "2026-09-25",
    amount: -3600,
    currency_code: "PEN",
    note: "Laptop",
    category_ref: CAT,
    subcategory_ref: SUB,
    account_ref: VISA,
    installment_count: 12,
    installment_annual_rate: null,
    installment_first_due_date: "2026-11-05T05:00:00.000Z",
    ...over,
  });
  supabase.seed("tx_items", ana, [
    cuotas({ sync_id: LAPTOP }),
    cuotas({ sync_id: PARTE, note: "Saldo inicial", balance_adjustment_type: "initial" }),
    cuotas({ sync_id: NORMAL, installment_count: null, installment_first_due_date: null }),
    cuotas({ sync_id: DE_GRUPO, split_expense_id: "g1" }),
    cuotas({ sync_id: CON_ADELANTO, note: "Televisor", installment_prepaid_count: 3 }),
  ]);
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

const plano = (campos: unknown): Record<string, unknown> => Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>));
const nueva = { nota: " Celular ", monto: 2400, tarjeta: VISA, fecha: "2027-01-10", subcategoria: SUB, cuotas: 12, tea: 0.455, gracia: 0 };

describe("las rutas de cuotas", () => {
  it("están registradas", () => {
    expect(RUTAS_DE_ESCRITURA.has("/api/cuotas/guardar")).toBe(true);
    expect(RUTAS_DE_ESCRITURA.has("/api/cuotas/cerrar")).toBe(true);
  });

  it("crear: UN gasto de la tarjeta, entero, con sus cuotas y la primera cuota según el corte", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuotas/guardar", nueva);
    expect(res.status).toBe(201);
    const body = (await res.json()) as { id: string; creada: boolean; primer_pago: string };
    // Comprado el 10-ene con corte 20 y pago 5: entra en el corte del 20-ene y se paga el 5-feb.
    expect(body).toMatchObject({ creada: true, primer_pago: "2027-02-05" });
    expect(llamadas).toHaveLength(1);
    expect(llamadas[0]!.fn).toBe("web_upsert_tx_item");
    expect(llamadas[0]!.args.p_sync_id).toBe(body.id);
    const campos = llamadas[0]!.args.p_fields as Record<string, Record<string, unknown>>;
    expect(campos.money).toMatchObject({ amount: "-2400.0000", amount_in_preferred_currency: "-2400.0000", preferred_currency_code: "PEN" });
    expect(plano(campos)).toMatchObject({
      local_day: "2027-01-10",
      // Con la hora de ahora, como en la app (NUEVO-19).
      date: "2027-01-10T08:00:00.000Z",
      currency_code: "PEN",
      note: "Celular",
      account_ref: VISA,
      category_ref: CAT,
      subcategory_ref: SUB,
      installment_count: 12,
      installment_annual_rate: "0.45500000",
      // El inicio del 5-feb en Lima.
      installment_first_due_date: "2027-02-05T05:00:00.000Z",
    });
  });

  it("crear sin intereses deja la TEA vacía; con gracia la primera cuota se corre; la divisa es la de la tarjeta", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuotas/guardar", { ...nueva, tarjeta: SIN_DIAS, tea: 0, gracia: 2, cuotas: 3, monto: 300 });
    expect(res.status).toBe(201);
    const p = plano(llamadas[0]!.args.p_fields);
    // Sin días: un mes desde la compra (10-feb) y dos de gracia: 10-abr.
    expect(p).toMatchObject({ currency_code: "USD", installment_count: 3, installment_annual_rate: null, installment_first_due_date: "2027-04-10T05:00:00.000Z" });
    expect(p.amount).toBe("-300.0000");
  });

  it("crear rechaza lo que la app no deja: otra cuenta que no es tarjeta, archivada, categoría de ingreso, fecha futura, cuotas fuera de 2…60", async () => {
    const { browser, llamadas } = await montar();
    const casos: [Record<string, unknown>, string][] = [
      [{ tarjeta: DEBITO }, "tarjeta"],
      [{ tarjeta: ARCHIVADA }, "tarjeta"],
      [{ subcategoria: SUB_INGRESO }, "subcategoria"],
      [{ fecha: "2027-01-16" }, "fecha"],
      [{ cuotas: 1 }, "cuotas"],
      [{ cuotas: 61 }, "cuotas"],
      [{ tea: -0.1 }, "tea"],
      [{ gracia: 4 }, "gracia"],
      [{ monto: 0 }, "monto"],
    ];
    for (const [cambio, campo] of casos) {
      const res = await post(browser, "/api/cuotas/guardar", { ...nueva, ...cambio });
      expect(res.status, campo).toBe(400);
      expect(((await res.json()) as { campo: string }).campo).toBe(campo);
    }
    expect(llamadas).toHaveLength(0);
  });

  it("editar sin cambiar la gracia no mueve la primera cuota; solo viaja lo que cambió", async () => {
    const { browser, llamadas } = await montar();
    const igual = await post(browser, "/api/cuotas/guardar", { id: LAPTOP, cuotas: 12, tea: 0, gracia: 0 });
    expect(await igual.json()).toMatchObject({ sin_cambios: true, primer_pago: "2026-11-05" });
    expect(llamadas).toHaveLength(0);
    const res = await post(browser, "/api/cuotas/guardar", { id: LAPTOP, cuotas: 18, tea: 0.3, gracia: 0 });
    expect(res.status).toBe(200);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ installment_count: 18, installment_annual_rate: "0.30000000" });
  });

  it("editar la gracia corre la primera cuota sobre su base (iba en cuotas desde la compra)", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuotas/guardar", { id: LAPTOP, cuotas: 12, tea: 0, gracia: 1 });
    expect(await res.json()).toMatchObject({ primer_pago: "2026-12-05" });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ installment_first_due_date: "2026-12-05T05:00:00.000Z" });
  });

  it("quitar las cuotas deja las tres columnas vacías", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuotas/cerrar", { id: LAPTOP });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ id: LAPTOP, quitada: true });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ installment_count: null, installment_annual_rate: null, installment_first_due_date: null });
  });

  it("una parte del saldo inicial o un gasto de grupo no se tocan desde aquí, y uno sin cuotas no tiene cuáles quitar", async () => {
    const { browser, llamadas } = await montar();
    for (const id of [PARTE, NORMAL, DE_GRUPO]) {
      expect((await post(browser, "/api/cuotas/cerrar", { id })).status, id).toBe(403);
      // El gasto sin cuotas sí pasa a cuotas (YAL-916): `test/paridad3-cuotas-compras/servidor.test.ts`.
      if (id !== NORMAL) expect((await post(browser, "/api/cuotas/guardar", { id, cuotas: 6, tea: 0, gracia: 0 })).status, id).toBe(403);
    }
    expect((await post(browser, "/api/cuotas/cerrar", { id: "eeeeeeee-0000-4000-8000-000000000009" })).status).toBe(404);
    expect(llamadas).toHaveLength(0);
  });

  it("la lectura trae las tarjetas y, por compra, su tarjeta, su primera cuota y si se edita aquí", async () => {
    const { browser } = await montar();
    const r = (await (await browser.request("/api/cuotas")).json()) as Cuotas;
    expect(r.tarjetas?.map((t) => [t.nombre, t.corte, t.pago, t.oculta])).toEqual([
      ["Oro", null, null, false],
      ["Vieja", null, null, true],
      ["Visa", 20, 5, false],
    ]);
    const todas = [...(r.compras?.grupos.flatMap((g) => g.compras) ?? []), ...(r.compras?.terminadas ?? [])];
    const laptop = todas.find((c) => c.id === LAPTOP)!;
    expect(laptop).toMatchObject({ tarjeta_id: VISA, primer_pago: "2026-11-05", editable: true });
    expect(todas.find((c) => c.id === PARTE)?.editable).toBe(false);
  });
});

// ─── La hoja ───────────────────────────────────────────────────────────────────────────────────────────────────

describe("la hoja de una compra en cuotas", () => {
  const b: BorradorCuotas = { nota: " Celular ", monto: "2400,50", tarjeta: VISA, fecha: "2027-01-10", subcategoria: SUB, cuotas: 12, conIntereses: true, tea: "45,5", gracia: 1 };

  it("la TEA en % se manda en fracción", () => {
    expect(teaDeTexto("45,5")).toBe(0.455);
    expect(teaDeTexto("12 %")).toBe(0.12);
    expect(teaDeTexto("abc")).toBeNull();
    expect(teaDeTexto("1001")).toBeNull();
  });

  it("al crear manda la compra y sus cuotas; al editar, solo las cuotas", () => {
    expect(datosDeCuotas(b, true, "2027-01-15")).toEqual({ nota: "Celular", monto: 2400.5, tarjeta: VISA, fecha: "2027-01-10", subcategoria: SUB, cuotas: 12, tea: 0.455, gracia: 1 });
    expect(datosDeCuotas(b, false, "2027-01-15")).toEqual({ cuotas: 12, tea: 0.455, gracia: 1 });
    expect(datosDeCuotas({ ...b, conIntereses: false }, false, "2027-01-15")).toEqual({ cuotas: 12, tea: 0, gracia: 1 });
  });

  it("dice qué falta", () => {
    expect(datosDeCuotas({ ...b, monto: "" }, true, "2027-01-15")).toBe("faltan");
    expect(datosDeCuotas({ ...b, subcategoria: "" }, true, "2027-01-15")).toBe("faltan");
    expect(datosDeCuotas({ ...b, fecha: "2027-01-16" }, true, "2027-01-15")).toBe("fecha");
    expect(datosDeCuotas({ ...b, tea: "" }, true, "2027-01-15")).toBe("tea");
    expect(datosDeCuotas({ ...b, cuotas: 1 }, false, "2027-01-15")).toBe("cuotas");
  });

  it("el resumen sale del mismo plan que la lista: 2,400 a TEA 45.5 % en 12", () => {
    const p = plan(2400, 0.455, 12)!;
    expect(p.cuota).toBe(243.63);
    expect(p.total).toBe(2923.51);
  });

  it("los textos, en los 16 idiomas, con las mismas claves y sin vacíos", () => {
    const claves = Object.keys(TEXTOS_EDICION.es).sort();
    expect(Object.keys(TEXTOS_EDICION)).toHaveLength(16);
    for (const [idioma, textos] of Object.entries(TEXTOS_EDICION)) {
      expect(Object.keys(textos).sort(), idioma).toEqual(claves);
      for (const [k, v] of Object.entries(textos)) {
        const texto = typeof v === "function" ? (v as (...a: unknown[]) => string)(2, "S/ 10") : v;
        expect(typeof texto === "string" && texto.trim().length > 0, `${idioma}.${k}`).toBe(true);
      }
    }
    expect(TEXTOS_EDICION.es.gracia(1)).toBe("con 1 mes de gracia");
    expect(TEXTOS_EDICION.en.quitar).toBe("Remove installments");
  });
});

// ─── Adelantar cuotas (YAL-606) ─────────────────────────────────────────────────────────────────────────────────

describe("adelantar cuotas", () => {
  // Hoy es 15-ene-2027 y la Visa corta el 20 y paga el 5: el pago abierto es el del 5-ene, el de la cuota 3. La laptop
  // (12 de 300 desde el 5-nov) puede adelantar de la 4 a la 12: nueve.

  it("la ruta está registrada y la función está en la lista cerrada de salida", () => {
    expect(RUTAS_DE_ESCRITURA.has("/api/cuotas/adelantar")).toBe(true);
    expect([...WEB_RPCS_CUOTAS]).toEqual(["web_adelantar_cuotas"]);
    expect(WEB_RPCS_TODAS).toContain("web_adelantar_cuotas");
  });

  it("adelantar 2 manda el TOTAL adelantado a `web_adelantar_cuotas`, con su reloj", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuotas/adelantar", { id: LAPTOP, cuotas: 2 });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ id: LAPTOP, adelantadas: 2, pagas_ahora: 600, quedan: 7 });
    expect(llamadas).toHaveLength(1);
    expect(llamadas[0]!.fn).toBe("web_adelantar_cuotas");
    expect(llamadas[0]!.args).toMatchObject({ p_sync_id: LAPTOP, p_prepaid_count: 2 });
    expect(typeof llamadas[0]!.args.p_row_hlc).toBe("string");
  });

  it("se acumula sobre lo ya adelantado; adelantar todas las que faltan se puede", async () => {
    const { browser, llamadas } = await montar();
    // El televisor ya tiene 3 adelantadas (10 a 12): le quedan de la 4 a la 9, seis.
    expect((await post(browser, "/api/cuotas/adelantar", { id: CON_ADELANTO, cuotas: 1 })).status).toBe(200);
    expect(llamadas[0]!.args.p_prepaid_count).toBe(4);
    const todas = await post(browser, "/api/cuotas/adelantar", { id: CON_ADELANTO, cuotas: 6 });
    expect(await todas.json()).toMatchObject({ adelantadas: 9, pagas_ahora: 1800, quedan: 0 });
  });

  it("rechaza lo que la app no deja: 0, más de las pendientes, decimales, texto o sin id", async () => {
    const { browser, llamadas } = await montar();
    const casos: [Record<string, unknown>, string][] = [
      [{ id: LAPTOP, cuotas: 0 }, "cuotas"],
      [{ id: LAPTOP, cuotas: 10 }, "cuotas"],
      [{ id: CON_ADELANTO, cuotas: 7 }, "cuotas"],
      [{ id: LAPTOP, cuotas: 1.5 }, "cuotas"],
      [{ id: LAPTOP, cuotas: "2" }, "cuotas"],
      [{ cuotas: 2 }, "id"],
    ];
    for (const [cuerpo, campo] of casos) {
      const res = await post(browser, "/api/cuotas/adelantar", cuerpo);
      expect(res.status, JSON.stringify(cuerpo)).toBe(400);
      expect(((await res.json()) as { campo: string }).campo).toBe(campo);
    }
    expect(llamadas).toHaveLength(0);
  });

  it("una parte del saldo inicial, un gasto sin cuotas o uno de grupo no se adelantan; uno que no existe, 404", async () => {
    const { browser, llamadas } = await montar();
    for (const id of [PARTE, NORMAL, DE_GRUPO]) expect((await post(browser, "/api/cuotas/adelantar", { id, cuotas: 1 })).status, id).toBe(403);
    expect((await post(browser, "/api/cuotas/adelantar", { id: "eeeeeeee-0000-4000-8000-000000000009", cuotas: 1 })).status).toBe(404);
    expect(llamadas).toHaveLength(0);
  });

  it("los errores de la base: rango (400), otro cambio a la vez (409) y web8_02 sin aplicar (409 escritura_apagada)", async () => {
    const error = (status: number, cuerpo: object) => () => Response.json(cuerpo, { status });
    const casos: [Rpc, number, string | null][] = [
      [error(400, { code: "P0001", message: "yala_bad_request" }), 400, null],
      [error(400, { code: "P0001", message: "yala_conflict" }), 409, null],
      [error(404, { code: "PGRST202", message: "Could not find the function" }), 409, "escritura_apagada"],
    ];
    for (const [rpc, status, codigo] of casos) {
      const { browser } = await montar(rpc);
      const res = await post(browser, "/api/cuotas/adelantar", { id: LAPTOP, cuotas: 1 });
      expect(res.status).toBe(status);
      if (codigo) expect(((await res.json()) as { error: string }).error).toBe(codigo);
    }
  });

  it("quitar las cuotas de una con adelanto también lo borra; sin adelanto, la escritura es la de siempre", async () => {
    const { browser, llamadas } = await montar();
    expect((await post(browser, "/api/cuotas/cerrar", { id: CON_ADELANTO })).status).toBe(200);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ installment_count: null, installment_annual_rate: null, installment_first_due_date: null, installment_prepaid_count: null });
    await post(browser, "/api/cuotas/cerrar", { id: LAPTOP });
    expect(plano(llamadas[1]!.args.p_fields)).toEqual({ installment_count: null, installment_annual_rate: null, installment_first_due_date: null });
  });

  it("la lectura: las adelantadas se marcan, el plan termina antes y cada opción trae lo que costaría", async () => {
    const { browser } = await montar();
    const r = (await (await browser.request("/api/cuotas")).json()) as Cuotas;
    const todas = [...(r.compras?.grupos.flatMap((g) => g.compras) ?? []), ...(r.compras?.terminadas ?? [])];
    const tv = todas.find((c) => c.id === CON_ADELANTO)!;
    expect(tv).toMatchObject({ adelantadas: 3, monto_adelantado: 900, termina: "2027-07-05" });
    expect(tv.calendario.map((f) => f.estado)).toEqual(["pagada", "pagada", "este_mes", ...Array(6).fill("por_venir"), "adelantada", "adelantada", "adelantada"]);
    expect(tv.estado).toMatchObject({ tipo: "en_curso", numero: 3, quedan: 1800 });
    expect(tv.adelanto).toHaveLength(6);
    expect(tv.adelanto[0]).toEqual({ cuotas: 1, pagas_ahora: 300, interes_ahorrado: 0, quedan: 5, nueva_ultima: "2027-06-05" });
    expect(tv.adelanto[5]).toMatchObject({ cuotas: 6, pagas_ahora: 1800, quedan: 0, nueva_ultima: "2027-01-05" });
    const laptop = todas.find((c) => c.id === LAPTOP)!;
    expect(laptop).toMatchObject({ adelantadas: 0, monto_adelantado: 0, termina: "2027-10-05" });
    expect(laptop.adelanto).toHaveLength(9);
    // Una parte del saldo inicial no se adelanta desde aquí, como en el iPhone.
    expect(todas.find((c) => c.id === PARTE)!.adelanto).toEqual([]);
    // Lo que suma la Visa: el televisor ya no cuenta las adelantadas en lo que viene.
    // La laptop, la parte del saldo inicial y la de grupo faltan 9 de 300 cada una; el televisor, 6.
    const visa = r.compras!.grupos.find((g) => g.id.toLowerCase() === VISA)!;
    expect(visa.por_venir).toBe(3 * 2700 + 1800);
  });

  it("sin la columna en la nube (web8_02 sin aplicar), la lectura sale igual que antes, sin adelanto", async () => {
    const { browser, llamadas } = await montar(undefined, { sinColumna: true });
    const r = await browser.request("/api/cuotas");
    expect(r.status).toBe(200);
    // Sin la relectura, la parte de las compras llegaría en `null`. (La nube falsa no recorta columnas: la fila del
    // televisor trae su número igual; aquí solo cuenta que la lectura no se cae.)
    const { compras } = (await r.json()) as Cuotas;
    expect(compras).not.toBeNull();
    expect(compras!.grupos.flatMap((g) => g.compras).find((c) => c.id === LAPTOP)).toMatchObject({ adelantadas: 0, termina: "2027-10-05" });
    // Editar y quitar siguen como antes.
    expect((await post(browser, "/api/cuotas/guardar", { id: LAPTOP, cuotas: 18, tea: 0, gracia: 0 })).status).toBe(200);
    expect((await post(browser, "/api/cuotas/cerrar", { id: LAPTOP })).status).toBe(200);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_upsert_tx_item", "web_upsert_tx_item"]);
  });
});

describe("el detalle y la hoja de adelantar", () => {
  const pintar = async () => {
    (globalThis as { React?: unknown }).React = await import("react");
    const url = new URL("../../src/client/app/Cuotas.tsx", import.meta.url).href;
    return (await import(/* @vite-ignore */ url)) as {
      DetalleCompra: (p: Record<string, unknown>) => ReactNode;
      HojaAdelantar: (p: Record<string, unknown>) => ReactNode;
    };
  };
  const compra = async () => {
    const { browser } = await montar();
    const r = (await (await browser.request("/api/cuotas")).json()) as Cuotas;
    return r.compras!.grupos.flatMap((g) => g.compras);
  };
  const acciones = { editar: () => undefined, quitar: () => undefined, adelantar: () => undefined };

  it("el detalle ofrece «Adelantar cuotas», dice lo ya adelantado y marca las adelantadas", async () => {
    const { DetalleCompra } = await pintar();
    const tv = (await compra()).find((c) => c.id === CON_ADELANTO)!;
    const html = renderToStaticMarkup(createElement(DetalleCompra, { c: tv, acciones }));
    expect(html).toContain(TEXTOS_ADELANTO.es.boton);
    expect(html).toContain(TEXTOS_ADELANTO.es.yaAdelantaste);
    expect(html.match(/class="cuo-adelantada"/g)).toHaveLength(3);
    // Sin cuotas por adelantar, no hay botón.
    const html2 = renderToStaticMarkup(createElement(DetalleCompra, { c: { ...tv, adelanto: [] }, acciones }));
    expect(html2).not.toContain(TEXTOS_ADELANTO.es.boton);
  });

  it("la hoja empieza en 1: lo que pagas ahora, las que quedan, la nueva última y la confirmación", async () => {
    const { HojaAdelantar } = await pintar();
    const tv = (await compra()).find((c) => c.id === CON_ADELANTO)!;
    // La hoja mira quién la abrió (`document.activeElement`): sin navegador, nadie.
    const g = globalThis as { document?: unknown; HTMLElement?: unknown };
    g.document = { activeElement: null };
    g.HTMLElement = class {};
    let html: string;
    try {
      html = renderToStaticMarkup(createElement(HojaAdelantar, { c: tv, onCerrar: () => undefined, onAdelantada: () => undefined }));
    } finally {
      delete g.document;
      delete g.HTMLElement;
    }
    for (const k of ["intro", "cuantas", "pagasAhora", "quedan", "nuevaUltima", "facturado", "confirmar"] as const) expect(html, k).toContain(TEXTOS_ADELANTO.es[k]);
    expect(html).toContain(TEXTOS_ADELANTO.es.maximo(6));
    // Sin intereses no hay interés que ahorrar.
    expect(html).not.toContain(TEXTOS_ADELANTO.es.interesAhorrado);
    expect(html).toMatch(/<output[^>]*>1<\/output>/);
  });
});

describe("los textos de adelantar", () => {
  it("en los 16 idiomas, con las mismas claves y sin vacíos; los de la app, iguales a `Cuotas24.strings`", () => {
    const claves = Object.keys(TEXTOS_ADELANTO.es).sort();
    expect(Object.keys(TEXTOS_ADELANTO)).toHaveLength(16);
    for (const [idioma, textos] of Object.entries(TEXTOS_ADELANTO)) {
      expect(Object.keys(textos).sort(), idioma).toEqual(claves);
      for (const [k, v] of Object.entries(textos)) {
        const texto = typeof v === "function" ? (v as (n: number) => string)(3) : v;
        expect(typeof texto === "string" && texto.trim().length > 0 && !texto.includes("undefined"), `${idioma}.${k}`).toBe(true);
      }
    }
    expect(TEXTOS_ADELANTO.es.boton).toBe("Adelantar cuotas");
    expect(TEXTOS_ADELANTO.en.pagasAhora).toBe("You pay now");
    expect(TEXTOS_ADELANTO["es-AR"].intro).toContain("Pagás");
    expect(TEXTOS_ADELANTO.es.hecho(1)).toBe("Adelantaste 1 cuota");
    expect(TEXTOS_ADELANTO.es.hecho(3)).toBe("Adelantaste 3 cuotas");
  });
});

