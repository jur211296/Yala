/**
 * Metas: fechas y textos (YAL-871), con los ejemplos de los tickets y sobre una nube que guarda de verdad. Hoy es el 15 de enero de 2027
 * en Lima.
 */
import { readFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import { TEXTOS } from "../../src/client/i18n/areas/metas";
import type { MetaLeida } from "../../src/worker/lecturas/metas";
import { abrir, AHORROS, BCP, lima, META, meta as filaDeMeta, WISE, type Nube } from "../paridad2-pagos-metas/nube";

// `meta` se importa con otro nombre: Vite lo confunde con el de `import.meta`.
const APP = new URL("../../src/client/app/", import.meta.url);
const fuente = (r: string) => readFileSync(new URL(`../../${r}`, import.meta.url), "utf8");
interface Pantalla {
  faltaAlMes: (o: { objetivo: number; mensual: number; fecha: string; lleva: number; hoy: string }) => number | null;
  arranque: (inicial: Record<string, number>, disponible: { id: string; divisa: string; disponible: number; en_usd: number | null }[], divisa: string | null) => number;
  fechaVale: (fecha: string, hoy: string, antes?: string) => boolean;
  enUnAno: (d: string) => string;
}
let x: Pantalla;
beforeAll(async () => {
  x = (await import(/* @vite-ignore */ new URL("Metas.tsx", APP).href)) as Pantalla;
});
const HOY = "2027-01-15";
const nueva = { nombre: "Auto", objetivo: 20000, mensual: 300, cuentas: [BCP], fecha: null as string | null };
const leer = async (n: Nube, id: string) => ((await n.leer("/api/metas")).metas as MetaLeida[]).find((m) => m.id === id)!;

describe("la fecha va de hoy en adelante (PRE-48)", () => {
  it("una meta para el 1 de enero de 2020 no se guarda, ni nueva ni al editar", async () => {
    const n = await abrir();
    const antes = n.tabla("savings_goals").length;
    expect(await n.pedir("/api/metas/guardar", { ...nueva, fecha: "2020-01-01" })).toEqual([400, { error: "entrada", campo: "fecha" }]);
    expect(await n.pedir("/api/metas/guardar", { ...nueva, fecha: "2027-01-14" })).toEqual([400, { error: "entrada", campo: "fecha" }]);
    expect(await n.pedir("/api/metas/guardar", { id: META.viaje, fecha: "2020-01-01" })).toEqual([400, { error: "entrada", campo: "fecha" }]);
    expect(n.tabla("savings_goals").length).toBe(antes);
    expect(n.fila("savings_goals", META.viaje).target_date).toBeNull();
  });
  it("hoy vale", async () => {
    const n = await abrir();
    const [estado, r] = await n.pedir("/api/metas/guardar", { ...nueva, fecha: HOY });
    expect(estado).toBe(201);
    expect(n.fila("savings_goals", r.id).target_date).toBe(lima(HOY));
  });
  it("una que ya tenía la fecha pasada se sigue editando, y quitarle la fecha también vale", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => sb.seed("savings_goals", ana, [filaDeMeta(META.auto, "Auto", 9000, { sort_order: 1, target_date: lima("2026-12-01") })]) });
    expect((await n.pedir("/api/metas/guardar", { id: META.auto, nombre: "Carro", fecha: "2026-12-01" }))[0]).toBe(200);
    expect(n.fila("savings_goals", META.auto)).toMatchObject({ name: "Carro", target_date: lima("2026-12-01") });
    expect((await n.pedir("/api/metas/guardar", { id: META.auto, fecha: "2026-12-02" }))[0]).toBe(400);
    expect((await n.pedir("/api/metas/guardar", { id: META.auto, fecha: null }))[0]).toBe(200);
    expect(n.fila("savings_goals", META.auto).target_date).toBeNull();
  });
  it("el formulario dice lo mismo, y al activar la fecha propone dentro de un año", () => {
    expect([x.fechaVale(HOY, HOY), x.fechaVale("2020-01-01", HOY), x.fechaVale("", HOY), x.fechaVale("2026-12-01", HOY, "2026-12-01")]).toEqual([true, false, false, true]);
    expect([x.enUnAno(HOY), x.enUnAno("2028-02-29")]).toEqual(["2028-01-15", "2029-02-28"]);
  });
});

describe("si lo mensual alcanza (PRE-44)", () => {
  const o = { objetivo: 9000, mensual: 300, fecha: "2027-09-15", lleva: 1800, hoy: HOY };
  it("S/ 7,200 en ocho meses son S/ 900 al mes: con 300 no alcanza y con 900 sí", () => {
    expect(x.faltaAlMes(o)).toBe(900);
    expect([x.faltaAlMes({ ...o, mensual: 899.99 }), x.faltaAlMes({ ...o, mensual: 900 })]).toEqual([900, null]);
  });
  it("sin fecha, sin objetivo o ya cumplida, no dice nada; este mismo mes falta todo", () => {
    expect([x.faltaAlMes({ ...o, fecha: "" }), x.faltaAlMes({ ...o, objetivo: 0 }), x.faltaAlMes({ ...o, lleva: 9000 })]).toEqual([null, null, null]);
    expect(x.faltaAlMes({ ...o, fecha: "2027-01-31" })).toBe(7200);
  });
  it("es la misma cifra que el detalle enseña después de guardar", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/metas/guardar", { ...nueva, objetivo: 10000, fecha: "2027-10-20", inicial: { [BCP]: 3000 } });
    expect((await leer(n, r.id)).necesitas).toBe(x.faltaAlMes({ objetivo: 10000, mensual: 300, fecha: "2027-10-20", lleva: 3000, hoy: HOY }));
  });
  it("lo apartado en dólares cuenta en la moneda de la meta", async () => {
    const n = await abrir();
    const { cuentas } = await n.leer("/api/metas/disponible");
    expect(x.arranque({ [BCP]: 1000, [WISE]: 100 }, cuentas, "PEN")).toBeCloseTo(1400);
    expect(x.arranque({ [BCP]: 1000, [WISE]: 100 }, cuentas, "USD")).toBeCloseTo(350);
    // Sin tasa no se inventa una.
    expect(x.arranque({ a: 10 }, [{ id: "a", divisa: "XYZ", disponible: 10, en_usd: null }], "PEN")).toBe(10);
  });
});

describe("el vacío sin cuentas (PRE-52)", () => {
  const sinMetas = (sb: any) => (sb.tables.set("savings_goals", []), undefined);
  it("sin ninguna cuenta propia lo dice; con una, no", async () => {
    const vacio = async (cuentas: (f: Record<string, unknown>) => void) =>
      (await (await abrir({ sembrarMas: (sb) => { sinMetas(sb); (sb as any).tables.get("accounts").forEach(cuentas); } })).leer("/api/metas")).sin_cuentas;
    expect(await vacio((c) => (c.is_archived = true))).toBe(true);
    expect(await vacio((c) => (c.is_system_account = true))).toBe(true);
    expect(await vacio((c) => (c.is_archived = c.sync_id !== AHORROS))).toBeUndefined();
  });
  it("con metas no se pregunta", async () => {
    expect((await (await abrir()).leer("/api/metas")).sin_cuentas).toBeUndefined();
  });
});

describe("una meta cumplida y los textos (PRE-47, PRE-51)", () => {
  it("«Agregar» se apaga con la meta cumplida, también dentro de «Retirar»", () => {
    const f = fuente("src/client/app/Metas.tsx");
    expect(f).toContain('onClick={() => onMover("agregar")} disabled={m.cumplida}');
    expect(f).toContain(") : m.cumplida ? null : (");
  });
  it("en los 16 idiomas dice lo mismo que la app", () => {
    const de = (l: string) => new Map([...fuente(`../Yala/Resources/${l}.lproj/Metas24.strings`).matchAll(/^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;/gm)].map((m) => [m[1]!, m[2]!.replace(/\\(["'])/g, "$1")]));
    expect(Object.keys(TEXTOS)).toHaveLength(16);
    for (const [l, t] of Object.entries(TEXTOS)) {
      const app = de(l);
      expect([t.form.borrar, t.form.borrarSeguro, t.form.borrarNota, t.form.conFecha, t.form.fecha, t.form.mensual, t.form.mensualNota, t.form.cuentas, t.detailExplain, t.noAccountsTitle, t.noAccountsMessage], l).toEqual(
        ["detail.delete", "delete.title", "delete.message", "editor.hasDate", "editor.date", "editor.monthly", "editor.monthlyFooter", "editor.accounts", "detail.explain", "noAccounts.title", "noAccounts.message"].map((k) => app.get(`metas.${k}`)),
      );
      expect(t.form.necesitas("A", "B"), l).toBe(app.get("metas.editor.needs %1$@ %2$@")!.replace("%1$@", "A").replace("%2$@", "B"));
    }
  });
});
