/**
 * Lo que decide «Gastos de diciembre», la gráfica del Panel que compara el período con el anterior. Sin JSX, para probarlo.
 *
 * Las cifras son las de `/api/estadisticas/tendencias`: `total_anterior` llega solo hasta el mismo día del período anterior,
 * así que la diferencia compara lo mismo con lo mismo. La línea entera del anterior es la misma lectura para ese período.
 */
import { mover, type Calendario, type Periodo } from "../../../worker/lecturas/periodos";
import type { Tendencias, Tramo } from "../../../worker/lecturas/tendencias";

type Dias = { desde: string; hasta: string };

const finDeMes = (dia: string) => new Date(Date.UTC(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)), 0)).toISOString().slice(0, 10);

/** Un mes natural: el que corre (va hasta hoy) o uno entero. */
export function esUnMes(p: Periodo, { desde, hasta }: Dias): boolean {
  return p.tipo === "mes" || (desde.endsWith("-01") && hasta === finDeMes(desde));
}

/** Los períodos que aún corren y cuyo anterior sigue más allá de hoy. */
export function enCurso(p: Periodo): boolean {
  return p.tipo === "mes" || p.tipo === "cobro" || p.tipo === "semana" || p.tipo === "anio";
}

/**
 * El período anterior entero, para dibujar su línea más allá de hoy; `null` si `total_anterior` ya lo trae entero. La semana
 * se queda con lo que trae: la anterior es un rango, y Estadísticas agrupa los rangos por meses. `contra`: con el año pasado, el
 * mismo mes de hace un año.
 */
export function anteriorEntero(p: Periodo, cal: Calendario, contra: "anterior" | "anio" = "anterior"): Periodo | null {
  if (contra === "anio" && p.tipo !== "anio") {
    if (p.tipo !== "mes") return null;
    const desde = `${String(Number(cal.hoy.slice(0, 4)) - 1).padStart(4, "0")}${cal.hoy.slice(4, 7)}-01`;
    return { tipo: "rango", desde, hasta: finDeMes(desde) };
  }
  return p.tipo === "mes" || p.tipo === "cobro" || p.tipo === "anio" ? mover(p, -1, cal) : null;
}

/** La misma lectura con los tramos de la gráfica grande (por día hasta 92 días de datos) en vez de los de «Entradas y salidas». */
export function comoCurva<T extends Tendencias>(d: T): T {
  return {
    ...d,
    agrupacion: d.curva.agrupacion,
    total: { ...d.total, tramos: d.curva.tramos },
    total_anterior: d.total_anterior && d.curva_anterior && { ...d.total_anterior, tramos: d.curva_anterior.tramos },
  };
}

/** Lo que salió o lo que entró. */
export type Flujo = "gastos" | "ingresos";

/** Lo gastado (o lo que entró) desde el principio hasta el final de cada tramo. */
export function acumulado<K extends Flujo = "gastos">(tramos: readonly Pick<Tramo, K>[], de: K = "gastos" as K): number[] {
  let suma = 0;
  return tramos.map((x) => (suma += x[de]));
}

export type Contra = { tipo: "menos" | "mas" | "igual"; importe: number };

/** La diferencia con el anterior a la misma altura. `null`: no hay anterior, o en él no hubo nada. */
export function contraElAnterior(d: Pick<Tendencias, "total" | "total_anterior">, entero: readonly number[] | null, de: Flujo = "gastos"): Contra | null {
  if (!d.total_anterior) return null;
  if (d.total_anterior[de] === 0 && !(entero ?? []).some((v) => v !== 0)) return null;
  const importe = d.total_anterior[de] - d.total[de];
  if (Math.abs(importe) < 1) return { tipo: "igual", importe: 0 };
  return { tipo: importe > 0 ? "menos" : "mas", importe: Math.abs(importe) };
}

/** Las líneas de la rejilla: de cero a un número redondo, con cinco pasos como mucho. */
export function escala(maximo: number): number[] {
  if (!(maximo > 0)) return [0, 1];
  const base = 10 ** Math.floor(Math.log10(maximo / 5));
  const paso = [1, 2, 2.5, 5, 10].map((k) => k * base).find((p) => maximo / p <= 5)!;
  return Array.from({ length: Math.ceil(maximo / paso - 1e-9) + 1 }, (_, i) => i * paso);
}
