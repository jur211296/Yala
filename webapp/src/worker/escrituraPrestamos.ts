/**
 * Los préstamos del banco desde la web (YAL-856): crear y editar uno, terminarlo antes y eliminarlo. Port de `savePrestamo`
 * (`ScheduledPaymentEditorView`), `AsistentePrestamoCreador` y `PrestamoTerminarService`; las cuentas son de
 * `lecturas/cuotasCalculo.ts`.
 *
 * Un préstamo es un pago planificado de gasto, mensual, con `loan_*`: `amount` es la cuota que se paga y `next_due_date` dice
 * cuántas van pagadas.
 *
 * - `POST /api/prestamos/guardar {id?, nombre, monto, tea, cuotas, dia, primera, pagadas, cuota, cuenta, subcategoria,
 *   desembolso?: {fecha, nota}, visto?}`: sin `id`, crea. `tea` es una fracción (0 = sin intereses); `cuota`, la del banco, o
 *   `null` si es la calculada. El logo, la nota y las etiquetas que tenga no se tocan.
 * - `POST /api/prestamos/terminar {id, visto, nota}`: apunta hoy un gasto por lo que debes y lo da por terminado.
 * - `POST /api/prestamos/borrar {id}`: sus registros se quedan (decisión de Jürgen del 29-dic-2026).
 *
 * `visto` es la próxima fecha que enseñaba la página (`Prestamo.guardada`): si mientras tanto se pagó una cuota, `conflicto`.
 * Guardar y terminar escriben por web9_17, cada una entera o nada; sin ella, `escritura_apagada`.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { convertOn } from "../../../shared-core/src/logic/fx";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { claveDe, contexto, grupoMoney, instanteDe, KNOWN_CURRENCIES, leerSubcategoria } from "./escrituraMovimientos";
import { NOMBRE_MAX, NOTA_MAX } from "./topes";
import { llevarALaBandeja } from "./escrituraPagos";
import { empaquetar } from "./escrituraPersonal";
import { BORRAR_PAGO } from "./escrituraPlanificacion";
import { borradorPorId } from "./lecturas/bandeja";
import { fechaDeOcurrencia, leerLazos } from "./lecturas/bandejaLazos";
import {
  alGuardarPrestamo, centimos, cuotasPagadas, datosDePrestamo, fechaDeCuota, MAX_CUOTAS, pagadasAGuardar, plan, planDeTerminar, TEA_MAX_PRESTAMO, type DatosPrestamo,
} from "./lecturas/cuotasCalculo";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const IMPORTE_MAX = 1_000_000_000;
/** 360 cuotas son 30 años: un préstamo a medio pagar pudo empezar hace tanto. */
const TREINTA_ANOS = 10_960;
const DIEZ_ANOS = 3650;

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed" | "conflict"; campo?: string };
type Plano = Record<string, unknown>;
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
const cuerpoDe = (p: PeticionDeEscritura): Plano => (p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Plano) : {});
const importe = (v: unknown): number | null => {
  const n = typeof v === "number" && Number.isFinite(v) ? centimos(v) / 100 : Number.NaN;
  return n > 0 && n <= IMPORTE_MAX ? n : null;
};
const entero = (v: unknown, min: number, max: number): number | null => (typeof v === "number" && Number.isInteger(v) && v >= min && v <= max ? v : null);
const dia = (v: unknown): Day | null =>
  typeof v === "string" && /^\d{4}-\d{2}-\d{2}$/.test(v) && !Number.isNaN(Date.parse(v)) && new Date(v).toISOString().startsWith(v) ? (v as Day) : null;
const texto = (v: unknown): string => (typeof v === "string" ? v.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim() : "");
const recortado = (v: string) => [...v].slice(0, NOTA_MAX).join("");
const inicio = (d: Day, tz: string) => zonedDayStartUtc(d, tz).toISOString();

// ─── Lo guardado ───────────────────────────────────────────────────────────────────────────────────────────────

const COLS =
  "sync_id,name,amount,currency_code,account_ref,subcategory_ref,next_due_date,end_date,last_paid_date,is_active,day_of_month,group_zone_id," +
  "loan_principal,loan_annual_rate,loan_installment_count,loan_first_due_date,sale_total";

interface FilaPrestamo {
  sync_id: string;
  name: string | null;
  amount: number | string | null;
  currency_code: string | null;
  account_ref: string | null;
  subcategory_ref: string | null;
  next_due_date: string | null;
  end_date: string | null;
  last_paid_date: string | null;
  is_active: boolean | null;
  day_of_month: number | null;
  group_zone_id: string | null;
  loan_principal: number | string | null;
  loan_annual_rate: number | string | null;
  loan_installment_count: number | null;
  loan_first_due_date: string | null;
  sale_total: number | string | null;
}

interface CuentaFila {
  sync_id: string;
  currency_code: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
}

/** El préstamo, o por qué no se puede tocar: no está, o es otra cosa (un pago, una venta, uno de Grupos). */
async function leerPrestamo(ctx: ToolContext, id: string): Promise<{ ok: true; fila: FilaPrestamo & { next_due_date: string } } | Fallo> {
  const [fila] = await ctx.reader.one<FilaPrestamo>("scheduled_payments", [["select", COLS], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  if (!fila) return { ok: false, error: "not_found" };
  const { next_due_date } = fila;
  if (num(fila.loan_principal) === null || fila.group_zone_id || num(fila.sale_total) !== null || !next_due_date) return { ok: false, error: "not_allowed" };
  return { ok: true, fila: { ...fila, next_due_date } };
}

async function leerCuenta(ctx: ToolContext, id: string | null): Promise<CuentaFila | null> {
  if (!id) return null;
  const [c] = await ctx.reader.one<CuentaFila>("accounts", [["select", "sync_id,currency_code,is_archived,is_system_account"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  return c ?? null;
}

const datosDe = (f: FilaPrestamo, tz: string): DatosPrestamo | null =>
  datosDePrestamo(num(f.loan_principal), num(f.loan_annual_rate), f.loan_installment_count, f.loan_first_due_date ? dayInZone(f.loan_first_due_date, tz) : null, num(f.amount) ?? 0);

// ─── Guardar ───────────────────────────────────────────────────────────────────────────────────────────────────

interface Datos {
  nombre: string;
  monto: number;
  tea: number;
  cuotas: number;
  dia: number;
  primera: Day;
  pagadas: number;
  cuota: number;
  cuenta: string;
  subcategoria: string | null;
  desembolso: { fecha: Day; nota: string } | null;
}

function leerDatos(b: Plano): { ok: true; v: Datos } | Fallo {
  const nombre = texto(b.nombre);
  if (!nombre || [...nombre].length > NOMBRE_MAX) return entrada("nombre");
  const monto = importe(b.monto);
  if (monto === null) return entrada("monto");
  if (typeof b.tea !== "number" || !Number.isFinite(b.tea) || b.tea < 0 || b.tea > TEA_MAX_PRESTAMO) return entrada("tea");
  const tea = Math.round(b.tea * 1e8) / 1e8;
  const cuotas = entero(b.cuotas, 1, MAX_CUOTAS);
  if (cuotas === null) return entrada("cuotas");
  const calculada = plan(monto, tea, cuotas)?.cuota;
  if (!calculada) return entrada("monto");
  const cuota = b.cuota === null || b.cuota === undefined ? calculada : importe(b.cuota);
  if (cuota === null) return entrada("cuota");
  const diaDePago = entero(b.dia, 1, 31);
  if (diaDePago === null) return entrada("dia");
  const primera = dia(b.primera);
  if (!primera) return entrada("primera");
  const pagadas = entero(b.pagadas, 0, cuotas - 1);
  if (pagadas === null) return entrada("pagadas");
  const cuenta = uuid(b.cuenta);
  if (!cuenta) return entrada("cuenta");
  const subcategoria = b.subcategoria === null || b.subcategoria === undefined ? null : uuid(b.subcategoria);
  if (!subcategoria && b.subcategoria) return entrada("subcategoria");
  const d = b.desembolso as Plano | null | undefined;
  const fecha = d ? dia(d.fecha) : null;
  if (d && !fecha) return entrada("desembolso");
  return { ok: true, v: { nombre, monto, tea, cuotas, dia: diaDePago, primera, pagadas, cuota, cuenta, subcategoria, desembolso: fecha ? { fecha, nota: recortado(texto(d!.nota) || nombre) } : null } };
}

/** ¿Lo guardado ya dice eso? Las fechas, por su instante; los números, con su valor; los ids, sin mirar mayúsculas. */
function igual(antes: unknown, ahora: unknown): boolean {
  if (antes === null || antes === undefined || ahora === null) return (antes ?? null) === ahora;
  if (typeof ahora === "number") return Math.abs(Number(antes) - ahora) < 1e-8;
  if (typeof ahora === "string" && /^\d{4}-\d{2}-\d{2}T/.test(ahora)) return Date.parse(String(antes)) === Date.parse(ahora);
  if (typeof ahora === "string" && UUID_RE.test(ahora)) return String(antes).toLowerCase() === ahora;
  return antes === ahora;
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const nuevo = b.id === undefined || b.id === null;
  const id = nuevo ? crypto.randomUUID() : uuid(b.id);
  if (!id) return entrada("id");
  const leidos = leerDatos(b);
  if (!leidos.ok) return leidos;
  const d = leidos.v;
  const ctx = p.lector;
  const previo = nuevo ? null : await leerPrestamo(ctx, id);
  if (previo && !previo.ok) return previo;
  const fila = previo?.fila ?? null;

  const cuenta = await leerCuenta(ctx, d.cuenta);
  const suya = fila?.account_ref?.toLowerCase() === d.cuenta;
  if (!cuenta || (!suya && (cuenta.is_archived === true || cuenta.is_system_account === true))) return entrada("cuenta");
  const divisa = (cuenta.currency_code ?? "").toUpperCase();
  if (!KNOWN_CURRENCIES.has(divisa)) return entrada("cuenta");
  if (d.subcategoria && d.subcategoria !== fila?.subcategory_ref?.toLowerCase()) {
    const sub = await leerSubcategoria(ctx, d.subcategoria);
    if (!sub || sub.esIngreso) return entrada("subcategoria");
  }
  const c = await contexto(ctx, p.nowMs, [divisa]);
  const guardada = fila ? dayInZone(fila.next_due_date, c.tz) : null;
  if (guardada && b.visto !== undefined && b.visto !== guardada) return { ok: false, error: "conflict" };
  if (d.primera < addDays(c.hoy, -TREINTA_ANOS) || d.primera > addDays(c.hoy, DIEZ_ANOS)) return entrada("primera");

  const antes = fila ? datosDe(fila, c.tz) : null;
  const activo = fila?.is_active !== false;
  const { proxima, activo: queda } = alGuardarPrestamo(
    { pagadas: pagadasAGuardar(d.pagadas, d.primera, d.cuotas, c.hoy), cuotas: d.cuotas, primera: d.primera },
    antes && guardada
      ? {
          calendario: { pagadas: pagadasAGuardar(cuotasPagadas(antes, guardada), antes.primerVencimiento, antes.cuotas, c.hoy), cuotas: antes.cuotas, primera: antes.primerVencimiento },
          proxima: guardada,
          activo,
          pausado: !activo && !(fila!.end_date && guardada > dayInZone(fila!.end_date, c.tz)),
        }
      : null,
  );
  const deseado: Plano = {
    name: d.nombre,
    amount: d.cuota,
    currency_code: divisa,
    account_ref: d.cuenta,
    subcategory_ref: d.subcategoria,
    day_of_month: d.dia,
    // Sin cambio de calendario, la hora guardada también se queda.
    next_due_date: proxima === guardada ? fila!.next_due_date : inicio(proxima, c.tz),
    end_date: inicio(fechaDeCuota(d.cuotas, d.primera), c.tz),
    is_active: queda,
    loan_principal: d.monto,
    loan_annual_rate: d.tea > 0 ? d.tea : null,
    loan_installment_count: d.cuotas,
    loan_first_due_date: inicio(d.primera, c.tz),
  };
  const plano: Plano = fila
    ? Object.fromEntries(Object.entries(deseado).filter(([k, v]) => !igual(fila[k as keyof FilaPrestamo], v)))
    : {
        ...deseado,
        // Lo que pone el asistente de la app: el aviso, tres días antes.
        transaction_type: "expense",
        is_recurring: true,
        recurrence_type: "monthly",
        recurrence_interval: 1,
        is_variable_amount: false,
        payment_category: "recurring",
        notify_on_due_date: false,
        notify_days_before: 3,
        skipped_dates_raw: [],
        created_at: new Date(p.nowMs).toISOString(),
      };
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  // El importe viaja con su grupo `split`, que un préstamo no usa.
  const paquete = empaquetar("scheduled_payments", "amount" in plano ? { ...plano, split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null } : plano);
  if (!paquete.ok) return entrada(paquete.campo);

  let ingreso: Record<string, unknown> | null = null;
  if (nuevo && d.desembolso) {
    // Un desembolso es lo que ya llegó: nunca después de hoy.
    const { fecha, nota } = d.desembolso;
    if (fecha > c.hoy || fecha < addDays(c.hoy, -TREINTA_ANOS)) return entrada("desembolso");
    const instante = inicio(fecha, c.tz);
    const r = empaquetar("tx_items", {
      date: instante,
      local_day: fecha,
      ...grupoMoney(d.monto, divisa, c.preferida, instante, await loadRates(ctx, claveDe(instante))),
      currency_code: divisa,
      note: nota,
      account_ref: d.cuenta,
      created_at: new Date(p.nowMs).toISOString(),
    });
    if (!r.ok) return entrada(r.campo);
    ingreso = r.campos;
  }
  const r = await p.rpc("web_save_loan", {
    p_sync_id: id,
    p_fields: paquete.campos,
    p_next_due: fila?.next_due_date ?? null,
    p_tx_id: ingreso ? crypto.randomUUID() : null,
    p_tx_fields: ingreso,
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  if (nuevo || "next_due_date" in plano) await llevarALaBandeja(p, id);
  return { ok: true, status: nuevo ? 201 : 200, body: { id, ...(nuevo ? { creado: true } : {}) } };
}

// ─── Terminar ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Los pendientes de la Bandeja de las cuotas que el pago final cubre. El de una cuota atrasada se queda, para apuntarla. */
async function pendientesQueSobran(ctx: ToolContext, id: string, desde: Day, tz: string): Promise<string[]> {
  const lazos = await leerLazos(ctx, [["payment_ref", `eq.${id}`], ["status_raw", "eq.pending"]]);
  const filas = await Promise.all([...(lazos ?? [])].filter(([, l]) => !l.joined).map(async ([x, lazo]) => ({ x, lazo, b: await borradorPorId(ctx, x) })));
  return filas.flatMap(({ x, lazo, b }) => {
    const cuando = b && fechaDeOcurrencia(b, lazo);
    return cuando && dayInZone(cuando, tz) >= desde ? [x] : [];
  });
}

async function terminar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const id = uuid(b.id);
  if (!id) return entrada("id");
  const visto = dia(b.visto);
  if (!visto) return entrada("visto");
  const ctx = p.lector;
  const previo = await leerPrestamo(ctx, id);
  if (!previo.ok) return previo;
  const { fila } = previo;
  const cuenta = await leerCuenta(ctx, fila.account_ref?.toLowerCase() ?? null);
  const divisa = (cuenta?.currency_code ?? "").toUpperCase();
  if (!cuenta || !KNOWN_CURRENCIES.has(divisa)) return entrada("cuenta");
  // Como aprobar en la Bandeja: un gasto lleva su categoría.
  const sub = fila.subcategory_ref ? await leerSubcategoria(ctx, fila.subcategory_ref.toLowerCase()) : null;
  if (!sub) return entrada("subcategoria");
  const c = await contexto(ctx, p.nowMs, [divisa]);
  const guardada = dayInZone(fila.next_due_date, c.tz);
  if (visto !== guardada) return { ok: false, error: "conflict" };
  const d = datosDe(fila, c.tz);
  const fin = d && planDeTerminar(d, guardada);
  if (!fin) return { ok: false, error: "not_allowed" };

  const instante = instanteDe(c.hoy, c, p.nowMs);
  const tasas = await loadRates(ctx, claveDe(instante));
  const suDivisa = (fila.currency_code ?? divisa).toUpperCase();
  const enCuenta = suDivisa === divisa ? fin.capital : convertOn(fin.capital, suDivisa, divisa, claveDe(instante), tasas)?.value;
  if (!enCuenta) return entrada("cuenta");
  const registro = empaquetar("tx_items", {
    date: instante,
    local_day: c.hoy,
    ...grupoMoney(-centimos(enCuenta) / 100, divisa, c.preferida, instante, tasas),
    currency_code: divisa,
    note: recortado(texto(b.nota) || (fila.name ?? "")),
    account_ref: cuenta.sync_id.toLowerCase(),
    category_ref: sub.categoria,
    subcategory_ref: fila.subcategory_ref!.toLowerCase(),
    scheduled_payment_ref: id,
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!registro.ok) return entrada(registro.campo);
  const hoy = inicio(c.hoy, c.tz);
  const pago = empaquetar("scheduled_payments", {
    next_due_date: inicio(fin.proxima, c.tz),
    is_active: false,
    last_paid_date: fila.last_paid_date && Date.parse(fila.last_paid_date) > Date.parse(hoy) ? fila.last_paid_date : hoy,
  });
  if (!pago.ok) return entrada(pago.campo);
  const tx = crypto.randomUUID();
  const r = await p.rpc("web_finish_loan", {
    p_sync_id: id,
    p_next_due: fila.next_due_date,
    p_tx_id: tx,
    p_tx_fields: registro.campos,
    p_fields: pago.campos,
    p_drafts: await pendientesQueSobran(ctx, id, guardada, c.tz),
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  return { ok: true, status: 201, body: { id, registro: tx, terminado: true } };
}

// ─── Eliminar ──────────────────────────────────────────────────────────────────────────────────────────────────

/** El mismo borrado de un pago planificado, solo si es un préstamo: sus pendientes se retiran y sus registros se quedan. */
async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid(cuerpoDe(p).id);
  if (!id) return entrada("id");
  const previo = await leerPrestamo(p.lector, id);
  return previo.ok ? BORRAR_PAGO.escribir({ ...p, cuerpo: { id } }) : previo;
}

export const GUARDAR_PRESTAMO: RutaDeEscritura = { escribir: guardar };
export const TERMINAR_PRESTAMO: RutaDeEscritura = { escribir: terminar };
export const BORRAR_PRESTAMO: RutaDeEscritura = { escribir: borrar };
