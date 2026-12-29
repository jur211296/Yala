/**
 * Los ejemplos de los tickets `2026-12-29-paridad-errores-de-la-app-1` y `-2` en la web. Los mismos números, en la app:
 * `YalaTests/ParidadIphone/`.
 */
import { describe, expect, it } from "vitest";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import { monthlyMultiplier } from "../../../shared-core/src/logic/recurring";
import type { StatsContext } from "../../../shared-core/src/logic/stats";
import type { AccountRow, CategoryRow, SubcategoryRow, TxRow } from "../../../shared-core/src/logic/types";
import { recorrido } from "../../src/client/app/estadisticas/calculos";
import { construirArbol, type Mov } from "../../src/worker/lecturas/comparativa";
import { plan } from "../../src/worker/lecturas/cuotasCalculo";
import { filasDe, repartir } from "../../src/worker/lecturas/estadisticas";
import { montar } from "../paridad-bandeja/montaje";

const lookup = buildLookup({
  accounts: [{ sync_id: "bcp", name: "BCP" } as AccountRow],
  categories: [{ sync_id: "ropa", name: "Ropa", is_income: false } as CategoryRow],
  subcategories: [{ sync_id: "antojos", name: "Antojos", category_ref: "ropa", nature_raw: "opcional" } as unknown as SubcategoryRow],
});
const tx = (sync_id: string, dia: string, amount: number): TxRow => ({
  sync_id, date: `${dia}T12:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: "", category_ref: "ropa", subcategory_ref: "antojos", account_ref: "bcp", tag_refs: null,
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: "opcional", scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null,
});
const ctx: StatsContext = { today: "2026-12-29", tz: "UTC", preferredCurrency: "PEN", rates: buildRateBook([]) };
const reparto = (txs: TxRow[]) => repartir(filasDe(txs, lookup, { desde: "2026-12-01", hasta: "2026-12-29" }, ctx), null, "gasto", lookup);
const vacio = reparto([]);

describe("los ejemplos de los tickets", () => {
  it("EST-07: compra de 100 y devolución de 30, el flujo dibuja 70", () => {
    const r = reparto([tx("a", "2026-12-05", -100), tx("b", "2026-12-09", 30)]);
    const f = recorrido({ distribucion: r, distribucion_ingreso: vacio } as unknown as Parameters<typeof recorrido>[0], { soloGastos: true, subcategorias: false });
    expect(f.destino.map((x) => [x.trozo?.nombre, x.importe])).toEqual([["Ropa", 70]]);
    expect([f.total, r.total]).toEqual([70, 70]);
  });

  it("EST-08: gasto de 100 el día 5 y devolución de 50 el 9, Opcional 50", () => {
    const r = reparto([tx("a", "2026-12-05", -100), tx("b", "2026-12-09", 50)]);
    expect(r.necesidades.map((x) => [x.id, x.importe])).toEqual([["opcional", 50]]);
  });

  it("EST-02: 45 al mes y 360 al año son 75 al mes", () => {
    const m = (recurrence_type: string) => monthlyMultiplier({ is_recurring: true, recurrence_type, recurrence_interval: 1 });
    expect(45 * m("monthly") + 360 * m("yearly")).toBeCloseTo(75, 10);
  });

  it("EST-50: un sueldo con etiqueta, bajo «Ingresos», es un ingreso de 3,000", () => {
    const sueldo: Mov = { ingreso: true, importe: 3000, aprox: 0, nativo: 3000, divisa: "PEN", categoria: null, subcategoria: null, cuenta: null, tarjeta: null, etiquetas: [{ id: "trabajo", nombre: "Trabajo", icono: null, color: null }], necesidad: "sin_clasificacion" };
    for (const nivel of ["etiqueta", "divisa", "necesidad"] as const) {
      expect(construirArbol([sueldo], [], ["tipo", nivel], "PEN")[0]!.hijos.map((h) => [h.ingreso, h.importe])).toEqual([[true, 3000]]);
    }
  });

  it("REG-27: «cafe» encuentra «Café con Ana»", async () => {
    const { browser } = await montar({ cambiar: (sb) => {
      const filas = (sb as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables.get("tx_items")!;
      Object.assign(filas[0]!, { note: "Café con Ana" });
    } });
    const r = (await (await browser.request("/api/registros?nota=cafe")).json()) as { movimientos: { nota: string | null }[] };
    expect(r.movimientos.map((m) => m.nota)).toEqual(["Café con Ana"]);
  });

  it("PAGO-64: con la TEA exacta, 20,000 en 36 cuotas siguen en 572.22; a dos decimales pasaban a 572.18", () => {
    // La TEA que da una cuota de 572.22, por bisección, como la deriva la app.
    let [bajo, alto] = [0, 1];
    for (let i = 0; i < 80; i++) {
      const medio = (bajo + alto) / 2;
      if (plan(20_000, medio, 36)!.cuota < 572.22) bajo = medio;
      else alto = medio;
    }
    expect(plan(20_000, alto, 36)!.cuota).toBe(572.22);
    expect(plan(20_000, Math.round(alto * 1e4) / 1e4, 36)!.cuota).toBe(572.18);
  });
});
