/**
 * Registros en el orden de la app, con lo que hace falta para la cabecera de mes, el calendario y la fila (YAL-866; REG-32, 33, 34, 35
 * y 43). Contra la nube falsa: hoy es el viernes 15 de enero de 2027 en Lima.
 */
import { beforeAll, describe, expect, it } from "vitest";
import type { Movimiento, PaginaRegistros, ResumenRegistros } from "../../src/client/app/api";
import { world, type World } from "../fakes";

const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
const BCP = id(1), GRUPOS = id(2), COMIDA = id(3), CAFE = id(4), VIAJE = id(5), TRABAJO = id(6);
const PAR = "EEEEEEEE-0000-4000-8000-000000000001", PAR_SUELTO = "EEEEEEEE-0000-4000-8000-000000000002";
const ZONA = "SplitGroup-cusco";

const base = { currency_code: "PEN", preferred_currency_code: "PEN", account_ref: BCP, category_ref: COMIDA, subcategory_ref: CAFE, tag_refs: null, deleted: false, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_settlement_id: null, split_group_zone_id: null, split_lines_raw: null };
const tx = (n: number, note: string, amount: number, dia: string, hora: string, creado: string | null, mas: object = {}) => ({
  ...base, sync_id: id(1000 + n), note, amount, amount_in_preferred_currency: amount, date: `${dia}T${hora}:00Z`, local_day: dia, created_at: creado, ...mas,
});

async function montar(filas: Record<string, unknown>[]): Promise<World> {
  const w = await world();
  const ana = w.supabase.addUser({ email: "ana@yala.test" });
  w.supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  const cuenta = (sync_id: string, name: string, is_system_account: boolean) => ({ sync_id, name, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account, parent_account_id: null, icon_name: null, color_hex: null });
  w.supabase.seed("accounts", ana, [cuenta(BCP, "BCP", false), cuenta(GRUPOS, "Grupos PEN", true)]);
  w.supabase.seed("categories", ana, [{ sync_id: COMIDA, name: "Comida", is_income: false, is_visible: true, sort_order: 1, icon_name: null, color_hex: null }]);
  w.supabase.seed("subcategories", ana, [{ sync_id: CAFE, name: "Café", category_ref: COMIDA, nature_raw_value: "opcional", is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, icon_name: null, color_hex: null }]);
  w.supabase.seed("tags", ana, [{ sync_id: VIAJE, name: "Viaje", color_hex: "#F59E0B" }, { sync_id: TRABAJO, name: "Trabajo", color_hex: null }]);
  w.supabase.seed("tx_items", ana, filas);
  await w.socialLogin(ana);
  return w;
}
const leer = async <T>(w: World, ruta: string, q: Record<string, string> = {}): Promise<T> => {
  const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  expect(r.status).toBe(200);
  return (await r.json()) as T;
};
const notas = (p: PaginaRegistros) => p.movimientos.map((m) => m.nota);

describe("el orden dentro de un día (REG-33, `FilterService.groupByDate`)", () => {
  it("el desayuno de las 08:00 apuntado después del almuerzo de las 13:00 va arriba", async () => {
    const w = await montar([
      tx(1, "Almuerzo", -28, "2027-01-15", "18:00", "2027-01-15T18:05:00Z"),
      tx(2, "Desayuno", -9, "2027-01-15", "13:00", "2027-01-15T19:00:00Z"),
      tx(3, "Ayer, apuntado hoy", -5, "2027-01-14", "17:00", "2027-01-15T20:00:00Z"),
      tx(4, "Sin saber cuándo", -5, "2027-01-15", "23:00", null),
    ]);
    expect(notas(await leer(w, "/api/registros", { periodo: "mes" }))).toEqual(["Desayuno", "Almuerzo", "Sin saber cuándo", "Ayer, apuntado hoy"]);
  });

  it("una fila vieja sin su día se intercala en el que le toca por la zona de la persona", async () => {
    const w = await montar([
      tx(1, "Primero", -1, "2027-01-14", "15:00", "2027-01-14T15:00:00Z"),
      // Las 02:00 UTC del 15 son las 21:00 del 14 en Lima.
      tx(2, "Vieja", -1, "2027-01-15", "02:00", "2027-01-14T16:00:00Z", { local_day: null }),
      tx(3, "Último", -1, "2027-01-14", "14:00", "2027-01-14T17:00:00Z"),
    ]);
    const p = await leer<PaginaRegistros>(w, "/api/registros", { periodo: "mes" });
    expect(notas(p)).toEqual(["Último", "Vieja", "Primero"]);
    expect(new Set(p.movimientos.map((m) => m.fecha))).toEqual(new Set(["2027-01-14"]));
  });

  it("los tramos siguen sin repetir ni saltarse nada, también con importados a la vez, sin fecha de alta o sin su día", async () => {
    const filas = Array.from({ length: 180 }, (_, i) =>
      tx(i, `n${i}`, -1, `2027-01-${String(1 + (i % 4)).padStart(2, "0")}`, "17:00", i % 7 === 0 ? null : i % 3 === 0 ? "2027-01-05T10:00:00.123456Z" : `2027-01-05T10:00:00.${String(100000 + i)}Z`, i % 5 === 0 ? { local_day: null } : {}),
    );
    const w = await montar(filas);
    const vistos: Movimiento[] = [];
    let cursor: string | null = null;
    let tramos = 0;
    do {
      const p: PaginaRegistros = await leer(w, "/api/registros", { periodo: "mes", ...(cursor ? { cursor } : {}) });
      vistos.push(...p.movimientos);
      cursor = p.siguiente_cursor;
      tramos += 1;
    } while (cursor);
    expect(tramos).toBe(4);
    expect(new Set(vistos.map((m) => m.id)).size).toBe(180);
    expect(vistos).toHaveLength(180);
    // El mismo orden que da la app con todas a la vez.
    const micros = (s: unknown) => (s ? Number(/\.(\d+)/.exec(String(s))![1]) : -1);
    const esperado = [...filas].sort((a, b) => {
      const [x, y] = [String(a.date).slice(0, 10), String(b.date).slice(0, 10)];
      return x !== y ? (x > y ? -1 : 1) : micros(b.created_at) - micros(a.created_at) || (a.sync_id > b.sync_id ? -1 : 1);
    });
    expect(vistos.map((m) => m.id)).toEqual(esperado.map((f) => f.sync_id));
  });

  it("un cursor ajeno o manipulado se rechaza", async () => {
    const w = await montar([]);
    const b64 = (o: object) => btoa(JSON.stringify(o));
    for (const c of ["x", b64({ d: "2027-01-01T00:00:00Z", id: id(1) }), b64({ dia: "2027-01-01),or(", c: null, id: id(1) }), b64({ dia: "2027-01-01", c: "2027-01-01 (x\\", id: id(1) })]) {
      expect((await w.browser.request(`/api/registros?${new URLSearchParams({ cursor: c })}`)).status, c).toBe(400);
    }
  });

  it("el archivo de exportar sigue por fecha y hora", async () => {
    const w = await montar([tx(1, "Almuerzo", -28, "2027-01-15", "18:00", "2027-01-15T18:05:00Z"), tx(2, "Desayuno", -9, "2027-01-15", "13:00", "2027-01-15T19:00:00Z")]);
    expect(notas(await leer(w, "/api/registros", { periodo: "mes", exportar: "1", limite: "200" }))).toEqual(["Almuerzo", "Desayuno"]);
  });
});

describe("la fila (REG-35)", () => {
  const cobrado = `{"v":1,"k":"c","of":"${id(77)}"}`;
  let p: Map<string | null, Movimiento>;
  beforeAll(async () => {
    const w = await montar([
      tx(1, "Etiquetas", -1, "2027-01-10", "17:00", null, { tag_refs: [TRABAJO, VIAJE] }),
      tx(2, "Gasto de grupo", -60, "2027-01-10", "17:00", null, { split_expense_id: "e1", split_group_zone_id: ZONA }),
      tx(3, "Pago de grupo", -60, "2027-01-10", "17:00", null, { split_settlement_id: "s1", split_group_zone_id: ZONA }),
      tx(4, "Por cobrar", 120, "2027-01-10", "17:00", null, { account_ref: GRUPOS, balance_adjustment_type: "receivable", split_expense_id: "e2", split_group_zone_id: ZONA }),
      tx(5, "Cobrado", 120, "2027-01-10", "17:00", null, { account_ref: GRUPOS, split_lines_raw: cobrado, split_expense_id: "e2", split_group_zone_id: ZONA }),
      tx(6, "Sale la recarga", -500, "2027-01-10", "17:00", null, { account_ref: GRUPOS, balance_adjustment_type: "transfer", transfer_pair_id: PAR, split_expense_id: "e3", split_group_zone_id: ZONA }),
      tx(7, "Entra la recarga", 500, "2027-01-10", "17:00", null, { balance_adjustment_type: "transfer", transfer_pair_id: PAR }),
      tx(8, "Transferencia tuya", 500, "2027-01-10", "17:00", null, { balance_adjustment_type: "transfer", transfer_pair_id: PAR_SUELTO }),
    ]);
    p = new Map((await leer<PaginaRegistros>(w, "/api/registros", { periodo: "mes" })).movimientos.map((m) => [m.nota, m]));
  });

  it("cada etiqueta lleva su color, en su orden", () => {
    expect(p.get("Etiquetas")).toMatchObject({ etiquetas: ["Trabajo", "Viaje"], colores_de_etiquetas: [null, "#F59E0B"] });
  });
  it("dice de qué grupo viene, también la entrada de una recarga de tu parte", () => {
    const grupo = (n: string) => p.get(n)?.grupo_id;
    expect(["Gasto de grupo", "Pago de grupo", "Entra la recarga"].map(grupo)).toEqual([ZONA, ZONA, ZONA]);
    expect(["Etiquetas", "Transferencia tuya"].map(grupo)).toEqual([null, null]);
  });
  it("lo que te deben y lo ya cobrado, en la cuenta de Grupos", () => {
    expect(p.get("Por cobrar")).toMatchObject({ cobro: "por_cobrar", cuenta_de_sistema: true, tipo: "ajuste_de_saldo" });
    expect(p.get("Cobrado")).toMatchObject({ cobro: "cobrado", cuenta_de_sistema: true });
    expect(p.get("Gasto de grupo")).toMatchObject({ cobro: null, cuenta_de_sistema: false });
  });
});

describe("el resumen cuenta los registros de cada día (REG-32, REG-44)", () => {
  it("con los que no suman, y con los filtros puestos", async () => {
    const w = await montar([
      tx(1, "a", -10, "2026-10-02", "17:00", null),
      tx(2, "b", -20, "2026-10-02", "17:00", null),
      tx(3, "Transferencia", 500, "2026-10-03", "17:00", null, { balance_adjustment_type: "transfer", transfer_pair_id: PAR_SUELTO }),
      tx(4, "c", -5, "2027-01-15", "02:00", null, { local_day: null }),
    ]);
    const r = await leer<ResumenRegistros>(w, "/api/registros/resumen", { periodo: "todo" });
    expect(r.cuantos).toEqual({ "2026-10-02": 2, "2026-10-03": 1, "2027-01-14": 1 });
    expect(r.dias).toEqual({ "2026-10-02": 30, "2027-01-14": 5 });
    expect((await leer<ResumenRegistros>(w, "/api/registros/resumen", { periodo: "todo", nota: "b" })).cuantos).toEqual({ "2026-10-02": 1 });
  });
});
