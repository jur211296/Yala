/**
 * Dividir una boleta como en el iPhone (paridad, YAL-854): la propina en %, el reparto por línea, los nombres mal escritos,
 * el detalle de cada quien y la imagen. Cada prueba lleva el ejemplo de cierre de su diferencia.
 */
import { describe, expect, it } from "vitest";
import { completarDivision, desgloseDeBoleta, faltaEnDivision, lineasDeBoleta, repartoDeBoleta, totalDeBoleta, type LineaDeBoleta } from "../../src/worker/groupsWrite";
import { personasDeLinea, type PersonaDeBoleta } from "../../src/worker/nombresDeBoleta";
import { contenidoDeBoleta, renglonesDeBoleta, sinCantidad, textoDeBoleta } from "../../src/client/app/boleta/contenido";
import { alDia, GENTE_MAX, NOMBRE_MAX, porcentajeEscrito } from "../../src/client/app/boleta/lineas";
import { TEXTOS_BOLETA } from "../../src/client/i18n/areas/grupos";

const tb = TEXTOS_BOLETA.es;
const item = (descripcion: string, importe: number, personas: string[] = [], mas: Partial<LineaDeBoleta> = {}): LineaDeBoleta & { texto: string } => ({
  descripcion,
  importe,
  tipo: "item",
  personas,
  reparto: "fuera",
  texto: importe.toFixed(2),
  ...mas,
});
const propina = (porcentaje: number) => item("Propina", 0, [], { tipo: "tip", porcentaje, reparto: "proporcional" });
const GENTE: PersonaDeBoleta[] = [
  { clave: "yo", nombre: "Yo", esTu: true },
  { clave: "caro", nombre: "Carolina", esTu: false },
  { clave: "luis", nombre: "Luis", esTu: false },
];
const de = (r: { persona: string; centimos: number }[] | null) => Object.fromEntries((r ?? []).map((x) => [x.persona, x.centimos]));

describe("NUEVO-53: la propina en %", () => {
  it("100 y 10 % dan 110; al quitar un plato de 40, la propina pasa a 6 y el total a 66", () => {
    const antes = alDia([item("Pizza", 60, ["yo", "caro"]), item("Lomo", 40, ["luis"]), propina(10)]);
    expect(totalDeBoleta(antes)).toBe(11_000);
    expect(de(repartoDeBoleta(antes, ["yo", "caro", "luis"]))).toEqual({ yo: 3300, caro: 3300, luis: 4400 });
    const despues = alDia(antes.filter((l) => l.descripcion !== "Lomo"));
    expect(despues[1]).toMatchObject({ importe: 6, texto: "6.00", porcentaje: 10 });
    expect(totalDeBoleta(despues)).toBe(6600);
  });

  it("el % se edita con decimales y no admite más de 100", () => {
    expect([porcentajeEscrito("12,5"), porcentajeEscrito("10"), porcentajeEscrito("101"), porcentajeEscrito(""), porcentajeEscrito("0")]).toEqual([12.5, 10, null, null, null]);
    expect(alDia([item("Pizza", 80), propina(12.5)])[1]!.importe).toBe(10);
  });

  it("una propina en monto fijo no se mueve con el consumo", () => {
    expect(alDia([item("Pizza", 80), item("Propina", 7, [], { tipo: "tip", reparto: "igual" })])[1]).toMatchObject({ importe: 7, texto: "7.00" });
  });
});

describe("NUEVO-54: cada línea se parte como se quiera", () => {
  it("una pizza de 60 en 3 porciones y 1 son 45 y 15", () => {
    const l = item("Pizza", 60, ["yo", "caro"], { division: { modo: "porciones", valores: { yo: 3, caro: 1 } } });
    expect(faltaEnDivision(l)).toBe(0);
    expect(de(repartoDeBoleta([l], ["yo", "caro"]))).toEqual({ yo: 4500, caro: 1500 });
  });

  it("por % y por monto dice lo que falta o sobra, y lo reparte entre los vacíos", () => {
    const pct = item("Pizza", 60, ["yo", "caro", "luis"], { division: { modo: "porcentaje", valores: { yo: 7000 } } });
    expect(faltaEnDivision(pct)).toBe(3000);
    const lleno = completarDivision(pct);
    expect(faltaEnDivision(lleno)).toBe(0);
    expect(de(repartoDeBoleta([lleno], ["yo", "caro", "luis"]))).toEqual({ yo: 4200, caro: 900, luis: 900 });
    const monto = item("Pizza", 60, ["yo", "caro"], { division: { modo: "monto", valores: { yo: 5000, caro: 2000 } } });
    expect(faltaEnDivision(monto)).toBe(-1000);
  });

  it("no pierde ni inventa un céntimo con porciones que no salen exactas", () => {
    const l = item("Jarra", 10, ["yo", "caro", "luis"], { division: { modo: "porciones", valores: { yo: 1, caro: 1, luis: 1 } } });
    const partes = Object.values(de(repartoDeBoleta([l], ["yo", "caro", "luis"])));
    expect(partes.reduce((a, b) => a + b, 0)).toBe(1000);
    expect(Math.max(...partes) - Math.min(...partes)).toBe(1);
  });
});

describe("NUEVO-55: el detalle de cada quien y la imagen", () => {
  const lineas = alDia([
    item("2 Pizza", 60, ["yo", "caro"], { division: { modo: "porciones", valores: { yo: 3, caro: 1 } } }),
    item("Lomo", 40, ["luis"]),
    propina(10),
  ]);
  const claves = ["yo", "caro", "luis"];
  const partida = { lineas, claves, entre: "todos" as const, dinero: (c: number) => `S/ ${(c / 100).toFixed(2)}`, nombreDeTipo: () => "", idioma: "es", tb };
  const reparto = de(repartoDeBoleta(lineas, claves));

  it("los renglones dicen qué le toca y suman su parte", () => {
    const r = renglonesDeBoleta(partida);
    expect(r.get("yo")!.map((x) => x.texto)).toEqual(["Pizza · 3/4 de S/ 60.00", "Propina · en proporción a lo consumido"]);
    expect(r.get("luis")!.map((x) => x.texto)).toEqual(["Lomo · entero", "Propina · en proporción a lo consumido"]);
    for (const [p, xs] of desgloseDeBoleta(lineas, claves, "todos").porPersona) expect(xs.reduce((s, x) => s + x.centimos, 0)).toBe(reparto[p]);
  });

  it("la imagen y el texto hablan en tercera persona, con quien pagó primero", () => {
    const c = contenidoDeBoleta(partida, {
      personas: [
        { clave: "yo", nombre: "Ana", tono: 0 },
        { clave: "caro", nombre: "Carolina", tono: 1 },
        { clave: "luis", nombre: "Luis", tono: 2 },
      ],
      parteDe: (p) => reparto[p] ?? 0,
      pagadoPor: "luis",
      titulo: "La Lucha",
      fecha: "30 de diciembre de 2026",
    })!;
    expect(c).toMatchObject({ titular: "A Luis le deben", titularImporte: "S/ 66.00", pie: "Pagó Luis · total S/ 110.00" });
    expect(c.personas.map((p) => [p.nombre, p.pago, p.importe])).toEqual([
      ["Luis", true, "S/ 44.00"],
      ["Ana", false, "S/ 49.50"],
      ["Carolina", false, "S/ 16.50"],
    ]);
    const texto = textoDeBoleta(c, true, tb);
    expect(texto).toContain("Ana: S/ 49.50\n  - Pizza · 3/4 de S/ 60.00: S/ 45.00");
    expect(texto).not.toMatch(/\b(Yo|Me deben|Te deben|Tú)\b/);
    expect(textoDeBoleta(c, false, tb)).not.toContain("Pizza");
  });

  it("quita la cantidad del nombre, no la medida", () => {
    expect(["12 Pollo", "Pollo x2", "Gaseosa 500 ml", "1 L Chicha", "3 Quesos"].map(sinCantidad)).toEqual(["Pollo", "Pollo", "Gaseosa 500 ml", "1 L Chicha", "Quesos"]);
  });
});

describe("NUEVO-56: nombres de cariño y mal escritos", () => {
  it.each([
    ["Caro", "caro"],
    ["Karolina", "caro"],
    ["lucho", "luis"],
    ["Luiz", "luis"],
    ["@me", "yo"],
  ])("«%s» se reconoce", (dicho, clave) => {
    expect(personasDeLinea([dicho], GENTE)).toMatchObject({ claves: [clave] });
  });

  it("con dos a quienes les cabe, no elige", () => {
    const dos: PersonaDeBoleta[] = [...GENTE, { clave: "d1", nombre: "Daniel", esTu: false }, { clave: "d2", nombre: "Daniela", esTu: false }];
    expect(personasDeLinea(["Dani"], dos)).toMatchObject({ claves: [], sinCasar: ["Dani"] });
  });

  it("la línea leída de la boleta queda para Carolina", () => {
    const { lineas, sinCasar } = lineasDeBoleta([{ descripcion: "Pizza", importe: 60, tipo: "item", personas: ["Caro", "@me"], reparto: null }], GENTE, true);
    expect([...lineas[0]!.personas].sort()).toEqual(["caro", "yo"]);
    expect(sinCasar).toEqual([]);
  });
});

it("NUEVO-59: los topes son los de la app", () => {
  expect([GENTE_MAX, NOMBRE_MAX]).toEqual([20, 24]);
});
