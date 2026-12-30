/** Lo que se lee de los datos del Flujo de caja por líneas, sin pintar nada. Los nombres de la app van entre paréntesis. */
import type { Fila, FilaLinea, MesDelFlujo } from "../../../worker/lecturas/flujo";
import type { DetalleDeLinea, MesDeHistoria } from "../../../worker/lecturas/flujoLinea";
import { escribirPeriodo } from "../../../worker/lecturas/periodos";
import { addMonths, monthEnd, monthStart } from "../../../../../shared-core/src/logic/dates";
import { round2 } from "../../../../../shared-core/src/logic/types";

const MINIMO = 0.005;
const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);

export type Estado = { como: "pasaste" | "de_mas" | "faltan" | "falta_recibir" | "sobro" | "falto_recibir"; importe: number };

/** Cómo va una línea contra lo planeado (`CashFlowDetailLineRow.trailingFigure`). `null`: lo hecho es lo planeado, o aún no pasó. */
export function estadoDeLinea(l: Pick<FilaLinea, "real" | "falta" | "plan">, tipo: MesDelFlujo["tipo"], ingreso: boolean): Estado | null {
  if (tipo === "estimado") return null;
  const demas = round2(l.real - l.plan);
  if (demas >= MINIMO) return { como: ingreso ? "de_mas" : "pasaste", importe: demas };
  if (tipo === "hoy") return l.falta >= MINIMO ? { como: ingreso ? "falta_recibir" : "faltan", importe: l.falta } : null;
  return demas <= -MINIMO ? { como: ingreso ? "falto_recibir" : "sobro", importe: -demas } : null;
}

/** Una categoría que lleva una sola línea con su mismo nombre es esa línea: no hace falta abrirla para verla. */
export function lineaUnica(f: Fila): FilaLinea | null {
  const [una, otra] = f.lineas ?? [];
  return una && !otra && !f.sin_sub && una.nombre === (f.nombre ?? "") ? una : null;
}

/** Contra lo planeado, en qué queda el cierre previsto (`PrediccionGastoTexto.diferencia`). `null` sin nada planeado. */
export function diferencia(cierre: number, plan: number): { como: "sobre" | "debajo" | "justo"; importe: number } | null {
  if (plan <= 0) return null;
  const d = round2(cierre - plan);
  if (Math.abs(d) < MINIMO) return { como: "justo", importe: 0 };
  return d > 0 ? { como: "sobre", importe: d } : { como: "debajo", importe: -d };
}

// ─── Las gráficas (`CashFlowChartsSheet`) ──────────────────────────────────────────────────────────────────────

const yaPaso = (m: MesDelFlujo) => m.tipo !== "estimado";

export interface Ahorro {
  mes: string;
  /** Lo que entró menos lo que salió; `null` en un mes que viene. */
  real: number | null;
  /** Lo que dicen los límites del plan. */
  plan: number;
}

/** «Ahorro mensual»: lo guardado cada mes contra el plan. El mes de hoy cuenta lo que va. */
export function ahorro(meses: readonly MesDelFlujo[]): Ahorro[] {
  const plan = (filas: readonly Fila[]) => suma(filas.map((f) => f.plan ?? 0));
  return meses.map((m) => ({ mes: m.mes, real: yaPaso(m) ? round2(m.entro - m.salio) : null, plan: round2(plan(m.ingresos) - plan(m.gastos)) }));
}

/** El promedio de lo guardado, con dos meses o más. */
export function ahorroPromedio(a: readonly Ahorro[]): number | null {
  const reales = a.filter((x) => x.real !== null);
  return reales.length >= 2 ? round2(suma(reales.map((x) => x.real!)) / reales.length) : null;
}

export interface PorRevisar {
  linea: FilaLinea;
  /** Por mes, en promedio. */
  gastado: number;
  plan: number;
  demas: number;
}

/** «Gastos por revisar»: las líneas en las que, en promedio, se gasta más de lo planeado (`buildDeviations`). */
export function porRevisar(meses: readonly MesDelFlujo[]): PorRevisar[] {
  const por = new Map<string, FilaLinea[]>();
  for (const l of meses.filter(yaPaso).flatMap((m) => m.gastos.flatMap((f) => f.lineas ?? []))) por.set(l.id, [...(por.get(l.id) ?? []), l]);
  return [...por.values()]
    .map((v) => {
      const [gastado, plan] = [suma(v.map((l) => l.real)) / v.length, suma(v.map((l) => l.plan)) / v.length];
      return { linea: v[0]!, gastado: round2(gastado), plan: round2(plan), demas: round2(gastado - plan) };
    })
    .filter((x) => x.demas > 0)
    .sort((a, b) => b.demas - a.demas);
}
export const mesesPasados = (meses: readonly MesDelFlujo[]) => meses.filter(yaPaso).map((m) => m.mes);

// ─── El detalle de una línea ───────────────────────────────────────────────────────────────────────────────────

/** En cuántos meses cerrados se cumplió el límite (`seisMesesResumen`). Sin ninguno cerrado, cuenta el de hoy. */
export function mesesDentro(historia: readonly MesDeHistoria[], hoy: string, ingreso: boolean): { dentro: number; de: number } {
  const cerrados = historia.filter((m) => m.mes < monthStart(hoy));
  const base = cerrados.length ? cerrados : historia;
  return { dentro: base.filter((m) => (ingreso ? m.real >= m.limite - MINIMO : m.real <= m.limite + MINIMO)).length, de: base.length };
}

/** El período con que Registros enseña un mes (`periodoDeRegistros`). */
export function periodoDelMes(mes: string, hoy: string): string {
  const actual = monthStart(hoy);
  if (mes === actual) return "mes";
  if (mes === addMonths(actual, -1)) return "pasado";
  return escribirPeriodo({ tipo: "rango", desde: mes, hasta: monthEnd(mes) });
}

/** Los registros por día, en el orden en que llegan: del más reciente al más antiguo. */
export function porDias(registros: DetalleDeLinea["registros"]): { dia: string; registros: DetalleDeLinea["registros"] }[] {
  const out: { dia: string; registros: DetalleDeLinea["registros"] }[] = [];
  for (const r of registros) {
    const ultimo = out.at(-1);
    if (ultimo?.dia === r.dia) ultimo.registros.push(r);
    else out.push({ dia: r.dia, registros: [r] });
  }
  return out;
}
