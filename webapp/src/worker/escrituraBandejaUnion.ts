/**
 * Lo que la Bandeja de la web hace desde YAL-821 además de guardar, editar y descartar (`escrituraBandeja.ts`):
 * - «Volver a pendientes» y «Eliminar para siempre» en Archivados;
 * - «Es el mismo» (dos pendientes del mismo gasto) y «Sí, es ese pago» (un cargo que es un pago planificado);
 * - «Separar» lo que se unió, aquí o en el iPhone.
 *
 * Todo por las funciones de `web9_01`, cada una en una transacción. Sin ella, 409 `escritura_apagada`. Qué dato manda al
 * unir y qué vuelve al separar es la regla del iPhone (`bandejaUnion.ts`); el texto crudo de cada fuente lo pone la base.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, zonedDayStartUtc } from "../../../shared-core/src/logic/dates";
import { skipKey, skippedKeys } from "../../../shared-core/src/logic/schedule";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { alDevolver, type CambioDePago, type PagoDeBandeja } from "./bandejaPagos";
import { camposAlSeparar, camposUnidos, type Campos, type Candidato, type Consumo, type Hechos, type Miembro } from "./bandejaUnion";
import { calendario, columnas, entrada, lazoDe, leerCuenta, movimientoDePago, pagoPorId, pendiente, uuid } from "./escrituraBandeja";
import { borradorPorId, type FilaBorrador } from "./lecturas/bandeja";
import { camposDe, entradaDe, fechaDeOcurrencia, hechosDe, importeDelPago, leerLazos, type Lazo } from "./lecturas/bandejaLazos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const APAGADA: RespuestaDeEscritura = { ok: false, error: "disabled" };
const DE_PAGO = new Set(["scheduledPayment", "subscription", "groupScheduledExpense"]);

const deCuerpo = (p: PeticionDeEscritura, campo: string) => uuid((p.cuerpo as Record<string, unknown> | null)?.[campo]);
const hecho = (body: Record<string, unknown>): RespuestaDeEscritura => ({ ok: true, status: 200, body });
const numero = (v: unknown) => {
  const n = v === null || v === undefined || v === "" ? Number.NaN : Number(v);
  return Number.isFinite(n) ? n : null;
};

/** La cuenta, si existe y no se borró. */
async function cuentaViva(ctx: ToolContext, id: string | null | undefined) {
  const u = uuid(id);
  return u ? await leerCuenta(ctx, u) : null;
}
async function subcategoriaViva(ctx: ToolContext, id: string | null | undefined): Promise<string | null> {
  const u = uuid(id);
  if (!u) return null;
  const [f] = await ctx.reader.one<{ sync_id: string }>("subcategories", [["select", "sync_id"], NOT_DELETED, ["sync_id", `eq.${u}`]], 1);
  return f ? u : null;
}
/** `DraftBuilder.computeNeedsUserInput`. */
const loQueFalta = (cuenta: unknown, sub: unknown, importe: unknown) => [
  ...(cuenta ? [] : ["account"]),
  ...(sub ? [] : ["subcategory"]),
  ...(importe === null || importe === undefined ? ["amount"] : []),
];

// ─── Archivados ───────────────────────────────────────────────────────────────────────────────────────────────

async function devolver(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = deCuerpo(p, "id");
  if (!id) return entrada("id");
  const ctx = p.lector;
  const [b, lazos] = await Promise.all([borradorPorId(ctx, id), leerLazos(ctx, [["sync_id", `eq.${id}`]])]);
  if (!b) return { ok: false, error: "not_found" };
  if (!lazos) return APAGADA;
  const lazo = lazos.get(id);
  const pago = await pagoPorId(ctx, lazo?.payment_ref);
  const [cuenta, sub] = await Promise.all([cuentaViva(ctx, b.account_ref), subcategoriaViva(ctx, b.subcategory_ref)]);
  let cambio: CambioDePago = {};
  const ocurrencia = fechaDeOcurrencia(b, lazo);
  if (pago && ocurrencia && DE_PAGO.has(b.source_type_raw ?? "")) cambio = alDevolver(pago, ocurrencia, await calendario(ctx));
  const r = await p.rpc("web_return_draft", {
    p_sync_id: id,
    p_needs: loQueFalta(cuenta, sub, numero(b.amount)),
    p_payment: movimientoDePago(pago, cambio),
    p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? hecho({ id }) : r;
}

async function eliminar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = deCuerpo(p, "id");
  if (!id) return entrada("id");
  const r = await p.rpc("web_delete_draft", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? hecho({ id }) : r;
}

// ─── Unir ─────────────────────────────────────────────────────────────────────────────────────────────────────

interface Lado {
  b: FilaBorrador;
  lazo: Lazo;
  divisaCuenta: string | null;
}
async function lado(ctx: ToolContext, id: string): Promise<{ ok: true; v: Lado } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const r = await pendiente(ctx, id);
  if (!r.ok) return r;
  const lazo = await lazoDe(ctx, id);
  if (!lazo) return { ok: false, error: "disabled" };
  return { ok: true, v: { b: r.b, lazo, divisaCuenta: (await cuentaViva(ctx, r.b.account_ref))?.currency_code ?? null } };
}

/** Lo absorbido, sin su texto crudo. Si ya tenía algo unido, vuelve a lo que era antes; lo suyo lo añade la base. */
function miembroDe(l: Lado, hechos: Hechos, campos: Campos, ahora: number): Miembro {
  const { b } = l;
  const out: Miembro = {
    facts: hechos,
    fields: campos,
    sourceTypeRaw: b.source_type_raw ?? "manual",
    createdAt: b.created_at ? Date.parse(b.created_at) : ahora,
    joinedAt: ahora,
  };
  if (b.evidence) out.evidence = b.evidence;
  const confianza = { confidenceAmount: b.confidence_amount, confidenceDate: b.confidence_date, confidenceMerchant: b.confidence_merchant, confidenceSubcategory: b.confidence_subcategory };
  for (const [k, v] of Object.entries(confianza)) {
    const n = numero(v);
    if (n !== null) out[k as keyof typeof confianza] = n;
  }
  return out;
}

interface Union {
  sostiene: string;
  llega: Lado;
  antes: Campos;
  fuente: Hechos;
  consumo: Consumo;
  importeSostiene: number | null;
  unidos: number;
  estimado?: boolean;
  /** El borrador del pago, si se crea ahora. */
  nuevo?: Record<string, unknown>;
  vence?: string;
}

async function unirEn(p: PeticionDeEscritura, u: Union): Promise<RespuestaDeEscritura> {
  const ctx = p.lector;
  const r = u.llega.lazo.join_info;
  const hechos = r ? r.holderSource : hechosDe(u.llega.b, u.llega.lazo, u.llega.divisaCuenta);
  if (!hechos) return { ok: false, error: "not_allowed" };
  const llega = camposDe(u.llega.b);
  const despues = camposUnidos(u.antes, llega, u.consumo);
  const [cuenta, sub] = await Promise.all([cuentaViva(ctx, despues.accountShortcutID), subcategoriaViva(ctx, despues.subcategoryShortcutID)]);
  if (cuenta?.currency_code) despues.cachedCurrencyCode = cuenta.currency_code.toUpperCase();
  const plano: Record<string, unknown> = {
    note: despues.note,
    amount: despues.amount ?? null,
    date: despues.date === undefined ? null : new Date(despues.date).toISOString(),
    cached_currency_code: despues.cachedCurrencyCode ?? null,
    needs_user_input: loQueFalta(cuenta, sub, despues.amount),
  };
  if (!u.antes.accountShortcutID && cuenta) plano.account_ref = cuenta.sync_id.toLowerCase();
  if (!u.antes.subcategoryShortcutID && sub) Object.assign(plano, { subcategory_ref: sub, confidence_subcategory: u.llega.b.confidence_subcategory ?? null });
  const cols = columnas(plano);
  if (!cols.ok) return entrada(cols.campo);
  const nuevo = u.nuevo ? columnas(u.nuevo) : null;
  if (nuevo && !nuevo.ok) return entrada(nuevo.campo);
  const res = await p.rpc("web_join_drafts", {
    p_holder_id: u.sostiene,
    p_arriving_id: u.llega.b.sync_id.toLowerCase(),
    p_new_holder: nuevo?.ok ? nuevo.cols : null,
    p_cols: cols.cols,
    p_join: {
      source: u.fuente,
      before: u.antes,
      after: despues,
      member: miembroDe(u.llega, hechos, r ? r.holderBefore : llega, p.nowMs),
      ...(u.estimado === undefined ? {} : { estimate: u.estimado }),
      expect: {
        arriving_amount: numero(u.llega.b.amount),
        holder_amount: u.importeSostiene,
        arriving_members: r?.members.length ?? 0,
        holder_members: u.unidos,
        ...(u.vence ? { next_due: u.vence } : {}),
      },
    },
    p_row_hlc: p.reloj.siguiente(),
  });
  return res.ok ? hecho({ id: u.sostiene, unido: u.llega.b.sync_id }) : res;
}

/** Cada fuente cuenta el gasto una vez: con una repetida no son el mismo. `null`: hay una repetida. */
function juntar(a: Consumo, b: Consumo): Consumo | null {
  return b.some((x) => a.some((y) => y.fuente === x.fuente)) ? null : [...a, ...b];
}

/** «Es el mismo». */
async function unir(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const idA = deCuerpo(p, "sostiene");
  const idB = deCuerpo(p, "llega");
  if (!idA) return entrada("sostiene");
  if (!idB || idB === idA) return entrada("llega");
  const [a, b] = await Promise.all([lado(p.lector, idA), lado(p.lector, idB)]);
  if (!a.ok) return a;
  if (!b.ok) return b;
  const ea = entradaDe(a.v.b, a.v.lazo, a.v.divisaCuenta);
  const eb = entradaDe(b.v.b, b.v.lazo, b.v.divisaCuenta);
  if (!ea || !eb || !eb.suelto) return { ok: false, error: "not_allowed" };
  const consumo = juntar(ea.consumo, eb.consumo);
  const fuente = a.v.lazo.join_info?.holderSource ?? hechosDe(a.v.b, a.v.lazo, a.v.divisaCuenta);
  if (!consumo || !fuente) return { ok: false, error: "conflict" };
  return unirEn(p, {
    sostiene: idA,
    llega: b.v,
    antes: camposDe(a.v.b),
    fuente,
    consumo,
    importeSostiene: numero(a.v.b.amount),
    unidos: a.v.lazo.join_info?.members.length ?? 0,
  });
}

/** «Sí, es ese pago»: el cargo completa el pendiente del pago; si aún no lo tenía, se crea para su próxima fecha. */
async function esEsePago(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = deCuerpo(p, "id");
  const idPago = deCuerpo(p, "pago");
  if (!id) return entrada("id");
  if (!idPago) return entrada("pago");
  const ctx = p.lector;
  const l = await lado(ctx, id);
  if (!l.ok) return l;
  const suya = entradaDe(l.v.b, l.v.lazo, l.v.divisaCuenta);
  if (!suya || l.v.lazo.payment_ref) return { ok: false, error: "not_allowed" };
  const pago = await pagoPorId(ctx, idPago);
  if (!pago || !pago.next_due_date) return { ok: false, error: "not_found" };
  if (pago.group_zone_id) return { ok: false, error: "not_allowed" };
  if (pago.is_active === false) return { ok: false, error: "conflict" };

  const suyos = await leerLazos(ctx, [["payment_ref", `eq.${idPago}`], ["status_raw", "eq.pending"]]);
  const filas = (await Promise.all([...(suyos?.keys() ?? [])].map((k) => borradorPorId(ctx, k)))).filter((b): b is FilaBorrador => !!b);
  const cuando = (b: FilaBorrador) => Date.parse(b.date ?? b.created_at ?? "") || 0;
  const actual = filas.sort((x, y) => cuando(x) - cuando(y))[0];
  const estimado = pago.is_variable_amount === true;
  const planificado = (importe: number, moneda: string | null, fecha: number, cuenta: string | null, nota: string): Candidato => ({
    fuente: "planned", importe, moneda, fecha, horaExacta: false, cuenta, last4: null, comercio: nota,
  });

  if (actual) {
    const lazo = suyos?.get(actual.sync_id.toLowerCase());
    if (!lazo || (lazo.joined && !lazo.join_info)) return { ok: false, error: "not_allowed" };
    const divisa = (await cuentaViva(ctx, actual.account_ref))?.currency_code ?? actual.cached_currency_code ?? pago.currency_code;
    const suConsumo = lazo.join_info
      ? entradaDe(actual, lazo, divisa)?.consumo
      : [planificado(numero(actual.amount) ?? importeDelPago(pago), divisa?.toUpperCase() ?? null, cuando(actual), actual.account_ref?.toLowerCase() ?? null, actual.note ?? "")];
    const consumo = suConsumo && juntar(suConsumo, suya.consumo);
    if (!consumo) return { ok: false, error: "conflict" };
    return unirEn(p, {
      sostiene: actual.sync_id.toLowerCase(),
      llega: l.v,
      antes: camposDe(actual),
      fuente: lazo.join_info?.holderSource ?? { source: "planned", ...(divisa ? { currencyCode: divisa.toUpperCase() } : {}), hasExactTime: false },
      consumo,
      importeSostiene: numero(actual.amount),
      unidos: lazo.join_info?.members.length ?? 0,
      estimado,
    });
  }

  const cal = await calendario(ctx);
  const dia = dayInZone(pago.next_due_date, cal.tz);
  if (skippedKeys(pago as never).has(skipKey(dia, cal.tz)) || (pago.last_paid_date && dayInZone(pago.last_paid_date, cal.tz) >= dia)) {
    return { ok: false, error: "conflict" };
  }
  const nuevo = await borradorDelPago(ctx, pago, zonedDayStartUtc(dia, cal.tz).toISOString(), p.nowMs);
  const consumo = juntar([planificado(nuevo.fila.amount, pago.currency_code?.toUpperCase() ?? null, Date.parse(nuevo.fila.date), nuevo.fila.account_ref, nuevo.fila.note)], suya.consumo);
  if (!consumo) return { ok: false, error: "conflict" };
  return unirEn(p, {
    sostiene: crypto.randomUUID(),
    llega: l.v,
    antes: camposDe(nuevo.fila as unknown as FilaBorrador),
    fuente: { source: "planned", ...(pago.currency_code ? { currencyCode: pago.currency_code.toUpperCase() } : {}), hasExactTime: false },
    consumo,
    importeSostiene: nuevo.fila.amount,
    unidos: 0,
    estimado,
    nuevo: nuevo.fila,
    vence: pago.next_due_date,
  });
}

/** El pendiente que el iPhone crearía ese día (`ScheduledPaymentDraftService.createDraft`). */
async function borradorDelPago(ctx: ToolContext, pago: PagoDeBandeja, date: string, ahora: number) {
  const [cuenta, sub] = await Promise.all([cuentaViva(ctx, pago.account_ref), subcategoriaViva(ctx, pago.subcategory_ref)]);
  return {
    fila: {
      note: pago.name ?? "",
      amount: importeDelPago(pago),
      date,
      account_ref: cuenta?.sync_id.toLowerCase() ?? null,
      subcategory_ref: sub,
      ...(pago.tag_refs?.length ? { tag_refs: pago.tag_refs } : {}),
      source_type_raw: pago.payment_category === "subscription" ? "subscription" : "scheduledPayment",
      evidence: pago.note || null,
      confidence_amount: "1.0",
      confidence_date: "1.0",
      confidence_merchant: "1.0",
      confidence_subcategory: sub ? "1.0" : null,
      needs_user_input: loQueFalta(cuenta, sub, 0),
      created_at: new Date(ahora).toISOString(),
      source_scheduled_payment_ref: pago.sync_id.toLowerCase(),
    },
  };
}

// ─── Separar ──────────────────────────────────────────────────────────────────────────────────────────────────

async function separar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = deCuerpo(p, "id");
  if (!id) return entrada("id");
  const ctx = p.lector;
  const l = await lado(ctx, id);
  if (!l.ok) return l;
  const r = l.v.lazo.join_info;
  if (!r) return { ok: false, error: l.v.lazo.joined ? "not_allowed" : "conflict" };
  const { b } = l.v;

  let propias: Record<string, unknown> | null = null;
  if (!r.holderCreatedByJoin) {
    const vuelve = camposAlSeparar(camposDe(b), r);
    const cuentaId = "accountShortcutID" in vuelve ? (vuelve.accountShortcutID as string | null) : b.account_ref;
    const subId = "subcategoryShortcutID" in vuelve ? (vuelve.subcategoryShortcutID as string | null) : b.subcategory_ref;
    const [cuenta, sub] = await Promise.all([cuentaViva(ctx, cuentaId), subcategoriaViva(ctx, subId)]);
    const importe = "amount" in vuelve ? (vuelve.amount as number | null) : numero(b.amount);
    const plano: Record<string, unknown> = {
      cached_currency_code: cuenta?.currency_code?.toUpperCase() ?? r.holderBefore.cachedCurrencyCode ?? null,
      needs_user_input: loQueFalta(cuenta, sub, importe),
    };
    if ("note" in vuelve) plano.note = vuelve.note ?? "";
    if ("amount" in vuelve) plano.amount = importe;
    if ("date" in vuelve) plano.date = typeof vuelve.date === "number" ? new Date(vuelve.date).toISOString() : null;
    if ("accountShortcutID" in vuelve) plano.account_ref = cuenta?.sync_id.toLowerCase() ?? null;
    if ("subcategoryShortcutID" in vuelve) plano.subcategory_ref = sub;
    if (!sub) plano.confidence_subcategory = null;
    const c = columnas(plano);
    if (!c.ok) return entrada(c.campo);
    propias = c.cols;
  }

  const importeDelQueSostiene = propias && "amount" in propias ? numero(propias.amount) : numero(b.amount);
  const miembros: { id: string; cols: Record<string, unknown> }[] = [];
  for (const m of r.members) {
    const [cuenta, sub] = await Promise.all([cuentaViva(ctx, m.fields.accountShortcutID), subcategoriaViva(ctx, m.fields.subcategoryShortcutID)]);
    const texto = (n: number | undefined) => (n === undefined || n === null ? null : Number.isInteger(n) ? n.toFixed(1) : String(n));
    const c = columnas({
      note: m.fields.note,
      amount: m.fields.amount ?? null,
      date: m.fields.date === undefined ? null : new Date(m.fields.date).toISOString(),
      account_ref: cuenta?.sync_id.toLowerCase() ?? null,
      subcategory_ref: sub,
      source_type_raw: m.sourceTypeRaw,
      evidence: m.evidence ?? null,
      confidence_amount: texto(m.confidenceAmount),
      confidence_date: texto(m.confidenceDate),
      confidence_merchant: texto(m.confidenceMerchant),
      confidence_subcategory: sub ? texto(m.confidenceSubcategory) : null,
      needs_user_input: loQueFalta(cuenta, sub, m.fields.amount),
      cached_currency_code: cuenta?.currency_code?.toUpperCase() ?? m.fields.cachedCurrencyCode ?? null,
      created_at: new Date(m.createdAt).toISOString(),
    });
    if (!c.ok) return entrada(c.campo);
    miembros.push({ id: crypto.randomUUID(), cols: c.cols });
  }
  const res = await p.rpc("web_separate_draft", { p_sync_id: id, p_cols: propias, p_members: miembros, p_row_hlc: p.reloj.siguiente() });
  // Quiénes quedan y con qué importe: la página recuerda que son distintos para no volver a preguntar.
  const separados = [
    ...(r.holderCreatedByJoin ? [] : [{ id, importe: importeDelQueSostiene }]),
    ...miembros.map((m) => ({ id: m.id, importe: numero(m.cols.amount) })),
  ];
  return res.ok ? hecho({ id, separados }) : res;
}

export const DEVOLVER_BORRADOR: RutaDeEscritura = { escribir: devolver };
export const ELIMINAR_BORRADOR: RutaDeEscritura = { escribir: eliminar };
export const UNIR_BORRADORES: RutaDeEscritura = { escribir: unir };
export const ES_ESE_PAGO: RutaDeEscritura = { escribir: esEsePago };
export const SEPARAR_BORRADOR: RutaDeEscritura = { escribir: separar };
