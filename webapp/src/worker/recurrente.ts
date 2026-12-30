/**
 * «Hacer recurrente» un registro (YAL-850): port de `RecurringFromRecordLogic` y `RecurringFromRecordService` de la app. El registro
 * queda como un pago del recurrente y no se crea ningún gasto más.
 *
 * - `/ver`: con qué abre el formulario y, si ya hay un pago parecido, cuál: la página ofrece vincularlo antes de crear otro.
 * - Crear: el pago nace con el registro como su primer pago, ya pagado, y su próxima fecha es la siguiente que no haya pasado.
 * - Vincular a uno que ya existe: cubre el vencimiento que le toca y descarta su pendiente de la Bandeja, que sería el mismo gasto.
 *
 * El parecido va por nombre, moneda, tipo y monto (±15 %). La app reconoce además marcas («Netflix.com» y «NETFLIX PERU») con un
 * catálogo que la web no tiene: ahí no se ofrece vincular y se crea uno nuevo.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { firstWeekday, loadPrefs, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { avanzar, ocurrenciaRetenida, puntero, type Calendario, type CambioDePago, type PagoDeBandeja } from "./bandejaPagos";
import { empaquetar } from "./escrituraPersonal";
import { guardarPago } from "./escrituraPlanificacion";
import { leerLazos, leerPagos } from "./lecturas/bandejaLazos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
const entrada = (campo: string) => ({ ok: false, error: "invalid", campo }) as const;

/** Con qué abre el formulario de un pago planificado que nace de un registro. */
export interface PagoDesdeRegistro {
  nombre: string;
  monto: number;
  divisa: string;
  tipo: "expense" | "income";
  /** `null`: archivada; hay que elegir otra. */
  cuenta: string | null;
  subcategoria: string | null;
  nota: string;
  /** El día del registro. */
  fecha: string;
}
export interface PagoParecido {
  id: string;
  nombre: string;
  monto: number;
  divisa: string;
  proxima: string | null;
}

interface Registro {
  sync_id: string;
  date: string | null;
  amount: number | string | null;
  currency_code: string | null;
  note: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  account_ref: string | null;
  tag_refs: string[] | null;
  need_override: string | null;
  balance_adjustment_type: string | null;
  transfer_pair_id: string | null;
  scheduled_payment_ref: string | null;
  split_expense_id: string | null;
  split_settlement_id: string | null;
  split_group_zone_id: string | null;
  split_lines_raw: string | null;
}
const COLS =
  "sync_id,date,amount,currency_code,note,category_ref,subcategory_ref,account_ref,tag_refs,need_override,balance_adjustment_type,transfer_pair_id,scheduled_payment_ref,split_expense_id,split_settlement_id,split_group_zone_id,split_lines_raw";

/** Se ofrece en un gasto o ingreso propio que aún no es de ningún recurrente (`offersMakeRecurring`). */
export const sePuedeRepetir = (r: Pick<Registro, "balance_adjustment_type" | "transfer_pair_id" | "scheduled_payment_ref" | "split_expense_id" | "split_settlement_id" | "split_group_zone_id" | "split_lines_raw">): boolean =>
  !r.balance_adjustment_type && !r.transfer_pair_id && !r.scheduled_payment_ref && !r.split_expense_id && !r.split_settlement_id && !r.split_group_zone_id && !r.split_lines_raw;

interface Leido {
  r: Registro;
  esIngreso: boolean;
  /** La cuenta del registro, si se puede elegir en un pago. */
  cuenta: string | null;
  subcategoria: string | null;
}

async function una<T>(ctx: ToolContext, tabla: string, cols: string, id: string | null): Promise<T | null> {
  return id ? ((await ctx.reader.one<T>(tabla, [["select", cols], NOT_DELETED, ["sync_id", `eq.${id}`]], 1))[0] ?? null) : null;
}

async function leerRegistro(ctx: ToolContext, id: string): Promise<Leido | "no" | "no_se_puede"> {
  const r = await una<Registro>(ctx, "tx_items", COLS, id);
  if (!r) return "no";
  const [cuenta, sub] = await Promise.all([
    una<{ sync_id: string; is_archived: boolean | null; is_system_account: boolean | null }>(ctx, "accounts", "sync_id,is_archived,is_system_account", r.account_ref),
    una<{ sync_id: string; name: string | null; category_ref: string | null }>(ctx, "subcategories", "sync_id,name,category_ref", r.subcategory_ref),
  ]);
  if (!sePuedeRepetir(r) || !r.date || cuenta?.is_system_account === true) return "no_se_puede";
  const cat = await una<{ is_income: boolean | null }>(ctx, "categories", "sync_id,is_income", r.category_ref ?? sub?.category_ref ?? null);
  return {
    r,
    esIngreso: cat ? cat.is_income === true : (num(r.amount) ?? 0) > 0,
    cuenta: cuenta && cuenta.is_archived !== true ? cuenta.sync_id.toLowerCase() : null,
    subcategoria: sub?.name ?? null,
  };
}

const sinPoder = (l: "no" | "no_se_puede"): RespuestaDeEscritura => ({ ok: false, error: l === "no" ? "not_found" : "not_allowed" });

// ─── Un recurrente parecido ────────────────────────────────────────────────────────────────────────────────────

/** `RecurringPaymentDetector.merchantName`: sin mayúsculas, tildes ni signos, y sin las palabras que son solo números. */
export function nombreDeComercio(s: string): string {
  return s
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .replace(/[^\p{L}\p{N}+ ]/gu, " ")
    .split(/\s+/)
    .filter((x) => x && !/^\p{N}+$/u.test(x))
    .join(" ");
}

type Candidato = Pick<PagoDeBandeja, "sync_id" | "name" | "amount" | "currency_code" | "transaction_type" | "subcategory_ref" | "is_variable_amount" | "is_active" | "group_zone_id" | "sale_person_zone_id" | "next_due_date">;

/** `RecurringFromRecordLogic.similarPayment`. Dos nombres que no se parecen no casan por la categoría: «Netflix» y «Disney+» no son el mismo pago. */
export function parecido<T extends Candidato>(sonda: { nombre: string; monto: number; divisa: string; tipo: string; subcategoria: string | null }, pagos: readonly T[]): T | null {
  const nombre = nombreDeComercio(sonda.nombre);
  let mejor: { p: T; puntos: number; dif: number } | null = null;
  for (const p of pagos) {
    if (p.is_active === false || p.group_zone_id || p.sale_person_zone_id || (p.transaction_type ?? "expense") !== sonda.tipo) continue;
    if ((p.currency_code ?? "").toUpperCase() !== sonda.divisa.toUpperCase()) continue;
    const monto = Math.abs(num(p.amount) ?? 0);
    const variable = p.is_variable_amount === true;
    if (!variable && Math.abs(sonda.monto - monto) > monto * 0.15 + 0.005) continue;
    const otro = nombreDeComercio(p.name ?? "");
    let puntos: number;
    if (nombre && otro) {
      if (nombre !== otro && !nombre.startsWith(`${otro} `) && !otro.startsWith(`${nombre} `)) continue;
      puntos = 2;
    } else {
      if (!sonda.subcategoria || sonda.subcategoria.toLowerCase() !== (p.subcategory_ref ?? "").toLowerCase()) continue;
      puntos = 1;
    }
    const dif = variable ? Number.MAX_VALUE : Math.abs(monto - sonda.monto);
    if (!mejor || puntos > mejor.puntos || (puntos === mejor.puntos && dif < mejor.dif)) mejor = { p, puntos, dif };
  }
  return mejor?.p ?? null;
}

// ─── La próxima fecha ──────────────────────────────────────────────────────────────────────────────────────────

/** Avanza la próxima fecha mientras `sigue` lo pida y el pago siga activo. Devuelve lo que cambia y los vencimientos que dejó atrás. */
export function avanzarMientras(pago: PagoDeBandeja, cal: Calendario, sigue: (dia: Day) => boolean): { cambio: CambioDePago; pasados: Day[] } {
  let p = pago;
  const cambio: CambioDePago = {};
  const pasados: Day[] = [];
  for (let i = 0; i < 1000 && p.is_active !== false; i++) {
    const dia = puntero(p, cal.tz);
    if (!dia || !sigue(dia)) break;
    pasados.push(dia);
    const paso = avanzar(p, cal);
    Object.assign(cambio, paso);
    p = { ...p, ...paso };
    if (puntero(p, cal.tz) === dia) break;
  }
  return { cambio, pasados };
}

/** Cuántos días antes de vencer cuenta un pago como el de ese vencimiento (`earlyPaymentDays`). */
const DIAS_ANTES: Record<string, number> = { daily: 0, weekly: 1, yearly: 7 };

const mayor = (a: string | null, b: string) => (a && Date.parse(a) >= Date.parse(b) ? a : b);

// ─── Las rutas ─────────────────────────────────────────────────────────────────────────────────────────────────

async function ver(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { registro?: unknown } | null)?.registro);
  if (!id) return entrada("registro");
  const l = await leerRegistro(p.lector, id);
  if (typeof l === "string") return sinPoder(l);
  const [{ tz }, pagos] = await Promise.all([zoneOf(p.lector, {}, loadPrefs(p.lector)), leerPagos(p.lector)]);
  const nota = (l.r.note ?? "").trim();
  const registro: PagoDesdeRegistro = {
    nombre: nota || (l.subcategoria ?? "").trim(),
    monto: Math.abs(num(l.r.amount) ?? 0),
    divisa: (l.r.currency_code ?? "").toUpperCase(),
    tipo: l.esIngreso ? "income" : "expense",
    cuenta: l.cuenta,
    subcategoria: l.r.subcategory_ref?.toLowerCase() ?? null,
    nota,
    fecha: dayInZone(l.r.date!, tz),
  };
  const otro = parecido({ ...registro, nombre: nota }, pagos);
  const parecidoA: PagoParecido | null = otro && {
    id: otro.sync_id.toLowerCase(),
    nombre: otro.name ?? "",
    monto: Math.abs(num(otro.amount) ?? 0),
    divisa: (otro.currency_code ?? "").toUpperCase(),
    proxima: otro.next_due_date ? dayInZone(otro.next_due_date, tz) : null,
  };
  return { ok: true, status: 200, body: { registro, parecido: parecidoA } };
}

/** Enlaza el registro al pago, o lo suelta con `null`. */
async function enlazar(p: PeticionDeEscritura, registro: string, pago: string | null) {
  const e = empaquetar("tx_items", { scheduled_payment_ref: pago });
  if (!e.ok) return entrada(e.campo);
  return p.rpc("web_upsert_tx_item", { p_sync_id: registro, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
}

/** `POST /api/movimientos/recurrente {registro, …el formulario de un pago}`. */
async function crear(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const { registro, id: _, ...datos } = (p.cuerpo ?? {}) as Record<string, unknown>;
  const id = uuid(registro);
  if (!id) return entrada("registro");
  const l = await leerRegistro(p.lector, id);
  if (typeof l === "string") return sinPoder(l);
  const instante = l.r.date!;
  const creado = await guardarPago(
    { ...p, cuerpo: datos },
    {
      completar: (pago, { tz, primerDia, hoy }) => {
        const dia = dayInZone(instante, tz);
        // El vencimiento del registro ya está pagado, y lo de antes de hoy no se le pide a la Bandeja. El de hoy, sí.
        const { cambio } = avanzarMientras(pago as unknown as PagoDeBandeja, { tz, primerDia }, (d) => d <= dia || d < hoy);
        return { ...cambio, last_paid_date: instante, tag_refs: l.r.tag_refs ?? [], need_override: pago.transaction_type === "income" ? null : l.r.need_override };
      },
    },
  );
  if (!creado.ok) return creado;
  const pago = (creado.body as { id: string }).id;
  const r = await enlazar(p, id, pago);
  if (r.ok) return creado;
  // Sin el enlace, el pago pediría otra vez este gasto: se retira y se dice.
  const fuera = await p.rpc("web_delete_scheduled_payment", { p_sync_id: pago, p_row_hlc: p.reloj.siguiente() });
  if (!fuera.ok) console.error(JSON.stringify({ evento: "web_recurrente_sin_retirar", motivo: fuera.error }));
  return r;
}

/** `POST /api/movimientos/vincular {registro, pago}`. */
async function vincular(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = (p.cuerpo ?? {}) as { registro?: unknown; pago?: unknown };
  const [id, idPago] = [uuid(c.registro), uuid(c.pago)];
  if (!id) return entrada("registro");
  if (!idPago) return entrada("pago");
  const ctx = p.lector;
  const l = await leerRegistro(ctx, id);
  if (typeof l === "string") return sinPoder(l);
  const [pago] = await leerPagos(ctx, [["sync_id", `eq.${idPago}`]]);
  if (!pago) return { ok: false, error: "not_found" };
  if (pago.group_zone_id || pago.sale_person_zone_id) return { ok: false, error: "not_allowed" };
  const prefs = loadPrefs(ctx);
  const cal: Calendario = { tz: (await zoneOf(ctx, {}, prefs)).tz, primerDia: firstWeekday(await prefs, {}) };
  const instante = l.r.date!;
  const hasta = addDays(dayInZone(instante, cal.tz), DIAS_ANTES[pago.recurrence_type ?? "monthly"] ?? 4);
  const { cambio, pasados } = avanzarMientras(pago, cal, (d) => d <= hasta);
  const ultima = mayor(pago.last_paid_date, instante);
  if (ultima !== pago.last_paid_date) cambio.last_paid_date = ultima;

  const r = await enlazar(p, id, idPago);
  if (!r.ok) return r;
  if (Object.keys(cambio).length > 0) {
    const e = empaquetar("scheduled_payments", { ...cambio });
    const r2 = e.ok ? await p.rpc("web_upsert_scheduled_payment", { p_sync_id: idPago, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() }) : entrada(e.campo);
    if (!r2.ok) {
      // El registro vuelve a estar suelto: a medias, la Bandeja pediría un pago que ya está.
      await enlazar(p, id, null);
      return r2;
    }
  }
  if (pasados.length > 0) await retirarPendientes(p, pago, new Set(pasados), cal);
  return { ok: true, status: 200, body: { id: idPago, nombre: pago.name ?? "" } };
}

/**
 * Los pendientes de la Bandeja de un vencimiento que este registro ya cubre pasan a descartados. Uno unido a otro aviso se queda:
 * dentro lleva una compra por revisar. Si la nube no tiene web9_01 o algo falla, siguen ahí para que la persona los descarte.
 */
async function retirarPendientes(p: PeticionDeEscritura, pago: PagoDeBandeja, pasados: ReadonlySet<Day>, cal: Calendario): Promise<void> {
  try {
    const lazos = await leerLazos(p.lector, [["payment_ref", `eq.${pago.sync_id}`], ["status_raw", "eq.pending"]]);
    const sueltos = [...(lazos ?? [])].filter(([, l]) => !l.joined).map(([id]) => id);
    if (sueltos.length === 0) return;
    const filas = await p.lector.reader.one<{ sync_id: string; date: string | null }>("inbox_drafts", [["select", "sync_id,date"], NOT_DELETED, ["sync_id", `in.(${sueltos.join(",")})`]], sueltos.length);
    for (const f of filas) {
      const dia = f.date ? ocurrenciaRetenida(pago, dayInZone(f.date, cal.tz), cal) : null;
      if (dia && pasados.has(dia)) await p.rpc("web_discard_linked_draft", { p_sync_id: f.sync_id, p_occurrence: null, p_payment: null, p_row_hlc: p.reloj.siguiente() });
    }
  } catch (err) {
    console.error(JSON.stringify({ evento: "web_pendientes_del_vinculo", error: err instanceof Error ? err.name : "desconocido" }));
  }
}

export const VER_RECURRENTE: RutaDeEscritura = { escribir: ver };
export const RECURRENTE_DESDE_REGISTRO: RutaDeEscritura = { escribir: crear };
export const VINCULAR_A_PAGO: RutaDeEscritura = { escribir: vincular };
