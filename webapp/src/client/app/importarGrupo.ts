/**
 * Traer un grupo de Splitwise o Tricount desde su CSV (GRU-19): el port de `Yala/App/Logic/ImportarGrupo/`, con sus mismos casos
 * (`test/paridad3-grupos-administrar/importar.test.ts`). Todo se lee en el navegador: el archivo no se sube.
 *
 * Se traen SALDOS, no los gastos uno a uno: cuánto le deben o debe cada persona en cada moneda, y de ahí el mínimo de «X le debe a
 * Y» que se apuntan como saldos iniciales. Cada uno espera a que sus dos personas estén en el grupo.
 *
 * Los importes se suman en millonésimas enteras, para no arrastrar errores de coma flotante, y se cierran en céntimos.
 */
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";

export type OtraApp = "splitwise" | "tricount";

export interface GrupoImportado {
  origen: OtraApp;
  /** Del nombre del archivo; `null` si no dice nada. */
  nombre: string | null;
  personas: string[];
  gastos: number;
  pagos: number;
  /** `AAAA-MM-DD`. */
  desde: string | null;
  hasta: string | null;
  /** Moneda → persona → céntimos. Positivo: le deben. Cada moneda suma cero. */
  saldos: Record<string, Record<string, number>>;
}

export type FalloDeImportar =
  | { tipo: "formato" }
  | { tipo: "vacio" }
  | { tipo: "moneda"; moneda: string }
  | { tipo: "monto"; fila: number }
  | { tipo: "fila"; fila: number }
  | { tipo: "saldos"; moneda: string }
  | { tipo: "archivo" };
export class ErrorDeImportar extends Error {
  constructor(readonly fallo: FalloDeImportar) {
    super(`importar: ${fallo.tipo}`);
  }
}
const falla = (f: FalloDeImportar): never => {
  throw new ErrorDeImportar(f);
};

// ─── El CSV ───────────────────────────────────────────────────────────────────────────────────────────────────

/** El separador que más aparece fuera de comillas en la primera línea con alguno. */
function separadorDe(texto: string): string {
  const cuenta: Record<string, number> = { ",": 0, ";": 0, "\t": 0 };
  let comillas = false;
  for (const c of texto) {
    if (c === '"') comillas = !comillas;
    else if (comillas) continue;
    else if (c === "\n" || c === "\r") {
      if (Object.values(cuenta).some((n) => n > 0)) break;
    } else if (c in cuenta) cuenta[c]! += 1;
  }
  return Object.entries(cuenta).reduce((a, b) => (b[1] > a[1] ? b : a))[0];
}

/** Las filas: comillas, comillas dobles escapadas y saltos de línea dentro de un campo. */
export function filasDelCsv(entrada: string): string[][] {
  const texto = entrada.replace(/^\uFEFF/, "").replace(/\r\n?/g, "\n");
  const sep = separadorDe(texto);
  const filas: string[][] = [];
  let fila: string[] = [];
  let campo = "";
  let comillas = false;
  for (let i = 0; i < texto.length; i++) {
    const c = texto[i]!;
    if (comillas) {
      if (c !== '"') campo += c;
      else if (texto[i + 1] === '"') {
        campo += '"';
        i++;
      } else comillas = false;
    } else if (c === '"') comillas = true;
    else if (c === sep) {
      fila.push(campo);
      campo = "";
    } else if (c === "\n") {
      filas.push([...fila, campo]);
      fila = [];
      campo = "";
    } else campo += c;
  }
  if (campo !== "" || fila.length > 0) filas.push([...fila, campo]);
  return filas.map((f) => f.map((x) => x.trim()));
}

const enBlanco = (fila: readonly string[]) => fila.every((c) => c === "");

/** Una cabecera o un nombre, sin mayúsculas, tildes ni espacios de sobra. */
export const clave = (texto: string): string =>
  texto
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .trim()
    .split(/ +/)
    .join(" ");

// ─── Los importes y las fechas ────────────────────────────────────────────────────────────────────────────────

const MILLON = 1_000_000;

/**
 * Un importe como lo escriben los exports («-15.00», «1,234.56», «1.234,56», «12,5», «(3.00)», «S/. 20»), en millonésimas.
 * `null` si no se lee. Vacío no es cero: lo decide quien llama.
 */
export function importeDe(crudo: string): number | null {
  let t = crudo.trim();
  let negativo = false;
  if (/^\(.*\)$/s.test(t)) {
    negativo = true;
    t = t.slice(1, -1);
  }
  const primera = t.search(/[0-9]/);
  if (primera < 0) return null;
  // Lo de antes de la primera cifra es símbolo o signo: «S/. 20» no es «.20».
  if (t.slice(0, primera).includes("-")) negativo = !negativo;
  t = t.slice(primera).replace(/[^0-9.,+-]/g, "");
  if (t.endsWith("-")) {
    negativo = !negativo;
    t = t.slice(0, -1);
  }
  if (t === "" || /[+-]/.test(t)) return null;
  const punto = t.lastIndexOf(".");
  const coma = t.lastIndexOf(",");
  if (punto >= 0 && coma >= 0) t = punto > coma ? t.replaceAll(",", "") : t.replaceAll(".", "").replace(",", ".");
  // Una sola coma con una o dos cifras detrás es decimal («12,5»); si no, de miles («1,234»).
  else if (coma >= 0) t = /^\d*,\d{1,2}$/.test(t) ? t.replace(",", ".") : t.replaceAll(",", "");
  // Varios puntos son de miles. Uno solo es decimal: así escriben Splitwise y Tricount.
  else if (punto >= 0 && t.indexOf(".") !== punto) t = t.replaceAll(".", "");
  if (!/^\d*\.?\d*$/.test(t) || !/\d/.test(t)) return null;
  const v = Math.round(Number(t) * MILLON);
  return Number.isSafeInteger(v) ? (negativo && v !== 0 ? -v : v) : null;
}

/** De millonésimas a céntimos, la mitad hacia fuera (`NSDecimalRound .plain`). */
const aCentimos = (v: number): number => Math.sign(v) * Math.round(Math.abs(v) / 10_000) || 0;

/** El día de una fila, solo para enseñar entre qué fechas van. */
function diaDe(crudo: string): string | null {
  const t = crudo.trim();
  const iso = /^(\d{4})-(\d{1,2})-(\d{1,2})(?:$|[T ])/.exec(t);
  const dma = /^(\d{1,2})([./-])(\d{1,2})\2(\d{4})(?:$| )/.exec(t);
  if (!iso && !dma) return null;
  let [a, m, d] = iso ? [Number(iso[1]), Number(iso[2]), Number(iso[3])] : [Number(dma![4]), Number(dma![3]), Number(dma![1])];
  // «03/25/2026» no puede ser día/mes.
  if (!iso && m > 12 && dma![2] === "/") [m, d] = [d, m];
  const f = new Date(Date.UTC(a, m - 1, d));
  return f.getUTCMonth() === m - 1 && f.getUTCDate() === d ? f.toISOString().slice(0, 10) : null;
}

// ─── Las monedas ──────────────────────────────────────────────────────────────────────────────────────────────

/** Los otros nombres de cada moneda en la app (`CurrencyCode.aliases`); si uno se repite, manda la primera. */
const ALIAS: Record<string, string[]> = {
  PEN: ["SOL", "SOLES", "S/", "S/."],
  USD: ["US$", "US DOLLAR", "$", "$USD", "USD$", "DOLLAR", "DOLAR"],
  MXN: ["MX$", "PESO MEXICANO", "PESOS MEXICANOS"],
  COP: ["CO$", "PESO COLOMBIANO", "PESOS COLOMBIANOS"],
  BRL: ["R$", "REAL", "REAIS", "REALES"],
  ARS: ["AR$", "PESO ARGENTINO", "PESOS ARGENTINOS"],
  CLP: ["CL$", "PESO CHILENO", "PESOS CHILENOS"],
  UYU: ["UY$", "PESO URUGUAYO", "PESOS URUGUAYOS"],
  BOB: ["BS", "BS.", "BOLIVIANO", "BOLIVIANOS"],
  PYG: ["₲", "GUARANI", "GUARANIES"],
  CRC: ["₡", "COLON", "COLONES", "COLON COSTARRICENSE"],
  GTQ: ["Q", "QUETZAL", "QUETZALES"],
  HNL: ["L", "LEMPIRA", "LEMPIRAS"],
  NIO: ["C$", "CORDOBA", "CORDOBAS"],
  PAB: ["B/.", "BALBOA", "BALBOAS"],
  DOP: ["RD$", "PESO DOMINICANO", "PESOS DOMINICANOS"],
  EUR: ["€", "EURO", "EUROS"],
  GBP: ["£", "POUND", "POUNDS", "LIBRA", "LIBRAS"],
  CHF: ["FR.", "FRANC", "FRANCS", "FRANCO SUIZO"],
  SEK: ["KR", "KRONA", "KRONOR", "CORONA SUECA"],
  NOK: ["KRONE", "KRONER", "CORONA NORUEGA"],
  DKK: ["CORONA DANESA"],
  PLN: ["ZŁ", "ZLOTY", "ZLOTYS", "ZLOTY POLACO"],
  CZK: ["KČ", "KORUNA", "KORUNY", "CORONA CHECA"],
  HUF: ["FT", "FORINT", "FORINTS", "FLORIN HUNGARO"],
  RON: ["LEI", "LEU", "LEU RUMANO"],
  RUB: ["₽", "RUBLE", "RUBLES", "RUBLO", "RUBLOS"],
  UAH: ["₴", "HRYVNIA", "HRYVNIAS", "GRIVNA"],
  TRY: ["₺", "LIRA", "LIRAS", "LIRA TURCA"],
  JPY: ["¥", "YEN", "YENES"],
  CNY: ["YUAN", "RENMINBI", "RMB"],
  KRW: ["₩", "WON", "WONES"],
  INR: ["₹", "RUPEE", "RUPEES", "RUPIA", "RUPIAS"],
  IDR: ["RP", "RUPIAH", "RUPIA INDONESIA"],
  PHP: ["₱", "PESO FILIPINO", "PESOS FILIPINOS"],
  THB: ["฿", "BAHT", "BAHTS"],
  MYR: ["RM", "RINGGIT", "RINGGITS"],
  SGD: ["S$", "DOLAR SINGAPUR"],
  HKD: ["HK$", "DOLAR HONG KONG"],
  TWD: ["NT$", "NUEVO DOLAR TAIWANES"],
  VND: ["₫", "DONG", "DONGS"],
  AUD: ["A$", "DOLAR AUSTRALIANO"],
  NZD: ["NZ$", "DOLAR NEOZELANDES"],
  AED: ["د.إ", "DIRHAM", "DIRHAMS", "DIRHAM EMIRATOS"],
  SAR: ["﷼", "RIYAL", "RIYALS", "RIYAL SAUDI"],
  ILS: ["₪", "SHEKEL", "SHEKELS", "SHEQUEL"],
  QAR: ["RIYAL QATARI"],
  KWD: ["د.ك", "DINAR", "DINARS", "DINAR KUWAITI"],
  ZAR: ["R", "RAND", "RANDS"],
  EGP: ["E£", "LIBRA EGIPCIA", "LIBRAS EGIPCIAS"],
  NGN: ["₦", "NAIRA", "NAIRAS"],
  KES: ["KSH", "SHILLING", "SHILLINGS", "CHELIN KENIANO"],
  MAD: ["د.م.", "DIRHAM MARROQUI", "DIRHAMS MARROQUIES"],
  CAD: ["DOLAR CANADIENSE", "DOLARES CANADIENSES"],
};
const POR_ALIAS = new Map(Object.entries(ALIAS).flatMap(([codigo, nombres]) => nombres.map((n) => [n, codigo] as const)));

function monedaConocida(crudo: string): string | null {
  const t = crudo.trim().toUpperCase();
  return Object.hasOwn(STATIC_RATES_PER_USD, t) ? t : (POR_ALIAS.get(t) ?? null);
}
const monedaDe = (crudo: string): string => monedaConocida(crudo) ?? falla({ tipo: "moneda", moneda: crudo.trim() });

// ─── Las sumas ────────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que se va sumando al leer las filas. */
class Cuenta {
  readonly crudo = new Map<string, Map<string, number>>();
  gastos = 0;
  pagos = 0;
  desde: string | null = null;
  hasta: string | null = null;

  sumar(moneda: string, persona: string, valor: number) {
    const m = this.crudo.get(moneda) ?? new Map<string, number>();
    this.crudo.set(moneda, m.set(persona, (m.get(persona) ?? 0) + valor));
  }
  dia(crudo: string) {
    const d = diaDe(crudo);
    if (!d) return;
    if (this.desde === null || d < this.desde) this.desde = d;
    if (this.hasta === null || d > this.hasta) this.hasta = d;
  }
  cerrar(origen: OtraApp, nombre: string | null, personas: string[]): GrupoImportado {
    if (this.gastos + this.pagos === 0) falla({ tipo: "vacio" });
    const saldos = cerrarSaldos(new Map([...this.crudo].map(([k, m]) => [k, new Map(personas.map((p) => [p, m.get(p) ?? 0]))])));
    return { origen, nombre, personas, gastos: this.gastos, pagos: this.pagos, desde: this.desde, hasta: this.hasta, saldos };
  }
}

/**
 * Los saldos en céntimos, comprobando que cada moneda sume cero. Lo que deja el redondeo (un céntimo por persona como mucho) lo
 * absorbe quien tiene el saldo mayor; más que eso es un export que no cuadra.
 */
export function cerrarSaldos(crudo: ReadonlyMap<string, ReadonlyMap<string, number>>): Record<string, Record<string, number>> {
  const out: Record<string, Record<string, number>> = {};
  for (const [moneda, personas] of crudo) {
    const filas = [...personas].map(([p, v]) => [p, aCentimos(v)] as [string, number]);
    const resto = filas.reduce((n, [, v]) => n + v, 0);
    if (resto !== 0) {
      if (Math.abs(resto) > Math.max(1, filas.length)) falla({ tipo: "saldos", moneda });
      const mayor = filas.reduce((a, b) => (Math.abs(b[1]) > Math.abs(a[1]) || (Math.abs(b[1]) === Math.abs(a[1]) && b[0] < a[0]) ? b : a));
      mayor[1] -= resto;
    }
    out[moneda] = Object.fromEntries(filas);
  }
  return out;
}

/** Dos personas con el mismo nombre son dos: «Carlos» y «Carlos (2)». */
function distintas(nombres: readonly string[]): string[] {
  const vistas = new Map<string, number>();
  return nombres.map((n) => {
    const k = (vistas.get(n) ?? 0) + 1;
    vistas.set(n, k);
    return k === 1 ? n : `${n} (${k})`;
  });
}

const busca = (claves: readonly string[], lista: readonly string[]) => claves.findIndex((k) => lista.includes(k));

// ─── Splitwise ────────────────────────────────────────────────────────────────────────────────────────────────

const SW = {
  fecha: ["date", "fecha", "data", "datum", "date et heure"],
  descripcion: ["description", "descripcion", "descricao", "beschreibung", "descrizione", "omschrijving"],
  categoria: ["category", "categoria", "categorie", "kategorie"],
  costo: ["cost", "costo", "coste", "custo", "cout", "kosten", "betrag", "importe", "monto", "valor", "bedrag"],
  moneda: ["currency", "moneda", "divisa", "moeda", "devise", "wahrung", "valuta", "munt"],
  total: ["total balance", "saldo total", "balance total", "solde total", "gesamtsaldo", "saldo totale", "totaal saldo"],
  pago: ["payment", "pago", "pagamento", "paiement", "zahlung", "betaling"],
};

/** Una columna por persona con lo que puso menos lo que le tocaba. `null` si no es de Splitwise. */
function leerSplitwise(filas: readonly string[][], nombre: string | null): GrupoImportado | null {
  const inicio = filas.findIndex((f) => {
    const k = f.map(clave);
    const moneda = busca(k, SW.moneda);
    return moneda >= 0 && moneda < k.length - 1 && busca(k, SW.fecha) >= 0 && busca(k, SW.costo) >= 0 && busca(k, TC.pago) < 0;
  });
  if (inicio < 0) return null;
  const original = filas[inicio]!;
  const k = original.map(clave);
  const col = { fecha: busca(k, SW.fecha), descripcion: busca(k, SW.descripcion), categoria: busca(k, SW.categoria), costo: busca(k, SW.costo), moneda: busca(k, SW.moneda) };
  const suyas = original.flatMap((c, i) => (i > col.moneda && c !== "" ? [i] : []));
  if (suyas.length === 0) return null;
  const personas = distintas(suyas.map((i) => original[i]!));
  const cuenta = new Cuenta();
  filas.forEach((fila, i) => {
    if (i <= inicio || enBlanco(fila)) return;
    const celda = (c: number) => fila[c] ?? "";
    // El total no lleva costo; un gasto o un pago, siempre.
    if (SW.total.includes(clave(celda(col.descripcion))) || celda(col.costo) === "") return;
    const moneda = monedaDe(celda(col.moneda));
    let suma = 0;
    suyas.forEach((c, j) => {
      const v = celda(c) === "" ? 0 : (importeDe(celda(c)) ?? falla({ tipo: "monto", fila: i + 1 }));
      suma += v;
      cuenta.sumar(moneda, personas[j]!, v);
    });
    if (Math.abs(suma) > suyas.length * 10_000) falla({ tipo: "fila", fila: i + 1 });
    if (SW.pago.includes(clave(celda(col.categoria)))) cuenta.pagos++;
    else cuenta.gastos++;
    cuenta.dia(celda(col.fecha));
  });
  return cuenta.cerrar("splitwise", nombre, personas);
}

// ─── Tricount ─────────────────────────────────────────────────────────────────────────────────────────────────

const TC = {
  pago: ["paid by", "paye par", "pagado por", "pago por", "pagato da", "bezahlt von", "betaald door", "payer"],
  importe: ["amount", "montant", "importe", "monto", "valor", "betrag", "importo", "bedrag"],
  moneda: ["currency", "devise", "moneda", "divisa", "moeda", "wahrung", "valuta", "munt"],
  importeEn: ["amount in ", "montant en ", "importe en ", "monto en ", "valor em "],
  fecha: ["date", "date & time", "date and time", "fecha", "datum", "data", "date et heure", "fecha y hora"],
  tipo: ["transaction type", "type", "tipo", "typ", "type de transaction"],
  parteLocal: ["local share "],
  parte: ["paid for ", "impacted to ", "impacte a ", "pagado para ", "pago para ", "pour ", "share ", "part de "],
  ignora: ["share ratio ", "allocation type "],
  lista: ["paid for", "impacted to", "for whom", "impacte a", "pagado para", "participants", "participantes", "for"],
  transferencia: ["transfer", "reimburse", "refund", "balance", "transfert", "rembourse", "transferencia", "reembolso", "erstattung", "uberweisung"],
  ingreso: ["income", "ingreso", "revenu", "entrata", "einnahme", "receita"],
};
const prefijo = (k: string, lista: readonly string[]) => lista.find((p) => k.startsWith(p));

/** El reparto a partes iguales, con el céntimo que sobra para los primeros. */
function iguales(total: number, nombres: readonly string[]): [string, number][] {
  const c = aCentimos(total);
  const base = Math.floor(c / nombres.length);
  const sobra = c - base * nombres.length;
  return nombres.map((n, i) => [n, (base + (i < sobra ? 1 : 0)) * 10_000]);
}

/** Quién pagó, cuánto y la parte de cada uno, en una columna por persona o en una lista de nombres. `null` si no es de Tricount. */
function leerTricount(filas: readonly string[][], nombre: string | null): GrupoImportado | null {
  const inicio = filas.findIndex((f) => busca(f.map(clave), TC.pago) >= 0);
  if (inicio < 0) return null;
  const original = filas[inicio]!;
  const k = original.map(clave);
  const col = { pago: busca(k, TC.pago), importe: busca(k, TC.importe), moneda: busca(k, TC.moneda), fecha: busca(k, TC.fecha), tipo: busca(k, TC.tipo), lista: busca(k, TC.lista), importeEn: k.findIndex((x) => prefijo(x, TC.importeEn)) };
  if (col.importe < 0 && col.importeEn < 0) return null;
  // «Amount in default currency» no nombra la moneda.
  const propia = col.importeEn >= 0 ? monedaConocida(original[col.importeEn]!.slice(prefijo(k[col.importeEn]!, TC.importeEn)!.length)) : null;
  let partes: { persona: string; columna: number; local: boolean }[] = [];
  k.forEach((x, i) => {
    if (prefijo(x, TC.ignora)) return;
    const local = prefijo(x, TC.parteLocal);
    const p = local ?? prefijo(x, TC.parte);
    const persona = p ? original[i]!.slice(p.length).trim() : "";
    if (!persona) return;
    if (local) partes = partes.filter((y) => y.persona !== persona);
    else if (partes.some((y) => y.persona === persona && y.local)) return;
    partes.push({ persona, columna: i, local: !!local });
  });
  if (partes.length === 0 && col.lista < 0) return null;

  const personas = [...new Set(partes.map((p) => p.persona))];
  const anotar = (p: string) => void (personas.includes(p) || personas.push(p));
  const cuenta = new Cuenta();
  filas.forEach((fila, i) => {
    if (i <= inicio || enBlanco(fila)) return;
    const celda = (c: number) => (c < 0 ? "" : (fila[c] ?? ""));
    const paga = celda(col.pago);
    const texto = celda(col.importe >= 0 ? col.importe : col.importeEn);
    if (paga === "" && texto === "") return;
    const conSigno = (paga === "" ? null : importeDe(texto)) ?? falla({ tipo: "monto", fila: i + 1 });
    if (conSigno === 0) return;
    let importe = Math.abs(conSigno);
    let moneda = celda(col.moneda) !== "" ? monedaDe(celda(col.moneda)) : (propia ?? falla({ tipo: "moneda", moneda: "" }));
    const tipo = clave(celda(col.tipo));
    // Un importe negativo y un ingreso van al revés: quien «pagó» recibe.
    const sentido = conSigno < 0 !== TC.ingreso.some((x) => tipo.includes(x)) ? -1 : 1;

    let suyas: [string, number][] = [];
    if (partes.length > 0) {
      for (const p of partes) {
        if (celda(p.columna) === "") continue;
        const v = importeDe(celda(p.columna)) ?? falla({ tipo: "monto", fila: i + 1 });
        if (v !== 0) suyas.push([p.persona, Math.abs(v)]);
      }
      const suma = suyas.reduce((n, [, v]) => n + v, 0);
      const margen = Math.max(1, suyas.length) * 10_000;
      const enPropia = importeDe(celda(col.importeEn));
      if (Math.abs(suma - importe) > margen) {
        if (enPropia !== null && propia && Math.abs(suma - Math.abs(enPropia)) <= margen) {
          // Las partes vienen en la moneda del tricount: la fila entera se cuenta en esa.
          importe = Math.abs(enPropia);
          moneda = propia;
        } else if (suma === 0 && col.lista >= 0) suyas = [];
        else falla({ tipo: "fila", fila: i + 1 });
      }
    }
    if (suyas.length === 0) {
      const lista = celda(col.lista);
      const nombres = lista.split(lista.includes(";") ? ";" : ",").map((x) => x.trim()).filter(Boolean);
      if (nombres.length === 0) falla({ tipo: "fila", fila: i + 1 });
      suyas = iguales(importe, nombres);
    }
    anotar(paga);
    // A quien pagó, la suma de las partes y no el importe: el céntimo que se tolera arriba, fila a fila, movía su saldo.
    cuenta.sumar(moneda, paga, sentido * suyas.reduce((n, [, v]) => n + v, 0));
    for (const [p, v] of suyas) {
      anotar(p);
      cuenta.sumar(moneda, p, -sentido * v);
    }
    if (TC.transferencia.some((x) => tipo.includes(x))) cuenta.pagos++;
    else cuenta.gastos++;
    cuenta.dia(celda(col.fecha));
  });
  return cuenta.cerrar("tricount", nombre, personas);
}

// ─── El archivo ───────────────────────────────────────────────────────────────────────────────────────────────

/** «viaje-a-cusco_2026-03-01_export.csv» → «Viaje a cusco». `null` si no queda nada útil. */
export function nombreDelArchivo(archivo: string | null): string | null {
  const base = (archivo ?? "")
    .replace(/\.[^.]*$/, "")
    .replace(/_?\d{4}-\d{2}-\d{2}.*$/, "")
    .replace(/[ _-]*export$/i, "")
    .replace(/^(transactions|tricount|splitwise)[ _-]*/i, "")
    .replace(/[_-]/g, " ")
    .split(/ +/)
    .filter(Boolean)
    .join(" ");
  return [...base].length >= 2 && /\p{L}/u.test(base) ? base[0]!.toUpperCase() + base.slice(1) : null;
}

/** El CSV con el lector que lo reconozca: primero Splitwise, después Tricount. */
export function leerGrupo(texto: string, archivo: string | null): GrupoImportado {
  const filas = filasDelCsv(texto);
  const nombre = nombreDelArchivo(archivo);
  return leerSplitwise(filas, nombre) ?? leerTricount(filas, nombre) ?? falla({ tipo: "formato" });
}

/** El texto de un archivo: UTF-8, UTF-16 con su marca o, al final, Latin-1 (Excel en Windows). */
export function textoDelArchivo(datos: Uint8Array): string {
  try {
    return new TextDecoder("utf-8", { fatal: true }).decode(datos).includes("\0") ? falla({ tipo: "archivo" }) : new TextDecoder().decode(datos);
  } catch {
    const [a, b] = datos;
    if (a === 0xff && b === 0xfe) return new TextDecoder("utf-16le").decode(datos);
    if (a === 0xfe && b === 0xff) return new TextDecoder("utf-16be").decode(datos);
    return datos.includes(0) ? falla({ tipo: "archivo" }) : new TextDecoder("windows-1252").decode(datos);
  }
}

/** Las monedas, de la que más mueve a la que menos: la primera se propone al grupo. */
export function monedasDe(g: Pick<GrupoImportado, "saldos">): string[] {
  const mueve = (d: string) => Object.values(g.saldos[d]!).reduce((n, v) => n + Math.abs(v), 0);
  return Object.keys(g.saldos).sort((a, b) => mueve(b) - mueve(a) || (a < b ? -1 : 1));
}

/** Lo que se eligió: el grupo del archivo y quién es la persona en él (`null`: no está). */
export interface Traido {
  grupo: GrupoImportado;
  yo: string | null;
}

// ─── Los saldos iniciales que salen de ahí ────────────────────────────────────────────────────────────────────

export interface DeudaImportada {
  /** Es el id del saldo inicial: repetir el envío no lo duplica. */
  id: string;
  debe: string;
  aQuien: string;
  moneda: string;
  centimos: number;
  puesta: boolean;
}

/** El mínimo de deudas que deja a cada persona con su saldo: el mayor deudor paga al mayor acreedor, moneda por moneda. */
export function deudasDe(saldos: GrupoImportado["saldos"], nuevoId: () => string = () => crypto.randomUUID()): DeudaImportada[] {
  const out: DeudaImportada[] = [];
  const orden = (a: [string, number], b: [string, number]) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1);
  for (const moneda of Object.keys(saldos).sort()) {
    const todos = Object.entries(saldos[moneda]!);
    let cobran = todos.filter(([, v]) => v > 0);
    let deben = todos.filter(([, v]) => v < 0).map(([p, v]) => [p, -v] as [string, number]);
    while (cobran.length > 0 && deben.length > 0) {
      const [c, d] = [cobran.sort(orden)[0]!, deben.sort(orden)[0]!];
      const centimos = Math.min(c[1], d[1]);
      out.push({ id: nuevoId(), debe: d[0], aQuien: c[0], moneda, centimos, puesta: false });
      c[1] -= centimos;
      d[1] -= centimos;
      cobran = cobran.filter(([, v]) => v > 0);
      deben = deben.filter(([, v]) => v > 0);
    }
  }
  return out;
}

/** Lo que falta de un grupo importado. `quienEs`: persona del archivo → clave del miembro. */
export interface Pendiente {
  origen: OtraApp;
  personas: string[];
  deudas: DeudaImportada[];
  quienEs: Record<string, string>;
}

/** Las que ya se pueden poner: sus dos personas están en el grupo y son distintas. */
export function ponibles(p: Pendiente, activos: ReadonlySet<string>): { deuda: DeudaImportada; debe: string; aQuien: string }[] {
  return p.deudas.flatMap((deuda) => {
    const [debe, aQuien] = [p.quienEs[deuda.debe], p.quienEs[deuda.aQuien]];
    return !deuda.puesta && debe && aQuien && debe !== aQuien && activos.has(debe) && activos.has(aQuien) ? [{ deuda, debe, aQuien }] : [];
  });
}

/** Quién falta por emparejar: tiene una deuda sin poner y no se sabe quién es, o ya no está en el grupo. */
export function porEmparejar(p: Pendiente, activos: ReadonlySet<string>): string[] {
  const conDeuda = new Set(p.deudas.filter((d) => !d.puesta).flatMap((d) => [d.debe, d.aQuien]));
  return p.personas.filter((x) => conDeuda.has(x) && !activos.has(p.quienEs[x] ?? ""));
}

/** Quién podría ser cada una, solo si su nombre coincide con un único miembro libre. */
export function propuestas(personas: readonly string[], miembros: readonly { clave: string; nombre: string }[], quienEs: Readonly<Record<string, string>>): Record<string, string> {
  const usados = new Set(Object.values(quienEs));
  const libres = personas.filter((p) => !quienEs[p]);
  return Object.fromEntries(
    libres.flatMap((p) => {
      const suyos = miembros.filter((m) => !usados.has(m.clave) && clave(m.nombre) === clave(p));
      return suyos.length === 1 && libres.filter((x) => clave(x) === clave(p)).length === 1 ? [[p, suyos[0]!.clave]] : [];
    }),
  );
}
