/** EST-61 a EST-64, EST-67 y EST-70 a EST-72 · lo que pinta la pantalla con la nube de mentira. */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeAll, describe, expect, it, vi } from "vitest";
import { flujoDeCaja, type FilaLinea, type FlujoDeCaja, type MesDelFlujo } from "../../src/worker/lecturas/flujo";
import { lineaDelFlujo, type DetalleDeLinea } from "../../src/worker/lecturas/flujoLinea";
import { ahorro, ahorroPromedio, diferencia, estadoDeLinea, lineaUnica, mesesDentro, periodoDelMes, porRevisar } from "../../src/client/app/flujo/logica";
import { conTexto } from "../../src/client/i18n/areas/flujo-linea";
import { contexto, filas, LINEA } from "./nube";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, Desactualizado: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
vi.mock("../../src/client/app/mascota/Vacio", () => ({ Vacio: () => null }));
const cargar = (f: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href);
/** El texto a la vista, con espacios normales. */
const texto = (html: string) => html.replace(/<[^>]+>/g, "").replace(/&#x27;/g, "'").replace(/[\u00a0\u202f]/g, " ");
const pintar = (C: unknown, props: Record<string, unknown>) => renderToStaticMarkup(createElement(C as never, props as never));

let d: FlujoDeCaja;
const mes = (m: string) => d.meses.find((x) => x.mes === `${m}-01`)!;
beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
  d = await flujoDeCaja(contexto(filas()));
});

describe("los ingresos y los gastos", () => {
  const lado = async (m: MesDelFlujo, cual: "ingresos" | "gastos") => pintar((await cargar("flujo/Lineas.tsx")).Lineas, { m, lado: cual, divisa: "PEN", onAbrir: () => undefined });

  it("EST-63: los ingresos dicen de qué son", async () => {
    const s = texto(await lado(mes("2026-12"), "ingresos"));
    expect(s).toMatch(/Sueldo.*de S\/ 3,000\.00.*S\/ 3,000\.00/);
    expect(s).toMatch(/Freelance.*Falta recibir S\/ 800\.00/);
  });
  it("EST-64: cada categoría sale abierta en sus líneas y se puede plegar", async () => {
    const html = await lado(mes("2026-12"), "gastos");
    expect(html).toContain('aria-expanded="true"');
    expect(texto(html)).toMatch(/Hogar.*S\/ 1,620\.00.*Alquiler.*S\/ 1,500\.00.*Luz.*S\/ 120\.00/);
    expect(texto(html)).toMatch(/Sin subcategoríaS\/ 45\.00/);
  });
  it("EST-70 y EST-71: cómo cierra cada una, sus pagos y su original", async () => {
    const s = texto(await lado(mes("2026-12"), "gastos"));
    expect(s).toMatch(/Cierras en ~S\/ [\d.,]+ · S\/ [\d.,]+ sobre lo planeado/);
    expect(s).toContain("4 pagos + extra");
    expect(s).toContain("pagos planificados");
    expect(s).toContain("40.00 USD");
    expect(texto(await lado(mes("2027-01"), "gastos"))).not.toContain("Cierras en");
  });
  it("con uno o dos meses de registros sale el rango, no una cifra", async () => {
    const poca = await flujoDeCaja(contexto(filas("2026-11")));
    const s = texto(await lado(poca.meses.find((m) => m.tipo === "hoy")!, "gastos"));
    expect(s).toMatch(/Cierras entre S\/ [\d.,]+ y S\/ [\d.,]+/);
    expect(s).toContain("Poca certeza: solo tienes un mes de registros.");
  });
  it("todo importe se puede tapar con el ojo", async () => {
    for (const cual of ["ingresos", "gastos"] as const) {
      const fuera = (await lado(mes("2026-12"), cual)).replace(/<span class="(?:monto )?amt-s[^"]*">(?:<span[^>]*>[^<]*<\/span>|[^<])*<\/span>/g, "");
      expect(texto(fuera)).not.toMatch(/S\/|USD/);
    }
  });
});

describe("la cifra de arriba (EST-72)", () => {
  it("es con cuánto termina el mes elegido, en su tiempo", async () => {
    const { rotuloDelMes } = await cargar("FlujoDeCaja.tsx");
    expect(["2026-11", "2026-12", "2027-01"].map((m) => rotuloDelMes(mes(m), d.hoy))).toEqual(["Terminaste con", "Terminas con", "Terminarías con"]);
  });
  it("sin cuentas en el saldo, lo que queda o falta ese mes", async () => {
    const { rotuloDelMes } = await cargar("FlujoDeCaja.tsx");
    const sin = (m: string) => rotuloDelMes({ ...mes(m), cierra: null }, d.hoy);
    expect([sin("2026-10"), sin("2026-12"), sin("2027-01")]).toEqual(["En octubre te faltaron", "Este mes te quedaría", "En enero de 2027 te quedaría"]);
  });
});

describe("las gráficas (EST-67)", () => {
  it("«Ahorro mensual»: lo guardado contra el plan; los meses que vienen, solo el plan", () => {
    const a = ahorro(d.meses);
    const dic = a.find((x) => x.mes === "2026-12-01")!;
    expect(dic).toEqual({ mes: "2026-12-01", real: 454.1, plan: 800.07 });
    expect(a.at(-1)!.real).toBeNull();
    const reales = a.filter((x) => x.real !== null).map((x) => x.real!);
    expect(reales).toHaveLength(4);
    expect(ahorroPromedio(a)).toBeCloseTo(reales.reduce((x, y) => x + y, 0) / 4, 2);
    expect(ahorroPromedio(a.slice(3))).toBeNull();
  });
  it("«Gastos por revisar»: solo donde, en promedio, se pasa, del mayor al menor", () => {
    const l = (id: string, real: number, plan: number): FilaLinea => ({ id, nombre: id, icono: null, color: null, real, falta: 0, plan, plan_aproximado: false, partes: [], original: null, pagos: null, cierre: null });
    const m = (n: string, tipo: MesDelFlujo["tipo"], ...lineas: FilaLinea[]) => ({ ...mes(n), tipo, gastos: lineas.map((x) => ({ ...x, lineas: [x] })) });
    // Taxi: +30 y −10, +10 al mes. Cine: +40 y +20, +30 al mes. Luz se queda corta. Lo que viene no cuenta.
    const meses = [m("2026-11", "real", l("Taxi", 130, 100), l("Cine", 90, 50), l("Luz", 80, 100)), m("2026-12", "hoy", l("Taxi", 90, 100), l("Cine", 70, 50), l("Luz", 90, 100)), m("2027-01", "estimado", l("Luz", 900, 100))];
    expect(porRevisar(meses).map((x) => [x.linea.nombre, x.gastado, x.plan, x.demas])).toEqual([["Cine", 80, 50, 30], ["Taxi", 110, 100, 10]]);
  });
  it("lo dicen con palabras", async () => {
    const { AhorroMensual, GastosPorRevisar } = await cargar("flujo/Graficas.tsx");
    const nada = () => undefined;
    expect(texto(pintar(AhorroMensual, { meses: d.meses, elegido: mes("2026-12"), divisa: "PEN", hoy: d.hoy, onElegir: nada }))).toMatch(/Promedio de 4 meses · De (septiembre|setiembre) a diciembre/);
    expect(texto(pintar(GastosPorRevisar, { meses: d.meses, divisa: "PEN", hoy: d.hoy, onAbrir: nada }))).toContain("En promedio, últimos 4 meses: en Restaurantes te pasaste por S/ 698.90 al mes.");
    expect(texto(pintar(GastosPorRevisar, { meses: d.meses.slice(3), divisa: "PEN", hoy: d.hoy, onAbrir: nada }))).not.toContain("En promedio, últimos");
  });
});

describe("el detalle de una línea", () => {
  const como = async (linea: string, m = "2026-12") => {
    const x: DetalleDeLinea = await lineaDelFlujo(contexto(filas()), new URLSearchParams({ linea, mes: m }));
    const { metodo, texto: t } = (await cargar("flujo/DetalleLinea.tsx")).comoSeCalcula(x) as { metodo: string; texto: unknown };
    return [metodo, texto(renderToStaticMarkup(createElement("p", null, t as never)))];
  };
  it("dice de dónde sale el límite, con las palabras del iPhone", async () => {
    expect(await como(LINEA.restaurantes)).toEqual(["Promedio 6 meses", "Promedio de los últimos 6 meses, sin octubre por ser montos aislados. Se actualiza solo cada mes."]);
    expect(await como(LINEA.suscripciones)).toEqual(["Pagos planificados", "Suma de 4 pagos + S/ 30.00 extra. Se actualiza solo cuando cambias un pago."]);
    expect(await como(LINEA.seguro)).toEqual(["Monto fijo en USD", "Monto fijo de 40.00 USD cada mes. En PEN sube y baja con el tipo de cambio."]);
    expect(await como(LINEA.alquiler)).toEqual(["Monto fijo", "Monto fijo: el mismo número cada mes."]);
    expect((await como(LINEA.restaurantes, "2027-02"))[1]).toBe("Monto ajustado manualmente");
  });
  it("«Ver en Registros» abre ese mes", () => {
    expect(periodoDelMes("2026-12-01", "2026-12-18")).toBe("mes");
    expect(periodoDelMes("2026-11-01", "2026-12-18")).toBe("pasado");
    expect(periodoDelMes("2026-02-01", "2026-12-18")).toBe("2026-02-01_2026-02-28");
  });
});

describe("piezas sueltas", () => {
  it("cómo va una línea: pasarse es malo en un gasto y recibir de más, no", () => {
    const l = (real: number, falta: number, plan = 100) => ({ real, falta, plan });
    expect(estadoDeLinea(l(120, 0), "hoy", false)).toEqual({ como: "pasaste", importe: 20 });
    expect(estadoDeLinea(l(120, 0), "hoy", true)).toEqual({ como: "de_mas", importe: 20 });
    expect(estadoDeLinea(l(60, 30), "hoy", false)).toEqual({ como: "faltan", importe: 30 });
    expect(estadoDeLinea(l(60, 0), "real", false)).toEqual({ como: "sobro", importe: 40 });
    expect(estadoDeLinea(l(60, 0), "real", true)).toEqual({ como: "falto_recibir", importe: 40 });
    expect(estadoDeLinea(l(100, 0), "hoy", true)).toBeNull();
    expect(estadoDeLinea(l(0, 100), "estimado", false)).toBeNull();
  });
  it("contra lo planeado", () => {
    expect(diferencia(1160, 900)).toEqual({ como: "sobre", importe: 260 });
    expect(diferencia(760, 900)).toEqual({ como: "debajo", importe: 140 });
    expect(diferencia(900, 900)).toEqual({ como: "justo", importe: 0 });
    expect(diferencia(900, 0)).toBeNull();
  });
  it("una categoría con una sola línea de su nombre es esa línea", () => {
    const m = mes("2026-12");
    expect(lineaUnica(m.gastos.find((f) => f.nombre === "Transporte")!)?.nombre).toBe("Transporte");
    expect(lineaUnica(m.gastos.find((f) => f.nombre === "Salud")!)).toBeNull();
    expect(lineaUnica(m.gastos.find((f) => f.nombre === "Hogar")!)).toBeNull();
  });
  it("los meses dentro del límite cuentan los cerrados", () => {
    const h = (m: string, real: number) => ({ mes: `${m}-01`, real, limite: 100, aislado: false });
    expect(mesesDentro([h("2026-10", 100), h("2026-11", 130), h("2026-12", 5)], "2026-12-18", false)).toEqual({ dentro: 1, de: 2 });
    expect(mesesDentro([h("2026-12", 5)], "2026-12-18", true)).toEqual({ dentro: 0, de: 1 });
  });
  it("las plantillas de la app: en orden, con número y con «%%»", () => {
    expect(conTexto("%1$@ y %2$@ pesan %3$d %%.", "a", "b", 42)).toBe("a y b pesan 42 %.");
    expect(conTexto("Suma de %d pagos.", 3)).toBe("Suma de 3 pagos.");
  });
});
