/**
 * Cuándo dos pendientes de la Bandeja son el mismo gasto, cuándo un cargo es un pago planificado, y qué queda al unirlos o
 * separarlos (YAL-821).
 *
 * Port de `InboxMatchLogic`, `InboxJoinLogic`, `InboxSameExpensePairing` y `BandejaPlanificadoMatchLogic` del iPhone, con el
 * mismo registro (`InboxJoinRecord`): lo que une la web lo separa el iPhone, y al revés. Puro. El texto crudo de cada
 * fuente no pasa por aquí: lo pone la base (`web_join_drafts`, `web_separate_draft`).
 */
import { dayInZone, type Day } from "../../../shared-core/src/logic/dates";

export type Fuente = "applePay" | "bankNotice" | "bankEmail" | "aiConnector" | "web" | "manual" | "planned";
/** 0 no es, 1 dudoso (se pregunta), 2 seguro. */
export type Nivel = 0 | 1 | 2;

export interface Campos {
  note: string;
  amount?: number;
  /** Milisegundos desde 1970, como lo guarda el iPhone. */
  date?: number;
  accountShortcutID?: string;
  subcategoryShortcutID?: string;
  cachedCurrencyCode?: string;
}
export interface Hechos {
  source: string;
  currencyCode?: string;
  last4?: string;
  hasExactTime: boolean;
}
export interface Miembro {
  facts: Hechos;
  fields: Campos;
  sourceTypeRaw: string;
  createdAt: number;
  createdAtBits?: string;
  evidence?: string;
  confidenceAmount?: number;
  confidenceDate?: number;
  confidenceMerchant?: number;
  confidenceSubcategory?: number;
  joinedAt: number;
}
/** El registro de unión tal como lo lee la web: sin `rawText`. */
export interface RegistroDeUnion {
  version: number;
  holderSource: Hechos;
  holderBefore: Campos;
  holderAfter: Campos;
  members: Miembro[];
  holderCreatedByJoin?: boolean;
  holderIsEstimate?: boolean;
}

export interface Candidato {
  fuente: Fuente;
  importe: number;
  moneda: string | null;
  fecha: number;
  horaExacta: boolean;
  cuenta: string | null;
  last4: string | null;
  comercio: string | null;
}
/** Un consumo: el que sostiene y lo que ya absorbió. */
export type Consumo = Candidato[];

export type Convertir = (importe: number, de: string, a: string, fecha: number) => { importe: number; exacta: boolean } | null;
export interface Entorno {
  tz: string;
  convertir: Convertir;
}

const FUENTES: readonly Fuente[] = ["applePay", "bankNotice", "bankEmail", "aiConnector", "web", "manual", "planned"];
const MARCAS_DE_BANCO = new Set(["BCP", "Yape", "Interbank", "Plin", "BBVA", "Scotiabank", "Aviso"]);
const EPS = 1e-9;
const min = (...n: Nivel[]): Nivel => Math.min(...n) as Nivel;

/** La fuente de un borrador, o `null` si no entra en el emparejador. */
export function fuenteDe(tipo: string | null | undefined, evidencia: string | null | undefined): Fuente | null {
  switch (tipo) {
    case "applePay":
      return "applePay";
    case "emailAlert":
      return "bankEmail";
    case "automation":
      return MARCAS_DE_BANCO.has((evidencia ?? "").trim()) ? "bankNotice" : "web";
    case "yalaWeb":
      return "web";
    case "aiConnector":
      return "aiConnector";
    default:
      return null;
  }
}

export function ultimos4(v: string | null | undefined): string | null {
  const d = (v ?? "").replace(/\D/g, "");
  return d.length >= 4 ? d.slice(-4) : null;
}

const RUIDO = new Set(
  ("sac eirl srl ltda inc llc com www http https lima peru per compra consumo pago pagos pos visa mastercard amex " +
    "tarjeta debito credito online linea the del los las con por para").split(" "),
);
export function palabrasDeComercio(v: string | null | undefined): string[] {
  return (v ?? "")
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .split(/[^\p{L}\p{N}]+/u)
    .filter((w) => [...w].length >= 3 && !/^\p{N}+$/u.test(w) && !RUIDO.has(w));
}
export function seParecen(a: string | null | undefined, b: string | null | undefined): boolean {
  const x = palabrasDeComercio(a);
  const y = palabrasDeComercio(b);
  if (!x.length || !y.length) return true;
  if (x.some((w) => y.includes(w))) return true;
  const xs = x.join("");
  const ys = y.join("");
  return x.some((w) => w.length >= 4 && ys.includes(w)) || y.some((w) => w.length >= 4 && xs.includes(w));
}

const mayus = (v: string | null | undefined) => (v ? v.toUpperCase() : null);

function candidatoDe(h: Hechos, c: Campos, respaldo: number): Candidato | null {
  const fuente = FUENTES.find((f) => f === h.source);
  if (!fuente || c.amount === undefined || c.amount === null) return null;
  return {
    fuente,
    importe: Number(c.amount),
    moneda: mayus(h.currencyCode ?? null),
    fecha: c.date ?? respaldo,
    horaExacta: h.hasExactTime,
    cuenta: c.accountShortcutID?.toLowerCase() ?? null,
    last4: h.last4 ?? null,
    comercio: c.note,
  };
}

/** El consumo que guarda un registro de unión. */
export function consumoDeRegistro(r: RegistroDeUnion, respaldo: number): Consumo | null {
  const primero = candidatoDe(r.holderSource, r.holderBefore, respaldo);
  if (!primero) return null;
  const out = [primero];
  for (const m of r.members) {
    const c = candidatoDe(m.facts, m.fields, m.createdAt);
    if (c && !out.some((o) => o.fuente === c.fuente)) out.push(c);
  }
  return out;
}

export interface Resuelto {
  importe: number;
  moneda: string | null;
  fuenteImporte: Fuente;
  fecha: number;
  horaExacta: boolean;
  cuenta: string | null;
  last4: string | null;
  comercio: string | null;
}
const POR_IMPORTE: Fuente[] = ["bankEmail", "bankNotice", "applePay", "web", "aiConnector", "manual", "planned"];
const POR_COMERCIO: Fuente[] = ["applePay", "web", "aiConnector", "bankNotice", "bankEmail", "manual", "planned"];
const POR_HORA: Fuente[] = ["applePay", "bankNotice", "bankEmail", "aiConnector", "web", "manual", "planned"];
const POR_CUENTA: Fuente[] = ["bankNotice", "bankEmail", "applePay", "aiConnector", "web", "manual", "planned"];
const ordenar = (c: Consumo, orden: Fuente[]) => [...c].sort((a, b) => orden.indexOf(a.fuente) - orden.indexOf(b.fuente));

/** Qué dato manda cuando varias fuentes cuentan el mismo consumo. */
export function resolver(c: Consumo): Resuelto {
  const primero = c[0] as Candidato;
  const dinero = ordenar(c, POR_IMPORTE)[0] ?? primero;
  const horas = ordenar(c, POR_HORA);
  const hora = horas.find((x) => x.horaExacta) ?? horas[0] ?? primero;
  const cuentas = ordenar(c, POR_CUENTA);
  const cuenta = cuentas.find((x) => x.cuenta && ultimos4(x.last4)) ?? cuentas.find((x) => x.cuenta);
  return {
    importe: dinero.importe,
    moneda: dinero.moneda,
    fuenteImporte: dinero.fuente,
    fecha: hora.fecha,
    horaExacta: hora.horaExacta,
    cuenta: cuenta?.cuenta ?? null,
    last4: cuentas.map((x) => ultimos4(x.last4)).find(Boolean) ?? null,
    comercio: ordenar(c, POR_COMERCIO).find((x) => x.comercio?.trim())?.comercio ?? null,
  };
}

const diaDe = (ms: number, tz: string): Day => dayInZone(new Date(ms), tz);
const diasEntre = (a: Day, b: Day) => Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000);
const signo = (a: number, b: number): Nivel => (a !== 0 && b !== 0 && a < 0 === b < 0 ? 2 : 0);

export interface Comparacion {
  nivel: Nivel;
  /** Segundos entre los dos. */
  tiempo: number;
  /** Diferencia de importe, en fracción. */
  importe: number;
}

export function comparar(llega: Candidato, consumo: Consumo, e: Entorno): Comparacion {
  const r = resolver(consumo);
  const libre: Nivel = consumo.some((c) => c.fuente === llega.fuente) ? 0 : 2;
  // Cuenta: la misma o ninguna duda; si falta alguna, los últimos 4.
  let cuenta: Nivel = 1;
  const a4 = ultimos4(llega.last4);
  if (llega.cuenta && r.cuenta) cuenta = llega.cuenta === r.cuenta ? 2 : 0;
  else if (a4 && r.last4) cuenta = a4 === r.last4 ? 2 : 0;
  // Importe.
  const x = Math.abs(llega.importe);
  const y = Math.abs(r.importe);
  let importe: Nivel = 0;
  let distancia = 1;
  if (llega.moneda && r.moneda && llega.moneda !== r.moneda) {
    const c = y > 0 ? e.convertir(x, llega.moneda, r.moneda, llega.fecha) : null;
    if (c) {
      distancia = Math.abs(Math.abs(c.importe) - y) / y;
      importe = c.exacta && distancia <= 0.01 + EPS ? 2 : distancia <= 0.04 + EPS ? 1 : 0;
    }
  } else if (Math.max(x, y) > 0) {
    distancia = Math.abs(x - y) / Math.max(x, y);
    importe = Math.abs(x - y) <= 0.01 + EPS ? (llega.moneda && r.moneda ? 2 : 1) : distancia <= 0.03 + EPS ? 1 : 0;
  }
  // Tiempo.
  let tiempo: Nivel;
  let hueco: number;
  if (llega.horaExacta && r.horaExacta) {
    hueco = Math.abs(llega.fecha - r.fecha) / 1000;
    tiempo = hueco <= 6 * 3600 ? 2 : hueco <= 72 * 3600 ? 1 : 0;
  } else {
    const una = llega.horaExacta || r.horaExacta;
    // Con una sola hora, el banco apunta el cargo ese día o el siguiente.
    const dias = llega.horaExacta || !una ? diasEntre(diaDe(llega.fecha, e.tz), diaDe(r.fecha, e.tz)) : diasEntre(diaDe(r.fecha, e.tz), diaDe(llega.fecha, e.tz));
    hueco = Math.abs(dias) * 86_400;
    tiempo = dias === 0 || (una && dias === 1) ? 2 : Math.abs(dias) <= 3 ? 1 : 0;
  }
  const comercio: Nivel = seParecen(llega.comercio, r.comercio) ? 2 : 1;
  return { nivel: min(signo(llega.importe, r.importe), libre, cuenta, importe, tiempo, comercio), tiempo: hueco, importe: distancia };
}

// ─── «¿Es el mismo gasto?» ────────────────────────────────────────────────────────────────────────────────────

export interface Entrada {
  id: string;
  consumo: Consumo;
  /** Sin nada unido todavía. */
  suelto: boolean;
  creado: number;
}
/** Una posible pareja. El cliente elige, quitando las que la persona ya contestó. */
export interface Pareja {
  sostiene: string;
  llega: string;
  nivel: Nivel;
  tiempo: number;
  importe: number;
  creado: number;
}

export function parejasPosibles(entradas: Entrada[], e: Entorno): Pareja[] {
  const out: Pareja[] = [];
  entradas.forEach((a, i) => {
    for (const b of entradas.slice(i + 1)) {
      if (!a.suelto && !b.suelto) continue;
      const llega = a.suelto && b.suelto ? (a.creado > b.creado ? a : b) : a.suelto ? a : b;
      const sostiene = llega === a ? b : a;
      const c = comparar(llega.consumo[0] as Candidato, sostiene.consumo, e);
      if (c.nivel > 0) {
        out.push({ sostiene: sostiene.id, llega: llega.id, nivel: c.nivel, tiempo: c.tiempo, importe: c.importe, creado: sostiene.creado });
      }
    }
  });
  return out;
}

// ─── «¿Es tu pago «Netflix»?» ─────────────────────────────────────────────────────────────────────────────────

export interface Planificado {
  pago: string;
  nombre: string;
  /** Comercios que la persona ya confirmó para este pago. */
  alias: string[];
  importe: number;
  moneda: string | null;
  estimado: boolean;
  cuenta: string | null;
  vence: number;
  ocupadas: string[];
}
export interface PagoPosible {
  llega: string;
  pago: string;
  nivel: Nivel;
  importe: number;
  dias: number;
}

const conPalabras = (v: string | null | undefined): v is string => palabrasDeComercio(v).length > 0;

function identidad(comercios: string[], p: Planificado): Nivel {
  const llegan = comercios.filter(conPalabras);
  if (!llegan.length) return 0;
  const alias = p.alias.filter(conPalabras);
  if (llegan.some((m) => alias.some((a) => seParecen(m, a)))) return 2;
  if (!conPalabras(p.nombre)) return 0;
  if (llegan.some((m) => seParecen(m, p.nombre))) return 1;
  const alguna = (v: string, de: string[]) => palabrasDeComercio(v).some((w) => de.includes(w));
  return llegan.some((m) => alguna(m, ["apple", "itunes"])) && alguna(p.nombre, ["apple", "icloud", "itunes"]) ? 1 : 0;
}

export function compararConPago(consumo: Consumo, p: Planificado, e: Entorno): PagoPosible | null {
  const r = resolver(consumo);
  const dias = Math.abs(diasEntre(diaDe(p.vence, e.tz), diaDe(r.fecha, e.tz)));
  let real = Math.abs(r.importe);
  let tope: Nivel = 2;
  if (r.moneda && p.moneda && r.moneda !== p.moneda) {
    const c = e.convertir(real, r.moneda, p.moneda, r.fecha);
    if (!c) return null;
    real = Math.abs(c.importe);
    tope = 1;
  } else if (!r.moneda || !p.moneda) tope = 1;
  const esperado = Math.abs(p.importe);
  if (!(real > 0)) return null;
  let importe: Nivel;
  let distancia = 1;
  if (!(esperado > 0)) importe = p.estimado ? 2 : 0;
  else {
    distancia = Math.abs(real - esperado) / esperado;
    const razon = real / esperado;
    if (p.estimado) importe = razon >= 0.5 - EPS && razon <= 2 + EPS ? 2 : 0;
    else importe = Math.abs(real - esperado) <= 0.01 + EPS ? 2 : distancia <= 0.25 + EPS ? 1 : 0;
  }
  const nivel = min(
    identidad(consumo.map((c) => c.comercio ?? ""), p),
    signo(r.importe, p.importe === 0 ? r.importe : p.importe),
    dias <= 5 ? 2 : 0,
    importe,
    tope,
    r.cuenta && p.cuenta && r.cuenta !== p.cuenta ? 1 : 2,
    consumo.some((c) => p.ocupadas.includes(c.fuente)) ? 0 : 2,
  );
  return nivel > 0 ? { llega: "", pago: p.pago, nivel, importe: distancia, dias } : null;
}

export function pagosPosibles(entradas: Entrada[], planificados: Planificado[], e: Entorno): PagoPosible[] {
  const out: PagoPosible[] = [];
  for (const x of entradas) {
    for (const p of planificados) {
      const c = compararConPago(x.consumo, p, e);
      if (c) out.push({ ...c, llega: x.id });
    }
  }
  return out;
}

// ─── Unir y separar ───────────────────────────────────────────────────────────────────────────────────────────

/** Los campos que quedan en el que sostiene (`InboxJoinLogic.mergedFields`). */
export function camposUnidos(actual: Campos, llega: Campos, consumo: Consumo): Campos {
  const r = resolver(consumo);
  const out: Campos = { ...actual, amount: r.importe, date: r.fecha };
  const comercio = r.comercio?.trim();
  if (comercio && consumo[0]?.fuente !== "planned") out.note = comercio;
  const cuenta = actual.accountShortcutID ?? llega.accountShortcutID;
  const sub = actual.subcategoryShortcutID ?? llega.subcategoryShortcutID;
  if (cuenta) out.accountShortcutID = cuenta;
  if (sub) out.subcategoryShortcutID = sub;
  if (!cuenta) {
    const moneda = r.moneda ?? actual.cachedCurrencyCode ?? llega.cachedCurrencyCode;
    if (moneda) out.cachedCurrencyCode = moneda;
  }
  return out;
}

const igual = (a: unknown, b: unknown) => {
  const n = (v: unknown) => (v === null || v === undefined || v === "" ? null : typeof v === "string" ? v.toLowerCase() : v);
  const x = n(a);
  const y = n(b);
  return typeof x === "number" && typeof y === "number" ? Math.abs(x - y) < 0.005 : x === y;
};

/**
 * Lo que recupera el que sostenía: cada campo vuelve a como estaba antes de unir, salvo el que la persona cambió después.
 * Devuelve solo los campos que cambian.
 */
export function camposAlSeparar(actual: Campos, r: RegistroDeUnion): Partial<Record<keyof Campos, string | number | null>> {
  const out: Partial<Record<keyof Campos, string | number | null>> = {};
  const claves: (keyof Campos)[] = ["note", "amount", "date", "accountShortcutID", "subcategoryShortcutID"];
  for (const k of claves) {
    const despues = r.holderAfter[k];
    const antes = r.holderBefore[k];
    // El servidor guarda milisegundos enteros y el registro, los decimales del teléfono.
    const mismo = (a: unknown, b: unknown) =>
      k === "note" ? a === b : k === "date" && typeof a === "number" && typeof b === "number" ? Math.abs(a - b) < 2 : igual(a, b);
    if (mismo(actual[k], despues) && !mismo(antes, actual[k])) out[k] = antes ?? null;
  }
  return out;
}
