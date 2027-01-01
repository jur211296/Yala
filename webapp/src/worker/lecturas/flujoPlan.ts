/**
 * Lo que la web necesita saber para crear y cambiar el plan del Flujo de caja (EST-59, EST-60). Solo lee; escribe
 * `../escrituraFlujo.ts`, que vuelve a calcular lo mismo antes de guardar.
 *
 * - `propuesta` (`GET /api/flujo-de-caja/propuesta`): el armado del plan con los últimos seis meses. Port de
 *   `CashFlowPlanViewModel.generateSuggestions` con `FlujoCrearPlanLogica.porSubcategoria` y `ordenDeLaPropuesta`.
 * - `opciones` (`GET /api/flujo-de-caja/opciones`): de qué puede salir una línea nueva (`CashFlowAddLineSheet`).
 * - `calculo` (`GET /api/flujo-de-caja/calculo?linea=&mes=`): cuánto daría cada forma de calcular una línea y los pagos que puede
 *   sumar (`FlujoCalculoMontoSheet`).
 */
import { addMonths, InvalidInputError, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { categoryOf } from "../../../../shared-core/src/logic/lookup";
import { preferredAmount } from "../../../../shared-core/src/logic/summary";
import { num, round2, type CategoryRow, type SubcategoryRow } from "../../../../shared-core/src/logic/types";
import { hexColor, sfSymbol, type ToolContext } from "../../../../shared-core/src/toolCore";
import { deSistema } from "../subcategoriasDeSistema";
import { calcularFlujo, id, leerFlujo, limites, pagosDe, preparar, type Leido, type LineaRow, type PagoRow, type Preparado } from "./flujo";
import { explicar, metodoDe, type Linea, type Metodo, type Movimiento } from "./flujoCalculo";
import {
  METODOS_DE_HISTORIA,
  type CalculoDeLinea,
  type Cara,
  type CategoriaParaLinea,
  type LineaPropuesta,
  type MetodoDeHistoria,
  type OpcionDeLinea,
  type OpcionesParaLineas,
  type PagoParaLinea,
  type Propuesta,
} from "./flujoPlanTipos";

export const metodoDeHistoria = (v: unknown): MetodoDeHistoria | null => METODOS_DE_HISTORIA.find((m) => m === v) ?? null;

// ─── Lo común ──────────────────────────────────────────────────────────────────────────────────────────────────

const visible = (x: object) => (x as { is_visible?: boolean | null }).is_visible !== false;
const orden = (x: { sort_order?: number | null } | null | undefined) => x?.sort_order ?? Number.MAX_SAFE_INTEGER;
const cara = (s: object | null | undefined, c: object | null | undefined): Pick<Cara, "icono" | "color"> => {
  type A = { icon_name?: unknown; color_hex?: unknown } | null | undefined;
  return { icono: sfSymbol((s as A)?.icon_name) ?? sfSymbol((c as A)?.icon_name), color: hexColor((s as A)?.color_hex) ?? hexColor((c as A)?.color_hex) };
};
export const subcategoriasDe = (l: Pick<Leido, "lookup">, categoria: string): SubcategoryRow[] =>
  [...l.lookup.subcategories.values()].filter((s) => s.category_ref === categoria && visible(s)).sort((a, b) => orden(a) - orden(b) || (a.name ?? "").localeCompare(b.name ?? ""));

/** Los movimientos que entran en el armado: con categoría y sin subcategorías de sistema (`movimientosDelPlan`). */
function movimientosDelPlan(l: Leido, historia: readonly Movimiento[]): Movimiento[] {
  return historia.filter((m) => {
    if (!m.categoria) return false;
    const s = m.subcategoria ? l.lookup.subcategories.get(m.subcategoria) : undefined;
    return !s || !deSistema(s);
  });
}

type TotalDe = (mes: Day) => number;
/** Lo de cada mes de una subcategoría o de una categoría entera (`TransactionIndex`). */
function totales(movs: readonly Movimiento[]): (de: { subcategoria: string | null; categoria: string | null }) => TotalDe {
  const por = new Map<string, Map<Day, number>>();
  const sumar = (clave: string, m: Movimiento) => {
    const meses = por.get(clave) ?? new Map<Day, number>();
    meses.set(m.mes, (meses.get(m.mes) ?? 0) + m.importe);
    por.set(clave, meses);
  };
  for (const m of movs) {
    if (m.subcategoria) sumar(`s:${m.subcategoria}`, m);
    sumar(`c:${m.categoria}`, m);
  }
  return ({ subcategoria, categoria }) => (mes) => por.get(subcategoria ? `s:${subcategoria}` : `c:${categoria}`)?.get(mes) ?? 0;
}
const conHistoria = (de: TotalDe, mes: Day): Record<MetodoDeHistoria, number> =>
  Object.fromEntries(METODOS_DE_HISTORIA.map((m) => [m, round2(explicar(m, mes, de).monto)])) as Record<MetodoDeHistoria, number>;

/** Lo de un pago en la divisa del plan, con la última tasa (`ScheduledPaymentAmountConversion`). */
function montoDelPago(l: Leido, p: PagoRow): { monto: number; aproximado: boolean } {
  const importe = Math.abs(num(p.amount) ?? 0);
  const de = p.currency_code || l.divisa;
  if (de === l.divisa) return { monto: round2(importe), aproximado: false };
  const c = convertOn(importe, de, l.divisa, utcDateKey(l.ahora)!, l.rates);
  return { monto: round2(c?.value ?? 0), aproximado: c?.quality !== "exact" };
}

/** ¿Se repite cada mes con un monto parecido? Al menos cinco de los seis meses, a un 25 % de su media. */
export function seRepite(porMes: readonly number[]): boolean {
  const activos = porMes.filter((v) => v > 0);
  if (activos.length < 5) return false;
  const media = activos.reduce((a, b) => a + b, 0) / activos.length;
  return activos.every((v) => Math.abs(v - media) <= media * 0.25);
}

// ─── La propuesta ──────────────────────────────────────────────────────────────────────────────────────────────

/** La categoría a la que se ata el ingreso escrito a mano: la primera de ingreso, a la vista y que no es de sistema. */
export function categoriaDelIngreso(l: Leido): CategoryRow | null {
  return [...l.lookup.categories.values()].filter((c) => c.is_income === true && visible(c) && c.is_system !== true).sort((a, b) => orden(a) - orden(b))[0] ?? null;
}

export function proponer(l: Leido): LineaPropuesta[] {
  const { lookup, hoy } = l;
  const este = monthStart(hoy);
  const movs = movimientosDelPlan(l, preparar({ ...l, lineas: [], cambios: [] }).historia);
  const totalDe = totales(movs);
  const desde = addMonths(este, -5);

  const actividad = new Map<string, { categoria: CategoryRow; sub: SubcategoryRow | null; meses: Set<Day> }>();
  for (const m of movs) {
    if (m.mes < desde || m.mes > este) continue;
    const categoria = lookup.categories.get(m.categoria!)!;
    const sub = m.subcategoria ? (lookup.subcategories.get(m.subcategoria) ?? null) : null;
    const clave = sub ? `s:${sub.sync_id}` : `c:${categoria.sync_id}`;
    const a = actividad.get(clave) ?? { categoria, sub, meses: new Set<Day>() };
    a.meses.add(m.mes);
    actividad.set(clave, a);
  }

  type ConOrden = LineaPropuesta & { deCategoria: CategoryRow | null; deSub: SubcategoryRow | null };
  const lineas: ConOrden[] = [];
  const deCategoria = (c: CategoryRow | null) => c && { id: c.sync_id, nombre: c.name?.trim() ?? "", ...cara(null, c) };
  const [cubiertasSub, cubiertasCat] = [new Set<string>(), new Set<string>()];
  for (const [clave, { categoria, sub, meses }] of actividad) {
    if (meses.size < 2) continue;
    if (sub) cubiertasSub.add(sub.sync_id);
    cubiertasCat.add(categoria.sync_id);
    // El detalle llega siempre a la subcategoría: una categoría que las tiene no lleva línea propia.
    if (!sub && subcategoriasDe(l, categoria.sync_id).length > 0) continue;
    const de = totalDe({ subcategoria: sub?.sync_id ?? null, categoria: categoria.sync_id });
    const opciones = conHistoria(de, este);
    lineas.push({
      clave,
      nombre: (sub ?? categoria).name?.trim() ?? "",
      ...cara(sub, categoria),
      categoria: deCategoria(categoria),
      ingreso: categoria.is_income === true,
      monto: opciones.average6m,
      metodo: "average6m",
      aproximado: false,
      meses: meses.size,
      elegida: meses.size >= 4,
      se_repite: seRepite([1, 2, 3, 4, 5, 6].map((k) => de(addMonths(este, -k)))),
      opciones,
      deCategoria: categoria,
      deSub: sub,
    });
  }
  for (const p of l.pagos) {
    if (p.is_active === false) continue;
    const sub = lookup.subcategories.get(id(p.subcategory_ref) ?? "") ?? null;
    const categoria = lookup.categories.get(sub?.category_ref ?? "") ?? null;
    if ((sub && cubiertasSub.has(sub.sync_id)) || (categoria && cubiertasCat.has(categoria.sync_id))) continue;
    const { monto, aproximado } = montoDelPago(l, p);
    const historia = sub || categoria ? conHistoria(totalDe({ subcategoria: sub?.sync_id ?? null, categoria: categoria?.sync_id ?? null }), este) : {};
    lineas.push({
      clave: `p:${p.sync_id.toLowerCase()}`,
      nombre: p.name?.trim() ?? "",
      ...cara(sub, categoria),
      categoria: deCategoria(categoria),
      ingreso: p.transaction_type === "income",
      monto,
      metodo: "scheduled",
      aproximado,
      meses: 6,
      elegida: true,
      se_repite: true,
      opciones: { scheduled: monto, ...historia },
      deCategoria: categoria,
      deSub: sub,
    });
  }
  // Ingresos primero y de mayor a menor. Con montos iguales, algo que no cambia entre una lectura y otra.
  const texto = (a: string | null | undefined, b: string | null | undefined) => ((a ?? "") < (b ?? "") ? -1 : (a ?? "") > (b ?? "") ? 1 : 0);
  return lineas
    .sort(
      (a, b) =>
        Number(b.ingreso) - Number(a.ingreso) || b.monto - a.monto || texto(a.nombre, b.nombre) || orden(a.deCategoria) - orden(b.deCategoria) || texto(a.deCategoria?.name, b.deCategoria?.name) || orden(a.deSub) - orden(b.deSub) || texto(a.clave, b.clave),
    )
    .map(({ deCategoria: _c, deSub: _s, ...linea }) => linea);
}

/** El saldo de hoy de las cuentas que suman, como en la cifra del plan, y cuántas son. */
export function saldoDeHoy(l: Leido): { saldo: number | null; cuentas: number } {
  const vacio: Leido = { ...l, plan: { ...l.plan, default_months_ahead: 1, default_months_back: 0 }, lineas: [], cambios: [], prestamos: null };
  const { enSaldo } = preparar(vacio);
  return { saldo: calcularFlujo(vacio).saldo_hoy, cuentas: [...(enSaldo ?? [])].filter((x) => l.lookup.accounts.get(x)?.is_system_account !== true).length };
}

export async function propuesta(ctx: ToolContext): Promise<Propuesta> {
  const r = await leerFlujo(ctx, { sinPlan: true });
  if ("vacio" in r) return { disponible: r.vacio.disponible, hay_plan: false, divisa: r.vacio.divisa, saldo_hoy: null, cuentas: 0, lineas: [], ingreso_en: null };
  const l = r.leido;
  const base = { disponible: true, hay_plan: l.plan.sync_id !== "", divisa: l.divisa };
  const { saldo, cuentas } = saldoDeHoy(l);
  return { ...base, saldo_hoy: saldo, cuentas, lineas: proponer(l), ingreso_en: categoriaDelIngreso(l)?.name?.trim() ?? null };
}

// ─── Agregar una línea ─────────────────────────────────────────────────────────────────────────────────────────

const FRECUENCIAS: Record<string, string> = { daily: "diaria", weekly: "semanal", monthly: "mensual", yearly: "anual" };

/** ¿Ya hay una línea por promedio o a mano para esto, en este lado? (`FlujoLineasSinDuplicar.yaEnElPlan`). */
export const enElPlan = (lineas: readonly Linea[], de: { ingreso: boolean; categoria: string | null; subcategoria: string | null }): boolean =>
  lineas.some((x) => x.esIngreso === de.ingreso && !x.pagos.length && (de.subcategoria ? x.subcategoria === de.subcategoria : !x.subcategoria && x.categoria !== null && x.categoria === de.categoria));

/** Los pagos de tu lado: activos primero y por nombre. Los de un grupo siguen su propio camino. */
function pagosParaLineas(l: Leido, p: Preparado): PagoParaLinea[] {
  const dueno = new Map<string, { id: string; nombre: string }>();
  p.filas.forEach((r, i) => {
    if (metodoDe(r.estimation_method) !== "scheduled") return;
    for (const x of pagosDe(r)) if (!dueno.has(x)) dueno.set(x, { id: p.lineas[i]!.id, nombre: p.lineas[i]!.nombre });
  });
  return l.pagos
    .filter((q) => q.group_zone_id === null)
    .map((q): PagoParaLinea => {
      const sub = l.lookup.subcategories.get(id(q.subcategory_ref) ?? "");
      return {
        id: q.sync_id.toLowerCase(),
        nombre: q.name?.trim() ?? "",
        ...cara(sub, l.lookup.categories.get(sub?.category_ref ?? "")),
        ingreso: q.transaction_type === "income",
        activo: q.is_active !== false,
        ...montoDelPago(l, q),
        importe: Math.abs(num(q.amount) ?? 0),
        divisa: q.currency_code || l.divisa,
        frecuencia: q.is_recurring === false ? "una_vez" : (FRECUENCIAS[q.recurrence_type ?? "monthly"] ?? "mensual"),
        cada: q.is_recurring === false ? 1 : Math.max(1, q.recurrence_interval ?? 1),
        linea: dueno.get(q.sync_id.toLowerCase()) ?? null,
      };
    })
    .sort((a, b) => Number(b.activo) - Number(a.activo) || (a.nombre ?? "").localeCompare(b.nombre ?? "", undefined, { numeric: true }));
}

export function opcionesParaLineas(l: Leido): OpcionesParaLineas {
  const p = preparar(l);
  const este = monthStart(l.hoy);
  const totalDe = totales(movimientosDelPlan(l, p.historia));
  // Seis meses contados desde hoy, no meses completos.
  const desde = `${addMonths(este, -6).slice(0, 8)}${l.hoy.slice(8, 10)}`;
  const movido = new Map<string, number>();
  // Un gasto con devoluciones cuenta «mi parte»; los de grupo, enteros, como en la app.
  const devoluciones = l.grupos.refundsOnly;
  for (const tx of l.txs) {
    const c = categoryOf(l.lookup, tx);
    if (!c || !tx.date || devoluciones.isSuppressed(tx) || (p.diaDe.get(tx) ?? "") < desde) continue;
    movido.set(c.sync_id, (movido.get(c.sync_id) ?? 0) + devoluciones.magnitude(preferredAmount(tx, l.divisa, l.rates, devoluciones)?.value ?? 0, tx));
  }
  const opcion = (c: CategoryRow, s: SubcategoryRow | null): OpcionDeLinea => ({
    id: (s ?? c).sync_id,
    nombre: (s ?? c).name?.trim() ?? "",
    ...cara(s, c),
    en_plan: enElPlan(p.lineas, { ingreso: c.is_income === true, categoria: c.sync_id, subcategoria: s?.sync_id ?? null }),
    opciones: conHistoria(totalDe({ subcategoria: s?.sync_id ?? null, categoria: c.sync_id }), este),
  });
  const categorias = [...l.lookup.categories.values()].filter(visible).map((c): CategoriaParaLinea => ({
    ...opcion(c, null),
    ingreso: c.is_income === true,
    seis_meses: round2(movido.get(c.sync_id) ?? 0),
    subcategorias: subcategoriasDe(l, c.sync_id).map((s) => opcion(c, s)),
  }));
  const deOrden = (x: { id: string }) => orden(l.lookup.categories.get(x.id));
  return { divisa: l.divisa, categorias: categorias.sort((a, b) => b.seis_meses - a.seis_meses || deOrden(a) - deOrden(b)), pagos: pagosParaLineas(l, p) };
}

export async function opciones(ctx: ToolContext): Promise<OpcionesParaLineas> {
  const r = await leerFlujo(ctx);
  if ("vacio" in r) throw new InvalidInputError("no hay plan");
  return opcionesParaLineas(r.leido);
}

// ─── Cambiar cómo se calcula ───────────────────────────────────────────────────────────────────────────────────

/** El límite que tendría una línea con otra forma de calcularse, sin mirar lo que se escribió encima (`previews`). */
function conMetodo(l: Leido, p: Preparado, fila: LineaRow, metodo: Metodo, mes: Day) {
  const linea = id(fila.sync_id)!;
  const motor = p.lineas.map((x) => (x.id === linea ? { ...x, pagos: [] } : x));
  return limites({ ...l, cambios: [] }, [{ ...fila, estimation_method: metodo, amount_changes_raw: null }], motor, p.historia, [mes]).de(linea, mes);
}

/** El límite de un mes de una línea con estos pagos y este extra, o con este monto en otra moneda (`limiteDelMes`). */
export function limiteCon(l: Leido, fila: LineaRow, mes: Day): number {
  const linea = id(fila.sync_id)!;
  return limites({ ...l, cambios: [] }, [{ ...fila, amount_changes_raw: null }], [], [], [mes]).de(linea, mes).monto;
}

export function calculoDeLinea(l: Leido, linea: string, mes: Day): CalculoDeLinea | null {
  const p = preparar(l);
  const i = p.lineas.findIndex((x) => x.id === linea);
  if (i < 0 || !p.meses.includes(mes)) return null;
  const [x, fila] = [p.lineas[i]!, p.filas[i]!];
  const actual = p.planeado.de(linea, mes);
  const escrito = actual.ajuste || actual.desde !== null;
  const suyo = metodoDe(fila.estimation_method);
  const metodo = escrito ? "manual" : suyo;
  const ofrecidos: Metodo[] = [...METODOS_DE_HISTORIA];
  if (metodo !== "manual" && metodo !== "scheduled" && !ofrecidos.includes(metodo)) ofrecidos.unshift(metodo);
  const fijo = num(fila.limit_foreign_amount);
  const deUnPago = (q: PagoParaLinea) => {
    const { planeado } = p;
    const d = planeado.desglose({ ...fila, estimation_method: "scheduled", scheduled_payment_ids_raw: q.id, limit_extra_amount: null }, mes)?.pagos[0];
    return { ...q, convertido: round2(d?.convertido ?? 0), suma: d?.estado === "suma", convertido_aproximado: d?.aproximado ?? false };
  };
  return {
    linea,
    nombre: x.nombre,
    ingreso: x.esIngreso,
    mes,
    divisa: l.divisa,
    metodo,
    monto: round2(actual.monto),
    opciones: ofrecidos.map((m) => {
      const e = conMetodo(l, p, fila, m, mes);
      return { metodo: m, monto: round2(e.monto), aislados: e.estimacion?.aislados ?? [], usados: e.estimacion?.usados ?? [] };
    }),
    fijo: !escrito && suyo === "manual" && fila.limit_currency_code && fila.limit_currency_code !== l.divisa && fijo !== null ? { importe: Math.abs(fijo), divisa: fila.limit_currency_code } : null,
    pagos: pagosParaLineas(l, p).filter((q) => q.ingreso === x.esIngreso).map(deUnPago),
    elegidos: suyo === "scheduled" ? pagosDe(fila) : [],
    extra: suyo === "scheduled" ? Math.max(num(fila.limit_extra_amount) ?? 0, 0) || null : null,
    tasas: Object.fromEntries(Object.keys(STATIC_RATES_PER_USD).map((c) => [c, p.planeado.tasa(c, mes)])),
  };
}

export async function calculo(ctx: ToolContext, q: URLSearchParams): Promise<CalculoDeLinea> {
  const mes = q.get("mes") ?? "";
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(mes)) throw new InvalidInputError("mes no es válido");
  const r = await leerFlujo(ctx, { tasasDesde: `${mes}-01` });
  const c = "vacio" in r ? null : calculoDeLinea(r.leido, id(q.get("linea")) ?? "", `${mes}-01`);
  if (!c) throw new InvalidInputError("la línea o el mes no están en el plan");
  return c;
}
