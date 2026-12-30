/**
 * Escritura directa, parte 4: crear, editar, archivar y ordenar cuentas, categorías, subcategorías y etiquetas desde la web
 * (`escrituraCatalogos.ts`), de punta a punta por `app.ts` con las rutas de verdad. La nube es el Supabase falso de
 * `fakes.ts`; las funciones de web6_01 se imitan aquí: se anota lo que llega y se contesta como PostgREST.
 */
import { describe, expect, it } from "vitest";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { makeReaderVerifier } from "../../src/worker/verify";
import { mover } from "../../src/client/app/api";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

type Llamada = { fn: string; args: Record<string, unknown> };

const SOLES = "aaaaaaaa-0000-4000-8000-000000000001";
const VISA = "aaaaaaaa-0000-4000-8000-000000000002";
const VISA_USD = "aaaaaaaa-0000-4000-8000-000000000003";
const GRUPOS = "aaaaaaaa-0000-4000-8000-000000000004";
const CAT_COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const CAT_OCIO = "bbbbbbbb-0000-4000-8000-000000000002";
const CAT_SUELDO = "bbbbbbbb-0000-4000-8000-000000000003";
const SUB_MERCADO = "cccccccc-0000-4000-8000-000000000001";
const SUB_CAFE = "cccccccc-0000-4000-8000-000000000002";
const SUB_SUELDO = "cccccccc-0000-4000-8000-000000000003";
const ETIQUETA = "ffffffff-0000-4000-8000-000000000001";
const NO_EXISTE = "99999999-0000-4000-8000-000000000009";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;

/** El reloj de la sesión: 15-ene-2027 a las 08:00 UTC. */
const AHORA_MS = 1_800_000_000_000;

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }]);
  const cta = (o: Record<string, unknown>) => ({
    type: "General",
    color_hex: "#6366F1",
    icon_name: "building.columns.fill",
    is_archived: false,
    is_system_account: false,
    exclude_from_statistics: false,
    parent_account_id: null,
    ...o,
  });
  sb.seed("accounts", ana, [
    cta({ sync_id: SOLES, name: "BCP Soles", currency_code: "PEN" }),
    cta({ sync_id: VISA, name: "Visa", currency_code: "PEN", type: "Tarjeta de crédito", credit_card_statement_day: 20, credit_card_payment_day: 5, credit_card_payment_reminder: true, credit_card_reminder_days_before: 3, credit_limit: 5000 }),
    cta({ sync_id: VISA_USD, name: "Visa USD", currency_code: "USD", type: "Tarjeta de crédito", parent_account_id: VISA }),
    cta({ sync_id: GRUPOS, name: "Grupos PEN", currency_code: "PEN", is_system_account: true }),
  ]);
  sb.seed("categories", ana, [
    { sync_id: CAT_COMIDA, name: "Comida", is_income: false, is_visible: true, sort_order: 0, color_hex: "#F59E0B", icon_name: "fork.knife" },
    { sync_id: CAT_OCIO, name: "Ocio", is_income: false, is_visible: true, sort_order: 1, color_hex: "#D946EF", icon_name: "film.fill" },
    { sync_id: CAT_SUELDO, name: "Sueldo", is_income: true, is_visible: true, sort_order: 2, color_hex: "#22C55E", icon_name: "briefcase.fill" },
  ]);
  sb.seed("subcategories", ana, [
    { sync_id: SUB_MERCADO, name: "Mercado", category_ref: CAT_COMIDA, is_visible: true, sort_order: 0, nature_raw_value: "esencial", icon_name: "cart.fill", is_system: false, is_default_seed: true },
    { sync_id: SUB_CAFE, name: "Café", category_ref: CAT_COMIDA, is_visible: true, sort_order: 1, nature_raw_value: "opcional", icon_name: "cup.and.saucer.fill", is_system: false, is_default_seed: false },
    { sync_id: SUB_SUELDO, name: "Sueldo", category_ref: CAT_SUELDO, is_visible: true, sort_order: 0, nature_raw_value: null, icon_name: null, is_system: false, is_default_seed: true },
  ]);
  sb.seed("tags", ana, [{ sync_id: ETIQUETA, name: "Viaje", color_hex: "#0EA5E9", icon_name: "airplane", is_active: true, created_at: "2026-01-01T00:00:00.000Z" }]);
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

const HLC = /^2027-01-15T08:00:00\.000Z-[0-9a-f]{4}-0eb[0-9a-f]{13}$/;

/** Una petición que debe rechazarse sin tocar la base, con el campo que no vale. */
async function rechazada(path: string, body: unknown, campo: string) {
  const { browser, llamadas } = await montar();
  const res = await post(browser, path, body);
  expect([res.status, await res.json()]).toEqual([400, { error: "entrada", campo }]);
  expect(llamadas).toEqual([]);
}

// ─── Cuentas ───────────────────────────────────────────────────────────────────────────────────────────────────

describe("crear una cuenta", () => {
  it("una cuenta nueva con lo que la app pone por defecto, un id nuevo y el HLC de la web", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuentas/guardar", { nombre: "  Interbank   Ahorro ", tipo: "Cuenta de ahorros", divisa: "pen" });
    expect(res.status).toBe(201);
    const body = (await res.json()) as { id: string; creada: boolean };
    expect(body.creada).toBe(true);
    expect(body.id).toMatch(UUID);
    expect(llamadas).toHaveLength(1);
    const { fn, args } = llamadas[0]!;
    expect(fn).toBe("web_upsert_account");
    expect(args.p_sync_id).toBe(body.id);
    expect(String(args.p_row_hlc)).toMatch(HLC);
    expect(plano(args.p_fields)).toEqual({
      name: "Interbank Ahorro",
      type: "Cuenta de ahorros",
      currency_code: "PEN",
      color_hex: "#6366F1",
      icon_name: "building.columns.fill",
      is_archived: false,
      exclude_from_statistics: false,
    });
  });

  it("una tarjeta con su límite (con la escala de la columna), sus días y el aviso", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuentas/guardar", {
      nombre: "Amex",
      tipo: "Tarjeta de crédito",
      divisa: "USD",
      color: "#ff9500",
      icono: "creditcard.fill",
      tarjeta: { corte: 15, pago: 28, aviso: true, dias_antes: 5, limite: 2500.5 },
    });
    expect(res.status).toBe(201);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({
      name: "Amex",
      type: "Tarjeta de crédito",
      currency_code: "USD",
      color_hex: "#FF9500",
      icon_name: "creditcard.fill",
      is_archived: false,
      exclude_from_statistics: false,
      credit_card_statement_day: 15,
      credit_card_payment_day: 28,
      credit_card_payment_reminder: true,
      credit_card_reminder_days_before: 5,
      credit_limit: "2500.5000",
    });
  });

  it("una tarjeta sin días: el día de pago y el aviso de la app (1, apagado, el mismo día)", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/cuentas/guardar", { nombre: "Oh!", tipo: "Tarjeta de crédito", divisa: "PEN" });
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ icon_name: "creditcard", credit_card_payment_day: 1, credit_card_payment_reminder: false, credit_card_reminder_days_before: 0 });
  });

  it("sin nombre, sin moneda o con una que Yala no conoce, con un tipo o un color que no valen: nada llega a la base", async () => {
    await rechazada("/api/cuentas/guardar", { nombre: "   ", divisa: "PEN" }, "nombre");
    await rechazada("/api/cuentas/guardar", { nombre: "X".repeat(121), divisa: "PEN" }, "nombre");
    await rechazada("/api/cuentas/guardar", { nombre: "Caja" }, "divisa");
    await rechazada("/api/cuentas/guardar", { nombre: "Caja", divisa: "XXX" }, "divisa");
    await rechazada("/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN", tipo: "checking" }, "tipo");
    await rechazada("/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN", color: "rojo" }, "color");
    await rechazada("/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN", icono: "<script>" }, "icono");
  });

  it("los días y el límite de una tarjeta se validan, y no van en una cuenta que no es tarjeta", async () => {
    const tarjeta = (t: Record<string, unknown>) => ({ nombre: "T", tipo: "Tarjeta de crédito", divisa: "PEN", tarjeta: t });
    await rechazada("/api/cuentas/guardar", tarjeta({ corte: 31 }), "corte");
    await rechazada("/api/cuentas/guardar", tarjeta({ pago: 0 }), "pago");
    await rechazada("/api/cuentas/guardar", tarjeta({ dias_antes: 2 }), "dias_antes");
    await rechazada("/api/cuentas/guardar", tarjeta({ limite: -10 }), "limite");
    await rechazada("/api/cuentas/guardar", tarjeta({ limite: 0 }), "limite");
    await rechazada("/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN", tarjeta: { pago: 5 } }, "tarjeta");
  });

  it("un nombre que ya tiene otra cuenta, sin mirar mayúsculas: no se crea; el de una cuenta del sistema no cuenta", async () => {
    await rechazada("/api/cuentas/guardar", { nombre: "bcp soles", divisa: "PEN" }, "nombre_repetido");
    const { browser } = await montar();
    expect((await post(browser, "/api/cuentas/guardar", { nombre: "Grupos PEN", divisa: "PEN" })).status).toBe(201);
  });
});

describe("editar una cuenta", () => {
  it("manda solo lo que cambió", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuentas/guardar", { id: SOLES, nombre: "BCP Sueldo", color: "#6366f1", excluida: true });
    expect([res.status, await res.json()]).toEqual([200, { id: SOLES, creada: false }]);
    expect(llamadas[0]!.args.p_sync_id).toBe(SOLES);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ name: "BCP Sueldo", exclude_from_statistics: true });
  });

  it("sin cambios no escribe nada", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuentas/guardar", { id: VISA, nombre: "Visa", tarjeta: { corte: 20, limite: 5000 } });
    expect([res.status, await res.json()]).toEqual([200, { id: VISA, sin_cambios: true }]);
    expect(llamadas).toEqual([]);
  });

  it("los días y el límite de la tarjeta, y quitar el límite", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/cuentas/guardar", { id: VISA, tarjeta: { corte: null, pago: 10, limite: null } });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ credit_card_statement_day: null, credit_card_payment_day: 10, credit_limit: null, credit_card_reminder_days_before: 0 });
  });

  it("la moneda no se cambia, una línea en otra moneda no lleva días ni límite y la cuenta del sistema no se toca", async () => {
    await rechazada("/api/cuentas/guardar", { id: SOLES, divisa: "USD" }, "divisa");
    await rechazada("/api/cuentas/guardar", { id: VISA_USD, tarjeta: { limite: 100 } }, "tarjeta");
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/cuentas/guardar", { id: GRUPOS, nombre: "Mis grupos" });
    expect([res.status, await res.json()]).toEqual([403, { error: "no_permitido" }]);
    expect(llamadas).toEqual([]);
  });

  it("una cuenta que ya no está: 404; un id que no es uuid: 400", async () => {
    const { browser } = await montar();
    expect((await post(browser, "/api/cuentas/guardar", { id: NO_EXISTE, nombre: "X" })).status).toBe(404);
    await rechazada("/api/cuentas/guardar", { id: "no-es-un-id", nombre: "X" }, "id");
  });

  it("lo editable de una cuenta, con los días y el límite de la tarjeta tal cual", async () => {
    const { browser } = await montar();
    const res = await browser.request(`/api/cuentas/editable?id=${VISA}`);
    expect(await res.json()).toEqual({
      cuenta: {
        id: VISA,
        nombre: "Visa",
        tipo: "Tarjeta de crédito",
        divisa: "PEN",
        color: "#6366F1",
        icono: "building.columns.fill",
        excluida: false,
        archivada: false,
        es_linea: false,
        de_sistema: false,
        tarjeta: { corte: 20, pago: 5, aviso: true, dias_antes: 3, limite: 5000 },
        numero: null,
        reglas: [],
        divisas: expect.objectContaining({ linea_de: null, rota: false, puede: true }),
      },
    });
    expect(await (await browser.request(`/api/cuentas/editable?id=${NO_EXISTE}`)).json()).toEqual({ cuenta: null });
    expect((await browser.request("/api/cuentas/editable?id=x")).status).toBe(400);
  });
});

describe("archivar una cuenta", () => {
  it("archiva y saca del archivo por web_archive_account", async () => {
    const { browser, llamadas } = await montar();
    expect(await (await post(browser, "/api/cuentas/archivar", { id: SOLES, archivada: true })).json()).toEqual({ id: SOLES, archivada: true });
    await post(browser, "/api/cuentas/archivar", { id: SOLES, archivada: false });
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id, l.args.p_archived])).toEqual([
      ["web_archive_account", SOLES, true],
      ["web_archive_account", SOLES, false],
    ]);
    expect(String(llamadas[0]!.args.p_row_hlc)).toMatch(HLC);
  });

  it("sin decir si se archiva: 400", async () => {
    await rechazada("/api/cuentas/archivar", { id: SOLES }, "archivada");
    await rechazada("/api/cuentas/archivar", { archivada: true }, "id");
  });

  it("lo que dice la base: la del sistema (403), volviendo a iCloud (409) y la escritura sin encender (409)", async () => {
    for (const [message, status, error] of [
      ["yala_not_allowed", 403, "no_permitido"],
      ["yala_account_reverting", 409, "cuenta_en_reversa"],
    ] as const) {
      const { browser } = await montar({ responder: () => Response.json({ code: "P0001", message }, { status: 400 }) });
      const res = await post(browser, "/api/cuentas/archivar", { id: GRUPOS, archivada: true });
      expect([res.status, await res.json()]).toEqual([status, { error }]);
    }
    const { browser } = await montar({ responder: () => Response.json({ code: "PGRST202" }, { status: 404 }) });
    const res = await post(browser, "/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN" });
    expect([res.status, await res.json()]).toEqual([409, { error: "escritura_apagada" }]);
  });
});

// ─── Categorías ────────────────────────────────────────────────────────────────────────────────────────────────

describe("categorías", () => {
  it("una nueva va al final, visible, del lado que se elige, con su primera subcategoría", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/categorias/guardar", { nombre: "Freelance", ingreso: true, color: "#34c759", icono: "briefcase.fill", subcategoria: { nombre: "Proyectos" } });
    expect(res.status).toBe(201);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_create_category"]);
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ name: "Freelance", is_income: true, is_visible: true, sort_order: 3, color_hex: "#34C759", icon_name: "briefcase.fill" });
  });

  it("ocultar y renombrar mandan solo eso", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/categorias/guardar", { id: CAT_OCIO, nombre: "Diversión", oculta: true, ingreso: false });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ name: "Diversión", is_visible: false });
  });

  it("gasto o ingreso no cambia al editar; el nombre se repite solo del otro lado", async () => {
    await rechazada("/api/categorias/guardar", { id: CAT_OCIO, ingreso: true }, "ingreso");
    await rechazada("/api/categorias/guardar", { nombre: "COMIDA", subcategoria: { nombre: "Menú" } }, "nombre_repetido");
    const { browser } = await montar();
    expect((await post(browser, "/api/categorias/guardar", { nombre: "Comida", ingreso: true, subcategoria: { nombre: "Menú" } })).status).toBe(201);
  });

  it("validaciones: nombre vacío o de más de 80, oculta que no es sí o no", async () => {
    await rechazada("/api/categorias/guardar", { nombre: "" }, "nombre");
    await rechazada("/api/categorias/guardar", { nombre: "x".repeat(81) }, "nombre");
    await rechazada("/api/categorias/guardar", { id: CAT_OCIO, oculta: "sí" }, "oculta");
  });

  it("ordenar escribe el lugar nuevo solo de las que se movieron", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/categorias/guardar", { orden: [CAT_OCIO, CAT_COMIDA, CAT_SUELDO] });
    expect(await res.json()).toEqual({ ordenadas: 2 });
    expect(llamadas.map((l) => [l.args.p_sync_id, plano(l.args.p_fields)])).toEqual([
      [CAT_OCIO, { sort_order: 0 }],
      [CAT_COMIDA, { sort_order: 1 }],
    ]);
  });

  it("un orden con una que no existe, repetidas o vacío: 400", async () => {
    await rechazada("/api/categorias/guardar", { orden: [CAT_OCIO, NO_EXISTE] }, "orden");
    await rechazada("/api/categorias/guardar", { orden: [CAT_OCIO, CAT_OCIO] }, "orden");
    await rechazada("/api/categorias/guardar", { orden: [] }, "orden");
  });
});

// ─── Subcategorías ─────────────────────────────────────────────────────────────────────────────────────────────

describe("subcategorías", () => {
  it("una nueva cuelga de su categoría, al final de sus hermanas y sin clasificar si no se dice", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/subcategorias/guardar", { nombre: "Delivery", categoria: CAT_COMIDA, icono: "takeoutbag.and.cup.and.straw.fill" });
    expect(res.status).toBe(201);
    expect(llamadas[0]!.fn).toBe("web_upsert_subcategory");
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({
      name: "Delivery",
      icon_name: "takeoutbag.and.cup.and.straw.fill",
      category_ref: CAT_COMIDA,
      is_visible: true,
      sort_order: 2,
      nature_raw_value: "sin_clasificacion",
      color_hex: "#F59E0B",
    });
  });

  it("editar la necesidad y ocultarla", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/subcategorias/guardar", { id: SUB_CAFE, necesidad: "prioritaria", oculta: true });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ nature_raw_value: "prioritaria", is_visible: false, color_hex: "#F59E0B" });
  });

  it("sin categoría, con una que no existe o cambiándola al editar: 400; el nombre no se repite entre hermanas", async () => {
    await rechazada("/api/subcategorias/guardar", { nombre: "Delivery" }, "categoria");
    await rechazada("/api/subcategorias/guardar", { nombre: "Delivery", categoria: NO_EXISTE }, "categoria");
    await rechazada("/api/subcategorias/guardar", { id: SUB_CAFE, categoria: CAT_OCIO }, "categoria");
    await rechazada("/api/subcategorias/guardar", { nombre: "café", categoria: CAT_COMIDA }, "nombre_repetido");
    await rechazada("/api/subcategorias/guardar", { id: SUB_CAFE, necesidad: "vital" }, "necesidad");
    const { browser } = await montar();
    expect((await post(browser, "/api/subcategorias/guardar", { nombre: "Café", categoria: CAT_OCIO })).status).toBe(201);
  });

  it("ordenar dentro de su categoría", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/subcategorias/guardar", { categoria: CAT_COMIDA, orden: [SUB_CAFE, SUB_MERCADO] });
    expect(await res.json()).toEqual({ ordenadas: 2 });
    expect(llamadas.map((l) => [l.args.p_sync_id, plano(l.args.p_fields)])).toEqual([
      [SUB_CAFE, { sort_order: 0 }],
      [SUB_MERCADO, { sort_order: 1 }],
    ]);
    // Una de otra categoría no entra en ese orden.
    await rechazada("/api/subcategorias/guardar", { categoria: CAT_COMIDA, orden: [SUB_SUELDO, SUB_MERCADO] }, "orden");
  });
});

// ─── Etiquetas ─────────────────────────────────────────────────────────────────────────────────────────────────

describe("etiquetas", () => {
  it("una nueva, activa y con su fecha de creación", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/etiquetas/guardar", { nombre: "Regalos" });
    expect(res.status).toBe(201);
    expect(llamadas[0]!.fn).toBe("web_upsert_tag");
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ name: "Regalos", is_active: true, color_hex: "#AF52DE", created_at: "2027-01-15T08:00:00.000Z" });
  });

  it("desactivarla y cambiarle el color", async () => {
    const { browser, llamadas } = await montar();
    await post(browser, "/api/etiquetas/guardar", { id: ETIQUETA, activa: false, color: "#FF3B30", nombre: "Viaje" });
    expect(plano(llamadas[0]!.args.p_fields)).toEqual({ color_hex: "#FF3B30", is_active: false });
  });

  it("nombre de más de 60, repetido o que no es texto: 400", async () => {
    await rechazada("/api/etiquetas/guardar", { nombre: "x".repeat(21) }, "nombre");
    await rechazada("/api/etiquetas/guardar", { nombre: "VIAJE" }, "nombre_repetido");
    await rechazada("/api/etiquetas/guardar", { nombre: 7 }, "nombre");
  });
});

describe("mover (el orden de la página)", () => {
  it("cambia con la de al lado y no sale de la lista", () => {
    expect(mover(["a", "b", "c"], 1, -1)).toEqual(["b", "a", "c"]);
    expect(mover(["a", "b", "c"], 1, 1)).toEqual(["a", "c", "b"]);
    expect(mover(["a", "b", "c"], 0, -1)).toEqual(["a", "b", "c"]);
    expect(mover(["a", "b", "c"], 2, 1)).toEqual(["a", "b", "c"]);
  });
});
