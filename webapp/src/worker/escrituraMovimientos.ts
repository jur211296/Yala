/**
 * Escritura directa, parte 2: crear, editar y borrar registros (gasto, ingreso y transferencia) en la nube personal.
 * Lo que la web guarda aquí entra en los saldos al momento, sin pasar por la Bandeja del iPhone.
 *
 * El cuerpo llega en el idioma de la página (`tipo: gasto | ingreso | transferencia`, también `expense | income |
 * transfer`) con el importe SIEMPRE positivo: el signo lo pone el Worker, como la app (gasto negativo, ingreso positivo).
 * Al editar una devolución (un importe contrario a su categoría) sin cambiarla de tipo, conserva su signo.
 *
 * Lo que la app guarda junto al importe, y la web también (grupo de coherencia `money`: va entero o no va):
 * - `amount_in_preferred_currency`: el importe en tu divisa principal, con la tasa del día UTC de la fecha.
 * - `exchange_rate`: |importe en tu divisa / importe| (1 si el importe es 0).
 * - `preferred_currency_code`: tu divisa principal.
 * - `is_exchange_rate_provisional`: la tasa no es la exacta de ese día (la de un día anterior o la tabla estática).
 * Con `tasa` (un gasto o un ingreso en otra divisa) manda la que escribió la persona, que es la de su banco: es exacta por
 * definición (`ForeignManualRateLogic` de la app). Al editar sin cambiar de día ni de divisa se queda la que tenía.
 *
 * Un gasto o un ingreso NUEVO lleva subcategoría siempre, como en la app (400 `subcategoria`). Editar uno viejo que no la
 * tiene se deja.
 *
 * La fecha: hoy, con la hora de ahora; otro día, a mediodía de tu zona, lejos de los bordes del día. `local_day` es el
 * día elegido.
 *
 * Transferencias (`TransferPairFactory` de la app): dos patas en un solo paso (`web_create_transfer`), la de salida
 * en negativo en la divisa de la cuenta de origen y la de entrada en positivo en la de la cuenta de destino. Si las
 * divisas difieren y no se dice cuánto llegó, se convierte con la tasa del día. Cada pata lleva la subcategoría de
 * transferencia que ya exista (la de gasto en la salida, la de ingreso en la entrada); si no hay, ninguna: la web no la
 * crea.
 *
 * Editar lo que no es un gasto o un ingreso (YAL-849):
 * - Una transferencia, con `cuenta_destino`: las dos patas a la vez, como `saveTransfer` de la app, por web9_09. Sin
 *   `cuenta_destino` (una página abierta de antes), o con la nube sin web9_09, solo la nota de esa pata y la fecha de las dos.
 * - `tipo: "grupo"`: clasificar un gasto de grupo. Con las reglas de `BridgedEditPolicy`: la categoría y las etiquetas y, si lo
 *   pagaste tú, la cuenta en la misma moneda. Lo demás se cambia en el grupo.
 * - `tipo: "ajuste"`: la nota, la fecha y el monto de un ajuste de saldo, que conserva su signo.
 *
 * Devoluciones de un gasto (YAL-929, por web9_35): un ingreso con `devolucion_de: <gasto>` queda unido a él, con su categoría, al crearlo o
 * al editarlo; con `null` se quita y va a «Reembolsos», o a la subcategoría que se mande. Al eliminar un gasto, `devoluciones` dice si las
 * suyas se van (`"eliminar"`) o pasan a «Reembolsos» (`"soltar"`). Un gasto que ya no vale: 400 `devolucion_de`. Que las devoluciones
 * sigan a su gasto al cambiarle la categoría lo hace la base.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, InvalidInputError, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { convertOn, utcDateKey, type RateBook } from "../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { num } from "../../../shared-core/src/logic/types";
import { loadLookup, loadPrefs, loadRates, resolvePreferredCurrency, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import type { RegistroParaGrupo } from "./groupsWrite";
import { guardarFilas, leerFilas, parejaDe, VARIOS_MAX, type Fallo as Fallida, type FilaEditable, type Plano } from "./filasEditables";
import { horaEn, montoDesdeSuCuenta } from "./lecturas/registros";
import { devolucionesDe } from "./lecturas/uniones";
import { calcularParte, divisorDe, TIPOS_DE_PARTE, type Parte, type TipoDeParte } from "./miParte";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";
import { IMPORTE_MAX, NOTA_MAX, PRIMER_DIA } from "./topes";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;
export const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));
/** Controles y marcas de dirección: no entran en una nota (lo mismo que en los borradores de la web). */
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const TASA_MAX = 1_000_000_000;
const ochoDecimales = (tasa: number) => Math.round(tasa * 1e8) / 1e8;
const ETIQUETAS_MAX = 20;
const NECESIDADES = ["esencial", "prioritaria", "opcional", "sin_clasificacion"];

/**
 * Los nombres de la subcategoría de transferencia (`Subcategory.transferNames` y `seededTransferNames` de la app). La
 * nube no guarda el papel de sistema: se reconoce por el nombre entre las sembradas por Yala o marcadas de sistema.
 */
export const NOMBRES_TRANSFERENCIA: ReadonlySet<string> = new Set([
  "Transferencia entre cuentas",
  "Transfer between accounts",
  "Überweisung zwischen Konten",
  "Virement entre comptes",
  "Trasferimento tra conti",
  "Transferência entre contas",
  "Transferencia entre contas",
  "Overschrijving tussen rekeningen",
  "Transfer między kontami",
  "口座間振替",
  "账户间转账",
  "Account transfer",
  "Kontoüberweisung",
  "Rekeningoverdracht",
  "口座振替",
  "账户转账",
]);

type Tipo = "gasto" | "ingreso" | "transferencia";
type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });

export interface DatosMovimiento {
  tipo: Tipo;
  importe: number;
  /** `null`: la de la cuenta (o la que ya tenía el registro). */
  divisa: string | null;
  cuenta: string;
  cuentaDestino: string | null;
  /** Solo transferencias entre divisas distintas: lo que llegó. `null`: se convierte. */
  importeDestino: number | null;
  /** Unidades de tu divisa por una de la del importe, escrita a mano. `null`: la del día. */
  tasa: number | null;
  /** `undefined`: no se toca; `null`: sin subcategoría. */
  subcategoria: string | null | undefined;
  /** Al editar, `undefined`: la nota no se toca. */
  nota: string | undefined;
  /** Las notas por defecto de cada pata de una transferencia, en el idioma de la página («Transferencia a X»). */
  notaSalida: string;
  notaEntrada: string;
  fecha: string;
  /** `undefined`: no se tocan. */
  etiquetas: string[] | undefined;
  /** La necesidad puesta a mano. `null`: la de su categoría; `undefined`: no se toca. */
  necesidad: string | null | undefined;
  /** «Mi parte». `null`: sin reparto; `undefined`: no se toca. */
  parte: Parte | null | undefined;
  /** El gasto del que un ingreso es devolución (web9_35). `null`: se quita de su gasto; `undefined`: no se toca. */
  devolucionDe: string | null | undefined;
}

const limpiar = (v: string) => v.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim();

function texto(v: unknown, campo: string): string | Fallo {
  if (v === undefined || v === null) return "";
  if (typeof v !== "string") return entrada(campo);
  const limpio = limpiar(v);
  return limpio.length > NOTA_MAX ? entrada(campo) : limpio;
}

function uuid(v: unknown): string | null {
  return typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null;
}

function importeDe(v: unknown): number | null {
  // Se valida ya redondeado: 0,001 no es un importe.
  const n = typeof v === "number" && Number.isFinite(v) ? Math.round(v * 100) / 100 : Number.NaN;
  return Number.isFinite(n) && n > 0 && n <= IMPORTE_MAX ? n : null;
}

function tipoDe(v: unknown): Tipo | null {
  if (v === "gasto" || v === "expense") return "gasto";
  if (v === "ingreso" || v === "income") return "ingreso";
  if (v === "transferencia" || v === "transfer") return "transferencia";
  return null;
}

/** Las etiquetas de un cuerpo: sin repetir. `undefined` si no vienen; `null` si no valen. */
function etiquetasDe(v: unknown): string[] | undefined | null {
  if (v === undefined) return undefined;
  if (!Array.isArray(v) || v.length > ETIQUETAS_MAX) return null;
  const ids = v.map(uuid);
  return ids.some((x) => x === null) ? null : [...new Set(ids as string[])];
}

/** «Mi parte» de un cuerpo, ya comprobada. `undefined` si no vale. */
function parteDe(v: unknown): Parte | undefined {
  const o = (v ?? {}) as Record<string, unknown>;
  const n = (x: unknown) => (typeof x === "number" && Number.isFinite(x) ? x : Number.NaN);
  const parte: Parte = { tipo: o.tipo as TipoDeParte, total: n(o.total), valor: n(o.valor), de: o.tipo === "shares" ? n(o.de) : null };
  const enteros = parte.tipo === "equal" || parte.tipo === "shares" ? [parte.valor, parte.de ?? 1] : [];
  if (!TIPOS_DE_PARTE.includes(parte.tipo) || !(parte.total <= IMPORTE_MAX) || !enteros.every(Number.isInteger)) return undefined;
  return calcularParte(parte) === null ? undefined : parte;
}

const diaValido = (v: unknown): v is string =>
  typeof v === "string" && DAY_RE.test(v) && !Number.isNaN(Date.parse(v)) && new Date(v).toISOString().slice(0, 10) === v;

/**
 * Valida el cuerpo de crear y de editar. Devuelve el primer campo que no vale, para que la página lo marque. Al editar
 * una transferencia sin cuenta de destino solo cambian la nota de esa pata y la fecha.
 */
export function leerDatos(cuerpo: unknown, edicion = false): { ok: true; value: DatosMovimiento } | Fallo {
  if (!cuerpo || typeof cuerpo !== "object" || Array.isArray(cuerpo)) return entrada("cuerpo");
  const b = cuerpo as Record<string, unknown>;
  const tipo = tipoDe(b.tipo);
  if (!tipo) return entrada("tipo");
  const importe = importeDe(b.importe);
  if (importe === null) return entrada("importe");
  let divisa: string | null = null;
  if (b.divisa !== undefined && b.divisa !== null && b.divisa !== "") {
    divisa = typeof b.divisa === "string" ? b.divisa.trim().toUpperCase() : "";
    if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
  }
  const cuenta = uuid(b.cuenta);
  if (!cuenta) return entrada("cuenta");
  let cuentaDestino: string | null = null;
  let importeDestino: number | null = null;
  if (tipo === "transferencia" && (!edicion || b.cuenta_destino !== undefined)) {
    cuentaDestino = uuid(b.cuenta_destino);
    if (!cuentaDestino || cuentaDestino === cuenta) return entrada("cuenta_destino");
    if (b.importe_destino !== undefined && b.importe_destino !== null && b.importe_destino !== "") {
      importeDestino = importeDe(b.importe_destino);
      if (importeDestino === null) return entrada("importe_destino");
    }
  }
  let tasa: number | null = null;
  if (b.tasa !== undefined && b.tasa !== null) {
    tasa = typeof b.tasa === "number" && Number.isFinite(b.tasa) ? b.tasa : 0;
    // La base guarda ocho decimales: una tasa que ahí queda en cero no vale.
    if (tipo === "transferencia" || ochoDecimales(tasa) <= 0 || tasa > TASA_MAX) return entrada("tasa");
  }
  let subcategoria: string | null | undefined;
  if (b.subcategoria === undefined) subcategoria = undefined;
  else if (b.subcategoria === null || b.subcategoria === "") subcategoria = null;
  else {
    subcategoria = uuid(b.subcategoria);
    if (!subcategoria) return entrada("subcategoria");
  }
  if (tipo === "transferencia" && subcategoria) return entrada("subcategoria");
  // Al editar sin nota, la nota no se toca: una nota escrita en el iPhone (saltos de línea, más de 500) se conserva.
  const sinNota = edicion && b.nota === undefined && b.descripcion === undefined;
  const nota = sinNota ? undefined : texto(b.nota ?? b.descripcion, "nota");
  if (nota !== undefined && typeof nota !== "string") return nota;
  const notaSalida = texto(b.nota_salida, "nota");
  if (typeof notaSalida !== "string") return notaSalida;
  const notaEntrada = texto(b.nota_entrada, "nota");
  if (typeof notaEntrada !== "string") return notaEntrada;
  const fecha = typeof b.fecha === "string" ? b.fecha : "";
  if (!diaValido(fecha)) return entrada("fecha");
  const etiquetas = etiquetasDe(b.etiquetas);
  if (etiquetas === null) return entrada("etiquetas");
  // La necesidad y «Mi parte» son de un gasto, como en la app.
  let necesidad: string | null | undefined;
  if (b.necesidad !== undefined) {
    if (b.necesidad !== null && (tipo !== "gasto" || !NECESIDADES.includes(b.necesidad as string))) return entrada("necesidad");
    necesidad = b.necesidad as string | null;
  }
  let parte: Parte | null | undefined;
  if (b.parte !== undefined) {
    parte = b.parte === null ? null : parteDe(b.parte);
    if (parte === undefined || (parte !== null && tipo !== "gasto")) return entrada("parte");
  }
  // Solo el dinero que entra es una devolución. Su categoría es la de su gasto, mande la página la que mande.
  let devolucionDe: string | null | undefined;
  if (b.devolucion_de !== undefined) {
    devolucionDe = b.devolucion_de === null ? null : (uuid(b.devolucion_de) ?? undefined);
    if (devolucionDe === undefined || (devolucionDe !== null && tipo !== "ingreso")) return entrada("devolucion_de");
  }
  return { ok: true, value: { tipo, importe, divisa, cuenta, cuentaDestino, importeDestino, tasa, subcategoria, nota, notaSalida, notaEntrada, fecha, etiquetas, necesidad, parte, devolucionDe } };
}

// ─── Lo que hay que leer antes de escribir ────────────────────────────────────────────────────────────────────

interface CuentaFila {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  is_archived: boolean | null;
}
export interface SubFila {
  sync_id: string;
  name: string | null;
  category_ref: string | null;
  is_system: boolean | null;
  is_default_seed: boolean | null;
}
interface CatFila {
  sync_id: string;
  is_income: boolean | null;
}
/** Lo que se lee de un registro antes de editarlo. */
interface TxExistente {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  currency_code: string | null;
  note: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  account_ref: string | null;
  transfer_pair_id: string | null;
  balance_adjustment_type: string | null;
  split_expense_id: string | null;
  split_settlement_id: string | null;
  split_group_zone_id: string | null;
  exchange_rate: number | string | null;
  preferred_currency_code: string | null;
  is_exchange_rate_provisional: boolean | null;
  need_override: string | null;
  /** La unión de un gasto con sus devoluciones. Opcional: sin la columna en la nube, no viene. */
  refund_bag_id?: string | null;
}
const COLS_TX =
  "sync_id,date,local_day,amount,currency_code,note,category_ref,subcategory_ref,account_ref,transfer_pair_id,balance_adjustment_type,split_expense_id,split_settlement_id,split_group_zone_id,exchange_rate,preferred_currency_code,is_exchange_rate_provisional,need_override,refund_bag_id";
const COLS_SUB = "sync_id,name,category_ref,is_system,is_default_seed";

async function leerCuentas(ctx: ToolContext, ids: string[]): Promise<Map<string, CuentaFila>> {
  const filas = await ctx.reader.one<CuentaFila>(
    "accounts",
    [["select", "sync_id,name,currency_code,is_archived"], NOT_DELETED, ["sync_id", `in.(${ids.join(",")})`]],
    ids.length,
  );
  return new Map(filas.map((f) => [f.sync_id.toLowerCase(), f]));
}

/** La subcategoría y si su categoría es de ingresos. `null`: no está. */
export async function leerSubcategoria(ctx: ToolContext, id: string): Promise<{ categoria: string; esIngreso: boolean } | null> {
  const [sub] = await ctx.reader.one<SubFila>("subcategories", [["select", COLS_SUB], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  if (!sub?.category_ref) return null;
  const [cat] = await ctx.reader.one<CatFila>("categories", [["select", "sync_id,is_income"], NOT_DELETED, ["sync_id", `eq.${sub.category_ref}`]], 1);
  return cat ? { categoria: sub.category_ref.toLowerCase(), esIngreso: cat.is_income === true } : null;
}

/**
 * ¿El registro es una devolución del lado `tipo`? Su importe va al revés que su categoría: +30 en Comida, que resta de
 * los gastos. Sin categoría manda el signo, así que nunca lo es. Solo se lee la categoría si el signo no cuadra.
 */
async function esDevolucion(ctx: ToolContext, tx: TxExistente, tipo: Tipo): Promise<boolean> {
  const importe = num(tx.amount) ?? 0;
  if (importe === 0 || importe > 0 === (tipo === "ingreso")) return false;
  if (!tx.category_ref) {
    const s = tx.subcategory_ref ? await leerSubcategoria(ctx, tx.subcategory_ref.toLowerCase()) : null;
    return s !== null && s.esIngreso === (tipo === "ingreso");
  }
  const [cat] = await ctx.reader.one<CatFila>("categories", [["select", "sync_id,is_income"], NOT_DELETED, ["sync_id", `eq.${tx.category_ref}`]], 1);
  return cat !== undefined && (cat.is_income === true) === (tipo === "ingreso");
}

/** Las subcategorías de transferencia que ya existen: la de gasto (salida) y la de ingreso (entrada). */
export async function subcategoriasDeTransferencia(ctx: ToolContext): Promise<{ salida: SubFila | null; entrada: SubFila | null }> {
  const [{ rows: subs }, { rows: cats }] = await Promise.all([
    ctx.reader.all<SubFila>("subcategories", [["select", COLS_SUB], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<CatFila>("categories", [["select", "sync_id,is_income"], NOT_DELETED, ["order", "sync_id.asc"]]),
  ]);
  const ingreso = new Map(cats.map((c) => [c.sync_id.toLowerCase(), c.is_income === true]));
  const candidatas = subs
    .filter((s) => s.name && s.category_ref && NOMBRES_TRANSFERENCIA.has(s.name) && (s.is_system === true || s.is_default_seed === true))
    // La de sistema antes que la solo sembrada: una sembrada en inglés puede ser de antes del papel y normal.
    .sort((a, b) => Number(b.is_system === true) - Number(a.is_system === true));
  const de = (esIngreso: boolean) => candidatas.find((s) => ingreso.get(s.category_ref!.toLowerCase()) === esIngreso) ?? null;
  return { salida: de(false), entrada: de(true) };
}

async function leerRegistro(ctx: ToolContext, id: string): Promise<TxExistente | null> {
  const [fila] = await ctx.reader.one<TxExistente>("tx_items", [["select", COLS_TX], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  return fila ?? null;
}

/**
 * El gasto que va a recibir una devolución, o `null` si no puede. Lo que se ve desde aquí (`DevolucionesService.puedeRecibirDevoluciones`):
 * dinero que salió, y ni transferencia, ni ajuste, ni de un grupo. Los cobros de una venta los mira la base.
 */
export async function gastoConDevoluciones(ctx: ToolContext, id: string): Promise<{ note: string | null; subcategory_ref: string | null } | null> {
  const g = await leerRegistro(ctx, id);
  const corriente = !!g && !g.balance_adjustment_type && !g.transfer_pair_id && !g.split_expense_id && !g.split_settlement_id && !g.split_group_zone_id;
  return corriente && (num(g.amount) ?? 0) < 0 ? g : null;
}

/** ¿Está unida a un gasto que se ve? Una devolución cuyo gasto aún no llegó por la nube no cuenta. */
async function sigueAUnGasto(p: PeticionDeEscritura, id: string): Promise<boolean | Fallida> {
  const r = await p.rpc("web_refund_contents", { p_ids: [id] });
  if (!r.ok) return r;
  return Array.isArray(r.value.follows) && r.value.follows.length > 0;
}

/**
 * Un registro que se quiere pasar a un grupo: lo que el gasto toma de él. `"no"`: no es un gasto tuyo que se pueda pasar
 * (`PersonalToGroupConversionLogic`; la base lo repite entero). `null`: no está.
 */
export async function registroParaGrupo(ctx: ToolContext, valor: unknown): Promise<RegistroParaGrupo | "entrada" | "no" | null> {
  const id = uuid(valor);
  if (!id) return "entrada";
  const tx = await leerRegistro(ctx, id);
  if (!tx) return null;
  const importe = num(tx.amount) ?? 0;
  if (importe >= 0 || !tx.date || !tx.currency_code || tx.balance_adjustment_type || tx.transfer_pair_id) return "no";
  // Ya enlazado a un gasto, puede ser este mismo envío otra vez: lo dice la base.
  const [sub] = tx.subcategory_ref ? await ctx.reader.one<SubFila>("subcategories", [["select", COLS_SUB], NOT_DELETED, ["sync_id", `eq.${tx.subcategory_ref}`]], 1) : [];
  return { id, importe: Math.round(-importe * 10_000) / 10_000, divisa: tx.currency_code.toUpperCase(), fecha: new Date(tx.date).toISOString(), categoria: sub?.name ?? null };
}

// ─── El dinero y la fecha ───────────────────────────────────────────────────────────────────────────────────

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

/** Como la app: hasta mañana en tu zona, y hacia atrás sin límite. */
export function fechaPermitida(fecha: string, c: Contexto): boolean {
  return fecha <= addDays(c.hoy, 1) && fecha >= PRIMER_DIA;
}

/**
 * El instante de un registro como lo guarda la app (`FechaDeRegistro`): sus períodos acaban a las 23:59:59 en punto y el
 * siguiente empieza a las 00:00, así que lo apuntado entre medias no caía en ninguno.
 */
export function instanteGuardable(ms: number, tz: string): string {
  const cierre = zonedDayStartUtc(addDays(dayInZone(new Date(ms), tz), 1), tz).getTime() - 1000;
  return new Date(Math.min(ms, cierre)).toISOString();
}

/** Ese día a los `segundos` del reloj de la persona. Un día puede tener 23 o 25 horas: se corrige con la hora que de verdad sale. */
export function aLaHora(fecha: string, segundos: number, tz: string): string {
  let t = zonedDayStartUtc(fecha as Day, tz).getTime() + segundos * 1000;
  const falta = segundos - segundosDe(t, tz);
  if (Math.abs(falta) <= 3 * 3600) t += falta * 1000;
  return instanteGuardable(t, tz);
}

function segundosDe(ms: number, tz: string): number {
  const [h = 0, m = 0, s = 0] = horaEn(new Date(ms).toISOString(), tz).split(":").map(Number);
  return h * 3600 + m * 60 + s;
}

/** El instante que se guarda: la hora de ahora, también en otro día, como «Ayer» en la app. */
export function instanteDe(fecha: string, c: Pick<Contexto, "hoy" | "tz">, nowMs: number): string {
  if (fecha === c.hoy) return instanteGuardable(nowMs, c.tz);
  return aLaHora(fecha, segundosDe(nowMs, c.tz), c.tz);
}

/** Un día del que no se sabe la hora, como la fila de un archivo: hoy, ahora; otro día, a mediodía de tu zona. */
export function instanteSinHora(fecha: string, c: Pick<Contexto, "hoy" | "tz">, nowMs: number): string {
  return fecha === c.hoy ? instanteGuardable(nowMs, c.tz) : aLaHora(fecha, 12 * 3600, c.tz);
}

export const claveDe = (instante: string) => utcDateKey(instante) ?? instante.slice(0, 10);

/** El grupo `money` entero, con la tasa del día UTC del instante o con `escrita`, la que puso la persona. */
export function grupoMoney(amount: number, divisa: string, preferida: string, instante: string, book: RateBook, escrita: number | null = null): Record<string, unknown> {
  if (escrita !== null && divisa !== preferida) {
    return {
      amount,
      amount_in_preferred_currency: Math.round(amount * escrita * 10_000) / 10_000,
      preferred_currency_code: preferida,
      exchange_rate: ochoDecimales(escrita),
      is_exchange_rate_provisional: false,
    };
  }
  const c = convertOn(amount, divisa, preferida, claveDe(instante), book);
  const enPreferida = c ? Math.round(c.value * 10_000) / 10_000 : amount;
  const tasa = Math.abs(amount) < 1e-9 ? 1 : Math.abs(enPreferida / amount);
  return {
    amount,
    amount_in_preferred_currency: enPreferida,
    preferred_currency_code: preferida,
    exchange_rate: ochoDecimales(tasa),
    is_exchange_rate_provisional: !c || c.quality !== "exact",
  };
}

export function convertir(importe: number, de: string, a: string, instante: string, book: RateBook): number {
  const c = convertOn(importe, de, a, claveDe(instante), book);
  return c ? Math.max(0.01, Math.round(c.value * 100) / 100) : importe;
}

/**
 * `GET /api/tasa?de=USD&dia=AAAA-MM-DD[&a=PEN]`: cuánto vale una unidad de `de`, con la tasa que usaría el guardado de un
 * registro de ese día. Sin `a`, en tu divisa principal. `tasa` es `null` si una divisa no es de las que la app conoce.
 */
export async function tasaDelDia(ctx: ToolContext, q: URLSearchParams, nowMs: number): Promise<{ de: string; a: string; dia: string; tasa: number | null }> {
  const codigo = (k: "de" | "a") => {
    const v = (q.get(k) ?? "").toUpperCase();
    if (v !== "" && !KNOWN_CURRENCIES.has(v)) throw new InvalidInputError(`${k} no es válido`);
    return v;
  };
  const [de, pedida] = [codigo("de"), codigo("a")];
  if (!de) throw new InvalidInputError("de no es válido");
  const c = await contexto(ctx, nowMs, []);
  const dia = q.get("dia") ?? "";
  if (!DAY_RE.test(dia) || Number.isNaN(Date.parse(dia)) || !fechaPermitida(dia, c)) throw new InvalidInputError("dia no es válido");
  const a = pedida || c.preferida;
  const instante = instanteDe(dia, c, nowMs);
  const r = convertOn(1, de, a, claveDe(instante), await loadRates(ctx, claveDe(instante)));
  return { de, a, dia, tasa: r && r.value > 0 ? r.value : null };
}

// ─── Las tres rutas ─────────────────────────────────────────────────────────────────────────────────────────

/** `extra`: lo que un gasto o un ingreso lleva de más cuando nace de otra pantalla (el pago que cubre, la meta de la que sale). */
export async function crear(p: PeticionDeEscritura, extra: Plano = {}): Promise<RespuestaDeEscritura> {
  const leido = leerDatos(p.cuerpo);
  if (!leido.ok) return leido;
  const d = leido.value;
  const ctx = p.lector;
  const cuentas = await leerCuentas(ctx, d.cuentaDestino ? [d.cuenta, d.cuentaDestino] : [d.cuenta]);
  const origen = cuentas.get(d.cuenta);
  if (!origen || origen.is_archived === true) return entrada("cuenta");
  const c = await contexto(ctx, p.nowMs, [...cuentas.values()].map((x) => x.currency_code));
  if (!fechaPermitida(d.fecha, c)) return entrada("fecha");
  const instante = instanteDe(d.fecha, c, p.nowMs);
  const creado = new Date(p.nowMs).toISOString();
  const divOrigen = (origen.currency_code ?? c.preferida).toUpperCase();
  // Una cuenta en una divisa que no conocemos no se convierte a ojo (sería 1:1): mejor no guardar.
  if (!KNOWN_CURRENCIES.has(divOrigen)) return entrada("divisa");

  if (d.tipo === "transferencia") {
    const destino = cuentas.get(d.cuentaDestino!);
    if (!destino || destino.is_archived === true) return entrada("cuenta_destino");
    const divDestino = (destino.currency_code ?? c.preferida).toUpperCase();
    if (!KNOWN_CURRENCIES.has(divDestino)) return entrada("divisa");
    if (d.divisa && d.divisa !== divOrigen) return entrada("divisa");
    const [book, subs] = await Promise.all([loadRates(ctx, claveDe(instante)), subcategoriasDeTransferencia(ctx)]);
    const llega = divOrigen === divDestino ? d.importe : (d.importeDestino ?? convertir(d.importe, divOrigen, divDestino, instante, book));
    const pata = (importe: number, divisa: string, cuenta: string, sub: SubFila | null, nota: string) =>
      empaquetar("tx_items", {
        date: instante,
        local_day: d.fecha,
        ...grupoMoney(importe, divisa, c.preferida, instante, book),
        currency_code: divisa,
        note: nota || null,
        category_ref: sub?.category_ref?.toLowerCase() ?? null,
        subcategory_ref: sub?.sync_id.toLowerCase() ?? null,
        account_ref: cuenta,
        ...(d.etiquetas ? { tag_refs: d.etiquetas } : {}),
        created_at: creado,
      });
    const salida = pata(-d.importe, divOrigen, d.cuenta, subs.salida, d.nota || d.notaSalida);
    const llegada = pata(llega, divDestino, d.cuentaDestino!, subs.entrada, d.nota || d.notaEntrada);
    if (!salida.ok) return entrada(salida.campo);
    if (!llegada.ok) return entrada(llegada.campo);
    // El id de la pareja, en mayúsculas como lo escribe la app (`UUID().uuidString`); la base lo guarda así también.
    const par = crypto.randomUUID().toUpperCase();
    const idSalida = crypto.randomUUID();
    const idEntrada = crypto.randomUUID();
    const r = await p.rpc("web_create_transfer", {
      p_pair_id: par,
      p_out_id: idSalida,
      p_out_fields: salida.campos,
      p_in_id: idEntrada,
      p_in_fields: llegada.campos,
      p_row_hlc: p.reloj.siguiente(),
    });
    if (!r.ok) return r;
    return { ok: true, status: 201, body: { id: idSalida, ids: [idSalida, idEntrada], transferencia: par } };
  }

  const divisa = d.divisa ?? divOrigen;
  const gasto = d.devolucionDe ?? null;
  // Lo que nace de un pago o de una meta no es la devolución de un gasto.
  if (gasto && (Object.keys(extra).length > 0 || !(await gastoConDevoluciones(ctx, gasto)))) return entrada("devolucion_de");
  // Lo de una meta (`meta_ref`) puede ir sin subcategoría, como en la app.
  if (!d.subcategoria && !extra.meta_ref && !gasto) return entrada("subcategoria");
  const sub = d.subcategoria && !gasto ? await leerSubcategoria(ctx, d.subcategoria) : null;
  if (d.subcategoria && !gasto && (!sub || sub.esIngreso !== (d.tipo === "ingreso"))) return entrada("subcategoria");
  const book = await loadRates(ctx, claveDe(instante));
  const amount = d.tipo === "gasto" ? -d.importe : d.importe;
  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: d.fecha,
    ...grupoMoney(amount, divisa, c.preferida, instante, book, d.tasa),
    ...(d.necesidad ? { need_override: d.necesidad } : {}),
    ...(d.parte ? grupoReparto(d.parte) : {}),
    currency_code: divisa,
    note: d.nota || null,
    ...(gasto ? {} : { category_ref: sub?.categoria ?? null, subcategory_ref: d.subcategoria ?? null }),
    account_ref: d.cuenta,
    ...(d.etiquetas ? { tag_refs: d.etiquetas } : {}),
    created_at: creado,
    ...extra,
  });
  if (!paquete.ok) return entrada(paquete.campo);
  const id = crypto.randomUUID();
  const r = gasto
    ? await p.rpc("web_link_refund", { p_sync_id: id, p_fields: paquete.campos, p_expense_id: gasto, p_row_hlc: p.reloj.siguiente() })
    : await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  // Con gasto, lo que la base no acepta o no encuentra es el gasto: se borró o cambió mientras se elegía.
  if (!r.ok) return gasto && (r.error === "not_allowed" || r.error === "not_found") ? entrada("devolucion_de") : r;
  return { ok: true, status: 201, body: { id } };
}

/** El grupo `tx_split` entero: de dónde salió tu parte. */
const grupoReparto = (parte: Parte | null): Plano => ({
  split_type: parte?.tipo ?? null,
  split_total_amount: parte?.total ?? null,
  split_my_value: parte?.valor ?? null,
  split_divisor: parte ? divisorDe(parte) : null,
});

/** La tasa exacta con que se guardó, si es a tu divisa de hoy. `null`: provisional o de otra divisa; se vuelve a convertir. */
export function tasaGuardada(tx: Pick<TxExistente, "exchange_rate" | "is_exchange_rate_provisional" | "preferred_currency_code" | "currency_code">, preferida: string): number | null {
  const t = num(tx.exchange_rate);
  const vale = t !== null && t > 0 && tx.is_exchange_rate_provisional === false && (tx.preferred_currency_code ?? "").toUpperCase() === preferida;
  return vale && (tx.currency_code ?? "").toUpperCase() !== preferida ? t : null;
}

function mismoImporte(a: number | string | null, b: number): boolean {
  const n = num(a);
  return n !== null && Math.abs(n - b) < 0.005;
}

const diaDe = (tx: { date: string | null; local_day: string | null }, tz: string) => tx.local_day?.slice(0, 10) ?? (tx.date ? dayInZone(new Date(tx.date), tz) : null);

/** Lo que cambia en una pata: su fecha, su cuenta y, si algo de eso toca el dinero, el grupo `money` entero. */
async function planoDePata(
  ctx: ToolContext,
  f: FilaEditable,
  n: { importe: number; cuenta: string; divisa: string; fecha: string; instante: string },
  c: Contexto,
): Promise<Plano> {
  const cambiaFecha = n.fecha !== diaDe(f, c.tz);
  const divisaAntes = (f.currency_code ?? "").toUpperCase();
  const plano: Plano = {};
  if (cambiaFecha) Object.assign(plano, { date: n.instante, local_day: n.fecha });
  if (n.cuenta !== (f.account_ref ?? "").toLowerCase()) plano.account_ref = n.cuenta;
  if (cambiaFecha || n.divisa !== divisaAntes || !mismoImporte(f.amount, n.importe)) {
    const guardada = n.divisa === divisaAntes && !cambiaFecha ? tasaGuardada(f, c.preferida) : null;
    Object.assign(plano, grupoMoney(n.importe, n.divisa, c.preferida, n.instante, await loadRates(ctx, claveDe(n.instante)), guardada));
    if (n.divisa !== divisaAntes) plano.currency_code = n.divisa;
  }
  return plano;
}

/**
 * Las dos patas de una transferencia a la vez (`saveTransfer` de la app). La nota y las etiquetas, si cambian, son las mismas en
 * las dos; sin nota, cada una dice adónde va o de dónde viene.
 */
async function editarPareja(p: PeticionDeEscritura, id: string, d: DatosMovimiento): Promise<RespuestaDeEscritura> {
  const leidas = await leerFilas(p, [id]);
  if (!leidas.ok) return leidas;
  const esta = leidas.filas.find((f) => f.id === id);
  if (!esta) return { ok: false, error: "not_found" };
  if (esta.type !== "transfer") return entrada("tipo");
  const otra = parejaDe(esta, leidas.filas);
  const sale = [esta, otra].find((f) => (num(f?.amount) ?? 0) < 0);
  const entra = sale === esta ? otra : esta;
  if (!otra || !sale || !entra || (num(entra.amount) ?? 0) <= 0) return { ok: false, error: "not_allowed" };

  const ctx = p.lector;
  const cuentas = await leerCuentas(ctx, [d.cuenta, d.cuentaDestino!]);
  const c = await contexto(ctx, p.nowMs, [...cuentas.values()].map((x) => x.currency_code));
  // Una cuenta archivada se conserva si ya era la de esa pata.
  const divisaDe = (cuenta: string, f: FilaEditable): string | null => {
    const fila = cuentas.get(cuenta);
    const suya = cuenta === (f.account_ref ?? "").toLowerCase();
    if (!fila || (!suya && fila.is_archived === true)) return null;
    return ((suya ? f.currency_code : null) ?? fila.currency_code ?? c.preferida).toUpperCase();
  };
  const divSale = divisaDe(d.cuenta, sale);
  if (!divSale) return entrada("cuenta");
  const divEntra = divisaDe(d.cuentaDestino!, entra);
  if (!divEntra) return entrada("cuenta_destino");
  if (!KNOWN_CURRENCIES.has(divSale) || !KNOWN_CURRENCIES.has(divEntra) || (d.divisa && d.divisa !== divSale)) return entrada("divisa");
  const cambiaFecha = d.fecha !== diaDe(esta, c.tz);
  if (cambiaFecha && !fechaPermitida(d.fecha, c)) return entrada("fecha");
  const instante = cambiaFecha || !esta.date ? instanteDe(d.fecha, c, p.nowMs) : esta.date;
  const llega =
    divSale === divEntra ? d.importe : (d.importeDestino ?? convertir(d.importe, divSale, divEntra, instante, await loadRates(ctx, claveDe(instante))));

  const cambios: { id: string; seq: number; plano: Plano }[] = [];
  for (const [f, importe, cuenta, divisa, porDefecto] of [
    [sale, -d.importe, d.cuenta, divSale, d.notaSalida],
    [entra, llega, d.cuentaDestino!, divEntra, d.notaEntrada],
  ] as const) {
    const plano = await planoDePata(ctx, f, { importe, cuenta, divisa, fecha: d.fecha, instante }, c);
    if (d.nota !== undefined && (d.nota || porDefecto) !== (f.note ?? "")) plano.note = d.nota || porDefecto || null;
    if (d.etiquetas !== undefined && !mismas(d.etiquetas, f.tag_refs)) plano.tag_refs = d.etiquetas;
    if (Object.keys(plano).length > 0) cambios.push({ id: f.id, seq: f.seq, plano });
  }
  if (cambios.length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const r = await guardarFilas(p, cambios);
  return r.ok ? { ok: true, status: 200, body: { id } } : r;
}

/** ¿Las mismas etiquetas, en cualquier orden? */
export const mismas = (a: readonly string[], b: readonly string[] | null) => {
  const s = new Set((b ?? []).map((x) => x.toLowerCase()));
  return s.size === new Set(a).size && a.every((x) => s.has(x));
};

/** Clasificar un gasto de grupo: solo lo que `BridgedEditPolicy` deja. El cuerpo trae lo que cambia. */
async function clasificar(p: PeticionDeEscritura, id: string, b: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  if (["importe", "fecha", "nota", "divisa", "necesidad", "parte"].some((k) => b[k] !== undefined)) return { ok: false, error: "not_allowed" };
  const etiquetas = etiquetasDe(b.etiquetas);
  if (etiquetas === null) return entrada("etiquetas");
  const sub = b.subcategoria === undefined ? undefined : uuid(b.subcategoria);
  if (sub === null) return entrada("subcategoria");
  const cuenta = b.cuenta === undefined ? undefined : uuid(b.cuenta);
  if (cuenta === null) return entrada("cuenta");

  const leidas = await leerFilas(p, [id]);
  if (!leidas.ok) return leidas;
  const f = leidas.filas.find((x) => x.id === id);
  if (!f) return { ok: false, error: "not_found" };
  if (f.class !== "paid" && f.class !== "share") return { ok: false, error: "not_allowed" };
  const plano: Plano = {};
  if (cuenta !== undefined && cuenta !== (f.account_ref ?? "").toLowerCase()) {
    if (f.class !== "paid") return { ok: false, error: "not_allowed" };
    const nueva = (await leerCuentas(p.lector, [cuenta])).get(cuenta);
    // El puente exige la moneda del gasto (`currencyFilter` del editor de la app).
    if (!nueva || nueva.is_archived === true || (nueva.currency_code ?? "").toUpperCase() !== (f.currency_code ?? "").toUpperCase()) return entrada("cuenta");
    plano.account_ref = cuenta;
  }
  if (sub !== undefined && sub !== (f.subcategory_ref ?? "").toLowerCase()) {
    if (f.recipe) return { ok: false, error: "not_allowed" };
    const s = await leerSubcategoria(p.lector, sub);
    if (!s || s.esIngreso !== (num(f.amount) ?? 0) > 0) return entrada("subcategoria");
    Object.assign(plano, { subcategory_ref: sub, category_ref: s.categoria });
  }
  if (etiquetas !== undefined && !mismas(etiquetas, f.tag_refs)) plano.tag_refs = etiquetas;
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const r = await guardarFilas(p, [{ id, seq: f.seq, plano }]);
  return r.ok ? { ok: true, status: 200, body: { id } } : r;
}

/**
 * Un ajuste de saldo: la nota, la fecha y el monto, con su signo. El monto del saldo inicial de una tarjeta y el de una parte
 * en cuotas llevan apuntes que se rehacen con él (`SaldoInicialEnCuotasService`): se cambian desde la cuenta.
 */
async function editarAjuste(p: PeticionDeEscritura, id: string, b: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const importe = b.importe === undefined ? undefined : importeDe(b.importe);
  if (importe === null) return entrada("importe");
  const nota = b.nota === undefined ? undefined : texto(b.nota, "nota");
  if (nota !== undefined && typeof nota !== "string") return nota;
  if (!diaValido(b.fecha)) return entrada("fecha");
  const fecha = b.fecha;
  const ctx = p.lector;
  const tx = await leerRegistro(ctx, id);
  if (!tx) return { ok: false, error: "not_found" };
  if (!esAjuste(tx)) return entrada("tipo");
  const c = await contexto(ctx, p.nowMs, [tx.currency_code]);
  const plano: Plano = {};
  const cambiaFecha = fecha !== diaDe(tx, c.tz);
  if (cambiaFecha && !fechaPermitida(fecha, c)) return entrada("fecha");
  const instante = cambiaFecha || !tx.date ? instanteDe(fecha, c, p.nowMs) : tx.date;
  if (cambiaFecha) Object.assign(plano, { date: instante, local_day: fecha });
  if (nota !== undefined && nota !== limpiar(tx.note ?? "")) plano.note = nota || null;
  const antes = num(tx.amount) ?? 0;
  const amount = importe === undefined ? antes : (antes < 0 ? -1 : 1) * importe;
  const cambiaMonto = !mismoImporte(antes, amount);
  if (cambiaMonto && (await montoDesdeSuCuenta(ctx, tx))) return { ok: false, error: "not_allowed" };
  if (cambiaMonto || cambiaFecha) {
    const divisa = (tx.currency_code ?? c.preferida).toUpperCase();
    if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
    Object.assign(plano, grupoMoney(amount, divisa, c.preferida, instante, await loadRates(ctx, claveDe(instante)), cambiaFecha ? null : tasaGuardada(tx, c.preferida)));
  }
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const paquete = empaquetar("tx_items", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? { ok: true, status: 200, body: { id } } : r;
}

/** Un ajuste o un saldo inicial que se edita aquí: ni una transferencia ni nada de un grupo. */
const esAjuste = (tx: Pick<TxExistente, "balance_adjustment_type" | "split_expense_id" | "split_settlement_id" | "split_group_zone_id">) =>
  (tx.balance_adjustment_type === "adjustment" || tx.balance_adjustment_type === "initial_balance") && !tx.split_expense_id && !tx.split_settlement_id && !tx.split_group_zone_id;

async function editar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as Record<string, unknown>;
  const id = uuid(cuerpo.id);
  if (!id) return entrada("id");
  if (cuerpo.tipo === "grupo") return clasificar(p, id, cuerpo);
  if (cuerpo.tipo === "ajuste") return editarAjuste(p, id, cuerpo);
  const leido = leerDatos(p.cuerpo, true);
  if (!leido.ok) return leido;
  let d = leido.value;
  const ctx = p.lector;
  if (d.cuentaDestino) {
    const r = await editarPareja(p, id, d);
    if (r.ok || r.error !== "disabled") return r;
    // La nube aún no tiene web9_09: lo que se podía antes, la nota de esta pata y la fecha de las dos.
    if (d.etiquetas !== undefined) return r;
    const pata = await leerRegistro(ctx, id);
    const esEntrada = (num(pata?.amount) ?? 0) > 0;
    const otra = esEntrada ? d.cuenta : d.cuentaDestino;
    const [par] = pata?.transfer_pair_id
      ? await ctx.reader.one<{ account_ref: string | null }>("tx_items", [["select", "account_ref"], NOT_DELETED, ["transfer_pair_id", `eq.${pata.transfer_pair_id}`], ["sync_id", `not.eq.${id}`]], 1)
      : [];
    if (!pata || (par?.account_ref ?? "").toLowerCase() !== otra) return r;
    d = { ...d, cuenta: esEntrada ? d.cuentaDestino : d.cuenta, importe: esEntrada ? (d.importeDestino ?? d.importe) : d.importe, nota: d.nota === "" ? (esEntrada ? d.notaEntrada : d.notaSalida) : d.nota };
  }
  const tx = await leerRegistro(ctx, id);
  if (!tx) return { ok: false, error: "not_found" };
  if (tx.split_expense_id || tx.split_settlement_id || tx.split_group_zone_id) return { ok: false, error: "not_allowed" };
  const esTransferencia = !!tx.transfer_pair_id || tx.balance_adjustment_type === "transfer";
  if (!esTransferencia && tx.balance_adjustment_type) return { ok: false, error: "not_allowed" };
  if (esTransferencia !== (d.tipo === "transferencia")) return entrada("tipo");

  const cuentas = await leerCuentas(ctx, [d.cuenta]);
  const c = await contexto(ctx, p.nowMs, [...cuentas.values()].map((x) => x.currency_code));
  const diaAntes = diaDe(tx, c.tz);
  const cambiaFecha = d.fecha !== diaAntes;
  if (cambiaFecha && !fechaPermitida(d.fecha, c)) return entrada("fecha");
  const instante = cambiaFecha || !tx.date ? instanteDe(d.fecha, c, p.nowMs) : tx.date;
  const plano: Record<string, unknown> = {};
  if (cambiaFecha) Object.assign(plano, { date: instante, local_day: d.fecha });
  const notaAntes = tx.note ?? "";
  if (d.nota !== undefined && d.nota !== notaAntes && d.nota !== limpiar(notaAntes)) plano.note = d.nota || null;

  if (esTransferencia) {
    // Importe y cuenta no se tocan en una pata: la base lo rechaza y la página no deja cambiarlos.
    const amount = num(tx.amount);
    if ((tx.account_ref ?? "").toLowerCase() !== d.cuenta || amount === null || !mismoImporte(Math.abs(amount), d.importe)) {
      return { ok: false, error: "not_allowed" };
    }
    if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
    // La otra pata sigue a la fecha; la nota es de cada una.
    let otra: { sync_id: string; currency_code: string | null } | undefined;
    if (cambiaFecha) {
      if (!tx.transfer_pair_id) return { ok: false, error: "not_allowed" };
      [otra] = await ctx.reader.one<{ sync_id: string; currency_code: string | null }>(
        "tx_items",
        [["select", "sync_id,currency_code"], NOT_DELETED, ["transfer_pair_id", `eq.${tx.transfer_pair_id}`], ["sync_id", `not.eq.${id}`]],
        1,
      );
      if (!otra) return { ok: false, error: "not_found" };
      // Mover de día una pata en otra divisa cambiaría su conversión, y la base no deja reescribir el grupo
      // `money` de una pata: esas se borran y se crean de nuevo. En tu divisa la conversión no depende del día.
      const enTuDivisa = (x: string | null) => (x ?? c.preferida).toUpperCase() === c.preferida;
      if (!enTuDivisa(tx.currency_code) || !enTuDivisa(otra.currency_code)) return { ok: false, error: "not_allowed" };
    }
    const paquete = empaquetar("tx_items", plano);
    if (!paquete.ok) return entrada(paquete.campo);
    const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
    if (!r.ok) return r;
    if (otra) {
      const fecha = empaquetar("tx_items", { date: instante, local_day: d.fecha });
      if (!fecha.ok) return entrada(fecha.campo);
      const r2 = await p.rpc("web_upsert_tx_item", { p_sync_id: otra.sync_id, p_fields: fecha.campos, p_row_hlc: p.reloj.siguiente() });
      if (!r2.ok) {
        // La otra pata no se movió: esta vuelve a su día, para que la pareja no quede partida. No es atómico (lo
        // será con una función SQL que mueva las dos), pero así hacen falta dos fallos seguidos para partirla.
        const vuelta = empaquetar("tx_items", { date: tx.date, local_day: diaAntes });
        if (vuelta.ok) await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: vuelta.campos, p_row_hlc: p.reloj.siguiente() });
        return r2;
      }
    }
    return { ok: true, status: 200, body: { id } };
  }

  const cuenta = cuentas.get(d.cuenta);
  const cambiaCuenta = d.cuenta !== (tx.account_ref ?? "").toLowerCase();
  // La cuenta archivada se conserva si ya era la del registro; a otra archivada no se mueve.
  if (!cuenta || (cambiaCuenta && cuenta.is_archived === true)) return entrada("cuenta");
  const divisaAntes = (tx.currency_code ?? "").toUpperCase();
  const divisa = d.divisa ?? (divisaAntes || (cuenta.currency_code ?? c.preferida).toUpperCase());
  // Una devolución que sigue en su lado conserva su signo: la página manda el importe siempre en positivo. Si se queda sin
  // categoría deja de serlo (ahí manda el signo, y un gasto en positivo contaría como ingreso).
  const pierdeCategoria = d.subcategoria === null && !!tx.subcategory_ref;
  const gasto = d.devolucionDe ?? null;
  if (gasto && (gasto === id || !(await gastoConDevoluciones(ctx, gasto)))) return entrada("devolucion_de");
  // Con gasto elegido entra dinero, tuviera la categoría que tuviera.
  // «Gasto» y sin su gasto: la devolución pasa a dinero que salió, como en el iPhone.
  const pasaAGasto = d.devolucionDe === null && d.tipo === "gasto" && !!tx.refund_bag_id;
  const devolucion = !gasto && !pasaAGasto && !pierdeCategoria && (await esDevolucion(ctx, tx, d.tipo));
  const signo = (d.tipo === "gasto" ? -1 : 1) * (devolucion ? -1 : 1);
  const amount = signo * d.importe;
  const guardada = tasaGuardada(tx, c.preferida);
  const cambiaTasa = d.tasa !== null && divisa !== c.preferida && (guardada === null || ochoDecimales(d.tasa) !== guardada);
  if (!mismoImporte(tx.amount, amount) || divisa !== divisaAntes || cambiaFecha || cambiaTasa) {
    // Otro importe, otra divisa, otro día u otra tasa: el grupo `money` entero. Con el mismo día y la misma divisa se queda la
    // tasa que tenía, que es la que enseña la hoja (la de tu banco si la escribiste); si no, la del día nuevo.
    if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
    const escrita = d.tasa ?? (divisa === divisaAntes && !cambiaFecha ? guardada : null);
    Object.assign(plano, grupoMoney(amount, divisa, c.preferida, instante, await loadRates(ctx, claveDe(instante)), escrita));
    if (divisa !== divisaAntes) plano.currency_code = divisa;
  }
  if (cambiaCuenta) plano.account_ref = d.cuenta;
  const subAntes = tx.subcategory_ref?.toLowerCase() ?? null;
  // Con gasto, la categoría es la suya y la pone la base.
  const cambiaSub = !gasto && d.subcategoria !== undefined && d.subcategoria !== subAntes;
  const cambiaSigno = !gasto && Math.sign(num(tx.amount) ?? 0) !== Math.sign(amount);
  // Sale de su gasto al quitárselo o al elegirle otra categoría: la suya era la del gasto. Una cuyo gasto aún no llegó conserva su unión:
  // nadie pudo quitarle lo que no se ve. Si pasa a gasto, la saca la base.
  let sale = false;
  if (!gasto && tx.refund_bag_id && (num(tx.amount) ?? 0) > 0 && (d.devolucionDe === null || cambiaSub)) {
    const sigue = await sigueAUnGasto(p, id);
    // Sin web9_35, cambiar la categoría es lo de siempre; quitarla de su gasto aún no se puede.
    if (typeof sigue !== "boolean" && (sigue.error !== "disabled" || d.devolucionDe === null)) return sigue;
    sale = sigue === true && amount > 0;
  }
  if (cambiaSub && d.subcategoria) {
    const s = await leerSubcategoria(ctx, d.subcategoria);
    if (!s || s.esIngreso !== (d.tipo === "ingreso")) return entrada("subcategoria");
    Object.assign(plano, { subcategory_ref: d.subcategoria, category_ref: s.categoria });
  } else if (cambiaSub) Object.assign(plano, { subcategory_ref: null, category_ref: null });
  else if (cambiaSigno && subAntes) {
    // Pasa de gasto a ingreso (o al revés) con la misma categoría: la categoría tiene que ser del lado nuevo.
    const s = await leerSubcategoria(ctx, subAntes);
    if (s && s.esIngreso !== (d.tipo === "ingreso")) return entrada("subcategoria");
  }
  if (d.etiquetas !== undefined) plano.tag_refs = d.etiquetas;
  // Otra categoría trae su necesidad, como en la app: la que se puso a mano era para la de antes.
  const necesidad = d.necesidad !== undefined ? d.necesidad : (cambiaSub || d.tipo === "ingreso") ? null : undefined;
  if (necesidad !== undefined && necesidad !== (tx.need_override ?? null)) plano.need_override = necesidad;
  if (d.parte !== undefined) Object.assign(plano, grupoReparto(d.parte));
  const vacio = Object.keys(plano).length === 0;
  if (vacio && !gasto && !sale) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  // Solo la unión: sin campos propios que mandar.
  const paquete = vacio ? ({ ok: true, campos: null } as const) : empaquetar("tx_items", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const args = { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() };
  // Sin otra categoría elegida, la base la deja en «Reembolsos».
  const r = gasto
    ? await p.rpc("web_link_refund", { ...args, p_expense_id: gasto })
    : await p.rpc(sale ? "web_unlink_refund" : "web_upsert_tx_item", args);
  if (!r.ok) {
    // ¿Falta el gasto elegido o el propio registro?
    const esElGasto = gasto && (r.error === "not_allowed" || (r.error === "not_found" && (await leerRegistro(ctx, id)) !== null));
    return esElGasto ? entrada("devolucion_de") : r;
  }
  return { ok: true, status: 200, body: { id, ...(r.value.noop === true ? { sin_cambios: true } : {}) } };
}

/** Qué pasa con las devoluciones de un gasto que se elimina: `"eliminar"` también, o `"soltar"`, que las deja en «Reembolsos». */
export const conSusDevoluciones = (v: unknown): boolean | null => (v === "eliminar" ? true : v === "soltar" ? false : null);

/**
 * Antes de eliminar o de cambiar la categoría de unos registros: cuántas devoluciones se quedarían sin su gasto (`quedan`), cuáles siguen a
 * uno que no está elegido (`siguen`) y cómo se llama la subcategoría donde caerían (`reembolsos`, `null` si no está). Solo lee.
 * `sueltas` son las de `quedan`: la página las esconde con su gasto mientras espera el borrado de todos (YAL-931).
 */
async function verDevoluciones(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const v = (p.cuerpo as { ids?: unknown } | null)?.ids;
  const ids = Array.isArray(v) && v.length > 0 && v.length <= VARIOS_MAX ? v.map(uuid) : [null];
  if (ids.includes(null)) return entrada("ids");
  const r = await p.rpc("web_refund_contents", { p_ids: [...new Set(ids)] });
  if (!r.ok) return r;
  const quedan = Number(r.value.loose ?? 0);
  const sueltas = quedan > 0 ? await devolucionesDe(p.lector, ids as string[], await loadLookup(p.lector)) : [];
  return { ok: true, status: 200, body: { quedan, sueltas, siguen: r.value.follows ?? [], reembolsos: r.value.home ?? null } };
}

async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { id?: unknown; devoluciones?: unknown };
  const id = uuid(cuerpo.id);
  if (!id) return entrada("id");
  if (cuerpo.devoluciones !== undefined) {
    const conSuyas = conSusDevoluciones(cuerpo.devoluciones);
    if (conSuyas === null) return entrada("devoluciones");
    const r = await p.rpc("web_delete_with_refunds", { p_ids: [id], p_refunds: conSuyas, p_row_hlc: p.reloj.siguiente() });
    if (!r.ok) return r;
    const borrados = Number(r.value.deleted ?? 0);
    if (borrados === 0) return { ok: false, error: Number(r.value.group ?? 0) > 0 ? "not_allowed" : "not_found" };
    return { ok: true, status: 200, body: { id, borrados } };
  }
  // Sin decirlo, las devoluciones de un gasto pasan a «Reembolsos» (web9_35), como en el iPhone cuando no se pregunta.
  // Una transferencia se va entera: la base borra también la otra pata. Un gasto de grupo, no (403).
  const r = await p.rpc("web_delete_tx_item", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, borrados: typeof r.value.deleted === "number" ? r.value.deleted : 1 } };
}

export const CREAR_MOVIMIENTO: RutaDeEscritura = { escribir: (p) => crear(p) };
export const EDITAR_MOVIMIENTO: RutaDeEscritura = { escribir: editar };
export const BORRAR_MOVIMIENTO: RutaDeEscritura = { escribir: borrar };
/** Mil identificadores ocupan unos 40 KB. */
export const VER_DEVOLUCIONES: RutaDeEscritura = { escribir: verDevoluciones, maxBytes: 64 * 1024 };
