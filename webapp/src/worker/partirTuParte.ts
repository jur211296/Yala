/**
 * «Partir tu parte» de un gasto de grupo (YAL-850): tu parte repartida en líneas, cada una un gasto con su categoría o una
 * recarga a una cuenta tuya (S/ 510 que pagó Pía = 500 que pasan a Sip + 10 de comisión). Port de `GroupSplitLinesRecipe`,
 * `GroupSplitLinesEditorLogic`, `GroupSplitLinesService` y `GroupTransactionBridge+SplitLines` de la app.
 *
 * La web escribe la receta Y las patas que el puente del iPhone sacaría de ella, con sus mismas marcas e ids de línea: así las
 * cifras cuadran al momento, y en su siguiente pasada el iPhone las encuentra por la marca y las actualiza en su sitio. La base
 * (`web_set_share_lines`, web9_10) comprueba que tu parte no cambie y guarda todo o nada.
 *
 * LA PATA QUE LLEVA LA RECETA. Si pagaste tú, la real, que sigue en −total; el préstamo engorda en lo que suman las demás líneas.
 * Si pagó otro, la de «Grupos», que pasa a valer la línea ancla: la primera de gasto o, si no hay ninguna, la primera.
 * Una recarga es un par de transferencia; su entrada no lleva el gasto. Las reglas de la receta están en `recetaDeTuParte.ts`.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { num } from "../../../shared-core/src/logic/types";
import { LOAN_TO_GROUPS_NAMES } from "../../../shared-core/src/logic/groups";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import { claveDe, contexto, grupoMoney, subcategoriasDeTransferencia, tasaGuardada } from "./escrituraMovimientos";
import { ancla, deUnidades, escribirReceta, leerReceta, LINEAS_MAX, marcaDe, sePuedeGuardar, unidades, type Linea, type ParaPartir } from "./recetaDeTuParte";
import { deSistema } from "./subcategoriasDeSistema";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// ─── Las patas del gasto ───────────────────────────────────────────────────────────────────────────────────────

/** Una fila de `web_share_lines`. */
export interface PataDelGasto {
  id: string;
  seq: number;
  /** Lleva el gasto; `false`: la entrada de una recarga. */
  leg: boolean;
  amount: number | string | null;
  currency_code: string | null;
  date: string | null;
  local_day: string | null;
  note: string | null;
  account_ref: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  tag_refs: string[] | null;
  type: string | null;
  pair: string | null;
  lines: string | null;
  kind: "leg" | "recipe" | null;
  zone: string | null;
  split_total_amount: number | string | null;
  split_type: string | null;
  exchange_rate: number | string | null;
  preferred_currency_code: string | null;
  is_exchange_rate_provisional: boolean | null;
  /** En una cuenta de sistema. `null`: su cuenta no está. */
  system: boolean | null;
}
interface Leido {
  expense: string;
  bridge: boolean;
  rows: PataDelGasto[];
}
interface Cuenta {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
}
interface Sub {
  sync_id: string;
  name: string | null;
  category_ref: string | null;
  is_system: boolean | null;
  is_default_seed: boolean | null;
}
interface Estado {
  para: ParaPartir;
  leido: Leido;
  titular: PataDelGasto;
  prestamo: PataDelGasto | null;
  /** La cuenta «Grupos» de esa moneda. */
  sistema: string;
  subPrestamo: Sub | null;
  subs: ReadonlyMap<string, Sub>;
  ingreso: ReadonlyMap<string, boolean>;
}

const min = (v: string | null | undefined) => (v ?? "").toLowerCase();
const monto = (f: PataDelGasto) => num(f.amount) ?? 0;

/** Qué se puede partir y con qué líneas abre, o `null` si no se ofrece (`GroupSplitLinesEntryLogic.offersSplit`). */
async function estadoDe(ctx: ToolContext, leido: Leido): Promise<Estado | null> {
  if (!leido.bridge) return null;
  const [{ rows: cuentas }, { rows: subs }, { rows: cats }] = await Promise.all([
    ctx.reader.all<Cuenta>("accounts", [["select", "sync_id,name,currency_code,is_archived,is_system_account"], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<Sub>("subcategories", [["select", "sync_id,name,category_ref,is_system,is_default_seed"], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<{ sync_id: string; is_income: boolean | null }>("categories", [["select", "sync_id,is_income"], NOT_DELETED, ["order", "sync_id.asc"]]),
  ]);
  const porId = new Map(subs.map((s) => [min(s.sync_id), s]));
  const subDeSistema = (f: PataDelGasto) => {
    const s = porId.get(min(f.subcategory_ref));
    return !!s && (deSistema(s) || esPrestamo(s));
  };
  const patas = leido.rows.filter((f) => f.leg);
  // Sin su cuenta no se sabe si una pata es real: no se toca.
  if (patas.some((f) => f.system === null)) return null;
  const real = patas.find((f) => f.system === false && f.kind !== "leg" && monto(f) < 0 && f.type === null);
  const deGrupos = patas
    .filter((f) => f.system === true && f.kind !== "leg" && monto(f) < 0 && (f.type === "transfer" || (f.type === null && (f.kind === "recipe" || !subDeSistema(f)))))
    .sort((a, b) => Number(b.kind === "recipe") - Number(a.kind === "recipe"));
  const titular = real ?? deGrupos[0];
  if (!titular) return null;
  const divisa = (titular.currency_code ?? "").toUpperCase();
  const guardado = leerReceta(titular.lines);
  if (!divisa || guardado.tipo === "posterior" || patas.some((f) => (f.currency_code ?? "").toUpperCase() !== divisa)) return null;
  const prestamo = real ? (patas.find((f) => f.system === true && f.kind === null && f.type === null && monto(f) > 0) ?? null) : null;
  const sistema = min((prestamo ?? patas.find((f) => f.system === true))?.account_ref) || min(cuentas.find((c) => c.is_system_account === true && (c.currency_code ?? "").toUpperCase() === divisa)?.sync_id);
  const subPrestamo = subs.find((s) => esPrestamo(s) && s.is_system === true) ?? subs.find(esPrestamo) ?? null;
  // Sin la cuenta «Grupos», o sin con qué apuntar lo que te deben, las líneas no tienen dónde ir: las crea el iPhone.
  if (!sistema || (real && !prestamo && !subPrestamo)) return null;
  const parte = Math.round(-patas.reduce((s, f) => s + monto(f), 0) * 10_000) / 10_000;
  if (!(parte > 0)) return null;
  const nombre = (id: string | null) => cuentas.find((c) => min(c.sync_id) === min(id))?.name ?? "";
  const subcategoria = titular.type === null && !subDeSistema(titular) ? min(titular.subcategory_ref) || null : null;
  return {
    leido, titular, prestamo, sistema, subPrestamo, subs: porId,
    ingreso: new Map(cats.map((c) => [min(c.sync_id), c.is_income === true])),
    para: {
      id: titular.id,
      nombre: (real ? (prestamo?.note ?? titular.note) : titular.note) ?? "",
      total: num(titular.split_total_amount) ?? Math.abs(monto(titular)),
      parte: deUnidades(unidades(parte, divisa), divisa),
      divisa,
      pagasteTu: !!real,
      origen: nombre(real ? titular.account_ref : sistema),
      destinos: cuentas
        .filter((c) => c.is_system_account !== true && c.is_archived !== true && (c.currency_code ?? "").toUpperCase() === divisa && min(c.sync_id) !== min(real?.account_ref))
        .map((c) => ({ id: min(c.sync_id), nombre: c.name ?? "" }))
        .sort((a, b) => a.nombre.localeCompare(b.nombre)),
      lineas: guardado.tipo === "receta" ? guardado.lineas : [{ id: crypto.randomUUID().toUpperCase(), tipo: "gasto", importe: deUnidades(unidades(parte, divisa), divisa), subcategoria, cuenta: null }],
      grupo: titular.zone,
      gasto: leido.expense.toLowerCase(),
    },
  };
}
const esPrestamo = (s: Sub) => (s.is_system === true || s.is_default_seed === true) && LOAN_TO_GROUPS_NAMES.includes((s.name ?? "").toLowerCase());

// ─── Lo que se escribe ─────────────────────────────────────────────────────────────────────────────────────────

type Plano = Record<string, unknown>;
export interface Escritura {
  id: string;
  /** `null`: nueva. */
  seq: number | null;
  plano: Plano;
}

/**
 * Las filas que dejan tu parte como dicen `lineas`: la receta en la pata conservada, una pata por cada línea que no es la ancla,
 * la entrada de cada recarga y el préstamo al día. Lo que sobra se borra. `dinero` da el grupo `money` de un importe.
 */
export function plan(
  e: Pick<Estado, "leido" | "titular" | "prestamo" | "sistema" | "subPrestamo" | "subs" | "para">,
  lineas: readonly Linea[],
  transferencia: { salida: Pick<Sub, "sync_id" | "category_ref"> | null; entrada: Pick<Sub, "sync_id" | "category_ref"> | null },
  dinero: (importe: number) => Plano,
  ahora: string,
): { escribir: Escritura[]; borrar: { id: string; seq: number }[] } {
  const { titular, para } = e;
  const escribir: Escritura[] = [];
  const usadas = new Set<string>([titular.id]);
  const laAncla = ancla(lineas, para.pagasteTu);
  const receta = escribirReceta(lineas);
  const derivadas = receta === null ? [] : lineas.filter((l) => l !== laAncla);
  const categoria = (id: string | null) => ({ subcategory_ref: id, category_ref: e.subs.get(min(id))?.category_ref ?? null });
  const deTransferencia = (s: Pick<Sub, "sync_id" | "category_ref"> | null) => ({ subcategory_ref: s?.sync_id ?? null, category_ref: s?.category_ref ?? null });
  const recarga = (l: Linea) => ({ balance_adjustment_type: "transfer", transfer_pair_id: l.id.toUpperCase() });
  const nota = para.nombre || null;
  const comun = { currency_code: para.divisa, date: titular.date, local_day: titular.local_day, note: nota };
  const reparto = { split_total_amount: titular.split_total_amount, split_type: titular.split_type, split_my_value: null, split_divisor: null };

  // La pata conservada. Lo que pagaste no cambia de importe: su tasa y su conversión se quedan.
  escribir.push({
    id: titular.id,
    seq: titular.seq,
    plano: {
      split_lines_raw: receta,
      ...(laAncla?.tipo === "gasto" ? categoria(laAncla.subcategoria) : {}),
      ...(para.pagasteTu
        ? {}
        : {
            ...dinero(-laAncla!.importe),
            ...(laAncla!.tipo === "recarga" ? { ...recarga(laAncla!), ...deTransferencia(transferencia.salida) } : { balance_adjustment_type: null, transfer_pair_id: null }),
          }),
    },
  });

  /** La fila que ya hay para esa línea (una sola: las copias sobran). */
  const deLaLinea = (id: string, entrada: boolean) =>
    e.leido.rows.find((f) => f.leg !== entrada && !usadas.has(f.id) && f.kind === "leg" && (() => { const g = leerReceta(f.lines); return g.tipo === "marca" && g.de === id.toUpperCase(); })());
  const poner = (l: Linea, entrada: boolean, plano: Plano) => {
    const f = deLaLinea(l.id, entrada);
    if (f) usadas.add(f.id);
    escribir.push({ id: f?.id ?? crypto.randomUUID(), seq: f?.seq ?? null, plano: { ...comun, ...plano, split_lines_raw: marcaDe(l.id), ...(f ? {} : { created_at: ahora }) } });
  };
  for (const l of derivadas) {
    poner(l, false, {
      ...dinero(-l.importe),
      account_ref: e.sistema,
      split_expense_id: e.leido.expense,
      split_group_zone_id: titular.zone,
      ...reparto,
      ...(l.tipo === "recarga"
        ? { ...recarga(l), ...deTransferencia(transferencia.salida) }
        : { ...categoria(l.subcategoria), balance_adjustment_type: null, transfer_pair_id: null, tag_refs: titular.tag_refs ?? [] }),
    });
  }
  for (const l of receta === null ? [] : lineas.filter((x) => x.tipo === "recarga")) {
    poner(l, true, { ...dinero(l.importe), account_ref: l.cuenta, ...recarga(l), ...deTransferencia(transferencia.entrada) });
  }

  // Lo que te deben, más lo que las líneas apuntan en «Grupos».
  if (para.pagasteTu) {
    const total = unidades(-monto(titular), para.divisa) - unidades(para.parte, para.divisa) + derivadas.reduce((s, l) => s + unidades(l.importe, para.divisa), 0);
    if (e.prestamo) {
      usadas.add(e.prestamo.id);
      if (total > 0) {
        if (unidades(monto(e.prestamo), para.divisa) !== total) escribir.push({ id: e.prestamo.id, seq: e.prestamo.seq, plano: dinero(deUnidades(total, para.divisa)) });
      } else usadas.delete(e.prestamo.id);
    } else if (total > 0) {
      escribir.push({
        id: crypto.randomUUID(),
        seq: null,
        plano: { ...comun, ...dinero(deUnidades(total, para.divisa)), account_ref: e.sistema, split_expense_id: e.leido.expense, split_group_zone_id: titular.zone, ...reparto, ...deTransferencia(e.subPrestamo), created_at: ahora },
      });
    }
  }
  const borrar = e.leido.rows.filter((f) => !usadas.has(f.id) && (f.kind === "leg" ? leerReceta(f.lines).tipo === "marca" : f.id === e.prestamo?.id)).map((f) => ({ id: f.id, seq: f.seq }));
  return { escribir, borrar };
}

// ─── Las rutas ─────────────────────────────────────────────────────────────────────────────────────────────────

const entrada = (campo: string): RespuestaDeEscritura => ({ ok: false, error: "invalid", campo });
const idDe = (cuerpo: unknown): string | null => {
  const id = (cuerpo as { id?: unknown } | null)?.id;
  return typeof id === "string" && UUID_RE.test(id) ? id.toLowerCase() : null;
};

async function leer(p: PeticionDeEscritura, id: string): Promise<{ ok: true; estado: Estado | null } | Extract<RespuestaDeEscritura, { ok: false }>> {
  const r = await p.rpc("web_share_lines", { p_id: id });
  if (!r.ok) return r;
  return { ok: true, estado: await estadoDe(p.lector, r.value as unknown as Leido) };
}

/** `POST /api/movimientos/partir/ver {id}` → `{partir}`: con qué abre la hoja, o `null` si no se ofrece. */
async function ver(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = idDe(p.cuerpo);
  if (!id) return entrada("id");
  const r = await leer(p, id);
  return r.ok ? { ok: true, status: 200, body: { partir: r.estado?.para ?? null } } : r;
}

/** Las líneas de un cuerpo, o `null` si no tienen la forma. */
function lineasDe(v: unknown): Linea[] | null {
  if (!Array.isArray(v) || v.length === 0 || v.length > LINEAS_MAX) return null;
  const out: Linea[] = [];
  for (const x of v as Record<string, unknown>[]) {
    const ref = (y: unknown) => (typeof y === "string" && UUID_RE.test(y) ? y.toLowerCase() : null);
    const id = ref(x?.id);
    if (!id || (x.tipo !== "gasto" && x.tipo !== "recarga") || typeof x.importe !== "number" || !Number.isFinite(x.importe)) return null;
    out.push({ id: id.toUpperCase(), tipo: x.tipo, importe: x.importe, subcategoria: x.tipo === "gasto" ? ref(x.subcategoria) : null, cuenta: x.tipo === "recarga" ? ref(x.cuenta) : null });
  }
  return out;
}

/** `POST /api/movimientos/partir {id, lineas}`. Una sola línea de gasto quita el reparto y deja esa categoría. */
async function partir(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const id = idDe(p.cuerpo);
  if (!id) return entrada("id");
  const lineas = lineasDe((p.cuerpo as { lineas?: unknown }).lineas);
  if (!lineas) return entrada("lineas");
  const r = await leer(p, id);
  if (!r.ok) return r;
  const e = r.estado;
  if (!e) return { ok: false, error: "not_allowed" };
  if (!sePuedeGuardar(lineas, e.para)) return entrada("lineas");
  for (const l of lineas) {
    const s = l.tipo === "gasto" ? e.subs.get(l.subcategoria!) : null;
    if (l.tipo === "gasto" && (!s || deSistema(s) || esPrestamo(s) || e.ingreso.get(min(s.category_ref)) !== false)) return entrada("subcategoria");
  }
  const t = e.titular;
  if (!t.date) return { ok: false, error: "not_allowed" };
  const [c, transferencia, book] = await Promise.all([contexto(p.lector, p.nowMs, [t.currency_code]), subcategoriasDeTransferencia(p.lector), loadRates(p.lector, claveDe(t.date))]);
  // La tasa con que se guardó la pata, si es exacta: todas las de un gasto llevan la misma.
  const tasa = tasaGuardada(t, c.preferida);
  const { escribir, borrar } = plan(e, lineas, transferencia, (importe) => grupoMoney(importe, e.para.divisa, c.preferida, t.date!, book, tasa), new Date(p.nowMs).toISOString());
  const writes: unknown[] = [];
  for (const w of escribir) {
    const paquete = empaquetar("tx_items", w.plano);
    if (!paquete.ok) return entrada(paquete.campo);
    writes.push({ id: w.id, seq: w.seq, fields: paquete.campos });
  }
  const g = await p.rpc("web_set_share_lines", { p_holder: t.id, p_writes: writes, p_deletes: borrar, p_row_hlc: p.reloj.siguiente() });
  return g.ok ? { ok: true, status: 200, body: { id: t.id, lineas: lineas.length } } : g;
}

export const VER_PARTIR: RutaDeEscritura = { escribir: ver };
export const PARTIR: RutaDeEscritura = { escribir: partir };
