/** La dirección de Estadísticas, los filtros de la Comparativa y el próximo resumen (YAL-876): los ejemplos de los tickets. */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Categoria, Filtros } from "../../src/client/app/api";
import { fraseDelEnvio, proximoEnvio } from "../../src/client/app/ajustes/proximoEnvio";
import { estadoAlEntrar, type EstadoEst } from "../../src/client/app/estadisticas/tipos";
import { combinar, destinoCompartido, haciaEstadisticas } from "../../src/client/app/filtrosCompartidos";
import { leerDireccion } from "../../src/client/app/navegacion";
import { fijarPreferencias } from "../../src/client/app/preferencias";
import type { Comparativa } from "../../src/worker/lecturas/comparativa";
import type { Periodo } from "../../src/worker/lecturas/periodos";
import { recordarContra } from "../../src/client/app/estadisticas/contra";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, Desactualizado: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
vi.mock("../../src/client/app/mascota/Vacio", () => ({ Vacio: () => null }));
vi.setConfig({ testTimeout: 30_000 });

const pantalla = (await import(/* @vite-ignore */ new URL("../../src/client/app/Reportes.tsx", import.meta.url).href)) as {
  estadoDe: (q: Record<string, string>, guardado?: string) => { periodo: Periodo; filtros: Filtros };
  filtrosDeFila: (c: readonly { dimension: string; clave: string | null; divisa?: string | null }[], f: Filtros, cats?: readonly Categoria[], porLinea?: boolean) => Filtros | null;
  enRegistros: (f: Filtros | null, p: Periodo, home: string) => { url: string; texto: string } | null;
  fraseDelNeto: (d: Pick<Comparativa, "anterior" | "neto" | "divisa">, hoy: string) => string;
};

const uno = (n: number) => `aaaaaaaa-0000-4000-8000-${String(n).padStart(12, "0")}`;
const [BCP, VISA, COMIDA, MERCADO, CENAS] = [1, 2, 3, 4, 5].map(uno) as [string, string, string, string, string];
const normal = (s: string) => s.replace(/[\u00a0\u202f\u2009]/g, " ");
const MES: Periodo = { tipo: "mes" };

afterEach(() => {
  fijarPreferencias(null);
  recordarContra("anterior");
});

describe("EST-41 · el enlace de Estadísticas lleva lo que se ve", () => {
  const alOtroLado = (url: string) => estadoAlEntrar("", leerDireccion(url, "panel").q, MES);

  it("la Distribución de noviembre se abre en Distribución y en noviembre, no en el Resumen de este mes", () => {
    const e: EstadoEst = { periodo: { tipo: "rango", desde: "2026-11-01", hasta: "2026-11-30" }, tab: "distribucion", lado: "gasto", dim: "comercios", filtros: { cuenta: BCP, no_categoria: `${COMIDA},${CENAS}`, necesidad: "esencial", divisa: "PEN", tipo: "gasto" }, contra: "anio" };
    expect(alOtroLado(haciaEstadisticas(e).url)).toEqual(e);
  });
  it("con lo de siempre, la dirección queda limpia", () => {
    expect(haciaEstadisticas({ periodo: MES, tab: "resumen", lado: "gasto", dim: "categorias", filtros: {} }).url).toBe("/estadisticas");
  });
  it("al recargar se sigue comparando con el año pasado, aunque se eligiera en otra pantalla", () => {
    const { url, texto } = haciaEstadisticas({ periodo: { tipo: "pasado" }, tab: "resumen", lado: "gasto", dim: "categorias", filtros: {} }, "anio");
    expect(estadoAlEntrar(texto, leerDireccion(url, "panel").q, MES)).toMatchObject({ contra: "anio", periodo: { tipo: "pasado" } });
  });
  it("ni el importe ni la nota se escriben en ella; el historial los conserva", () => {
    const e: EstadoEst = { periodo: MES, tab: "tendencias", lado: "gasto", dim: "categorias", filtros: { divisa: "PEN", monto: "mayor:1234", nota: "farmacia" } };
    const { url, texto } = haciaEstadisticas(e);
    expect(url).not.toMatch(/1234|farmacia|monto|nota/);
    expect(alOtroLado(url).filtros).toEqual({ divisa: "PEN" });
    expect(estadoAlEntrar(texto, leerDireccion(url, "panel").q, MES).filtros).toEqual(e.filtros);
  });
  it("veinte categorías caben: cortarlas enseñaría otras cifras al otro lado", () => {
    const categoria = Array.from({ length: 20 }, (_, i) => uno(100 + i)).join(",");
    expect(alOtroLado(haciaEstadisticas({ periodo: MES, tab: "resumen", lado: "gasto", dim: "categorias", filtros: { categoria } }).url).filtros).toEqual({ categoria });
  });
  it("un valor que no vale se quita en vez de dejar la pantalla sin cargar", () => {
    expect(alOtroLado(`/estadisticas?pestana=otra&periodo=ayer&cuenta=x,${BCP}&necesidad=todas&divisa=soles&dim=nada`)).toEqual({ periodo: MES, tab: "resumen", lado: "gasto", dim: "categorias", filtros: { cuenta: BCP } });
  });
});

describe("EST-40 · período y filtros siguen por el menú", () => {
  const pasado: Periodo = { tipo: "pasado" };
  it("filtras por BCP en Estadísticas y pasas a Registros o a Reportes: el filtro sigue", () => {
    const c = combinar(null, "estadisticas", pasado, { cuenta: BCP, nota: "luz" });
    const reg = destinoCompartido("registros", "panel", c);
    expect(leerDireccion(reg.url, "panel").q).toEqual({ periodo: "pasado", cuenta: BCP });
    expect(JSON.parse(reg.texto).filtros).toEqual({ cuenta: BCP, nota: "luz" });
    const rep = destinoCompartido("reportes", "panel", c);
    expect(pantalla.estadoDe(leerDireccion(rep.url, "panel").q, rep.texto)).toMatchObject({ periodo: pasado, filtros: { cuenta: BCP, nota: "luz" } });
  });
  it("y al revés, de la Comparativa a las demás; «Transferencia» se queda para Registros", () => {
    const antes = combinar(null, "registros", MES, { tipo: "transferencia" });
    const rep = destinoCompartido("reportes", "panel", antes);
    expect(pantalla.estadoDe(leerDireccion(rep.url, "panel").q, rep.texto).filtros).toEqual({});
    const c = combinar(antes, "reportes", MES, { cuenta: VISA });
    expect(c.filtros).toEqual({ tipo: "transferencia", cuenta: VISA });
    const est = destinoCompartido("estadisticas", "panel", c);
    expect(estadoAlEntrar(est.texto, leerDireccion(est.url, "panel").q, MES).filtros).toEqual({ cuenta: VISA });
  });
});

describe("EST-49 · una fila de la Comparativa abre sus registros con los filtros puestos", () => {
  const cats = [{ id: COMIDA, subcategorias: [{ id: MERCADO }, { id: CENAS }] }] as unknown as Categoria[];
  const gasto = { dimension: "tipo", clave: "gasto" };
  it("los del filtro más lo de la fila", () => {
    const f = pantalla.filtrosDeFila([gasto, { dimension: "categoria", clave: COMIDA }], { cuenta: VISA, nota: "cena", no_categoria: CENAS }, cats);
    expect(f).toEqual({ cuenta: VISA, nota: "cena", no_categoria: CENAS, categoria: COMIDA });
    const a = pantalla.enRegistros(f, { tipo: "pasado" }, "panel")!;
    expect(leerDireccion(a.url, "panel").q).toEqual({ periodo: "pasado", cuenta: VISA, categoria: COMIDA });
    expect(JSON.parse(a.texto).filtros).toEqual(f);
  });
  it("con solo una de sus subcategorías filtrada, la fila de la categoría no abre la categoría entera", () => {
    expect(pantalla.filtrosDeFila([gasto, { dimension: "categoria", clave: COMIDA }], { categoria: MERCADO }, cats)).toEqual({ categoria: MERCADO });
    expect(pantalla.filtrosDeFila([gasto, { dimension: "categoria", clave: COMIDA }], { categoria: `${COMIDA},${uno(9)}` }, cats)).toEqual({ categoria: COMIDA });
  });
  it("por línea, la principal de la tarjeta es solo su divisa", () => {
    const fila = [gasto, { dimension: "cuenta", clave: VISA, divisa: "PEN" }];
    expect(pantalla.filtrosDeFila(fila, {}, [], true)).toEqual({ cuenta: VISA, divisa: "PEN" });
    expect(pantalla.filtrosDeFila(fila, {})).toEqual({ cuenta: VISA });
  });
});

describe("EST-55 · «Te quedó» dice qué es y cuánto quedó antes", () => {
  const frase = (desde: string, hasta: string, anterior: number | null, aprox = false) =>
    normal(pantalla.fraseDelNeto({ divisa: "PEN", anterior: { desde, hasta }, neto: { actual: 1, anterior, variacion: null, aproximado: false, anteriorAproximado: aprox } }, "2026-12-29"));
  it("un mes, un tramo de días y un año, como en la app", () => {
    expect(frase("2026-11-01", "2026-11-30", 300)).toBe("Ingresos menos gastos. En noviembre te quedaron S/ 300.00.");
    expect(frase("2025-12-01", "2025-12-31", -50)).toBe("Ingresos menos gastos. En diciembre de 2025 te faltaron S/ 50.00.");
    expect(frase("2026-11-01", "2026-11-29", 300, true)).toMatch(/^Ingresos menos gastos\. El 1.29 de noviembre te quedaron ≈ S\/ 300\.00\.$/);
    expect(frase("2025-01-01", "2025-12-31", 300)).toBe("Ingresos menos gastos. En 2025 te quedaron S/ 300.00.");
  });
  it("sin nada con qué comparar, solo qué es", () => {
    expect(frase("2026-11-01", "2026-11-30", null)).toBe("Ingresos menos gastos.");
  });
});

describe("EST-75 · cuándo llega el próximo resumen y qué días cuenta", () => {
  // Los casos de `ReportUpcomingLogic` de la app. El 29 de diciembre de 2026 es martes.
  const ahora = new Date(2026, 11, 29, 10, 0);
  const dia = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
  const envio = (...[tipo, cual, a = ahora, h = 9]: [Parameters<typeof proximoEnvio>[0], Parameters<typeof proximoEnvio>[1], Date?, number?]) => {
    const e = proximoEnvio(tipo, cual, h, 0, a);
    return e && [dia(e.cuando), dia(e.desde), dia(e.hasta)];
  };
  it("el del lunes cuenta la semana cerrada; el del domingo, hasta ese día", () => {
    expect(envio("weeklyReport", "monday")).toEqual(["2027-01-04", "2026-12-28", "2027-01-03"]);
    expect(envio("weeklyReport", "sunday")).toEqual(["2027-01-03", "2026-12-28", "2027-01-03"]);
  });
  it("el del día 1 cuenta el mes anterior; el del último día, el que se cierra", () => {
    expect(envio("monthlyReport", "firstDay")).toEqual(["2027-01-01", "2026-12-01", "2026-12-31"]);
    expect(envio("monthlyReport", "lastDay")).toEqual(["2026-12-31", "2026-12-01", "2026-12-31"]);
    expect(envio("monthlyReport", "lastDay", new Date(2028, 1, 1))).toEqual(["2028-02-29", "2028-02-01", "2028-02-29"]);
  });
  it("hoy, si la hora aún no llegó; si ya pasó, el siguiente", () => {
    const lunes = new Date(2026, 11, 28, 9, 0);
    expect(envio("weeklyReport", "monday", lunes)?.[0]).toBe("2026-12-28");
    expect(envio("weeklyReport", "monday", new Date(2026, 11, 28, 9, 1))?.[0]).toBe("2027-01-04");
    expect(envio("monthlyReport", "firstDay", new Date(2027, 0, 1, 9, 1))?.[0]).toBe("2027-02-01");
  });
  it("se lee como en la app, y el diario no lo lleva", () => {
    const f = (...a: Parameters<typeof fraseDelEnvio>) => normal(fraseDelEnvio(...a) ?? "");
    expect(f("weeklyReport", { dato: "expenses", dia: "monday" }, 9, 0, ahora)).toMatch(/^El lunes a las 9:00.*, con lo que gastaste del lunes 28 al domingo 3$/);
    expect(f("weeklyReport", { dato: "balance", dia: "sunday" }, 9, 0, ahora)).toMatch(/^El domingo a las 9:00.*, con tu saldo al domingo 3$/);
    expect(f("monthlyReport", { dato: "income", dia: "firstDay" }, 9, 0, ahora)).toMatch(/^El 1 de enero a las 9:00.*, con lo que recibiste en diciembre$/);
    expect(fraseDelEnvio("dailyReport", { dato: "expenses", dia: "monday" }, 9, 0, ahora)).toBeNull();
  });
});
