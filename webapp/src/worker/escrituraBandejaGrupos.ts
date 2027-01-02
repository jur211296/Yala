/**
 * Los pendientes de grupo de la Bandeja, y llevar uno a un grupo (YAL-852, `web9_11`). Sigue a las hojas del iPhone
 * (`GroupDraftFinalizationLogic`, `DraftService`), según lo que pida el pendiente:
 * - `account`: pagaste tú. La cuenta y, si falta, la categoría. El registro va por el total en la moneda del gasto; lo que
 *   les prestaste a los demás queda en «Grupos», así que en tus gastos cuenta solo tu parte. O se enlaza con uno que ya
 *   apuntaste («¿Ya lo apuntaste?»).
 * - `classify`: pagó otro. Solo la categoría de tu parte: aún no salió dinero de ninguna cuenta tuya.
 * - `settlement`: un pago del grupo. La cuenta a la que entró o de la que salió.
 * - `change`: cambió el monto de un pago que ya registraste. Se ajusta o se deja.
 *
 * El importe, la descripción y las partes de un gasto están cifrados y la base no los ve: se piden al gateway aquí, con el
 * token de la persona. Nada de eso se toma de lo que manda la página.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, type Day } from "../../../shared-core/src/logic/dates";
import { LOAN_TO_GROUPS_NAMES } from "../../../shared-core/src/logic/groups";
import { utcDateKey } from "../../../shared-core/src/logic/fx";
import { num } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { algoCambio, CAMBIO, columnas, contexto, efectivaMs, entrada, leerCuenta, leerSubcategoria, pendiente, uuid, type Contexto, type CuentaFila, type Fallo } from "./escrituraBandeja";
import { grupoMoney, instanteGuardable } from "./escrituraMovimientos";
import { empaquetar } from "./escrituraPersonal";
import { idDeParte } from "./groupsWrite";
import { gastoDelGrupo, nombreDelGrupo, pagoDelGrupo, type WebGroupRows } from "./groups";
import { borradorPorId, type ClaseDeGrupo, type OpcionesDeGrupo } from "./lecturas/bandeja";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

/** Menos de esto no es un préstamo: el céntimo que sobra de un reparto. */
const SIN_PRESTAMO = 0.005;
/** «¿Ya lo apuntaste?» enseña tres como mucho, como la app. */
const MAX_CANDIDATOS = 3;

interface Pata {
  id: string;
  role: "real" | "share" | "loan" | "line";
  amount: number | string;
  classified: boolean;
}

/** Lo que devuelve `web_draft_group_options`. */
interface Opciones {
  kind: ClaseDeGrupo;
  group_id: string;
  needs: string[] | null;
  amount: number | string | null;
  subcategory_ref: string | null;
  currency: string;
  expense_id?: string;
  legs?: Pata[];
  candidates?: { id: string; date: string; local_day: string | null; note: string | null; amount: number | string; account_ref: string; subcategory_ref: string | null }[];
  settlement_id?: string;
  target?: { tx_id: string; tx_amount: number | string; reviewed: number | string; currency: string; account_ref: string | null; date: string } | null;
}

const yaEsta = (o: Opciones) => (o.legs ?? []).some((l) => l.role === "real");
const redondo = (n: number) => Math.round(n * 100) / 100;

async function leerOpciones(p: PeticionDeEscritura, id: string): Promise<{ ok: true; o: Opciones; g: WebGroupRows } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const r = await p.rpc("web_draft_group_options", { p_draft_id: id });
  if (!r.ok) return r;
  const o = r.value as unknown as Opciones;
  const g = p.grupo ? await p.grupo(o.group_id) : null;
  return g ? { ok: true, o, g } : { ok: false, error: "not_allowed" };
}

/** Tus cuentas en esa moneda: ni archivadas ni la de «Grupos», como el selector del iPhone. */
async function misCuentas(ctx: ToolContext, divisa: string): Promise<{ id: string; nombre: string }[]> {
  const { rows } = await ctx.reader.all<{ sync_id: string; name: string | null }>("accounts", [
    ["select", "sync_id,name"],
    NOT_DELETED,
    ["is_system_account", "not.is.true"],
    ["is_archived", "not.is.true"],
    ["currency_code", `eq.${divisa}`],
    ["order", "name.asc,sync_id.asc"],
  ]);
  return rows.map((a) => ({ id: a.sync_id.toLowerCase(), nombre: a.name ?? "" }));
}

async function opciones(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = uuid((p.cuerpo as { id?: unknown } | null)?.id);
  if (!id) return entrada("id");
  const leido = await leerOpciones(p, id);
  if (!leido.ok) return leido;
  const { o, g } = leido;
  const c = await contexto(p.lector, p.nowMs, []);
  const dia = (iso: string | null) => (iso && Number.isFinite(Date.parse(iso)) ? dayInZone(new Date(iso), c.tz) : null);
  const comun = { clase: o.kind, grupo: nombreDelGrupo(g), divisa: o.currency, tuParte: null, yaRegistrado: false, pideCategoria: false, categoria: null, categoriaDelGrupo: null, cuentas: o.kind === "account" || o.kind === "settlement" ? await misCuentas(p.lector, o.currency) : [], candidatos: [], persona: "", cambio: null };
  if (o.kind === "settlement" || o.kind === "change") {
    const pago = pagoDelGrupo(g, o.settlement_id ?? "");
    if (!pago) return { ok: false, error: "not_found" };
    const out: OpcionesDeGrupo = {
      ...comun,
      importe: num(o.amount) ?? 0,
      descripcion: pago.nota ?? "",
      dia: dia(pago.fecha),
      persona: pago.deTi ? pago.a : pago.de,
      cambio: o.target ? { antes: num(o.target.reviewed) ?? 0, registrado: num(o.target.tx_amount) ?? 0, cuenta: o.target.account_ref } : null,
    };
    return { ok: true, body: out };
  }
  const e = gastoDelGrupo(g, o.expense_id ?? "");
  if (!e) return { ok: false, error: "not_found" };
  // La cuenta se pide solo si pagaste tú: un borrador viejo de un gasto que ahora pagó otro lo rehace el iPhone.
  if (o.kind === "account" && !e.pagasteTu) return { ok: false, error: "not_allowed" };
  const diaDelGasto = dia(e.fecha);
  const out: OpcionesDeGrupo = {
    ...comun,
    importe: o.kind === "account" ? -e.importe : -(e.miParte ?? 0),
    descripcion: e.descripcion,
    dia: diaDelGasto,
    tuParte: e.miParte,
    yaRegistrado: o.kind === "account" && yaEsta(o),
    pideCategoria: (o.needs ?? []).includes("subcategory"),
    categoria: o.subcategory_ref?.toLowerCase() ?? null,
    categoriaDelGrupo: e.categoria,
    candidatos: (o.candidates ?? [])
      .map((x) => ({
        id: x.id,
        dia: x.local_day?.slice(0, 10) ?? dia(x.date) ?? "",
        nota: x.note?.trim() || null,
        importe: num(x.amount) ?? 0,
        cuenta: x.account_ref.toLowerCase(),
        categoria: x.subcategory_ref?.toLowerCase() ?? null,
      }))
      .filter((x) => x.dia === diaDelGasto)
      .slice(0, MAX_CANDIDATOS),
  };
  return { ok: true, body: out };
}

// ─── Lo pagado, en tu cuenta ──────────────────────────────────────────────────────────────────────────────────

type GastoDeGrupo = NonNullable<ReturnType<typeof gastoDelGrupo>>;
type Campos = Record<string, unknown>;

/** La cuenta «Grupos» de esa moneda y la subcategoría «Préstamo a grupos», o `null`: las crea el iPhone. */
async function dondeVaElPrestamo(ctx: ToolContext, divisa: string): Promise<{ cuenta: string; categoria: string; subcategoria: string } | null> {
  const [cuentas, { rows: subs }] = await Promise.all([
    ctx.reader.one<{ sync_id: string; name: string | null }>(
      "accounts",
      [["select", "sync_id,name"], NOT_DELETED, ["is_system_account", "is.true"], ["is_archived", "not.is.true"], ["currency_code", `eq.${divisa}`], ["order", "name.asc,sync_id.asc"]],
      1,
    ),
    ctx.reader.all<{ sync_id: string; name: string | null; category_ref: string | null; is_system: boolean | null; is_default_seed: boolean | null }>("subcategories", [
      ["select", "sync_id,name,category_ref,is_system,is_default_seed"],
      NOT_DELETED,
      ["order", "sync_id.asc"],
    ]),
  ]);
  const nombres = new Set(LOAN_TO_GROUPS_NAMES);
  const sub = subs
    .filter((s) => s.category_ref && nombres.has((s.name ?? "").toLowerCase()) && (s.is_system === true || s.is_default_seed === true))
    .sort((a, b) => Number(b.is_system === true) - Number(a.is_system === true))[0];
  return cuentas[0] && sub ? { cuenta: cuentas[0].sync_id.toLowerCase(), categoria: sub.category_ref!.toLowerCase(), subcategoria: sub.sync_id.toLowerCase() } : null;
}

/** Los campos de un registro del gasto: el de tu cuenta (por el total) o el préstamo de «Grupos». */
async function registroDe(
  ctx: ToolContext,
  nowMs: number,
  c: Contexto,
  e: GastoDeGrupo,
  importe: number,
  donde: { cuenta: string; categoria: string | null; subcategoria: string | null; etiquetas?: string[] },
): Promise<{ ok: true; campos: Campos } | Fallo> {
  const ms = e.fecha ? Date.parse(e.fecha) : Number.NaN;
  if (!Number.isFinite(ms)) return entrada("fecha");
  const instante = instanteGuardable(ms, c.tz);
  const book = await loadRates(ctx, utcDateKey(instante) ?? instante.slice(0, 10));
  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: dayInZone(new Date(instante), c.tz) as Day,
    ...grupoMoney(importe, e.divisa, c.preferida, instante, book),
    currency_code: e.divisa,
    note: e.descripcion || null,
    category_ref: donde.categoria,
    subcategory_ref: donde.subcategoria,
    account_ref: donde.cuenta,
    ...(donde.etiquetas?.length ? { tag_refs: donde.etiquetas } : {}),
    created_at: new Date(nowMs).toISOString(),
  });
  return paquete.ok ? { ok: true, campos: paquete.campos } : entrada(paquete.campo);
}

/**
 * El préstamo que queda en «Grupos». `null`: no hace falta (ya está, o el gasto es todo tuyo). `mia`: el registro de tu
 * parte, que pasa a ser el préstamo, con su importe.
 */
async function prestamoDe(ctx: ToolContext, nowMs: number, c: Contexto, e: GastoDeGrupo, mia: Pata | null): Promise<{ ok: true; loan: { id: string; fields: Campos } | null } | Fallo> {
  const parte = mia ? Math.abs(num(mia.amount) ?? 0) : (e.miParte ?? 0);
  const prestado = redondo(e.importe - parte);
  if (prestado <= SIN_PRESTAMO) return { ok: true, loan: null };
  const donde = await dondeVaElPrestamo(ctx, e.divisa);
  if (!donde) return { ok: false, error: "not_allowed" };
  const r = await registroDe(ctx, nowMs, c, e, prestado, donde);
  return r.ok ? { ok: true, loan: { id: mia?.id ?? crypto.randomUUID(), fields: r.campos } } : r;
}

/** La subcategoría elegida, de gasto y no de transferencia. */
async function categoriaDeGasto(ctx: ToolContext, id: string) {
  const s = await leerSubcategoria(ctx, id);
  return s && !s.esIngreso && !s.esTransferencia ? s : null;
}

export const enDivisa = (cuenta: CuentaFila | null, divisa: string): cuenta is CuentaFila =>
  !!cuenta && cuenta.is_archived !== true && cuenta.is_system_account !== true && (cuenta.currency_code ?? "").toUpperCase() === divisa;

/** Lo que la hoja enseñaba es lo que hay ahora: el iPhone o el grupo pudieron cambiarlo mientras se miraba. */
const esLoVisto = (visto: unknown, ahora: number | string | null) => typeof visto === "number" && Math.abs(visto - (num(ahora) ?? 0)) < 0.005;

/** El préstamo que falta al dejar lo pagado en tu cuenta; con el puente encendido ya está. */
const elPrestamo = (ctx: ToolContext, nowMs: number, c: Contexto, e: GastoDeGrupo, legs: readonly Pata[]) =>
  legs.some((l) => l.role === "loan") ? ({ ok: true, loan: null } as const) : prestamoDe(ctx, nowMs, c, e, legs.find((l) => l.role === "share") ?? null);

const hecho = (id: string, r: { value: Record<string, unknown> }): RespuestaDeEscritura => ({
  ok: true,
  body: { id, ...(r.value.already === true ? { ya: true } : {}) },
});

async function completar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { id?: unknown; cuenta?: unknown; subcategoria?: unknown; visto?: unknown };
  const id = uuid(cuerpo.id);
  if (!id) return entrada("id");
  const leido = await leerOpciones(p, id);
  if (!leido.ok) return leido;
  const { o, g } = leido;
  const ctx = p.lector;
  const subId = cuerpo.subcategoria == null || cuerpo.subcategoria === "" ? null : uuid(cuerpo.subcategoria);
  if (o.kind === "change") return { ok: false, error: "not_allowed" };
  if (o.kind === "settlement") return esLoVisto(cuerpo.visto, o.amount) ? registrarPago(p, id, o, cuerpo.cuenta) : CAMBIO;

  // Ya está en una de tus cuentas: la base solo quita el pendiente.
  if (o.kind === "account" && yaEsta(o)) {
    const r = await p.rpc("web_draft_group_account", { p_draft_id: id, p_tx_id: crypto.randomUUID(), p_fields: {}, p_loan: null, p_row_hlc: p.reloj.siguiente() });
    return r.ok ? hecho(id, r) : r;
  }

  const pide = (o.needs ?? []).includes("subcategory");
  const sub = subId ? await categoriaDeGasto(ctx, subId) : null;
  if ((pide || cuerpo.subcategoria) && !sub) return entrada("subcategoria");
  if (o.kind === "classify") {
    if (!sub) return entrada("subcategoria");
    const r = await p.rpc("web_draft_group_classify", { p_draft_id: id, p_category: sub.categoria, p_subcategory: sub.id, p_row_hlc: p.reloj.siguiente() });
    return r.ok ? hecho(id, r) : r;
  }

  const e = gastoDelGrupo(g, o.expense_id ?? "");
  if (!e) return { ok: false, error: "not_found" };
  if (!e.pagasteTu || !(e.importe > 0)) return { ok: false, error: "not_allowed" };
  if (!esLoVisto(cuerpo.visto, -e.importe)) return CAMBIO;
  const cuentaId = uuid(cuerpo.cuenta);
  const cuenta = cuentaId ? await leerCuenta(ctx, cuentaId) : null;
  // Como el selector del iPhone: solo las cuentas en la moneda del gasto.
  if (!enDivisa(cuenta, e.divisa)) return entrada("cuenta");
  const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
  const real = await registroDe(ctx, p.nowMs, c, e, -e.importe, { cuenta: cuentaId!, categoria: sub?.categoria ?? null, subcategoria: sub?.id ?? null });
  if (!real.ok) return real;
  const prestamo = await elPrestamo(ctx, p.nowMs, c, e, o.legs ?? []);
  if (!prestamo.ok) return prestamo;
  const r = await p.rpc("web_draft_group_account", {
    p_draft_id: id,
    p_tx_id: crypto.randomUUID(),
    p_fields: real.campos,
    p_loan: prestamo.loan,
    p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? hecho(id, r) : algoCambio(ctx, id, r);
}

/** «¿Ya lo apuntaste?»: el registro que ya estaba pasa a ser el del gasto. */
async function enlazar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { id?: unknown; registro?: unknown; visto?: unknown };
  const [id, registro] = [uuid(cuerpo.id), uuid(cuerpo.registro)];
  if (!id) return entrada("id");
  if (!registro) return entrada("registro");
  const leido = await leerOpciones(p, id);
  if (!leido.ok) return leido;
  const { o, g } = leido;
  const e = gastoDelGrupo(g, o.expense_id ?? "");
  if (o.kind !== "account" || !e || !e.pagasteTu) return { ok: false, error: "not_allowed" };
  if (!esLoVisto(cuerpo.visto, -e.importe)) return CAMBIO;
  const c = await contexto(p.lector, p.nowMs, []);
  const prestamo = await elPrestamo(p.lector, p.nowMs, c, e, o.legs ?? []);
  if (!prestamo.ok) return prestamo;
  const r = await p.rpc("web_draft_group_link", { p_draft_id: id, p_tx_id: registro, p_loan: prestamo.loan, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? hecho(id, r) : algoCambio(p.lector, id, r);
}

// ─── Los pagos ────────────────────────────────────────────────────────────────────────────────────────────────

/** Un pago del grupo en tu cuenta: el importe, la nota, la fecha y la categoría son los del pendiente. */
async function registrarPago(p: PeticionDeEscritura, id: string, o: Opciones, elegida: unknown): Promise<RespuestaDeEscritura> {
  const ctx = p.lector;
  const cuentaId = uuid(elegida);
  const [cuenta, b] = await Promise.all([cuentaId ? leerCuenta(ctx, cuentaId) : null, borradorPorId(ctx, id)]);
  if (!enDivisa(cuenta, o.currency)) return entrada("cuenta");
  const importe = num(o.amount);
  const ms = b ? efectivaMs(b) : Number.NaN;
  if (!b || !importe || !Number.isFinite(ms)) return { ok: false, error: "not_allowed" };
  const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
  const instante = instanteGuardable(ms, c.tz);
  const [book, sub] = await Promise.all([
    loadRates(ctx, utcDateKey(instante) ?? instante.slice(0, 10)),
    b.subcategory_ref ? leerSubcategoria(ctx, b.subcategory_ref) : null,
  ]);
  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: dayInZone(new Date(instante), c.tz),
    ...grupoMoney(importe, o.currency, c.preferida, instante, book),
    currency_code: o.currency,
    note: b.note?.trim() || null,
    category_ref: sub?.categoria ?? null,
    subcategory_ref: sub?.id ?? null,
    account_ref: cuentaId,
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  const pinta = columnas({
    account_ref: cuentaId,
    cached_account_name: cuenta.name,
    cached_currency_code: o.currency,
    ...(sub ? { cached_subcategory_name: sub.nombre, cached_subcategory_icon: sub.icono, cached_category_color_hex: sub.color } : {}),
  });
  if (!pinta.ok) return entrada(pinta.campo);
  const r = await p.rpc("web_draft_group_settle", {
    p_draft_id: id,
    p_tx_id: crypto.randomUUID(),
    p_fields: paquete.campos,
    p_mark_id: crypto.randomUUID(),
    p_cols: pinta.cols,
    p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? hecho(id, r) : algoCambio(ctx, id, r);
}

/** «Ajustar a S/ 35» o «Dejar en S/ 25». */
async function monto(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { id?: unknown; ajustar?: unknown; visto?: unknown };
  const id = uuid(cuerpo.id);
  if (!id) return entrada("id");
  if (typeof cuerpo.ajustar !== "boolean") return entrada("ajustar");
  let money: Record<string, unknown> | null = null;
  if (cuerpo.ajustar) {
    const leido = await p.rpc("web_draft_group_options", { p_draft_id: id });
    if (!leido.ok) return leido;
    const o = leido.value as unknown as Opciones;
    const importe = num(o.amount);
    if (o.kind !== "change" || !o.target || !importe) return { ok: false, error: "conflict" };
    if (!esLoVisto(cuerpo.visto, importe)) return CAMBIO;
    const instante = new Date(o.target.date).toISOString();
    const [c, book] = await Promise.all([contexto(p.lector, p.nowMs, []), loadRates(p.lector, utcDateKey(instante) ?? instante.slice(0, 10))]);
    money = grupoMoney(importe, o.target.currency, c.preferida, instante, book);
  }
  const r = await p.rpc("web_draft_group_change", { p_draft_id: id, p_money: money, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? hecho(id, r) : r;
}

// ─── Llevar un pendiente a un grupo ───────────────────────────────────────────────────────────────────────────

/** Tu parte de ese gasto en «Grupos», si el iPhone ya la dejó; o que no hay que crear préstamo, porque ya está. */
async function patasDelGasto(ctx: ToolContext, gasto: string, divisa: string): Promise<Pata[]> {
  const [filas, sistema] = await Promise.all([
    ctx.reader.one<{ sync_id: string; amount: number | string; account_ref: string | null }>(
      "tx_items",
      [["select", "sync_id,amount,account_ref"], NOT_DELETED, ["split_expense_id", `in.(${gasto.toUpperCase()},${gasto.toLowerCase()})`], ["order", "sync_id.asc"]],
      20,
    ),
    ctx.reader.all<{ sync_id: string }>("accounts", [["select", "sync_id"], NOT_DELETED, ["is_system_account", "is.true"], ["currency_code", `eq.${divisa}`], ["order", "sync_id.asc"]]),
  ]);
  const deGrupos = new Set(sistema.rows.map((a) => a.sync_id.toLowerCase()));
  return filas.map((t) => ({ id: t.sync_id, amount: t.amount, classified: false, role: !deGrupos.has(t.account_ref?.toLowerCase() ?? "") ? "real" : (num(t.amount) ?? 0) < 0 ? "share" : "loan" }));
}

/**
 * Llevar un pendiente a un grupo va en dos pasos, porque el gasto va cifrado y lo escribe el gateway:
 * 1. Sin `gasto`: ¿sigue pendiente? Contesta el id que tendrá el gasto, siempre el mismo para ese pendiente: repetirlo, o
 *    hacerlo desde dos pestañas, no crea dos gastos en el grupo.
 * 2. Con `gasto`, ya creado por `/api/grupos/gasto`: el pendiente se va, como `handleDraftConvertedToGroupExpense`. Si pagaste
 *    tú y tenía una cuenta en esa moneda, lo pagado queda en ella; si no, el iPhone pregunta la cuenta.
 */
async function llevarAGrupo(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { id?: unknown; grupo?: unknown; gasto?: unknown };
  const [id, gasto] = [uuid(cuerpo.id), uuid(cuerpo.gasto)];
  if (!id) return entrada("id");
  if (!gasto && cuerpo.gasto !== undefined) return entrada("gasto");
  if (typeof cuerpo.grupo !== "string" || !cuerpo.grupo) return entrada("grupo");
  const ctx = p.lector;
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const b = r0.b;
  const g = p.grupo ? await p.grupo(cuerpo.grupo) : null;
  if (!gasto) return g ? { ok: true, body: { id, gasto: await idDeParte(id, 1) } } : { ok: false, error: "not_allowed" };
  const e = g && gastoDelGrupo(g, gasto);
  if (!e) return { ok: false, error: "not_found" };

  const cuentaId = uuid(b.account_ref);
  const cuenta = e.pagasteTu && cuentaId ? await leerCuenta(ctx, cuentaId) : null;
  /** Lo pagado y su préstamo, con lo que haya ahora; `null`: que la cuenta la pregunte el iPhone. */
  const enTuCuenta = async (): Promise<{ campos: Campos; loan: { id: string; fields: Campos } | null } | null> => {
    if (!enDivisa(cuenta, e.divisa)) return null;
    const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
    const subId = uuid(b.subcategory_ref);
    const sub = subId ? await categoriaDeGasto(ctx, subId) : null;
    const etiquetas = (b.tag_refs ?? []).map(uuid).filter((t): t is string => !!t);
    const [real, prestamo] = await Promise.all([
      registroDe(ctx, p.nowMs, c, e, -e.importe, { cuenta: cuentaId!, categoria: sub?.categoria ?? null, subcategoria: sub?.id ?? null, etiquetas }),
      patasDelGasto(ctx, gasto, e.divisa).then((patas) => elPrestamo(ctx, p.nowMs, c, e, patas)),
    ]);
    // Sin dónde dejar el préstamo, el gasto contaría entero.
    return real.ok && prestamo.ok ? { campos: real.campos, loan: prestamo.loan } : null;
  };
  const mandar = (x: Awaited<ReturnType<typeof enTuCuenta>>) =>
    p.rpc("web_draft_to_group", {
      p_draft_id: id,
      p_group_id: cuerpo.grupo,
      p_expense_id: gasto,
      p_tx_id: x ? crypto.randomUUID() : null,
      p_fields: x?.campos ?? null,
      p_loan: x?.loan ?? null,
      p_row_hlc: p.reloj.siguiente(),
    });
  const primero = await enTuCuenta();
  let r = await mandar(primero);
  // El iPhone, abierto a la vez, pudo dejar tu parte entre la lectura y la escritura: se vuelve a leer. Si aun así no cuadra,
  // el gasto ya está en el grupo y lo que importa es que el pendiente se vaya: la cuenta la pregunta el iPhone.
  if (!r.ok && r.error === "conflict" && primero) r = await mandar(await enTuCuenta());
  if (!r.ok && (r.error === "conflict" || r.error === "not_allowed") && primero) r = await mandar(null);
  return r.ok ? { ok: true, body: { id } } : r;
}

export const OPCIONES_DE_GRUPO: RutaDeEscritura = { escribir: opciones };
export const COMPLETAR_DE_GRUPO: RutaDeEscritura = { escribir: completar };
export const ENLAZAR_DE_GRUPO: RutaDeEscritura = { escribir: enlazar };
export const MONTO_DE_GRUPO: RutaDeEscritura = { escribir: monto };
export const LLEVAR_A_GRUPO: RutaDeEscritura = { escribir: llevarAGrupo };
