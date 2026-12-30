/**
 * Con qué se compara: el período anterior o el mismo del año pasado (EST-11). La elección vale para las tres pestañas de Estadísticas
 * y para Reportes, como `SessionState.comparisonMode` de la app: se recuerda mientras la página está abierta.
 *
 * Copia ligera de las reglas de `worker/lecturas/estadisticas.ts`: importar sus valores mete en la página la lectura de la nube.
 * `test/comparativa.test.ts` y `test/paridad3-estadisticas-resumen/` comprueban que dicen lo mismo.
 */
import { locale } from "../../i18n";
import { tFrases as tf } from "../../i18n/areas/estadisticas-frases";
import type { Contra } from "../../../worker/lecturas/estadisticas";
import { formaDelRango, limites, type Calendario, type Limites, type Periodo } from "../../../worker/lecturas/periodos";
import { mesEnFrase } from "../preferencias";

export type { Contra };

let elegida: Contra = "anterior";
export const contraElegida = (): Contra => elegida;
export function recordarContra(c: Contra): void {
  elegida = c;
}

/** Los períodos de año solo se comparan con el año anterior; «Todo el tiempo», con nada. */
export function eligeContra(p: Periodo): boolean {
  return p.tipo !== "anio" && p.tipo !== "anio_pasado" && p.tipo !== "todo";
}

/** El mismo día un año antes; el 29 de febrero cae en el 28. */
export function unAnioAntes(day: string): string {
  const d = `${String(Number(day.slice(0, 4)) - 1).padStart(4, "0")}${day.slice(4)}`;
  return d.slice(5) === "02-29" ? `${d.slice(0, 8)}28` : d;
}

const fecha = (dia: string) => new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)));
const esMes = (p: Periodo, cal: Calendario) => p.tipo === "mes" || p.tipo === "pasado" || (p.tipo === "rango" && formaDelRango(p, cal) === "mes");

/** «1–15 de noviembre»; «29 nov – 5 dic» si cruza de mes. El año, solo si no es el de hoy (`ComparisonPhraseLogic.rangeText`). */
export function tramoEnFrase({ desde, hasta }: Limites, hoy: string, conAnio = desde.slice(0, 4) !== hoy.slice(0, 4) || hasta.slice(0, 4) !== hoy.slice(0, 4)): string {
  const unMes = desde.slice(0, 7) === hasta.slice(0, 7);
  const f = new Intl.DateTimeFormat(locale(), { day: "numeric", month: unMes ? "long" : "short", ...(conAnio ? { year: "numeric" } : {}) });
  return desde === hasta ? f.format(fecha(desde)) : f.formatRange(fecha(desde), fecha(hasta));
}

/** Los nombres de las dos opciones: «Con el mes anterior» y «Con diciembre de 2025». */
export function opcionesDeContra(p: Periodo, cal: Calendario): readonly (readonly [Contra, string])[] {
  const anterior = p.tipo === "semana" ? tf.conSemana : p.tipo === "7dias" ? tf.con7dias : p.tipo === "30dias" ? tf.con30dias : esMes(p, cal) ? tf.conMes : tf.conPeriodo;
  const lim = limites(p, cal);
  const hace = { desde: unAnioAntes(lim.desde), hasta: unAnioAntes(lim.hasta) };
  return [
    ["anterior", anterior],
    ["anio", tf.conAnio(esMes(p, cal) ? mesEnFrase(fecha(hace.desde), { month: "long", year: "numeric" }) : tramoEnFrase(hace, cal.hoy, true))],
  ];
}

/** «Ver el mes anterior», o «Ver el año anterior» si es con lo que se compara (`L10n.UXL11D.showPrevious`). */
export function verElAnterior(p: Periodo, contra: Contra, cal: Calendario): string {
  if (p.tipo === "anio" || p.tipo === "anio_pasado" || contra === "anio") return tf.verAnio;
  return p.tipo === "semana" ? tf.verSemana : p.tipo === "7dias" ? tf.ver7dias : p.tipo === "30dias" ? tf.ver30dias : esMes(p, cal) ? tf.verMes : tf.verPeriodo;
}

/** Cómo se nombra ese período dentro de una frase: «noviembre de 2026», «2025» o sus días (`formatComparisonText`). */
export function nombreDelAnterior(p: Periodo, anterior: Limites, cal: Calendario): string {
  if (p.tipo === "anio" || p.tipo === "anio_pasado") return anterior.desde.slice(0, 4);
  if (esMes(p, cal)) return mesEnFrase(fecha(anterior.desde), { month: "long", year: "numeric" });
  return tramoEnFrase(anterior, cal.hoy);
}

type Titulo = "Semana" | "7dias" | "30dias" | "Mes" | "Anio" | "Todo" | "Periodo";
const TITULO: Partial<Record<Periodo["tipo"], Titulo>> = { semana: "Semana", "7dias": "7dias", "30dias": "30dias", mes: "Mes", pasado: "Mes", anio: "Anio", anio_pasado: "Anio", todo: "Todo" };
/** «Tu mes en pocas palabras» y «Tu mes de un vistazo». */
export const enPocasPalabras = (p: Periodo): string => tf[`pocasPalabras${TITULO[p.tipo] ?? "Periodo"}`];
export const deUnVistazo = (p: Periodo): string => tf[`vistazo${TITULO[p.tipo] ?? "Periodo"}`];
