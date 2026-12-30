/**
 * Los períodos completos de antes, para la frase «Tu gasto viene subiendo desde hace 3 meses» de Estadísticas › Tendencias
 * (EST-13). Port de `TrendHistoryLogic`: hasta doce, del más antiguo al más reciente, con los filtros de la pantalla. El que va a
 * medias no entra; uno cerrado («Mes pasado») sí. Va en su propia lectura: son muchos más días que los de las gráficas.
 */
import { addDays, addMonths, InvalidInputError, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import { payCycle } from "../../../../shared-core/src/logic/payCycle";
import { onScreen } from "../../../../shared-core/src/logic/stats";
import { round2 } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import { paraEstadisticas } from "./compartido";
import { filasDe, filtroDe } from "./estadisticas";
import { leerPeriodo, limites, type Calendario, type Limites, type Periodo } from "./periodos";
import { calendarioDe } from "./registros";
import { preparar } from "./tendencias";

/** Tope de períodos (`maxPeriods`). */
const PERIODOS_ATRAS = 12;

export type UnidadDeRacha = "semanas" | "meses" | "anios";

export interface PeriodoCompleto {
  desde: Day;
  ingresos: number;
  gastos: number;
}

export interface HistoriaDeTendencias {
  /** `null`: el período no se repite hacia atrás con un nombre exacto, y no hay racha que contar. */
  unidad: UnidadDeRacha | null;
  periodos: PeriodoCompleto[];
}

/** `TrendHistoryLogic.unit`. «Últimos 30 días» no tiene una palabra exacta: «meses» sería falso. */
export function unidadDe({ tipo }: Periodo): UnidadDeRacha | null {
  switch (tipo) {
    case "semana":
    case "7dias":
      return "semanas";
    case "mes":
    case "pasado":
    case "cobro":
    case "cobro_pasado":
      return "meses";
    case "anio":
    case "anio_pasado":
      return "anios";
    case "30dias":
    case "todo":
    case "rango":
      return null;
  }
}

/** `historyAnchor` y `previousIntervals`: los períodos completos anteriores, del más antiguo al más reciente. */
export function periodosDeAntes(p: Periodo, cal: Calendario): Limites[] {
  const unidad = unidadDe(p);
  if (!unidad) return [];
  const lim = limites(p, cal);
  const cerrado = p.tipo === "pasado" || p.tipo === "cobro_pasado" || p.tipo === "anio_pasado";
  const ancla = cerrado ? addDays(lim.hasta, 1) : lim.desde;
  const porCobro = p.tipo === "cobro" || p.tipo === "cobro_pasado";
  const hace = (k: number): Day => (unidad === "semanas" ? addDays(ancla, -7 * k) : addMonths(ancla, unidad === "anios" ? -12 * k : -k));
  return Array.from({ length: PERIODOS_ATRAS }, (_, i) => PERIODOS_ATRAS - i).map((k) => (porCobro ? payCycle(ancla, cal.diaDeCobro, -k) : { desde: hace(k), hasta: addDays(hace(k - 1), -1) }));
}

/**
 * `aggregate`: suma cada movimiento en su período. Sobran los vacíos de antes del primero con datos («sin datos» no es «gastaste
 * 0») y también ese primero, que casi nunca está entero; si los datos llenan la ventana desde el principio, se queda.
 */
export function sumarPeriodos(movs: readonly { dia: Day; ingreso: boolean; valor: number }[], intervalos: readonly Limites[]): PeriodoCompleto[] {
  const suma = intervalos.map((l) => ({ desde: l.desde, ingresos: 0, gastos: 0, hay: false }));
  for (const m of movs) {
    const i = intervalos.findIndex((l) => m.dia >= l.desde && m.dia <= l.hasta);
    const s = suma[i];
    if (!s) continue;
    s.hay = true;
    if (m.ingreso) s.ingresos += m.valor;
    else s.gastos += m.valor;
  }
  const primero = suma.findIndex((s) => s.hay);
  if (primero < 0) return [];
  return suma.slice(primero === 0 ? 0 : primero + 1).map((s) => ({ desde: s.desde, ingresos: round2(s.ingresos), gastos: round2(s.gastos) }));
}

export async function historiaDeTendencias(ctx: ToolContext, q: URLSearchParams): Promise<HistoriaDeTendencias> {
  const periodo = leerPeriodo(q.get("periodo") || "mes");
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const cal = await calendarioDe(ctx);
  const intervalos = periodosDeAntes(periodo, cal);
  const [primero, ultimo] = [intervalos[0], intervalos.at(-1)];
  if (!primero || !ultimo) return { unidad: null, periodos: [] };
  const todos: Limites = { desde: primero.desde, hasta: ultimo.hasta };
  const { lookup, txs, sctx } = await preparar(paraEstadisticas(ctx), todos, cal);
  const filas = filasDe(onScreen(txs.rows, lookup).filter(filtroDe(q, lookup)), lookup, todos, sctx);
  return { unidad: unidadDe(periodo), periodos: sumarPeriodos(filas.flatMap((f) => {
    const dia = txDay(f.tx, cal.tz);
    return dia ? [{ dia, ingreso: f.ingreso, valor: f.valor }] : [];
  }), intervalos) };
}
