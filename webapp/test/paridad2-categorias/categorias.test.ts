/**
 * Eliminar categorías y etiquetas, su orden, su color y las de sistema (YAL-848), con los ejemplos de los tickets. Aquí, lo que
 * el Worker lee y manda a web9_08; lo que hacen las funciones de verdad, en `sql/correr.sh`.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { EliminacionDeCategoria } from "../../src/client/app/api";
import { ETIQUETA_AVISO, ETIQUETA_MAX, letras, recortar } from "../../src/client/app/letras";
import { SIN_ASIGNAR } from "../../src/worker/escrituraEliminarCatalogos";
import { NOMBRES_AJUSTE } from "../../src/worker/subcategoriasDeSistema";
import { NOMBRES_TRANSFERENCIA } from "../../src/worker/escrituraMovimientos";
import { WEB_RPCS_CATEGORIAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import type { Catalogos } from "../../src/worker/lecturas/catalogos";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";

const fuente = (r: string) => readFileSync(new URL(`../../../${r}`, import.meta.url), "utf8");
const SQL = fuente("webapp/supabase/web9_08_paridad_categorias.sql");
const VUELTA = fuente("webapp/supabase/web9_08_paridad_categorias_rollback.sql");
const SWIFT = fuente("Yala/Models/Subcategory.swift");

const c = (n: number) => `cccccccc-0000-4000-8000-${String(n).padStart(12, "0")}`;
const s = (n: number) => `dddddddd-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [COMIDA, OCIO, OTROS, GRUPOS, SUELDO] = [c(1), c(2), c(3), c(4), c(5)];
const [CAFE, REST, CINE, AJUSTE, PARTE, NOMINA, LUZ, ESCONDIDA, VERDE] = [s(1), s(2), s(3), s(4), s(5), s(6), s(7), s(8), s(9)];
const VIAJE = "eeeeeeee-0000-4000-8000-000000000001";
const HUELLA = "0123456789abcdef0123456789abcdef";

const contenido = (o: object = {}) => ({ name: "Comida", is_income: false, protected: false, records: 3, only_move: false, scheduled: 1, favorites: 0, drafts: 0, budgets: 1, budgets_only: 1, huella: HUELLA, ...o });
const apagada = () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });

async function abrir(o: { responder?: (l: Llamada) => Response | undefined; subs?: Record<string, unknown>[] } = {}) {
  return montar({
    ahoraMs: Date.UTC(2027, 11, 29, 17),
    sembrar: (sb: FakeSupabase, ana: TestUser) => {
      const cat = (sync_id: string, name: string, sort_order: number, x: object = {}) => ({ sync_id, name, sort_order, is_income: false, is_visible: true, is_system: false, color_hex: "#FF9500", icon_name: "tag.fill", ...x });
      const sub = (sync_id: string, name: string, category_ref: string, sort_order: number, x: object = {}) => ({ sync_id, name, category_ref, sort_order, is_visible: true, is_system: false, is_default_seed: true, color_hex: "#FF9500", icon_name: null, nature_raw_value: null, ...x });
      sb.seed("categories", ana, [
        cat(COMIDA, "Comida", 0), cat(OCIO, "Ocio", 1), cat(OTROS, "Otros", 2), cat(GRUPOS, "Grupos", 3, { is_system: true }), cat(SUELDO, "Ingresos", 4, { is_income: true }),
      ]);
      sb.seed("subcategories", ana, [
        // Restaurantes va antes que Café: el orden que puso la persona, no el del nombre.
        sub(REST, "Restaurantes", COMIDA, 0), sub(CAFE, "Café", COMIDA, 1), sub(VERDE, "Verdulería", COMIDA, 2, { color_hex: "#34C759" }),
        sub(CINE, "Cine", OCIO, 0), sub(ESCONDIDA, "Escondida", OCIO, 1, { is_visible: false }), sub(AJUSTE, "Balance adjustments", OTROS, 0), sub(LUZ, "Luz", OTROS, 1),
        sub(PARTE, "Tu parte", GRUPOS, 0, { is_system: true }), sub(NOMINA, "Nómina", SUELDO, 0), ...(o.subs ?? []),
      ]);
      sb.seed("tags", ana, [{ sync_id: VIAJE, name: "Viaje", color_hex: "#0EA5E9", icon_name: "airplane", is_active: true }]);
    },
    responder: (l) => o.responder?.(l) ?? (l.fn === "web_category_contents" ? Response.json(contenido()) : undefined),
  });
}
const escrituras = (ls: Llamada[]) => ls.filter((l) => l.fn !== "web_category_contents");

describe("eliminar una categoría o subcategoría (CTA-51)", () => {
  it("con registros, dice cuántos y a dónde pueden ir: visibles, del mismo lado, sin las de sistema y en tu orden", async () => {
    const { browser } = await abrir();
    const d = (await (await post(browser, "/api/categorias/eliminar/ver", { tipo: "categoria", id: OTROS, idioma: "es" })).json()) as EliminacionDeCategoria;
    expect(d).toMatchObject({ registros: 3, pagos: 1, presupuestos: 1, presupuestos_solo: 1, protegida: false, huella: HUELLA });
    expect(d.destinos.map((x) => [x.nombre, x.subcategorias.map((y) => y.nombre)])).toEqual([["Comida", ["Restaurantes", "Café", "Verdulería"]], ["Ocio", ["Cine"]]]);
    // «Sin asignar» es de las subcategorías, como en la app.
    expect(d.sin_asignar).toBe(false);
  });

  it("de una subcategoría, también valen sus hermanas, y «Sin asignar»", async () => {
    const { browser } = await abrir();
    const d = (await (await post(browser, "/api/categorias/eliminar/ver", { tipo: "subcategoria", id: CAFE, idioma: "es" })).json()) as EliminacionDeCategoria;
    expect(d.destinos[0]!.subcategorias.map((y) => y.nombre)).toEqual(["Restaurantes", "Verdulería"]);
    expect(d.destinos.flatMap((x) => x.subcategorias.map((y) => y.nombre))).not.toContain("Balance adjustments");
    expect(d.sin_asignar).toBe(true);
  });

  it("«Sin asignar» no se ofrece a sí misma como destino", async () => {
    const { browser } = await abrir({ subs: [{ sync_id: s(20), name: "Unassigned", category_ref: OTROS, sort_order: 5, is_visible: true, is_system: false, is_default_seed: false }] });
    const ver = async (id: string) => ((await (await post(browser, "/api/categorias/eliminar/ver", { tipo: "subcategoria", id, idioma: "es" })).json()) as EliminacionDeCategoria).sin_asignar;
    expect([await ver(s(20)), await ver(CAFE)]).toEqual([false, true]);
  });

  it("mueve, elimina vacía o borra los registros que se vieron", async () => {
    const { browser, llamadas } = await abrir();
    expect((await post(browser, "/api/categorias/eliminar", { tipo: "categoria", id: COMIDA, modo: "mover", a: CINE })).status).toBe(200);
    expect((await post(browser, "/api/categorias/eliminar", { tipo: "categoria", id: OCIO, modo: "vacia" })).status).toBe(200);
    expect((await post(browser, "/api/categorias/eliminar", { tipo: "subcategoria", id: CAFE, modo: "borrar", huella: HUELLA })).status).toBe(200);
    expect(llamadas.map((l) => [l.fn, l.args.p_kind, l.args.p_id, l.args.p_mode, l.args.p_to, l.args.p_huella])).toEqual([
      ["web_remove_category", "category", COMIDA, "move", CINE, null],
      ["web_remove_category", "category", OCIO, "empty", null, null],
      ["web_remove_category", "subcategory", CAFE, "delete", null, HUELLA],
    ]);
  });

  it("los registros de una categoría entera no se borran, y borrar pide la huella", async () => {
    const { browser, llamadas } = await abrir();
    const campo = async (cuerpo: object) => ((await (await post(browser, "/api/categorias/eliminar", cuerpo)).json()) as { campo: string }).campo;
    expect(await campo({ tipo: "categoria", id: COMIDA, modo: "borrar", huella: HUELLA })).toBe("modo");
    expect(await campo({ tipo: "subcategoria", id: CAFE, modo: "borrar" })).toBe("huella");
    expect(await campo({ tipo: "categoria", id: COMIDA, modo: "mover", a: "sin_asignar" })).toBe("a");
    expect(await campo({ tipo: "categoria", id: COMIDA, modo: "todo" })).toBe("modo");
    expect(await campo({ tipo: "cuenta", id: COMIDA, modo: "vacia" })).toBe("id");
    expect(llamadas).toEqual([]);
  });

  it("«Sin asignar»: la crea en «Otros», y con ella «Otros» si no la hay", async () => {
    const a = await abrir();
    await post(a.browser, "/api/categorias/eliminar", { tipo: "subcategoria", id: CAFE, modo: "mover", a: "sin_asignar", idioma: "es" });
    expect(a.llamadas.map((l) => l.fn)).toEqual(["web_upsert_subcategory", "web_remove_category"]);
    expect(plano(a.llamadas[0]!.args.p_fields)).toMatchObject({ name: "Sin asignar", category_ref: OTROS, sort_order: 2, is_visible: true });
    expect(a.llamadas[1]!.args.p_to).toBe(a.llamadas[0]!.args.p_sync_id);
    const b = await abrir();
    await post(b.browser, "/api/categorias/eliminar", { tipo: "subcategoria", id: NOMINA, modo: "mover", a: "sin_asignar", idioma: "en" });
    expect(b.llamadas.map((l) => l.fn)).toEqual(["web_create_category", "web_remove_category"]);
    expect(plano(b.llamadas[0]!.args.p_fields)).toMatchObject({ name: "Others", is_income: true, color_hex: "#8E8E93" });
    expect(b.llamadas[1]!.args.p_to).toBe(b.llamadas[0]!.args.p_sub_id);
  });

  it("los nombres de «Otros» y «Sin asignar» son los de la app", () => {
    for (const [l, x] of Object.entries(SIN_ASIGNAR)) {
      const textos = fuente(`Yala/Resources/${l}.lproj/Localizable.strings`);
      expect(textos, l).toContain(`"category.others" = "${x.categoria}";`);
      expect(textos, l).toContain(`"subcategory.unassigned" = "${x.subcategoria}";`);
    }
  });

  it("sin web9_08 aplicada: 409 «apagada», y la página no enseña «Eliminar»", async () => {
    const { browser } = await abrir({ responder: apagada });
    for (const [ruta, cuerpo] of [["/api/categorias/eliminar/ver", { tipo: "categoria", id: COMIDA }], ["/api/etiquetas/eliminar/ver", { id: VIAJE }]] as const) {
      const r = await post(browser, ruta, cuerpo);
      expect([r.status, await r.json()]).toEqual([409, { error: "escritura_apagada" }]);
    }
  });
});

describe("el orden (CTA-52)", () => {
  it("Restaurantes antes que Café: la lectura los devuelve en ese orden y editar uno no lo toca", async () => {
    const { browser, llamadas } = await abrir();
    const d = (await (await browser.request("/api/ajustes/catalogos")).json()) as Catalogos;
    expect(d.categorias.find((x) => x.id === COMIDA)!.subcategorias.map((x) => x.nombre)).toEqual(["Restaurantes", "Café", "Verdulería"]);
    await post(browser, "/api/subcategorias/guardar", { id: CAFE, nombre: "Cafetería" });
    expect(llamadas.map((l) => plano(l.args.p_fields))).toEqual([{ name: "Cafetería" }]);
  });
});

describe("una categoría nueva lleva una subcategoría (CTA-54)", () => {
  it("«Mascotas» sin subcategoría no se crea", async () => {
    const { browser, llamadas } = await abrir();
    for (const subcategoria of [undefined, null, {}, { nombre: "  " }]) {
      const r = await post(browser, "/api/categorias/guardar", { nombre: "Mascotas", subcategoria });
      expect([r.status, await r.json()]).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
    }
    expect(llamadas).toEqual([]);
  });

  it("con «Veterinario», las dos en una sola escritura, y la segunda con el color de la primera", async () => {
    const { browser, llamadas } = await abrir();
    expect((await post(browser, "/api/categorias/guardar", { nombre: "Mascotas", color: "#34C759", icono: "pawprint.fill", subcategoria: { nombre: " Veterinario " } })).status).toBe(201);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_create_category"]);
    const a = llamadas[0]!.args;
    expect(plano(a.p_fields)).toMatchObject({ name: "Mascotas", sort_order: 5 });
    expect(plano(a.p_sub_fields)).toEqual({ name: "Veterinario", category_ref: a.p_id, color_hex: "#34C759", icon_name: "pawprint.fill", nature_raw_value: "sin_clasificacion", is_visible: true, sort_order: 0 });
  });

  it("sin web9_08 aplicada, una detrás de otra", async () => {
    const { browser, llamadas } = await abrir({ responder: (l) => (l.fn === "web_create_category" ? apagada() : undefined) });
    expect((await post(browser, "/api/categorias/guardar", { nombre: "Mascotas", subcategoria: { nombre: "Veterinario" } })).status).toBe(201);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_create_category", "web_upsert_category", "web_upsert_subcategory"]);
    expect(plano(llamadas[2]!.args.p_fields).category_ref).toBe(llamadas[1]!.args.p_sync_id);
  });
});

describe("las de sistema (CTA-55)", () => {
  it("«Grupos» sale marcada, y no se renombra, ni se oculta, ni se ordena, ni se le cuelga nada", async () => {
    const { browser, llamadas } = await abrir();
    const d = (await (await browser.request("/api/ajustes/catalogos")).json()) as Catalogos;
    expect(d.categorias.filter((x) => x.de_sistema).map((x) => x.nombre)).toEqual(["Grupos"]);
    for (const [ruta, cuerpo] of [
      ["/api/categorias/guardar", { id: GRUPOS, nombre: "Mis grupos" }],
      ["/api/categorias/guardar", { id: GRUPOS, oculta: true }],
      ["/api/subcategorias/guardar", { id: PARTE, nombre: "Mi parte" }],
      ["/api/subcategorias/guardar", { nombre: "Otra", categoria: GRUPOS }],
      // La de los ajustes de saldo se reconoce por su nombre.
      ["/api/subcategorias/guardar", { id: AJUSTE, nombre: "Ajustes" }],
    ] as const) {
      const r = await post(browser, ruta, cuerpo);
      expect([r.status, ((await r.json()) as { error: string }).error]).toEqual([403, "no_permitido"]);
    }
    expect((await post(browser, "/api/categorias/guardar", { orden: [GRUPOS, COMIDA] })).status).toBe(400);
    expect(llamadas).toEqual([]);
  });
});

describe("el color (CTA-56)", () => {
  it("Comida pasa de naranja a verde: Restaurantes y Café también, y la que ya era verde no se escribe", async () => {
    const { browser, llamadas } = await abrir();
    expect((await post(browser, "/api/categorias/guardar", { id: COMIDA, color: "#34c759" })).status).toBe(200);
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id, plano(l.args.p_fields)])).toEqual([
      ["web_upsert_subcategory", REST, { color_hex: "#34C759" }],
      ["web_upsert_subcategory", CAFE, { color_hex: "#34C759" }],
      ["web_upsert_category", COMIDA, { color_hex: "#34C759" }],
    ]);
  });

  it("si una subcategoría falla, la categoría no cambia: guardar otra vez lo termina", async () => {
    const { browser, llamadas } = await abrir({ responder: (l) => (l.args.p_sync_id === CAFE ? Response.json({}, { status: 503 }) : undefined) });
    expect((await post(browser, "/api/categorias/guardar", { id: COMIDA, color: "#34c759" })).status).toBeGreaterThanOrEqual(500);
    expect(escrituras(llamadas).map((l) => l.fn)).not.toContain("web_upsert_category");
  });
});

describe("etiquetas (CTA-63 y CTA-65)", () => {
  it("dice cuántos registros la llevan y la elimina", async () => {
    const { browser, llamadas } = await abrir({ responder: (l) => (l.fn === "web_tag_contents" ? Response.json({ id: VIAJE, records: 2 }) : undefined) });
    expect(await (await post(browser, "/api/etiquetas/eliminar/ver", { id: VIAJE })).json()).toEqual({ registros: 2 });
    expect((await post(browser, "/api/etiquetas/eliminar", { id: VIAJE })).status).toBe(200);
    expect(llamadas[1]).toMatchObject({ fn: "web_remove_tag", args: { p_id: VIAJE } });
  });

  it("«Vacaciones familiares en Cusco 2026» no se crea; veinte letras sí, contadas como en la app", async () => {
    const { browser, llamadas } = await abrir();
    const crear = async (nombre: string) => (await post(browser, "/api/etiquetas/guardar", { nombre })).status;
    expect(await crear("Vacaciones familiares en Cusco 2026")).toBe(400);
    expect(await crear("Vacaciones en Cuscoo")).toBe(201);
    expect(await crear("🇵🇪👨‍👩‍👧 Viaje a Cuscooooo")).toBe(201);
    expect(llamadas).toHaveLength(2);
    expect(letras("👨‍👩‍👧")).toBe(1);
    expect(recortar("Vacaciones familiares en Cusco 2026", ETIQUETA_MAX)).toBe("Vacaciones familiare");
  });

  it("el máximo y el aviso son los de `TagNameLimit`", () => {
    const limite = fuente("Yala/App/Logic/CuentasCategoriasLote09Logic.swift");
    expect(limite).toContain(`static let maxLength = ${ETIQUETA_MAX}\n`);
    expect(limite).toContain(`static let showCountFrom = ${ETIQUETA_AVISO}\n`);
  });
});

describe("web9_08 por fuera", () => {
  const conjunto = (nombre: string) => {
    const cuerpo = new RegExp(`static let ${nombre}: Set<String> = \\[([^\\]]*)\\]`).exec(SWIFT)![1]!;
    return [...cuerpo.matchAll(/"([^"]+)"/g)].map((x) => x[1]!);
  };
  it("reconoce las de sistema con los nombres de la app, en la base y en el Worker", () => {
    const enSql = [.../create or replace function public\.web_category_system_sub[\s\S]*?\$\$;/.exec(SQL)![0].matchAll(/'([^']+)'/g)].map((x) => x[1]!);
    const ajuste = conjunto("balanceAdjustmentNames");
    const transferencia = [...conjunto("transferNames"), ...conjunto("seededTransferNames")];
    expect(new Set(enSql)).toEqual(new Set([...ajuste, ...transferencia]));
    expect(NOMBRES_AJUSTE).toEqual(new Set(ajuste));
    expect(NOMBRES_TRANSFERENCIA).toEqual(new Set(transferencia));
  });

  it("la salida cerrada conoce las cinco funciones, y la marcha atrás las borra", () => {
    for (const fn of WEB_RPCS_CATEGORIAS) {
      expect(WEB_RPCS_TODAS).toContain(fn);
      expect(SQL).toContain(`create or replace function public.${fn}(`);
      expect(VUELTA).toContain(`drop function if exists public.${fn}(`);
    }
  });

  it("la marcha atrás deja las tres de web6_01 tal como estaban", () => {
    const web6 = fuente("webapp/supabase/web6_01_escritura_personal.sql");
    for (const fn of ["web_upsert_category", "web_upsert_subcategory", "web_upsert_tag"]) {
      const re = new RegExp(`create or replace function public\\.${fn}\\([\\s\\S]*?\\n\\$\\$;`);
      expect(re.exec(VUELTA)![0]).toBe(re.exec(web6)![0]);
    }
  });
});
