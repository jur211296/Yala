/** BAN-23 (YAL-832): «Quitar de aquí» y el aviso de gastos de grupo repetidos. */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { gruposQueFaltan, leerBandeja, leerQuitados, puedeFaltarSuGrupo, quitarDeAqui } from "../../src/client/app/bandejaDeGrupos";
import type { Borrador } from "../../src/worker/lecturas/bandeja";
import { contarRepetidos, vaAparte, type PataDeGrupo } from "../../src/worker/lecturas/bandejaRepetidos";
import { id, mov, mundo } from "./mundo";

const borrador = (nota: string, gasto: string | null, zona: string | null, o: object = {}) => ({
  sync_id: id(`borrador ${nota}`), note: nota, amount: -35, date: "2026-12-12T17:00:00Z", created_at: "2026-12-12T17:05:00Z", source_type_raw: "groupExpense", status_raw: "pending", evidence: null, needs_user_input: ["account"],
  account_ref: null, subcategory_ref: null, tag_refs: [], split_group_zone_id: zona, origin_group_name: "Viaje", origin_actor_name: "Luis", split_expense_id: gasto && id(gasto), opt_in_personal_only: false, ...o,
});
const TAXI = borrador("Taxi", "gasto taxi", "grupo-ajeno");
const CENA = borrador("Cena", "gasto cena", "grupo-mio");

describe("«Quitar de aquí»", () => {
  const g = globalThis as { localStorage?: unknown };
  beforeEach(() => {
    const m = new Map<string, string>();
    g.localStorage = { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v), removeItem: (k: string) => void m.delete(k) };
  });
  afterEach(() => {
    delete g.localStorage;
    vi.unstubAllGlobals();
  });
  /** La página, contra el Worker de verdad. */
  const pagina = async (o: Parameters<typeof mundo>[1]) => {
    const m = await mundo({}, o);
    vi.stubGlobal("fetch", (ruta: string) => m.browser.request(ruta));
    return m;
  };
  const notas = async () => (await leerBandeja<{ pendientes: Borrador[] }>()).pendientes.map((b) => b.note);

  it("solo se ofrece si su grupo no llega a la web; un préstamo con una persona sí llega", async () => {
    await pagina({ borradores: [TAXI, CENA], grupos: ["grupo-mio", "persona-luis"] });
    const { pendientes } = await leerBandeja<{ pendientes: Borrador[] }>();
    expect(pendientes.every(puedeFaltarSuGrupo)).toBe(true);
    expect([...(await gruposQueFaltan(["grupo-mio", "grupo-ajeno", "persona-luis"]))]).toEqual(["grupo-ajeno"]);
  });

  it("sale de la lista y del contador sin escribir nada; si el grupo llega, vuelve", async () => {
    const m = await pagina({ borradores: [TAXI, CENA], grupos: ["grupo-mio"] });
    const { pendientes } = await leerBandeja<{ pendientes: Borrador[] }>();
    quitarDeAqui(pendientes.find((b) => b.note === "Taxi")!);
    expect([...leerQuitados()]).toEqual([id("gasto taxi")]);
    expect(await notas()).toEqual(["Cena"]);
    expect(m.escrito).toEqual([]);
    await pagina({ borradores: [TAXI, CENA], grupos: ["grupo-mio", "grupo-ajeno"] });
    expect(await notas()).toHaveLength(2);
  });

  it("si no se puede leer Grupos, el grupo cuenta como presente", async () => {
    vi.stubGlobal("fetch", async () => Response.json({ error: "grupos_no_disponible" }, { status: 503 }));
    expect((await gruposQueFaltan(["grupo-ajeno"])).size).toBe(0);
  });

  it("sin web9_06 no se sabe el gasto: la Bandeja sale entera y no se ofrece", async () => {
    await pagina({ borradores: [TAXI, CENA], sinWeb906: true });
    const { pendientes } = await leerBandeja<{ pendientes: Borrador[] }>();
    expect(pendientes.map((b) => [b.note, b.gasto, puedeFaltarSuGrupo(b)])).toEqual(expect.arrayContaining([["Taxi", null, false], ["Cena", null, false]]));
  });
});

describe("gastos de grupo repetidos", () => {
  const prestamo = { split_expense_id: id("gasto cena"), category_ref: null, subcategory_ref: id("Préstamo a grupos") };

  it("la cena ya tiene su registro y dejó un borrador; su préstamo está dos veces", async () => {
    const { pedir } = await mundo({}, { borradores: [TAXI, CENA], movs: [mov("Cena, repetido", "2026-12-10", 100, "Grupos PEN", prestamo)] });
    expect(await pedir("/api/bandeja/repetidos")).toEqual({ borradores: 1, prestamos: 1 });
  });

  it("sin nada de más, ceros; sin web9_06 se cuentan solo los préstamos", async () => {
    expect(await (await mundo({}, { borradores: [TAXI] })).pedir("/api/bandeja/repetidos")).toEqual({ borradores: 0, prestamos: 0 });
    const { pedir } = await mundo({}, { borradores: [CENA], sinWeb906: true, movs: [mov("Cena, repetido", "2026-12-10", 100, "Grupos PEN", prestamo)] });
    expect(await pedir("/api/bandeja/repetidos")).toEqual({ borradores: 0, prestamos: 1 });
  });

  it("lo que la app no toca no se cuenta", () => {
    const pata = (cuenta: string | null, amount: number, o: Partial<PataDeGrupo> = {}): PataDeGrupo => ({ split_expense_id: "G", account_ref: cuenta, subcategory_ref: "loan", split_lines_raw: null, amount, currency_code: "PEN", ...o });
    const cuentas = new Map([["bcp", false], ["sis", true]]);
    const contar = (patas: PataDeGrupo[], b: object = {}) => contarRepetidos(patas, [{ sync_id: "b", split_expense_id: "g", opt_in_personal_only: false, needs_user_input: ["account"], ...b }], cuentas, (s) => s === "loan");
    expect(contar([pata("bcp", -10)])).toEqual({ borradores: 1, prestamos: 0 });
    // El «Sí, registrar» del puente apagado, el que ya no pide cuenta y la pata sin cuenta.
    expect(contar([pata("bcp", -10)], { opt_in_personal_only: true }).borradores).toBe(0);
    expect(contar([pata("bcp", -10)], { needs_user_input: ["subcategory"] }).borradores).toBe(0);
    expect(contar([pata(null, -10)]).borradores).toBe(0);
    // Con importes distintos no se adivina cuál es el viejo.
    expect(contar([pata("sis", 100), pata("sis", 100), pata("sis", 90)]).prestamos).toBe(0);
    expect(contar([pata("sis", 100), pata("sis", 100), pata("sis", 100)]).prestamos).toBe(2);
    // Las patas de una línea o las cobradas de una venta van aparte.
    const linea = JSON.stringify({ v: 1, of: id("línea") });
    expect(contar([pata("bcp", -10, { split_lines_raw: linea })]).borradores).toBe(0);
    expect([linea, JSON.stringify({ v: 1, k: "c", of: id("venta") }), JSON.stringify({ v: 2, of: "x" }), JSON.stringify({ v: 1, l: [] }), "no es json", null].map(vaAparte)).toEqual([true, true, true, false, false, false]);
  });
});
