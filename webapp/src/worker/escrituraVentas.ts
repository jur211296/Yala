/**
 * Vender en cuotas desde la web (YAL-855): crear y editar la venta, apuntar lo que te pagan y borrarla. Port de
 * `VentaCuotasService` (`Yala/App/Logic/VentasEnCuotas24`); las cuentas de las cuotas son de `lecturas/ventasCuotas.ts`.
 *
 * Una venta es un pago planificado de ingreso, mensual, con `sale_*`. Cada cobro es un registro de ingreso enlazado a ella. Tras
 * cada cambio el pago dice la cuota que toca y lo que falta de ella (`aplicarPendiente`), y sus pendientes de la Bandeja le
 * siguen (`ajustarBorradores`).
 *
 * - `POST /api/ventas/guardar {id?, titulo, total, cuotas, primera, cuenta, subcategoria, modo, persona, cobrado?}`: sin `id`, crea.
 * - `POST /api/ventas/cobrar {id, monto, fecha, cobrado?}`: «Cobré» y «Una parte». Lo que pase de una cuota sigue con la siguiente.
 * - `POST /api/ventas/borrar {id, con_cobros}`: con `false`, los registros de lo cobrado se quedan, sin enlace.
 *
 * `cobrado` es lo que la página enseñaba: si mientras tanto entró otro cobro, `conflicto`, para no cobrar dos veces la misma
 * cuota. Escribe por las tres funciones de web9_14, cada una entera o nada; sin ellas, `escritura_apagada`.
 *
 * El aviso del día de cada cuota vive en cada iPhone (`VentaAvisoPreferencia`): la web no lo guarda, y el formulario lo dice.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { claveDe, contexto, grupoMoney, instanteDe, KNOWN_CURRENCIES, leerSubcategoria } from "./escrituraMovimientos";
import { NOMBRE_MAX } from "./topes";
import { empaquetar } from "./escrituraPersonal";
import { fechaDeOcurrencia, leerLazos } from "./lecturas/bandejaLazos";
import { borradorPorId } from "./lecturas/bandeja";
import { centimos, fechaDeCuota, sumar } from "./lecturas/cuotasCalculo";
import { faltan, montos, pendiente, type Pendiente } from "./lecturas/ventasCuotas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

export const VENTA_CUOTAS_MIN = 2;
export const VENTA_CUOTAS_MAX = 60;

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const PERSONA_RE = /^[A-Za-z0-9._:-]{1,120}$/;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const IMPORTE_MAX = 1_000_000_000;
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
const dia = (v: unknown): Day | null =>
  typeof v === "string" && /^\d{4}-\d{2}-\d{2}$/.test(v) && !Number.isNaN(Date.parse(v)) && new Date(v).toISOString().startsWith(v) ? (v as Day) : null;
const inicio = (d: Day, tz: string) => zonedDayStartUtc(d, tz).toISOString();

// ─── Lo guardado ───────────────────────────────────────────────────────────────────────────────────────────────

const COLS_VENTA =
  "sync_id,name,amount,currency_code,account_ref,subcategory_ref,next_due_date,end_date,last_paid_date,is_active,day_of_month,group_zone_id,loan_principal," +
  "sale_total,sale_installment_count,sale_first_due_date,sale_counts_as,sale_person_zone_id";

interface FilaVenta {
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
  sale_total: number | string | null;
  sale_installment_count: number | null;
  sale_first_due_date: string | null;
  sale_counts_as: string | null;
  sale_person_zone_id: string | null;
}

interface CuentaFila {
  sync_id: string;
  currency_code: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
}

/** La venta y lo cobrado de ella (`VentaCuotasService.venta(of:)`), o por qué no se puede tocar. */
async function leerVenta(ctx: ToolContext, id: string): Promise<{ ok: true; fila: FilaVenta; cobrado: number } | Fallo> {
  const [[fila], cobros] = await Promise.all([
    ctx.reader.one<FilaVenta>("scheduled_payments", [["select", COLS_VENTA], NOT_DELETED, ["sync_id", `eq.${id}`]], 1),
    ctx.reader.all<{ amount: number | string | null }>("tx_items", [["select", "sync_id,amount"], NOT_DELETED, ["scheduled_payment_ref", `eq.${id}`], ["order", "sync_id.asc"]]),
  ]);
  if (!fila) return { ok: false, error: "not_found" };
  if (num(fila.sale_total) === null || !fila.sale_installment_count || !fila.sale_first_due_date || fila.group_zone_id || num(fila.loan_principal) !== null) {
    return { ok: false, error: "not_allowed" };
  }
  return { ok: true, fila, cobrado: sumar(cobros.rows.map((r) => Math.max(0, num(r.amount) ?? 0))) };
}

async function leerCuenta(ctx: ToolContext, id: string | null): Promise<CuentaFila | null> {
  if (!id) return null;
  const [c] = await ctx.reader.one<CuentaFila>("accounts", [["select", "sync_id,currency_code,is_archived,is_system_account"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  return c ?? null;
}

/** ¿Es lo cobrado que veía la persona? Sin decirlo, sí. */
const yaNoEs = (visto: unknown, cobrado: number) => typeof visto === "number" && centimos(visto) !== centimos(cobrado);

/** Las columnas del pago que dicen la cuota que toca (`aplicarPendiente`). */
const columnasDePendiente = (x: Pendiente, termina: Day, tz: string): Plano => ({
  amount: x.monto,
  next_due_date: inicio(x.proxima, tz),
  is_active: x.activa,
  last_paid_date: x.ultima_cobrada ? inicio(x.ultima_cobrada, tz) : null,
  end_date: inicio(termina, tz),
});

/** El importe viaja con su grupo `split`, que una venta no usa. */
const conReparto = (plano: Plano): Plano =>
  "amount" in plano ? { ...plano, split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null } : plano;

/**
 * Qué pasa con los pendientes de la Bandeja de esta venta (`ajustarBorradores`): el de un mes ya cubierto se retira (aprobarlo
 * apuntaría otro ingreso) y el del mes que toca pide solo lo que falta. Los unidos a un cargo del banco no se tocan.
 */
async function pendientesQueSiguen(ctx: ToolContext, id: string, queda: Pendiente, tz: string): Promise<{ id: string; amount: string | null }[]> {
  const lazos = await leerLazos(ctx, [["payment_ref", `eq.${id}`], ["status_raw", "eq.pending"]]);
  const filas = await Promise.all([...(lazos ?? [])].filter(([, l]) => !l.joined).map(async ([x, lazo]) => ({ x, lazo, b: await borradorPorId(ctx, x) })));
  return filas.flatMap(({ x, lazo, b }): { id: string; amount: string | null }[] => {
    const cuando = b && fechaDeOcurrencia(b, lazo);
    if (!b || !cuando) return [];
    const mes = dayInZone(cuando, tz).slice(0, 7);
    const toca = queda.proxima.slice(0, 7);
    if (!queda.activa || mes < toca) return [{ id: x, amount: null }];
    return mes === toca && centimos(num(b.amount) ?? 0) !== centimos(queda.monto) ? [{ id: x, amount: queda.monto.toFixed(2) }] : [];
  });
}

// ─── Guardar ───────────────────────────────────────────────────────────────────────────────────────────────────

interface Datos {
  titulo: string;
  total: number;
  cuotas: number;
  primera: Day;
  cuenta: string;
  subcategoria: string | null;
  devolucion: boolean;
  persona: string | null;
}

function leerDatos(b: Plano): { ok: true; v: Datos } | Fallo {
  const titulo = typeof b.titulo === "string" ? b.titulo.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim() : "";
  if (!titulo || [...titulo].length > NOMBRE_MAX) return entrada("titulo");
  const total = importe(b.total);
  if (total === null) return entrada("total");
  const cuotas = b.cuotas;
  if (typeof cuotas !== "number" || !Number.isInteger(cuotas) || cuotas < VENTA_CUOTAS_MIN || cuotas > VENTA_CUOTAS_MAX) return entrada("cuotas");
  // Un precio que no da ni un céntimo por cuota no se puede cobrar por partes.
  if (montos(total, cuotas).some((m) => m <= 0)) return entrada("total");
  const primera = dia(b.primera);
  if (!primera) return entrada("primera");
  const cuenta = uuid(b.cuenta);
  if (!cuenta) return entrada("cuenta");
  const subcategoria = b.subcategoria === null || b.subcategoria === undefined ? null : uuid(b.subcategoria);
  if (!subcategoria && b.subcategoria) return entrada("subcategoria");
  if (b.modo !== "ingreso" && b.modo !== "devolucion") return entrada("modo");
  const persona = b.persona === null || b.persona === undefined ? null : typeof b.persona === "string" && PERSONA_RE.test(b.persona) ? b.persona : "";
  if (persona === "") return entrada("persona");
  return { ok: true, v: { titulo, total, cuotas, primera, cuenta, subcategoria, devolucion: b.modo === "devolucion", persona } };
}

/** ¿Lo guardado ya dice eso? Las fechas, por su instante; los importes, en céntimos; los ids, sin mirar mayúsculas. */
function igual(antes: unknown, ahora: unknown): boolean {
  if (antes === null || antes === undefined || ahora === null) return (antes ?? null) === ahora;
  if (typeof ahora === "number") return centimos(Number(antes)) === centimos(ahora);
  if (typeof ahora === "string" && /^\d{4}-\d{2}-\d{2}T/.test(ahora)) return Date.parse(String(antes)) === Date.parse(ahora);
  if (typeof ahora === "string" && UUID_RE.test(ahora)) return String(antes).toLowerCase() === ahora;
  return antes === ahora;
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const nueva = b.id === undefined || b.id === null;
  const id = nueva ? crypto.randomUUID() : uuid(b.id);
  if (!id) return entrada("id");
  const leidos = leerDatos(b);
  if (!leidos.ok) return leidos;
  const d = leidos.v;
  const ctx = p.lector;
  const previa = nueva ? null : await leerVenta(ctx, id);
  if (previa && !previa.ok) return previa;
  const cobrado = previa?.cobrado ?? 0;
  if (yaNoEs(b.cobrado, cobrado)) return { ok: false, error: "conflict" };
  if (centimos(d.total) < centimos(cobrado)) return entrada("total");

  const cuenta = await leerCuenta(ctx, d.cuenta);
  const suya = previa?.fila.account_ref?.toLowerCase() === d.cuenta;
  if (!cuenta || (!suya && (cuenta.is_archived === true || cuenta.is_system_account === true))) return entrada("cuenta");
  const divisa = (cuenta.currency_code ?? "").toUpperCase();
  if (!KNOWN_CURRENCIES.has(divisa)) return entrada("cuenta");
  // Lo cobrado se suma en la moneda de la venta: con algo cobrado, la cuenta nueva es de la misma.
  if (previa && cobrado > 0 && divisa !== previa.fila.currency_code) return entrada("cuenta");
  if (d.subcategoria && d.subcategoria !== previa?.fila.subcategory_ref?.toLowerCase()) {
    const sub = await leerSubcategoria(ctx, d.subcategoria);
    if (!sub?.esIngreso) return entrada("subcategoria");
  }
  const c = await contexto(ctx, p.nowMs, [divisa]);
  if (d.primera < addDays(c.hoy, -DIEZ_ANOS) || d.primera > addDays(c.hoy, DIEZ_ANOS)) return entrada("primera");

  const queda = pendiente({ ...d, cobrado });
  const deseado: Plano = {
    name: d.titulo,
    currency_code: divisa,
    account_ref: d.cuenta,
    subcategory_ref: d.subcategoria,
    day_of_month: Number(d.primera.slice(8)),
    ...columnasDePendiente(queda, fechaDeCuota(d.cuotas, d.primera), c.tz),
    sale_total: d.total,
    sale_installment_count: d.cuotas,
    sale_first_due_date: inicio(d.primera, c.tz),
    sale_counts_as: d.devolucion ? "repayment" : null,
    sale_person_zone_id: d.persona,
  };
  const plano: Plano = previa
    ? Object.fromEntries(Object.entries(deseado).filter(([k, v]) => !igual(previa.fila[k as keyof FilaVenta], v)))
    : {
        ...deseado,
        // Lo que pone la app al crear el pago de una venta: sin el aviso genérico, que la venta tiene el suyo.
        transaction_type: "income",
        is_recurring: true,
        recurrence_type: "monthly",
        recurrence_interval: 1,
        is_variable_amount: false,
        payment_category: "recurring",
        notify_on_due_date: false,
        notify_days_before: 0,
        skipped_dates_raw: [],
        created_at: new Date(p.nowMs).toISOString(),
      };
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const paquete = empaquetar("scheduled_payments", conReparto(plano));
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_save_sale", {
    p_sync_id: id,
    p_fields: paquete.campos,
    p_collected: cobrado.toFixed(2),
    p_drafts: previa ? await pendientesQueSiguen(ctx, id, queda, c.tz) : [],
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  return { ok: true, status: nueva ? 201 : 200, body: { id, ...(nueva ? { creada: true } : {}) } };
}

// ─── Cobrar ────────────────────────────────────────────────────────────────────────────────────────────────────

async function cobrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const id = uuid(b.id);
  if (!id) return entrada("id");
  const monto = importe(b.monto);
  if (monto === null) return entrada("monto");
  const fecha = dia(b.fecha);
  if (!fecha) return entrada("fecha");
  const ctx = p.lector;
  const previa = await leerVenta(ctx, id);
  if (!previa.ok) return previa;
  const { fila, cobrado } = previa;
  if (yaNoEs(b.cobrado, cobrado)) return { ok: false, error: "conflict" };
  const cuenta = await leerCuenta(ctx, fila.account_ref?.toLowerCase() ?? null);
  const divisa = (cuenta?.currency_code ?? "").toUpperCase();
  if (!cuenta || cuenta.is_archived === true || divisa !== fila.currency_code || !KNOWN_CURRENCIES.has(divisa)) return entrada("cuenta");
  const c = await contexto(ctx, p.nowMs, [divisa]);
  if (fecha > c.hoy || fecha < addDays(c.hoy, -DIEZ_ANOS)) return entrada("fecha");
  const venta = { total: num(fila.sale_total)!, cuotas: fila.sale_installment_count!, primera: dayInZone(fila.sale_first_due_date!, c.tz), cobrado };
  if (centimos(monto) > centimos(faltan(venta))) return entrada("monto");

  const queda = pendiente({ ...venta, cobrado: sumar([cobrado, monto]) });
  // Una subcategoría que ya no existe no frena el cobro: entra sin ella, como en la app.
  const subId = fila.subcategory_ref?.toLowerCase() ?? null;
  const sub = subId ? await leerSubcategoria(ctx, subId) : null;
  const instante = instanteDe(fecha, c, p.nowMs);
  const registro = empaquetar("tx_items", {
    date: instante,
    local_day: fecha,
    ...grupoMoney(monto, divisa, c.preferida, instante, await loadRates(ctx, claveDe(instante))),
    currency_code: divisa,
    note: fila.name ?? "",
    category_ref: sub?.categoria ?? null,
    subcategory_ref: sub ? subId : null,
    account_ref: cuenta.sync_id.toLowerCase(),
    scheduled_payment_ref: id,
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!registro.ok) return entrada(registro.campo);
  const pago = empaquetar("scheduled_payments", conReparto(columnasDePendiente(queda, fechaDeCuota(venta.cuotas, venta.primera), c.tz)));
  if (!pago.ok) return entrada(pago.campo);
  const tx = crypto.randomUUID();
  const r = await p.rpc("web_collect_sale", {
    p_sync_id: id,
    p_tx_id: tx,
    p_tx_fields: registro.campos,
    p_fields: pago.campos,
    p_collected: cobrado.toFixed(2),
    p_drafts: await pendientesQueSiguen(ctx, id, queda, c.tz),
    p_row_hlc: p.reloj.siguiente(),
  });
  if (!r.ok) return r;
  return { ok: true, status: 201, body: { id, registro: tx, terminada: !queda.activa } };
}

// ─── Borrar ────────────────────────────────────────────────────────────────────────────────────────────────────

async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const id = uuid(b.id);
  if (!id) return entrada("id");
  if (typeof b.con_cobros !== "boolean") return entrada("con_cobros");
  const r = await p.rpc("web_delete_sale", { p_sync_id: id, p_with_collected: b.con_cobros, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, borrada: true, cobros: num(r.value.collected as number) ?? 0 } };
}

export const GUARDAR_VENTA: RutaDeEscritura = { escribir: guardar };
export const COBRAR_VENTA: RutaDeEscritura = { escribir: cobrar };
export const BORRAR_VENTA: RutaDeEscritura = { escribir: borrar };
