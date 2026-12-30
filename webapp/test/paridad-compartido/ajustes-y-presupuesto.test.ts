/** PANEL-06 en Ajustes y PRE-14 en el formulario de presupuesto (YAL-832). */
import { readFileSync } from "node:fs";
import { beforeAll, describe, expect, it, vi } from "vitest";
import { textoDePreferencia } from "../../src/client/app/preferencias";
import { TEXTOS } from "../../src/client/i18n/areas/compartido";
import { LANGS } from "../../src/client/i18n";
import { CLAVES_ESCRIBIBLES, leerPreferencias } from "../../src/worker/lecturas/preferencias";
import { APAGADO, id, mundo } from "./mundo";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
let datosDePresupuesto: (b: object, antes: object | null) => unknown;
beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
  ({ datosDePresupuesto } = (await import(/* @vite-ignore */ new URL("../../src/client/app/PresupuestoDetalle.tsx", import.meta.url).href)) as { datosDePresupuesto: typeof datosDePresupuesto });
});

describe("los interruptores de Compartido en Ajustes", () => {
  it("de fábrica, encendidos; apagado es «false», como lo escribe el iPhone", () => {
    const de = (p: Record<string, string>) => {
      const r = leerPreferencias(Object.entries(p).map(([key, value]) => ({ key, value })));
      return [r.gruposEnSaldo, r.gruposEnEstadisticas, r.gruposEnRegistros];
    };
    expect(de({})).toEqual([true, true, true]);
    expect(de({ decimalPlaces: "2" })).toEqual([true, true, true]);
    expect(de(APAGADO)).toEqual([false, false, false]);
    expect(de({ includeGroupsInPanelTotal: "false" })).toEqual([false, true, true]);
  });

  it("cambiarlo guarda la clave de la app; con la base sin web9_06 vuelve sin guardar, para que la página lo diga", async () => {
    const prefs = { ...textoDePreferencia("gruposEnSaldo", false), ...textoDePreferencia("gruposEnEstadisticas", true), ...textoDePreferencia("gruposEnRegistros", false) };
    expect(prefs).toEqual({ includeGroupsInPanelTotal: "false", includeGroupTransactionsInStats: "true", includeGroupTransactionsInFeed: "false" });
    expect(textoDePreferencia("gruposEnSaldo", "no")).toBeNull();
    const nueva = await mundo();
    expect((await nueva.mandar("/api/preferencias/guardar", { prefs })).body.guardadas).toEqual(Object.keys(prefs));
    expect(nueva.escrito.map((e) => [e.fn, e.args.p_key, e.args.p_value])).toEqual(Object.entries(prefs).map(([k, v]) => ["web_apply_pref", k, v]));
    const vieja = await mundo({}, { sinWeb906: true });
    expect((await vieja.mandar("/api/preferencias/guardar", { prefs: { ...prefs, decimalPlaces: "0" } })).body).toMatchObject({ guardadas: ["decimalPlaces"], sin_guardar: Object.keys(prefs) });
    expect((await nueva.mandar("/api/preferencias/guardar", { prefs: { includeGroupsInPanelTotal: "0" } })).status).toBe(400);
  });

  it("la lista blanca del SQL es la del Worker, sin las de «Mi mes» que añade web9_15", () => {
    const sql = readFileSync(new URL("../../supabase/web9_06_paridad_compartido.sql", import.meta.url), "utf8").replace(/--[^\n]*/g, "");
    const claves = [...(/select array\[([\s\S]*?)\]::text\[\]/.exec(sql)?.[1] ?? "").matchAll(/'(\w+)'/g)].map((m) => m[1]);
    expect(claves).toEqual(CLAVES_ESCRIBIBLES.filter((k) => !k.startsWith("cicloDeCobro")));
  });
});

/** Los campos, sin sus unidades de coherencia. */
const plano = (e: { args: Record<string, any> }) => Object.assign({}, ...Object.values(e.args.p_fields)) as Record<string, unknown>;

describe("«Contar mi parte de los gastos de grupo» en un presupuesto", () => {
  const fila = { sync_id: id("Comidas"), name: "Comidas", currency_code: "PEN", limit_amount: "500.0000", period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], is_active: true };

  it("crear sin gastos de grupo lo guarda apagado; sin decirlo, encendido como en la app", async () => {
    const { mandar, escrito } = await mundo();
    await mandar("/api/presupuestos/guardar", { nombre: "Míos", limite: 100, divisa: "PEN", con_grupos: false });
    await mandar("/api/presupuestos/guardar", { nombre: "Todos", limite: 100, divisa: "PEN" });
    expect(escrito.filter((e) => e.fn === "web_upsert_budget").map((e) => plano(e).include_shared_expenses)).toEqual([false, true]);
    expect((await mandar("/api/presupuestos/guardar", { nombre: "Mal", limite: 100, divisa: "PEN", con_grupos: "no" })).status).toBe(400);
  });

  it("editar manda solo ese cambio, y la hoja abre con lo guardado", async () => {
    const { mandar, escrito, pedir } = await mundo({}, { presupuestos: [{ ...fila, include_shared_expenses: false }] });
    expect((await pedir("/api/planificacion/editable", { tipo: "presupuesto", id: fila.sync_id })).presupuesto.con_grupos).toBe(false);
    await mandar("/api/presupuestos/guardar", { id: fila.sync_id, con_grupos: true });
    expect(escrito.map(plano)).toEqual([{ include_shared_expenses: true }]);
  });

  it("el formulario lo manda al crear y, al editar, solo si cambió", () => {
    const b = { nombre: "Comidas", limite: "500", divisa: "PEN", periodo: "monthly", desde: "", hasta: "", cuentas: [], subcategorias: [], etiquetas: [], naturalezas: [], regla: "fijo", porcentaje: "20", activo: true, conGrupos: true, alertas: [] };
    expect(datosDePresupuesto({ ...b, conGrupos: false }, null)).toMatchObject({ con_grupos: false });
    expect(datosDePresupuesto(b, b)).toEqual({});
    expect(datosDePresupuesto({ ...b, conGrupos: false }, b)).toEqual({ con_grupos: false });
  });
});

describe("los textos", () => {
  it("en los 16 idiomas, los de la app", () => {
    expect(LANGS).toHaveLength(16);
    for (const { code: l } of LANGS) {
      const app = readFileSync(new URL(`../../../Yala/Resources/${l}.lproj/Localizable.strings`, import.meta.url), "utf8");
      const de = (k: string) => new RegExp(`^"${k.replaceAll(".", "\\.")}"\\s*=\\s*"(.*)";`, "m").exec(app)?.[1];
      const x = TEXTOS[l];
      expect([x.saldo, x.estadisticas, x.registros, x.nota], l).toEqual([de("settings.includeGroupsInPanelTotal"), de("settings.includeGroupTransactionsInStats"), de("groups.globalSettings.includeGroupTransactionsInFeedLabel"), de("groups.globalSettings.visibilityCaption")]);
      expect([x.repetidos, x.borradores(3), x.prestamos(2)], l).toEqual([de("inbox.groupLeftovers.bannerTitle"), de("inbox.groupLeftovers.extraDrafts")?.replace("%d", "3"), de("inbox.groupLeftovers.extraLoans")?.replace("%d", "2")]);
    }
  });
});
