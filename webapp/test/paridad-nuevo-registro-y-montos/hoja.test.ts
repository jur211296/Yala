/** Las reglas de «Nuevo registro» que en la app son lógica pura (29-dic-2026, YAL-825), con los ejemplos del ticket. */
import { afterEach, describe, expect, it, vi } from "vitest";
import { listoParaRegistrar, registroDeFavorito, type Favorito } from "../../src/client/app/api";
import { cuentaAlAbrir, cuentaParaMoneda, destinoAlAbrir, monedasDeTusCuentas, recordarCuenta, SIN_FILTRO, ultimaCuenta, type CuentaParaElegir } from "../../src/client/app/apuntar/cuentas";
import { indice, loQueRellena, SIN_CONSENSO, sugerir, type FilaParaSugerir } from "../../src/client/app/apuntar/sugerencias";
import { alReves, convertido, tasaEscrita } from "../../src/client/app/apuntar/tasaEscrita";

const cta = (id: string, divisa: string, mas: Partial<CuentaParaElegir> = {}): CuentaParaElegir => ({ id, divisa, archivada: false, ...mas });
const EFECTIVO = cta("efectivo", "PEN");
const BCP = cta("bcp", "PEN");
const USD = cta("ahorro-usd", "USD");
const VISA = cta("visa", "PEN");
const VISA_USD = cta("visa-usd", "USD", { linea_de: "visa" });
const VIEJA = cta("vieja", "EUR", { archivada: true });
const TODAS = [EFECTIVO, BCP, USD, VISA, VISA_USD, VIEJA];

afterEach(() => vi.unstubAllGlobals());

describe("NUEVO-01 · elegir una moneda pasa a la cuenta que la tiene", () => {
  it("con BCP Soles elegida, dólares lleva a la cuenta en dólares", () => {
    expect(cuentaParaMoneda(TODAS, "bcp", "USD")).toBe("ahorro-usd");
  });
  it("con la tarjeta elegida, dólares lleva a su línea en dólares, y soles vuelve a la tarjeta", () => {
    expect(cuentaParaMoneda(TODAS, "visa", "USD")).toBe("visa-usd");
    expect(cuentaParaMoneda(TODAS, "visa-usd", "PEN")).toBe("visa");
  });
  it("la misma moneda no cambia de cuenta; una sin cuenta (o archivada) deja la elegida", () => {
    expect(cuentaParaMoneda(TODAS, "bcp", "PEN")).toBe("bcp");
    expect(cuentaParaMoneda(TODAS, "bcp", "EUR")).toBeNull();
    expect(cuentaParaMoneda(TODAS, "bcp", "JPY")).toBeNull();
  });
  it("«Tus cuentas»: la actual primero, luego por cuántas cuentas la usan; sin las archivadas", () => {
    expect(monedasDeTusCuentas(TODAS, "USD")).toEqual(["USD", "PEN"]);
    expect(monedasDeTusCuentas([...TODAS, cta("cl", "CLP"), cta("ar", "ARS")], "JPY")).toEqual(["PEN", "USD", "ARS", "CLP"]);
  });
});

describe("NUEVO-12 · la cuenta que sale puesta", () => {
  it("la primera de la lista es Efectivo y sueles pagar con BCP: abre con BCP", () => {
    expect(cuentaAlAbrir(TODAS, SIN_FILTRO, ["bcp", "efectivo"])).toBe("bcp");
  });
  it("manda el filtro de una sola cuenta; una tarjeta con sus líneas cuenta como una", () => {
    expect(cuentaAlAbrir(TODAS, { solo: ["ahorro-usd"], sin: [] }, ["bcp"])).toBe("ahorro-usd");
    expect(cuentaAlAbrir(TODAS, { solo: ["visa", "visa-usd"], sin: [] }, ["bcp"])).toBe("visa");
    expect(cuentaAlAbrir(TODAS, { solo: ["visa-usd"], sin: [] }, ["bcp"])).toBe("visa-usd");
  });
  it("con varias en el filtro, la última usada que esté dentro; una oculta o archivada no", () => {
    expect(cuentaAlAbrir(TODAS, { solo: ["efectivo", "ahorro-usd"], sin: [] }, ["bcp", "ahorro-usd"])).toBe("ahorro-usd");
    expect(cuentaAlAbrir(TODAS, { solo: [], sin: ["bcp"] }, ["bcp", "efectivo"])).toBe("efectivo");
    expect(cuentaAlAbrir(TODAS, SIN_FILTRO, ["vieja"])).toBe("");
  });
  it("sin última usada: la única que hay, y si hay varias, ninguna", () => {
    expect(cuentaAlAbrir([BCP, VIEJA], SIN_FILTRO, [])).toBe("bcp");
    expect(cuentaAlAbrir(TODAS, SIN_FILTRO, [])).toBe("");
  });
  it("transferencia: el destino va puesto solo con dos cuentas", () => {
    expect(destinoAlAbrir([BCP, USD, VIEJA], SIN_FILTRO, "bcp")).toBe("ahorro-usd");
    expect(destinoAlAbrir([BCP, USD], { solo: [], sin: ["ahorro-usd"] }, "bcp")).toBe("");
    expect(destinoAlAbrir(TODAS, SIN_FILTRO, "bcp")).toBe("");
  });
  it("la última usada se recuerda en el navegador, y sin almacén no falla", () => {
    const m = new Map<string, string>();
    vi.stubGlobal("localStorage", { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => void m.set(k, v) });
    recordarCuenta("bcp");
    expect(ultimaCuenta()).toBe("bcp");
    vi.stubGlobal("localStorage", { getItem: () => { throw new Error("bloqueado"); }, setItem: () => { throw new Error("bloqueado"); } });
    expect(() => recordarCuenta("bcp")).not.toThrow();
    expect(ultimaCuenta()).toBeNull();
  });
});

describe("NUEVO-13 · una descripción sugerida no cambia lo que ya pusiste", () => {
  const uber = (dia: number, mas: Partial<FilaParaSugerir>): FilaParaSugerir =>
    ({ tipo: "gasto", nota: "Uber", fecha: `2026-12-0${dia}`, subcategoria_id: "taxi", cuenta_id: "bcp", etiquetas: ["Trabajo"], ...mas }) as FilaParaSugerir;
  const nada = { cuentaAMano: false, subcategoria: "", etiquetas: [], antes: SIN_CONSENSO };

  it("eliges Efectivo, escribes «Uber» y todos fueron con BCP: la cuenta sigue en Efectivo; la categoría y las etiquetas, puestas", () => {
    const [s] = sugerir("ub", false, indice([uber(1, {}), uber(2, {})]));
    expect(s).toMatchObject({ cuenta: "bcp", subcategoria: "taxi", etiquetas: ["Trabajo"] });
    expect(loQueRellena(s!, { ...nada, cuentaAMano: true })).toEqual({ cuenta: null, subcategoria: "taxi", etiquetas: ["Trabajo"] });
    expect(loQueRellena(s!, nada).cuenta).toBe("bcp");
  });
  it("si no coinciden, ese dato no se toca", () => {
    const [s] = sugerir("ub", false, indice([uber(1, { cuenta_id: "efectivo" }), uber(2, { etiquetas: [] })]));
    expect(s).toMatchObject({ cuenta: null, subcategoria: "taxi", etiquetas: null });
  });
  it("las mismas etiquetas en otro orden coinciden", () => {
    const [s] = sugerir("ub", false, indice([uber(1, { etiquetas: ["a", "b"] }), uber(2, { etiquetas: ["b", "a"] })]));
    expect(s!.etiquetas).toHaveLength(2);
  });
  it("lo que puso otra sugerencia sí se cambia; lo elegido a mano, no", () => {
    const c = { cuenta: null, subcategoria: "taxi", etiquetas: ["t"] };
    expect(loQueRellena(c, { ...nada, subcategoria: "cafe", antes: { ...SIN_CONSENSO, subcategoria: "cafe" } }).subcategoria).toBe("taxi");
    expect(loQueRellena(c, { ...nada, subcategoria: "cafe", etiquetas: ["x"] })).toEqual({ cuenta: null, subcategoria: null, etiquetas: null });
  });
});

describe("NUEVO-10 y NUEVO-11 · las cuentas del tipo de cambio", () => {
  it("100 a 3.80 son 380.00, y S/ 380 a la inversa de 3.80 son 100.00", () => {
    expect(convertido(100, 3.8)).toBe(380);
    expect(convertido(380, 1 / 3.8)).toBe(100);
  });
  it("coma o punto decimal, también con tres decimales; lo que no es un número mayor que cero, no", () => {
    expect(["3.80", "3,80", "3,725", "3.725", "1.234,5", "1,234.5", "1.234.567"].map(tasaEscrita)).toEqual([3.8, 3.8, 3.725, 3.725, 1234.5, 1234.5, 1234567]);
    expect(["", "0", "0,00", "abc", "-3", "3.8x"].map(tasaEscrita)).toEqual([null, null, null, null, null, null]);
  });
  it("una tasa menor que 1 se enseña al revés", () => {
    expect([alReves(0.27), alReves(1), alReves(3.7)]).toEqual([true, false, false]);
  });
});

describe("NUEVO-02 · «Registrar ahora» pide la categoría", () => {
  const f = { id: "f", nombre: "Café", tipo: "gasto", importe: 8, cuenta: "bcp", destino: null, subcategoria: null, divisa: null, nota: null, etiquetas: [] } as unknown as Favorito;
  const cuentas = [{ id: "bcp", archivada: false }, { id: "efectivo", archivada: false }] as unknown as Parameters<typeof listoParaRegistrar>[1];
  it("un gasto sin ella no se registra en un toque; una transferencia no la necesita", () => {
    expect(listoParaRegistrar(f, cuentas)).toBe(false);
    expect(registroDeFavorito(f, cuentas as never, "2026-12-29", {} as never)).toBeNull();
    expect(listoParaRegistrar({ ...f, subcategoria: "cafe" }, cuentas)).toBe(true);
    expect(listoParaRegistrar({ ...f, tipo: "transferencia", destino: "efectivo" }, cuentas)).toBe(true);
  });
});
