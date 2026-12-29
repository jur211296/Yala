/**
 * Conciliar en la web sin duplicar gastos (YAL-822): los ejemplos de los tickets `paridad-conciliar-sin-duplicar-1` y `-2`. El
 * motor es el port de `ConciliadorMotor`: los mismos casos, en la app, en `YalaTests/ParidadImportarConciliar`.
 */
import { describe, expect, it } from "vitest";
import {
  avisaSignos,
  canonico,
  claveDePar,
  conciliar,
  contarPreguntas,
  cuadra,
  deshacerUltima,
  diasHabiles,
  faltasPorDia,
  lotesDeAplicar,
  responder,
  saldoFinal,
  sugerirSubcategoria,
  type FilaBanco,
  type RegistroYala,
  type Respuesta,
} from "../../src/client/app/conciliadorMotor";
import { ajusteQueCompenso } from "../../src/worker/conciliador";
import { d1, montar, plano, post, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";
import type { FakeSupabase, TestUser } from "../fakes";

const periodo = { desde: "2026-11-01", hasta: "2026-11-30" };
const fila = (id: number, dia: string, monto: number, crudo: string, mas: Partial<FilaBanco> = {}): FilaBanco => ({ id, dia, monto, nombre: crudo, crudo, moneda: null, ...mas });
const reg = (id: string, dia: string, monto: number, nombre: string, mas: Partial<RegistroYala> = {}): RegistroYala => ({ id, dia, monto, nombre, ...mas });
const comparar = (banco: FilaBanco[], yala: RegistroYala[], previos: RegistroYala[] = [], saldoInicial = 1000) => conciliar({ banco, yala, previos, periodo, monedaCuenta: "PEN", saldoInicial });
const dicho = (...xs: [number, string, Respuesta][]) => new Map(xs.map(([b, y, v]) => [claveDePar(b, y), v]));
const todo = (r: ReturnType<typeof comparar>) => ({ faltan: new Set(r.faltan.map((f) => f.id)), corregidos: new Set(r.montoDistinto.map((m) => m.banco.id)) });

describe("CTA-01 · el gasto del viernes que el banco cobra el lunes", () => {
  it("Wong S/ 50, viernes 6 y lunes 9: coincide solo y el saldo queda en S/ 950", () => {
    const r = comparar([fila(0, "2026-11-09", -50, "WONG SAN ISIDRO")], [reg("y", "2026-11-06", -50, "Wong")]);
    expect(r.coinciden.map((p) => p.yala.id)).toEqual(["y"]);
    expect([r.faltan, r.soloEnYala, r.posibles]).toEqual([[], [], []]);
    expect(saldoFinal(r, todo(r))).toBe(950);
    expect(r.saldoBanco).toBe(950);
  });

  it("los días hábiles", () => {
    expect(diasHabiles("2026-11-06", "2026-11-09")).toBe(1);
    expect(diasHabiles("2026-11-03", "2026-11-06")).toBe(3);
    expect(diasHabiles("2026-11-06", "2026-11-06")).toBe(0);
  });

  it("entre semana, o con otro nombre, no se da por hecho: se pregunta y no falta ni está solo en Yala", () => {
    const entreSemana = comparar([fila(0, "2026-11-06", -50, "WONG")], [reg("y", "2026-11-03", -50, "Wong")]);
    const otroNombre = comparar([fila(0, "2026-11-09", -50, "CENCOSUD RETAIL")], [reg("y", "2026-11-06", -50, "Mercado")]);
    for (const r of [entreSemana, otroNombre]) {
      expect(r.posibles.map((p) => [p.banco.id, p.yala.id, p.motivo.dias])).toEqual([[0, "y", 3]]);
      expect([r.coinciden, r.faltan, r.soloEnYala]).toEqual([[], [], []]);
    }
    // Con dos parejas posibles tampoco se adivina.
    const dos = comparar([fila(0, "2026-11-09", -50, "WONG")], [reg("a", "2026-11-06", -50, "Wong"), reg("b", "2026-11-05", -50, "Wong")]);
    expect(dos.coinciden).toEqual([]);
    expect(dos.posibles).toHaveLength(1);
  });

  it("si la persona ya enlazó ese texto del banco, coincide aunque el nombre no se parezca", () => {
    const r = comparar([fila(0, "2026-11-09", -50, "CENCOSUD RETAIL", { aprendida: "sub" })], [reg("y", "2026-11-06", -50, "Mercado", { subcategoria: "sub" })]);
    expect(r.coinciden.map((p) => p.otroNombre)).toEqual([true]);
  });

  it("un cobro de intermediario con casi el mismo monto se pregunta si es el único que encaja", () => {
    const r = comparar([fila(0, "2026-11-12", -35, "RAPPI*LIMA")], [reg("y", "2026-11-11", -32, "Cena con Ana")]);
    expect(r.posibles[0]!.motivo).toEqual({ dias: 1, otroNombre: true, intermediario: true, deMas: 3 });
    expect(comparar([fila(0, "2026-11-12", -50, "RAPPI*LIMA")], [reg("y", "2026-11-11", -32, "Cena")]).posibles).toEqual([]);
  });

  const r = comparar([fila(0, "2026-11-12", -35, "RAPPI*LIMA")], [reg("y", "2026-11-11", -32, "Cena con Ana")]);

  it("«Sí, es el mismo»: coincide, toma el monto del banco y cuadra", () => {
    const si = responder(dicho([0, "y", "mismo"]), r);
    expect(si.coinciden[0]).toMatchObject({ otroNombre: true, tomaMontoDelBanco: true });
    expect([si.faltan, si.soloEnYala, si.posibles]).toEqual([[], [], []]);
    expect([saldoFinal(si, todo(si)), si.saldoBanco]).toEqual([965, 965]);
    expect(contarPreguntas(r, si, dicho([0, "y", "mismo"]))).toEqual({ total: 1, contestadas: 1, iguales: 1, aparte: 0 });
  });

  it("«No, agregar aparte»: falta en Yala y el registro queda solo; deshacer vuelve a preguntar", () => {
    const no = responder(dicho([0, "y", "aparte"]), r);
    expect([no.faltan.map((f) => f.id), no.soloEnYala.map((y) => y.id), no.posibles]).toEqual([[0], ["y"], []]);
    expect(responder(deshacerUltima(r, dicho([0, "y", "aparte"])), r)).toEqual({ ...r });
  });

  it("un «No» no da el cobro por nuevo mientras quede otro registro igual, y no le quita el suyo a un «Sí»", () => {
    const dos = comparar([fila(0, "2026-11-09", -50, "WONG"), fila(1, "2026-11-09", -50, "WONG")], [reg("a", "2026-11-05", -50, "Mercado"), reg("b", "2026-11-05", -50, "Mercado")]);
    expect(dos.posibles).toHaveLength(2);
    const [p] = dos.posibles;
    const otra = responder(dicho([p!.banco.id, p!.yala.id, "aparte"], [1 - p!.banco.id, p!.yala.id === "a" ? "b" : "a", "mismo"]), dos);
    expect(otra.coinciden).toHaveLength(1);
    expect(otra.faltan.map((f) => f.id)).toEqual([p!.banco.id]);
  });

  it("un gasto del 30 de octubre que el banco cobra el 2 de noviembre: se pregunta y no se cuenta dos veces", () => {
    const antes = comparar([fila(0, "2026-11-02", -50, "WONG")], [], [reg("p", "2026-10-30", -50, "Wong")], 950);
    expect(antes.posibles.map((p) => p.previo)).toEqual([true]);
    expect(cuadra(antes.saldoYala, antes.saldoBanco)).toBe(true);
    const si = responder(dicho([0, "p", "mismo"]), antes);
    expect([si.saldoYala, si.saldoBanco]).toEqual([950, 950]);
    const no = responder(dicho([0, "p", "aparte"]), antes);
    expect([saldoFinal(no, todo(no)), no.saldoBanco]).toEqual([900, 900]);
  });

  it("si el mes anterior se cerró con «Ajustar», el «Sí» deshace esa parte del ajuste y cuadra", () => {
    // Octubre se cerró en 1,000 con un ajuste de +50 que compensaba a Wong.
    const antes = comparar([fila(0, "2026-11-02", -50, "WONG")], [], [reg("p", "2026-10-30", -50, "Wong", { ajuste_cierre: "aj" })], 1000);
    const si = responder(dicho([0, "p", "mismo"]), antes);
    expect(si.coinciden[0]!.deshaceAjuste).toBe("aj");
    expect([si.saldoYala, si.saldoBanco]).toEqual([950, 950]);
  });

  it("el monto de una transferencia o de un gasto de grupo no se toca con un «Sí»", () => {
    const x = comparar([fila(0, "2026-11-12", -35, "RAPPI*LIMA")], [reg("y", "2026-11-11", -32, "Cena", { fijo: true })]);
    const si = responder(dicho([0, "y", "mismo"]), x);
    expect(si.coinciden[0]!.tomaMontoDelBanco).toBeUndefined();
    expect(si.saldoYala).toBe(968);
  });
});

describe("CTA-02 · el monto que se propone es el del banco", () => {
  it("Wong S/ 50 en Yala y S/ 55 en el banco: aceptando lo propuesto, S/ 945 y cuadra", () => {
    const r = comparar([fila(0, "2026-11-06", -55, "WONG")], [reg("y", "2026-11-06", -50, "Wong")]);
    expect(r.montoDistinto).toHaveLength(1);
    expect([saldoFinal(r, todo(r)), r.saldoBanco]).toEqual([945, 945]);
  });
});

describe("CTA-04 · la categoría que se sugiere", () => {
  const TAXI = "s-taxi";
  const SUELDO = "s-sueldo";
  const gasto = (s: string) => s !== SUELDO;
  const a = { comercios: [["Uber viaje a casa", TAXI], ["Tambo", "s-super"], ["uber", "s-comida"], ["Empresa SAC", SUELDO]] as [string, string][], memoria: [["CENCOSUD RETAIL", "s-super"]] as [string, string][] };

  it("primero lo que ya aprendió, después el mismo nombre y después el más reciente que se parezca; solo del lado del monto", () => {
    expect(sugerirSubcategoria(fila(0, "2026-11-01", -9, "DP*Cencosud Retail #12".replace(" #12", "")), a, gasto)).toBe("s-super");
    expect(sugerirSubcategoria(fila(0, "2026-11-01", -9, "UBER"), a, gasto)).toBe("s-comida");
    expect(sugerirSubcategoria(fila(0, "2026-11-01", -9, "UBER TRIP LIMA"), a, gasto)).toBe(TAXI);
    expect(sugerirSubcategoria(fila(0, "2026-11-01", 900, "HABERES EMPRESA SAC"), a, (s) => !gasto(s))).toBe(SUELDO);
    expect(sugerirSubcategoria(fila(0, "2026-11-01", -9, "BOTICAS PERU"), a, gasto)).toBeNull();
  });

  it("el nombre canónico es el de la app", () => {
    expect(canonico("DP*Starbucks Coffee #123")).toBe("STARBUCKS COFFEE 123");
    expect(canonico("  Café   Ñandú  ")).toBe("CAFÉ ÑANDÚ");
  });

  it("cada faltante viaja con su subcategoría; los nombres y los ajustes, en sus lotes", () => {
    const filas = [fila(0, "2026-11-01", -9, "UBER"), fila(1, "2026-11-02", -5, "PAN")];
    expect(lotesDeAplicar("L", filas, [], (b) => `id${b.id}`, (b) => (b.id === 0 ? TAXI : null), [["n", "UBER", TAXI]], [["aj", "p"]])).toEqual([
      { linea: "L", subs: [TAXI], crear: [["id0", "2026-11-01", -9, "UBER", 0], ["id1", "2026-11-02", -5, "PAN", -1]] },
      { linea: "L", deshacer: [["aj", "p"]] },
      { linea: "L", aprender: [["n", "UBER", TAXI]] },
    ]);
  });
});

describe("CTA-15 · los signos de una tarjeta al revés", () => {
  it("avisa por encima del 80 % de ingresos, en el documento o en una página, y solo en tarjetas", () => {
    expect(avisaSignos(true, [[1, 2, 3, 4, 5]])).toBe(true);
    expect(avisaSignos(false, [[1, 2, 3, 4, 5]])).toBe(false);
    expect(avisaSignos(true, [[1, 2, 3, 4]])).toBe(false);
    expect(avisaSignos(true, [[1, 2, 3, 4, -5]])).toBe(false);
    expect(avisaSignos(true, [[-1, -2, -3, -4, -5, -6], [1, 2, 3, 4, 5]])).toBe(true);
  });
});

describe("CTA-16 · lo que falta, por día", () => {
  it("en orden, con el total de cada día", () => {
    const dias = faltasPorDia([fila(2, "2026-11-14", -22, "B"), fila(0, "2026-11-02", 0.1, "A"), fila(1, "2026-11-14", -18.5, "C"), fila(3, "2026-11-02", 0.2, "D")]);
    expect(dias.map((d) => [d.dia, d.filas.length, d.total])).toEqual([["2026-11-02", 2, 0.3], ["2026-11-14", 2, -40.5]]);
  });
});

// ─── El Worker ──────────────────────────────────────────────────────────────────────────────────────────────────

const AHORA = 1_800_000_000_000;
const CUENTA = "aaaaaaaa-0000-4000-8000-000000000001";
const SUPER = "cccccccc-0000-4000-8000-000000000001";
const id = (n: number) => `dddddddd-0000-4000-8000-${String(n).padStart(12, "0")}`;
const tx = (n: number, date: string, amount: number, note: string, mas: Record<string, unknown> = {}) => ({
  sync_id: id(n), date: `${date}T17:00:00.000Z`, local_day: date, amount, note, currency_code: "PEN", account_ref: CUENTA, created_at: `${date}T18:00:00.000Z`, ...mas,
});

const sembrarCon = (ajuste: { amount: number; meta_ref: string | null }) => (sb: FakeSupabase, ana: TestUser): void => {
  sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
  sb.seed("accounts", ana, [{ sync_id: CUENTA, name: "BCP", currency_code: "PEN", type: "Cuenta bancaria", is_archived: false }]);
  sb.seed("categories", ana, [{ sync_id: "bbbbbbbb-0000-4000-8000-000000000001", name: "Comida", is_income: false }]);
  sb.seed("subcategories", ana, [{ sync_id: SUPER, name: "Supermercado", category_ref: "bbbbbbbb-0000-4000-8000-000000000001" }]);
  sb.seed("tx_items", ana, [
    tx(1, "2026-10-20", -20, "Tambo", { subcategory_ref: SUPER }),
    tx(2, "2026-10-30", -50, "Wong", { subcategory_ref: SUPER }),
    // «Ajustar» cerró octubre el 31 a mediodía, después de apuntar Wong.
    tx(3, "2026-10-31", ajuste.amount, "Ajuste", { balance_adjustment_type: "adjustment", created_at: "2026-11-01T10:00:00.000Z", meta_ref: ajuste.meta_ref }),
    tx(4, "2026-11-06", -32, "Cena", { transfer_pair_id: "X", balance_adjustment_type: "transfer" }),
  ]);
};
const sembrar = sembrarCon({ amount: 50, meta_ref: null });
const abrir = (responder?: (l: Llamada) => Response | undefined) => montar({ ahoraMs: AHORA, db: d1(), sembrar, ...(responder ? { responder } : {}) });

describe("analizar, en el Worker", () => {
  it("los registros de los 5 días de antes, con el ajuste que los compensó; los comercios y lo aprendido", async () => {
    const { browser } = await abrir((l) => (l.fn === "web_merchant_memory" ? Response.json([{ nombre: "CENCOSUD RETAIL", subcategoria: SUPER }]) : undefined));
    const a = (await (await post(browser, "/api/conciliador/analizar", { cuenta: CUENTA, periodo: "2026-11-10" })).json()) as { lineas: { previos: RegistroYala[]; registros: RegistroYala[] }[]; comercios: unknown; memoria: unknown; aprende: boolean };
    expect(a.lineas[0]!.previos).toEqual([{ id: id(2), dia: "2026-10-30", monto: -50, nombre: "Wong", subcategoria: SUPER, ajuste_cierre: id(3) }]);
    expect(a.lineas[0]!.registros).toMatchObject([{ id: id(4), fijo: true }]);
    expect(a.comercios).toEqual([["Wong", SUPER], ["Tambo", SUPER]]);
    expect([a.memoria, a.aprende]).toEqual([[["CENCOSUD RETAIL", SUPER]], true]);
  });

  it("sin web9_03 se concilia igual, sin aprender", async () => {
    const { browser } = await abrir((l) => (l.fn === "web_merchant_memory" ? Response.json({ code: "PGRST202" }, { status: 404 }) : undefined));
    expect(await (await post(browser, "/api/conciliador/analizar", { cuenta: CUENTA, periodo: "2026-11-10" })).json()).toMatchObject({ memoria: [], aprende: false });
  });

  it("qué ajuste compensó a un registro: el primero posterior que aún no se deshizo", () => {
    const creado = "2026-10-30T18:00:00.000Z";
    const a = (n: string, created_at: string, meta_ref: string | null = null) => ({ n, created_at, meta_ref });
    expect(ajusteQueCompenso(creado, [a("tarde", "2026-11-03T00:00:00Z"), a("primero", "2026-11-01T00:00:00Z"), a("antes", "2026-10-29T00:00:00Z")])?.n).toBe("primero");
    expect(ajusteQueCompenso(creado, [a("ya", "2026-11-01T00:00:00Z", `conciliado:${Date.parse(creado)}`)])).toBeUndefined();
    expect(ajusteQueCompenso(null, [a("x", "2026-11-01T00:00:00Z")])).toBeUndefined();
  });
});

describe("aplicar, en el Worker", () => {
  it("lo que falta entra con su categoría y el nombre del banco se aprende", async () => {
    const { browser, llamadas } = await abrir((l) => (l.fn === "web_learn_merchants" ? Response.json({ aprendidos: 1 }) : undefined));
    const crear = await post(browser, "/api/conciliador/aplicar", { linea: CUENTA, subs: [SUPER], crear: [[id(50), "2026-11-14", -22, "TAMBO", 0]] });
    expect(await crear.json()).toMatchObject({ creados: 1, errores: 0 });
    expect(plano(llamadas[0]!.args.p_fields)).toMatchObject({ subcategory_ref: SUPER, amount: "-22.0000" });
    const aprender = await post(browser, "/api/conciliador/aplicar", { linea: CUENTA, aprender: [[id(60), "DP*Cencosud Retail", SUPER]] });
    expect(await aprender.json()).toMatchObject({ aprendidos: 1, errores: 0 });
    expect(llamadas[1]!.args.p_items).toEqual([{ id: id(60), nombre: "CENCOSUD RETAIL", crudo: "DP*Cencosud Retail", subcategoria: SUPER }]);
  });

  it("si la nube no puede aprender, no es un error de lo guardado", async () => {
    const { browser } = await abrir((l) => (l.fn === "web_learn_merchants" ? Response.json({ code: "PGRST202" }, { status: 404 }) : undefined));
    const r = await post(browser, "/api/conciliador/aplicar", { linea: CUENTA, aprender: [[id(60), "WONG", SUPER]] });
    expect([r.status, await r.json()]).toMatchObject([200, { aprendidos: 0, errores: 0 }]);
  });

  it("deshacer el ajuste del cierre: el que se queda en cero se borra", async () => {
    const { browser, llamadas } = await abrir();
    const r = await post(browser, "/api/conciliador/aplicar", { linea: CUENTA, deshacer: [[id(3), id(2)]] });
    expect(await r.json()).toMatchObject({ resultados: [{ id: id(2), estado: "deshecho" }], errores: 0 });
    expect(llamadas.map((l) => [l.fn, l.args.p_sync_id])).toEqual([["web_delete_tx_item", id(3)]]);
  });

  it("un ajuste que compensaba más cosas baja lo justo y apunta cuál, y reintentar no lo repite", async () => {
    const marca = `conciliado:${Date.parse("2026-10-30T18:00:00.000Z")}`;
    const una = await montar({ ahoraMs: AHORA, db: d1(), sembrar: sembrarCon({ amount: 80, meta_ref: null }) });
    await post(una.browser, "/api/conciliador/aplicar", { linea: CUENTA, deshacer: [[id(3), id(2)]] });
    expect(una.llamadas).toHaveLength(1);
    expect(plano(una.llamadas[0]!.args.p_fields)).toMatchObject({ amount: "30.0000", meta_ref: marca });
    const otra = await montar({ ahoraMs: AHORA, db: d1(), sembrar: sembrarCon({ amount: 80, meta_ref: marca }) });
    expect(await (await post(otra.browser, "/api/conciliador/aplicar", { linea: CUENTA, deshacer: [[id(3), id(2)]] })).json()).toMatchObject({ errores: 0 });
    expect(otra.llamadas).toEqual([]);
  });

  it("un lote mal hecho es 400", async () => {
    const { browser } = await abrir();
    for (const mal of [{ crear: [[id(50), "2026-11-14", -22, "X", 0]] }, { aprender: [["x", "WONG", SUPER]] }, { deshacer: [[id(1)]] }, { subs: [SUPER] }]) {
      expect((await post(browser, "/api/conciliador/aplicar", { linea: CUENTA, ...mal })).status).toBe(400);
    }
  });
});
