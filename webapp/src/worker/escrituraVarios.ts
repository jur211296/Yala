/**
 * Varios registros a la vez (YAL-849): qué tienen hoy los elegidos, cambiarlos, deshacer el cambio y borrarlos, por las
 * funciones de web9_09. Port de «Editar varios» (`RecordsViewModel.applyBulkEdit`, `RecordBulkActionLogic`) y de
 * `RecordBulkEditUndo`:
 *
 * - **Todo o nada.** Basta un registro que no admite el cambio para no aplicar ninguno, y la página dice cuál es el motivo.
 * - **Transferencias:** ni la cuenta ni la categoría; el monto, solo si las dos patas van en la misma moneda. Las etiquetas y el
 *   monto pasan a la otra pata; la nota, si las dos decían lo mismo.
 * - **Lo de un grupo:** ni la nota ni el monto. La categoría y las etiquetas, si se pueden clasificar; la cuenta, si lo pagaste
 *   tú y la nueva va en la misma moneda.
 * - **A una cuenta en otra moneda**, cada importe se convierte con la tasa de su día. Sin tasa de esos días no se mueve nada.
 * - **Orden:** categoría, cuenta, etiquetas, nota y monto; el monto queda en la moneda de la cuenta nueva.
 * - **Devoluciones** (web9_35): una elegida sin su gasto conserva la categoría de él; las de un gasto elegido lo siguen.
 *
 * «Deshacer» devuelve a cada registro lo que tenía en las columnas que se tocaron, y solo si nadie lo cambió después.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { convertOn, buildRateBook, type RateBook } from "../../../shared-core/src/logic/fx";
import { num } from "../../../shared-core/src/logic/types";
import { loadLookup, loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import type { LoElegido, MotivoDeBloqueo } from "../client/app/api";
import { claveDe, conSusDevoluciones, contexto, grupoMoney, KNOWN_CURRENCIES, mismas, tasaGuardada, type Contexto } from "./escrituraMovimientos";
import { IMPORTE_MAX, NOTA_MAX } from "./topes";
import { guardarFilas, leerFilas, parejaDe, VARIOS_MAX, type Fallo, type FilaEditable, type Plano } from "./filasEditables";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
const divisaDe = (f: FilaEditable) => (f.currency_code ?? "").toUpperCase();

/** Ids sin repetir, o `null` si alguno no vale o no caben. Uno al menos si `vacio` es falso. */
function ids(v: unknown, max: number, vacio = false): string[] | null {
  if (!Array.isArray(v) || v.length > max || (!vacio && v.length === 0)) return null;
  const l = v.map(uuid);
  return l.some((x) => x === null) ? null : [...new Set(l as string[])];
}

// ─── Qué se puede cambiar ──────────────────────────────────────────────────────────────────────────────────────

export type Operacion = "cuenta" | "subcategoria" | "etiquetas" | "nota" | "monto";

/** Por qué estos registros no admiten el cambio, o `null` (los `*Blocker` de la app, en su orden). `divisa`: la de la cuenta nueva. */
export function bloqueoDe(op: Operacion, filas: readonly FilaEditable[], divisa?: string): MotivoDeBloqueo | null {
  const elegidas = filas.filter((f) => f.asked);
  const alguna = (vale: (f: FilaEditable) => boolean) => elegidas.some(vale);
  if (op === "cuenta") {
    if (alguna((f) => f.type === "transfer")) return "transferencia_cuenta";
    if (alguna((f) => f.class === "locked" || f.class === "share" || (f.class === "paid" && divisa !== undefined && divisaDe(f) !== divisa))) return "grupo";
    return null;
  }
  if (op === "subcategoria") {
    if (alguna((f) => f.type === "transfer")) return "transferencia_categoria";
    if (alguna((f) => f.recipe)) return "receta";
    return alguna((f) => f.class === "locked") ? "grupo" : null;
  }
  if (op === "etiquetas") return alguna((f) => f.class === "locked") ? "grupo" : null;
  if (op === "monto" && alguna((f) => f.type === "transfer" && divisaDe(parejaDe(f, filas) ?? f) !== divisaDe(f))) return "transferencia_monto";
  return alguna((f) => f.class !== "own") ? "grupo" : null;
}

/** Gasto o ingreso si todos los que tienen categoría son del mismo lado; si no, `null` (`getSelectedTransactionType`). */
async function ladoDe(ctx: ToolContext, elegidas: readonly FilaEditable[]): Promise<"gasto" | "ingreso" | null> {
  const lookup = await loadLookup(ctx);
  const lados = new Set<boolean>();
  for (const f of elegidas) {
    const sub = f.type === "transfer" || !f.subcategory_ref ? undefined : lookup.subcategories.get(f.subcategory_ref);
    if (!sub || sub.is_system === true || !sub.category_ref) continue;
    lados.add(lookup.categories.get(sub.category_ref)?.is_income === true);
  }
  return lados.size === 1 ? (lados.has(true) ? "ingreso" : "gasto") : null;
}

async function ver(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const pedidos = ids((p.cuerpo as { ids?: unknown } | null)?.ids, VARIOS_MAX);
  if (!pedidos) return entrada("ids");
  const r = await leerFilas(p, pedidos);
  if (!r.ok) return r;
  const elegidas = r.filas.filter((f) => f.asked);
  const distintos = (de: (f: FilaEditable) => string | null) => [...new Set(elegidas.map(de))];
  const notas = distintos((f) => f.note?.trim() || null);
  const montos = [...new Set(elegidas.map((f) => Math.round(Math.abs(num(f.amount) ?? 0) * 100) / 100))];
  const veces = new Map<string, number>();
  for (const f of elegidas) for (const t of new Set(f.tag_refs ?? [])) veces.set(t, (veces.get(t) ?? 0) + 1);
  const divisas = distintos(divisaDe) as string[];
  const body: LoElegido = {
    n: elegidas.length,
    cuentas: distintos((f) => f.account_ref),
    subcategorias: distintos((f) => f.subcategory_ref),
    nota: notas.length === 1 ? { igual: true, valor: notas[0]! } : { igual: false },
    monto: montos.length === 1 && divisas.length === 1 ? montos[0]! : null,
    divisas,
    divisas_de_grupo: [...new Set(elegidas.filter((f) => f.class === "paid").map(divisaDe))],
    lado: await ladoDe(p.lector, elegidas),
    etiquetas: { todas: [...veces].filter(([, n]) => n === elegidas.length).map(([t]) => t), algunas: [...veces].filter(([, n]) => n < elegidas.length).map(([t]) => t) },
    bloqueos: {
      cuenta: bloqueoDe("cuenta", r.filas),
      subcategoria: bloqueoDe("subcategoria", r.filas),
      etiquetas: bloqueoDe("etiquetas", r.filas),
      nota: bloqueoDe("nota", r.filas),
      monto: bloqueoDe("monto", r.filas),
    },
  };
  return { ok: true, status: 200, body };
}

// ─── Cambiar ───────────────────────────────────────────────────────────────────────────────────────────────────

export interface CambiosEnLote {
  cuenta?: { id: string; divisa: string };
  subcategoria?: { id: string; categoria: string };
  poner: string[];
  quitar: string[];
  /** `null` borra la nota de todos; `undefined` no la toca. */
  nota?: string | null;
  monto?: number;
  /** Devoluciones cuyo gasto no se eligió: su categoría es la de él y se queda (`DevolucionesService.siguenASuGasto`). */
  siguen?: ReadonlySet<string>;
}

/** El importe de una fila en otra moneda, con la tasa de su día. `null`: no hay tasa de esos días y no se inventa. */
function enMoneda(f: FilaEditable, importe: number, destino: string, book: RateBook): number | null {
  const c = f.date ? convertOn(importe, divisaDe(f), destino, claveDe(f.date), book) : null;
  return c && c.quality !== "static" ? c.value : null;
}

/** Lo que cambia en cada registro (y en la otra pata de una transferencia), o los días sin tipo de cambio. Sin tocar nada. */
export function planDelLote(filas: readonly FilaEditable[], cambios: CambiosEnLote, c: Contexto, book: RateBook): { planos: Map<FilaEditable, Plano>; faltanTasas: boolean } {
  const planos = new Map<FilaEditable, Plano>();
  let faltanTasas = false;
  const en = (f: FilaEditable) => {
    if (!planos.has(f)) planos.set(f, {});
    return planos.get(f)!;
  };
  const etiquetar = (f: FilaEditable) => {
    const antes = (f.tag_refs ?? []).map((t) => t.toLowerCase());
    const nuevas = [...new Set([...antes, ...cambios.poner])].filter((t) => !cambios.quitar.includes(t));
    if (!mismas(nuevas, antes)) en(f).tag_refs = nuevas;
  };
  const dinero = (f: FilaEditable, importe: number, divisa: string) => {
    const guardada = divisa === divisaDe(f) ? tasaGuardada(f, c.preferida) : null;
    Object.assign(en(f), grupoMoney(importe, divisa, c.preferida, f.date ?? new Date(0).toISOString(), book, guardada));
    if (divisa !== divisaDe(f)) en(f).currency_code = divisa;
  };
  for (const f of filas) {
    if (!f.asked) continue;
    const par = f.type === "transfer" ? parejaDe(f, filas) : null;
    if (cambios.subcategoria && cambios.subcategoria.id !== f.subcategory_ref && !cambios.siguen?.has(f.id)) {
      Object.assign(en(f), { subcategory_ref: cambios.subcategoria.id, category_ref: cambios.subcategoria.categoria });
    }
    const antes = num(f.amount) ?? 0;
    const divisa = cambios.cuenta?.divisa ?? divisaDe(f);
    if (cambios.cuenta && cambios.cuenta.id !== f.account_ref) en(f).account_ref = cambios.cuenta.id;
    if (divisa !== divisaDe(f)) {
      const convertido = enMoneda(f, antes, divisa, book);
      if (convertido === null) {
        faltanTasas = true;
        continue;
      }
      if (cambios.monto === undefined) dinero(f, convertido, divisa);
      // Lo que se dividió con «Mi parte» es dinero en la moneda de antes; las personas y los porcentajes, no.
      const total = num(f.split_total_amount);
      const mio = num(f.split_my_value);
      if (total !== null && Math.abs(antes) > 0.0001) {
        const razon = convertido / antes;
        Object.assign(en(f), {
          split_type: f.split_type,
          split_total_amount: total * razon,
          split_my_value: mio !== null && f.split_type === "exact" ? mio * razon : mio,
          split_divisor: num(f.split_divisor),
        });
      }
    }
    if (cambios.poner.length + cambios.quitar.length > 0) {
      etiquetar(f);
      if (par) etiquetar(par);
    }
    if (cambios.nota !== undefined && (f.note ?? "") !== (cambios.nota ?? "")) {
      en(f).note = cambios.nota;
      if (par && !par.asked && (par.note ?? "") === (f.note ?? "")) en(par).note = cambios.nota;
    }
    if (cambios.monto !== undefined) {
      const conSigno = (x: FilaEditable) => ((num(x.amount) ?? 0) < 0 ? -1 : 1) * cambios.monto!;
      if (divisa !== divisaDe(f) || Math.abs(conSigno(f) - antes) >= 0.005) dinero(f, conSigno(f), divisa);
      if (par && Math.abs(conSigno(par) - (num(par.amount) ?? 0)) >= 0.005) dinero(par, conSigno(par), divisaDe(par));
    }
  }
  return { planos, faltanTasas };
}

async function leerCambios(p: PeticionDeEscritura, v: unknown): Promise<{ ok: true; cambios: CambiosEnLote } | Fallo> {
  const o = (v && typeof v === "object" && !Array.isArray(v) ? v : {}) as Record<string, unknown>;
  const poner = ids(o.poner ?? [], 100, true);
  const quitar = ids(o.quitar ?? [], 100, true);
  if (!poner || !quitar || poner.some((t) => quitar.includes(t))) return entrada("etiquetas");
  const cambios: CambiosEnLote = { poner, quitar };
  if (o.nota !== undefined) {
    if (typeof o.nota !== "string") return entrada("nota");
    // Los controles y las marcas de dirección no entran en una nota, como al crear.
    const limpia = o.nota.replace(/[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu, " ").replace(/\s+/g, " ").trim();
    if (limpia.length > NOTA_MAX) return entrada("nota");
    cambios.nota = limpia || null;
  }
  if (o.monto !== undefined) {
    const n = typeof o.monto === "number" && Number.isFinite(o.monto) ? Math.round(o.monto * 100) / 100 : 0;
    if (n <= 0 || n > IMPORTE_MAX) return entrada("importe");
    cambios.monto = n;
  }
  if (o.cuenta !== undefined) {
    const id = uuid(o.cuenta);
    const [a] = id
      ? await p.lector.reader.one<{ currency_code: string | null; is_archived: boolean | null; is_system_account: boolean | null }>(
          "accounts",
          [["select", "currency_code,is_archived,is_system_account"], NOT_DELETED, ["sync_id", `eq.${id}`]],
          1,
        )
      : [];
    const divisa = (a?.currency_code ?? "").toUpperCase();
    if (!id || !a || a.is_archived === true || a.is_system_account === true) return entrada("cuenta");
    if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
    cambios.cuenta = { id, divisa };
  }
  if (o.subcategoria !== undefined) {
    const id = uuid(o.subcategoria);
    const [s] = id ? await p.lector.reader.one<{ category_ref: string | null }>("subcategories", [["select", "category_ref"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1) : [];
    if (!id || !s?.category_ref) return entrada("subcategoria");
    cambios.subcategoria = { id, categoria: s.category_ref };
  }
  if (!cambios.cuenta && !cambios.subcategoria && poner.length + quitar.length === 0 && cambios.nota === undefined && cambios.monto === undefined) return entrada("cambios");
  return { ok: true, cambios };
}

async function editar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = (p.cuerpo ?? {}) as { ids?: unknown; cambios?: unknown };
  const pedidos = ids(o.ids, VARIOS_MAX);
  if (!pedidos) return entrada("ids");
  const leidos = await leerCambios(p, o.cambios);
  if (!leidos.ok) return leidos;
  const { cambios } = leidos;
  const r = await leerFilas(p, pedidos);
  if (!r.ok) return r;
  // Alguno se borró desde que se eligió: que la persona vuelva a mirar qué está cambiando.
  if (r.filas.filter((f) => f.asked).length !== pedidos.length) return { ok: false, error: "conflict" };

  const operaciones: Operacion[] = [];
  if (cambios.subcategoria) operaciones.push("subcategoria");
  if (cambios.cuenta) operaciones.push("cuenta");
  if (cambios.poner.length + cambios.quitar.length > 0) operaciones.push("etiquetas");
  if (cambios.nota !== undefined) operaciones.push("nota");
  if (cambios.monto !== undefined) operaciones.push("monto");
  for (const op of operaciones) {
    const motivo = bloqueoDe(op, r.filas, cambios.cuenta?.divisa);
    if (motivo) return { ok: false, error: "invalid", campo: motivo };
  }
  // El mismo número no significa lo mismo en dos monedas (`BulkEditLogic.amountCurrency`).
  if (cambios.monto !== undefined && !cambios.cuenta && new Set(r.filas.filter((f) => f.asked).map(divisaDe)).size > 1) return entrada("divisa");

  if (cambios.subcategoria) {
    const entran = r.filas.filter((f) => f.asked && (num(f.amount) ?? 0) > 0);
    const d = entran.length > 0 ? await p.rpc("web_refund_contents", { p_ids: pedidos }) : null;
    // Sin web9_35 la web no sabe de uniones: cambia todas, como antes.
    if (d && !d.ok && d.error !== "disabled") return d;
    if (d?.ok) cambios.siguen = new Set(d.value.follows as string[]);
  }

  const c = await contexto(p.lector, p.nowMs, r.filas.map((f) => f.preferred_currency_code));
  const tocaDinero = cambios.monto !== undefined || cambios.cuenta !== undefined;
  const dias = tocaDinero ? r.filas.filter((f) => f.date).map((f) => claveDe(f.date!)).sort() : [];
  const book = dias.length > 0 ? await loadRates(p.lector, dias[0]!, dias[dias.length - 1]!) : buildRateBook([]);
  const { planos, faltanTasas } = planDelLote(r.filas, cambios, c, book);
  if (faltanTasas) return entrada("tasa");
  // Las que conservan la categoría de su gasto, para que la página lo diga.
  const siguen = cambios.siguen?.size ? { siguen: cambios.siguen.size } : {};
  if (planos.size === 0) return { ok: true, status: 200, body: { cambiados: 0, deshacer: [], ...siguen } };

  const lista = [...planos];
  const hecho = await guardarFilas(p, lista.map(([f, plano]) => ({ id: f.id, seq: f.seq, plano })));
  if (!hecho.ok) return hecho;
  return {
    ok: true,
    status: 200,
    body: {
      // Los elegidos, no sus parejas: la cifra casa con «Aplicar a N».
      cambiados: lista.filter(([f]) => f.asked).length,
      deshacer: lista.map(([f, plano]) => ({
        id: f.id,
        seq: hecho.versiones.get(f.id) ?? f.seq,
        campos: Object.fromEntries(Object.keys(plano).map((k) => [k, f[k as keyof FilaEditable] ?? null])),
      })),
      ...siguen,
    },
  };
}

/** «Deshacer»: el cuerpo es el `deshacer` que devolvió la edición. La base vuelve a comprobar cada columna. */
async function deshacer(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const v = (p.cuerpo as { registros?: unknown } | null)?.registros;
  if (!Array.isArray(v) || v.length === 0 || v.length > VARIOS_MAX * 2) return entrada("registros");
  const cambios: { id: string; seq: number; plano: Plano }[] = [];
  for (const x of v as { id?: unknown; seq?: unknown; campos?: unknown }[]) {
    const id = uuid(x?.id);
    if (!id || !Number.isSafeInteger(x.seq) || !x.campos || typeof x.campos !== "object" || Array.isArray(x.campos)) return entrada("registros");
    cambios.push({ id, seq: x.seq as number, plano: x.campos as Plano });
  }
  const r = await guardarFilas(p, cambios, true);
  return r.ok ? { ok: true, status: 200, body: { devueltos: r.cambiados, saltados: r.saltados } } : r;
}

async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { ids?: unknown; devoluciones?: unknown };
  const pedidos = ids(cuerpo.ids, VARIOS_MAX);
  if (!pedidos) return entrada("ids");
  // `devoluciones`, como al eliminar uno. Sin decirlo, las que se quedan sin su gasto pasan a «Reembolsos».
  const conSuyas = cuerpo.devoluciones === undefined ? undefined : conSusDevoluciones(cuerpo.devoluciones);
  if (conSuyas === null) return entrada("devoluciones");
  const args = { p_ids: pedidos, p_row_hlc: p.reloj.siguiente() };
  const r = conSuyas === undefined ? await p.rpc("web_delete_records", args) : await p.rpc("web_delete_with_refunds", { ...args, p_refunds: conSuyas });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { borrados: Number(r.value.deleted ?? 0), de_grupo: Number(r.value.group ?? 0) } };
}

/** Mil identificadores ocupan unos 40 KB; lo que hace falta para deshacer, menos de 1 KB por registro. */
const LISTA = 64 * 1024;
export const VER_VARIOS: RutaDeEscritura = { escribir: ver, maxBytes: LISTA };
export const EDITAR_VARIOS: RutaDeEscritura = { escribir: editar, maxBytes: LISTA };
export const DESHACER_VARIOS: RutaDeEscritura = { escribir: deshacer, maxBytes: 2 * 1024 * 1024 };
export const BORRAR_VARIOS: RutaDeEscritura = { escribir: borrar, maxBytes: LISTA };
