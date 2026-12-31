/**
 * Cuotas de Planificación: las compras con tarjeta, los préstamos del banco y las ventas (lote 5 de la auditoría del
 * 16-dic-2026). Aquí se lee; los números son de `cuotasCalculo.ts` y `ventasCuotas.ts`.
 *
 * Una compra en cuotas es un gasto de una tarjeta con `installment_*`. Un préstamo y una venta son pagos planificados, con
 * `loan_*` y `sale_*`; lo cobrado de una venta son los registros enlazados a ella.
 *
 * Cada parte se lee aparte y la que falla llega en `null`: si a la nube le falta una columna o un permiso, las demás salen.
 * Solo si fallan las tres se contesta un error.
 */
import { COLUMNS, NOT_DELETED, type YalaReader } from "../../../../shared-core/src/data";
import { resolveLines, lineNode } from "../../../../shared-core/src/logic/accountLines";
import { addMonths, dayInZone, monthStart, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { paymentDatesInMonth, skipKey, skippedKeys, type ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { num } from "../../../../shared-core/src/logic/types";
import { firstWeekday, loadLookup, loadPrefs, zoneNotice, zoneOf, type ToolContext } from "../../../../shared-core/src/toolCore";
import { chargeKey, paidCharges, type LinkedTx } from "../paid";
import { NOMBRES_SEMILLA } from "../semillaCategorias";
import {
  avanceDePrestamo,
  calendarioDePrestamo,
  datosDePrestamo,
  fechaDeCuota,
  numeroDeCuota,
  otrosCargos,
  pagoAbierto,
  resumenDeCompras,
  sumar,
  tcea,
  terminos,
  type CompraLeida,
  type Compras,
  type DiasTarjeta,
  type Prestamo,
} from "./cuotasCalculo";
import { conAdelantadas } from "./registros";
import { saldoDeTarjeta, type FilaDeSaldo } from "./saldoEnCuotas";
import { modoDe, resumenDeVentas, type VentaLeida, type Ventas } from "./ventasCuotas";

export interface Cuotas {
  hoy: Day;
  /** `null`: esa parte no se pudo leer. */
  compras: Compras | null;
  prestamos: Prestamo[] | null;
  ventas: Ventas | null;
  /** Las tarjetas de crédito, para crear y editar compras en cuotas desde la web. `null`: no se pudieron leer. */
  tarjetas: TarjetaDeCuotas[] | null;
  /** «Préstamos y créditos»: la categoría que se propone en un préstamo nuevo. */
  subcategoria_prestamos: string | null;
  avisos: string[];
  incompleto: boolean;
}

type Numero = number | string | null;

/** Una tarjeta de crédito que se puede elegir: sus días de corte y de pago dan la primera cuota. */
export interface TarjetaDeCuotas {
  id: string;
  nombre: string;
  divisa: string;
  corte: number | null;
  pago: number | null;
  /** Archivada o de sistema: no se ofrece para una compra nueva, pero sirve para editar las que ya tiene. */
  oculta: boolean;
  /**
   * Su saldo inicial (negativo: lo que debes) y lo que ya va en cuotas de él, en positivo. `null`: no se pudo leer o hay más de uno.
   */
  saldo: { importe: number; en_cuotas: number } | null;
}

interface CompraRow {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: Numero;
  note: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  account_ref: string | null;
  installment_count: number | null;
  installment_annual_rate: Numero;
  installment_first_due_date: string | null;
  /** web8_02 (YAL-598): cuántas de las últimas se adelantaron. Falta mientras la nube no tenga la columna. */
  installment_prepaid_count?: number | null;
  balance_adjustment_type: string | null;
}

interface PrestamoRow extends ScheduleRow {
  loan_principal: Numero;
  loan_annual_rate: Numero;
  loan_installment_count: number | null;
  loan_first_due_date: string | null;
}

interface VentaRow {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  account_ref: string | null;
  subcategory_ref: string | null;
  created_at: string | null;
  sale_total: Numero;
  sale_installment_count: number | null;
  sale_first_due_date: string | null;
  sale_counts_as: string | null;
  sale_person_zone_id: string | null;
}

interface Enlazado extends LinkedTx {
  amount: Numero;
}

/** El tipo de una tarjeta de crédito, como lo guarda la app (`AccountType.creditCard`). */
const TARJETA = "Tarjeta de crédito";
const POR_ID: [string, string] = ["order", "sync_id.asc"];

interface Contexto {
  reader: YalaReader;
  lookup: Lookup;
  hoy: Day;
  tz: string;
  primerDia: 1 | 2;
}

interface Parte<T> {
  valor: T;
  cortado: boolean;
}

const diaDe = (v: string | null, tz: string): Day | null => (v ? dayInZone(v, tz) : null);
const nombreDe = (filas: Map<string, { name: string | null }>, id: string | null) => (id ? filas.get(id)?.name?.trim() || null : null);

// ─── Compras ───────────────────────────────────────────────────────────────────────────────────────────────────

/** Los días de corte y de pago de cada tarjeta. Una línea en otra divisa usa los de su principal, que es quien los guarda. */
export async function diasDeTarjetas({ reader, lookup }: Pick<Contexto, "reader" | "lookup">): Promise<(cuenta: string) => DiasTarjeta> {
  const { rows } = await reader.all<{ sync_id: string; credit_card_statement_day: number | null; credit_card_payment_day: number | null }>("accounts", [
    ["select", "sync_id,credit_card_statement_day,credit_card_payment_day"],
    NOT_DELETED,
    ["or", "(credit_card_statement_day.not.is.null,credit_card_payment_day.not.is.null)"],
    POR_ID,
  ]);
  const dias = new Map(rows.map((r) => [r.sync_id.toLowerCase(), r]));
  const roles = resolveLines([...lookup.accounts.values()].map(lineNode));
  return (cuenta) => {
    const id = cuenta.toLowerCase();
    const rol = roles.get(id);
    const d = dias.get(rol?.kind === "line" ? rol.principalId : id);
    return { corte: d?.credit_card_statement_day ?? null, pago: d?.credit_card_payment_day ?? null };
  };
}

/**
 * El pago abierto de cada tarjeta. Lo usa también «Adelantar cuotas» (`escrituraCuotas.ts`): las que se pueden adelantar se
 * cuentan desde este pago.
 */
export async function pagosAbiertos({ reader, lookup, hoy }: Pick<Contexto, "reader" | "lookup" | "hoy">): Promise<(cuenta: string) => Day | null> {
  // Sin estos días las compras salen igual, contadas por el mes de hoy, como una tarjeta sin día de corte.
  const dias = await diasDeTarjetas({ reader, lookup }).catch(() => () => ({ corte: null, pago: null }));
  return (cuenta) => {
    const d = dias(cuenta);
    return pagoAbierto(d.corte, d.pago, hoy);
  };
}

const COLS_COMPRA = "sync_id,date,local_day,amount,note,category_ref,subcategory_ref,account_ref,installment_count,installment_annual_rate,installment_first_due_date,balance_adjustment_type";

/**
 * Las compras en cuotas, con cuántas se adelantaron. Mientras la nube no tenga `installment_prepaid_count` (web8_02 sin
 * aplicar), se leen sin ella: salen como sin adelanto, igual que antes. Otro fallo sale como fallo.
 */
function filasDeCompras(reader: YalaReader) {
  return conAdelantadas((extra) =>
    reader.all<CompraRow>("tx_items", [["select", COLS_COMPRA + extra], NOT_DELETED, ["installment_count", "not.is.null"], POR_ID]),
  );
}

async function leerCompras(c: Contexto): Promise<Parte<Compras>> {
  const { reader, lookup, tz, hoy } = c;
  const [{ rows, truncated }, abierto] = await Promise.all([filasDeCompras(reader), pagosAbiertos(c)]);
  const compras = rows.flatMap((r): CompraLeida[] => {
    const cuenta = r.account_ref ? lookup.accounts.get(r.account_ref) : undefined;
    const t = terminos(num(r.amount), r.installment_count, num(r.installment_annual_rate), diaDe(r.installment_first_due_date, tz), r.installment_prepaid_count ?? null);
    if (cuenta?.type !== TARJETA || !t) return [];
    return [{
      id: r.sync_id,
      titulo: r.note?.trim() || nombreDe(lookup.subcategories, r.subcategory_ref) || nombreDe(lookup.categories, r.category_ref),
      tarjetaId: cuenta.sync_id,
      tarjeta: cuenta.name?.trim() ?? "",
      divisa: cuenta.currency_code ?? "",
      fecha: txDay(r, tz) ?? hoy,
      orden: r.date ?? "",
      terminos: t,
      pagoAbierto: abierto(cuenta.sync_id),
      parte: r.balance_adjustment_type !== null && r.balance_adjustment_type !== undefined,
    }];
  });
  return { valor: resumenDeCompras(compras, hoy), cortado: truncated };
}

// ─── Los registros enlazados a un pago ─────────────────────────────────────────────────────────────────────────

/** De cuántos en cuántos se piden: un identificador ocupa 37 letras de la dirección. */
const IDS_POR_LECTURA = 100;

async function enlazados(reader: YalaReader, pagos: readonly { sync_id: string }[]): Promise<{ rows: Enlazado[]; truncated: boolean }> {
  const lotes: string[] = [];
  for (let i = 0; i < pagos.length; i += IDS_POR_LECTURA) lotes.push(pagos.slice(i, i + IDS_POR_LECTURA).map((p) => p.sync_id).join(","));
  const leidos = await Promise.all(
    lotes.map((ids) =>
      reader.all<Enlazado>("tx_items", [["select", "scheduled_payment_ref,date,local_day,amount"], NOT_DELETED, ["scheduled_payment_ref", `in.(${ids})`], POR_ID]),
    ),
  );
  return { rows: leidos.flatMap((l) => l.rows), truncated: leidos.some((l) => l.truncated) };
}

// ─── Préstamos ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Cuántos meses se miran desde la próxima fecha (`ScheduledPaymentDetailLogic.nextDate`). */
const MESES_POR_DELANTE = 13;

/** La próxima fecha que toca de verdad: la primera desde la guardada que no se saltó ni se pagó. */
function proximaFecha(p: PrestamoRow, guardada: Day, pagos: LinkedTx[], { tz, primerDia, hoy }: Contexto): Day {
  const meses = Array.from({ length: MESES_POR_DELANTE + 1 }, (_, i) => addMonths(monthStart(guardada), i));
  const pagadas = paidCharges([p], pagos, meses, tz, primerDia);
  const saltadas = skippedKeys(p);
  const libre = meses
    .flatMap((m) => paymentDatesInMonth(p, m, tz, primerDia, hoy))
    .find((d) => d >= guardada && !saltadas.has(skipKey(d, tz)) && !pagadas.has(chargeKey(p.sync_id, d)));
  return libre ?? guardada;
}

function prestamo(p: PrestamoRow, pagos: LinkedTx[], c: Contexto): Prestamo | null {
  const { tz, lookup } = c;
  const d = datosDePrestamo(num(p.loan_principal), num(p.loan_annual_rate), p.loan_installment_count, diaDe(p.loan_first_due_date, tz), num(p.amount) ?? 0);
  const guardada = diaDe(p.next_due_date, tz);
  const avance = d && guardada ? avanceDePrestamo(d, guardada) : null;
  if (!d || !guardada || !avance) return null;
  const calendario = calendarioDePrestamo(d);
  const termina = fechaDeCuota(d.cuotas, d.primerVencimiento);
  const fin = diaDe(p.end_date, tz);
  const terminado = avance.actual === null || (p.is_active === false && fin !== null && guardada > fin);
  const fecha = terminado ? null : proximaFecha(p, guardada, pagos, c);
  const cargos = otrosCargos(d);
  return {
    ...avance,
    id: p.sync_id,
    nombre: p.name?.trim() ?? "",
    divisa: p.currency_code ?? "",
    monto: d.monto,
    cuotas: d.cuotas,
    tea: d.tea,
    cuota: d.cuotaPagada,
    otros_cargos: cargos,
    tcea: cargos !== 0 ? tcea(d.monto, d.cuotaPagada, d.cuotas) : null,
    cuenta: nombreDe(lookup.accounts, p.account_ref),
    estado: terminado ? "terminado" : p.is_active === false ? "pausado" : "activo",
    proxima: fecha ? { fecha, numero: numeroDeCuota({ primerPago: d.primerVencimiento, cuotas: d.cuotas }, fecha) ?? avance.actual ?? d.cuotas } : null,
    pagado: sumar(calendario.slice(0, avance.pagadas).map((f) => f.pago)),
    termina,
    terminado: terminado ? (diaDe(p.last_paid_date, tz) ?? termina) : null,
    calendario,
    cuenta_id: p.account_ref?.toLowerCase() ?? null,
    subcategoria: p.subcategory_ref?.toLowerCase() ?? null,
    primera: d.primerVencimiento,
    dia_de_pago: p.day_of_month ?? Number(d.primerVencimiento.slice(8)),
    guardada,
  };
}

async function leerPrestamos(c: Contexto): Promise<Parte<Prestamo[]>> {
  const { rows, truncated } = await c.reader.all<PrestamoRow>("scheduled_payments", [
    ["select", `${COLUMNS.scheduledCalendar},loan_principal,loan_annual_rate,loan_installment_count,loan_first_due_date`],
    NOT_DELETED,
    ["loan_principal", "not.is.null"],
    POR_ID,
  ]);
  // Sin los registros enlazados, la próxima cuota es la que guardó la app.
  const pagos = await enlazados(c.reader, rows).catch(() => ({ rows: [] as Enlazado[], truncated: false }));
  const prestamos = rows.map((p) => prestamo(p, pagos.rows, c)).filter((p) => p !== null);
  // Los que siguen, por su próxima cuota; los terminados, al final, el más reciente primero.
  prestamos.sort((a, b) => {
    if (a.proxima && b.proxima) return a.proxima.fecha.localeCompare(b.proxima.fecha) || a.id.localeCompare(b.id);
    if (!a.proxima && !b.proxima) return (b.terminado ?? "").localeCompare(a.terminado ?? "") || a.id.localeCompare(b.id);
    return a.proxima ? -1 : 1;
  });
  return { valor: prestamos, cortado: truncated || pagos.truncated };
}

// ─── Ventas ────────────────────────────────────────────────────────────────────────────────────────────────────

async function leerVentas({ reader, lookup, tz, hoy }: Pick<Contexto, "reader" | "lookup" | "tz" | "hoy">): Promise<Parte<Ventas>> {
  const { rows, truncated } = await reader.all<VentaRow>("scheduled_payments", [
    ["select", "sync_id,name,currency_code,account_ref,subcategory_ref,created_at,sale_total,sale_installment_count,sale_first_due_date,sale_counts_as,sale_person_zone_id"],
    NOT_DELETED,
    ["sale_total", "not.is.null"],
    ["order", "created_at.asc,sync_id.asc"],
  ]);
  const cobros = await enlazados(reader, rows);
  const cobrado = new Map<string, number[]>();
  for (const r of cobros.rows) {
    const id = r.scheduled_payment_ref!.toLowerCase();
    cobrado.set(id, [...(cobrado.get(id) ?? []), Math.max(0, num(r.amount) ?? 0)]);
  }
  const ventas = rows.flatMap((r): VentaLeida[] => {
    const total = num(r.sale_total) ?? 0;
    const cuotas = r.sale_installment_count ?? 0;
    const primera = diaDe(r.sale_first_due_date, tz);
    if (total <= 0 || cuotas <= 0 || !primera) return [];
    return [{
      id: r.sync_id,
      titulo: r.name?.trim() ?? "",
      divisa: r.currency_code ?? "",
      total,
      cuotas,
      primera,
      cobrado: sumar(cobrado.get(r.sync_id.toLowerCase()) ?? []),
      modo: modoDe(r.sale_counts_as),
      persona: r.sale_person_zone_id,
      cuenta: nombreDe(lookup.accounts, r.account_ref),
      cuenta_id: r.account_ref?.toLowerCase() ?? null,
      subcategoria: r.subcategory_ref?.toLowerCase() ?? null,
      vendida: diaDe(r.created_at, tz),
    }];
  });
  return { valor: resumenDeVentas(ventas, hoy), cortado: truncated || cobros.truncated };
}

/**
 * Solo las ventas, para la ficha de una persona y para Planificados. `null`: no se pudieron leer, y lo demás de esas pantallas
 * sale igual.
 */
export async function soloVentas(ctx: ToolContext): Promise<Ventas | null> {
  try {
    const prefsP = loadPrefs(ctx);
    prefsP.catch(() => undefined);
    const [zona, lookup] = await Promise.all([zoneOf(ctx, {}, prefsP), loadLookup(ctx)]);
    return (await leerVentas({ reader: ctx.reader, lookup, tz: zona.tz, hoy: dayInZone(ctx.now, zona.tz) })).valor;
  } catch (e) {
    console.error(JSON.stringify({ evento: "web_ventas", error: String(e).slice(0, 120) }));
    return null;
  }
}

// ─── Las tarjetas ──────────────────────────────────────────────────────────────────────────────────────────────

interface TarjetaRow {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  type: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
  credit_card_statement_day: number | null;
  credit_card_payment_day: number | null;
}

/** El saldo inicial de cada tarjeta y lo que va en cuotas de él, con lo que otro teléfono dejó por descontar. */
async function saldosDe(reader: YalaReader, tarjetas: readonly string[]): Promise<Map<string, NonNullable<TarjetaDeCuotas["saldo"]>>> {
  if (tarjetas.length === 0) return new Map();
  const { rows } = await reader.all<FilaDeSaldo & { account_ref: string }>("tx_items", [
    ["select", "sync_id,account_ref,amount,currency_code,balance_adjustment_type,installment_count,meta_ref,created_at"],
    NOT_DELETED,
    ["account_ref", `in.(${tarjetas.join(",")})`],
    ["balance_adjustment_type", "in.(initial_balance,adjustment)"],
    POR_ID,
  ]);
  return new Map(
    tarjetas.flatMap((id) => {
      const s = saldoDeTarjeta(rows.filter((r) => r.account_ref.toLowerCase() === id), id);
      return s ? [[id, { importe: s.centavos / 100, en_cuotas: Math.abs(sumar(s.partes.map((p) => num(p.amount) ?? 0))) }]] : [];
    }),
  );
}

/** Las tarjetas de crédito (`CompraEnCuotasService.tarjetas`), por nombre. Usan sus propios días, como el formulario de la app. */
async function leerTarjetas({ reader }: Contexto): Promise<TarjetaDeCuotas[]> {
  const { rows } = await reader.all<TarjetaRow>("accounts", [
    ["select", "sync_id,name,currency_code,type,is_archived,is_system_account,credit_card_statement_day,credit_card_payment_day"],
    NOT_DELETED,
    ["type", `eq.${TARJETA}`],
    POR_ID,
  ]);
  const saldos = await saldosDe(reader, rows.map((r) => r.sync_id.toLowerCase())).catch(() => null);
  return rows
    .map((r) => ({
      id: r.sync_id.toLowerCase(),
      nombre: r.name?.trim() ?? "",
      divisa: (r.currency_code ?? "").toUpperCase(),
      corte: r.credit_card_statement_day ?? null,
      pago: r.credit_card_payment_day ?? null,
      oculta: r.is_archived === true || r.is_system_account === true,
      saldo: saldos?.get(r.sync_id.toLowerCase()) ?? null,
    }))
    .sort((a, b) => a.nombre.toLowerCase().localeCompare(b.nombre.toLowerCase()) || a.id.localeCompare(b.id));
}

/** «Préstamos y créditos», la categoría que se propone en uno nuevo (`AsistentePrestamoCreador.subcategoriaDePrestamos`). */
export function subcategoriaDePrestamos(lookup: Pick<Lookup, "subcategories" | "categories">): string | null {
  const nombres = new Set(Object.values(NOMBRES_SEMILLA).map((n) => n["subcategory.loans"]));
  const suya = [...lookup.subcategories.values()].find((s) => nombres.has(s.name ?? "") && s.category_ref && lookup.categories.get(s.category_ref)?.is_income === false);
  return suya?.sync_id.toLowerCase() ?? null;
}

// ─── Todo junto ────────────────────────────────────────────────────────────────────────────────────────────────

export async function cuotas(ctx: ToolContext): Promise<Cuotas> {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const [zona, prefs, lookup] = await Promise.all([zoneOf(ctx, {}, prefsP), prefsP, loadLookup(ctx)]);
  const c: Contexto = { reader: ctx.reader, lookup, hoy: dayInZone(ctx.now, zona.tz), tz: zona.tz, primerDia: firstWeekday(prefs, {}) };
  const tarjetasP = leerTarjetas(c);
  tarjetasP.catch(() => undefined);
  const partes = await Promise.allSettled([leerCompras(c), leerPrestamos(c), leerVentas(c)] as const);
  const tarjetas = await tarjetasP.catch((e: unknown) => {
    console.error(JSON.stringify({ evento: "web_cuotas_tarjetas", error: String(e).slice(0, 120) }));
    return null;
  });
  const [compras, prestamos, ventas] = partes;
  if (compras.status === "rejected" && prestamos.status === "rejected" && ventas.status === "rejected") throw compras.reason;
  for (const p of partes) if (p.status === "rejected") console.error(JSON.stringify({ evento: "web_cuotas_parte", error: String(p.reason).slice(0, 120) }));
  return {
    hoy: c.hoy,
    compras: compras.status === "fulfilled" ? compras.value.valor : null,
    prestamos: prestamos.status === "fulfilled" ? prestamos.value.valor : null,
    ventas: ventas.status === "fulfilled" ? ventas.value.valor : null,
    tarjetas,
    subcategoria_prestamos: subcategoriaDePrestamos(lookup),
    avisos: zoneNotice(zona),
    incompleto: partes.some((p) => p.status === "fulfilled" && p.value.cortado),
  };
}
