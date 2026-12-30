/**
 * Lo que Estadísticas cuenta sin que nadie lo pida, por reglas y para todos los planes: «Tu mes en pocas palabras» de Tendencias
 * (EST-13, `TrendInsightLogic`), «Tu mes de un vistazo» de Distribución (EST-14, `DistributionInsightLogic`) y las observaciones del
 * Resumen (EST-15, `InsightsCalculator.generateRuleBasedInsights` y `generateGroupInsights`).
 *
 * Puro y sin textos: devuelve qué decir, y la página lo escribe con las frases de la app (`i18n/areas/estadisticas-frases.ts`).
 */
import type { EnfoqueDeIA } from "../../../worker/lecturas/permisosIA";
import type { HistoriaDeTendencias, PeriodoCompleto, UnidadDeRacha } from "../../../worker/lecturas/historiaDeTendencias";
import type { MasCaro } from "../../../worker/lecturas/tendencias";
import type { Compartidos, Reparto } from "./tipos";

// ─── Tendencias ────────────────────────────────────────────────────────────────────────────────────────────────

export type Metrica = "saldo" | "ingresos" | "gastos";

/** Por debajo de este cambio (de 0 a 1), «se mantiene estable». */
const ESTABLE = 0.05;
/** Los períodos seguidos que hacen una racha. */
const RACHA = 3;
/** Con menos movimientos en el período, la tarjeta no sale. */
export const MINIMO_DE_MOVIMIENTOS = 5;

export type FraseDeTendencias =
  | { de: "racha"; sube: boolean; periodos: number; unidad: UnidadDeRacha }
  | { de: "comparacion"; tipo: "sin_anterior" | "estable" }
  | { de: "comparacion"; tipo: "sube" | "baja"; porcentaje: number }
  | { de: "flujo"; tipo: "sin_ingresos" }
  | { de: "flujo"; tipo: "cubre" | "no_cubre"; porcentaje: number; enCurso: boolean }
  | { de: "dia"; dia: number; tipo: MasCaro["tipo"]; importe: number; veces: number };

/** `findingForTrend`: la racha que termina en el último período completo. */
export function rachaDe(m: Metrica, periodos: readonly PeriodoCompleto[], unidad: UnidadDeRacha | null): FraseDeTendencias | null {
  if (!unidad) return null;
  let sube: boolean | null = null;
  let n = 0;
  if (m === "saldo") {
    for (const p of [...periodos].reverse()) {
      const neto = p.ingresos - p.gastos;
      if (neto === 0 || (sube !== null && neto > 0 !== sube)) break;
      sube = neto > 0;
      n += 1;
    }
  } else {
    for (let i = periodos.length - 1; i > 0; i--) {
      const antes = periodos[i - 1]![m];
      if (antes <= 0) break;
      const cambio = (periodos[i]![m] - antes) / antes;
      if (Math.abs(cambio) < ESTABLE || (sube !== null && cambio > 0 !== sube)) break;
      sube = cambio > 0;
      n += 1;
    }
  }
  return sube !== null && n >= RACHA ? { de: "racha", sube, periodos: n, unidad } : null;
}

/** `finding`: contra el período anterior. Un anterior en cero con algo ahora no es «estable»: no hay con qué comparar. */
export function comparacionDe(ahora: number, antes: number | null): FraseDeTendencias {
  if (antes === null) return { de: "comparacion", tipo: "sin_anterior" };
  if (antes === 0) return { de: "comparacion", tipo: ahora === 0 ? "estable" : "sin_anterior" };
  const cambio = (ahora - antes) / Math.abs(antes);
  if (Math.abs(cambio) < ESTABLE) return { de: "comparacion", tipo: "estable" };
  return { de: "comparacion", tipo: cambio > 0 ? "sube" : "baja", porcentaje: Math.round(Math.abs(cambio) * 100) };
}

/** `findingForCashFlow`. Sin gastos no hay nada que cubrir. En rojo se trunca: 996 de 1000 no es «el 100 %». */
export function flujoDe({ ingresos, gastos }: { ingresos: number; gastos: number }, enCurso: boolean): FraseDeTendencias | null {
  if (gastos <= 0) return null;
  if (ingresos <= 0) return { de: "flujo", tipo: "sin_ingresos" };
  const parte = (ingresos / gastos) * 100;
  return ingresos >= gastos ? { de: "flujo", tipo: "cubre", porcentaje: Math.round(parte), enCurso } : { de: "flujo", tipo: "no_cubre", porcentaje: Math.min(99, Math.floor(parte)), enCurso };
}

export interface LoDeTendencias {
  metrica: Metrica;
  ahora: number;
  /** `null`: el período anterior no tiene nada que comparar. */
  antes: number | null;
  /** «Todo el tiempo» no se compara con nada. */
  seCompara: boolean;
  historia: HistoriaDeTendencias | null;
  total: { ingresos: number; gastos: number };
  enCurso: boolean;
  soloGastos: boolean;
  /** El día más caro, si su tarjeta ya sale. */
  dia: { dia: number; tipo: MasCaro["tipo"]; importe: number; veces: number } | null;
}

/** `bullets`: una frase por gráfica, en su orden. Con una racha, «se mantiene estable» se calla: juntas parecen contradecirse. */
export function pocasPalabras(e: LoDeTendencias): FraseDeTendencias[] {
  const racha = rachaDe(e.metrica, e.historia?.periodos ?? [], e.historia?.unidad ?? null);
  const comparacion = e.seCompara ? comparacionDe(e.ahora, e.antes) : null;
  const callada = racha !== null && comparacion?.de === "comparacion" && comparacion.tipo === "estable";
  const flujo = e.soloGastos ? null : flujoDe(e.total, e.enCurso);
  return [racha, callada ? null : comparacion, flujo, e.dia ? ({ de: "dia", ...e.dia } as const) : null].filter((x) => x !== null);
}

// ─── Distribución ──────────────────────────────────────────────────────────────────────────────────────────────

/** Desde qué cambio (en %) se nombra una categoría que sube o baja, qué parte del total es «concentrarse» y qué parte de su categoría pesa una subcategoría. */
const CAMBIO = 20;
const CONCENTRA = 40;
const DENTRO = 30;

export type Vistazo =
  | { tipo: "sin_movimientos" }
  | { tipo: "nueva"; nombre: string }
  | { tipo: "sube" | "baja"; nombre: string; porcentaje: number }
  | { tipo: "concentrado"; nombre: string; porcentaje: number }
  | { tipo: "partida"; nombre: string; de: string; porcentaje: number }
  | { tipo: "repartido"; porcentaje: number };

/**
 * `DistributionInsightLogic.finding`. «Sin categoría» cuenta en el total, pero no se nombra. `seCompara`: hay un período anterior; en él,
 * una categoría sin variación no existía (o quedó en cero).
 */
export function unVistazo(r: Pick<Reparto, "categorias" | "subcategorias">, seCompara: boolean): Vistazo {
  const activas = r.categorias.filter((c) => c.id !== null && c.importe > 0);
  const mayor = activas[0];
  if (!mayor) return { tipo: "sin_movimientos" };
  const nombre = (x: { nombre: string | null }) => x.nombre ?? "";
  const nueva = seCompara ? activas.find((c) => c.variacion === null) : undefined;
  if (nueva) return { tipo: "nueva", nombre: nombre(nueva) };
  if (seCompara && mayor.variacion !== null && Math.abs(mayor.variacion) >= CAMBIO) {
    return { tipo: mayor.variacion > 0 ? "sube" : "baja", nombre: nombre(mayor), porcentaje: Math.round(Math.abs(mayor.variacion)) };
  }
  if (mayor.porcentaje >= CONCENTRA) return { tipo: "concentrado", nombre: nombre(mayor), porcentaje: Math.round(mayor.porcentaje) };
  const sub = r.subcategorias.find((s) => s.categoria_id !== null && s.id !== null && s.importe > 0);
  const suya = sub && r.categorias.find((c) => c.id === sub.categoria_id)?.subcategorias.find((s) => s.id === sub.id);
  if (sub && suya && suya.porcentaje >= DENTRO) return { tipo: "partida", nombre: nombre(sub), de: sub.categoria ?? "", porcentaje: Math.round(suya.porcentaje) };
  return { tipo: "repartido", porcentaje: Math.round(mayor.porcentaje) };
}

// ─── Observaciones ─────────────────────────────────────────────────────────────────────────────────────────────

/** Las que enseña el plan gratis. */
export const OBSERVACIONES = 2;

export type Observacion =
  | { tipo: "categoria" | "presupuesto" | "categoria_compartida"; nombre: string; porcentaje: number }
  | { tipo: "gasto_sube" | "gasto_baja" | "compartido_sube"; variacion: number }
  | { tipo: "opcional" | "ahorras" | "compartido"; porcentaje: number }
  | { tipo: "al_dia"; importe: number }
  | { tipo: "gastas_mas" }
  | { tipo: "veces_compartido"; veces: number };

export interface LoDelResumen {
  gastos: Pick<Reparto, "categorias" | "necesidades">;
  ingresos: number;
  neto: number;
  variacionGastos: number | null;
  gastoDiario: number;
  presupuestos: readonly { nombre: string; gastado: number; limite: number }[];
  compartido: Compartidos | null;
  gastoTotal: number;
  enfoque: EnfoqueDeIA;
}

/** Todas, en el orden de la app; el Resumen enseña las dos primeras. */
export function observacionesDe(e: LoDelResumen): Observacion[] {
  const { enfoque } = e;
  const out: Observacion[] = [];
  // Truncado, como `Int(…)` de la app.
  const entero = Math.trunc;

  const mayor = e.gastos.categorias.find((c) => c.id !== null && c.importe > 0);
  if (mayor && mayor.porcentaje > (enfoque === "saver" ? 30 : 40)) out.push({ tipo: "categoria", nombre: mayor.nombre ?? "", porcentaje: entero(mayor.porcentaje) });

  if (e.variacionGastos !== null) {
    if (e.variacionGastos > (enfoque === "balanced" ? 15 : 10)) out.push({ tipo: "gasto_sube", variacion: e.variacionGastos });
    else if (e.variacionGastos < -10) out.push({ tipo: "gasto_baja", variacion: -e.variacionGastos });
  }

  const uso = (p: { gastado: number; limite: number }) => (p.gastado / p.limite) * 100;
  const alLimite = e.presupuestos.filter((p) => p.limite > 0 && uso(p) >= (enfoque === "cautious" ? 75 : 90)).sort((a, b) => uso(b) - uso(a));
  for (const p of alLimite.slice(0, enfoque === "cautious" ? 2 : 1)) out.push({ tipo: "presupuesto", nombre: p.nombre, porcentaje: entero(uso(p)) });

  // Lo que no tiene necesidad va con lo opcional, como en la app.
  const nec = e.gastos.necesidades.map((n) => ({ id: n.id, v: Math.max(0, n.importe) }));
  const total = nec.reduce((s, n) => s + n.v, 0);
  const opcional = total > 0 ? (nec.filter((n) => n.id === "opcional" || n.id === "sin_clasificacion").reduce((s, n) => s + n.v, 0) / total) * 100 : 0;
  if (opcional > 40) out.push({ tipo: "opcional", porcentaje: entero(opcional) });

  if (e.gastoDiario > 0) out.push({ tipo: "al_dia", importe: e.gastoDiario });

  if (e.ingresos > 0) {
    if (e.neto > 0) out.push({ tipo: "ahorras", porcentaje: entero((e.neto / e.ingresos) * 100) });
    else if (e.neto < 0) out.push({ tipo: "gastas_mas" });
  }

  const c = e.compartido;
  if (c) {
    const parte = (c.total / Math.max(e.gastoTotal, c.total)) * 100;
    if (parte > (enfoque === "saver" ? 15 : 25)) out.push({ tipo: "compartido", porcentaje: entero(parte) });
    if (c.gastos >= 10) out.push({ tipo: "veces_compartido", veces: c.gastos });
    if (c.mayor && entero(c.mayor.porcentaje) > 50) out.push({ tipo: "categoria_compartida", nombre: c.mayor.nombre, porcentaje: entero(c.mayor.porcentaje) });
    if (c.anterior !== null && c.anterior > 0) {
      const v = ((c.total - c.anterior) / c.anterior) * 100;
      if (v > 30) out.push({ tipo: "compartido_sube", variacion: v });
    }
  }
  return out;
}
