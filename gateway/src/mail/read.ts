import { ADAPTERS } from "../ai/providers";
import type { AdapterContext, Usage } from "../ai/providers/types";
import type { ManagedRoute } from "../ai/routes";

/**
 * Lectura con IA de un correo reenviado: un aviso del banco o la billetera, o el recibo de un comercio (Rappi, Uber…,
 * desde 2.4: el correo no filtra por remitente y las instrucciones ya cubren los recibos).
 *
 * Vive fuera de `gateway/src/ai/` (decisión de Jürgen del 2026-11-04, opción B: el control del coste, S1, tenía esa
 * carpeta). Reconciliado con S1 al rebasar el mismo día: **su tope** — toda llamada de chat sale con
 * `maxOutputTokens` (aquí 400, el JSON de un movimiento cabe en ~120) — y **su registro de uso**: `email.ts` deja una
 * fila por lectura en `yala_ai_usage` con `recordUsage`, tarea `mail.read`, cubo `mail`.
 *
 * NO está en `TASKS`/`ROUTES` a propósito: esa tabla es también la lista de lo que la app puede pedir por el proxy con
 * `X-Yala-Task`, y la lectura del correo solo la lanza el servidor. Si algún día entra, como `deducedOnly`.
 *
 * Llama al adaptador de OpenAI que ya usa el proxy (`ai/providers`): mismo proveedor que la política de privacidad
 * nombra, sin proveedor nuevo.
 */
/**
 * Tope propio de la lectura del correo. El JSON de un movimiento cabía en ~120 tokens; con la clase de tarjeta y la
 * propuesta de categoría y cuenta (2.3, aviso-banco-push) cabe en ~200, y 600 deja el mismo margen al razonamiento.
 */
export const MAIL_READ_MAX_OUTPUT_TOKENS = 600;

export const MAIL_READ_SCHEMA = {
  type: "object",
  additionalProperties: false,
  required: [
    "is_transaction",
    "kind",
    "amount",
    "currency",
    "merchant",
    "merchant_name",
    "date",
    "bank",
    "account_last4",
    "account_kind",
    "subcategory",
    "subcategory_confidence",
    "account",
    "account_confidence",
  ],
  properties: {
    is_transaction: { type: "boolean" },
    kind: { type: ["string", "null"], enum: ["expense", "income", null] },
    amount: { type: ["number", "null"] },
    currency: { type: ["string", "null"] },
    merchant: { type: ["string", "null"] },
    // El nombre comercial limpio, para la descripción del borrador (capa de IA liviana de la Bandeja, 2.3.1).
    merchant_name: { type: ["string", "null"] },
    date: { type: ["string", "null"] },
    bank: { type: ["string", "null"] },
    account_last4: { type: ["string", "null"] },
    // Con qué se hizo el movimiento, si el aviso lo dice (2.3, aviso-banco-push): separa «BCP Crédito» de «BCP Débito».
    account_kind: { type: ["string", "null"], enum: ["credit_card", "debit_card", "account", "wallet", null] },
    // Solo con la lista de la persona (`MailContext`): un nombre copiado de ella, o null. Sin lista, null.
    subcategory: { type: ["string", "null"] },
    subcategory_confidence: { type: "number" },
    account: { type: ["string", "null"] },
    account_confidence: { type: "number" },
  },
} as const;

export const MAIL_READ_ROUTE: ManagedRoute = {
  mode: "managed",
  provider: "openai",
  // El mismo modelo que la lectura de una frase (`text.parse`), medido en su banco para sacar importe, divisa y comercio.
  model: "gpt-6-luna",
  params: {
    reasoningEffort: "low",
    responseFormat: "json_object",
    jsonSchema: { name: "bank_email", schema: MAIL_READ_SCHEMA as unknown as Record<string, unknown> },
    strictSchema: true,
    maxOutputTokens: MAIL_READ_MAX_OUTPUT_TOKENS,
  },
  retries: 0,
};

export const MAIL_READ_SYSTEM_PROMPT = [
  "Lees correos que una persona de Perú se reenvía a sí misma para anotar sus gastos e ingresos: avisos de bancos y",
  "billeteras (BCP, Interbank, BBVA, Scotiabank, BanBif, Pichincha, Falabella, Ripley, Mibanco, Caja Arequipa, Caja",
  "Huancayo, Yape, Plin y otros) y recibos de comercios y apps (Rappi, PedidosYa, Uber, Uber Eats, Cabify, InDrive,",
  "Mercado Libre, Amazon, tiendas en línea, suscripciones y otros). Devuelve SOLO un JSON con el esquema pedido.",
  "",
  "Reglas:",
  "- is_transaction es true solo si el correo informa de UN movimiento ya hecho: una compra, un consumo con tarjeta, un",
  "  retiro, una transferencia enviada o recibida, un pago de servicio, un depósito o un abono. Un recibo o comprobante",
  "  de un pedido, un viaje o una compra ya cobrados también lo es (\"Gracias por tu pedido\", \"Tu recibo\", \"Total",
  "  cobrado\"), aunque lo mande el comercio y no el banco. Es false para promociones, cupones y descuentos por usar,",
  "  estados de cuenta, resúmenes del mes o de la semana, avisos de seguridad o de inicio de sesión, códigos de",
  "  verificación, recordatorios de pago, avisos de un pedido o un viaje sin cobro (\"tu pedido está en camino\", \"tu",
  "  repartidor llegó\", \"tu viaje está programado\"), pedidos cancelados sin cobro, precios estimados o retenciones",
  "  pendientes, y cualquier otra cosa.",
  "- kind: expense si sale dinero de la persona (compra, consumo, retiro, pago, transferencia enviada, recibo de un",
  "  comercio); income si entra (abono, depósito, transferencia recibida, devolución o reembolso ya hecho). null si",
  "  is_transaction es false.",
  "- amount: el importe del movimiento, positivo, con punto decimal (S/ 1,250.50 → 1250.5). Nunca el saldo disponible,",
  "  el límite de crédito ni una comisión aparte. En un recibo, el TOTAL cobrado (con envío, propina y tarifas, y con los",
  "  descuentos ya restados); nunca el subtotal, el precio de un producto suelto ni los puntos o créditos de la app.",
  "- currency: código ISO 4217. «S/», «S/.», «soles» o «PEN» → PEN. «US$», «$», «USD» o «dólares» → USD. Otro símbolo",
  "  inequívoco, su código. null si no se dice.",
  "- merchant: el comercio o la persona de la otra parte, tal como lo escribe el aviso, sin el texto de alrededor. En un",
  "  recibo de una app, la app que cobra (Rappi, Uber), no el restaurante ni la tienda que preparó el pedido. null si no",
  "  lo dice.",
  "- merchant_name: el mismo comercio con su nombre comercial limpio, como lo diría una persona: sin prefijos de pasarela",
  "  (DP*, IZI*, MP*, PAYPAL *), sin sucursal, ciudad, número de tienda, razón social (SAC, SRL) ni dominio, y con",
  "  mayúscula inicial. «APPLE.COM/BILL» → «Apple», «TAMBO+ MIRAFLORES» → «Tambo», «DLC*UBER RIDES» → «Uber»,",
  "  «Rappi Perú S.A.C.» → «Rappi». Uber Eats es «Uber Eats», no «Uber». Si es una persona, su nombre tal cual. null si",
  "  merchant es null o no dice quién cobró (un código sin marca).",
  "- date: la fecha del movimiento como YYYY-MM-DD (en un recibo, la del pedido o el viaje). null si no la dice.",
  "- bank: el banco o la billetera que manda el aviso (p. ej. «BCP», «Interbank», «Yape»). En el recibo de un comercio,",
  "  el banco o la billetera con que se pagó solo si el recibo lo nombra (\"Pagado con Yape\" → «Yape»); la marca de la",
  "  tarjeta (Visa, Mastercard) no es un banco. null si no se sabe.",
  "- account_last4: los 4 últimos dígitos de la tarjeta o la cuenta del movimiento si el aviso los trae (****1234 → «1234»).",
  "  null si no.",
  "- account_kind: credit_card si el aviso dice tarjeta de crédito; debit_card si dice tarjeta de débito; account si",
  "  habla de una cuenta (de ahorros, corriente, sueldo) sin tarjeta; wallet si es una billetera (Yape, Plin). null si",
  "  no lo dice (\"Visa ••••1234\" sola no dice si es de crédito o de débito).",
  "- Si el correo es un reenvío, lee el aviso original que va dentro e ignora la cabecera del reenvío.",
  "- No inventes: un dato que no está en el correo es null.",
  "- subcategory y account: solo si al final viene la lista de la persona. Copia exacto un nombre de esa lista o null;",
  "  sin lista, null y confianza 0. subcategory es la categoría del gasto o ingreso según el comercio (Tambo es una tienda,",
  "  Uber es transporte, Rappi y Uber Eats son comida a domicilio); si el comercio no dice nada (un código de pasarela",
  "  como «MP*XXXX»), null. account es la cuenta que nombra el aviso por banco, tipo y últimos 4 dígitos; si dudas entre",
  "  dos, null.",
  "- subcategory_confidence y account_confidence: de 0 a 1, cuánto te fías del nombre elegido (0 si es null).",
].join("\n");

export type AccountKind = "credit_card" | "debit_card" | "account" | "wallet";

export interface MailReading {
  isTransaction: boolean;
  kind: "expense" | "income" | null;
  amount: number | null;
  currency: string | null;
  merchant: string | null;
  /** El nombre comercial limpio (2.3.1). null si el modelo no lo dio o merchant es null. */
  merchantName: string | null;
  date: string | null;
  bank: string | null;
  accountLast4: string | null;
  accountKind: AccountKind | null;
  /** Nombre de la lista de la persona que propone la IA, validado contra esa lista (null si no está en ella). */
  subcategory: string | null;
  subcategoryConfidence: number;
  account: string | null;
  accountConfidence: number;
}

/**
 * Lo que la app subió de la persona para que la lectura proponga categoría y cuenta (`POST /mail/context`). Solo
 * nombres, la clase y la divisa de cada cuenta: nunca saldos ni números de cuenta.
 */
export interface MailContext {
  expenseSubcategories: string[];
  incomeSubcategories: string[];
  accounts: { name: string; kind: string; currency: string }[];
}

/** El bloque que se añade al mensaje del sistema con las listas, o "" sin nada que proponer. */
export function contextBlock(ctx: MailContext | null): string {
  if (!ctx) return "";
  const parts: string[] = [];
  if (ctx.expenseSubcategories.length > 0) parts.push(`Subcategorías de GASTO de la persona: ${ctx.expenseSubcategories.join(", ")}`);
  if (ctx.incomeSubcategories.length > 0) parts.push(`Subcategorías de INGRESO de la persona: ${ctx.incomeSubcategories.join(", ")}`);
  if (ctx.accounts.length > 0) {
    parts.push(["Cuentas de la persona (nombre | clase | divisa):", ...ctx.accounts.map((a) => `- ${a.name} | ${a.kind} | ${a.currency}`)].join("\n"));
  }
  return parts.length === 0 ? "" : `\n\nLista de la persona:\n${parts.join("\n")}`;
}

/** Lo que el registro de uso de S1 necesita de la llamada (nunca contenido). */
export interface ReadCall {
  status: number;
  usage: Usage | null;
  model: string | null;
  finishReason: string | null;
  attempts: number;
}

export type ReadOutcome =
  | { ok: true; reading: MailReading; usage: Usage | null; call?: ReadCall }
  /** `providerFailed`: 5xx, 429, 408 o red. El «visto» se olvida para que un reenvío lo reintente. */
  | { ok: false; providerFailed: boolean; status: number; call?: ReadCall };

export async function readBankEmail(
  text: string,
  ctx: AdapterContext,
  today: string,
  personContext: MailContext | null = null,
): Promise<ReadOutcome> {
  const body = {
    messages: [
      { role: "system", content: `${MAIL_READ_SYSTEM_PROMPT}\n\nHoy es ${today}.${contextBlock(personContext)}` },
      { role: "user", content: text },
    ],
  };
  const result = await ADAPTERS[MAIL_READ_ROUTE.provider].send(body, MAIL_READ_ROUTE, ctx);
  const call: ReadCall = {
    status: result.status,
    usage: result.usage,
    model: result.model,
    finishReason: result.finishReason ?? null,
    attempts: result.attempts,
  };
  if (result.status < 200 || result.status >= 300) {
    const providerFailed = result.status >= 500 || result.status === 429 || result.status === 408;
    return { ok: false, providerFailed, status: result.status, call };
  }
  const reading = parseReading(contentOf(result.body), personContext);
  if (!reading) return { ok: false, providerFailed: false, status: 422, call };
  return { ok: true, reading, usage: result.usage, call };
}

function contentOf(body: string): string {
  try {
    const json = JSON.parse(body) as { choices?: { message?: { content?: string | null } }[] };
    return json.choices?.[0]?.message?.content ?? "";
  } catch {
    return "";
  }
}

const ISO_CURRENCY = /^[A-Z]{3}$/;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;
const LAST4 = /^\d{4}$/;

/** Valida y normaliza lo que contestó el modelo. Un campo que no casa con su forma se trata como no dicho. */
export function parseReading(content: string, personContext: MailContext | null = null): MailReading | null {
  let raw: Record<string, unknown>;
  try {
    raw = JSON.parse(content) as Record<string, unknown>;
  } catch {
    return null;
  }
  if (typeof raw !== "object" || raw === null || typeof raw.is_transaction !== "boolean") return null;
  const str = (v: unknown, max = 80): string | null => {
    if (typeof v !== "string") return null;
    const t = v.trim();
    return t.length === 0 ? null : t.slice(0, max);
  };
  // Los campos con forma fija se validan ENTEROS: recortar antes dejaba pasar «soles» como «SOL».
  const currency = str(raw.currency, 100)?.toUpperCase() ?? null;
  const date = str(raw.date, 100);
  const last4 = str(raw.account_last4, 100);
  const amount = typeof raw.amount === "number" && Number.isFinite(raw.amount) && raw.amount > 0 ? Math.round(raw.amount * 100) / 100 : null;
  const kind = raw.kind === "expense" || raw.kind === "income" ? raw.kind : null;
  const accountKind =
    raw.account_kind === "credit_card" || raw.account_kind === "debit_card" || raw.account_kind === "account" || raw.account_kind === "wallet"
      ? raw.account_kind
      : null;
  // Un nombre que no está en la lista que se mandó se trata como no dicho: la app no confía en uno inventado.
  const subcategory = pickListed(str(raw.subcategory), [
    ...(personContext?.expenseSubcategories ?? []),
    ...(personContext?.incomeSubcategories ?? []),
  ]);
  const bank = str(raw.bank, 40);
  const accountLast4 = last4 && LAST4.test(last4) ? last4 : null;
  const picked = pickListed(str(raw.account), personContext?.accounts.map((a) => a.name) ?? []);
  // La IA a veces lee el banco y deja la cuenta vacía (YAL-760: «Sip», con una cuenta «Sip»).
  const byBank = picked ? null : accountByBank(bank, accountKind, accountLast4, personContext?.accounts ?? []);
  const account = picked ?? byBank;
  return {
    isTransaction: raw.is_transaction,
    kind: raw.is_transaction ? kind : null,
    amount,
    currency: currency && ISO_CURRENCY.test(currency) ? currency : null,
    merchant: str(raw.merchant),
    merchantName: str(raw.merchant) ? limpiarNombre(str(raw.merchant_name, 40)) : null,
    date: date && ISO_DATE.test(date) ? date : null,
    bank,
    accountLast4,
    accountKind,
    subcategory,
    subcategoryConfidence: subcategory ? confidence(raw.subcategory_confidence) : 0,
    account,
    accountConfidence: byBank ? BANK_ACCOUNT_CONFIDENCE : picked ? confidence(raw.account_confidence) : 0,
  };
}

function confidence(v: unknown): number {
  return typeof v === "number" && Number.isFinite(v) ? Math.min(1, Math.max(0, v)) : 0;
}

/** El nombre tal como está en la lista (sin distinguir mayúsculas), o null si no está. */
function pickListed(name: string | null, list: string[]): string | null {
  if (!name) return null;
  const wanted = name.trim().toLocaleLowerCase("es");
  return list.find((n) => n.trim().toLocaleLowerCase("es") === wanted) ?? null;
}

/**
 * La confianza de una cuenta deducida por el banco: pasa el umbral con que la tarjeta y el aviso la enseñan
 * (`BANK_MAIL_SUGGESTION_MIN_CONFIDENCE`, 0.5) sin fingir la seguridad de una que eligió la IA.
 */
export const BANK_ACCOUNT_CONFIDENCE = 0.6;

/** Palabras sueltas en minúsculas y sin tildes, sin «banco» ni «bank»: «Banco Falabella» → [falabella]. */
function bankWords(s: string): string[] {
  const plain = s.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
  return (plain.match(/[\p{L}\p{N}]+/gu) ?? []).filter((w) => w !== "banco" && w !== "bank");
}

/** Lo que la clase de la cuenta tiene que ser según lo que dice el aviso. Una billetera puede estar en cualquier clase. */
const KINDS_THAT_FIT: Record<AccountKind, readonly string[] | null> = {
  credit_card: ["credit card", "other"],
  debit_card: ["bank account", "other"],
  account: ["bank account", "other"],
  wallet: null,
};

/**
 * La cuenta que lleva el nombre del banco del aviso, solo si es UNA. Con dos («BCP Crédito» y «BCP Débito») no se elige,
 * aunque el tipo apunte a una: eso ya lo intentó la IA. Tampoco si el tipo la contradice, o si su nombre trae otros 4 dígitos.
 */
function accountByBank(bank: string | null, kind: AccountKind | null, last4: string | null, accounts: MailContext["accounts"]): string | null {
  const wanted = bank ? bankWords(bank) : [];
  if (wanted.length === 0) return null;
  const matches = accounts.filter((a) => {
    const words = bankWords(a.name);
    return words.some((_, i) => wanted.every((w, j) => words[i + j] === w));
  });
  if (matches.length !== 1) return null;
  const [only] = matches;
  const fits = kind ? KINDS_THAT_FIT[kind] : null;
  if (fits && !fits.includes(only.kind)) return null;
  const digits = only.name.match(/(?<!\d)\d{4}(?!\d)/g);
  if (last4 && digits && !digits.includes(last4)) return null;
  return only.name;
}

/**
 * Prefijos de pasarela de pago que van delante del comercio en el descriptor de la tarjeta («IZI* Beik Cafe»). Solo
 * cuentan seguidos de un asterisco (con o sin espacios alrededor), para no tocar marcas («Pago Efectivo», «Mercado Pago»,
 * «Payless»). La MISMA lista vive en la app (`MerchantCanonicalizer.prefijosPasarela`); `PrefijoPasarelaParidadTests`
 * comprueba que coinciden. Card YAL-363: el modelo tiene la instrucción de quitarlos y aun así «IZI* Beik Cafe» salió
 * sin limpiar, así que se quitan aquí de forma determinista.
 */
export const PREFIJOS_PASARELA = [
  "DLC", "DLO", "DL", "DP", "IZI", "IZ", "MP", "MPOS", "PAGO", "PAY", "PAYPAL", "PP", "PY", "SP", "SQ", "TSP", "TST", "WPY",
] as const;

/** Palabras de terminal que van delante del comercio SIN asterisco; solo al inicio y seguidas de un espacio. */
export const PALABRAS_PASARELA_AL_INICIO = ["POS"] as const;

const PREFIJO_CON_ASTERISCO = new RegExp(
  `^(?:${[...PREFIJOS_PASARELA].sort((a, b) => b.length - a.length).join("|")})\\s*\\*\\s*`,
  "i",
);
// En mayúsculas, como sale en el descriptor: «Pos Hostal» es un nombre, «POS WONG» una terminal.
const PALABRA_AL_INICIO = new RegExp(`^(?:${PALABRAS_PASARELA_AL_INICIO.join("|")})\\s+`);

/**
 * El nombre sin el prefijo de pasarela: «IZI* Beik Cafe», «IZI*Beik Cafe» → «Beik Cafe». Si quitarlo lo deja sin letras,
 * se devuelve como estaba.
 */
export function quitarPrefijoPasarela(nombre: string): string {
  let texto = nombre.trim();
  for (let vuelta = 0; vuelta < 3; vuelta++) {
    const sin = texto.replace(PREFIJO_CON_ASTERISCO, "").replace(PALABRA_AL_INICIO, "").trim();
    if (sin === texto) break;
    if (!/\p{L}/u.test(sin)) return nombre.trim();
    texto = sin;
  }
  return texto;
}

function limpiarNombre(nombre: string | null): string | null {
  return nombre === null ? null : quitarPrefijoPasarela(nombre);
}

/** Un movimiento que la Bandeja puede enseñar: tiene que ser un movimiento y traer importe. */
export function isUsableReading(r: MailReading): boolean {
  return r.isTransaction && r.amount !== null;
}
