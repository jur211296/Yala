/**
 * Editar todo lo que tiene un registro (YAL-849): los ejemplos del ticket, de la ruta a lo que queda guardado. Las reglas de
 * Grupos son las de `BridgedEditPolicyTests` de la app; las de la transferencia, las de `NewTransactionViewModel.saveTransfer`.
 */
import { describe, expect, it } from "vitest";
import type { DetalleRegistro } from "../../src/worker/lecturas/registros";
import { calcularParte, divisorDe } from "../../src/worker/miParte";
import { montar, post, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { AHORA, BCP, CAT, EFECTIVO, sembrar, SUB, T, TRABAJO, VIAJE, VIEJA, WISE } from "./datos";
import { nube } from "./nube";

const HOY = "2027-01-14";
async function abrir(sin9_09 = false) {
  let responder: ReturnType<typeof nube> | undefined;
  const m = await montar({ ahoraMs: AHORA, sembrar: (sb, ana) => (sembrar(sb, ana), (responder = nube(sb, sin9_09))), responder: (l) => responder?.(l) });
  m.supabase.readerTables.add("savings_goals");
  const fila = (id: string) => (m.supabase as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables.get("tx_items")!.find((t) => t.sync_id === id)!;
  return { ...m, fila };
}
const editar = async (m: Montaje, body: object) => {
  const r = await post(m.browser, "/api/movimientos/editar", body);
  return [r.status, await r.json()] as const;
};
const detalle = async (m: Montaje, id: string) => ((await (await m.browser.request(`/api/registros?id=${id}&detalle=1`)).json()) as { detalle: DetalleRegistro }).detalle;

describe("las etiquetas, la necesidad y «Mi parte» (REG-15)", () => {
  const cine = { id: T.viaje, tipo: "gasto", importe: 30, cuenta: BCP, subcategoria: SUB.otros, fecha: HOY };

  it("quita la etiqueta «viaje», puesta por error", async () => {
    const m = await abrir();
    expect((await detalle(m, T.viaje)).edicion).toMatchObject({ clase: "todo", etiquetas: [VIAJE], necesidad: "esencial" });
    expect((await editar(m, { ...cine, etiquetas: [] }))[0]).toBe(200);
    expect(m.fila(T.viaje)).toMatchObject({ tag_refs: [], amount: -30, need_override: "esencial" });
  });

  it("cambia la necesidad a mano, o vuelve a la de su categoría", async () => {
    const m = await abrir();
    expect((await editar(m, { ...cine, necesidad: "opcional" }))[0]).toBe(200);
    expect(m.fila(T.viaje).need_override).toBe("opcional");
    expect((await editar(m, { ...cine, necesidad: null }))[0]).toBe(200);
    expect(m.fila(T.viaje).need_override).toBeNull();
    expect(await editar(m, { ...cine, necesidad: "mucha" })).toEqual([400, { error: "entrada", campo: "necesidad" }]);
  });

  it("con otra categoría, la necesidad es la de la nueva, como en la app", async () => {
    const m = await abrir();
    expect((await editar(m, { ...cine, subcategoria: SUB.taxi }))[0]).toBe(200);
    expect(m.fila(T.viaje)).toMatchObject({ subcategory_ref: SUB.taxi, category_ref: CAT.transporte, need_override: null });
  });

  it("«Mi parte»: S/ 120 entre 4 son S/ 30, con el reparto entero; y se quita", async () => {
    const m = await abrir();
    expect((await editar(m, { ...cine, parte: { tipo: "equal", total: 120, valor: 4, de: null } }))[0]).toBe(200);
    expect(m.fila(T.viaje)).toMatchObject({ split_type: "equal", split_total_amount: 120, split_my_value: 4, split_divisor: 4 });
    expect((await detalle(m, T.viaje)).edicion.parte).toEqual({ tipo: "equal", total: 120, valor: 4, de: null });
    expect((await editar(m, { ...cine, parte: null }))[0]).toBe(200);
    expect(m.fila(T.viaje)).toMatchObject({ split_type: null, split_total_amount: null, split_my_value: null, split_divisor: null });
    expect((await editar(m, { ...cine, parte: { tipo: "percentage", total: 120, valor: 130, de: null } }))[0]).toBe(400);
    expect((await editar(m, { ...cine, parte: { tipo: "equal", total: 120, valor: 2.5, de: null } }))[0]).toBe(400);
  });

  it("cambiar solo el monto deja el reparto que tenía, como la app", async () => {
    const m = await abrir();
    expect((await editar(m, { id: T.miParte, tipo: "gasto", importe: 45, cuenta: BCP, subcategoria: SUB.otros, fecha: HOY }))[0]).toBe(200);
    expect(m.fila(T.miParte)).toMatchObject({ amount: -45, split_total_amount: 120, split_my_value: 3 });
  });

  it("la calculadora, con los casos de `SplitCalculatorTests`", () => {
    expect(calcularParte({ tipo: "percentage", total: 100, valor: 33.33, de: null })).toBe(33.33);
    expect(calcularParte({ tipo: "equal", total: 100, valor: 3, de: null })).toBe(33.33);
    expect(calcularParte({ tipo: "shares", total: 100, valor: 2, de: 5 })).toBe(40);
    expect(calcularParte({ tipo: "exact", total: 100, valor: 42.5, de: null })).toBe(42.5);
    expect(calcularParte({ tipo: "exact", total: 100, valor: 142, de: null })).toBeNull();
    expect(calcularParte({ tipo: "shares", total: 100, valor: 6, de: 5 })).toBeNull();
    expect(calcularParte({ tipo: "equal", total: 0, valor: 2, de: null })).toBeNull();
    expect(divisorDe({ tipo: "percentage", total: 100, valor: 50, de: null })).toBe(100);
    expect(divisorDe({ tipo: "exact", total: 100, valor: 50, de: null })).toBeNull();
  });
});

describe("clasificar un gasto de grupo (REG-17)", () => {
  it("el que pagaste tú: categoría, etiquetas y otra cuenta en la misma moneda", async () => {
    const m = await abrir();
    expect((await detalle(m, T.pagado)).edicion).toMatchObject({ clase: "pagado", receta: false, grupo: "SplitGroup-cusco" });
    expect((await editar(m, { id: T.pagado, tipo: "grupo", subcategoria: SUB.taxi, etiquetas: [VIAJE], cuenta: EFECTIVO }))[0]).toBe(200);
    expect(m.fila(T.pagado)).toMatchObject({ subcategory_ref: SUB.taxi, category_ref: CAT.transporte, tag_refs: [VIAJE], account_ref: EFECTIVO, amount: -90, note: "Hotel" });
    expect(await editar(m, { id: T.pagado, tipo: "grupo", cuenta: WISE })).toEqual([400, { error: "entrada", campo: "cuenta" }]);
  });

  it("tu parte de uno que pagó otro: categoría y etiquetas, pero no la cuenta", async () => {
    const m = await abrir();
    expect((await detalle(m, T.parte)).edicion.clase).toBe("parte");
    expect((await editar(m, { id: T.parte, tipo: "grupo", subcategoria: SUB.taxi }))[0]).toBe(200);
    expect(m.fila(T.parte).subcategory_ref).toBe(SUB.taxi);
    expect((await editar(m, { id: T.parte, tipo: "grupo", cuenta: BCP }))[0]).toBe(403);
  });

  it("un préstamo y un pago de grupo no se tocan; el monto, la fecha y la nota se cambian en el grupo", async () => {
    const m = await abrir();
    for (const id of [T.prestamo, T.pago]) {
      expect((await detalle(m, id)).edicion.clase).toBe("nada");
      expect((await editar(m, { id, tipo: "grupo", etiquetas: [VIAJE] }))[0]).toBe(403);
    }
    expect((await editar(m, { id: T.pagado, tipo: "grupo", importe: 10 }))[0]).toBe(403);
    expect((await editar(m, { id: T.pagado, tipo: "grupo", nota: "x" }))[0]).toBe(403);
  });

  it("con tu parte en líneas, la categoría sale de ellas; las etiquetas sí se cambian", async () => {
    const m = await abrir();
    expect((await detalle(m, T.receta)).edicion).toMatchObject({ clase: "pagado", receta: true });
    expect((await editar(m, { id: T.receta, tipo: "grupo", subcategoria: SUB.taxi }))[0]).toBe(403);
    expect((await editar(m, { id: T.receta, tipo: "grupo", etiquetas: [TRABAJO] }))[0]).toBe(200);
  });
});

describe("una transferencia entera (REG-16)", () => {
  const base = { id: T.sale, tipo: "transferencia", importe: 550, cuenta: BCP, cuenta_destino: EFECTIVO, fecha: HOY, nota_salida: "Transferencia a Efectivo", nota_entrada: "Transferencia de BCP" };

  it("S/ 550 eran S/ 500: cambian las dos patas de una vez", async () => {
    const m = await abrir();
    expect((await editar(m, { ...base, importe: 500 }))[0]).toBe(200);
    expect([m.fila(T.sale).amount, m.fila(T.entra).amount]).toEqual([-500, 500]);
    expect(m.llamadas.map((l) => l.fn)).toEqual(["web_records_contents", "web_edit_records"]);
    expect(m.fila(T.sale).note).toBe("Transferencia a Efectivo");
  });

  it("abierta desde la pata que entra, da lo mismo", async () => {
    const m = await abrir();
    expect((await editar(m, { ...base, id: T.entra, importe: 500, etiquetas: [VIAJE], nota: "Efectivo del mes" }))[0]).toBe(200);
    for (const id of [T.sale, T.entra]) expect(m.fila(id)).toMatchObject({ tag_refs: [VIAJE], note: "Efectivo del mes" });
  });

  it("a una cuenta en dólares: llega convertido con la tasa del día, y sin nota cada pata dice la suya", async () => {
    const m = await abrir();
    expect((await editar(m, { ...base, cuenta_destino: WISE, nota: "", nota_salida: "Transferencia a Wise" }))[0]).toBe(200);
    expect(m.fila(T.sale)).toMatchObject({ amount: -550, note: "Transferencia a Wise", account_ref: BCP });
    expect(m.fila(T.entra)).toMatchObject({ amount: 137.5, currency_code: "USD", account_ref: WISE, amount_in_preferred_currency: 550, exchange_rate: 4, note: "Transferencia de BCP" });
  });

  it("entre monedas distintas también se mueve de día, y manda lo que llegó", async () => {
    const m = await abrir();
    const r = await editar(m, { ...base, id: T.saleUsd, importe: 410, cuenta_destino: WISE, importe_destino: 101, fecha: "2027-01-13" });
    expect(r[0]).toBe(200);
    expect(m.fila(T.saleUsd)).toMatchObject({ amount: -410, local_day: "2027-01-13" });
    expect(m.fila(T.entraUsd)).toMatchObject({ amount: 101, local_day: "2027-01-13", note: "A Wise" });
  });

  it("sin cambios no escribe; a la misma cuenta o a una archivada, 400", async () => {
    const m = await abrir();
    expect(await editar(m, base)).toEqual([200, { id: T.sale, sin_cambios: true }]);
    expect(await editar(m, { ...base, cuenta_destino: BCP })).toEqual([400, { error: "entrada", campo: "cuenta_destino" }]);
    expect(await editar(m, { ...base, cuenta_destino: VIEJA })).toEqual([400, { error: "entrada", campo: "cuenta_destino" }]);
  });

  it("sin web9_09 aplicada: la nota y la fecha siguen; el monto dice que todavía no se puede", async () => {
    const m = await abrir(true);
    expect((await editar(m, { ...base, nota: "Caja", fecha: "2027-01-13" }))[0]).toBe(200);
    expect(m.fila(T.sale)).toMatchObject({ note: "Caja", local_day: "2027-01-13" });
    expect(m.fila(T.entra).local_day).toBe("2027-01-13");
    expect(await editar(m, { ...base, importe: 500, fecha: "2027-01-13" })).toEqual([403, { error: "no_permitido" }]);
    expect(await editar(m, { ...base, cuenta_destino: WISE })).toEqual([409, { error: "escritura_apagada" }]);
  });
});

describe("un ajuste de saldo (REG-18)", () => {
  it("cambian la nota, la fecha y el monto, y conserva su signo", async () => {
    const m = await abrir();
    expect((await detalle(m, T.ajuste)).edicion).toMatchObject({ clase: "ajuste", monto_en_su_cuenta: false });
    expect((await editar(m, { id: T.ajuste, tipo: "ajuste", importe: 8.5, nota: "Comisión", fecha: "2027-01-10" }))[0]).toBe(200);
    expect(m.fila(T.ajuste)).toMatchObject({ amount: -8.5, note: "Comisión", local_day: "2027-01-10", balance_adjustment_type: "adjustment" });
  });

  it("el saldo inicial de una tarjeta: la nota sí; el monto, desde su cuenta", async () => {
    const m = await abrir();
    expect((await detalle(m, T.inicialVisa)).edicion.monto_en_su_cuenta).toBe(true);
    expect((await editar(m, { id: T.inicialVisa, tipo: "ajuste", nota: "Deuda", fecha: HOY }))[0]).toBe(200);
    expect((await editar(m, { id: T.inicialVisa, tipo: "ajuste", importe: 800, fecha: HOY }))[0]).toBe(403);
  });

  it("un gasto no se edita como ajuste", async () => {
    const m = await abrir();
    expect(await editar(m, { id: T.otros1, tipo: "ajuste", importe: 8, fecha: HOY })).toEqual([400, { error: "entrada", campo: "tipo" }]);
  });
});

it("el detalle trae las dos patas de una transferencia y el grupo de un gasto (REG-45)", async () => {
  const m = await abrir();
  expect((await detalle(m, T.entraUsd)).edicion.transferencia).toEqual({
    sale: { id: T.saleUsd, cuenta: BCP, importe: 400, divisa: "PEN", nota: "A Wise" },
    entra: { id: T.entraUsd, cuenta: WISE, importe: 100, divisa: "USD", nota: "A Wise" },
  });
  expect((await detalle(m, T.parte)).edicion.grupo).toBe("SplitGroup-cusco");
});
