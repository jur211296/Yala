/**
 * Los filtros y la búsqueda de Registros contra el Worker de verdad (YAL-864), con los ejemplos de REG-05, REG-24 y REG-38. Los
 * mismos de la app están en `YalaTests/Paridad3RegistrosFiltros/`.
 */
import { beforeAll, describe, expect, it } from "vitest";
import { montar, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";

const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(n).padStart(12, "0")}`;
const BCP = id("a", 1);
const CAT = { comida: id("b", 1), transporte: id("b", 2), sueldo: id("b", 3) };
const SUB = { restaurantes: id("c", 1), snacks: id("c", 2), taxi: id("c", 3), bus: id("c", 4) };
const TRABAJO = id("f", 1);

let m: Montaje;
beforeAll(async () => {
  m = await montar({
    ahoraMs: 1_800_000_000_000,
    sembrar: (sb, ana) => {
      sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
      sb.seed("accounts", ana, [{ sync_id: BCP, name: "BCP", currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null }]);
      sb.seed("categories", ana, Object.entries(CAT).map(([name, sync_id]) => ({ sync_id, name, is_income: name === "sueldo", is_visible: true, sort_order: 1 })));
      const sub = (sync_id: string, name: string, category_ref: string, nature_raw_value: string, is_visible = true) => ({ sync_id, name, category_ref, nature_raw_value, is_visible, sort_order: 1, is_system: false });
      sb.seed("subcategories", ana, [sub(SUB.restaurantes, "Restaurantes", CAT.comida, "opcional"), sub(SUB.snacks, "Snacks", CAT.comida, "opcional", false), sub(SUB.taxi, "Taxi", CAT.transporte, "esencial"), sub(SUB.bus, "Bus", CAT.transporte, "prioritaria")]);
      sb.seed("tags", ana, [{ sync_id: TRABAJO, name: "comida de trabajo" }]);
      let n = 0;
      const r = (amount: number, note: string, category_ref: string | null, subcategory_ref: string | null, over: object = {}) => ({
        sync_id: id("d", ++n), date: "2027-01-14T17:00:00.000Z", local_day: "2027-01-14", amount, currency_code: "PEN", note, category_ref, subcategory_ref, account_ref: BCP, tag_refs: [],
        amount_in_preferred_currency: amount, preferred_currency_code: "PEN", exchange_rate: 1, need_override: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, ...over,
      });
      sb.seed("tx_items", ana, [
        r(-100, "Cena", CAT.comida, SUB.restaurantes),
        r(-30, "Papas", CAT.comida, SUB.snacks),
        r(-7, "Pan", CAT.comida, null),
        r(-26, "Uber", CAT.transporte, SUB.taxi, { tag_refs: [TRABAJO] }),
        r(-5, "Combi", CAT.transporte, SUB.bus, { need_override: "esencial" }),
        r(40, "Clases", CAT.sueldo, null),
        r(-500, "A Efectivo", null, null, { balance_adjustment_type: "transfer", transfer_pair_id: "P" }),
        r(500, "De BCP", null, null, { balance_adjustment_type: "transfer", transfer_pair_id: "P" }),
        r(-3, "Ajuste", null, null, { balance_adjustment_type: "adjustment" }),
      ]);
    },
  });
});

const pedir = (ruta: string, q: Record<string, string>) => m.browser.request(`${ruta}?${new URLSearchParams({ periodo: "mes", ...q })}`);
const notas = async (q: Record<string, string>) => ((await (await pedir("/api/registros", q)).json()) as { movimientos: { nota: string }[] }).movimientos.map((x) => x.nota).sort();
const gastos = async (q: Record<string, string>) => {
  const r = (await (await pedir("/api/registros/resumen", q)).json()) as { gastos: number; registros: number };
  return [r.gastos, r.registros];
};

describe("REG-05 · una categoría entera", () => {
  it("trae lo suyo, también de una subcategoría oculta o sin ninguna, y la cifra es la de la lista", async () => {
    expect(await notas({ categoria: CAT.comida })).toEqual(["Cena", "Pan", "Papas"]);
    expect(await gastos({ categoria: CAT.comida })).toEqual([137, 3]);
  });
  it("junto a otra a medias, las dos", async () => {
    expect(await gastos({ categoria: `${CAT.comida},${SUB.taxi}` })).toEqual([163, 4]);
  });
  it("«Sin Comida» la quita entera", async () => {
    expect(await notas({ no_categoria: `${CAT.comida},${SUB.taxi}`, tipo: "gasto" })).toEqual(["Combi"]);
  });
});

describe("REG-24 · solo gastos o solo ingresos", () => {
  it("sin transferencias ni ajustes, en la lista y en el número de registros", async () => {
    expect(await notas({ tipo: "gasto" })).toEqual(["Cena", "Combi", "Pan", "Papas", "Uber"]);
    expect(await gastos({ tipo: "gasto" })).toEqual([168, 5]);
    expect(await notas({ tipo: "ingreso" })).toEqual(["Clases"]);
  });
});

describe("REG-38 · en qué campo se busca", () => {
  it("«esencial» encuentra los registros con esa necesidad: la de su subcategoría o la puesta a mano", async () => {
    expect(await notas({ texto: "esencial", necesidades: "esencial" })).toEqual(["Combi", "Uber"]);
    expect(await notas({ texto: "esencial", campo: "necesidad", necesidades: "esencial" })).toEqual(["Combi", "Uber"]);
    // Una necesidad que no casa con ningún nombre no trae nada.
    expect(await notas({ texto: "zzz", campo: "necesidad" })).toEqual([]);
  });
  it("sin subcategoría ni necesidad puesta no se busca por «sin clasificación»", async () => {
    expect(await notas({ texto: "sin", campo: "necesidad", necesidades: "sin_clasificacion" })).toEqual([]);
  });
  it("cada campo mira solo lo suyo; sin campo, todos", async () => {
    expect(await notas({ texto: "comida" })).toEqual(["Cena", "Pan", "Papas", "Uber"]);
    expect(await notas({ texto: "comida", campo: "categoria" })).toEqual(["Cena", "Pan", "Papas"]);
    expect(await notas({ texto: "comida", campo: "etiqueta" })).toEqual(["Uber"]);
    expect(await notas({ texto: "comida", campo: "nota" })).toEqual([]);
    expect(await notas({ texto: "TAXI", campo: "subcategoria" })).toEqual(["Uber"]);
    expect((await notas({ texto: "bcp", campo: "cuenta" })).length).toBe(9);
  });
  it("un importe se busca en «Todo», no dentro de un campo", async () => {
    expect(await notas({ texto: "26" })).toEqual(["Uber"]);
    expect(await notas({ texto: "26", campo: "nota" })).toEqual([]);
  });
  it("el resumen y «Seleccionar» siguen al mismo campo, y un campo que no existe se rechaza", async () => {
    expect(await gastos({ texto: "comida", campo: "categoria" })).toEqual([137, 3]);
    const { registros } = (await (await pedir("/api/registros/seleccion", { texto: "comida", campo: "etiqueta" })).json()) as { registros: unknown[] };
    expect(registros).toHaveLength(1);
    expect((await pedir("/api/registros", { texto: "comida", campo: "importe" })).status).toBe(400);
  });
});
