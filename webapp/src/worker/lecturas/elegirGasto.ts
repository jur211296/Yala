/**
 * «Devolución de un gasto registrado» (YAL-930): los gastos entre los que se busca y lo que ya le devolvieron al elegido.
 *
 * Es la regla de `ElegirGastoLogic` del iPhone: dinero que salió de una cuenta tuya, sin ajustes, transferencias, grupos ni ventas que
 * se están devolviendo. La página filtra y busca en lo que llega de aquí (`client/app/apuntar/gastosParaElegir.ts`), así que va todo el
 * historial, del más reciente al más antiguo, en tandas: la primera trae además los nombres con los que se filtra.
 */
import { COLUMNS, NOT_DELETED, UpstreamError } from "../../../../shared-core/src/data";
import { lineNode, resolveLines } from "../../../../shared-core/src/logic/accountLines";
import { addDays, InvalidInputError, txDay } from "../../../../shared-core/src/logic/dates";
import { gastoQueManda } from "../../../../shared-core/src/logic/devoluciones";
import { utcDateKey } from "../../../../shared-core/src/logic/fx";
import { buildGroupAdjustment } from "../../../../shared-core/src/logic/groups";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { storedConversionMissing, txKindOf } from "../../../../shared-core/src/logic/summary";
import { num, round2, type TxRow } from "../../../../shared-core/src/logic/types";
import { effectiveNeed, hexColor, loadLookup, loadRates, resolvePreferredCurrency, sfSymbol, type ToolContext } from "../../../../shared-core/src/toolCore";

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const INSTANTE = /^\d{4}-\d{2}-\d{2}T[\d:.]+(Z|[+-]\d{2}:\d{2})$/;
const TANDA = 1000;

/** Una fila con la forma de `Movimiento` y lo que el buscador compara y la fila no trae. */
export interface GastoParaElegir {
  id: string;
  fecha: string | null;
  importe: number;
  divisa: string;
  importe_en_divisa_preferida: number | null;
  nota: string | null;
  tipo: "gasto";
  categoria: string | null;
  subcategoria: string | null;
  cuenta: string | null;
  etiquetas: string[];
  gasto_de_grupo: false;
  categoria_id: string | null;
  subcategoria_id: string | null;
  cuenta_id: string | null;
  icono: string | null;
  color: string | null;
  necesidad: ReturnType<typeof effectiveNeed>;
  colores_de_etiquetas: (string | null)[];
  /** Los ids de sus etiquetas, para filtrar. */
  etiquetas_id: string[];
  /** Cuándo se apuntó: a igual día, lo último va primero. */
  creado: string | null;
}

/** Con qué se filtra. La página enseña solo lo que tiene algún gasto. */
export interface NombresParaElegir {
  /** `principal`: la tarjeta de la que esta cuenta es una línea en otra moneda. */
  cuentas: { id: string; nombre: string; principal: string | null }[];
  /** En el orden que les puso la persona. */
  categorias: { id: string; nombre: string; color: string | null; subcategorias: { id: string; nombre: string }[] }[];
  etiquetas: { id: string; nombre: string; color: string | null }[];
}

export interface TandaDeGastos {
  gastos: GastoParaElegir[];
  /** Cómo pedir la tanda siguiente; `null`: no hay más. */
  siguiente: string | null;
  hoy: string;
  divisa: string;
  nombres?: NombresParaElegir;
}

/** El gasto elegido y lo que te queda de él sin contar este ingreso. */
export interface GastoElegido {
  /** `null`: ya no está o no puede recibir devoluciones. */
  gasto: GastoParaElegir | null;
  /** Con signo positivo; negativo, si ya te devolvieron de más. En la moneda del gasto. */
  mi_parte: number;
  /** Cuánto de `mi_parte` sale de un cambio aproximado. */
  duda: number;
}

type Fila = TxRow & { created_at?: string | null; split_settlement_id?: string | null; split_group_zone_id?: string | null };

const SOLO_CORRIENTES: [string, string][] = ["balance_adjustment_type", "transfer_pair_id", "split_expense_id", "split_settlement_id", "split_group_zone_id"].map((c) => [c, "is.null"]);

/** Los pagos de una venta que «te están devolviendo»: lo que salió por ellos es un préstamo, no un gasto. */
async function ventasQueDevuelven(ctx: ToolContext): Promise<ReadonlySet<string>> {
  try {
    const { rows } = await ctx.reader.all<{ sync_id: string }>("scheduled_payments", [["select", "sync_id"], NOT_DELETED, ["sale_counts_as", "eq.repayment"], ["sale_total", "not.is.null"], ["order", "sync_id.asc"]]);
    return new Set(rows.map((r) => r.sync_id));
  } catch (e) {
    // Una nube sin las columnas de la venta no tiene ninguna.
    if (e instanceof UpstreamError && /42703/.test(e.message)) return new Set();
    throw e;
  }
}

function fila(tx: Fila, lookup: Lookup, ventas: ReadonlySet<string>, preferida: string, tz: string): GastoParaElegir | null {
  const cuenta = tx.account_ref ? lookup.accounts.get(tx.account_ref) : undefined;
  const sub = tx.subcategory_ref ? lookup.subcategories.get(tx.subcategory_ref) : undefined;
  const cat = categoryOf(lookup, tx);
  const importe = num(tx.amount) ?? 0;
  if (importe >= 0 || txKindOf(tx, cat) !== "gasto" || cuenta?.is_system_account === true) return null;
  if (tx.scheduled_payment_ref && ventas.has(tx.scheduled_payment_ref)) return null;
  const convertido = tx.preferred_currency_code?.toUpperCase() === preferida && !storedConversionMissing(tx) ? num(tx.amount_in_preferred_currency) : null;
  const etiquetas = (tx.tag_refs ?? []).flatMap((id) => {
    const e = lookup.tags.get(id);
    return e?.name ? [{ id, nombre: e.name, color: hexColor((e as Look).color_hex) }] : [];
  });
  return {
    id: tx.sync_id,
    fecha: txDay(tx, tz),
    importe,
    divisa: (tx.currency_code ?? "USD").toUpperCase(),
    importe_en_divisa_preferida: convertido === null ? null : round2(convertido),
    nota: tx.note,
    tipo: "gasto",
    categoria: cat?.name ?? null,
    subcategoria: sub?.name ?? null,
    cuenta: cuenta?.name ?? null,
    etiquetas: etiquetas.map((e) => e.nombre),
    gasto_de_grupo: false,
    categoria_id: cat?.sync_id ?? null,
    subcategoria_id: sub?.sync_id ?? null,
    cuenta_id: cuenta?.sync_id ?? null,
    icono: sfSymbol((sub as Look | undefined)?.icon_name) ?? sfSymbol((cat as Look | null)?.icon_name),
    color: hexColor((cat as Look | null)?.color_hex),
    necesidad: effectiveNeed(tx.need_override, sub),
    colores_de_etiquetas: etiquetas.map((e) => e.color),
    etiquetas_id: etiquetas.map((e) => e.id),
    creado: tx.created_at ?? null,
  };
}

/** El ícono y el color que la web pide con `apariencia`; los tipos de `Lookup` no los nombran. */
type Look = { icon_name?: unknown; color_hex?: unknown };

function nombresDe(lookup: Lookup): NombresParaElegir {
  const roles = resolveLines([...lookup.accounts.values()].map(lineNode));
  const principalDe = (id: string): string | null => {
    const r = roles.get(id.toLowerCase());
    if (r?.kind !== "line") return null;
    return [...lookup.accounts.values()].find((a) => a.sync_id.toLowerCase() === r.principalId)?.sync_id ?? null;
  };
  const porOrden = <T extends { sort_order?: number | null; name: string | null }>(xs: T[]): T[] =>
    xs.sort((a, b) => (a.sort_order ?? 0) - (b.sort_order ?? 0) || (a.name ?? "").localeCompare(b.name ?? ""));
  const subs = porOrden([...lookup.subcategories.values()]);
  return {
    cuentas: [...lookup.accounts.values()].filter((a) => a.is_system_account !== true).map((a) => ({ id: a.sync_id, nombre: a.name ?? "", principal: principalDe(a.sync_id) })),
    categorias: porOrden([...lookup.categories.values()].filter((c) => c.is_income !== true)).map((c) => ({
      id: c.sync_id,
      nombre: c.name ?? "",
      color: hexColor((c as Look).color_hex),
      subcategorias: subs.filter((s) => s.category_ref === c.sync_id).map((s) => ({ id: s.sync_id, nombre: s.name ?? "" })),
    })),
    etiquetas: [...lookup.tags.values()].filter((e) => e.name).map((e) => ({ id: e.sync_id, nombre: e.name!, color: hexColor((e as Look).color_hex) })),
  };
}

/** `/api/registros?para=devolucion`: una tanda de gastos, o con `gasto` el elegido (`sin`: el ingreso que se está editando). */
export async function paraElegirGasto(ctx: ToolContext, q: URLSearchParams, cal: { hoy: string; tz: string; prefs: Map<string, string> }): Promise<TandaDeGastos | GastoElegido> {
  const lookupP = loadLookup(ctx);
  const ventasP = ventasQueDevuelven(ctx);
  const gasto = q.get("gasto")?.toLowerCase();
  if (gasto !== undefined) return elegido(ctx, gasto, q.get("sin")?.toLowerCase() ?? null, await lookupP, await ventasP, cal);

  const desde = q.get("tanda");
  const [instante, id] = desde?.split("|") ?? [];
  if (desde !== null && !(instante && INSTANTE.test(instante) && id && UUID.test(id))) throw new InvalidInputError("tanda no es válida");
  const params: [string, string][] = [["select", `${COLUMNS.tx},created_at`], NOT_DELETED, ["date", "not.is.null"], ["amount", "lt.0"], ...SOLO_CORRIENTES, ["order", "date.desc,sync_id.desc"]];
  if (desde !== null) params.push(["or", `(date.lt."${instante}",and(date.eq."${instante}",sync_id.lt.${id}))`]);
  const [filas, lookup, ventas] = await Promise.all([ctx.reader.one<Fila>("tx_items", params, TANDA), lookupP, ventasP]);
  const divisa = resolvePreferredCurrency(cal.prefs, filas.map((f) => f.preferred_currency_code)).code;
  const ultima = filas[filas.length - 1];
  return {
    gastos: filas.flatMap((f) => fila(f, lookup, ventas, divisa, cal.tz) ?? []),
    // PostgREST puede dar menos filas de las pedidas: solo una tanda vacía dice que no hay más.
    siguiente: ultima?.date ? `${ultima.date}|${ultima.sync_id}` : null,
    hoy: cal.hoy,
    divisa,
    ...(desde === null ? { nombres: nombresDe(lookup) } : {}),
  };
}

async function elegido(ctx: ToolContext, id: string, sin: string | null, lookup: Lookup, ventas: ReadonlySet<string>, cal: { tz: string; prefs: Map<string, string> }): Promise<GastoElegido> {
  if (!UUID.test(id) || (sin !== null && !UUID.test(sin))) throw new InvalidInputError("gasto no es válido");
  const [tx] = await ctx.reader.one<Fila>("tx_items", [["select", `${COLUMNS.tx},created_at`], NOT_DELETED, ["sync_id", `eq.${id}`], ...SOLO_CORRIENTES], 1);
  const preferida = resolvePreferredCurrency(cal.prefs, [tx?.preferred_currency_code ?? null]).code;
  const gasto = tx ? fila(tx, lookup, ventas, preferida, cal.tz) : null;
  if (!tx || !gasto) return { gasto: null, mi_parte: 0, duda: 0 };
  const union = (await deLaUnion(ctx, tx.refund_bag_id)).filter((t) => t.sync_id.toLowerCase() !== sin);
  if (union.length < 2) return { gasto, mi_parte: -gasto.importe, duda: 0 };
  const dias = union.map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day).filter((d): d is string => !!d).sort();
  const tasas = await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2));
  const ajuste = buildGroupAdjustment(union, lookup.accounts, lookup.subcategories, tasas).refundsOnly;
  return { gasto, mi_parte: -(ajuste.amount(tx) ?? gasto.importe) || 0, duda: ajuste.approximateNativeMagnitude(tx) };
}

async function deLaUnion(ctx: ToolContext, bolsa: string | null | undefined): Promise<Fila[]> {
  if (!bolsa) return [];
  const { rows } = await ctx.reader.all<Fila>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, ["refund_bag_id", `eq.${bolsa}`], ["order", "sync_id.asc"]]);
  return rows;
}

/** El gasto al que está unido este ingreso, o `null` si no es una devolución o su gasto no está. */
export async function gastoDeLaDevolucion(ctx: ToolContext, tx: TxRow): Promise<string | null> {
  if (!tx.refund_bag_id || tx.balance_adjustment_type || (num(tx.amount) ?? 0) <= 0) return null;
  const filas = (await deLaUnion(ctx, tx.refund_bag_id)).filter((t) => !t.balance_adjustment_type);
  const manda = gastoQueManda(filas.map((t) => ({ id: t.sync_id, importe: num(t.amount) ?? 0, fecha: Date.parse(t.date ?? t.local_day ?? "") || Infinity, desempate: t.sync_id.toUpperCase() })));
  return manda?.id ?? null;
}
