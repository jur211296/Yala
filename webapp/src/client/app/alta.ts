/**
 * Lo que la página del alta (paridad 9/9, `Onboarding.tsx`) calcula sin pintar nada: los tipos de cuenta que ofrece, la
 * divisa que sugiere y cómo lee el saldo que se escribe. Aparte del `.tsx` para poder probarlo sin JSX.
 */
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { lang } from "../i18n";
import { tCuentas } from "../i18n/areas/cuentas";
import { leerMagnitud } from "./cuentaLogica";

const tc = tCuentas;

export const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD).sort();

/** Los tipos del alta, con el valor que guarda la app. La tarjeta de crédito se crea después, desde Cuentas. */
export const TIPOS_DEL_ALTA: { valor: string; nombre: string }[] = [
  { valor: "General", nombre: tc.general },
  { valor: "Efectivo", nombre: tc.efectivo },
  { valor: "Cuenta corriente", nombre: tc.corriente },
  { valor: "Cuenta de ahorros", nombre: tc.ahorros },
];

/** La divisa del país del navegador, si la conocemos; si no, dólares. */
const POR_PAIS: Record<string, string> = {
  PE: "PEN", MX: "MXN", AR: "ARS", CL: "CLP", CO: "COP", UY: "UYU", BO: "BOB", PY: "PYG", EC: "USD", VE: "VES", CR: "CRC",
  GT: "GTQ", DO: "DOP", PA: "USD", US: "USD", CA: "CAD", BR: "BRL", GB: "GBP", JP: "JPY", CN: "CNY", PL: "PLN", CH: "CHF",
  ES: "EUR", DE: "EUR", FR: "EUR", IT: "EUR", NL: "EUR", PT: "EUR", BE: "EUR", AT: "EUR", IE: "EUR",
};

export function divisaSugerida(idiomas: readonly string[] = typeof navigator === "undefined" ? [] : navigator.languages): string {
  for (const l of idiomas) {
    try {
      const pais = new Intl.Locale(l).maximize().region;
      const d = pais ? POR_PAIS[pais] : undefined;
      if (d && DIVISAS.includes(d)) return d;
    } catch {
      // Un idioma que el navegador no entiende: el siguiente.
    }
  }
  return "USD";
}

export function nombreDivisa(codigo: string): string {
  try {
    const n = new Intl.DisplayNames([lang()], { type: "currency" }).of(codigo) ?? codigo;
    return n.charAt(0).toLocaleUpperCase(lang()) + n.slice(1);
  } catch {
    return codigo;
  }
}

/**
 * El saldo con el que empieza una cuenta, con su signo: «12,50» → 12.5, «1,500» → 1500, vacío → 0. Un monto que no se entiende
 * de una sola manera, o con más de dos decimales, → `null` (`parseAmount`).
 */
export function leerSaldo(texto: string): number | null {
  const s = texto.trim().replace(/^−/, "-");
  if (s === "" || s === "-") return 0;
  const negativo = s.startsWith("-");
  const n = leerMagnitud(negativo ? s.slice(1) : s);
  if (n === null || n >= 1e13) return null;
  return negativo && n !== 0 ? -n : n;
}
