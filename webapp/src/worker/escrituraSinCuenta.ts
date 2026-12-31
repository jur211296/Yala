/**
 * Los registros que se quedaron sin cuenta: cuáles son y pasarlos a una (PANEL-34), por las dos funciones de web9_30. Es
 * `OrphanedRecordsService` de la app, con las reglas de eliminar una cuenta (`escrituraCuentas.ts`), salvo una: nunca se bloquea por la
 * moneda. Una transferencia en otra pasa tal cual, porque un registro sin cuenta no tiene otra salida.
 *
 * Todo o nada, como al eliminar una cuenta: si a un registro le falta el tipo de cambio de su día, no se mueve ninguno. La `huella` es
 * lo que la persona vio; si algo cambió desde entonces, la base responde `yala_conflict`.
 */
import { dayInZone } from "../../../shared-core/src/logic/dates";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { num } from "../../../shared-core/src/logic/types";
import { loadLookup, loadRates } from "../../../shared-core/src/toolCore";
import type { RegistrosSinCuenta } from "../client/app/api";
import { convertir, leerCuentas, type Conversion, type Inventario, type RegistroDeCuenta } from "./escrituraCuentas";
import { claveDe, contexto } from "./escrituraMovimientos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const HUELLA_RE = /^[0-9a-f]{32}$/;
/** Cuántos se enseñan antes de «Y N más» (`OrphanedRecordsSheet.listedLimit`). */
const EN_LA_LISTA = 20;

export interface SinCuenta extends Omit<RegistroDeCuenta, "partner_amount" | "partner_date" | "installments" | "created_at" | "meta_ref"> {
  note: string | null;
  subcategory: string | null;
  category: string | null;
  /** Las dos patas de la transferencia están aquí: acabarían en la misma cuenta, y se quitan. */
  inside: boolean;
}

interface Destino {
  id: string;
  nombre: string;
  divisa: string;
}

async function leer(p: PeticionDeEscritura): Promise<{ ok: true; tx: SinCuenta[]; huella: string } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const r = await p.rpc("web_orphan_records", {});
  if (!r.ok) return r;
  return { ok: true, tx: (r.value.tx ?? []) as SinCuenta[], huella: String(r.value.huella ?? "") };
}

/** La moneda que más se repite; a igualdad, la primera por orden (`mostFrequentCurrency`). */
export function monedaDeSiempre(tx: readonly { currency: string }[]): string | null {
  const veces = new Map<string, number>();
  for (const t of tx) veces.set(t.currency, (veces.get(t.currency) ?? 0) + 1);
  return [...veces].sort(([a, n], [b, m]) => m - n || (a < b ? -1 : 1))[0]?.[0] ?? null;
}

/** Las cuentas a las que se puede: sin archivadas ni las del sistema; primero las de la moneda que más se repite. */
async function destinos(p: PeticionDeEscritura, tx: readonly SinCuenta[]): Promise<Destino[]> {
  const suya = monedaDeSiempre(tx);
  return (await leerCuentas(p.lector))
    .filter((x) => x.is_archived !== true && x.is_system_account !== true)
    .map((x) => ({ id: x.sync_id.toLowerCase(), nombre: x.name ?? "", divisa: (x.currency_code ?? "USD").toUpperCase() }))
    .sort((x, y) => Number(y.divisa === suya) - Number(x.divisa === suya) || x.nombre.localeCompare(y.nombre, undefined, { numeric: true }));
}

/** Qué pasa al moverlos a esa cuenta (`OrphanedRecordsLogic.moveOutcome`). */
export function queCambia(tx: readonly SinCuenta[], d: Pick<Destino, "id" | "divisa">): { quedan: number; convierte: number; tal_cual: number; quitadas: number } {
  const seQuita = (t: SinCuenta) => t.inside || t.partner_account === d.id;
  const quedan = tx.filter((t) => !seQuita(t));
  const enOtra = quedan.filter((t) => t.currency !== d.divisa);
  return { quedan: quedan.length, convierte: enOtra.filter((t) => t.blocked === null).length, tal_cual: enOtra.filter((t) => t.blocked !== null).length, quitadas: tx.length - quedan.length };
}

/** Lo que hay que convertir, con la conversión de eliminar una cuenta. */
async function conversiones(p: PeticionDeEscritura, tx: readonly SinCuenta[], a: readonly Destino[]): Promise<(d: Destino) => Conversion> {
  const dias = tx.filter((t) => t.date && t.blocked === null && a.some((d) => d.divisa !== t.currency)).map((t) => claveDe(t.date!)).sort();
  const [c, book] = await Promise.all([contexto(p.lector, p.nowMs, a.map((d) => d.divisa)), dias.length === 0 ? buildRateBook([]) : loadRates(p.lector, dias[0]!, dias[dias.length - 1]!)]);
  const inv = { account: { currency: "" }, tx: tx.filter((t) => !t.inside), drafts: [], scheduled: [], favorites: [], budgets: [], huella: "" } as unknown as Inventario;
  return (d) => convertir({ ...inv, account: { ...inv.account, currency: d.divisa } }, d.divisa, d.id, c, new Date(p.nowMs).toISOString(), book);
}

async function ver(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const r = await leer(p);
  if (!r.ok) return r;
  const [lista, lookup, c] = await Promise.all([destinos(p, r.tx), loadLookup(p.lector), contexto(p.lector, p.nowMs, [])]);
  const conv = await conversiones(p, r.tx, lista);
  const body: RegistrosSinCuenta = {
    huella: r.huella,
    n: r.tx.length,
    registros: r.tx.slice(0, EN_LA_LISTA).map((t) => ({
      id: t.id,
      // La nota y, si no hay, su subcategoría o su categoría: lo que enseña la fila de Registros.
      nombre: t.note?.trim() || (t.subcategory && lookup.subcategories.get(t.subcategory)?.name) || (t.category && lookup.categories.get(t.category)?.name) || null,
      dia: t.local_day ?? (t.date ? dayInZone(t.date, c.tz) : null),
      importe: num(t.amount) ?? 0,
      divisa: t.currency,
    })),
    destinos: lista.map((d) => ({ ...d, ...queCambia(r.tx, d), faltan_tasas: conv(d).faltan.length > 0 })),
  };
  return { ok: true, status: 200, body };
}

async function mover(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = (p.cuerpo && typeof p.cuerpo === "object" ? p.cuerpo : {}) as { a?: unknown; divisa?: unknown; huella?: unknown };
  if (typeof o.a !== "string" || !UUID_RE.test(o.a)) return { ok: false, error: "invalid", campo: "a" };
  if (typeof o.huella !== "string" || !HUELLA_RE.test(o.huella)) return { ok: false, error: "invalid", campo: "huella" };
  const r = await leer(p);
  if (!r.ok) return r;
  if (r.huella !== o.huella || r.tx.length === 0) return { ok: false, error: "conflict" };
  const a = o.a.toLowerCase();
  const destino = (await destinos(p, r.tx)).find((d) => d.id === a);
  if (!destino) return { ok: false, error: "not_allowed" };
  // La cuenta cambió de moneda desde que se enseñó: se convertiría algo que nadie confirmó.
  if (o.divisa !== destino.divisa) return { ok: false, error: "conflict" };
  const conv = (await conversiones(p, r.tx, [destino]))(destino);
  if (conv.faltan.length > 0) return { ok: false, error: "invalid", campo: "tasas" };
  const hecho = await p.rpc("web_adopt_orphans", { p_to: a, p_huella: r.huella, p_conv: { tx_items: conv.conv.tx_items }, p_row_hlc: p.reloj.siguiente() });
  if (!hecho.ok) return hecho;
  return { ok: true, status: 200, body: { movidos: Number(hecho.value.moved ?? 0) } };
}

export const VER_SIN_CUENTA: RutaDeEscritura = { escribir: ver };
export const MOVER_SIN_CUENTA: RutaDeEscritura = { escribir: mover };
