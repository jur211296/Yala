/**
 * Corregir el saldo de una cuenta, eliminarla y cambiar su moneda desde la web (paridad con el iPhone, YAL-847), por las
 * cuatro funciones de web9_07. Las reglas son las de la app; aquí se portan y se calcula lo que hay que escribir:
 *
 * - Corregir el saldo (`AccountBalanceCorrectionLogic`, `InitialBalanceService`): la persona escribe lo que tiene hoy. La
 *   diferencia entra como un registro de ajuste en la fecha que elija, o cambia el saldo de partida: su fila se reemplaza por
 *   otra, el día 1 del mes de su primer registro, con sus partes en cuotas a la misma fecha (`SaldoInicialEnCuotasService`).
 * - Eliminar (`AccountRemovalLogic`, `AccountRemovalService`): mover todo a otra cuenta o borrar los registros. Lo que está en
 *   otra moneda se convierte: los registros y los pendientes, con el tipo de cambio de su fecha; los pagos planificados y los
 *   favoritos, con el de hoy. Las transferencias y lo de Grupos no se convierten.
 * - Cambiar la moneda (`AccountCurrencyChangeLogic`, `AccountCurrencyMigrationService`): convierte lo mismo, y basta una
 *   transferencia o un registro de Grupos para que no se pueda.
 *
 * Todo o nada con los tipos de cambio: si a un registro le falta el de su día, no se cambia nada (`campo: tasas`). La app los
 * descarga antes de convertir; la web solo tiene los que la persona ya sincronizó. Por eso el de HOY, que solo mueve pagos y
 * favoritos, puede ser el último que haya de los días anteriores: la vista previa lo dice con «≈».
 *
 * La `huella` es lo que la persona vio: si algo cambió desde entonces, la base responde `yala_conflict` y no se toca nada.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { buildRateBook, convertOn, type RateBook } from "../../../shared-core/src/logic/fx";
import { num, type AccountRow } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import type { ContenidoDeCuenta, EliminacionDeCuenta, CambioDeMoneda } from "../client/app/api";
import { subDelAjuste, nombreLimpio, TARJETA } from "./escrituraCatalogos";
import { claveDe, contexto, grupoMoney, instanteDe, KNOWN_CURRENCIES, type Contexto } from "./escrituraMovimientos";
import { empaquetar } from "./escrituraPersonal";
import { agrupar } from "./lecturas/cuentas";
import { NOMBRES_SEMILLA } from "./semillaCategorias";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const HUELLA_RE = /^[0-9a-f]{32}$/;
const DIA_RE = /^\d{4}-\d{2}-\d{2}$/;
const SALDO_MAX = 1_000_000_000_000;

const entrada = (campo: string) => ({ ok: false as const, error: "invalid" as const, campo });
const objeto = (v: unknown): Record<string, unknown> | null => (v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : null);
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);

// ─── Lo que cuelga de una cuenta (`web_account_contents`) ──────────────────────────────────────────────────────────

export interface RegistroDeCuenta {
  id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  currency: string;
  type: string | null;
  /** Por qué no se convierte: una transferencia, un gasto de grupo o un pago de grupo. */
  blocked: "transfer" | "group" | "settlement" | null;
  /** Es de Grupos: borrarlo desde aquí lo devolvería el siguiente sync. */
  group: boolean;
  partner: string | null;
  partner_account: string | null;
  partner_amount: number | string | null;
  partner_date: string | null;
  split_type: string | null;
  split_total: number | string | null;
  split_mine: number | string | null;
  installments: number | null;
  created_at: string | null;
  meta_ref: string | null;
}

export interface Inventario {
  account: { id: string; name: string | null; type: string | null; currency: string; archived: boolean; system: boolean; parent: string | null };
  tx: RegistroDeCuenta[];
  drafts: { id: string; amount: number | string | null; date: string | null; converts: boolean }[];
  scheduled: { id: string; name: string | null; amount: number | string | null; currency: string; group: boolean }[];
  favorites: { id: string; name: string | null; amount: number | string | null; currency: string | null; own: boolean }[];
  budgets: { id: string; name: string | null; only: boolean }[];
  huella: string;
}

async function inventario(p: PeticionDeEscritura, id: string): Promise<{ ok: true; v: Inventario } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const r = await p.rpc("web_account_contents", { p_account_id: id });
  if (!r.ok) return r;
  return { ok: true, v: r.value as unknown as Inventario };
}

export const leerCuentas = async (ctx: ToolContext): Promise<AccountRow[]> =>
  (
    await ctx.reader.all<AccountRow>("accounts", [
      ["select", "sync_id,name,type,currency_code,is_archived,is_system_account,exclude_from_statistics,parent_account_id"],
      NOT_DELETED,
    ])
  ).rows;

// ─── El saldo ──────────────────────────────────────────────────────────────────────────────────────────────────

type Sumable = { date: string | null; local_day?: string | null; amount: number | string | null; currency: string };

/** ¿Cuenta en el saldo de hoy? Como `LiveBalanceCalculator.TodayCutoff`: el día de su instante en tu zona. */
function cuentaHoy(t: Sumable, c: Contexto): boolean {
  const dia = t.date && Number.isFinite(Date.parse(t.date)) ? dayInZone(t.date, c.tz) : (t.local_day ?? null);
  return dia === null || dia <= c.hoy;
}

/** El saldo de hoy en `divisa`, sin redondear: el de `computeBalances`. Una fila en otra moneda entra con la tasa de su día. */
export function saldoDeHoy(filas: readonly Sumable[], divisa: string, c: Contexto, book: RateBook): number {
  let suma = 0;
  for (const t of filas) {
    const crudo = num(t.amount);
    if (crudo === null || !cuentaHoy(t, c)) continue;
    const convertido = t.currency !== divisa && t.date ? convertOn(crudo, t.currency, divisa, claveDe(t.date), book) : null;
    suma += convertido ? convertido.value : crudo;
  }
  return Math.round(suma * 10_000) / 10_000;
}

/** Las tasas que hacen falta para sumar `filas` en `divisa`: ninguna si todas están en ella. */
async function tasasDelSaldo(ctx: ToolContext, filas: readonly Sumable[], divisa: string): Promise<RateBook> {
  const dias = filas.filter((t) => t.currency !== divisa && t.date).map((t) => claveDe(t.date!)).sort();
  return dias.length === 0 ? buildRateBook([]) : loadRates(ctx, dias[0]!, dias[dias.length - 1]!);
}

const redondo = (n: number) => Math.round(n * 100) / 100;

// ─── Lo que se puede hacer (`AccountRemovalLogic`, `AccountCurrencyChangeLogic`) ───────────────────────────────────

/** ¿Se puede mover todo a una cuenta en `divisa`? Con otra moneda, ni las transferencias ni lo de Grupos se convierten. */
export function sePuedeMover(inv: Inventario, destino: { id: string; divisa: string }): boolean {
  const origen = inv.account.currency;
  const cambia = origen !== destino.divisa;
  if (cambia && inv.tx.some((t) => t.blocked !== null && t.currency === origen && t.partner_account !== destino.id)) return false;
  if (inv.scheduled.some((s) => s.group && s.currency !== destino.divisa)) return false;
  return !(cambia && inv.drafts.some((d) => d.amount !== null && !d.converts));
}

export const sePuedeBorrar = (inv: Inventario): boolean => !inv.tx.some((t) => t.group);

/** Los motivos por los que la moneda no se cambia, en el orden de la app. Vacío: se puede. */
export function bloqueosDeMoneda(inv: Inventario): NonNullable<RegistroDeCuenta["blocked"]>[] {
  return (["transfer", "group", "settlement"] as const).filter((b) => inv.tx.some((t) => t.blocked === b));
}

// ─── Convertir (`AccountCurrencyMigrationService`) ───────────────────────────────────────────────────────────────

/** Los decimales con los que se escribe un importe en esa moneda (JPY 0, USD 2). */
const decimalesDe = (divisa: string) => new Intl.NumberFormat("en", { style: "currency", currency: divisa }).resolvedOptions().maximumFractionDigits ?? 2;

/** Redondeo «al alza en la mitad», lejos del cero, como `NSDecimalNumber.plain`. */
function aDecimales(n: number, divisa: string): number {
  const f = 10 ** decimalesDe(divisa);
  return (Math.sign(n) * Math.round(Math.abs(n) * f + 1e-9)) / f;
}

export interface Conversion {
  /** Lo que recibe la base (`p_conv`), con el dinero en texto y a cuatro decimales. */
  conv: { tx_items: Record<string, Record<string, unknown>>; inbox_drafts: Record<string, string>; scheduled_payments: Record<string, string>; favorite_payments: Record<string, string | null> };
  /** Los días a los que les falta el tipo de cambio. Con alguno, no se convierte nada. */
  faltan: string[];
  /** El tipo de cambio de hoy es el de un día anterior. */
  hoyAproximado: boolean;
  registros: number;
  pendientes: number;
  /** Los pagos y favoritos que cambian de importe, para la vista previa. */
  planes: { nombre: string; de: number; divisa: string; a: number }[];
  /** Cada registro convertido, por id. */
  importes: Map<string, number>;
}

const texto4 = (n: number) => n.toFixed(4);

/** Qué hay que convertir para dejar la cuenta en `destino`. Con `a`, las transferencias con esa cuenta se quitan. */
export function convertir(inv: Inventario, destino: string, a: string | null, c: Contexto, ahora: string, book: RateBook): Conversion {
  const origen = inv.account.currency;
  const out: Conversion = { conv: { tx_items: {}, inbox_drafts: {}, scheduled_payments: {}, favorite_payments: {} }, faltan: [], hoyAproximado: false, registros: 0, pendientes: 0, planes: [], importes: new Map() };
  const faltan = new Set<string>();
  const enSuDia = (importe: number, de: string, instante: string): number | null => {
    const dia = claveDe(instante);
    const r = convertOn(importe, de, destino, dia, book);
    if (!r || r.quality !== "exact") {
      faltan.add(dia);
      return null;
    }
    return r.value;
  };
  const deHoy = (importe: number, de: string): number | null => {
    const dia = claveDe(ahora);
    const r = convertOn(importe, de, destino, dia, book);
    if (!r || r.quality === "static") {
      faltan.add(dia);
      return null;
    }
    if (r.quality !== "exact") out.hoyAproximado = true;
    return aDecimales(r.value, destino);
  };

  for (const t of inv.tx) {
    if (t.blocked !== null || t.currency === destino || (a !== null && t.partner_account === a)) continue;
    const importe = num(t.amount) ?? 0;
    const instante = t.date ?? ahora;
    const nuevo = enSuDia(importe, t.currency, instante);
    if (nuevo === null) continue;
    const m = grupoMoney(nuevo, destino, c.preferida, instante, book);
    const fila: Record<string, unknown> = {
      amount: texto4(nuevo),
      amount_in_preferred_currency: texto4(m.amount_in_preferred_currency as number),
      exchange_rate: (m.exchange_rate as number).toFixed(8),
      preferred_currency_code: c.preferida,
      is_exchange_rate_provisional: m.is_exchange_rate_provisional,
    };
    // Lo dividido con la calculadora es dinero en la moneda de antes; las personas, las partes y los porcentajes, no.
    if (Math.abs(importe) > 0.0001) {
      const razon = nuevo / importe;
      const total = num(t.split_total);
      const mio = num(t.split_mine);
      if (total !== null) fila.split_total_amount = texto4(total * razon);
      if (mio !== null && t.split_type === "exact") fila.split_my_value = texto4(mio * razon);
    }
    out.conv.tx_items[t.id] = fila;
    out.importes.set(t.id, nuevo);
    out.registros += 1;
  }
  if (origen !== destino) {
    for (const d of inv.drafts) {
      if (!d.converts) continue;
      const nuevo = enSuDia(num(d.amount) ?? 0, origen, d.date ?? ahora);
      if (nuevo === null) continue;
      out.conv.inbox_drafts[d.id] = texto4(nuevo);
      out.pendientes += 1;
    }
  }
  for (const s of inv.scheduled) {
    if (s.group || s.currency === destino) continue;
    const de = num(s.amount) ?? 0;
    const nuevo = deHoy(de, s.currency);
    if (nuevo === null) continue;
    out.conv.scheduled_payments[s.id] = texto4(nuevo);
    out.planes.push({ nombre: s.name ?? "", de, divisa: s.currency, a: nuevo });
  }
  for (const f of inv.favorites) {
    const divisa = f.currency ?? origen;
    if (!f.own || divisa === destino) continue;
    const de = num(f.amount);
    if (de === null) {
      out.conv.favorite_payments[f.id] = null;
      continue;
    }
    const nuevo = deHoy(de, divisa);
    if (nuevo === null) continue;
    out.conv.favorite_payments[f.id] = texto4(nuevo);
    out.planes.push({ nombre: f.name ?? "", de, divisa, a: nuevo });
  }
  out.faltan = [...faltan].sort();
  return out;
}

/** Las tasas desde el primer registro que cambia de moneda hasta hoy. Sin nada que convertir, ninguna. */
async function tasasPara(ctx: ToolContext, inv: Inventario, destinos: readonly string[], ahora: string): Promise<RateBook> {
  const origen = inv.account.currency;
  const otra = (divisa: string) => destinos.some((d) => d !== divisa);
  const dias = [
    ...inv.tx.filter((t) => t.date && otra(t.currency)).map((t) => claveDe(t.date!)),
    ...(otra(origen) ? inv.drafts.filter((d) => d.date).map((d) => claveDe(d.date!)) : []),
  ].sort();
  const planes = inv.scheduled.some((s) => otra(s.currency)) || inv.favorites.some((f) => otra(f.currency ?? origen));
  if (dias.length === 0 && !planes) return buildRateBook([]);
  const hoy = claveDe(ahora);
  const desde = dias[0] ?? hoy;
  const hasta = dias.length > 0 && dias[dias.length - 1]! > hoy ? dias[dias.length - 1]! : hoy;
  return loadRates(ctx, desde < hoy ? desde : hoy, hasta);
}

// ─── Al abrir la edición: el saldo de cada moneda y si la moneda se puede cambiar ──────────────────────────────────

async function contenido(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid(objeto(p.cuerpo)?.id);
  if (!id) return entrada("id");
  const cuentas = await leerCuentas(p.lector);
  const grupo = agrupar(cuentas).find((g) => [g.cuenta, ...g.lineas].some((x) => x.sync_id.toLowerCase() === id));
  if (!grupo) return { ok: false, error: "not_found" };
  const suyas = grupo.cuenta.sync_id.toLowerCase() === id ? [grupo.cuenta, ...grupo.lineas] : [grupo.lineas.find((l) => l.sync_id.toLowerCase() === id)!];
  const invs = await Promise.all(suyas.map((x) => inventario(p, x.sync_id.toLowerCase())));
  const mal = invs.find((r) => !r.ok);
  if (mal && !mal.ok) return mal;
  const todos = invs.map((r) => (r as { v: Inventario }).v);
  const c = await contexto(p.lector, p.nowMs, []);
  const miembros = await Promise.all(
    todos.map(async (inv) => {
      const divisa = inv.account.currency;
      const book = await tasasDelSaldo(p.lector, inv.tx, divisa);
      const saldo = saldoDeHoy(inv.tx, divisa, c, book);
      const otros = saldoDeHoy(inv.tx.filter((t) => t.type !== "initial_balance"), divisa, c, book);
      return { id: inv.account.id, nombre: inv.account.name ?? "", divisa, saldo: redondo(saldo), partida: redondo(saldo - otros), con_partida: inv.tx.some((t) => t.type === "initial_balance"), vacia: inv.tx.length === 0 };
    }),
  );
  const esLinea = suyas[0] !== grupo.cuenta;
  const body: ContenidoDeCuenta = {
    hoy: c.hoy,
    miembros,
    moneda: { linea: esLinea, bloqueos: bloqueosDeMoneda(todos[0]!), ocupadas: esLinea ? [] : grupo.lineas.map((l) => (l.currency_code ?? "USD").toUpperCase()) },
  };
  return { ok: true, status: 200, body };
}

// ─── Corregir el saldo ─────────────────────────────────────────────────────────────────────────────────────────

/** El día 1 del mes del primer registro que no es un ajuste, nunca de un mes futuro (`calculateInitialBalanceDate`). */
export function fechaDePartida(inv: Inventario, c: Contexto): { date: string; local_day: Day } {
  let primero = c.hoy as string;
  for (const t of inv.tx) {
    if (t.type !== null || !t.date) continue;
    const dia = dayInZone(t.date, c.tz);
    if (dia < primero) primero = dia;
  }
  const local_day = `${primero.slice(0, 8)}01` as Day;
  return { date: zonedDayStartUtc(local_day, c.tz).toISOString(), local_day };
}

/**
 * Lo que se anota en el saldo de partida de una tarjeta al cambiarlo (`SaldoInicialEnCuotasService.anotacionAlEditar`): las
 * partes en cuotas que ya tiene descontadas y cuándo se editó. Con eso, otro teléfono que pase una parte a cuotas sin conexión
 * no pierde su cambio ni este. `null`: no hace falta.
 */
export function anotacionDePartida(inv: Inventario, ahoraMs: number, azar: number): string | null {
  const partes = inv.tx.filter((t) => t.type === "adjustment" && t.installments !== null);
  const antes = inv.tx.filter((t) => t.type === "initial_balance");
  if ((inv.account.type !== TARJETA && partes.length === 0) || (antes.length === 0 && partes.length === 0)) return null;
  const lista = new Map<string, number>();
  for (const t of partes) {
    const centavos = Math.round(Math.abs(num(t.amount) ?? 0) * 100);
    const m = /^saldoEnCuotas:([0-9a-f-]{36}):([^:]+):(-?\d+)$/i.exec(t.meta_ref ?? "");
    if (m) lista.set(m[2]!, m[1]!.toLowerCase() === inv.account.id ? Number(m[3]) : centavos);
    else lista.set(`a${Math.floor(Date.parse(t.created_at ?? "") / 1000) || 0}`, centavos);
  }
  let edicion = 0;
  let version = 0;
  for (const t of antes) {
    if (!t.meta_ref?.startsWith("saldoInicial:")) continue;
    const pares = t.meta_ref.slice("saldoInicial:".length).split(",").filter(Boolean).map((x) => x.split("="));
    // Un texto que no se entiende no se adivina.
    if (pares.some((x) => x.length !== 2 || !/^-?\d+$/.test(x[1]!))) continue;
    for (const [clave, valor] of pares as [string, string][]) {
      if (clave === "edicion") edicion = Math.max(edicion, Number(valor));
      else if (clave === "version") version = Math.max(version, Number(valor));
      else if (clave.startsWith("v")) lista.set(clave, 1);
    }
  }
  lista.set("edicion", Math.max(ahoraMs, edicion + 1));
  lista.set("version", Math.max(ahoraMs, version + 1));
  lista.set("desempate", 1 + Math.floor(azar * 0x7ffffffe));
  return `saldoInicial:${[...lista].sort(([x], [y]) => (x < y ? -1 : 1)).map(([k, v]) => `${k}=${v}`).join(",")}`;
}

async function corregirSaldo(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  const id = uuid(o?.id);
  if (!o || !id) return entrada("id");
  if (o.modo !== "ajuste" && o.modo !== "partida") return entrada("modo");
  const { objetivo, vi } = o;
  if (typeof objetivo !== "number" || !Number.isFinite(objetivo) || Math.abs(objetivo) > SALDO_MAX || Math.abs(redondo(objetivo) - objetivo) > 1e-6) return entrada("saldo");
  if (typeof vi !== "number" || !Number.isFinite(vi)) return entrada("vi");
  const idioma = typeof o.idioma === "string" && Object.hasOwn(NOMBRES_SEMILLA, o.idioma) ? o.idioma : "es";
  const leido = await inventario(p, id);
  if (!leido.ok) return leido;
  const inv = leido.v;
  if (inv.account.system) return { ok: false, error: "not_allowed" };
  const divisa = inv.account.currency;
  if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
  const c = await contexto(p.lector, p.nowMs, [divisa]);
  const book = await tasasDelSaldo(p.lector, inv.tx, divisa);
  const saldo = saldoDeHoy(inv.tx, divisa, c, book);
  // La diferencia que se confirmó era con otro saldo: que la persona lo vuelva a mirar.
  if (Math.abs(redondo(saldo) - vi) > 0.005) return { ok: false, error: "conflict" };
  const diferencia = Math.round((objetivo - saldo) * 10_000) / 10_000;
  if (Math.abs(Math.round(diferencia * 100)) < 1) return { ok: true, status: 200, body: { id, sin_cambios: true } };

  const ajuste = await subDelAjuste(p.lector, idioma);
  const comun = { currency_code: divisa, category_ref: ajuste?.categoria ?? null, subcategory_ref: ajuste?.sub ?? null, account_ref: id };
  let plano: Record<string, unknown>;
  const partes: { id: string; fields: unknown }[] = [];
  if (o.modo === "ajuste") {
    const fecha = typeof o.fecha === "string" ? o.fecha : c.hoy;
    // Hasta hoy: un ajuste de mañana no contaría en el saldo de hoy.
    if (!DIA_RE.test(fecha) || Number.isNaN(Date.parse(fecha)) || new Date(fecha).toISOString().slice(0, 10) !== fecha || fecha > c.hoy || fecha < addDays(c.hoy, -3650)) return entrada("fecha");
    const nota = o.nota === undefined ? null : nombreLimpio(o.nota, 120);
    if (o.nota !== undefined && nota === null) return entrada("nota");
    const date = instanteDe(fecha, c, p.nowMs);
    plano = { ...comun, date, local_day: fecha, ...grupoMoney(diferencia, divisa, c.preferida, date, await loadRates(p.lector, claveDe(date))), note: nota, created_at: new Date(p.nowMs).toISOString() };
  } else {
    const { date, local_day } = fechaDePartida(inv, c);
    const antes = inv.tx.filter((t) => t.type === "initial_balance");
    const sinPartida = saldoDeHoy(inv.tx.filter((t) => t.type !== "initial_balance"), divisa, c, book);
    const tasas = await loadRates(p.lector, claveDe(date));
    const creado = antes.map((t) => t.created_at).filter((x): x is string => !!x).sort((x, y) => Date.parse(x) - Date.parse(y))[0];
    const anotacion = anotacionDePartida(inv, p.nowMs, Math.random());
    plano = {
      ...comun,
      date,
      local_day,
      ...grupoMoney(Math.round((objetivo - sinPartida) * 10_000) / 10_000, divisa, c.preferida, date, tasas),
      note: NOMBRES_SEMILLA[idioma]?.["account.initialBalanceNote"] ?? NOMBRES_SEMILLA.es!["account.initialBalanceNote"]!,
      // La tarjeta sigue apuntada desde el mismo día: el estado de cuenta lo mira.
      created_at: new Date(creado ? Date.parse(creado) : p.nowMs).toISOString(),
      ...(anotacion ? { meta_ref: anotacion } : {}),
    };
    for (const t of inv.tx) {
      if (t.type !== "adjustment" || t.installments === null || (t.date && Date.parse(t.date) === Date.parse(date))) continue;
      const e = empaquetar("tx_items", { date, local_day, ...grupoMoney(num(t.amount) ?? 0, t.currency, c.preferida, date, tasas) });
      if (!e.ok) return entrada(e.campo);
      partes.push({ id: t.id, fields: e.campos });
    }
  }
  const e = empaquetar("tx_items", plano);
  if (!e.ok) return entrada(e.campo);
  const r = await p.rpc("web_correct_balance", {
    p_account_id: id,
    p_mode: o.modo === "ajuste" ? "adjustment" : "initial_balance",
    p_tx_id: crypto.randomUUID(),
    p_huella: inv.huella,
    p_fields: e.campos,
    p_parts: partes,
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, saldo: objetivo } };
}

// ─── Eliminar ──────────────────────────────────────────────────────────────────────────────────────────────────

interface Destino {
  id: string;
  nombre: string;
  divisa: string;
}

/** Las cuentas a las que se puede mover: las demás, sin archivadas ni las del sistema; primero las de la misma moneda. */
function destinosDe(cuentas: AccountRow[], inv: Inventario): Destino[] {
  return cuentas
    .filter((x) => x.sync_id.toLowerCase() !== inv.account.id && x.is_archived !== true && x.is_system_account !== true)
    .map((x) => ({ id: x.sync_id.toLowerCase(), nombre: x.name ?? "", divisa: (x.currency_code ?? "USD").toUpperCase() }))
    .sort((x, y) => Number(y.divisa === inv.account.currency) - Number(x.divisa === inv.account.currency) || x.nombre.localeCompare(y.nombre, undefined, { numeric: true }));
}

async function verEliminacion(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid(objeto(p.cuerpo)?.id);
  if (!id) return entrada("id");
  const leido = await inventario(p, id);
  if (!leido.ok) return leido;
  const inv = leido.v;
  if (inv.account.system) return { ok: false, error: "not_allowed" };
  const ctx = p.lector;
  const divisa = inv.account.currency;
  const [c, cuentas] = await Promise.all([contexto(ctx, p.nowMs, [divisa]), leerCuentas(ctx)]);
  const ahora = new Date(p.nowMs).toISOString();
  const destinos = destinosDe(cuentas, inv);
  const posibles = destinos.filter((d) => sePuedeMover(inv, d));
  const [book, propio] = await Promise.all([tasasPara(ctx, inv, posibles.map((d) => d.divisa), ahora), tasasDelSaldo(ctx, inv.tx, divisa)]);
  const vistos = await Promise.all(
    destinos.map(async (d) => {
      if (!posibles.includes(d)) return { ...d, puede: false as const, motivo: "moneda" as const };
      const conv = convertir(inv, d.divisa, d.id, c, ahora, book);
      if (conv.faltan.length > 0) return { ...d, puede: false as const, motivo: "tasas" as const };
      const leidas = await ctx.reader.all<{ amount: number | string | null; currency_code: string | null; date: string | null; local_day: string | null }>("tx_items", [
        ["select", "amount,currency_code,date,local_day"],
        NOT_DELETED,
        ["account_ref", `eq.${d.id}`],
        ["order", "sync_id.asc"],
      ]);
      const suyas: Sumable[] = leidas.rows.map((t) => ({ ...t, currency: (t.currency_code ?? "USD").toUpperCase() }));
      const antes = saldoDeHoy(suyas, d.divisa, c, await tasasDelSaldo(ctx, suyas, d.divisa));
      let despues = antes;
      let quitadas = 0;
      for (const t of inv.tx) {
        if (t.partner_account === d.id) {
          quitadas += 1;
          if (cuentaHoy({ date: t.partner_date, amount: 0, currency: d.divisa }, c)) despues -= num(t.partner_amount) ?? 0;
        } else if (cuentaHoy(t, c)) despues += conv.importes.get(t.id) ?? num(t.amount) ?? 0;
      }
      return { ...d, puede: true as const, saldo: leidas.truncated ? null : { antes: redondo(antes), despues: redondo(despues) }, convierte: conv.registros + conv.pendientes + conv.planes.length > 0, quitadas };
    }),
  );
  const planes = inv.scheduled.length + inv.favorites.filter((f) => f.own).length + inv.drafts.length;
  const soloEsta = inv.budgets.filter((b) => b.only).length;
  const body: EliminacionDeCuenta = {
    huella: inv.huella,
    nombre: inv.account.name ?? "",
    divisa,
    saldo: redondo(saldoDeHoy(inv.tx, divisa, c, propio)),
    vacia: inv.tx.length === 0 && planes === 0 && soloEsta === 0,
    registros: inv.tx.length,
    pagos: inv.scheduled.length,
    favoritos: inv.favorites.filter((f) => f.own).length,
    pendientes: inv.drafts.length,
    presupuestos: inv.budgets.length,
    presupuestos_solo_esta: soloEsta,
    puede_borrar: sePuedeBorrar(inv),
    con_transferencias: inv.tx.some((t) => t.partner !== null),
    destinos: vistos,
  };
  return { ok: true, status: 200, body };
}

async function eliminar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  const id = uuid(o?.id);
  if (!o || !id) return entrada("id");
  if (typeof o.huella !== "string" || !HUELLA_RE.test(o.huella)) return entrada("huella");
  const a = o.a === null ? null : uuid(o.a);
  if ((o.a !== null && !a) || a === id) return entrada("a");
  let conv: Conversion["conv"] | null = null;
  if (a) {
    const [leido, cuentas] = await Promise.all([inventario(p, id), leerCuentas(p.lector)]);
    if (!leido.ok) return leido;
    // Se convierte lo que hay ahora; si no es lo que la persona vio, no se sigue.
    if (leido.v.huella !== o.huella) return { ok: false, error: "conflict" };
    const destino = destinosDe(cuentas, leido.v).find((d) => d.id === a);
    // El destino cambió de moneda desde que se enseñó: se convertiría algo que nadie confirmó.
    if (destino && o.divisa !== destino.divisa) return { ok: false, error: "conflict" };
    if (!destino || !sePuedeMover(leido.v, destino)) return { ok: false, error: "not_allowed" };
    const ahora = new Date(p.nowMs).toISOString();
    const [c, book] = await Promise.all([contexto(p.lector, p.nowMs, [destino.divisa]), tasasPara(p.lector, leido.v, [destino.divisa], ahora)]);
    const hecha = convertir(leido.v, destino.divisa, a, c, ahora, book);
    if (hecha.faltan.length > 0) return entrada("tasas");
    conv = hecha.conv;
  }
  const r = await p.rpc("web_remove_account", { p_account_id: id, p_to: a, p_huella: o.huella, p_conv: conv, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, eliminada: true } };
}

// ─── Cambiar la moneda ─────────────────────────────────────────────────────────────────────────────────────────

/** Lo que cambiaría, o por qué no se puede. Lo usan la vista previa y el cambio: la cifra que se confirma es la que se guarda. */
async function prepararMoneda(p: PeticionDeEscritura) {
  const o = objeto(p.cuerpo);
  const id = uuid(o?.id);
  if (!o || !id) return entrada("id");
  const nueva = typeof o.divisa === "string" ? o.divisa.toUpperCase() : "";
  if (!KNOWN_CURRENCIES.has(nueva)) return entrada("divisa");
  const [leido, cuentas] = await Promise.all([inventario(p, id), leerCuentas(p.lector)]);
  if (!leido.ok) return leido;
  const inv = leido.v;
  if (inv.account.currency === nueva) return entrada("divisa");
  const grupo = agrupar(cuentas).find((g) => [g.cuenta, ...g.lineas].some((x) => x.sync_id.toLowerCase() === id));
  const esLinea = !!grupo && grupo.cuenta.sync_id.toLowerCase() !== id;
  if (inv.account.system || !grupo || esLinea || bloqueosDeMoneda(inv).length > 0 || grupo.lineas.some((l) => (l.currency_code ?? "USD").toUpperCase() === nueva)) {
    return { ok: false as const, error: "not_allowed" as const };
  }
  const ahora = new Date(p.nowMs).toISOString();
  const [c, book] = await Promise.all([contexto(p.lector, p.nowMs, [inv.account.currency]), tasasPara(p.lector, inv, [nueva], ahora)]);
  return { ok: true as const, id, nueva, inv, c, conv: convertir(inv, nueva, null, c, ahora, book) };
}

async function verMoneda(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const x = await prepararMoneda(p);
  if (!x.ok) return x;
  const { inv, conv, c, nueva } = x;
  const filas = inv.tx.filter((t) => cuentaHoy(t, c));
  const despues = filas.reduce((s, t) => s + (conv.importes.get(t.id) ?? num(t.amount) ?? 0), 0);
  const de = inv.account.currency;
  const body: CambioDeMoneda = {
    huella: inv.huella,
    de,
    a: nueva,
    faltan: conv.faltan.length,
    registros: conv.registros,
    pendientes: conv.pendientes,
    planes: conv.planes,
    planes_aproximados: conv.hoyAproximado,
    saldo: conv.registros > 0 ? { antes: redondo(saldoDeHoy(inv.tx, de, c, await tasasDelSaldo(p.lector, inv.tx, de))), despues: aDecimales(despues, nueva) } : null,
    con_partida: inv.tx.some((t) => t.type === "initial_balance" && conv.importes.has(t.id)),
  };
  return { ok: true, status: 200, body };
}

async function cambiarMoneda(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const huella = objeto(p.cuerpo)?.huella;
  if (typeof huella !== "string" || !HUELLA_RE.test(huella)) return entrada("huella");
  const x = await prepararMoneda(p);
  if (!x.ok) return x;
  if (x.inv.huella !== huella) return { ok: false, error: "conflict" };
  if (x.conv.faltan.length > 0) return entrada("tasas");
  const r = await p.rpc("web_change_account_currency", { p_account_id: x.id, p_currency: x.nueva, p_huella: huella, p_conv: x.conv.conv, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id: x.id, divisa: x.nueva } };
}

export const CONTENIDO_DE_CUENTA: RutaDeEscritura = { escribir: contenido };
export const CORREGIR_SALDO: RutaDeEscritura = { escribir: corregirSaldo };
export const VER_ELIMINACION: RutaDeEscritura = { escribir: verEliminacion };
export const ELIMINAR_CUENTA: RutaDeEscritura = { escribir: eliminar };
export const VER_CAMBIO_DE_MONEDA: RutaDeEscritura = { escribir: verMoneda };
export const CAMBIAR_MONEDA: RutaDeEscritura = { escribir: cambiarMoneda };
