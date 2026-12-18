/**
 * Paridad de Yala web con iOS, parte 5 de 9: gestionar Grupos (YAL-586).
 *
 * - El SQL (`web7_02_grupos_gestion.sql` y su marcha atrás), leído como texto: once funciones cerradas, SECURITY DEFINER
 *   con `search_path` fijo, ejecutables solo por `yala_web`, sin un solo permiso de tabla, con su bloque de verificación,
 *   y una marcha atrás idempotente que no toca web3_02. Su COMPORTAMIENTO lo prueba `sql/grupos_gestion.sh` contra un
 *   Postgres local (no corre en `npm test`: necesita `initdb`).
 * - Los parsers de las rutas nuevas: qué entra y qué campo se nombra cuando algo no cuadra.
 * - Las rutas del Worker con un binding falso del gateway: la traducción de cada respuesta (hecho, ya estaba, conflicto,
 *   bloqueado, apagado), los enlaces y lo que el detalle le dice a la página para gestionar (pendientes, admin, icono).
 * - Las reglas de la hoja de editar: qué reparto viaja según lo que cambió.
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import {
  parseExpenseEdit,
  parseGroupSettings,
  parseMember,
  parseNewGroup,
  type GroupsWriterBinding,
  type WebCreateGroupInput,
  type WebCreateGroupResult,
  type WebEditExpenseInput,
  type WebExpenseInput,
  type WebInviteResult,
  type WebInvitesResult,
  type WebMemberInput,
  type WebRowRef,
  type WebSettlementInput,
  type WebUpdateGroupInput,
  type WebWriteResult,
} from "../../src/worker/groupsWrite";
import type { GroupsReaderBinding, WebGroupRows, WebGroupsResult } from "../../src/worker/groups";
import { BASE, world, type Browser } from "../fakes";

const SQL = readFileSync(new URL("../../supabase/web7_02_grupos_gestion.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web7_02_rollback.sql", import.meta.url), "utf8");

const FUNCIONES: Record<string, string> = {
  web_create_group: "text, text, text, text, text, text, text",
  web_update_group: "text, jsonb, jsonb, text, text",
  web_update_group_expense: "text, uuid, jsonb, jsonb, jsonb, text, text",
  web_delete_group_expense: "text, uuid, text",
  web_delete_group_settlement: "text, uuid, text",
  web_approve_group_member: "text, text",
  web_remove_group_member: "text, text",
  web_leave_group: "text",
  web_update_group_member_name: "text, text, text",
  web_list_group_invites: "text",
  web_revoke_group_invite: "text, text",
};
const INTERNAS = ["web_group_caller_guard", "web_group_apply_or_conflict", "web_group_caller_ref"];

/** El cuerpo de `create or replace function public.<nombre>(` hasta su `$$;`. */
function cuerpo(sql: string, nombre: string): string {
  const i = sql.indexOf(`create or replace function public.${nombre}(`);
  expect(i, `falta ${nombre}`).toBeGreaterThanOrEqual(0);
  const fin = sql.indexOf("\n$$;", i);
  return sql.slice(i, fin);
}

describe("web7_02 · el SQL", () => {
  it("las once funciones: SECURITY DEFINER, search_path fijo y la guarda de la web antes de nada", () => {
    for (const nombre of Object.keys(FUNCIONES)) {
      const c = cuerpo(SQL, nombre);
      expect(c, nombre).toMatch(/\nsecurity definer\n/);
      expect(c, nombre).toMatch(/\nset search_path = public(, extensions)?\n/);
      // La primera instrucción del cuerpo es una guarda: la de escritura de web3_02 o la de quien llama.
      const primera = c.slice(c.indexOf("\nbegin\n") + 7).trim().split("\n")[0];
      expect(primera, nombre).toMatch(/^perform public\.(web_group_write_guard\(p_group_id\)|web_group_caller_guard\(\));$/);
    }
    for (const nombre of INTERNAS) expect(cuerpo(SQL, nombre)).toMatch(/\nsecurity definer\n/);
  });

  it("EXECUTE solo para yala_web: ni public, ni anon, ni authenticated, ni el conector", () => {
    for (const [nombre, args] of Object.entries(FUNCIONES)) {
      const firma = `public.${nombre}(${args})`;
      expect(SQL, firma).toContain(`revoke execute on function ${firma} from public, anon, authenticated, yala_mcp_reader;`);
      expect(SQL, firma).toContain(`grant execute on function ${firma} to yala_web;`);
    }
    // Las internas no las ejecuta nadie de fuera.
    for (const nombre of INTERNAS) expect(SQL).toMatch(new RegExp(`revoke execute on function public\\.${nombre}\\([^)]*\\)\\s+from public, anon, authenticated, yala_mcp_reader, yala_web;`));
    // Un único tipo de grant: EXECUTE de una función a yala_web.
    const grants = SQL.split("\n").filter((l) => /^\s*grant /i.test(l));
    expect(grants).toHaveLength(11);
    expect(grants.every((l) => /^grant execute on function public\.web_[a-z_]+\([^)]*\) to yala_web;$/.test(l.trim()))).toBe(true);
    expect(SQL).not.toMatch(/grant\s+(select|insert|update|delete|all)\b/i);
    expect(SQL).not.toMatch(/to\s+yala_mcp_reader/i);
  });

  it("se niega a aplicarse sin web3_02 y termina comprobándose a sí mismo", () => {
    const guarda = SQL.slice(0, SQL.indexOf("create or replace function"));
    expect(guarda).toContain("falta el rol yala_web (web3_02)");
    for (const sig of ["public.web_group_write_guard(text)", "public.apply_group_delta(text,text,uuid,text,jsonb,jsonb,text,text,integer)", "public.create_group("]) {
      expect(guarda).toContain(sig);
    }
    const verify = SQL.slice(SQL.lastIndexOf("do $verify$"));
    expect(verify).toContain("prosecdef");
    expect(verify).toContain("has_function_privilege");
    expect(verify).toMatch(/raise notice 'web7_02 OK/);
  });

  it("las reglas que la app ya tenía viven en la base, no solo en el gateway", () => {
    // Crear como la app: «Menos pagos entre ustedes» encendido, reparto igual.
    expect(cuerpo(SQL, "web_create_group")).toMatch(/'equal', p_key,\s+true, false, false\)/);
    // Un pago confirmado del grupo, de la misma fecha o posterior, bloquea borrar el gasto.
    expect(cuerpo(SQL, "web_delete_group_expense")).toContain("yala_expense_locked");
    // Editar es todo o nada: un `noop` de `apply_group_delta` aborta con `yala_conflict`.
    expect(cuerpo(SQL, "web_group_apply_or_conflict")).toContain("yala_conflict");
    expect(cuerpo(SQL, "web_update_group_expense")).toContain("web_group_apply_or_conflict");
    // Archivado, solo se desarchiva.
    expect(cuerpo(SQL, "web_update_group")).toContain("yala_group_archived");
    // Los enlaces son del grupo que se nombra.
    expect(cuerpo(SQL, "web_revoke_group_invite")).toContain("yala_invalid_invite");
  });

  it("la marcha atrás: quita las catorce, no toca web3_02 y se puede correr dos veces", () => {
    for (const nombre of [...Object.keys(FUNCIONES), ...INTERNAS]) expect(ROLLBACK).toContain(`drop function if exists public.${nombre}(`);
    expect(ROLLBACK).not.toMatch(/drop function[^;]*web_add_group_(expense|settlement)/);
    expect(ROLLBACK).not.toMatch(/web_group_write_guard\s*\(/);
    expect(ROLLBACK).not.toMatch(/drop (role|table)/i);
    expect(ROLLBACK).toMatch(/raise notice 'web7_02_rollback OK/);
    // Cada revoke va condicionado a que la función exista: sin web7_02, no falla.
    expect(ROLLBACK).not.toMatch(/^revoke /m);
  });
});

describe("las entradas nuevas", () => {
  const G = "SplitGroup-0F8E2C1A-1111-4222-8333-444455556666";
  const E = "0f8e2c1a-1111-4222-8333-444455556666";
  const ED = "0f8e2c1a-2222-4222-8333-444455556666";

  it("nuevo grupo: el id con la forma de la app, nombre y tu nombre", () => {
    expect(parseNewGroup({ id: G, nombre: " Viaje ", miNombre: "Ana", divisa: "PEN" })).toEqual({
      ok: true,
      value: { id: G, name: "Viaje", displayName: "Ana", currency: "PEN" },
    });
    expect(parseNewGroup({ id: G.toLowerCase(), nombre: "Viaje", miNombre: "Ana", divisa: "PEN" })).toEqual({ ok: false, campo: "id" });
    expect(parseNewGroup({ id: G, nombre: "", miNombre: "Ana", divisa: "PEN" })).toEqual({ ok: false, campo: "nombre" });
    expect(parseNewGroup({ id: G, nombre: "Viaje", miNombre: " ", divisa: "PEN" })).toEqual({ ok: false, campo: "miNombre" });
    expect(parseNewGroup({ id: G, nombre: "Viaje", miNombre: "Ana", divisa: "PEN", color: "rojo" })).toEqual({ ok: false, campo: "color" });
  });

  it("ajustes: algo tiene que cambiar", () => {
    expect(parseGroupSettings({ grupo: "g-viaje" })).toEqual({ ok: false, campo: "cambios" });
    expect(parseGroupSettings({ grupo: "g-viaje", archivado: true })).toEqual({ ok: true, value: { groupId: "g-viaje", archived: true } });
    expect(parseGroupSettings({ grupo: "g-viaje", archivado: "sí" })).toEqual({ ok: false, campo: "archivado" });
  });

  it("editar: cuotas exactas que cuadran al céntimo, o participantes", () => {
    const base = { grupo: "g-viaje", id: E, edicion: ED, descripcion: "Cena", importe: 100, divisa: "PEN", pagadoPor: "m-ana", fecha: "2026-12-10T20:00:00Z" };
    expect(parseExpenseEdit({ ...base, participantes: ["m-ana", "m-beto"] })).toMatchObject({ ok: true, value: { participants: ["m-ana", "m-beto"] } });
    expect(parseExpenseEdit({ ...base, partes: [{ clave: "m-ana", importe: 70 }, { clave: "m-beto", importe: 30 }] })).toMatchObject({ ok: true });
    expect(parseExpenseEdit({ ...base, partes: [{ clave: "m-ana", importe: 70 }, { clave: "m-beto", importe: 29.99 }] })).toEqual({ ok: false, campo: "partes" });
    expect(parseExpenseEdit({ ...base, edicion: "otra" })).toEqual({ ok: false, campo: "edicion" });
    expect(parseExpenseEdit({ ...base })).toEqual({ ok: false, campo: "participantes" });
  });

  it("miembro: grupo y clave", () => {
    expect(parseMember({ grupo: "g-viaje", clave: "m-dani" })).toEqual({ ok: true, value: { groupId: "g-viaje", memberKey: "m-dani" } });
    expect(parseMember({ grupo: "g-viaje" })).toEqual({ ok: false, campo: "clave" });
  });
});

// ─── Las rutas, de punta a punta ─────────────────────────────────────────────────────────────────────────────────

function grupo(over: Partial<WebGroupRows["group"]> = {}): WebGroupRows {
  return {
    group_id: "g-viaje",
    me: "m-ana",
    group: {
      group_id: "g-viaje",
      name: "Viaje",
      currency_code: "PEN",
      icon_name: "tent.fill",
      color_hex: "#22C55E",
      simplify_debts: true,
      show_debts_in_single_currency: false,
      is_archived: false,
      members_can_invite: false,
      ...over,
    },
    members: [
      { member_key: "m-ana", display_name: "Ana", role: "admin", status: "active" },
      { member_key: "m-beto", display_name: "Beto", role: "member", status: "active" },
      { member_key: "m-dani", display_name: "Dani", role: "member", status: "pendingApproval" },
      { member_key: "m-eva", display_name: "Eva", role: "member", status: "left" },
    ],
    expenses: [],
    shares: [],
    settlements: [],
  };
}

class Lector implements GroupsReaderBinding {
  constructor(private readonly g: WebGroupRows = grupo()) {}
  async snapshot(): Promise<WebGroupsResult> {
    return { ok: true, groups: [this.g], truncated: false };
  }
}

type Llamada = { metodo: string; input: unknown };

/** El gateway falso: apunta cada llamada y contesta lo que diga `respuesta` (por defecto, «hecho»). */
class Escritor implements GroupsWriterBinding {
  readonly llamadas: Llamada[] = [];
  respuesta: WebWriteResult = { ok: true, status: "applied" };
  private apunta(metodo: string, input: unknown): WebWriteResult {
    this.llamadas.push({ metodo, input });
    return this.respuesta;
  }
  async addExpense(_t: string, i: WebExpenseInput) {
    return this.apunta("addExpense", i);
  }
  async addSettlement(_t: string, i: WebSettlementInput) {
    return this.apunta("addSettlement", i);
  }
  async createInvite(): Promise<WebInviteResult> {
    return { ok: false, error: "not_allowed" };
  }
  async createGroup(_t: string, i: WebCreateGroupInput): Promise<WebCreateGroupResult> {
    const r = this.apunta("createGroup", i);
    return r.ok ? { ...r, groupId: i.id } : r;
  }
  async updateGroup(_t: string, i: WebUpdateGroupInput) {
    return this.apunta("updateGroup", i);
  }
  async editExpense(_t: string, i: WebEditExpenseInput) {
    return this.apunta("editExpense", i);
  }
  async deleteExpense(_t: string, i: WebRowRef) {
    return this.apunta("deleteExpense", i);
  }
  async deleteSettlement(_t: string, i: WebRowRef) {
    return this.apunta("deleteSettlement", i);
  }
  async approveMember(_t: string, i: WebMemberInput) {
    return this.apunta("approveMember", i);
  }
  async removeMember(_t: string, i: WebMemberInput) {
    return this.apunta("removeMember", i);
  }
  async leaveGroup(_t: string, groupId: string) {
    return this.apunta("leaveGroup", groupId);
  }
  async renameMember(_t: string, i: { groupId: string; name: string }) {
    return this.apunta("renameMember", i);
  }
  async listInvites(_t: string, groupId: string): Promise<WebInvitesResult> {
    this.llamadas.push({ metodo: "listInvites", input: groupId });
    return {
      ok: true,
      invites: [{ token: "0123456789abcdef0123456789abcdef", url: "https://yala.pe/g?t=0123456789abcdef0123456789abcdef", createdAt: "2026-12-17T10:00:00Z", expiresAt: "2026-12-24T10:00:00Z", uses: 2, maxUses: 20 }],
    };
  }
  async revokeInvite(_t: string, i: { groupId: string; token: string }) {
    return this.apunta("revokeInvite", i);
  }
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

async function montar(escritor: GroupsWriterBinding = new Escritor(), lector = new Lector()) {
  const w = await world({ GATEWAY_GROUPS: lector, GATEWAY_GROUPS_WRITER: escritor });
  await w.socialLogin(w.supabase.addUser({ email: "ana@yala.test" }));
  return w;
}

describe("las rutas de gestión", () => {
  it("el detalle trae lo que la página necesita para gestionar", async () => {
    const w = await montar();
    const res = await w.browser.request("/api/grupos/detalle?id=g-viaje");
    expect(res.status).toBe(200);
    const d = (await res.json()) as Record<string, unknown>;
    expect(d).toMatchObject({ puedeGestionar: true, soyAdmin: true, icono: "tent.fill", color: "#22C55E" });
    expect(d.pendientes).toEqual([{ clave: "m-dani", nombre: "Dani" }]);
    expect((d.miembros as { clave: string }[]).map((m) => m.clave)).toEqual(["m-ana", "m-beto"]);
  });

  it("crear: 201 con el id del grupo nuevo; un reenvío es «ya estaba»", async () => {
    const escritor = new Escritor();
    const w = await montar(escritor);
    const G = "SplitGroup-0F8E2C1A-1111-4222-8333-444455556666";
    let res = await post(w.browser, "/api/grupos/nuevo", { id: G, nombre: "Viaje", miNombre: "Ana", divisa: "PEN", icono: "tent.fill", color: "#22C55E" });
    expect(res.status).toBe(201);
    expect(await res.json()).toEqual({ estado: "hecho", grupo: G });
    expect(escritor.llamadas[0]).toEqual({ metodo: "createGroup", input: { id: G, name: "Viaje", displayName: "Ana", currency: "PEN", icon: "tent.fill", color: "#22C55E" } });
    escritor.respuesta = { ok: true, status: "already" };
    res = await post(w.browser, "/api/grupos/nuevo", { id: G, nombre: "Viaje", miNombre: "Ana", divisa: "PEN" });
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ estado: "ya_estaba", grupo: G });
  });

  it("los rechazos llegan con su motivo: bloqueado, solo admin, archivado, conflicto, no existe", async () => {
    const escritor = new Escritor();
    const w = await montar(escritor);
    const E = "0f8e2c1a-1111-4222-8333-444455556666";
    const casos: [WebWriteResult, number, unknown][] = [
      [{ ok: false, error: "not_allowed", detail: "locked" }, 403, { error: "no_permitido", motivo: "bloqueado" }],
      [{ ok: false, error: "not_allowed", detail: "admin" }, 403, { error: "no_permitido", motivo: "admin" }],
      [{ ok: false, error: "not_allowed", detail: "archived" }, 403, { error: "no_permitido", motivo: "archivado" }],
      [{ ok: false, error: "not_allowed", detail: "opening" }, 403, { error: "no_permitido", motivo: "saldo_inicial" }],
      [{ ok: false, error: "conflict" }, 409, { error: "conflicto" }],
      [{ ok: false, error: "not_found" }, 404, { error: "no_existe" }],
    ];
    for (const [r, status, body] of casos) {
      escritor.respuesta = r;
      const res = await post(w.browser, "/api/grupos/gasto-borrar", { grupo: "g-viaje", id: E });
      expect(res.status, JSON.stringify(r)).toBe(status);
      expect(await res.json()).toEqual(body);
    }
    expect(escritor.llamadas.every((l) => l.metodo === "deleteExpense")).toBe(true);
  });

  it("cada ruta llama a su método con la entrada traducida", async () => {
    const escritor = new Escritor();
    const w = await montar(escritor);
    const E = "0f8e2c1a-1111-4222-8333-444455556666";
    const rutas: [string, unknown, string, unknown][] = [
      ["/api/grupos/ajustes", { grupo: "g-viaje", nombre: "Viaje 2" }, "updateGroup", { groupId: "g-viaje", name: "Viaje 2" }],
      ["/api/grupos/pago-borrar", { grupo: "g-viaje", id: E }, "deleteSettlement", { groupId: "g-viaje", id: E }],
      ["/api/grupos/miembro-aprobar", { grupo: "g-viaje", clave: "m-dani" }, "approveMember", { groupId: "g-viaje", memberKey: "m-dani" }],
      ["/api/grupos/miembro-quitar", { grupo: "g-viaje", clave: "m-beto" }, "removeMember", { groupId: "g-viaje", memberKey: "m-beto" }],
      ["/api/grupos/salir", { grupo: "g-viaje" }, "leaveGroup", "g-viaje"],
      ["/api/grupos/mi-nombre", { grupo: "g-viaje", nombre: "Anita" }, "renameMember", { groupId: "g-viaje", name: "Anita" }],
      ["/api/grupos/enlace-revocar", { grupo: "g-viaje", enlace: "0123456789abcdef0123456789abcdef" }, "revokeInvite", { groupId: "g-viaje", token: "0123456789abcdef0123456789abcdef" }],
    ];
    for (const [ruta, cuerpo, metodo, input] of rutas) {
      const res = await post(w.browser, ruta, cuerpo);
      expect(res.status, ruta).toBe(201);
      expect(await res.json()).toEqual({ estado: "hecho" });
      expect(escritor.llamadas.at(-1), ruta).toEqual({ metodo, input });
    }
  });

  it("los enlaces vivos del grupo", async () => {
    const w = await montar();
    const res = await w.browser.request("/api/grupos/invitaciones?id=g-viaje");
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({
      enlaces: [{ enlace: "0123456789abcdef0123456789abcdef", url: "https://yala.pe/g?t=0123456789abcdef0123456789abcdef", creado: "2026-12-17T10:00:00Z", caduca: "2026-12-24T10:00:00Z", usos: 2, maxUsos: 20 }],
    });
  });

  it("con un gateway de antes (sin estos métodos) la ruta dice «apagada» y no revienta", async () => {
    const viejo: GroupsWriterBinding = {
      addExpense: async () => ({ ok: true, status: "applied" }),
      addSettlement: async () => ({ ok: true, status: "applied" }),
      createInvite: async () => ({ ok: false, error: "not_allowed" }),
    };
    const w = await montar(viejo);
    const res = await post(w.browser, "/api/grupos/salir", { grupo: "g-viaje" });
    expect(res.status).toBe(409);
    expect(await res.json()).toEqual({ error: "escritura_apagada" });
    const inv = await w.browser.request("/api/grupos/invitaciones?id=g-viaje");
    expect(inv.status).toBe(409);
  });

  it("una entrada mal formada no llega al gateway", async () => {
    const escritor = new Escritor();
    const w = await montar(escritor);
    const res = await post(w.browser, "/api/grupos/miembro-quitar", { grupo: "g-viaje" });
    expect(res.status).toBe(400);
    expect(await res.json()).toEqual({ error: "entrada", campo: "clave" });
    expect(escritor.llamadas).toHaveLength(0);
  });
});
