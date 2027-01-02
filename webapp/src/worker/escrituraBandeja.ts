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
 * - las cuotas que elige la persona en un gasto con tarjeta de crédito (`cuotas`: `null`, de una vez) o, si no las toca, las
 *   que trajo la conciliación (`cuotasAlGuardar`);
 * - el grupo `money` con la tasa del día, el mismo de la parte 2 (`grupoMoney`);
 * - antes de aprobar, las copias para pintar del borrador (`cacheDisplayValues`): Archivados las necesita.
 *
 * Un pendiente que sale de un pago planificado, o que Yala unió, va por las funciones de `web9_01` (YAL-821): guardarlo deja
 * el pago hecho y mueve su próxima fecha; descartarlo salta esa fecha (`bandejaPagos.ts`). Sin `web9_01`, la base los
 * rechaza (403 `no_permitido`).
 *
 * Antes de guardar se mira si ya hay un registro parecido, con los datos corregidos (`duplicadoAlGuardar`). Si lo hay no se
 * guarda y se responde 409 `duplicado` con el registro; la página pregunta y, si la persona quiere, repite con
 * `aunqueSeParezca`.
 *
 * Un ingreso con `devolucion_de: <gasto>` se guarda como devolución de ese gasto (`DraftService.approveDraftAsRefund`), con su categoría y
 * en una sola transacción (web9_35). La memoria de comercios no aprende nada: quien devuelve no es un comercio de esa categoría.
 *
 * Aparte: completar los de un grupo (`escrituraBandejaGrupos.ts`) y guardar uno como transferencia
 * (`escrituraBandejaTransferencia.ts`). Aquí los dos responden 403 `no_permitido` o 400.
 *
 * Tras guardar, la memoria de comercios aprende la categoría elegida para ese nombre (`MerchantMemoryService.updateMemory`): si
 * decía otra, se corrige, y el iPhone la propone la próxima vez. Es un extra (`web9_26`): si falla, lo guardado sigue bien.
 *
 * `POST /api/bandeja/digitos` guarda en una cuenta sin número los 4 últimos dígitos del aviso del banco, enmascarados.
 *
 * Editar manda solo lo que cambia, con las copias que la Bandeja pinta (`cached_*`) y sin lo ya completado en
 * `needs_user_input`. Descartar deja el borrador `rejected` (pasa a Archivados), como `DraftService.reject`.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { utcDateKey } from "../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { num } from "../../../shared-core/src/logic/types";
import { firstWeekday, loadPrefs, loadRates, resolvePreferredCurrency, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import { gastoConDevoluciones, grupoMoney, instanteGuardable, leerDatos, NOMBRES_TRANSFERENCIA } from "./escrituraMovimientos";
import { IMPORTE_MAX, NOTA_MAX, PRIMER_DIA } from "./topes";
import { alDescartar, alGuardar, type CambioDePago, type Calendario, type PagoDeBandeja } from "./bandejaPagos";
import { canonico } from "../client/app/conciliadorMotor";
import { columnasDeCuotas, diasDe, leerElegidas, leerTarjeta, TARJETA, type Elegidas } from "./escrituraCuotas";
import { borradorPorId, cuotasAlGuardar, digitosDe, duplicadoAlGuardar, esBorradorDeGrupo, sinPermiso, type FilaBorrador } from "./lecturas/bandeja";
import { ultimos4DeCuenta } from "./lecturas/cuentaSola";
import { primeraCuota } from "./lecturas/cuotasCalculo";
import { fechaDeOcurrencia, leerLazos, leerPagos, type Lazo } from "./lecturas/bandejaLazos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;
const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const ETIQUETAS_MAX = 20;

export type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed" | "conflict" | "disabled"; campo?: string };
export const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });

export function uuid(v: unknown): string | null {
  return typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null;
}

function diaValido(v: unknown): v is string {
  if (typeof v !== "string") return false;
  const m = DAY_RE.exec(v);
  const t = m ? Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3])) : Number.NaN;
  return !!m && !Number.isNaN(t) && new Date(t).toISOString().slice(0, 10) === v;
}

// ─── Lo que hay que leer antes de escribir ────────────────────────────────────────────────────────────────────

export interface CuentaFila {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  type: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
}

export interface SubLeida {
  id: string;
  nombre: string | null;
  categoria: string;
  esIngreso: boolean;
  esTransferencia: boolean;
  icono: string | null;
  color: string | null;
}

export async function leerCuenta(ctx: ToolContext, id: string): Promise<CuentaFila | null> {
  const [f] = await ctx.reader.one<CuentaFila>("accounts", [["select", "sync_id,name,currency_code,type,is_archived,is_system_account"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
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
export async function leerSubcategoria(ctx: ToolContext, id: string): Promise<SubLeida | null> {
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

export interface Contexto {
  tz: string;
  preferida: string;
  hoy: Day;
}

export async function contexto(ctx: ToolContext, nowMs: number, candidatas: (string | null)[]): Promise<Contexto> {
  const prefs = loadPrefs(ctx);
  const { tz } = await zoneOf(ctx, {}, prefs);
  const preferida = resolvePreferredCurrency(await prefs, candidatas).code;
  return { tz, preferida, hoy: dayInZone(new Date(nowMs), tz) };
}

/** Como al aprobar en la app: nunca un día futuro, y hacia atrás sin límite. */
export function fechaPermitida(fecha: string, c: Contexto): boolean {
  return fecha <= c.hoy && fecha >= PRIMER_DIA;
}

/** El instante de un día elegido a mano: hoy, ahora; otro día, a mediodía de tu zona. */
export function instanteDe(fecha: string, c: Contexto, nowMs: number): string {
  if (fecha === c.hoy) return instanteGuardable(nowMs, c.tz);
  return new Date(zonedDayStartUtc(fecha as Day, c.tz).getTime() + 12 * 3_600_000).toISOString();
}

/** `effectiveDate` del borrador (`date ?? created_at`), en ms; `NaN` si no hay. */
export function efectivaMs(b: FilaBorrador): number {
  const d = b.date ? Date.parse(b.date) : Number.NaN;
  return Number.isFinite(d) ? d : b.created_at ? Date.parse(b.created_at) : Number.NaN;
}

/** El borrador que se va a tocar: vivo, pendiente y no de un grupo. */
export async function pendiente(ctx: ToolContext, id: string): Promise<{ ok: true; b: FilaBorrador } | Fallo> {
  const b = await borradorPorId(ctx, id);
  if (!b) return { ok: false, error: "not_found" };
  if (b.status_raw && b.status_raw !== "pending") return { ok: false, error: "conflict" };
  if (esBorradorDeGrupo(b)) return { ok: false, error: "not_allowed" };
  return { ok: true, b };
}

/** 409 `cambio`: no se guardó nada porque algo cambió mientras se miraba, y el pendiente sigue en la Bandeja. */
export const CAMBIO: RespuestaDeEscritura = { ok: true, status: 409, body: { error: "cambio" } };

/** Un `conflict` o `not_found` puede ser del pendiente o de lo que se eligió con él: si sigue ahí, es `cambio`. */
export async function algoCambio(ctx: ToolContext, id: string, r: Extract<RespuestaDeEscritura, { ok: false }>): Promise<RespuestaDeEscritura> {
  if (r.error !== "conflict" && r.error !== "not_found") return r;
  const b = await borradorPorId(ctx, id);
  return b && (b.status_raw ?? "pending") === "pending" ? CAMBIO : r;
}

// ─── El pago del que sale ─────────────────────────────────────────────────────────────────────────────────────

/** El lazo de un borrador. `undefined`: la nube aún no tiene `web9_01`. */
export async function lazoDe(ctx: ToolContext, id: string): Promise<Lazo | undefined> {
  return (await leerLazos(ctx, [["sync_id", `eq.${id}`]]))?.get(id);
}

export async function pagoPorId(ctx: ToolContext, id: string | null | undefined): Promise<PagoDeBandeja | null> {
  return id ? ((await leerPagos(ctx, [["sync_id", `eq.${id}`]]))[0] ?? null) : null;
}

export async function calendario(ctx: ToolContext): Promise<Calendario> {
  const prefs = loadPrefs(ctx);
  const { tz } = await zoneOf(ctx, {}, prefs);
  return { tz, primerDia: firstWeekday(await prefs, {}) };
}

/** Lo que la base necesita para mover el pago: lo leído, para no pisar un cambio de en medio, y lo que cambia. */
export function movimientoDePago(p: PagoDeBandeja | null, set: CambioDePago): Record<string, unknown> | null {
  if (!p) return null;
  const { last_paid_date, next_due_date, is_active, skipped_dates_raw } = p;
  return { id: p.sync_id.toLowerCase(), expect: { last_paid_date, next_due_date, is_active, skipped_dates_raw }, set };
}

/** `empaquetar` valida y da formato por unidad; las funciones de `web9_01` reciben las columnas del borrador planas. */
export function columnas(plano: Record<string, unknown>): { ok: true; cols: Record<string, unknown> } | { ok: false; campo: string } {
  const r = empaquetar("inbox_drafts", plano);
  return r.ok ? { ok: true, cols: Object.assign({}, ...Object.values(r.campos)) } : { ok: false, campo: r.campo };
}

// ─── Aprobar ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Las cuotas elegidas en la página: sin `cuotas`, las que traiga el borrador; `null`, ninguna. */
function leerCuotas(cuerpo: unknown): { ok: true; value: Elegidas | null | undefined } | Fallo {
  const c = (cuerpo as { cuotas?: unknown }).cuotas;
  if (c === undefined || c === null) return { ok: true, value: c };
  if (typeof c !== "object" || Array.isArray(c)) return entrada("cuotas");
  return leerElegidas(c as Record<string, unknown>);
}

/** Lo que Yala recuerda de este comercio. Nunca rompe lo guardado: si la nube no puede, se queda como estaba. */
async function aprenderComercio(p: PeticionDeEscritura, nota: string, subcategoria: string): Promise<void> {
  const nombre = canonico(nota).slice(0, 200);
  const crudo = nota.slice(0, 200).trim();
  if (!nombre || !crudo) return;
  try {
    const r = await p.rpc("web_learn_choice", { p_id: crypto.randomUUID(), p_nombre: nombre, p_crudo: crudo, p_subcategoria: subcategoria, p_row_hlc: p.reloj.siguiente() });
    if (!r.ok) console.log(JSON.stringify({ evento: "web_bandeja_sin_aprender", motivo: r.error }));
  } catch {
    console.log(JSON.stringify({ evento: "web_bandeja_sin_aprender", motivo: "excepcion" }));
  }
}

/** Cómo se llama en la Bandeja un ingreso guardado como devolución: `devolucion.ingreso.nombre` del iPhone. */
export const DEVOLUCION_DE_GASTO: Readonly<Record<string, string>> = {
  es: "Devolución de gasto",
  "es-419": "Devolución de gasto",
  "es-AR": "Devolución de gasto",
  "es-ES": "Devolución de gasto",
  en: "Expense refund",
  "en-GB": "Expense refund",
  "pt-BR": "Reembolso de despesa",
  pt: "Reembolso de despesa",
  "pt-PT": "Reembolso de despesa",
  fr: "Remboursement de dépense",
  de: "Rückerstattung",
  it: "Rimborso di spesa",
  nl: "Terugbetaling van uitgave",
  pl: "Zwrot wydatku",
  ja: "支出の返金",
  "zh-Hans": "支出退款",
};

/** «Devolución de gasto • Cena con amigos», con el ícono y el color de un ingreso (`approveDraftAsRefund`). */
function pintaDeDevolucion(idioma: unknown, gasto: string | null): { nombre: string; icono: string; color: string } {
  const de = typeof idioma === "string" && Object.hasOwn(DEVOLUCION_DE_GASTO, idioma) ? DEVOLUCION_DE_GASTO[idioma]! : DEVOLUCION_DE_GASTO.es!;
  return { nombre: gasto ? `${de} • ${gasto}` : de, icono: "arrow.uturn.backward", color: "0F7A80" };
}

async function aprobar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  // `leerDatos` de la parte 2 en modo edición: sin `nota`, la del borrador.
  const leido = leerDatos(p.cuerpo, true);
  if (!leido.ok) return leido;
  const d = leido.value;
  if (d.tipo === "transferencia") return entrada("tipo");
  const pedidas = leerCuotas(p.cuerpo);
  if (!pedidas.ok) return pedidas;
  const ctx = p.lector;
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const b = r0.b;

  const gastoId = d.devolucionDe ?? null;
  const gasto = gastoId ? await gastoConDevoluciones(ctx, gastoId) : null;
  if (gastoId && !gasto) return entrada("devolucion_de");
  // Una devolución lleva la categoría de su gasto: la pone la base.
  const subId = gasto ? uuid(gasto.subcategory_ref) : d.subcategoria === undefined ? uuid(b.subcategory_ref) : d.subcategoria;
  if (!subId && !gasto) return entrada("subcategoria");
  const [cuenta, sub] = await Promise.all([leerCuenta(ctx, d.cuenta), subId ? leerSubcategoria(ctx, subId) : null]);
  const deLaCuenta = (b.account_ref ?? "").toLowerCase() === d.cuenta;
  // La cuenta archivada se conserva si ya era la del borrador; a otra archivada no se lleva.
  if (!cuenta || (cuenta.is_archived === true && !deLaCuenta)) return entrada("cuenta");
  if (!gasto && (!sub || sub.esTransferencia || sub.esIngreso !== (d.tipo === "ingreso"))) return entrada("subcategoria");
  const divisa = (cuenta.currency_code ?? "").toUpperCase();
  if (!KNOWN_CURRENCIES.has(divisa) || (d.divisa && d.divisa !== divisa)) return entrada("divisa");

  // Solo un gasto con tarjeta de crédito va en cuotas (`CuotasChipLogic.muestraChip`).
  if (pedidas.value && (d.tipo !== "gasto" || cuenta.type !== TARJETA)) return entrada("cuotas");

  const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
  if (!fechaPermitida(d.fecha, c)) return entrada("fecha");
  const ef = efectivaMs(b);
  const instante = Number.isFinite(ef) && dayInZone(new Date(ef), c.tz) === d.fecha ? instanteGuardable(ef, c.tz) : instanteDe(d.fecha, c, p.nowMs);
  const lazo = await lazoDe(ctx, id);
  const enlazado = !!lazo && (lazo.joined || !!lazo.payment_ref);
  if ((p.cuerpo as { aunqueSeParezca?: unknown }).aunqueSeParezca !== true) {
    const importe = d.tipo === "gasto" ? -d.importe : d.importe;
    const comparado = { amount: importe, fecha: Date.parse(instante), cuenta: d.cuenta, divisaCuenta: divisa, origen: b.source_type_raw };
    const parecido = await duplicadoAlGuardar(ctx, comparado, c.tz);
    if (parecido) return { ok: true, status: 409, body: { error: "duplicado", registro: parecido } };
  }
  const pago = enlazado ? await pagoPorId(ctx, lazo.payment_ref) : null;
  const book = await loadRates(ctx, utcDateKey(instante) ?? instante.slice(0, 10));
  const amount = d.tipo === "gasto" ? -d.importe : d.importe;
  const nota = d.nota !== undefined ? d.nota : (b.note ?? "").trim();
  const etiquetas = d.etiquetas ?? (b.tag_refs ?? []).map((t) => uuid(t)).filter((t): t is string => !!t);

  // Las elegidas aquí, con la primera cuota según el corte de la tarjeta; si no se tocaron, las que trajo la conciliación,
  // con el primer pago exacto del banco (`CuotasDelBorrador.de` en el iPhone).
  let enCuotas: Record<string, unknown> = {};
  if (pedidas.value) {
    const tarjeta = await leerTarjeta(ctx, d.cuenta);
    if (!tarjeta) return entrada("cuenta");
    enCuotas = columnasDeCuotas(pedidas.value, primeraCuota(d.fecha, diasDe(tarjeta), pedidas.value.gracia), c.tz);
  } else if (pedidas.value === undefined) {
    const suyas = cuotasAlGuardar(b, d.tipo === "gasto", cuenta.type);
    if (suyas) enCuotas = columnasDeCuotas({ cuotas: suyas.cuotas, tea: Math.round(suyas.tea * 1e8) / 1e8, gracia: 0 }, suyas.primerPago, c.tz);
  }

  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: d.fecha,
    ...grupoMoney(amount, divisa, c.preferida, instante, book),
    currency_code: divisa,
    note: nota || null,
    ...(gasto ? {} : { category_ref: sub!.categoria, subcategory_ref: sub!.id }),
    account_ref: d.cuenta,
    ...(d.necesidad ? { need_override: d.necesidad } : {}),
    ...(etiquetas.length ? { tag_refs: etiquetas } : {}),
    ...(pago ? { scheduled_payment_ref: pago.sync_id.toLowerCase() } : {}),
    ...enCuotas,
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  // Antes, las copias para pintar (`DraftService.cacheDisplayValues`): Archivados enseña lo guardado con ellas, y sin
  // nombre de cuenta no lo enseña (`isShownInArchive`). Si esto falla no se aprueba; si falla lo de después, el borrador
  // sigue pendiente con lo que la persona corrigió.
  const pintado = gasto ? pintaDeDevolucion((p.cuerpo as { idioma?: unknown }).idioma, gasto.note?.trim() || sub?.nombre || null) : sub!;
  const paraPintar = {
    account_ref: d.cuenta,
    subcategory_ref: gasto ? null : sub!.id,
    cached_account_name: cuenta.name,
    cached_currency_code: divisa,
    cached_subcategory_name: pintado.nombre,
    cached_subcategory_icon: pintado.icono,
    cached_category_color_hex: pintado.color,
  };
  if (enlazado || gasto) {
    // El registro, el borrador y el pago, en una sola transacción (`web9_01`).
    const pinta = columnas(paraPintar);
    if (!pinta.ok) return entrada(pinta.campo);
    let cambio: CambioDePago = {};
    if (pago) {
      const cal = await calendario(ctx);
      const ocurrencia = fechaDeOcurrencia(b, lazo!) ?? instante;
      cambio = alGuardar(pago, ocurrencia, instante, await enlazadas(ctx, pago), cal);
    }
    const registro = crypto.randomUUID();
    const args = {
      p_draft_id: id,
      p_tx_id: registro,
      p_tx_fields: paquete.campos,
      p_cols: pinta.cols,
      p_payment: movimientoDePago(pago, cambio),
      p_row_hlc: p.reloj.siguiente(),
    };
    if (gasto) {
      // Y el ingreso, unido a su gasto.
      const r = await p.rpc("web_approve_refund_draft", { ...args, p_expense_id: gastoId });
      if (r.ok) return { ok: true, status: 200, body: { id, registro } };
      return r.error === "not_allowed" ? entrada("devolucion_de") : algoCambio(ctx, id, r);
    }
    const r = await p.rpc("web_approve_linked_draft", args);
    if (!r.ok) return r;
    await aprenderComercio(p, nota, sub!.id);
    return { ok: true, status: 200, body: { id, registro } };
  }
  const copias = empaquetar("inbox_drafts", paraPintar);
  if (!copias.ok) return entrada(copias.campo);
  const r1 = await p.rpc("web_update_inbox_draft", { p_sync_id: id, p_fields: copias.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r1.ok) return r1;
  const registro = crypto.randomUUID();
  const r = await p.rpc("web_approve_inbox_draft", { p_draft_id: id, p_tx_id: registro, p_tx_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  await aprenderComercio(p, nota, sub!.id);
  return { ok: true, status: 200, body: { id, registro } };
}

/** Los últimos registros de este pago, para saber si una fecha atrasada ya está cubierta. */
export async function enlazadas(ctx: ToolContext, pago: PagoDeBandeja) {
  const filas = await ctx.reader.one<{ sync_id: string; date: string | null }>(
    "tx_items",
    [["select", "sync_id,date"], NOT_DELETED, ["scheduled_payment_ref", `eq.${pago.sync_id}`], ["order", "date.desc,sync_id.asc"]],
    400,
  );
  return filas.filter((f) => f.date).map((f) => ({ id: f.sync_id, fecha: f.date as string }));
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
  const lazo = await lazoDe(ctx, id);
  const cols = columnas(plano);
  const r =
    lazo && cols.ok && (lazo.joined || lazo.payment_ref)
      ? await p.rpc("web_edit_linked_draft", { p_sync_id: id, p_cols: cols.cols, p_row_hlc: p.reloj.siguiente() })
      : await p.rpc("web_update_inbox_draft", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id } };
}

// ─── Descartar ────────────────────────────────────────────────────────────────────────────────────────────────

async function descartar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  const ctx = p.lector;
  const lazo = await lazoDe(ctx, id);
  if (!lazo || !(lazo.joined || lazo.payment_ref)) {
    // La base comprueba que siga pendiente y que no sea de un grupo ni, sin `web9_01`, de un pago planificado.
    const r = await p.rpc("web_discard_inbox_draft", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
    return r.ok ? { ok: true, status: 200, body: { id } } : r;
  }
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const pago = await pagoPorId(ctx, lazo.payment_ref);
  let cambio: CambioDePago = {};
  let fecha: string | null = null;
  const ocurrencia = fechaDeOcurrencia(r0.b, lazo);
  if (pago && ocurrencia) {
    const cal = await calendario(ctx);
    const otras = await otrosPendientes(ctx, pago.sync_id, id);
    const d = alDescartar(pago, ocurrencia, otras, dayInZone(new Date(p.nowMs), cal.tz), cal);
    cambio = d.pago;
    fecha = d.fecha && zonedDayStartUtc(d.fecha, cal.tz).toISOString();
  }
  const r = await p.rpc("web_discard_linked_draft", {
    p_sync_id: id,
    p_occurrence: fecha,
    p_payment: movimientoDePago(pago, cambio),
    p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? { ok: true, status: 200, body: { id } } : r;
}

/** La fecha que sostiene cada uno de los demás pendientes de este pago. */
async function otrosPendientes(ctx: ToolContext, pago: string, excepto: string): Promise<string[]> {
  const lazos = await leerLazos(ctx, [["payment_ref", `eq.${pago}`], ["status_raw", "eq.pending"]]);
  const otros = [...(lazos ?? new Map<string, Lazo>()).entries()].filter(([id]) => id !== excepto);
  const filas = await Promise.all(otros.map(([id]) => borradorPorId(ctx, id)));
  return filas.map((b, i) => (b ? fechaDeOcurrencia(b, otros[i]?.[1]) : null)).filter((f): f is string => !!f);
}

// ─── Los 4 últimos dígitos ────────────────────────────────────────────────────────────────────────────────────

/** Los del aviso, en la cuenta elegida. Los lee aquí el Worker: la página no manda ningún número. */
async function guardarDigitos(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = p.cuerpo as { id?: unknown; cuenta?: unknown } | null;
  const id = uuid(cuerpo?.id);
  if (!id) return entrada("id");
  const cuentaId = uuid(cuerpo?.cuenta);
  if (!cuentaId) return entrada("cuenta");
  const ctx = p.lector;
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const digitos = digitosDe(r0.b);
  if (!digitos) return { ok: false, error: "not_allowed" };
  const [cuenta] = await ctx.reader.one<{ account_number: string | null; is_system_account: boolean | null; is_archived: boolean | null }>(
    "accounts",
    [["select", "sync_id,account_number,is_system_account,is_archived"], NOT_DELETED, ["sync_id", `eq.${cuentaId}`]],
    1,
  );
  if (!cuenta || cuenta.is_system_account === true || cuenta.is_archived === true) return entrada("cuenta");
  // Una cuenta que ya tiene su número no se pisa.
  if (ultimos4DeCuenta(cuenta.account_number)) return { ok: false, error: "not_allowed" };
  const paquete = empaquetar("accounts", { account_number: `••••${digitos}` });
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_account", { p_sync_id: cuentaId, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? { ok: true, status: 200, body: { cuenta: cuentaId } } : r;
}

export const GUARDAR_DIGITOS: RutaDeEscritura = { escribir: guardarDigitos };
export const APROBAR_BORRADOR: RutaDeEscritura = { escribir: aprobar };
export const EDITAR_BORRADOR: RutaDeEscritura = { escribir: editar };
export const DESCARTAR_BORRADOR: RutaDeEscritura = { escribir: descartar };
