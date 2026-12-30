/**
 * Administrar un grupo desde la web (YAL-878): lo que la página necesita saber para ofrecer salir, ceder, eliminar o cambiar
 * de administrador, y los formularios de esas operaciones. Quién puede qué lo decide la base
 * (`webapp/supabase/web9_27_paridad_grupos_administrar.sql`); aquí se copian las reglas de la app para no ofrecer lo que se negaría.
 */
import type { Parsed, WebJoinInput, WebOpeningBalanceInput } from "./groupsWrite";

type Row = Record<string, unknown>;
const s = (v: unknown) => (typeof v === "string" ? v : "");

const GROUP_ID_RE = /^[A-Za-z0-9._:-]{1,120}$/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const KEY_RE = /^[^\s]{1,120}$/;
const TOKEN_RE = /^[0-9a-f]{32}$/;
const chars = (t: string) => Array.from(t).length;

// ─── Quién puede quedarse con el grupo ─────────────────────────────────────────────────────────────────────────

/** ¿`yo` creó este grupo (o lo recibió)? Es su cuenta la que figura como dueña. */
export function esDueno(grupo: Row | null, miembros: readonly Row[], yo: string): boolean {
  const dueno = s(grupo?.owner_user_id).toLowerCase();
  return dueno !== "" && s(miembros.find((m) => s(m.member_key) === yo)?.user_id).toLowerCase() === dueno;
}

/**
 * A quién se le puede pasar el grupo, en el orden de la app (`GroupOwnerTransferLogic`): miembros activos con cuenta, primero un
 * administrador, después quien lleva más tiempo y, en empate, por su clave.
 */
export function herederos(miembros: readonly Row[], yo: string): { clave: string; nombre: string }[] {
  const admin = (m: Row) => (s(m.role) === "admin" ? 0 : 1);
  const desde = (m: Row) => Date.parse(s(m.joined_at)) || Number.MAX_SAFE_INTEGER;
  return miembros
    .filter((m) => s(m.status) === "active" && s(m.member_key) !== yo && s(m.user_id) !== "")
    .sort((a, b) => admin(a) - admin(b) || desde(a) - desde(b) || (s(a.member_key) < s(b.member_key) ? -1 : 1))
    .map((m) => ({ clave: s(m.member_key), nombre: s(m.display_name).trim() }));
}

/**
 * Cómo se sale de un grupo (`GroupBatchLeaveLogic.classify`). `deuda`: hay cuentas tuyas sin saldar y no se toca. Quien creó el
 * grupo lo elimina si está solo o lo pasa a otra persona; sin nadie con cuenta, tiene que decidirlo él.
 */
export type Salida = "deuda" | "salir" | "eliminar" | "ceder" | "decidir";
export function salidaDe(p: { conDeuda: boolean; dueno: boolean; otros: number; herederos: number }): Salida {
  if (p.conDeuda) return "deuda";
  if (!p.dueno) return "salir";
  if (p.otros === 0) return "eliminar";
  return p.herederos > 0 ? "ceder" : "decidir";
}

// ─── Los formularios ───────────────────────────────────────────────────────────────────────────────────────────

const objeto = (body: unknown) => (body ?? {}) as Record<string, unknown>;

/** Hacer o quitar administrador. */
export function parseRole(body: unknown): Parsed<{ groupId: string; memberKey: string; admin: boolean }> {
  const b = objeto(body);
  if (!GROUP_ID_RE.test(s(b.grupo))) return { ok: false, campo: "grupo" };
  if (!KEY_RE.test(s(b.clave))) return { ok: false, campo: "clave" };
  if (typeof b.admin !== "boolean") return { ok: false, campo: "admin" };
  return { ok: true, value: { groupId: s(b.grupo), memberKey: s(b.clave), admin: b.admin } };
}

/** Un saldo inicial: quién debe, a quién, cuánto y desde cuándo. `reemplaza`: los que había entre esas dos personas. */
export function parseOpeningBalance(body: unknown): Parsed<WebOpeningBalanceInput> {
  const b = objeto(body);
  if (!GROUP_ID_RE.test(s(b.grupo))) return { ok: false, campo: "grupo" };
  const id = s(b.id).toLowerCase();
  if (!UUID_RE.test(id)) return { ok: false, campo: "id" };
  const [debtor, creditor] = [s(b.debe), s(b.aQuien)];
  if (!KEY_RE.test(debtor) || !KEY_RE.test(creditor) || debtor === creditor) return { ok: false, campo: "personas" };
  const amount = typeof b.importe === "number" && Number.isFinite(b.importe) ? b.importe : NaN;
  if (!(amount > 0)) return { ok: false, campo: "importe" };
  const currency = s(b.divisa);
  if (!/^[A-Z]{3}$/.test(currency)) return { ok: false, campo: "divisa" };
  const date = s(b.fecha);
  if (!date || !Number.isFinite(Date.parse(date))) return { ok: false, campo: "fecha" };
  const description = s(b.descripcion).trim();
  if (!description || chars(description) > 120) return { ok: false, campo: "descripcion" };
  const replaces = Array.isArray(b.reemplaza) ? b.reemplaza.map((x) => s(x).toLowerCase()) : [];
  if (replaces.length > 50 || replaces.some((x) => !UUID_RE.test(x))) return { ok: false, campo: "id" };
  return {
    ok: true,
    value: { groupId: s(b.grupo), id, edit: b.edita === true, debtor, creditor, amount, currency, date, description, ...(replaces.length > 0 ? { replaces } : {}) },
  };
}

/** Aceptar una invitación: el código del enlace, cómo te verán y la versión de los puntos de Grupos que aceptaste. */
export function parseJoin(body: unknown): Parsed<WebJoinInput> {
  const b = objeto(body);
  const invite = s(b.enlace);
  if (!TOKEN_RE.test(invite)) return { ok: false, campo: "enlace" };
  const displayName = s(b.miNombre).trim();
  if (!displayName || chars(displayName) > 80) return { ok: false, campo: "miNombre" };
  if (typeof b.acepto !== "number" || !Number.isInteger(b.acepto) || b.acepto < 1) return { ok: false, campo: "acepto" };
  return { ok: true, value: { invite, displayName, consent: b.acepto } };
}
