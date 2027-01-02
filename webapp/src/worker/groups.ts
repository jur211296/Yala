/**
 * Grupos en la web (lote 3): la LECTURA. La escritura (opción A) va por `groupsWrite.ts`; aquí solo se dice en el detalle
 * qué deja hacer (`writeFlags`).
 *
 * De dónde salen las filas: el gateway, por la entrada interna `WebGroupsReader` (service binding `GATEWAY_GROUPS`,
 * `gateway/src/web/groupsReader.ts`). Ocho columnas de Grupos están cifradas y la llave solo vive allí; la web le pasa
 * su token de solo lectura y recibe las filas ya descifradas de los grupos de los que la persona es miembro activa.
 *
 * Cómo se calculan los saldos: con `shared-core/src/logic/groupBalances.ts`, el port de `GroupBalanceService` con su
 * golden de paridad (`mcp/test/groups-parity.test.ts`). Con «una sola moneda», cada deuda se convierte a la divisa del
 * grupo con la tasa de hoy de las filas de la persona (o la tabla estática si no tiene, como una cuenta «solo Grupos»):
 * la app usa la última tasa de su propio almacén, así que una tasa de otro día puede dar otro céntimo (diferencia
 * declarada).
 *
 * Qué grupos salen: los de membresía ACTIVA (el gateway filtra) y sin `is_hidden_for_all`. Los archivados salen con su
 * marca, al final, porque pueden seguir teniendo deudas, pero NO suman al resumen de arriba ni a los pagos por confirmar
 * (como `GroupsViewModel.recalculate`, que los lleva aparte).
 *
 * Personas (lote 7 de la auditoría del 16-dic-2026): un grupo `is_person` es lo compartido con alguien fuera de un grupo. No
 * sale en la lista de grupos, pero suma al resumen, como en la app. La misma lectura reparte todos los grupos por persona
 * (`lecturas/personas.ts`), y el detalle de una se pide con su id en `/api/grupos/detalle`.
 *
 * Nombres: se devuelven tal cual. El de quien borró su cuenta llega como `__deleted_user__` y lo traduce la página
 * (`SplitMember.resolvedDisplayName` en la app).
 */
import {
  calculateBalances,
  globalSummary,
  headerBalance,
  shownBalances,
  shownDebts,
  sortDebts,
  type Debt,
  type GroupSource,
  type HeaderBalance,
  type LatestConverter,
} from "../../../shared-core/src/logic/groupBalances";
import { NOT_DELETED } from "../../../shared-core/src/data";
import { convertOn, type RateBook } from "../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { appMemberRef, memberRefResolver } from "../../../shared-core/src/logic/groupMemberRef";
import { ordenDeReparto } from "../../../shared-core/src/logic/groupSplit";
import { sinPermiso } from "./lecturas/bandeja";
import {
  cuentaDe,
  deudasDelPar,
  esGastoConElla,
  esPagoConElla,
  filasDe,
  pagosDePrestamo,
  personas,
  prestamos,
  tratadosDe,
  type Corte,
  type GrupoConPersonas,
  type Miembro,
  type PagoConElla,
  type Persona,
  type VentaALaPersona,
} from "./lecturas/personas";
import { presupuestoDeGrupo, resumenDeGrupo } from "./lecturas/grupoEstadisticas";
import { esDueno, herederos, salidaDe } from "./groupsAdmin";

type Row = Record<string, unknown>;

export interface WebGroupRows {
  group_id: string;
  me: string;
  group: Row | null;
  members: Row[];
  expenses: Row[];
  shares: Row[];
  settlements: Row[];
  /** Lo añade `withMemberKeys`, no el gateway: el id con que la app nombra a cada miembro, por su `member_key`. */
  refs?: ReadonlyMap<string, string>;
}

export type WebGroupsResult =
  | { ok: true; groups: WebGroupRows[]; truncated: boolean }
  | { ok: false; error: string };

/** El service binding al gateway (entrada `WebGroupsReader`). */
export interface GroupsReaderBinding {
  snapshot(token: string, only?: string): Promise<WebGroupsResult>;
  /** YAL-878: los grupos a los que pediste entrar y aún no eres miembro. Un gateway anterior no lo tiene. */
  requests?(token: string): Promise<{ ok: true; requests: SolicitudMia[] } | { ok: false; error: string }>;
}

/** Un grupo en el que esperas aprobación, o que rechazó tu solicitud. */
export interface SolicitudMia {
  groupId: string;
  name: string;
  icon: string | null;
  color: string | null;
  status: "pendingApproval" | "rejected";
}

/** Tus solicitudes sin resolver. Es un extra de la lista: si no se pueden leer, la lista sale sin ellas. */
async function solicitudesDe(binding: GroupsReaderBinding | undefined, token: string) {
  if (typeof binding?.requests !== "function") return [];
  try {
    const r = await binding.requests(token);
    if (!r.ok) return [];
    return r.requests.map((x) => ({ id: x.groupId, nombre: x.name.trim(), icono: x.icon, color: x.color, estado: x.status === "rejected" ? ("rechazada" as const) : ("espera" as const) }));
  } catch {
    return [];
  }
}

export class GroupsUnavailableError extends Error {
  constructor(readonly reason: string) {
    super(`grupos: ${reason}`);
  }
}

function str(v: unknown): string {
  return typeof v === "string" ? v : v == null ? "" : String(v);
}

/** Los importes llegan como texto decimal exacto (escala 4) desde los RPC lectores. Uno ilegible cuenta 0. */
function amount(v: unknown): number {
  const n = typeof v === "number" ? v : Number(str(v));
  return Number.isFinite(n) ? n : 0;
}

function bool(v: unknown): boolean {
  return v === true || v === "true";
}

function code(v: unknown): string {
  return str(v).trim().toUpperCase();
}

export function toSource(g: WebGroupRows): GroupSource {
  const meta = g.group ?? {};
  return {
    expenses: g.expenses.map((e) => ({
      id: str(e.sync_id),
      amount: amount(e.amount),
      currency: code(e.currency_code),
      paidBy: str(e.paid_by_member_key),
      isSettled: bool(e.is_settled),
    })),
    shares: g.shares.map((s) => ({ expenseId: str(s.expense_id), member: str(s.member_key), amount: amount(s.amount) })),
    settlements: g.settlements.map((s) => ({
      from: str(s.from_member_key),
      to: str(s.to_member_key),
      amount: amount(s.amount),
      currency: code(s.currency_code),
      isConfirmed: bool(s.is_confirmed),
    })),
    simplifyDebts: bool(meta.simplify_debts),
    singleCurrency: bool(meta.show_debts_in_single_currency) && code(meta.currency_code) ? code(meta.currency_code) : null,
    // Quien no está entre los miembros llega sin resolver: ya es el id de la app.
    refDe: (k) => g.refs?.get(k) ?? k,
  };
}

export function converterFor(book: RateBook, todayKey: string): LatestConverter {
  return (value, from, to) => convertOn(value, from, to, todayKey, book)?.value ?? value;
}

const ordenDeNombres = new Intl.Collator("es", { sensitivity: "base", numeric: true });
const porNombre = (a: string, b: string) => ordenDeNombres.compare(a, b);

/** Tu moneda principal y las tasas con las que se pasa todo a ella. */
export interface EnTuMoneda {
  divisa: string;
  libro: RateBook;
  hoy: string;
}

export interface NetoDeGrupos {
  sentido: "teDeben" | "debes" | "aMano";
  /** Siempre ≥ 0: el signo va en `sentido`. */
  importe: number;
  divisa: string;
  /** Alguna moneda se pasó con una tasa que no es la del día. */
  estimado: boolean;
}

/**
 * El neto de la cabecera, como `GroupsListBalanceLogic.net`: lo que te deben menos lo que debes, en tu moneda. Con un solo lado que
 * al convertirse baja del céntimo no hay neto; con los dos, estás a mano.
 */
export function netoDe(teDeben: readonly { divisa: string; importe: number }[], debes: readonly { divisa: string; importe: number }[], { divisa, libro, hoy }: EnTuMoneda): NetoDeGrupos | null {
  if (teDeben.length + debes.length === 0) return null;
  let total = 0;
  let estimado = false;
  for (const [lista, signo] of [[teDeben, 1], [debes, -1]] as const) {
    for (const d of lista) {
      const c = convertOn(d.importe, d.divisa, divisa, hoy, libro);
      if (!c) return null;
      total += signo * c.value;
      if (c.quality !== "exact") estimado = true;
    }
  }
  const importe = Math.round(Math.abs(total) * 100) / 100;
  if (importe < 0.01) return teDeben.length > 0 && debes.length > 0 ? { sentido: "aMano", importe: 0, divisa, estimado } : null;
  return { sentido: total > 0 ? "teDeben" : "debes", importe, divisa, estimado };
}

function visible(g: WebGroupRows): boolean {
  return !bool(g.group?.is_hidden_for_all);
}

function memberName(g: WebGroupRows, key: string): string {
  const m = g.members.find((r) => str(r.member_key) === key);
  const name = m ? str(m.display_name).trim() : "";
  return name;
}

function moneyList(map: Record<string, number>): { divisa: string; importe: number }[] {
  return Object.entries(map)
    .filter(([, v]) => v > 0.01)
    .sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1))
    .map(([divisa, importe]) => ({ divisa, importe }));
}

function band(h: HeaderBalance) {
  return { estado: h.state, teDeben: moneyList(h.owedToMe), debes: moneyList(h.iOwe) };
}

/**
 * Las filas que escribe la app nombran a cada miembro con el id local de su iPhone, no con su `member_key`
 * (`shared-core/src/logic/groupMemberRef.ts`). Aquí todo pasa a `member_key`, que es lo que usan `me`, los nombres y lo
 * que la página manda de vuelta al escribir. Sin esto, la lista decía «Todo saldado» con deudas y los miembros salían
 * «Sin nombre» (barrido final de 2.3).
 */
export async function withMemberKeys(g: WebGroupRows): Promise<WebGroupRows> {
  const claves = g.members.map((m) => str(m.member_key));
  const resolve = await memberRefResolver(g.group_id, claves);
  const fix = (row: Row, cols: readonly string[]): Row => {
    const out: Row = { ...row };
    for (const c of cols) if (typeof row[c] === "string") out[c] = resolve(row[c] as string);
    return out;
  };
  return {
    ...g,
    refs: new Map(await Promise.all(claves.map(async (k) => [k, await appMemberRef(g.group_id, k)] as const))),
    expenses: g.expenses.map((e) => fix(e, ["paid_by_member_key", "last_edited_by_member_key"])),
    shares: g.shares.map((s) => fix(s, ["member_key"])),
    settlements: g.settlements.map((s) => fix(s, ["from_member_key", "to_member_key", "recorded_by_member_key"])),
  };
}

/** Un grupo tuyo con sus filas, o `null` si no es tuyo o está oculto. Lo pide la Bandeja al completar un pendiente. */
export async function unGrupo(binding: GroupsReaderBinding | undefined, token: string, id: string): Promise<WebGroupRows | null> {
  return (await snapshot(binding, token, id)).groups.find((g) => g.group_id === id) ?? null;
}

/** Un gasto de ese grupo como lo enseña su detalle, o `null`. */
export function gastoDelGrupo(g: WebGroupRows, id: string) {
  const e = g.expenses.find((x) => str(x.sync_id).toLowerCase() === id.toLowerCase());
  return e ? gastoDe(g, e, partesPorGasto(g)) : null;
}

/** Un pago de ese grupo, o `null`. */
export function pagoDelGrupo(g: WebGroupRows, id: string) {
  const s = g.settlements.find((x) => str(x.sync_id).toLowerCase() === id.toLowerCase());
  return s ? pagoDe(g, s) : null;
}

/**
 * Tus pagos de grupo que son un préstamo o lo devuelven entero, en minúsculas (`PrestamosEnEstadisticas.pagos(de:)`): se
 * ven desde quien paga el primer préstamo, da igual cuál de los dos lados. Si un grupo no se deja leer, lanza: sus préstamos
 * contarían como gasto.
 */
export async function misPrestamos(ctx: ToolContext, binding: GroupsReaderBinding, token: string): Promise<Set<string>> {
  const grupos = await gruposConPrestamos(ctx);
  const leidos = await Promise.all(grupos.map((id) => snapshot(binding, token, id)));
  const out = new Set<string>();
  for (const g of leidos.flatMap((r) => r.groups)) {
    const vivos = g.settlements.filter((s) => bool(s.is_confirmed));
    const ancla = str(vivos.find((s) => bool(s.is_loan))?.from_member_key);
    if (!ancla) continue;
    const suyos = vivos.filter((s) => str(s.from_member_key) === ancla || str(s.to_member_key) === ancla);
    for (const id of pagosDePrestamo(suyos.map((s) => pagoLeido(s, ancla)))) out.add(id.toLowerCase());
  }
  return out;
}

/** La marca va en claro: solo se descifran los grupos que tienen alguno. Una nube sin la columna no tiene ninguno. */
async function gruposConPrestamos(ctx: ToolContext): Promise<string[]> {
  try {
    const { rows } = await ctx.reader.all<{ group_id: string }>("split_settlements", [["select", "group_id"], NOT_DELETED, ["is_loan", "is.true"], ["order", "group_id.asc,sync_id.asc"]]);
    return [...new Set(rows.map((r) => r.group_id))];
  } catch (e) {
    if (sinPermiso(e)) return [];
    throw e;
  }
}

/** Un pago visto desde `yo`. */
const pagoLeido = (s: Row, yo: string): PagoConElla => ({
  id: str(s.sync_id),
  deMi: str(s.from_member_key) === yo,
  importe: amount(s.amount),
  divisa: code(s.currency_code),
  fecha: str(s.date),
  esPrestamo: bool(s.is_loan),
  fechaAcordada: str(s.loan_due_date) || null,
  nota: str(s.note).trim() || null,
});

export const nombreDelGrupo = (g: WebGroupRows): string => str(g.group?.name).trim();

async function snapshot(binding: GroupsReaderBinding | undefined, token: string, only?: string): Promise<{ groups: WebGroupRows[]; truncated: boolean }> {
  if (!binding) throw new GroupsUnavailableError("sin_binding");
  const r = only ? await binding.snapshot(token, only) : await binding.snapshot(token);
  if (!r.ok) throw new GroupsUnavailableError(r.error);
  return { groups: await Promise.all(r.groups.filter(visible).map(withMemberKeys)), truncated: r.truncated };
}

// ─── Personas ──────────────────────────────────────────────────────────────────────────────────────────────────

/** La clave de miembro de la era de iCloud que es una cuenta de verdad: el `recordName` de la persona. */
const ICLOUD_RE = /^_[0-9a-f]{32}$/;
const PERSONA_RE = /^persona-[0-9a-f]{32}$/;

/**
 * El id de una persona en la web: un resumen de su clave. La clave lleva el identificador de la cuenta de otra persona, y
 * lo que se abre va en la dirección.
 */
async function idDePersona(clave: string): Promise<string> {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(clave)));
  return `persona-${[...d.slice(0, 16)].map((x) => x.toString(16).padStart(2, "0")).join("")}`;
}

/** El color de su círculo: la suma de los bytes de su clave, como `CompartidoPersonAvatar.index`. */
function tonoDe(clave: string): number {
  return new TextEncoder().encode(clave).reduce((n, b) => (n + b) & 0xffff, 0);
}

interface Contada {
  g: WebGroupRows;
  debts: Debt[];
  /** «Una sola moneda» cambió de divisa alguna deuda. */
  convertido: boolean;
}

function contar(g: WebGroupRows, convert: LatestConverter): Contada {
  const source = toSource(g);
  const target = source.singleCurrency;
  return {
    g,
    debts: sortDebts(shownDebts(source, convert)),
    convertido: target !== null && shownDebts({ ...source, singleCurrency: null }, convert).some((d) => d.currency !== target),
  };
}

function miembroDe(m: Row): Miembro {
  const id = str(m.member_key);
  const nombre = str(m.display_name).trim();
  return { id, nombre, cuenta: cuentaDe(str(m.user_id) || null, ICLOUD_RE.test(id) ? id : null, nombre) };
}

/** Todos los grupos repartidos por persona: los activos primero, luego los archivados (archivar no salda). */
function repartir(contadas: readonly Contada[]) {
  const entrada = ({ g, debts }: Contada): GrupoConPersonas => {
    const mios = new Set([g.me]);
    return {
      id: g.group_id,
      nombre: str(g.group?.name).trim(),
      esPersona: bool(g.group?.is_person),
      miembros: g.members.map(miembroDe),
      mios,
      deudas: debts,
      tratados: tratadosDe(
        mios,
        g.expenses.map((e) => ({ id: str(e.sync_id), pago: str(e.paid_by_member_key) })),
        g.shares.map((s) => ({ gasto: str(s.expense_id), miembro: str(s.member_key) })),
        g.settlements.map((s) => ({ de: str(s.from_member_key), a: str(s.to_member_key) })),
      ),
    };
  };
  const archivado = (c: Contada) => bool(c.g.group?.is_archived);
  return personas([...contadas.filter((c) => !archivado(c)), ...contadas.filter(archivado)].map(entrada));
}

/** Las claves de la persona en un grupo. */
function suyosEn(p: Persona, grupo: string): string[] {
  return p.membresias.filter((m) => m.grupo === grupo).map((m) => m.miembro);
}

/** Los pagos confirmados entre tú y la persona en lo suyo sin grupo, de donde salen los préstamos. */
function pagosSinGrupo(p: Persona, contadas: readonly Contada[]): PagoConElla[] {
  return contadas.filter(({ g }) => bool(g.group?.is_person)).flatMap(({ g }) => {
    const suyos = suyosEn(p, g.group_id);
    return g.settlements
      .filter((s) => bool(s.is_confirmed) && esPagoConElla(str(s.from_member_key), str(s.to_member_key), g.me, suyos))
      .map((s) => pagoLeido(s, g.me));
  });
}

async function tarjetaDePersona(p: Persona, contadas: readonly Contada[]) {
  return {
    id: await idDePersona(p.clave),
    nombre: p.nombre,
    tono: tonoDe(p.clave),
    grupos: p.grupos,
    filas: filasDe(p),
    prestamo: prestamos(pagosSinGrupo(p, contadas)).some((x) => x.pendiente > 0),
    /** El grupo de ustedes dos fuera de cualquier otro, si lo hay y sigue activo: ahí va un gasto compartido solo con ella. */
    propio:
      contadas.find(({ g }) => bool(g.group?.is_person) && !bool(g.group?.is_archived) && p.membresias.some((m) => m.grupo === g.group_id))?.g.group_id ?? null,
  };
}
export type PersonaTarjeta = Awaited<ReturnType<typeof tarjetaDePersona>>;

/**
 * A quién le puedes vender en cuotas (`VentaCuotasService.personas`): tus grupos de dos sin archivar, por nombre. `grupo` es lo que
 * guarda la venta; `miNombre`, cómo te ve esa persona, que firma el recordatorio.
 */
function compradoresDe(groups: readonly WebGroupRows[]) {
  return groups
    .filter((g) => bool(g.group?.is_person) && !bool(g.group?.is_archived))
    .map((g) => {
      const nombreDe = (yo: boolean) => str(g.members.find((m) => (str(m.member_key) === g.me) === yo)?.display_name).trim();
      return { grupo: g.group_id, nombre: nombreDelGrupo(g) || nombreDe(false), miNombre: nombreDe(true) };
    })
    .filter((x) => x.nombre)
    .sort((a, b) => a.nombre.localeCompare(b.nombre, "es", { numeric: true }));
}

/** Un grupo de la persona: sus deudas contigo, y lo que hace falta para saldarlas. */
function corteDe({ g, debts, convertido }: Contada, suyos: string[], canWrite: boolean, convert: LatestConverter) {
  const corte: Corte = {
    grupo: g.group_id,
    nombre: str(g.group?.name).trim(),
    esPersona: bool(g.group?.is_person),
    yo: g.me || null,
    suyos,
    deudas: debts,
    convertido,
  };
  const { puedeEscribir, puedeCorregir, divisas } = writeFlags(g, canWrite);
  return {
    ...corte,
    ...cambioAlSaldar(g, convert),
    // Lo que se deben otros dos no es de esta pantalla.
    deudas: deudasDelPar(corte),
    archivado: bool(g.group?.is_archived),
    puedeEscribir,
    puedeCorregir,
    divisa: code(g.group?.currency_code) || null,
    divisas,
    /** Solo ustedes dos, y solo si siguen en el grupo: el gateway no apunta pagos de quien salió. */
    miembros: g.members
      .filter((m) => str(m.status) === "active" && (str(m.member_key) === g.me || suyos.includes(str(m.member_key))))
      .map((m) => ({ clave: str(m.member_key), nombre: str(m.display_name).trim(), esTu: str(m.member_key) === g.me })),
  };
}
export type CorteDePersona = ReturnType<typeof corteDe>;

/** El detalle de una persona. `null` si ya no compartes nada con ella. */
async function detalleDePersona(groups: WebGroupRows[], truncated: boolean, id: string, convert: LatestConverter, canWrite: boolean, preferida: string | null) {
  const contadas = groups.map((g) => contar(g, convert));
  const { activas, liquidadas } = repartir(contadas);
  for (const p of [...activas, ...liquidadas]) {
    if ((await idDePersona(p.clave)) !== id) continue;
    const suyas = [...new Set(p.membresias.map((m) => m.grupo))].flatMap((gid) => contadas.filter(({ g }) => g.group_id === gid));
    const conGrupo = suyas.map((c) => ({ c, suyos: suyosEn(p, c.g.group_id) }));
    const base = code(conGrupo[0]?.c.g.group?.currency_code) || preferida || "";
    return {
      ...(await tarjetaDePersona(p, contadas)),
      incompleto: truncated,
      /** Para Estadísticas (GRU-50): las tasas a `divisaBase`, como en un grupo. */
      divisaBase: base,
      divisaPrincipal: preferida,
      tasas: tasasA(base, [...conGrupo.flatMap(({ c }) => c.g.expenses.map((e) => code(e.currency_code))), preferida], convert),
      cortes: conGrupo.map(({ c, suyos }) => corteDe(c, suyos, canWrite, convert)),
      prestamos: prestamos(pagosSinGrupo(p, contadas)),
      gastos: conGrupo
        .flatMap(({ c: { g }, suyos }) => {
          const partes = partesPorGasto(g);
          return g.expenses
            .filter((e) => esGastoConElla(str(e.paid_by_member_key), (partes.get(str(e.sync_id)) ?? []).map((s) => str(s.member_key)), g.me, suyos))
            .map((e) => ({ ...gastoDe(g, e, partes), grupo: g.group_id }));
        })
        .sort(recientes),
      pagos: conGrupo
        .flatMap(({ c: { g }, suyos }) =>
          g.settlements
            .filter((s) => esPagoConElla(str(s.from_member_key), str(s.to_member_key), g.me, suyos))
            .map((s) => ({ ...pagoDe(g, s), grupo: g.group_id, prestamo: bool(s.is_loan) })),
        )
        .sort(recientes),
    };
  }
  return null;
}
/** `ventas`: lo que falta cobrar de lo que le vendiste; lo pone la ruta, porque vive en la nube personal. */
export type PersonaDetalle = NonNullable<Awaited<ReturnType<typeof detalleDePersona>>> & { ventas?: VentaALaPersona[] };

// ─── Los grupos ────────────────────────────────────────────────────────────────────────────────────────────────

/** La lista: el resumen de arriba (lo que te deben y lo que debes, por divisa), una tarjeta por grupo y las personas. */
export async function groupsList(binding: GroupsReaderBinding | undefined, token: string, convert: LatestConverter, enTuMoneda?: EnTuMoneda | null) {
  const [{ groups, truncated }, enEspera] = await Promise.all([snapshot(binding, token), solicitudesDe(binding, token)]);
  const all = groups.map((g) => ({ ...contar(g, convert), source: toSource(g) }));
  const { activas, liquidadas } = repartir(all);
  const active = all.filter(({ g }) => !bool(g.group?.is_archived));
  const resumir = (lista: typeof all) => globalSummary(lista.map(({ g, source }) => ({ source, me: new Set([g.me]) })), convert);
  const summary = resumir(active);
  // La deuda de los archivados no entra en el neto: va en su línea (`ArchivedDebtLine` de la app).
  const deArchivados = resumir(all.filter(({ g }) => bool(g.group?.is_archived)));
  const grupos = all
    .filter(({ g }) => !bool(g.group?.is_person))
    .map(({ g, debts }) => {
      const meta = g.group ?? {};
      const personas = debts
        .filter((d) => d.from === g.me || d.to === g.me)
        .map((d) => ({
          nombre: memberName(g, d.from === g.me ? d.to : d.from),
          sentido: d.from === g.me ? ("debes" as const) : ("teDebe" as const),
          importe: d.amount,
          divisa: d.currency,
        }))
        .sort((a, b) => (a.sentido === b.sentido ? b.importe - a.importe : a.sentido === "debes" ? -1 : 1));
      const banda = band(headerBalance(debts, g.me));
      const quienes = herederos(g.members, g.me);
      const otros = g.members.filter((m) => str(m.status) === "active" && str(m.member_key) !== g.me).length;
      return {
        id: g.group_id,
        nombre: str(meta.name).trim(),
        icono: str(meta.icon_name) || null,
        color: str(meta.color_hex) || null,
        divisa: code(meta.currency_code) || null,
        archivado: bool(meta.is_archived),
        miembros: g.members.filter((m) => str(m.status) === "active").length,
        /** Quienes pidieron entrar y esperan aprobación. Con el grupo archivado, ninguno (`pendingMemberCount` de la app). */
        pendientes: bool(meta.is_archived) ? 0 : g.members.filter((m) => str(m.status) === "pendingApproval").length,
        gastos: g.expenses.length,
        banda,
        personas,
        /** «Salir de todos mis grupos» (GRU-63): qué pasa con este, y a quién se le pasa si lo creaste tú. */
        salida: salidaDe({ conDeuda: banda.estado !== "settled", dueno: esDueno(meta, g.members, g.me), otros, herederos: quienes.length }),
        heredero: quienes[0] ?? null,
      };
    })
    // Por nombre, como la app (`fetchActiveGroups`): sin mirar mayúsculas ni tildes. Los archivados, al final.
    .sort((a, b) => Number(a.archivado) - Number(b.archivado) || porNombre(a.nombre, b.nombre) || a.id.localeCompare(b.id));
  return {
    resumen: {
      teDeben: moneyList(summary.owedToMe),
      debes: moneyList(summary.iOwe),
      pagosPorConfirmar: summary.pendingSettlements,
      /** GRU-36: todo junto en tu moneda principal. `null` sin moneda (cuenta solo Grupos), sin deudas o si falta una tasa. */
      neto: enTuMoneda ? netoDe(moneyList(summary.owedToMe), moneyList(summary.iOwe), enTuMoneda) : null,
      archivados: { teDeben: moneyList(deArchivados.owedToMe), debes: moneyList(deArchivados.iOwe) },
    },
    grupos,
    enEspera,
    /** Paridad 5/9: el nombre con que te ven en tus grupos, para proponerlo al crear uno (el del grupo más reciente). */
    miNombre: groups.map((g) => str(g.members.find((m) => str(m.member_key) === g.me)?.display_name).trim()).find((n) => n) ?? null,
    personas: {
      activas: await Promise.all(activas.map((p) => tarjetaDePersona(p, all))),
      liquidadas: await Promise.all(liquidadas.map((p) => tarjetaDePersona(p, all))),
      /** Un grupo archivado tiene deuda contigo: cuenta en las personas y no en el resumen. */
      conArchivados: all.some(({ g, debts }) => bool(g.group?.is_archived) && debts.some((d) => d.from === g.me || d.to === g.me)),
      compradores: compradoresDe(groups),
    },
    incompleto: truncated,
  };
}

/**
 * Qué deja hacer la web en este grupo (lote 3, opción A). `divisas`: las que el grupo ya usa; la web no estrena divisas.
 * Invitar: admin, o «miembros pueden invitar» (lo decide de verdad `create_group_invite`). Un grupo archivado no se toca.
 */
function writeFlags(g: WebGroupRows, canWrite: boolean) {
  const meta = g.group ?? {};
  const puedeEscribir = canWrite && !bool(meta.is_archived);
  const me = g.members.find((m) => str(m.member_key) === g.me);
  const divisas = new Set<string>();
  if (code(meta.currency_code)) divisas.add(code(meta.currency_code));
  for (const r of [...g.expenses, ...g.settlements]) if (code(r.currency_code)) divisas.add(code(r.currency_code));
  return {
    puedeEscribir,
    /** GRU-29: corregir o borrar lo que ya está, también con el grupo archivado (`GroupDetailViewModel.canRecordNewEntries`). */
    puedeCorregir: canWrite,
    puedeInvitar: puedeEscribir && (str(me?.role) === "admin" || bool(meta.members_can_invite)),
    divisas: [...divisas],
    /** Paridad 5/9: ajustes del grupo, miembros y enlaces. Con el grupo archivado solo queda desarchivar y salir. */
    puedeGestionar: canWrite,
    soyAdmin: str(me?.role) === "admin",
    /** Lo creaste tú (o te lo pasaron): la moneda, «una sola moneda», eliminarlo y elegir quién se queda son tuyos. */
    soyDueno: esDueno(meta, g.members, g.me),
  };
}

type Recencia = { fecha: string | null; id: string };
const recientes = (a: Recencia, b: Recencia) => str(b.fecha).localeCompare(str(a.fecha)) || a.id.localeCompare(b.id);

function partesPorGasto(g: WebGroupRows): Map<string, Row[]> {
  const out = new Map<string, Row[]>();
  for (const s of g.shares) {
    const k = str(s.expense_id);
    out.set(k, [...(out.get(k) ?? []), s]);
  }
  return out;
}

// ─── El reparto de un gasto (lote 10 de la auditoría del 16-dic-2026) ─────────────────────────────────────────────

/** El tipo del reparto que enseña la app junto a «Reparto» (`GroupSplitLabelLogic.Kind`). */
export type TipoReparto = "equal" | "allForMe" | "allFor" | "exact" | "percentage" | "shares" | "custom";

/** Menos de esto no es parte (`zeroTolerance`), y partes que difieren en esto o menos son iguales (`equalTolerance`). */
const SIN_PARTE = 0.004;
const IGUALES = 0.015;

/**
 * `GroupSplitLabelLogic.kind`, con sus mismos casos (`GroupSplitLabelLogicTests`): una sola persona con parte es «Todo
 * tuyo» o «Todo de X» sea cual sea el tipo guardado; partes iguales al céntimo son «Partes iguales»; si no, el tipo
 * guardado, o «Personalizado» si no lo explica. `porMiembro` ya suma las partes de un mismo miembro. `yo`: `null` si no
 * se sabe quién eres, y entonces nunca dice «tuyo».
 */
export function tipoDeReparto(guardado: string | null, porMiembro: ReadonlyMap<string, number>, yo: string | null): { tipo: TipoReparto; miembro: string | null } {
  const conParte = [...porMiembro].filter(([, v]) => Number.isFinite(v) && v > SIN_PARTE);
  const tipo = (guardado ?? "").trim().toLowerCase();
  const delTipo = (siNo: TipoReparto): TipoReparto => (tipo === "percentage" || tipo === "exact" || tipo === "shares" ? tipo : siNo);
  if (conParte.length === 1) {
    const [miembro] = conParte[0]!;
    return yo !== null && miembro === yo ? { tipo: "allForMe", miembro: null } : { tipo: "allFor", miembro };
  }
  if (conParte.length === 0) return { tipo: delTipo("equal"), miembro: null };
  const importes = conParte.map(([, v]) => v);
  if (Math.max(...importes) - Math.min(...importes) <= IGUALES) return { tipo: "equal", miembro: null };
  return { tipo: delTipo("custom"), miembro: null };
}

/**
 * Las partes de un gasto como las enseña el detalle de la app (`GroupExpenseDetailSheet.breakdownEntries`): una por
 * miembro, con sus partes sumadas; quien pagó sin parte sale con 0; primero quien pagó y después por nombre.
 */
function repartoDe(g: WebGroupRows, e: Row, filas: Row[]) {
  const porMiembro = new Map<string, number>();
  for (const s of filas) {
    const v = amount(s.amount);
    if (Number.isFinite(v)) porMiembro.set(str(s.member_key), (porMiembro.get(str(s.member_key)) ?? 0) + v);
  }
  const paga = str(e.paid_by_member_key);
  const conPagador = new Map(porMiembro);
  if (paga && !conPagador.has(paga)) conPagador.set(paga, 0);
  const partes = [...conPagador]
    .map(([k, importe]) => ({ clave: k, nombre: memberName(g, k), esTu: k === g.me, importe, pago: k === paga }))
    .sort((a, b) => Number(b.pago) - Number(a.pago) || a.nombre.localeCompare(b.nombre, "es"));
  const { tipo, miembro } = tipoDeReparto(str(e.split_type) || null, porMiembro, g.me || null);
  return { partes, reparto: { tipo, nombre: miembro === null ? null : memberName(g, miembro), esTu: miembro !== null && miembro === g.me } };
}

function gastoDe(g: WebGroupRows, e: Row, partes: Map<string, Row[]>) {
  const mias = (partes.get(str(e.sync_id)) ?? []).filter((s) => str(s.member_key) === g.me);
  const mine = mias[0];
  return {
    ...repartoDe(g, e, partes.get(str(e.sync_id)) ?? []),
    /** El tipo guardado, sin interpretar: decide el ícono de un gasto sin categoría (`GroupRecordsView.splitTypeBadge`). */
    tipoGuardado: str(e.split_type) || null,
    id: str(e.sync_id),
    descripcion: str(e.expense_description).trim(),
    nota: str(e.note).trim() || null,
    importe: amount(e.amount),
    divisa: code(e.currency_code),
    fecha: str(e.date) || null,
    pagadoPor: memberName(g, str(e.paid_by_member_key)),
    pagasteTu: str(e.paid_by_member_key) === g.me,
    tuParte: mine ? amount(mine.amount) : null,
    categoria: str(e.subcategory_name).trim() || null,
    saldoInicial: bool(e.is_opening_balance),
    saldado: bool(e.is_settled),
    /** Lote 20 (Estadísticas y CSV): quién pagó, por su clave (los nombres se repiten), y la suma de todas mis partes. */
    pagadoPorClave: str(e.paid_by_member_key),
    miParte: mias.length > 0 ? mias.reduce((n, s) => n + amount(s.amount), 0) : null,
  };
}

function pagoDe(g: WebGroupRows, s: Row) {
  return {
    id: str(s.sync_id),
    de: memberName(g, str(s.from_member_key)),
    a: memberName(g, str(s.to_member_key)),
    deTi: str(s.from_member_key) === g.me,
    aTi: str(s.to_member_key) === g.me,
    importe: amount(s.amount),
    divisa: code(s.currency_code),
    fecha: str(s.date) || null,
    confirmado: bool(s.is_confirmed),
    nota: str(s.note).trim() || null,
    /** Un préstamo entre personas (2.4), no un pago de deuda. */
    prestamo: bool(s.is_loan),
  };
}

/**
 * El detalle de un grupo: banda, quién le debe a quién, saldos por persona, gastos y pagos. `null` si no es suyo. Con el id
 * de una persona (los de `/api/grupos`), el suyo.
 */
export async function groupDetail(binding: GroupsReaderBinding | undefined, token: string, id: string, convert: LatestConverter, canWrite = false, preferida: string | null = null) {
  if (PERSONA_RE.test(id)) {
    const { groups, truncated } = await snapshot(binding, token);
    return detalleDePersona(groups, truncated, id, convert, canWrite, preferida);
  }
  const { groups, truncated } = await snapshot(binding, token, id);
  const g = groups.find((x) => x.group_id === id);
  if (!g) return null;
  const meta = g.group ?? {};
  const source = toSource(g);
  const debts = sortDebts(shownDebts(source, convert));
  const name = (k: string) => memberName(g, k);
  const deudaDe = (d: Debt) => ({
    de: name(d.from),
    a: name(d.to),
    deClave: d.from,
    aClave: d.to,
    deTi: d.from === g.me,
    aTi: d.to === g.me,
    importe: d.amount,
    divisa: d.currency,
  });
  const partes = partesPorGasto(g);
  const gastos = g.expenses.map((e) => gastoDe(g, e, partes)).sort(recientes);
  const pagos = g.settlements.map((s) => pagoDe(g, s)).sort(recientes);
  const divisa = code(meta.currency_code);
  const saldos = shownBalances(source, convert).map((b) => ({
    nombre: name(b.member),
    esTu: b.member === g.me,
    divisa: b.currency,
    pago: b.totalPaid,
    leToca: b.totalOwes,
    neto: b.net,
  }));
  return {
    id: g.group_id,
    nombre: str(meta.name).trim(),
    icono: str(meta.icon_name) || null,
    color: str(meta.color_hex) || null,
    divisa: code(meta.currency_code) || null,
    archivado: bool(meta.is_archived),
    incompleto: truncated,
    menosPagos: source.simplifyDebts,
    ...cambioAlSaldar(g, convert),
    miembros: g.members
      .filter((m) => str(m.status) === "active")
      .map((m) => ({
        clave: str(m.member_key),
        nombre: str(m.display_name).trim(),
        rol: str(m.role) || "member",
        esTu: str(m.member_key) === g.me,
        /** Quien creó el grupo: siempre es administrador. */
        dueno: esDueno(meta, g.members, str(m.member_key)),
      }))
      .sort((a, b) => Number(b.esTu) - Number(a.esTu) || a.nombre.localeCompare(b.nombre, "es")),
    /** Las claves de todos los miembros en el orden en que la app reparte: a los primeros les toca el céntimo que sobra. */
    ordenReparto: ordenDeReparto(g.members.map((m) => ({ clave: str(m.member_key), nombre: str(m.display_name), estado: str(m.status) }))),
    /** Quienes ya no siguen en el grupo: un gasto en el que participaron o que pagaron los conserva al editarlo (GRU-04). */
    salieron: g.members
      .filter((m) => str(m.status) !== "active")
      .map((m) => ({ clave: str(m.member_key), nombre: str(m.display_name).trim() })),
    /** Paridad 5/9: quienes piden entrar (los aprueba un administrador). */
    pendientes: g.members
      .filter((m) => str(m.status) === "pendingApproval")
      .map((m) => ({ clave: str(m.member_key), nombre: str(m.display_name).trim() }))
      .sort((a, b) => a.nombre.localeCompare(b.nombre, "es")),
    banda: band(headerBalance(debts, g.me)),
    ...writeFlags(g, canWrite),
    deudas: debts.map(deudaDe),
    /** Las de cada par, sin juntar (GRU-34). Con «Menos pagos» apagado son las mismas y no van. */
    deudasPares: source.simplifyDebts ? sortDebts(shownDebts({ ...source, simplifyDebts: false }, convert)).map(deudaDe) : null,
    /** Alguien le debe algo a alguien, en cualquier moneda: con esto no se puede eliminar. */
    hayDeudas: shownDebts({ ...source, simplifyDebts: true, singleCurrency: null }, convert).some((d) => !(d.amount <= 0.01)),
    herederos: herederos(g.members, g.me),
    repartoPorDefecto: str(meta.default_split_type) || "equal",
    divisaPrincipal: preferida,
    saldos,
    gastos,
    pagos,
    ...estadisticasDe(g, source, divisa, convert, preferida),
  };
}

/** Un tope ilegible o ausente (un grupo sin la columna, o sin presupuesto) es no tener presupuesto. */
function limiteDe(v: unknown): number | null {
  if (v === null || v === undefined || v === "") return null;
  const n = typeof v === "number" ? v : Number(str(v));
  return Number.isFinite(n) ? n : null;
}

/** Lo que vale hoy 1 de cada divisa en `divisa`. */
function tasasA(divisa: string, otras: Iterable<string | null>, convert: LatestConverter): Record<string, number> {
  const tasas: Record<string, number> = {};
  if (divisa) for (const d of new Set(otras)) if (d && d !== divisa) tasas[d] = convert(1, d, divisa);
  return tasas;
}

/**
 * GRU-25: con «una sola moneda», al saldar en otra se propone la deuda entera convertida, como en la app. `cambio`: lo que vale
 * hoy 1 de cada una de las 54 divisas en la del grupo. Va aparte de `tasas`, que son solo las que usan las estadísticas.
 */
function cambioAlSaldar(g: WebGroupRows, convert: LatestConverter) {
  const unaSolaMoneda = toSource(g).singleCurrency;
  return { unaSolaMoneda, cambio: unaSolaMoneda ? tasasA(unaSolaMoneda, Object.keys(STATIC_RATES_PER_USD), convert) : null };
}

/** «Mi balance» del CSV: sin consolidar, por divisa (`GroupsExportBuilder`). */
const miBalanceDe = (source: GroupSource, yo: string) =>
  calculateBalances(source.expenses, source.shares, source.settlements)
    .filter((b) => b.member === yo)
    .map((b) => ({ divisa: b.currency, neto: b.net }));

/**
 * GRU-44: lo de todos los grupos para una sola descarga, como `GroupsExportBuilder.fetchBundles`: los que no están archivados
 * (también los de dos), por nombre. El orden de las filas y el archivo los pone la página, con su idioma y su «hoy».
 */
export async function groupsExport(binding: GroupsReaderBinding | undefined, token: string) {
  const { groups, truncated } = await snapshot(binding, token);
  return {
    incompleto: truncated,
    grupos: groups
      .filter((g) => !bool(g.group?.is_archived))
      .map((g) => {
        const partes = partesPorGasto(g);
        return {
          id: g.group_id,
          nombre: nombreDelGrupo(g),
          yo: g.me,
          gastos: g.expenses.map((e) => gastoDe(g, e, partes)),
          pagos: g.settlements.map((s) => pagoDe(g, s)),
          miBalance: miBalanceDe(toSource(g), g.me),
        };
      })
      .sort((a, b) => porNombre(a.nombre, b.nombre) || a.id.localeCompare(b.id)),
  };
}
export type GruposParaDescargar = Awaited<ReturnType<typeof groupsExport>>;

/**
 * Lote 20 de la auditoría del 16-dic-2026: lo que necesitan la pestaña Estadísticas, el presupuesto y el resumen para
 * compartir (`lecturas/grupoEstadisticas.ts`). Las estadísticas se calculan en la página, porque el período depende de su
 * «hoy»; para ellas van `yo` y las `tasas` a la divisa del grupo (las de hoy, las mismas de «una sola moneda»).
 */
function estadisticasDe(g: WebGroupRows, source: GroupSource, divisa: string, convert: LatestConverter, preferida: string | null) {
  const meta = g.group ?? {};
  const tasas = tasasA(divisa, [...source.expenses.map((e) => e.currency), ...source.settlements.map((s) => s.currency), preferida], convert);
  const gastos = g.expenses.map((e) => ({
    id: str(e.sync_id),
    importe: amount(e.amount),
    divisa: code(e.currency_code),
    pagadoPor: str(e.paid_by_member_key),
    saldoInicial: bool(e.is_opening_balance),
    saldado: bool(e.is_settled),
  }));
  const nombres = new Map(g.members.map((m) => [str(m.member_key), str(m.display_name).trim()] as const));
  return {
    yo: g.me,
    tasas,
    presupuesto: divisa ? presupuestoDeGrupo(limiteDe(meta.budget_limit_amount), divisa, gastos, convert) : null,
    resumen: resumenDeGrupo(
      {
        divisa,
        simplificar: source.simplifyDebts,
        refDe: source.refDe,
        unaSolaMoneda: bool(meta.show_debts_in_single_currency),
        gastos,
        partes: g.shares.map((s, i) => ({ id: str(s.sync_id) || `#${i}`, gasto: str(s.expense_id), miembro: str(s.member_key), importe: amount(s.amount) })),
        pagos: g.settlements.map((s) => ({ de: str(s.from_member_key), a: str(s.to_member_key), importe: amount(s.amount), divisa: code(s.currency_code), confirmado: bool(s.is_confirmed) })),
        nombre: (k) => (nombres.has(k) ? (nombres.get(k) ?? "") : null),
      },
      convert,
    ),
    miBalance: miBalanceDe(source, g.me),
  };
}
