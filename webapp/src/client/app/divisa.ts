/**
 * El símbolo de cada divisa, copiado de la app (`CurrencyCode.symbol`, `Yala/Utils/CurrencyUtils.swift`). El navegador escribe
 * «$» para nueve dólares y pesos distintos (CAD, AUD, SGD…) y unas divisas con su código; con esta tabla, 100 dólares
 * canadienses son «C$ 100.00» en los dos sitios (AJU-16). `paridad-nuevo-registro-y-montos` la compara con la de la app.
 */
export const SIMBOLOS: Readonly<Record<string, string>> = {
  PEN: "S/", USD: "$", MXN: "$", COP: "$", BRL: "R$", ARS: "$", CLP: "$", UYU: "$", BOB: "Bs", PYG: "₲", CRC: "₡",
  GTQ: "Q", HNL: "L", NIO: "C$", PAB: "B/.", DOP: "RD$", EUR: "€", GBP: "£", CHF: "Fr.", SEK: "kr", NOK: "kr",
  DKK: "kr", PLN: "zł", CZK: "Kč", HUF: "Ft", RON: "lei", RUB: "₽", UAH: "₴", TRY: "₺", JPY: "¥", CNY: "¥", KRW: "₩",
  INR: "₹", IDR: "Rp", PHP: "₱", THB: "฿", MYR: "RM", SGD: "S$", HKD: "HK$", TWD: "NT$", VND: "₫", AUD: "A$",
  NZD: "NZ$", AED: "د.إ", SAR: "﷼", ILS: "₪", QAR: "﷼", KWD: "د.ك", ZAR: "R", EGP: "E£", NGN: "₦", KES: "KSh",
  MAD: "د.م.", CAD: "C$",
};

/** El símbolo de la app. Lo que no es una de sus divisas va con su código: la app pondría «$», que confunde. */
export function simboloDeDivisa(codigo: string): string {
  const c = codigo.toUpperCase();
  return SIMBOLOS[c] ?? c;
}
