/**
 * Escribir en Grupos desde la web (lote 3, opción A de Jürgen del 14-nov; solo staging): añadir un gasto con reparto
 * igual, apuntar un pago y crear un enlace de invitación.
 *
 * Quién escribe de verdad: el gateway, por la entrada interna `WebGroupsWriter` (service binding
 * `GATEWAY_GROUPS_WRITER`, `gateway/src/web/groupsWriter.ts`). Allí viven la llave de Grupos, la lista cerrada de
 * operaciones, las reglas de la app (reparto igual, quién confirma un pago) y el límite por cuenta. La web solo traduce
 * el formulario y su respuesta; nunca manda un delta.
 *
 * El token que pasa es el de la sesión, con el rol propio de la web (`yala_web`, web3_02). Uno emitido antes de web3_02
 * lleva el rol de solo lectura: el gateway responde `role` y la ruta lo renueva una vez y repite (`app.ts`).
 */
import { personasDeLinea, type PersonaDeBoleta } from "./nombresDeBoleta";

export type WebWriteError =
  | "disabled"
  | "token"
  | "role"
  | "groups_off"
  | "no_key"
  | "rate"
  | "not_found"
  | "not_allowed"
  | "invalid"
  | "conflict"
  | "upstream";

export type WebWriteResult = { ok: true; status: "applied" | "already" } | { ok: false; error: WebWriteError; detail?: string };
export type WebInviteResult = { ok: true; url: string; expiresAt: string } | { ok: false; error: WebWriteError; detail?: string };

export interface WebExpenseInput {
  groupId: string;
  id: string;
  description: string;
  amount: number;
  currency: string;
  paidBy: string;
  date: string;
  participants: string[];
  /** YAL-902: el nombre de la subcategoría, como lo guarda la app. */
  category?: string;
}

/** Los repartos que llegan con el importe de cada persona ya calculado (YAL-902), espejo de `PartsSplit` en el gateway. */
export type PartsSplit = "exact" | "percentage" | "shares";

/**
 * Un gasto con la parte exacta de cada miembro (YAL-597), espejo del `parts` de `addExpense` en el gateway. Va SIN
 * `participants` a propósito: un gateway anterior a YAL-597 no conoce `parts` y, sin `participants`, lo rechaza sin
 * escribir nada en vez de repartirlo a partes iguales (`gatewaySinRepartoExacto`).
 */
export type WebExactExpenseCall = Omit<WebExpenseInput, "participants"> & {
  parts: { member: string; amount: number }[];
  /** Cómo se repartió. Sin él, `exact`. */
  split?: PartsSplit;
};

/** Un registro tuyo que pasa al grupo (YAL-850), espejo de `moveRecord` en el gateway. Lo pagaste tú: no lleva `paidBy`. */
export interface WebMoveRecordInput extends Omit<WebExpenseInput, "paidBy"> {
  record: string;
  category?: string;
}

export interface WebSettlementInput {
  groupId: string;
  id: string;
  from: string;
  to: string;
  amount: number;
  currency: string;
  date: string;
  note?: string;
}

/** «Le presté» y «Me prestó» (YAL-857): el pago con la marca de préstamo. Espejo de `addLoan` y `updateLoanDate` del gateway. */
export interface WebLoanInput extends WebSettlementInput {
  dueDate?: string;
}

export interface WebLoanDateInput {
  groupId: string;
  id: string;
  dueDate: string | null;
}

// Paridad 5/9 (YAL-586): espejo de los tipos de `gateway/src/web/groupsWriter.ts`.
export type WebCreateGroupResult = { ok: true; status: "applied" | "already"; groupId: string } | { ok: false; error: WebWriteError; detail?: string };
export interface WebInviteRow {
  token: string;
  url: string;
  createdAt: string;
  expiresAt: string | null;
  uses: number;
  maxUses: number | null;
}
export type WebInvitesResult = { ok: true; invites: WebInviteRow[] } | { ok: false; error: WebWriteError; detail?: string };

export interface WebCreateGroupInput {
  id: string;
  name: string;
  currency: string;
  icon?: string;
  color?: string;
  displayName: string;
}

export interface WebCreatePersonInput {
  id: string;
  name: string;
  currency: string;
  color?: string;
  displayName: string;
}

export interface WebUpdateGroupInput {
  groupId: string;
  name?: string;
  icon?: string;
  color?: string;
  currency?: string;
  archived?: boolean;
  simplifyDebts?: boolean;
  /** «Una sola moneda» y la moneda del grupo: solo quien lo creó. */
  singleCurrency?: boolean;
  defaultSplit?: string;
  /** `null`: sin presupuesto. */
  budget?: number | null;
}

// YAL-878: espejo de los tipos nuevos de `gateway/src/web/groupsWriter.ts`.
export interface WebOpeningBalanceInput {
  groupId: string;
  id: string;
  edit: boolean;
  debtor: string;
  creditor: string;
  amount: number;
  currency: string;
  date: string;
  description: string;
  replaces?: string[];
}
export interface WebJoinInput {
  invite: string;
  displayName: string;
  consent: number;
}
export type WebJoinResult = { ok: true; groupId: string; status: "active" | "pendingApproval"; already: boolean } | { ok: false; error: WebWriteError; detail?: string };

export interface WebEditExpenseInput {
  groupId: string;
  id: string;
  editId: string;
  description: string;
  amount: number;
  currency: string;
  paidBy: string;
  date: string;
  participants?: string[];
  parts?: { member: string; amount: number }[];
  /** Con `parts`, el modo elegido. Sin él, son las guardadas sin tocar y su reparto se queda como estaba. */
  split?: PartsSplit;
  /** La categoría nueva, o `null` para quitarla. Sin ella no se toca. */
  category?: string | null;
}

export interface WebRowRef {
  groupId: string;
  id: string;
}

export interface WebMemberInput {
  groupId: string;
  memberKey: string;
}

/**
 * El service binding al gateway (entrada `WebGroupsWriter`). Las operaciones de la paridad 5/9 son opcionales en el tipo:
 * un doble de prueba anterior no las implementa, y la ruta responde «escritura apagada» si faltan.
 */
export interface GroupsWriterBinding {
  addExpense(token: string, input: WebExpenseInput | WebExactExpenseCall): Promise<WebWriteResult>;
  addSettlement(token: string, input: WebSettlementInput): Promise<WebWriteResult>;
  /** YAL-859: elimina la cuenta entera y sale de sus grupos. En un gateway anterior, la llamada falla. */
  deleteAccount?(token: string): Promise<WebWriteResult>;
  createInvite(token: string, groupId: string): Promise<WebInviteResult>;
  moveRecord?(token: string, input: WebMoveRecordInput): Promise<WebWriteResult>;
  createGroup?(token: string, input: WebCreateGroupInput): Promise<WebCreateGroupResult>;
  createPerson?(token: string, input: WebCreatePersonInput): Promise<WebCreateGroupResult>;
  updateGroup?(token: string, input: WebUpdateGroupInput): Promise<WebWriteResult>;
  editExpense?(token: string, input: WebEditExpenseInput): Promise<WebWriteResult>;
  deleteExpense?(token: string, input: WebRowRef): Promise<WebWriteResult>;
  deleteSettlement?(token: string, input: WebRowRef): Promise<WebWriteResult>;
  addLoan?(token: string, input: WebLoanInput): Promise<WebWriteResult>;
  updateLoanDate?(token: string, input: WebLoanDateInput): Promise<WebWriteResult>;
  approveMember?(token: string, input: WebMemberInput): Promise<WebWriteResult>;
  removeMember?(token: string, input: WebMemberInput): Promise<WebWriteResult>;
  leaveGroup?(token: string, groupId: string): Promise<WebWriteResult>;
  renameMember?(token: string, input: { groupId: string; name: string }): Promise<WebWriteResult>;
  listInvites?(token: string, groupId: string): Promise<WebInvitesResult>;
  revokeInvite?(token: string, input: { groupId: string; token: string }): Promise<WebWriteResult>;
  deleteGroup?(token: string, groupId: string): Promise<WebWriteResult>;
  transferGroup?(token: string, input: WebMemberInput): Promise<WebWriteResult>;
  setMemberRole?(token: string, input: WebMemberInput & { admin: boolean }): Promise<WebWriteResult>;
  saveOpeningBalance?(token: string, input: WebOpeningBalanceInput): Promise<WebWriteResult>;
  deleteOpeningBalance?(token: string, input: WebRowRef): Promise<WebWriteResult>;
  joinGroup?(token: string, input: WebJoinInput): Promise<WebJoinResult>;
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const GROUP_ID_RE = /^[A-Za-z0-9._:-]{1,120}$/;
const KEY_RE = /^[^\s]{1,120}$/;

const s = (v: unknown) => (typeof v === "string" ? v : "");
const n = (v: unknown) => (typeof v === "number" && Number.isFinite(v) ? v : NaN);

export type Parsed<T> = { ok: true; value: T } | { ok: false; campo: string };

/** `partes` de la página: una por persona y suman el importe al céntimo. `null`: no valen. */
function partesDe(raw: unknown[], amount: number): { member: string; amount: number }[] | null {
  const parts = raw.map((p) => ({ member: s((p as Record<string, unknown>)?.clave), amount: n((p as Record<string, unknown>)?.importe) }));
  if (parts.length === 0 || parts.length > 50 || parts.some((p) => !KEY_RE.test(p.member) || !(p.amount >= 0))) return null;
  return parts.reduce((a, p) => a + centimos(p.amount), 0) === centimos(amount) ? parts : null;
}

/** El modo que acompaña a `partes`. Con partes iguales van `participantes`, no partes. */
const modoDePartes = (v: unknown): PartsSplit | null => (v === "exact" || v === "percentage" || v === "shares" ? v : null);

/** El nombre de una subcategoría: el tope del gateway (120). `null`: no vale. */
function nombreDeCategoria(v: unknown): string | null {
  const c = s(v).trim();
  return c && c.length <= 120 ? c : null;
}

/** El formulario de «Nuevo gasto»: en partes iguales entre `participantes`, o con `partes` y su modo (`reparto`). */
export function parseExpense(body: unknown): Parsed<WebExpenseInput | WebExactExpenseCall> {
  const b = (body ?? {}) as Record<string, unknown>;
  const conPartes = Array.isArray(b.partes);
  const base = parseEqualExpense(conPartes ? { ...b, participantes: ["x"] } : b);
  if (!base.ok) return base;
  const category = b.categoria === undefined || b.categoria === null ? undefined : nombreDeCategoria(b.categoria);
  if (category === null) return { ok: false, campo: "categoria" };
  const conCategoria = category ? { category } : {};
  if (!conPartes) return { ok: true, value: { ...base.value, ...conCategoria } };
  const parts = partesDe(b.partes as unknown[], base.value.amount);
  if (!parts) return { ok: false, campo: "partes" };
  const split = modoDePartes(b.reparto);
  if (!split) return { ok: false, campo: "reparto" };
  const { participants: _, ...value } = base.value;
  return { ok: true, value: { ...value, parts, split, ...conCategoria } };
}

/** Lo común de un gasto, en partes iguales. La validación de fondo (miembros, divisas, céntimos) la hace el gateway. */
function parseEqualExpense(body: unknown): Parsed<WebExpenseInput> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const id = s(b.id).toLowerCase();
  if (!UUID_RE.test(id)) return { ok: false, campo: "id" };
  const description = s(b.descripcion).trim();
  if (!description || description.length > 120) return { ok: false, campo: "descripcion" };
  const amount = n(b.importe);
  if (!(amount > 0)) return { ok: false, campo: "importe" };
  const currency = s(b.divisa);
  if (!/^[A-Z]{3}$/.test(currency)) return { ok: false, campo: "divisa" };
  const paidBy = s(b.pagadoPor);
  if (!KEY_RE.test(paidBy)) return { ok: false, campo: "pagadoPor" };
  const date = s(b.fecha);
  if (!date || !Number.isFinite(Date.parse(date))) return { ok: false, campo: "fecha" };
  const participants = Array.isArray(b.participantes) ? b.participantes.map(s) : [];
  if (participants.length === 0 || participants.length > 50 || participants.some((p) => !KEY_RE.test(p))) return { ok: false, campo: "participantes" };
  return { ok: true, value: { groupId, id, description, amount, currency, paidBy, date, participants } };
}

/** Lo que el Worker lee del registro para pasarlo a un grupo. */
export interface RegistroParaGrupo {
  id: string;
  importe: number;
  divisa: string;
  fecha: string;
  categoria: string | null;
}

/**
 * El formulario de «Compartido» al editar un gasto. El monto, la moneda y el instante no los manda la página: son los del
 * registro (`registro`), y la base comprueba que sigan siéndolo.
 */
export function parseMoveRecord(body: unknown, registro: RegistroParaGrupo): Parsed<WebMoveRecordInput> {
  const r = parseEqualExpense({ ...((body ?? {}) as Record<string, unknown>), importe: registro.importe, divisa: registro.divisa, fecha: registro.fecha, pagadoPor: "yo" });
  if (!r.ok) return r;
  const { paidBy: _, ...value } = r.value;
  return { ok: true, value: { ...value, record: registro.id, ...(registro.categoria ? { category: registro.categoria } : {}) } };
}

/** El formulario de «Saldar». */
export function parseSettlement(body: unknown): Parsed<WebSettlementInput> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const id = s(b.id).toLowerCase();
  if (!UUID_RE.test(id)) return { ok: false, campo: "id" };
  const from = s(b.de);
  const to = s(b.a);
  if (!KEY_RE.test(from) || !KEY_RE.test(to) || from === to) return { ok: false, campo: "personas" };
  const amount = n(b.importe);
  if (!(amount > 0)) return { ok: false, campo: "importe" };
  const currency = s(b.divisa);
  if (!/^[A-Z]{3}$/.test(currency)) return { ok: false, campo: "divisa" };
  const date = s(b.fecha);
  if (!date || !Number.isFinite(Date.parse(date))) return { ok: false, campo: "fecha" };
  const note = s(b.nota).trim();
  if (note.length > 300) return { ok: false, campo: "nota" };
  return { ok: true, value: { groupId, id, from, to, amount, currency, date, ...(note ? { note } : {}) } };
}

/** El formulario de un préstamo: el de «Saldar» más `para`, la fecha para devolver. */
export function parseLoan(body: unknown): Parsed<WebLoanInput> {
  const r = parseSettlement(body);
  if (!r.ok) return r;
  const para = (body as Record<string, unknown>).para;
  if (para === undefined || para === null || para === "") return r;
  if (!Number.isFinite(Date.parse(s(para)))) return { ok: false, campo: "para" };
  return { ok: true, value: { ...r.value, dueDate: s(para) } };
}

/** «Fecha para devolver»: `para: null` la quita. */
export function parseLoanDate(body: unknown): Parsed<WebLoanDateInput> {
  const r = parseRowRef(body);
  if (!r.ok) return r;
  const para = (body as Record<string, unknown>).para;
  if (para !== null && !Number.isFinite(Date.parse(s(para)))) return { ok: false, campo: "para" };
  return { ok: true, value: { ...r.value, dueDate: para === null ? null : s(para) } };
}

// ─── Paridad 5/9 (YAL-586): los formularios de gestión ───────────────────────────────────────────────────────────

const NEW_GROUP_RE = /^SplitGroup-[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$/;
const ICON_RE = /^[a-z0-9.]{1,60}$/;
const COLOR_RE = /^#[0-9A-Fa-f]{6}$/;
const INVITE_RE = /^[0-9a-f]{32}$/;
/** Los repartos que la app deja por defecto en un grupo (`SplitType`). */
export const REPARTOS = ["equal", "exact", "percentage", "shares"] as const;
const chars = (t: string) => Array.from(t).length;

/** El formulario de «Nuevo grupo». */
export function parseNewGroup(body: unknown): Parsed<WebCreateGroupInput> {
  const b = (body ?? {}) as Record<string, unknown>;
  const id = s(b.id);
  if (!NEW_GROUP_RE.test(id)) return { ok: false, campo: "id" };
  const name = s(b.nombre).trim();
  if (!name || chars(name) > 120) return { ok: false, campo: "nombre" };
  const currency = s(b.divisa);
  if (!/^[A-Z]{3}$/.test(currency)) return { ok: false, campo: "divisa" };
  const displayName = s(b.miNombre).trim();
  if (!displayName || chars(displayName) > 80) return { ok: false, campo: "miNombre" };
  const out: WebCreateGroupInput = { id, name, currency, displayName };
  if (b.icono !== undefined) {
    if (!ICON_RE.test(s(b.icono))) return { ok: false, campo: "icono" };
    out.icon = s(b.icono);
  }
  if (b.color !== undefined) {
    if (!COLOR_RE.test(s(b.color))) return { ok: false, campo: "color" };
    out.color = s(b.color);
  }
  return { ok: true, value: out };
}

/** «Añadir persona» (GRU-46): los campos de un grupo nuevo, con el nombre de una persona y sin ícono que elegir. */
export function parseNewPerson(body: unknown): Parsed<WebCreatePersonInput> {
  const r = parseNewGroup({ ...((body ?? {}) as Record<string, unknown>), icono: undefined });
  if (!r.ok) return r;
  return chars(r.value.name) > 80 ? { ok: false, campo: "nombre" } : r;
}

/** Los ajustes del grupo: solo viaja lo que cambia. Sin ningún cambio, `campo: "cambios"`. */
export function parseGroupSettings(body: unknown): Parsed<WebUpdateGroupInput> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const out: WebUpdateGroupInput = { groupId };
  if (b.nombre !== undefined) {
    const name = s(b.nombre).trim();
    if (!name || chars(name) > 120) return { ok: false, campo: "nombre" };
    out.name = name;
  }
  if (b.icono !== undefined) {
    if (!ICON_RE.test(s(b.icono))) return { ok: false, campo: "icono" };
    out.icon = s(b.icono);
  }
  if (b.color !== undefined) {
    if (!COLOR_RE.test(s(b.color))) return { ok: false, campo: "color" };
    out.color = s(b.color);
  }
  if (b.divisa !== undefined) {
    if (!/^[A-Z]{3}$/.test(s(b.divisa))) return { ok: false, campo: "divisa" };
    out.currency = s(b.divisa);
  }
  if (b.archivado !== undefined) {
    if (typeof b.archivado !== "boolean") return { ok: false, campo: "archivado" };
    out.archived = b.archivado;
  }
  if (b.menosPagos !== undefined) {
    if (typeof b.menosPagos !== "boolean") return { ok: false, campo: "menosPagos" };
    out.simplifyDebts = b.menosPagos;
  }
  if (b.unaSolaMoneda !== undefined) {
    if (typeof b.unaSolaMoneda !== "boolean") return { ok: false, campo: "unaSolaMoneda" };
    out.singleCurrency = b.unaSolaMoneda;
  }
  if (b.reparto !== undefined) {
    if (!REPARTOS.includes(s(b.reparto) as (typeof REPARTOS)[number])) return { ok: false, campo: "reparto" };
    out.defaultSplit = s(b.reparto);
  }
  if (b.presupuesto !== undefined) {
    if (b.presupuesto !== null && !(n(b.presupuesto) > 0 && n(b.presupuesto) < 1e14)) return { ok: false, campo: "presupuesto" };
    out.budget = b.presupuesto as number | null;
  }
  if (Object.keys(out).length === 1) return { ok: false, campo: "cambios" };
  return { ok: true, value: out };
}

/** El formulario de «Editar gasto»: partes iguales (`participantes`) o `partes`, con su modo si se tocó el reparto. */
export function parseExpenseEdit(body: unknown): Parsed<WebEditExpenseInput> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const id = s(b.id).toLowerCase();
  if (!UUID_RE.test(id)) return { ok: false, campo: "id" };
  const editId = s(b.edicion).toLowerCase();
  if (!UUID_RE.test(editId)) return { ok: false, campo: "edicion" };
  const description = s(b.descripcion).trim();
  if (!description || description.length > 120) return { ok: false, campo: "descripcion" };
  const amount = n(b.importe);
  if (!(amount > 0)) return { ok: false, campo: "importe" };
  const currency = s(b.divisa);
  if (!/^[A-Z]{3}$/.test(currency)) return { ok: false, campo: "divisa" };
  const paidBy = s(b.pagadoPor);
  if (!KEY_RE.test(paidBy)) return { ok: false, campo: "pagadoPor" };
  const date = s(b.fecha);
  if (!date || !Number.isFinite(Date.parse(date))) return { ok: false, campo: "fecha" };
  const category = b.categoria === undefined || b.categoria === null ? b.categoria : (nombreDeCategoria(b.categoria) ?? false);
  if (category === false) return { ok: false, campo: "categoria" };
  const base = { groupId, id, editId, description, amount, currency, paidBy, date, ...(category === undefined ? {} : { category }) };
  if (Array.isArray(b.partes)) {
    const parts = partesDe(b.partes, amount);
    if (!parts) return { ok: false, campo: "partes" };
    const split = b.reparto === undefined ? undefined : modoDePartes(b.reparto);
    if (split === null) return { ok: false, campo: "reparto" };
    return { ok: true, value: { ...base, parts, ...(split ? { split } : {}) } };
  }
  const participants = Array.isArray(b.participantes) ? b.participantes.map(s) : [];
  if (participants.length === 0 || participants.length > 50 || participants.some((p) => !KEY_RE.test(p))) return { ok: false, campo: "participantes" };
  return { ok: true, value: { ...base, participants } };
}

/** Un gasto o un pago por su id (borrar). */
export function parseRowRef(body: unknown): Parsed<WebRowRef> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const id = s(b.id).toLowerCase();
  if (!UUID_RE.test(id)) return { ok: false, campo: "id" };
  return { ok: true, value: { groupId, id } };
}

/** Un miembro por su clave (aprobar, quitar). */
export function parseMember(body: unknown): Parsed<WebMemberInput> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const memberKey = s(b.clave);
  if (!KEY_RE.test(memberKey)) return { ok: false, campo: "clave" };
  return { ok: true, value: { groupId, memberKey } };
}

/** Mi nombre en el grupo. */
export function parseMyName(body: unknown): Parsed<{ groupId: string; name: string }> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const name = s(b.nombre).trim();
  if (!name || chars(name) > 80) return { ok: false, campo: "nombre" };
  return { ok: true, value: { groupId, name } };
}

/** Un enlace de invitación del grupo (revocar). */
export function parseInviteRef(body: unknown): Parsed<{ groupId: string; token: string }> {
  const b = (body ?? {}) as Record<string, unknown>;
  const groupId = s(b.grupo);
  if (!GROUP_ID_RE.test(groupId)) return { ok: false, campo: "grupo" };
  const token = s(b.enlace);
  if (!INVITE_RE.test(token)) return { ok: false, campo: "enlace" };
  return { ok: true, value: { groupId, token } };
}

/** El motivo de un «no permitido», en el vocabulario de la página. */
const MOTIVOS: Record<string, string> = {
  archived: "archivado",
  invite: "invitar",
  admin: "admin",
  locked: "bloqueado",
  opening: "saldo_inicial",
  owner: "dueno",
  self: "tu_mismo",
  status: "estado",
  record: "registro",
  owner_only: "solo_dueno",
  single_currency: "una_moneda",
  debts: "deudas",
  opening_pair: "saldo_repetido",
  opening_locked: "saldo_bloqueado",
  last_admin: "ultimo_admin",
  no_account: "sin_cuenta",
  person: "persona",
  lender: "quien_presto",
};

/** Del error del gateway a la respuesta de la web: estado HTTP y cuerpo. `campo` traduce el detalle del gateway. */
export function writeErrorResponse(r: { error: WebWriteError; detail?: string }): { status: number; body: Record<string, unknown> } {
  const campo: Record<string, string> = {
    description: "descripcion",
    amount: "importe",
    currency: "divisa",
    paidBy: "pagadoPor",
    participants: "participantes",
    members: "personas",
    date: "fecha",
    note: "nota",
    id: "id",
    group: "grupo",
    name: "nombre",
    displayName: "miNombre",
    icon: "icono",
    color: "color",
    archived: "archivado",
    editId: "edicion",
    parts: "partes",
    member: "clave",
    token: "enlace",
    fields: "cambios",
    record: "registro",
    simplifyDebts: "menosPagos",
    singleCurrency: "unaSolaMoneda",
    defaultSplit: "reparto",
    budget: "presupuesto",
    consent: "acepto",
    role: "admin",
    split: "reparto",
    category: "categoria",
    dueDate: "para",
  };
  switch (r.error) {
    case "invalid":
      return { status: 400, body: { error: "entrada", campo: campo[r.detail ?? ""] ?? "otro" } };
    case "not_found":
      return { status: 404, body: { error: "no_existe" } };
    case "not_allowed":
      return { status: 403, body: { error: "no_permitido", motivo: MOTIVOS[r.detail ?? ""] ?? "miembro" } };
    case "conflict":
      return { status: 409, body: { error: "conflicto" } };
    case "rate":
      return { status: 429, body: { error: "limite" } };
    case "disabled":
    case "groups_off":
      return { status: 409, body: { error: "escritura_apagada" } };
    default:
      return { status: 503, body: { error: "grupos_no_disponible", motivo: r.error } };
  }
}

// ─── Dividir una boleta (paridad 4/9, YAL-585) ────────────────────────────────────────────────────────────────────

/**
 * El reparto de una boleta ítem por ítem, sin IA: el de `ReceiptSplitLogic.shares` de la app, en céntimos enteros. Lo usan
 * la página (`DividirBoleta.tsx`, para enseñar cuánto le toca a cada quien) y nadie más: el Worker solo recibe las cuotas
 * ya calculadas y comprueba que sumen el total (`parseExactExpense`).
 *
 * Las reglas, como en la app (las fijan `test/paridad/dividir-boleta.test.ts`):
 * - Un consumo va a partes iguales entre sus asignados; sin asignados, entre todos (`ReceiptEveryone.allPeople` en
 *   «Dividir una boleta»; en Grupos, los que comen: `diners`). El céntimo que sobra ROTA: va a quien menos céntimos de
 *   más lleva en la boleta y, en empate, al primero.
 * - Propina, servicio e impuesto: fuera (por defecto, como decidió Jürgen el 2026-11-05), en proporción a lo consumido
 *   (mayor resto), a partes iguales entre los que comen, o solo entre unas personas.
 * - Un descuento resta con las mismas reglas. Un total que no es positivo, o alguien en negativo, no se reparte.
 */
export type TipoDeLinea = "item" | "tip" | "tax" | "service" | "discount";
export const TIPOS_DE_LINEA: readonly TipoDeLinea[] = ["item", "tip", "tax", "service", "discount"];
export type RepartoDeExtra = "fuera" | "proporcional" | "igual" | "personas";
/**
 * Un consumo que no va a partes iguales (`ReceiptLineSplit` de la app). `valores`, siempre enteros y por clave de persona:
 * porciones, centésimas de punto (10 000 = 100 %) o céntimos. Quien no tiene valor cuenta una porción, o 0 en % y monto.
 */
export type ModoDeDivision = "porciones" | "porcentaje" | "monto";
export interface DivisionDeLinea {
  modo: ModoDeDivision;
  valores: Record<string, number>;
}
export const CIEN_POR_CIENTO = 10_000;
export const PORCIONES_MAX = 9;

/** Entre quiénes va lo que nadie tiene asignado: `todos` en «Dividir una boleta», `comensales` en Grupos. */
export type Entre = "todos" | "comensales";

export interface LineaDeBoleta {
  descripcion: string;
  /** Siempre en positivo; un descuento resta por su tipo. */
  importe: number;
  tipo: TipoDeLinea;
  /** Claves de persona. En consumo, vacío = entre todos; en un extra, solo cuenta con `reparto: "personas"`. */
  personas: string[];
  /** Solo para extras. */
  reparto: RepartoDeExtra;
  /** Solo para extras: el importe es este % de lo consumido y se rehace cuando cambia (`rehacerPorcentajes`). */
  porcentaje?: number;
  /** Solo para consumo con asignados: cómo se parte entre ellos. Sin él, a partes iguales. */
  division?: DivisionDeLinea;
  /** Solo para consumo sin asignados: se dijo o se eligió «entre todos» (en Grupos, todo el grupo y no solo los que comen). */
  todos?: boolean;
}

export const esExtra = (t: TipoDeLinea) => t !== "item";

/** De un importe a céntimos enteros (sin el error de coma flotante de `x * 100`). */
export function centimos(importe: number): number {
  return Math.round(Math.abs(importe) * 100 + Number.EPSILON);
}

const cuenta = (l: LineaDeBoleta) => !esExtra(l.tipo) || l.reparto !== "fuera";
const conSigno = (l: LineaDeBoleta) => (l.tipo === "discount" ? -centimos(l.importe) : centimos(l.importe));

/** Lo que suma la boleta: el consumo y los extras incluidos (un descuento resta). En céntimos. */
export function totalDeBoleta(lineas: readonly LineaDeBoleta[]): number {
  return lineas.filter(cuenta).reduce((s, l) => s + conSigno(l), 0);
}

/** Lo consumido (las líneas que no son extras), en céntimos: la base de una propina en %. */
export function consumoDeBoleta(lineas: readonly LineaDeBoleta[]): number {
  return lineas.filter((l) => !esExtra(l.tipo)).reduce((s, l) => s + centimos(l.importe), 0);
}

/** `total` céntimos en `partes` trozos que difieren como mucho en uno; los de más, a los primeros. */
export function partesIguales(total: number, partes: number): number[] {
  if (partes <= 0) return [];
  const m = Math.abs(total);
  const base = Math.floor(m / partes);
  const resto = m - base * partes;
  const out = Array.from({ length: partes }, (_, i) => base + (i < resto ? 1 : 0));
  return total < 0 ? out.map((x) => -x) : out;
}

/** Como `partesIguales`, pero el céntimo que sobra rota a lo largo de la boleta (`sobras` se actualiza). */
export function partesQueRotan(total: number, ids: readonly string[], sobras: Map<string, number>): number[] {
  if (!(total > 0) || ids.length === 0) return partesIguales(total, ids.length);
  const base = Math.floor(total / ids.length);
  const resto = total - base * ids.length;
  const out = ids.map(() => base);
  const orden = ids
    .map((_, i) => i)
    .sort((a, b) => {
      const x = sobras.get(ids[a]!) ?? 0;
      const y = sobras.get(ids[b]!) ?? 0;
      return x === y ? a - b : x - y;
    });
  for (const i of orden.slice(0, resto)) {
    out[i]! += 1;
    sobras.set(ids[i]!, (sobras.get(ids[i]!) ?? 0) + 1);
  }
  return out;
}

/** `total` céntimos en proporción a `pesos` por el mayor resto (en enteros: sin coma flotante). Sin pesos, iguales. */
export function partesProporcionales(total: number, pesos: readonly number[]): number[] {
  const suma = pesos.reduce((s, p) => s + p, 0);
  if (suma <= 0) return partesIguales(total, pesos.length);
  const m = Math.abs(total);
  const out = pesos.map((p) => Math.floor((m * p) / suma));
  const restos = pesos.map((p) => (m * p) % suma);
  const faltan = m - out.reduce((s, x) => s + x, 0);
  const orden = pesos.map((_, i) => i).sort((a, b) => (restos[a] === restos[b] ? a - b : restos[b]! - restos[a]!));
  for (const i of orden.slice(0, faltan)) out[i]! += 1;
  return total < 0 ? out.map((x) => -x) : out;
}

/** Quiénes comen: con `todos` (o una línea dicha «entre todos»), todas las personas; si no, los asignados a algún consumo. */
export function comensales(lineas: readonly LineaDeBoleta[], personas: readonly string[], entre: Entre): string[] {
  if (entre === "todos" || lineas.some((l) => !esExtra(l.tipo) && l.personas.length === 0 && l.todos)) return [...personas];
  const nombradas = new Set(lineas.filter((l) => !esExtra(l.tipo)).flatMap((l) => l.personas));
  const orden = personas.filter((p) => nombradas.has(p));
  return orden.length ? orden : [...personas];
}

/** Lo que pesa una persona en un reparto que no es igual. */
export const pesoEnDivision = (d: DivisionDeLinea, persona: string) => Math.max(0, d.valores[persona] ?? (d.modo === "porciones" ? 1 : 0));

/**
 * `total` céntimos según `pesos`, en enteros (`ReceiptSplitLogic.weightedSplit`): los céntimos que faltan van a quien más
 * fracción perdió y, en empate, a quien menos céntimos de más lleva en la boleta. Un peso 0 no recibe nada; todos a 0,
 * partes iguales.
 */
export function partesConPeso(total: number, ids: readonly string[], pesos: readonly number[], sobras: Map<string, number>): number[] {
  const suma = pesos.reduce((s, p) => s + p, 0);
  if (!(total > 0) || ids.length === 0 || suma <= 0) return partesQueRotan(total, ids, sobras);
  const out = pesos.map((p) => Math.floor((total * p) / suma));
  const restos = pesos.map((p) => (total * p) % suma);
  const faltan = total - out.reduce((s, x) => s + x, 0);
  const orden = ids
    .map((_, i) => i)
    .filter((i) => pesos[i]! > 0)
    .sort((a, b) => restos[b]! - restos[a]! || (sobras.get(ids[a]!) ?? 0) - (sobras.get(ids[b]!) ?? 0) || a - b);
  for (const i of orden.slice(0, faltan)) {
    out[i]! += 1;
    sobras.set(ids[i]!, (sobras.get(ids[i]!) ?? 0) + 1);
  }
  return out;
}

/** Lo que le toca a una persona de una línea. `linea` es su posición en la boleta; `entre`, entre cuántos se partió. */
export interface ParteDeLinea {
  linea: number;
  centimos: number;
  entre: number;
}

/** Quiénes pagan cada línea y cuánto, línea por línea: de aquí salen el reparto, el detalle por persona y la imagen. */
export function desgloseDeBoleta(
  lineas: readonly LineaDeBoleta[],
  personas: readonly string[],
  entre: Entre = "todos",
): { porPersona: Map<string, ParteDeLinea[]>; quienes: string[][] } {
  const mesa = comensales(lineas, personas, entre);
  const consumido = new Map<string, number>();
  const sobras = new Map<string, number>();
  const porPersona = new Map<string, ParteDeLinea[]>(personas.map((p) => [p, []]));
  const quienes: string[][] = lineas.map(() => []);
  const anota = (i: number, ids: string[], partes: number[]) => {
    quienes[i] = ids;
    partes.forEach((c, k) => (c === 0 ? null : porPersona.get(ids[k]!)!.push({ linea: i, centimos: c, entre: ids.length })));
  };
  lineas.forEach((l, i) => {
    if (esExtra(l.tipo)) return;
    const asignados = personas.filter((p) => l.personas.includes(p));
    const ids = asignados.length ? asignados : l.todos && entre === "comensales" ? [...personas] : mesa;
    const d = asignados.length ? l.division : undefined;
    const partes = d
      ? partesConPeso(
          centimos(l.importe),
          ids,
          ids.map((p) => pesoEnDivision(d, p)),
          sobras,
        )
      : partesQueRotan(centimos(l.importe), ids, sobras);
    partes.forEach((c, k) => consumido.set(ids[k]!, (consumido.get(ids[k]!) ?? 0) + c));
    anota(i, ids, partes);
  });
  lineas.forEach((l, i) => {
    if (!esExtra(l.tipo) || l.reparto === "fuera") return;
    const valor = conSigno(l);
    if (l.reparto === "proporcional")
      return anota(
        i,
        mesa,
        partesProporcionales(
          valor,
          mesa.map((p) => consumido.get(p) ?? 0),
        ),
      );
    const ids = l.reparto === "igual" ? mesa : personas.filter((p) => l.personas.includes(p));
    anota(i, ids, partesQueRotan(valor, ids, sobras));
  });
  return { porPersona, quienes };
}

/**
 * Cuánto le toca a cada persona, en céntimos y en el orden de `personas`, sin las que quedan a cero. La suma es SIEMPRE
 * `totalDeBoleta`. `null`: no hay nada que repartir (total no positivo) o alguien queda en negativo (un descuento mayor que
 * lo suyo), que un gasto no admite.
 */
export function repartoDeBoleta(
  lineas: readonly LineaDeBoleta[],
  personas: readonly string[],
  entre: Entre = "todos",
): { persona: string; centimos: number }[] | null {
  if (personas.length === 0 || totalDeBoleta(lineas) <= 0) return null;
  const { porPersona } = desgloseDeBoleta(lineas, personas, entre);
  const out = personas.map((p) => ({ persona: p, centimos: porPersona.get(p)!.reduce((s, x) => s + x.centimos, 0) })).filter((x) => x.centimos !== 0);
  return out.some((x) => x.centimos < 0) ? null : out;
}

/**
 * Lo que falta (positivo) o sobra (negativo) para que lo escrito en un reparto por % o por monto cuadre, en la unidad de sus
 * valores. 0: cuadra. Las porciones reparten siempre la línea entera; solo fallan si ninguna persona tiene alguna.
 */
export function faltaEnDivision(l: LineaDeBoleta): number {
  if (!l.division || esExtra(l.tipo) || l.personas.length === 0) return 0;
  const suma = l.personas.reduce((s, p) => s + pesoEnDivision(l.division!, p), 0);
  if (l.division.modo === "porciones") return suma > 0 ? 0 : 1;
  return (l.division.modo === "porcentaje" ? CIEN_POR_CIENTO : centimos(l.importe)) - suma;
}

/** «Repartir lo que falta»: a partes iguales entre quienes no tienen valor (`fillingEmpty`). Sin vacíos, la línea igual. */
export function completarDivision(l: LineaDeBoleta): LineaDeBoleta {
  const falta = faltaEnDivision(l);
  if (!l.division || l.division.modo === "porciones" || falta <= 0) return l;
  const vacios = l.personas.filter((p) => pesoEnDivision(l.division!, p) === 0);
  if (vacios.length === 0) return l;
  const partes = partesIguales(falta, vacios.length);
  return { ...l, division: { ...l.division, valores: { ...l.division.valores, ...Object.fromEntries(vacios.map((p, i) => [p, partes[i]!])) } } };
}

/** Rehace las propinas y los servicios en %: 10 % de 100 son 10, y al quitar un plato de 40, 6. */
export function rehacerPorcentajes<L extends LineaDeBoleta>(lineas: readonly L[]): L[] {
  return lineas.map((l) => (esExtra(l.tipo) && l.porcentaje !== undefined ? { ...l, importe: recargo(lineas, l.porcentaje) } : l));
}

/** Una propina o un servicio que no venía en la boleta: `porcentaje` % del consumo, redondeado al céntimo. */
export function recargo(lineas: readonly LineaDeBoleta[], porcentaje: number): number {
  return Math.round((consumoDeBoleta(lineas) * porcentaje) / 100) / 100;
}

// ─── El gasto de grupo con cuotas exactas ──────────────────────────────────────────────────────────────────────────

/**
 * `POST /api/grupos/gasto-exacto`: un gasto de grupo con lo que le toca a cada persona. Es el «Nuevo gasto» con cuotas
 * exactas de la app (`ReceiptSplitLogic.template`, `splitType: .exact`).
 *
 * Desde YAL-597 se escribe como en el iPhone: UN gasto con reparto exacto (`addExpense` con `parts`, `escribirGastoExacto`).
 *
 * El camino viejo queda de respaldo, para que el orden de despliegue no rompa nada: si el gateway todavía no conoce el
 * reparto exacto, el Worker lo escribe con el reparto igual, SIN perder un céntimo, en el menor número de gastos. Las
 * personas con la misma cuota van juntas en un gasto si el reparto igual del gateway (`equalSplit`, el mismo de
 * `shared-core`) les da exactamente esa cuota; si no, cada una en el suyo. Con todas iguales, es UN gasto normal.
 * Cada gasto lleva un id derivado del de la página (`idDeParte`), así que un reenvío no duplica ninguno.
 */
export interface WebExactExpenseInput {
  groupId: string;
  id: string;
  description: string;
  /** El total, en céntimos: la suma exacta de `shares`. */
  totalCents: number;
  currency: string;
  paidBy: string;
  date: string;
  /** Cuota de cada persona, en céntimos y en el orden en que se enseña. */
  shares: { member: string; cents: number }[];
}

/** El formulario del gasto con cuotas exactas. Las cuotas tienen que sumar el importe al céntimo. */
export function parseExactExpense(body: unknown): Parsed<WebExactExpenseInput> {
  const base = parseEqualExpense({
    ...((body ?? {}) as Record<string, unknown>),
    participantes: ["x"],
  });
  if (!base.ok) return base;
  const b = (body ?? {}) as Record<string, unknown>;
  const raw = Array.isArray(b.cuotas) ? b.cuotas : [];
  if (raw.length === 0 || raw.length > 50) return { ok: false, campo: "cuotas" };
  const shares: { member: string; cents: number }[] = [];
  for (const c of raw) {
    const o = (c ?? {}) as Record<string, unknown>;
    const member = s(o.persona);
    const importe = n(o.importe);
    if (!KEY_RE.test(member) || !(importe > 0) || Math.abs(importe * 100 - Math.round(importe * 100)) > 1e-6) return { ok: false, campo: "cuotas" };
    shares.push({ member, cents: centimos(importe) });
  }
  if (new Set(shares.map((x) => x.member)).size !== shares.length) return { ok: false, campo: "cuotas" };
  const totalCents = centimos(base.value.amount);
  if (Math.abs(base.value.amount * 100 - totalCents) > 1e-6) return { ok: false, campo: "importe" };
  if (shares.reduce((t, x) => t + x.cents, 0) !== totalCents) return { ok: false, campo: "suma" };
  const { groupId, id, description, currency, paidBy, date } = base.value;
  return {
    ok: true,
    value: {
      groupId,
      id,
      description,
      totalCents,
      currency,
      paidBy,
      date,
      shares,
    },
  };
}

/** Un id derivado (uuid v4 con forma) para la parte `i` del gasto `base`: estable, así un reenvío es «ya estaba». */
export async function idDeParte(base: string, i: number): Promise<string> {
  if (i === 0) return base;
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`${base}#${i}`)));
  h[6] = (h[6]! & 0x0f) | 0x40;
  h[8] = (h[8]! & 0x3f) | 0x80;
  const x = [...h.slice(0, 16)].map((v) => v.toString(16).padStart(2, "0")).join("");
  return `${x.slice(0, 8)}-${x.slice(8, 12)}-${x.slice(12, 16)}-${x.slice(16, 20)}-${x.slice(20, 32)}`;
}

/**
 * Cómo se escriben unas cuotas con el reparto igual del gateway: las personas con la misma cuota van juntas si `reparto`
 * (el `equalSplit` de `shared-core`, el mismo del gateway) les da exactamente esa cuota; si no, cada una en su gasto.
 */
export function gruposDeCuotas(
  shares: readonly { member: string; cents: number }[],
  reparto: (total: number, participantes: readonly string[]) => { member: string; amount: number }[] | null,
): { cents: number; members: string[] }[] {
  const porCuota = new Map<number, string[]>();
  for (const sh of shares) porCuota.set(sh.cents, [...(porCuota.get(sh.cents) ?? []), sh.member]);
  const grupos: { cents: number; members: string[] }[] = [];
  for (const [cents, members] of porCuota) {
    const partes = reparto((cents * members.length) / 100, members);
    const exacto = !!partes && partes.length === members.length && partes.every((p) => centimos(p.amount) === cents);
    if (exacto) grupos.push({ cents: cents * members.length, members });
    else for (const m of members) grupos.push({ cents, members: [m] });
  }
  return grupos;
}

/**
 * Las cuotas exactas como gastos de reparto igual del gateway (`gruposDeCuotas`). La suma de los importes es el total
 * exacto, y cada persona recibe en total exactamente su cuota. `app.ts` pasa `equalSplit`.
 */
export async function gastosDeCuotas(
  input: WebExactExpenseInput,
  reparto: (total: number, participantes: readonly string[]) => { member: string; amount: number }[] | null,
): Promise<WebExpenseInput[]> {
  const grupos = gruposDeCuotas(input.shares, reparto);
  const n = grupos.length;
  const out: WebExpenseInput[] = [];
  for (let i = 0; i < n; i++) {
    const g = grupos[i]!;
    const sufijo = n > 1 ? ` (${i + 1}/${n})` : "";
    out.push({
      groupId: input.groupId,
      id: await idDeParte(input.id, i),
      description: input.description.slice(0, 120 - sufijo.length).trimEnd() + sufijo,
      amount: g.cents / 100,
      currency: input.currency,
      paidBy: input.paidBy,
      date: input.date,
      participants: g.members,
    });
  }
  return out;
}

/** Las cuotas como UN gasto con reparto exacto del gateway (YAL-597): mismo id y descripción, la parte de cada uno tal cual. */
export function gastoExacto(input: WebExactExpenseInput): WebExactExpenseCall {
  return {
    groupId: input.groupId,
    id: input.id,
    description: input.description,
    amount: input.totalCents / 100,
    currency: input.currency,
    paidBy: input.paidBy,
    date: input.date,
    parts: input.shares.map((x) => ({ member: x.member, amount: x.cents / 100 })),
  };
}

/**
 * ¿Es la respuesta de un gateway anterior a YAL-597? No conoce `parts` y, como el gasto exacto va sin `participants`,
 * responde `invalid`/`participants` antes de escribir nada. Uno nuevo nunca da ese detalle con `parts` (el suyo es `parts`).
 */
export function gatewaySinRepartoExacto(r: WebWriteResult): boolean {
  return !r.ok && r.error === "invalid" && r.detail === "participants";
}

/**
 * Escribe las cuotas exactas: primero como UN gasto con reparto exacto; si el gateway todavía no lo acepta, como varios
 * gastos de reparto igual (`gastosDeCuotas`), en orden, parando en el primero que falle. Un reenvío con el mismo id es
 * «ya estaba» en los que entraron. `app.ts` pasa `equalSplit`.
 */
export async function escribirGastoExacto(
  addExpense: GroupsWriterBinding["addExpense"],
  token: string,
  input: WebExactExpenseInput,
  reparto: (total: number, participantes: readonly string[]) => { member: string; amount: number }[] | null,
): Promise<WebWriteResult> {
  const uno = await addExpense(token, gastoExacto(input));
  if (!gatewaySinRepartoExacto(uno)) return uno;
  let nuevo = false;
  for (const g of await gastosDeCuotas(input, reparto)) {
    const r = await addExpense(token, g);
    if (!r.ok) return r;
    if (r.status === "applied") nuevo = true;
  }
  return { ok: true, status: nuevo ? "applied" : "already" };
}

/**
 * Una línea como la lee la IA (`LineaLeida` de `ia.ts`, misma forma). No se importa de allí: este módulo también lo carga la
 * página, y `ia.ts` arrastra los tipos del Worker.
 */
export interface LineaLeida {
  descripcion: string;
  importe: number;
  tipo: TipoDeLinea;
  personas: string[];
  reparto: "igual" | "proporcional" | null;
}

export { personasDeLinea, plegarNombre, type PersonaDeBoleta } from "./nombresDeBoleta";

// ── Quién es quién: lo decide la página, no la IA (`DividirBoleta.tsx`, con `nombresDeBoleta.ts`) ──

/**
 * De la boleta leída a las líneas de la revisión (`ReceiptSplitDraftLogic.draft`). Un extra que la frase menciona entra
 * («Dividir una boleta»: `incluirDichos`); en Grupos todos los extras nacen sin incluir (Jürgen, 2026-11-05).
 */
export function lineasDeBoleta(
  leidas: readonly LineaLeida[],
  personas: readonly PersonaDeBoleta[],
  incluirDichos: boolean,
): { lineas: LineaDeBoleta[]; sinCasar: string[] } {
  const sinCasar: string[] = [];
  const anota = (xs: string[]) => xs.forEach((x) => (sinCasar.includes(x) ? null : sinCasar.push(x)));
  const lineas = leidas.map((l): LineaDeBoleta => {
    const base = {
      descripcion: l.descripcion,
      importe: l.importe,
      tipo: l.tipo as TipoDeLinea,
    };
    if (!esExtra(base.tipo)) {
      const m = personasDeLinea(l.personas, personas);
      anota(m.sinCasar);
      const revisar = m.sinCasar.length > 0;
      return {
        ...base,
        personas: revisar ? [] : m.claves,
        reparto: "fuera",
        todos: !revisar && m.claves.length === 0 && m.todos,
      };
    }
    if (!incluirDichos) return { ...base, personas: [], reparto: "fuera" };
    const dicho = base.tipo === "discount" ? null : l.reparto;
    if (l.personas.length === 0 && !dicho) return { ...base, personas: [], reparto: "fuera" };
    const todos: RepartoDeExtra = dicho === "igual" ? "igual" : "proporcional";
    if (l.personas.length === 0) return { ...base, personas: [], reparto: todos };
    const m = personasDeLinea(l.personas, personas);
    anota(m.sinCasar);
    if (m.todos || m.claves.length === 0 || m.sinCasar.length > 0) return { ...base, personas: [], reparto: todos };
    return { ...base, personas: m.claves, reparto: "personas" };
  });
  return { lineas, sinCasar };
}

/**
 * Lo que suman las líneas leídas, en céntimos, para compararlo con el total impreso (`ReceiptSplitLogic.readTotal(_:against:)`):
 * si quitar alguna propina o servicio (hasta 4) deja la suma igual al impreso, era un cargo que pidió la frase y no avisa.
 */
export function sumaLeida(lineas: readonly LineaDeBoleta[], impreso: number | null): number {
  const conSigno = (l: LineaDeBoleta) => (l.tipo === "discount" ? -centimos(l.importe) : centimos(l.importe));
  const todo = lineas.reduce((s, l) => s + conSigno(l), 0);
  if (impreso === null) return todo;
  const meta = centimos(impreso);
  const cargos = lineas.filter((l) => l.tipo === "tip" || l.tipo === "service").map(conSigno);
  if (todo === meta || cargos.length === 0 || cargos.length > 4) return todo;
  for (let m = 1; m < 1 << cargos.length; m++) {
    const quitado = cargos.reduce((s, c, i) => (m & (1 << i) ? s + c : s), 0);
    if (todo - quitado === meta) return meta;
  }
  return todo;
}
