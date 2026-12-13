/**
 * ¿Es el mismo pago? El pago de Apple Pay que el teléfono registró (`applepay-pendiente.ts`) contra el movimiento que la
 * IA leyó del correo del banco (2.4, apple-pay-banco-sin-doble-aviso).
 *
 * Reproduce SOLO la parte FUERTE del emparejador de la app, `Yala/App/Logic/InboxMatchLogic.swift` (bandeja sin
 * duplicados, lote 1): lo que allí se une solo. Lo dudoso de allí aquí es «no casa», porque casar significa callar una
 * notificación y lo dudoso no suprime nada. Campo a campo:
 *
 *   - Tipo: gasto con gasto. Un correo de ingreso nunca casa (`kindLevel`).
 *   - Importe: misma moneda dicha en los DOS y ±0,01 (`amountLevel`, rama `bothKnown`). Otra moneda, o una sin decir,
 *     no casa: el servidor no tiene las tasas del día.
 *   - Tiempo (`timeLevel`): el pago tiene hora; el correo, en general, solo el día (`read.ts` pide `YYYY-MM-DD`). Con
 *     solo el día casa si es el del pago o el siguiente, contado en el calendario del teléfono (`utcOffsetMin`). Si la
 *     lectura no trajo fecha cuenta la hora de llegada del correo: ≤ 6 h.
 *   - Comercio (`merchantTokens`, `merchantsLookAlike`): las mismas palabras de ruido y la misma regla, «una palabra
 *     compartida, o una de 4+ letras de uno contenida en el otro». Vacío no resta.
 *   - Tarjeta: si los dos traen los últimos 4 y se contradicen, no casa (`accountLevel`). El servidor no conoce la
 *     cuenta de la app: si falta alguno, no resta.
 *   - Uno a uno: un pendiente casa con UN correo (`confirmado_en`, en `applepay-pendiente.ts`).
 *
 * Para que no se desfase del original hay una tabla de casos compartida,
 * `YalaTests/BankEmail/ApplePayPendienteServidor/casos-emparejador.json`: la corren `test/applepay-pendiente.test.ts`
 * contra este módulo y `ApplePayPendienteEmparejadorTests.swift` contra `InboxMatchLogic`. Si cambias una regla aquí o
 * allí, la tabla se pone roja en el otro lado.
 */

export const STRONG_AMOUNT_TOLERANCE = 0.01;
export const STRONG_TIME_WINDOW_MS = 6 * 3600 * 1000;

/** `InboxMatchLogic.merchantNoise`, palabra por palabra. */
export const MERCHANT_NOISE: ReadonlySet<string> = new Set([
  "sac", "eirl", "srl", "ltda", "inc", "llc", "com", "www", "http", "https",
  "lima", "peru", "per", "compra", "consumo", "pago", "pagos", "pos", "visa", "mastercard", "amex",
  "tarjeta", "debito", "credito", "online", "linea", "the", "del", "los", "las", "con", "por", "para",
]);

/** El pago de Apple Pay, tal como lo guardó el servidor. */
export interface PagoApplePay {
  /** Con signo: gasto negativo. */
  amount: number;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  /** epoch ms del pago. */
  paidAt: number;
  /** Minutos que el huso del teléfono suma a UTC (Lima: -300). */
  utcOffsetMin: number;
}

/** El movimiento leído del correo del banco. */
export interface MovimientoCorreo {
  kind: "expense" | "income" | null;
  /** Lo que leyó la IA (sin signo fiable: manda `kind`). */
  amount: number;
  currency: string | null;
  merchant: string | null;
  last4: string | null;
  /** `YYYY-MM-DD`, o null si el correo no lo dice. */
  date: string | null;
  /** epoch ms en que llegó el correo. */
  receivedAt: number;
}

/** Las palabras que cuentan de un comercio: sin acentos ni mayúsculas, de 3 letras o más, no solo cifras y sin ruido. */
export function merchantTokens(merchant: string | null | undefined): string[] {
  if (!merchant) return [];
  const folded = merchant.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
  return folded
    .split(/[^\p{L}\p{N}]+/u)
    .filter((word) => [...word].length >= 3 && !/^\p{N}+$/u.test(word) && !MERCHANT_NOISE.has(word));
}

/** «Wong» en «WONGSUPERMERCADO», «uber» en «DLC*UBER». Vacío no resta. */
export function merchantsLookAlike(a: string | null | undefined, b: string | null | undefined): boolean {
  const first = merchantTokens(a);
  const second = merchantTokens(b);
  if (first.length === 0 || second.length === 0) return true;
  const set = new Set(first);
  if (second.some((w) => set.has(w))) return true;
  const joinedFirst = first.join("");
  const joinedSecond = second.join("");
  return (
    first.some((w) => [...w].length >= 4 && joinedSecond.includes(w)) ||
    second.some((w) => [...w].length >= 4 && joinedFirst.includes(w))
  );
}

/** Los últimos 4 de lo que diga la fuente («****1234», «1234»), o null si no hay 4 cifras. */
export function normalizedLast4(value: string | null | undefined): string | null {
  if (!value) return null;
  const digits = [...value].filter((ch) => /\p{N}/u.test(ch)).join("");
  return [...digits].length >= 4 ? [...digits].slice(-4).join("") : null;
}

/** El día `YYYY-MM-DD` de un instante en el calendario de un huso (minutos sobre UTC). */
export function localDay(epochMs: number, utcOffsetMin: number): string {
  return new Date(epochMs + utcOffsetMin * 60_000).toISOString().slice(0, 10);
}

const ISO_DAY = /^(\d{4})-(\d{2})-(\d{2})$/;

/** Días de `from` a `to` (`YYYY-MM-DD`), con signo; null si alguno no es un día. */
export function dayDifference(from: string, to: string): number | null {
  const a = ISO_DAY.exec(from);
  const b = ISO_DAY.exec(to);
  if (!a || !b) return null;
  const ms = Date.UTC(+b[1], +b[2] - 1, +b[3]) - Date.UTC(+a[1], +a[2] - 1, +a[3]);
  return Math.round(ms / 86_400_000);
}

/**
 * La distancia en el tiempo si casan fuerte, o null si no. Sirve para elegir entre varios pagos el más cercano (los
 * días sin hora cuentan enteros, como `timeGap` en el original).
 */
export function strongTimeGap(pago: PagoApplePay, mov: MovimientoCorreo): number | null {
  if (mov.date && ISO_DAY.test(mov.date)) {
    const days = dayDifference(localDay(pago.paidAt, pago.utcOffsetMin), mov.date);
    if (days === 0 || days === 1) return days * 86_400_000;
    return null;
  }
  const gap = Math.abs(mov.receivedAt - pago.paidAt);
  return gap <= STRONG_TIME_WINDOW_MS ? gap : null;
}

/** ¿Es el mismo pago, con la regla fuerte? */
export function esMismoPago(pago: PagoApplePay, mov: MovimientoCorreo): boolean {
  return motivoNoCasa(pago, mov) === null;
}

/** Por qué no casan (para las pruebas y la tabla compartida), o null si casan. */
export function motivoNoCasa(
  pago: PagoApplePay,
  mov: MovimientoCorreo,
): "tipo" | "importe" | "moneda" | "tiempo" | "comercio" | "tarjeta" | null {
  // Tipo: el correo dice gasto y el pago es un gasto. Un ingreso (o un correo que no dice qué es) nunca casa.
  if (mov.kind !== "expense" || !(pago.amount < 0) || !(mov.amount !== 0)) return "tipo";
  // Importe: misma moneda dicha en los dos, ±0,01.
  const from = pago.currency?.toUpperCase() ?? null;
  const to = mov.currency?.toUpperCase() ?? null;
  if (from === null || to === null || from !== to) return "moneda";
  if (Math.abs(Math.abs(pago.amount) - Math.abs(mov.amount)) > STRONG_AMOUNT_TOLERANCE + 1e-9) return "importe";
  if (strongTimeGap(pago, mov) === null) return "tiempo";
  if (!merchantsLookAlike(pago.merchant, mov.merchant)) return "comercio";
  const a = normalizedLast4(pago.last4);
  const b = normalizedLast4(mov.last4);
  if (a !== null && b !== null && a !== b) return "tarjeta";
  return null;
}
