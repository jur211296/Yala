/**
 * «Línea de promedio en las gráficas» (YAL-883), con las cuentas de la app: una para todo el período o una por tramo mayor (las
 * semanas de unos días, los meses de unas semanas, los trimestres de seis meses o más), como `AverageSegment.compute`. Sin dos
 * tramos mayores, una. Las barras promedian solo donde hay algo (`CashFlowWidget.nonEmptyChartData`).
 */
import type { Agrupacion } from "../../../worker/lecturas/tendencias";
import { semanaDe } from "./calculos";

export interface LineaDePromedio {
  /** Del punto o barra `desde` al `hasta`, los dos incluidos. */
  desde: number;
  hasta: number;
  valor: number;
}

export interface OpcionesDePromedio {
  /** 0, ninguna; 1, una; 2, por tramos. */
  modo: 0 | 1 | 2;
  agrupacion: Agrupacion;
  /** El primer día de cada punto (AAAA-MM-DD). */
  dias: readonly string[];
  /** 1 = domingo. */
  primerDia: number;
}

function tramoMayor(dia: string, agrupacion: Agrupacion, primerDia: number): string {
  if (agrupacion === "dia") {
    const d = new Date(`${dia}T00:00:00Z`);
    d.setUTCDate(d.getUTCDate() - ((semanaDe(dia) - primerDia + 7) % 7));
    return d.toISOString().slice(0, 10);
  }
  if (agrupacion === "semana") return dia.slice(0, 7);
  return `${dia.slice(0, 4)}-T${Math.ceil(Number(dia.slice(5, 7)) / 3)}`;
}

/** Las de unas barras: cuentan las que tienen algo. */
export function promedioDeBarras(valores: readonly number[], { modo, agrupacion, dias, primerDia }: OpcionesDePromedio): LineaDePromedio[] {
  const puntos = valores.flatMap((valor, i) => (valor > 0 && dias[i] ? [{ i, valor }] : []));
  if (modo === 0 || puntos.length < 2) return [];
  const media = (ps: typeof puntos) => ps.reduce((s, p) => s + p.valor, 0) / ps.length;
  if (modo === 2 && agrupacion !== "anio" && (agrupacion !== "mes" || puntos.length >= 6)) {
    const grupos = new Map<string, typeof puntos>();
    for (const p of puntos) {
      const k = tramoMayor(dias[p.i]!, agrupacion, primerDia);
      grupos.set(k, [...(grupos.get(k) ?? []), p]);
    }
    if (grupos.size >= 2) return [...grupos.values()].map((ps) => ({ desde: ps[0]!.i, hasta: ps.at(-1)!.i, valor: media(ps) }));
  }
  return [{ desde: 0, hasta: valores.length - 1, valor: media(puntos) }];
}

/** La del saldo es siempre una, también con «Por tramos» (`TrendChartView.totalAverageValue`). `null`: no se dibuja. */
export function promedioDelSaldo(valores: readonly (number | null)[], modo: 0 | 1 | 2): number | null {
  const vs = valores.filter((v): v is number => v !== null);
  return modo === 0 || vs.length < 2 ? null : vs.reduce((s, v) => s + v, 0) / vs.length;
}
