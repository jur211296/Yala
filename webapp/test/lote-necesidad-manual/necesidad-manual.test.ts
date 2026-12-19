/**
 * YAL-567: la necesidad puesta a mano manda en todas las pantallas, como en la Comparativa y los presupuestos
 * (`effectiveNeed`). Distribución, los filtros por necesidad de Estadísticas (Panel, Tendencias, Sankey) y el de
 * Registros leían la de la subcategoría. El fixture lleva la subcategoría con OTRA necesidad, para que la regla vieja
 * y la nueva den cifras distintas. Espejo de `YalaTests/NecesidadManual/`.
 */
import { beforeAll, describe, expect, it } from "vitest";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import type { CategoryRow, SubcategoryRow, TxRow } from "../../../shared-core/src/logic/types";
import type { PaginaRegistros } from "../../src/client/app/api";
import type { Estadisticas } from "../../src/client/app/estadisticas/tipos";
import { filtroDe, necesidadDe } from "../../src/worker/lecturas/estadisticas";
import { world, type World } from "../fakes";

describe("la regla (`necesidadDe`)", () => {
  const ocio = { sync_id: "Ocio", name: "Ocio", is_income: false } as CategoryRow;
  const cine = { sync_id: "Cine", name: "Cine", category_ref: "Ocio", nature_raw_value: "opcional" } as SubcategoryRow;

  it("la puesta a mano manda sobre la de la subcategoría", () => {
    expect(necesidadDe(ocio, cine, "esencial")).toBe("esencial");
    expect(necesidadDe(ocio, cine, null)).toBe("opcional");
  });
  it("una puesta a mano que no se conoce es «sin clasificación», como en la app", () => {
    expect(necesidadDe(ocio, cine, "otra")).toBe("sin_clasificacion");
  });
  it("sin categoría ni puesta a mano no hay necesidad", () => {
    expect(necesidadDe(null, cine, null)).toBe("sin_clasificacion");
  });

  it("el filtro de Estadísticas la usa", () => {
    const lookup = buildLookup({ accounts: [], categories: [ocio], subcategories: [cine], tags: [] });
    const tx = { sync_id: "t", category_ref: "Ocio", subcategory_ref: "Cine", account_ref: null, tag_refs: null, need_override: "esencial" } as TxRow;
    expect(filtroDe(new URLSearchParams({ necesidad: "esencial" }), lookup)(tx)).toBe(true);
    expect(filtroDe(new URLSearchParams({ necesidad: "opcional" }), lookup)(tx)).toBe(false);
    expect(filtroDe(new URLSearchParams({ no_necesidad: "esencial" }), lookup)(tx)).toBe(false);
  });
});

// ─── Contra la nube falsa ──────────────────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (n: string) => {
  if (!ids.has(n)) ids.set(n, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(n)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
let w: World;
beforeAll(async () => {
  w = await world();
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  w.supabase.seed("accounts", ana, [{ sync_id: id("BCP"), name: "BCP", currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null }]);
  w.supabase.seed("categories", ana, [{ sync_id: id("Ocio"), name: "Ocio", is_income: false, is_visible: true, sort_order: 1, icon_name: null, color_hex: null }]);
  w.supabase.seed("subcategories", ana, [{ sync_id: id("Cine"), name: "Cine", category_ref: id("Ocio"), nature_raw_value: "opcional", is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, icon_name: null, color_hex: null }]);
  w.supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const gasto = (nota: string, monto: number, need_override: string | null, sub: string | null = "Cine") => ({
    sync_id: id(`tx ${nota}`), date: "2027-01-10T17:00:00Z", local_day: "2027-01-10", amount: -monto, currency_code: "PEN", note: nota, category_ref: id("Ocio"), subcategory_ref: sub && id(sub), account_ref: id("BCP"), tag_refs: null,
    amount_in_preferred_currency: -monto, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null,
  });
  w.supabase.seed("tx_items", ana, [
    gasto("Cine con mi hija", 120, "esencial"),
    gasto("Cine", 30, null),
    gasto("Sin subcategoría", 15, "prioritaria", null),
    gasto("Rara", 7, "otra"),
  ]);
  await w.socialLogin(ana);
});

const pedir = async <T>(ruta: string, q: Record<string, string>): Promise<T> => {
  const res = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  expect(res.status, JSON.stringify(q)).toBe(200);
  return (await res.json()) as T;
};

describe("Estadísticas: Distribución y el filtro por necesidad", () => {
  it("Distribución por necesidad cuenta la puesta a mano", async () => {
    const e = await pedir<Estadisticas>("/api/estadisticas", { periodo: "mes" });
    expect(e.distribucion.necesidades.map((n) => [n.id, n.importe])).toEqual([
      ["esencial", 120],
      ["prioritaria", 15],
      ["opcional", 30],
      ["sin_clasificacion", 7],
    ]);
  });
  it("«solo esencial» deja el gasto marcado a mano", async () => {
    const e = await pedir<Estadisticas>("/api/estadisticas", { periodo: "mes", necesidad: "esencial" });
    expect(e.resumen.gastos).toBe(120);
  });
  it("«sin opcional» saca solo lo que es opcional de verdad", async () => {
    const e = await pedir<Estadisticas>("/api/estadisticas", { periodo: "mes", no_necesidad: "opcional" });
    expect(e.resumen.gastos).toBe(142);
  });
});

describe("Registros: el filtro por necesidad (`FilterService`)", () => {
  const notas = async (q: Record<string, string>) => (await pedir<PaginaRegistros>("/api/registros", { periodo: "mes", ...q })).movimientos.map((m) => m.nota!).sort();

  it.each<[string, Record<string, string>, string[]]>([
    ["esencial: el marcado a mano, aunque su subcategoría diga opcional", { necesidad: "esencial" }, ["Cine con mi hija"]],
    ["opcional: solo el que no se tocó", { necesidad: "opcional" }, ["Cine"]],
    ["prioritaria: también sin subcategoría", { necesidad: "prioritaria" }, ["Sin subcategoría"]],
    ["sin clasificación: la puesta a mano que no se conoce", { necesidad: "sin_clasificacion" }, ["Rara"]],
    ["sin opcional", { no_necesidad: "opcional" }, ["Cine con mi hija", "Rara", "Sin subcategoría"]],
    ["esencial y opcional", { necesidad: "esencial,opcional" }, ["Cine", "Cine con mi hija"]],
  ])("%s", async (_, q, esperado) => {
    expect(await notas(q)).toEqual([...esperado].sort());
  });
});
