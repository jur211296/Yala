/**
 * Lo que la página del alta (paridad 9/9, `Onboarding.tsx`) calcula sin pintar nada: los tipos de cuenta que ofrece, la
 * divisa que sugiere y cómo lee el saldo que se escribe. Aparte del `.tsx` para poder probarlo sin JSX.
 */
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { lang } from "../i18n";
import { tCuentas } from "../i18n/areas/cuentas";
import { tOnboarding as to } from "../i18n/areas/onboarding";
import { leerMagnitud } from "./cuentaLogica";

const tc = tCuentas;

export const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD).sort();

export const TARJETA = "Tarjeta de crédito";
/** Los tipos del alta, con el valor que guarda la app y qué saldo poner en cada uno. */
export const TIPOS_DEL_ALTA: { valor: string; nombre: string; saldo: string }[] = [
  { valor: "General", nombre: tc.general, saldo: to.saldoGeneral },
  { valor: "Efectivo", nombre: tc.efectivo, saldo: to.saldoEfectivo },
  { valor: "Cuenta corriente", nombre: tc.corriente, saldo: to.saldoCorriente },
  { valor: "Cuenta de ahorros", nombre: tc.ahorros, saldo: to.saldoAhorros },
  { valor: TARJETA, nombre: tc.tarjeta, saldo: to.saldoTarjeta },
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

export interface CuentaEnEdicion {
  nombre: string;
  tipo: string;
  saldo: string;
}
export const CUENTA_NUEVA: CuentaEnEdicion = { nombre: "", tipo: "General", saldo: "" };

/** Los pasos del alta, en el orden de la app. «Solo gastos» pasa por los mismos: su cuenta solo pide el nombre. */
export const PASOS_DEL_ALTA = ["nombre", "para_que", "divisa", "cuentas", "categorias"] as const;
/** Lo que admite el nombre en la app (`ProfileView`). */
export const NOMBRE_MAX = 30;

/** «Gastos · Sol peruano»: el nombre que se propone a la cuenta de «Solo anotar mis gastos». */
export const cuentaDeGastos = (divisa: string): string => `${to.cuentaDeGastos} · ${nombreDivisa(divisa)}`.slice(0, 120);

/** Lo escrito en una cuenta, como se manda: en una tarjeta se escribe lo que se debe, y va en negativo. */
export function cuentaDelAlta(c: CuentaEnEdicion): { nombre: string; tipo: string; saldo: number } {
  const n = leerSaldo(c.saldo) ?? 0;
  return { nombre: c.nombre.trim(), tipo: c.tipo, saldo: c.tipo === TARJETA && n !== 0 ? -Math.abs(n) : n };
}
