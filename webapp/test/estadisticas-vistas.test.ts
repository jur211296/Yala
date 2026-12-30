/** Lo que deciden Tendencias y Distribución antes de dibujar (`estadisticas/calculos.ts`), y las hojas de estilo del área. */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { calendarioDeGasto, colocar, escalaEntre, recorrido } from "../src/client/app/estadisticas/calculos";
import type { Reparto, Trozo } from "../src/client/app/estadisticas/tipos";

describe("la rejilla de «Tu saldo»", () => {
  it("cubre todos los valores, con pocas líneas", () => {
    for (const [a, b] of [[0, 500], [11_200, 16_300], [-800, 1200], [-50, -10], [100, 100], [0, 0]] as const) {
      const e = escalaEntre(a, b);
      expect(e[0]!, `${a}`).toBeLessThanOrEqual(a);
      expect(e.at(-1)!, `${b}`).toBeGreaterThanOrEqual(b);
      expect(e.length).toBeLessThanOrEqual(7);
      expect(e.length).toBeGreaterThan(1);
    }
  });
  it("parte de cero salvo que todo quede arriba o haya negativos", () => {
    expect(escalaEntre(100, 1000)[0]).toBe(0);
    expect(escalaEntre(11_200, 16_300)[0]).toBe(10_000);
  });
});

describe("«Día a día»", () => {
  const dias = (gastos: number[]) => gastos.map((g, i) => ({ desde: `2027-01-${String(i + 1).padStart(2, "0")}`, gastos: g }));
  it("empieza en su día de la semana: el 1 de enero de 2027 es viernes", () => {
    expect(calendarioDeGasto(dias([1]), { hoy: "2027-01-01", primerDia: 2 }, false).huecos).toBe(4);
    expect(calendarioDeGasto(dias([1]), { hoy: "2027-01-01", primerDia: 1 }, false).huecos).toBe(5);
  });
  it("el mes en curso enseña los días que faltan, apagados", () => {
    const { celdas } = calendarioDeGasto(dias([10, 0, 5]), { hoy: "2027-01-03", primerDia: 2 }, true);
    expect(celdas).toHaveLength(31);
    expect(celdas.filter((c) => c.futuro)).toHaveLength(28);
  });
  it("un alquiler no apaga a los demás días", () => {
    expect(calendarioDeGasto(dias([0, 10, 20, 30, 1500]), { hoy: "2027-01-05", primerDia: 2 }, false).celdas.map((c) => c.nivel)).toEqual([0, 1, 2, 3, 4]);
  });
  it("sin tramos, nada", () => expect(calendarioDeGasto([], { hoy: "2027-01-05", primerDia: 2 }, true)).toEqual({ huecos: 0, celdas: [] }));
});

describe("«A dónde va tu dinero»", () => {
  const trozo = (id: string, importe: number) => ({ id, nombre: id, categoria_id: id, importe }) as Trozo;
  const lado = (l: Trozo[]) => ({ categorias: l, subcategorias: l }) as unknown as Reparto;
  const de = (gastos: Trozo[], ingresos: Trozo[], soloGastos = false) => recorrido({ distribucion: lado(gastos) as never, distribucion_ingreso: lado(ingresos) }, { soloGastos, subcategorias: false });
  const suma = (l: { importe: number }[]) => l.reduce((s, x) => s + x.importe, 0);

  it("lo que no se gastó es lo que te queda", () => {
    const r = de([trozo("casa", 60)], [trozo("sueldo", 100)]);
    expect(r.destino.map((x) => [x.tipo, x.importe])).toEqual([["trozo", 60], ["queda", 40]]);
    expect(suma(r.origen)).toBe(suma(r.destino));
  });
  it("si salió más de lo que entró, lo que falta viene de otros fondos", () => {
    const r = de([trozo("casa", 150)], [trozo("sueldo", 100)]);
    expect(r.origen.map((x) => [x.tipo, x.importe])).toEqual([["trozo", 100], ["fondos", 50]]);
    expect(r.total).toBe(150);
  });
  it("«Solo gastos» no dibuja entradas ni lo que queda", () => {
    const r = de([trozo("casa", 60)], [trozo("sueldo", 100)], true);
    expect([r.origen, r.destino.map((x) => x.tipo), r.total]).toEqual([[], ["trozo"], 60]);
  });
  it("con muchas categorías junta las chicas y no pierde un céntimo; lo devuelto de más no se dibuja", () => {
    const muchas = Array.from({ length: 20 }, (_, i) => trozo(`c${i}`, i + 1));
    const r = de([...muchas, trozo("devuelto", -30)], []);
    // Quince con su nombre, como la app, y «Otros».
    expect(r.destino).toHaveLength(16);
    expect(r.destino.at(-1)!.tipo).toBe("otros");
    expect(suma(r.destino)).toBe(210);
  });
  it("cada nombre tiene su renglón y nada se sale del dibujo", () => {
    const c = colocar(de(Array.from({ length: 10 }, (_, i) => trozo(`c${i}`, i === 0 ? 5000 : 1)), [trozo("sueldo", 6000), trozo("venta", 1)]));
    for (const l of [c.origen, c.destino]) {
      const medios = l.map((x) => x.y + x.alto / 2);
      medios.slice(1).forEach((m, i) => expect(m - medios[i]!).toBeGreaterThanOrEqual(24));
      expect(l[0]!.y).toBeGreaterThanOrEqual(0);
      expect(l.at(-1)!.y + l.at(-1)!.alto).toBeLessThanOrEqual(c.alto);
    }
    expect(c.centro.y).toBeGreaterThanOrEqual(44);
  });
});

describe("las hojas de estilo de Estadísticas", () => {
  it.each(["estadisticas/estadisticas.css", "estadisticas/tendencias.css", "estadisticas/sankey.css", "estadisticas/linea-contra.css", "salud-financiera.css"])("%s: seis tamaños de letra, sin degradados ni colores sueltos", (hoja) => {
    const css = readFileSync(new URL(`../src/client/app/${hoja}`, import.meta.url), "utf8").replace(/\/\*[\s\S]*?\*\//g, "");
    const tamanos = [...css.matchAll(/font(?:-size)?:[^;{}]*?(\d+(?:\.\d+)?)px/g)].map((m) => Number(m[1]));
    expect(tamanos.filter((n) => ![13, 15, 17, 22, 28, 44].includes(n))).toEqual([]);
    expect(css).not.toMatch(/gradient\(|#[0-9a-f]{3,8}\b|rgba?\(/i);
  });
});
