/** Lo que la página decide sola (YAL-869), con los ejemplos de los tickets. */
import { readFileSync } from "node:fs";
import { beforeAll, describe, expect, it } from "vitest";
import { datosDeCuenta, textoDelAviso, textoDelCiclo, type Borrador } from "../../src/client/app/cuentaBorrador";
import { esDeuda, proximoAviso, variacion } from "../../src/client/app/cuentaLogica";
import { sugerirSecundaria, tusMonedas } from "../../src/client/app/tarjeta/monedas";
import { alFormulario, datosDe, nombrePropuesto, pasosDe, respuestasIniciales, TARJETA, type Respuestas } from "../../src/client/app/tarjeta/pasosDeCuenta";
import { tCuentas } from "../../src/client/i18n/areas/cuentas";
import { nombreDeLinea, lineaRenombrada } from "../../src/worker/lecturas/lineasDeTarjeta";

const fuente = (r: string) => readFileSync(new URL(`../../${r}`, import.meta.url), "utf8");
// El `tsc` de las pruebas no lee JSX: las pantallas se cargan por su dirección.
const pantalla = async <T,>(r: string) => (await import(/* @vite-ignore */ new URL(`../../src/client/app/${r}`, import.meta.url).href)) as T;
let colores: { COLORES: readonly string[]; COLORES_CUENTA: readonly string[] };
let panel: { guardarEstadoPanel: (e: unknown) => string; leerEstadoPanel: (g: string, inicial: unknown) => unknown };
beforeAll(async () => {
  [colores, panel] = await Promise.all([pantalla<typeof colores>("formulario.tsx"), pantalla<typeof panel>("panel/Tarjetas.tsx")]);
});
const b: Borrador = { nombre: "Visa", tipo: "Tarjeta de crédito", divisa: "PEN", color: "#6366F1", icono: "creditcard.fill", excluida: false, corte: 10, pago: 25, aviso: true, diasAntes: 5, limite: "", numero: "", saldo: "" };

describe("el ciclo y el aviso (CTA-44)", () => {
  it("«Lo que gastes hasta el 10 lo pagas el 25 del mismo mes»; con pago antes del corte, del siguiente", () => {
    expect(textoDelCiclo(10, 25)).toBe("Lo que gastes hasta el 10 lo pagas el 25 del mismo mes.");
    expect(textoDelCiclo(20, 5)).toBe("Lo que gastes hasta el 20 lo pagas el 5 del mes siguiente.");
  });
  it("el próximo aviso: cinco días antes del pago abierto o, si ya pasó, del siguiente", () => {
    expect(proximoAviso(10, 25, 5, "2027-01-15")).toBe("2027-01-20");
    expect(proximoAviso(10, 25, 5, "2027-01-20")).toBe("2027-01-20");
    expect(proximoAviso(10, 25, 5, "2027-01-21")).toBe("2027-02-20");
    expect(proximoAviso(20, 2, 3, "2027-01-29")).toBe("2027-01-30");
    expect(textoDelAviso(10, 25, 5, "2027-01-15")).toMatch(/^Te avisamos el .*20.* con lo que tienes que pagar\.$/);
  });
  it("sin corte, el mismo día y sin el importe; y no se guardan «5 días antes»", () => {
    expect(textoDelAviso(null, 25, 5, "2027-01-15")).toBe("Sin día de corte te avisamos el mismo día del pago, sin el importe.");
    expect(datosDeCuenta({ ...b, corte: null }, b, false)).toEqual({ tarjeta: { corte: null, dias_antes: 0 } });
    expect(datosDeCuenta(b, b, false)).toEqual({});
  });
});

describe("una tarjeta con saldo a favor (CTA-13)", () => {
  it("S/ 120 a favor no es deuda; −120 sí; un céntimo de redondeo, no", () => {
    expect([esDeuda(120), esDeuda(-120), esDeuda(0), esDeuda(-1e-14)]).toEqual([false, true, false, false]);
    expect(fuente("src/client/app/Conciliador.tsx")).toContain("const tarjeta = esTarjeta && esDeuda(final);");
  });
});

describe("monedas (CTA-46)", () => {
  it("las tuyas arriba, sin repetir", () => {
    expect(tusMonedas("PEN", ["USD", "EUR"], "USD")).toEqual(["PEN", "USD", "EUR"]);
    expect(tusMonedas(null, [], "clp")).toEqual(["CLP"]);
  });
  it("tras guardar en otra moneda se ofrece verla; con dos puestas, cambiar una; la principal o una que ya ves, nada", () => {
    expect(sugerirSecundaria("USD", "PEN", [])).toEqual({ nueva: "USD", principal: "PEN", actuales: [] });
    expect(sugerirSecundaria("GBP", "PEN", ["USD", "EUR"])).toEqual({ nueva: "GBP", principal: "PEN", actuales: ["USD", "EUR"] });
    for (const x of ["PEN", "USD"]) expect(sugerirSecundaria(x, "PEN", ["USD"])).toBeNull();
    expect(sugerirSecundaria("USD", null, [])).toBeNull();
  });
});

describe("colores, textos, líneas y período", () => {
  it("una cuenta creada en la app con #FF0080 tiene su color entre los de la web (CTA-33)", () => {
    expect(colores.COLORES_CUENTA).toContain("#FF0080");
    const app = /colorOptions: \[String\] \{\s*\[([^\]]+)\]/.exec(readFileSync(new URL("../../../Yala/App/ViewModels/Accounts/AccountFormViewModel.swift", import.meta.url), "utf8"))![1]!;
    expect(app.match(/#[0-9A-F]{6}/g)).toEqual([...colores.COLORES_CUENTA]);
    // Y las categorías y etiquetas, los 15 de su selector.
    const otros = /presetColors: \[String\] = \[([^\]]+)\]/.exec(readFileSync(new URL("../../../Yala/App/Views/Shared/IconColorPickerSheet.swift", import.meta.url), "utf8"))![1]!;
    expect(otros.toUpperCase().match(/#[0-9A-F]{6}/g)).toEqual([...colores.COLORES]);
  });
  it("los textos son los de la app (CTA-48)", () => {
    const f = tCuentas.form;
    expect([f.aviso, f.cuandoAvisar, f.sinCorte, f.limite, f.excluida, f.desarchivar]).toEqual(["Avisarme antes de pagar", "Cuándo", "Sin definir", "Límite de la tarjeta", "Excluir de las estadísticas", "Desarchivar"]);
  });
  it("el nombre de una línea, como lo pone la app (CTA-22, CTA-26)", () => {
    expect(nombreDeLinea("Visa", "USD", ["Visa", "visa · usd"])).toBe("Visa · USD 2");
    expect(lineaRenombrada("Visa · USD", "Visa", "Visa Oro", "USD", [])).toBe("Visa Oro · USD");
    expect(lineaRenombrada("Mis dólares", "Visa", "Visa Oro", "USD", [])).toBeNull();
  });
  it("con el Panel en «Este año», la cuenta abre con el año (CTA-39)", () => {
    expect(fuente("src/client/app/Panel.tsx")).toContain("urlCuenta(c.id, { periodo: escribirPeriodo(periodo) })");
    expect(fuente("src/client/app/Shell.tsx")).toContain("urlCuenta(c.id, { periodo })");
  });
  it("«Filtrar por esta cuenta» deja el Panel solo con ella (CTA-41)", () => {
    expect(panel.leerEstadoPanel(panel.guardarEstadoPanel({ periodo: { tipo: "anio" }, filtros: { cuenta: "aaaaaaaa-0000-4000-8000-000000000001" } }), { tipo: "mes" })).toEqual({ periodo: { tipo: "anio" }, filtros: { cuenta: "aaaaaaaa-0000-4000-8000-000000000001" } });
  });
  it("cuánto cambió frente a antes; sin nada antes, no se dice (CTA-38)", () => {
    expect([variacion(150, 100), variacion(-50, -100), variacion(10, 0)]).toEqual([50, 50, null]);
  });
});

describe("«Nueva cuenta» paso a paso (CTA-32)", () => {
  const r = respuestasIniciales("PEN");
  const visa: Respuestas = { ...r, tipo: TARJETA, nombre: "Visa", saldo: "300", corte: 10, pago: 25, aviso: 3 };
  it("las preguntas de la app: la tarjeta suma cierre y pago, y el aviso solo si se sabe cuándo se paga; en «Solo gastos», sin saldo", () => {
    expect(pasosDe(r, false)).toEqual(["tipo", "moneda", "nombre", "saldo", "resumen"]);
    expect(pasosDe(visa, false)).toEqual(["tipo", "moneda", "nombre", "saldo", "corte", "pago", "aviso", "resumen"]);
    expect(pasosDe({ ...visa, pago: null }, true)).toEqual(["tipo", "moneda", "nombre", "corte", "pago", "resumen"]);
  });
  it("propone el nombre, y uno libre si ya hay una", () => {
    expect([nombrePropuesto("Efectivo", []), nombrePropuesto("General", []), nombrePropuesto("Efectivo", ["efectivo", "Efectivo 2"])]).toEqual(["Efectivo", "Mi dinero", "Efectivo 3"]);
  });
  it("crea lo mismo que el formulario: la deuda en negativo y el aviso", () => {
    expect(datosDe(visa, [], false)).toMatchObject({ nombre: "Visa", tipo: TARJETA, divisa: "PEN", saldo: -300, tarjeta: { corte: 10, pago: 25, aviso: true, dias_antes: 3, limite: null } });
    // Sin día de cierre, el mismo día; sin día de pago, sin aviso y el día 1 del modelo.
    expect(datosDe({ ...visa, corte: null }, [], false).tarjeta).toMatchObject({ corte: null, dias_antes: 0, aviso: true });
    expect(datosDe({ ...visa, pago: null }, [], false).tarjeta).toMatchObject({ pago: 1, aviso: false, dias_antes: 0 });
    expect(datosDe({ ...r, saldo: "50" }, [], true)).not.toHaveProperty("saldo");
  });
  it("«Usar formulario» se lleva lo respondido, y el nombre propuesto solo si ya se vio", () => {
    expect(alFormulario(visa, [], true)).toMatchObject({ tipo: TARJETA, nombre: "Visa", saldo: "300", corte: 10, pago: 25, aviso: true, diasAntes: 3 });
    expect([alFormulario(r, [], false).nombre, alFormulario(r, [], true).nombre]).toEqual(["", "Cuenta corriente"]);
  });
});
