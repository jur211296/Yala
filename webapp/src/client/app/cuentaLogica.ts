/**
 * Lo que la hoja de una cuenta calcula sin pintar nada (YAL-847): leer un límite y un saldo como se escriben, y el plan para
 * corregir el saldo (`AccountBalanceCorrectionLogic` y `CorregirSaldo24Logica` de la app). Aparte del `.tsx` para probarlo.
 */
import { addDays, addMonths } from "../../../../shared-core/src/logic/dates";
import { cicloDe } from "../../worker/lecturas/tarjeta";
import { localeNumeros } from "../i18n";
import type { ContenidoDeCuenta } from "./api";
import { importeValido, parseAmount } from "./importe";

/** El separador decimal de la región de la persona: el punto en Perú o México, la coma en España. */
const decimalDe = (region: string) => new Intl.NumberFormat(region).formatToParts(1.5).find((p) => p.type === "decimal")?.value ?? ".";

/**
 * Un monto sin signo, cero incluido y con dos decimales como mucho. `null`: no se entiende, o se entiende de dos maneras. En
 * Perú «8,000» son ocho mil, pero «8.000» puede ser ocho o el ocho mil de otro país: ahí se pregunta, no se adivina.
 */
export function leerMagnitud(texto: string, region: string = localeNumeros()): number | null {
  const s = texto.normalize("NFKC");
  const dudoso = /(?<![\d.,])[1-9]\d{0,2}([.,])\d{3}(?![\d.,])/.exec(s);
  if (dudoso && dudoso[1] === decimalDe(region)) return null;
  return parseAmount(s) === 0 ? 0 : importeValido(s);
}

/** El límite de una tarjeta. Vacío: sin límite (`null`). */
export function leerLimite(texto: string, region: string = localeNumeros()): number | null | "malo" {
  if (texto.trim() === "") return null;
  return leerMagnitud(texto, region) ?? "malo";
}

/** Lo que se debe al crear una tarjeta: se escribe sin signo y se guarda en negativo. Un «-300» es la misma deuda. */
export function leerDeuda(texto: string): number | null {
  const s = texto.trim().replace(/^[-−]\s*/, "");
  if (s === "") return 0;
  const n = leerMagnitud(s);
  return n === null ? null : n === 0 ? 0 : -n;
}

export type MiembroConSaldo = ContenidoDeCuenta["miembros"][number];

/** Lo escrito en «Tu saldo» para una moneda de la cuenta. */
export interface Correccion {
  texto: string;
  positivo: boolean;
  modo: "ajuste" | "partida";
  fecha: string;
}

/**
 * Como abre: vacío, con el signo del saldo de hoy (sin saldo, positivo) y la forma que la app deja marcada: sin saldo de partida,
 * ponerlo; con él, un registro de ajuste (`initializeBalanceIfNeeded`).
 */
export const correccionVacia = (m: MiembroConSaldo, hoy: string): Correccion => ({ texto: "", positivo: m.saldo >= 0, modo: m.con_partida ? "ajuste" : "partida", fecha: hoy });

/**
 * Lo que se corrige al guardar. Tras cambiar la moneda de la cuenta, lo escrito para ella estaba en la de antes y no vale, salvo
 * que no tuviera ningún registro: entonces se guarda en la nueva, como en la app. Sus líneas no cambian de moneda.
 */
export function porCorregir(miembros: readonly MiembroConSaldo[], correcciones: Readonly<Record<string, Correccion>>, cambiada: string | null): { m: MiembroConSaldo; c: Correccion; plan: PlanDeCorreccion }[] {
  return miembros.flatMap((m) => {
    const c = correcciones[m.id];
    if (!c || (m.id === cambiada && !m.vacia)) return [];
    const plan = planDeCorreccion(m, c);
    return plan !== null && plan !== "malo" && plan.corrige ? [{ m, c, plan }] : [];
  });
}

export interface PlanDeCorreccion {
  objetivo: number;
  /** Lo escrito menos lo que dice Yala. */
  diferencia: number;
  /** El saldo de partida que deja la segunda opción. */
  partida: number;
  /** Desde un céntimo hay algo que corregir. */
  corrige: boolean;
}

const centimos = (n: number) => Math.round(n * 100) / 100;

/** `null`: no se escribió nada, el saldo no se toca. `"malo"`: no se entiende. */
export function planDeCorreccion(m: MiembroConSaldo, c: Correccion): PlanDeCorreccion | null | "malo" {
  if (c.texto.trim() === "") return null;
  const n = leerMagnitud(c.texto);
  if (n === null) return "malo";
  const objetivo = c.positivo || n === 0 ? n : -n;
  const diferencia = centimos(objetivo - m.saldo);
  return { objetivo, diferencia, partida: centimos(m.partida + diferencia), corrige: Math.abs(diferencia) >= 0.005 };
}

// ─── La tarjeta en el formulario (CTA-44) ──────────────────────────────────────────────────────────────────────

/**
 * El próximo día en que Yala avisa del pago, o `null` si no se avisa o no hay día de corte (`nextCreditCardReminderDay`): el primero
 * de hoy en adelante entre el pago abierto y el siguiente, contando también el anterior por si su aviso cae hoy.
 */
export function proximoAviso(corte: number | null, pago: number, diasAntes: number, hoy: string): string | null {
  const ciclo = cicloDe(corte, pago, hoy);
  if (!ciclo) return null;
  return [addMonths(ciclo.pago, -1), ciclo.pago, addMonths(ciclo.pago, 1)].map((mes) => addDays(`${mes.slice(0, 7)}-${String(pago).padStart(2, "0")}`, -diasAntes)).find((d) => d >= hoy) ?? null;
}

/** Cuánto cambió frente al período anterior, en %; `null` si antes no había nada. */
export const variacion = (actual: number, antes: number): number | null => (antes === 0 ? null : ((actual - antes) / Math.abs(antes)) * 100);

/** Si lo de una tarjeta es deuda: un saldo a favor, o cero, no lo es (`PanelAccountCardLogic.amountKind`; CTA-13). */
export const esDeuda = (saldo: number): boolean => saldo <= -0.005;
