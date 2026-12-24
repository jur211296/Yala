/**
 * El mismo caso que `YalaTests/DineroDevoluciones/CategoriaConMasDevolucionesTests`: 100 en Comida, y en Viajes 200 gastados
 * con 260 devueltos. La web y el núcleo que comparte con la app dicen lo mismo: Viajes en −60 y 0 %, Comida el 100 %.
 */
import { describe, expect, it } from "vitest";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import { distribution, type StatsContext } from "../../../shared-core/src/logic/stats";
import type { AccountRow, CategoryRow, TxRow } from "../../../shared-core/src/logic/types";
import { filasDe, repartir } from "../../src/worker/lecturas/estadisticas";

const HOY = "2026-12-15";
const lookup = buildLookup({
  accounts: [{ sync_id: "bcp", name: "BCP" } as AccountRow],
  categories: ["Comida", "Viajes"].map((x) => ({ sync_id: x, name: x, is_income: false }) as CategoryRow),
});
const tx = (sync_id: string, amount: number, category_ref: string): TxRow => ({
  sync_id, date: `${HOY}T12:00:00Z`, local_day: HOY, amount, currency_code: "PEN", note: "", category_ref, subcategory_ref: null, account_ref: "bcp", tag_refs: null,
  amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null,
});
const txs = [tx("a", -100, "Comida"), tx("b", -200, "Viajes"), tx("c", 260, "Viajes")];
const ctx: StatsContext = { today: HOY, tz: "UTC", preferredCurrency: "PEN", rates: buildRateBook([]) };
const periodo = { desde: "2026-12-01", hasta: HOY };
const esperado = [["Comida", 100, 100], ["Viajes", -60, 0]];

describe("una categoría con más devoluciones que gastos", () => {
  it("en la web", () => {
    const r = repartir(filasDe(txs, lookup, periodo, ctx), null, "gasto", lookup);
    expect(r.categorias.map((c) => [c.nombre, c.importe, c.porcentaje])).toEqual(esperado);
    expect(r.total).toBe(40);
  });
  it("en el núcleo compartido con la app", () => {
    const r = distribution(txs, lookup, { ...periodo, etiqueta: "" }, ctx);
    expect(r.categorias.map((c) => [c.categoria, c.importe, c.porcentaje])).toEqual(esperado);
    expect(r.total).toBe(40);
  });
});
