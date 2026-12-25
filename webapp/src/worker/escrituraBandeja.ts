/**
 * Escritura directa, parte 3: aprobar, editar y descartar los borradores de la Bandeja desde la web, sin abrir el iPhone.
 * Aprobar crea el registro y marca el borrador `approved` en la misma transacción (`web_approve_inbox_draft`); el
 * iPhone lo baja en su siguiente `/sync/pull` y deja de verlo como pendiente.
 *
 * Aprobar sigue a `DraftService.approveDraftCore` del iPhone (camino de un gasto o un ingreso propio):
 * - hace falta cuenta, importe y subcategoría; la divisa es la de la cuenta (la app guarda el registro en ella);
 * - la fecha no puede ser futura, por día (`DraftFutureDateLogic`); si el día es el del borrador se conserva su instante
 *   (`effectiveDate` = `date ?? created_at`); otro día, a mediodía de tu zona, como al crear un registro (parte 2);
 * - la nota y las etiquetas del borrador si la página no manda otras;
 * - las cuotas de una compra con tarjeta que trajo la conciliación (`cuotasAlGuardar`);
 * - el grupo `money` con la tasa del día, el mismo de la parte 2 (`grupoMoney`);
 * - antes de aprobar, las copias para pintar del borrador (`cacheDisplayValues`): Archivados las necesita.
 *
 * Fuera, y se dice (403 `no_permitido` o 400 en la subcategoría): los borradores de un grupo (se completan desde el
 * grupo), los de un pago programado (la base los rechaza: el iPhone marca además el pago como hecho) y marcarlo como
 * transferencia (el iPhone crea las dos patas y pide la otra cuenta). Tampoco aprende el comercio (`MerchantMemoryService`):
 * eso lo hace el iPhone con lo que aprueba él.
 *
 * Editar manda solo lo que cambia, con las copias que la Bandeja pinta (`cached_*`) y sin lo ya completado en
 * `needs_user_input`. Descartar deja el borrador `rejected` (pasa a Archivados), como `DraftService.reject`.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { utcDateKey } from "../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { num } from "../../../shared-core/src/logic/types";
import { loadPrefs, loadRates, resolvePreferredCurrency, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import { grupoMoney, instanteGuardable, leerDatos, NOMBRES_TRANSFERENCIA, NOTA_MAX } from "./escrituraMovimientos";
import { borradorPorId, cuotasAlGuardar, esBorradorDeGrupo, sinPermiso, type FilaBorrador } from "./lecturas/bandeja";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;
const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const IMPORTE_MAX = 1_000_000_000;
const ETIQUETAS_MAX = 20;

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed" | "conflict"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });

function uuid(v: unknown): string | null {
  return typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null;
}

function diaValido(v: unknown): v is string {
  if (typeof v !== "string") return false;
  const m = DAY_RE.exec(v);
  const t = m ? Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])) : Number.NaN;
  return !!m && !Number.isNaN(t) && new Date(t).toISOString().slice(0, 10) === v;
}

// ─── Lo que hay que leer antes de escribir ────────────────────────────────────────────────────────────────────

interface CuentaFila {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  type: string | null;
  is_archived: boolean | null;
}

interface SubLeida {
  id: string;
  nombre: string | null;
  categoria: string;
  esIngreso: boolean;
  esTransferencia: boolean;
  icono: string | null;
  color: string | null;
}

async function leerCuenta(ctx: ToolContext, id: string): Promise<CuentaFila | null> {
  const [f] = await ctx.reader.one<CuentaFila>("accounts", [["select", "sync_id,name,currency_code,type,is_archived"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  return f ?? null;
}

/** Una fila con su ícono y su color si la nube deja leerlos; si no, sin ellos (solo sirven para pintar la Bandeja). */
async function conAspecto(ctx: ToolContext, tabla: string, cols: string, aspecto: string, id: string): Promise<Record<string, unknown>[]> {
  const leer = (c: string) => ctx.reader.one<Record<string, unknown>>(tabla, [["select", c], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  try {
    return await leer(`${cols},${aspecto}`);
  } catch (e) {
    if (!sinPermiso(e)) throw e;
    return leer(cols);
  }
}

/** La subcategoría, su categoría y si es la de transferencia (la nube no guarda el papel: por el nombre, como la parte 2). */
async function leerSubcategoria(ctx: ToolContext, id: string): Promise<SubLeida | null> {
  const [sub] = await conAspecto(ctx, "subcategories", "sync_id,name,category_ref,is_system,is_default_seed", "icon_name", id) as {
    name: string | null;
    category_ref: string | null;
    is_system: boolean | null;
    is_default_seed: boolean | null;
    icon_name?: string | null;
  }[];
  if (!sub?.category_ref) return null;
  const [cat] = await conAspecto(ctx, "categories", "sync_id,is_income", "color_hex,icon_name", sub.category_ref) as {
    is_income: boolean | null;
    color_hex?: string | null;
    icon_name?: string | null;
  }[];
  if (!cat) return null;
  return {
    id: id.toLowerCase(),
    nombre: sub.name,
    categoria: sub.category_ref.toLowerCase(),
    esIngreso: cat.is_income === true,
    esTransferencia: !!sub.name && NOMBRES_TRANSFERENCIA.has(sub.name) && (sub.is_system === true || sub.is_default_seed === true),
    icono: sub.icon_name || cat.icon_name || null,
    color: cat.color_hex || null,
  };
}

interface Contexto {
  tz: string;
  preferida: string;
  hoy: Day;
}

async function contexto(ctx: ToolContext, nowMs: number, candidatas: (string | null)[]): Promise<Contexto> {
  const prefs = loadPrefs(ctx);
  const { tz } = await zoneOf(ctx, {}, prefs);
  const preferida = resolvePreferredCurrency(await prefs, candidatas).code;
  return { tz, preferida, hoy: dayInZone(new Date(nowMs), tz) };
}

/** Como al aprobar en la app: nunca un día futuro, y nada de hace más de 10 años. */
function fechaPermitida(fecha: string, c: Contexto): boolean {
  return fecha <= c.hoy && fecha >= addDays(c.hoy, -3650);
}

/** El instante de un día elegido a mano: hoy, ahora; otro día, a mediodía de tu zona. */
function instanteDe(fecha: string, c: Contexto, nowMs: number): string {
  if (fecha === c.hoy) return instanteGuardable(nowMs, c.tz);
  return new Date(zonedDayStartUtc(fecha as Day, c.tz).getTime() + 12 * 3_600_000).toISOString();
}

/** `effectiveDate` del borrador (`date ?? created_at`), en ms; `NaN` si no hay. */
function efectivaMs(b: FilaBorrador): number {
  const d = b.date ? Date.parse(b.date) : Number.NaN;
  return Number.isFinite(d) ? d : b.created_at ? Date.parse(b.created_at) : Number.NaN;
}

/** El borrador que se va a tocar: vivo, pendiente y no de un grupo. */
async function pendiente(ctx: ToolContext, id: string): Promise<{ ok: true; b: FilaBorrador } | Fallo> {
  const b = await borradorPorId(ctx, id);
  if (!b) return { ok: false, error: "not_found" };
  if (b.status_raw && b.status_raw !== "pending") return { ok: false, error: "conflict" };
  if (esBorradorDeGrupo(b)) return { ok: false, error: "not_allowed" };
  return { ok: true, b };
}

// ─── Aprobar ──────────────────────────────────────────────────────────────────────────────────────────────────

async function aprobar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  // `leerDatos` de la parte 2 en modo edición: sin `nota`, la del borrador.
  const leido = leerDatos(p.cuerpo, true);
  if (!leido.ok) return leido;
  const d = leido.value;
  if (d.tipo === "transferencia") return entrada("tipo");
  const ctx = p.lector;
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const b = r0.b;

  const subId = d.subcategoria === undefined ? uuid(b.subcategory_ref) : d.subcategoria;
  if (!subId) return entrada("subcategoria");
  const [cuenta, sub] = await Promise.all([leerCuenta(ctx, d.cuenta), leerSubcategoria(ctx, subId)]);
  const deLaCuenta = (b.account_ref ?? "").toLowerCase() === d.cuenta;
  // La cuenta archivada se conserva si ya era la del borrador; a otra archivada no se lleva.
  if (!cuenta || (cuenta.is_archived === true && !deLaCuenta)) return entrada("cuenta");
  if (!sub || sub.esTransferencia || sub.esIngreso !== (d.tipo === "ingreso")) return entrada("subcategoria");
  const divisa = (cuenta.currency_code ?? "").toUpperCase();
  if (!KNOWN_CURRENCIES.has(divisa) || (d.divisa && d.divisa !== divisa)) return entrada("divisa");

  const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
  if (!fechaPermitida(d.fecha, c)) return entrada("fecha");
  const ef = efectivaMs(b);
  const instante = Number.isFinite(ef) && dayInZone(new Date(ef), c.tz) === d.fecha ? instanteGuardable(ef, c.tz) : instanteDe(d.fecha, c, p.nowMs);
  const book = await loadRates(ctx, utcDateKey(instante) ?? instante.slice(0, 10));
  const amount = d.tipo === "gasto" ? -d.importe : d.importe;
  const nota = d.nota !== undefined ? d.nota : (b.note ?? "").trim();
  const etiquetas = d.etiquetas ?? (b.tag_refs ?? []).map((t) => uuid(t)).filter((t): t is string => !!t);

  // Las cuotas que trajo la conciliación, con el primer pago exacto del banco (`CuotasDelBorrador.de` en el iPhone).
  const cuotas = cuotasAlGuardar(b, d.tipo === "gasto", cuenta.type);
  const tea = cuotas ? Math.round(cuotas.tea * 1e8) / 1e8 : 0;

  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: d.fecha,
    ...grupoMoney(amount, divisa, c.preferida, instante, book),
    currency_code: divisa,
    note: nota || null,
    category_ref: sub.categoria,
    subcategory_ref: sub.id,
    account_ref: d.cuenta,
    ...(etiquetas.length ? { tag_refs: etiquetas } : {}),
    ...(cuotas
      ? {
          installment_count: cuotas.cuotas,
          installment_annual_rate: tea > 0 ? tea : null,
          installment_first_due_date: zonedDayStartUtc(cuotas.primerPago, c.tz).toISOString(),
        }
      : {}),
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  // Antes, las copias para pintar (`DraftService.cacheDisplayValues`): Archivados enseña lo guardado con ellas, y sin
  // nombre de cuenta no lo enseña (`isShownInArchive`). Si esto falla no se aprueba; si falla lo de después, el borrador
  // sigue pendiente con lo que la persona corrigió.
  const copias = empaquetar("inbox_drafts", {
    account_ref: d.cuenta,
    subcategory_ref: sub.id,
    cached_account_name: cuenta.name,
    cached_currency_code: divisa,
    cached_subcategory_name: sub.nombre,
    cached_subcategory_icon: sub.icono,
    cached_category_color_hex: sub.color,
  });
  if (!copias.ok) return entrada(copias.campo);
  const r1 = await p.rpc("web_update_inbox_draft", { p_sync_id: id, p_fields: copias.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r1.ok) return r1;
  const registro = crypto.randomUUID();
  const r = await p.rpc("web_approve_inbox_draft", { p_draft_id: id, p_tx_id: registro, p_tx_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, registro } };
}

// ─── Editar ───────────────────────────────────────────────────────────────────────────────────────────────────

interface CambiosBorrador {
  tipo?: "gasto" | "ingreso";
  importe?: number;
  /** `null`: sin cuenta. */
  cuenta?: string | null;
  subcategoria?: string | null;
  fecha?: string;
  nota?: string;
  etiquetas?: string[];
}

/** Valida lo que la página manda al editar un borrador: todo opcional, y lo que llega tiene que valer. */
export function leerCambios(cuerpo: unknown): { ok: true; value: CambiosBorrador } | Fallo {
  if (!cuerpo || typeof cuerpo !== "object" || Array.isArray(cuerpo)) return entrada("cuerpo");
  const b = cuerpo as Record<string, unknown>;
  const out: CambiosBorrador = {};
  if (b.tipo !== undefined) {
    if (b.tipo === "gasto" || b.tipo === "expense") out.tipo = "gasto";
    else if (b.tipo === "ingreso" || b.tipo === "income") out.tipo = "ingreso";
    else return entrada("tipo");
  }
  if (b.importe !== undefined) {
    const n = typeof b.importe === "number" && Number.isFinite(b.importe) ? Math.round(b.importe * 100) / 100 : Number.NaN;
    if (!(n > 0 && n <= IMPORTE_MAX)) return entrada("importe");
    out.importe = n;
  }
  for (const [k, campo] of [
    ["cuenta", "cuenta"],
    ["subcategoria", "subcategoria"],
  ] as const) {
    const v = b[k];
    if (v === undefined) continue;
    if (v === null || v === "") out[campo] = null;
    else {
      const u = uuid(v);
      if (!u) return entrada(campo);
      out[campo] = u;
    }
  }
  if (b.fecha !== undefined) {
    if (!diaValido(b.fecha)) return entrada("fecha");
    out.fecha = b.fecha;
  }
  if (b.nota !== undefined) {
    if (b.nota !== null && typeof b.nota !== "string") return entrada("nota");
    const limpio = (b.nota ?? "").replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim();
    if (limpio.length > NOTA_MAX) return entrada("nota");
    out.nota = limpio;
  }
  if (b.etiquetas !== undefined) {
    if (!Array.isArray(b.etiquetas) || b.etiquetas.length > ETIQUETAS_MAX) return entrada("etiquetas");
    const ids = b.etiquetas.map(uuid);
    if (ids.some((x) => x === null)) return entrada("etiquetas");
    out.etiquetas = [...new Set(ids as string[])];
  }
  return { ok: true, value: out };
}

async function editar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  const leido = leerCambios(p.cuerpo);
  if (!leido.ok) return leido;
  const d = leido.value;
  const ctx = p.lector;
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const b = r0.b;
  const plano: Record<string, unknown> = {};

  // El importe del borrador lleva su signo (gasto negativo), como el de un registro.
  const antes = num(b.amount);
  const tipo = d.tipo ?? (antes != null && antes > 0 ? "ingreso" : "gasto");
  const base = d.importe ?? (antes != null ? Math.abs(antes) : null);
  const amount = base == null ? null : tipo === "gasto" ? -base : base;
  if (amount != null && (antes == null || Math.abs(antes - amount) >= 0.005)) plano.amount = amount;

  const cuentaAntes = b.account_ref?.toLowerCase() ?? null;
  const cuentaDespues = d.cuenta === undefined ? cuentaAntes : d.cuenta;
  if (d.cuenta !== undefined && d.cuenta !== cuentaAntes) {
    if (d.cuenta === null) Object.assign(plano, { account_ref: null, cached_account_name: null, cached_currency_code: null });
    else {
      const cuenta = await leerCuenta(ctx, d.cuenta);
      if (!cuenta || cuenta.is_archived === true) return entrada("cuenta");
      Object.assign(plano, { account_ref: d.cuenta, cached_account_name: cuenta.name, cached_currency_code: cuenta.currency_code?.toUpperCase() ?? null });
    }
  }

  const subAntes = b.subcategory_ref?.toLowerCase() ?? null;
  const subDespues = d.subcategoria === undefined ? subAntes : d.subcategoria;
  if (d.subcategoria !== undefined && d.subcategoria !== subAntes) {
    if (d.subcategoria === null) Object.assign(plano, { subcategory_ref: null, cached_subcategory_name: null, cached_subcategory_icon: null, cached_category_color_hex: null });
    else {
      const sub = await leerSubcategoria(ctx, d.subcategoria);
      if (!sub || sub.esTransferencia || sub.esIngreso !== (tipo === "ingreso")) return entrada("subcategoria");
      Object.assign(plano, {
        subcategory_ref: sub.id,
        cached_subcategory_name: sub.nombre,
        cached_subcategory_icon: sub.icono,
        cached_category_color_hex: sub.color,
      });
    }
  }

  if (d.fecha !== undefined) {
    const c = await contexto(ctx, p.nowMs, []);
    const ef = efectivaMs(b);
    const diaAntes = b.date && Number.isFinite(ef) ? dayInZone(new Date(ef), c.tz) : null;
    if (d.fecha !== diaAntes) {
      if (!fechaPermitida(d.fecha, c)) return entrada("fecha");
      plano.date = instanteDe(d.fecha, c, p.nowMs);
    }
  }
  if (d.nota !== undefined && d.nota !== (b.note ?? "").trim()) plano.note = d.nota;
  if (d.etiquetas !== undefined) plano.tag_refs = d.etiquetas;

  // Lo que ya está completo deja de faltar (`DraftInputRequirement`).
  const faltaba = b.needs_user_input ?? [];
  const falta = faltaba.filter((n) => !((n === "account" && cuentaDespues) || (n === "subcategory" && subDespues) || (n === "amount" && amount != null)));
  if (falta.length !== faltaba.length) plano.needs_user_input = falta;

  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const paquete = empaquetar("inbox_drafts", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_update_inbox_draft", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id } };
}

// ─── Descartar ────────────────────────────────────────────────────────────────────────────────────────────────

async function descartar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  // La base comprueba que siga pendiente y que no sea de un grupo ni de un pago programado.
  const r = await p.rpc("web_discard_inbox_draft", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id } };
}

export const APROBAR_BORRADOR: RutaDeEscritura = { escribir: aprobar };
export const EDITAR_BORRADOR: RutaDeEscritura = { escribir: editar };
export const DESCARTAR_BORRADOR: RutaDeEscritura = { escribir: descartar };
