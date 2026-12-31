/**
 * Cómo cierra el mes un gasto: port de `PrediccionGasto` (Yala/App/Logic/PrediccionGasto/PrediccionGasto.swift), sin cambios
 * de regla. `test/paridad2-flujo-consulta/prediccion.test.ts` repite los casos de `PrediccionGastoTests.swift`.
 *
 * La cifra: lo gastado hasta hoy más lo que la persona suele gastar del día siguiente a fin de mes en sus meses anteriores
 * (hasta 12), a escala de los días de la semana que quedan. Los gastos aislados no entran. El rango se estrecha con la
 * historia. Con menos de un mes completo no hay predicción y se dice desde cuándo la habrá.
 */
import { addDays, addMonths, daysInclusive, monthEnd, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { detectar, type Movimiento } from "./flujoCalculo";

const MESES = 12;
const ancho = (meses: number) => (meses <= 1 ? 0.45 : meses === 2 ? 0.35 : meses <= 5 ? 0.25 : meses <= 11 ? 0.18 : 0.12);
const VARIACION = 0.25;
const FACTOR_MINIMO = 0.75;
const FACTOR_MAXIMO = 1.5;
/** Días «de más» con el gasto medio que suavizan el peso de cada día de la semana. */
const SUAVIZADO = 2;
const PESO_DE_DOS_DIAS = 0.4;
/** La ventana en que se buscan los aislados: para doce meses se pregunta dos veces. */
const VENTANA_AISLADOS = 6;

export interface Prediccion {
  gastado: number;
  cierre: number;
  minimo: number;
  maximo: number;
  /** Los meses completos que se miraron. */
  meses: number;
  /** Con uno o dos meses: se enseña el rango y no la cifra. */
  poca_certeza: boolean;
  /** Lo gastado, repartido por igual en los días que van, llevado a todo el mes. */
  linea_recta: number;
  dia_desde: number;
  dia_hasta: number;
  aislados: { dia: Day; importe: number }[];
  /** Los dos días de la semana que más pesan (1 = domingo), desde el lunes, y qué parte del gasto llevan, en %. */
  dias_pesados: { dias: [number, number]; porcentaje: number } | null;
}

/** Con menos de un mes completo de registros: desde qué día la habrá. */
export interface SinHistoria {
  desde: Day;
}
export const haySuficiente = (r: Prediccion | SinHistoria): r is Prediccion => "cierre" in r;

const diasDe = (mes: Day) => daysInclusive(mes, monthEnd(mes));
/** 1 = domingo … 7 = sábado, como `Calendar`. */
const semana = (mes: Day, dia: number) => new Date(`${addDays(mes, dia - 1)}T00:00:00Z`).getUTCDay() + 1;
const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);

/**
 * `gastado`: lo de este mes hasta hoy, la cifra que ya se enseña. `historia`: los movimientos de este gasto (los de este mes
 * no se miran). `primerMes`: el del primer movimiento de TODA la historia de la persona: después, un mes sin nada es un cero.
 */
export function predecir(gastado: number, historia: readonly Movimiento[], primerMes: Day | null, hoy: Day): Prediccion | SinHistoria {
  const mesEnCurso = monthStart(hoy);
  const siguiente = addMonths(mesEnCurso, 1);
  if (primerMes === null) return { desde: siguiente };
  const ventana = Array.from({ length: MESES }, (_, i) => addMonths(mesEnCurso, -1 - i)).filter((m) => m >= primerMes);
  if (!ventana.length) {
    // El primer movimiento es de este mes, o fechado más adelante: empieza al cerrar ese mes.
    const trasElPrimero = addMonths(primerMes, 1);
    return { desde: trasElPrimero > siguiente ? trasElPrimero : siguiente };
  }
  const gastos = historia.filter((m) => !m.esIngreso && !m.fechado && ventana.includes(m.mes));
  const aislados = quitarAislados(gastos, primerMes, mesEnCurso);

  const diasDelMes = diasDe(mesEnCurso);
  const hoyDia = Number(hoy.slice(8, 10));
  const pesos = pesosPorDia(gastos, ventana);
  const pesoDe = (mes: Day, desde: number, hasta: number) => {
    let peso = 0;
    for (let d = desde; d <= hasta; d++) peso += pesos[semana(mes, d)]!;
    return peso;
  };
  const pesoQueFalta = pesoDe(mesEnCurso, hoyDia + 1, diasDelMes);

  // De cada mes anterior, lo que gastó en su tramo final, a escala de los días de la semana que quedan este mes.
  const tramos = ventana.map((mes) => {
    const dias = diasDe(mes);
    const corte = Math.min(dias, Math.max(0, Math.round((hoyDia * dias) / diasDelMes)));
    if (pesoQueFalta <= 0 || corte >= dias) return 0;
    const peso = pesoDe(mes, corte + 1, dias);
    return peso > 0 ? Math.max(0, (suma(gastos.filter((m) => m.mes === mes && m.dia > corte).map((m) => m.importe)) * pesoQueFalta) / peso) : 0;
  });

  const meses = ventana.length;
  const falta = suma(tramos) / meses;
  const medio = falta * ancho(meses) * factorDeVariacion(tramos);
  return {
    gastado,
    cierre: gastado + falta,
    minimo: gastado + Math.max(0, falta - medio),
    maximo: gastado + falta + medio,
    meses,
    poca_certeza: meses <= 2,
    linea_recta: (gastado / hoyDia) * diasDelMes,
    dia_desde: Math.min(hoyDia + 1, diasDelMes),
    dia_hasta: diasDelMes,
    aislados,
    dias_pesados: diasPesados(gastos),
  };
}

/** Saca de `gastos` los que se salen de lo normal y los devuelve, del más reciente al más antiguo. */
function quitarAislados(gastos: Movimiento[], primerMes: Day, mesEnCurso: Day): Prediccion["aislados"] {
  const antes = addMonths(mesEnCurso, -VENTANA_AISLADOS);
  const lados = [detectar(false, gastos, primerMes, mesEnCurso), ...(antes > primerMes ? [detectar(false, gastos, primerMes, antes)] : [])];
  const detectados = lados.flatMap((l) => l.aislados);
  const devoluciones = lados.flatMap((l) => l.devolucionesDeAislados);
  const fuera: Prediccion["aislados"] = [];
  for (const a of detectados) {
    const i = gastos.findIndex((m) => m.mes === a.mes && Math.abs(m.importe - a.importe) < 0.005);
    if (i < 0) continue;
    const [m] = gastos.splice(i, 1);
    fuera.push({ dia: addDays(m!.mes, m!.dia - 1), importe: m!.importe });
  }
  // La devolución de un aislado sale con él: si no, dejaría en cero el tramo de su mes y bajaría el cierre.
  for (const d of devoluciones) {
    const i = gastos.findIndex((m) => m.mes === d.mes && Math.abs(m.importe - d.importe) < 0.005);
    if (i >= 0) gastos.splice(i, 1);
  }
  return fuera.sort((a, b) => (a.dia > b.dia ? -1 : 1));
}

/** El peso de cada día de la semana (índice 1…7): lo que se gasta un día así frente al día medio, suavizado. */
export function pesosPorDia(gastos: readonly Movimiento[], ventana: readonly Day[]): number[] {
  const [total, cuantos] = [Array<number>(8).fill(0), Array<number>(8).fill(0)];
  for (const mes of ventana) for (let d = 1; d <= diasDe(mes); d++) cuantos[semana(mes, d)]! += 1;
  for (const m of gastos) total[semana(m.mes, m.dia)]! += m.importe;
  const dias = suma(cuantos);
  const medio = dias > 0 ? suma(total) / dias : 0;
  return total.map((t, i) => (i === 0 || medio <= 0 ? 1 : Math.max(0, (t + SUAVIZADO * medio) / (cuantos[i]! + SUAVIZADO) / medio)));
}

function diasPesados(gastos: readonly Movimiento[]): Prediccion["dias_pesados"] {
  const total = Array<number>(8).fill(0);
  for (const m of gastos) if (m.importe > 0) total[semana(m.mes, m.dia)]! += m.importe;
  const todo = suma(total);
  if (todo <= 0) return null;
  const [a, b] = [1, 2, 3, 4, 5, 6, 7].sort((x, y) => total[y]! - total[x]! || x - y) as [number, number];
  const parte = (total[a]! + total[b]!) / todo;
  if (parte < PESO_DE_DOS_DIAS) return null;
  const desdeElLunes = (d: number) => (d + 5) % 7;
  return { dias: desdeElLunes(a) < desdeElLunes(b) ? [a, b] : [b, a], porcentaje: Math.round(parte * 100) };
}

/** Con tres meses o más, cuánto se abre o se cierra el rango según lo que varían. */
function factorDeVariacion(tramos: readonly number[]): number {
  if (tramos.length < 3) return 1;
  const media = suma(tramos) / tramos.length;
  if (media <= 0) return 1;
  const variacion = Math.sqrt(suma(tramos.map((t) => (t - media) ** 2)) / tramos.length) / media;
  return Math.min(FACTOR_MAXIMO, Math.max(FACTOR_MINIMO, variacion / VARIACION));
}
