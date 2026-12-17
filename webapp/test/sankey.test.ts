/**
 * El «Flujo de dinero» de Distribución (lote 22 de la auditoría del 16-dic-2026).
 *
 * Los primeros bloques son los casos de `SankeyFlowCalculatorTests`, `SankeySubcategoriasTests` y
 * `SankeyColumnLayoutLogicTests` de la app, con sus números. Después, lo que la web añade: lo que entra a cada nodo es lo que
 * sale, el dibujo no se sale de su caja, y la lectura contra la nube falsa (filtros, lo planificado que falta, «solo gastos»).
 */
import { beforeAll, describe, expect, it } from "vitest";
import { abre, calcularFlujo, columnas, desplegar, dibujar, GRIS_OTROS, haySubcategorias, muestraBoton, trazo, type Calculo, type Columna, type Entrada, type Etiqueta, type Flujo, type Nodo, type Planificado } from "../src/worker/lecturas/sankey";
import { world, type World } from "./fakes";

// ─── Las piezas de los tests de Swift ──────────────────────────────────────────────────────────────────────────

const et = (id: string, color: string | null = null): Etiqueta => ({ id, nombre: id, color });
const gasto = (importe: number, cat: Etiqueta | null, sub: Etiqueta | null = null): Entrada => ({ ingreso: false, importe, aprox: 0, categoria: cat, subcategoria: sub });
const ingreso = (importe: number, cat: Etiqueta | null, sub: Etiqueta | null = null): Entrada => ({ ingreso: true, importe, aprox: 0, categoria: cat, subcategoria: sub });
const rec = (importe: number, categoria_id: string | null = null): Planificado => ({ importe, tipo: "recurrente", categoria_id });
const sus = (importe: number, categoria_id: string | null = null): Planificado => ({ importe, tipo: "suscripcion", categoria_id });

const en = (r: Pick<Calculo, "nodos">, c: Columna) => r.nodos.filter((n) => n.columna === c);
const nodo = (r: Pick<Calculo, "nodos">, id: string) => r.nodos.find((n) => n.id === id);
const enlace = (r: Pick<Calculo, "enlaces">, de: string, a: string) => r.enlaces.find((e) => e.de === de && e.a === a)?.importe;
const entra = (r: Pick<Calculo, "enlaces">, id: string) => r.enlaces.filter((e) => e.a === id).reduce((s, e) => s + e.importe, 0);
const sale = (r: Pick<Calculo, "enlaces">, id: string) => r.enlaces.filter((e) => e.de === id).reduce((s, e) => s + e.importe, 0);

const salario = et("Salario");
const comida = et("Comida", "#F59E0B");
const casa = et("Casa", "#3B82F6");

describe("el cálculo (`SankeyFlowCalculatorTests`)", () => {
  it("sin movimientos, vacío", () => expect(calcularFlujo([])).toMatchObject({ nodos: [], enlaces: [], ingresos: 0, gastos: 0 }));

  it("solo ingresos: todo va a la «Diferencia»", () => {
    const r = calcularFlujo([ingreso(1000, salario, et("Base")), ingreso(500, salario, et("Bono"))]);
    expect(en(r, 0)).toHaveLength(2);
    expect(en(r, 1).map((n) => [n.id, n.importe])).toEqual([["pool_available", 1500]]);
    expect(r.enlaces).toHaveLength(2);
  });

  it("solo gasto: «Otros fondos» lo cubre", () => {
    const r = calcularFlujo([gasto(-100, comida, et("Mercado"))]);
    expect(nodo(r, "inc_deficit")?.importe).toBe(100);
    expect(nodo(r, "pool_expenses")?.importe).toBe(100);
    expect(en(r, 2)).toHaveLength(1);
    expect(en(r, 3)).toHaveLength(1);
    expect(r.enlaces).toHaveLength(3);
  });

  it("un ingreso con subcategoría lleva su nombre; sin ella, el de su categoría", () => {
    expect(en(calcularFlujo([ingreso(100, salario, et("Base"))]), 0).map((n) => n.nombre)).toEqual(["Base"]);
    const huerfano = en(calcularFlujo([ingreso(100, et("Freelance"))]), 0);
    expect(huerfano.map((n) => [n.id, n.nombre])).toEqual([["inc_orphan_Freelance", "Freelance"]]);
  });

  it("mezcla: subcategoría y categoría sin subcategoría, de mayor a menor", () => {
    const r = calcularFlujo([ingreso(800, salario, et("Base")), ingreso(300, et("Freelance"))]);
    expect(en(r, 0).map((n) => n.nombre)).toEqual(["Base", "Freelance"]);
  });

  it.each<[string, number, number, [string, number][]]>([
    ["ingreso igual al gasto: solo «Gastos»", 500, -500, [["pool_expenses", 500]]],
    ["sobra: «Gastos» y «Diferencia»", 1000, -300, [["pool_expenses", 300], ["pool_available", 700]]],
    ["falta: el flujo es el gasto", 500, -800, [["pool_expenses", 800]]],
  ])("%s", (_, inc, gas, pool) => {
    const r = calcularFlujo([ingreso(inc, salario), gasto(gas, comida)]);
    expect(en(r, 1).map((n) => [n.id, n.importe])).toEqual(pool);
  });

  it("falta: «Otros fondos» es la diferencia", () => {
    expect(nodo(calcularFlujo([ingreso(500, salario), gasto(-800, comida)]), "inc_deficit")?.importe).toBe(300);
  });

  it("un gasto sin categoría va a «Sin categoría», del lado del gasto", () => {
    const r = calcularFlujo([gasto(-100, null)]);
    expect(en(r, 2).map((n) => [n.id, n.tipo, n.importe])).toEqual([["exp_uncategorized", "sin_categoria", 100]]);
    expect(abre(en(r, 2)[0]!)).toBeNull();
  });

  it("un ingreso sin categoría va a «Sin categoría», del lado del ingreso", () => {
    expect(en(calcularFlujo([ingreso(100, null)]), 0).map((n) => n.id)).toEqual(["inc_uncategorized"]);
  });

  it("de más de las que caben, «Otros» al final con el resto", () => {
    const cats = Array.from({ length: 14 }, (_, i) => et(`Cat${i}`));
    const r = calcularFlujo(cats.map((c, i) => gasto(-(100 - i), c)), [], { porColumna: 12 });
    const col = en(r, 2);
    expect(col).toHaveLength(13);
    expect(col.at(-1)).toMatchObject({ otros: true, importe: 175, color: GRIS_OTROS });
    expect(abre(col.at(-1)!)).toBeNull();
  });

  it("si caben todas, sin «Otros»", () => {
    const r = calcularFlujo(Array.from({ length: 5 }, (_, i) => gasto(-100, et(`Cat${i}`))), [], { porColumna: 12 });
    expect(en(r, 2)).toHaveLength(5);
    expect(en(r, 2).some((n) => n.otros)).toBe(false);
  });

  it("15 por columna, lo que pide Estadísticas", () => {
    const r = calcularFlujo(Array.from({ length: 20 }, (_, i) => gasto(-(100 - i), et(`C${i}`))));
    expect(en(r, 2)).toHaveLength(16);
    expect(en(r, 2).at(-1)!.importe).toBe(85 + 84 + 83 + 82 + 81);
  });

  it("de mayor a menor", () => {
    const r = calcularFlujo([gasto(-10, et("A")), gasto(-300, et("B")), gasto(-50, et("C"))]);
    expect(en(r, 2).map((n) => n.nombre)).toEqual(["B", "C", "A"]);
  });

  it("los colores: el de la categoría; la subcategoría sin color, el de su madre", () => {
    const r = calcularFlujo([gasto(-100, comida, et("Mercado")), gasto(-50, comida, et("Pan", "#10B981"))]);
    expect(nodo(r, "c2_Comida")?.color).toBe("#F59E0B");
    expect(nodo(r, "c3_Mercado")?.color).toBe("#F59E0B");
    expect(nodo(r, "c3_Pan")?.color).toBe("#10B981");
  });

  it("categoría → subcategoría con el importe de la subcategoría, y la subcategoría sabe su madre", () => {
    const r = calcularFlujo([gasto(-75, comida, et("Mercado")), gasto(-25, comida)]);
    expect(enlace(r, "c2_Comida", "c3_Mercado")).toBe(75);
    expect(nodo(r, "c3_Mercado")).toMatchObject({ categoria_id: "Comida", subcategoria_id: "Mercado" });
    expect(abre(nodo(r, "c3_Mercado")!)).toBe("Comida");
    expect(abre(nodo(r, "c2_Comida")!)).toBe("Comida");
  });

  it("ingreso → «Gastos» y → «Diferencia»", () => {
    const r = calcularFlujo([ingreso(1000, salario, et("Base")), gasto(-400, comida)]);
    expect(enlace(r, "c0_Base", "pool_expenses")).toBe(400);
    expect(enlace(r, "c0_Base", "pool_available")).toBe(600);
  });

  it("en cascada: cada ingreso llena el destino en curso", () => {
    const r = calcularFlujo([ingreso(1000, salario, et("Base")), ingreso(600, salario, et("Bonus")), gasto(-700, comida)]);
    const col01 = r.enlaces.filter((e) => nodo(r, e.de)?.columna === 0);
    expect(col01).toEqual([
      { de: "c0_Base", a: "pool_expenses", importe: 700 },
      { de: "c0_Base", a: "pool_available", importe: 300 },
      { de: "c0_Bonus", a: "pool_available", importe: 600 },
    ]);
  });

  it("con déficit, «Otros fondos» llena lo que falta de «Gastos»", () => {
    const r = calcularFlujo([ingreso(100, salario, et("Salary")), gasto(-400, comida)]);
    expect(enlace(r, "c0_Salary", "pool_expenses")).toBe(100);
    expect(enlace(r, "inc_deficit", "pool_expenses")).toBe(300);
  });

  it("lo que sale de «Gastos» es «Gastos»", () => {
    const r = calcularFlujo([ingreso(1000, salario), gasto(-100, comida), gasto(-200, casa), gasto(-30, null)]);
    expect(sale(r, "pool_expenses")).toBe(nodo(r, "pool_expenses")!.importe);
  });

  it("qué se puede tocar", () => {
    const r = calcularFlujo([ingreso(1000, salario, et("Base")), gasto(-100, comida, et("Mercado"))]);
    expect(r.nodos.filter((n) => abre(n) !== null).map((n) => n.id)).toEqual(["c2_Comida", "c3_Mercado"]);
  });

  it("«Otros fondos» es gris, va con los ingresos y no es «Otros»", () => {
    const d = nodo(calcularFlujo([gasto(-100, comida)]), "inc_deficit")!;
    expect(d).toMatchObject({ color: "#9CA3AF", columna: 0, tipo: "otros_fondos", otros: false });
  });

  it("con déficit, las categorías no se encogen", () => {
    const r = calcularFlujo([ingreso(100, salario), gasto(-400, comida)]);
    expect(nodo(r, "c2_Comida")?.importe).toBe(400);
    expect(enlace(r, "pool_expenses", "c2_Comida")).toBe(400);
  });

  it("«solo gastos»: sin ingresos, sin «Otros fondos» y sin «Diferencia»", () => {
    const r = calcularFlujo([ingreso(1000, salario), gasto(-300, comida)], [], { soloGastos: true });
    expect(en(r, 0)).toEqual([]);
    expect(en(r, 1).map((n) => n.id)).toEqual(["pool_expenses"]);
  });

  it("devoluciones: suman su magnitud, como en la app", () => {
    expect(calcularFlujo([gasto(-100, comida), gasto(20, comida)]).gastos).toBe(120);
  });
});

describe("lo planificado (`SankeyFlowCalculatorTests`, pagos)", () => {
  const base = [ingreso(1000, salario), gasto(-300, comida)];
  it("200 recurrentes: la «Diferencia» baja a 500", () => {
    expect(nodo(calcularFlujo(base, [rec(200)]), "pool_available")?.importe).toBe(500);
  });
  it("1500: sin «Diferencia» y 800 de «Otros fondos»", () => {
    const r = calcularFlujo(base, [rec(1500)]);
    expect(nodo(r, "pool_available")).toBeUndefined();
    expect(nodo(r, "inc_deficit")?.importe).toBe(800);
  });
  it("700 justos: ni «Diferencia» ni «Otros fondos»", () => {
    const r = calcularFlujo(base, [rec(700)]);
    expect(nodo(r, "pool_available")).toBeUndefined();
    expect(nodo(r, "inc_deficit")).toBeUndefined();
  });
  it("sin ingresos: «Otros fondos» cubre gasto y planificado", () => {
    const r = calcularFlujo([gasto(-100, comida)], [rec(50)]);
    expect(nodo(r, "inc_deficit")?.importe).toBe(150);
    expect(enlace(r, "inc_deficit", "pool_expenses")).toBe(100);
    expect(enlace(r, "inc_deficit", "pool_planned_recurring")).toBe(50);
    expect(r.enlaces.some((e) => e.a === "pool_available")).toBe(false);
  });
  it("por tipo: recurrentes y suscripciones en dos nodos", () => {
    const r = calcularFlujo(base, [rec(100), sus(50)]);
    expect(en(r, 1).map((n) => [n.id, n.tipo, n.importe])).toEqual([
      ["pool_expenses", "gastos", 300],
      ["pool_planned_recurring", "recurrentes", 100],
      ["pool_planned_subscription", "suscripciones", 50],
      ["pool_available", "diferencia", 550],
    ]);
  });
  it("un solo tipo: un solo nodo", () => {
    const r = calcularFlujo(base, [sus(50)]);
    expect(en(r, 1).filter((n) => n.tipo === "recurrentes" || n.tipo === "suscripciones").map((n) => n.id)).toEqual(["pool_planned_subscription"]);
  });
  it("1000 / −900 con 150 + 50: 100 de «Otros fondos»", () => {
    expect(nodo(calcularFlujo([ingreso(1000, salario), gasto(-900, comida)], [rec(150), sus(50)]), "inc_deficit")?.importe).toBe(100);
  });
  it("llega a su categoría", () => {
    expect(enlace(calcularFlujo(base, [rec(100, "Comida")]), "pool_planned_recurring", "c2_Comida")).toBe(100);
  });
  it("una categoría sin gasto no crea nodo ni enlace colgante", () => {
    const r = calcularFlujo(base, [rec(100, "Casa")]);
    expect(nodo(r, "c2_Casa")).toBeUndefined();
    expect(r.enlaces.every((e) => nodo(r, e.de) && nodo(r, e.a))).toBe(true);
  });
  it("con déficit también llega a su categoría", () => {
    const r = calcularFlujo([gasto(-100, comida)], [rec(80, "Comida"), sus(40, "Comida")]);
    expect(enlace(r, "pool_planned_recurring", "c2_Comida")).toBe(80);
    expect(enlace(r, "pool_planned_subscription", "c2_Comida")).toBe(40);
  });
  it("sin ingresos: todo el flujo sale de «Otros fondos»", () => {
    const r = calcularFlujo([gasto(-200, comida)], [rec(100)]);
    expect(en(r, 0).map((n) => [n.id, n.importe])).toEqual([["inc_deficit", 300]]);
    const al1 = r.enlaces.filter((e) => nodo(r, e.a)?.columna === 1);
    expect(al1).toHaveLength(2);
    expect(al1.every((e) => e.de === "inc_deficit")).toBe(true);
  });
});

describe("lo que entra a cada nodo es lo que sale", () => {
  const casos: [string, Entrada[], Planificado[]][] = [
    ["sobra", [ingreso(1000, salario, et("Base")), ingreso(250, et("Extra")), gasto(-300, comida, et("Mercado")), gasto(-120, casa, et("Luz")), gasto(-40, null)], []],
    ["falta", [ingreso(100, salario), gasto(-300, comida, et("Mercado")), gasto(-120, casa)], []],
    ["con planificados", [ingreso(500, salario), ingreso(80, null), gasto(-300, comida, et("Mercado"))], [rec(90, "Comida"), sus(15, "Comida"), rec(30)]],
    ["con «Otros»", Array.from({ length: 30 }, (_, i) => gasto(-(i + 1), et(`C${i}`), et(`S${i}`))).concat([ingreso(200, salario)]), []],
  ];
  it.each(casos)("%s", (_, entradas, planificados) => {
    const r = calcularFlujo(entradas, planificados);
    const suma = (c: Columna) => en(r, c).reduce((s, n) => s + n.importe, 0);
    // Columnas 0 y 1: lo que entra al flujo es lo que hay en él.
    expect(suma(0)).toBeCloseTo(suma(1), 6);
    for (const n of en(r, 0)) expect(sale(r, n.id)).toBeCloseTo(n.importe, 6);
    for (const n of en(r, 1)) expect(entra(r, n.id)).toBeCloseTo(n.importe, 6);
    // «Gastos» reparte todo en las categorías; cada categoría recibe su gasto y no da más de lo que tiene.
    expect(sale(r, "pool_expenses")).toBeCloseTo(nodo(r, "pool_expenses")?.importe ?? 0, 6);
    for (const c of en(r, 2)) {
      expect(enlace(r, "pool_expenses", c.id)).toBeCloseTo(c.importe, 6);
      expect(sale(r, c.id)).toBeLessThanOrEqual(c.importe + 1e-6);
    }
    for (const s of en(r, 3).filter((n) => !n.otros)) expect(entra(r, s.id)).toBeCloseTo(s.importe, 6);
    // Ningún enlace apunta a un nodo que no existe.
    expect(r.enlaces.every((e) => nodo(r, e.de) && nodo(r, e.a))).toBe(true);
  });
});

// ─── «Ver subcategorías» (`SankeySubcategoriasTests`) ──────────────────────────────────────────────────────────

const N = (id: string, columna: Columna, importe: number, o: Partial<Nodo> = {}): Nodo => ({ id, columna, tipo: columna === 2 ? "categoria" : "subcategoria", nombre: id, importe, color: null, categoria_id: null, subcategoria_id: null, otros: false, ...o });
function conSubs(cats: [string, number][], subs: [string, string, number][], extra: Nodo[] = []): Calculo {
  return {
    nodos: [...cats.map(([id, imp]) => N(id, 2, imp)), ...subs.map(([id, , imp]) => N(id, 3, imp)), ...extra],
    enlaces: subs.map(([id, madre, imp]) => ({ de: madre, a: id, importe: imp })),
    ingresos: 0,
    gastos: 0,
    gastos_aproximado: false,
  };
}
const subsDe = (c: Pick<Calculo, "nodos">) => en(c, 3).map((n) => n.id);

describe("«Ver subcategorías» (`SankeySubcategoriasTests`)", () => {
  it("por su categoría madre y, dentro, por importe", () => {
    const c = conSubs([["cat_comida", 100], ["cat_casa", 60]], [["s_super", "cat_comida", 50], ["s_luz", "cat_casa", 45], ["s_resto", "cat_comida", 30], ["s_agua", "cat_casa", 15], ["s_cafe", "cat_comida", 20]]);
    expect(subsDe(desplegar(c))).toEqual(["s_super", "s_resto", "s_cafe", "s_luz", "s_agua"]);
  });

  it("más de 8: las 7 mayores y el resto en «Otros», con su madre", () => {
    const comidas = Array.from({ length: 6 }, (_, i) => [`comida${i}`, "cat_comida", 20 - i] as [string, string, number]);
    const casas = Array.from({ length: 6 }, (_, i) => [`casa${i}`, "cat_casa", 10 - i] as [string, string, number]);
    const d = desplegar(conSubs([["cat_comida", 105], ["cat_casa", 45]], [...comidas, ...casas]));
    expect(subsDe(d)).toEqual([...comidas.map((s) => s[0]), "casa0", "sub_otros"]);
    expect(nodo(d, "sub_otros")).toMatchObject({ importe: 35, otros: true, color: GRIS_OTROS });
    expect(d.enlaces.filter((e) => e.a === "sub_otros")).toEqual([{ de: "cat_casa", a: "sub_otros", importe: 35 }]);
  });

  it("«Otros» recibe un enlace por categoría que aporta, en el orden de la columna", () => {
    const comidas = Array.from({ length: 5 }, (_, i) => [`comida${i}`, "cat_comida", 30 - i] as [string, string, number]);
    const casas = Array.from({ length: 5 }, (_, i) => [`casa${i}`, "cat_casa", 28.5 - i] as [string, string, number]);
    const d = desplegar(conSubs([["cat_comida", 140], ["cat_casa", 132.5]], [...comidas, ...casas]));
    expect(d.enlaces.filter((e) => e.a === "sub_otros").map((e) => e.de)).toEqual(["cat_comida", "cat_casa"]);
  });

  it("el «Otros» del cálculo se absorbe sin duplicarse", () => {
    const c = conSubs([["cat_comida", 100]], [["s1", "cat_comida", 50], ["s2", "cat_comida", 30]], [N("sub_otros", 3, 12, { tipo: "otros", otros: true })]);
    const d = desplegar(c);
    expect(d.nodos.filter((n) => n.id === "sub_otros")).toHaveLength(1);
    expect(nodo(d, "sub_otros")?.importe).toBe(12);
    expect(subsDe(d)).toEqual(["s1", "s2", "sub_otros"]);
  });

  it("8 justas: sin «Otros»", () => {
    const d = desplegar(conSubs([["cat", 80]], Array.from({ length: 8 }, (_, i) => [`s${i}`, "cat", 10 - i] as [string, string, number])));
    expect(subsDe(d)).toHaveLength(8);
    expect(nodo(d, "sub_otros")).toBeUndefined();
  });

  it("sin subcategorías, igual", () => {
    const c = conSubs([["cat", 80]], []);
    expect(desplegar(c)).toBe(c);
    expect(haySubcategorias(c)).toBe(false);
  });

  it("el botón: solo si no caben las cuatro, sin nada elegido y con subcategorías", () => {
    expect(muestraBoton(false, false, true)).toBe(true);
    expect(muestraBoton(true, false, true)).toBe(false);
    expect(muestraBoton(false, true, true)).toBe(false);
    expect(muestraBoton(false, false, false)).toBe(false);
  });
});

// ─── Las columnas (`SankeyColumnLayoutLogicTests`) ─────────────────────────────────────────────────────────────

describe("qué columnas caben (`SankeyColumnLayoutLogicTests`)", () => {
  it.each([370, 343, 311])("a %i: tres columnas sin desplazar, categorías más anchas, etiqueta en dos líneas", (ancho) => {
    const c = columnas(ancho, false);
    expect(c.visibles).toEqual([0, 1, 2]);
    expect(c.total).toBeLessThanOrEqual(ancho + 0.5);
    expect(c.ancho[2]!).toBeGreaterThan(c.ancho[0]!);
    expect(c.apila).toBe(true);
  });

  it("a 370 con algo elegido: las cuatro, desplazando", () => {
    const c = columnas(370, true);
    expect(c.visibles).toEqual([0, 1, 2, 3]);
    expect(c.x[3]!).toBeLessThanOrEqual(380);
    expect(c.total).toBeGreaterThan(370);
  });

  it("a 700: las cuatro, iguales, en una línea", () => {
    const c = columnas(700, false);
    expect(c.visibles).toEqual([0, 1, 2, 3]);
    expect(new Set(Object.values(c.ancho)).size).toBe(1);
    expect(c.apila).toBe(false);
  });

  it("sin medir: 220", () => expect(columnas(0, false).ancho[0]).toBe(220));

  it("«solo gastos»: sin la columna de ingresos", () => {
    expect(columnas(370, false, false).visibles).toEqual([1, 2]);
    expect(columnas(1000, false, false).visibles).toEqual([1, 2, 3]);
  });

  it.each([311, 370, 520, 700, 1000])("a %i, en orden y sin solaparse", (ancho) => {
    for (const sel of [false, true]) {
      const c = columnas(ancho, sel);
      for (let i = 1; i < c.visibles.length; i++) {
        const a = c.visibles[i - 1]!;
        const b = c.visibles[i]!;
        expect(c.x[b]!).toBeGreaterThanOrEqual(c.x[a]! + c.ancho[a]! - 0.001);
      }
    }
  });
});

describe("el dibujo", () => {
  const r = calcularFlujo([ingreso(1000, salario, et("Base")), ingreso(1, et("Propina")), gasto(-600, comida, et("Mercado")), gasto(-3, casa)], [rec(50, "Comida")]);
  it.each([390, 1280])("a %i: cada nodo dentro de su caja y con un mínimo legible", (ancho) => {
    const cols = columnas(ancho, false);
    const d = dibujar(r, cols);
    expect(d.alto).toBeGreaterThanOrEqual(200);
    expect(d.alto).toBeLessThanOrEqual(480);
    for (const n of d.nodos) {
      expect(n.y).toBeGreaterThanOrEqual(0);
      expect(n.y + n.alto).toBeLessThanOrEqual(d.alto + 0.001);
      expect(n.alto).toBeGreaterThanOrEqual(cols.apila ? 28 : 20);
    }
    // Las bandas no se salen de sus nodos, salvo el medio píxel que la app le da como mínimo a una banda finísima.
    for (const b of d.bandas) {
      const a = d.nodos.find((n) => n.n.id === b.e.de)!;
      const z = d.nodos.find((n) => n.n.id === b.e.a)!;
      expect(b.y0 + b.alto0).toBeLessThanOrEqual(a.y + a.alto + 0.501);
      expect(b.y1 + b.alto1).toBeLessThanOrEqual(z.y + z.alto + 0.501);
      expect(trazo(b)).toMatch(/^M[\d.]+,[\d.]+ C.* L.* C.* Z$/);
    }
  });
  it("solo se dibuja lo de las columnas visibles", () => {
    const d = dibujar(r, columnas(390, false));
    expect(d.nodos.some((n) => n.n.columna === 3)).toBe(false);
    expect(d.bandas.some((b) => b.e.a.startsWith("c3_"))).toBe(false);
  });
});

// ─── La lectura, contra la nube falsa ──────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`).
function sembrar(w: World, quien: Parameters<World["supabase"]["seed"]>[1]) {
  const look = { icon_name: null, color_hex: null };
  const cuenta = (s: string, over: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
  w.supabase.seed("accounts", quien, [cuenta("BCP"), cuenta("Visa"), cuenta("Oculta", { exclude_from_statistics: true })]);
  const categoria = (s: string, is_income = false, over: object = {}) => ({ sync_id: id(s), name: s, is_income, is_visible: true, sort_order: 1, ...look, ...over });
  w.supabase.seed("categories", quien, [categoria("Comida", false, { color_hex: "#F59E0B" }), categoria("Transporte"), categoria("Ingresos", true)]);
  const subc = (s: string, c: string) => ({ sync_id: id(s), name: s, category_ref: id(c), nature_raw_value: null, is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, ...look });
  w.supabase.seed("subcategories", quien, [subc("Restaurantes", "Comida"), subc("Mercado", "Comida"), subc("Taxi", "Transporte"), subc("Sueldo", "Ingresos")]);
  w.supabase.seed("user_preferences", quien, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const mov = (nota: string, dia: string, amount: number, cta: string | null, c: string | null, s: string | null, over: object = {}) => ({
    sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: c && id(c), subcategory_ref: s && id(s), account_ref: cta && id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", quien, [
    mov("Sueldo", "2027-01-01", 5000, "BCP", "Ingresos", "Sueldo"),
    mov("Almuerzo", "2027-01-14", -60, "BCP", "Comida", "Restaurantes"),
    mov("Plaza Vea", "2027-01-12", -120, "Visa", "Comida", "Mercado"),
    mov("Devolución", "2027-01-06", 20, "BCP", "Comida", "Mercado"),
    mov("Gimnasio pagado", "2027-01-10", -100, "BCP", "Transporte", "Taxi", { scheduled_payment_ref: id("Gimnasio") }),
    mov("Sin categoría", "2027-01-02", -22, "BCP", null, null),
    mov("Ahorro", "2027-01-05", -300, "BCP", null, null, { balance_adjustment_type: "transfer" }),
    mov("No cuenta", "2027-01-05", -999, "Oculta", "Comida", null),
    mov("Diciembre", "2026-12-20", -500, "BCP", "Comida", "Restaurantes"),
  ]);
  const pago = (n: string, o: object) => ({
    sync_id: id(n), name: n, amount: "45", currency_code: "PEN", transaction_type: "expense", is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1, is_active: true, account_ref: id("BCP"),
    created_at: "2026-10-01T15:00:00Z", next_due_date: "2027-01-20T05:00:00Z", end_date: null, last_paid_date: null, payment_category: "recurring", subcategory_ref: null, day_of_month: 20, ...o,
  });
  w.supabase.seed("scheduled_payments", quien, [
    pago("Netflix", { payment_category: "subscription", subcategory_ref: id("Restaurantes") }),
    pago("Gimnasio", { amount: "100", subcategory_ref: id("Taxi"), next_due_date: "2027-02-10T05:00:00Z", day_of_month: 10, last_paid_date: "2027-01-10T15:00:00Z" }),
    pago("Seguro", { amount: "30", account_ref: id("Visa"), next_due_date: "2027-01-25T05:00:00Z", day_of_month: 25 }),
    pago("Pausado", { amount: "999", is_active: false }),
    pago("Cobro", { amount: "999", transaction_type: "income" }),
  ]);
}

describe("la lectura", () => {
  let w: World;
  const leer = async (q: Record<string, string> = {}) => {
    const r = await w.browser.request(`/api/estadisticas/flujo?${new URLSearchParams(q)}`);
    expect(r.status).toBe(200);
    return (await r.json()) as Flujo;
  };
  const columna = (f: Flujo, c: Columna) => f.nodos.filter((n) => n.columna === c).map((n) => [n.tipo === "categoria" || n.tipo === "subcategoria" || n.tipo === "ingreso" ? n.nombre : n.tipo, n.importe]);
  beforeAll(async () => {
    w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    sembrar(w, ana);
    await w.socialLogin(ana);
  });

  it("este mes: lo de la app, con lo planificado que falta", async () => {
    const f = await leer({ periodo: "mes" });
    expect(f).toMatchObject({ divisa: "PEN", ingresos: 5000, gastos: 322, gastos_aproximado: false, aviso_planificados: false, incompleto: false });
    expect(columna(f, 0)).toEqual([["Sueldo", 5000]]);
    // Netflix (45, suscripción) y Seguro (30, recurrente) faltan; el Gimnasio ya se pagó el 10.
    expect(columna(f, 1)).toEqual([["gastos", 322], ["recurrentes", 30], ["suscripciones", 45], ["diferencia", 4603]]);
    expect(columna(f, 2)).toEqual([["Comida", 200], ["Transporte", 100], ["sin_categoria", 22]]);
    expect(columna(f, 3)).toEqual([["Mercado", 140], ["Taxi", 100], ["Restaurantes", 60]]);
    expect(f.enlaces.find((e) => e.de === "pool_planned_subscription")).toMatchObject({ a: `c2_${id("Comida")}`, importe: 45 });
    // Seguro no tiene subcategoría: suma al flujo y no llega a ninguna categoría.
    expect(f.enlaces.some((e) => e.de === "pool_planned_recurring")).toBe(false);
    expect(f.nodos.find((n) => n.nombre === "Comida")).toMatchObject({ color: "#F59E0B", categoria_id: id("Comida") });
  });

  it("un período cerrado no lleva planificados", async () => {
    const f = await leer({ periodo: "pasado" });
    expect(f.nodos.map((n) => n.tipo)).not.toContain("recurrentes");
    expect(f.gastos).toBe(500);
  });

  it("el año: planificados hasta fin de este mes, con la nota", async () => {
    const f = await leer({ periodo: "anio" });
    expect(f.aviso_planificados).toBe(true);
    expect(f.nodos.filter((n) => n.columna === 1).map((n) => n.tipo)).toEqual(["gastos", "recurrentes", "suscripciones", "diferencia"]);
  });

  it("«Ver solo» una categoría no recorta el flujo; ocultarla, sí (también su pago)", async () => {
    expect((await leer({ periodo: "mes", categoria: id("Transporte") })).gastos).toBe(322);
    const sin = await leer({ periodo: "mes", no_categoria: id("Comida") });
    expect(sin.gastos).toBe(122);
    expect(sin.nodos.map((n) => n.tipo)).not.toContain("suscripciones");
  });

  it("una cuenta: sus movimientos y sus pagos", async () => {
    const f = await leer({ periodo: "mes", cuenta: id("Visa") });
    expect(f.gastos).toBe(120);
    expect(columna(f, 1)).toEqual([["gastos", 120], ["recurrentes", 30]]);
    expect(columna(f, 0)).toEqual([["otros_fondos", 150]]);
  });

  it("«solo gastos»: sin ingresos ni «Diferencia»", async () => {
    const f = await leer({ periodo: "mes", solo_gastos: "1" });
    expect(f.nodos.filter((n) => n.columna === 0)).toEqual([]);
    expect(f.nodos.map((n) => n.tipo)).not.toContain("diferencia");
  });

  it("un período sin datos: vacío, no un error", async () => {
    expect(await leer({ periodo: "2019-01-01_2019-01-31" })).toMatchObject({ nodos: [], enlaces: [], gastos: 0 });
  });

  it("un período que no existe: 400", async () => {
    expect((await w.browser.request("/api/estadisticas/flujo?periodo=ayer")).status).toBe(400);
  });

  it("sin sesión: 401", async () => {
    expect((await w.newBrowser().request("/api/estadisticas/flujo?periodo=mes")).status).toBe(401);
  });
});
