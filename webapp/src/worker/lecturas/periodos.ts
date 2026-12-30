/**
 * Los once períodos de la app y las flechas para ir al anterior y al siguiente. Port de `DetailPeriod.dateInterval`
 * (`Yala/App/Models/SharedModels.swift`) y de `PeriodStepLogic` (`Yala/App/Logic/PeriodStepLogic.swift`); los casos de sus
 * tests de Swift están en `test/registros-filtros.test.ts` con los mismos números.
 *
 * Aquí se cuenta en DÍAS inclusivos, no en instantes (como todo `shared-core/src/logic/dates.ts`): «mes pasado» acaba el
 * último día del mes y lo fechado el día 1 a medianoche es del mes nuevo y de nadie más. Los períodos en curso acaban hoy.
 *
 * «Mi mes» (`cobro`) va del día en que te pagan al anterior del siguiente cobro (`shared-core/src/logic/payCycle.ts`). En
 * curso cuenta hasta hoy, como «Este mes»; lo que se enseña es el ciclo entero (`cicloEntero`). Sin día elegido es el mes de
 * calendario, como en la app.
 *
 * Lo usan el Worker (los límites de una consulta) y la página (las flechas y el nombre), así que aquí no entra nada que
 * lea de la nube: hoy y el primer día de la semana los da `calendarioDe` (`registros.ts`), con la zona y la preferencia
 * guardadas.
 */
import { addDays, addMonths, assertDay, daysInclusive, monthEnd, monthStart, weekStart, yearEnd, yearStart, type Day } from "../../../../shared-core/src/logic/dates";
import { isPayCycle, payCycle } from "../../../../shared-core/src/logic/payCycle";

/** En el orden de la app. Son también lo que se escribe en la dirección: no los cambies. */
export const PERIODOS = ["semana", "7dias", "30dias", "mes", "pasado", "cobro", "cobro_pasado", "anio", "anio_pasado", "todo", "rango"] as const;
export type TipoPeriodo = (typeof PERIODOS)[number];

export interface Periodo {
  tipo: TipoPeriodo;
  /** Solo en `rango`. */
  desde?: Day;
  hasta?: Day;
  /**
   * Solo en `rango`: el tamaño del paso con el que se llegó, en días. Sin él, «los 7 días anteriores» de un domingo se leen
   * como una semana entera y la flecha de vuelta lleva a «Esta semana» en vez de a «Últimos 7 días».
   */
  paso?: number;
}

export interface Calendario {
  hoy: Day;
  /** 1 = domingo, 2 = lunes, como la app. */
  primerDia: 1 | 2;
  /** El día en que te pagan, de 1 a 31; sin él, no se ha elegido. */
  diaDeCobro?: number | null;
}

export interface Limites {
  desde: Day;
  hasta: Day;
}

const haceAnios = (day: Day, n: number): Day => {
  const y = String(Number(day.slice(0, 4)) - n).padStart(4, "0");
  // El 29 de febrero de un año que no lo tiene es el 28, como `Calendar.date(byAdding: .year)`.
  const dia = `${y}${day.slice(4)}`;
  return dia > monthEnd(`${y}${day.slice(4, 7)}-01`) ? monthEnd(`${y}${day.slice(4, 7)}-01`) : dia;
};

/** El primer y el último día que cuentan. */
export function limites(p: Periodo, { hoy, primerDia, diaDeCobro }: Calendario): Limites {
  switch (p.tipo) {
    case "semana":
      return { desde: weekStart(hoy, primerDia), hasta: hoy };
    case "7dias":
      return { desde: addDays(hoy, -6), hasta: hoy };
    case "30dias":
      return { desde: addDays(hoy, -29), hasta: hoy };
    case "mes":
      return { desde: monthStart(hoy), hasta: hoy };
    case "pasado":
      return { desde: addMonths(hoy, -1), hasta: addDays(monthStart(hoy), -1) };
    case "cobro":
      return { desde: payCycle(hoy, diaDeCobro).desde, hasta: hoy };
    case "cobro_pasado":
      return payCycle(hoy, diaDeCobro, -1);
    case "anio":
      return { desde: yearStart(hoy), hasta: hoy };
    case "anio_pasado":
      return { desde: haceAnios(yearStart(hoy), 1), hasta: addDays(yearStart(hoy), -1) };
    case "todo":
      return { desde: haceAnios(hoy, 10), hasta: hoy };
    case "rango":
      return p.desde && p.hasta ? { desde: p.desde, hasta: p.hasta } : { desde: monthStart(hoy), hasta: hoy };
  }
}

/** El ciclo entero de «Mi mes» o «Mi mes pasado», hasta su último día aunque vaya a medias; `null` en los demás (`wholePayCycle`). */
export function cicloEntero(p: Periodo, { hoy, diaDeCobro }: Calendario): Limites | null {
  if (p.tipo === "cobro") return payCycle(hoy, diaDeCobro);
  return p.tipo === "cobro_pasado" ? payCycle(hoy, diaDeCobro, -1) : null;
}

/** «Mi mes», «Mi mes pasado» o un ciclo más antiguo al que llevaron las flechas, que es un rango (`followsPayCycle`). */
export function sigueElCobro(p: Periodo, cal: Calendario): boolean {
  return p.tipo === "cobro" || p.tipo === "cobro_pasado" || (p.tipo === "rango" && isPayCycle(limites(p, cal), cal.diaDeCobro));
}

type Unidad = "semana" | "mes" | "anio" | "cobro" | number;

/** De qué tamaño es el paso. Un rango que cubre un mes, un año o una semana enteros avanza así; otro, por sus días. */
function unidad(p: Periodo, { desde, hasta }: Limites, cal: Calendario): Unidad | null {
  switch (p.tipo) {
    case "mes":
    case "pasado":
      return "mes";
    case "cobro":
    case "cobro_pasado":
      return "cobro";
    case "anio":
    case "anio_pasado":
      return "anio";
    case "semana":
      return "semana";
    case "7dias":
      return 7;
    case "30dias":
      return 30;
    case "todo":
      return null;
    case "rango":
      if (p.paso) return p.paso;
      if (desde === monthStart(desde) && hasta === monthEnd(desde)) return "mes";
      if (desde === yearStart(desde) && hasta === yearEnd(desde)) return "anio";
      if (desde === weekStart(desde, cal.primerDia) && hasta === addDays(desde, 6)) return "semana";
      if (isPayCycle({ desde, hasta }, cal.diaDeCobro)) return "cobro";
      return Math.max(1, daysInclusive(desde, hasta));
  }
}

/**
 * El período al que lleva la flecha, o `null` si no hay: el siguiente caería en el futuro, o es «Todo el tiempo». Si el
 * destino es un período con nombre («Mes pasado»), sale ese y no un rango.
 */
export function mover(p: Periodo, hacia: -1 | 1, cal: Calendario): Periodo | null {
  const { hoy, primerDia } = cal;
  const lim = limites(p, cal);
  const u = unidad(p, lim, cal);
  if (u === null) return null;
  if (u === "mes") {
    const desde = addMonths(lim.desde, hacia);
    if (desde > monthStart(hoy)) return null;
    if (desde === monthStart(hoy)) return { tipo: "mes" };
    if (desde === addMonths(hoy, -1)) return { tipo: "pasado" };
    return { tipo: "rango", desde, hasta: monthEnd(desde) };
  }
  if (u === "anio") {
    const desde = haceAnios(yearStart(lim.desde), -hacia);
    if (desde > yearStart(hoy)) return null;
    if (desde === yearStart(hoy)) return { tipo: "anio" };
    if (desde === haceAnios(yearStart(hoy), 1)) return { tipo: "anio_pasado" };
    return { tipo: "rango", desde, hasta: yearEnd(desde) };
  }
  if (u === "cobro") {
    const ciclo = payCycle(lim.desde, cal.diaDeCobro, hacia);
    const actual = payCycle(hoy, cal.diaDeCobro);
    if (ciclo.desde > actual.desde) return null;
    if (ciclo.desde === actual.desde) return { tipo: "cobro" };
    if (ciclo.desde === payCycle(hoy, cal.diaDeCobro, -1).desde) return { tipo: "cobro_pasado" };
    return { tipo: "rango", ...ciclo };
  }
  if (u === "semana") {
    const desde = addDays(weekStart(lim.desde, primerDia), 7 * hacia);
    if (desde > weekStart(hoy, primerDia)) return null;
    if (desde === weekStart(hoy, primerDia)) return { tipo: "semana" };
    return { tipo: "rango", desde, hasta: addDays(desde, 6) };
  }
  const desde = addDays(lim.desde, u * hacia);
  if (desde === addDays(hoy, 1 - u)) {
    if (u === 7) return { tipo: "7dias" };
    if (u === 30) return { tipo: "30dias" };
  }
  if (desde > hoy) return null;
  // Un tramo que asomaría al futuro se corta hoy.
  const fin = addDays(desde, u - 1);
  return { tipo: "rango", desde, hasta: fin > hoy ? hoy : fin, paso: u };
}

/** Cómo se nombra un rango: un mes entero («agosto de 2026»), un año («2024») o sus días. */
export function formaDelRango(p: Periodo, cal: Calendario): "mes" | "anio" | "dias" {
  const u = unidad({ ...p, paso: undefined }, limites(p, cal), cal);
  return u === "mes" || u === "anio" ? u : "dias";
}

/** Como va en la dirección y en la consulta: «pasado», o «2026-10-05_2026-10-11_7» para un rango. */
export function escribirPeriodo(p: Periodo): string {
  return p.tipo === "rango" && p.desde && p.hasta ? [p.desde, p.hasta, p.paso].filter(Boolean).join("_") : p.tipo;
}

/** Lo contrario de `escribirPeriodo`. `null`: no es un período. */
export function leerPeriodo(raw: string | null | undefined): Periodo | null {
  if (!raw) return null;
  if ((PERIODOS as readonly string[]).includes(raw)) return { tipo: raw as TipoPeriodo };
  const [desde = "", hasta = "", paso, ...resto] = raw.split("_");
  if (resto.length > 0 || (paso !== undefined && !/^[1-9]\d{0,4}$/.test(paso))) return null;
  try {
    if (assertDay(desde, "desde") > assertDay(hasta, "hasta")) return null;
  } catch {
    return null;
  }
  return { tipo: "rango", desde, hasta, ...(paso ? { paso: Number(paso) } : {}) };
}
