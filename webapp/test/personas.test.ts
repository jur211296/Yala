/**
 * Personas (lote 7 de la auditoría del 16-dic-2026). Los casos de `CompartidoPersonasLogicTests`,
 * `CompartidoPersonDetailLogicTests` y `PrestamosLogicTests`, con los mismos números, y las dos respuestas del servidor. Fuera
 * quedan los de Estadísticas de la persona, los avisos y el flujo de caja de los préstamos: la web no los tiene.
 */
import { describe, expect, it } from "vitest";
import { world, type World } from "./fakes";
import { appMemberRef } from "../../shared-core/src/logic/groupMemberRef";
import type { Debt } from "../../shared-core/src/logic/groupBalances";
import { leerDireccion, escribirDireccion, FULL_CLOUD, sideOf, tabOf } from "../src/client/app/navegacion";
import type { groupsList, GroupsReaderBinding, PersonaDetalle, WebGroupRows } from "../src/worker/groups";
import {
  cifra, cuentaDe, desglose, deudasDelPar, divisasAproximadas, esGastoConElla, esPagoConElla, filasDe, filtrosDe, filtroValido, neto, netoDelPar, personas,
  porSaldar, prestamos, restoSinPrestamos, sentidosOpuestos, SIN_GRUPO, TODOS, tratadosDe, type Corte, type GrupoConPersonas, type Miembro, type PagoConElla,
} from "../src/worker/lecturas/personas";

const deuda = (from: string, to: string, amount: number, currency = "PEN"): Debt => ({ from, to, amount, currency });

describe("la lista: neto por cuenta entre grupos (CompartidoPersonasLogicTests)", () => {
  const m = (id: string, nombre: string, cuenta: string | null = null): Miembro => ({ id, nombre, cuenta });
  const grupo = (id: string, nombre: string, miembros: Miembro[], deudas: Debt[] = [], tratados: string[] = [], esPersona = false): GrupoConPersonas => ({
    id, nombre, esPersona, miembros: [m("yo", "Tú"), ...miembros], mios: new Set(["yo"]), deudas, tratados: new Set(tratados),
  });

  it("la misma cuenta en dos grupos es una persona, y su neto suma los dos", () => {
    const { activas } = personas([
      grupo("g1", "Viaje a Cusco", [m("a1", "Ana", "u:ana")], [deuda("a1", "yo", 50)]),
      grupo("g2", "Piso compartido", [m("a2", "Ana P.", "u:ana")], [deuda("yo", "a2", 20)]),
    ]);
    expect(activas).toHaveLength(1);
    expect(activas[0]).toMatchObject({ nombre: "Ana", neto: { PEN: 30 }, grupos: ["Viaje a Cusco", "Piso compartido"] });
  });

  it("sin cuenta, dos personas con el mismo nombre se quedan aparte", () => {
    const { activas } = personas([grupo("g1", "Viaje", [m("b1", "Beto")], [deuda("b1", "yo", 10)]), grupo("g2", "Piso", [m("b2", "Beto")], [deuda("b2", "yo", 15)])]);
    expect(new Set(activas.map((p) => p.clave)).size).toBe(2);
  });

  it("divisas distintas no se suman: una fila por divisa, primero lo que debes", () => {
    const [ana] = personas([grupo("g1", "Viaje", [m("a", "Ana", "u:ana")], [deuda("a", "yo", 40, "USD"), deuda("yo", "a", 25)])]).activas;
    expect(ana!.neto).toEqual({ USD: 40, PEN: -25 });
    expect(filasDe(ana!)).toEqual([
      { divisa: "PEN", importe: 25, sentido: "debes" },
      { divisa: "USD", importe: 40, sentido: "teDebe" },
    ]);
  });

  it("neto cero con gastos en común va a liquidadas; sin gastos en común no sale", () => {
    const r = personas([
      grupo("g1", "Viaje", [m("a", "Ana", "u:ana"), m("c", "Caro", "u:caro")], [deuda("a", "yo", 10)], ["a"]),
      grupo("g2", "Piso", [m("a2", "Ana", "u:ana")], [deuda("yo", "a2", 10)]),
    ]);
    expect(r.activas).toEqual([]);
    expect(r.liquidadas.map((p) => p.nombre)).toEqual(["Ana"]);
  });

  it("un resto de céntimos del redondeo cuenta como a mano", () => {
    const r = personas([grupo("g1", "Viaje", [m("a", "Ana")], [deuda("a", "yo", 0.004)], ["a"])]);
    expect([r.activas.length, r.liquidadas.length]).toEqual([0, 1]);
  });

  it("las deudas entre otros dos no son mías", () => {
    expect(personas([grupo("g1", "Viaje", [m("a", "Ana"), m("b", "Beto")], [deuda("a", "b", 30)])])).toEqual({ activas: [], liquidadas: [] });
  });

  it("con pendientes, de mayor a menor importe", () => {
    const r = personas([grupo("g1", "Viaje", [m("a", "Ana"), m("b", "Beto"), m("c", "Caro")], [deuda("a", "yo", 10), deuda("yo", "b", 80), deuda("c", "yo", 30)])]);
    expect(r.activas.map((p) => p.nombre)).toEqual(["Beto", "Caro", "Ana"]);
  });

  it("una persona recién añadida sale al final de las activas, sin cifra", () => {
    const r = personas([grupo("p1", "Zoe", [m("z", "Zoe")], [], [], true), grupo("g1", "Viaje", [m("a", "Ana")], [deuda("a", "yo", 10)])]);
    expect(r.activas.map((p) => [p.nombre, p.grupos, p.neto])).toEqual([["Ana", ["Viaje"], { PEN: 10 }], ["Zoe", [null], {}]]);
  });

  it("la cuenta: la de Yala primero, luego la de iCloud, y quien borró la suya no tiene", () => {
    expect(cuentaDe("x", "ck", "Ana")).toBe("u:x");
    expect(cuentaDe(null, "ck", "Ana")).toBe("ck:ck");
    expect(cuentaDe("", "", "Ana")).toBeNull();
    expect(cuentaDe("x", "ck", "__deleted_user__")).toBeNull();
  });

  it("con quién tuve gastos o pagos", () => {
    const r = tratadosDe(
      new Set(["yo"]),
      [{ id: "e1", pago: "yo" }, { id: "e2", pago: "a" }, { id: "e3", pago: "b" }],
      [["e1", "yo"], ["e1", "c"], ["e2", "yo"], ["e2", "a"], ["e3", "b"], ["e3", "d"]].map(([gasto, miembro]) => ({ gasto: gasto!, miembro: miembro! })),
      [{ de: "e", a: "yo" }, { de: "f", a: "g" }],
    );
    expect(r).toEqual(new Set(["c", "a", "e"]));
  });
});

describe("el detalle: filtro, cifra y saldar (CompartidoPersonDetailLogicTests)", () => {
  const corte = (grupo: string, nombre: string, yo: string | null, suyos: string[], deudas: Debt[], o: Partial<Corte> = {}): Corte => ({ grupo, nombre, yo, suyos, deudas, esPersona: false, convertido: false, ...o });
  const beto = [
    corte("cusco", "Viaje a Cusco", "yo1", ["b1"], [deuda("b1", "yo1", 110), deuda("b1", "yo1", 40, "USD"), deuda("ana", "yo1", 80), deuda("b1", "ana", 15)]),
    corte("piso", "Piso compartido", "yo2", ["b2"], [deuda("yo2", "b2", 30.33)]),
    corte("dos", "Beto", "yo3", ["b3"], [deuda("b3", "yo3", 20.01)], { esPersona: true }),
  ];

  it("el filtro ofrece «Todos», cada grupo y «Sin grupo» al final; uno que ya no existe vuelve a «Todos»", () => {
    expect(filtrosDe(beto)).toEqual([TODOS, "cusco", "piso", SIN_GRUPO]);
    expect(filtrosDe(beto.slice(0, 2))).not.toContain(SIN_GRUPO);
    expect(filtroValido("borrado", beto)).toBe(TODOS);
    expect(filtroValido("piso", beto)).toBe("piso");
  });

  it("solo cuenta lo que hay entre los dos", () => {
    expect(netoDelPar(beto[0]!)).toEqual({ PEN: 11_000, USD: 4_000 });
    expect(deudasDelPar(beto[0]!)).toEqual([deuda("b1", "yo1", 110), deuda("b1", "yo1", 40, "USD")]);
  });

  it("la cifra: todos los grupos, uno y «Sin grupo»", () => {
    expect(cifra(beto, TODOS)).toEqual({ teDebe: [{ divisa: "PEN", importe: 99.68 }, { divisa: "USD", importe: 40 }], debes: [] });
    expect(cifra(beto, "piso")).toEqual({ teDebe: [], debes: [{ divisa: "PEN", importe: 30.33 }] });
    expect(cifra(beto, SIN_GRUPO).teDebe).toEqual([{ divisa: "PEN", importe: 20.01 }]);
  });

  it("«≈» por divisa: solo si algún grupo convirtió, contra el neto que se enseña y con el umbral de la app", () => {
    const viaje = (n: number) => corte("viaje", "Viaje", "m1", ["p1"], [deuda("p1", "m1", n)], { convertido: true });
    const piso = (...d: Debt[]) => corte("piso", "Piso", "m2", ["p2"], d);
    const mixto = [viaje(10), piso(deuda("p2", "m2", 10), deuda("p2", "m2", 40, "USD"))];
    expect(divisasAproximadas(mixto, TODOS)).toEqual(new Set(["PEN"]));
    expect(divisasAproximadas(mixto, "piso").size).toBe(0);
    expect(divisasAproximadas([viaje(10), piso(deuda("p2", "m2", 990))], TODOS).size).toBe(0);
    const compensado = [viaje(50), piso(deuda("p2", "m2", 500)), corte("casa", "Casa", "m3", ["p3"], [deuda("m3", "p3", 540)])];
    expect(neto(compensado, TODOS)).toEqual({ PEN: 1_000 });
    expect(divisasAproximadas(compensado, TODOS)).toEqual(new Set(["PEN"]));
  });

  it("te debe en un grupo y le debes en otro: la cifra lo sabe", () => {
    expect(sentidosOpuestos(beto, TODOS)).toBe(true);
    expect(sentidosOpuestos(beto, "cusco")).toBe(false);
    expect(sentidosOpuestos([beto[0]!, beto[2]!], TODOS)).toBe(false);
  });

  it("el desglose va por grupo, con lo sin grupo al final y sin los grupos a cero", () => {
    const lima = corte("lima", "Viaje a Lima", "yo4", ["b4"], [deuda("ana", "yo4", 5)]);
    expect(desglose([beto[2]!, beto[0]!, lima, beto[1]!], TODOS).map((f) => f.corte.grupo)).toEqual(["cusco", "piso", "dos"]);
  });

  it("saldar: un pago por grupo y divisa, cada uno en su sentido", () => {
    expect(porSaldar(beto, TODOS).map((p) => [p.corte.grupo, p.divisa, p.de, p.a, p.importe, p.pagasTu])).toEqual([
      ["cusco", "PEN", "b1", "yo1", 110, false],
      ["cusco", "USD", "b1", "yo1", 40, false],
      ["piso", "PEN", "yo2", "b2", 30.33, true],
      ["dos", "PEN", "b3", "yo3", 20.01, false],
    ]);
    expect(porSaldar(beto, "cusco").map((p) => p.corte.grupo)).toEqual(["cusco", "cusco"]);
  });

  it("lo que se salda grupo a grupo suma EXACTAMENTE lo de «Todos los grupos», divisa a divisa", () => {
    const cortes = [
      corte("a", "A", "m1", ["p1"], [deuda("p1", "m1", 33.33), deuda("p1", "m1", 0.1, "USD")]),
      corte("b", "B", "m2", ["p2"], [deuda("p2", "m2", 33.33), deuda("m2", "p2", 0.2, "USD")]),
      corte("c", "C", "m3", ["p3", "p3b"], [deuda("p3", "m3", 20.34), deuda("p3b", "m3", 13)]),
      corte("d", "Sin grupo", "m4", ["p4"], [deuda("m4", "p4", 0.07)], { esPersona: true }),
    ];
    const suma = (filtros: string[]) => {
      const out: Record<string, number> = {};
      for (const p of filtros.flatMap((f) => porSaldar(cortes, f))) out[p.divisa] = (out[p.divisa] ?? 0) + (p.pagasTu ? -1 : 1) * Math.round(p.importe * 100);
      return out;
    };
    expect(neto(cortes, TODOS)).toEqual({ PEN: 9_993, USD: -10 });
    expect(suma([TODOS])).toEqual({ PEN: 9_993, USD: -10 });
    expect(suma(filtrosDe(cortes).slice(1))).toEqual({ PEN: 9_993, USD: -10 });
  });

  it("sin mi fila en un grupo no hay nada mío que saldar ni contar", () => {
    const x = [corte("x", "X", null, ["beto"], [deuda("beto", "yo", 10)])];
    expect(neto(x, TODOS)).toEqual({});
    expect(porSaldar(x, TODOS)).toEqual([]);
  });

  it("un gasto es con la persona si están los dos; un pago, si va de uno al otro", () => {
    expect(esGastoConElla("yo", ["yo", "b"], "yo", ["b"])).toBe(true);
    expect(esGastoConElla("yo", ["b"], "yo", ["b"])).toBe(true);
    expect(esGastoConElla("ana", ["yo", "b"], "yo", ["b"])).toBe(true);
    expect(esGastoConElla("ana", ["yo", "ana"], "yo", ["b"])).toBe(false);
    expect(esGastoConElla("b", ["ana"], "yo", ["b"])).toBe(false);
    expect(esGastoConElla("yo", ["yo", "b"], null, ["b"])).toBe(false);
    expect([esPagoConElla("b", "yo", "yo", ["b"]), esPagoConElla("yo", "b", "yo", ["b"])]).toEqual([true, true]);
    expect([esPagoConElla("ana", "yo", "yo", ["b"]), esPagoConElla("b", "ana", "yo", ["b"])]).toEqual([false, false]);
  });
});

describe("los préstamos (PrestamosLogicTests)", () => {
  let n = 0;
  const pago = (deMi: boolean, importe: number, dia: string, o: Partial<PagoConElla> = {}): PagoConElla => ({
    id: String(++n).padStart(4, "0"), deMi, importe, divisa: "PEN", fecha: `2026-${dia}T17:00:00Z`, esPrestamo: false, fechaAcordada: null, nota: null, ...o,
  });
  const P = { esPrestamo: true };

  it("le presté 500 y abonó 150: le quedan 350; con 42.50 de otra cosa, el desglose suma 392.50", () => {
    const lista = prestamos([pago(true, 500, "11-14", P), pago(false, 150, "11-30")]);
    expect(lista).toEqual([expect.objectContaining({ sentido: "lePreste", abonado: 150, pendiente: 350 })]);
    expect(restoSinPrestamos(39_250, "PEN", lista)).toBe(4_250);
    expect(restoSinPrestamos(4_250, "PEN", [])).toBeNull();
  });

  it("un abono por todo lo pendiente lo liquida y ya no hay qué partir", () => {
    const lista = prestamos([pago(true, 500, "11-14", P), pago(false, 150, "11-30"), pago(false, 350, "12-02")]);
    expect(lista[0]!.pendiente).toBe(0);
    expect(restoSinPrestamos(0, "PEN", lista)).toBeNull();
  });

  it("me prestó 300 y le devolví 100: le debo 200", () => {
    const lista = prestamos([pago(false, 300, "11-01", P), pago(true, 100, "11-20")]);
    expect(lista[0]).toMatchObject({ sentido: "mePresto", pendiente: 200 });
    expect(restoSinPrestamos(-20_000, "PEN", lista)).toBe(0);
  });

  it("un abono paga primero el más viejo y lo que sobra pasa al siguiente", () => {
    expect(prestamos([pago(true, 200, "10-05", P), pago(false, 150, "10-10"), pago(true, 100, "10-01", P)]).map((p) => p.pendiente)).toEqual([0, 150]);
  });

  it("no abonan: un pago anterior, uno tuyo a quien le prestaste, ni uno en otra divisa", () => {
    const prestamo = pago(true, 500, "11-14", P);
    for (const otro of [pago(false, 150, "11-01"), pago(true, 100, "11-20"), pago(false, 100, "11-20", { divisa: "USD" })]) {
      expect(prestamos([otro, prestamo])[0]!.pendiente).toBe(500);
    }
  });
});

// ─── El servidor ───────────────────────────────────────────────────────────────────────────────────────────────

const YO = "11111111-0000-4000-8000-000000000001";
const DIEGO = "22222222-0000-4000-8000-000000000002";
type Fila = Record<string, unknown>;
const miembro = (member_key: string, display_name: string, o: Fila = {}): Fila => ({ member_key, user_id: member_key, display_name, role: "member", status: "active", ...o });
const gasto = (sync_id: string, amount: number, paga: string, partes: Record<string, number>, o: Fila = {}) => ({
  e: { sync_id, amount: amount.toFixed(4), currency_code: "PEN", paid_by_member_key: paga, is_settled: false, expense_description: sync_id, date: "2026-11-10T12:00:00Z", ...o },
  s: Object.entries(partes).map(([member_key, x]) => ({ expense_id: sync_id, member_key, amount: x.toFixed(4) })),
});
const pagoFila = (sync_id: string, from: string, to: string, amount: number, o: Fila = {}): Fila => ({
  sync_id, from_member_key: from, to_member_key: to, amount: amount.toFixed(4), currency_code: "PEN", is_confirmed: true, date: "2026-11-20T12:00:00Z", ...o,
});
const fila = (group_id: string, name: string, members: Fila[], gastos: ReturnType<typeof gasto>[], settlements: Fila[] = [], meta: Fila = {}): WebGroupRows => ({
  group_id, me: YO, group: { group_id, name, currency_code: "PEN", ...meta }, members, expenses: gastos.map((g) => g.e), shares: gastos.flatMap((g) => g.s), settlements,
});
const yo = miembro(YO, "Ana");

/** Diego en dos grupos y en lo suyo sin grupo, con un préstamo de 500 abonado en 150. Caro, sin cuenta, en un grupo. */
function grupos(): WebGroupRows[] {
  const caro = miembro("caro-a-mano-1", "Caro", { user_id: null });
  return [
    fila("SplitGroup-cusco", "Cusco", [yo, miembro(DIEGO, "Diego"), caro], [gasto("Hotel", 90, YO, { [YO]: 30, [DIEGO]: 30, "caro-a-mano-1": 30 }), gasto("Taxi de ellos", 20, DIEGO, { "caro-a-mano-1": 20 })]),
    fila("SplitGroup-piso", "Piso", [yo, miembro(DIEGO, "Diego R.")], [gasto("Luz", 40, DIEGO, { [YO]: 20, [DIEGO]: 20 })]),
    fila("SplitGroup-diego", "Diego", [yo, miembro("diego-a-mano-1", "Diego", { user_id: DIEGO })], [gasto("Almuerzo", 85, YO, { [YO]: 42.5, "diego-a-mano-1": 42.5 })], [
      pagoFila("s1", YO, "diego-a-mano-1", 500, { is_loan: true, loan_due_date: "2026-12-15T05:00:00Z", date: "2026-11-14T12:00:00Z" }),
      pagoFila("s2", "diego-a-mano-1", YO, 150),
    ], { is_person: true }),
  ];
}

type Lista = Awaited<ReturnType<typeof groupsList>>;

async function abrir(filas: WebGroupRows[], kind: "complete" | "groups_only" = "complete", env: object = {}) {
  const gw: GroupsReaderBinding = { snapshot: async (_t, only) => ({ ok: true, truncated: false, groups: filas.filter((g) => !only || g.group_id === only) }) };
  const w: World = await world({ GATEWAY_GROUPS: gw, ...env });
  await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test", kind }));
  const lista = async () => (await (await w.browser.request("/api/grupos")).json()) as Lista;
  const detalle = (id: string) => w.browser.request(`/api/grupos/detalle?id=${id}`);
  return { lista, detalle };
}

const sumaDe = (l: Lista) => {
  const out: Record<string, number> = {};
  for (const f of [...l.personas.activas, ...l.personas.liquidadas].flatMap((p) => p.filas)) out[f.divisa] = (out[f.divisa] ?? 0) + (f.sentido === "debes" ? -1 : 1) * Math.round(f.importe * 100);
  return out;
};
const cabecera = (l: Lista) => {
  const out: Record<string, number> = {};
  for (const [lado, signo] of [[l.resumen.teDeben, 1], [l.resumen.debes, -1]] as const) for (const d of lado) out[d.divisa] = (out[d.divisa] ?? 0) + signo * Math.round(d.importe * 100);
  return out;
};

describe("el servidor", () => {
  it("con una persona y dos grupos, la lista de Grupos enseña dos, y la cabecera sigue contando a la persona", async () => {
    const l = await (await abrir(grupos())).lista();
    expect(l.grupos.map((g) => g.nombre).sort()).toEqual(["Cusco", "Piso"]);
    expect(l.resumen.teDeben).toEqual([{ divisa: "PEN", importe: 452.5 }]);
    expect(l.resumen.debes).toEqual([{ divisa: "PEN", importe: 20 }]);
  });

  it("Diego es una sola persona por su cuenta, con su préstamo abierto; Caro va aparte", async () => {
    const { activas, liquidadas, conArchivados } = (await (await abrir(grupos())).lista()).personas;
    expect(activas.map((p) => [p.nombre, p.grupos, p.filas, p.prestamo])).toEqual([
      ["Diego", ["Cusco", "Piso", null], [{ divisa: "PEN", importe: 402.5, sentido: "teDebe" }], true],
      ["Caro", ["Cusco"], [{ divisa: "PEN", importe: 30, sentido: "teDebe" }], false],
    ]);
    expect(liquidadas).toEqual([]);
    expect(conArchivados).toBe(false);
    for (const p of activas) expect(p.id).toMatch(/^persona-[0-9a-f]{32}$/);
    expect(JSON.stringify(activas)).not.toContain(DIEGO);
  });

  it("la suma de los netos de las personas es la de la cabecera, también con «Menos pagos» y «una sola moneda»", async () => {
    const otros = grupos();
    otros[0]!.group = { ...otros[0]!.group, simplify_debts: true, show_debts_in_single_currency: true };
    otros[0]!.expenses.push({ ...gasto("Tour", 10, YO, {}).e, currency_code: "USD" });
    otros[0]!.shares.push({ expense_id: "Tour", member_key: DIEGO, amount: "10.0000" });
    for (const filas of [grupos(), otros]) {
      const l = await (await abrir(filas)).lista();
      expect(sumaDe(l)).toEqual(cabecera(l));
    }
  });

  it("un grupo archivado cuenta en la persona y no en la cabecera, y lo dice; uno oculto, en ninguna", async () => {
    const filas = grupos();
    filas[1]!.group = { ...filas[1]!.group, is_archived: true };
    filas.push({ ...fila("SplitGroup-oculto", "Oculto", [yo, miembro(DIEGO, "Diego")], [gasto("X", 999, YO, { [DIEGO]: 999 })]), group: { name: "Oculto", is_hidden_for_all: true } });
    const l = await (await abrir(filas)).lista();
    expect(l.personas.conArchivados).toBe(true);
    expect(cabecera(l).PEN! - sumaDe(l).PEN!).toBe(2_000);
  });

  it("sin cuenta de Yala, solo el identificador de iCloud junta a dos miembros", async () => {
    const con = (clave: string) => [1, 2].map((i) => fila(`SplitGroup-${i}`, `G${i}`, [yo, miembro(clave, "Leo", { user_id: null })], [gasto(`e${i}`, 10, YO, { [clave]: 10 })]));
    const cuantas = async (clave: string) => (await (await abrir(con(clave))).lista()).personas.activas.length;
    expect(await cuantas("_0123456789abcdef0123456789abcdef")).toBe(1);
    expect(await cuantas("__defaultOwner__")).toBe(2);
    expect(await cuantas("leo-a-mano")).toBe(2);
  });

  it("las filas que escribe la app, con los ids del iPhone, también se reparten", async () => {
    const gid = "SplitGroup-piso";
    const [a, b] = [await appMemberRef(gid, YO), await appMemberRef(gid, DIEGO)];
    const l = await (await abrir([fila(gid, "Piso", [yo, miembro(DIEGO, "Diego")], [gasto("Luz", 40, b, { [a]: 20, [b]: 20 })])])).lista();
    expect(l.personas.activas[0]!.filas).toEqual([{ divisa: "PEN", importe: 20, sentido: "debes" }]);
  });

  it("el detalle: sus grupos, lo que se deben, sus gastos y pagos, y el préstamo con su fecha", async () => {
    const s = await abrir(grupos(), "complete", { GATEWAY_GROUPS_WRITER: {} });
    const [diego] = (await s.lista()).personas.activas;
    const res = await s.detalle(diego!.id);
    expect(res.status).toBe(200);
    const d = (await res.json()) as PersonaDetalle;
    expect(cifra(d.cortes, TODOS)).toEqual({ teDebe: [{ divisa: "PEN", importe: 402.5 }], debes: [] });
    expect(porSaldar(d.cortes, TODOS).map((p) => [p.corte.nombre, p.importe, p.pagasTu])).toEqual([["Cusco", 30, false], ["Piso", 20, true], ["Diego", 392.5, false]]);
    // Para saldar, solo ustedes dos; y lo que se deben Diego y Caro no viaja.
    for (const c of d.cortes) expect(c.miembros.map((m) => m.esTu)).toEqual([true, false]);
    expect(d.cortes.every((c) => c.puedeEscribir && c.deudas.length === 1)).toBe(true);
    expect(d.gastos.map((g) => g.id).sort()).toEqual(["Almuerzo", "Hotel", "Luz"]);
    expect(d.pagos.map((p) => [p.id, p.prestamo])).toEqual([["s2", false], ["s1", true]]);
    expect(d.prestamos).toEqual([expect.objectContaining({ sentido: "lePreste", importe: 500, abonado: 150, pendiente: 350, fechaAcordada: "2026-12-15T05:00:00Z" })]);
    expect(restoSinPrestamos(40_250, "PEN", d.prestamos)).toBe(5_250);
  });

  it("no se puede saldar en un grupo archivado ni con quien ya salió, y sin escritura en ninguno", async () => {
    const filas = grupos();
    filas[0]!.group = { ...filas[0]!.group, is_archived: true };
    filas[1]!.members[1]!.status = "left";
    const s = await abrir(filas, "complete", { GATEWAY_GROUPS_WRITER: {} });
    const de = async (x: typeof s) => ((await (await x.detalle((await x.lista()).personas.activas[0]!.id)).json()) as PersonaDetalle).cortes.map((c) => [c.nombre, c.puedeEscribir, c.miembros.length]);
    expect((await de(s)).sort()).toEqual([["Cusco", false, 2], ["Diego", true, 2], ["Piso", true, 1]]);
    expect((await de(await abrir(grupos()))).every(([, puede]) => puede === false)).toBe(true);
  });

  it("un pago sin confirmar sale en Pagos pero no abona el préstamo", async () => {
    const filas = grupos();
    filas[2]!.settlements.push(pagoFila("s3", "diego-a-mano-1", YO, 100, { is_confirmed: false }));
    const s = await abrir(filas);
    const d = (await (await s.detalle((await s.lista()).personas.activas[0]!.id)).json()) as PersonaDetalle;
    expect(d.pagos).toHaveLength(3);
    expect(d.prestamos[0]!.pendiente).toBe(350);
  });

  it("si a la nube le faltan las columnas de personas y préstamos, la lista carga como antes", async () => {
    const filas = grupos();
    delete filas[2]!.group!.is_person;
    for (const p of filas[2]!.settlements) delete p.is_loan;
    const l = await (await abrir(filas)).lista();
    expect(l.grupos).toHaveLength(3);
    expect(l.personas.activas[0]!.prestamo).toBe(false);
  });

  it("también para las cuentas «solo Grupos»; una persona que no existe es 404", async () => {
    const s = await abrir(grupos(), "groups_only");
    const l = await s.lista();
    expect(l.personas.activas).toHaveLength(2);
    expect((await s.detalle(l.personas.activas[0]!.id)).status).toBe(200);
    expect((await s.detalle(`persona-${"0".repeat(32)}`)).status).toBe(404);
  });
});

describe("las direcciones", () => {
  it("/personas cuelga de Grupos, también en una cuenta «solo Grupos», y guarda persona, pestaña y grupo", () => {
    expect([sideOf("personas"), tabOf("personas", false), tabOf("personas", true)]).toEqual(["grupos", "grupos", "grupos"]);
    expect(FULL_CLOUD).not.toContain("personas");
    const id = `persona-${"a".repeat(32)}`;
    const url = escribirDireccion({ sec: "personas", id, q: { pestana: "gastos", grupo: "SplitGroup-piso", importe: "20" } as Record<string, string> }, "panel");
    expect(url).toBe(`/personas/${id}?pestana=gastos&grupo=SplitGroup-piso`);
    expect(leerDireccion(url, "grupos")).toEqual({ sec: "personas", id, q: { pestana: "gastos", grupo: "SplitGroup-piso" } });
  });
});
