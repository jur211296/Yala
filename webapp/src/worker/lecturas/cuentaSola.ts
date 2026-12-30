/**
 * La cuenta se elige sola al leer una captura (paridad, NUEVO-40 y NUEVO-47): port de `CuentaSolaAlLeer`,
 * `CuentaSolaAlLeerReglas`, `PaymentMethodAccountLogic` y `DraftBuilder.chooseAccount` de la app.
 *
 * De lo más seguro a lo menos, y la primera que decide gana:
 * 1. Las reglas de captura de la persona: comercio › palabras juntas › varias palabras › una palabra. Dos que empatan hacia
 *    cuentas distintas no eligen. Las de Apple Pay no aplican: en la web no hay tarjeta de Wallet.
 * 2. Los últimos 4 dígitos leídos contra los del número de cuenta.
 * 3. El nombre entero de la cuenta, 4. sus palabras, 5. la clase de medio de pago (efectivo, crédito, débito, tarjeta).
 * 6. La única cuenta en la moneda leída. 7. Ninguna: la persona la elige.
 *
 * La IA es una segunda capa: confirma, sugiere si nadie más opina, y si contradice a 2-5 no se elige.
 *
 * El número de cuenta y las reglas se quedan en el Worker: al modelo van nombres, y a la página, la cuenta y el motivo.
 */
import { plegar, valorLimpio, VALOR_MAX, type Regla } from "./reglasCaptura";

export type ClaseDeCuenta = "efectivo" | "credito" | "banco" | "otra";
export type PorQueCuenta = "regla" | "digitos" | "nombre" | "palabras" | "clase" | "moneda" | "unica" | "ia";

export interface CuentaLeible {
  id: string;
  nombre: string;
  divisa: string | null;
  clase: ClaseDeCuenta;
  ultimos4: string | null;
  reglas: readonly Regla[];
  /** La tarjeta de la que es línea, si lo es. Se nombra la tarjeta; la divisa elige la línea. */
  lineaDe: string | null;
}

export interface EleccionDeCuenta {
  cuenta: string | null;
  por: PorQueCuenta | null;
  /** Lo que decidió, para enseñarlo: el valor de la regla, los 4 dígitos, las palabras leídas o la moneda. */
  detalle: string | null;
}

const NINGUNA: EleccionDeCuenta = { cuenta: null, por: null, detalle: null };

/** `AccountType` de la app, por su valor guardado. */
export function claseDeCuenta(tipo: string | null): ClaseDeCuenta {
  if (tipo === "Efectivo") return "efectivo";
  if (tipo === "Tarjeta de crédito") return "credito";
  return tipo === "Cuenta corriente" || tipo === "Cuenta de ahorros" ? "banco" : "otra";
}

// ─── Léxico (`PaymentMethodAccountLogic`), sin tildes ni mayúsculas ─────────────────────────────────────────────

const EFECTIVO = ["efectivo", "cash", "contanti", "bargeld", "bar", "especes", "liquide", "dinheiro", "contant", "contanten", "gotowka", "gotowke", "現金", "现金"];
const CREDITO = ["credito", "tarjeta de credito", "credit", "credit card", "kreditkarte", "carte de credit", "carta di credito", "cartao de credito", "karta kredytowa", "creditcard", "クレジット", "クレジットカード", "信用卡"];
const DEBITO = ["debito", "tarjeta de debito", "debit", "debit card", "debitkarte", "ec karte", "girocard", "carte bancaire", "bancomat", "cartao de debito", "karta debetowa", "pin", "gepind", "pinnen", "pinpas", "デビット", "デビットカード", "借记卡", "银行卡"];
const TARJETA = ["tarjeta", "card", "karte", "carte", "carta", "cartao", "karta", "kaart", "visa", "mastercard", "amex", "カード", "卡", "刷卡"];
/** Acompañan a la mención y no la identifican («con mi», «with my»). */
const RELLENO = new Set([
  "con", "la", "el", "mi", "mis", "de", "del", "en", "por", "a", "al", "y", "lo", "los", "las", "tu", "su",
  "with", "my", "the", "on", "in", "by", "via", "using", "paid", "pay",
  "mit", "der", "die", "das", "meiner", "meinem", "per", "uber",
  "avec", "ma", "mon", "le", "par",
  "com", "o", "meu", "minha", "no", "na", "pelo", "pela",
  "col", "il", "mia", "mio",
  "met", "mijn",
  "przez", "moja", "moim", "z",
]);

// ─── Texto ─────────────────────────────────────────────────────────────────────────────────────────────────────

/** Japonés y chino se escriben sin espacios: ahí se compara texto, no palabras. */
const sinEspacios = (s: string) => /[\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff]/.test(s);

/** «yapeé», «yapear» → «yape»; «plineé» → «plin». */
function billetera(t: string): string {
  if (t.startsWith("yape")) return "yape";
  return /^pline[aeo]/.test(t) ? "plin" : t;
}

const trozos = (s: string) =>
  plegar(s)
    .split(/[^\p{L}\p{N}]+/u)
    .filter(Boolean)
    .map(billetera);
const soloCifras = (t: string) => /^\d+$/.test(t);

/** ¿Está escrita `frase` en `texto`? Palabra a palabra y en orden. */
export function aparece(frase: string, texto: string): boolean {
  const f = plegar(frase);
  if (!f) return false;
  if (sinEspacios(f)) return plegar(texto).includes(f);
  const aguja = trozos(f);
  return aguja.length > 0 && ` ${trozos(texto).join(" ")} `.includes(` ${aguja.join(" ")} `);
}

/** Las palabras que identifican: sin relleno ni cifras. */
const conSentido = (s: string) => trozos(s).filter((t) => !RELLENO.has(t) && !soloCifras(t));

const ENMASCARADOS = /(?:[*•·xX]{2,}\s?|(?:terminada en|termina en|terminación|terminacion|ending in|ends in|ending)\s)(\d{4})\b/gi;

/** «VISA ****4821» → «4821». */
export function ultimos4De(texto: string): string | null {
  return [...texto.matchAll(ENMASCARADOS)][0]?.[1] ?? null;
}

/** Los 4 últimos del número que guardó la persona, con 4 cifras o más. */
export function ultimos4DeCuenta(numero: unknown): string | null {
  const cifras = typeof numero === "string" ? numero.replace(/[^0-9]/g, "") : "";
  return cifras.length >= 4 ? cifras.slice(-4) : null;
}

/** El medio de pago sin los dígitos: «VISA ****4821» → «VISA». `null` si no queda nada que citar. */
export function medioCitado(mencion: string | null): string | null {
  const t = valorLimpio((mencion ?? "").replace(ENMASCARADOS, " ")).replace(/^[\p{P}\s]+|[\p{P}\s]+$/gu, "");
  return t || null;
}

// ─── La escalera ───────────────────────────────────────────────────────────────────────────────────────────────

/** Cuánto manda una regla frente a otra que también se cumple. */
function concrecion(r: Regla): number {
  if (r.tipo === "applePay") return 5;
  if (r.tipo === "merchant") return 4;
  if (trozos(r.valor).filter((t) => !soloCifras(t)).length < 2) return 1;
  return r.modo === "together" ? 3 : 2;
}

/** Las palabras que miran una regla y su lectura: sin relleno, salvo que la regla sea solo relleno. */
function palabrasDeRegla(valor: string): string[] {
  const todas = trozos(valor).filter((t) => !soloCifras(t));
  const utiles = todas.filter((t) => !RELLENO.has(t));
  return utiles.length ? utiles : todas;
}

function cumple(r: Regla, mencion: string | null, comercio: string | null): boolean {
  if (r.tipo === "applePay") return false;
  if (r.tipo === "merchant") return !!comercio && aparece(r.valor, comercio);
  const texto = [mencion, comercio].filter(Boolean).join(" · ");
  if (r.modo === "together" || sinEspacios(r.valor)) return aparece(r.valor, texto);
  const buscadas = palabrasDeRegla(r.valor);
  const escritas = new Set(trozos(texto));
  return buscadas.length > 0 && buscadas.every((t) => escritas.has(t));
}

type Lectura = { ids: string[]; por: PorQueCuenta; detalle: string | null } | null;

/** Pasos 1 a 5. Más de un id: casan varias y no se elige (salvo que la divisa desempate, fuera de las reglas). */
function leer(mencion: string | null, comercio: string | null, cuentas: readonly CuentaLeible[]): Lectura {
  const cumplidas = cuentas.flatMap((c) => c.reglas.filter((r) => cumple(r, mencion, comercio)).map((r) => ({ id: c.id, regla: r, peso: concrecion(r) })));
  if (cumplidas.length) {
    const tope = Math.max(...cumplidas.map((x) => x.peso));
    const ganan = cumplidas.filter((x) => x.peso === tope);
    return { ids: [...new Set(ganan.map((x) => x.id))], por: "regla", detalle: valorLimpio(ganan[0]!.regla.valor) };
  }
  if (!mencion) return null;

  const cifras = ultimos4De(mencion);
  const porCifras = cifras ? cuentas.filter((c) => c.ultimos4 === cifras) : [];
  if (porCifras.length) return { ids: porCifras.map((c) => c.id), por: "digitos", detalle: cifras };

  const texto = medioCitado(mencion);
  if (!texto) return null;
  const enteras = cuentas.filter((c) => aparece(c.nombre, texto));
  if (enteras.length) {
    const largo = Math.max(...enteras.map((c) => plegar(c.nombre).length));
    return { ids: enteras.filter((c) => plegar(c.nombre).length === largo).map((c) => c.id), por: "nombre", detalle: texto };
  }
  const palabras = conSentido(texto);
  if (palabras.length) {
    const t = plegar(texto);
    const casan = cuentas.filter((c) => {
      const nombre = plegar(c.nombre);
      if (sinEspacios(nombre) || sinEspacios(t)) return nombre !== "" && nombre.includes(t);
      const suyas = new Set(conSentido(c.nombre));
      return suyas.size > 0 && palabras.every((w) => suyas.has(w));
    });
    if (casan.length) return { ids: casan.map((c) => c.id), por: "palabras", detalle: texto };
  }
  const dice = (frases: readonly string[]) => frases.some((f) => aparece(f, texto));
  const clases: ClaseDeCuenta[] = dice(CREDITO) ? ["credito"] : dice(DEBITO) ? ["banco"] : dice(EFECTIVO) ? ["efectivo"] : dice(TARJETA) ? ["credito", "banco"] : [];
  const porClase = cuentas.filter((c) => clases.includes(c.clase));
  return porClase.length === 1 ? { ids: [porClase[0]!.id], por: "clase", detalle: texto } : null;
}

/**
 * La cuenta de un movimiento leído y por qué. `mencion`: las palabras del medio de pago; `comercio`: la descripción;
 * `ia`: el id que propuso la IA, ya comprobado. Sin moneda leída, solo se da por buena la única cuenta que haya.
 */
export function elegirCuenta(o: { mencion: string | null; comercio: string | null; divisa: string | null; ia: string | null }, todas: readonly CuentaLeible[]): EleccionDeCuenta {
  const tarjetaDe = (id: string) => todas.find((c) => c.id === id)?.lineaDe ?? id;
  /** La cuenta elegida, o su línea en la moneda leída. `null`: no tiene esa moneda y no se fuerza. */
  const enMoneda = (id: string): string | null => {
    const c = todas.find((x) => x.id === id);
    if (!c) return null;
    if (!o.divisa || c.divisa === o.divisa) return c.id;
    return todas.find((x) => x.lineaDe === c.id && x.divisa === o.divisa)?.id ?? null;
  };
  const nombrables = todas.filter((c) => !c.lineaDe);
  const lectura = leer(o.mencion, o.comercio, nombrables);
  const ia = o.ia ? tarjetaDe(o.ia) : null;
  const citado = medioCitado(o.mencion);

  if (lectura && lectura.ids.length === 1) {
    const [id] = lectura.ids as [string];
    if (lectura.por !== "regla" && ia && ia !== id) return NINGUNA;
    const cuenta = enMoneda(id);
    if (cuenta) return { cuenta, por: lectura.por, detalle: lectura.detalle };
  } else if (lectura) {
    if (lectura.por === "regla") return NINGUNA;
    if (!ia) {
      const enEsa = o.divisa ? lectura.ids.filter((id) => todas.find((c) => c.id === id)?.divisa === o.divisa) : [];
      return enEsa.length === 1 ? { cuenta: enEsa[0]!, por: lectura.por, detalle: lectura.detalle } : NINGUNA;
    }
  }
  if (ia && (!lectura || lectura.ids.length > 1)) {
    const cuenta = enMoneda(ia);
    if (cuenta) return { cuenta, por: "ia", detalle: citado };
  }
  if (!o.divisa) return todas.length === 1 ? { cuenta: todas[0]!.id, por: "unica", detalle: null } : NINGUNA;
  const suyas = todas.filter((c) => c.divisa === o.divisa);
  return suyas.length === 1 ? { cuenta: suyas[0]!.id, por: "moneda", detalle: o.divisa } : NINGUNA;
}

/** La regla que se ofrece recordar con las palabras del medio de pago (`reglaParaRecordar`), o `null` si no hay ninguna. */
export function reglaParaRecordar(mencion: string | null): Pick<Regla, "tipo" | "valor" | "modo"> | null {
  const valor = valorLimpio((medioCitado(mencion) ?? "").slice(0, VALOR_MAX));
  const palabras = palabrasDeRegla(valor);
  if (palabras.length === 0) return null;
  return { tipo: "text", valor, modo: palabras.length >= 2 ? "together" : "allWords" };
}
