/**
 * Escritura directa, parte 4: crear, editar, archivar y ordenar cuentas, categorías, subcategorías y etiquetas desde la
 * web, directo en la nube (`web_upsert_account`, `web_archive_account`, `web_upsert_category`, `web_upsert_subcategory`
 * y `web_upsert_tag` de web6_01). El iPhone lo baja en su siguiente `/sync/pull`; Apuntar y Registros lo ven en cuanto
 * vuelven a pedir sus listas.
 *
 * Lo que se escribe sigue al modelo de la app:
 * - cuenta: nombre (120), tipo con los valores que guarda la app (`AccountType`: «General», «Efectivo»…), divisa ISO que
 *   Yala conoce, color «#RRGGBB», ícono SF Symbol y «no contar en estadísticas». Aquí la divisa solo se elige al crear:
 *   cambiarla después convierte su historial (`escrituraCuentas.ts`). Si es una tarjeta de crédito, sus días de corte y de pago (1…28,
 *   `CreditCardStatementLogic`), el aviso del pago con sus días de antelación (0, 1, 3 o 5) y el límite (positivo o sin
 *   límite, `LimiteTarjetaLogica`). El límite y los días solo los lleva la principal, nunca una línea en otra divisa.
 * - categoría: nombre (80), color, ícono, gasto o ingreso (solo al crear: sus registros cambiarían de lado), oculta y su
 *   lugar (`sort_order`). Una nueva va al final.
 * - subcategoría: nombre (80), su categoría (solo al crear), necesidad (`SubcategoryNeed`), ícono, oculta y su lugar
 *   entre sus hermanas.
 * - etiqueta: nombre (60), color, ícono y activa. Las etiquetas no tienen orden en la nube (el manifest no trae columna):
 *   la app las lista por nombre.
 *
 * El saldo inicial, solo al crear (YAL-596): en la app es un registro de ajuste (`balanceAdjustmentType =
 * "initial_balance"`) que web6_01 no deja escribir; lo escribe `web_set_initial_balance` (web8_01) justo después de crear
 * la cuenta, como el alta de la web: el día 1 del mes en curso a medianoche de tu zona, en «Ajustes de saldo» si la tienes
 * y con la nota de la app. Si no se guarda (web8_01 sin aplicar, la nube caída), la cuenta queda creada y la respuesta lo
 * dice (`saldo: "no_guardado"`). Corregir el saldo después, eliminar la cuenta y cambiar su moneda: `escrituraCuentas.ts`.
 *
 * Un nombre repetido (sin distinguir mayúsculas, entre las del mismo lado o la misma categoría) se rechaza con
 * `campo: nombre_repetido`: en los selectores de Apuntar dos iguales no se distinguen.
 *
 * Aquí vive también la lectura de lo editable de una cuenta (`/api/cuentas/editable`): el formulario necesita los días y el
 * límite de la tarjeta tal cual, que el detalle no trae así.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, InvalidInputError, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { num } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import type { CuentaEditable } from "../client/app/api";
import { empaquetar, type WebRpc } from "./escrituraPersonal";
import { claveDe, contexto, grupoMoney } from "./escrituraMovimientos";
import { NOMBRES_SEMILLA } from "./semillaCategorias";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const COLOR_RE = /^#[0-9a-f]{6}$/i;
const ICONO_RE = /^[a-z0-9]+(\.[a-z0-9]+)*$/;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));

/** Los tipos de cuenta, con el valor que guarda la app (`AccountType.rawValue`). */
export const TIPOS_DE_CUENTA = ["General", "Efectivo", "Cuenta corriente", "Cuenta de ahorros", "Tarjeta de crédito"] as const;
export const TARJETA = "Tarjeta de crédito";
/** `SubcategoryNeed.rawValue`. */
export const NECESIDADES = ["esencial", "prioritaria", "opcional", "sin_clasificacion"] as const;
/** `CreditCardStatementLogic.reminderLeadOptions`. */
export const DIAS_DE_AVISO = [0, 1, 3, 5] as const;
export const NOMBRE_MAX = { cuenta: 120, categoria: 80, subcategoria: 80, etiqueta: 60 } as const;
const LIMITE_MAX = 1_000_000_000;
/** El del alta de la web (`onboarding.ts`). */
const SALDO_MAX = 1_000_000_000_000;
const ORDEN_MAX = 500;

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
type Leido<T> = { ok: true; v: T } | Fallo;

function uuid(v: unknown): string | null {
  return typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null;
}

const objeto = (v: unknown): Record<string, unknown> | null => (v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : null);

/** Sin caracteres de control ni de dirección, sin espacios repetidos. `null` si queda vacío o pasa del tope. */
export function nombreLimpio(v: unknown, max: number): string | null {
  if (typeof v !== "string") return null;
  const s = v.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim();
  return s.length > 0 && [...s].length <= max ? s : null;
}

const clave = (s: string | null | undefined) => (s ?? "").trim().toLocaleLowerCase("es");

/** Un campo opcional: ausente → `undefined`; presente y válido → su valor; presente e inválido → fallo. */
function opcional<T>(o: Record<string, unknown>, k: string, leer: (v: unknown) => T | null): Leido<T | undefined> {
  if (!(k in o) || o[k] === undefined) return { ok: true, v: undefined };
  const v = leer(o[k]);
  return v === null ? entrada(k) : { ok: true, v };
}

const leerColor = (v: unknown) => (typeof v === "string" && COLOR_RE.test(v) ? v.toUpperCase() : null);
const leerIcono = (v: unknown) => (typeof v === "string" && v.length <= 60 && ICONO_RE.test(v) ? v : null);
const leerBool = (v: unknown) => (typeof v === "boolean" ? v : null);

/** El id de una fila que existe (editar) o `null` (crear). Un id que no es uuid es un fallo. */
function leerId(o: Record<string, unknown>): Leido<string | null> {
  if (o.id === undefined || o.id === null) return { ok: true, v: null };
  const id = uuid(o.id);
  return id ? { ok: true, v: id } : entrada("id");
}

/** El nuevo orden: ids distintos, todos válidos, como mucho 500. */
function leerOrden(v: unknown): string[] | null {
  if (!Array.isArray(v) || v.length === 0 || v.length > ORDEN_MAX) return null;
  const ids = v.map(uuid);
  if (ids.some((x) => x === null)) return null;
  return new Set(ids).size === ids.length ? (ids as string[]) : null;
}

async function escribir(p: PeticionDeEscritura, fn: WebRpc, entidad: string, id: string, plano: Record<string, unknown>): Promise<RespuestaDeEscritura | null> {
  const paquete = empaquetar(entidad, plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc(fn, { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

/** Solo lo que cambia respecto a la fila (`fila` null: todo, es nueva). */
function soloCambios(fila: Record<string, unknown> | null, deseado: Record<string, unknown>): Record<string, unknown> {
  if (!fila) return deseado;
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(deseado)) {
    const antes = fila[k];
    const numerico = typeof v === "number" || typeof antes === "number";
    const igual = numerico ? num(antes as string | number | null) === num(v as string | number | null) : (antes ?? null) === (v ?? null);
    if (!igual) out[k] = v;
  }
  return out;
}

/** Escribe lo que cambia y contesta como las demás rutas: 201 al crear, 200 al editar, `sin_cambios` si no había nada. */
async function guardar(p: PeticionDeEscritura, fn: WebRpc, entidad: string, id: string, fila: object | null, deseado: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const plano = soloCambios(fila as Record<string, unknown> | null, deseado);
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const fallo = await escribir(p, fn, entidad, id, plano);
  if (fallo) return fallo;
  return { ok: true, status: fila ? 200 : 201, body: { id, creada: !fila } };
}

// ─── Cuentas ───────────────────────────────────────────────────────────────────────────────────────────────────

interface FilaCuenta {
  sync_id: string;
  name: string | null;
  type: string | null;
  currency_code: string | null;
  color_hex: string | null;
  icon_name: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
  exclude_from_statistics: boolean | null;
  parent_account_id: string | null;
  credit_card_statement_day?: number | null;
  credit_card_payment_day?: number | null;
  credit_card_payment_reminder?: boolean | null;
  credit_card_reminder_days_before?: number | null;
  credit_limit?: number | string | null;
}

const COLS_CUENTA = "sync_id,name,type,currency_code,color_hex,icon_name,is_archived,is_system_account,exclude_from_statistics,parent_account_id";
const COLS_TARJETA = "credit_card_statement_day,credit_card_payment_day,credit_card_payment_reminder,credit_card_reminder_days_before,credit_limit";

async function leerCuentas(ctx: ToolContext): Promise<FilaCuenta[]> {
  return (await ctx.reader.all<FilaCuenta>("accounts", [["select", COLS_CUENTA], NOT_DELETED])).rows;
}

/** La cuenta con sus campos de tarjeta, si la nube deja leerlos (llegaron en migraciones distintas). */
async function leerCuenta(ctx: ToolContext, id: string): Promise<FilaCuenta | null> {
  const [f] = await ctx.reader.one<FilaCuenta>("accounts", [["select", COLS_CUENTA], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  if (!f) return null;
  const tarjeta = await ctx.reader
    .one<Partial<FilaCuenta>>("accounts", [["select", COLS_TARJETA], NOT_DELETED, ["sync_id", `eq.${id}`]], 1)
    .then((r) => r[0] ?? {}, () => ({}));
  return { ...f, ...tarjeta };
}


export async function cuentaEditable(ctx: ToolContext, q: URLSearchParams): Promise<{ cuenta: CuentaEditable | null }> {
  const id = uuid(q.get("id"));
  if (!id) throw new InvalidInputError("id no es válido");
  const f = await leerCuenta(ctx, id);
  if (!f) return { cuenta: null };
  const limite = num(f.credit_limit);
  return {
    cuenta: {
      id: f.sync_id.toLowerCase(),
      nombre: f.name ?? "",
      tipo: f.type ?? "General",
      divisa: (f.currency_code ?? "").toUpperCase(),
      color: f.color_hex ?? null,
      icono: f.icon_name ?? null,
      excluida: f.exclude_from_statistics === true,
      archivada: f.is_archived === true,
      es_linea: !!f.parent_account_id,
      de_sistema: f.is_system_account === true,
      tarjeta: {
        corte: f.credit_card_statement_day ?? null,
        pago: f.credit_card_payment_day ?? null,
        aviso: f.credit_card_payment_reminder === true,
        dias_antes: f.credit_card_reminder_days_before ?? 0,
        limite: limite !== null && limite > 0 ? limite : null,
      },
    },
  };
}

const diaDeTarjeta = (v: unknown) => (typeof v === "number" && Number.isInteger(v) && v >= 1 && v <= 28 ? v : null);

/** Los campos de tarjeta del cuerpo. `corte: null` = sin día de corte; `limite: null` = sin límite. */
function leerTarjeta(v: unknown): Leido<Record<string, unknown>> {
  const t = objeto(v);
  if (!t) return entrada("tarjeta");
  const out: Record<string, unknown> = {};
  if ("corte" in t) {
    if (t.corte !== null && diaDeTarjeta(t.corte) === null) return entrada("corte");
    out.credit_card_statement_day = t.corte;
  }
  if ("pago" in t) {
    if (diaDeTarjeta(t.pago) === null) return entrada("pago");
    out.credit_card_payment_day = t.pago;
  }
  if ("aviso" in t) {
    if (typeof t.aviso !== "boolean") return entrada("aviso");
    out.credit_card_payment_reminder = t.aviso;
  }
  if ("dias_antes" in t) {
    if (!(DIAS_DE_AVISO as readonly unknown[]).includes(t.dias_antes)) return entrada("dias_antes");
    out.credit_card_reminder_days_before = t.dias_antes;
  }
  if ("limite" in t) {
    const l = t.limite;
    if (l !== null && !(typeof l === "number" && Number.isFinite(l) && l > 0 && l <= LIMITE_MAX)) return entrada("limite");
    out.credit_limit = l === null ? null : Math.round(l * 100) / 100;
  }
  return { ok: true, v: out };
}

async function guardarCuenta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nueva = idLeido.v === null;
  const ctx = p.lector;

  const nombre = nueva || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX.cuenta) : undefined;
  if (nombre === null) return entrada("nombre");
  const tipo = opcional(o, "tipo", (v) => ((TIPOS_DE_CUENTA as readonly unknown[]).includes(v) ? (v as string) : null));
  if (!tipo.ok) return tipo;
  const color = opcional(o, "color", leerColor);
  if (!color.ok) return color;
  const icono = opcional(o, "icono", leerIcono);
  if (!icono.ok) return icono;
  const excluida = opcional(o, "excluida", leerBool);
  if (!excluida.ok) return excluida;
  const divisa = opcional(o, "divisa", (v) => (typeof v === "string" && KNOWN_CURRENCIES.has(v.toUpperCase()) ? v.toUpperCase() : null));
  if (!divisa.ok) return divisa;
  const tarjeta = o.tarjeta === undefined ? ({ ok: true, v: {} } as const) : leerTarjeta(o.tarjeta);
  if (!tarjeta.ok) return tarjeta;
  if (nueva && !divisa.v) return entrada("divisa");
  // El saldo inicial, solo al crear; con dos decimales como mucho.
  const saldo = o.saldo === undefined || o.saldo === null ? 0 : o.saldo;
  if (typeof saldo !== "number" || !Number.isFinite(saldo) || Math.abs(saldo) > SALDO_MAX || Math.abs(Math.round(saldo * 100) - saldo * 100) > 1e-6) return entrada("saldo");
  if (!nueva && saldo !== 0) return entrada("saldo");

  const fila = idLeido.v === null ? null : await leerCuenta(ctx, idLeido.v);
  if (!nueva && !fila) return { ok: false, error: "not_found" };
  if (fila?.is_system_account === true) return { ok: false, error: "not_allowed" };
  // La divisa, solo al crear: después se cambia convirtiendo el historial (`/api/cuentas/moneda`).
  if (fila && divisa.v && divisa.v !== (fila.currency_code ?? "").toUpperCase()) return entrada("divisa");
  const id = idLeido.v ?? crypto.randomUUID();
  const nombreFinal = nombre ?? fila?.name ?? "";
  // Entre las que no son de sistema: «Grupos PEN» no cuenta.
  const todas = await leerCuentas(ctx);
  if (todas.some((c) => c.sync_id.toLowerCase() !== id && c.is_system_account !== true && clave(c.name) === clave(nombreFinal))) return entrada("nombre_repetido");

  const tipoFinal = tipo.v ?? fila?.type ?? "General";
  if (Object.keys(tarjeta.v).length > 0 && (tipoFinal !== TARJETA || !!fila?.parent_account_id)) return entrada("tarjeta");

  const deseado: Record<string, unknown> = { ...tarjeta.v };
  if (nombre !== undefined) deseado.name = nombre;
  if (tipo.v !== undefined) deseado.type = tipo.v;
  if (color.v !== undefined) deseado.color_hex = color.v;
  if (icono.v !== undefined) deseado.icon_name = icono.v;
  if (excluida.v !== undefined) deseado.exclude_from_statistics = excluida.v;
  // Dejó de ser tarjeta: sin límite, ni corte, ni aviso, como al guardar en la app (`applyBaseAccountProperties`).
  if (fila && tipoFinal !== TARJETA && (fila.type === TARJETA || fila.credit_card_payment_reminder === true || fila.credit_card_statement_day != null || fila.credit_limit != null)) {
    Object.assign(deseado, { credit_card_statement_day: null, credit_card_payment_day: 1, credit_card_payment_reminder: false, credit_card_reminder_days_before: 0, credit_limit: null });
  }
  if (nueva) {
    // Lo que la app pone al crear una cuenta (`Account`): sin archivar y contando en estadísticas si no se dice otra cosa.
    Object.assign(deseado, {
      currency_code: divisa.v,
      type: tipoFinal,
      color_hex: color.v ?? "#6366F1",
      icon_name: icono.v ?? (tipoFinal === TARJETA ? "creditcard" : "building.columns.fill"),
      is_archived: false,
      exclude_from_statistics: excluida.v ?? false,
    });
    if (tipoFinal === TARJETA) {
      deseado.credit_card_payment_day ??= 1;
      deseado.credit_card_reminder_days_before ??= 0;
      deseado.credit_card_payment_reminder ??= false;
    }
  }
  const r = await guardar(p, "web_upsert_account", "accounts", id, fila, deseado);
  if (!r.ok || !nueva || saldo === 0) return r;
  const idioma = typeof o.idioma === "string" && Object.hasOwn(NOMBRES_SEMILLA, o.idioma) ? o.idioma : "es";
  const puesto = await ponerSaldoInicial(p, id, divisa.v!, saldo, idioma);
  return { ...r, body: { ...(r.body as Record<string, unknown>), saldo: puesto ? "guardado" : "no_guardado" } };
}

/** El instante y el día del saldo inicial: el día 1 del mes en curso, a medianoche de tu zona (`fechaDelSaldo` del alta). */
function fechaDelSaldoInicial(nowMs: number, zona: string): { date: string; local_day: Day } {
  const dia = `${dayInZone(new Date(nowMs), zona).slice(0, 8)}01` as Day;
  return { date: zonedDayStartUtc(dia, zona).toISOString(), local_day: dia };
}

/**
 * «Ajustes de saldo»: la que sembró la app o la web, por su nombre en cualquiera de los idiomas de la semilla (la nube no
 * guarda el papel `systemRole`). Primero la del idioma de la página. Sin ella, el saldo va sin categoría.
 */
export async function subDelAjuste(ctx: ToolContext, idioma: string): Promise<{ sub: string; categoria: string | null } | null> {
  const nombres = new Map(Object.entries(NOMBRES_SEMILLA).map(([l, n]) => [l, clave(n["subcategory.balanceAdjustment"])]));
  const todas = await leerTabla<{ sync_id: string; name: string | null; category_ref: string | null }>(ctx, "subcategories", "sync_id,name,category_ref").catch(() => []);
  const propia = nombres.get(idioma);
  const validos = new Set(nombres.values());
  const elegida = todas.find((s) => clave(s.name) === propia) ?? todas.find((s) => validos.has(clave(s.name)));
  return elegida ? { sub: elegida.sync_id.toLowerCase(), categoria: elegida.category_ref?.toLowerCase() ?? null } : null;
}

/** Escribe el saldo inicial de la cuenta recién creada. `false` si no se pudo (la cuenta ya existe igual). */
async function ponerSaldoInicial(p: PeticionDeEscritura, cuenta: string, divisa: string, saldo: number, idioma: string): Promise<boolean> {
  const ctx = p.lector;
  const [c, ajuste] = await Promise.all([contexto(ctx, p.nowMs, [divisa]), subDelAjuste(ctx, idioma)]);
  const { date, local_day } = fechaDelSaldoInicial(p.nowMs, c.tz);
  const nota = NOMBRES_SEMILLA[idioma]?.["account.initialBalanceNote"] ?? NOMBRES_SEMILLA.es!["account.initialBalanceNote"]!;
  const plano: Record<string, unknown> = {
    date,
    local_day,
    ...grupoMoney(saldo, divisa, c.preferida, date, await loadRates(ctx, claveDe(date))),
    currency_code: divisa,
    note: nota,
    category_ref: ajuste?.categoria ?? null,
    subcategory_ref: ajuste?.sub ?? null,
    account_ref: cuenta,
    created_at: new Date(p.nowMs).toISOString(),
  };
  const e = empaquetar("tx_items", plano);
  if (!e.ok) return false;
  const r = await p.rpc("web_set_initial_balance", { p_account_id: cuenta, p_tx_id: crypto.randomUUID(), p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) console.log(JSON.stringify({ evento: "web_saldo_inicial_no_guardado", motivo: r.error }));
  return r.ok;
}

async function archivarCuenta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  const id = uuid(o?.id);
  if (!o || !id) return entrada("id");
  if (typeof o.archivada !== "boolean") return entrada("archivada");
  // La base comprueba que exista, que no esté borrada y que no sea la cuenta del sistema.
  const r = await p.rpc("web_archive_account", { p_sync_id: id, p_archived: o.archivada, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, archivada: o.archivada } };
}

// ─── Categorías y subcategorías ────────────────────────────────────────────────────────────────────────────────

interface FilaCategoria {
  sync_id: string;
  name: string | null;
  is_income: boolean | null;
  is_visible: boolean | null;
  sort_order: number | null;
  color_hex?: string | null;
  icon_name?: string | null;
}

interface FilaSub {
  sync_id: string;
  name: string | null;
  category_ref: string | null;
  is_visible: boolean | null;
  sort_order: number | null;
  nature_raw_value?: string | null;
  icon_name?: string | null;
}

const COLS_CAT = "sync_id,name,is_income,is_visible,sort_order,color_hex,icon_name";
const COLS_SUB = "sync_id,name,category_ref,is_visible,sort_order,nature_raw_value,icon_name";

async function leerTabla<T>(ctx: ToolContext, tabla: string, cols: string): Promise<T[]> {
  return (await ctx.reader.all<T>(tabla, [["select", cols], NOT_DELETED])).rows;
}

const alFinal = (filas: { sort_order: number | null }[]) => filas.reduce((m, f) => Math.max(m, f.sort_order ?? 0), -1) + 1;

/**
 * Reordenar: `orden` trae los ids de UNA lista (las categorías, o las subcategorías de una) en el orden nuevo. Se escribe
 * `sort_order` = posición solo en las que cambian; cada una es su propia escritura (si una falla, las anteriores quedan
 * y la página vuelve a leer: es solo el orden).
 */
async function reordenar(
  p: PeticionDeEscritura,
  fn: WebRpc,
  entidad: string,
  filas: { sync_id: string; sort_order: number | null }[],
  orden: string[],
): Promise<RespuestaDeEscritura> {
  const porId = new Map(filas.map((f) => [f.sync_id.toLowerCase(), f]));
  if (orden.some((id) => !porId.has(id))) return entrada("orden");
  let n = 0;
  for (const [i, id] of orden.entries()) {
    if ((porId.get(id)!.sort_order ?? null) === i) continue;
    const fallo = await escribir(p, fn, entidad, id, { sort_order: i });
    if (fallo) return fallo;
    n += 1;
  }
  return { ok: true, status: 200, body: { ordenadas: n } };
}

async function guardarCategoria(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const ctx = p.lector;
  if ("orden" in o) {
    const orden = leerOrden(o.orden);
    if (!orden) return entrada("orden");
    return reordenar(p, "web_upsert_category", "categories", await leerTabla<FilaCategoria>(ctx, "categories", COLS_CAT), orden);
  }
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nueva = idLeido.v === null;
  const nombre = nueva || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX.categoria) : undefined;
  if (nombre === null) return entrada("nombre");
  const color = opcional(o, "color", leerColor);
  if (!color.ok) return color;
  const icono = opcional(o, "icono", leerIcono);
  if (!icono.ok) return icono;
  const oculta = opcional(o, "oculta", leerBool);
  if (!oculta.ok) return oculta;
  const ingreso = opcional(o, "ingreso", leerBool);
  if (!ingreso.ok) return ingreso;

  const todas = await leerTabla<FilaCategoria>(ctx, "categories", COLS_CAT);
  const fila = nueva ? null : (todas.find((c) => c.sync_id.toLowerCase() === idLeido.v) ?? null);
  if (!nueva && !fila) return { ok: false, error: "not_found" };
  // Gasto o ingreso solo al crear: sus registros cambiarían de lado.
  if (fila && ingreso.v !== undefined && ingreso.v !== (fila.is_income === true)) return entrada("ingreso");
  const id = idLeido.v ?? crypto.randomUUID();
  const esIngreso = ingreso.v ?? fila?.is_income === true;
  const nombreFinal = nombre ?? fila?.name ?? "";
  if (todas.some((c) => c.sync_id.toLowerCase() !== id && (c.is_income === true) === esIngreso && clave(c.name) === clave(nombreFinal))) return entrada("nombre_repetido");

  const deseado: Record<string, unknown> = {};
  if (nombre !== undefined) deseado.name = nombre;
  if (color.v !== undefined) deseado.color_hex = color.v;
  if (icono.v !== undefined) deseado.icon_name = icono.v;
  if (oculta.v !== undefined) deseado.is_visible = !oculta.v;
  if (nueva) {
    Object.assign(deseado, {
      is_income: esIngreso,
      is_visible: !(oculta.v ?? false),
      sort_order: alFinal(todas),
      color_hex: color.v ?? "#6366F1",
      icon_name: icono.v ?? "tag.fill",
    });
  }
  return guardar(p, "web_upsert_category", "categories", id, fila, deseado);
}

async function guardarSubcategoria(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const ctx = p.lector;
  const subs = () => leerTabla<FilaSub>(ctx, "subcategories", COLS_SUB);
  if ("orden" in o) {
    const categoria = uuid(o.categoria);
    if (!categoria) return entrada("categoria");
    const orden = leerOrden(o.orden);
    if (!orden) return entrada("orden");
    const hermanas = (await subs()).filter((s) => s.category_ref?.toLowerCase() === categoria);
    return reordenar(p, "web_upsert_subcategory", "subcategories", hermanas, orden);
  }
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nueva = idLeido.v === null;
  const nombre = nueva || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX.subcategoria) : undefined;
  if (nombre === null) return entrada("nombre");
  const icono = opcional(o, "icono", leerIcono);
  if (!icono.ok) return icono;
  const oculta = opcional(o, "oculta", leerBool);
  if (!oculta.ok) return oculta;
  const necesidad = opcional(o, "necesidad", (v) => ((NECESIDADES as readonly unknown[]).includes(v) ? (v as string) : null));
  if (!necesidad.ok) return necesidad;
  const catDada = opcional(o, "categoria", uuid);
  if (!catDada.ok) return catDada;

  const todas = await subs();
  const fila = nueva ? null : (todas.find((s) => s.sync_id.toLowerCase() === idLeido.v) ?? null);
  if (!nueva && !fila) return { ok: false, error: "not_found" };
  // Su categoría solo al crear: moverla es otra operación (la app pasa también sus registros).
  if (fila && catDada.v !== undefined && catDada.v !== fila.category_ref?.toLowerCase()) return entrada("categoria");
  const categoria = catDada.v ?? fila?.category_ref?.toLowerCase() ?? null;
  if (!categoria) return entrada("categoria");
  if (nueva) {
    const [cat] = await ctx.reader.one<{ sync_id: string }>("categories", [["select", "sync_id"], NOT_DELETED, ["sync_id", `eq.${categoria}`]], 1);
    if (!cat) return entrada("categoria");
  }
  const id = idLeido.v ?? crypto.randomUUID();
  const hermanas = todas.filter((s) => s.category_ref?.toLowerCase() === categoria);
  const nombreFinal = nombre ?? fila?.name ?? "";
  if (hermanas.some((s) => s.sync_id.toLowerCase() !== id && clave(s.name) === clave(nombreFinal))) return entrada("nombre_repetido");

  const deseado: Record<string, unknown> = {};
  if (nombre !== undefined) deseado.name = nombre;
  if (icono.v !== undefined) deseado.icon_name = icono.v;
  if (oculta.v !== undefined) deseado.is_visible = !oculta.v;
  if (necesidad.v !== undefined) deseado.nature_raw_value = necesidad.v;
  if (nueva) {
    Object.assign(deseado, {
      category_ref: categoria,
      is_visible: !(oculta.v ?? false),
      sort_order: alFinal(hermanas),
      nature_raw_value: necesidad.v ?? "sin_clasificacion",
    });
  }
  return guardar(p, "web_upsert_subcategory", "subcategories", id, fila, deseado);
}

// ─── Etiquetas ─────────────────────────────────────────────────────────────────────────────────────────────────

interface FilaEtiqueta {
  sync_id: string;
  name: string | null;
  color_hex?: string | null;
  icon_name?: string | null;
  is_active?: boolean | null;
}

async function guardarEtiqueta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nueva = idLeido.v === null;
  const nombre = nueva || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX.etiqueta) : undefined;
  if (nombre === null) return entrada("nombre");
  const color = opcional(o, "color", leerColor);
  if (!color.ok) return color;
  const icono = opcional(o, "icono", leerIcono);
  if (!icono.ok) return icono;
  const activa = opcional(o, "activa", leerBool);
  if (!activa.ok) return activa;

  const todas = await leerTabla<FilaEtiqueta>(p.lector, "tags", "sync_id,name,color_hex,icon_name,is_active");
  const fila = nueva ? null : (todas.find((t) => t.sync_id.toLowerCase() === idLeido.v) ?? null);
  if (!nueva && !fila) return { ok: false, error: "not_found" };
  const id = idLeido.v ?? crypto.randomUUID();
  const nombreFinal = nombre ?? fila?.name ?? "";
  if (todas.some((t) => t.sync_id.toLowerCase() !== id && clave(t.name) === clave(nombreFinal))) return entrada("nombre_repetido");

  const deseado: Record<string, unknown> = {};
  if (nombre !== undefined) deseado.name = nombre;
  if (color.v !== undefined) deseado.color_hex = color.v;
  if (icono.v !== undefined) deseado.icon_name = icono.v;
  if (activa.v !== undefined) deseado.is_active = activa.v;
  if (nueva) Object.assign(deseado, { is_active: activa.v ?? true, color_hex: color.v ?? "#AF52DE", created_at: new Date(p.nowMs).toISOString() });
  return guardar(p, "web_upsert_tag", "tags", id, fila, deseado);
}

export const GUARDAR_CUENTA: RutaDeEscritura = { escribir: guardarCuenta };
export const ARCHIVAR_CUENTA: RutaDeEscritura = { escribir: archivarCuenta };
export const GUARDAR_CATEGORIA: RutaDeEscritura = { escribir: guardarCategoria };
export const GUARDAR_SUBCATEGORIA: RutaDeEscritura = { escribir: guardarSubcategoria };
export const GUARDAR_ETIQUETA: RutaDeEscritura = { escribir: guardarEtiqueta };
