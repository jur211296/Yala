/** Lo que la página decide sin pantalla (YAL-864): el filtro que sigue entre pantallas, el buscador de categorías y los atajos. */
import { describe, expect, it } from "vitest";
import { desempaquetar, empaquetar, mismosFiltros, type Categoria, type Filtros } from "../../src/client/app/api";
import { atajoDe, teclaDe, type Tecla } from "../../src/client/app/atajos";
import { consultaDeTexto, necesidadesQueCasan } from "../../src/client/app/buscarEnCampo";
import { leerEstado } from "../../src/client/app/estadisticas/tipos";
import { combinar, destinoCompartido, type Compartido } from "../../src/client/app/filtrosCompartidos";
import { leerDireccion } from "../../src/client/app/navegacion";

// Con la ruta en una variable: `tsconfig.json`, el del servidor, no compila JSX.
const APP = new URL("../../src/client/app/", import.meta.url);
const { categoriasQueCasan } = (await import(/* @vite-ignore */ new URL("RegistrosFiltros.tsx", APP).href)) as {
  categoriasQueCasan: (c: readonly Categoria[], texto: string) => { categoria: Categoria; sub: { nombre: string } | null }[];
};
const { leerEstadoPanel } = (await import(/* @vite-ignore */ new URL("panel/Tarjetas.tsx", APP).href)) as {
  leerEstadoPanel: (g: string, inicial: { tipo: "mes" }) => Compartido;
};

const MES = { tipo: "mes" } as const;
const PASADO = { tipo: "pasado" } as const;

describe("REG-23 · el filtro te sigue", () => {
  it("la cuenta BCP elegida en Registros está puesta al entrar en Estadísticas y en el Panel", () => {
    const c = combinar(null, "registros", PASADO, { cuenta: "bcp" });
    expect(leerEstado(destinoCompartido("estadisticas", "panel", c).texto)).toMatchObject({ periodo: PASADO, filtros: { cuenta: "bcp" } });
    expect(leerEstadoPanel(destinoCompartido("panel", "panel", c).texto, MES)).toEqual({ periodo: PASADO, filtros: { cuenta: "bcp" } });
  });
  it("y al revés: lo elegido en Estadísticas llega a Registros en la dirección y en su paso", () => {
    const c = combinar(null, "estadisticas", PASADO, { cuenta: "bcp", no_etiqueta: "viaje" });
    const { url, texto } = destinoCompartido("registros", "panel", c);
    expect(leerDireccion(url, "panel")).toEqual({ sec: "registros", id: null, q: { periodo: "pasado", cuenta: "bcp" } });
    expect(desempaquetar(texto, {}).filtros).toEqual({ cuenta: "bcp", no_etiqueta: "viaje" });
  });
  it("un filtro que la pantalla no tiene no se aplica en ella y se guarda para las demás", () => {
    const c = combinar(null, "registros", MES, { categoria: "comida", cuenta: "bcp", tipo: "gasto,transferencia" });
    // El Panel filtra como Estadísticas (PANEL-21): solo le falta la transferencia, que en él no cuenta.
    expect(leerEstadoPanel(destinoCompartido("panel", "panel", c).texto, MES).filtros).toEqual({ categoria: "comida", cuenta: "bcp", tipo: "gasto" });
    const trasElPanel = combinar(c, "panel", MES, { categoria: "comida", cuenta: "wise", tipo: "gasto" });
    expect(trasElPanel.filtros).toEqual({ categoria: "comida", tipo: "gasto,transferencia", cuenta: "wise" });
  });
  it("cambiar solo el período no quita filtros; quitar todos los que se ven los quita todos", () => {
    const c = combinar(null, "registros", MES, { categoria: "comida", cuenta: "bcp" });
    expect(combinar(c, "reportes", PASADO)).toEqual({ periodo: PASADO, filtros: c.filtros });
    expect(combinar(c, "panel", MES, {}).filtros).toEqual({});
    // En el Panel no se veía ninguno: lo de Registros sigue.
    expect(combinar({ periodo: MES, filtros: { tipo: "transferencia" } }, "panel", MES, {}).filtros).toEqual({ tipo: "transferencia" });
  });
  it("Reportes recibe el período y los filtros (EST-49); sin nada elegido, y en las demás secciones, la dirección de siempre", () => {
    const c = combinar(null, "registros", PASADO, { cuenta: "bcp" });
    expect(destinoCompartido("reportes", "panel", c)).toEqual({ url: "/reportes?periodo=pasado&cuenta=bcp", texto: empaquetar({ texto: "", filtros: { cuenta: "bcp" } }) });
    expect(destinoCompartido("cuentas", "panel", c)).toEqual({ url: "/cuentas", texto: "" });
    expect(destinoCompartido("registros", "panel", null)).toEqual({ url: "/registros", texto: "" });
    expect(destinoCompartido("panel", "panel", { periodo: MES, filtros: {} })).toEqual({ url: "/", texto: "" });
  });
  it("las compras de una tarjeta «hormiga» no se comparten", () => {
    expect(combinar(null, "registros", MES, { hormiga: "[]", cuenta: "bcp" }).filtros).toEqual({ cuenta: "bcp" });
  });
});

describe("REG-28 · el buscador de categorías", () => {
  const sub = (nombre: string) => ({ id: nombre, nombre }) as Categoria["subcategorias"][number];
  const cats = [
    { id: "1", nombre: "Alimentación", subcategorias: [sub("Restaurantes"), sub("Café")] },
    { id: "2", nombre: "Ocio", subcategorias: [sub("Cine"), sub("Comida fuera")] },
  ] as unknown as Categoria[];
  const casan = (q: string) => categoriasQueCasan(cats, q).map((x) => x.sub?.nombre ?? `${x.categoria.nombre} entera`);
  it("primero las categorías enteras y después las subcategorías, sin tildes ni mayúsculas", () => {
    expect(casan("ali")).toEqual(["Alimentación entera"]);
    expect(casan("ACION")).toEqual(["Alimentación entera"]);
    expect(casan("ci")).toEqual(["Alimentación entera", "Ocio entera", "Cine"]);
    expect(casan("cafe")).toEqual(["Café"]);
    expect(casan("  ")).toEqual([]);
  });
});

describe("REG-30 · ¿hay cambios sin aplicar?", () => {
  it("marcar lo mismo en otro orden no es un cambio", () => {
    const f: Filtros = { cuenta: "a,b", no_etiqueta: "x" };
    expect(mismosFiltros(f, { no_etiqueta: "x", cuenta: "b,a" })).toBe(true);
    expect(mismosFiltros(f, { cuenta: "a,b" })).toBe(false);
    expect(mismosFiltros({}, {})).toBe(true);
  });
});

describe("REG-38 · qué se le pide al servidor", () => {
  it("las necesidades las casa la página, con sus nombres", () => {
    expect(necesidadesQueCasan("ESENCIAL")).toEqual(["esencial"]);
    expect(consultaDeTexto("esencial")).toEqual({ texto: "esencial", necesidades: "esencial" });
    expect(consultaDeTexto("esencial", "nota")).toEqual({ texto: "esencial", campo: "nota" });
    expect(consultaDeTexto("")).toEqual({});
  });
  it("el campo va en el historial con el texto, y sin texto no hay campo", () => {
    expect(desempaquetar(empaquetar({ texto: "uber", filtros: {}, campo: "nota" }), {})).toEqual({ texto: "uber", filtros: {}, campo: "nota" });
    expect(empaquetar({ texto: "uber", filtros: {} })).toBe("uber");
    expect(empaquetar({ texto: "", filtros: {}, campo: "nota" })).toBe("");
  });
});

describe("PANEL-42 · los atajos", () => {
  const tecla = (key: string, o: Partial<Tecla> = {}): Tecla => ({ key, metaKey: false, ctrlKey: false, altKey: false, shiftKey: false, repeat: false, isComposing: false, ...o });
  const libre = { escribiendo: false, conHoja: false, solo: false };
  it("⌘K y Ctrl+K buscan, también escribiendo o con una hoja abierta", () => {
    for (const k of [{ metaKey: true }, { ctrlKey: true }]) expect(atajoDe(tecla("k", k), { escribiendo: true, conHoja: true, solo: false })).toEqual({ que: "buscar" });
    expect(atajoDe(tecla("K", { metaKey: true, shiftKey: true }), libre)).toBeNull();
  });
  it("las teclas sueltas", () => {
    expect(["n", "g", "i", ",", "e"].map((k) => atajoDe(tecla(k), libre)?.que)).toEqual(["nuevo", "gasto-grupo", "ia", "ajustes", "editar"]);
    expect([atajoDe(tecla("1"), libre), atajoDe(tecla("3"), libre), atajoDe(tecla("9"), libre)]).toEqual([{ que: "seccion", sec: "panel" }, { que: "seccion", sec: "registros" }, null]);
  });
  it("en un campo se escriben; con una hoja abierta solo editar", () => {
    for (const k of ["n", "g", "i", ",", "e", "1"]) expect(atajoDe(tecla(k), { ...libre, escribiendo: true })).toBeNull();
    expect(["n", "1", "e"].map((k) => atajoDe(tecla(k), { ...libre, conHoja: true })?.que ?? null)).toEqual([null, null, "editar"]);
  });
  it("⌘Z deshace, salvo escribiendo; lo demás con ⌘ es del navegador", () => {
    expect(atajoDe(tecla("z", { metaKey: true }), libre)).toEqual({ que: "deshacer" });
    expect(atajoDe(tecla("z", { metaKey: true }), { ...libre, escribiendo: true })).toBeNull();
    for (const k of ["n", "e", ",", "1"]) expect(atajoDe(tecla(k, { metaKey: true }), libre)).toBeNull();
  });
  it("una cuenta solo de Grupos no tiene registros ni Yala IA, y sí sus secciones", () => {
    const solo = { ...libre, solo: true };
    expect(["n", "i", "e"].map((k) => atajoDe(tecla(k), solo))).toEqual([null, null, null]);
    expect(atajoDe(tecla("1"), solo)).toEqual({ que: "seccion", sec: "grupos" });
    expect([teclaDe("grupos", true), teclaDe("grupos", false), teclaDe("ia", false), teclaDe("cuentas", false)]).toEqual(["1", "5", "I", null]);
  });
});
