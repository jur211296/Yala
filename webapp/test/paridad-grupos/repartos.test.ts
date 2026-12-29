/**
 * Paridad de Grupos con el iPhone: los repartos guardados no cambian (YAL-824). Cada bloque es una diferencia de la auditoría
 * del 29-dic-2026 con su ejemplo. Los importes y los nombres pasan por el Worker de verdad, con las filas como las escribe la
 * app (el id del miembro, no su clave). Lo que guarda el gateway está en `gateway/test/paridad-grupos/`, y lo que admite la
 * base, en `sql/` (lo corre `test/paridad/sql/grupos_gestion.sh`).
 */
import { describe, expect, it } from "vitest";
import { equalSplit, enOrden, ordenDeReparto } from "../../../shared-core/src/logic/groupSplit";
import { simplify, type Debt } from "../../../shared-core/src/logic/groupBalances";
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";
import { saldable, trasElPago, type TrasElPago } from "../../src/client/app/saldosDeGrupo";
import { repartoDeBoleta } from "../../src/worker/groupsWrite";
import type { GroupsReaderBinding, WebGroupRows } from "../../src/worker/groups";
import type { GrupoDetalle } from "../../src/client/app/api";
import { world } from "../fakes";

// Las pantallas se importan así para que el tsconfig del Worker no las compile.
type Gasto = GrupoDetalle["gastos"][number];
type Reparto = { tipo: "iguales"; participantes: string[] } | { tipo: "exacto"; partes: { clave: string; importe: number }[] };
const pantalla = (n: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${n}.tsx`, import.meta.url).href);
const { personasDelGasto, repartoAlEditar } = (await pantalla("GrupoGestion")) as {
  personasDelGasto: (d: GrupoDetalle, g: Gasto) => { clave: string; nombre: string; salio: boolean }[];
  repartoAlEditar: (g: Gasto, importe: number, marcados: readonly string[]) => Reparto;
};
type Lado = { nombre: string; esTu: boolean };
const { comoQuedan } = (await pantalla("Grupos")) as { comoQuedan: (t: TrasElPago, debe: number, divisa: string, de: Lado, a: Lado) => string };

const G = "SplitGroup-mancora";
// Las claves van al revés que los nombres: ordenar por clave daría otro resultado.
const ANA = "cccccccc-0000-4000-8000-000000000003";
const BRUNO = "bbbbbbbb-0000-4000-8000-000000000002";
const CARLA = "aaaaaaaa-0000-4000-8000-000000000001";
const DIEGO = "dddddddd-0000-4000-8000-000000000004";
const NOMBRE: Record<string, string> = { [ANA]: "Ana", [BRUNO]: "Bruno", [CARLA]: "Carla", [DIEGO]: "Diego" };

interface Montaje {
  yo: string;
  miembros: [clave: string, estado?: string][];
  gastos: { id: string; importe: number; paga: string; partes: [string, number][]; tipo?: string }[];
  menosPagos?: boolean;
}

async function detalle({ yo, miembros, gastos, menosPagos = false }: Montaje): Promise<GrupoDetalle> {
  const ref = (k: string) => appMemberRef(G, k);
  const filas: WebGroupRows = {
    group_id: G,
    me: yo,
    group: { group_id: G, name: "Paracas", currency_code: "PEN", simplify_debts: menosPagos },
    members: miembros.map(([k, status = "active"]) => ({ member_key: k, user_id: k, display_name: NOMBRE[k], role: "member", status })),
    expenses: await Promise.all(gastos.map(async (g) => ({
      sync_id: g.id, amount: g.importe.toFixed(4), currency_code: "PEN", paid_by_member_key: await ref(g.paga), is_settled: false, expense_description: g.id, date: "2026-12-20T17:00:00Z", split_type: g.tipo ?? "equal",
    }))),
    shares: (await Promise.all(gastos.map((g) => Promise.all(g.partes.map(async ([k, x]) => ({ sync_id: `${g.id}-${k}`, expense_id: g.id, member_key: await ref(k), amount: x.toFixed(4) })))))).flat(),
    settlements: [],
  };
  const lector: GroupsReaderBinding = { snapshot: async () => ({ ok: true, truncated: false, groups: [filas] }) };
  const w = await world({ GATEWAY_GROUPS: lector });
  await w.socialLogin(w.supabase.addUser({ email: "x@yala.test", kind: "complete" }));
  const r = await w.browser.request(`/api/grupos/detalle?id=${G}`);
  expect(r.status).toBe(200);
  return (await r.json()) as GrupoDetalle;
}

const taxi = { id: "Taxi", importe: 10, paga: CARLA, partes: [[ANA, 3.34], [BRUNO, 3.33], [CARLA, 3.33]] as [string, number][] };
const hotel = { id: "Hotel", importe: 90, paga: ANA, partes: [[ANA, 30], [BRUNO, 30], [CARLA, 30]] as [string, number][] };

describe("GRU-01 · el céntimo que sobra va al primero por nombre, como en la app", () => {
  it("S/ 10.00 entre Ana, Bruno y Carla, siendo Carla: 3.34, 3.33 y 3.33, aunque en pantalla Carla salga primero", async () => {
    const d = await detalle({ yo: CARLA, miembros: [[CARLA], [BRUNO], [ANA]], gastos: [taxi] });
    expect(d.miembros.map((m) => m.nombre)).toEqual(["Carla", "Ana", "Bruno"]);
    expect(d.ordenReparto.map((k) => NOMBRE[k])).toEqual(["Ana", "Bruno", "Carla"]);
    const partes = equalSplit(10, enOrden(d.miembros.map((m) => m.clave), d.ordenReparto))!;
    expect(partes.map((p) => [NOMBRE[p.member], p.amount])).toEqual([["Ana", 3.34], ["Bruno", 3.33], ["Carla", 3.33]]);
  });

  it("dividir una boleta en grupo reparte en ese mismo orden", async () => {
    const d = await detalle({ yo: CARLA, miembros: [[CARLA], [BRUNO], [ANA]], gastos: [taxi] });
    const linea = { descripcion: "Pizza", importe: 10, tipo: "item" as const, personas: [], reparto: "fuera" as const };
    const r = repartoDeBoleta([linea], enOrden(d.miembros.map((m) => m.clave), d.ordenReparto), "comensales")!;
    expect(r.map((x) => [NOMBRE[x.persona], x.centimos])).toEqual([["Ana", 334], ["Bruno", 333], ["Carla", 333]]);
  });

  it("el orden es el de la app: quienes siguen primero, sin mirar mayúsculas y con las tildes en su sitio", () => {
    const m = (nombre: string, estado = "active") => ({ clave: nombre, nombre, estado });
    expect(ordenDeReparto([m("Zoe"), m("ana"), m("Álvaro"), m("Ángel", "left"), m("Beto", "pendingApproval"), m("Bruno"), m("Aldo", "removed")])).toEqual(["Álvaro", "ana", "Bruno", "Zoe", "Beto", "Ángel", "Aldo"]);
    expect(enOrden(["x", "b", "a"], ["a", "b"])).toEqual(["a", "b", "x"]);
  });
});

describe("GRU-02 · «Menos pagos» empareja como el iPhone", () => {
  // Carla y Diego deben 50 cada uno a Ana y a Bruno.
  const gastos = [
    { id: "g1", importe: 100, paga: ANA, partes: [[CARLA, 50], [DIEGO, 50]] as [string, number][] },
    { id: "g2", importe: 100, paga: BRUNO, partes: [[CARLA, 50], [DIEGO, 50]] as [string, number][] },
  ];

  it("a igual importe gana el menor id de la app, no la menor clave", async () => {
    const d = await detalle({ yo: ANA, miembros: [[ANA], [BRUNO], [CARLA], [DIEGO]], gastos, menosPagos: true });
    const refs = new Map(await Promise.all([ANA, BRUNO, CARLA, DIEGO].map(async (k) => [k, await appMemberRef(G, k)] as const)));
    const porRef = (ks: string[]) => [...ks].sort((a, b) => (refs.get(a)! < refs.get(b)! ? -1 : 1));
    const [c1, c2] = porRef([ANA, BRUNO]);
    const [d1, d2] = porRef([CARLA, DIEGO]);
    const pares = (ds: { deClave: string; aClave: string; importe: number }[]) => ds.map((x) => `${NOMBRE[x.deClave]}>${NOMBRE[x.aClave]}=${x.importe}`).sort();
    const esperado = [`${NOMBRE[d1!]}>${NOMBRE[c1!]}=100`, `${NOMBRE[d2!]}>${NOMBRE[c2!]}=100`].sort();
    expect(pares(d.deudas)).toEqual(esperado);
    // El caso distingue las dos reglas: por clave saldrían las otras parejas.
    const crudas: Debt[] = gastos.flatMap((g) => g.partes.map(([k, x]) => ({ from: k, to: g.paga, amount: x, currency: "PEN" })));
    expect(pares(simplify(crudas).map((x) => ({ deClave: x.from, aClave: x.to, importe: x.amount })))).not.toEqual(esperado);
    // Y el resumen para compartir dice los mismos pagos que Saldos.
    expect(d.resumen.bloques[0]!.pagos.map((p) => `${p.deNombre}>${p.aNombre}=${p.importe}`).sort()).toEqual(esperado);
  });

  it("dos saldos que solo difieren en el último bit son un empate", () => {
    const debts: Debt[] = [
      { from: "z", to: "b", amount: 0.1, currency: "PEN" }, { from: "z", to: "b", amount: 0.2, currency: "PEN" },
      { from: "z", to: "a", amount: 0.3, currency: "PEN" },
    ];
    expect(0.1 + 0.2).toBeGreaterThan(0.3);
    expect(simplify([...debts, { from: "y", to: "a", amount: 0.05, currency: "PEN" }, { from: "y", to: "b", amount: 0.05, currency: "PEN" }]).filter((d) => d.to === "a")[0]!.from).toBe("z");
  });
});

describe("GRU-03 · editar sin tocar el importe ni quién participa conserva el reparto", () => {
  it("«Taxi» → «Taxi aeropuerto»: van las partes guardadas, 3.34, 3.33 y 3.33", async () => {
    // El céntimo lo tiene Bruno: ninguna regla de orden lo volvería a poner ahí.
    const d = await detalle({ yo: CARLA, miembros: [[ANA], [BRUNO], [CARLA]], gastos: [{ ...taxi, partes: [[ANA, 3.33], [BRUNO, 3.34], [CARLA, 3.33]] }] });
    const r = repartoAlEditar(d.gastos[0]!, 10, [ANA, BRUNO, CARLA]);
    expect(r.tipo).toBe("exacto");
    expect(r.tipo === "exacto" && Object.fromEntries(r.partes.map((p) => [NOMBRE[p.clave], p.importe]))).toEqual({ Ana: 3.33, Bruno: 3.34, Carla: 3.33 });
  });

  it("si cambia el importe o quién participa, se vuelve a repartir igual", async () => {
    const d = await detalle({ yo: CARLA, miembros: [[ANA], [BRUNO], [CARLA]], gastos: [taxi] });
    expect(repartoAlEditar(d.gastos[0]!, 11, [ANA, BRUNO, CARLA])).toEqual({ tipo: "iguales", participantes: [ANA, BRUNO, CARLA] });
    expect(repartoAlEditar(d.gastos[0]!, 10, [ANA, BRUNO])).toEqual({ tipo: "iguales", participantes: [ANA, BRUNO] });
  });

  it("partes iguales que no caben en dos decimales: van los participantes y el servidor conserva las suyas", async () => {
    const d = await detalle({ yo: CARLA, miembros: [[ANA], [BRUNO], [CARLA]], gastos: [{ ...taxi, partes: [[ANA, 3.3333], [BRUNO, 3.3333], [CARLA, 3.3334]] }] });
    expect(repartoAlEditar(d.gastos[0]!, 10, [ANA, BRUNO, CARLA]).tipo).toBe("iguales");
  });
});

describe("GRU-04 · quien salió conserva su parte al editar", () => {
  it("Hotel de 90 entre Ana, Bruno y Carla, y Carla sale: la hoja la incluye y van 30, 30 y 30", async () => {
    const d = await detalle({ yo: ANA, miembros: [[ANA], [BRUNO], [CARLA, "left"]], gastos: [hotel] });
    expect(d.miembros.map((m) => m.nombre)).toEqual(["Ana", "Bruno"]);
    const personas = personasDelGasto(d, d.gastos[0]!);
    expect(personas.map((p) => [p.nombre, p.salio])).toEqual([["Ana", false], ["Bruno", false], ["Carla", true]]);
    const r = repartoAlEditar(d.gastos[0]!, 90, personas.map((p) => p.clave));
    expect(r.tipo === "exacto" && r.partes.map((p) => p.importe)).toEqual([30, 30, 30]);
  });

  it("también si solo lo pagó; en un gasto en el que no estaba, no sale", async () => {
    const d = await detalle({
      yo: ANA, miembros: [[ANA], [BRUNO], [CARLA, "removed"]],
      gastos: [{ id: "Almuerzo", importe: 40, paga: CARLA, partes: [[BRUNO, 40]] }, { id: "Cena", importe: 40, paga: ANA, partes: [[ANA, 20], [BRUNO, 20]] }],
    });
    const de = (id: string) => personasDelGasto(d, d.gastos.find((g) => g.id === id)!).map((p) => p.nombre);
    expect(de("Almuerzo")).toEqual(["Ana", "Bruno", "Carla"]);
    expect(de("Cena")).toEqual(["Ana", "Bruno"]);
  });
});

describe("GRU-27 · «Saldar» solo si las dos personas siguen en el grupo", () => {
  it("con Carla fuera, su deuda no ofrece Saldar y la de Bruno sí", async () => {
    const d = await detalle({ yo: ANA, miembros: [[ANA], [BRUNO], [CARLA, "left"]], gastos: [hotel] });
    expect(d.deudas.map((x) => [x.de, x.a, saldable(x, d.miembros)]).sort()).toEqual([["Bruno", "Ana", true], ["Carla", "Ana", false]]);
  });
});

describe("GRU-24 · Todo o una parte, lo que queda y el aviso de exceso", () => {
  const tu = { nombre: "Tú", esTu: true };
  const bruno = { nombre: "Bruno", esTu: false };
  const carla = { nombre: "Carla", esTu: false };

  it("en céntimos: a mano, lo que queda o lo que se paga de más", () => {
    expect(trasElPago(50, 50)).toEqual({ caso: "aMano" });
    expect(trasElPago(0.3, 0.1 + 0.2)).toEqual({ caso: "aMano" });
    expect(trasElPago(50, 20)).toEqual({ caso: "queda", importe: 30 });
    expect(trasElPago(50, 500)).toEqual({ caso: "deMas", importe: 450 });
    expect(trasElPago(50, 50.01)).toEqual({ caso: "deMas", importe: 0.01 });
  });

  it("debes 50 y escribes 500: avisa, y dice quién quedaría debiendo a quién", () => {
    const di = (importe: number, de: Lado = tu, a: Lado = bruno) => comoQuedan(trasElPago(50, importe), 50, "PEN", de, a).replace(/\u00a0/g, " ");
    expect(di(500)).toBe("Es más de lo que le debes (S/ 50.00). Bruno quedaría debiéndote S/ 450.00.");
    expect(di(20)).toBe("Te quedará por pagar S/ 30.00 a Bruno.");
    expect(di(50)).toBe("Con esto quedas a mano con Bruno.");
    expect(di(500, bruno, tu)).toBe("Es más de lo que te debe (S/ 50.00). Quedarías debiéndole S/ 450.00 a Bruno.");
    expect(di(20, bruno, tu)).toBe("Bruno te quedará debiendo S/ 30.00.");
    expect(di(500, bruno, carla)).toBe("Es más de lo que Bruno le debe a Carla (S/ 50.00). Carla quedaría debiéndole S/ 450.00 a Bruno.");
    expect(di(20, bruno, carla)).toBe("Bruno le quedará debiendo S/ 30.00 a Carla.");
    expect(di(50, bruno, carla)).toBe("Con esto Bruno y Carla quedan a mano.");
  });
});
