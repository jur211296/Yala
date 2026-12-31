/** YAL-916 en el Worker: pasar un gasto a cuotas, sus intereses y una parte del saldo inicial, sobre una nube que guarda. */
import { describe, expect, it } from "vitest";
import { WEB_RPCS_SALDO_EN_CUOTAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import { NOTAS_DE_CUOTAS } from "../../src/worker/notasDeCuotas";
import { NOMBRES_SEMILLA } from "../../src/worker/semillaCategorias";
import { abrir, ARCHIVADA, CAT, conflicto, gasto, saldoInicial, SIN_FECHAS, SUB, VISA, type Fila, type Nube } from "./nube";

const id = (n: number) => `dddddddd-0000-4000-8001-${String(n).padStart(12, "0")}`;
const LAPTOP = id(101);
const SALDO = id(102);
const cuando = (d: string) => `${d}T05:00:00.000Z`;
const enCuotas = (n: number, tea: number | null, primer: string, over: object = {}) => ({ installment_count: n, installment_annual_rate: tea, installment_first_due_date: cuando(primer), ...over });
const intereses = (n: Nube) => n.vivas("tx_items").filter((t) => String(t.meta_ref ?? "").startsWith("cuotaInteres:")).sort((a, b) => (a.date < b.date ? -1 : 1));
const resumen = (filas: Fila[]) => filas.map((t) => [t.local_day, t.amount]);
const saldos = (n: Nube) => n.vivas("tx_items").filter((t) => t.account_ref === VISA && t.balance_adjustment_type === "initial_balance");
const partes = (n: Nube) => n.vivas("tx_items").filter((t) => t.account_ref === VISA && t.balance_adjustment_type === "adjustment");
const debe = (n: Nube) => Math.round([...saldos(n), ...partes(n)].reduce((s, t) => s + Number(t.amount), 0) * 100) / 100;

describe("PAGO-59 y PAGO-60: pasar a cuotas un gasto ya guardado", () => {
  const compra = () => gasto(LAPTOP, "2026-12-05", 6000, "Laptop");
  it("la laptop de S/ 6,000: la compra es la misma y sale «La paso ahora»", async () => {
    const n = await abrir("2026-12-29", [compra()]);
    expect(await n.pedir("/api/cuotas/guardar", { id: LAPTOP, cuotas: 12, tea: 0, gracia: 0 })).toEqual([200, { id: LAPTOP, primer_pago: "2027-02-05" }]);
    expect(n.fila("tx_items", LAPTOP)).toMatchObject({ amount: -6000, note: "Laptop", installment_count: 12, installment_annual_rate: null, installment_first_due_date: cuando("2027-02-05") });
    expect(intereses(n)).toEqual([]);
    const { compras } = await n.leer("/api/cuotas");
    expect(JSON.stringify(compras)).toContain("Laptop");
  });
  it("«Ya iba en cuotas en el banco»: el 5 de enero; y editar cambia de una a otra", async () => {
    const n = await abrir("2026-12-29", [compra()]);
    const pedir = (base?: string) => n.pedir("/api/cuotas/guardar", { id: LAPTOP, cuotas: 12, tea: 0, gracia: 0, ...(base ? { base } : {}) });
    expect((await pedir("ya_iba"))[1].primer_pago).toBe("2027-01-05");
    // Sin decirlo, se queda la que tenía.
    expect((await pedir())[1]).toEqual({ id: LAPTOP, sin_cambios: true, primer_pago: "2027-01-05" });
    expect((await pedir("la_paso_ahora"))[1].primer_pago).toBe("2027-02-05");
    expect((await pedir("otra"))[0]).toBe(400);
  });
  it("no convierte un ingreso, un gasto de grupo, un ajuste ni uno que no es de tarjeta; y sin cuotas no hay nada que quitar", async () => {
    const n = await abrir("2026-12-29", [
      gasto(id(1), "2026-12-05", -50, "Reembolso"),
      gasto(id(2), "2026-12-05", 50, "Del grupo", { split_expense_id: "G-1" }),
      saldoInicial(id(3), "2026-12-05", 50),
      gasto(id(4), "2026-12-05", 50, "Traspaso", { balance_adjustment_type: "transfer", transfer_pair_id: "P" }),
      gasto(id(5), "2026-12-05", 50, "En efectivo", { account_ref: "aaaaaaaa-0000-4000-8000-000000000001" }),
      compra(),
    ]);
    for (const k of [1, 2, 3, 4, 5]) expect([k, (await n.pedir("/api/cuotas/guardar", { id: id(k), cuotas: 6 }))[0]]).toEqual([k, 403]);
    expect((await n.pedir("/api/cuotas/cerrar", { id: LAPTOP }))[0]).toBe(403);
    expect((await n.pedir("/api/cuotas/adelantar", { id: LAPTOP, cuotas: 1 }))[0]).toBe(403);
  });
});

describe("PAGO-63: los intereses los apunta también la web", () => {
  // Octubre, S/ 3,000 en 12 con TEA 45.5 %: el primer corte ya cerrado es el del 10 de octubre.
  const compra = (over: object = {}) => gasto(LAPTOP, "2026-10-05", 3000, "Refrigeradora", { category_ref: CAT.casa, subcategory_ref: SUB.servicios, ...over });
  const guardar = (n: Nube, over: object = {}) => n.pedir("/api/cuotas/guardar", { id: LAPTOP, cuotas: 12, tea: 0.455, gracia: 0, base: "ya_iba", idioma: "es", ...over });

  it("quedan en Registros y en el saldo, uno por corte cerrado, y volver a guardar no los repite", async () => {
    const n = await abrir("2026-12-31", [compra()]);
    expect((await guardar(n))[0]).toBe(200);
    const filas = intereses(n);
    expect(filas.map((t) => t.local_day)).toEqual(["2026-10-10", "2026-11-10", "2026-12-10"]);
    expect(filas[0]).toMatchObject({ account_ref: VISA, category_ref: CAT.casa, subcategory_ref: SUB.servicios, currency_code: "PEN", note: "Interés · Refrigeradora, cuota 1 de 12", meta_ref: `cuotaInteres:${Date.parse("2026-10-05T17:00:00Z")}:1` });
    expect(filas[0]!.installment_count ?? null).toBeNull();
    expect(filas.every((t) => Number(t.amount) < 0 && Number(t.amount_in_preferred_currency) === Number(t.amount))).toBe(true);
    const registros = JSON.stringify(await n.leer("/api/registros"));
    expect(registros).toContain("Interés · Refrigeradora, cuota 3 de 12");
    await guardar(n);
    expect(resumen(intereses(n))).toEqual(resumen(filas));
  });
  it("editar los corrige, adelantar quita el de la adelantada, quitar las cuotas los borra y volver a ponerlas los apunta", async () => {
    const n = await abrir("2026-12-31", [compra()]);
    await guardar(n);
    const antes = resumen(intereses(n));
    await guardar(n, { cuotas: 24 });
    expect(intereses(n)).toHaveLength(3);
    expect(resumen(intereses(n))).not.toEqual(antes);
    expect((await n.pedir("/api/cuotas/cerrar", { id: LAPTOP }))[1]).toEqual({ id: LAPTOP, quitada: true });
    expect(intereses(n)).toEqual([]);
    // La base no revive una fila borrada: van con otro id.
    n.forzar("web_upsert_tx_item", (a) => (n.fila("tx_items", a.p_sync_id)?.deleted ? Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 }) : undefined));
    expect((await guardar(n))[1]).toEqual({ id: LAPTOP, primer_pago: "2026-11-05" });
    expect(resumen(intereses(n))).toEqual(antes);
  });
  it("reconoce los del iPhone y no los duplica", async () => {
    const ms = Date.parse("2026-10-05T17:00:00Z");
    const n = await abrir("2026-12-31", [compra(), gasto(id(1), "2026-10-10", 1, "Interés", { meta_ref: `cuotaInteres:${ms + 1}:1` })]);
    await guardar(n);
    expect(intereses(n)).toHaveLength(3);
    expect(n.fila("tx_items", id(1)).amount).toBeLessThan(-90);
  });
  it("si uno falla, la compra queda guardada y lo dice; guardar otra vez lo pone", async () => {
    const n = await abrir("2026-12-31", [compra()]);
    n.forzar("web_upsert_tx_item", (a) => (a.p_sync_id === LAPTOP ? undefined : conflicto()));
    expect((await guardar(n))[1]).toEqual({ id: LAPTOP, primer_pago: "2026-11-05", intereses_pendientes: true });
    n.forzar("web_upsert_tx_item", null);
    expect((await guardar(n))[1]).toEqual({ id: LAPTOP, sin_cambios: true, primer_pago: "2026-11-05" });
    expect(intereses(n)).toHaveLength(3);
  });
  it("otra compra creada en el mismo instante: no se toca nada", async () => {
    const n = await abrir("2026-12-31", [compra(), gasto(id(2), "2026-10-05", 90, "Otra", enCuotas(3, 0.4, "2026-11-05"))]);
    expect((await guardar(n))[1]).toEqual({ id: LAPTOP, primer_pago: "2026-11-05" });
    expect(intereses(n)).toEqual([]);
  });
});

describe("PAGO-65: una parte del saldo inicial en cuotas", () => {
  const abrirCon = (filas = [saldoInicial(SALDO, "2026-09-01", 2500.1)], o = {}) => abrir("2026-12-31", filas, o);
  const pasar = (n: Nube, over: object = {}) => n.pedir("/api/cuotas/saldo/guardar", { tarjeta: VISA, monto: 1200, cuotas: 6, proxima: "2027-01-05", idioma: "es", ...over });

  it("la pasa, la cambia y la devuelve sin mover lo que debes", async () => {
    const n = await abrirCon();
    const [s, r] = await pasar(n);
    expect([s, r]).toEqual([201, { id: r.id, creada: true, saldo_inicial: -1300.1, en_cuotas: 1200 }]);
    expect(saldos(n)).toHaveLength(1);
    expect(partes(n)[0]).toMatchObject({ amount: -1200, installment_count: 6, installment_first_due_date: cuando("2027-01-05"), note: "Saldo inicial en cuotas", local_day: "2026-09-01" });
    const marca = /^saldoEnCuotas:AAAAAAAA-0000-4000-8000-000000000011:([0-9A-F]{8}):120000$/.exec(partes(n)[0]!.meta_ref)!;
    expect(saldos(n)[0]!.meta_ref).toBe(`saldoInicial:${marca[1]}=120000`);
    expect(debe(n)).toBe(-2500.1);

    expect((await n.pedir("/api/cuotas/saldo/guardar", { id: r.id, monto: 900, cuotas: 3, proxima: "2027-02-05" }))[1]).toMatchObject({ saldo_inicial: -1600.1, en_cuotas: 900 });
    expect(partes(n)[0]).toMatchObject({ amount: -900, installment_count: 3, meta_ref: `saldoEnCuotas:${VISA.toUpperCase()}:${marca[1]}:90000` });
    expect(debe(n)).toBe(-2500.1);

    expect((await n.pedir("/api/cuotas/saldo/devolver", { id: r.id }))[1]).toEqual({ id: r.id, devuelta: true, saldo_inicial: -2500.1 });
    expect(partes(n)).toEqual([]);
    expect(saldos(n)).toHaveLength(1);
    expect(saldos(n)[0]).toMatchObject({ amount: -2500.1, note: "Saldo inicial", created_at: "2026-09-01T17:00:00.000Z" });
    expect(saldos(n)[0]!.sync_id).not.toBe(SALDO);
    expect(saldos(n)[0]!.meta_ref).toMatch(new RegExp(`^saldoInicial:desempate=\\d+,v${marca[1]}=1,version=\\d+$`));
  });
  it("todo el saldo cabe; más, no", async () => {
    const n = await abrirCon();
    expect(await pasar(n, { monto: 2500.11 })).toMatchObject([400, { campo: "pasa" }]);
    expect((await pasar(n, { monto: 2500.1, cuotas: 1 }))[1]).toMatchObject({ saldo_inicial: 0, en_cuotas: 2500.1 });
    for (const mal of [{ monto: 0 }, { cuotas: 61 }, { cuotas: 2.5 }, { proxima: "2026-12-30" }, { proxima: "2027-02-31" }, { proxima: "2040-01-01" }, { tarjeta: "x" }]) expect([mal, (await pasar(n, mal))[0]]).toEqual([mal, 400]);
  });
  it("si el iPhone se adelantó, no escribe nada", async () => {
    const n = await abrirCon();
    n.forzar("web_split_initial_balance", conflicto);
    expect((await pasar(n))[0]).toBe(409);
    expect(debe(n)).toBe(-2500.1);
  });
  it("con el saldo inicial borrado, la parte devuelta pasa a serlo; y bajarla crea uno con la diferencia", async () => {
    const parte = gasto(id(7), "2026-09-01", 600, "Saldo inicial en cuotas", { balance_adjustment_type: "adjustment", ...enCuotas(6, null, "2027-01-05") });
    const n = await abrirCon([parte]);
    expect((await n.pedir("/api/cuotas/saldo/guardar", { id: id(7), monto: 400, cuotas: 6, proxima: "2027-01-05", idioma: "en" }))[1]).toMatchObject({ saldo_inicial: -200, en_cuotas: 400 });
    expect(saldos(n)[0]).toMatchObject({ amount: -200, note: NOMBRES_SEMILLA.en!["account.initialBalanceNote"] });
    expect(debe(n)).toBe(-600);
    const m = await abrirCon([{ ...parte }]);
    expect((await m.pedir("/api/cuotas/saldo/devolver", { id: id(7), idioma: "es" }))[1]).toMatchObject({ devuelta: true, saldo_inicial: -600 });
    expect(saldos(m)[0]).toMatchObject({ sync_id: id(7), amount: -600, installment_count: null, note: NOMBRES_SEMILLA.es!["account.initialBalanceNote"], meta_ref: null });
  });
  it("una parte no se edita como compra, ni una compra como parte; una archivada y dos saldos iniciales, tampoco", async () => {
    const n = await abrirCon([saldoInicial(SALDO, "2026-09-01", 500), saldoInicial(id(8), "2026-09-01", 500), saldoInicial(id(9), "2026-09-01", 100, { account_ref: ARCHIVADA }), gasto(LAPTOP, "2026-12-05", 90, "Zapatos", enCuotas(3, null, "2027-01-05"))]);
    expect((await pasar(n))[0]).toBe(409);
    expect((await pasar(n, { tarjeta: ARCHIVADA, monto: 50 }))[0]).toBe(403);
    expect((await pasar(n, { tarjeta: SIN_FECHAS }))[0]).toBe(404);
    expect((await n.pedir("/api/cuotas/saldo/devolver", { id: LAPTOP }))[0]).toBe(403);
  });
  it("sin web9_34 aplicada, dice que aún no está activado y no toca nada", async () => {
    const n = await abrirCon(undefined, { sin9_34: true });
    expect(await pasar(n)).toMatchObject([409, { error: "escritura_apagada" }]);
    expect(debe(n)).toBe(-2500.1);
  });
});

describe("lo que leen Registros y Cuotas", () => {
  const detalle = async (n: Nube, x: string) => (await n.leer(`/api/registros?id=${x}&detalle=1`)).detalle?.a_cuotas;
  it("qué se puede pasar a cuotas: un gasto suelto de la tarjeta, o parte de lo que debe su saldo inicial", async () => {
    const n = await abrir("2026-12-31", [
      gasto(LAPTOP, "2026-12-05", 6000, "Laptop"),
      saldoInicial(SALDO, "2026-09-01", 2500.1),
      gasto(id(1), "2026-12-05", 90, "Zapatos", enCuotas(3, null, "2027-01-05")),
      gasto(id(2), "2026-12-05", -90, "Reembolso"),
      gasto(id(3), "2026-12-05", 90, "En efectivo", { account_ref: "aaaaaaaa-0000-4000-8000-000000000001" }),
      gasto(id(4), "2026-12-05", 90, "De la archivada", { account_ref: ARCHIVADA }),
    ]);
    expect(await detalle(n, LAPTOP)).toEqual({ que: "compra", tarjeta: VISA, monto: 6000 });
    expect(await detalle(n, SALDO)).toEqual({ que: "saldo", tarjeta: VISA, monto: 2500.1 });
    for (const k of [1, 2, 3, 4]) expect([k, await detalle(n, id(k))]).toEqual([k, null]);
  });
  it("cada tarjeta trae su saldo inicial y lo que va en cuotas de él", async () => {
    const n = await abrir("2026-12-31", [saldoInicial(SALDO, "2026-09-01", 2500.1)]);
    await n.pedir("/api/cuotas/saldo/guardar", { tarjeta: VISA, monto: 1200, cuotas: 6, proxima: "2027-01-05" });
    const { tarjetas } = await n.leer("/api/cuotas");
    expect(tarjetas.find((x: Fila) => x.id === VISA)).toMatchObject({ corte: 10, pago: 5, saldo: { importe: -1300.1, en_cuotas: 1200 } });
    expect(tarjetas.find((x: Fila) => x.id === SIN_FECHAS).saldo).toEqual({ importe: 0, en_cuotas: 0 });
  });
});

it("las notas salen en los 16 idiomas, y la función está en la lista", () => {
  expect(Object.keys(NOTAS_DE_CUOTAS).sort()).toEqual(Object.keys(NOMBRES_SEMILLA).sort());
  for (const f of WEB_RPCS_SALDO_EN_CUOTAS) expect(WEB_RPCS_TODAS).toContain(f);
});
