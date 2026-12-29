/**
 * Con qué está enlazado cada borrador de la Bandeja (YAL-821): de qué pago planificado sale, qué registro dejó al guardarse y
 * con qué se unió. Y las preguntas que salen de ahí: «¿Es el mismo gasto?» y «¿Es tu pago «Netflix»?».
 *
 * Todo sale de la vista `inbox_draft_links` (web9_01), que no trae el texto crudo. Sin web9_01 aplicada no hay lazos (`null`):
 * los pendientes planificados y unidos se enseñan solo para leer y no se pregunta nada.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { convertOn, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { loadRates, type ToolContext } from "../../../../shared-core/src/toolCore";
import { skipKey, skippedKeys } from "../../../../shared-core/src/logic/schedule";
import { dayInZone } from "../../../../shared-core/src/logic/dates";
import type { PagoDeBandeja } from "../bandejaPagos";
import {
  consumoDeRegistro,
  fuenteDe,
  pagosPosibles,
  parejasPosibles,
  ultimos4,
  type Campos,
  type Convertir,
  type Entrada,
  type Hechos,
  type PagoPosible,
  type Pareja,
  type Planificado,
  type RegistroDeUnion,
} from "../bandejaUnion";
import { sinPermiso, type FilaBorrador } from "./bandeja";

export const VISTA_LAZOS = "inbox_draft_links";
export const COLUMNAS_LAZO = "sync_id,status_raw,source_type_raw,payment_ref,approved_ref,joined,join_info,notice_currency";
export const COLUMNAS_PAGO =
  "sync_id,name,note,amount,currency_code,is_variable_amount,transaction_type,account_ref,subcategory_ref,tag_refs,payment_category," +
  "is_recurring,is_active,recurrence_type,recurrence_interval,next_due_date,day_of_month,selected_weekdays,yearly_month,yearly_day," +
  "end_date,last_paid_date,skipped_dates_raw,group_zone_id,sale_person_zone_id";

export interface Lazo {
  sync_id: string;
  status_raw: string | null;
  source_type_raw: string | null;
  payment_ref: string | null;
  approved_ref: string | null;
  joined: boolean;
  /** `null` con `joined`: el registro es de una versión que la web no conoce. */
  join_info: RegistroDeUnion | null;
  notice_currency: string | null;
}
export type Lazos = ReadonlyMap<string, Lazo>;

const min = (v: string | null | undefined) => v?.toLowerCase() ?? null;
const numero = (v: number | string | null | undefined) => {
  const n = v === null || v === undefined || v === "" ? Number.NaN : Number(v);
  return Number.isFinite(n) ? n : null;
};

/** Los lazos que cumplen el filtro, o `null` si la nube aún no tiene web9_01. */
export async function leerLazos(ctx: ToolContext, filtros: [string, string][]): Promise<Lazos | null> {
  try {
    const { rows } = await ctx.reader.all<Lazo>(VISTA_LAZOS, [["select", COLUMNAS_LAZO], ...filtros, ["order", "sync_id.asc"]]);
    return new Map(rows.map((l) => [l.sync_id.toLowerCase(), l]));
  } catch (e) {
    if (!sinPermiso(e)) throw e;
    return null;
  }
}

/** De estos registros, cuáles salieron de un borrador de esa misma fuente. `null`: no se puede saber. */
export async function deLaMismaFuente(ctx: ToolContext, registros: string[], origen: string): Promise<Set<string> | null> {
  if (!registros.length) return new Set();
  const lazos = await leerLazos(ctx, [["approved_ref", `in.(${registros.slice(0, 100).join(",")})`], ["source_type_raw", `eq.${origen}`]]);
  return lazos && new Set([...lazos.values()].map((l) => min(l.approved_ref)).filter((x): x is string => !!x));
}

export async function leerPagos(ctx: ToolContext, filtros: [string, string][] = []): Promise<PagoDeBandeja[]> {
  const { rows } = await ctx.reader.all<PagoDeBandeja>("scheduled_payments", [["select", COLUMNAS_PAGO], NOT_DELETED, ...filtros, ["order", "sync_id.asc"]]);
  return rows;
}

const instante = (v: string | null | undefined) => {
  const t = v ? Date.parse(v) : Number.NaN;
  return Number.isFinite(t) ? t : null;
};

/** La fecha de la ocurrencia que sostiene (`scheduledOccurrenceDate`): la de antes de unirse con un cargo del banco. */
export function fechaDeOcurrencia(b: FilaBorrador, lazo: Lazo | undefined): string | null {
  const r = lazo?.join_info;
  if (r?.holderSource.source === "planned" && typeof r.holderBefore.date === "number") return new Date(r.holderBefore.date).toISOString();
  return b.date ?? b.created_at;
}

export function camposDe(b: FilaBorrador): Campos {
  const out: Campos = { note: b.note ?? "" };
  const importe = numero(b.amount);
  const fecha = instante(b.date);
  if (importe !== null) out.amount = importe;
  if (fecha !== null) out.date = fecha;
  if (b.account_ref) out.accountShortcutID = b.account_ref.toUpperCase();
  if (b.subcategory_ref) out.subcategoryShortcutID = b.subcategory_ref.toUpperCase();
  if (b.cached_currency_code) out.cachedCurrencyCode = b.cached_currency_code;
  return out;
}

/** Lo que se sabe de la fuente de un pendiente suelto (`derivedFacts`). `null`: no entra en el emparejador. */
export function hechosDe(b: FilaBorrador, lazo: Lazo | undefined, divisaCuenta: string | null): Hechos | null {
  const fuente = fuenteDe(b.source_type_raw, b.evidence);
  if (!fuente || b.split_group_zone_id) return null;
  const moneda = divisaCuenta ?? b.cached_currency_code ?? (fuente === "applePay" ? (lazo?.notice_currency ?? null) : null);
  const last4 = fuente === "bankEmail" ? ultimos4(b.evidence?.split("****")[1]) : null;
  return {
    source: fuente,
    ...(moneda ? { currencyCode: moneda.toUpperCase() } : {}),
    ...(last4 ? { last4 } : {}),
    hasExactTime: fuente === "applePay" || fuente === "bankNotice",
  };
}

const PLANIFICADOS = new Set(["scheduledPayment", "subscription"]);

/** El consumo de un pendiente, para emparejarlo. `null`: no entra. */
export function entradaDe(b: FilaBorrador, lazo: Lazo | undefined, divisaCuenta: string | null): Entrada | null {
  const creado = instante(b.created_at) ?? 0;
  if (lazo?.joined) {
    const r = lazo.join_info;
    if (!r) return null;
    const planificado = r.holderSource.source === "planned" && !!lazo.payment_ref && PLANIFICADOS.has(b.source_type_raw ?? "");
    if ((!planificado && !fuenteDe(b.source_type_raw, b.evidence)) || numero(b.amount) === null) return null;
    const consumo = consumoDeRegistro(r, creado);
    return consumo && { id: b.sync_id, consumo, suelto: false, creado };
  }
  const h = hechosDe(b, lazo, divisaCuenta);
  const importe = numero(b.amount);
  if (!h || importe === null) return null;
  return {
    id: b.sync_id,
    suelto: true,
    creado,
    consumo: [
      {
        fuente: h.source as Entrada["consumo"][0]["fuente"],
        importe,
        moneda: h.currencyCode ?? null,
        fecha: instante(b.date) ?? creado,
        horaExacta: h.hasExactTime,
        cuenta: min(b.account_ref),
        last4: h.last4 ?? null,
        comercio: b.note,
      },
    ],
  };
}

export const importeDelPago = (p: PagoDeBandeja) => Math.abs(numero(p.amount) ?? 0) * (p.transaction_type === "income" ? 1 : -1);

/** Los pagos con los que puede casar un cargo (`InboxPlannedTargets`): su pendiente, o su próxima fecha si aún no lo tiene. */
export function planificados(
  pagos: PagoDeBandeja[],
  pendientes: FilaBorrador[],
  lazos: Lazos,
  divisaDe: (cuenta: string | null | undefined) => string | null,
  tz: string,
): (Planificado & { borrador: string | null })[] {
  const alias = new Map<string, string[]>();
  const suyo = new Map<string, FilaBorrador>();
  for (const l of lazos.values()) {
    const ref = min(l.payment_ref);
    if (ref && l.join_info?.holderSource.source === "planned" && (l.status_raw === "pending" || l.status_raw === "approved")) {
      alias.set(ref, [...(alias.get(ref) ?? []), ...l.join_info.members.map((m) => m.fields.note)]);
    }
  }
  const cuando = (b: FilaBorrador) => instante(b.date) ?? instante(b.created_at) ?? 0;
  for (const b of pendientes) {
    const ref = min(lazos.get(b.sync_id.toLowerCase())?.payment_ref);
    if (!ref || b.split_group_zone_id || !PLANIFICADOS.has(b.source_type_raw ?? "")) continue;
    const otro = suyo.get(ref);
    if (!otro || cuando(b) < cuando(otro)) suyo.set(ref, b);
  }
  const out: (Planificado & { borrador: string | null })[] = [];
  for (const p of pagos) {
    if (p.is_active === false || p.group_zone_id || !p.next_due_date) continue;
    const id = p.sync_id.toLowerCase();
    const comun = { pago: id, nombre: p.name ?? "", alias: alias.get(id) ?? [] };
    const b = suyo.get(id);
    if (b) {
      const lazo = lazos.get(b.sync_id.toLowerCase());
      if (lazo?.joined && !lazo.join_info) continue;
      out.push({
        ...comun,
        borrador: b.sync_id,
        importe: numero(b.amount) ?? importeDelPago(p),
        moneda: (divisaDe(b.account_ref) ?? b.cached_currency_code ?? p.currency_code)?.toUpperCase() ?? null,
        estimado: p.is_variable_amount === true && !lazo?.joined,
        cuenta: min(b.account_ref),
        vence: cuando(b),
        ocupadas: lazo?.join_info?.members.map((m) => m.facts.source) ?? [],
      });
      continue;
    }
    const dia = dayInZone(p.next_due_date, tz);
    if (skippedKeys(p as never).has(skipKey(dia, tz)) || (p.last_paid_date && dayInZone(p.last_paid_date, tz) >= dia)) continue;
    out.push({
      ...comun,
      borrador: null,
      importe: importeDelPago(p),
      moneda: p.currency_code?.toUpperCase() ?? null,
      estimado: p.is_variable_amount === true,
      cuenta: min(p.account_ref),
      vence: Date.parse(p.next_due_date),
      ocupadas: [],
    });
  }
  return out;
}

/** La tasa del día de cada cargo, si hacen falta tasas. Sin ellas, dos monedas distintas no casan. */
export async function convertidor(ctx: ToolContext, monedas: (string | null)[], fechas: number[]): Promise<Convertir> {
  const nada: Convertir = () => null;
  if (new Set(monedas.filter(Boolean)).size < 2 || !fechas.length) return nada;
  const dia = (ms: number) => utcDateKey(new Date(ms)) as string;
  let libro: RateBook;
  try {
    libro = await loadRates(ctx, dia(Math.min(...fechas)), dia(Math.max(...fechas)));
  } catch {
    return nada;
  }
  return (importe, de, a, fecha) => {
    const c = convertOn(importe, de, a, dia(fecha), libro);
    return c && { importe: c.value, exacta: c.quality === "exact" };
  };
}

/** El pago por el que se pregunta, para pintarlo. */
export interface PagoDePregunta {
  id: string;
  nombre: string;
  importe: number;
  divisa: string | null;
  estimado: boolean;
  vence: string;
  /** El pendiente que ese pago ya tiene, o `null`. */
  borrador: string | null;
}
/** Todas las posibles: el cliente quita las que la persona ya contestó en ese navegador y elige una por pendiente. */
export interface Preguntas {
  parejas: Pareja[];
  pagos: PagoPosible[];
  planificados: PagoDePregunta[];
}
export const SIN_PREGUNTAS: Preguntas = { parejas: [], pagos: [], planificados: [] };

export async function preguntasDe(ctx: ToolContext, pendientes: FilaBorrador[], lazos: Lazos, pagos: PagoDeBandeja[], lookup: Lookup | null, tz: string): Promise<Preguntas> {
  const divisaDe = (id: string | null | undefined) => (id ? (lookup?.accounts.get(id) ?? lookup?.accounts.get(id.toLowerCase()))?.currency_code ?? null : null);
  const entradas = pendientes
    .map((b) => entradaDe(b, lazos.get(b.sync_id.toLowerCase()), divisaDe(b.account_ref)))
    .filter((e): e is Entrada => !!e);
  if (!entradas.length) return SIN_PREGUNTAS;
  const planes = planificados(pagos, pendientes, lazos, divisaDe, tz);
  const convertir = await convertidor(
    ctx,
    [...entradas.flatMap((e) => e.consumo.map((c) => c.moneda)), ...planes.map((p) => p.moneda)],
    entradas.flatMap((e) => e.consumo.map((c) => c.fecha)),
  );
  const entorno = { tz, convertir };
  const posibles = pagosPosibles(
    entradas.filter((e) => e.consumo[0]?.fuente !== "planned"),
    planes,
    entorno,
  );
  const usados = new Set(posibles.map((p) => p.pago));
  return {
    parejas: parejasPosibles(entradas, entorno),
    pagos: posibles,
    planificados: planes
      .filter((p) => usados.has(p.pago))
      .map((p) => ({ id: p.pago, nombre: p.nombre, importe: p.importe, divisa: p.moneda, estimado: p.estimado, vence: dayInZone(new Date(p.vence), tz), borrador: p.borrador })),
  };
}
