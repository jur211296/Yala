/** Importes, días y tiempos en el idioma de la página. */
import { lang, locale, localeNumeros, texts } from "../i18n";
import { simboloDeDivisa } from "./divisa";
import { prefs } from "./preferencias";

const t = texts();

/**
 * Un importe en trozos, para que `Monto` dibuje como la app el símbolo y los decimales más pequeños que el entero.
 * Unidos, son exactamente el texto de `money()`: `antes + signo + entero + decimales`.
 */
export interface MoneyParts {
  /** Símbolo de la divisa y su espacio, que no se parte entre dos líneas («S/ », «€ »). Vacío sin divisa. */
  antes: string;
  /** Va entre el símbolo y la cifra, como en la app: «S/ -20.00». */
  signo: string;
  /** El entero con sus separadores de miles («55,997»). */
  entero: string;
  /** El separador decimal y los decimales («.65»). */
  decimales: string;
}

export interface OpcionesDeMonto {
  /** «+» delante de los positivos (los negativos llevan «-» siempre). */
  sign?: boolean;
  /**
   * Dos decimales siempre, elija lo que elija la persona (`forceFullPrecision` de la app). Para una operación concreta: un
   * registro, un gasto de grupo, una cuota, un pago. Los totales y las gráficas siguen lo elegido (AJU-02).
   */
  completa?: boolean;
}

/**
 * La forma de la app (`CurrencyFormattingHelper`), en todos los idiomas: símbolo, espacio, signo y cifra. Con los decimales y
 * el formato que la persona eligió en la app (`prefs()`; de fábrica, dos y el símbolo), los separadores de la región del
 * navegador y los miles desde cuatro cifras (`minimumGroupingDigits = 1`). Lo que se pinta como cero no lleva signo. El CSV
 * no pasa por aquí: sigue con dos (`csv.ts`).
 */
export function moneyParts(amount: number | null | undefined, currency: string | null | undefined, opts: OpcionesDeMonto = {}): MoneyParts | null {
  if (amount == null || !Number.isFinite(amount)) return null;
  const { decimales: elegidos, formato } = prefs();
  const decimales = opts.completa ? 2 : elegidos;
  const code = currency && /^[A-Z]{3}$/.test(currency) ? currency : null;
  const out: MoneyParts = {
    antes: code ? `${formato === "codigo" ? code : simboloDeDivisa(code)}\u00a0` : "",
    signo: "",
    entero: "",
    decimales: "",
  };
  // «always»: miles también en «1.000» en español de España o polaco, donde `Intl` agrupa desde cinco cifras. La versión de
  // TypeScript del proyecto no tipa ninguna de las dos opciones.
  // `halfEven`: el redondeo de `NumberFormatter`, el de la app.
  const cifras = { minimumFractionDigits: decimales, maximumFractionDigits: decimales, useGrouping: "always", roundingMode: "halfEven" } as unknown as Intl.NumberFormatOptions;
  for (const p of new Intl.NumberFormat(localeNumeros(), cifras).formatToParts(Math.abs(amount))) {
    if (p.type === "decimal" || p.type === "fraction") out.decimales += p.value;
    else out.entero += p.value;
  }
  const cero = !/[1-9]/.test(out.entero + out.decimales);
  out.signo = cero ? "" : amount < 0 ? "-" : opts.sign ? "+" : "";
  return out;
}

export function money(amount: number | null | undefined, currency: string | null | undefined, opts: OpcionesDeMonto = {}): string {
  const p = moneyParts(amount, currency, opts);
  if (!p) return "—";
  return p.antes + p.signo + p.entero + p.decimales;
}

/** `money()` con sus dos decimales siempre: para una operación concreta, no para un total (`OpcionesDeMonto.completa`). */
export function moneyCompleto(amount: number | null | undefined, currency: string | null | undefined, opts: OpcionesDeMonto = {}): string {
  return money(amount, currency, { ...opts, completa: true });
}

/**
 * La cifra corta de un eje, como la app (`YalaFormatter.axisK`): «850», «1.5K», «12K», siempre con punto, en todos los
 * idiomas (AJU-47). `paso`: lo que hay entre marca y marca, para que dos no digan lo mismo; sin él, un decimal en los miles y en lo
 * que no llega a 10.
 */
export function cifraDeEje(valor: number, paso?: number): string {
  const abs = Math.abs(valor);
  const escala = abs >= 1_000 ? 1_000 : 1;
  let decimales = escala > 1 || abs < 10 ? 1 : 0;
  if (paso !== undefined && paso > 0) {
    const p = paso / escala;
    decimales = 0;
    while (decimales < 3 && Math.abs(Number(p.toFixed(decimales)) - p) > 1e-9) decimales += 1;
  }
  const cifra = String(Number((abs / escala).toFixed(decimales)));
  return `${valor < 0 && cifra !== "0" ? "-" : ""}${cifra}${escala > 1 ? "K" : ""}`;
}

export function localDay(d: Date): string {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

export function todayKey(): string {
  return localDay(new Date());
}

/** El instante que se guarda: hoy, ahora; otro día, a mediodía local (no cambia de día en ningún huso cercano).
 *  «Ahora» va en segundos justos: un período acaba a las 23:59:59.0 y lo de después no caía en ninguno (YAL-747). */
export function instantFor(day: string): string {
  if (day === todayKey()) return new Date(Math.floor(Date.now() / 1000) * 1000).toISOString();
  return new Date(`${day}T12:00:00`).toISOString();
}

/** «Hoy», «Ayer» o «lunes 10 de noviembre» para un día `YYYY-MM-DD`. */
export function dayLabel(day: string | null): string {
  if (!day) return "";
  const today = new Date();
  const yesterday = new Date(today.getTime() - 86_400_000);
  if (day === localDay(today)) return t.app.hoy;
  if (day === localDay(yesterday)) return t.app.ayer;
  const [y, m, d] = day.split("-").map(Number);
  const date = new Date(y!, (m ?? 1) - 1, d ?? 1);
  const sameYear = date.getFullYear() === today.getFullYear();
  return new Intl.DateTimeFormat(locale(), { weekday: "long", day: "numeric", month: "long", ...(sameYear ? {} : { year: "numeric" }) }).format(date);
}

/**
 * El día en la cabecera de la lista de Registros, también hoy y ayer: «vie, 17 oct» y, de otro año, «vie, 4 jul 2025». Es la forma
 * de la app (`RecordDateSectionView`, plantillas `EEEdMMM` y `EEEdMMMy`). `hoy`: el día de la persona, que decide el año.
 */
export function diaDeLista(day: string | null, hoy: string = todayKey()): string {
  if (!day) return "";
  const [y, m, d] = day.split("-").map(Number) as [number, number, number];
  const conAnio = day.slice(0, 4) !== hoy.slice(0, 4);
  return new Intl.DateTimeFormat(locale(), { weekday: "short", day: "numeric", month: "short", timeZone: "UTC", ...(conAnio ? { year: "numeric" } : {}) }).format(new Date(Date.UTC(y, m - 1, d)));
}

export function shortDate(iso: string | null): string {
  if (!iso) return "";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "";
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short" }).format(d);
}

/** «ahora», «hace 3 días». `seconds`: epoch en segundos. */
export function ago(seconds: number): string {
  const diff = Math.max(0, Date.now() / 1000 - seconds);
  if (diff < 120) return t.app.ahora;
  const rtf = new Intl.RelativeTimeFormat(lang(), { numeric: "always", style: "long" });
  const units: [Intl.RelativeTimeFormatUnit, number][] = [
    ["day", 86_400],
    ["hour", 3_600],
    ["minute", 60],
  ];
  for (const [unit, size] of units) {
    if (diff >= size) return rtf.format(-Math.floor(diff / size), unit);
  }
  return t.app.ahora;
}

/** Inicial y color de una categoría, estables por nombre (la app los guarda, pero no viajan a la nube todavía). */
const PALETTE = ["#d97706", "#0891b2", "#6063f1", "#db2777", "#64748b", "#0f7a80", "#e11d48", "#15803d", "#7c3aed", "#b45309"];
export function badge(name: string | null | undefined): { letter: string; color: string } {
  const n = (name ?? "").trim();
  if (!n) return { letter: "·", color: "#8e8e98" };
  let h = 0;
  for (const ch of n) h = (h * 31 + ch.codePointAt(0)!) >>> 0;
  return { letter: [...n][0]!.toLocaleUpperCase(locale()), color: PALETTE[h % PALETTE.length]! };
}

const ACCOUNT_COLORS = ["#1f4fbf", "#0a7a55", "#0b3d91", "#6e2bd9", "#5f5f6c", "#a1356a", "#00727d", "#8a4b08"];
export function accountColor(i: number): string {
  return ACCOUNT_COLORS[i % ACCOUNT_COLORS.length]!;
}

/** El núcleo llama «(sin nombre)» a lo que no tiene nombre (presupuestos, pagos): en la página va en su idioma. */
export function named(name: string | null | undefined): string {
  return !name || name === "(sin nombre)" ? t.grp.sinNombre : name;
}
