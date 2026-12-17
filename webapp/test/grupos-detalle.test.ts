/**
 * Grupos, lote 10 de la auditoría del 16-dic-2026: el reparto de cada gasto, buscar dentro del grupo, los gastos por día
 * y el tipo de cada pago. El tipo del reparto lleva los casos de `GroupSplitLabelLogicTests` con los mismos números, y
 * «Tu parte» los de `GroupExpenseAmountResolver`.
 */
import { describe, expect, it } from "vitest";
import { world, type World } from "./fakes";
import { tipoDeReparto, type GroupsReaderBinding, type WebGroupRows } from "../src/worker/groups";
import { buscarGastos, porDia, tuParteDe, type GrupoDetalle } from "../src/client/app/api";
import { TEXTOS } from "../src/client/i18n/areas/grupos";

const ME = "me";
const PIA = "pia";
const ANA = "ana";
const kind = (tipo: string | null, partes: [string, number][], yo: string | null = ME) => {
  const m = new Map<string, number>();
  for (const [k, v] of partes) m.set(k, (m.get(k) ?? 0) + v);
  return tipoDeReparto(tipo, m, yo);
};

describe("el tipo del reparto (GroupSplitLabelLogicTests)", () => {
  it("partes iguales, también con céntimos que no dividen exacto o con montos exactos que resultan iguales", () => {
    expect(kind("equal", [[ME, 107], [PIA, 107]]).tipo).toBe("equal");
    expect(kind("equal", [[ME, 40], [PIA, 40], [ANA, 40]]).tipo).toBe("equal");
    expect(kind("equal", [[ME, 33.33], [PIA, 33.33], [ANA, 33.34]]).tipo).toBe("equal");
    expect(kind("exact", [[ME, 50], [PIA, 50]]).tipo).toBe("equal");
  });

  it("todo de una persona gana al tipo guardado", () => {
    expect(kind("equal", [[PIA, 214]])).toEqual({ tipo: "allFor", miembro: PIA });
    expect(kind("equal", [[ME, 0], [PIA, 214]])).toEqual({ tipo: "allFor", miembro: PIA });
    expect(kind("equal", [[ME, 214]]).tipo).toBe("allForMe");
    expect(kind("equal", [[ME, 214], [PIA, 0]]).tipo).toBe("allForMe");
    expect(kind("exact", [[ME, 0], [PIA, 120]])).toEqual({ tipo: "allFor", miembro: PIA });
    expect(kind("percentage", [[PIA, 0], [ME, 120]]).tipo).toBe("allForMe");
    expect(kind("shares", [[ANA, 90]])).toEqual({ tipo: "allFor", miembro: ANA });
  });

  it("sin saber quién eres, nunca dice «tuyo»", () => {
    expect(kind("equal", [[ME, 214]], null)).toEqual({ tipo: "allFor", miembro: ME });
  });

  it("partes distintas: el tipo guardado, y personalizado si no lo explica", () => {
    expect(kind("exact", [[ME, 30], [PIA, 90]]).tipo).toBe("exact");
    expect(kind("percentage", [[ME, 25], [PIA, 75]]).tipo).toBe("percentage");
    expect(kind("shares", [[ME, 40], [PIA, 80]]).tipo).toBe("shares");
    expect(kind("exact", [[ME, 50], [PIA, 50.02]]).tipo).toBe("exact");
    expect(kind("equal", [[ME, 10], [PIA, 110]]).tipo).toBe("custom");
    expect(kind("legacy-x", [[ME, 10], [PIA, 20]]).tipo).toBe("custom");
    expect(kind(" Percentage ", [[ME, 10], [PIA, 30]]).tipo).toBe("percentage");
  });

  it("gastos viejos y sin partes", () => {
    expect(kind("", [[ME, 60], [PIA, 60]]).tipo).toBe("equal");
    expect(kind(null, [[ME, 20], [PIA, 100]]).tipo).toBe("custom");
    expect(kind("", [[PIA, 120]])).toEqual({ tipo: "allFor", miembro: PIA });
    expect(kind("equal", []).tipo).toBe("equal");
    expect(kind("exact", []).tipo).toBe("exact");
    expect(kind("percentage", [[ME, 0], [PIA, 0]]).tipo).toBe("percentage");
    expect(kind(null, []).tipo).toBe("equal");
  });

  it("varias partes del mismo miembro se suman, y un monto no finito se ignora", () => {
    expect(kind("exact", [[PIA, 100], [PIA, 14]])).toEqual({ tipo: "allFor", miembro: PIA });
    expect(kind("exact", [[ME, 50], [PIA, 25], [PIA, 25]]).tipo).toBe("equal");
    expect(kind("equal", [[ME, Number.NaN], [PIA, 214]])).toEqual({ tipo: "allFor", miembro: PIA });
  });
});

// ─── El servidor ───────────────────────────────────────────────────────────────────────────────────────────────

const YO = "11111111-0000-4000-8000-000000000001";
const LUIS = "22222222-0000-4000-8000-000000000002";
const SOFIA = "33333333-0000-4000-8000-000000000003";
type Fila = Record<string, unknown>;
const miembro = (member_key: string, display_name: string): Fila => ({ member_key, user_id: member_key, display_name, role: "member", status: "active" });
const gasto = (sync_id: string, amount: number, paga: string, partes: [string, number][], o: Fila = {}) => ({
  e: { sync_id, amount: amount.toFixed(4), currency_code: "PEN", paid_by_member_key: paga, is_settled: false, expense_description: sync_id, date: "2026-11-10T17:00:00Z", ...o },
  s: partes.map(([member_key, x]) => ({ expense_id: sync_id, member_key, amount: x.toFixed(4) })),
});
const pago = (sync_id: string, from: string, to: string, amount: number, o: Fila = {}): Fila => ({
  sync_id, from_member_key: from, to_member_key: to, amount: amount.toFixed(4), currency_code: "PEN", is_confirmed: true, date: "2026-11-20T12:00:00Z", ...o,
});

function cusco(): WebGroupRows {
  const gastos = [
    gasto("Hotel en San Blas", 1260, YO, [[YO, 315], [LUIS, 315], [SOFIA, 630]], { split_type: "exact" }),
    // Lo que paga Sofía es todo de Luis: Sofía no tiene parte y aun así sale, primera y con 0.
    gasto("Taxi", 60, SOFIA, [[LUIS, 60]], { note: "Del hotel al aeropuerto" }),
    // Dos partes del mismo miembro se suman en una fila.
    gasto("Cena", 99.99, LUIS, [[YO, 33.33], [LUIS, 33.33], [SOFIA, 20], [SOFIA, 13.33]], { split_type: "equal" }),
  ];
  return {
    group_id: "SplitGroup-cusco",
    me: YO,
    group: { group_id: "SplitGroup-cusco", name: "Cusco", currency_code: "PEN" },
    members: [miembro(YO, "Ana"), miembro(LUIS, "Luis"), miembro(SOFIA, "Sofía")],
    expenses: gastos.map((g) => g.e),
    shares: gastos.flatMap((g) => g.s),
    settlements: [pago("p1", YO, LUIS, 200, { is_loan: true }), pago("p2", SOFIA, YO, 150, { is_confirmed: false })],
  };
}

async function detalle(filas: WebGroupRows[]): Promise<GrupoDetalle> {
  const gw: GroupsReaderBinding = { snapshot: async (_t, only) => ({ ok: true, truncated: false, groups: filas.filter((g) => !only || g.group_id === only) }) };
  const w: World = await world({ GATEWAY_GROUPS: gw });
  await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test", kind: "complete" }));
  const r = await w.browser.request("/api/grupos/detalle?id=SplitGroup-cusco");
  expect(r.status).toBe(200);
  return (await r.json()) as GrupoDetalle;
}

describe("el servidor: el reparto de cada gasto", () => {
  it("la suma de las partes es el importe del gasto, en cada uno", async () => {
    const d = await detalle([cusco()]);
    expect(d.gastos).toHaveLength(3);
    for (const g of d.gastos) expect(Math.round(g.partes.reduce((n, p) => n + p.importe, 0) * 100)).toBe(Math.round(g.importe * 100));
  });

  it("primero quien pagó, aunque no tenga parte; después por nombre; y con su tipo", async () => {
    const d = await detalle([cusco()]);
    const por = (id: string) => d.gastos.find((g) => g.id === id)!;
    expect(por("Hotel en San Blas").partes.map((p) => [p.nombre, p.importe, p.pago, p.esTu])).toEqual([
      ["Ana", 315, true, true],
      ["Luis", 315, false, false],
      ["Sofía", 630, false, false],
    ]);
    expect(por("Hotel en San Blas").reparto).toEqual({ tipo: "exact", nombre: null, esTu: false });
    expect(por("Taxi").partes.map((p) => [p.nombre, p.importe, p.pago])).toEqual([
      ["Sofía", 0, true],
      ["Luis", 60, false],
    ]);
    expect(por("Taxi").reparto).toEqual({ tipo: "allFor", nombre: "Luis", esTu: false });
    expect(por("Cena").partes.map((p) => [p.nombre, p.importe])).toEqual([
      ["Luis", 33.33],
      ["Ana", 33.33],
      ["Sofía", 33.33],
    ]);
    expect(por("Cena").reparto.tipo).toBe("equal");
  });

  it("cada pago dice si es un préstamo", async () => {
    const d = await detalle([cusco()]);
    expect(d.pagos.map((p) => [p.id, p.prestamo, p.confirmado])).toEqual([
      ["p1", true, true],
      ["p2", false, false],
    ]);
  });
});

// ─── La página ─────────────────────────────────────────────────────────────────────────────────────────────────

type G = GrupoDetalle["gastos"][number];
const g = (id: string, descripcion: string, nota: string | null, fecha: string, o: Partial<G> = {}): G => ({
  id, descripcion, nota, importe: 100, divisa: "PEN", fecha, pagadoPor: "Sofía", pagasteTu: false, tuParte: 50, categoria: "Viajes",
  saldoInicial: false, saldado: false, partes: [], reparto: { tipo: "equal", nombre: null, esTu: false }, ...o,
});

describe("buscar dentro del grupo y los gastos por día", () => {
  const gastos = [
    g("a", "Hotel en San Blas", null, "2026-11-11T20:00:00"),
    g("b", "Taxi al aeropuerto", "Del hôtel al aeropuerto", "2026-11-11T09:00:00"),
    g("c", "Cena", null, "2026-11-09T21:00:00", { categoria: "Comida", pagadoPor: "Luis" }),
  ];

  it("«hotel» encuentra el gasto por su descripción y por su nota, sin mayúsculas ni tildes", () => {
    expect(buscarGastos(gastos, "hotel").map((x) => x.id)).toEqual(["a", "b"]);
    expect(buscarGastos(gastos, "  HÓTEL ").map((x) => x.id)).toEqual(["a", "b"]);
  });

  it("también por categoría y por quien pagó; todas las palabras cuentan; vacío, todo", () => {
    expect(buscarGastos(gastos, "comida").map((x) => x.id)).toEqual(["c"]);
    expect(buscarGastos(gastos, "luis").map((x) => x.id)).toEqual(["c"]);
    expect(buscarGastos(gastos, "taxi hotel").map((x) => x.id)).toEqual(["b"]);
    expect(buscarGastos(gastos, "").map((x) => x.id)).toEqual(["a", "b", "c"]);
    expect(buscarGastos(gastos, "museo")).toEqual([]);
  });

  it("por día, en el orden en que llegan", () => {
    expect(porDia(gastos).map((d) => [d.dia, d.gastos.map((x) => x.id)])).toEqual([
      ["2026-11-11", ["a", "b"]],
      ["2026-11-09", ["c"]],
    ]);
  });
});

describe("«Tu parte» (GroupExpenseAmountResolver)", () => {
  const parte = (nombre: string, importe: number, esTu = false, pago = false) => ({ nombre, importe, esTu, pago });

  it("pagaste tú: te deben el total menos tu parte, y con un solo deudor se le nombra", () => {
    expect(tuParteDe({ importe: 120, tuParte: 60, pagasteTu: true, pagadoPor: "Ana", partes: [parte("Ana", 60, true, true), parte("Pia", 60)] })).toEqual({ caso: "teDebe", quien: "Pia", importe: 60 });
    expect(tuParteDe({ importe: 120, tuParte: 40, pagasteTu: true, pagadoPor: "Ana", partes: [parte("Ana", 40, true, true), parte("Pia", 40), parte("Leo", 40)] })).toEqual({ caso: "teDeben", importe: 80 });
    // Prestaste el total: sin parte propia.
    expect(tuParteDe({ importe: 214, tuParte: null, pagasteTu: true, pagadoPor: "Ana", partes: [parte("Ana", 0, true, true), parte("Pia", 214)] }).importe).toBe(214);
  });

  it("pagó otra persona: le debes tu parte; sin parte, no participaste", () => {
    expect(tuParteDe({ importe: 120, tuParte: 60, pagasteTu: false, pagadoPor: "Pia", partes: [] })).toEqual({ caso: "leDebes", quien: "Pia", importe: 60 });
    expect(tuParteDe({ importe: 120, tuParte: null, pagasteTu: false, pagadoPor: "Pia", partes: [] })).toEqual({ caso: "noParticipaste", importe: null });
  });
});

describe("los textos del área", () => {
  it("los de la app, tal cual en los idiomas que se citan", () => {
    expect(TEXTOS.es.verArchivados(3)).toBe("Ver archivados (3)");
    expect(TEXTOS.en.faltaQue("Luis")).toBe("Waiting for Luis to confirm");
    expect(TEXTOS.ja.reparto).toBe("内訳");
    expect(TEXTOS["pt-PT"].buscar).toBe("Pesquisar");
  });
});
