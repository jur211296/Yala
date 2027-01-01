/**
 * Estadísticas (lote 4 de la auditoría del 16-dic-2026): Resumen, Distribución y Tendencias en los períodos de la
 * app, con sus filtros.
 *
 * Los totales, el gasto más alto y las conversiones son los del núcleo (`shared-core/src/logic`), que ya tienen paridad con
 * la app. Aquí se porta lo que no está allí:
 * - El período anterior, alineado: `PreviousPeriodHelper` + `DateAlignmentHelper.alignedPreviousInterval`. Uno en curso se
 *   compara hasta el día equivalente a hoy; «Todo el tiempo» no se compara.
 * - El reparto por categoría, subcategoría, etiqueta y necesidad: `TopSpendingCategoriesCalculator`,
 *   `TopSubcategoriesCalculator`, `TagSpendingCalculator` y `NeedTrendHelper`.
 * - Los filtros, que son `EntityFilter`: si hay «solo estas», tiene que estar; nunca en «sin estas». El tipo, el importe y la
 *   nota (`FilterService`) dicen lo mismo que los de Registros (`condiciones`, en `registros.ts`).
 *
 * Si en una categoría se devolvió más de lo que se gastó, sale en negativo y no cuenta como parte del total, como en la app
 * (`BreakdownSide`, desde el 23-dic-2026). Así las subcategorías suman su categoría, y las categorías, el gasto del Resumen.
 * Las etiquetas suman magnitudes, como la app.
 */
import { linesByHead } from "../../../../shared-core/src/logic/accountLines";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { addDays, addMonths, daysInclusive, InvalidInputError, monthEnd, txDay, type Day, type Period } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { isCollectedLeg, NO_GROUP_ADJUSTMENT, type GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { dayInPreviousPayCycle, payCycle } from "../../../../shared-core/src/logic/payCycle";
import { highestExpense, onScreen, periodDays, variationPct, type StatsContext } from "../../../../shared-core/src/logic/stats";
import { eligibleForStats, isIncomeOf, preferredAmount, storedConversionMissing, summarize, txKindOf } from "../../../../shared-core/src/logic/summary";
import { num, round2, type CategoryRow, type SubcategoryRow, type TxRow } from "../../../../shared-core/src/logic/types";
import { hexColor, loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, sfSymbol, type ToolContext } from "../../../../shared-core/src/toolCore";
import type { Compartidos, DistribucionPanel, Estadisticas, Lado, Reparto, Trozo, TrozoCategoria } from "../../client/app/estadisticas/tipos";
import { paraEstadisticas } from "./compartido";
import { gastosHormiga } from "./hormiga";
import { cabezas, comercioDe } from "./panel";
import { cicloEntero, escribirPeriodo, leerPeriodo, limites, sigueElCobro, type Calendario, type Limites, type Periodo } from "./periodos";
import { calendarioDe, calendarioParaLaPagina, notaContiene } from "./registros";

/** Meses de Tendencias. */
const MESES = 6;
/** Categorías del Resumen y del Panel. */
const PRIMERAS = 5;

// ─── El período anterior ───────────────────────────────────────────────────────────────────────────────────────

/** El mismo día un año antes; el 29 de febrero cae en el 28. */
function unAnioAntes(day: Day): Day {
  const d = `${String(Number(day.slice(0, 4)) - 1).padStart(4, "0")}${day.slice(4)}`;
  const fin = monthEnd(`${d.slice(0, 7)}-01`);
  return d < fin ? d : fin;
}

/** Con qué se compara un período, o `null` en «Todo el tiempo». */
export function anteriorA(p: Periodo, cal: Calendario): Limites | null {
  const { desde, hasta } = limites(p, cal);
  switch (p.tipo) {
    case "todo":
      return null;
    case "semana":
      return { desde: addDays(desde, -7), hasta: addDays(hasta, -7) };
    case "mes": {
      const antes = addMonths(desde, -1);
      const igual = addDays(antes, Number(cal.hoy.slice(8, 10)) - 1);
      const fin = monthEnd(antes);
      return { desde: antes, hasta: igual < fin ? igual : fin };
    }
    case "pasado":
      return { desde: addMonths(desde, -1), hasta: addDays(desde, -1) };
    // De cobro a cobro, cortado en el mismo día del ciclo anterior (`payCycleDay` de `DateAlignmentHelper`).
    case "cobro":
      return { desde: payCycle(cal.hoy, cal.diaDeCobro, -1).desde, hasta: dayInPreviousPayCycle(cal.hoy, cal.diaDeCobro) };
    case "cobro_pasado":
      return payCycle(desde, cal.diaDeCobro, -1);
    case "anio":
    case "anio_pasado":
      return { desde: unAnioAntes(desde), hasta: unAnioAntes(hasta) };
    case "7dias":
    case "30dias":
    case "rango":
      // Un ciclo más antiguo, al que llevaron las flechas: con el ciclo anterior, no con los mismos días.
      if (sigueElCobro(p, cal)) return payCycle(desde, cal.diaDeCobro, -1);
      return { desde: addDays(desde, -daysInclusive(desde, hasta)), hasta: addDays(desde, -1) };
  }
}

/** Con el período anterior o con el mismo período del año pasado (`ComparisonMode`). */
export type Contra = "anterior" | "anio";

/** ¿Este período deja elegir con qué se compara? Los de año solo se comparan con el año anterior, como la app. */
export function eligeContra(p: Periodo): boolean {
  return p.tipo !== "anio" && p.tipo !== "anio_pasado" && p.tipo !== "todo";
}

/** Con qué días se compara, o `null` en «Todo el tiempo». La misma regla en Estadísticas y en la Comparativa. */
export function conQueSeCompara(p: Periodo, contra: Contra, cal: Calendario): Limites | null {
  if (p.tipo === "todo") return null;
  if (contra === "anterior" || !eligeContra(p)) return anteriorA(p, cal);
  const { desde, hasta } = limites(p, cal);
  return { desde: unAnioAntes(desde), hasta: unAnioAntes(hasta) };
}

/** Lo elegido en «Comparado con», de la consulta. Algo que no sea ninguna de las dos es un 400. */
export function leerContra(q: URLSearchParams): Contra {
  const raw = q.get("contra") || "anterior";
  if (raw !== "anterior" && raw !== "anio") throw new InvalidInputError("contra no es válido");
  return raw;
}

// ─── Los filtros ───────────────────────────────────────────────────────────────────────────────────────────────

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
/** Los de la hoja de Registros. Una transferencia no cuenta en Estadísticas: con solo ese tipo no queda nada. */
const TIPOS = ["gasto", "ingreso", "transferencia"];
const NECESIDADES = ["esencial", "prioritaria", "opcional", "sin_clasificacion"];
const MAX_IDS = 400;

/**
 * La que se le puso a mano (`need_override`) y, si no, la de su subcategoría (YAL-567, `effectiveNeed`, como la
 * Comparativa); sin ninguna de las dos ni categoría, no hay necesidad. Igual que `NeedTrendHelper` y `FilterService`.
 */
export function necesidadDe(cat: CategoryRow | null, sub: SubcategoryRow | null, aMano: string | null | undefined): string {
  const n = aMano ?? (cat ? sub?.nature_raw_value : null);
  return n && NECESIDADES.includes(n) ? n : "sin_clasificacion";
}

const subDe = (lookup: Lookup, tx: TxRow) => (tx.subcategory_ref ? (lookup.subcategories.get(tx.subcategory_ref) ?? null) : null);

/** «mayor:100», «menor:50» o «entre:10:20», sobre el importe sin signo en la moneda del movimiento (`AmountFilterCondition`). */
function montoDe(raw: string): (importe: number) => boolean {
  const n = String.raw`(\d{1,12}(?:\.\d{1,4})?)`;
  const m = new RegExp(`^(?:(mayor|menor):${n}|entre:${n}:${n})$`).exec(raw);
  if (!m) throw new InvalidInputError("monto no es válido");
  const [a, min, max] = [Number(m[2]), Number(m[3]), Number(m[4])];
  if (m[1] === "mayor") return (x) => x > a;
  if (m[1] === "menor") return (x) => x < a;
  return (x) => x >= min && x <= max;
}

/** Qué movimientos pasan los filtros de la consulta. Uno mal escrito es un 400. */
export function filtroDe(q: URLSearchParams, lookup: Lookup): (tx: TxRow) => boolean {
  const leer = (clave: string, vale: (v: string) => boolean, abrir: (ids: string[]) => string[] = (x) => x) => {
    const lista = (k: string) => {
      const out = (q.get(k) ?? "").split(",").filter(Boolean);
      if (out.length > MAX_IDS || !out.every(vale)) throw new InvalidInputError(`${k} no es válido`);
      return new Set(abrir(out));
    };
    const [si, no] = [lista(clave), lista(`no_${clave}`)];
    return (tiene: readonly (string | null)[]) => (si.size === 0 || tiene.some((v) => v !== null && si.has(v))) && !tiene.some((v) => v !== null && no.has(v));
  };
  const esId = (v: string) => UUID.test(v);
  // Una tarjeta con varias divisas se elige entera.
  const lineas = linesByHead(lookup.accounts.values());
  const cuenta = leer("cuenta", esId, (ids) => ids.flatMap((id) => [id, ...(lineas.get(id) ?? [])]));
  const categoria = leer("categoria", esId);
  const etiqueta = leer("etiqueta", esId);
  const necesidad = leer("necesidad", (v) => NECESIDADES.includes(v));
  const divisa = leer("divisa", (v) => /^[A-Z]{3}$/.test(v));
  const tipos = (q.get("tipo") ?? "").split(",").filter(Boolean);
  if (!tipos.every((x) => TIPOS.includes(x))) throw new InvalidInputError("tipo no es válido");
  const monto = q.get("monto") ? montoDe(q.get("monto")!) : null;
  const nota = q.get("nota")?.trim() ? notaContiene(q.get("nota")!) : null;
  return (tx) =>
    cuenta([tx.account_ref]) &&
    categoria([tx.category_ref, tx.subcategory_ref]) &&
    etiqueta(tx.tag_refs ?? []) &&
    necesidad([necesidadDe(categoryOf(lookup, tx), subDe(lookup, tx), tx.need_override)]) &&
    divisa([(tx.currency_code ?? "USD").toUpperCase()]) &&
    (tipos.length === 0 || tipos.includes(txKindOf(tx, categoryOf(lookup, tx)))) &&
    (!monto || monto(Math.abs(num(tx.amount) ?? 0))) &&
    (!nota || nota(tx.note));
}

// ─── Lo que suma en un período ─────────────────────────────────────────────────────────────────────────────────

export interface Fila {
  tx: TxRow;
  cat: CategoryRow | null;
  sub: SubcategoryRow | null;
  ingreso: boolean;
  /** En la divisa principal y hacia su lado: un gasto es positivo, y su devolución, negativa. */
  valor: number;
  /** Lo que suma donde se cuenta sin signo (etiquetas, lo de tus grupos): `valor` en positivo, salvo un gasto devuelto de más, que resta. */
  tamano: number;
  aprox: number;
}

/** Los movimientos que cuentan entre esos días: la regla de `summarize`, fila a fila. */
export function filasDe(txs: readonly TxRow[], lookup: Lookup, { desde, hasta }: Limites, ctx: StatsContext): Fila[] {
  const groups = ctx.groups ?? NO_GROUP_ADJUSTMENT;
  const out: Fila[] = [];
  for (const tx of txs) {
    const dia = eligibleForStats(tx, lookup, ctx.today, ctx.tz);
    if (!dia || dia < desde || dia > hasta || groups.isSuppressed(tx)) continue;
    const v = preferredAmount(tx, ctx.preferredCurrency, ctx.rates, groups);
    if (!v) continue;
    const cat = categoryOf(lookup, tx);
    const ingreso = isIncomeOf(cat, tx);
    out.push({ tx, cat, sub: subDe(lookup, tx), ingreso, valor: ingreso ? v.value : 0 - v.value, tamano: groups.magnitude(v.value, tx), aprox: v.approximate });
  }
  return out;
}

// ─── El reparto ────────────────────────────────────────────────────────────────────────────────────────────────

interface Monton {
  fila: Fila;
  /** El movimiento más grande: da el nombre y el ícono de un comercio. */
  mayor: Fila;
  id: string | null;
  importe: number;
  aprox: number;
  movimientos: number;
}

/** Suma las filas por sus claves. Una fila puede ir a varias (etiquetas) o a ninguna. */
function amontonar(filas: readonly Fila[], claves: (f: Fila) => (string | null)[], magnitud = false): Map<string | null, Monton> {
  const out = new Map<string | null, Monton>();
  for (const fila of filas) {
    for (const id of claves(fila)) {
      const m = out.get(id) ?? { fila, mayor: fila, id, importe: 0, aprox: 0, movimientos: 0 };
      m.importe += magnitud ? fila.tamano : fila.valor;
      m.aprox += fila.aprox;
      m.movimientos += 1;
      if (fila.valor > m.mayor.valor) m.mayor = fila;
      out.set(id, m);
    }
  }
  return out;
}

type Cara = Pick<Trozo, "id" | "nombre" | "categoria" | "categoria_id" | "icono" | "color">;

/** Los montones como trozos, del mayor al menor; lo que no tiene nombre, detrás a igual importe. */
function trozos(ahora: Map<string | null, Monton>, antes: Map<string | null, Monton> | null, cara: (m: Monton) => Cara | null): Trozo[] {
  const lista = [...ahora.values()];
  const suma = lista.reduce((s, m) => s + Math.max(0, m.importe), 0);
  return lista
    .flatMap((m) => {
      const c = cara(m);
      return c ? [{ m, c }] : [];
    })
    .sort((a, b) => Math.abs(b.m.importe) - Math.abs(a.m.importe) || Number(a.c.id === null) - Number(b.c.id === null) || (a.c.nombre ?? "").localeCompare(b.c.nombre ?? "", "es"))
    .map(({ m, c }) => ({
      ...c,
      importe: round2(m.importe),
      porcentaje: suma > 0 ? round2((Math.max(0, m.importe) / suma) * 100) : 0,
      movimientos: m.movimientos,
      aproximado: marksApproximate(m.aprox, m.importe),
      anterior: antes ? round2(antes.get(m.id)?.importe ?? 0) : null,
      variacion: antes ? variationPct(m.importe, antes.get(m.id)?.importe ?? 0) : null,
    }));
}

type ConLook = { icon_name?: unknown; color_hex?: unknown };
const look = (r: object | null): Pick<Trozo, "icono" | "color"> => ({ icono: sfSymbol((r as ConLook | null)?.icon_name), color: hexColor((r as ConLook | null)?.color_hex) });
/** La app llama así a lo que se guardó sin nombre. */
const nombre = (r: { name: string | null }) => r.name ?? "(sin nombre)";

const caraCategoria = ({ fila: { cat } }: Monton): Cara => ({ id: cat?.sync_id ?? null, nombre: cat && nombre(cat), categoria: cat && nombre(cat), categoria_id: cat?.sync_id ?? null, ...look(cat) });

function caraSubcategoria({ fila: { cat, sub } }: Monton): Cara {
  // Sin categoría es una sola fila, aunque le quede colgando una subcategoría.
  const s = cat ? sub : null;
  const suyo = look(s);
  const suCategoria = look(cat);
  return {
    id: s?.sync_id ?? null,
    nombre: s && nombre(s),
    categoria: cat && nombre(cat),
    categoria_id: cat?.sync_id ?? null,
    icono: suyo.icono ?? suCategoria.icono,
    color: suyo.color ?? suCategoria.color,
  };
}

const claveSub = (f: Fila) => [f.cat ? `${f.cat.sync_id}|${f.sub?.sync_id ?? ""}` : null];

/** Un comercio se llama como lo escribió la persona en su movimiento más grande, y lleva el ícono de su categoría. */
function caraComercio({ id, mayor }: Monton): Cara {
  const { icono, color } = caraSubcategoria({ fila: mayor } as Monton);
  return { id, nombre: comercioDe(mayor.tx.note)?.nombre ?? null, categoria: null, categoria_id: null, icono: id ? icono : null, color: id ? color : null };
}

/** El reparto de un lado. `antes`: lo del período anterior, o `null` si no se compara. */
export function repartir(filas: readonly Fila[], antes: readonly Fila[] | null, lado: Lado, lookup: Lookup): Reparto {
  const suyas = (f: readonly Fila[]) => f.filter((x) => lado === "ambos" || x.ingreso === (lado === "ingreso"));
  const [ahora, previas] = [suyas(filas), antes && suyas(antes)];
  const por = (claves: (f: Fila) => (string | null)[], cara: (m: Monton) => Cara | null, de: (f: Fila) => boolean = () => true, magnitud = false) =>
    trozos(amontonar(ahora.filter(de), claves, magnitud), previas && amontonar(previas.filter(de), claves, magnitud), cara);

  const total = ahora.reduce((s, f) => s + f.valor, 0);
  const cabeza = cabezas(lookup);
  // Lo que suman las etiquetas, con lo de las que ya no salen este período. No es el total: lo que no lleva etiqueta no entra.
  const conEtiqueta = (f: readonly Fila[]) => f.reduce((s, x) => s + x.tamano * new Set((x.tx.tag_refs ?? []).filter((id) => lookup.tags.has(id))).size, 0);
  const etiquetado = conEtiqueta(ahora);
  return {
    total: round2(total),
    total_etiquetas: { importe: round2(etiquetado), variacion: previas && variationPct(etiquetado, conEtiqueta(previas)) },
    variacion: previas && variationPct(total, previas.reduce((s, f) => s + f.valor, 0)),
    aproximado: marksApproximate(ahora.reduce((s, f) => s + f.aprox, 0), total),
    categorias: por((f) => [f.cat?.sync_id ?? null], caraCategoria)
      // «Sin categoría» que suma cero no es un trozo, como en la app.
      .filter((c) => c.id !== null || c.importe !== 0)
      .map((c): TrozoCategoria => ({
        ...c,
        ingreso: c.id !== null && lookup.categories.get(c.id)?.is_income === true,
        subcategorias: c.id === null ? [] : por(claveSub, caraSubcategoria, (f) => f.cat?.sync_id === c.id),
      })),
    subcategorias: por(claveSub, caraSubcategoria),
    comercios: por((f) => [comercioDe(f.tx.note)?.clave ?? null], caraComercio),
    cuentas: por(
      (f) => [f.tx.account_ref ? cabeza(f.tx.account_ref) : null],
      ({ id }) => {
        const cuenta = lookup.accounts.get(id ?? "") ?? null;
        return { id: cuenta?.sync_id ?? null, nombre: cuenta && nombre(cuenta), categoria: null, categoria_id: null, ...look(cuenta) };
      },
    ),
    // Las de una etiqueta borrada no salen, pero cuentan en el total de los porcentajes, como en la app.
    etiquetas: por(
      (f) => [...new Set(f.tx.tag_refs ?? [])],
      ({ id }) => {
        const tag = lookup.tags.get(id ?? "");
        return tag ? { id, nombre: nombre(tag), categoria: null, categoria_id: null, icono: "tag.fill", color: null } : null;
      },
      undefined,
      true,
    ),
    necesidades: por((f) => [necesidadDe(f.cat, f.sub, f.tx.need_override)], ({ id }) => ({ id, nombre: id, categoria: null, categoria_id: null, icono: null, color: null }), (f) => !f.ingreso).sort(
      (a, b) => NECESIDADES.indexOf(a.id!) - NECESIDADES.indexOf(b.id!),
    ),
  };
}

// ─── Lo compartido ─────────────────────────────────────────────────────────────────────────────────────────────

const diasDe = ({ desde, hasta }: Limites) => daysInclusive(desde, hasta);

/**
 * Los gastos de tus grupos en el período, para las observaciones (`GroupInsightsContext` de `InsightsCalculator`): tu parte de cada
 * uno. Ni las patas de préstamo, ni las recargas de tu parte, ni lo cobrado de una venta. `null` si no hay ninguno.
 */
export function loCompartido(ahora: readonly Fila[], antes: readonly Fila[] | null, groups: Pick<GroupAdjustment, "isSuppressed">): Compartidos | null {
  const suyos = (f: readonly Fila[]) => f.filter(({ tx }) => tx.split_expense_id && !tx.balance_adjustment_type && !groups.isSuppressed(tx) && !isCollectedLeg(tx.split_lines_raw));
  const suma = (f: readonly Fila[]) => f.reduce((s, x) => s + x.tamano, 0);
  const filas = suyos(ahora);
  if (filas.length === 0) return null;
  const previas = antes ? suyos(antes) : [];
  const porNombre = new Map<string, number>();
  for (const f of filas) {
    const n = f.sub?.name ?? f.cat?.name ?? "";
    porNombre.set(n, (porNombre.get(n) ?? 0) + f.tamano);
  }
  const [mayor] = [...porNombre].sort(([a, x], [b, y]) => y - x || (a < b ? -1 : 1));
  const total = suma(filas);
  return {
    total: round2(total),
    gastos: filas.length,
    anterior: previas.length > 0 ? round2(suma(previas)) : null,
    mayor: mayor && mayor[0] ? { nombre: mayor[0], porcentaje: total > 0 ? (mayor[1] / total) * 100 : 0 } : null,
  };
}

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * Los movimientos de esos días, sin repetir. Tramos que se tocan se leen juntos; separados, cada uno por su lado: pedir de
 * golpe desde 2019 hasta hoy llegaría antes al tope de filas, y lo que se corta es lo más antiguo.
 */
export async function leerTramos(ctx: ToolContext, tramos: Limites[], tz: string): Promise<{ rows: TxRow[]; truncated: boolean }> {
  const juntos: Limites[] = [];
  for (const t of [...tramos].sort((a, b) => (a.desde < b.desde ? -1 : 1))) {
    const ultimo = juntos[juntos.length - 1];
    if (ultimo && t.desde <= addDays(ultimo.hasta, 31)) ultimo.hasta = t.hasta > ultimo.hasta ? t.hasta : ultimo.hasta;
    else juntos.push({ ...t });
  }
  const r = await Promise.all(juntos.map((t) => loadTxInRange(ctx, t.desde, t.hasta, tz)));
  return { rows: [...new Map(r.flatMap((x) => x.rows).map((t) => [t.sync_id, t])).values()], truncated: r.some((x) => x.truncated) };
}

/** Los movimientos con lo que hace falta para sumarlos. */
async function preparar(ctx: ToolContext, tramos: Limites[], cal: Awaited<ReturnType<typeof calendarioDe>>) {
  const [lookup, txs] = await Promise.all([loadLookup(ctx), leerTramos(ctx, tramos, cal.tz)]);
  const { code } = resolvePreferredCurrency(cal.prefs, txs.rows.map((t) => t.preferred_currency_code));
  // Las tasas pesan (una fila por día y aparato) y casi todo viene ya convertido: solo las de los días que hacen falta.
  const dias = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== code)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day ?? cal.hoy)
    .sort();
  const rates = dias.length > 0 ? await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2)) : buildRateBook([]);
  // Con todos los movimientos, también los que un filtro deja fuera: cada gasto de grupo necesita sus dos patas.
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  return { lookup, txs, sctx: { today: cal.hoy, tz: cal.tz, preferredCurrency: code, rates, groups } };
}

/** Los nombres de período de antes del lote 4: una página abierta durante el despliegue los sigue pidiendo. */
const DE_ANTES: Record<string, string> = { mes_actual: "mes", mes_pasado: "pasado", anio_actual: "anio" };

export async function estadisticas(todo: ToolContext, q: URLSearchParams): Promise<Estadisticas> {
  const ctx = paraEstadisticas(todo);
  const raw = q.get("periodo") || "mes";
  const periodo = leerPeriodo(DE_ANTES[raw] ?? raw);
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const cal = await calendarioDe(ctx);
  const lim = limites(periodo, cal);
  const anterior = conQueSeCompara(periodo, leerContra(q), cal);
  const meses = Array.from({ length: MESES }, (_, i) => addMonths(cal.hoy, i - MESES + 1));
  const { lookup, txs, sctx } = await preparar(ctx, [...(anterior ? [anterior] : []), lim, { desde: meses[0]!, hasta: cal.hoy }], cal);
  const filtradas = onScreen(txs.rows, lookup).filter(filtroDe(q, lookup));
  // Un rango propio que pasa de hoy suma también lo fechado después, como la app.
  const pctx: StatsContext = { ...sctx, today: lim.hasta > cal.hoy ? lim.hasta : cal.hoy };
  const sumar = (l: Limites, c: StatsContext) => summarize(filtradas, lookup, { ...l, etiqueta: "" } satisfies Period, { ...c, top: 0 });

  const ahora = filasDe(filtradas, lookup, lim, pctx);
  const antes = anterior && filasDe(filtradas, lookup, anterior, pctx);
  const s = sumar(lim, pctx);
  const a = anterior && sumar(anterior, pctx);
  const gasto = repartir(ahora, antes, "gasto", lookup);

  // «Todo el tiempo» reparte desde el primer registro, no desde hace diez años.
  let desde = lim.desde;
  if (periodo.tipo === "todo") {
    const primero = txs.rows.map((t) => txDay(t, cal.tz)).filter((d): d is Day => d !== null && d >= lim.desde && d <= lim.hasta).sort()[0];
    desde = primero ?? lim.desde;
  }
  const dias = periodDays({ desde, hasta: lim.hasta, etiqueta: "" });
  const medio = s.gastos / dias;
  const contra = (f: "ingresos" | "gastos" | "neto") => a && variationPct(s[f], a[f]);

  const tendencias = meses.map((m, i) => {
    const l = { desde: m, hasta: i === MESES - 1 ? cal.hoy : monthEnd(m) };
    return { mes: m.slice(0, 7), ...l, r: sumar(l, sctx) };
  });

  return {
    periodo: escribirPeriodo(periodo),
    calendario: calendarioParaLaPagina(cal),
    resumen: {
      divisa: s.divisa,
      periodo: lim,
      anterior,
      ingresos: s.ingresos,
      gastos: s.gastos,
      neto: s.neto,
      movimientos: s.movimientos,
      variacion: {
        ingresos: contra("ingresos"),
        gastos: contra("gastos"),
        neto: contra("neto"),
        gasto_medio_diario: a && variationPct(medio, a.gastos / periodDays({ ...anterior!, etiqueta: "" })),
      },
      gasto_medio_diario: round2(medio),
      dias,
      top_categorias: gasto.categorias.slice(0, PRIMERAS),
      gasto_mas_alto: highestExpense(filtradas, lookup, { ...lim, etiqueta: "" }, pctx),
      hormiga: gastosHormiga(
        ahora.map((f) => {
          // En la misma divisa solo duda lo que restó una devolución en otra moneda (`InsightsCalculator.txAmountChecked`).
          const igual = (f.tx.currency_code ?? "USD").toUpperCase() === sctx.preferredCurrency.toUpperCase();
          return { tx: f.tx, ingreso: f.ingreso, subcategoria: f.sub?.name ?? null, importe: igual ? sctx.groups.magnitude(sctx.groups.amount(f.tx) ?? 0, f.tx) : f.tamano, aprox: igual ? sctx.groups.approximateNativeMagnitude(f.tx) : f.aprox };
        }),
        dias,
        periodo.tipo === "mes" ? Number(monthEnd(cal.hoy).slice(8, 10)) : periodo.tipo === "cobro" ? diasDe(cicloEntero(periodo, cal)!) : null,
      ),
      compartido: loCompartido(ahora, antes, sctx.groups),
      aproximado: s.aproximado_detalle,
      sin_categoria: s.sin_categoria.movimientos,
    },
    distribucion: { divisa: s.divisa, ...gasto },
    distribucion_ingreso: repartir(ahora, antes, "ingreso", lookup),
    distribucion_ambos: repartir(ahora, antes, "ambos", lookup),
    tendencias: tendencias.map(({ r, ...m }) => ({ ...m, ingresos: r.ingresos, gastos: r.gastos, neto: r.neto })),
    necesidades_mes: tendencias.map(({ mes, desde, hasta }) => {
      const de = amontonar(
        filasDe(filtradas, lookup, { desde, hasta }, sctx).filter((f) => !f.ingreso),
        (f) => [necesidadDe(f.cat, f.sub, f.tx.need_override)],
      );
      const suma = (n: string) => round2(de.get(n)?.importe ?? 0);
      return { mes, esencial: suma("esencial"), prioritaria: suma("prioritaria"), opcional: suma("opcional"), sin_clasificacion: suma("sin_clasificacion") };
    }),
    tendencias_aproximado: tendencias.some(({ r }) => r.aproximado),
    no_suman: filtradas
      .filter((t) => {
        const dia = sctx.groups.isSuppressed(t) ? txDay(t, cal.tz) : null;
        return dia !== null && dia >= lim.desde && dia <= lim.hasta;
      })
      .map((t) => t.sync_id),
    sin_convertir: filtradas.filter((t) => {
      const dia = eligibleForStats(t, lookup, pctx.today, cal.tz);
      return dia !== null && dia >= lim.desde && dia <= lim.hasta && !sctx.groups.isSuppressed(t) && preferredAmount(t, sctx.preferredCurrency, sctx.rates, sctx.groups) === null;
    }).length,
    incompleto: txs.truncated,
  };
}

/** Lo primero de Distribución de este mes, para el Panel: la misma cuenta que arriba. */
export async function distribucionDelMes(todo: ToolContext): Promise<DistribucionPanel> {
  const ctx = paraEstadisticas(todo);
  const cal = await calendarioDe(ctx);
  const lim = limites({ tipo: "mes" }, cal);
  const { lookup, txs, sctx } = await preparar(ctx, [lim], cal);
  return repartir(filasDe(onScreen(txs.rows, lookup), lookup, lim, sctx), null, "gasto", lookup).categorias.slice(0, PRIMERAS);
}
