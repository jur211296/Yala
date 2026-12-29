/** PANEL-06 (YAL-832): los tres interruptores de Compartido, por las rutas de verdad. Encendidos, la web de siempre. */
import { describe, expect, it } from "vitest";
import { APAGADO, id, mov, mundo } from "./mundo";

const nota = (m: { nota: string }) => m.nota;
const solo = (k: keyof typeof APAGADO) => ({ [k]: "false" });

describe("Incluir grupos en saldo total", () => {
  it("cuentas por 1,000 y Grupos en −200: apagado, 1,000; encendido, 800", async () => {
    for (const [prefs, saldo] of [[{}, 800], [{ includeGroupsInPanelTotal: "true" }, 800], [solo("includeGroupsInPanelTotal"), 1000]] as const) {
      const { pedir } = await mundo(prefs);
      const c = await pedir("/api/cuentas");
      expect(c.saldo.importe).toBe(saldo);
      // La cuenta de Grupos sigue en la lista, con lo suyo.
      expect(c.cuentas.map((x: any) => [x.nombre, x.saldo])).toEqual([["BCP", 1000], ["Grupos PEN", -200]]);
      expect((await pedir("/api/panel")).cuentas.total.importe).toBe(saldo);
      expect((await pedir("/api/salud-financiera")).hoja.compromisos.saldo).toBe(saldo);
    }
  });

  it("la curva del saldo termina en el mismo número", async () => {
    for (const [prefs, saldo] of [[{}, 800], [solo("includeGroupsInPanelTotal"), 1000]] as const) {
      const { pedir } = await mundo(prefs);
      const t = await pedir("/api/estadisticas/tendencias", { periodo: "mes" });
      expect(t.saldo.final).toBe(saldo);
    }
  });

  it("con la cuenta de Grupos elegida, el saldo es el suyo; no toca los gastos", async () => {
    const { pedir } = await mundo(solo("includeGroupsInPanelTotal"));
    expect((await pedir("/api/cuentas", { cuenta: id("Grupos PEN") })).saldo.importe).toBe(-200);
    expect((await pedir("/api/estadisticas", { periodo: "mes" })).resumen.gastos).toBe(700);
  });
});

describe("Incluir registros de grupos en estadísticas", () => {
  it("apagado, los 400 de tus grupos no cuentan en ninguna cifra de gasto, y el saldo no cambia", async () => {
    for (const [prefs, gasto] of [[{}, 700], [solo("includeGroupTransactionsInStats"), 300]] as const) {
      const { pedir } = await mundo(prefs);
      const mes = { periodo: "mes" };
      expect((await pedir("/api/panel")).mes.gastos).toBe(gasto);
      expect((await pedir("/api/panel/gasto-del-mes")).total).toBe(gasto);
      expect((await pedir("/api/estadisticas", mes)).resumen.gastos).toBe(gasto);
      expect((await pedir("/api/estadisticas/flujo", mes)).gastos).toBe(gasto);
      expect((await pedir("/api/reportes/comparativa")).neto.actual).toBe(-gasto);
      const t = await pedir("/api/estadisticas/tendencias", mes);
      expect(t.total.tramos.reduce((s: number, x: any) => s + x.gastos, 0)).toBe(gasto);
      expect((await pedir("/api/cuentas")).saldo.importe).toBe(800);
    }
  });

  it("un pago entre miembros tampoco entra", async () => {
    const pago = mov("Te pagó Luis", "2026-12-15", 80, "BCP", { split_settlement_id: id("pago luis") });
    const { pedir } = await mundo(solo("includeGroupTransactionsInStats"), { movs: [pago] });
    expect((await pedir("/api/estadisticas", { periodo: "mes" })).resumen.movimientos).toBe(1);
  });

  it("los registros de una categoría cuadran con su cifra; «Últimos registros» del Panel sigue a este interruptor", async () => {
    const { pedir } = await mundo(solo("includeGroupTransactionsInStats"));
    expect((await pedir("/api/registros", { periodo: "mes", de: "estadisticas" })).movimientos.map(nota)).toEqual(["Mercado"]);
    expect((await pedir("/api/panel/ultimos")).movimientos.map(nota)).toEqual(["Mercado"]);
    expect((await pedir("/api/registros", { periodo: "mes" })).movimientos).toHaveLength(4);
  });

  it("un presupuesto cuenta lo de grupos según su propio interruptor", async () => {
    const p = (nombre: string, include_shared_expenses: boolean) => ({ sync_id: id(nombre), name: nombre, currency_code: "PEN", limit_amount: "1000.0000", period_type: "monthly", start_date: null, end_date: null, natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], is_active: true, include_shared_expenses, is_favorite: false, favorite_order: 0, created_at: "2026-10-01T12:00:00Z" });
    const { pedir } = await mundo(APAGADO, { presupuestos: [p("Con", true), p("Sin", false)] });
    const lista = JSON.stringify(await pedir("/api/presupuestos"));
    expect(lista).toContain('"gastado":700');
    expect(lista).toContain('"gastado":300');
  });
});

describe("Incluir registros de grupos en Registros", () => {
  const recarga = [
    mov("Recarga del grupo", "2026-12-20", -50, "BCP", { split_expense_id: id("gasto recarga"), transfer_pair_id: id("pareja"), balance_adjustment_type: "transfer", category_ref: null }),
    mov("Entrada de la recarga", "2026-12-20", 50, "BCP", { transfer_pair_id: id("pareja"), balance_adjustment_type: "transfer", category_ref: null }),
    mov("Traspaso tuyo", "2026-12-21", -20, "BCP", { transfer_pair_id: id("otra pareja"), balance_adjustment_type: "transfer", category_ref: null }),
  ];

  it("apagado, no salen; tampoco la entrada de una recarga hecha con un gasto de grupo", async () => {
    const { pedir } = await mundo(solo("includeGroupTransactionsInFeed"), { movs: recarga });
    expect((await pedir("/api/registros", { periodo: "mes" })).movimientos.map(nota)).toEqual(["Traspaso tuyo", "Mercado"]);
    expect((await pedir("/api/registros/resumen", { periodo: "mes" })).gastos).toBe(300);
    expect((await pedir("/api/estadisticas", { periodo: "mes" })).resumen.gastos).toBe(700);
  });

  it("un registro abierto por su dirección sí se ve, y las sugerencias al escribir siguen saliendo de todo; la búsqueda no", async () => {
    const { pedir } = await mundo(solo("includeGroupTransactionsInFeed"));
    expect((await pedir("/api/registros", { id: id("tx Hotel") })).movimientos.map(nota)).toEqual(["Hotel"]);
    expect((await pedir("/api/registros", { nota: "hotel" })).movimientos.map(nota)).toEqual(["Hotel"]);
    expect((await pedir("/api/registros", { periodo: "todo", texto: "hotel" })).movimientos).toEqual([]);
  });

  it("encendido, salen todos", async () => {
    const { pedir } = await mundo({}, { movs: recarga });
    expect((await pedir("/api/registros", { periodo: "mes" })).movimientos).toHaveLength(7);
  });
});
