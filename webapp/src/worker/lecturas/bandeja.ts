/**
 * La Bandeja completa (lote 14 de la auditoría del 16-dic-2026): de dónde viene cada pendiente, qué le falta, unidos,
 * posibles duplicados, las preguntas y los archivados. Es la Bandeja del iPhone leída de la nube. Aquí solo se lee: escribir
 * va en `escrituraBandeja.ts` y `escrituraBandejaUnion.ts`.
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
 * - Qué falta: `needs_user_input` (`DraftInputRequirement`: account, subcategory, amount) más «Monto» si no hay importe. La
 *   fecha nunca falta: sin ella vale la de llegada (`effectiveDate`).
 * - Cuántos: el número de cada filtro es el total, aunque la lista se lea por tandas (`TOPE`). Los archivados, hasta 500
 *   (`InboxViewModel.resolvedDraftsLimit`).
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
 *
 * De qué pago sale cada uno, con qué se unió y qué registro creó salen de `inbox_draft_links` (`web9_01`, YAL-821;
 * `bandejaLazos.ts`). Sin esa vista, los que salen de un pago o están unidos se enseñan solo para leer, no hay preguntas ni
 * acciones en Archivados, y Apple Pay y el correo del banco no avisan de duplicado, como antes.
 *
 * «Sugerido por Yala IA» sale del propio pendiente, `ai_suggestion_raw` (`qa/cloud/bandeja_2_4_sugerido_ia.sql`, YAL-937), que
 * solo puede leer la web. Se pide aparte: sin la columna o sin el permiso, la marca sale de la preferencia, como antes.
 */
import { NOT_DELETED, UpstreamError } from "../../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { hexColor, loadLookup, loadPrefs, resolvePreferredCurrency, sfSymbol, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { deLaMismaFuente, leerLazos, leerPagos, preguntasDe, SIN_PREGUNTAS, type Lazo, type Lazos, type Preguntas } from "./bandejaLazos";
import { gastosDeBorradores, type GastoDeBorrador } from "./bandejaRepetidos";
import { ultimos4De, ultimos4DeCuenta } from "./cuentaSola";
import type { PagoDeBandeja } from "../bandejaPagos";

/** El tipo de una tarjeta de crédito, como lo guarda la app (`AccountType.creditCard`). */
const TARJETA_DE_CREDITO = "Tarjeta de crédito";

/** Cuántos se leen de una vez, los más recientes. La página pide más al llegar al final (`limite`). */
export const TOPE = 200;
/** Los archivados que enseña la app (`InboxViewModel.resolvedDraftsLimit`). */
export const TOPE_ARCHIVADOS = 500;
/** PostgREST corta cada página en 1.000 filas. */
const PAGINA = 1000;
/** Un freno, no un límite de producto: nadie revisa 5.000 pendientes en una lista. */
const TOPE_PENDIENTES = 5000;

/** `?limite=`: de `TOPE` en `TOPE`, hasta `maximo`. */
export function limiteDe(q: URLSearchParams | undefined, maximo: number = TOPE_PENDIENTES): number {
  const n = Number(q?.get("limite"));
  return Number.isInteger(n) && n > TOPE ? Math.min(n, maximo) : TOPE;
}

/** Las columnas que la web lee desde `web1_01`. */
export const COLUMNAS_BASE =
  "sync_id,note,amount,date,cached_currency_code,cached_account_name,cached_subcategory_name,source_type_raw,evidence,created_at,needs_user_input";

/** Las que añade `web5_01`. */
export const COLUMNAS_WEB5 =
  "account_ref,subcategory_ref,tag_refs,confidence_amount,confidence_date,confidence_merchant,confidence_subcategory,cached_subcategory_icon,cached_category_color_hex,origin_reason_key,origin_actor_name,origin_group_name,split_group_zone_id";

/** La vista de `web5_01` con las fuentes de cada pendiente unido, sin su texto crudo. */
export const VISTA_UNIDOS = "inbox_draft_joins";

/** La vista de `web9_11` con lo que pide cada pendiente de grupo. */
export const VISTA_DE_GRUPO = "inbox_group_drafts";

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

export type Falta = "cuenta" | "categoria" | "monto";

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
  /** El gasto de grupo del que sale un pendiente (`web9_06`); `null`: no sale de uno o la nube aún no lo dice. */
  gasto: string | null;
  /** `guardado` o `descartado` en Archivados; `null` en un pendiente. */
  estado: "guardado" | "descartado" | null;
  /** Las fuentes de un pendiente unido (la suya primero), o `null`. */
  unidoCon: Fuente[] | null;
  yaRegistrado: YaRegistrado | null;
  /** Sale de un pago planificado o está unido: guardarlo, editarlo y descartarlo piden `web9_01`. */
  enlazado: boolean;
  /** Enlazado y la nube ya lo deja tocar. En uno suelto, `true`. */
  sePuede: boolean;
  /** El pago planificado del que sale; `null` si no sale de ninguno o no se sabe. */
  pago: PagoDelBorrador | null;
  /** Qué pide un pendiente de grupo que la web sabe completar (`web9_11`); `null`: no es uno, o se completa en el iPhone. */
  completar: ClaseDeGrupo | null;
  /** Los 4 últimos dígitos que trae un aviso del banco por correo; `null`: no los trae. */
  digitos: string | null;
  /** La cuenta y la categoría que propuso Yala IA en el iPhone; `null`: ninguna. La marca se enseña mientras una siga puesta. */
  sugerido: Sugerido | null;
  /** Solo en Archivados: qué se puede hacer con él. */
  archivo: { registro: string | null; devolver: boolean; eliminar: boolean } | null;
}

/** `web_draft_group_kind`: la cuenta (y la categoría), solo la categoría, la cuenta de un pago o el monto de uno que cambió. */
export type ClaseDeGrupo = "account" | "classify" | "settlement" | "change";

/** Lo que pinta la hoja de un pendiente de grupo. */
export interface OpcionesDeGrupo {
  clase: ClaseDeGrupo;
  grupo: string;
  divisa: string;
  /** El importe con su signo: lo que pagaste, tu parte, o el pago. */
  importe: number;
  descripcion: string;
  dia: string | null;
  /** Solo en un gasto. */
  tuParte: number | null;
  /** Ya está en una de tus cuentas: el pendiente sobra. */
  yaRegistrado: boolean;
  /** Hace falta elegir categoría. */
  pideCategoria: boolean;
  /** La que ya trae el pendiente, por su id, y el nombre de la que puso el grupo. */
  categoria: string | null;
  categoriaDelGrupo: string | null;
  /** Entre cuáles elegir: las tuyas en esa moneda. Vacía si no se pide cuenta. */
  cuentas: { id: string; nombre: string }[];
  candidatos: { id: string; dia: string; nota: string | null; importe: number; cuenta: string; categoria: string | null }[];
  /** Con quién es el pago; «» si no se sabe. */
  persona: string;
  /** Solo en `change`: lo que tenía el pago, lo que hay en tu cuenta y en cuál. `null`: ya no hay registro que ajustar. */
  cambio: { antes: number; registrado: number; cuenta: string | null } | null;
}

export interface PagoDelBorrador {
  id: string;
  nombre: string;
  /** El importe estimado que tenía antes de unirse con el cargo de verdad. */
  antes: number | null;
}

export interface Bandeja {
  pendientes: Borrador[];
  /** La nube ya tiene `web9_11`: se ofrecen Transferencia y «Compartido». */
  conGrupos: boolean;
  /** «¿Es el mismo gasto?» y «¿Es tu pago…?». Vacías sin `web9_01`. */
  preguntas: Preguntas;
  /** `true` si la nube aún no deja leer lo de `web5_01`: la Bandeja sale con lo de antes. */
  parcial: boolean;
  /** La nube ya deja devolver uno descartado (`web9_01`): descartar no pregunta y ofrece «Deshacer». */
  sePuedeDevolver: boolean;
  /** Las cuentas que ya tienen su número con 4 cifras o más: a esas no se les ofrece guardarlo. `null`: no se sabe. */
  conNumero: string[] | null;
}

export interface Archivados {
  archivados: Borrador[];
  hayMas: boolean;
  /** Cuántos hay, hasta `TOPE_ARCHIVADOS`. */
  total: number;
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

/** Qué le falta, sin repetir y en el orden de `needs_user_input`; luego el monto si no lo tiene. */
export function faltaDe(needs: readonly string[] | null | undefined, hayImporte: boolean): Falta[] {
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

export interface ParaComparar {
  amount: number | null;
  fecha: number;
  cuenta: string | null;
  divisaCuenta: string | null;
  origen: string | null;
}

/**
 * `InboxDuplicateCheck`: los registros ya guardados que se parecen, del más cercano al más lejano. `diaDe` da el día en la
 * zona de la persona e `inicioDe` el instante en que empieza un día.
 */
export function gemelosDe(b: ParaComparar, registros: readonly Gemelo[], diaDe: (ms: number) => string, inicioDe: (dia: string) => number): Gemelo[] {
  if (b.amount == null || !b.cuenta || !Number.isFinite(b.fecha) || !b.divisaCuenta) return [];
  const { amount, cuenta } = b;
  const dia = diaDe(b.fecha);
  const desde = inicioDe(addDays(dia, -1));
  const hasta = inicioDe(addDays(dia, 2));
  // Un pelo por encima del céntimo, como la app: −42,50 y −42,51 en coma flotante no restan exactamente 0,01.
  const bajo = amount - 0.01 - 1e-9;
  const alto = amount + 0.01 + 1e-9;
  return registros
    .map((r) => ({ r, t: r.date ? Date.parse(r.date) : NaN, n: numero(r.amount) }))
    .filter(({ r, t, n }) => {
      if (!Number.isFinite(t) || n == null || t < desde || t >= hasta || n < bajo || n > alto) return false;
      if (r.currency_code !== b.divisaCuenta || n < 0 !== amount < 0) return false;
      return !r.account_ref || r.account_ref.toLowerCase() === cuenta.toLowerCase();
    })
    .sort((x, y) => Math.abs(x.t - b.fecha) - Math.abs(y.t - b.fecha))
    .map(({ r }) => r);
}

/**
 * El registro que se avisa. Apple Pay y el correo del banco mandan cada pago una sola vez, así que no se comparan con los
 * registros que salieron de esa misma fuente (`mismaFuente`): son otra compra igual. Sin `web9_01` no se sabe de dónde
 * salió cada registro (`null`), y con esas dos fuentes no se señala nada.
 */
export function gemeloDe(
  b: ParaComparar,
  registros: readonly Gemelo[],
  diaDe: (ms: number) => string,
  inicioDe: (dia: string) => number,
  mismaFuente: ReadonlySet<string> | null = null,
): Gemelo | null {
  const una = !!b.origen && UNA_VEZ.has(b.origen);
  if (una && !mismaFuente) return null;
  return gemelosDe(b, registros, diaDe, inicioDe).find((r) => !una || !mismaFuente?.has(r.sync_id.toLowerCase())) ?? null;
}

function registrosEntre(ctx: ToolContext, primero: string, ultimo: string, tz: string): Promise<Gemelo[]> {
  const desde = zonedDayStartUtc(addDays(primero, -1), tz).toISOString();
  const hasta = zonedDayStartUtc(addDays(ultimo, 2), tz).toISOString();
  return ctx.reader
    .all<Gemelo>("tx_items", [
      ["select", "sync_id,date,amount,currency_code,account_ref,note"],
      NOT_DELETED,
      ["and", `(date.gte."${desde}",date.lt."${hasta}")`],
      ["order", "sync_id.asc"],
    ])
    .then((r) => r.rows);
}

const yaRegistradoDe = (g: Gemelo, tz: string): YaRegistrado => ({
  dia: dayInZone(new Date(Date.parse(g.date!)), tz),
  nota: g.note?.trim() || null,
  importe: numero(g.amount)!,
  divisa: g.currency_code,
});

/**
 * Al guardar: ¿hay ya un registro parecido al que se va a crear, con los datos corregidos? Una lectura que falla deja
 * guardar, como en la app.
 */
export async function duplicadoAlGuardar(ctx: ToolContext, b: ParaComparar, tz: string): Promise<YaRegistrado | null> {
  try {
    const dia = dayInZone(new Date(b.fecha), tz);
    const registros = await registrosEntre(ctx, dia, dia, tz);
    const diaDe = (ms: number) => dayInZone(new Date(ms), tz);
    const inicioDe = (d: string) => zonedDayStartUtc(d, tz).getTime();
    const posibles = gemelosDe(b, registros, diaDe, inicioDe);
    if (!posibles.length) return null;
    const misma = b.origen && UNA_VEZ.has(b.origen) ? await deLaMismaFuente(ctx, posibles.map((g) => g.sync_id), b.origen) : null;
    const g = gemeloDe(b, registros, diaDe, inicioDe, misma);
    return g && yaRegistradoDe(g, tz);
  } catch {
    return null;
  }
}

const POR_LLEGADA: [string, string] = ["order", "created_at.desc,sync_id.asc"];
const ARCHIVADOS: [string, string][] = [
  ["status_raw", "in.(approved,rejected)"],
  ["or", "(cached_account_name.not.is.null,source_type_raw.eq.groupSettlement)"],
];

/** Lee con las columnas de `web5_01`; sin permiso, con las de siempre. */
async function leerBorradores(ctx: ToolContext, filtros: [string, string][], extra: string[], limite: number) {
  const leer = (cols: string[]): Promise<FilaBorrador[]> => {
    const consulta: [string, string][] = [["select", [COLUMNAS_BASE, ...cols].join(",")], NOT_DELETED, ...filtros, POR_LLEGADA];
    return limite <= PAGINA ? ctx.reader.one<FilaBorrador>("inbox_drafts", consulta, limite) : ctx.reader.all<FilaBorrador>("inbox_drafts", consulta, limite).then((r) => r.rows);
  };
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
function enriquecer(fila: FilaBorrador, lookup: Lookup | null, tz: string, principal: string | null, sugerido: Sugerido | null = null): Omit<Borrador, "gasto" | "unidoCon" | "yaRegistrado" | "enlazado" | "sePuede" | "pago" | "completar" | "archivo"> {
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
    digitos: pendiente ? digitosDe(f) : null,
    sugerido: pendiente ? sugerido : null,
    cuotas: pendiente ? (cuotasAlGuardar(f, (importe ?? 0) < 0, cuenta?.type)?.cuotas ?? null) : null,
    origen: origenDe(f.source_type_raw, f.evidence, importe != null),
    dia: Number.isFinite(ef) ? dayInZone(new Date(ef), tz) : null,
    falta: pendiente ? faltaDe(f.needs_user_input, importe != null) : [],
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

/** Lo que propuso Yala IA en un pendiente. */
export interface Sugerido {
  cuenta: string | null;
  categoria: string | null;
}
/** La marca que guarda el propio pendiente: «cuenta:subcategoría» (`AvisoBancoSugeridos.Marca.guardada`). */
export function sugeridoGuardado(texto: string | null | undefined): Sugerido | null {
  const [cuenta, categoria, ...resto] = (texto ?? "").split(":");
  if (resto.length || categoria === undefined || !(cuenta || categoria)) return null;
  return { cuenta: cuenta?.toLowerCase() || null, categoria: categoria.toLowerCase() || null };
}

/** Las marcas de los pendientes, por su id. Vacío si la nube aún no tiene la columna o no la deja leer. */
async function sugeridosGuardados(ctx: ToolContext): Promise<Map<string, Sugerido>> {
  const { rows } = await ctx.reader.all<{ sync_id: string; ai_suggestion_raw: string | null }>("inbox_drafts", [
    ["select", "sync_id,ai_suggestion_raw"], NOT_DELETED, ["status_raw", "eq.pending"], ["ai_suggestion_raw", "not.is.null"], ["order", "sync_id.asc"],
  ]);
  const mapa = new Map<string, Sugerido>();
  for (const r of rows) {
    const s = sugeridoGuardado(r.ai_suggestion_raw);
    if (s) mapa.set(r.sync_id.toLowerCase(), s);
  }
  return mapa;
}

/** Respaldo, para los pendientes sin la marca puesta. La preferencia que sube el iPhone: los últimos 50, «instante:cuenta:subcategoría» separados por coma (`AvisoBancoSugeridos.swift`). */
export const SUGERIDOS_IA = "bandejaSugeridosIA";

/** Lo que propuso la IA en el pendiente que nació en `creado`. El instante puede bailar un milisegundo al pasar por la nube. */
export function sugeridoDe(texto: string | undefined, creado: string | null | undefined): Sugerido | null {
  const ms = Date.parse(creado ?? "");
  if (!texto || !Number.isFinite(ms)) return null;
  for (const entrada of texto.split(",").reverse()) {
    const [cuando, cuenta, categoria, ...resto] = entrada.split(":");
    if (resto.length || categoria === undefined || !cuando || Math.abs(Number(cuando) - ms) > 1) continue;
    return cuenta || categoria ? { cuenta: cuenta?.toLowerCase() || null, categoria: categoria.toLowerCase() || null } : null;
  }
  return null;
}

/** Los 4 últimos dígitos que ofrece guardar un aviso del banco por correo (`AvisoBancoIALogica.digitosParaGuardar`). */
export function digitosDe(f: Pick<FilaBorrador, "source_type_raw" | "evidence">): string | null {
  return f.source_type_raw === "emailAlert" ? ultimos4De(f.evidence ?? "") : null;
}

/** Las cuentas que ya tienen su número. Es para no ofrecerlo otra vez: si no se puede leer, no se ofrece a ninguna. */
async function cuentasConNumero(ctx: ToolContext): Promise<string[] | null> {
  try {
    const { rows } = await ctx.reader.all<{ sync_id: string; account_number: string | null }>("accounts", [["select", "sync_id,account_number"], NOT_DELETED, ["order", "sync_id.asc"]]);
    return rows.filter((c) => ultimos4DeCuenta(c.account_number)).map((c) => c.sync_id.toLowerCase());
  } catch {
    return null;
  }
}

/** Cuántos pendientes hay de verdad, o `null` si no se pudo contar. */
export function contarPendientes(ctx: ToolContext): Promise<number | null> {
  return ctx.reader.all<{ sync_id: string }>("inbox_drafts", [["select", "sync_id"], NOT_DELETED, ["status_raw", "eq.pending"], ["order", "sync_id.asc"]]).then(
    (r) => r.rows.length,
    () => null,
  );
}

/** Lee `ids` de cien en cien: más no caben en la dirección. */
async function porTandas<T>(ids: readonly string[], leer: (filtro: [string, string], cuantos: number) => Promise<T[]>): Promise<T[]> {
  const tandas: Promise<T[]>[] = [];
  for (let i = 0; i < ids.length; i += 100) {
    const t = ids.slice(i, i + 100);
    tandas.push(leer(["sync_id", `in.(${t.join(",")})`], t.length));
  }
  return (await Promise.all(tandas)).flat();
}

/** La zona de la persona y sus preferencias (`null`: no llegaron). */
async function zona(ctx: ToolContext): Promise<{ tz: string; prefs: Map<string, string> | null }> {
  const prefsP = loadPrefs(ctx, [SUGERIDOS_IA]);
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
export async function pendientes(ctx: ToolContext, limite: number = TOPE): Promise<Bandeja> {
  const [{ filas, parcial }, { tz, prefs }, marcas] = await Promise.all([
    leerBorradores(ctx, [["status_raw", "eq.pending"]], [], limite),
    zona(ctx),
    opcional(sugeridosGuardados(ctx), new Map<string, Sugerido>()),
  ]);
  const lookup = parcial || filas.length === 0 ? null : await opcional(loadLookup(ctx), null as Lookup | null);
  const principal = divisaPrincipal(lookup, prefs);
  const base = ordenar(filas).map((f) => enriquecer(f, lookup, tz, principal, marcas.get(f.sync_id.toLowerCase()) ?? sugeridoDe(prefs?.get(SUGERIDOS_IA), f.created_at)));

  // Unidos: la vista de `web5_01`. Sin ella, ninguno.
  const ids = base.map((b) => b.sync_id);
  const unidos =
    parcial || ids.length === 0
      ? []
      : await opcional(
          porTandas(ids, (filtro, cuantos) => ctx.reader.one<FilaUnido>(VISTA_UNIDOS, [["select", "sync_id,fuentes"], filtro], cuantos)),
          [] as FilaUnido[],
        );
  const unidoPorId = new Map(unidos.map((u) => [u.sync_id.toLowerCase(), u]));

  // De qué gasto de grupo sale cada uno (`web9_06`), para «Quitar de aquí». Sin la columna, ninguno.
  const gastos = base.some((b) => b.source_type_raw === "groupExpense") ? await opcional(gastosDeBorradores(ctx, limite), [] as GastoDeBorrador[]) : [];
  const gastoPorId = new Map(gastos.map((g) => [g.sync_id.toLowerCase(), g.split_expense_id?.toLowerCase() ?? null]));

  // Qué pide cada uno de grupo (`web9_11`). `null`: la nube aún no lo tiene.
  const clases = parcial
    ? null
    : await opcional(
        ctx.reader
          .one<{ sync_id: string; kind: ClaseDeGrupo | null }>(VISTA_DE_GRUPO, [["select", "sync_id,kind"]], limite)
          .then((f) => new Map(f.map((x) => [x.sync_id.toLowerCase(), x.kind]))),
        null as Map<string, ClaseDeGrupo | null> | null,
      );

  // De qué pago sale cada uno y con qué se unió (`web9_01`). `null`: la nube aún no lo tiene.
  const lazos: Lazos | null =
    parcial || ids.length === 0
      ? null
      : await opcional(leerLazos(ctx, [["or", `(status_raw.eq.pending,and(joined.is.true,payment_ref.not.is.null,status_raw.eq.approved))`]]), null as Lazos | null);
  const lazoDe = (id: string) => lazos?.get(id.toLowerCase());
  const pagos: PagoDeBandeja[] = lazos ? await opcional(leerPagos(ctx), [] as PagoDeBandeja[]) : [];
  const pagoPorId = new Map(pagos.map((p) => [p.sync_id.toLowerCase(), p]));

  // «Ya registrado»: los registros del tramo que cubre a todos los candidatos, en una sola lectura.
  const candidatos = base.filter((b) => !b.esDeGrupo && b.account_ref && numero(b.amount) != null && Number.isFinite(efectiva(b)));
  let registros: Gemelo[] = [];
  if (candidatos.length && lookup) {
    const dias = candidatos.map((b) => dayInZone(new Date(efectiva(b)), tz)).sort();
    registros = await opcional(registrosEntre(ctx, dias[0]!, dias[dias.length - 1]!, tz), [] as Gemelo[]);
  }
  const diaDe = (ms: number) => dayInZone(new Date(ms), tz);
  const inicioDe = (dia: string) => zonedDayStartUtc(dia, tz).getTime();
  const paraComparar = (b: (typeof base)[number]): ParaComparar => ({
    amount: numero(b.amount),
    fecha: efectiva(b),
    cuenta: b.account_ref ?? null,
    divisaCuenta: porId(lookup?.accounts, b.account_ref)?.currency_code ?? null,
    origen: b.source_type_raw,
  });
  // Los registros parecidos que salieron de la misma fuente, por fuente.
  const misma = new Map<string, Set<string> | null>();
  if (lazos) {
    for (const origen of UNA_VEZ) {
      const parecidos = candidatos.filter((b) => b.source_type_raw === origen).flatMap((b) => gemelosDe(paraComparar(b), registros, diaDe, inicioDe));
      misma.set(origen, await opcional(deLaMismaFuente(ctx, [...new Set(parecidos.map((g) => g.sync_id))], origen), null));
    }
  }
  const preguntas = lazos
    ? await opcional(preguntasDe(ctx, filas.map(soloPedidas), lazos, pagos, lookup, tz), SIN_PREGUNTAS)
    : SIN_PREGUNTAS;

  return {
    parcial,
    conGrupos: clases !== null,
    preguntas,
    sePuedeDevolver: lazos !== null,
    conNumero: base.some((b) => b.digitos) ? await cuentasConNumero(ctx) : null,
    pendientes: base.map((b) => {
      const gemelo = b.esDeGrupo ? null : gemeloDe(paraComparar(b), registros, diaDe, inicioDe, misma.get(b.source_type_raw ?? "") ?? null);
      const lazo = lazoDe(b.sync_id);
      const unidoCon = fuentesDe(b.origen, unidoPorId.get(b.sync_id.toLowerCase()));
      return {
        ...b,
        gasto: gastoPorId.get(b.sync_id.toLowerCase()) ?? null,
        unidoCon,
        yaRegistrado: gemelo ? yaRegistradoDe(gemelo, tz) : null,
        ...enlaceDe(b, lazo, !!lazos, !!unidoCon),
        pago: pagoDelBorrador(b, lazo, pagoPorId),
        completar: clases?.get(b.sync_id.toLowerCase()) ?? null,
        archivo: null,
      };
    }),
  };
}

/** ¿Está enlazado, y se puede tocar? Sin los lazos se deduce del origen y de lo que ya enseña `web5_01`. */
function enlaceDe(b: FilaBorrador, lazo: Lazo | undefined, hayLazos: boolean, unido: boolean): { enlazado: boolean; sePuede: boolean } {
  if (hayLazos && lazo) {
    const enlazado = !!lazo.payment_ref || lazo.joined;
    return { enlazado, sePuede: !lazo.joined || !!lazo.join_info };
  }
  const enlazado = unido || b.source_type_raw === "scheduledPayment" || b.source_type_raw === "subscription";
  return { enlazado, sePuede: !enlazado };
}

function pagoDelBorrador(b: FilaBorrador, lazo: Lazo | undefined, pagos: Map<string, PagoDeBandeja>): PagoDelBorrador | null {
  const p = lazo?.payment_ref ? pagos.get(lazo.payment_ref.toLowerCase()) : undefined;
  if (!p) return null;
  const r = lazo?.join_info;
  const antes = r?.holderSource.source === "planned" && r.holderIsEstimate ? (r.holderBefore.amount ?? null) : null;
  const ahora = numero(b.amount);
  return { id: p.sync_id, nombre: p.name ?? "", antes: antes != null && ahora != null && Math.abs(Math.abs(antes) - Math.abs(ahora)) >= 0.005 ? antes : null };
}

/** De estos ids de registro, los que siguen vivos. */
async function registrosVivos(ctx: ToolContext, ids: string[]): Promise<Set<string>> {
  const vivos = new Set<string>();
  for (let i = 0; i < ids.length; i += 100) {
    const filas = await ctx.reader.one<{ sync_id: string }>("tx_items", [["select", "sync_id"], NOT_DELETED, ["sync_id", `in.(${ids.slice(i, i + 100).join(",")})`]], 100);
    for (const f of filas) vivos.add(f.sync_id.toLowerCase());
  }
  return vivos;
}

/** Archivados: lo guardado o descartado, los más recientes (`isShownInArchive`). */
export async function archivados(ctx: ToolContext, limite: number = TOPE): Promise<Archivados> {
  const [{ filas, parcial }, { tz, prefs }, contados] = await Promise.all([
    leerBorradores(ctx, ARCHIVADOS, ["status_raw"], limite + 1),
    zona(ctx),
    contarArchivados(ctx),
  ]);
  const lista = filas.slice(0, limite);
  // Al llegar a los 500 de la app no se ofrecen más.
  const hayMas = filas.length > limite && limite < TOPE_ARCHIVADOS;
  const total = Math.max(contados ?? 0, lista.length);
  const lookup = parcial || lista.length === 0 ? null : await opcional(loadLookup(ctx), null as Lookup | null);
  const principal = divisaPrincipal(lookup, prefs);
  // «Ver registro», «Volver a pendientes» y «Eliminar para siempre» (`web9_01`). Sin ella, nada.
  const leerPorTandas = async () => {
    const todos = new Map<string, Lazo>();
    for (let i = 0; i < lista.length; i += 100) {
      const l = await leerLazos(ctx, [["sync_id", `in.(${lista.slice(i, i + 100).map((f) => f.sync_id).join(",")})`]]);
      if (!l) return null;
      for (const [k, v] of l) todos.set(k, v);
    }
    return todos as Lazos;
  };
  const lazos = parcial || !lista.length ? null : await opcional(leerPorTandas(), null as Lazos | null);
  const vivos = lazos
    ? await opcional(registrosVivos(ctx, [...lazos.values()].map((l) => l.approved_ref).filter((x): x is string => !!x)), null as Set<string> | null)
    : null;
  return {
    parcial,
    hayMas,
    total,
    archivados: ordenar(lista).map((f) => {
      const b = enriquecer(f, lookup, tz, principal);
      const lazo = lazos?.get(f.sync_id.toLowerCase());
      return { ...b, gasto: null, unidoCon: null, yaRegistrado: null, enlazado: false, sePuede: true, pago: null, completar: null, archivo: lazo && vivos ? archivoDe(f, lazo, vivos) : null };
    }),
  };
}

/** Cuántos archivados enseña la app: como mucho, `TOPE_ARCHIVADOS`. `null`: no se pudo contar. */
export function contarArchivados(ctx: ToolContext): Promise<number | null> {
  return ctx.reader.one<{ sync_id: string }>("inbox_drafts", [["select", "sync_id"], NOT_DELETED, ...ARCHIVADOS, POR_LLEGADA], TOPE_ARCHIVADOS).then(
    (r) => r.length,
    () => null,
  );
}

/** Lo que el iPhone deja hacer con cada uno en Archivados. */
export function archivoDe(f: FilaBorrador, lazo: Lazo, vivos: ReadonlySet<string>): Borrador["archivo"] {
  const ref = lazo.approved_ref?.toLowerCase() ?? null;
  const registro = f.status_raw === "approved" && ref && vivos.has(ref) ? ref : null;
  const deGasto = f.source_type_raw === "groupExpense";
  // La marca de una liquidación ya registrada, y el aviso de que cambió su importe, se quedan.
  const marca = f.source_type_raw === "groupSettlement" && (!!registro || !!f.origin_reason_key);
  return { registro, devolver: !registro && !deGasto, eliminar: !deGasto && !marca };
}
