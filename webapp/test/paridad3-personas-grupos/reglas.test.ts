/** Lo que decide la pantalla de una persona (YAL-880): saldar todo, el gasto nuevo, sus estadísticas y qué pendiente va a su grupo. */
import { describe, expect, it } from "vitest";
import { barrasPorGrupo, colorDePersona, ELLA, gastosJuntos, gruposParaGasto, personaConNombre, planDeSaldarTodo, YO } from "../../src/client/app/reglasDePersona";
import { seApuntaEnSuGrupo } from "../../src/client/app/bandejaMotor";
import type { CorteDePersona, PersonaTarjeta } from "../../src/worker/groups";
import { TODOS } from "../../src/worker/lecturas/personas";

/** Ana y tú en un grupo. `deudas`: de quién, a quién, cuánto y en qué divisa. */
function corte(grupo: string, deudas: [string, string, number, string][] = [], over: Partial<CorteDePersona> = {}): CorteDePersona {
  return {
    grupo,
    nombre: grupo,
    esPersona: false,
    archivado: false,
    convertido: false,
    yo: "yo",
    suyos: ["ana"],
    miembros: [{ clave: "yo", nombre: "Tú" }, { clave: "ana", nombre: "Ana" }],
    deudas: deudas.map(([from, to, amount, currency]) => ({ from, to, amount, currency })),
    puedeEscribir: true,
    puedeCorregir: true,
    ...over,
  } as unknown as CorteDePersona;
}
const TRES = [corte("Casa", [["yo", "ana", 30, "PEN"]]), corte("Viaje", [["yo", "ana", 12.5, "USD"]]), corte("Cena", [["yo", "ana", 20, "PEN"]])];

describe("«Saldar todo» (GRU-49)", () => {
  it("le debes a Ana en tres grupos: tres pagos, uno por grupo y moneda", () => {
    const plan = planDeSaldarTodo(TRES, TODOS);
    expect(plan.map((p) => [p.corte.grupo, p.de, p.a, p.importe, p.divisa]).sort()).toEqual([
      ["Casa", "yo", "ana", 30, "PEN"],
      ["Cena", "yo", "ana", 20, "PEN"],
      ["Viaje", "yo", "ana", 12.5, "USD"],
    ]);
  });
  it("con un solo pago, o si uno no se puede apuntar, no se ofrece", () => {
    expect(planDeSaldarTodo(TRES, "Casa")).toEqual([]);
    expect(planDeSaldarTodo([TRES[0]!, corte("Viejo", [["yo", "ana", 5, "PEN"]], { puedeEscribir: false })], TODOS)).toEqual([]);
    expect(planDeSaldarTodo([TRES[0]!, corte("Sin ella", [["yo", "ana", 5, "PEN"]], { miembros: [{ clave: "yo", nombre: "Tú" }] as never })], TODOS)).toEqual([]);
  });
});

describe("un gasto nuevo con la persona (GRU-45)", () => {
  const propio = corte("SplitGroup-ana", [], { esPersona: true });
  it("nace en lo de ustedes dos; con un grupo elegido, en él", () => {
    expect(gruposParaGasto([...TRES, propio], TODOS).inicial).toBe(propio);
    expect(gruposParaGasto([...TRES, propio], "Viaje").inicial).toBe(TRES[1]);
    expect(gruposParaGasto(TRES, TODOS).inicial).toBe(TRES[0]);
  });
  it("sin ningún grupo donde escribir, no hay botón", () => {
    expect(gruposParaGasto([corte("Viejo", [], { puedeEscribir: false })], TODOS)).toEqual({ grupos: [], inicial: undefined });
  });
});

describe("Estadísticas de la persona (GRU-50)", () => {
  const gasto = (id: string, grupo: string, paga: string) =>
    ({ id, grupo, importe: 10, divisa: "PEN", fecha: "2026-12-10T12:00:00Z", pagadoPorClave: paga, categoria: null, saldoInicial: false, miParte: 5 });
  it("cada uno sale una vez aunque su clave cambie de grupo, y el filtro acota", () => {
    const cortes = [corte("A"), corte("B", [], { yo: "yo-b", suyos: ["ana-b"] } as never)];
    const gastos = [gasto("1", "A", "yo"), gasto("2", "B", "yo-b"), gasto("3", "B", "ana-b"), gasto("4", "B", "otro")];
    expect(gastosJuntos({ cortes, gastos } as never, TODOS).map((g) => g.pagadoPor)).toEqual([YO, YO, ELLA, "B|otro"]);
    expect(gastosJuntos({ cortes, gastos } as never, "A").map((g) => g.id)).toEqual(["A|1"]);
  });
  it("«Por grupo» compara en la moneda que más se repite, y pide dos grupos", () => {
    expect(barrasPorGrupo([TRES[0]!])).toEqual([]);
    const barras = barrasPorGrupo(TRES);
    expect(Object.fromEntries(barras.map((b) => [b.corte.grupo, Number(b.parte.toFixed(2))]))).toEqual({ Casa: 1, Cena: 0.67, Viaje: 0 });
  });
});

describe("añadir a una persona (GRU-46)", () => {
  it("la que ya tienes con ese nombre se encuentra; un grupo que se llame igual, no", () => {
    const p = (nombre: string, propio: string | null) => ({ id: nombre, nombre, propio }) as PersonaTarjeta;
    expect(personaConNombre(" lucia ", [p("Lucía", null)])).toBeUndefined();
    expect(personaConNombre(" lucia ", [p("Lucía", "SplitGroup-1")])?.nombre).toBe("Lucía");
  });
  it("su color no depende de las mayúsculas y es de los que admite la base", () => {
    expect(colorDePersona("ROSA")).toBe(colorDePersona("rosa"));
    expect(colorDePersona("Rosa")).toMatch(/^#[0-9A-F]{6}$/);
  });
});

describe("el pendiente de un pago que se comparte (GRU-54)", () => {
  const b = { estado: null, completar: null, origen: { tipo: "groupScheduledExpense" }, pago: { id: "p", nombre: "Alquiler", antes: null }, date: "2027-01-15T17:00:00Z", dia: "2027-01-15" } as const;
  it("se apunta en su grupo; sin su pago, sin fecha, ya resuelto o de otro origen, no", () => {
    expect(seApuntaEnSuGrupo(b)).toBe(true);
    for (const cambio of [{ pago: null }, { date: null }, { estado: "guardado" }, { origen: { tipo: "scheduled" } }, { completar: "cuenta" }]) expect(seApuntaEnSuGrupo({ ...b, ...cambio } as never)).toBe(false);
  });
});
