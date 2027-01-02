/** YAL-930: las reglas del buscador del gasto, las mismas del iPhone (`ElegirGastoLogic`, `PeriodoElegirGastoLogic`). */
import { describe, expect, it } from "vitest";
import { activos, alternarCategoria, alternarSubcategoria, buscar, masRecientePrimero, mesesConGastos, numero, opcionesDe, porMeses, previaDe, quitar, SIN_FILTROS, sugerencias, topeDe, tramoDe, type Filtros } from "../../src/client/app/apuntar/gastosParaElegir";
import type { GastoParaElegir, NombresParaElegir } from "../../src/worker/lecturas/elegirGasto";

const HOY = "2027-01-15";
const NEC = { esencial: "Esencial", opcional: "Opcional", sin_clasificacion: "Sin clasificación" };
let n = 0;
const g = (fecha: string, importe: number, nota: string | null, mas: Partial<GastoParaElegir> = {}): GastoParaElegir => ({
  id: `g${++n}`, fecha, importe: -importe, divisa: "PEN", importe_en_divisa_preferida: -importe, nota, tipo: "gasto", categoria: "Comida", subcategoria: "Restaurantes", cuenta: "Visa", etiquetas: [], gasto_de_grupo: false,
  categoria_id: "comida", subcategoria_id: "rest", cuenta_id: "visa", icono: null, color: null, necesidad: "opcional", colores_de_etiquetas: [], etiquetas_id: [], creado: null, ...mas,
});
const CENA = g("2027-01-10", 100, "Cena con amigos");
const CAFE = g("2027-01-15", 12.5, "Café", { subcategoria: "Cafetería", subcategoria_id: "cafe", cuenta: "Efectivo", cuenta_id: "efectivo", necesidad: "esencial" });
const HOTEL = g("2026-08-31", 95, "Hotel Cusco", { categoria: "Viajes", categoria_id: "viajes", subcategoria: "Hospedaje", subcategoria_id: "hosp", cuenta: "Visa USD", cuenta_id: "visa-usd", divisa: "USD", importe_en_divisa_preferida: -350, etiquetas: ["Viaje"], etiquetas_id: ["viaje"] });
const AGOSTO = g("2026-08-03", 105, "Mercado", { categoria: "Comida", subcategoria: "Mercado", subcategoria_id: "merc" });
const TODOS = [CENA, CAFE, HOTEL, AGOSTO].sort(masRecientePrimero);
const NOMBRES: NombresParaElegir = {
  cuentas: [{ id: "visa", nombre: "Visa", principal: null }, { id: "visa-usd", nombre: "Visa USD", principal: "visa" }, { id: "efectivo", nombre: "Efectivo", principal: null }, { id: "vacia", nombre: "Vacía", principal: null }],
  categorias: [{ id: "comida", nombre: "Comida", color: null, subcategorias: [{ id: "rest", nombre: "Restaurantes" }, { id: "cafe", nombre: "Cafetería" }, { id: "nadie", nombre: "Nadie" }] }, { id: "viajes", nombre: "Viajes", color: null, subcategorias: [] }, { id: "casa", nombre: "Casa", color: null, subcategorias: [] }],
  etiquetas: [{ id: "viaje", nombre: "Viaje", color: null }, { id: "otra", nombre: "Otra", color: null }],
};
const opciones = opcionesDe(TODOS, NOMBRES, { ingreso: "PEN", preferida: "PEN" });
const ver = (f: Partial<Filtros>, texto = "") => buscar(TODOS, { texto, filtros: { ...SIN_FILTROS, ...f } }, { hoy: HOY, opciones, separador: ".", necesidades: NEC }).map((x) => x.nota);

describe("los filtros", () => {
  it("el período, con sus dos extremos dentro", () => {
    expect(tramoDe({ tipo: "d7" }, HOY)).toEqual({ desde: "2027-01-09", hasta: HOY });
    expect(tramoDe({ tipo: "d30" }, HOY)).toEqual({ desde: "2026-12-17", hasta: HOY });
    expect(ver({ periodo: { tipo: "hoy" } })).toEqual(["Café"]);
    expect(ver({ periodo: { tipo: "mes", mes: "2026-08" } })).toEqual(["Hotel Cusco", "Mercado"]);
    expect(ver({ periodo: { tipo: "rango", desde: "2026-08-31", hasta: "2026-08-03" } })).toEqual(["Hotel Cusco", "Mercado"]);
    expect(ver({ periodo: { tipo: "rango", desde: null, hasta: "2026-08-03" } })).toEqual(["Mercado"]);
  });
  it("la línea de una tarjeta es su tarjeta", () => {
    expect(ver({ cuentas: ["visa"] })).toEqual(["Cena con amigos", "Hotel Cusco", "Mercado"]);
    expect(opciones.cuentas.map((c) => c.id)).toEqual(["efectivo", "visa"]);
  });
  it("una categoría entera o solo sus subcategorías elegidas", () => {
    let f = alternarCategoria(SIN_FILTROS, "comida");
    expect(ver(f)).toEqual(["Café", "Cena con amigos", "Mercado"]);
    f = alternarSubcategoria(f, "comida", "cafe");
    expect(ver(f)).toEqual(["Café"]);
    expect(alternarSubcategoria(f, "comida", "cafe").categorias).toEqual({ comida: [] });
  });
  it("combinados, todos a la vez; quitar uno deja los demás", () => {
    const f: Filtros = { ...SIN_FILTROS, periodo: { tipo: "mes", mes: "2026-08" }, cuentas: ["visa"], monto: { tipo: "cerca", a: "100", b: "" } };
    expect(ver(f)).toEqual(["Mercado"]);
    expect(activos(f, ".")).toEqual(["periodo", "cuenta", "monto"]);
    expect(ver(quitar(f, "periodo"))).toEqual(["Cena con amigos", "Mercado"]);
    expect(activos(quitar(f, "monto"), ".")).toEqual(["periodo", "cuenta"]);
  });
  it("solo se ofrece lo que tiene algún gasto", () => {
    expect(opciones.categorias.map((c) => [c.id, c.subcategorias.map((s) => s.id)])).toEqual([["comida", ["rest", "cafe"]], ["viajes", []]]);
    expect(opciones.etiquetas.map((e) => e.id)).toEqual(["viaje"]);
    expect(mesesConGastos(TODOS, HOY)).toEqual(["2027-01", "2026-08"]);
  });
});

describe("el monto", () => {
  it("se lee como se escribe", () => {
    expect(["1,000", "12,5", "1,234.50", "1.000,50"].map((x) => numero(x, "."))).toEqual([1000, 12.5, 1234.5, null]);
    expect(["1.000", "12.5", "1.234,50"].map((x) => numero(x, ","))).toEqual([1000, 12.5, 1234.5]);
    expect(["", ".", "abc", "1.2.3"].map((x) => numero(x, "."))).toEqual([null, null, null, null]);
  });
  it("«Cerca de» es un 10 %; «entre» se ordena; vacío no filtra", () => {
    expect(topeDe({ tipo: "cerca", a: "100", b: "" }, ".")).toEqual({ min: 90, max: 110 });
    expect(topeDe({ tipo: "entre", a: "50", b: "10" }, ".")).toEqual({ min: 10, max: 50 });
    expect(topeDe({ tipo: "entre", a: "", b: "10" }, ".")).toEqual({ min: null, max: 10 });
    expect(topeDe({ tipo: "mayor", a: "", b: "" }, ".")).toBeNull();
    expect(ver({ monto: { tipo: "mayor", a: "100", b: "" } })).toEqual(["Mercado"]);
    expect(ver({ monto: { tipo: "menor", a: "100", b: "" } })).toEqual(["Café"]);
  });
  it("100 soles no son 100 dólares", () => {
    expect(ver({ monto: { tipo: "cerca", a: "100", b: "" } })).not.toContain("Hotel Cusco");
    expect(ver({ divisa: "USD", monto: { tipo: "cerca", a: "100", b: "" } })).toEqual(["Hotel Cusco"]);
  });
});

describe("el texto", () => {
  it("busca por nombre, categoría, cuenta e importe, sin tildes", () => {
    expect(ver({}, "cafe")).toEqual(["Café"]);
    expect(ver({}, "hospedaje")).toEqual(["Hotel Cusco"]);
    expect(ver({}, "efectivo")).toEqual(["Café"]);
    expect(ver({}, "12.50")).toEqual(["Café"]);
    expect(ver({}, "nada de nada")).toEqual([]);
  });
  it("con varias palabras, todas, en cualquier campo y orden", () => {
    expect(ver({}, "visa cena")).toEqual(["Cena con amigos"]);
    expect(ver({}, "S/ 100")).toContain("Cena con amigos");
    expect(ver({ periodo: { tipo: "hoy" } }, "cena")).toEqual([]);
  });
});

describe("las sugerencias", () => {
  const para = (importe: number, divisa = "PEN", enPreferida: number | null = importe) => sugerencias(TODOS, { importe, divisa, enPreferida }, HOY).map((x) => x.nota);
  it("los del último mes que alcanzan, hasta tres", () => {
    expect(para(30)).toEqual(["Cena con amigos"]);
    expect(para(12.5)).toEqual(["Café", "Cena con amigos"]);
    expect(para(101)).toEqual([]);
    expect(sugerencias(Array.from({ length: 5 }, () => CENA), { importe: 1, divisa: "PEN", enPreferida: 1 }, HOY)).toHaveLength(3);
  });
  it("en otra moneda se comparan los dos en la tuya; sin saberla, ninguna", () => {
    expect(para(25, "USD", 93)).toEqual(["Cena con amigos"]);
    expect(para(25, "USD", null)).toEqual([]);
    expect(sugerencias(TODOS, null, HOY)).toEqual([]);
  });
});

it("por meses, el número es el de todo el mes aunque se vea una parte", () => {
  expect(porMeses(TODOS, 3).map((m) => [m.mes, m.total, m.dias.map((d) => d.gastos.length)])).toEqual([["2027-01", 2, [1, 1]], ["2026-08", 2, [1]]]);
});

describe("cómo queda tu parte", () => {
  it("resta lo que llega y avisa de lo que sobra", () => {
    expect(previaDe(70, 0, 30)).toMatchObject({ antes: 70, despues: 40, deMas: 0, despuesAprox: false });
    expect(previaDe(20, 0, 30)).toMatchObject({ despues: -10, deMas: 10 });
    expect(previaDe(0.3, 0, 0.3)).toMatchObject({ despues: 0, deMas: 0 });
  });
  it("marca «≈» el número que sale de un cambio aproximado", () => {
    expect(previaDe(100, 0, 50, 50)).toMatchObject({ antesAprox: false, despuesAprox: true });
  });
});
