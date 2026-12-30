/**
 * «Partir tu parte» de un gasto de grupo (REG-20). Los casos son los de `GroupSplitLinesRecipeTests` y
 * `GroupTransactionBridgeSplitLinesTests` de la app: lo que la web deja escrito es lo que el puente del iPhone espera encontrar.
 */
import { describe, expect, it } from "vitest";
import { escribirReceta, falta, leerReceta, marcaDe, sePuedeGuardar, type Linea, type ParaPartir } from "../../src/worker/recetaDeTuParte";
import { abrir, BCP, CAT, EFECTIVO, G, GRUPOS, pedir, SUB, SUB_TRANS, VIAJE, type Nube } from "./nube";

const L1 = "EEEEEEEE-1111-4000-8000-000000000001";
const L2 = "EEEEEEEE-1111-4000-8000-000000000002";
const gasto = (id: string, importe: number, subcategoria: string): Linea => ({ id, tipo: "gasto", importe, subcategoria, cuenta: null });
const recarga = (id: string, importe: number, cuenta: string): Linea => ({ id, tipo: "recarga", importe, subcategoria: null, cuenta });
const ver = async (m: Nube, id: string) => (await pedir(m, "/api/movimientos/partir/ver", { id }))[1].partir as ParaPartir | null;
const partir = (m: Nube, id: string, lineas: Linea[]) => pedir(m, "/api/movimientos/partir", { id, lineas });
const importes = (m: Nube, g: string) => m.familia(g).map((t) => t.amount);

describe("la receta", () => {
  it("se escribe igual que en la app: claves en orden y el monto como texto", () => {
    const lineas = [recarga(L1, 500, EFECTIVO), gasto(L2, 10.5, SUB.taxi)];
    expect(escribirReceta(lineas)).toBe(`{"l":[{"a":"500","d":"${EFECTIVO.toUpperCase()}","i":"${L1}","k":"t"},{"a":"10.5","i":"${L2}","k":"e","s":"${SUB.taxi.toUpperCase()}"}],"v":1}`);
    expect(leerReceta(escribirReceta(lineas))).toEqual({ tipo: "receta", lineas });
    expect(marcaDe(L1.toLowerCase())).toBe(`{"of":"${L1}","v":1}`);
  });

  it("un solo gasto no es una receta; una sola recarga sí", () => {
    expect(escribirReceta([gasto(L1, 10, SUB.taxi)])).toBeNull();
    expect(escribirReceta([recarga(L1, 10, EFECTIVO)])).not.toBeNull();
  });

  it("no adivina lo que no entiende ni pisa una versión posterior", () => {
    expect(leerReceta(null).tipo).toBe("nada");
    expect(leerReceta('{"v":2,"l":[]}').tipo).toBe("posterior");
    expect(leerReceta(`{"v":1,"of":"${L1}","k":"c"}`).tipo).toBe("posterior");
    expect(leerReceta('{"v":1,"l":[{"a":"1"}]}').tipo).toBe("ilegible");
    expect(leerReceta("x").tipo).toBe("ilegible");
  });

  it("cuadra en céntimos enteros y con los decimales de la divisa", () => {
    expect(falta([{ importe: 0.1 }, { importe: 0.2 }], 0.3, "PEN")).toBe(0);
    expect(falta([{ importe: 500 }], 510, "PEN")).toBe(10);
    expect(falta([{ importe: 170.33 }], 511 / 3, "PEN")).toBe(0);
    expect(falta([{ importe: 600 }], 510, "PEN")).toBe(-90);
    const p = { parte: 510, divisa: "PEN", destinos: [{ id: EFECTIVO, nombre: "" }] };
    expect(sePuedeGuardar([recarga(L1, 500, EFECTIVO), gasto(L2, 10, SUB.taxi)], p)).toBe(true);
    expect(sePuedeGuardar([recarga(L1, 500, BCP), gasto(L2, 10, SUB.taxi)], p)).toBe(false);
    expect(sePuedeGuardar([recarga(L1, 500, EFECTIVO), gasto(L1, 10, SUB.taxi)], p)).toBe(false);
    expect(sePuedeGuardar([recarga(L1, 500.005, EFECTIVO), gasto(L2, 9.995, SUB.taxi)], p)).toBe(false);
    expect(sePuedeGuardar([{ ...gasto(L1, 510, SUB.taxi), subcategoria: null }], p)).toBe(false);
  });
});

describe("pagó otro (Pía, S/ 510)", () => {
  it("abre con una línea por tu parte entera y su categoría, y ofrece solo cuentas en soles sin archivar", async () => {
    const p = (await ver(await abrir(), G.pia))!;
    expect(p).toMatchObject({ id: G.pia, nombre: "Recarga", total: 510, parte: 510, divisa: "PEN", pagasteTu: false, origen: "Grupos PEN", grupo: "SplitGroup-cusco", gasto: "pia-1" });
    expect(p.lineas).toMatchObject([{ tipo: "gasto", importe: 510, subcategoria: SUB.otros }]);
    expect(p.destinos.map((d) => d.nombre)).toEqual(["BCP", "Efectivo", "Visa"]);
  });

  it("500 pasan a Efectivo y 10 son de taxi: tres filas, tu parte sigue en 510", async () => {
    const m = await abrir();
    expect((await partir(m, G.pia, [recarga(L1, 500, EFECTIVO), gasto(L2, 10, SUB.taxi)]))[0]).toBe(200);
    const [sale, titular, entra] = m.familia("PIA-1");
    // El ancla es la primera de gasto: la pata de siempre vale 10 y lleva su categoría.
    expect(titular).toMatchObject({ sync_id: G.pia, amount: -10, subcategory_ref: SUB.taxi, category_ref: CAT.transporte, balance_adjustment_type: null, account_ref: GRUPOS, tag_refs: [VIAJE] });
    expect(leerReceta(titular!.split_lines_raw)).toMatchObject({ tipo: "receta" });
    expect(sale).toMatchObject({ amount: -500, account_ref: GRUPOS, split_expense_id: "PIA-1", split_group_zone_id: "SplitGroup-cusco", balance_adjustment_type: "transfer", transfer_pair_id: L1, split_lines_raw: marcaDe(L1), subcategory_ref: SUB_TRANS.sale, split_total_amount: 510, split_type: "equal", note: "Recarga", local_day: "2027-01-14" });
    expect(entra).toMatchObject({ amount: 500, account_ref: EFECTIVO, balance_adjustment_type: "transfer", transfer_pair_id: L1, split_lines_raw: marcaDe(L1), subcategory_ref: SUB_TRANS.entra });
    expect(entra!.split_expense_id ?? null).toBeNull();
    // En el detalle tu parte sigue siendo 510, con la recarga dentro.
    const d = (await (await m.browser.request(`/api/registros?id=${G.pia}&detalle=1`)).json()) as { detalle: { reparto: object } };
    expect(d.detalle.reparto).toEqual({ pagaste: null, tu_parte: 510, te_deben: null });
    // Se vuelve a abrir con sus líneas.
    expect((await ver(m, G.pia))!).toMatchObject({ parte: 510, lineas: [{ id: L1, tipo: "recarga", importe: 500, cuenta: EFECTIVO }, { id: L2, importe: 10 }] });
  });

  it("cambiar una línea actualiza su fila en el sitio, sin crear otra; volver a una sola las quita", async () => {
    const m = await abrir();
    await partir(m, G.pia, [recarga(L1, 500, EFECTIVO), gasto(L2, 10, SUB.taxi)]);
    const antes = m.familia("PIA-1").map((t) => t.sync_id);
    expect((await partir(m, G.pia, [recarga(L1, 400, BCP), gasto(L2, 110, SUB.taxi)]))[0]).toBe(200);
    expect(m.familia("PIA-1").map((t) => t.sync_id)).toEqual(antes);
    expect(importes(m, "PIA-1")).toEqual([-400, -110, 400]);
    expect(m.familia("PIA-1")[2]!.account_ref).toBe(BCP);
    expect((await partir(m, G.pia, [gasto(L2, 510, SUB.otros)]))[0]).toBe(200);
    expect(m.familia("PIA-1")).toMatchObject([{ sync_id: G.pia, amount: -510, split_lines_raw: null, subcategory_ref: SUB.otros }]);
  });

  it("solo recargas: la primera es la pata de siempre, y al volver a un gasto deja de serlo", async () => {
    const m = await abrir();
    expect((await partir(m, G.pia, [recarga(L1, 300, EFECTIVO), recarga(L2, 210, BCP)]))[0]).toBe(200);
    expect(m.fila(G.pia)).toMatchObject({ amount: -300, balance_adjustment_type: "transfer", transfer_pair_id: L1, subcategory_ref: SUB_TRANS.sale });
    expect(importes(m, "PIA-1")).toEqual([-300, -210, 210, 300]);
    expect((await ver(m, G.pia))!.lineas).toHaveLength(2);
    expect((await partir(m, G.pia, [gasto(L1, 510, SUB.taxi)]))[0]).toBe(200);
    expect(m.fila(G.pia)).toMatchObject({ amount: -510, balance_adjustment_type: null, transfer_pair_id: null, subcategory_ref: SUB.taxi });
    expect(importes(m, "PIA-1")).toEqual([-510]);
  });
});

describe("pagaste tú (S/ 100 entre dos)", () => {
  it("tu parte son 50; lo que pagaste sigue en 100 y el préstamo sube en la segunda línea", async () => {
    const m = await abrir();
    expect((await ver(m, G.super))!).toMatchObject({ nombre: "Súper", total: 100, parte: 50, pagasteTu: true, origen: "BCP" });
    expect((await ver(m, G.superPrestamo))!.id).toBe(G.super);
    expect((await ver(m, G.super))!.destinos.map((d) => d.nombre)).not.toContain("BCP");
    expect((await partir(m, G.super, [gasto(L1, 30, SUB.otros), gasto(L2, 20, SUB.taxi)]))[0]).toBe(200);
    expect(m.fila(G.super)).toMatchObject({ amount: -100, account_ref: BCP, subcategory_ref: SUB.otros, note: "Compras de la casa" });
    expect(m.fila(G.superPrestamo).amount).toBe(70);
    expect(importes(m, "SUPER-1")).toEqual([-100, -20, 70]);
    expect(m.familia("SUPER-1")[1]).toMatchObject({ note: "Súper", subcategory_ref: SUB.taxi, account_ref: GRUPOS, split_lines_raw: marcaDe(L2) });
    // Tu parte sigue en 50 en el detalle.
    const d = (await (await m.browser.request(`/api/registros?id=${G.super}&detalle=1`)).json()) as { detalle: { reparto: object } };
    expect(d.detalle.reparto).toMatchObject({ pagaste: 100, tu_parte: 50, te_deben: 50 });
    expect((await partir(m, G.super, [gasto(L1, 50, SUB.taxi)]))[0]).toBe(200);
    expect(importes(m, "SUPER-1")).toEqual([-100, 50]);
  });
});

describe("cuándo no", () => {
  it("con el puente apagado, en un registro que no es de un grupo o sin web9_10, no se ofrece", async () => {
    expect(await ver(await abrir({ puente: false }), G.pia)).toBeNull();
    const m = await abrir({ sin9_10: true });
    expect(await pedir(m, "/api/movimientos/partir/ver", { id: G.pia })).toEqual([409, { error: "escritura_apagada" }]);
  });

  it("lo que no cuadra, una categoría de ingreso o una cuenta en otra moneda no se guarda", async () => {
    const m = await abrir();
    expect(await partir(m, G.pia, [recarga(L1, 500, EFECTIVO), gasto(L2, 9, SUB.taxi)])).toEqual([400, { error: "entrada", campo: "lineas" }]);
    expect(await partir(m, G.pia, [gasto(L1, 500, SUB.taxi), gasto(L2, 10, SUB.sueldo)])).toEqual([400, { error: "entrada", campo: "subcategoria" }]);
    expect((await partir(m, G.pia, [gasto(L1, 500, SUB.taxi), gasto(L2, 10, SUB.prestamo)]))[0]).toBe(400);
    expect((await partir(m, G.pia, [gasto(L1, 500, SUB.taxi), recarga(L2, 10, GRUPOS)]))[0]).toBe(400);
    expect(m.llamadas.some((l) => l.fn === "web_set_share_lines")).toBe(false);
    expect(importes(m, "PIA-1")).toEqual([-510]);
  });
});
