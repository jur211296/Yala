/** Lo que se ve de los filtros y los remates de Estadísticas (YAL-875): las piezas que pinta la página, con los ejemplos de los tickets. */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { afterEach, describe, expect, it, vi } from "vitest";
import { montoHasta, type OpcionesRegistros } from "../../src/client/app/api";
import { accionesDeHoy, loQueFaltaPagar } from "../../src/client/app/estadisticas/decidir";
import { cuantosFiltros, leerEstado, soloTipo, type Estadisticas, type Reparto, type Trozo, type TrozoCategoria } from "../../src/client/app/estadisticas/tipos";
import { combinar, destinoCompartido } from "../../src/client/app/filtrosCompartidos";
import { fijarPreferencias } from "../../src/client/app/preferencias";
import { PREFERENCIAS_DE_FABRICA } from "../../src/worker/lecturas/preferencias";

// La hoja mira quién la abrió en el documento, que aquí no hay: solo interesa lo de dentro.
vi.mock("../../src/client/app/Hoja", () => ({ Hoja: ({ children }: { children: unknown }) => children }));

const APP = new URL("../../src/client/app/", import.meta.url);
const cargar = (f: string) => import(/* @vite-ignore */ new URL(f, APP).href);
const texto = (html: string) => html.replace(/<[^>]+>/g, "|").replace(/\|+/g, "|").replace(/[\u00a0\u202f]/g, " ");
const nada = () => undefined;
// Cada pieza se importa dentro de su prueba: la primera compila media página y en una máquina ocupada pasa de los 5 s.
vi.setConfig({ testTimeout: 30_000 });

const trozo = (nombre: string, importe: number, porcentaje = 0, over: Partial<Trozo> = {}): Trozo => ({ id: nombre, nombre, categoria: nombre, categoria_id: nombre, importe, porcentaje, movimientos: 2, aproximado: false, anterior: null, variacion: null, icono: null, color: null, ...over });
const cat = (t: Trozo): TrozoCategoria => ({ ...t, ingreso: false, subcategorias: [] });
const reparto = (over: Partial<Reparto> = {}): Reparto => ({ total: 0, variacion: null, aproximado: false, categorias: [], subcategorias: [], comercios: [], cuentas: [], etiquetas: [], necesidades: [], ...over });
const datos = (gasto: Partial<Reparto>, ingreso: Partial<Reparto> = {}) =>
  ({ resumen: { movimientos: 9 }, distribucion: { divisa: "PEN", ...reparto(gasto) }, distribucion_ingreso: reparto(ingreso), distribucion_ambos: reparto() }) as unknown as Estadisticas;

afterEach(() => fijarPreferencias(null));

async function distribucion(d: Estadisticas, over: object = {}): Promise<string> {
  const { Distribucion } = await cargar("estadisticas/Distribucion.tsx");
  return renderToStaticMarkup(createElement(Distribucion, { d, lado: "gasto", dim: "categorias", contra: "frente a 1–29 nov", vistazo: { titulo: "", anterior: null }, enCurso: false, soloGastos: false, unLado: false, query: "periodo=mes", onLado: nada, onDim: nada, onAbrir: nada, onRegistros: nada, ...over }));
}

describe("EST-21 · la hoja de filtros es la de Registros", () => {
  const opciones: OpcionesRegistros = {
    cuentas: [{ id: "c1", nombre: "BCP", divisa: "PEN", archivada: false, color: null }],
    categorias: [{ id: "k1", nombre: "Alimentación", color: null, ingreso: false, subcategorias: [] }],
    etiquetas: [{ id: "e1", nombre: "Viaje" }],
    divisas: ["PEN", "USD"],
  } as unknown as OpcionesRegistros;
  const hoja = async (over: object = {}) => {
    const { HojaFiltros } = await cargar("RegistrosFiltros.tsx");
    return texto(renderToStaticMarkup(createElement(HojaFiltros, { filtros: {}, opciones, fallo: false, onRetry: nada, onAplicar: nada, onClose: nada, ...over })));
  };
  it("cuentas, tipo, categorías, etiquetas, necesidad, moneda y monto; sin transferencias, que aquí no cuentan", async () => {
    const h = await hoja({ sinTransferencias: true });
    for (const x of ["Cuentas", "Tipo", "Gastos", "Ingresos", "Alimentación", "Viaje", "Esencial", "Moneda", "USD", "Monto"]) expect(h, x).toContain(`|${x}|`);
    expect(h).not.toContain("Transferencia");
    expect(await hoja()).toContain("Transferencia");
  });
  it("lo elegido se guarda, se cuenta y viaja a las otras pantallas; una transferencia traída de Registros, no", () => {
    const f = { divisa: "USD", categoria: "a,b", tipo: "gasto", monto: "mayor:10", nota: "taxi" };
    const e = leerEstado(JSON.stringify({ filtros: f }));
    expect(e.filtros).toEqual(f);
    expect(cuantosFiltros(e.filtros)).toBe(6);
    expect(soloTipo(f)).toBe("gasto");
    expect(soloTipo({ tipo: "gasto,ingreso" })).toBeNull();
    expect(leerEstado('{"filtros":{"tipo":"transferencia"}}').filtros).toEqual({});
    const c = combinar(null, "estadisticas", { tipo: "mes" }, f);
    expect(JSON.parse(destinoCompartido("registros", "panel", c).texto).filtros).toEqual(f);
  });
  it("«Transferencia» no se ve aquí, pero Registros no la pierde al cambiar otro filtro", () => {
    const antes = combinar(null, "registros", { tipo: "mes" }, { tipo: "transferencia" });
    expect(combinar(antes, "estadisticas", { tipo: "mes" }, { divisa: "USD" }).filtros).toEqual({ tipo: "transferencia", divisa: "USD" });
    expect(combinar(antes, "estadisticas", { tipo: "mes" }, { tipo: "gasto" }).filtros).toEqual({ tipo: "gasto" });
    const dos = combinar(null, "registros", { tipo: "mes" }, { tipo: "gasto,transferencia", divisa: "USD" });
    expect(combinar(dos, "estadisticas", { tipo: "mes" }, { tipo: "gasto" }).filtros).toEqual({ tipo: "gasto,transferencia" });
    expect(combinar(dos, "estadisticas", { tipo: "mes" }, { divisa: "USD" }).filtros).toEqual({ divisa: "USD" });
    // Quitar todos los que se ven los quita todos.
    expect(combinar(dos, "estadisticas", { tipo: "mes" }, {}).filtros).toEqual({});
  });
  it("«Ver las compras» de los gastos hormiga no pierde el importe ya filtrado", () => {
    expect([montoHasta(undefined, 20), montoHasta("menor:15", 20), montoHasta("mayor:5", 20), montoHasta("entre:5:50", 20)]).toEqual(["menor:20.01", "menor:15.00", "entre:5.01:20.00", "entre:5:20.00"]);
  });
});

describe("EST-27 · el recorrido del dinero", () => {
  const catorce = Array.from({ length: 14 }, (_, i) => cat(trozo(`Categoría ${i + 1}`, 10 * (i + 1))));
  const pintar = async () => {
    const { Recorrido } = await cargar("estadisticas/Sankey.tsx");
    return texto(renderToStaticMarkup(createElement(Recorrido, { d: datos({ categorias: catorce }, { subcategorias: [trozo("Sueldo", 2100)] }), enCurso: false, soloGastos: false, query: "periodo=pasado", onAbrir: nada })));
  };
  it("con 14 categorías las nombra todas, y lo que sobra es «Diferencia»", async () => {
    const h = await pintar();
    for (let i = 1; i <= 14; i++) expect(h).toContain(`|Categoría ${i}|`);
    expect(h).not.toContain("Otros");
    expect(h).toContain("|Diferencia|");
    expect(h).not.toMatch(/Te qued/);
  });
  it("deja elegir montos o porcentajes, y la tabla para lectores lleva los dos", async () => {
    const h = await pintar();
    expect(h).toContain("|S/|%|");
    // 1,050 de 2,100.
    expect(h).toMatch(/\|Diferencia\|S\/ 1,050\.00 \(50 %\)\|/);
  });
});

describe("EST-29 · cada fila", () => {
  const lista = Array.from({ length: 13 }, (_, i) => cat(trozo(`C${i}`, 100 - i, i === 0 ? 12.4 : 7, { variacion: i === 0 ? 24 : null })));
  it("el porcentaje con un decimal y su cambio contra el período anterior; diez y «Y 3 más»", async () => {
    const h = texto(await distribucion(datos({ categorias: lista }))).split("|En qué gastaste|")[1]!;
    expect(h).toMatch(/\|C0\|12\.4 %\|\+\|24 %\|/);
    expect(h).toContain("|C9|");
    expect(h).not.toContain("|C10|");
    expect(h).toContain("Y 3 más");
  });
  it("sin «Mostrar variaciones», solo el porcentaje", async () => {
    fijarPreferencias({ ...PREFERENCIAS_DE_FABRICA, variaciones: false });
    expect(texto(await distribucion(datos({ categorias: lista })))).toMatch(/\|C0\|12\.4 %\|S\//);
  });
});

describe("EST-30 · las etiquetas", () => {
  it("con 12 se ven 8 y el resto se abre; tocar una no hace nada nuevo", async () => {
    const h = await distribucion(datos({ etiquetas: Array.from({ length: 12 }, (_, i) => trozo(`E${i}`, 50 - i)) }));
    expect(texto(h)).toContain("|E7|");
    expect(texto(h)).not.toContain("|E8|");
    expect(h).toMatch(/<button type="button" class="est-mas" aria-expanded="false">y 4 más<\/button>/i);
    expect(h).not.toMatch(/<button(?:(?!<\/button>).)*>E0</);
  });
});

describe("EST-31 y EST-32 · la necesidad", () => {
  const necesidades = [trozo("esencial", 500, 50, { anterior: 400, variacion: 25 }), trozo("prioritaria", 100, 10, { anterior: 0 }), trozo("opcional", 150, 15, { anterior: 200, variacion: -25 }), trozo("sin_clasificacion", 250, 25, { anterior: 0 })];
  it("en Distribución, cada una con lo de antes; lo que no tiene clasificación, aparte", async () => {
    const h = texto(await distribucion(datos({ necesidades })));
    expect(h).toMatch(/Esencial.*500\|?\.00.*antes S\/ 400\.00/);
    expect(h).toContain("Sin clasificación");
  });
  it("en Resumen, tres partes: lo que no tiene clasificación suma con Opcional, como en la app", async () => {
    const { necesidadesDelResumen, NecesidadEnResumen } = await cargar("estadisticas/Distribucion.tsx");
    expect((necesidadesDelResumen(necesidades) as Trozo[]).map((x) => [x.id, x.importe])).toEqual([["esencial", 500], ["prioritaria", 100], ["opcional", 400]]);
    expect((necesidadesDelResumen([trozo("sin_clasificacion", 80)]) as Trozo[]).map((x) => [x.id, x.importe])).toEqual([["opcional", 80]]);
    const h = renderToStaticMarkup(createElement(NecesidadEnResumen, { lista: necesidades }));
    expect(texto(h)).toMatch(/Esencial \|50 %.*Prioritaria \|10 %.*Opcional \|40 %/);
    expect(h).not.toContain("<button");
  });
});

describe("EST-34 · «Para decidir hoy» respeta lo que se apagó", () => {
  const compromisos = { pendiente: 145, fechas_pendientes: 2, suscripciones: { importe: 45, cuantos: 1 } };
  it("pagos y suscripciones van por separado", () => {
    expect(loQueFaltaPagar(compromisos, { pagos: true, suscripciones: true })).toEqual({ importe: 145, cuantos: 2 });
    expect(loQueFaltaPagar(compromisos, { pagos: false, suscripciones: true })).toEqual({ importe: 45, cuantos: 1 });
    expect(loQueFaltaPagar(compromisos, { pagos: true, suscripciones: false })).toEqual({ importe: 100, cuantos: 1 });
    const nadaQuePagar = loQueFaltaPagar(compromisos, { pagos: false, suscripciones: false });
    expect(accionesDeHoy({ presupuestos: [], pagar: { ...nadaQuePagar, hasta: "2026-12-31" }, gastoDiario: 10, variacionDiaria: null })).toEqual([]);
  });
  it("unas preferencias a medias no dejan el Resumen sin saber qué enseñar", async () => {
    const { prefs } = await cargar("preferencias.ts");
    fijarPreferencias({ resumen: { presupuestos: false } } as never);
    expect(prefs().resumen).toMatchObject({ presupuestos: false, cifras: true, observaciones: true });
  });
});

describe("EST-39 · los «?»", () => {
  it("cada tarjeta de Distribución tiene el suyo, y dice de qué tarjeta es", async () => {
    const h = await distribucion(datos({ categorias: [cat(trozo("Hogar", 10, 100))], etiquetas: [trozo("Viaje", 5)], necesidades: [trozo("esencial", 10, 100)] }));
    const nombres = [...h.matchAll(/class="ayuda"[^>]*aria-label="([^"]+)"/g)].map((m) => m[1]);
    expect(nombres).toEqual(["A dónde va tu dinero", "En qué gastaste", "Por necesidad", "Por etiqueta"].map((x) => `${x}. ¿Qué estás viendo?`));
  });
});
