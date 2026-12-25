/** Importes, días y tiempos en el idioma de la página. */
import { lang, locale, texts } from "../i18n";
import { prefs } from "./preferencias";

const t = texts();

/**
 * Un importe en trozos, para que `Monto` dibuje como la app el símbolo y los decimales más pequeños que el entero.
 * Unidos, son exactamente el texto de `money()`: `signo + antes + entero + decimales + despues`.
 */
export interface MoneyParts {
  signo: string;
  /** Símbolo de la divisa y su espacio, si va delante («S/ », «$»). */
  antes: string;
  /** El entero con sus separadores de miles («55,997»). */
  entero: string;
  /** El separador decimal y los decimales («.65»). */
  decimales: string;
  /** Símbolo de la divisa y su espacio, si va detrás (« €» en alemán). */
  despues: string;
}

/**
 * Con los decimales y el formato que la persona eligió en la app (`prefs()`; de fábrica, dos y el símbolo) y los miles
 * desde cuatro cifras en todos los idiomas, como `CurrencyFormattingHelper` (`minimumGroupingDigits = 1`). Lo que se pinta
 * como cero no lleva signo. El CSV no pasa por aquí: sigue con dos (`csv.ts`).
 */
export function moneyParts(amount: number | null | undefined, currency: string | null | undefined, opts: { sign?: boolean } = {}): MoneyParts | null {
  if (amount == null || !Number.isFinite(amount)) return null;
  const { decimales, formato } = prefs();
  const code = currency && /^[A-Z]{3}$/.test(currency) ? currency : null;
  const abs = Math.abs(amount);
  const cero = Number(abs.toFixed(decimales)) === 0;
  const signo = cero ? "" : amount < 0 ? "−" : opts.sign && amount > 0 ? "+" : "";
  const out: MoneyParts = { signo, antes: "", entero: "", decimales: "", despues: "" };
  // «always»: miles también en «1.000» en español de España o polaco, donde `Intl` agrupa desde cinco cifras. La versión de
  // TypeScript del proyecto aún tipa `useGrouping` como booleano.
  const cifras: Intl.NumberFormatOptions = { minimumFractionDigits: decimales, maximumFractionDigits: decimales, useGrouping: "always" as unknown as boolean };
  try {
    const parts = code
      ? new Intl.NumberFormat(locale(), { style: "currency", currency: code, currencyDisplay: formato === "codigo" ? "code" : "narrowSymbol", ...cifras }).formatToParts(abs)
      : new Intl.NumberFormat(locale(), cifras).formatToParts(abs);
    for (const p of parts) {
      // Como en la app: los soles con «S/» en todos los idiomas (en inglés `Intl` escribe «PEN»); con el código, «PEN».
      const value = p.type === "currency" && code === "PEN" && formato !== "codigo" ? "S/" : p.value;
      if (p.type === "integer" || p.type === "group") out.entero += value;
      else if (p.type === "decimal" || p.type === "fraction") out.decimales += value;
      else if (out.entero === "") out.antes += value;
      else out.despues += value;
    }
    // «S/» o el código pegados a la cifra llevan un espacio, como en la app.
    if (out.antes === "S/" || /^[A-Z]{3}$/.test(out.antes)) out.antes += " ";
  } catch {
    const [entero, fraccion] = abs.toFixed(decimales).split(".");
    out.entero = entero ?? "";
    out.decimales = fraccion ? `.${fraccion}` : "";
    out.despues = code ? ` ${code}` : "";
  }
  return out;
}

export function money(amount: number | null | undefined, currency: string | null | undefined, opts: { sign?: boolean } = {}): string {
  const p = moneyParts(amount, currency, opts);
  if (!p) return "—";
  return p.signo + p.antes + p.entero + p.decimales + p.despues;
}

function localDay(d: Date): string {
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
