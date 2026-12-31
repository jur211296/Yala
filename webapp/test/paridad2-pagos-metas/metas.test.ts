/** Metas: usar el dinero, decir de cuál salió, empezar con lo que hay, la TREA y el interés (PRE-39 a 43). Hoy es el 15 de enero de 2027 en Lima. */
import { describe, expect, it } from "vitest";
import { inicialRaw } from "../../src/worker/escrituraPlanificacion";
import { abrir, AHORA, AHORROS, BCP, CAT, FALLO, lima, META, meta, PRESUPUESTO, registro, SUB, TX, WISE, type Fila, type Nube } from "./nube";

const metas = (n: Nube) => n.leer("/api/metas");
const laMeta = async (n: Nube, id: string) => (await metas(n)).metas.find((m: Fila) => m.id === id);
const gastado = async (n: Nube) => {
  const r = await n.leer("/api/presupuestos");
  return (r.presupuestos ?? r).find((p: Fila) => p.id === PRESUPUESTO).gastado;
};
const MAY = AHORROS.toUpperCase();
/** «Viaje» 2,000 y «Auto» 500 en Ahorros, y un gasto que la dejó S/ 500 por debajo. */
const conBaja = { sembrarMas: (sb: any, ana: any) => {
  sb.seed("savings_goals", ana, [meta(META.auto, "Auto", 9000, { sort_order: 1, initial_allocations_raw: JSON.stringify({ [MAY]: 50_000 }) })]);
  sb.seed("tx_items", ana, [registro(TX.abono, "2027-01-14", -1000, "Emergencia", { account_ref: AHORROS })]);
} };

describe("usar el dinero de una meta (PRE-39)", () => {
  it("un pasaje de S/ 800: la meta baja de 2,000 a 1,200 y el presupuesto no se mueve", async () => {
    const n = await abrir();
    const antes = await gastado(n);
    const [estado, r] = await n.pedir("/api/metas/usar", { id: META.viaje, cuenta: AHORROS, importe: 800, fecha: "2027-01-15", nota: "Pasajes", subcategoria: SUB.viajes });
    expect(estado).toBe(201);
    expect(n.fila("tx_items", r.id)).toMatchObject({ amount: -800, account_ref: AHORROS, currency_code: "PEN", note: "Pasajes", subcategory_ref: SUB.viajes, category_ref: CAT.casa, meta_ref: `uso:${META.viaje.toUpperCase()}`, local_day: "2027-01-15" });
    const m = await laMeta(n, META.viaje);
    expect(m.actual).toBe(1200);
    expect(m.movimientos[0]).toMatchObject({ tipo: "usar", monto: -800, cuenta: "Ahorros" });
    expect(await gastado(n)).toBe(antes);
    // El mismo gasto, registrado por separado, sí cuenta.
    await n.pedir("/api/movimientos/crear", { tipo: "gasto", importe: 800, cuenta: AHORROS, fecha: "2027-01-15", nota: "Pasajes", subcategoria: SUB.viajes });
    expect(await gastado(n)).toBe(antes + 800);
  });

  it("sin descripción lleva el nombre de la meta, y sin categoría también vale", async () => {
    const n = await abrir();
    const [, r] = await n.pedir("/api/metas/usar", { id: META.viaje, cuenta: AHORROS, importe: 10, fecha: "2027-01-10", nota: "  " });
    expect(n.fila("tx_items", r.id)).toMatchObject({ note: "Viaje", subcategory_ref: null, category_ref: null });
  });

  it("no pasa de lo que la meta tiene ahí, ni de hoy, ni sale de otra cuenta", async () => {
    const n = await abrir();
    const base = { id: META.viaje, cuenta: AHORROS, importe: 800, fecha: "2027-01-15" };
    expect(await n.pedir("/api/metas/usar", { ...base, importe: 2000.01 })).toEqual([400, { error: "entrada", campo: "monto_tope" }]);
    expect(await n.pedir("/api/metas/usar", { ...base, fecha: "2027-01-16" })).toEqual([400, { error: "entrada", campo: "fecha" }]);
    expect(await n.pedir("/api/metas/usar", { ...base, cuenta: BCP })).toEqual([400, { error: "entrada", campo: "cuenta" }]);
    expect(await n.pedir("/api/metas/usar", { ...base, importe: 0 })).toEqual([400, { error: "entrada", campo: "importe" }]);
    expect((await n.pedir("/api/metas/usar", { ...base, id: TX.sueldo }))[0]).toBe(404);
    // Un registro de siempre sigue pidiendo categoría.
    expect(await n.pedir("/api/movimientos/crear", { tipo: "gasto", importe: 1, cuenta: BCP, fecha: "2027-01-15" })).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
  });
});

describe("empezar con lo que ya tienes (PRE-40)", () => {
  const nueva = { nombre: "Auto", objetivo: 20000, mensual: 300, cuentas: [BCP], fecha: null, color: "#0E9F8A" };

  it("cuánto hay para apartar: lo sin asignar o, sin metas, su saldo de hoy", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => sb.seed("tx_items", ana, [registro(TX.nov, "2027-02-01", -999, "Aún no llega")]) });
    const { cuentas } = await n.leer("/api/metas/disponible");
    // BCP: 4,000 − 44.90 − 118.50 − 120 − 500.
    expect(cuentas).toEqual(expect.arrayContaining([{ id: AHORROS, divisa: "PEN", disponible: 1000, en_usd: 0.25 }, { id: BCP, divisa: "PEN", disponible: 3216.6, en_usd: 0.25 }, { id: WISE, divisa: "USD", disponible: 0, en_usd: 1 }]));
  });

  it("arranca en S/ 3,000 y el ritmo sigue en S/ 300, también al mes siguiente", async () => {
    const n = await abrir();
    const [estado, r] = await n.pedir("/api/metas/guardar", { ...nueva, inicial: { [BCP]: 3000 } });
    expect(estado).toBe(201);
    expect(n.fila("savings_goals", r.id).initial_allocations_raw).toBe(`{"${BCP.toUpperCase()}":300000}`);
    expect(await laMeta(n, r.id)).toMatchObject({ actual: 3000, ritmo: 300 });

    const enFebrero = async (cambios: object) => {
      const f = await abrir({ ahoraMs: AHORA + 31 * 86_400_000, sembrarMas: (sb, ana) => {
        sb.seed("savings_goals", ana, [meta(META.auto, "Auto", 20000, { sort_order: 1, account_ids_raw: BCP.toUpperCase(), monthly_amount: 300, created_at: "2027-01-01T12:00:00.000Z", ...cambios })]);
      } });
      return laMeta(f, META.auto);
    };
    // Entró un sueldo el 2 de enero: la meta recibió sus 300 del mes.
    expect((await enFebrero({ initial_allocations_raw: inicialRaw(new Map([[BCP, 300_000]])) })).ritmo).toBe(300);
    const aMano = JSON.stringify([{ cuenta: BCP.toUpperCase(), fecha: AHORA / 1000, monto: 300_000, tipo: "agregar" }]);
    expect((await enFebrero({ movements_raw: aMano })).ritmo).toBe(3300);
  });

  it("no aparta más de lo que hay ni de una cuenta que no es suya; sin apartar, nace en cero", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/metas/guardar", { ...nueva, inicial: { [BCP]: 3216.61 } })).toEqual([400, { error: "entrada", campo: "inicial_tope" }]);
    expect(await n.pedir("/api/metas/guardar", { ...nueva, inicial: { [AHORROS]: 10 } })).toEqual([400, { error: "entrada", campo: "inicial" }]);
    const [, r] = await n.pedir("/api/metas/guardar", { ...nueva, inicial: { [BCP]: 0 } });
    expect(n.fila("savings_goals", r.id).initial_allocations_raw).toBe("");
  });
});

describe("de qué meta salió (PRE-41)", () => {
  it("la cuenta bajó S/ 500 de más: sale de la meta elegida y el aviso se va", async () => {
    const n = await abrir(conBaja);
    expect((await metas(n)).baja).toEqual({ cuenta: AHORROS, divisa: "PEN", faltan: 500 });
    expect(await n.pedir("/api/metas/salio", { id: META.viaje, cuenta: AHORROS })).toEqual([200, { id: META.viaje, descontado: 500 }]);
    expect(JSON.parse(n.fila("savings_goals", META.viaje).movements_raw)).toEqual([{ cuenta: MAY, fecha: AHORA / 1000, monto: -50_000, tipo: "baja" }]);
    const d = await metas(n);
    expect(d.baja).toBeNull();
    expect(d.metas.map((m: Fila) => m.actual)).toEqual([1500, 500]);
    expect(await n.pedir("/api/metas/salio", { id: META.viaje, cuenta: AHORROS })).toEqual([400, { error: "entrada", campo: "cuenta" }]);
  });

  it("si la meta tiene menos, sale lo que tiene y falta el resto", async () => {
    const n = await abrir(conBaja);
    n.fila("tx_items", TX.abono).amount = -1200;
    expect((await n.pedir("/api/metas/salio", { id: META.auto, cuenta: AHORROS }))[1]).toMatchObject({ descontado: 500 });
    expect((await metas(n)).baja.faltan).toBe(200);
  });
});

describe("la TREA y los intereses (PRE-43)", () => {
  it("guarda la TREA y el vencimiento del plazo, y los quita", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/metas/tasa", { cuenta: AHORROS, trea: 0.045, vence: "2027-06-30" }))[0]).toBe(200);
    expect(n.fila("accounts", AHORROS)).toMatchObject({ annual_yield_rate: 0.045, term_deposit_maturity: lima("2027-06-30") });
    expect((await metas(n)).cuentas[0]).toMatchObject({ trea: 0.045, vence: "2027-06-30" });
    await n.pedir("/api/metas/tasa", { cuenta: AHORROS, trea: null, vence: null });
    expect((await metas(n)).cuentas[0]).toMatchObject({ trea: null, vence: null });
    expect(await n.pedir("/api/metas/tasa", { cuenta: AHORROS, trea: -1, vence: null })).toEqual([400, { error: "entrada", campo: "trea" }]);
    expect(await n.pedir("/api/metas/tasa", { cuenta: AHORROS, trea: 0.04 })).toEqual([400, { error: "entrada", campo: "vence" }]);
  });

  it("un interés de S/ 30 entra en la cuenta y se reparte por lo que cada meta tiene ahí", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => sb.seed("savings_goals", ana, [meta(META.auto, "Auto", 9000, { sort_order: 1, initial_allocations_raw: JSON.stringify({ [MAY]: 50_000 }) })]) });
    const [estado, r] = await n.pedir("/api/metas/interes", { cuenta: AHORROS, importe: 30, nota: "Intereses" });
    expect(estado).toBe(201);
    expect(n.fila("tx_items", r.id)).toMatchObject({ amount: 30, note: "Intereses", account_ref: AHORROS, meta_ref: "interes", subcategory_ref: null });
    // En la cuenta hay 3,000: Viaje 2,000, Auto 500 y 500 sin asignar.
    const d = await metas(n);
    expect(d.metas.map((m: Fila) => m.actual)).toEqual([2020, 505]);
    expect(d.sin_asignar.monto).toBe(505);
  });

  it("si una meta no se guarda, no queda nada a medias", async () => {
    const n = await abrir({ sembrarMas: (sb, ana) => sb.seed("savings_goals", ana, [meta(META.auto, "Auto", 9000, { sort_order: 1, initial_allocations_raw: JSON.stringify({ [MAY]: 50_000 }) })]) });
    n.forzar("web_upsert_savings_goal", (a) => (a.p_sync_id === META.auto ? FALLO() : undefined));
    expect((await n.pedir("/api/metas/interes", { cuenta: AHORROS, importe: 30, nota: "Intereses" }))[0]).toBe(409);
    expect(n.vivas("tx_items").some((t) => t.meta_ref === "interes")).toBe(false);
    expect(n.fila("savings_goals", META.viaje).movements_raw).toBe("");
  });

  it("una meta con movimientos que no se leen no se reescribe", async () => {
    const n = await abrir(conBaja);
    n.fila("savings_goals", META.viaje).movements_raw = "{roto";
    expect((await n.pedir("/api/metas/salio", { id: META.viaje, cuenta: AHORROS }))[0]).toBe(403);
    expect((await n.pedir("/api/metas/interes", { cuenta: AHORROS, importe: 30, nota: "x" }))[0]).toBe(403);
    expect(n.vivas("tx_items").some((t) => t.meta_ref === "interes")).toBe(false);
  });
});
