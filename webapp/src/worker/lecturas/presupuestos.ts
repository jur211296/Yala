/**
 * Presupuestos: la lista y el detalle de uno (lote 9 de la auditoría del 16-dic-2026).
 *
 * Las cifras son las de `estado_presupuestos` del núcleo (`shared-core/src/logic/budgets.ts`). La web no decide qué
 * registro cuenta: cada uno del período pasa por `budgetStatuses` con ese presupuesto solo, y cuenta si el núcleo lo
 * cuenta. Así el desglose suma lo mismo que la tarjeta aunque el núcleo cambie su filtro (cuentas, subcategorías,
 * etiquetas, necesidades, gastos compartidos, divisas, «tu parte» de un gasto de grupo).
 *
 * - Lista: la del núcleo, más `hoy` (en la zona guardada: «Cerrado» no mira el reloj del navegador), la estrella y el orden
 *   de favoritos, la regla del límite y el ícono de lo que cuenta (`BudgetsViewModel.calculateDisplayProperties`). Ordenada por nombre, como `BudgetsViewModel` dentro de cada
 *   sección (Excedidos, Activos, Inactivos, que arma la pantalla).
 * - Detalle (`/api/presupuestos/detalle?id=&desplazamiento=`): un período —el de hoy, o `desplazamiento` períodos antes
 *   o después, con `budgetPeriod` del núcleo aplicado a un día de ese período—, lo gastado, el cupo del día
 *   (`DailyAllowanceLogic.guide`), la línea acumulada, el desglose por subcategoría con sus registros, qué cuenta y el
 *   historial de 6 períodos que termina en el elegido (`BudgetsViewModel.historyPeriodCount`).
 *
 * El límite por regla (`limit_rule`, «Según lo que ganas» / «Según lo que gastas») lo calcula `limitePorRegla.ts` para cada
 * mes, también los del historial: `limite`, `restante`, `porcentaje` y `estado` salen de ahí y `limite_escrito` guarda el
 * monto que la persona escribió.
 *
 * «Mi mes» (`mensual=cobro`): los mensuales, del día en que te pagan al anterior del siguiente cobro. Lo pide la pantalla de
 * Presupuestos; sin el parámetro van por mes de calendario, como la tarjeta del Panel, los avisos y Yala IA en la app. Si no
 * hay día elegido, también. El límite por regla usa el mes en que empieza el ciclo, que es el mes en que te pagan.
 *
 * Favoritos, regla y alertas se leen aparte: si el rol no ve esas columnas, la pantalla sale sin ellas.
 *
 * YAL-870: la lista también sirve un tipo en cualquier período (`?periodo=mensual&desplazamiento=-1`), con el conteo de cada tipo, y
 * los mensuales de este mes llevan cómo cierran (`presupuestosCierre.ts`). Sin `periodo`, todos los tipos en su período de hoy: así la
 * piden el Panel, la búsqueda y la IA.
 */
import { COLUMNS, NOT_DELETED } from "../../../../shared-core/src/data";
import { budgetPeriod, budgetStatuses, daysLeftIn, limitFigures, type BudgetStatus } from "../../../../shared-core/src/logic/budgets";
import { addDays, addMonths, dayInZone, InvalidInputError, monthStart, txDay, yearStart, type Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, type RateBook } from "../../../../shared-core/src/logic/fx";
import { NO_GROUP_ADJUSTMENT, type GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import type { LimiteCalculado, NotaDelLimite } from "../../../../shared-core/src/logic/limitePresupuesto";
import { PAY_CYCLE_KEYS, payCycle, payDay } from "../../../../shared-core/src/logic/payCycle";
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
  truncationNotice,
  zoneNotice,
  zoneOf,
  type ToolContext,
} from "../../../../shared-core/src/toolCore";
import { haySuficiente, type Prediccion, type SinHistoria } from "./flujoPrediccion";
import { leerLimites, reglaDe, type ReglaDelLimite } from "./limitePorRegla";
import { leerCierres } from "./presupuestosCierre";

import { inicioDeLaHistoria, propuestaDeLimite, type PropuestaDeLimite } from "./sugerenciaDeLimite";

export { reglaDe, type ReglaDelLimite };

// ─── Favoritos, regla y alertas ───────────────────────────────────────────────────────────────────────────────

export interface Extras {
  favorito: boolean;
  orden_favorito: number;
  regla: ReglaDelLimite | null;
  /** Los porcentajes en los que avisa, en orden; vacío: sin alertas. */
  alertas: number[];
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

export interface FilaAlertas {
  sync_id: string;
  alert_enabled: boolean | null;
  alert_thresholds: string[] | null;
}

export interface ExtrasLeidos {
  fav: Map<string, FilaFavorito>;
  regla: Map<string, FilaRegla>;
  alertas: Map<string, FilaAlertas>;
}

/** Favoritos, regla y alertas de los presupuestos, por id. Cada lectura puede fallar sola (una columna o un permiso que falta). */
export async function leerExtras(ctx: ToolContext, filtro?: [string, string]): Promise<ExtrasLeidos> {
  const donde: [string, string][] = filtro ? [NOT_DELETED, filtro] : [NOT_DELETED];
  const leer = <T extends { sync_id: string }>(columnas: string): Promise<Map<string, T>> =>
    ctx.reader.all<T>("budgets", [["select", `sync_id,${columnas}`], ...donde, ["order", "sync_id.asc"]]).then(
      (r) => new Map(r.rows.map((f) => [f.sync_id.toLowerCase(), f])),
      () => new Map(),
    );
  const [fav, regla, alertas] = await Promise.all([
    leer<FilaFavorito>("is_favorite,favorite_order"),
    leer<FilaRegla>("limit_rule,limit_rule_percent"),
    leer<FilaAlertas>("alert_enabled,alert_thresholds"),
  ]);
  return { fav, regla, alertas };
}

/** Los porcentajes que guarda un presupuesto, como los lee el editor de la app: enteros de 1 a 100. Apagadas, ninguno. */
export function alertasDeLaFila(f: FilaAlertas | undefined): number[] {
  if (f?.alert_enabled !== true) return [];
  const v = (f.alert_thresholds ?? []).map((x) => Number(String(x).trim())).filter((x) => Number.isInteger(x) && x >= 1 && x <= 100);
  return [...new Set(v)].sort((a, b) => a - b);
}

export function extrasDe(id: string, periodType: string | null, e: ExtrasLeidos): Extras {
  const k = id.toLowerCase();
  const f = e.fav.get(k);
  const r = e.regla.get(k);
  return {
    favorito: f?.is_favorite === true,
    orden_favorito: f?.is_favorite === true ? (f.favorite_order ?? 0) : 0,
    regla: reglaDe(r?.limit_rule, r?.limit_rule_percent, periodType),
    alertas: alertasDeLaFila(e.alertas.get(k)),
  };
}

/** `NotificationPreferences.budgetAlertsEnabled`: sin ella encendida, el iPhone no manda ninguna alerta de presupuesto. */
export const PREF_ALERTAS = "budgetAlertsEnabled";

/** ¿Está encendido el interruptor general? Sin dato, o si no se pudo leer, apagado, como nace en la app. */
export async function alertasEncendidas(ctx: ToolContext): Promise<boolean> {
  return ctx.reader.one<{ value: string | null }>("user_preferences", [["select", "value"], ["key", `eq.${PREF_ALERTAS}`]], 1).then(
    (r) => r[0]?.value === "true",
    () => false,
  );
}

// ─── La lista ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que la pantalla dice de un límite que sigue una regla. */
export interface LimiteDeLaRegla {
  /** `false`: la regla aún no tiene datos y se usa el monto escrito. */
  siguio: boolean;
  notas: NotaDelLimite[];
  /** Los ingresos del mes que usó «según lo que ganas». */
  ingresos: number | null;
  aproximado: boolean;
}

const deLaRegla = (l: LimiteCalculado): LimiteDeLaRegla => ({ siguio: l.siguio, notas: l.notas, ingresos: l.ingresos, aproximado: marksApproximate(l.aproximado, l.limite) });

/** El ícono y el color de lo que cuenta un presupuesto. */
export interface Simbolo {
  icono: string;
  /** `null`: el índigo de la app. */
  color: string | null;
}

/**
 * `BudgetsViewModel.calculateDisplayProperties`: con una subcategoría, su ícono y el color de su categoría; con varias de la
 * misma categoría, los de la categoría; sin filtro o con varias categorías, la torta índigo.
 */
export function simboloDelPresupuesto(subcategorias: readonly string[] | null | undefined, lookup: Lookup): Simbolo {
  const subs = [...new Set(subcategorias ?? [])].map((id) => lookup.subcategories.get(id)).filter((x): x is NonNullable<typeof x> => !!x);
  const cats = new Set(subs.map((x) => x.category_ref ?? null));
  if (subs.length === 0 || cats.size > 1) return { icono: "chart.pie.fill", color: null };
  type Look = { icon_name?: unknown; color_hex?: unknown };
  const cat = lookup.categories.get(subs[0]!.category_ref ?? "") as Look | undefined;
  return { icono: sfSymbol(((subs.length === 1 ? subs[0] : cat) as Look | undefined)?.icon_name) ?? "tag.fill", color: hexColor(cat?.color_hex) };
}

export type PresupuestoDeLaLista = BudgetStatus & Extras & { limite_escrito: number; limite_regla: LimiteDeLaRegla | null; simbolo: Simbolo; /** Cómo cierra el mes; `null` si no se predice. */ cierre: Prediccion | null };

export type TipoDePeriodo = "semanal" | "mensual" | "anual" | "unico";

export interface ListaDePresupuestos {
  presupuestos: PresupuestoDeLaLista[];
  avisos: string[];
  zona_horaria: string;
  /** Hoy en la zona guardada de la persona. */
  hoy: Day;
  /** El día de cobro con el que se contaron los mensuales; `null`: por mes de calendario. */
  dia_de_cobro: number | null;
  /** Cuántos hay de cada tipo, activos e inactivos. */
  tipos: Record<TipoDePeriodo, number>;
  /** El tipo que se pidió; `null`: todos. */
  tipo: TipoDePeriodo | null;
  /** El período que se pidió; 0 sin `periodo`. */
  desplazamiento: number;
  /** Sus fechas, aunque no haya ninguno de ese tipo; `null` sin `periodo` o en los únicos, que tienen cada uno las suyas. */
  fechas: { desde: Day; hasta: Day } | null;
}

/** El día de cobro si la consulta pide «Mi mes» y la persona lo eligió. */
export function cobroDe(q: URLSearchParams | undefined, prefs: Map<string, string>): number | null {
  return q?.get("mensual") === "cobro" ? payDay(prefs.get(PAY_CYCLE_KEYS.day)) : null;
}

/** El orden de la app dentro de cada sección: por nombre (`budgets.sorted { $0.budget.name < $1.budget.name }`). */
export function ordenDeLaApp<T extends { nombre: string }>(lista: readonly T[]): T[] {
  return [...lista].sort((a, b) => (a.nombre < b.nombre ? -1 : a.nombre > b.nombre ? 1 : 0));
}

export const PERIODOS_DE_LA_FILA: Record<TipoDePeriodo, string> = { semanal: "weekly", mensual: "monthly", anual: "yearly", unico: "unique" };
const tipoDe = (b: BudgetRow): TipoDePeriodo => TIPOS[b.period_type ?? "monthly"] ?? "mensual";

export function tipoPedido(q: URLSearchParams | undefined): TipoDePeriodo | null {
  const v = q?.get("periodo") ?? null;
  if (v === null) return null;
  if (!Object.hasOwn(PERIODOS_DE_LA_FILA, v)) throw new InvalidInputError("periodo no es válido");
  return v as TipoDePeriodo;
}

/**
 * `GET /api/presupuestos`; `?mensual=cobro` para los mensuales por «Mi mes»; `?periodo=<tipo>[&desplazamiento=<n>]` para los de un
 * tipo en su período de hoy, o `n` antes o después.
 */
export async function listaDePresupuestos(ctx: ToolContext, q?: URLSearchParams): Promise<ListaDePresupuestos> {
  const tipo = tipoPedido(q);
  const n = tipo ? leerDesplazamiento(q!.get("desplazamiento"), PERIODOS_DE_LA_FILA[tipo]) : 0;
  const cobro = q?.get("mensual") === "cobro" ? cobroDe(q, await loadPrefs(ctx, [PAY_CYCLE_KEYS.day])) : null;
  const filasP = ctx.reader.all<BudgetRow>("budgets", [["select", COLUMNS.budgets], NOT_DELETED, ["order", "sync_id.asc"]]);
  const lookupP = loadLookup({ ...ctx, apariencia: true });
  const [r, extras, filas, lookup] = await Promise.all([tipo ? delTipo(ctx, tipo, n, cobro, filasP, lookupP) : todosHoy(ctx, cobro), leerExtras(ctx), filasP, lookupP]);
  const hoy = dayInZone(ctx.now, r.zona_horaria);
  const porId = new Map(filas.rows.map((b) => [b.sync_id, b]));
  const conExtras = r.presupuestos.map((p) => ({ p, b: porId.get(p.id), e: extrasDe(p.id, PERIODOS_DE_LA_FILA[p.periodo.tipo as TipoDePeriodo] ?? null, extras) }));
  // La regla lee sus propios movimientos, y solo si alguno la sigue. Su mes es el del período; sin moverse, el de hoy.
  const conRegla = conExtras.filter((x) => x.b && x.e.regla);
  const dia = tipo ? diaDelPeriodo(PERIODOS_DE_LA_FILA[tipo], hoy, n, cobro) : hoy;
  const mesDe = (p: BudgetStatus) => (cobro ? p.periodo.desde : dia);
  const limiteDe =
    conRegla.length > 0
      ? await leerLimites(ctx, { hoy, tz: r.zona_horaria, desde: conRegla.map((x) => mesDe(x.p)).reduce((a, b) => (b < a ? b : a)), hasta: dia, lookup, divisas: conRegla.map((x) => x.b!.currency_code) })
      : null;
  const cierres = tipo === "mensual" && n === 0 && !cobro && r.presupuestos.some((p) => p.activo && p.dias_restantes > 0) ? await cierresDeHoy(ctx, hoy, r.zona_horaria, lookup) : null;
  const presupuestos = conExtras.map(({ p, b, e }): PresupuestoDeLaLista => {
    const l = b && e.regla && limiteDe ? limiteDe(b, e.regla, mesDe(p)) : null;
    const cierre = b && cierres && p.activo ? cierres(b, p.gastado) : null;
    return {
      ...p,
      ...e,
      ...(l ? limitFigures(l.limite, p.gastado, p.activo) : {}),
      limite_escrito: p.limite,
      limite_regla: l ? deLaRegla(l) : null,
      simbolo: simboloDelPresupuesto(b?.subcategory_ids, lookup),
      cierre: cierre && haySuficiente(cierre) ? cierre : null,
    };
  });
  const tipos: Record<TipoDePeriodo, number> = { semanal: 0, mensual: 0, anual: 0, unico: 0 };
  for (const b of filas.rows) tipos[tipoDe(b)] += 1;
  return { presupuestos: ordenDeLaApp(presupuestos), hoy, dia_de_cobro: cobro, tipos, tipo, desplazamiento: n, fechas: tipo && tipo !== "unico" ? r.fechas! : null, avisos: r.avisos, zona_horaria: r.zona_horaria };
}

type Estados = { presupuestos: BudgetStatus[]; avisos: string[]; zona_horaria: string; fechas?: { desde: Day; hasta: Day } };

/** Todos los tipos, en su período de hoy: `estado_presupuestos` del núcleo. */
function todosHoy(ctx: ToolContext, cobro: number | null): Promise<Estados> {
  const core = TOOL_CORES.find((c) => c.name === "estado_presupuestos");
  if (!core) throw new Error("shared-core: falta estado_presupuestos");
  return core.run({ ...ctx, diaDeCobro: cobro }, { solo_activos: false }) as Promise<Estados>;
}

/** Los de un tipo en el período `n`, con el mismo cálculo del núcleo situado en un día de ese período. */
async function delTipo(ctx: ToolContext, tipo: TipoDePeriodo, n: number, cobro: number | null, filasP: Promise<{ rows: BudgetRow[]; truncated: boolean }>, lookupP: Promise<Lookup>): Promise<Estados> {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const zone = await zoneOf(ctx, {}, prefsP);
  const tz = zone.tz;
  const hoy = dayInZone(ctx.now, tz);
  const todayUtc = todayUtcKey(ctx);
  const [filas, lookup, prefs, rates] = await Promise.all([filasP, lookupP, prefsP, loadRates(ctx, todayUtc)]);
  const fw = firstWeekday(prefs, {});
  const suyos = filas.rows.filter((b) => tipoDe(b) === tipo);
  const dia = diaDelPeriodo(PERIODOS_DE_LA_FILA[tipo], hoy, n, cobro);
  const del = budgetPeriod({ sync_id: "", name: null, period_type: PERIODOS_DE_LA_FILA[tipo] } as BudgetRow, dia, tz, fw, cobro);
  const periodos = suyos.map((b) => budgetPeriod(b, dia, tz, fw, cobro));
  const extremo = (dias: Day[], gana: (a: Day, b: Day) => boolean) => dias.reduce((a, b) => (gana(b, a) ? b : a));
  const txs =
    periodos.length > 0
      ? await loadTxInRange(ctx, extremo(periodos.map((p) => p.desde), (a, b) => a < b), extremo(periodos.map((p) => p.hasta), (a, b) => a > b), tz)
      : { rows: [] as TxRow[], truncated: false };
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  const r = budgetStatuses(suyos, txs.rows, lookup, { today: dia, todayUtc, tz, rates, groups, firstWeekday: fw, soloActivos: false, payday: cobro });
  return {
    presupuestos: r.presupuestos.map((p) => ({ ...p, dias_restantes: diasRestantes(p.periodo, hoy) })),
    avisos: [...r.avisos, ...truncationNotice(txs.truncated || filas.truncated), ...zoneNotice(zone)],
    zona_horaria: tz,
    fechas: { desde: del.desde, hasta: del.hasta },
  };
}

async function cierresDeHoy(ctx: ToolContext, hoy: Day, tz: string, lookup: Lookup) {
  const todayUtc = todayUtcKey(ctx);
  return leerCierres(ctx, { hoy, tz, todayUtc, rates: await loadRates(ctx, todayUtc), lookup });
}

// ─── El detalle ───────────────────────────────────────────────────────────────────────────────────────────────

/** Cuántos períodos enseña el historial (`BudgetsViewModel.historyPeriodCount`). */
export const PERIODOS_DEL_HISTORIAL = 6;
/** Hasta dónde llega el selector, en períodos de cada tipo: diez años atrás (veinte en los anuales) y uno adelante (cinco). */
export const DESPLAZAMIENTOS: Record<string, readonly [number, number]> = { weekly: [-520, 52], monthly: [-120, 12], yearly: [-20, 5], unique: [0, 0] };
/** Registros que enseña el detalle. */
export const TOPE_DE_REGISTROS = 200;

/**
 * Un día del período `n` períodos antes (negativo) o después de hoy. `budgetPeriod` del núcleo, aplicado a ese día, da
 * el período: así el período anterior es exactamente el del núcleo en esa fecha. Un «único» no se mueve.
 */
export function diaDelPeriodo(periodType: string | null, hoy: Day, n: number, cobro?: number | null): Day {
  if (n === 0) return hoy;
  switch (periodType ?? "monthly") {
    case "weekly":
      return addDays(hoy, 7 * n);
    case "yearly":
      return addMonths(yearStart(hoy), 12 * n);
    case "unique":
      return hoy;
    default:
      // Con «Mi mes», ciclos y no meses: el inicio del que toca.
      if (cobro) return payCycle(hoy, cobro, n).desde;
      return addMonths(monthStart(hoy), n);
  }
}

/** Los días que quedan contando hoy, los de `dias_restantes` del núcleo: 1 el último día y 0 en un período cerrado. */
export const diasRestantes = daysLeftIn;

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
 * (la tarjeta), aunque cada parte se redondee por su lado. Una parte puede ser negativa (devolvieron más de lo gastado).
 */
export function repartirCentimos(partes: readonly number[], total: number): number[] {
  const cent = partes.map((v) => v * 100);
  const base = cent.map((c) => Math.floor(c + 1e-7));
  let falta = Math.round(total * 100) - base.reduce((a, b) => a + b, 0);
  const orden = cent.map((c, i) => ({ i, resto: c - base[i]! })).sort((a, b) => b.resto - a.resto || a.i - b.i);
  // Quitar un céntimo no vuelve negativa una parte que no lo es; sin ninguna a la que quitarle, se acaba.
  const cede = (i: number) => base[i]! > 0 || cent[i]! < 0;
  for (let k = 0; falta !== 0 && orden.length > 0; k = (k + 1) % orden.length) {
    if (falta < 0 && !orden.some((o) => cede(o.i))) break;
    const i = orden[k]!.i;
    if (falta > 0) {
      base[i]! += 1;
      falta -= 1;
    } else if (cede(i)) {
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
  /** Lo que cuenta en el presupuesto, en su divisa: «tu parte» de un gasto de grupo y la tasa de hoy si hace falta. Una devolución, en negativo. */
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
  /** Su categoría, para agruparlas: id (`null`: sin categoría), ícono y color. */
  categoria_id: string | null;
  categoria_icono: string | null;
  categoria_color: string | null;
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
  /** El de ese período: con una regla, cada mes tiene el suyo. */
  limite: number;
  estado: BudgetStatus["estado"];
}

export interface DetalleDePresupuesto {
  id: string;
  nombre: string;
  divisa: string;
  hoy: Day;
  desplazamiento: number;
  /** Los mensuales van por «Mi mes»: se nombran por sus fechas. */
  por_cobro: boolean;
  /** Si el selector se puede mover: un «único» no tiene períodos. */
  movible: boolean;
  tipo_periodo: "semanal" | "mensual" | "anual" | "unico";
  periodo: { desde: Day; hasta: Day };
  limite: number;
  /** El monto que la persona escribió; con una regla, el respaldo mientras no hay datos. */
  limite_escrito: number;
  limite_regla: LimiteDeLaRegla | null;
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
  alertas: number[];
  /** Cómo cierra el mes, o desde qué día se sabrá; `null` si no se predice. */
  cierre: Prediccion | SinHistoria | null;
  /** Cuánto por día para llegar al límite, si va a pasarse: el mismo cupo del día. */
  para_llegar: number | null;
  /** Un límite más cercano a lo que gastas, si toca. Solo en el período de hoy de un mensual activo de monto fijo. */
  propuesta: PropuestaDeLimite | null;
}

export interface Contexto {
  hoy: Day;
  hoyUtc: string;
  tz: string;
  fw: 1 | 2;
  /** Los mensuales por «Mi mes», desde ese día. */
  cobro?: number | null;
  tasas: RateBook;
  grupos?: GroupAdjustment;
  /** El límite de la regla en el mes que empieza ese día; sin regla, no está. */
  limiteDe?: (mes: Day) => LimiteCalculado;
  /** Quien predice el cierre del mes en curso; sin él, no se predice. */
  cierreDe?: ((b: BudgetRow, gastado: number) => Prediccion | SinHistoria) | null;
}

const TIPOS: Record<string, DetalleDePresupuesto["tipo_periodo"]> = { weekly: "semanal", yearly: "anual", unique: "unico" };

/** Lo que el registro suma en el presupuesto (una devolución, en negativo), con las piezas de `budgetStatuses`: «tu parte» y la tasa de hoy. */
function valorEnElPresupuesto(tx: TxRow, divisa: string, c: Contexto): number | null {
  const nativo = (c.grupos ?? NO_GROUP_ADJUSTMENT).amount(tx) ?? 0;
  const de = (tx.currency_code ?? "USD").toUpperCase();
  if (de === divisa) return 0 - nativo;
  const out = convertOn(nativo, de, divisa, c.hoyUtc, c.tasas);
  return out ? 0 - out.value : null;
}

/** El estado del núcleo de un presupuesto en el período que contiene `dia`, con el monto escrito como límite. */
function nucleoEn(b: BudgetRow, txs: TxRow[], lookup: Lookup, c: Contexto, dia: Day): BudgetStatus {
  const r = budgetStatuses([b], txs, lookup, { today: dia, todayUtc: c.hoyUtc, tz: c.tz, rates: c.tasas, firstWeekday: c.fw, soloActivos: false, groups: c.grupos, payday: c.cobro });
  return r.presupuestos[0]!;
}

/** El mismo estado, con el límite de la regla de ese mes si el presupuesto sigue una. */
function estadoEn(b: BudgetRow, txs: TxRow[], lookup: Lookup, c: Contexto, dia: Day): BudgetStatus {
  const e = nucleoEn(b, txs, lookup, c, dia);
  return c.limiteDe ? { ...e, ...limitFigures(c.limiteDe(e.periodo.desde).limite, e.gastado, e.activo) } : e;
}

/** Lo que dice el detalle de un presupuesto en el período `n`, con los movimientos ya leídos. Pura: se prueba sin nube. */
export function calcularDetalle(b: BudgetRow, txs: TxRow[], lookup: Lookup, extras: Extras, c: Contexto, n: number): DetalleDePresupuesto {
  const tipo = b.period_type ?? "monthly";
  const movible = tipo !== "unique";
  const desplazamiento = movible ? n : 0;
  const dia = diaDelPeriodo(tipo, c.hoy, desplazamiento, c.cobro);
  const periodo = budgetPeriod(b, dia, c.tz, c.fw, c.cobro);
  const card = estadoEn(b, txs, lookup, c, dia);

  // Qué registros cuentan: los decide el núcleo, uno a uno.
  const dentro: { tx: TxRow; dia: Day; valor: number }[] = [];
  for (const tx of txs) {
    const d = txDay(tx, c.tz);
    if (!d || d < periodo.desde || d > periodo.hasta) continue;
    if (nucleoEn(b, [tx], lookup, c, dia).movimientos !== 1) continue;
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
        categoria_id: cat?.sync_id ?? null,
        categoria_icono: sfSymbol(lookCat.icon_name),
        categoria_color: hexColor(lookCat.color_hex),
        icono: sfSymbol(look.icon_name) ?? sfSymbol(lookCat.icon_name),
        color: hexColor(look.color_hex) ?? hexColor(lookCat.color_hex),
        importe: repartidos[i]!,
        movimientos: grupos.get(k)!.n,
      };
    })
    .sort((a, z) => z.importe - a.importe || (a.nombre ?? "￿").localeCompare(z.nombre ?? "￿"));

  // La línea acumulada, día a día. En curso llega hasta hoy, aunque haya un gasto con fecha futura (`BudgetsViewModel`); en
  // un período que aún no empieza, hasta su último registro.
  const ultimo = dentro.length > 0 ? dentro[0]!.dia : periodo.desde;
  const corte = periodo.hasta < c.hoy ? periodo.hasta : periodo.desde > c.hoy ? ultimo : c.hoy;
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
  const cupo = card.activo && enCurso ? cupoDelDia(card.limite, card.gastado, gastadoHoy, dias) : null;

  const cierre = c.cierreDe && tipo === "monthly" && !c.cobro && card.activo && enCurso ? c.cierreDe(b, card.gastado) : null;
  const sePasa = !!cierre && haySuficiente(cierre) && !cierre.poca_certeza && card.limite > 0 && cierre.cierre - card.limite >= 0.005;

  // Historial: 6 períodos que terminan en el elegido.
  const historial: PeriodoDelHistorial[] = [];
  if (movible) {
    for (let k = desplazamiento - PERIODOS_DEL_HISTORIAL + 1; k <= desplazamiento; k++) {
      const e = estadoEn(b, txs, lookup, c, diaDelPeriodo(tipo, c.hoy, k, c.cobro));
      historial.push({ desplazamiento: k, desde: e.periodo.desde, hasta: e.periodo.hasta, gastado: e.gastado, limite: e.limite, estado: e.estado });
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
    por_cobro: !!c.cobro && (TIPOS[tipo] ?? "mensual") === "mensual",
    movible,
    tipo_periodo: TIPOS[tipo] ?? "mensual",
    periodo: { desde: periodo.desde, hasta: periodo.hasta },
    limite: card.limite,
    limite_escrito: round2(num(b.limit_amount) ?? 0),
    limite_regla: c.limiteDe ? deLaRegla(c.limiteDe(periodo.desde)) : null,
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
    alertas: extras.alertas,
    cierre,
    para_llegar: sePasa ? (cupo?.por_dia ?? null) : null,
    // Con una regla no se propone nada: el límite ya sale de lo que ganas o gastas, y cambiar el monto escrito no lo mueve.
    propuesta: desplazamiento === 0 && tipo === "monthly" && card.activo && !extras.regla ? propuestaDeLimite(b, card.limite, txs, c.hoy, lookup, { todayUtc: c.hoyUtc, tz: c.tz, rates: c.tasas, groups: c.grupos }) : null,
  };
}

const ID = /^[\w-]{1,80}$/;

/** `periodType`: el del presupuesto; sin él, el rango más ancho. Un «único» no se mueve: siempre 0. */
export function leerDesplazamiento(v: string | null, periodType?: string | null): number {
  if (v === null || v === "") return 0;
  if (!/^-?\d{1,3}$/.test(v)) throw new InvalidInputError("desplazamiento no es válido");
  const n = Number(v);
  if (periodType === "unique") return 0;
  const [min, max] = DESPLAZAMIENTOS[periodType === undefined ? "weekly" : (periodType ?? "monthly")] ?? DESPLAZAMIENTOS.monthly!;
  if (n < min || n > max) throw new InvalidInputError("desplazamiento fuera de rango");
  return n;
}

/** `GET /api/presupuestos/detalle?id=<id>&desplazamiento=<n>[&mensual=cobro]`. */
export async function detalleDePresupuesto(ctx: ToolContext, q: URLSearchParams): Promise<{ presupuesto: DetalleDePresupuesto | null; incompleto: boolean; avisos: string[] }> {
  const id = q.get("id") ?? "";
  if (!ID.test(id)) throw new InvalidInputError("id no es válido");
  leerDesplazamiento(q.get("desplazamiento"));
  const prefsP = loadPrefs(ctx, [PAY_CYCLE_KEYS.day]);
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
  const n = leerDesplazamiento(q.get("desplazamiento"), b.period_type ?? "monthly");
  const fw = firstWeekday(prefs, {});
  const cobro = cobroDe(q, prefs);
  // Los días que cubren el período elegido y su historial: un día de cada uno, con `budgetPeriod` del núcleo.
  const tipo = b.period_type ?? "monthly";
  const k = tipo === "unique" ? 0 : n;
  let desde: Day | null = null;
  let hasta: Day | null = null;
  for (let i = tipo === "unique" ? k : k - PERIODOS_DEL_HISTORIAL + 1; i <= k; i++) {
    const p = budgetPeriod(b, diaDelPeriodo(tipo, hoy, i, cobro), tz, fw, cobro);
    if (!desde || p.desde < desde) desde = p.desde;
    if (!hasta || p.hasta > hasta) hasta = p.hasta;
  }
  // La propuesta de límite mira 6 meses completos: uno más que el historial.
  if (n === 0 && tipo === "monthly") desde = inicioDeLaHistoria(hoy);
  const txs = await loadTxInRange(ctx, desde!, hasta!, tz);
  const grupos = await loadGroupAdjustment(ctx, txs.rows, lookup, tasas);
  const suyos = extrasDe(b.sync_id, b.period_type, extras);
  const limites = suyos.regla ? await leerLimites(ctx, { hoy, tz, desde: desde!, hasta: hasta!, lookup, divisas: [b.currency_code] }) : null;
  const cierreDe = n === 0 && tipo === "monthly" && !cobro && b.is_active !== false ? await leerCierres(ctx, { hoy, tz, todayUtc: hoyUtc, rates: tasas, lookup }) : null;
  const c: Contexto = { hoy, hoyUtc, tz, fw, cobro, tasas, grupos, cierreDe, ...(limites ? { limiteDe: (mes: Day) => limites(b, suyos.regla!, mes) } : {}) };
  const presupuesto = calcularDetalle(b, txs.rows, lookup, suyos, c, n);
  return { presupuesto, incompleto: txs.truncated || budgets.truncated, avisos: zoneNotice(zone) };
}
