/**
 * Presupuestos: la lista y el detalle de uno (lote 9 de la auditoría del 16-dic-2026).
 *
 * Las cifras son las de `estado_presupuestos` del núcleo (`shared-core/src/logic/budgets.ts`). La web no decide qué
 * registro cuenta: cada uno del período pasa por `budgetStatuses` con ese presupuesto solo, y cuenta si el núcleo lo
 * cuenta. Así el desglose suma lo mismo que la tarjeta aunque el núcleo cambie su filtro (cuentas, subcategorías,
 * etiquetas, necesidades, gastos compartidos, divisas, «tu parte» de un gasto de grupo).
 *
 * - Lista: la del núcleo, más `hoy` (en la zona guardada: «Último día» y «Cerrado» no miran el reloj del navegador), la
 *   estrella y el orden de favoritos y la regla del límite. Ordenada por nombre, como `BudgetsViewModel` dentro de cada
 *   sección (Excedidos, Activos, Inactivos, que arma la pantalla).
 * - Detalle (`/api/presupuestos/detalle?id=&desplazamiento=`): un período —el de hoy, o `desplazamiento` períodos antes
 *   o después, con `budgetPeriod` del núcleo aplicado a un día de ese período—, lo gastado, el cupo del día
 *   (`DailyAllowanceLogic.guide`), la línea acumulada, el desglose por subcategoría con sus registros, qué cuenta y el
 *   historial de 6 períodos que termina en el elegido (`BudgetsViewModel.historyPeriodCount`).
 *
 * El límite por regla (`limit_rule`, «Según lo que ganas» / «Según lo que gastas»): se lee y se dice, pero la cifra es el
 * monto escrito (`limit_amount`). La regla sale de la proyección del Flujo de caja (`LimiteDelPresupuesto`), que no está
 * portada: con una regla puesta el iPhone puede enseñar otro límite, y la pantalla lo avisa.
 *
 * Favoritos y regla se leen aparte: si el rol no ve esas columnas, la pantalla sale sin ellas.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { budgetPeriod, budgetStatuses, type BudgetStatus } from "../../../../shared-core/src/logic/budgets";
import { addDays, addMonths, dayInZone, InvalidInputError, monthStart, txDay, yearStart, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, type RateBook } from "../../../../shared-core/src/logic/fx";
import { NO_GROUP_ADJUSTMENT, type GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { num, round2, type BudgetRow, type TxRow } from "../../../../shared-core/src/logic/types";
import {
  firstWeekday,
  hexColor,
  loadGroupAdjustment,
  loadLookup,
  loadPrefs,
  loadRates,
  loadTxInRange,
  sfSymbol,
  todayUtcKey,
  TOOL_CORES,
  zoneNotice,
  zoneOf,
  type ToolContext,
} from "../../../../shared-core/src/toolCore";

// ─── Favoritos y regla ────────────────────────────────────────────────────────────────────────────────────────

/** «Según lo que ganas» (un porcentaje de los ingresos del mes) o «Según lo que gastas». `null`: un monto fijo. */
export interface ReglaDelLimite {
  tipo: "segun_ingresos" | "segun_gasto";
  /** El porcentaje de «según lo que ganas»; `null` en la otra. */
  porcentaje: number | null;
}

export interface Extras {
  favorito: boolean;
  orden_favorito: number;
  regla: ReglaDelLimite | null;
}

interface FilaFavorito {
  sync_id: string;
  is_favorite: boolean | null;
  favorite_order: number | null;
}

interface FilaRegla {
  sync_id: string;
  limit_rule: string | null;
  limit_rule_percent: number | string | null;
}

/**
 * La regla como la lee la app (`LimiteDelPresupuesto.Regla(guardada:)`): lo que no entiende es «fijo». Solo un mensual
 * sigue una regla (`admiteRegla`): semanal, anual y único se quedan en el monto escrito.
 */
export function reglaDe(raw: string | null | undefined, porcentaje: number | string | null | undefined, periodType: string | null): ReglaDelLimite | null {
  if ((periodType ?? "monthly") !== "monthly") return null;
  if (raw === "incomePercent") return { tipo: "segun_ingresos", porcentaje: Math.min(100, Math.max(0, num(porcentaje ?? null) ?? 0)) };
  if (raw === "typicalSpending") return { tipo: "segun_gasto", porcentaje: null };
  return null;
}

/** Favoritos y regla de los presupuestos, por id. Cada lectura puede fallar sola (una columna o un permiso que falta). */
export async function leerExtras(ctx: ToolContext, filtro?: [string, string]): Promise<{ fav: Map<string, FilaFavorito>; regla: Map<string, FilaRegla> }> {
  const donde: [string, string][] = filtro ? [NOT_DELETED, filtro] : [NOT_DELETED];
  const [fav, regla] = await Promise.all([
    ctx.reader.all<FilaFavorito>("budgets", [["select", "sync_id,is_favorite,favorite_order"], ...donde, ["order", "sync_id.asc"]]).then(
      (r) => r.rows,
      () => [] as FilaFavorito[],
    ),
    ctx.reader.all<FilaRegla>("budgets", [["select", "sync_id,limit_rule,limit_rule_percent"], ...donde, ["order", "sync_id.asc"]]).then(
      (r) => r.rows,
      () => [] as FilaRegla[],
    ),
  ]);
  const porId = <T extends { sync_id: string }>(rows: T[]) => new Map(rows.map((r) => [r.sync_id.toLowerCase(), r]));
  return { fav: porId(fav), regla: porId(regla) };
}

export function extrasDe(id: string, periodType: string | null, e: { fav: Map<string, FilaFavorito>; regla: Map<string, FilaRegla> }): Extras {
  const f = e.fav.get(id.toLowerCase());
  const r = e.regla.get(id.toLowerCase());
  return {
    favorito: f?.is_favorite === true,
    orden_favorito: f?.is_favorite === true ? (f.favorite_order ?? 0) : 0,
    regla: reglaDe(r?.limit_rule, r?.limit_rule_percent, periodType),
  };
}

// ─── La lista ─────────────────────────────────────────────────────────────────────────────────────────────────

export type PresupuestoDeLaLista = BudgetStatus & Extras;

export interface ListaDePresupuestos {
  presupuestos: PresupuestoDeLaLista[];
  avisos: string[];
  zona_horaria: string;
  /** Hoy en la zona guardada de la persona. */
  hoy: Day;
}

/** El orden de la app dentro de cada sección: por nombre (`budgets.sorted { $0.budget.name < $1.budget.name }`). */
export function ordenDeLaApp<T extends { nombre: string }>(lista: readonly T[]): T[] {
  return [...lista].sort((a, b) => (a.nombre < b.nombre ? -1 : a.nombre > b.nombre ? 1 : 0));
}

const PERIODOS_DE_LA_FILA: Record<string, string> = { semanal: "weekly", mensual: "monthly", anual: "yearly", unico: "unique" };

/** `GET /api/presupuestos`. */
export async function listaDePresupuestos(ctx: ToolContext): Promise<ListaDePresupuestos> {
  const core = TOOL_CORES.find((c) => c.name === "estado_presupuestos");
  if (!core) throw new Error("shared-core: falta estado_presupuestos");
  const [r, extras] = await Promise.all([
    core.run(ctx, { solo_activos: false }) as Promise<{ presupuestos: BudgetStatus[]; avisos: string[]; zona_horaria: string }>,
    leerExtras(ctx),
  ]);
  const presupuestos = r.presupuestos.map((p) => ({ ...p, ...extrasDe(p.id, PERIODOS_DE_LA_FILA[p.periodo.tipo] ?? null, extras) }));
  return { ...r, presupuestos: ordenDeLaApp(presupuestos), hoy: dayInZone(ctx.now, r.zona_horaria) };
}

// ─── El detalle ───────────────────────────────────────────────────────────────────────────────────────────────

/** Cuántos períodos enseña el historial (`BudgetsViewModel.historyPeriodCount`). */
export const PERIODOS_DEL_HISTORIAL = 6;
/** Hasta dónde llega el selector: 60 períodos atrás y 12 adelante. */
export const DESPLAZAMIENTO_MIN = -60;
export const DESPLAZAMIENTO_MAX = 12;
/** Registros que enseña el detalle. */
export const TOPE_DE_REGISTROS = 200;

/**
 * Un día del período `n` períodos antes (negativo) o después de hoy. `budgetPeriod` del núcleo, aplicado a ese día, da
 * el período: así el período anterior es exactamente el del núcleo en esa fecha. Un «único» no se mueve.
 */
export function diaDelPeriodo(periodType: string | null, hoy: Day, n: number): Day {
  if (n === 0) return hoy;
  switch (periodType ?? "monthly") {
    case "weekly":
      return addDays(hoy, 7 * n);
    case "yearly":
      return addMonths(yearStart(hoy), 12 * n);
    case "unique":
      return hoy;
    default:
      return addMonths(monthStart(hoy), n);
  }
}

/** Los días que quedan, con la misma cuenta que `dias_restantes` del núcleo: 0 el último día y en un período cerrado. */
export function diasRestantes(periodo: { desde: Day; hasta: Day }, hoy: Day): number {
  if (periodo.hasta < hoy || periodo.desde > hoy) return 0;
  return Math.max(0, Math.round((Date.parse(periodo.hasta) - Date.parse(hoy)) / 86_400_000));
}

/**
 * El cupo del día, port de `DailyAllowanceLogic.guide`: lo que quedaba al empezar el día, repartido entre los días que
 * faltan (hoy incluido). `null` sin cupo: período cerrado o por empezar, sin límite o ya agotado.
 */
export function cupoDelDia(limite: number, gastado: number, gastadoHoy: number, diasConHoy: number) {
  const medioCentimo = 0.005;
  if (diasConHoy <= 0 || limite <= 0) return null;
  // `BudgetRemainingLogic.remaining`: lo que queda, con medio céntimo de holgura.
  const queda = limite - gastado;
  if (!(queda >= medioCentimo)) return null;
  const hoy = Math.max(0, gastadoHoy);
  const alEmpezar = limite - (gastado - hoy);
  const porDia = alEmpezar / diasConHoy;
  const resto = porDia - hoy;
  return {
    dias: diasConHoy,
    al_empezar_el_dia: round2(alEmpezar),
    por_dia: round2(porDia),
    gastado_hoy: hoy < medioCentimo ? 0 : round2(hoy),
    por_encima: resto <= -medioCentimo ? round2(-resto) : 0,
  };
}

/**
 * Reparte un total redondeado entre partes sin redondear, por mayor resto: la suma de lo enseñado es el total exacto
 * (la tarjeta), aunque cada parte se redondee por su lado.
 */
export function repartirCentimos(partes: readonly number[], total: number): number[] {
  const cent = partes.map((v) => v * 100);
  const base = cent.map((c) => Math.floor(c + 1e-7));
  let falta = Math.round(total * 100) - base.reduce((a, b) => a + b, 0);
  const orden = cent.map((c, i) => ({ i, resto: c - base[i]! })).sort((a, b) => b.resto - a.resto || a.i - b.i);
  for (let k = 0; falta !== 0 && orden.length > 0; k = (k + 1) % orden.length) {
    const i = orden[k]!.i;
    if (falta > 0) {
      base[i]! += 1;
      falta -= 1;
    } else if (base[i]! > 0) {
      base[i]! -= 1;
      falta += 1;
    }
  }
  return base.map((c) => c / 100);
}

export interface RegistroDelPresupuesto {
  id: string;
  dia: Day;
  nota: string | null;
  /** Id de la subcategoría, para filtrar por el desglose; `null`: sin subcategoría. */
  subcategoria_id: string | null;
  subcategoria: string | null;
  cuenta: string | null;
  /** Lo que cuenta en el presupuesto, en su divisa: «tu parte» de un gasto de grupo y la tasa de hoy si hace falta. */
  importe: number;
  /** El importe del registro tal cual, en su divisa. */
  original: number;
  divisa_original: string;
}

export interface Desglose {
  /** Id de la subcategoría; `null`: sin subcategoría. */
  id: string | null;
  nombre: string | null;
  categoria: string | null;
  icono: string | null;
  color: string | null;
  importe: number;
  movimientos: number;
}

export interface PeriodoDelHistorial {
  desplazamiento: number;
  desde: Day;
  hasta: Day;
  gastado: number;
  limite: number;
}

export interface DetalleDePresupuesto {
  id: string;
  nombre: string;
  divisa: string;
  hoy: Day;
  desplazamiento: number;
  /** Si el selector se puede mover: un «único» no tiene períodos. */
  movible: boolean;
  tipo_periodo: "semanal" | "mensual" | "anual" | "unico";
  periodo: { desde: Day; hasta: Day };
  limite: number;
  gastado: number;
  porcentaje: number | null;
  restante: number;
  estado: BudgetStatus["estado"];
  activo: boolean;
  aproximado: boolean;
  dias_restantes: number;
  cupo: ReturnType<typeof cupoDelDia>;
  /** La línea acumulada: lo gastado al terminar cada día, hasta `corte`. */
  acumulado: { dia: Day; importe: number }[];
  desglose: Desglose[];
  registros: RegistroDelPresupuesto[];
  /** Registros que cuentan y no caben en `registros`. */
  registros_de_mas: number;
  historial: PeriodoDelHistorial[];
  cuenta: {
    cuentas: string[];
    categorias: string[];
    subcategorias: string[];
    etiquetas: string[];
    naturalezas: string[];
    incluye_compartidos: boolean;
    fechas: { desde: Day; hasta: Day } | null;
  };
  favorito: boolean;
  regla: ReglaDelLimite | null;
}

export interface Contexto {
  hoy: Day;
  hoyUtc: string;
  tz: string;
  fw: 1 | 2;
  tasas: RateBook;
  grupos?: GroupAdjustment;
}

const TIPOS: Record<string, DetalleDePresupuesto["tipo_periodo"]> = { weekly: "semanal", yearly: "anual", unique: "unico" };

/** Lo que el registro suma en el presupuesto, con las mismas piezas que `budgetStatuses`: «tu parte» y la tasa de hoy. */
function valorEnElPresupuesto(tx: TxRow, divisa: string, c: Contexto): number | null {
  const nativo = (c.grupos ?? NO_GROUP_ADJUSTMENT).amount(tx) ?? 0;
  const de = (tx.currency_code ?? "USD").toUpperCase();
  if (de === divisa) return Math.abs(nativo);
  const out = convertOn(nativo, de, divisa, c.hoyUtc, c.tasas);
  return out ? Math.abs(out.value) : null;
}

/** El estado del núcleo de un presupuesto en el período que contiene `dia`. */
function estadoEn(b: BudgetRow, txs: TxRow[], lookup: Lookup, c: Contexto, dia: Day): BudgetStatus {
  const r = budgetStatuses([b], txs, lookup, { today: dia, todayUtc: c.hoyUtc, tz: c.tz, rates: c.tasas, firstWeekday: c.fw, soloActivos: false, groups: c.grupos });
  return r.presupuestos[0]!;
}

/** Lo que dice el detalle de un presupuesto en el período `n`, con los movimientos ya leídos. Pura: se prueba sin nube. */
export function calcularDetalle(b: BudgetRow, txs: TxRow[], lookup: Lookup, extras: Extras, c: Contexto, n: number): DetalleDePresupuesto {
  const tipo = b.period_type ?? "monthly";
  const movible = tipo !== "unique";
  const desplazamiento = movible ? n : 0;
  const dia = diaDelPeriodo(tipo, c.hoy, desplazamiento);
  const periodo = budgetPeriod(b, dia, c.tz, c.fw);
  const card = estadoEn(b, txs, lookup, c, dia);

  // Qué registros cuentan: los decide el núcleo, uno a uno.
  const dentro: { tx: TxRow; dia: Day; valor: number }[] = [];
  for (const tx of txs) {
    const d = txDay(tx, c.tz);
    if (!d || d < periodo.desde || d > periodo.hasta) continue;
    if (estadoEn(b, [tx], lookup, c, dia).movimientos !== 1) continue;
    const valor = valorEnElPresupuesto(tx, card.divisa, c);
    if (valor !== null) dentro.push({ tx, dia: d, valor });
  }
  // Del más reciente al más antiguo, como Registros.
  const clave = (x: { tx: TxRow; dia: Day }) => `${x.dia}|${x.tx.date ?? ""}|${x.tx.sync_id}`;
  dentro.sort((a, z) => (clave(a) < clave(z) ? 1 : clave(a) > clave(z) ? -1 : 0));

  // Desglose por subcategoría; los céntimos, por mayor resto, para que sume lo gastado de la tarjeta.
  const grupos = new Map<string | null, { valor: number; n: number }>();
  for (const x of dentro) {
    const k = x.tx.subcategory_ref ?? null;
    const g = grupos.get(k) ?? { valor: 0, n: 0 };
    g.valor += x.valor;
    g.n += 1;
    grupos.set(k, g);
  }
  const claves = [...grupos.keys()];
  const repartidos = repartirCentimos(claves.map((k) => grupos.get(k)!.valor), card.gastado);
  const desglose: Desglose[] = claves
    .map((k, i) => {
      const sub = k ? lookup.subcategories.get(k) : undefined;
      const cat = sub?.category_ref ? lookup.categories.get(sub.category_ref) : undefined;
      const look = (sub ?? {}) as { icon_name?: unknown; color_hex?: unknown };
      const lookCat = (cat ?? {}) as { icon_name?: unknown; color_hex?: unknown };
      return {
        id: k,
        nombre: sub?.name ?? null,
        categoria: cat?.name ?? null,
        icono: sfSymbol(look.icon_name) ?? sfSymbol(lookCat.icon_name),
        color: hexColor(look.color_hex) ?? hexColor(lookCat.color_hex),
        importe: repartidos[i]!,
        movimientos: grupos.get(k)!.n,
      };
    })
    .sort((a, z) => z.importe - a.importe || (a.nombre ?? "￿").localeCompare(z.nombre ?? "￿"));

  // La línea acumulada, día a día. En curso llega hasta hoy (o hasta el último registro, si hay alguno con fecha futura).
  const ultimo = dentro.length > 0 ? dentro[0]!.dia : periodo.desde;
  const corte = periodo.hasta < c.hoy ? periodo.hasta : periodo.desde > c.hoy ? (ultimo > periodo.desde ? ultimo : periodo.desde) : ultimo > c.hoy ? ultimo : c.hoy;
  const porDia = new Map<Day, number>();
  for (const x of dentro) porDia.set(x.dia, (porDia.get(x.dia) ?? 0) + x.valor);
  const acumulado: { dia: Day; importe: number }[] = [];
  let suma = 0;
  for (let d = periodo.desde; d <= corte && d <= periodo.hasta; d = addDays(d, 1)) {
    suma += porDia.get(d) ?? 0;
    acumulado.push({ dia: d, importe: round2(suma) });
  }
  // El último punto es lo gastado de la tarjeta (la suma por días y la del núcleo solo difieren en el orden de sumar).
  if (acumulado.length > 0 && corte >= ultimo) acumulado[acumulado.length - 1]!.importe = card.gastado;

  // El cupo del día solo existe en el período de hoy.
  const dias = diasRestantes(periodo, c.hoy);
  const enCurso = periodo.desde <= c.hoy && c.hoy <= periodo.hasta;
  const gastadoHoy = dentro.filter((x) => x.dia === c.hoy).reduce((a, x) => a + x.valor, 0);
  const cupo = card.activo && enCurso ? cupoDelDia(card.limite, card.gastado, gastadoHoy, dias + 1) : null;

  // Historial: 6 períodos que terminan en el elegido.
  const historial: PeriodoDelHistorial[] = [];
  if (movible) {
    for (let k = desplazamiento - PERIODOS_DEL_HISTORIAL + 1; k <= desplazamiento; k++) {
      const e = estadoEn(b, txs, lookup, c, diaDelPeriodo(tipo, c.hoy, k));
      historial.push({ desplazamiento: k, desde: e.periodo.desde, hasta: e.periodo.hasta, gastado: e.gastado, limite: e.limite });
    }
  }

  const nombres = (ids: readonly string[], m: Map<string, { name: string | null }>) =>
    [...new Set(ids)].map((i) => m.get(i)?.name ?? null).filter((x): x is string => !!x);
  const subs = [...new Set(b.subcategory_ids ?? [])];
  const categorias = [...new Set(subs.map((s) => lookup.subcategories.get(s)?.category_ref).filter((x): x is string => !!x))]
    .map((k) => lookup.categories.get(k)?.name ?? null)
    .filter((x): x is string => !!x)
    .sort();

  return {
    id: b.sync_id,
    nombre: card.nombre,
    divisa: card.divisa,
    hoy: c.hoy,
    desplazamiento,
    movible,
    tipo_periodo: TIPOS[tipo] ?? "mensual",
    periodo: { desde: periodo.desde, hasta: periodo.hasta },
    limite: card.limite,
    gastado: card.gastado,
    porcentaje: card.porcentaje,
    restante: card.restante,
    estado: card.estado,
    activo: card.activo,
    aproximado: card.aproximado,
    dias_restantes: dias,
    cupo,
    acumulado,
    desglose,
    registros: dentro.slice(0, TOPE_DE_REGISTROS).map((x) => {
      const sub = x.tx.subcategory_ref ? lookup.subcategories.get(x.tx.subcategory_ref) : undefined;
      const acc = x.tx.account_ref ? lookup.accounts.get(x.tx.account_ref) : undefined;
      return {
        id: x.tx.sync_id,
        dia: x.dia,
        nota: x.tx.note?.trim() || null,
        subcategoria_id: x.tx.subcategory_ref ?? null,
        subcategoria: sub?.name ?? null,
        cuenta: acc?.name ?? null,
        importe: round2(x.valor),
        original: num(x.tx.amount) ?? 0,
        divisa_original: (x.tx.currency_code ?? "USD").toUpperCase(),
      };
    }),
    registros_de_mas: Math.max(0, dentro.length - TOPE_DE_REGISTROS),
    historial,
    cuenta: {
      cuentas: nombres(b.account_ids ?? [], lookup.accounts),
      categorias,
      subcategorias: nombres(subs, lookup.subcategories),
      etiquetas: nombres(b.tag_refs ?? [], lookup.tags),
      naturalezas: card.filtros.naturalezas,
      incluye_compartidos: card.filtros.incluye_compartidos,
      fechas: tipo === "unique" ? { desde: periodo.desde, hasta: periodo.hasta } : null,
    },
    favorito: extras.favorito,
    regla: extras.regla,
  };
}

const ID = /^[\w-]{1,80}$/;

export function leerDesplazamiento(v: string | null): number {
  if (v === null || v === "") return 0;
  if (!/^-?\d{1,3}$/.test(v)) throw new InvalidInputError("desplazamiento no es válido");
  const n = Number(v);
  if (n < DESPLAZAMIENTO_MIN || n > DESPLAZAMIENTO_MAX) throw new InvalidInputError("desplazamiento fuera de rango");
  return n;
}

/** `GET /api/presupuestos/detalle?id=<id>&desplazamiento=<n>`. */
export async function detalleDePresupuesto(ctx: ToolContext, q: URLSearchParams): Promise<{ presupuesto: DetalleDePresupuesto | null; incompleto: boolean; avisos: string[] }> {
  const id = q.get("id") ?? "";
  if (!ID.test(id)) throw new InvalidInputError("id no es válido");
  const n = leerDesplazamiento(q.get("desplazamiento"));
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zone = await zoneOf(ctx, {}, prefsP);
  const tz = zone.tz;
  const hoy = dayInZone(ctx.now, tz);
  const hoyUtc = todayUtcKey(ctx);
  const filtro: [string, string] = ["sync_id", `eq.${id}`];
  const [budgets, lookup, tasas, prefs, extras] = await Promise.all([
    ctx.reader.all<BudgetRow>("budgets", [["select", COLUMNS.budgets], NOT_DELETED, filtro]),
    loadLookup(ctx),
    loadRates(ctx, hoyUtc),
    prefsP,
    leerExtras(ctx, filtro),
  ]);
  const b = budgets.rows[0];
  if (!b) return { presupuesto: null, incompleto: false, avisos: [] };
  const fw = firstWeekday(prefs, {});
  // Los días que cubren el período elegido y su historial: un día de cada uno, con `budgetPeriod` del núcleo.
  const tipo = b.period_type ?? "monthly";
  const k = tipo === "unique" ? 0 : n;
  let desde: Day | null = null;
  let hasta: Day | null = null;
  for (let i = tipo === "unique" ? k : k - PERIODOS_DEL_HISTORIAL + 1; i <= k; i++) {
    const p = budgetPeriod(b, diaDelPeriodo(tipo, hoy, i), tz, fw);
    if (!desde || p.desde < desde) desde = p.desde;
    if (!hasta || p.hasta > hasta) hasta = p.hasta;
  }
  const txs = await loadTxInRange(ctx, desde!, hasta!, tz);
  const grupos = await loadGroupAdjustment(ctx, txs.rows, lookup, tasas);
  const c: Contexto = { hoy, hoyUtc, tz, fw, tasas, grupos };
  const presupuesto = calcularDetalle(b, txs.rows, lookup, extrasDe(b.sync_id, b.period_type, extras), c, n);
  return { presupuesto, incompleto: txs.truncated || budgets.truncated, avisos: zoneNotice(zone) };
}
