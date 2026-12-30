/** Categorías y etiquetas: íconos, colores, orden y nombres (YAL-871), con los ejemplos de los tickets. La función de web9_25, en `sql/correr.sh`. */
import { readFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import { GRUPOS_DE_ICONOS, SIMBOLOS, vaRelleno } from "../../src/client/app/simbolos";
import { TEXTOS } from "../../src/client/i18n/areas/ajustes";
import { WEB_RPCS_ORDEN_DE_ETIQUETAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import type { Catalogos } from "../../src/worker/lecturas/catalogos";
import { montar, post } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { nubeDeCatalogos } from "./nube";

const fuente = (r: string) => readFileSync(new URL(`../../../${r}`, import.meta.url), "utf8");
const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [COMIDA, OCIO, REPE1, REPE2, SUELDO] = [1, 2, 3, 4, 5].map((n) => id("c", n)) as [string, string, string, string, string];
const [CAFE, CINE, DOBLE1, DOBLE2] = [1, 2, 3, 4].map((n) => id("d", n)) as [string, string, string, string];
const [VIAJE, TRABAJO, FAMILIA, VIEJA] = [1, 2, 3, 4].map((n) => id("e", n)) as [string, string, string, string];

async function abrir(o: { orden?: string; sin9_25?: boolean } = {}) {
  let responde: ReturnType<typeof nubeDeCatalogos> | null = null;
  const m = await montar({
    ahoraMs: Date.UTC(2027, 0, 15, 17),
    sembrar: (sb, ana) => {
      responde = nubeDeCatalogos(sb, ana, o.sin9_25);
      const cat = (sync_id: string, name: string, over: object = {}) => ({ sync_id, name, sort_order: 0, is_income: false, is_visible: true, is_system: false, color_hex: "#F59E0B", icon_name: "tag.fill", ...over });
      const sub = (sync_id: string, name: string, category_ref: string) => ({ sync_id, name, category_ref, sort_order: 0, is_visible: true, is_system: false, is_default_seed: false, color_hex: "#F59E0B", icon_name: null, nature_raw_value: "esencial" });
      sb.seed("categories", ana, [cat(COMIDA, "Comida"), cat(OCIO, "Ocio"), cat(REPE1, "Casa"), cat(REPE2, "casa "), cat(SUELDO, "Ingresos", { is_income: true })]);
      sb.seed("subcategories", ana, [sub(CAFE, "Café", COMIDA), sub(CINE, "Cine", OCIO), sub(DOBLE1, "Varios", OCIO), sub(DOBLE2, "varios", OCIO)]);
      const tag = (sync_id: string, name: string, color_hex: string, is_active = true) => ({ sync_id, name, color_hex, icon_name: "tag.fill", is_active });
      sb.seed("tags", ana, [tag(FAMILIA, "Familia", "#0A84FF"), tag(TRABAJO, "Trabajo", "#30D158"), tag(VIAJE, "Viaje", "#FF9F0A"), tag(VIEJA, "Antigua", "#FF375F", false)]);
      if (o.orden) sb.seed("user_preferences", ana, [{ key: "tagsSortOrderNames", value: o.orden }]);
    },
    responder: (l) => responde!(l),
  });
  const tablas = (m.supabase as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables;
  const etiquetas = async () => ((await (await m.browser.request("/api/ajustes/catalogos")).json()) as Catalogos).etiquetas!;
  return {
    ...m, etiquetas,
    nombres: async () => (await etiquetas()).filter((e) => e.activa).map((e) => e.nombre),
    fila: (t: string, x: string) => tablas.get(t)!.find((f) => f.sync_id === x)!,
    pref: () => tablas.get("user_preferences")?.find((p) => p.key === "tagsSortOrderNames")?.value,
    pedir: async (ruta: string, body: object) => {
      const r = await post(m.browser, ruta, body);
      return [r.status, (await r.json()) as Record<string, unknown>] as const;
    },
  };
}

describe("los íconos de la app (CTA-57)", () => {
  it("son los de `IconColorPickerSheet`, por grupos y en su orden: 187 en 22", () => {
    const swift = fuente("Yala/App/Views/Shared/IconColorPickerSheet.swift");
    const trozo = swift.slice(swift.indexOf("private let iconCategories"), swift.indexOf("private let colorColumns"));
    const app = [...trozo.matchAll(/L10n\.IconPicker\.(\w+),\s*icons: \[([^\]]+)\]/g)].map((g) => ({ grupo: g[1] === "need" ? "nature" : g[1], iconos: [...g[2]!.matchAll(/"([^"]+)"/g)].map((i) => i[1]) }));
    expect(GRUPOS_DE_ICONOS).toEqual(app);
    expect([app.length, app.flatMap((g) => g.iconos).length]).toEqual([22, 187]);
    for (const s of app.flatMap((g) => g.iconos)) expect(Object.hasOwn(SIMBOLOS, s!), s).toBe(true);
  });
  it("el relleno y su gemelo sin rellenar se distinguen", () => {
    expect([vaRelleno("cart.fill"), vaRelleno("cart"), vaRelleno("fork.knife"), vaRelleno("pill.fill")]).toEqual([true, false, false, false]);
  });
  it("cada grupo tiene su título de la app en los 16 idiomas, y el de hojas y árboles es «Naturaleza»", () => {
    for (const [l, t] of Object.entries(TEXTOS)) {
      const app = fuente(`Yala/Resources/${l}.lproj/Localizable.strings`);
      const de = (k: string) => new RegExp(`^"${k.replace(/\./g, "\\.")}" = "((?:[^"\\\\]|\\\\.)*)";`, "m").exec(app)![1]!.replace(/\\(["'])/g, "$1");
      for (const { grupo } of GRUPOS_DE_ICONOS) expect(t.edicion.gruposDeIconos[grupo], `${l} ${grupo}`).toBe(de(`iconPicker.${grupo === "nature" ? "need" : grupo}`));
      expect([t.edicion.usar, t.edicion.usarNota, t.edicion.necesidadPara, t.edicion.necesidadDe.opcional, t.edicion.errores.nombre_repetido], l).toEqual(["category.useWhenRecording", "category.useWhenRecording.footer", "need.explainer", "need.optional.desc", "category.nameTaken"].map(de));
    }
    expect(TEXTOS.es.edicion.gruposDeIconos.nature).toBe("Naturaleza");
  });
});

describe("un nombre repetido (CTA-58)", () => {
  it("no se guarda, ni al crear ni al renombrar", async () => {
    const m = await abrir();
    const repetido = [400, { error: "entrada", campo: "nombre_repetido" }];
    expect(await m.pedir("/api/categorias/guardar", { nombre: " comida", ingreso: false, subcategoria: { nombre: "Pan" } })).toEqual(repetido);
    expect(await m.pedir("/api/categorias/guardar", { id: OCIO, nombre: "Comida" })).toEqual(repetido);
    expect(await m.pedir("/api/subcategorias/guardar", { categoria: COMIDA, nombre: "CAFÉ" })).toEqual(repetido);
    // Del otro lado, o en otra categoría, sí.
    expect((await m.pedir("/api/categorias/guardar", { nombre: "Comida", ingreso: true, subcategoria: { nombre: "Venta" } }))[0]).toBe(201);
    expect((await m.pedir("/api/subcategorias/guardar", { categoria: OCIO, nombre: "Café" }))[0]).toBe(201);
  });
  it("dos que ya eran iguales se siguen editando mientras no se toque el nombre", async () => {
    const m = await abrir();
    expect((await m.pedir("/api/categorias/guardar", { id: REPE2, icono: "house.fill" }))[0]).toBe(200);
    expect(m.fila("categories", REPE2).icon_name).toBe("house.fill");
    expect((await m.pedir("/api/subcategorias/guardar", { id: DOBLE2, necesidad: "opcional" }))[0]).toBe(200);
    expect(m.fila("subcategories", DOBLE2).nature_raw_value).toBe("opcional");
  });
});

describe("el orden de tus etiquetas (CTA-64)", () => {
  it("el de la app llega a la web; las que no están en él, detrás y por nombre", async () => {
    expect(await (await abrir({ orden: "Viaje|Familia|Trabajo" })).nombres()).toEqual(["Viaje", "Familia", "Trabajo"]);
    expect(await (await abrir({ orden: "Viaje|Borrada" })).nombres()).toEqual(["Viaje", "Familia", "Trabajo"]);
    expect(await (await abrir()).nombres()).toEqual(["Familia", "Trabajo", "Viaje"]);
  });
  it("ordenar en la web guarda los nombres como la app; una que nació mientras tanto va al final", async () => {
    const m = await abrir({ orden: "Familia|Trabajo|Viaje" });
    expect(await m.pedir("/api/etiquetas/guardar", { orden: [VIAJE, FAMILIA] })).toEqual([200, { ordenadas: 2 }]);
    expect(m.pref()).toBe("Viaje|Familia|Trabajo");
    expect(await m.nombres()).toEqual(["Viaje", "Familia", "Trabajo"]);
    expect(m.llamadas.map((l) => l.fn)).toEqual([...WEB_RPCS_ORDEN_DE_ETIQUETAS]);
    expect(WEB_RPCS_TODAS).toContain("web_set_tags_order");
  });
  it("una inactiva, una ajena, una repetida o una lista vacía no se ordenan", async () => {
    const m = await abrir();
    for (const orden of [[VIEJA, VIAJE], [id("e", 9)], [VIAJE, VIAJE], [], "x"]) expect((await m.pedir("/api/etiquetas/guardar", { orden }))[0]).toBe(400);
    expect(m.llamadas).toEqual([]);
  });
  it("sin web9_25 aplicada se lee igual y, al ordenar, dice que aún no se puede", async () => {
    const m = await abrir({ orden: "Viaje|Familia|Trabajo", sin9_25: true });
    expect(await m.pedir("/api/etiquetas/guardar", { orden: [FAMILIA, VIAJE, TRABAJO] })).toEqual([409, { error: "escritura_apagada" }]);
    expect(await m.nombres()).toEqual(["Viaje", "Familia", "Trabajo"]);
  });
});

describe("el color de una etiqueta nueva (CTA-66)", () => {
  let f: { COLORES_ETIQUETA: readonly string[]; siguienteColorDeEtiqueta: (c: readonly (string | null)[]) => string };
  beforeAll(async () => {
    f = await import(/* @vite-ignore */ new URL("../../src/client/app/formulario.tsx", import.meta.url).href);
  });
  it("tres seguidas sin tocar el color: los tres primeros de la app", () => {
    const puestos: string[] = [];
    for (let i = 0; i < 3; i += 1) puestos.push(f.siguienteColorDeEtiqueta(puestos));
    expect(puestos).toEqual(["#FF9F0A", "#30D158", "#0A84FF"]);
  });
  it("se salta los que ya usas, también en minúsculas; con todos en uso, el primero", () => {
    expect(f.siguienteColorDeEtiqueta(["#ff9f0a", null, "#0A84FF"])).toBe("#30D158");
    expect(f.siguienteColorDeEtiqueta(f.COLORES_ETIQUETA)).toBe("#FF9F0A");
  });
  it("la paleta es la de `Tag.defaultColors`", () => {
    const swift = /defaultColors: \[String\] = \[([\s\S]+?)\n    \]/.exec(fuente("Yala/Models/Tag.swift"))![1]!;
    expect(swift.match(/#[0-9A-F]{6}/g)).toEqual([...f.COLORES_ETIQUETA]);
  });
});
