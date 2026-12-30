/**
 * Administrar grupos desde la web (YAL-878): las rutas nuevas pasan al gateway lo que la base espera, los rechazos llegan con su
 * motivo, un gateway anterior no rompe nada, y las tres diferencias que ya se ven: la moneda del grupo nuevo (GRU-40), las
 * estadísticas en tu moneda (GRU-11) y quién cambia la moneda (GRU-43).
 */
import { describe, expect, it } from "vitest";
import type { GrupoDetalle, GruposLista } from "../../src/client/app/api";
import type { GroupsReaderBinding, SolicitudMia, WebGroupRows, WebGroupsResult } from "../../src/worker/groups";
import type { GroupsWriterBinding, WebJoinResult, WebWriteResult } from "../../src/worker/groupsWrite";
import { conversorDeTasas, estadisticasDeGrupo } from "../../src/worker/lecturas/grupoEstadisticas";
import { BASE, world, type Browser } from "../fakes";

const ANA = "aaaaaaaa-0000-4000-8000-000000000001";
const BRUNO = "bbbbbbbb-0000-4000-8000-000000000002";

function grupo(meta: Record<string, unknown> = {}, over: Partial<WebGroupRows> = {}): WebGroupRows {
  return {
    group_id: "g-viaje",
    me: "m-ana",
    group: { group_id: "g-viaje", name: "Viaje", currency_code: "USD", simplify_debts: true, show_debts_in_single_currency: false, is_archived: false, members_can_invite: false, owner_user_id: ANA, ...meta },
    members: [
      { member_key: "m-ana", display_name: "Ana", role: "admin", status: "active", user_id: ANA, joined_at: "2026-01-01T00:00:00Z" },
      { member_key: "m-caro", display_name: "Caro", role: "member", status: "active", user_id: "c", joined_at: "2026-01-02T00:00:00Z" },
      { member_key: "m-bruno", display_name: "Bruno", role: "admin", status: "active", user_id: BRUNO, joined_at: "2026-01-03T00:00:00Z" },
    ],
    expenses: [],
    shares: [],
    settlements: [],
    ...over,
  };
}
/** Un gasto que paga `paga` y le toca entero a `debe`. */
const debe = (id: string, paga: string, deudor: string, importe: string, divisa = "USD", categoria = "Comida") => ({
  gasto: { sync_id: id, amount: importe, currency_code: divisa, paid_by_member_key: paga, expense_description: id, subcategory_name: categoria, date: "2026-12-10T12:00:00Z" },
  parte: { expense_id: id, member_key: deudor, amount: importe },
});
const con = (...filas: ReturnType<typeof debe>[]) => ({ expenses: filas.map((f) => f.gasto), shares: filas.map((f) => f.parte) });

class Lector implements GroupsReaderBinding {
  requests?: GroupsReaderBinding["requests"];
  constructor(private readonly grupos: WebGroupRows[], solicitudes?: SolicitudMia[]) {
    if (solicitudes) this.requests = async () => ({ ok: true, requests: solicitudes });
  }
  async snapshot(_t: string, only?: string): Promise<WebGroupsResult> {
    return { ok: true, groups: this.grupos.filter((g) => !only || g.group_id === only), truncated: false };
  }
}

/** Lo de siempre del gateway; `nuevos` añade los métodos de YAL-878. */
function escritor(respuesta: WebWriteResult = { ok: true, status: "applied" }, nuevos = true) {
  const llamadas: [string, unknown][] = [];
  const m = (nombre: string) => async (_t: string, input: unknown) => {
    llamadas.push([nombre, input]);
    return respuesta;
  };
  const base = { addExpense: m("addExpense"), addSettlement: m("addSettlement"), createInvite: async () => ({ ok: false, error: "disabled" }) as const, updateGroup: m("updateGroup") };
  const extra = {
    deleteGroup: m("deleteGroup"),
    transferGroup: m("transferGroup"),
    setMemberRole: m("setMemberRole"),
    saveOpeningBalance: m("saveOpeningBalance"),
    deleteOpeningBalance: m("deleteOpeningBalance"),
    joinGroup: async (_t: string, input: unknown): Promise<WebJoinResult> => {
      llamadas.push(["joinGroup", input]);
      return { ok: true, groupId: "g-nuevo", status: "pendingApproval", already: false };
    },
  };
  return { llamadas, binding: (nuevos ? { ...base, ...extra } : base) as GroupsWriterBinding };
}

async function montar(o: { lector?: Lector; writer?: GroupsWriterBinding; kind?: "complete" | "groups_only"; divisa?: string } = {}) {
  const w = await world({ GATEWAY_GROUPS: o.lector ?? new Lector([grupo()]), GATEWAY_GROUPS_WRITER: o.writer ?? escritor().binding });
  const ana = w.supabase.addUser({ email: "ana@yala.test", kind: o.kind ?? "complete" });
  if (o.divisa) w.supabase.seed("accounts", ana, [{ sync_id: "c1", name: "Cuenta", currency_code: o.divisa }]);
  await w.socialLogin(ana);
  return w.browser;
}
async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  const r = await b.request(path, { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
  return [r.status, await r.json()] as const;
}
const detalle = async (b: Browser) => (await (await b.request("/api/grupos/detalle?id=g-viaje")).json()) as GrupoDetalle & Record<string, unknown>;
const lista = async (b: Browser) => (await (await b.request("/api/grupos")).json()) as GruposLista & { enEspera: unknown[] };

const ID = "0f8e2c1a-1111-4222-8333-444455556666";
const SALDO = { grupo: "g-viaje", id: ID.toUpperCase(), debe: "m-bruno", aQuien: "m-ana", importe: 150, divisa: "PEN", fecha: "2026-12-01T12:00:00.000Z", descripcion: " Saldo inicial " };
const ENLACE = "0123456789abcdef0123456789abcdef";

describe("las rutas nuevas", () => {
  it("cada una llama a su método con la entrada traducida", async () => {
    const { llamadas, binding } = escritor();
    const b = await montar({ writer: binding });
    expect(await post(b, "/api/grupos/eliminar", { grupo: "g-viaje" })).toEqual([201, { estado: "hecho" }]);
    await post(b, "/api/grupos/ceder", { grupo: "g-viaje", clave: "m-bruno" });
    await post(b, "/api/grupos/miembro-rol", { grupo: "g-viaje", clave: "m-caro", admin: true });
    // Bruno ya te debía S/150 (GRU-18).
    await post(b, "/api/grupos/saldo-inicial", SALDO);
    await post(b, "/api/grupos/saldo-inicial-borrar", { grupo: "g-viaje", id: ID });
    // Presupuesto de S/3,000, «Menos pagos», una sola moneda y el reparto (GRU-12 y GRU-13).
    await post(b, "/api/grupos/ajustes", { grupo: "g-viaje", menosPagos: false, unaSolaMoneda: true, reparto: "shares", presupuesto: 3000 });
    await post(b, "/api/grupos/ajustes", { grupo: "g-viaje", presupuesto: null });
    expect(llamadas).toEqual([
      ["deleteGroup", "g-viaje"],
      ["transferGroup", { groupId: "g-viaje", memberKey: "m-bruno" }],
      ["setMemberRole", { groupId: "g-viaje", memberKey: "m-caro", admin: true }],
      ["saveOpeningBalance", { groupId: "g-viaje", id: ID, edit: false, debtor: "m-bruno", creditor: "m-ana", amount: 150, currency: "PEN", date: SALDO.fecha, description: "Saldo inicial" }],
      ["deleteOpeningBalance", { groupId: "g-viaje", id: ID }],
      ["updateGroup", { groupId: "g-viaje", simplifyDebts: false, singleCurrency: true, defaultSplit: "shares", budget: 3000 }],
      ["updateGroup", { groupId: "g-viaje", budget: null }],
    ]);
  });
  it("unirse: dice si ya estás dentro o si esperas aprobación (GRU-39)", async () => {
    const { llamadas, binding } = escritor();
    const b = await montar({ writer: binding });
    expect((await post(b, "/api/grupos/unirse", { enlace: ENLACE, miNombre: " Ana ", acepto: 1 }))[1]).toEqual({ estado: "espera", grupo: "g-nuevo" });
    expect(llamadas).toEqual([["joinGroup", { invite: ENLACE, displayName: "Ana", consent: 1 }]]);
  });
  it.each([
    ["/api/grupos/unirse", { enlace: ENLACE, miNombre: "Ana" }, "acepto"],
    ["/api/grupos/unirse", { enlace: "https://x", miNombre: "Ana", acepto: 1 }, "enlace"],
    ["/api/grupos/saldo-inicial", { ...SALDO, aQuien: "m-bruno" }, "personas"],
    ["/api/grupos/saldo-inicial", { ...SALDO, importe: 0 }, "importe"],
    ["/api/grupos/miembro-rol", { grupo: "g-viaje", clave: "m-caro", admin: "sí" }, "admin"],
    ["/api/grupos/ajustes", { grupo: "g-viaje", presupuesto: 0 }, "presupuesto"],
    ["/api/grupos/ajustes", { grupo: "g-viaje", reparto: "otro" }, "reparto"],
  ])("%s con «%o» no llega al gateway", async (ruta, cuerpo, campo) => {
    const { llamadas, binding } = escritor();
    const [estado, r] = await post(await montar({ writer: binding }), ruta, cuerpo);
    expect([estado, r, llamadas]).toEqual([400, { error: "entrada", campo }, []]);
  });
  it.each([
    ["owner_only", "solo_dueno"],
    ["debts", "deudas"],
    ["last_admin", "ultimo_admin"],
    ["opening_pair", "saldo_repetido"],
    ["opening_locked", "saldo_bloqueado"],
    ["no_account", "sin_cuenta"],
    ["single_currency", "una_moneda"],
  ])("el rechazo «%s» llega como «%s»", async (detail, motivo) => {
    const b = await montar({ writer: escritor({ ok: false, error: "not_allowed", detail }).binding });
    expect((await post(b, "/api/grupos/eliminar", { grupo: "g-viaje" }))[1]).toEqual({ error: "no_permitido", motivo });
  });
  it("sin el SQL (el gateway responde «disabled») o con un gateway anterior, dice que todavía no se puede", async () => {
    const sinSql = await montar({ writer: escritor({ ok: false, error: "disabled" }).binding });
    expect((await post(sinSql, "/api/grupos/eliminar", { grupo: "g-viaje" }))[1]).toEqual({ error: "escritura_apagada" });
    const viejo = await montar({ writer: escritor(undefined, false).binding });
    expect((await post(viejo, "/api/grupos/unirse", { enlace: ENLACE, miNombre: "Ana", acepto: 1 }))[1]).toEqual({ error: "escritura_apagada" });
  });
});

describe("lo que la página necesita para ofrecerlas", () => {
  it("quién lo creó, a quién se le puede pasar (administrador primero) y las deudas sin juntar (GRU-34)", async () => {
    // Bruno le debe a Caro y tú a Bruno: con «Menos pagos» te toca pagarle a Caro, a quien no le debías nada.
    const g = grupo({}, con(debe("e1", "m-caro", "m-bruno", "30"), debe("e2", "m-bruno", "m-ana", "30")));
    const d = await detalle(await montar({ lector: new Lector([g]) }));
    expect([d.soyDueno, d.hayDeudas, d.herederos]).toEqual([true, true, [{ clave: "m-bruno", nombre: "Bruno" }, { clave: "m-caro", nombre: "Caro" }]]);
    const pares = (l: unknown) => (l as GrupoDetalle["deudas"]).map((x) => `${x.deClave}>${x.aClave} ${x.importe}`).sort();
    expect(pares(d.deudas)).toEqual(["m-ana>m-caro 30"]);
    expect(pares(d.deudasPares)).toEqual(["m-ana>m-bruno 30", "m-bruno>m-caro 30"]);
    expect((await detalle(await montar({ lector: new Lector([grupo({ simplify_debts: false })]) }))).deudasPares).toBeNull();
  });
  it("la lista: qué pasa con cada grupo si sales de todos (GRU-63) y los que esperan (GRU-39)", async () => {
    const solo = grupo({ group_id: "g-solo" }, { group_id: "g-solo" });
    solo.members = solo.members.slice(0, 1);
    const ajeno = grupo({ group_id: "g-ajeno", owner_user_id: BRUNO }, { group_id: "g-ajeno" });
    const conDeuda = grupo({ group_id: "g-deuda" }, { group_id: "g-deuda", ...con(debe("e1", "m-caro", "m-ana", "80")) });
    const espera: SolicitudMia[] = [
      { groupId: "g-1", name: " Depa ", icon: null, color: null, status: "pendingApproval" },
      { groupId: "g-2", name: "Asado", icon: null, color: null, status: "rejected" },
    ];
    const l = await lista(await montar({ lector: new Lector([grupo(), solo, ajeno, conDeuda], espera) }));
    expect(Object.fromEntries(l.grupos.map((g) => [g.id, (g as unknown as { salida: string }).salida]))).toEqual({ "g-viaje": "ceder", "g-solo": "eliminar", "g-ajeno": "salir", "g-deuda": "deuda" });
    expect(l.enEspera).toEqual([expect.objectContaining({ id: "g-1", nombre: "Depa", estado: "espera" }), expect.objectContaining({ id: "g-2", estado: "rechazada" })]);
    expect((await lista(await montar())).enEspera).toEqual([]);
  });
});

describe("la moneda", () => {
  it("un grupo nuevo propone la principal de la cuenta (GRU-40): en euros, EUR; una cuenta solo Grupos no tiene", async () => {
    expect((await lista(await montar({ divisa: "EUR" }))).divisaPrincipal).toBe("EUR");
    expect((await lista(await montar({ kind: "groups_only" }))).divisaPrincipal).toBeNull();
  });
  it("las categorías con «Todas» van en la tuya (GRU-11): US$100 de Comida y S/50 de Taxi, en soles", async () => {
    const g = grupo({}, con(debe("e1", "m-ana", "m-ana", "100"), debe("e2", "m-ana", "m-ana", "50", "PEN", "Taxi")));
    const d = await detalle(await montar({ lector: new Lector([g]), divisa: "PEN" }));
    expect(d.divisaPrincipal).toBe("PEN");
    const e = estadisticasDeGrupo(
      { gastos: d.gastos.map((x) => ({ id: x.id, importe: x.importe, divisa: x.divisa, dia: "2026-12-10", pagadoPor: "m-ana", categoria: x.categoria, saldoInicial: false, miParte: null })), divisaGrupo: "USD", yo: d.yo, destino: d.divisaPrincipal ?? undefined },
      { periodo: "allTime", seleccion: null, hoy: "2026-12-30", convertir: conversorDeTasas(d.tasas, "USD") },
    );
    expect(e.destino).toBe("PEN");
    const comida = e.categorias.find((c) => c.nombre === "Comida")!;
    const taxi = e.categorias.find((c) => c.nombre === "Taxi")!;
    expect(taxi.importe).toBeCloseTo(50, 2);
    expect(comida.importe).toBeCloseTo(100 / d.tasas.PEN!, 2);
    expect(comida.importe).toBeGreaterThan(300);
  });
  it("la del grupo la cambia quien lo creó, con «una sola moneda» encendida (GRU-43): Bruno administra y no la ve", async () => {
    const { puedeCambiarMoneda } = await import(/* @vite-ignore */ new URL("../../src/client/app/GrupoGestion.tsx", import.meta.url).href);
    const mira = async (meta: Record<string, unknown>) => puedeCambiarMoneda(await detalle(await montar({ lector: new Lector([grupo(meta)]) })));
    expect(await mira({ show_debts_in_single_currency: true })).toBe(true);
    expect(await mira({ show_debts_in_single_currency: false })).toBe(false);
    expect(await mira({ show_debts_in_single_currency: true, owner_user_id: BRUNO })).toBe(false);
  });
});
