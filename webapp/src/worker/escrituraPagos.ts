/**
 * Lo que se hace con UNA fecha de un pago planificado desde la web (YAL-851), como en el detalle del iPhone:
 *
 * - «Ya lo pagué»: apuntarlo ahora (`pagar`) o elegir un registro que ya estaba (`asociar`). Si la fecha tiene su pendiente en la
 *   Bandeja, apuntarla lo guarda por el mismo camino que la Bandeja (`ScheduledPaymentPayNow.draftForPaying`).
 * - Deshacer lo apuntado (`deshacer`): el registro que se creó se va, y el pago y su pendiente vuelven a como estaban
 *   (`undoRecordedPayment`), salvo que algo los moviera después.
 * - Saltar una fecha y volver a ponerla (`saltar`): saltarla descarta su pendiente.
 * - «Ya no está pagado» (`soltar`): los registros de ese día se borran o se quedan sueltos. Las fechas del pago no se mueven.
 * - El pendiente de un pago que vence hoy (`llevarALaBandeja`), por `web_new_payment_draft` de web9_12. Sin ella, lo crea el
 *   iPhone al abrirse.
 *
 * Los pagos de Grupos y las ventas a una persona de un grupo no pasan por aquí: la base no deja moverlos.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { skipKey, skippedKeys } from "../../../shared-core/src/logic/schedule";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { alGuardar, type Calendario, type CambioDePago, type Enlazada, type PagoDeBandeja } from "./bandejaPagos";
import { APROBAR_BORRADOR, calendario, columnas, entrada, movimientoDePago, pagoPorId, uuid } from "./escrituraBandeja";
import { crear, instanteDe } from "./escrituraMovimientos";
import { NOTA_MAX } from "./topes";
import { empaquetar } from "./escrituraPersonal";
import { borradorPorId, esBorradorDeGrupo, type FilaBorrador } from "./lecturas/bandeja";
import { fechaDeOcurrencia, importeDelPago, leerLazos, type Lazo } from "./lecturas/bandejaLazos";
import { alAsociar, ponerAlDia, seRetira } from "./pagosFechas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const NO: RespuestaDeEscritura = { ok: false, error: "not_allowed" };
const NO_ESTA: RespuestaDeEscritura = { ok: false, error: "not_found" };
const DIA = /^\d{4}-\d{2}-\d{2}$/;
const INSTANTE = /^\d{4}-\d{2}-\d{2}T/;

/** Los pagos que la base no deja mover desde la web. */
export const pagoDeGrupo = (p: { group_zone_id: string | null; sale_person_zone_id?: string | null }): boolean => !!p.group_zone_id || !!p.sale_person_zone_id;

const cuerpoDe = (p: PeticionDeEscritura) => (p.cuerpo && typeof p.cuerpo === "object" ? p.cuerpo : {}) as Record<string, unknown>;
const diaDe = (v: unknown): Day | null => (typeof v === "string" && DIA.test(v) && !Number.isNaN(Date.parse(v)) && new Date(v).toISOString().startsWith(v) ? v : null);
const inicio = (d: Day, cal: Calendario) => zonedDayStartUtc(d, cal.tz).toISOString();
const hecho = (body: Record<string, unknown>): RespuestaDeEscritura => ({ ok: true, status: 200, body });

interface Leido {
  pago: PagoDeBandeja;
  cal: Calendario;
  hoy: Day;
  enlazadas: Enlazada[];
}

async function leer(p: PeticionDeEscritura): Promise<{ ok: true; v: Leido } | RespuestaDeEscritura & { ok: false }> {
  const id = uuid(cuerpoDe(p).id);
  if (!id) return entrada("id");
  const [pago, cal, enlazadas] = await Promise.all([pagoPorId(p.lector, id), calendario(p.lector), registrosDe(p.lector, id)]);
  if (!pago) return NO_ESTA as RespuestaDeEscritura & { ok: false };
  if (pagoDeGrupo(pago)) return NO as RespuestaDeEscritura & { ok: false };
  return { ok: true, v: { pago, cal, hoy: dayInZone(new Date(p.nowMs), cal.tz), enlazadas } };
}

async function registrosDe(ctx: ToolContext, pago: string): Promise<Enlazada[]> {
  const filas = await ctx.reader.one<{ sync_id: string; date: string | null }>("tx_items", [["select", "sync_id,date"], NOT_DELETED, ["scheduled_payment_ref", `eq.${pago}`], ["order", "date.desc,sync_id.asc"]], 400);
  return filas.filter((f) => f.date).map((f) => ({ id: f.sync_id.toLowerCase(), fecha: f.date! }));
}

async function viva(ctx: ToolContext, tabla: string, cols: string, id: string | null): Promise<{ sync_id: string; currency_code?: string | null; is_archived?: boolean | null } | null> {
  return id ? ((await ctx.reader.one<{ sync_id: string }>(tabla, [["select", cols], NOT_DELETED, ["sync_id", `eq.${id}`]], 1))[0] ?? null) : null;
}

const siHay = (cambio: CambioDePago) => Object.keys(cambio).length > 0;

async function moverPago(p: PeticionDeEscritura, id: string, cambio: CambioDePago): Promise<RespuestaDeEscritura | null> {
  if (!siHay(cambio)) return null;
  const e = empaquetar("scheduled_payments", { ...cambio });
  if (!e.ok) return entrada(e.campo);
  const r = await p.rpc("web_upsert_scheduled_payment", { p_sync_id: id, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

async function enlazar(p: PeticionDeEscritura, registro: string, pago: string | null): Promise<RespuestaDeEscritura | null> {
  const e = empaquetar("tx_items", { scheduled_payment_ref: pago });
  if (!e.ok) return entrada(e.campo);
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: registro, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

// ─── Los pendientes de la Bandeja ─────────────────────────────────────────────────────────────────────────────

interface Pendiente {
  id: string;
  b: FilaBorrador;
  /** La fecha del pago que sostiene. */
  ocurrencia: string;
}

/** Los pendientes de este pago. Sin web9_01 en la nube, ninguno: siguen en la Bandeja para que la persona los resuelva. */
async function pendientesDe(ctx: ToolContext, pago: string): Promise<Pendiente[]> {
  const lazos = await leerLazos(ctx, [["payment_ref", `eq.${pago}`], ["status_raw", "eq.pending"]]);
  const filas = await Promise.all([...(lazos ?? new Map<string, Lazo>())].map(async ([id, lazo]) => ({ id, lazo, b: await borradorPorId(ctx, id) })));
  return filas.flatMap(({ id, lazo, b }) => {
    const ocurrencia = b && !esBorradorDeGrupo(b) ? fechaDeOcurrencia(b, lazo) : null;
    return b && ocurrencia ? [{ id, b, ocurrencia }] : [];
  });
}

/**
 * Descarta los pendientes de una fecha ya resuelta. `pago`: como quedó. Lo demás ya está guardado: si esto falla, el pendiente
 * sigue en la Bandeja y se puede descartar ahí.
 */
async function descartar(p: PeticionDeEscritura, pago: PagoDeBandeja, sobran: readonly Pendiente[]): Promise<void> {
  for (const { id } of sobran) {
    const r = await p.rpc("web_discard_linked_draft", { p_sync_id: id, p_occurrence: null, p_payment: movimientoDePago(pago, {}), p_row_hlc: p.reloj.siguiente() });
    if (!r.ok) console.error(JSON.stringify({ evento: "web_pendiente_de_pago", motivo: r.error }));
  }
}

/** Crea el pendiente de `dia` (`ScheduledPaymentDraftService.createDraft`). Si ya hay uno, la base no crea otro. */
async function crearPendiente(p: PeticionDeEscritura, pago: PagoDeBandeja, dia: Day, cal: Calendario): Promise<boolean> {
  const cols = columnas({
    note: pago.name ?? "",
    amount: importeDelPago(pago),
    date: inicio(dia, cal),
    account_ref: pago.account_ref,
    subcategory_ref: pago.subcategory_ref,
    tag_refs: pago.tag_refs ?? [],
    source_type_raw: pago.payment_category === "subscription" ? "subscription" : "scheduledPayment",
    evidence: pago.note ?? null,
    confidence_amount: "1.0",
    confidence_date: "1.0",
    confidence_merchant: "1.0",
    confidence_subcategory: pago.subcategory_ref ? "1.0" : null,
    needs_user_input: pago.subcategory_ref ? [] : ["subcategory"],
  });
  if (!cols.ok) return false;
  const r = await p.rpc("web_new_payment_draft", { p_sync_id: crypto.randomUUID(), p_payment_id: pago.sync_id.toLowerCase(), p_cols: cols.cols, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok && r.error !== "disabled") console.error(JSON.stringify({ evento: "web_pendiente_nuevo", motivo: r.error }));
  return r.ok && r.value.noop !== true;
}

/** ¿Este pago ya tiene un pendiente, o uno guardado de una fecha para la que `cubre` diga que sí? `null`: no se sabe (sin web9_01). */
async function yaTienePendiente(ctx: ToolContext, pago: string, cal: Calendario, cubre: (dia: Day) => boolean): Promise<boolean | null> {
  const lazos = await leerLazos(ctx, [["payment_ref", `eq.${pago}`], ["status_raw", "in.(pending,approved)"]]);
  if (!lazos) return null;
  if ([...lazos.values()].some((l) => l.status_raw === "pending")) return true;
  if (lazos.size === 0) return false;
  const filas = await ctx.reader.one<{ date: string | null; created_at: string | null }>("inbox_drafts", [["select", "date,created_at"], NOT_DELETED, ["sync_id", `in.(${[...lazos.keys()].slice(0, 200).join(",")})`]], 200);
  return filas.some((f) => cubre(dayInZone((f.date ?? f.created_at)!, cal.tz)));
}

/**
 * Un pago recién guardado que vence hoy, o que ya venció, deja su pendiente en la Bandeja al momento
 * (`ScheduledPaymentEditorViewModel.llevarALaBandejaSiVence`). El pago ya está guardado: si esto falla, lo hace el iPhone.
 */
export async function llevarALaBandeja(p: PeticionDeEscritura, id: string): Promise<boolean> {
  try {
    const pago = await pagoPorId(p.lector, id);
    if (!pago || pago.is_active === false || !pago.next_due_date || pagoDeGrupo(pago)) return false;
    const cal = await calendario(p.lector);
    const hoy = dayInZone(new Date(p.nowMs), cal.tz);
    if (dayInZone(pago.next_due_date, cal.tz) > hoy) return false;
    const cambio = ponerAlDia(pago, await registrosDe(p.lector, id), hoy, cal);
    const actual = { ...pago, ...cambio };
    const dia = dayInZone(actual.next_due_date!, cal.tz);
    if ((await yaTienePendiente(p.lector, id, cal, (d) => d === dia)) !== false) return false;
    if (await moverPago(p, id, cambio)) return false;
    return actual.is_active !== false && dia <= hoy ? await crearPendiente(p, actual, dia, cal) : false;
  } catch (err) {
    console.error(JSON.stringify({ evento: "web_pendiente_nuevo", error: err instanceof Error ? err.name : "desconocido" }));
    return false;
  }
}

// ─── Pagar ────────────────────────────────────────────────────────────────────────────────────────────────────

/** Cómo estaba o quedó un pago: lo que hace falta para deshacer. */
const huella = (p: Pick<PagoDeBandeja, "next_due_date" | "last_paid_date" | "is_active">) => ({ next_due_date: p.next_due_date, last_paid_date: p.last_paid_date, is_active: p.is_active });

/** `POST /api/pagos/pagar {id, dia, monto, cuenta?, subcategoria?}`: «Apuntarlo ahora». La cuenta y la subcategoría, si al pago le faltan. */
async function pagar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const dia = diaDe(c.dia);
  if (!dia) return entrada("dia");
  if (typeof c.monto !== "number" || !(c.monto > 0)) return entrada("monto");
  const l = await leer(p);
  if (!l.ok) return l;
  const { pago, cal, hoy, enlazadas } = l.v;
  const id = pago.sync_id.toLowerCase();
  // Las del pago; si le faltan, o su cuenta se archivó, las que eligió la persona.
  const [suCuenta, suSub] = await Promise.all([viva(p.lector, "accounts", "sync_id,currency_code,is_archived", pago.account_ref), viva(p.lector, "subcategories", "sync_id", pago.subcategory_ref)]);
  const cuentaFila = suCuenta && suCuenta.is_archived !== true ? suCuenta : await viva(p.lector, "accounts", "sync_id,currency_code,is_archived", uuid(c.cuenta));
  if (!cuentaFila) return entrada("cuenta");
  const cuenta = cuentaFila.sync_id.toLowerCase();
  const subcategoria = suSub?.sync_id.toLowerCase() ?? uuid(c.subcategoria);
  if (!subcategoria) return entrada("subcategoria");
  // Como la Bandeja, nada con fecha futura: pagar por adelantado se apunta hoy.
  const fecha = dia < hoy ? dia : hoy;
  const divisa = (pago.currency_code ?? "").toUpperCase();
  const suyo = (await pendientesDe(p.lector, id)).find(({ b }) => dayInZone((b.date ?? b.created_at)!, cal.tz).slice(0, 7) === dia.slice(0, 7));
  const datos = { tipo: pago.transaction_type === "income" ? "ingreso" : "gasto", importe: c.monto, cuenta, subcategoria };

  // El pendiente se guarda en la moneda de su cuenta; con otra, se crea el registro en la del pago y el pendiente se descarta.
  if (suyo && (cuentaFila.currency_code ?? "").toUpperCase() === divisa) {
    const diaDelPendiente = dayInZone((suyo.b.date ?? suyo.b.created_at)!, cal.tz);
    const r = await APROBAR_BORRADOR.escribir({ ...p, cuerpo: { ...datos, id: suyo.id, fecha: diaDelPendiente < hoy ? diaDelPendiente : hoy, aunqueSeParezca: true } });
    const { registro } = (r.ok ? r.body : {}) as { registro?: string };
    // Sin registro no se guardó nada: lo que diga la Bandeja (un fallo, o que cambió mientras tanto).
    if (!registro) return r;
    const despues = await pagoPorId(p.lector, id);
    return hecho({ id, registro, deshacer: { antes: huella(pago), despues: huella(despues ?? pago), borrador: suyo.id } });
  }

  const alDia = ponerAlDia(pago, enlazadas, hoy, cal);
  const actual = { ...pago, ...alDia };
  const etiquetas = (pago.tag_refs ?? []).slice(0, 20);
  const nota = [...(pago.name ?? "")].slice(0, NOTA_MAX).join("");
  const creado = await crear({ ...p, cuerpo: { ...datos, divisa, nota, fecha, etiquetas } }, { scheduled_payment_ref: id });
  if (!creado.ok) return creado.campo === "importe" ? entrada("monto") : creado;
  const registro = (creado.body as { id: string }).id;
  const pagado = instanteDe(fecha, { hoy, tz: cal.tz }, p.nowMs);
  const cambio = { ...alDia, ...alGuardar(actual, inicio(fecha, cal), pagado, enlazadas, cal) };
  const fallo = await moverPago(p, id, cambio);
  if (fallo) {
    // A medias, la próxima fecha pediría otra vez lo que ya se pagó.
    const fuera = await p.rpc("web_delete_tx_item", { p_sync_id: registro, p_row_hlc: p.reloj.siguiente() });
    if (!fuera.ok) console.error(JSON.stringify({ evento: "web_pago_sin_retirar", motivo: fuera.error }));
    return fallo;
  }
  const despues = { ...pago, ...cambio };
  if (suyo) await descartar(p, despues, [suyo]);
  return hecho({ id, registro, deshacer: { antes: huella(pago), despues: huella(despues), borrador: null } });
}

type Huella = ReturnType<typeof huella>;
function leerHuella(v: unknown): Huella | null {
  const o = (v ?? {}) as Record<string, unknown>;
  const instante = (x: unknown) => x === null || (typeof x === "string" && INSTANTE.test(x) && !Number.isNaN(Date.parse(x)));
  return instante(o.next_due_date) && instante(o.last_paid_date) && (o.is_active === null || typeof o.is_active === "boolean") ? (o as unknown as Huella) : null;
}
const mismoInstante = (a: string | null, b: string | null) => (a === null || b === null ? a === b : Date.parse(a) === Date.parse(b));

/** `POST /api/pagos/pagar/deshacer {id, registro, antes, despues, borrador}`: lo que contestó `pagar`, de vuelta. */
async function deshacer(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const registro = uuid(c.registro);
  if (!registro) return entrada("registro");
  const [antes, despues] = [leerHuella(c.antes), leerHuella(c.despues)];
  if (!antes || !despues) return entrada("antes");
  const l = await leer(p);
  if (!l.ok) return l;
  const { pago, enlazadas } = l.v;
  if (!enlazadas.some((e) => e.id === registro)) return NO_ESTA;
  const id = pago.sync_id.toLowerCase();
  // Si algo movió el pago después (otro pago, un salto, una edición), sus fechas se quedan: volver atrás se comería ese cambio.
  const sigue = mismoInstante(pago.next_due_date, despues.next_due_date) && mismoInstante(pago.last_paid_date, despues.last_paid_date) && pago.is_active === despues.is_active;
  const vuelta: CambioDePago = {};
  const ida: CambioDePago = {};
  if (sigue && antes.next_due_date && !mismoInstante(antes.next_due_date, pago.next_due_date)) [vuelta.next_due_date, ida.next_due_date] = [antes.next_due_date, pago.next_due_date!];
  if (sigue && !mismoInstante(antes.last_paid_date, pago.last_paid_date)) [vuelta.last_paid_date, ida.last_paid_date] = [antes.last_paid_date, pago.last_paid_date];
  if (sigue && antes.is_active !== null && antes.is_active !== pago.is_active) [vuelta.is_active, ida.is_active] = [antes.is_active, pago.is_active !== false];
  // El pago antes que el registro: si el registro no se puede borrar, el pago vuelve a quedar pagado.
  const fallo = await moverPago(p, id, vuelta);
  if (fallo) return fallo;
  const r = await p.rpc("web_delete_tx_item", { p_sync_id: registro, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) {
    await moverPago(p, id, ida);
    return r;
  }
  const borrador = uuid(c.borrador);
  if (borrador) {
    const b = await p.rpc("web_return_draft", { p_sync_id: borrador, p_needs: [], p_payment: movimientoDePago({ ...pago, ...vuelta }, {}), p_row_hlc: p.reloj.siguiente() });
    if (!b.ok) console.error(JSON.stringify({ evento: "web_pendiente_sin_volver", motivo: b.error }));
  }
  return hecho({ id, deshecho: true });
}

/** `POST /api/pagos/asociar {id, dia, registro}`: «Ya lo apunté». */
async function asociar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const [dia, registro] = [diaDe(c.dia), uuid(c.registro)];
  if (!dia) return entrada("dia");
  if (!registro) return entrada("registro");
  const l = await leer(p);
  if (!l.ok) return l;
  const { pago, cal, hoy, enlazadas } = l.v;
  const [tx] = await p.lector.reader.one<{ date: string | null; scheduled_payment_ref: string | null; balance_adjustment_type: string | null; split_expense_id: string | null; split_settlement_id: string | null; split_group_zone_id: string | null }>(
    "tx_items",
    [["select", "sync_id,date,scheduled_payment_ref,balance_adjustment_type,split_expense_id,split_settlement_id,split_group_zone_id"], NOT_DELETED, ["sync_id", `eq.${registro}`]],
    1,
  );
  if (!tx) return NO_ESTA;
  if (!tx.date || tx.scheduled_payment_ref || tx.balance_adjustment_type || tx.split_expense_id || tx.split_settlement_id || tx.split_group_zone_id) return NO;
  const id = pago.sync_id.toLowerCase();
  const alDia = ponerAlDia(pago, enlazadas, hoy, cal);
  const actual = { ...pago, ...alDia };
  const cambio = { ...alDia, ...alAsociar(actual, dia, { id: registro, fecha: tx.date }, enlazadas, cal) };
  const sobran = (await pendientesDe(p.lector, id)).filter((x) => seRetira(actual, x.ocurrencia, dia, cal));
  const e = await enlazar(p, registro, id);
  if (e) return e;
  const fallo = await moverPago(p, id, cambio);
  if (fallo) {
    await enlazar(p, registro, null);
    return fallo;
  }
  await descartar(p, { ...pago, ...cambio }, sobran);
  return hecho({ id, registro });
}

/** `POST /api/pagos/soltar {id, registro, borrar}`: «Ya no está pagado». Van todos los registros del pago de ese mismo día. */
async function soltar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const registro = uuid(c.registro);
  if (!registro) return entrada("registro");
  const l = await leer(p);
  if (!l.ok) return l;
  const { pago, cal, enlazadas } = l.v;
  const este = enlazadas.find((e) => e.id === registro);
  if (!este) return NO_ESTA;
  const dia = dayInZone(este.fecha, cal.tz);
  const suyos = enlazadas.filter((e) => dayInZone(e.fecha, cal.tz) === dia);
  for (const { id } of suyos) {
    if (c.borrar === true) {
      const r = await p.rpc("web_delete_tx_item", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
      if (!r.ok) return r;
    } else {
      const e = await enlazar(p, id, null);
      if (e) return e;
    }
  }
  return hecho({ id: pago.sync_id.toLowerCase(), registros: suyos.length });
}

// ─── Saltar ───────────────────────────────────────────────────────────────────────────────────────────────────

/** `POST /api/pagos/saltar {id, dia, saltar}`: con `saltar: false`, la fecha vuelve y, si ya llegó, su pendiente también. */
async function saltar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const c = cuerpoDe(p);
  const dia = diaDe(c.dia);
  if (!dia) return entrada("dia");
  if (typeof c.saltar !== "boolean") return entrada("saltar");
  const l = await leer(p);
  if (!l.ok) return l;
  const { pago, cal, hoy } = l.v;
  if (pago.is_recurring === false) return NO;
  // Una fecha de hace más de diez años o de dentro de diez no es de ningún calendario que se vea.
  if (dia < addDays(hoy, -3650) || dia > addDays(hoy, 3650)) return entrada("dia");
  const id = pago.sync_id.toLowerCase();
  const claves = skippedKeys(pago as never);
  const clave = skipKey(dia, cal.tz);
  if (claves.has(clave) === c.saltar) return hecho({ id, sin_cambios: true });
  if (c.saltar) claves.add(clave);
  else claves.delete(clave);
  const cambio: CambioDePago = { skipped_dates_raw: [...claves].sort() };
  const sobran = c.saltar ? (await pendientesDe(p.lector, id)).filter((x) => seRetira(pago, x.ocurrencia, dia, cal)) : [];
  const fallo = await moverPago(p, id, cambio);
  if (fallo) return fallo;
  const despues = { ...pago, ...cambio };
  await descartar(p, despues, sobran);
  if (!c.saltar && dia <= hoy && (await yaTienePendiente(p.lector, id, cal, (d) => d.slice(0, 7) === dia.slice(0, 7))) === false) await crearPendiente(p, despues, dia, cal);
  return hecho({ id });
}

export const PAGAR: RutaDeEscritura = { escribir: pagar };
export const DESHACER_PAGO: RutaDeEscritura = { escribir: deshacer };
export const ASOCIAR_PAGO: RutaDeEscritura = { escribir: asociar };
export const SOLTAR_PAGO: RutaDeEscritura = { escribir: soltar };
export const SALTAR_FECHA: RutaDeEscritura = { escribir: saltar };
