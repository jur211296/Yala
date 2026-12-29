/**
 * Qué cuenta trae puesta «Nuevo registro» y a cuál lleva elegir una moneda: el port de `TransactionAccountPrefillLogic` y de
 * `AmountCurrencyMenuLogic` de la app. Sin textos ni JSX, para probarlo sin navegador.
 */

/** Lo que estas reglas miran de una cuenta. `linea_de`: es una línea de esa tarjeta (una tarjeta con varias divisas). */
export interface CuentaParaElegir {
  id: string;
  divisa: string | null;
  archivada: boolean;
  linea_de?: string;
}

/** El filtro de cuentas de la pantalla desde la que se abre la hoja: las incluidas («Solo X») y las ocultas («Sin X»). */
export interface FiltroDeCuentas {
  solo: readonly string[];
  sin: readonly string[];
}
export const SIN_FILTRO: FiltroDeCuentas = { solo: [], sin: [] };

const pasa = (id: string, f: FiltroDeCuentas) => (f.solo.length === 0 || f.solo.includes(id)) && !f.sin.includes(id);

/**
 * La cuenta de un registro nuevo, en este orden: la del filtro, si es de una sola (una tarjeta con sus líneas cuenta como una);
 * la última usada, si sigue viva y el filtro no la deja fuera; la única que hay; y si no, ninguna. Nunca una al azar.
 * `usadas`: las últimas que se usaron, de la más reciente a la más antigua.
 */
export function cuentaAlAbrir(cuentas: readonly CuentaParaElegir[], filtro: FiltroDeCuentas, usadas: readonly string[]): string {
  const vivas = cuentas.filter((c) => !c.archivada);
  const permitidas = new Set(vivas.filter((c) => pasa(c.id, filtro)).map((c) => c.id));
  const cabezas = new Set(filtro.solo.map((id) => cuentas.find((c) => c.id === id)?.linea_de ?? id));
  if (cabezas.size === 1) {
    const [cabeza] = [...cabezas] as [string];
    // Con solo una línea en el filtro, esa línea y no su tarjeta.
    const una = filtro.solo.length === 1 ? filtro.solo[0]! : cabeza;
    if (permitidas.has(una)) return una;
  }
  const usada = usadas.find((id) => permitidas.has(id));
  if (usada) return usada;
  const elegibles = vivas.filter((c) => !c.linea_de);
  return elegibles.length === 1 && permitidas.has(elegibles[0]!.id) ? elegibles[0]!.id : "";
}

/** El destino de una transferencia: vacío, salvo que haya exactamente dos cuentas; entonces, la otra, si no está oculta. */
export function destinoAlAbrir(cuentas: readonly CuentaParaElegir[], filtro: FiltroDeCuentas, origen: string): string {
  const elegibles = cuentas.filter((c) => !c.archivada && !c.linea_de);
  if (elegibles.length !== 2 || !elegibles.some((c) => c.id === origen)) return "";
  const otra = elegibles.find((c) => c.id !== origen)!.id;
  return filtro.sin.includes(otra) ? "" : otra;
}

/** Las monedas en las que hay alguna cuenta viva: la del formulario primero; el resto, por cuántas tiene y por código. */
export function monedasDeTusCuentas(cuentas: readonly CuentaParaElegir[], actual: string): string[] {
  const n = new Map<string, number>();
  for (const c of cuentas) if (!c.archivada && c.divisa) n.set(c.divisa.toUpperCase(), (n.get(c.divisa.toUpperCase()) ?? 0) + 1);
  return [...n]
    .sort(([a, x], [b, y]) => Number(b === actual) - Number(a === actual) || y - x || (a < b ? -1 : 1))
    .map(([codigo]) => codigo);
}

/**
 * La cuenta a la que lleva elegir `moneda`: la misma si ya está en ella; la línea de su tarjeta en esa moneda; si no, la primera
 * que la tenga. `null`: ninguna cuenta la tiene, y el registro se queda en la elegida.
 */
export function cuentaParaMoneda(cuentas: readonly CuentaParaElegir[], elegida: string, moneda: string): string | null {
  const vivas = cuentas.filter((c) => !c.archivada && c.divisa?.toUpperCase() === moneda.toUpperCase());
  if (vivas.some((c) => c.id === elegida)) return elegida;
  const tarjeta = cuentas.find((c) => c.id === elegida)?.linea_de ?? elegida;
  const linea = tarjeta ? vivas.find((c) => c.id === tarjeta || c.linea_de === tarjeta) : undefined;
  return (linea ?? vivas[0])?.id ?? null;
}

// ─── La última cuenta usada (`LastUsedAccountStore` de la app) ────────────────────────────────────────────────

const ULTIMA = "yala-web-ultima-cuenta";
const almacen = () => (globalThis as unknown as { localStorage?: { getItem(k: string): string | null; setItem(k: string, v: string): void } }).localStorage;

export function ultimaCuenta(): string | null {
  try {
    return almacen()?.getItem(ULTIMA) ?? null;
  } catch {
    // Un navegador que no deja guardar nada: manda el último registro.
    return null;
  }
}

/** Al guardar un registro. En una transferencia, la de origen. */
export function recordarCuenta(id: string): void {
  try {
    almacen()?.setItem(ULTIMA, id);
  } catch {
    // Sin sitio donde guardarla, la próxima vez manda el último registro.
  }
}
