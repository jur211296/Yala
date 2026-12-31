/** Lo que decide la página en la Bandeja (YAL-877), con el ejemplo de cada ticket. */
import { describe, expect, it } from "vitest";
import {
  aprobacionDe, cambiosDe, completos, confianzaBaja, cuentaHabitual, enCuentaArchivada, faltaAhora, hayCambios, ladoDeVarios, porDias, porVencer, sigueSugerido, totalGuardado, transferenciaDe,
} from "../../src/client/app/bandejaMotor";
import type { Borrador } from "../../src/worker/lecturas/bandeja";
import type { FechaDePago } from "../../src/worker/lecturas/pagos";

const HOY = "2026-12-29";
const b = (o: Partial<Borrador> = {}) =>
  ({ sync_id: "a", note: "Laptop Coolbox", amount: -3600, date: "2026-12-28T12:00:00Z", dia: "2026-12-28", account_ref: "visa", subcategory_ref: "sub", tag_refs: [], falta: [], estado: null, esDeGrupo: false, unidoCon: null, yaRegistrado: null, enlazado: false, sePuede: true, pago: null, archivo: null, cuotas: null, source_type_raw: "applePay", divisa: "PEN", ...o }) as unknown as Borrador;
const cats = [
  { id: "c", nombre: "Comida", es_ingreso: false, oculta: false, subcategorias: [{ id: "sub", nombre: "Restaurantes", oculta: false }] },
  { id: "i", nombre: "Ingresos", es_ingreso: true, oculta: false, subcategorias: [{ id: "sueldo", nombre: "Sueldo", oculta: false }] },
] as never;
const cuentas = [{ id: "bcp", nombre: "BCP", archivada: false, divisa: "PEN" }, { id: "visa", nombre: "Visa", archivada: false, divisa: "PEN" }, { id: "usd", nombre: "Dólares", archivada: false, divisa: "USD" }, { id: "vieja", nombre: "Vieja", archivada: true, divisa: "PEN" }] as never;

describe("BAN-17 · cuotas", () => {
  it("la laptop de S/ 3,600 en 12 cuotas; sin tocarlas no se mandan, y «1 cuota» las quita", () => {
    expect(aprobacionDe(b(), { cuotas: { cuotas: 12, tea: 0, gracia: 0 } }, cats, HOY)).toMatchObject({ importe: 3600, cuotas: { cuotas: 12, tea: 0, gracia: 0 } });
    expect(aprobacionDe(b({ cuotas: 6 }), undefined, cats, HOY)).not.toHaveProperty("cuotas");
    expect(aprobacionDe(b({ cuotas: 6 }), { cuotas: null }, cats, HOY)).toMatchObject({ cuotas: null });
  });
});

describe("BAN-26 · la fecha", () => {
  it("sin fecha vale la de llegada, y no cuenta como algo que falta", () => {
    const sin = b({ date: null, dia: "2026-12-28" });
    expect(faltaAhora(sin, undefined, cats, HOY)).toEqual([]);
    expect(aprobacionDe(sin, undefined, cats, HOY)?.fecha).toBe("2026-12-28");
    expect(aprobacionDe(sin, { fecha: "" }, cats, HOY)?.fecha).toBe("2026-12-28");
    expect(completos([sin], {}, cats, cuentas, HOY)).toHaveLength(1);
    expect(transferenciaDe(sin, { tipo: "transferencia", enfrente: "bcp" }, HOY)?.fecha).toBe("2026-12-28");
  });
  it("cualquier día pasado vale; uno futuro no entra en «Guardar los listos»", () => {
    expect(completos([b()], { a: { fecha: "2019-01-01" } }, cats, cuentas, HOY)).toHaveLength(1);
    expect(completos([b()], { a: { fecha: "2026-12-30" } }, cats, cuentas, HOY)).toHaveLength(0);
  });
});

describe("BAN-25 · el resumen al guardar", () => {
  it("suma lo guardado por moneda, sin convertir", () => {
    const g = completos([b({ sync_id: "1", amount: -100.1 }), b({ sync_id: "2", amount: -200.2 }), b({ sync_id: "3", amount: -20, account_ref: "usd" })], {}, cats, cuentas, HOY);
    expect(totalGuardado(g, cuentas)).toEqual([{ divisa: "PEN", importe: 300.3 }, { divisa: "USD", importe: 20 }]);
  });
  it("cuenta aparte los de una cuenta archivada, que no se guardan", () => {
    const lista = [b(), b({ sync_id: "v", account_ref: "vieja" }), b({ sync_id: "f", account_ref: "vieja", subcategory_ref: null, falta: ["categoria"] })];
    expect(completos(lista, {}, cats, cuentas, HOY).map((x) => x.b.sync_id)).toEqual(["a"]);
    expect(enCuentaArchivada(lista, {}, cats, cuentas, HOY).map((x) => x.sync_id)).toEqual(["v"]);
  });
});

describe("BAN-30 · lo corregido antes de descartar", () => {
  it("solo lo que cambió; sin nada que guardar no se escribe", () => {
    expect(cambiosDe(b(), { cuenta: "bcp", sub: "sub", nota: "Laptop" }, HOY)).toEqual({ cuenta: "bcp", nota: "Laptop" });
    expect(hayCambios(cambiosDe(b(), undefined, HOY))).toBe(false);
    expect(hayCambios(cambiosDe(b(), { cuotas: { cuotas: 3, tea: 0, gracia: 0 } }, HOY))).toBe(false);
  });
});

describe("BAN-14 · varios a la vez", () => {
  it("la categoría que se ofrece es del lado de la mayoría", () => {
    const g = b(), i = b({ sync_id: "i", amount: 50 });
    expect(ladoDeVarios([g, { ...g, sync_id: "g2" }, i], {}, HOY)).toBe("gasto");
    expect(ladoDeVarios([i], {}, HOY)).toBe("ingreso");
    expect(ladoDeVarios([g], { a: { tipo: "ingreso" } }, HOY)).toBe("ingreso");
  });
});

describe("BAN-19 · la cuenta de siempre", () => {
  const f = (cuenta_id: string, fecha: string, nota = "WONG ") => ({ tipo: "gasto", nota, cuenta_id, subcategoria_id: "sub", fecha }) as never;
  it("tres compras seguidas en BCP: BCP; mezcladas, una sola o archivada: ninguna", () => {
    expect(cuentaHabitual([f("bcp", "2026-12-01"), f("bcp", "2026-12-02"), f("bcp", "2026-12-03")], "Wong", cuentas)).toEqual({ id: "bcp", nombre: "BCP" });
    expect(cuentaHabitual([f("bcp", "2026-12-01"), f("visa", "2026-12-03")], "Wong", cuentas)).toBeNull();
    expect(cuentaHabitual([f("bcp", "2026-12-01")], "Wong", cuentas)).toBeNull();
    expect(cuentaHabitual([f("vieja", "2026-12-01"), f("vieja", "2026-12-02")], "Wong", cuentas)).toBeNull();
    expect(cuentaHabitual([f("bcp", "2026-12-01"), f("bcp", "2026-12-02")], "Tottus", cuentas)).toBeNull();
  });
});

describe("BAN-20 · «Por vencer»", () => {
  const p = (id: string, en_dias: number, estado: string, o: object = {}) => ({ id, en_dias, estado, activo: true, movimiento: "gasto", dia: "2026-12-29", ...o }) as unknown as FechaDePago;
  it("lo vencido, lo de hoy y lo de los próximos tres días; ni lo pagado, ni los cobros, ni lo que ya espera en la lista", () => {
    const fechas = [p("tres", 3, "proximo"), p("cuatro", 4, "proximo"), p("hoy", 0, "hoy"), p("ayer", -1, "vencido"), p("pagado", 0, "pagado"), p("cobro", 0, "hoy", { movimiento: "ingreso" }), p("pausa", 0, "hoy", { activo: false }), p("ya", 0, "hoy")];
    expect(porVencer(fechas, [b({ pago: { id: "YA" } as never })]).map((x) => x.id)).toEqual(["ayer", "hoy", "tres"]);
  });
});

describe("BAN-21 · «Sugerido por Yala IA»", () => {
  it("sale mientras siga puesta una de las dos, y se va al cambiarlas o al archivarlo", () => {
    const p = b({ sugerido: { cuenta: "visa", categoria: "sub" } });
    expect(sigueSugerido(p, undefined, HOY)).toBe(true);
    expect(sigueSugerido(p, { cuenta: "bcp" }, HOY)).toBe(true);
    expect(sigueSugerido(p, { cuenta: "bcp", sub: "" }, HOY)).toBe(false);
    expect(sigueSugerido({ ...p, estado: "guardado" } as never, undefined, HOY)).toBe(false);
    expect(sigueSugerido(b({ sugerido: null }), undefined, HOY)).toBe(false);
  });
});

describe("BAN-27 y BAN-29", () => {
  it("la lista va por días, del más reciente al más antiguo", () => {
    const l = [b({ sync_id: "1", dia: "2026-12-27" }), b({ sync_id: "2", dia: "2026-12-29" }), b({ sync_id: "3", dia: "2026-12-27" })];
    expect(porDias(l).map((x) => x.sync_id)).toEqual(["2", "1", "3"]);
  });
  it("la confianza solo avisa por debajo del 70 %", () => {
    expect([0.42, 0.69, 0.7, 0.96, 42, 96, null].map(confianzaBaja)).toEqual([true, true, false, false, true, false, false]);
  });
});
