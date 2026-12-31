/** La cifra grande, los filtros y la Distribución del Panel (YAL-881): los ejemplos de los tickets, por las rutas de verdad y contra la nube falsa. */
import { describe, expect, it } from "vitest";
import type { Estadisticas } from "../../src/client/app/estadisticas/tipos";
import type { CifraDeCuentas } from "../../src/worker/lecturas/cifraGrande";
import type { Cuentas } from "../../src/worker/lecturas/cuentas";
import type { Preferencias } from "../../src/worker/lecturas/preferencias";
import type { Proyeccion } from "../../src/worker/lecturas/proyeccion";
import type { Tendencias } from "../../src/worker/lecturas/tendencias";
import { montar as montarConRpc, post } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { cta, id, leer, montar, mov, pago, saldoInicial } from "../paridad3-estadisticas-resumen/nube";

const CIFRA = "/api/cuentas/cifra";
const EST = "/api/estadisticas";
const TND = "/api/estadisticas/tendencias";
const VISA = cta("Visa", { type: "Tarjeta de crédito" });

describe("PANEL-14 · la cifra grande", () => {
  const txs = [saldoInicial("2026-10-01", 1000), mov("Sueldo", "2026-12-01", 3000), mov("Alquiler", "2026-12-05", -1800), mov("Zapatillas", "2026-12-20", -300, { account_ref: id("Visa") }), mov("Cena", "2026-11-10", -200, { account_ref: id("Visa") })];
  const abrir = (prefs: Record<string, string> = {}) => montar({ txs, prefs, extra: { accounts: [VISA] } });

  it("la elegida en el iPhone llega a la web; sin elegir, o con una que no conoce, el saldo", async () => {
    const de = async (prefs: Record<string, string>) => (await leer<Preferencias>(await abrir(prefs), "/api/preferencias")).cifra;
    expect(await de({ "cifraGrande.elegida": "queda" })).toBe("queda");
    expect(await de({})).toBe("saldo");
    expect(await de({ "cifraGrande.elegida": "patrimonio" })).toBe("saldo");
  });
  it("«Te queda»: 3,000 de ingresos menos 2,100 de gastos son 900, lo mismo en Estadísticas y en Registros", async () => {
    const w = await abrir();
    expect((await leer<Estadisticas>(w, EST, { periodo: "mes" })).resumen).toMatchObject({ ingresos: 3000, gastos: 2100, neto: 900 });
    expect(await leer(w, "/api/registros/resumen", { periodo: "mes" })).toMatchObject({ ingresos: 3000, gastos: 2100, neto: 900 });
  });
  it("hoy, el saldo y el dinero son los del Panel: el dinero, sin la tarjeta", async () => {
    const w = await abrir();
    const c = await leer<CifraDeCuentas>(w, CIFRA, { periodo: "mes" });
    expect(c).toMatchObject({ divisa: "PEN", al: "2026-12-29", cerrado: false, saldo: { importe: 1700 }, dinero: { importe: 2200 } });
    const p = await leer<Cuentas>(w, "/api/cuentas");
    expect([c.saldo, c.dinero]).toEqual([p.saldo, p.dinero]);
  });
  it("con un período que ya terminó, lo que había al cierre", async () => {
    expect(await leer<CifraDeCuentas>(await abrir(), CIFRA, { periodo: "pasado" })).toMatchObject({ al: "2026-11-30", cerrado: true, saldo: { importe: 800 }, dinero: { importe: 1000 } });
  });
  it("solo la mueven las cuentas; sin ninguna fuera, el dinero no se repite; y un filtro mal escrito es un 400", async () => {
    const w = await abrir();
    expect(await leer<CifraDeCuentas>(w, CIFRA, { periodo: "mes", cuenta: id("BCP") })).toMatchObject({ saldo: { importe: 2200 }, dinero: null });
    expect(await leer<CifraDeCuentas>(w, CIFRA, { periodo: "mes", no_cuenta: id("BCP") })).toMatchObject({ saldo: { importe: -500 }, dinero: { importe: 0 } });
    await leer(w, CIFRA, { periodo: "mes", cuenta: "BCP" }, 400);
    await leer(w, CIFRA, { periodo: "ayer" }, 400);
  });
  it("respeta qué cuentas suman en «Tu dinero hoy» y las de grupos apagadas en el saldo", async () => {
    expect((await leer<CifraDeCuentas>(await abrir({ panelMoneyAccountOverrides: `${id("Visa")}:1` }), CIFRA)).dinero).toBeNull();
    const w = await montar({ txs: [...txs, mov(null, "2026-12-02", 50, { account_ref: id("Grupos") })], prefs: { includeGroupsInPanelTotal: "false" }, extra: { accounts: [VISA, cta("Grupos", { is_system_account: true })] } });
    expect((await leer<CifraDeCuentas>(w, CIFRA)).saldo.importe).toBe(1700);
  });
});

describe("PANEL-14 y PANEL-19 · guardar desde la web", () => {
  const NO_ESTA = () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });
  const guardar = async (prefs: Record<string, string>, sinSql = false) => {
    const m = await montarConRpc({ ahoraMs: Date.UTC(2027, 0, 15, 17), responder: ({ fn }) => (fn === "web_set_panel_pref" && sinSql ? NO_ESTA() : Response.json({ applied: true })) });
    const r = await post(m.browser, "/api/preferencias/guardar", { prefs });
    return { status: r.status, body: (await r.json()) as Record<string, unknown>, llamadas: m.llamadas.map((l) => [l.fn, l.args.p_key, l.args.p_value]) };
  };
  it("la cifra y las tarjetas de Distribución van por su función; lo demás, por la de siempre", async () => {
    const r = await guardar({ "cifraGrande.elegida": "queda", panelDistribucionHidden: "distribucion_por_etiquetas", decimalPlaces: "0" });
    expect(r.status).toBe(200);
    expect(r.llamadas).toEqual([["web_set_panel_pref", "cifraGrande.elegida", "queda"], ["web_set_panel_pref", "panelDistribucionHidden", "distribucion_por_etiquetas"], ["web_apply_pref", "decimalPlaces", "0"]]);
  });
  it("sin web9_29 lo demás se guarda y se dice qué no", async () => {
    expect((await guardar({ "cifraGrande.elegida": "queda", decimalPlaces: "0" }, true)).body).toMatchObject({ guardadas: ["decimalPlaces"], sin_guardar: ["cifraGrande.elegida"] });
  });
  it("lo que la app no sabría leer no llega a la base", async () => {
    for (const prefs of [{ "cifraGrande.elegida": "patrimonio" }, { "cifraGrande.elegida": "" }, { panelDistribucionHidden: "tagsPie" }, { panelDistribucionOrder: "gasto_del_mes,gasto_del_mes" }] as Record<string, string>[]) {
      const r = await guardar(prefs);
      expect([r.status, r.llamadas], JSON.stringify(prefs)).toEqual([400, []]);
    }
    expect((await guardar({ panelDistribucionHidden: "" })).status).toBe(200);
  });
});

describe("PANEL-16 · «Ver proyectado» en el Panel", () => {
  it("«Al 31 dic tendrías 1,850»: el saldo de hoy menos el pago que falta", async () => {
    const w = await montar({ txs: [saldoInicial("2026-12-01", 2000)], pagos: [pago("Internet", 150, "2026-12-30")] });
    const t = await leer<Tendencias>(w, TND, { periodo: "mes" });
    const p = await leer<Proyeccion>(w, "/api/estadisticas/proyeccion", { periodo: "mes" });
    expect(p.dias.at(-1)).toBe("2026-12-31");
    expect(t.saldo.final + p.saldo.mas.at(-1)!).toBe(1850);
  });
});

describe("PANEL-21 · el Panel solo con «Comida»", () => {
  const txs = [mov("Mercado", "2026-12-10", -400), mov("Taxi", "2026-12-12", -25, { category_ref: id("Transporte") }), mov("Hotel", "2026-12-11", -100, { currency_code: "USD", amount_in_preferred_currency: -375 }), mov("Sueldo", "2026-12-01", 3000)];
  it("todas sus lecturas filtran igual: gráfica, Distribución y últimos registros", async () => {
    const w = await montar({ txs });
    const q = { periodo: "mes", categoria: id("Comida") };
    const e = await leer<Estadisticas>(w, EST, q);
    expect(e.distribucion).toMatchObject({ total: 775, categorias: [{ nombre: "Comida", importe: 775 }] });
    expect((await leer<Tendencias>(w, TND, q)).total).toMatchObject({ gastos: 775, ingresos: 0 });
    const { movimientos } = await leer<{ movimientos: { nota: string }[] }>(w, "/api/panel/ultimos", q);
    expect(movimientos.map((m) => m.nota).sort()).toEqual(["Hotel", "Mercado"]);
  });
  it("«Solo USD» son los registros en dólares, aunque su cuenta sea en soles", async () => {
    const w = await montar({ txs });
    expect((await leer<Estadisticas>(w, EST, { periodo: "mes", divisa: "USD" })).resumen.gastos).toBe(375);
    expect((await leer<{ movimientos: { nota: string }[] }>(w, "/api/panel/ultimos", { periodo: "mes", divisa: "USD" })).movimientos.map((m) => m.nota)).toEqual(["Hotel"]);
  });
});

describe("PANEL-23 · el total de la Distribución y cuánto cambió", () => {
  const tags = [["Viaje"], ["Casa"]].map(([n]) => ({ sync_id: id(n!), name: n }));
  it("«2,400, 12 % menos que el período anterior»", async () => {
    const w = await montar({ txs: [mov("Ahora", "2026-12-10", -2400), mov("Antes", "2026-11-10", -2727.27)] });
    const { total, variacion } = (await leer<Estadisticas>(w, EST, { periodo: "mes" })).distribucion;
    expect(total).toBe(2400);
    expect(Math.round(variacion!)).toBe(-12);
  });
  it("el de las etiquetas es lo que suman ellas: lo que no lleva ninguna no entra, y una que ya no sale cuenta en el de antes", async () => {
    const w = await montar({ txs: [mov("A", "2026-12-10", -100, { tag_refs: [id("Viaje"), id("Casa")] }), mov("B", "2026-12-11", -500), mov("C", "2026-11-10", -80, { tag_refs: [id("Casa")] }), mov("D", "2026-11-11", -20, { tag_refs: [id("Viaje")] })], extra: { tags } });
    expect((await leer<Estadisticas>(w, EST, { periodo: "mes" })).distribucion).toMatchObject({ total: 600, total_etiquetas: { importe: 200, variacion: 100 } });
  });
});
