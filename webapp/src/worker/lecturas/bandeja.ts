/**
 * La Bandeja completa (lote 14 de la auditoría del 16-dic-2026): de dónde viene cada pendiente, qué le falta, unidos,
 * posibles duplicados, el detalle en lectura y los archivados. Es la Bandeja del iPhone leída de la nube, sin escribir
 * nada: completar, guardar, descartar, unir y separar siguen en el iPhone.
 *
 * Paridad (referencia en iOS, solo lectura):
 * - Origen: `InboxDraft.sourceDisplayName` (`Yala/App/Logic/InboxDraftSourceName.swift`). El nombre de la IA sale de la
 *   evidencia con los tres nombres exactos de `ConectaTuIALogic.Provider`; el banco de un aviso, con las marcas de
 *   `BankNoticeBank.fromEvidence`. Un origen que la web no conoce se dice «Automatización», como el que la app da a una
 *   fuente desconocida de un pendiente unido; nunca «Manual».
 * - Filtros: `InboxViewModel.filteredDrafts` (Pendientes; De tu IA = pendientes con `aiConnector`; Archivados = guardados
 *   o descartados con nombre de cuenta, más las liquidaciones de grupo, `InboxDraft.isShownInArchive`).
 * - Secciones: `InboxViewModel.groupedDrafts`, por el día de `date ?? created_at` (`effectiveDate`) en la zona de la
 *   persona, el más nuevo arriba y, dentro del día, por fecha y luego por llegada.
 * - Qué falta: `needs_user_input` (`DraftInputRequirement`: account, subcategory, amount) más «Monto» si no hay importe
 *   y «Fecha» si no hay fecha.
 * - Moneda, cuenta, categoría e ícono: los `display…` de `InboxDraft.swift`. Un pendiente, los de su cuenta y su
 *   subcategoría (`account_ref`, `subcategory_ref`); un archivado, los que guardó al aprobarse. Lo que falte, del otro sitio.
 *   Sin ninguna moneda, la principal (`InboxDraftDisplayCurrencyLogic`), salvo en uno de grupo: la app lee la del gasto y la
 *   web no tiene ese enlace, así que sale sin símbolo antes que con uno que puede ser falso.
 * - «Ya registrado»: `InboxDuplicateCheck.findDuplicate` (día anterior al siguiente, mismo signo, misma moneda que la
 *   cuenta, ±0,01, la misma cuenta o ninguna, el más cercano). Solo para pendientes personales con cuenta e importe.
 *
 * Lo que necesita permiso nuevo (`webapp/supabase/web5_01_bandeja_columnas.sql`, lo aplica Dan): las columnas de
 * `COLUMNAS_WEB5` y la vista `inbox_draft_joins` (las fuentes de un pendiente unido, SIN el texto crudo que guarda el
 * registro de unión). Sin ese permiso la Bandeja se lee con las columnas de `web1_01` y sale como antes: sin cuenta por
 * id, etiquetas, confianza, grupo, unidos ni «Ya registrado». El texto crudo de un borrador no se pide nunca.
 */
import { NOT_DELETED, UpstreamError } from "../../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { hexColor, loadLookup, loadPrefs, resolvePreferredCurrency, sfSymbol, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";

/** El tipo de una tarjeta de crédito, como lo guarda la app (`AccountType.creditCard`). */
const TARJETA_DE_CREDITO = "Tarjeta de crédito";

/** Cuántos pendientes y cuántos archivados se leen, como mucho (los más recientes). */
export const TOPE = 200;

/** Las columnas que la web lee desde `web1_01`. */
export const COLUMNAS_BASE =
  "sync_id,note,amount,date,cached_currency_code,cached_account_name,cached_subcategory_name,source_type_raw,evidence,created_at,needs_user_input";

/** Las que añade `web5_01`. */
export const COLUMNAS_WEB5 =
  "account_ref,subcategory_ref,tag_refs,confidence_amount,confidence_date,confidence_merchant,confidence_subcategory,cached_subcategory_icon,cached_category_color_hex,origin_reason_key,origin_actor_name,origin_group_name,split_group_zone_id";

/** La vista de `web5_01` con las fuentes de cada pendiente unido, sin su texto crudo. */
export const VISTA_UNIDOS = "inbox_draft_joins";

/** Los casos de `DraftSourceType`, en su orden. `test/bandeja.test.ts` los compara con el enum de Swift. */
export const ORIGENES = [
  "voice",
  "receiptPhoto",
  "screenshotList",
  "screenshotSingle",
  "emailAlert",
  "scheduledPayment",
  "subscription",
  "applePay",
  "automation",
  "siri",
  "groupExpense",
  "groupSettlement",
  "manual",
  "groupScheduledExpense",
  "aiConnector",
  "bankStatement",
] as const;
export type TipoDeOrigen = (typeof ORIGENES)[number];

/** Los de un grupo (`DraftSourceType.isFromGroup`, más el planificado de grupo). */
const DE_GRUPO = new Set<string>(["groupExpense", "groupSettlement", "groupScheduledExpense"]);
/** Las IA que conoce la app (`ConectaTuIALogic.Provider`): solo los tres nombres exactos. */
const IAS = ["Claude", "ChatGPT", "Grok"];
/** Los bancos del atajo (`BankNoticeBank.brandName`); «Aviso» es el de un banco sin reglas. */
const BANCOS = ["BCP", "Yape", "Interbank", "Plin", "BBVA", "Scotiabank"];
const AVISO_OTRO = "Aviso";
/** Lo de la web entra en el iPhone como `automation` con esta evidencia (`webapp/src/worker/drafts.ts`). */
const EVIDENCIA_WEB = "Yala web";

/** De dónde llegó, para que el cliente lo diga en su idioma. */
export type Origen =
  | { tipo: TipoDeOrigen }
  | { tipo: "web" }
  | { tipo: "ia"; nombre: string | null }
  | { tipo: "aviso"; banco: string | null; entendido: boolean }
  | { tipo: "desconocido" };

export type Falta = "cuenta" | "categoria" | "monto" | "fecha";

export interface FilaBorrador {
  sync_id: string;
  note: string | null;
  amount: number | string | null;
  date: string | null;
  cached_currency_code: string | null;
  cached_account_name: string | null;
  cached_subcategory_name: string | null;
  source_type_raw: string | null;
  evidence: string | null;
  created_at: string | null;
  needs_user_input: string[] | null;
  status_raw?: string | null;
  account_ref?: string | null;
  subcategory_ref?: string | null;
  tag_refs?: string[] | null;
  confidence_amount?: number | string | null;
  confidence_date?: number | string | null;
  confidence_merchant?: number | string | null;
  confidence_subcategory?: number | string | null;
  cached_subcategory_icon?: string | null;
  cached_category_color_hex?: string | null;
  origin_reason_key?: string | null;
  origin_actor_name?: string | null;
  origin_group_name?: string | null;
  split_group_zone_id?: string | null;
}

/** Una fuente de un pendiente unido: su origen, como el de su propia fila. */
export interface Fuente {
  origen: Origen;
}

export interface YaRegistrado {
  /** El día del registro gemelo, en la zona de la persona. */
  dia: string;
  nota: string | null;
  importe: number;
  divisa: string | null;
}

/**
 * Un pendiente o un archivado, con lo que la web le añade. Lleva además las columnas de siempre, para que lo que ya las
 * lee (`Shell`, el contador) no cambie.
 */
export interface Borrador extends FilaBorrador {
  origen: Origen;
  /** El día de la sección: `date ?? created_at`, en la zona de la persona. */
  dia: string | null;
  falta: Falta[];
  esDeGrupo: boolean;
  cuenta: string | null;
  categoria: string | null;
  /** La moneda del importe; `null`: no se sabe. */
  divisa: string | null;
  /** El ícono de la subcategoría y el color de su categoría; `null`: no se saben y la página los busca por el nombre. */
  icono: string | null;
  color: string | null;
  etiquetas: string[];
  /** En cuántas cuotas va la compra (la conciliación la trajo así); `null` si va de una vez o ya no está pendiente. */
  cuotas: number | null;
  confianza: { monto: number | null; fecha: number | null; comercio: number | null; categoria: number | null };
  grupo: { nombre: string | null; quien: string | null; motivo: string | null } | null;
  /** `guardado` o `descartado` en Archivados; `null` en un pendiente. */
  estado: "guardado" | "descartado" | null;
  /** Las fuentes de un pendiente unido (la suya primero), o `null`. */
  unidoCon: Fuente[] | null;
  yaRegistrado: YaRegistrado | null;
}

export interface Bandeja {
  pendientes: Borrador[];
  /** `true` si la nube aún no deja leer lo de `web5_01`: la Bandeja sale con lo de antes. */
  parcial: boolean;
}

export interface Archivados {
  archivados: Borrador[];
  hayMas: boolean;
  parcial: boolean;
}

/** La nube no deja leer una columna o una tabla (42501), aún no la tiene (42703, PGRST204/205, 42P01) o la rechaza. */
export function sinPermiso(e: unknown): boolean {
  if (!(e instanceof UpstreamError)) return false;
  return e.status === 400 || e.status === 403 || e.status === 404 || /42501|42703|PGRST20[45]|42P01/.test(e.message);
}

function numero(v: number | string | null | undefined): number | null {
  if (v == null || v === "") return null;
  const n = typeof v === "string" ? Number(v) : v;
  return Number.isFinite(n) ? n : null;
}

export interface CuotasDelBorrador {
  cuotas: number;
  /** En fracción; 0 sin intereses. */
  tea: number;
  /** El día de pago de la primera cuota, el que dijo el banco. */
  primerPago: Day;
}

/** Las cuotas que la conciliación guardó en la evidencia, o `null`. Espejo de `CuotasDelBorrador.leer` del iPhone. */
export function cuotasDe(evidence: string | null | undefined): CuotasDelBorrador | null {
  const m = /(?:^|\n)cuotas:(\d{1,3}):([^:\n]+):(\d{4}-\d{2}-\d{2})$/.exec(evidence ?? "");
  if (!m) return null;
  const cuotas = Number(m[1]);
  const tea = Number(m[2]);
  const ms = Date.parse(`${m[3]}T00:00:00Z`);
  if (cuotas < 2 || cuotas > 360 || !Number.isFinite(tea) || tea < 0) return null;
  // «2026-02-30» se corre a marzo en vez de fallar: solo vale si vuelve a dar el mismo día.
  if (!Number.isFinite(ms) || new Date(ms).toISOString().slice(0, 10) !== m[3]) return null;
  return { cuotas, tea, primerPago: m[3] as Day };
}

/** Las cuotas con las que se guarda un borrador: solo un gasto del estado de cuenta en una tarjeta de crédito. */
export function cuotasAlGuardar(
  b: { source_type_raw?: string | null; evidence?: string | null },
  esGasto: boolean,
  tipoDeCuenta: string | null | undefined,
): CuotasDelBorrador | null {
  return b.source_type_raw === "bankStatement" && esGasto && tipoDeCuenta === TARJETA_DE_CREDITO ? cuotasDe(b.evidence) : null;
}

/**
 * Lo que escribió el banco. En una compra en cuotas que mandó la conciliación, la app guarda sus cuotas en la última línea
 * («cuotas:12:0.349:2026-10-10», `CuotasDelBorrador`): es un dato suyo y no se enseña.
 */
export function loQueLlego(evidence: string | null | undefined): string | null {
  return evidence?.replace(/(^|\n)cuotas:[^\n]*$/, "") || null;
}

/** `InboxDraft.sourceDisplayName`, sin texto: el cliente lo dice en su idioma. */
export function origenDe(sourceRaw: string | null | undefined, evidence: string | null | undefined, hayImporte: boolean): Origen {
  if (sourceRaw === "aiConnector") {
    const ev = evidence?.trim() ?? "";
    return { tipo: "ia", nombre: IAS.includes(ev) ? ev : null };
  }
  if (sourceRaw === "automation") {
    if (evidence === EVIDENCIA_WEB) return { tipo: "web" };
    // `BankNoticeBank.fromEvidence`: la evidencia es exactamente la marca.
    if (evidence != null && (BANCOS.includes(evidence) || evidence === AVISO_OTRO)) {
      return { tipo: "aviso", banco: evidence === AVISO_OTRO ? null : evidence, entendido: hayImporte };
    }
    return { tipo: "automation" };
  }
  if (sourceRaw && (ORIGENES as readonly string[]).includes(sourceRaw)) return { tipo: sourceRaw as TipoDeOrigen };
  return { tipo: "desconocido" };
}

/** Qué le falta, sin repetir y en el orden de `needs_user_input`; luego monto y fecha si no los tiene. */
export function faltaDe(needs: readonly string[] | null | undefined, hayImporte: boolean, hayFecha: boolean): Falta[] {
  const out: Falta[] = [];
  const add = (f: Falta) => {
    if (!out.includes(f)) out.push(f);
  };
  for (const n of needs ?? []) {
    if (n === "account") add("cuenta");
    else if (n === "subcategory") add("categoria");
    else if (n === "amount") add("monto");
  }
  if (!hayImporte) add("monto");
  if (!hayFecha) add("fecha");
  return out;
}

/** Instante de la fecha efectiva (`effectiveDate`), en ms; `NaN` si no hay ninguna legible. */
export function efectiva(b: { date: string | null; created_at: string | null }): number {
  const d = b.date ? Date.parse(b.date) : NaN;
  return Number.isFinite(d) ? d : b.created_at ? Date.parse(b.created_at) : NaN;
}

/** El orden de `groupedDrafts`: por fecha efectiva, el más nuevo arriba; a igual fecha, el que llegó después. */
export function ordenar<T extends { date: string | null; created_at: string | null }>(filas: T[]): T[] {
  const llegada = (b: T) => (b.created_at ? Date.parse(b.created_at) : 0) || 0;
  const clave = (b: T) => {
    const e = efectiva(b);
    return Number.isFinite(e) ? e : 0;
  };
  return [...filas].sort((a, b) => clave(b) - clave(a) || llegada(b) - llegada(a));
}

/** Una fila de la vista de unidos: lo mínimo de cada fuente absorbida, sin texto crudo. */
export interface FilaUnido {
  sync_id: string;
  fuentes: { source_type_raw?: string | null; evidence?: string | null; has_amount?: boolean | null }[] | null;
}

/** Las fuentes de un pendiente unido: la suya y las absorbidas, en orden de llegada (`joinedSources`). */
export function fuentesDe(propia: Origen, fila: FilaUnido | undefined): Fuente[] | null {
  if (!fila || !Array.isArray(fila.fuentes) || fila.fuentes.length === 0) return null;
  return [{ origen: propia }, ...fila.fuentes.map((f) => ({ origen: miembro(f) }))];
}

function miembro(f: { source_type_raw?: string | null; evidence?: string | null; has_amount?: boolean | null }): Origen {
  const o = origenDe(f.source_type_raw ?? null, f.evidence ?? null, f.has_amount === true);
  // Un origen desconocido de un miembro: el nombre genérico de la app.
  return o.tipo === "desconocido" ? { tipo: "automation" } : o;
}

/** Un registro ya guardado, para comparar (`InboxDuplicateCheck`). */
export interface Gemelo {
  sync_id: string;
  date: string | null;
  amount: number | string | null;
  currency_code: string | null;
  account_ref: string | null;
  note: string | null;
}

/** Fuentes que mandan cada pago una sola vez (`oncePerPaymentSources`). */
const UNA_VEZ = new Set(["applePay", "emailAlert"]);

/**
 * `InboxDuplicateCheck.findDuplicate`: el registro ya guardado que se parece. `diaDe` da el día en la zona de la persona
 * e `inicioDe` el instante en que empieza un día.
 *
 * Diferencia con la app: el iPhone no da por gemelos dos registros de Apple Pay o del correo del banco si los dos vienen de
 * esa misma fuente; la web no sabe de qué borrador salió cada registro, así que con esas dos fuentes no señala nada:
 * prefiere callar a señalar dos compras reales como duplicado.
 */
export function gemeloDe(
  b: { amount: number | null; fecha: number; cuenta: string | null; divisaCuenta: string | null; origen: string | null },
  registros: readonly Gemelo[],
  diaDe: (ms: number) => string,
  inicioDe: (dia: string) => number,
): Gemelo | null {
  if (b.amount == null || !b.cuenta || !Number.isFinite(b.fecha) || !b.divisaCuenta) return null;
  if (b.origen && UNA_VEZ.has(b.origen)) return null;
  const dia = diaDe(b.fecha);
  const desde = inicioDe(addDays(dia, -1));
  const hasta = inicioDe(addDays(dia, 2));
  // Un pelo por encima del céntimo, como la app: −42,50 y −42,51 en coma flotante no restan exactamente 0,01.
  const bajo = b.amount - 0.01 - 1e-9;
  const alto = b.amount + 0.01 + 1e-9;
  let mejor: Gemelo | null = null;
  let distancia = Infinity;
  for (const r of registros) {
    const t = r.date ? Date.parse(r.date) : NaN;
    const n = numero(r.amount);
    if (!Number.isFinite(t) || n == null || t < desde || t >= hasta || n < bajo || n > alto) continue;
    if (r.currency_code !== b.divisaCuenta || n < 0 !== b.amount < 0) continue;
    if (r.account_ref && r.account_ref.toLowerCase() !== b.cuenta.toLowerCase()) continue;
    const d = Math.abs(t - b.fecha);
    if (d < distancia) {
      distancia = d;
      mejor = r;
    }
  }
  return mejor;
}

const POR_LLEGADA: [string, string] = ["order", "created_at.desc,sync_id.asc"];
const ARCHIVADOS: [string, string][] = [
  ["status_raw", "in.(approved,rejected)"],
  ["or", "(cached_account_name.not.is.null,source_type_raw.eq.groupSettlement)"],
];

/** Lee con las columnas de `web5_01`; sin permiso, con las de siempre. */
async function leerBorradores(ctx: ToolContext, filtros: [string, string][], extra: string[], limite: number) {
  const leer = (cols: string[]) =>
    ctx.reader.one<FilaBorrador>("inbox_drafts", [["select", [COLUMNAS_BASE, ...cols].join(",")], NOT_DELETED, ...filtros, POR_LLEGADA], limite);
  try {
    return { filas: await leer([...extra, COLUMNAS_WEB5]), parcial: false };
  } catch (e) {
    if (!sinPermiso(e)) throw e;
    return { filas: await leer(extra), parcial: true };
  }
}

/**
 * Un borrador por su id, vivo y de cualquier estado, para escribirlo (escritura directa, parte 3: aprobar, editar y
 * descartar). Con las columnas de `web5_01` si la nube las deja leer; si no, con las de siempre. `null`: no está.
 */
export async function borradorPorId(ctx: ToolContext, id: string): Promise<FilaBorrador | null> {
  const { filas } = await leerBorradores(ctx, [["sync_id", `eq.${id}`]], ["status_raw"], 1);
  return filas[0] ? soloPedidas(filas[0]) : null;
}

/** Un borrador de un grupo: se completa desde el grupo, en el iPhone (`DE_GRUPO` o con zona de grupo). */
export function esBorradorDeGrupo(f: Pick<FilaBorrador, "source_type_raw" | "split_group_zone_id">): boolean {
  return DE_GRUPO.has(f.source_type_raw ?? "") || !!f.split_group_zone_id;
}

/** Lo opcional (la cuenta por id, unidos, «Ya registrado»): si falla, la Bandeja sale sin ello. */
async function opcional<T>(p: Promise<T>, vacio: T): Promise<T> {
  try {
    return await p;
  } catch {
    return vacio;
  }
}

function porId<T>(mapa: Map<string, T> | undefined, id: string | null | undefined): T | undefined {
  if (!mapa || !id) return undefined;
  return mapa.get(id) ?? mapa.get(id.toLowerCase()) ?? mapa.get(id.toUpperCase());
}

/** Solo las columnas pedidas: lo que la nube mande de más (o lo que un día se conceda sin querer) no sale de aquí. */
const PERMITIDAS = new Set([...COLUMNAS_BASE.split(","), ...COLUMNAS_WEB5.split(","), "status_raw"]);
function soloPedidas(f: FilaBorrador): FilaBorrador {
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(f)) if (PERMITIDAS.has(k)) out[k] = v;
  return out as unknown as FilaBorrador;
}

/** El ícono y el color que guardó la app; los tipos de `Lookup` no los nombran, pero la web los pide (`apariencia`). */
type Apariencia = { icon_name?: string | null; color_hex?: string | null };

/** `principal`: tu divisa, para un pendiente que no tiene ninguna. `null` si no se pudo leer. */
function enriquecer(fila: FilaBorrador, lookup: Lookup | null, tz: string, principal: string | null): Omit<Borrador, "unidoCon" | "yaRegistrado"> {
  const f = soloPedidas(fila);
  const importe = numero(f.amount);
  const ef = efectiva(f);
  const etiquetas = (f.tag_refs ?? []).map((id) => porId(lookup?.tags, id)?.name).filter((n): n is string => !!n);
  const esDeGrupo = DE_GRUPO.has(f.source_type_raw ?? "") || !!f.split_group_zone_id;
  const grupoNombre = f.origin_group_name?.trim() || null;
  const quien = f.origin_actor_name?.trim() || null;
  const pendiente = !f.status_raw || f.status_raw === "pending";
  const cuenta = porId(lookup?.accounts, f.account_ref);
  const sub = porId(lookup?.subcategories, f.subcategory_ref);
  const cat = porId(lookup?.categories, sub?.category_ref) as Apariencia | undefined;
  /** Un pendiente manda lo vivo; un archivado, lo que guardó: su cuenta o su categoría pueden ya no ser las mismas. */
  const elegir = (vivo: string | null | undefined, guardado: string | null | undefined) => (pendiente ? vivo || guardado : guardado || vivo) || null;
  return {
    ...f,
    evidence: loQueLlego(f.evidence),
    cuotas: pendiente ? (cuotasAlGuardar(f, (importe ?? 0) < 0, cuenta?.type)?.cuotas ?? null) : null,
    origen: origenDe(f.source_type_raw, f.evidence, importe != null),
    dia: Number.isFinite(ef) ? dayInZone(new Date(ef), tz) : null,
    falta: pendiente ? faltaDe(f.needs_user_input, importe != null, !!f.date) : [],
    esDeGrupo,
    cuenta: elegir(cuenta?.name, f.cached_account_name),
    categoria: elegir(sub?.name, f.cached_subcategory_name),
    divisa: elegir(cuenta?.currency_code, f.cached_currency_code) ?? (esDeGrupo ? null : principal),
    icono: elegir(sfSymbol((sub as Apariencia | undefined)?.icon_name) ?? sfSymbol(cat?.icon_name), sfSymbol(f.cached_subcategory_icon)),
    color: elegir(hexColor(cat?.color_hex), hexColor(f.cached_category_color_hex)),
    etiquetas,
    confianza: {
      monto: numero(f.confidence_amount),
      fecha: numero(f.confidence_date),
      comercio: numero(f.confidence_merchant),
      categoria: numero(f.confidence_subcategory),
    },
    grupo: esDeGrupo || grupoNombre || quien ? { nombre: grupoNombre, quien, motivo: f.origin_reason_key ?? null } : null,
    estado: f.status_raw === "approved" ? "guardado" : f.status_raw === "rejected" ? "descartado" : null,
  };
}

/** La zona de la persona y sus preferencias (`null`: no llegaron). */
async function zona(ctx: ToolContext): Promise<{ tz: string; prefs: Map<string, string> | null }> {
  const prefsP = loadPrefs(ctx);
  const prefs = prefsP.catch(() => null);
  try {
    return { tz: (await zoneOf(ctx, {}, prefsP)).tz, prefs: await prefs };
  } catch {
    return { tz: "UTC", prefs: await prefs };
  }
}

/** Tu divisa, la del total de tus cuentas. Solo si las cuentas llegaron: sin ellas, un pendiente en dólares saldría en soles. */
function divisaPrincipal(lookup: Lookup | null, prefs: Map<string, string> | null): string | null {
  return lookup && prefs ? resolvePreferredCurrency(prefs, [...lookup.accounts.values()].map((a) => a.currency_code)).code : null;
}

/** Los pendientes de la Bandeja del iPhone, como los enseña el iPhone. */
export async function pendientes(ctx: ToolContext): Promise<Bandeja> {
  const [{ filas, parcial }, { tz, prefs }] = await Promise.all([leerBorradores(ctx, [["status_raw", "eq.pending"]], [], TOPE), zona(ctx)]);
  const lookup = parcial || filas.length === 0 ? null : await opcional(loadLookup(ctx), null as Lookup | null);
  const principal = divisaPrincipal(lookup, prefs);
  const base = ordenar(filas).map((f) => enriquecer(f, lookup, tz, principal));

  // Unidos: la vista de `web5_01`. Sin ella, ninguno.
  const ids = base.map((b) => b.sync_id);
  const unidos =
    parcial || ids.length === 0
      ? []
      : await opcional(
          ctx.reader.one<FilaUnido>(VISTA_UNIDOS, [["select", "sync_id,fuentes"], ["sync_id", `in.(${ids.join(",")})`]], TOPE),
          [] as FilaUnido[],
        );
  const unidoPorId = new Map(unidos.map((u) => [u.sync_id.toLowerCase(), u]));

  // «Ya registrado»: los registros del tramo que cubre a todos los candidatos, en una sola lectura.
  const candidatos = base.filter((b) => !b.esDeGrupo && b.account_ref && numero(b.amount) != null && Number.isFinite(efectiva(b)));
  let registros: Gemelo[] = [];
  if (candidatos.length && lookup) {
    const dias = candidatos.map((b) => dayInZone(new Date(efectiva(b)), tz)).sort();
    const desde = zonedDayStartUtc(addDays(dias[0]!, -1), tz).toISOString();
    const hasta = zonedDayStartUtc(addDays(dias[dias.length - 1]!, 2), tz).toISOString();
    registros = await opcional(
      ctx.reader
        .all<Gemelo>("tx_items", [
          ["select", "sync_id,date,amount,currency_code,account_ref,note"],
          NOT_DELETED,
          ["and", `(date.gte."${desde}",date.lt."${hasta}")`],
          ["order", "sync_id.asc"],
        ])
        .then((r) => r.rows),
      [] as Gemelo[],
    );
  }
  const diaDe = (ms: number) => dayInZone(new Date(ms), tz);
  const inicioDe = (dia: string) => zonedDayStartUtc(dia, tz).getTime();

  return {
    parcial,
    pendientes: base.map((b) => {
      const gemelo = b.esDeGrupo
        ? null
        : gemeloDe(
            {
              amount: numero(b.amount),
              fecha: efectiva(b),
              cuenta: b.account_ref ?? null,
              divisaCuenta: porId(lookup?.accounts, b.account_ref)?.currency_code ?? null,
              origen: b.source_type_raw,
            },
            registros,
            diaDe,
            inicioDe,
          );
      return {
        ...b,
        unidoCon: fuentesDe(b.origen, unidoPorId.get(b.sync_id.toLowerCase())),
        yaRegistrado: gemelo
          ? { dia: diaDe(Date.parse(gemelo.date!)), nota: gemelo.note?.trim() || null, importe: numero(gemelo.amount)!, divisa: gemelo.currency_code }
          : null,
      };
    }),
  };
}

/** Archivados: lo guardado o descartado, los más recientes (`isShownInArchive`). */
export async function archivados(ctx: ToolContext): Promise<Archivados> {
  const [{ filas, parcial }, { tz, prefs }] = await Promise.all([leerBorradores(ctx, ARCHIVADOS, ["status_raw"], TOPE + 1), zona(ctx)]);
  const hayMas = filas.length > TOPE;
  const lista = filas.slice(0, TOPE);
  const lookup = parcial || lista.length === 0 ? null : await opcional(loadLookup(ctx), null as Lookup | null);
  const principal = divisaPrincipal(lookup, prefs);
  return {
    parcial,
    hayMas,
    archivados: ordenar(lista).map((f) => ({ ...enriquecer(f, lookup, tz, principal), unidoCon: null, yaRegistrado: null })),
  };
}
