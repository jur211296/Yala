/**
 * Las rutas de YAL-880: añadir una persona, descargar todos los grupos y qué se puede tocar en un grupo archivado. Sin el SQL nuevo
 * (o con un gateway anterior), la web lo dice y nada se rompe.
 */
import { describe, expect, it } from "vitest";
import type { GrupoDetalle } from "../../src/client/app/api";
import type { GroupsReaderBinding, GruposParaDescargar, WebGroupRows, WebGroupsResult } from "../../src/worker/groups";
import type { GroupsWriterBinding } from "../../src/worker/groupsWrite";
import { antiguosPrimero, csvDeGrupos } from "../../src/worker/lecturas/grupoEstadisticas";
import { BASE, world, type Browser } from "../fakes";

const ANA = "aaaaaaaa-0000-4000-8000-000000000001";
function grupo(id: string, name: string, meta: Record<string, unknown> = {}): WebGroupRows {
  return {
    group_id: id,
    me: "m-ana",
    group: { group_id: id, name, currency_code: "PEN", simplify_debts: true, is_archived: false, owner_user_id: ANA, ...meta },
    members: [
      { member_key: "m-ana", display_name: "Ana", role: "admin", status: "active", user_id: ANA, joined_at: "2026-01-01T00:00:00Z" },
      { member_key: "m-bruno", display_name: "Bruno", role: "member", status: "active", user_id: "b", joined_at: "2026-01-02T00:00:00Z" },
    ],
    expenses: [
      { sync_id: `${id}-2`, amount: "40", currency_code: "PEN", paid_by_member_key: "m-ana", expense_description: "Cena", date: "2026-12-20T17:00:00Z" },
      { sync_id: `${id}-1`, amount: "20", currency_code: "PEN", paid_by_member_key: "m-bruno", expense_description: "Taxi", date: "2026-12-01T17:00:00Z" },
    ],
    shares: [
      { expense_id: `${id}-2`, member_key: "m-bruno", amount: "20" },
      { expense_id: `${id}-1`, member_key: "m-ana", amount: "10" },
    ],
    settlements: [{ sync_id: `${id}-p`, from_member_key: "m-bruno", to_member_key: "m-ana", amount: "5", currency_code: "PEN", is_confirmed: true, date: "2026-12-10T17:00:00Z" }],
  };
}
const GRUPOS = [grupo("g-viaje", "Viaje"), grupo("g-asado", "Asado"), grupo("g-viejo", "Viejo", { is_archived: true }), grupo("SplitGroup-lucia", "Lucía", { is_person: true })];
const lector: GroupsReaderBinding = { snapshot: async (_t, only): Promise<WebGroupsResult> => ({ ok: true, groups: GRUPOS.filter((g) => !only || g.group_id === only), truncated: false }) };

async function montar(crear?: GroupsWriterBinding["createPerson"]) {
  const si = async () => ({ ok: true, status: "applied" }) as const;
  const writer = { addExpense: si, addSettlement: si, createInvite: async () => ({ ok: false, error: "disabled" }), editExpense: si, deleteExpense: si, ...(crear ? { createPerson: crear } : {}) } as unknown as GroupsWriterBinding;
  const w = await world({ GATEWAY_GROUPS: lector, GATEWAY_GROUPS_WRITER: writer });
  await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test", kind: "complete" }));
  return w.browser;
}
async function post(b: Browser, body: unknown) {
  const raw = JSON.stringify(body);
  const r = await b.request("/api/grupos/persona", { method: "POST", body: raw, headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE } });
  return [r.status, await r.json()] as const;
}
const PERSONA = { id: "SplitGroup-0F8E2C1A-1111-4222-8333-444455556666", nombre: " Lucía ", divisa: "PEN", color: "#8B5CF6", miNombre: "Ana" };

describe("POST /api/grupos/persona (GRU-46)", () => {
  it("pasa al gateway el nombre limpio, la divisa y el color", async () => {
    const vistas: unknown[] = [];
    const b = await montar(async (_t, i) => {
      vistas.push(i);
      return { ok: true, status: "applied", groupId: i.id };
    });
    expect((await post(b, PERSONA))[0]).toBe(201);
    expect(vistas).toEqual([expect.objectContaining({ id: PERSONA.id, name: "Lucía", currency: "PEN", color: "#8B5CF6", displayName: "Ana" })]);
  });
  it("sin nombre o con uno de más de 80 letras, no llega al gateway", async () => {
    const b = await montar(async () => {
      throw new Error("no debía llamarse");
    });
    for (const nombre of ["  ", "a".repeat(81)]) expect(await post(b, { ...PERSONA, nombre })).toEqual([400, expect.objectContaining({ campo: "nombre" })]);
  });
  it("con un gateway anterior o sin el SQL, contesta que aún no está", async () => {
    const sinMetodo = await post(await montar(), PERSONA);
    const sinSql = await post(await montar(async () => ({ ok: false, error: "disabled" })), PERSONA);
    expect([sinMetodo, sinSql]).toEqual([[409, { error: "escritura_apagada" }], [409, { error: "escritura_apagada" }]]);
  });
});

describe("GET /api/grupos/exportar (GRU-44)", () => {
  it("trae los grupos sin archivar por su nombre, también los de dos", async () => {
    const r = await (await montar()).request("/api/grupos/exportar");
    const { grupos, incompleto } = (await r.json()) as GruposParaDescargar;
    expect([r.status, incompleto, grupos.map((g) => g.nombre)]).toEqual([200, false, ["Asado", "Lucía", "Viaje"]]);
    expect(grupos[0]).toMatchObject({ yo: "m-ana", gastos: [{}, {}], pagos: [{ importe: 5 }], miBalance: [{ divisa: "PEN" }] });
  });
  it("sin sesión, no", async () => {
    const w = await world({ GATEWAY_GROUPS: lector });
    expect((await w.browser.request("/api/grupos/exportar")).status).toBe(401);
  });
});

const T = { cabeceras: ["Grupo", "Tipo"], gasto: "Gasto", pago: "Pago", miBalance: "Mi balance", nombre: (s: string) => s };

describe("el archivo con varios grupos (GRU-44)", () => {
  it("lleva una sola cabecera y cada grupo detrás del otro", () => {
    const g = (nombre: string) => ({ grupo: nombre, gastos: [{ dia: "2026-12-01", descripcion: "Taxi", pagadoPor: "Ana", importe: 20, miParte: 10, divisa: "PEN" }], pagos: [], miBalance: [], esMiembro: true });
    const uno = csvDeGrupos([g("Asado")], T).trim().split("\n");
    const dos = csvDeGrupos([g("Asado"), g("Viaje")], T).trim().split("\n");
    expect(dos.filter((l) => l === uno[0])).toHaveLength(1);
    expect(dos.filter((l) => l.includes("Taxi")).map((l) => /Asado|Viaje/.exec(l)?.[0])).toEqual(["Asado", "Viaje"]);
  });
});

describe("el orden de la descarga (GRU-44)", () => {
  it("va del más antiguo al más reciente, y a la misma hora, por su id", () => {
    const f = (id: string, fecha: string | null) => ({ id, fecha });
    expect([f("c", "2026-12-20T10:00:00Z"), f("b", "2026-12-01T10:00:00Z"), f("a", "2026-12-20T10:00:00Z"), f("d", null)].sort(antiguosPrimero).map((x) => x.id)).toEqual(["d", "b", "a", "c"]);
  });
});

describe("un grupo archivado (GRU-29)", () => {
  const detalle = async (b: Browser, id: string) => (await (await b.request(`/api/grupos/detalle?id=${id}`)).json()) as GrupoDetalle;
  it("deja corregir lo que ya está, y no apuntar nada nuevo", async () => {
    const b = await montar();
    expect(await detalle(b, "g-viejo")).toMatchObject({ puedeCorregir: true, puedeEscribir: false });
    expect(await detalle(b, "g-viaje")).toMatchObject({ puedeCorregir: true, puedeEscribir: true });
  });
});
