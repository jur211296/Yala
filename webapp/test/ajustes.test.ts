/**
 * Lote 17 de la auditoría del 16-dic-2026: Ajustes con Yala Pro, Categorías y Etiquetas en lectura, y la ayuda.
 *
 * 1. `/api/ajustes/plan` lee `account_entitlements` de la D1: Pro mientras no venza; una suscripción vencida sale como
 *    gratis, y la compra (`original_transaction_id`) nunca sale del Worker.
 * 2. `/api/ajustes/catalogos`: categorías y subcategorías con las ocultas, etiquetas con su color y las inactivas; si la
 *    nube no deja leer el color de las etiquetas, llegan con el nombre. (Sin la tabla de etiquetas no hay catálogos: el
 *    núcleo las lee también para las categorías, en `loadLookup`.)
 * 3. Los enlaces de ayuda en los 16 idiomas apuntan a páginas que existen (medidas con curl: ver el PR) y el texto del
 *    plan dice hasta cuándo.
 */
import { afterEach, beforeAll, describe, expect, it } from "vitest";
import { LANGS, loadTexts } from "../src/client/i18n";
import { leerPlan, PLAN_GRATIS, tipoDePlan } from "../src/worker/lecturas/plan";
import type { Catalogos } from "../src/worker/lecturas/catalogos";
import { world, type World } from "./fakes";

const DIA = 86_400_000;
const CAT = "33333333-3333-4333-8333-333333333333";
const CAT_OCULTA = "66666666-6666-4666-8666-666666666666";
const SUB = "44444444-4444-4444-8444-444444444444";
const SUB_OCULTA = "55555555-5555-4555-8555-555555555555";
const TAG = "77777777-7777-4777-8777-777777777777";
const TAG_INACTIVA = "88888888-8888-4888-8888-888888888888";

describe("el plan, de la fila de la D1", () => {
  const ahora = 1_800_000_000_000;

  it("Pro hasta que vence; vencida o sin fecha, gratis", () => {
    expect(leerPlan({ entitlement_product: "com.yala.pro.yearly", entitlement_expires_at: ahora + 30 * DIA }, ahora)).toEqual({
      pro: true,
      tipo: "anual",
      hasta: ahora + 30 * DIA,
    });
    expect(leerPlan({ entitlement_product: "com.yala.pro.monthly", entitlement_expires_at: ahora - 1 }, ahora)).toEqual(PLAN_GRATIS);
    expect(leerPlan({ entitlement_product: "com.yala.pro.monthly", entitlement_expires_at: ahora }, ahora)).toEqual(PLAN_GRATIS);
    expect(leerPlan({ entitlement_product: null, entitlement_expires_at: null }, ahora)).toEqual(PLAN_GRATIS);
    expect(leerPlan(null, ahora)).toEqual(PLAN_GRATIS);
  });

  it("mensual o anual por el producto de la App Store", () => {
    expect(tipoDePlan("com.yala.pro.monthly")).toBe("mensual");
    expect(tipoDePlan("com.yala.pro.yearly")).toBe("anual");
    expect(tipoDePlan("otro")).toBeNull();
    expect(tipoDePlan(null)).toBeNull();
  });
});

describe("/api/ajustes/plan", () => {
  const entrar = async (fila?: (w: World, id: string) => void, kind: "complete" | "groups_only" = "complete") => {
    const w = await world();
    const u = w.supabase.addUser({ email: "ana@yala.test", kind });
    fila?.(w, u.id);
    await w.socialLogin(u);
    const r = await w.browser.request("/api/ajustes/plan");
    return { status: r.status, texto: await r.text() };
  };

  it("con la suscripción viva: Pro, el tipo y hasta cuándo, sin nada de la compra", async () => {
    let vence = 0;
    const r = await entrar((w, id) => {
      vence = w.clock.now * 1000 + 40 * DIA;
      w.d1.derecho(id, "com.yala.pro.yearly", vence, "2000000999888777");
    });
    expect(r.status).toBe(200);
    expect(JSON.parse(r.texto)).toEqual({ pro: true, tipo: "anual", hasta: vence });
    expect(r.texto).not.toContain("2000000999888777");
    expect(r.texto).not.toMatch(/original_transaction|bound_via|product/);
  });

  it("con la suscripción vencida: gratis", async () => {
    const r = await entrar((w, id) => w.d1.derecho(id, "com.yala.pro.monthly", w.clock.now * 1000 - DIA));
    expect(JSON.parse(r.texto)).toEqual(PLAN_GRATIS);
    expect(r.texto).not.toContain("2000000123456789");
  });

  it("sin fila: gratis", async () => {
    expect(JSON.parse((await entrar()).texto)).toEqual(PLAN_GRATIS);
  });

  it("también para una cuenta «solo Grupos»", async () => {
    const r = await entrar((w, id) => w.d1.derecho(id, "com.yala.pro.monthly", w.clock.now * 1000 + DIA), "groups_only");
    expect(r.status).toBe(200);
    expect(JSON.parse(r.texto)).toMatchObject({ pro: true, tipo: "mensual" });
  });

  it("solo con la sesión abierta", async () => {
    const w = await world();
    expect((await w.browser.request("/api/ajustes/plan")).status).toBe(401);
  });
});

describe("/api/ajustes/catalogos", () => {
  const entrar = async (antes?: (w: World) => void) => {
    const w = await world();
    const u = w.supabase.addUser({ email: "ana@yala.test" });
    w.supabase.seed("categories", u, [
      { sync_id: CAT, name: "Comida", is_income: false, is_visible: true, sort_order: 1, icon_name: "fork.knife", color_hex: "#F59E0B" },
      { sync_id: CAT_OCULTA, name: "Mascotas", is_income: false, is_visible: false, sort_order: 2, icon_name: "pawprint.fill", color_hex: null },
    ]);
    w.supabase.seed("subcategories", u, [
      { sync_id: SUB, name: "Café", category_ref: CAT, nature_raw_value: "opcional", is_visible: true, sort_order: 1, is_system: false, is_default_seed: false },
      { sync_id: SUB_OCULTA, name: "Mercado", category_ref: CAT, nature_raw_value: "esencial", is_visible: false, sort_order: 2, is_system: false, is_default_seed: false },
    ]);
    w.supabase.seed("tags", u, [
      { sync_id: TAG_INACTIVA, name: "Viaje 2024", color_hex: "#0EA5E9", icon_name: null, is_active: false },
      { sync_id: TAG, name: "Trabajo", color_hex: "#22C55E", icon_name: "briefcase.fill", is_active: true },
    ]);
    antes?.(w);
    await w.socialLogin(u);
    const r = await w.browser.request("/api/ajustes/catalogos");
    return { status: r.status, cuerpo: (await r.json()) as Catalogos };
  };

  it("categorías con sus subcategorías, las ocultas incluidas, y etiquetas con color y activas", async () => {
    const { status, cuerpo } = await entrar();
    expect(status).toBe(200);
    expect(cuerpo.categorias.map((c) => [c.nombre, c.oculta, c.color, c.subcategorias.map((s) => [s.nombre, s.oculta])])).toEqual([
      ["Comida", false, "#F59E0B", [["Café", false], ["Mercado", true]]],
      ["Mascotas", true, null, []],
    ]);
    expect(cuerpo.etiquetas).toEqual([
      { id: TAG, nombre: "Trabajo", color: "#22C55E", icono: "briefcase.fill", activa: true },
      { id: TAG_INACTIVA, nombre: "Viaje 2024", color: "#0EA5E9", icono: null, activa: false },
    ]);
  });

  it("sin permiso para el color de las etiquetas: llegan igual, con el nombre", async () => {
    // El PostgREST falso no recorta el `select`: aquí se prueba que la segunda petición sale, no qué columnas trae.
    const { status, cuerpo } = await entrar((w) => w.supabase.deniedColumns.set("tags", new Set(["color_hex"])));
    expect(status).toBe(200);
    expect(cuerpo.etiquetas?.map((e) => e.nombre)).toEqual(["Trabajo", "Viaje 2024"]);
    expect(cuerpo.categorias).toHaveLength(2);
  });

  it("una cuenta «solo Grupos» no tiene catálogos: 409", async () => {
    const w = await world();
    const u = w.supabase.addUser({ email: "g@yala.test", kind: "groups_only" });
    await w.socialLogin(u);
    expect((await w.browser.request("/api/ajustes/catalogos")).status).toBe(409);
  });
});

// ─── La página ─────────────────────────────────────────────────────────────────────────────────────────────────

const g = globalThis as { localStorage?: unknown };

async function idioma(code: string) {
  const m = new Map<string, string>([["yala-web-idioma", code]]);
  g.localStorage = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
  await loadTexts();
}

afterEach(() => {
  delete g.localStorage;
});

describe("los enlaces de ayuda y la línea del plan", () => {
  let ajustes: typeof import("../src/client/i18n/areas/ajustes");
  beforeAll(async () => {
    await idioma("es");
    ajustes = await import("../src/client/i18n/areas/ajustes");
  });

  /** Las páginas que responden 200 en yala-app.pe, medidas con curl el 17-dic-2026 (el PR trae la tabla). */
  const VIVAS = new Set([
    "https://yala-app.pe/support/#dudas",
    "https://yala-app.pe/en/support/#dudas",
    ...["", "en/", "de/", "fr/", "it/", "pt/", "pt-pt/", "nl/", "pl/", "ja/", "zh-Hans/"].flatMap((p) => [`https://yala-app.pe/${p}privacy`, `https://yala-app.pe/${p}terms`]),
    "https://apps.apple.com/app/id6758253109",
  ]);

  it("cada idioma, a una página que existe en su idioma o en inglés", () => {
    for (const { code } of LANGS) {
      const e = ajustes.enlacesDeAyuda(code);
      for (const url of [e.faq, e.novedades, e.privacidad, e.terminos]) expect(VIVAS.has(url), `${code}: ${url}`).toBe(true);
      expect(e.contacto).toBe("mailto:admin@yala-app.pe");
    }
  });

  it("el español en la raíz; el portugués de Portugal y el chino con su página", () => {
    for (const code of ["es", "es-419", "es-AR", "es-ES"] as const) {
      expect(ajustes.enlacesDeAyuda(code)).toMatchObject({ faq: "https://yala-app.pe/support/#dudas", privacidad: "https://yala-app.pe/privacy" });
    }
    expect(ajustes.enlacesDeAyuda("pt-PT").terminos).toBe("https://yala-app.pe/pt-pt/terms");
    expect(ajustes.enlacesDeAyuda("pt-BR").terminos).toBe("https://yala-app.pe/pt/terms");
    expect(ajustes.enlacesDeAyuda("zh-Hans").privacidad).toBe("https://yala-app.pe/zh-Hans/privacy");
    expect(ajustes.enlacesDeAyuda("en-GB").faq).toBe("https://yala-app.pe/en/support/#dudas");
  });

  it("la línea del plan: tipo y hasta cuándo, o «Gratis»", () => {
    const hasta = Date.UTC(2027, 0, 3, 12);
    expect(ajustes.lineaDelPlan({ pro: true, tipo: "anual", hasta })).toMatch(/^Anual · hasta el 3 .*ene.* 2027$/);
    expect(ajustes.lineaDelPlan({ pro: true, tipo: "mensual", hasta })).toMatch(/^Mensual · hasta el /);
    expect(ajustes.lineaDelPlan(PLAN_GRATIS)).toBe("Gratis");
  });
});
