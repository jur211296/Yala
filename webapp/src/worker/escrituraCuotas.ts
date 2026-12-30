/**
 * Paridad de Yala web con iOS, parte 6 de 9: crear, editar y quitar las cuotas de una compra con tarjeta de crédito,
 * directo en la nube personal. Port de `CompraEnCuotasService` (`Yala/App/Logic/Cuotas24`).
 *
 * Una compra en cuotas es UN gasto de la tarjeta, entero, en la fecha de la compra, que además dice en cuántas cuotas se
 * paga (`installment_count`), su TEA (`installment_annual_rate`, en fracción; `null` sin intereses) y el día de pago de la
 * tarjeta con la primera cuota (`installment_first_due_date`, el inicio de ese día en tu zona). Las cuotas no crean otros
 * registros ni pagos planificados: solo cambian cómo la tarjeta factura la compra. Los intereses de cada corte los
 * apunta el iPhone al bajar el cambio (`InteresCuotasService.reconciliar` corre en cada arranque).
 *
 * - `POST /api/cuotas/guardar` sin `id` crea la compra (`CompraEnCuotasService.crear`): descripción, monto, tarjeta,
 *   fecha, subcategoría, cuotas, TEA y meses de gracia. Con `id` cambia sus cuotas, su TEA y su gracia («Editar cuotas»):
 *   la base de la primera cuota se lee de lo guardado (`baseGuardada`) y, si la gracia no cambia, la primera cuota se
 *   queda donde estaba.
 * - `POST /api/cuotas/cerrar` quita las cuotas («Quitar las cuotas», `CompraEnCuotasService.quitar`): la compra vuelve
 *   a ser un gasto normal de la tarjeta y se factura entera en su corte. Las tres columnas, a `null`, y el adelanto
 *   también si lo tenía.
 * - `POST /api/cuotas/adelantar` adelanta `cuotas` de las que faltan («Adelantar cuotas», `CompraEnCuotasService.adelantar`,
 *   YAL-606): paga ya las ÚLTIMAS y el plan termina antes. Se cuentan desde el pago abierto de la tarjeta, como el
 *   iPhone, y se escribe por `web_adelantar_cuotas` (web8_02) el TOTAL adelantado: reintentar no adelanta dos veces.
 *
 * Fuera, como en la app: una parte del saldo inicial de la tarjeta (lleva `balance_adjustment_type`), que se edita y se
 * devuelve con lo suyo; un gasto de grupo y una transferencia.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { loadLookup, loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import { claveDe, contexto, grupoMoney, instanteDe, KNOWN_CURRENCIES } from "./escrituraMovimientos";
import { IMPORTE_MAX, NOTA_MAX } from "./topes";
import { pagosAbiertos } from "./lecturas/cuotas";
import { adelanto, baseGuardada, CUOTAS_MAX_ALTA, CUOTAS_MIN_ALTA, GRACIA_MAX, primeraCuota, terminos, type DiasTarjeta } from "./lecturas/cuotasCalculo";
import { conAdelantadas } from "./lecturas/registros";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
/** Una TEA de más de 1000 % no es de una tarjeta: es un error al escribirla. */
export const TEA_MAX = 10;
/** El tipo de una tarjeta de crédito, como lo guarda la app (`AccountType.creditCard`). */
export const TARJETA = "Tarjeta de crédito";

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);

/** Lo que se elige de las cuotas, al crear y al editar. */
export interface Elegidas {
  cuotas: number;
  /** En fracción; 0 sin intereses. */
  tea: number;
  gracia: number;
}

/** Cuotas, TEA y gracia. `graciaMax`: al editar, también la que ya traía lo guardado. */
export function leerElegidas(b: Record<string, unknown>, graciaMax = GRACIA_MAX): { ok: true; value: Elegidas } | Fallo {
  const cuotas = b.cuotas;
  if (typeof cuotas !== "number" || !Number.isInteger(cuotas) || cuotas < CUOTAS_MIN_ALTA || cuotas > CUOTAS_MAX_ALTA) return entrada("cuotas");
  const tea = b.tea === undefined || b.tea === null ? 0 : b.tea;
  if (typeof tea !== "number" || !Number.isFinite(tea) || tea < 0 || tea > TEA_MAX) return entrada("tea");
  const gracia = b.gracia === undefined || b.gracia === null ? 0 : b.gracia;
  if (typeof gracia !== "number" || !Number.isInteger(gracia) || gracia < 0 || gracia > graciaMax) return entrada("gracia");
  // La TEA se guarda con 8 decimales: 45,5 % es 0,455.
  return { ok: true, value: { cuotas, tea: Math.round(tea * 1e8) / 1e8, gracia } };
}

/** Las tres columnas de las cuotas. Sin intereses, la TEA va vacía, como la app. */
export function columnasDeCuotas(e: Elegidas, primerPago: Day, tz: string): Record<string, unknown> {
  return {
    installment_count: e.cuotas,
    installment_annual_rate: e.tea > 0 ? e.tea : null,
    installment_first_due_date: zonedDayStartUtc(primerPago, tz).toISOString(),
  };
}

export interface TarjetaFila {
  sync_id: string;
  currency_code: string | null;
  type: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
  credit_card_statement_day: number | null;
  credit_card_payment_day: number | null;
}

export async function leerTarjeta(ctx: ToolContext, id: string): Promise<TarjetaFila | null> {
  const [fila] = await ctx.reader.one<TarjetaFila>(
    "accounts",
    [["select", "sync_id,currency_code,type,is_archived,is_system_account,credit_card_statement_day,credit_card_payment_day"], NOT_DELETED, ["sync_id", `eq.${id}`]],
    1,
  );
  return fila ?? null;
}

export const diasDe = (t: TarjetaFila): DiasTarjeta => ({ corte: t.credit_card_statement_day ?? null, pago: t.credit_card_payment_day ?? null });

// ─── Crear ─────────────────────────────────────────────────────────────────────────────────────────────────────

async function crear(p: PeticionDeEscritura, b: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const nota = typeof b.nota === "string" ? b.nota.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim() : b.nota === undefined || b.nota === null ? "" : null;
  if (nota === null || nota.length > NOTA_MAX) return entrada("nota");
  const monto = typeof b.monto === "number" && Number.isFinite(b.monto) ? Math.round(b.monto * 100) / 100 : Number.NaN;
  if (!(monto > 0 && monto <= IMPORTE_MAX)) return entrada("monto");
  const tarjetaId = uuid(b.tarjeta);
  if (!tarjetaId) return entrada("tarjeta");
  const subcategoria = uuid(b.subcategoria);
  if (!subcategoria) return entrada("subcategoria");
  const fecha = typeof b.fecha === "string" && DAY_RE.test(b.fecha) ? (b.fecha as Day) : null;
  const t = fecha ? new Date(`${fecha}T00:00:00Z`) : null;
  if (!fecha || !t || Number.isNaN(t.getTime()) || t.toISOString().slice(0, 10) !== fecha) return entrada("fecha");
  const elegidas = leerElegidas(b);
  if (!elegidas.ok) return elegidas;

  const ctx = p.lector;
  const tarjeta = await leerTarjeta(ctx, tarjetaId);
  // Como `CompraEnCuotasService.tarjetas`: solo de crédito, sin archivadas ni cuentas de sistema.
  if (!tarjeta || tarjeta.type !== TARJETA || tarjeta.is_archived === true || tarjeta.is_system_account === true) return entrada("tarjeta");
  const divisa = (tarjeta.currency_code ?? "").toUpperCase();
  if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
  const c = await contexto(ctx, p.nowMs, [divisa]);
  // El selector de la app no deja una fecha futura; tampoco una de hace más de 10 años.
  if (fecha > c.hoy || fecha < addDays(c.hoy, -3650)) return entrada("fecha");
  const [sub] = await ctx.reader.one<{ sync_id: string; category_ref: string | null }>(
    "subcategories",
    [["select", "sync_id,category_ref"], NOT_DELETED, ["sync_id", `eq.${subcategoria}`]],
    1,
  );
  const [cat] = sub?.category_ref
    ? await ctx.reader.one<{ sync_id: string; is_income: boolean | null }>("categories", [["select", "sync_id,is_income"], NOT_DELETED, ["sync_id", `eq.${sub.category_ref}`]], 1)
    : [];
  if (!sub?.category_ref || !cat || cat.is_income === true) return entrada("subcategoria");

  const instante = instanteDe(fecha, c, p.nowMs);
  const book = await loadRates(ctx, claveDe(instante));
  const primerPago = primeraCuota(fecha, diasDe(tarjeta), elegidas.value.gracia);
  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: fecha,
    ...grupoMoney(-monto, divisa, c.preferida, instante, book),
    currency_code: divisa,
    note: nota || null,
    category_ref: sub.category_ref.toLowerCase(),
    subcategory_ref: subcategoria,
    account_ref: tarjetaId,
    ...columnasDeCuotas(elegidas.value, primerPago, c.tz),
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  const id = crypto.randomUUID();
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 201, body: { id, creada: true, primer_pago: primerPago } };
}

// ─── Editar y quitar ───────────────────────────────────────────────────────────────────────────────────────────

interface CompraFila {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  account_ref: string | null;
  installment_count: number | null;
  installment_annual_rate: number | string | null;
  installment_first_due_date: string | null;
  balance_adjustment_type: string | null;
  transfer_pair_id: string | null;
  split_expense_id: string | null;
  split_settlement_id: string | null;
  split_group_zone_id: string | null;
  /** web8_02: falta mientras la nube no tenga la columna. */
  installment_prepaid_count?: number | null;
}

const COLS_COMPRA =
  "sync_id,date,local_day,amount,account_ref,installment_count,installment_annual_rate,installment_first_due_date,balance_adjustment_type,transfer_pair_id,split_expense_id,split_settlement_id,split_group_zone_id";

/** La compra en cuotas que se va a tocar, con su tarjeta; o por qué no se puede. */
async function compraEditable(ctx: ToolContext, id: string): Promise<{ ok: true; fila: CompraFila; tarjeta: TarjetaFila } | Fallo> {
  const leer = (extra: string) => ctx.reader.one<CompraFila>("tx_items", [["select", COLS_COMPRA + extra], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  // Sin la columna del adelanto (web8_02 sin aplicar) se lee sin ella: editar y quitar siguen como antes. Un corte sale
  // como error: seguir con 0 adelantadas guardaría un total menor que el real.
  const [fila] = await conAdelantadas(leer);
  if (!fila) return { ok: false, error: "not_found" };
  if (fila.split_expense_id || fila.split_settlement_id || fila.split_group_zone_id || fila.transfer_pair_id || fila.balance_adjustment_type) {
    return { ok: false, error: "not_allowed" };
  }
  if (fila.installment_count === null || fila.installment_count === undefined || !fila.installment_first_due_date) return { ok: false, error: "not_allowed" };
  const tarjeta = fila.account_ref ? await leerTarjeta(ctx, fila.account_ref.toLowerCase()) : null;
  if (!tarjeta || tarjeta.type !== TARJETA || (num(fila.amount) ?? 0) >= 0) return { ok: false, error: "not_allowed" };
  return { ok: true, fila, tarjeta };
}

async function editar(p: PeticionDeEscritura, id: string, b: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const ctx = p.lector;
  const leida = await compraEditable(ctx, id);
  if (!leida.ok) return leida;
  const { fila, tarjeta } = leida;
  const c = await contexto(ctx, p.nowMs, [tarjeta.currency_code]);
  const compra = (fila.local_day?.slice(0, 10) ?? (fila.date ? dayInZone(fila.date, c.tz) : c.hoy)) as Day;
  const guardado = dayInZone(fila.installment_first_due_date!, c.tz);
  const dias = diasDe(tarjeta);
  const base = baseGuardada(guardado, compra, c.hoy, dias);
  const elegidas = leerElegidas(b, Math.max(GRACIA_MAX, base.gracia));
  if (!elegidas.ok) return elegidas;
  const e = elegidas.value;
  // Con la misma gracia, la primera cuota se queda donde estaba: guardar sin tocarla no la mueve (card YAL-389).
  const primerPago = e.gracia === base.gracia ? guardado : primeraCuota(compra, dias, e.gracia, { hoy: c.hoy, base: base.base });
  const plano: Record<string, unknown> = {};
  if (fila.installment_count !== e.cuotas) plano.installment_count = e.cuotas;
  const teaAntes = Math.max(0, num(fila.installment_annual_rate) ?? 0);
  if (Math.abs(teaAntes - e.tea) > 1e-9) plano.installment_annual_rate = e.tea > 0 ? e.tea : null;
  if (primerPago !== guardado) plano.installment_first_due_date = zonedDayStartUtc(primerPago, c.tz).toISOString();
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true, primer_pago: guardado } };
  const paquete = empaquetar("tx_items", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, primer_pago: primerPago } };
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  if (!p.cuerpo || typeof p.cuerpo !== "object" || Array.isArray(p.cuerpo)) return entrada("cuerpo");
  const b = p.cuerpo as Record<string, unknown>;
  if (b.id === undefined || b.id === null) return crear(p, b);
  const id = uuid(b.id);
  if (!id) return entrada("id");
  return editar(p, id, b);
}

async function cerrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  const leida = await compraEditable(p.lector, id);
  if (!leida.ok) return leida;
  // Como `CompraEnCuotasService.quitar`, el adelanto se va con las cuotas. Solo viaja si lo tenía: sin él, la escritura
  // es la de siempre aunque la nube aún no tenga la columna.
  const conAdelanto = (leida.fila.installment_prepaid_count ?? 0) !== 0;
  const paquete = empaquetar("tx_items", {
    installment_count: null,
    installment_annual_rate: null,
    installment_first_due_date: null,
    ...(conAdelanto ? { installment_prepaid_count: null } : {}),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, quitada: true } };
}

// ─── Adelantar ─────────────────────────────────────────────────────────────────────────────────────────────────

async function adelantar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as { id?: unknown; cuotas?: unknown } | null;
  const id = uuid(b?.id);
  if (!id) return entrada("id");
  const n = b?.cuotas;
  if (typeof n !== "number" || !Number.isInteger(n) || n < 1) return entrada("cuotas");
  const ctx = p.lector;
  const leida = await compraEditable(ctx, id);
  if (!leida.ok) return leida;
  const { fila, tarjeta } = leida;
  const [c, lookup] = await Promise.all([contexto(ctx, p.nowMs, [tarjeta.currency_code]), loadLookup(ctx)]);
  const t = terminos(
    num(fila.amount),
    fila.installment_count,
    num(fila.installment_annual_rate),
    dayInZone(fila.installment_first_due_date!, c.tz),
    fila.installment_prepaid_count ?? null,
  );
  if (!t) return { ok: false, error: "not_allowed" };
  // Las que se pueden adelantar se cuentan desde el pago abierto de la tarjeta, como en la lectura y en el iPhone.
  const abierto = await pagosAbiertos({ reader: ctx.reader, lookup, hoy: c.hoy });
  const simulado = adelanto(t, n, abierto(tarjeta.sync_id) ?? c.hoy);
  if (!simulado) return entrada("cuotas");
  const total = (t.adelantadas ?? 0) + n;
  const r = await p.rpc("web_adelantar_cuotas", { p_sync_id: id, p_prepaid_count: total, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, adelantadas: total, pagas_ahora: simulado.pagas_ahora, quedan: simulado.quedan } };
}

export const GUARDAR_CUOTAS: RutaDeEscritura = { escribir: guardar };
export const CERRAR_CUOTAS: RutaDeEscritura = { escribir: cerrar };
export const ADELANTAR_CUOTAS: RutaDeEscritura = { escribir: adelantar };
