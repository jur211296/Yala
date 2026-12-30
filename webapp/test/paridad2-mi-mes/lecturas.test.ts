/**
 * El ejemplo de EST-05 por las rutas: te pagan el 25, hoy es 29 de diciembre y un alquiler de S/ 1,500 del 5 de diciembre está en
 * «Este mes» y no en «Mi mes».
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { CLAVES_ESCRIBIBLES, leerPreferencias } from "../../src/worker/lecturas/preferencias";
import { id, mov, mundo } from "../paridad-compartido/mundo";

const DIA = { "cicloDeCobro.dia": "25" };
/** Además de lo del mundo (300 el 5, tu parte de una cena y un hotel el 10 y el 12). */
const movs = [
  mov("Alquiler", "2026-12-05", -1500, "BCP"),
  mov("Cine", "2026-12-27", -40, "BCP"),
  mov("Taxi", "2026-11-26", -25, "BCP"),
  mov("Farmacia", "2026-11-30", -90, "BCP"),
];
const presupuesto = { sync_id: id("Casa"), name: "Casa", currency_code: "PEN", limit_amount: "2000.0000", period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], is_active: true, include_shared_expenses: true };
const semanal = { ...presupuesto, sync_id: id("Semana"), name: "Semana", period_type: "weekly" };
const total = (r: { movimientos: { nota: string }[] }) => r.movimientos.map((m) => m.nota);

describe("las lecturas con «Mi mes»", () => {
  it("Registros: el alquiler está en «Este mes» y no en «Mi mes»", async () => {
    const { pedir } = await mundo(DIA, { movs });
    expect(total(await pedir("/api/registros", { periodo: "mes" }))).toContain("Alquiler");
    const r = await pedir("/api/registros", { periodo: "cobro" });
    expect(total(r)).toEqual(["Cine"]);
    expect(r.calendario).toEqual({ hoy: "2026-12-29", primerDia: 2, diaDeCobro: 25 });
    expect((await pedir("/api/registros/resumen", { periodo: "cobro" })).gastos).toBe(40);
  });

  it("Estadísticas, Tendencias y Comparativa: contra el ciclo anterior hasta el mismo día", async () => {
    const { pedir } = await mundo(DIA, { movs });
    const est = await pedir("/api/estadisticas", { periodo: "cobro" });
    expect(est.resumen.gastos).toBe(40);
    const ten = await pedir("/api/estadisticas/tendencias", { periodo: "cobro" });
    expect([ten.total.gastos, ten.anterior, ten.total_anterior.gastos, ten.agrupacion]).toEqual([40, { desde: "2026-11-25", hasta: "2026-11-29" }, 25, "dia"]);
    const com = await pedir("/api/reportes/comparativa", { periodo: "cobro_pasado" });
    expect([com.actual, com.anterior]).toEqual([{ desde: "2026-11-25", hasta: "2026-12-24" }, { desde: "2026-10-25", hasta: "2026-11-24" }]);
  });

  it("sin día elegido, «Mi mes» es el mes de calendario: nada se rompe", async () => {
    const { pedir } = await mundo({}, { movs });
    expect(total(await pedir("/api/registros", { periodo: "cobro" }))).toEqual(total(await pedir("/api/registros", { periodo: "mes" })));
  });
});

describe("Presupuestos por «Mi mes»", () => {
  it("los mensuales van de cobro a cobro; los demás, igual; sin pedirlo, por calendario", async () => {
    const { pedir } = await mundo(DIA, { movs, presupuestos: [presupuesto, semanal] });
    const de = (r: any, n: string) => r.presupuestos.find((p: any) => p.nombre === n);
    const cobro = await pedir("/api/presupuestos", { mensual: "cobro" });
    expect(cobro.dia_de_cobro).toBe(25);
    expect(de(cobro, "Casa")).toMatchObject({ gastado: 40, dias_restantes: 27, periodo: { tipo: "mensual", desde: "2026-12-25", hasta: "2027-01-24" } });
    const mes = await pedir("/api/presupuestos");
    expect(mes.dia_de_cobro).toBeNull();
    // 300 + 1,500 + 40 y tu parte de los gastos de grupo: 100 y 300.
    expect(de(mes, "Casa")).toMatchObject({ gastado: 2240, periodo: { desde: "2026-12-01", hasta: "2026-12-31" } });
    expect(de(cobro, "Semana")).toEqual(de(mes, "Semana"));
  });

  it("el detalle da lo mismo que la lista, y su historial va de ciclo en ciclo", async () => {
    const { pedir } = await mundo(DIA, { movs, presupuestos: [presupuesto] });
    const { presupuesto: d } = await pedir("/api/presupuestos/detalle", { id: presupuesto.sync_id, mensual: "cobro" });
    expect(d).toMatchObject({ por_cobro: true, gastado: 40, periodo: { desde: "2026-12-25", hasta: "2027-01-24" } });
    expect(d.historial.map((h: any) => [h.desde, h.gastado]).slice(-2)).toEqual([["2026-11-25", 2315], ["2026-12-25", 40]]);
    const antes = (await pedir("/api/presupuestos/detalle", { id: presupuesto.sync_id, mensual: "cobro", desplazamiento: "-1" })).presupuesto;
    expect(antes).toMatchObject({ gastado: 2315, dias_restantes: 0, periodo: { desde: "2026-11-25", hasta: "2026-12-24" } });
    expect((await pedir("/api/presupuestos/detalle", { id: presupuesto.sync_id })).presupuesto).toMatchObject({ por_cobro: false, gastado: 2240 });
  });

  it("sin día elegido, pedir «Mi mes» da el mes de calendario", async () => {
    const { pedir } = await mundo({}, { movs, presupuestos: [presupuesto] });
    expect(await pedir("/api/presupuestos", { mensual: "cobro" })).toMatchObject({ dia_de_cobro: null, presupuestos: [{ gastado: 2240 }] });
  });

  it("«Para decidir hoy» sigue el ciclo con «Mi mes» y la hoja de salud, el calendario", async () => {
    const { pedir } = await mundo(DIA, { movs, presupuestos: [presupuesto] });
    const cobro = await pedir("/api/salud-financiera", { periodo: "cobro" });
    expect(cobro.para_decidir).toMatchObject({ hasta: "2027-01-24", presupuestos: [{ nombre: "Casa", gastado: 40 }] });
    expect(cobro.hoja.presupuestos[0].gastado).toBe(2240);
    expect((await pedir("/api/salud-financiera", { periodo: "mes" })).para_decidir).toBeNull();
    expect((await pedir("/api/salud-financiera", { periodo: "cobro_pasado" })).para_decidir).toMatchObject({ hasta: "2026-12-31", presupuestos: [{ gastado: 40 }] });
  });
});

describe("lo que se guarda en la cuenta", () => {
  const de = (p: Record<string, string>) => leerPreferencias(Object.entries(p).map(([key, value]) => ({ key, value })));

  it("el predeterminado es «Mi mes» solo si las dos claves dicen lo mismo y hay día, como en el iPhone", () => {
    const ciclo = { ...DIA, defaultPeriod: "thisMonth", "cicloDeCobro.periodoPredeterminado": "payCycle" };
    expect(de(ciclo)).toMatchObject({ periodo: "cobro", diaDeCobro: 25, cicloGuardado: true });
    expect(de({ ...ciclo, defaultPeriod: "lastMonth", "cicloDeCobro.periodoPredeterminado": "lastPayCycle" }).periodo).toBe("cobro_pasado");
    // Otro aparato cambió el período: manda el suyo.
    expect(de({ ...ciclo, defaultPeriod: "thisYear" })).toMatchObject({ periodo: "anio", cicloGuardado: true });
    expect(de({ ...ciclo, "cicloDeCobro.dia": "0" })).toMatchObject({ periodo: "mes", diaDeCobro: null });
    expect(de({ ...ciclo, "cicloDeCobro.periodoPredeterminado": "" })).toMatchObject({ periodo: "mes", cicloGuardado: false });
  });

  it("los presupuestos por «Mi mes» piden un día", () => {
    expect(de({ ...DIA, "cicloDeCobro.presupuestos": "true" }).presupuestosPorCobro).toBe(true);
    expect(de({ "cicloDeCobro.presupuestos": "true" }).presupuestosPorCobro).toBe(false);
  });

  it("se guarda con el texto que lee el iPhone; lo que no vale, 400", async () => {
    const { mandar, escrito } = await mundo();
    const prefs = { "cicloDeCobro.dia": "25", "cicloDeCobro.periodoPredeterminado": "payCycle", "cicloDeCobro.presupuestos": "true" };
    expect((await mandar("/api/preferencias/guardar", { prefs })).body.guardadas).toEqual(Object.keys(prefs));
    expect(escrito.map((e) => [e.args.p_key, e.args.p_value])).toEqual(Object.entries(prefs));
    for (const mal of [{ "cicloDeCobro.dia": "32" }, { "cicloDeCobro.dia": "" }, { "cicloDeCobro.periodoPredeterminado": "thisMonth" }, { defaultPeriod: "payCycle" }]) {
      expect((await mandar("/api/preferencias/guardar", { prefs: mal })).status, JSON.stringify(mal)).toBe(400);
    }
    expect((await mandar("/api/preferencias/guardar", { prefs: { "cicloDeCobro.periodoPredeterminado": "" } })).status).toBe(200);
  });

  it("con la base sin web9_13 se guarda lo demás y se dice qué no", async () => {
    const { mandar } = await mundo({}, { sinWeb913: true });
    const r = await mandar("/api/preferencias/guardar", { prefs: { decimalPlaces: "0", "cicloDeCobro.dia": "25" } });
    expect(r.body).toMatchObject({ guardadas: ["decimalPlaces"], sin_guardar: ["cicloDeCobro.dia"] });
  });

  it("con la base sin web9_13, elegir «Mi mes» por defecto no deja «Este mes» a medias", async () => {
    const { mandar, escrito } = await mundo({}, { sinWeb913: true });
    const prefs = { defaultPeriod: "thisMonth", "cicloDeCobro.periodoPredeterminado": "payCycle" };
    const r = await mandar("/api/preferencias/guardar", { prefs });
    expect(r.body).toMatchObject({ guardadas: [] });
    expect([...r.body.sin_guardar].sort()).toEqual(Object.keys(prefs).sort());
    expect(escrito.map((e) => e.args.p_key)).not.toContain("defaultPeriod");
  });

  it("la lista blanca de web9_13 es la del Worker", () => {
    const sql = readFileSync(new URL("../../supabase/web9_13_mi_mes.sql", import.meta.url), "utf8").replace(/--[^\n]*/g, "");
    const claves = [...(/select array\[([\s\S]*?)\]::text\[\]/.exec(sql)?.[1] ?? "").matchAll(/'([\w.]+)'/g)].map((m) => m[1]);
    expect(claves).toEqual([...CLAVES_ESCRIBIBLES]);
  });
});
