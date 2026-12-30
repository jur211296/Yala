/** Lo que las pantallas de Pagos y Metas deciden sin preguntar al servidor (YAL-851). */
import { describe, expect, it } from "vitest";
import type { ArribaDelDetalle } from "../../src/worker/lecturas/pagos";

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const arriba = (over: Partial<ArribaDelDetalle> = {}): ArribaDelDetalle => ({ estado: "proximo", dia: "2027-01-18", en_dias: 3, mes_hecho: null, nombrar: null, ...over });

describe("la etiqueta y las acciones de un pago", () => {
  it("dice cuándo vence, si ya venció o si está pagado", async () => {
    const { textoDeArriba: x } = await cargar("PagoFechas.tsx");
    expect(x(arriba(), false)).toBe("Vence en 3 días · 18 de enero");
    expect(x(arriba({ en_dias: 1, dia: "2027-01-16" }), false)).toBe("Vence mañana · 16 de enero");
    expect(x(arriba({ estado: "hoy", en_dias: 0 }), false)).toBe("Vence hoy");
    expect(x(arriba({ estado: "vencido", dia: "2027-01-12", en_dias: -3 }), false)).toBe("Vencido · 12 de enero");
    expect(x(arriba({ estado: "pagado" }), true)).toBe("Recibido · 18 de enero");
    expect(x(arriba({ estado: "pausado" }), false)).toBe("Pausado");
  });

  it("con el mes hecho nombra el siguiente; con varias fechas en él, el día", async () => {
    const { textoDelMes, textosDeAccion } = await cargar("PagoFechas.tsx");
    const hecho = arriba({ dia: "2027-02-05", mes_hecho: "pagado", nombrar: "mes" });
    expect(textoDelMes(hecho, "2027-01-15")).toBe("Enero de 2027 ya está pagado");
    expect(textoDelMes({ ...hecho, mes_hecho: "saltado" }, "2027-01-15")).toBe("Saltaste enero de 2027");
    expect(textoDelMes(arriba(), "2027-01-15")).toBeNull();
    expect(textosDeAccion(arriba(), false)).toMatchObject({ titulo: null, pagar: "Ya lo pagué", saltar: "Saltar este mes" });
    expect(textosDeAccion(hecho, false)).toMatchObject({ titulo: "Próximo: febrero de 2027", pagar: "Ya pagué febrero", saltar: "Saltar febrero" });
    expect(textosDeAccion({ ...hecho, nombrar: "dia" }, true)).toMatchObject({ titulo: "Próximo: 5 de febrero", pagar: "Ya recibí el del 5 de febrero" });
  });

  it("cada fecha ofrece lo suyo", async () => {
    const { accionesDeFecha: x } = await cargar("pagos/MenuDeFecha.tsx");
    const con = { id: "r", dia: "2027-01-05", importe: 1, divisa: "PEN" };
    const o = { recurrente: true, primera: false };
    expect(x({ estado: "vencido", pagado_con: null }, o)).toEqual(["pagar", "saltar"]);
    expect(x({ estado: "proximo", pagado_con: null }, { ...o, primera: true })).toEqual(["pagar", "ahora", "saltar"]);
    expect(x({ estado: "hoy", pagado_con: null }, { ...o, recurrente: false })).toEqual(["pagar"]);
    expect(x({ estado: "pagado", pagado_con: con }, o)).toEqual(["ver", "soltar"]);
    expect(x({ estado: "saltado", pagado_con: null }, o)).toEqual(["volver"]);
    expect(x({ estado: "pausado", pagado_con: null }, o)).toEqual([]);
  });
});

describe("las hojas de Metas", () => {
  it("la TREA se escribe en % y se guarda como fracción", async () => {
    const { treaDe } = await cargar("MetasDinero.tsx");
    expect([treaDe("4.5"), treaDe("4,25"), treaDe("7")]).toEqual([0.045, 0.0425, 0.07]);
    expect([treaDe(""), treaDe("0")]).toEqual([null, null]);
    expect([treaDe("cuatro"), treaDe("1000.01")]).toEqual([undefined, undefined]);
  });

  it("para empezar: solo las cuentas elegidas, y no más de lo que hay", async () => {
    const { inicialDe } = await cargar("MetasDinero.tsx");
    const hay = [{ id: "bcp", divisa: "PEN", disponible: 3216.6 }, { id: "wise", divisa: "USD", disponible: 20 }];
    expect(inicialDe({ bcp: "3000", wise: "20", otra: "5" }, ["bcp", "wise"], hay)).toEqual({ bcp: 3000, wise: 20 });
    expect(inicialDe({ bcp: "3000", wise: "20" }, ["wise"], hay)).toEqual({ wise: 20 });
    expect(inicialDe({ bcp: "3216.61" }, ["bcp"], hay)).toBe("tope");
    expect(inicialDe({ bcp: "tres" }, ["bcp"], hay)).toBe("monto");
    expect(inicialDe({ bcp: " " }, ["bcp"], hay)).toEqual({});
  });
});
