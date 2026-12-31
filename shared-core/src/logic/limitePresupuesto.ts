/**
 * El límite de un presupuesto mensual que sigue una regla. Port de la parte pura de `LimiteDelPresupuesto`
 * (Yala/App/Logic/LimiteDelPresupuesto/LimiteDelPresupuesto.swift), sin cambios de regla:
 *
 * - **Según lo que ganas**: un porcentaje de lo cobrado en el mes más los ingresos fijos que aún no llegan. Un fijo que pasó
 *   su día sin llegar deja de contar ese mismo día, y se dice.
 * - **Según lo que gastas**: el gasto típico de los 3 meses completos anteriores, sin compras aisladas.
 *
 * El límite no se guarda: se deriva, y por eso la app y la web tienen que calcularlo igual. `limit_amount` es el monto que
 * la persona escribió: el respaldo mientras la regla no tiene datos. Quien lee los movimientos y detecta los fijos es
 * `webapp/src/worker/lecturas/limitePorRegla.ts`.
 */
import type { Day } from "./dates";

export type TipoDeRegla = "segun_ingresos" | "segun_gasto";

/** Meses completos que mira «según lo que gastas». */
export const MESES_DE_GASTO_TIPICO = 3;
/** `FlujoProyeccionInteligente.Umbrales`: tolerancia del monto de un fijo, factor de un aislado y qué es repetirse. */
const TOLERANCIA = 0.25;
const FACTOR_AISLADO = 3;
const REPETICION = 0.5;

export type NotaDelLimite =
  /** Un ingreso fijo que suele llegar el día `dia` no llegó: el límite bajó `bajada`. */
  | { tipo: "ingreso_no_llego"; nombre: string | null; monto: number; dia: number; bajada: number }
  /** Ni ingresos ni fijos en el mes: se usa el monto escrito. */
  | { tipo: "sin_ingresos" }
  /** Menos de 3 meses completos: sale de los que hay. */
  | { tipo: "provisional"; meses: number }
  /** Sin un mes completo de registros: se usa el monto escrito. */
  | { tipo: "sin_historia" };

export interface LimiteCalculado {
  limite: number;
  /** `false`: la regla aún no tiene datos y la cifra es el monto escrito. */
  siguio: boolean;
  notas: NotaDelLimite[];
  /** Los ingresos que usó «según lo que ganas»: lo cobrado más lo que aún se espera. */
  ingresos: number | null;
  /** Cuánto del límite salió de una tasa aproximada: el numerador de su «≈». */
  aproximado: number;
}

export interface FijoDelMes {
  nombre: string | null;
  monto: number;
  dia: number;
  unaVezAlMes: boolean;
  recibido: number;
}

/** El mes en curso con el día de hoy, uno que ya cerró o uno que aún no empieza. */
export type Momento = { tipo: "en_curso"; dia: number } | { tipo: "cerrado" } | { tipo: "futuro" };

export interface IngresosDelMes {
  /** Lo cobrado, con signo (una devolución resta), en la divisa del presupuesto. */
  cobrado: number;
  fijos: FijoDelMes[];
  momento: Momento;
  cobradoAproximado: number;
}

export interface GastoAnterior {
  importe: number;
  /** Subcategoría, categoría o nada: para saber si se repite. */
  grupo: string;
  aproximado: number;
}

export interface MesDeGasto {
  mes: Day;
  total: number;
  gastos: GastoAnterior[];
}

/** Al céntimo, como la app: la misma cifra aunque la suma llegue en otro orden. */
export function centimos(v: number): number {
  return Number.isFinite(v) ? Math.round(v * 100) / 100 : 0;
}

/** El porcentaje, entre 0 y 100. */
export function porcentajeAcotado(v: number): number {
  return Number.isFinite(v) ? Math.min(100, Math.max(0, v)) : 0;
}

function mediana(valores: readonly number[]): number {
  if (valores.length === 0) return 0;
  const v = [...valores].sort((a, b) => a - b);
  const m = Math.floor(v.length / 2);
  return v.length % 2 === 0 ? (v[m - 1]! + v[m]!) / 2 : v[m]!;
}

const escrito = (limite: number, nota: NotaDelLimite): LimiteCalculado => ({ limite, siguio: false, notas: [nota], ingresos: null, aproximado: 0 });

/**
 * Lo que aún se espera de los fijos y los que no llegaron. Uno de una vez al mes que pasó su día ya no se espera; uno que
 * llega varias veces se espera entero hasta que el mes cierra. En un mes cerrado no se espera nada.
 */
export function esperadoDeFijos(i: IngresosDelMes): { pendiente: number; noLlegaron: FijoDelMes[] } {
  let pendiente = 0;
  const noLlegaron: FijoDelMes[] = [];
  for (const f of i.fijos) {
    if (!(f.monto > 0) || f.recibido >= (1 - TOLERANCIA) * f.monto || i.momento.tipo === "cerrado") continue;
    if (i.momento.tipo === "en_curso" && f.unaVezAlMes && i.momento.dia > f.dia) noLlegaron.push(f);
    else pendiente += Math.max(f.monto - Math.max(f.recibido, 0), 0);
  }
  return { pendiente, noLlegaron: noLlegaron.sort((a, b) => b.monto - a.monto || a.dia - b.dia) };
}

export function limiteSegunIngresos(i: IngresosDelMes, porcentaje: number, montoEscrito: number): LimiteCalculado {
  if (i.cobrado <= 0 && i.fijos.length === 0) return escrito(montoEscrito, { tipo: "sin_ingresos" });
  const pct = porcentajeAcotado(porcentaje);
  const { pendiente, noLlegaron } = esperadoDeFijos(i);
  const total = Math.max(i.cobrado, 0) + pendiente;
  return {
    limite: centimos((total * pct) / 100),
    siguio: true,
    notas: noLlegaron.map((f) => ({
      tipo: "ingreso_no_llego",
      nombre: f.nombre,
      monto: f.monto,
      dia: f.dia,
      bajada: centimos((Math.max(f.monto - Math.max(f.recibido, 0), 0) * pct) / 100),
    })),
    ingresos: centimos(total),
    aproximado: centimos((Math.min(i.cobradoAproximado, total) * pct) / 100),
  };
}

/**
 * El gasto típico de los meses dados: la mediana de sus totales. Con 3 meses se quitan los aislados: un gasto de al menos 3
 * meses típicos que no se repite en su grupo. Con menos, nada es aislado. `null` sin ningún mes.
 */
export function gastoTipico(meses: readonly MesDeGasto[]): { valor: number; meses: number; aproximado: number } | null {
  if (meses.length === 0) return null;
  let totales = new Map<Day, number>(meses.map((m) => [m.mes, m.total]));
  let aproximado = meses.reduce((s, m) => s + m.gastos.reduce((x, g) => x + g.aproximado, 0), 0);
  if (meses.length >= MESES_DE_GASTO_TIPICO) {
    const todos = meses.flatMap((m) => m.gastos.filter((g) => g.importe > 0).map((g) => ({ mes: m.mes, g })));
    const candidatos = [...todos].sort((a, b) => b.g.importe - a.g.importe || (a.mes < b.mes ? -1 : a.mes > b.mes ? 1 : 0));
    const porDevolver = new Map<string, number>();
    for (const { mes, g } of candidatos) {
      const sinEl = new Map(totales).set(mes, (totales.get(mes) ?? 0) - g.importe);
      const tipico = Math.max(mediana([...sinEl.values()].filter((v) => v > 0)), 0);
      if (!(tipico > 0) || g.importe < FACTOR_AISLADO * tipico) continue;
      if (todos.some((o) => o.mes !== mes && o.g.grupo === g.grupo && o.g.importe >= REPETICION * g.importe)) continue;
      totales = sinEl;
      aproximado -= g.aproximado;
      porDevolver.set(g.grupo, (porDevolver.get(g.grupo) ?? 0) + g.importe);
    }
    // La devolución de un aislado sale con él, como en el Flujo de caja: si no, su mes quedaría en negativo.
    const devoluciones = meses
      .flatMap((m) => m.gastos.filter((g) => g.importe < 0).map((g) => ({ mes: m.mes, g })))
      .sort((a, b) => a.g.importe - b.g.importe || (a.mes < b.mes ? -1 : a.mes > b.mes ? 1 : 0));
    for (const { mes, g } of devoluciones) {
      const resta = porDevolver.get(g.grupo);
      if (resta === undefined || -g.importe > resta + 0.005) continue;
      porDevolver.set(g.grupo, resta + g.importe);
      totales.set(mes, (totales.get(mes) ?? 0) - g.importe);
      aproximado -= g.aproximado;
    }
  }
  const valores = [...totales.values()];
  const valor = Math.max(mediana(valores), 0);
  const suma = valores.reduce((a, b) => a + b, 0);
  // Con devoluciones la suma puede quedar en cero o en negativo: sin contra qué medir la duda, todo es dudoso.
  const dudoso = Math.max(aproximado, 0);
  const proporcion = suma > 0 ? Math.min(dudoso / suma, 1) : dudoso > 0.005 ? 1 : 0;
  return { valor: centimos(valor), meses: meses.length, aproximado: centimos(valor * proporcion) };
}

export function limiteSegunGasto(meses: readonly MesDeGasto[], montoEscrito: number): LimiteCalculado {
  const t = gastoTipico(meses);
  if (!t) return escrito(montoEscrito, { tipo: "sin_historia" });
  return {
    limite: t.valor,
    siguio: true,
    notas: t.meses < MESES_DE_GASTO_TIPICO ? [{ tipo: "provisional", meses: t.meses }] : [],
    ingresos: null,
    aproximado: t.aproximado,
  };
}
