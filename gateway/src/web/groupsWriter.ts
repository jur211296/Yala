/**
 * Escritura de Grupos para Yala web (lote 3, opción A de Jürgen del 14-nov; en producción desde el 16-nov): la entrada interna
 * `WebGroupsWriter` (src/worker.ts) llama a esto con el token de la web.
 *
 * Lo que sustituye a App Attest, que un navegador no puede dar (la opción A lo enumeró así):
 * - Entrar en la web pide la verificación anti-bots, y su sesión se cierra desde el iPhone.
 * - Un rol propio: solo un token `yala_web` (web3_02) pasa por aquí. Ese rol solo puede llamar a
 *   `web_add_group_expense`, `web_add_group_settlement` (AÑADIR un gasto con sus cuotas o un pago, nuevos, en un grupo
 *   donde es miembro activo; las comprobaciones viven también en la base) y `create_group_invite`; nada de editar ni
 *   borrar. El de la app (`authenticated`) no entra por aquí: se saltaría App Attest.
 * - Una lista CERRADA de operaciones, que arma el gateway, no el cliente: añadir un gasto (reparto igual o la parte de cada
 *   miembro, con su tipo de reparto y su categoría), apuntar un pago, crear un enlace y las de gestión de más abajo. La web
 *   nunca manda un delta.
 * - Un límite por cuenta (`web_groups_write`, cubo `webw:<sub>`), que se aplica también en `observe`.
 *
 * Invariantes, espejo de `/groups/push`: el JWT se reenvía TAL CUAL a PostgREST (la RLS decide; JAMÁS service_role) y la
 * llave de Grupos solo cifra aquí. Las reglas son las de la app: el reparto igual de `GroupSplitCalculator` y quién
 * confirma un pago de `SettlementSaldar23Logic`. Los demás miembros reciben el aviso push de siempre.
 *
 * Quién es quién: la web habla con `member_key` (lo que enseña el detalle), pero las filas se escriben con el id con el
 * que la app nombra a cada miembro (`appMemberRef`, `shared-core/src/logic/groupMemberRef.ts`). Con la clave cruda, el
 * iPhone pintaba «? pagó» y el grupo ganaba dos personas fantasma (barrido final de 2.3, 15-nov). La base solo acepta
 * esa forma (`web_group_active_member`, web3_02).
 *
 * Reintentos: los ids los manda la web (uno por formulario abierto). Cada operación es una transacción en la base: un fallo
 * no deja nada escrito, y un reenvío de lo que ya entró devuelve `already` sin tocar nada.
 */
import type { Env } from "../env";
import { callRpc, verifyUserToken } from "../sync/userauth";
import { parseRolloutPercent } from "../config";
import { withinHardLimit } from "../ratelimit";
import { serverCanary } from "../serverCanary";
import { fanOutGroupPush } from "../groups/routes";
import type { GroupNoticeAlert, GroupPushNoticeRow } from "../groups/notice";
import { composeGroupNotice } from "../groups/notice";
import type { GroupSyncDelta } from "../groups/types";
import type { SyncDeltaResult } from "../sync/types";
import { nestFieldsByUnit, validateUpsertShape } from "../groups/manifest";
import { readGroupsForWeb, type Row, type WebGroupRows } from "./groupsReader";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { enOrden, equalSplit, ordenDeReparto } from "../../../shared-core/src/logic/groupSplit";
import type { ModoDeReparto } from "../../../shared-core/src/logic/groupSplitModes";
import { appMemberRef, memberRefResolver } from "../../../shared-core/src/logic/groupMemberRef";

export const WEB_WRITER_ROLE = "yala_web";
export const WEB_WRITE_BUCKET = (sub: string) => `webw:${sub}`;
const MAX_DESCRIPTION = 120;
const MAX_NOTE = 300;
const MAX_AMOUNT = 1_000_000_000;
const MAX_PARTICIPANTS = 50;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const CURRENCY_RE = /^[A-Z]{3}$/;
/** Invitaciones de la web: 7 días, como mucho 20 usos. */
const INVITE_TTL_SECONDS = 7 * 24 * 3600;
const INVITE_MAX_USES = 20;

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
  /** uuid en minúsculas, uno por envío: es el `sync_id` del gasto. */
  id: string;
  description: string;
  amount: number;
  currency: string;
  paidBy: string;
  /** Instante ISO del gasto. */
  date: string;
  /** Reparto igual entre estas claves, en el orden en que se reparten los céntimos que sobran… */
  participants?: string[];
  /**
   * …o la parte exacta de cada miembro, que suma el importe al céntimo (YAL-597: dividir una boleta en la web, como el
   * «Desde un recibo» del iPhone, `splitType: .exact`). Con `parts`, `participants` no se mira.
   *
   * Compatibilidad: un gateway anterior a YAL-597 no conoce `parts` y, sin `participants`, responde `invalid` con detalle
   * `participants` sin escribir nada. La web lee eso como «este gateway aún no reparte exacto» y vuelve a su camino viejo.
   */
  parts?: { member: string; amount: number }[];
  /** Con `parts`, cómo se repartió (YAL-853): la app guarda el importe de cada uno y esta palabra. Sin ella, `exact`. */
  split?: PartsSplit;
  /** La subcategoría, como la nombra la app (`SplitExpense.subcategoryName`). */
  category?: string;
}

/** Los repartos que llegan con el importe de cada persona ya calculado. */
export type PartsSplit = Exclude<ModoDeReparto, "equal">;

/**
 * Un gasto que ya está en tus registros pasa al grupo (YAL-850): el mismo monto, moneda e instante del registro y pagado por ti;
 * por eso no trae `paidBy`. La base comprueba que coincida (`web_move_record_to_group`, web9_10).
 */
export interface WebMoveRecordInput extends Omit<WebExpenseInput, "paidBy"> {
  /** El `sync_id` del registro. */
  record: string;
  /** La subcategoría del registro, como la nombra la app (`SplitExpense.subcategoryName`). */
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

/** «Le presté» y «Me prestó» (YAL-857): un pago entre tú y la persona con la marca de préstamo. `dueDate`: para cuándo. */
export interface WebLoanInput extends WebSettlementInput {
  dueDate?: string;
}

/** «Fecha para devolver». `null` la quita. */
export interface WebLoanDateInput {
  groupId: string;
  id: string;
  dueDate: string | null;
}

/** Lo que el Worker deja corriendo después de responder (el aviso push). */
export type Defer = (p: Promise<unknown>) => void;

interface Ctx {
  sub: string;
  token: string;
  key: string;
  group: WebGroupRows;
  me: Row;
}

function decodeClaims(token: string): Record<string, unknown> | null {
  const part = token.split(".")[1];
  if (!part) return null;
  try {
    const b64 = part.replace(/-/g, "+").replace(/_/g, "/").padEnd(Math.ceil(part.length / 4) * 4, "=");
    return JSON.parse(atob(b64)) as Record<string, unknown>;
  } catch {
    return null;
  }
}

/** Reloj de versiones con el formato de la app (`HLC.description`): ISO con ms, contador hex de 4 y nodo hex de 16. */
export function webHlc(nowMs: number, node: string): string {
  return `${new Date(nowMs).toISOString()}-0000-${node}`;
}

function randomNode(): string {
  const b = crypto.getRandomValues(new Uint8Array(8));
  return [...b].map((x) => x.toString(16).padStart(2, "0")).join("");
}

/** El `sync_id` de la cuota de un miembro: sale del gasto, así un reintento no duplica cuotas. */
export async function shareId(expenseId: string, memberKey: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`yala-web-share|${expenseId}|${memberKey}`)));
  d[6] = (d[6]! & 0x0f) | 0x40;
  d[8] = (d[8]! & 0x3f) | 0x80;
  const h = [...d.slice(0, 16)].map((x) => x.toString(16).padStart(2, "0")).join("");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`;
}

function isAmount(n: unknown): n is number {
  return typeof n === "number" && Number.isFinite(n) && n > 0 && n <= MAX_AMOUNT && Math.abs(Math.round(n * 100) - n * 100) < 1e-6;
}

const DAY_MS = 24 * 3600 * 1000;

function parseInstant(s: unknown, nowMs: number): string | null {
  if (typeof s !== "string" || s.length > 40) return null;
  const t = Date.parse(s);
  if (!Number.isFinite(t)) return null;
  // Nada antes de 2000 ni más de un día en el futuro (el `cap_future_hlc` del servidor acota las versiones, no esto).
  if (t < Date.UTC(2000, 0, 1) || t > nowMs + DAY_MS) return null;
  return new Date(t).toISOString();
}

/** Una fecha acordada: va por delante, así que no la topa `parseInstant`. */
function parseDue(s: unknown, nowMs: number): string | null {
  const t = typeof s === "string" && s.length <= 40 ? Date.parse(s) : Number.NaN;
  return t >= Date.UTC(2000, 0, 1) && t <= nowMs + 50 * 366 * DAY_MS ? new Date(t).toISOString() : null;
}

const str = (v: unknown) => (typeof v === "string" ? v : "");
const activeMembers = (g: WebGroupRows) => g.members.filter((m) => m.status === "active" && m.deleted !== true);
/** Una de las 54 monedas de la app (`CurrencyCode`), la use ya el grupo o no (GRU-09), o la que tenga guardada una fila suya. */
function knownCurrency(g: WebGroupRows, currency: string): boolean {
  if (!CURRENCY_RE.test(currency)) return false;
  return Object.hasOwn(STATIC_RATES_PER_USD, currency) || [...g.expenses, ...g.settlements].some((r) => str(r.currency_code) === currency);
}
const isPartsSplit = (v: unknown): v is PartsSplit => v === "exact" || v === "percentage" || v === "shares";

export type Refused = { ok: false; error: WebWriteError; detail?: string };

/** Lo común a toda escritura: interruptores, llave, token firmado con el rol de la web y el límite por cuenta. */
export async function gate(env: Env, token: string, input: () => Refused | null = () => null): Promise<{ sub: string; key: string } | Refused> {
  if (env.WEB_GROUPS_WRITER !== "on") return { ok: false, error: "disabled" };
  if (parseRolloutPercent(env.GROUPS_BACKEND_ROLLOUT_PERCENT) <= 0) return { ok: false, error: "groups_off" };
  const key = env.GROUPS_ENC_KEY;
  if (!key) return { ok: false, error: "no_key" };
  // La forma de la entrada, antes de gastar una verificación de token en algo que se va a rechazar igual.
  const bad = input();
  if (bad) return bad;

  // Verificar ANTES de leer el claim: un `role` sin firma no vale nada.
  const user = await verifyUserToken(env, token);
  if (!user) return { ok: false, error: "token" };
  if (decodeClaims(token)?.role !== WEB_WRITER_ROLE) return { ok: false, error: "role" };

  if (env.RATE_LIMITER && !(await withinHardLimit(env, WEB_WRITE_BUCKET(user.sub), "web_groups_write"))) {
    serverCanary(env, "webGroupsWriteLimited");
    return { ok: false, error: "rate" };
  }
  return { sub: user.sub, key };
}

/**
 * La puerta de una escritura en un grupo: además de `gate`, el grupo existe, quien escribe es miembro activo y el grupo
 * no está archivado. `archivedOk` la abre en un grupo archivado: desarchivarlo y salir de él (paridad 5/9).
 */
async function open(env: Env, token: string, groupId: string, opts: { archivedOk?: boolean; hiddenOk?: boolean } = {}): Promise<Ctx | Refused> {
  const g0 = await gate(env, token, () =>
    typeof groupId !== "string" || groupId.length < 8 || groupId.length > 120 ? { ok: false, error: "invalid", detail: "group" } : null,
  );
  if (!("sub" in g0)) return g0;

  const snap = await readGroupsForWeb(env, token, groupId);
  if (!snap.ok) return { ok: false, error: snap.error === "role" ? "role" : snap.error === "token" ? "token" : "upstream" };
  const group = snap.groups.find((g) => g.group_id === groupId);
  if (!group || !group.group) return { ok: false, error: "not_found" };
  const me = activeMembers(group).find((m) => str(m.member_key) === group.me && str(m.user_id) === g0.sub);
  if (!me) return { ok: false, error: "not_allowed", detail: "member" };
  // Eliminado para todos (`softDelete`): la fila sigue, el grupo no.
  if (group.group.is_hidden_for_all === true && !opts.hiddenOk) return { ok: false, error: "not_found" };
  if (group.group.is_archived === true && !opts.archivedOk) return { ok: false, error: "not_allowed", detail: "archived" };
  return { sub: g0.sub, token, key: g0.key, group, me };
}

/** La forma de `/groups/push` (unidades de coherencia enteras, columnas del manifest) y los campos anidados por unidad. */
function shaped(d: GroupSyncDelta): { fields: Record<string, Record<string, unknown>>; field_hlcs: Record<string, string> } | null {
  const shape = validateUpsertShape(d.entity_type, d.fields ?? {}, d.field_hlcs ?? {});
  if (shape) {
    console.log(`[web-groups-write] forma inválida ${shape.type}:${shape.detail}`);
    return null;
  }
  return { fields: nestFieldsByUnit(d.entity_type, d.fields ?? {}), field_hlcs: d.field_hlcs ?? {} };
}

type RpcOutcome = { status: "applied" | "exists" } | { status: "rejected"; http: number; code?: string };

/**
 * Una operación = una llamada = una transacción en la base (web3_02): `web_add_group_expense` escribe el gasto con TODAS
 * sus cuotas o nada, y `web_add_group_settlement` el pago. Las dos comprueban que el id es nuevo en todos los grupos (el
 * iPhone busca gastos y pagos solo por id), que las personas son miembros activos y, en el gasto, que las cuotas suman
 * su importe. `exists`: ese id ya está en este grupo (un reenvío).
 */
async function writeRpc(env: Env, ctx: Ctx, fn: "web_add_group_expense" | "web_move_record_to_group" | "web_add_group_settlement", args: Record<string, unknown>, what: string): Promise<RpcOutcome> {
  const { ok, status, body } = await callRpc(env, ctx.token, fn, { ...args, p_key: ctx.key });
  if (!ok) {
    console.log(`[web-groups-write] ${fn} upstream ${status}`);
    serverCanary(env, "webGroupsWriteRejected", `${what}/${status}`);
    const message = (body as { message?: unknown } | null)?.message;
    return { status: "rejected", http: status, code: typeof message === "string" ? message : undefined };
  }
  const outcome = body as { noop?: boolean; reason?: string } | null;
  if (outcome?.noop) return { status: "exists" };
  return { status: "applied" };
}

/** Por qué no se pudo pasar un registro. Un 404 es que la base aún no tiene web9_10. */
function recordError(r: { http: number; code?: string }): Refused {
  if (r.http === 404) return { ok: false, error: "disabled" };
  if (r.code === "yala_not_allowed" || r.code === "yala_account_reverting") return { ok: false, error: "not_allowed", detail: "record" };
  if (r.code === "yala_not_found") return { ok: false, error: "not_found" };
  if (r.code === "yala_conflict") return { ok: false, error: "conflict" };
  return r.http === 400 ? { ok: false, error: "invalid", detail: "record" } : { ok: false, error: "upstream" };
}

/** Un delta como los del iPhone: todas sus unidades con el mismo reloj (`DeltaEmitter.emit`). */
function delta(entity: string, groupId: string, syncId: string, fields: Record<string, unknown>, hlc: string): GroupSyncDelta {
  const field_hlcs: Record<string, string> = {};
  for (const unit of Object.keys(nestFieldsByUnit(entity, fields))) field_hlcs[unit] = hlc;
  return { entity_type: entity, group_id: groupId, sync_id: syncId, op: "upsert", fields, field_hlcs, hlc, schema_version: 1 } as GroupSyncDelta;
}

function formatAmount(amount: number, currency: string): string {
  try {
    return new Intl.NumberFormat("es-PE", { style: "currency", currency }).format(amount);
  } catch {
    return `${currency} ${amount.toFixed(2)}`;
  }
}

function notify(env: Env, ctx: Ctx, deltas: GroupSyncDelta[], results: SyncDeltaResult[], rows: Record<string, GroupPushNoticeRow>, defer: Defer): void {
  if (!results.some((r) => r.status === "applied")) return;
  const gid = ctx.group.group_id;
  const notice = {
    actors: { [gid]: str(ctx.me.display_name) },
    groups: { [gid]: str(ctx.group.group?.name) },
    rows,
  };
  const alerts: Record<string, GroupNoticeAlert> = {};
  const alert = composeGroupNotice(gid, deltas, results, notice);
  if (alert) alerts[gid] = alert;
  defer(fanOutGroupPush(env, { userJWT: ctx.token, sub: ctx.sub }, [gid], null, { kind: "coMembers" }, undefined, alerts));
}

/**
 * Las partes exactas de un gasto nuevo, validadas al céntimo: cada una de un miembro activo distinto, con importe en
 * céntimos y sin negativos, y la suma igual al total (la base lo vuelve a comprobar, `web_add_group_expense`). `null` si
 * algo no cuadra. Las mismas reglas que las cuotas exactas de editar un gasto.
 */
function exactParts(raw: unknown[], amount: number, active: Set<string>): { member: string; amount: number }[] | null {
  const ps = raw.map((p) => {
    const o = (p ?? {}) as { member?: unknown; amount?: unknown };
    return { member: str(o.member), amount: typeof o.amount === "number" ? o.amount : NaN };
  });
  if (ps.length === 0 || ps.length > MAX_PARTICIPANTS || new Set(ps.map((p) => p.member)).size !== ps.length) return null;
  if (ps.some((p) => !active.has(p.member) || !Number.isFinite(p.amount) || p.amount < 0 || Math.abs(Math.round(p.amount * 100) - p.amount * 100) > 1e-6)) return null;
  const cents = ps.reduce((a, p) => a + Math.round(p.amount * 100), 0);
  if (cents !== Math.round(amount * 100)) return null;
  return ps.map((p) => ({ member: p.member, amount: Math.round(p.amount * 100) / 100 }));
}

/**
 * El reparto igual con el céntimo que sobra en quien lo pone la app: los primeros por nombre, no los primeros que manda la
 * página (GRU-01).
 */
function splitInAppOrder(g: WebGroupRows, amount: number, participants: readonly string[]): { member: string; amount: number }[] | null {
  const orden = ordenDeReparto(g.members.map((m) => ({ clave: str(m.member_key), nombre: str(m.display_name), estado: str(m.status) })));
  return equalSplit(amount, enOrden(participants, orden));
}

/** Añadir un gasto pagado por `paidBy`: con reparto igual entre `participants` o con la parte exacta de cada uno (`parts`). */
export async function addWebExpense(env: Env, token: string, input: WebExpenseInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  return "group" in ctx ? writeExpense(env, ctx, input, defer, nowMs) : ctx;
}

/**
 * Pasar un registro tuyo al grupo, como «Compartido» al editar un gasto en la app: el gasto se crea y el registro pasa a ser su
 * parte real, en una sola transacción. La moneda es la del registro, aunque el grupo aún no la use (como en la app).
 */
export async function moveWebRecord(env: Env, token: string, input: WebMoveRecordInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const record = str(input?.record);
  const category = str(input?.category).trim();
  if (!UUID_RE.test(record) || category.length > MAX_DESCRIPTION) return { ok: false, error: "invalid", detail: "record" };
  const ctx = await open(env, token, input.groupId);
  if (!("group" in ctx)) return ctx;
  return writeExpense(env, ctx, { ...input, paidBy: str(ctx.me.member_key) }, defer, nowMs, { id: record, category });
}

async function writeExpense(env: Env, ctx: Ctx, input: WebExpenseInput, defer: Defer, nowMs: number, record?: { id: string; category: string }): Promise<WebWriteResult> {
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  const description = str(input.description).trim();
  if (!description || description.length > MAX_DESCRIPTION) return { ok: false, error: "invalid", detail: "description" };
  if (!isAmount(input.amount)) return { ok: false, error: "invalid", detail: "amount" };
  const currency = str(input.currency);
  if (record ? !CURRENCY_RE.test(currency) : !knownCurrency(g, currency)) return { ok: false, error: "invalid", detail: "currency" };
  const date = parseInstant(input.date, nowMs);
  if (!date) return { ok: false, error: "invalid", detail: "date" };
  const active = new Set(activeMembers(g).map((m) => str(m.member_key)));
  if (!active.has(str(input.paidBy))) return { ok: false, error: "invalid", detail: "paidBy" };
  let parts: { member: string; amount: number }[] | null;
  let splitType: ModoDeReparto = "equal";
  const category = record ? record.category : str(input.category).trim();
  if (category.length > MAX_DESCRIPTION) return { ok: false, error: "invalid", detail: "category" };
  if (Array.isArray(input.parts)) {
    if (input.split !== undefined && !isPartsSplit(input.split)) return { ok: false, error: "invalid", detail: "parts" };
    splitType = input.split ?? "exact";
    parts = exactParts(input.parts, input.amount, active);
    if (!parts) return { ok: false, error: "invalid", detail: "parts" };
  } else {
    const participants = Array.isArray(input.participants) ? input.participants.map(str) : [];
    if (participants.length === 0 || participants.length > MAX_PARTICIPANTS || new Set(participants).size !== participants.length
      || participants.some((p) => !active.has(p))) {
      return { ok: false, error: "invalid", detail: "participants" };
    }
    parts = splitInAppOrder(g, input.amount, participants);
    if (!parts) return { ok: false, error: "invalid", detail: "amount" };
  }

  // Si el gasto ya está, es un reenvío: no se toca nada (tampoco cuotas: un gasto solo nace con las suyas).
  // Con un registro lo decide la base: que el gasto esté no dice que el registro sea el suyo.
  if (!record && g.expenses.some((e) => str(e.sync_id) === id)) return { ok: true, status: "already" };

  const hlc = webHlc(nowMs, randomNode());
  const ref = (key: string) => appMemberRef(g.group_id, key);
  const expense = delta("split_expenses", g.group_id, id, {
    amount: input.amount,
    currency_code: currency,
    expense_description: description,
    date,
    created_at: new Date(nowMs).toISOString(),
    paid_by_member_key: await ref(str(input.paidBy)),
    split_type: splitType,
    is_settled: false,
    is_opening_balance: false,
    ...(category ? { subcategory_name: category } : {}),
    last_edited_by_member_key: await ref(str(ctx.me.member_key)),
  }, hlc);
  const shares: GroupSyncDelta[] = [];
  for (const p of parts) {
    shares.push(delta("split_shares", g.group_id, await shareId(id, p.member), { expense_id: id, member_key: await ref(p.member), amount: p.amount, is_paid: false }, hlc));
  }
  const e = shaped(expense);
  const ss = shares.map(shaped);
  if (!e || ss.some((s) => s === null)) return { ok: false, error: "invalid", detail: "shape" };

  const r = await writeRpc(env, ctx, record ? "web_move_record_to_group" : "web_add_group_expense", {
    p_group_id: g.group_id,
    p_expense_id: id,
    p_fields: e.fields,
    p_field_hlcs: e.field_hlcs,
    p_shares: shares.map((s, i) => ({ sync_id: s.sync_id, fields: ss[i]!.fields, field_hlcs: ss[i]!.field_hlcs })),
    p_row_hlc: hlc,
    ...(record ? { p_record_id: record.id, p_loan_id: crypto.randomUUID() } : {}),
  }, record ? "record" : "expense");
  if (r.status === "rejected" && record) return recordError(r);
  if (r.status === "rejected") return { ok: false, error: r.http === 400 ? "invalid" : "upstream", detail: r.http === 400 ? "id" : undefined };
  if (r.status === "exists") return { ok: true, status: "already" };

  const rows: Record<string, Record<string, string>> = { [id]: { concept: description, amount: formatAmount(input.amount, currency) } };
  for (const s of shares) rows[String(s.sync_id)] = { parent: id };
  const all = [expense, ...shares];
  notify(env, ctx, all, all.map((d) => ({ sync_id: String(d.sync_id), status: "applied" as const, outcome: { inserted: true } })), rows, defer);
  serverCanary(env, "webGroupsWritten", record ? "record" : splitType === "equal" ? "expense" : `expense:${splitType}`);
  return { ok: true, status: "applied" };
}

/** Apuntar un pago de `from` a `to`. Confirmado si lo apunta una de las dos partes; si no, espera a quien recibe. */
export async function addWebSettlement(env: Env, token: string, input: WebSettlementInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  return writeSettlement(env, token, input, null, defer, nowMs);
}

/** Apuntar un préstamo (`GroupExpenseService.createLoan`): solo entre tú y una persona, en el grupo de ustedes dos. */
export async function addWebLoan(env: Env, token: string, input: WebLoanInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  return writeSettlement(env, token, input, { dueDate: input?.dueDate }, defer, nowMs);
}

async function writeSettlement(env: Env, token: string, input: WebSettlementInput, loan: { dueDate?: string } | null, defer: Defer, nowMs: number): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  if (g.settlements.some((s) => str(s.sync_id) === id)) return { ok: true, status: "already" };
  if (!isAmount(input.amount)) return { ok: false, error: "invalid", detail: "amount" };
  const currency = str(input.currency);
  if (!knownCurrency(g, currency)) return { ok: false, error: "invalid", detail: "currency" };
  const date = parseInstant(input.date, nowMs);
  if (!date) return { ok: false, error: "invalid", detail: "date" };
  const from = str(input.from);
  const to = str(input.to);
  const active = new Set(activeMembers(g).map((m) => str(m.member_key)));
  // Quien recibe tiene que poder confirmarlo (miembro activo), y quien paga también: es una deuda del grupo.
  if (!from || !to || from === to || !active.has(from) || !active.has(to)) return { ok: false, error: "invalid", detail: "members" };
  const note = str(input.note).trim();
  if (note.length > MAX_NOTE) return { ok: false, error: "invalid", detail: "note" };
  const recorder = str(ctx.me.member_key);
  const confirmed = recorder === from || recorder === to;
  const due = loan?.dueDate === undefined ? null : parseDue(loan.dueDate, nowMs);
  if (loan) {
    if (g.group?.is_person !== true || !confirmed) return { ok: false, error: "not_allowed", detail: "person" };
    // Un día de holgura: las dos fechas son de día y pueden traer horas distintas.
    if (loan.dueDate !== undefined && (!due || Date.parse(due) < Date.parse(date) - DAY_MS)) return { ok: false, error: "invalid", detail: "dueDate" };
  }

  const hlc = webHlc(nowMs, randomNode());
  const ref = (key: string) => appMemberRef(g.group_id, key);
  const fields: Record<string, unknown> = {
    from_member_key: await ref(from),
    to_member_key: await ref(to),
    amount: input.amount,
    currency_code: currency,
    date,
    is_confirmed: confirmed,
    recorded_by_member_key: await ref(recorder),
    // g43_01 (manifest v5, 2.4 parte 3): cuándo se registró, con la hora del servidor. `date` la teclea la persona y
    // puede ser de hace semanas; el recordatorio de deuda del iPhone cuenta desde la mayor de las dos.
    recorded_at: new Date(nowMs).toISOString(),
  };
  if (note) fields.note = note;
  if (loan) Object.assign(fields, { is_loan: true, loan_due_date: due });
  const d = delta("split_settlements", g.group_id, id, fields, hlc);
  const s = shaped(d);
  if (!s) return { ok: false, error: "invalid", detail: "shape" };
  const r = await writeRpc(env, ctx, "web_add_group_settlement", { p_group_id: g.group_id, p_sync_id: id, p_fields: s.fields, p_field_hlcs: s.field_hlcs, p_row_hlc: hlc }, "settlement");
  if (r.status === "rejected") return { ok: false, error: r.http === 400 ? "invalid" : "upstream", detail: r.http === 400 ? "id" : undefined };
  if (r.status === "exists") return { ok: true, status: "already" };
  const name = (k: string) => str(g.members.find((m) => str(m.member_key) === k)?.display_name);
  notify(env, ctx, [d], [{ sync_id: id, status: "applied", outcome: { inserted: true } }], { [id]: { amount: formatAmount(input.amount, currency), from: name(from), to: name(to) } }, defer);
  serverCanary(env, "webGroupsWritten", loan ? "loan" : confirmed ? "settlement:confirmed" : "settlement:pending");
  return { ok: true, status: "applied" };
}

/** Base64URL sin relleno, como `InviteLinkService.base64URLEncode`. */
function b64url(s: string): string {
  return btoa(String.fromCharCode(...new TextEncoder().encode(s))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/**
 * El enlace de invitación con el formato de la app (`InviteLinkService.buildBackendInviteURL`, contrato C1):
 * `https://yala-app.pe/invite?g=&t=&s=&n=&i=&c=&m=&u=`, con `s` = la forma mínima `…/invite?g=&t=` en base64URL.
 */
export function inviteUrl(groupId: string, token: string, group: Row, members: Row[], me: Row): string {
  const inner = new URL("https://yala-app.pe/invite");
  inner.searchParams.set("g", groupId);
  inner.searchParams.set("t", token);
  const meKey = str(me.member_key);
  const names = members
    .filter((m) => m.status === "active" && m.deleted !== true)
    .slice(0, 5)
    .map((m) => (str(m.member_key) === meKey ? str(me.display_name) : str(m.display_name)).slice(0, 20))
    .join(",");
  const url = new URL("https://yala-app.pe/invite");
  url.searchParams.set("g", groupId);
  url.searchParams.set("t", token);
  url.searchParams.set("s", b64url(inner.toString()));
  url.searchParams.set("n", str(group.name).slice(0, 50));
  url.searchParams.set("i", str(group.icon_name));
  url.searchParams.set("c", str(group.color_hex).replace(/#/g, ""));
  url.searchParams.set("m", names);
  url.searchParams.set("u", str(me.display_name).slice(0, 30));
  return url.toString();
}

/** Un enlace se vuelve a dar mientras le quede al menos esto. */
const INVITE_REUSE_MS = 24 * 3600 * 1000;

/**
 * El enlace que ya sirve, el más nuevo con al menos un día y un uso por delante (GRU-21): abrir «Invitar» tres veces no deja tres
 * enlaces vivos. Solo un administrador puede leerlos; si la lectura falla, se crea uno.
 */
async function reusableInvite(env: Env, ctx: Ctx, nowMs: number): Promise<WebInviteResult | null> {
  const g = ctx.group;
  const { ok, body } = await callRpc(env, ctx.token, "web_list_group_invites", { p_group_id: g.group_id });
  if (!ok || !Array.isArray(body)) return null;
  const sirve = (body as Row[]).filter((r) => {
    const until = Date.parse(str(r.expires_at));
    return TOKEN_RE.test(str(r.token)) && Number.isFinite(until) && until - nowMs >= INVITE_REUSE_MS
      && (r.max_uses === null || r.max_uses === undefined || Number(r.uses) < Number(r.max_uses));
  }).sort((a, b) => Date.parse(str(b.created_at)) - Date.parse(str(a.created_at)))[0];
  if (!sirve) return null;
  serverCanary(env, "webGroupsWritten", "invite-reused");
  return { ok: true, url: inviteUrl(g.group_id, str(sirve.token), g.group ?? {}, g.members, ctx.me), expiresAt: new Date(Date.parse(str(sirve.expires_at))).toISOString() };
}

/** Un enlace de invitación, el vigente o uno nuevo: lo decide `create_group_invite` (admin, o «miembros pueden invitar»). */
export async function createWebInvite(env: Env, token: string, groupId: string, nowMs = Date.now()): Promise<WebInviteResult> {
  const ctx = await open(env, token, groupId);
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const isAdmin = ctx.me.role === "admin";
  if (!isAdmin && g.group?.members_can_invite !== true) return { ok: false, error: "not_allowed", detail: "invite" };
  if (isAdmin) {
    const vigente = await reusableInvite(env, ctx, nowMs);
    if (vigente) return vigente;
  }
  const { ok, status, body } = await callRpc(env, token, "create_group_invite", {
    p_group_id: g.group_id,
    p_ttl_seconds: INVITE_TTL_SECONDS,
    p_max_uses: INVITE_MAX_USES,
  });
  if (!ok || typeof body !== "string" || !/^[0-9a-f]{32}$/.test(body)) {
    console.log(`[web-groups-write] create_group_invite upstream ${status}`);
    serverCanary(env, "webGroupsWriteRejected", `invite/${status}`);
    return { ok: false, error: ok ? "upstream" : status === 400 ? "not_allowed" : "upstream" };
  }
  serverCanary(env, "webGroupsWritten", "invite");
  return {
    ok: true,
    url: inviteUrl(g.group_id, body, g.group ?? {}, g.members, ctx.me),
    expiresAt: new Date(nowMs + INVITE_TTL_SECONDS * 1000).toISOString(),
  };
}

// ─── Paridad 5/9 (YAL-586): gestionar grupos, gastos, pagos, miembros y enlaces ───────────────────────────────────
//
// Cada operación tiene su función cerrada en la base (`webapp/supabase/web7_02_grupos_gestion.sql`), que repite las
// comprobaciones de aquí: dentro de una función SECURITY DEFINER la RLS no actúa. Aquí se comprueba antes para dar un
// motivo claro a la página y no gastar una llamada que la base rechazaría.

const MAX_GROUP_NAME = 120;
const MAX_MEMBER_NAME = 80;
const GROUP_ID_NEW_RE = /^SplitGroup-[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$/;
const ICON_RE = /^[a-z0-9.]{1,60}$/;
const COLOR_RE = /^#[0-9A-Fa-f]{6}$/;
const TOKEN_RE = /^[0-9a-f]{32}$/;
/** Lo que pone la app a un grupo nuevo si nadie elige (`SplitGroup.init`). */
const DEFAULT_ICON = "person.2.fill";
const DEFAULT_COLOR = "#8B5CF6";

export type WebCreateGroupResult = { ok: true; status: "applied" | "already"; groupId: string } | Refused;
export interface WebInviteRow {
  token: string;
  url: string;
  createdAt: string;
  expiresAt: string | null;
  uses: number;
  maxUses: number | null;
}
export type WebInvitesResult = { ok: true; invites: WebInviteRow[] } | Refused;

export interface WebCreateGroupInput {
  /** `SplitGroup-<UUID en mayúsculas>`, como la app; uno por intento (un reenvío es «ya estaba»). */
  id: string;
  name: string;
  currency: string;
  icon?: string;
  color?: string;
  /** Cómo se llama quien crea el grupo dentro de él. */
  displayName: string;
}

export interface WebCreatePersonInput {
  /** Como en un grupo: `SplitGroup-<UUID en mayúsculas>`, uno por intento. */
  id: string;
  name: string;
  currency: string;
  color?: string;
  /** Cómo se llama quien la añade. */
  displayName: string;
}

export interface WebUpdateGroupInput {
  groupId: string;
  name?: string;
  icon?: string;
  color?: string;
  currency?: string;
  archived?: boolean;
  /** YAL-878 (web9_27): «Menos pagos», «una sola moneda» (solo el dueño), el reparto por defecto y el presupuesto, o `null` sin él. */
  simplifyDebts?: boolean;
  singleCurrency?: boolean;
  defaultSplit?: ModoDeReparto;
  budget?: number | null;
}

export interface WebEditExpenseInput {
  groupId: string;
  id: string;
  /** uuid nuevo por intento de edición: de él salen los ids de las cuotas nuevas, así un reenvío no duplica. */
  editId: string;
  description: string;
  amount: number;
  currency: string;
  paidBy: string;
  date: string;
  /** Reparto igual entre estas claves… */
  participants?: string[];
  /** …o cuotas exactas por clave, que suman el importe. Uno de los dos. */
  parts?: { member: string; amount: number }[];
  /** Con `parts`, cómo se reparte ahora. Sin él, son las guardadas sin tocar y su reparto se queda como estaba. */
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

/** El código con que la base rechazó (`raise exception 'yala_…'`), o vacío. */
function rpcMessage(body: unknown): string {
  const m = (body as { message?: unknown } | null)?.message;
  return typeof m === "string" ? m : "";
}

/** Un rechazo de la base, traducido al vocabulario de la web. Un 404 es la función que no está: web7_02 sin aplicar. */
function refusedBy(http: number, body: unknown, invalidDetail: string): Refused {
  const m = rpcMessage(body);
  if (http === 404 && !m.startsWith("yala_")) return { ok: false, error: "disabled" };
  switch (m) {
    case "yala_expense_locked":
      return { ok: false, error: "not_allowed", detail: "locked" };
    case "yala_owner_only":
      return { ok: false, error: "not_allowed", detail: "owner_only" };
    case "yala_single_currency_off":
      return { ok: false, error: "not_allowed", detail: "single_currency" };
    case "yala_group_has_debts":
      return { ok: false, error: "not_allowed", detail: "debts" };
    case "yala_opening_pair_taken":
      return { ok: false, error: "not_allowed", detail: "opening_pair" };
    case "yala_opening_balance_locked":
      return { ok: false, error: "not_allowed", detail: "opening_locked" };
    case "yala_last_admin":
      return { ok: false, error: "not_allowed", detail: "last_admin" };
    case "yala_member_not_eligible":
      return { ok: false, error: "not_allowed", detail: "no_account" };
    case "yala_cannot_change_owner_role":
    case "yala_cannot_remove_owner":
    case "yala_owner_cannot_leave":
      return { ok: false, error: "not_allowed", detail: "owner" };
    case "yala_opening_balance_not_admin":
    case "yala_not_authorized":
      return { ok: false, error: "not_allowed", detail: "admin" };
    case "yala_not_found":
    case "yala_member_not_found":
    case "yala_invalid_invite":
    case "yala_group_deleted":
      return { ok: false, error: "not_found" };
    case "yala_conflict":
      return { ok: false, error: "conflict" };
    case "yala_opening_balance_group_closed":
    case "yala_group_archived":
      return { ok: false, error: "not_allowed", detail: "archived" };
    case "yala_bad_request":
    case "yala_bad_input":
    case "yala_invalid_group_id":
      return { ok: false, error: "invalid", detail: invalidDetail };
    default:
      return http === 400 ? { ok: false, error: "invalid", detail: invalidDetail } : { ok: false, error: "upstream" };
  }
}

/** Una llamada a una función de web7_02. `p_key` solo a las que escriben columnas cifradas. */
async function manage(env: Env, token: string, fn: string, args: Record<string, unknown>, what: string, invalidDetail: string): Promise<{ ok: true; body: unknown } | Refused> {
  const { ok, status, body } = await callRpc(env, token, fn, args);
  if (!ok) {
    console.log(`[web-groups-write] ${fn} upstream ${status} ${rpcMessage(body).slice(0, 40)}`);
    serverCanary(env, "webGroupsWriteRejected", `${what}/${status}`);
    return refusedBy(status, body, invalidDetail);
  }
  serverCanary(env, "webGroupsWritten", what);
  return { ok: true, body };
}

/**
 * Corregir algo de un grupo archivado (GRU-29). Sin web9_28 la base lo cierra con «sin permiso», y quien llama ya se comprobó en
 * `open`: es que la base aún no sabe hacerlo.
 */
const manageFix = async (env: Env, ctx: Ctx, ...[fn, args, what, invalidDetail]: [string, Record<string, unknown>, string, string]) => {
  const r = await manage(env, ctx.token, fn, args, what, invalidDetail);
  const cerrada = !r.ok && r.error === "not_allowed" && r.detail === "admin" && ctx.group.group?.is_archived === true;
  return cerrada ? ({ ok: false, error: "disabled" } as Refused) : r;
};

const isAdmin = (ctx: Ctx) => str(ctx.me.role) === "admin";
const isOwner = (ctx: Ctx) => str(ctx.group.group?.owner_user_id) === ctx.sub;
const cleanText = (v: unknown) => str(v).trim();

/** Crear un grupo: quien llama queda de dueño y administrador (`create_group`). */
export async function createWebGroup(env: Env, token: string, input: WebCreateGroupInput): Promise<WebCreateGroupResult> {
  const id = str(input?.id);
  const name = cleanText(input?.name);
  const display = cleanText(input?.displayName);
  const currency = str(input?.currency);
  const icon = input?.icon === undefined ? DEFAULT_ICON : str(input.icon);
  const color = input?.color === undefined ? DEFAULT_COLOR : str(input.color);
  const g0 = await gate(env, token, () => {
    if (!GROUP_ID_NEW_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
    if (!name || Array.from(name).length > MAX_GROUP_NAME) return { ok: false, error: "invalid", detail: "name" };
    if (!CURRENCY_RE.test(currency)) return { ok: false, error: "invalid", detail: "currency" };
    if (!ICON_RE.test(icon)) return { ok: false, error: "invalid", detail: "icon" };
    if (!COLOR_RE.test(color)) return { ok: false, error: "invalid", detail: "color" };
    if (!display || Array.from(display).length > MAX_MEMBER_NAME) return { ok: false, error: "invalid", detail: "displayName" };
    return null;
  });
  if (!("sub" in g0)) return g0;
  const r = await manage(env, token, "web_create_group", {
    p_group_id: id,
    p_name: name,
    p_currency_code: currency,
    p_icon_name: icon,
    p_color_hex: color.toUpperCase(),
    p_display_name: display,
    p_key: g0.key,
  }, "group", "id");
  if (!r.ok) return r;
  const already = (r.body as { already?: unknown } | null)?.already === true;
  return { ok: true, status: already ? "already" : "applied", groupId: id };
}

/**
 * Añadir una persona sin crear un grupo (GRU-46): por dentro, un grupo de dos con su sitio reservado (`create_person_group`,
 * g38_01). Como en el iPhone: ícono fijo y la clave del sitio, nueva en cada alta.
 */
export async function createWebPerson(env: Env, token: string, input: WebCreatePersonInput): Promise<WebCreateGroupResult> {
  const id = str(input?.id);
  const name = cleanText(input?.name);
  const display = cleanText(input?.displayName);
  const currency = str(input?.currency);
  const color = input?.color === undefined ? DEFAULT_COLOR : str(input.color);
  const g0 = await gate(env, token, () => {
    if (!GROUP_ID_NEW_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
    if (!name || Array.from(name).length > MAX_MEMBER_NAME) return { ok: false, error: "invalid", detail: "name" };
    if (!CURRENCY_RE.test(currency)) return { ok: false, error: "invalid", detail: "currency" };
    if (!COLOR_RE.test(color)) return { ok: false, error: "invalid", detail: "color" };
    if (!display || Array.from(display).length > MAX_MEMBER_NAME) return { ok: false, error: "invalid", detail: "displayName" };
    return null;
  });
  if (!("sub" in g0)) return g0;
  const r = await manage(env, token, "web_create_person", {
    p_group_id: id,
    p_name: name,
    p_currency_code: currency,
    p_color_hex: color.toUpperCase(),
    p_display_name: display,
    p_person_member_key: crypto.randomUUID(),
    p_key: g0.key,
  }, "person", "id");
  if (!r.ok) return r;
  const already = (r.body as { already?: unknown } | null)?.already === true;
  return { ok: true, status: already ? "already" : "applied", groupId: id };
}

const MAX_BUDGET = 1e14;
const NEW_SETTINGS = ["simplify_debts", "show_debts_in_single_currency", "default_split_type", "budget_limit_amount"];

/** Cambiar los ajustes del grupo, o archivarlo y desarchivarlo. Un administrador; la moneda y «una sola moneda», el dueño. */
export async function updateWebGroup(env: Env, token: string, input: WebUpdateGroupInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const g = ctx.group;
  const fields: Record<string, unknown> = {};
  if (input.name !== undefined) {
    const name = cleanText(input.name);
    if (!name || Array.from(name).length > MAX_GROUP_NAME) return { ok: false, error: "invalid", detail: "name" };
    if (name !== str(g.group?.name)) fields.name = name;
  }
  if (input.icon !== undefined) {
    if (!ICON_RE.test(str(input.icon))) return { ok: false, error: "invalid", detail: "icon" };
    if (input.icon !== str(g.group?.icon_name)) fields.icon_name = input.icon;
  }
  if (input.color !== undefined) {
    if (!COLOR_RE.test(str(input.color))) return { ok: false, error: "invalid", detail: "color" };
    const color = str(input.color).toUpperCase();
    if (color !== str(g.group?.color_hex).toUpperCase()) fields.color_hex = color;
  }
  if (input.currency !== undefined) {
    if (!CURRENCY_RE.test(str(input.currency))) return { ok: false, error: "invalid", detail: "currency" };
    if (input.currency !== str(g.group?.currency_code)) fields.currency_code = input.currency;
  }
  if (input.simplifyDebts !== undefined) {
    if (typeof input.simplifyDebts !== "boolean") return { ok: false, error: "invalid", detail: "simplifyDebts" };
    if (input.simplifyDebts !== (g.group?.simplify_debts !== false)) fields.simplify_debts = input.simplifyDebts;
  }
  if (input.singleCurrency !== undefined) {
    if (typeof input.singleCurrency !== "boolean") return { ok: false, error: "invalid", detail: "singleCurrency" };
    if (input.singleCurrency !== (g.group?.show_debts_in_single_currency === true)) fields.show_debts_in_single_currency = input.singleCurrency;
  }
  if (input.defaultSplit !== undefined) {
    if (input.defaultSplit !== "equal" && !isPartsSplit(input.defaultSplit)) return { ok: false, error: "invalid", detail: "defaultSplit" };
    if (input.defaultSplit !== (str(g.group?.default_split_type) || "equal")) fields.default_split_type = input.defaultSplit;
  }
  if (input.budget !== undefined) {
    if (input.budget !== null && !(typeof input.budget === "number" && Number.isFinite(input.budget) && input.budget > 0 && input.budget < MAX_BUDGET)) {
      return { ok: false, error: "invalid", detail: "budget" };
    }
    const saved = Number(g.group?.budget_limit_amount ?? 0);
    const budget = input.budget === null ? null : Math.round(input.budget * 100) / 100;
    if ((budget ?? 0) !== (saved > 0 ? saved : 0)) fields.budget_limit_amount = budget;
  }
  // La moneda y «una sola moneda» son del dueño, y la moneda pide ese ajuste encendido (`GroupSettingsView`).
  if (("currency_code" in fields || "show_debts_in_single_currency" in fields) && !isOwner(ctx)) return { ok: false, error: "not_allowed", detail: "owner_only" };
  if ("currency_code" in fields && !(fields.show_debts_in_single_currency ?? g.group?.show_debts_in_single_currency === true)) {
    return { ok: false, error: "not_allowed", detail: "single_currency" };
  }
  if (input.archived !== undefined) {
    if (typeof input.archived !== "boolean") return { ok: false, error: "invalid", detail: "archived" };
    if (input.archived !== (g.group?.is_archived === true)) fields.is_archived = input.archived;
  }
  // En un grupo archivado solo se desarchiva: lo demás espera a que vuelva (como en la app, que no deja editarlo).
  if (g.group?.is_archived === true && Object.keys(fields).some((k) => k !== "is_archived")) {
    return { ok: false, error: "not_allowed", detail: "archived" };
  }
  if (Object.keys(fields).length === 0) return { ok: true, status: "already" };

  const hlc = webHlc(nowMs, randomNode());
  const d = { ...delta("split_groups", g.group_id, "", fields, hlc), sync_id: null } as GroupSyncDelta;
  const s = shaped(d);
  if (!s) return { ok: false, error: "invalid", detail: "shape" };
  const r = await manage(env, token, "web_update_group", {
    p_group_id: g.group_id,
    p_fields: s.fields,
    p_field_hlcs: s.field_hlcs,
    p_key: ctx.key,
    p_row_hlc: hlc,
  }, "group-update", "fields");
  // Una base sin web9_27 no conoce estos cuatro ajustes: rechaza la llamada entera y no guarda nada.
  if (!r.ok && r.error === "invalid" && NEW_SETTINGS.some((k) => k in fields)) return { ok: false, error: "disabled" };
  if (!r.ok) return r;
  notify(env, ctx, [d], [{ sync_id: "", status: "applied", outcome: { inserted: false } }], {}, defer);
  return { ok: true, status: "applied" };
}

/** El `sync_id` de una cuota nueva al EDITAR en una base sin web8_03: sale del gasto, del intento y del miembro. */
async function editShareId(expenseId: string, editId: string, memberKey: string): Promise<string> {
  return shareId(`${expenseId}|edit|${editId}`, memberKey);
}

/**
 * El `sync_id` de la cuota de quien ENTRA a un gasto al editarlo: el mismo que le da la app
 * (`GroupExpenseService.shareID`), para que dos ediciones a la vez que añadan a la misma persona escriban una sola fila.
 */
export async function appShareId(expenseId: string, memberRef: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`SplitShare:${expenseId.toUpperCase()}:${memberRef}`)));
  const h = [...d.slice(0, 16)].map((x) => x.toString(16).padStart(2, "0")).join("");
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-${h.slice(12, 16)}-${h.slice(16, 20)}-${h.slice(20, 32)}`;
}

/** Lo que tiene guardado cada persona en un gasto, por su `member_key`. Dos cuotas de la misma se suman. */
function savedParts(live: readonly Row[], keyOf: (ref: string) => string): { member: string; amount: number }[] {
  const by = new Map<string, number>();
  for (const s of live) by.set(keyOf(str(s.member_key)), (by.get(keyOf(str(s.member_key))) ?? 0) + Number(s.amount));
  return [...by].map(([member, amount]) => ({ member, amount: Math.round(amount * 10_000) / 10_000 }));
}

type Part = { member: string; amount: number };
/** ¿Las mismas personas, con el mismo `valor`? Quien tiene 0 no participa: la página no lo manda. */
function sameParts(a: readonly Part[], b: readonly Part[], valor: (p: Part) => number): boolean {
  const de = (ps: readonly Part[]) => new Map(ps.filter((p) => p.amount > 0.0049).map((p) => [p.member, valor(p)]));
  const [x, y] = [de(a), de(b)];
  return x.size === y.size && [...x].every(([k, v]) => y.get(k) === v);
}

/**
 * Editar un gasto: importe y divisa, descripción, fecha, quién pagó y el reparto (`GroupExpenseService.updateExpense`).
 * Si no cambian el importe ni quién participa, las partes guardadas y su tipo de reparto se quedan como están: corregir la
 * descripción no recalcula nada (GRU-03). Quien salió del grupo pero sigue en el gasto (tiene parte o lo pagó) se admite,
 * como en la app (GRU-04); la base lo comprueba aparte (web9_04).
 * Cada persona conserva su cuota (YAL-748): con otra nueva, un iPhone que hubiera editado sin conexión revivía las suyas al
 * subir y quedaban los dos juegos. Quien sale pierde la suya. Todo en una transacción. El saldo inicial no se edita desde la
 * web.
 */
export async function editWebExpense(env: Env, token: string, input: WebEditExpenseInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const id = str(input.id);
  const editId = str(input.editId);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  if (!UUID_RE.test(editId)) return { ok: false, error: "invalid", detail: "editId" };
  const current = g.expenses.find((e) => str(e.sync_id) === id);
  if (!current) return { ok: false, error: "not_found" };
  if (current.is_opening_balance === true) return { ok: false, error: "not_allowed", detail: "opening" };
  const description = cleanText(input.description);
  if (!description || description.length > MAX_DESCRIPTION) return { ok: false, error: "invalid", detail: "description" };
  if (!isAmount(input.amount)) return { ok: false, error: "invalid", detail: "amount" };
  const currency = str(input.currency);
  if (!knownCurrency(g, currency)) return { ok: false, error: "invalid", detail: "currency" };
  const date = parseInstant(input.date, nowMs);
  if (!date) return { ok: false, error: "invalid", detail: "date" };
  const live = g.shares.filter((s) => str(s.expense_id) === id);
  const keys = g.members.map((m) => str(m.member_key));
  const keyOf = await memberRefResolver(g.group_id, keys);
  // Los activos y quienes ya están en ESTE gasto, aunque hayan salido (`GroupExpenseService.updateExpense`).
  const enGasto = [...live.map((s) => keyOf(str(s.member_key))), keyOf(str(current.paid_by_member_key))].filter((k) => keys.includes(k));
  const allowed = new Set([...activeMembers(g).map((m) => str(m.member_key)), ...enGasto]);
  if (!allowed.has(str(input.paidBy))) return { ok: false, error: "invalid", detail: "paidBy" };

  let parts: { member: string; amount: number }[] | null = null;
  let splitType: ModoDeReparto = "equal";
  if (input.category !== undefined && input.category !== null && (!str(input.category).trim() || str(input.category).trim().length > MAX_DESCRIPTION)) {
    return { ok: false, error: "invalid", detail: "category" };
  }
  const category = input.category === undefined ? undefined : str(input.category).trim() || null;
  const recategoriza = category !== undefined && category !== (str(current.subcategory_name).trim() || null);
  if (Array.isArray(input.parts)) {
    if (input.split !== undefined && !isPartsSplit(input.split)) return { ok: false, error: "invalid", detail: "parts" };
    splitType = input.split ?? "exact";
    const ps = input.parts.map((p) => ({ member: str(p?.member), amount: Number(p?.amount) }));
    const cents = ps.reduce((a, p) => a + Math.round(p.amount * 100), 0);
    if (ps.length === 0 || ps.length > MAX_PARTICIPANTS || new Set(ps.map((p) => p.member)).size !== ps.length
      || ps.some((p) => !allowed.has(p.member) || !Number.isFinite(p.amount) || p.amount < 0 || Math.abs(Math.round(p.amount * 100) - p.amount * 100) > 1e-6)
      || cents !== Math.round(input.amount * 100)) {
      return { ok: false, error: "invalid", detail: "parts" };
    }
    parts = ps;
  } else {
    const participants = Array.isArray(input.participants) ? input.participants.map(str) : [];
    if (participants.length === 0 || participants.length > MAX_PARTICIPANTS || new Set(participants).size !== participants.length
      || participants.some((p) => !allowed.has(p))) {
      return { ok: false, error: "invalid", detail: "participants" };
    }
    parts = splitInAppOrder(g, input.amount, participants);
    if (!parts) return { ok: false, error: "invalid", detail: "amount" };
  }
  const cents = (n: unknown) => Math.round(Number(n) * 100);
  const saved = savedParts(live, keyOf);
  const conserva = cents(current.amount) === cents(input.amount)
    && Math.abs(saved.reduce((n, p) => n + p.amount, 0) - input.amount) <= 0.005
    && saved.every((p) => keys.includes(p.member) && p.amount >= 0)
    && (input.split === undefined || !Array.isArray(input.parts) || str(current.split_type) === splitType)
    && (splitType === "equal" ? str(current.split_type) === "equal" && sameParts(saved, parts, () => 1) : sameParts(saved, parts, (p) => cents(p.amount)));
  if (conserva) parts = saved;

  const ref = (key: string) => appMemberRef(g.group_id, key);
  const refs = await Promise.all(parts.map((p) => ref(p.member)));
  // De las repetidas que ya hubiera, la de menor id: la misma que elige la app (`reconcileShares`).
  const own = (memberRef: string) =>
    live.filter((s) => str(s.member_key).toUpperCase() === memberRef.toUpperCase()).map((s) => str(s.sync_id)).sort()[0];
  const ids = await Promise.all(refs.map(async (r) => own(r) ?? (await appShareId(id, r))));
  const paidBy = await ref(str(input.paidBy));
  // Un reenvío del mismo intento: el gasto y sus cuotas ya están como los manda.
  const already = live.length === ids.length
    && live.every((s) => { const i = ids.indexOf(str(s.sync_id)); return i >= 0 && cents(s.amount) === cents(parts[i]!.amount); })
    && cents(current.amount) === cents(input.amount) && str(current.currency_code) === currency
    && str(current.expense_description) === description && Date.parse(str(current.date)) === Date.parse(date)
    && str(current.paid_by_member_key).toUpperCase() === paidBy.toUpperCase() && (conserva || str(current.split_type) === splitType) && !recategoriza;
  if (already) return { ok: true, status: "already" };

  const hlc = webHlc(nowMs, randomNode());
  const editor = await ref(str(ctx.me.member_key));
  const expenseWith = (tipo: ModoDeReparto) => delta("split_expenses", g.group_id, id, {
    amount: input.amount,
    currency_code: currency,
    expense_description: description,
    date,
    paid_by_member_key: paidBy,
    ...(conserva ? {} : { split_type: tipo }),
    ...(recategoriza ? { subcategory_name: category } : {}),
    last_edited_by_member_key: editor,
    edited_at: new Date(nowMs).toISOString(),
  }, hlc);
  let expense = expenseWith(splitType);
  const sharesWith = (shareIds: string[]) => parts.map((p, i) =>
    delta("split_shares", g.group_id, shareIds[i]!, { expense_id: id, member_key: refs[i]!, amount: p.amount, is_paid: false }, hlc));
  const send = async (shares: GroupSyncDelta[]) => {
    const e = shaped(expense);
    const ss = shares.map(shaped);
    if (!e || ss.some((s) => s === null)) return { ok: false, error: "invalid", detail: "shape" } as Refused;
    return manageFix(env, ctx, "web_update_group_expense", {
      p_group_id: g.group_id,
      p_expense_id: id,
      p_fields: e.fields,
      p_field_hlcs: e.field_hlcs,
      p_shares: shares.map((s, i) => ({ sync_id: s.sync_id, fields: ss[i]!.fields, field_hlcs: ss[i]!.field_hlcs })),
      p_key: ctx.key,
      p_row_hlc: hlc,
    }, "expense-edit", "id");
  };
  let shares = sharesWith(ids);
  let r = await send(shares);
  const rechazada = () => !r.ok && r.error === "invalid" && r.detail === "id";
  // Una base sin web9_13 no conoce la categoría al editar: se dice, en vez de guardar el resto y perderla.
  if (rechazada() && recategoriza) return { ok: false, error: "disabled" };
  // Ni los porcentajes ni las partes: los mismos importes, como montos exactos.
  if (rechazada() && !conserva && (splitType === "percentage" || splitType === "shares")) {
    expense = expenseWith("exact");
    r = await send(shares);
  }
  if (rechazada()) {
    // Una base sin web8_03 no admite un id ya usado: cuotas nuevas, como antes. La app quita las que queden de más.
    shares = sharesWith(await Promise.all(parts.map((p) => editShareId(id, editId, p.member))));
    r = await send(shares);
  }
  if (!r.ok) return r;

  const kept = new Set(shares.map((s) => String(s.sync_id)));
  const born = new Set([...kept].filter((k) => !live.some((s) => str(s.sync_id) === k)));
  const dropped: GroupSyncDelta[] = live.filter((s) => !kept.has(str(s.sync_id))).map((s) => ({ entity_type: "split_shares", group_id: g.group_id, sync_id: str(s.sync_id), op: "tombstone", hlc, schema_version: 1 }) as GroupSyncDelta);
  const all = [expense, ...dropped, ...shares];
  const rows: Record<string, Record<string, string>> = { [id]: { concept: description, amount: formatAmount(input.amount, currency) } };
  for (const s of shares) rows[String(s.sync_id)] = { parent: id };
  notify(env, ctx, all, all.map((d) => ({ sync_id: String(d.sync_id), status: "applied" as const, outcome: { inserted: born.has(String(d.sync_id)) } })), rows, defer);
  return { ok: true, status: "applied" };
}

/** ¿Hay un pago confirmado del grupo con fecha igual o posterior a la del gasto? Entonces no se borra (regla de la app). */
function lockedBySettlements(g: WebGroupRows, expense: Row): boolean {
  const t = Date.parse(str(expense.date));
  return g.settlements.some((s) => s.is_confirmed === true && (!Number.isFinite(t) || Date.parse(str(s.date)) >= t));
}

/** Borrar un gasto con sus cuotas. Un gasto que ya no está es «ya estaba». */
export async function deleteWebExpense(env: Env, token: string, input: WebRowRef, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  const current = g.expenses.find((e) => str(e.sync_id) === id);
  if (!current) return { ok: true, status: "already" };
  if (current.is_opening_balance === true) return { ok: false, error: "not_allowed", detail: "opening" };
  if (lockedBySettlements(g, current)) return { ok: false, error: "not_allowed", detail: "locked" };
  const hlc = webHlc(nowMs, randomNode());
  const r = await manageFix(env, ctx, "web_delete_group_expense", { p_group_id: g.group_id, p_expense_id: id, p_row_hlc: hlc }, "expense-delete", "id");
  if (!r.ok) return r.error === "not_found" ? { ok: true, status: "already" } : r;
  const d = { entity_type: "split_expenses", group_id: g.group_id, sync_id: id, op: "tombstone", hlc, schema_version: 1 } as GroupSyncDelta;
  const amount = Number(current.amount);
  const rows = { [id]: { concept: str(current.expense_description), amount: Number.isFinite(amount) ? formatAmount(amount, str(current.currency_code)) : "" } };
  notify(env, ctx, [d], [{ sync_id: id, status: "applied", outcome: {} }], rows, defer);
  return { ok: true, status: "applied" };
}

/** Borrar un pago (cualquier miembro activo, como `deleteSettlement`). */
export async function deleteWebSettlement(env: Env, token: string, input: WebRowRef, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  const current = g.settlements.find((s) => str(s.sync_id) === id);
  if (!current) return { ok: true, status: "already" };
  const hlc = webHlc(nowMs, randomNode());
  const r = await manageFix(env, ctx, "web_delete_group_settlement", { p_group_id: g.group_id, p_sync_id: id, p_row_hlc: hlc }, "settlement-delete", "id");
  if (!r.ok) return r.error === "not_found" ? { ok: true, status: "already" } : r;
  const d = { entity_type: "split_settlements", group_id: g.group_id, sync_id: id, op: "tombstone", hlc, schema_version: 1 } as GroupSyncDelta;
  const amount = Number(current.amount);
  notify(env, ctx, [d], [{ sync_id: id, status: "applied", outcome: {} }], { [id]: { amount: Number.isFinite(amount) ? formatAmount(amount, str(current.currency_code)) : "" } }, defer);
  return { ok: true, status: "applied" };
}

/** «Sí, lo recibí» (GRU-06): solo quien recibe confirma (`SettlementSaldar23Logic`). La base lo comprueba (web9_13). */
export async function confirmWebSettlement(env: Env, token: string, input: WebRowRef, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  const current = g.settlements.find((s) => str(s.sync_id) === id);
  if (!current) return { ok: false, error: "not_found" };
  const keyOf = await memberRefResolver(g.group_id, g.members.map((m) => str(m.member_key)));
  if (keyOf(str(current.to_member_key)) !== str(ctx.me.member_key)) return { ok: false, error: "not_allowed", detail: "receiver" };
  if (current.is_confirmed === true) return { ok: true, status: "already" };
  const hlc = webHlc(nowMs, randomNode());
  const r = await manageFix(env, ctx, "web_confirm_group_settlement", { p_group_id: g.group_id, p_sync_id: id, p_row_hlc: hlc }, "settlement-confirm", "id");
  if (!r.ok) return r;
  if ((r.body as { already?: unknown } | null)?.already === true) return { ok: true, status: "already" };
  const d = delta("split_settlements", g.group_id, id, { is_confirmed: true }, hlc);
  const amount = Number(current.amount);
  const name = (ref: unknown) => str(g.members.find((m) => str(m.member_key) === keyOf(str(ref)))?.display_name);
  notify(env, ctx, [d], [{ sync_id: id, status: "applied", outcome: { inserted: false } }], {
    [id]: { amount: Number.isFinite(amount) ? formatAmount(amount, str(current.currency_code)) : "", from: name(current.from_member_key), to: name(current.to_member_key) },
  }, defer);
  return { ok: true, status: "applied" };
}

/** «Fecha para devolver» (YAL-857): la cambia o la quita quien prestó, como en la ficha del iPhone. La base lo comprueba (web9_16). */
export async function updateWebLoanDate(env: Env, token: string, input: WebLoanDateInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  const due = input.dueDate === null ? null : parseDue(input.dueDate, nowMs);
  if (input.dueDate !== null && !due) return { ok: false, error: "invalid", detail: "dueDate" };
  const current = g.settlements.find((s) => str(s.sync_id) === id);
  if (!current) return { ok: false, error: "not_found" };
  const keyOf = await memberRefResolver(g.group_id, g.members.map((m) => str(m.member_key)));
  if (current.is_loan !== true || keyOf(str(current.from_member_key)) !== str(ctx.me.member_key)) return { ok: false, error: "not_allowed", detail: "lender" };
  const hlc = webHlc(nowMs, randomNode());
  const r = await manage(env, token, "web_update_group_loan_date", { p_group_id: g.group_id, p_sync_id: id, p_due_date: due, p_row_hlc: hlc }, "loan-date", "id");
  if (!r.ok) return r;
  const amount = Number(current.amount);
  const name = (ref: unknown) => str(g.members.find((m) => str(m.member_key) === keyOf(str(ref)))?.display_name);
  notify(env, ctx, [delta("split_settlements", g.group_id, id, { loan_due_date: due }, hlc)], [{ sync_id: id, status: "applied", outcome: { inserted: false } }], {
    [id]: { amount: Number.isFinite(amount) ? formatAmount(amount, str(current.currency_code)) : "", from: name(current.from_member_key), to: name(current.to_member_key) },
  }, defer);
  return { ok: true, status: "applied" };
}

/** El miembro de `memberKey` en el grupo, sea cual sea su estado. */
const memberOf = (g: WebGroupRows, key: string) => g.members.find((m) => str(m.member_key) === key && m.deleted !== true);

/** Aprobar una solicitud pendiente (administrador, `approve_member`). */
export async function approveWebMember(env: Env, token: string, input: WebMemberInput): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const target = memberOf(ctx.group, str(input.memberKey));
  if (!target) return { ok: false, error: "not_found" };
  if (target.status === "active") return { ok: true, status: "already" };
  if (target.status !== "pendingApproval") return { ok: false, error: "not_allowed", detail: "status" };
  const r = await manage(env, token, "web_approve_group_member", { p_group_id: ctx.group.group_id, p_member_key: str(target.member_key) }, "member-approve", "member");
  return r.ok ? { ok: true, status: "applied" } : r;
}

/** Quitar a un miembro o rechazar su solicitud (administrador, `remove_member`; nunca al dueño ni a uno mismo). */
export async function removeWebMember(env: Env, token: string, input: WebMemberInput): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const key = str(input.memberKey);
  if (key === str(ctx.me.member_key)) return { ok: false, error: "not_allowed", detail: "self" };
  const target = memberOf(ctx.group, key);
  if (!target) return { ok: false, error: "not_found" };
  if (target.status !== "active" && target.status !== "pendingApproval") return { ok: true, status: "already" };
  const r = await manage(env, token, "web_remove_group_member", { p_group_id: ctx.group.group_id, p_member_key: key }, "member-remove", "member");
  return r.ok ? { ok: true, status: "applied" } : r;
}

/** Salir del grupo (`leave_group`; el dueño no puede). También de uno archivado. */
export async function leaveWebGroup(env: Env, token: string, groupId: string): Promise<WebWriteResult> {
  const ctx = await open(env, token, groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  const r = await manage(env, token, "web_leave_group", { p_group_id: ctx.group.group_id }, "member-leave", "group");
  return r.ok ? { ok: true, status: "applied" } : r;
}

/** Cambiar el nombre con que me ven en este grupo (`update_member_display_name`). */
export async function renameWebMember(env: Env, token: string, input: { groupId: string; name: string }): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  const name = cleanText(input.name);
  if (!name || Array.from(name).length > MAX_MEMBER_NAME) return { ok: false, error: "invalid", detail: "name" };
  if (name === str(ctx.me.display_name)) return { ok: true, status: "already" };
  const r = await manage(env, token, "web_update_group_member_name", { p_group_id: ctx.group.group_id, p_display_name: name, p_key: ctx.key }, "member-rename", "name");
  return r.ok ? { ok: true, status: "applied" } : r;
}

/** Los enlaces de invitación que siguen sirviendo, con su URL (administrador). */
export async function listWebInvites(env: Env, token: string, groupId: string): Promise<WebInvitesResult> {
  const ctx = await open(env, token, groupId);
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const g = ctx.group;
  const { ok, status, body } = await callRpc(env, token, "web_list_group_invites", { p_group_id: g.group_id });
  if (!ok) {
    console.log(`[web-groups-write] web_list_group_invites upstream ${status}`);
    return refusedBy(status, body, "group");
  }
  const rows = Array.isArray(body) ? (body as Row[]) : [];
  const invites: WebInviteRow[] = rows
    .filter((r) => TOKEN_RE.test(str(r.token)))
    .map((r) => ({
      token: str(r.token),
      url: inviteUrl(g.group_id, str(r.token), g.group ?? {}, g.members, ctx.me),
      createdAt: str(r.created_at),
      expiresAt: r.expires_at ? str(r.expires_at) : null,
      uses: Number(r.uses) || 0,
      maxUses: r.max_uses === null || r.max_uses === undefined ? null : Number(r.max_uses),
    }));
  return { ok: true, invites };
}

/** Revocar un enlace de invitación del grupo (administrador, `revoke_invite`). */
export async function revokeWebInvite(env: Env, token: string, input: { groupId: string; token: string }): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const invite = str(input.token);
  if (!TOKEN_RE.test(invite)) return { ok: false, error: "invalid", detail: "token" };
  const r = await manage(env, token, "web_revoke_group_invite", { p_group_id: ctx.group.group_id, p_token: invite }, "invite-revoke", "token");
  return r.ok ? { ok: true, status: "applied" } : r;
}

// ─── YAL-878: eliminar, dejar el grupo, administradores, saldos iniciales y entrar (web9_27) ──────────────────────

/** Eliminar el grupo para todos: solo el dueño y sin deudas de nadie. Las cuenta la base (`web_group_has_debts`). */
export async function deleteWebGroup(env: Env, token: string, groupId: string, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, groupId, { archivedOk: true, hiddenOk: true });
  if (!("group" in ctx)) return ctx;
  if (!isOwner(ctx)) return { ok: false, error: "not_allowed", detail: "owner_only" };
  if (ctx.group.group?.is_hidden_for_all === true) return { ok: true, status: "already" };
  const hlc = webHlc(nowMs, randomNode());
  const r = await manage(env, token, "web_delete_group", { p_group_id: ctx.group.group_id, p_key: ctx.key, p_row_hlc: hlc }, "group-delete", "group");
  if (!r.ok) return r;
  if ((r.body as { already?: unknown } | null)?.already === true) return { ok: true, status: "already" };
  const d = { ...delta("split_groups", ctx.group.group_id, "", { is_hidden_for_all: true }, hlc), sync_id: null } as GroupSyncDelta;
  notify(env, ctx, [d], [{ sync_id: "", status: "applied", outcome: { inserted: false } }], {}, defer);
  return { ok: true, status: "applied" };
}

/** El dueño deja el grupo a otra persona y sale, todo o nada. */
export async function transferWebGroup(env: Env, token: string, input: WebMemberInput): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId, { archivedOk: true });
  if (!("group" in ctx)) return ctx;
  if (!isOwner(ctx)) return { ok: false, error: "not_allowed", detail: "owner_only" };
  const key = str(input.memberKey);
  if (key === str(ctx.me.member_key)) return { ok: false, error: "not_allowed", detail: "self" };
  const target = memberOf(ctx.group, key);
  if (!target || target.status !== "active") return { ok: false, error: "not_found" };
  if (!str(target.user_id)) return { ok: false, error: "not_allowed", detail: "no_account" };
  const r = await manage(env, token, "web_transfer_group_and_leave", { p_group_id: ctx.group.group_id, p_member_key: key }, "group-transfer", "member");
  return r.ok ? { ok: true, status: "applied" } : r;
}

/** Hacer o quitar administrador (`set_member_role`). A quien creó el grupo no se le quita. */
export async function setWebMemberRole(env: Env, token: string, input: WebMemberInput & { admin: boolean }): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  if (typeof input.admin !== "boolean") return { ok: false, error: "invalid", detail: "role" };
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const target = memberOf(ctx.group, str(input.memberKey));
  if (!target || target.status !== "active") return { ok: false, error: "not_found" };
  const role = input.admin ? "admin" : "member";
  if (str(target.role) === role) return { ok: true, status: "already" };
  const r = await manage(env, token, "web_set_group_member_role", { p_group_id: ctx.group.group_id, p_member_key: str(target.member_key), p_role: role }, "member-role", "member");
  return r.ok ? { ok: true, status: "applied" } : r;
}

export interface WebOpeningBalanceInput {
  groupId: string;
  /** uuid en minúsculas: uno por formulario al crear, el del saldo al cambiarlo. */
  id: string;
  edit: boolean;
  debtor: string;
  creditor: string;
  amount: number;
  currency: string;
  date: string;
  /** Cómo lo nombra la app en el idioma de quien lo pone («Saldo inicial»). */
  description: string;
  /** Los de la misma pareja y moneda que la persona aceptó reemplazar. */
  replaces?: string[];
}

/**
 * Poner o cambiar un saldo inicial (GRU-18): un gasto `is_opening_balance` pagado por quien cobra, con una sola parte, la de quien
 * debe (`setOpeningBalance`). Uno por pareja y moneda; si ya hay otro, la base contesta `opening_pair` hasta que la persona acepte
 * reemplazarlo.
 */
export async function saveWebOpeningBalance(env: Env, token: string, input: WebOpeningBalanceInput, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id) || typeof input.edit !== "boolean") return { ok: false, error: "invalid", detail: "id" };
  const replaces = Array.isArray(input.replaces) ? input.replaces.map(str) : [];
  if (replaces.length > MAX_PARTICIPANTS || replaces.some((r) => !UUID_RE.test(r))) return { ok: false, error: "invalid", detail: "id" };
  const description = cleanText(input.description);
  if (!description || description.length > MAX_DESCRIPTION) return { ok: false, error: "invalid", detail: "description" };
  if (!isAmount(input.amount)) return { ok: false, error: "invalid", detail: "amount" };
  const currency = str(input.currency);
  if (!knownCurrency(g, currency)) return { ok: false, error: "invalid", detail: "currency" };
  const chosen = parseInstant(input.date, nowMs);
  if (!chosen) return { ok: false, error: "invalid", detail: "date" };
  const date = new Date(Math.min(Date.parse(chosen), nowMs)).toISOString();
  const [debtor, creditor] = [str(input.debtor), str(input.creditor)];
  const active = new Set(activeMembers(g).map((m) => str(m.member_key)));
  if (debtor === creditor || !active.has(debtor) || !active.has(creditor)) return { ok: false, error: "invalid", detail: "members" };
  const current = g.expenses.find((e) => str(e.sync_id) === id);
  if (input.edit && current?.is_opening_balance !== true) return { ok: false, error: "not_found" };
  if (!input.edit && current) return { ok: true, status: "already" };

  const hlc = webHlc(nowMs, randomNode());
  const now = new Date(nowMs).toISOString();
  const debtorRef = await appMemberRef(g.group_id, debtor);
  const own = g.shares.filter((s) => str(s.expense_id) === id && str(s.member_key).toUpperCase() === debtorRef.toUpperCase()).map((s) => str(s.sync_id)).sort()[0];
  const expense = delta("split_expenses", g.group_id, id, {
    amount: input.amount,
    currency_code: currency,
    expense_description: description,
    date,
    ...(input.edit ? { edited_at: now } : { created_at: now, is_settled: false }),
    paid_by_member_key: await appMemberRef(g.group_id, creditor),
    split_type: "exact",
    is_opening_balance: true,
    last_edited_by_member_key: await appMemberRef(g.group_id, str(ctx.me.member_key)),
  }, hlc);
  const share = delta("split_shares", g.group_id, own ?? (await appShareId(id, debtorRef)), { expense_id: id, member_key: debtorRef, amount: input.amount, is_paid: false }, hlc);
  const [e, s] = [shaped(expense), shaped(share)];
  if (!e || !s) return { ok: false, error: "invalid", detail: "shape" };
  const r = await manage(env, token, "web_save_opening_balance", {
    p_group_id: g.group_id,
    p_expense_id: id,
    p_edit: input.edit,
    p_fields: e.fields,
    p_field_hlcs: e.field_hlcs,
    p_share: { sync_id: share.sync_id, fields: s.fields, field_hlcs: s.field_hlcs },
    p_replaces: replaces,
    p_key: ctx.key,
    p_row_hlc: hlc,
  }, input.edit ? "opening-edit" : "opening", "id");
  if (!r.ok) return r;
  if ((r.body as { already?: unknown } | null)?.already === true) return { ok: true, status: "already" };
  const inserted = !input.edit;
  notify(env, ctx, [expense, share], [expense, share].map((d) => ({ sync_id: String(d.sync_id), status: "applied" as const, outcome: { inserted } })),
    openingRows(id, input.amount, currency, String(share.sync_id)), defer);
  return { ok: true, status: "applied" };
}

const openingRows = (id: string, amount: number, currency: string, share?: string): Record<string, GroupPushNoticeRow> => ({
  [id]: { amount: Number.isFinite(amount) ? formatAmount(amount, currency) : "", opening: true },
  ...(share ? { [share]: { parent: id } } : {}),
});

/** Quitar un saldo inicial. Uno que ya no está es «ya estaba». */
export async function deleteWebOpeningBalance(env: Env, token: string, input: WebRowRef, defer: Defer, nowMs = Date.now()): Promise<WebWriteResult> {
  const ctx = await open(env, token, input?.groupId);
  if (!("group" in ctx)) return ctx;
  if (!isAdmin(ctx)) return { ok: false, error: "not_allowed", detail: "admin" };
  const g = ctx.group;
  const id = str(input.id);
  if (!UUID_RE.test(id)) return { ok: false, error: "invalid", detail: "id" };
  const current = g.expenses.find((e) => str(e.sync_id) === id);
  if (!current) return { ok: true, status: "already" };
  if (current.is_opening_balance !== true) return { ok: false, error: "invalid", detail: "id" };
  const hlc = webHlc(nowMs, randomNode());
  const r = await manage(env, token, "web_delete_opening_balance", { p_group_id: g.group_id, p_expense_id: id, p_row_hlc: hlc }, "opening-delete", "id");
  if (!r.ok) return r.error === "not_found" ? { ok: true, status: "already" } : r;
  const d = { entity_type: "split_expenses", group_id: g.group_id, sync_id: id, op: "tombstone", hlc, schema_version: 1 } as GroupSyncDelta;
  notify(env, ctx, [d], [{ sync_id: id, status: "applied", outcome: {} }], openingRows(id, Number(current.amount), str(current.currency_code)), defer);
  return { ok: true, status: "applied" };
}

/** `consent`: la versión del texto de Grupos que la persona aceptó en la hoja (`GroupsConsentText.version`). */
export interface WebJoinInput {
  invite: string;
  displayName: string;
  consent: number;
}
export type WebJoinResult = { ok: true; groupId: string; status: "active" | "pendingApproval"; already: boolean } | Refused;

/** Pedir entrar con una invitación (GRU-39): `join_group`, igual que la app; queda esperando a un administrador. */
export async function joinWebGroup(env: Env, token: string, input: WebJoinInput): Promise<WebJoinResult> {
  const invite = str(input?.invite);
  const name = cleanText(input?.displayName);
  const g0 = await gate(env, token, () => {
    if (!TOKEN_RE.test(invite)) return { ok: false, error: "invalid", detail: "token" };
    if (!name || Array.from(name).length > MAX_MEMBER_NAME) return { ok: false, error: "invalid", detail: "displayName" };
    if (!Number.isInteger(input.consent) || input.consent < 1) return { ok: false, error: "invalid", detail: "consent" };
    return null;
  });
  if (!("sub" in g0)) return g0;
  const r = await manage(env, token, "web_join_group", { p_token: invite, p_display_name: name, p_consent_version: input.consent, p_key: g0.key }, "member-join", "token");
  if (!r.ok) return r;
  const b = r.body as { group_id?: unknown; status?: unknown; changed?: unknown } | null;
  if (!str(b?.group_id)) return { ok: false, error: "upstream" };
  return { ok: true, groupId: str(b?.group_id), status: b?.status === "active" ? "active" : "pendingApproval", already: b?.changed === false };
}
