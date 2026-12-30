/** AJU-01: con el plan gratis, 4 cuentas y 3 presupuestos activos también desde la web, por cada camino que suma uno. */
import { describe, expect, it, vi } from "vitest";
import { MAX_CUENTAS_ALTA } from "../../src/worker/onboarding";
import { abrir, cuenta, id, presupuesto } from "./nube";

const NUEVA = { nombre: "Otra", tipo: "General", divisa: "PEN" };
const NUEVO = { nombre: "Otro", limite: 50, divisa: "PEN", periodo: "monthly" };
const FRENO_CUENTAS = [403, { error: "requiere_pro", motivo: "limite_cuentas", limite: 4 }];
const FRENO_PRESUPUESTOS = [403, { error: "requiere_pro", motivo: "limite_presupuestos", limite: 3 }];
const cuatro = () => [1, 2, 3, 4].map((n) => cuenta(n));
const tres = () => [1, 2, 3].map((n) => presupuesto(n));

describe("el ejemplo del ticket: con 4 cuentas y 3 presupuestos", () => {
  it("no deja crear otro de ninguno, y no escribe nada", async () => {
    const n = await abrir({ cuentas: cuatro(), presupuestos: tres() });
    expect(await n.pedir("/api/cuentas/guardar", NUEVA)).toEqual(FRENO_CUENTAS);
    expect(await n.pedir("/api/presupuestos/guardar", NUEVO)).toEqual(FRENO_PRESUPUESTOS);
    expect(n.escritas()).toEqual([]);
  });

  it("con Yala Pro, sí; con uno menos, también", async () => {
    for (const n of [await abrir({ cuentas: cuatro(), presupuestos: tres(), pro: 30 }), await abrir({ cuentas: cuatro().slice(1), presupuestos: tres().slice(1) })]) {
      expect((await n.pedir("/api/cuentas/guardar", NUEVA))[0]).toBeLessThan(300);
      expect((await n.pedir("/api/presupuestos/guardar", NUEVO))[0]).toBeLessThan(300);
    }
  });

  it("con Pro ya vencido, no", async () => {
    const n = await abrir({ cuentas: cuatro(), presupuestos: tres(), pro: -1 });
    expect(await n.pedir("/api/cuentas/guardar", NUEVA)).toEqual(FRENO_CUENTAS);
    expect(await n.pedir("/api/presupuestos/guardar", NUEVO)).toEqual(FRENO_PRESUPUESTOS);
  });
});

describe("los otros caminos que suman una", () => {
  it("sacar del archivo y activar se frenan igual; archivar, desactivar y editar, nunca", async () => {
    const n = await abrir({ cuentas: [...cuatro(), cuenta(5, { is_archived: true })], presupuestos: [...tres(), presupuesto(4, { is_active: false })] });
    expect(await n.pedir("/api/cuentas/archivar", { id: id(5), archivada: false })).toEqual(FRENO_CUENTAS);
    expect(await n.pedir("/api/presupuestos/guardar", { id: id(4, "b"), activo: true })).toEqual(FRENO_PRESUPUESTOS);
    expect(n.escritas()).toEqual([]);
    expect((await n.pedir("/api/presupuestos/guardar", { id: id(4, "b"), limite: 80 }))[0]).toBe(200);
    expect((await n.pedir("/api/presupuestos/guardar", { id: id(1, "b"), activo: false }))[0]).toBe(200);
    expect((await n.pedir("/api/presupuestos/guardar", { id: id(4, "b"), activo: true }))[0]).toBe(200);
    expect((await n.pedir("/api/cuentas/guardar", { id: id(1), nombre: "Con otro nombre" }))[0]).toBe(200);
    expect((await n.pedir("/api/cuentas/archivar", { id: id(1), archivada: true }))[0]).toBe(200);
    expect((await n.pedir("/api/cuentas/archivar", { id: id(5), archivada: false }))[0]).toBe(200);
  });

  it("quien ya se pasa puede seguir editando lo que tiene", async () => {
    const n = await abrir({ cuentas: [...cuatro(), cuenta(5), cuenta(6)], presupuestos: [...tres(), presupuesto(4)] });
    expect((await n.pedir("/api/cuentas/guardar", { id: id(6), nombre: "Sexta" }))[0]).toBe(200);
    expect((await n.pedir("/api/presupuestos/guardar", { id: id(4, "b"), limite: 80, activo: true }))[0]).toBe(200);
  });

  it("el alta crea como mucho cuatro", () => {
    expect(MAX_CUENTAS_ALTA).toBe(4);
  });
});

describe("qué cuenta para el límite, como en el iPhone", () => {
  it("ni la archivada, ni la de Grupos, ni la línea en dólares de una tarjeta", async () => {
    const tarjeta = cuenta(4, { type: "Tarjeta de crédito" });
    const linea = cuenta(7, { name: "Cuenta 4", type: "Tarjeta de crédito", currency_code: "USD", parent_account_id: id(4) });
    const n = await abrir({ cuentas: [cuenta(1), cuenta(2), tarjeta, linea, cuenta(5, { is_archived: true }), cuenta(6, { is_system_account: true })] });
    const [, l] = await n.leer("/api/plan/limites");
    expect((l.cuentas as { nombre: string; divisas: string[] }[]).map((c) => [c.nombre, c.divisas])).toEqual([["Cuenta 1", ["PEN"]], ["Cuenta 2", ["PEN"]], ["Cuenta 4", ["PEN", "USD"]]]);
    expect((await n.pedir("/api/cuentas/guardar", NUEVA))[0]).toBeLessThan(300);
  });

  it("si el plan no se puede leer, deja pasar y lo anota: frenar a quien paga es peor", async () => {
    const log = vi.spyOn(console, "log").mockImplementation(() => undefined);
    const n = await abrir({ cuentas: cuatro(), presupuestos: tres(), sinPlan: true });
    expect((await n.pedir("/api/cuentas/guardar", NUEVA))[0]).toBeLessThan(300);
    expect((await n.pedir("/api/presupuestos/guardar", NUEVO))[0]).toBeLessThan(300);
    expect(log.mock.calls.flat().join("\n")).toContain("web_limites_del_plan");
    log.mockRestore();
  });
});
