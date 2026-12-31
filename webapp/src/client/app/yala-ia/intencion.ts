/**
 * Qué quiere hacer la persona con lo que escribió en el chat: anotar, crear algo o preguntar (BAN-08 y BAN-41, YAL-861).
 *
 * Se decide aquí, en la página, con las reglas del iPhone (`ChatGuidedIntentDetector` y sus hermanos, `patrones.ts`): al instante, sin
 * mandar nada y sin gastar una pregunta. Lo que estas reglas no ven claro sale como `duda` y lo decide el modelo en la misma llamada del
 * chat (`promptDeChat`, en el Worker).
 *
 * Cuando pide crear algo, además se lee lo que la frase ya dice —monto, moneda, período, categorías, nombre— para abrir el formulario
 * relleno. La persona lo revisa y lo guarda ella: el chat nunca guarda nada solo.
 *
 * Todo es puro: lo que hace falta saber de la persona llega en `Catalogo`.
 */
import type { CosaQueCrear } from "../api";
import { NOMBRES, PALABRAS } from "./palabras";
import * as P from "./patrones";

export interface Catalogo {
  idioma: string;
  /** La divisa principal. */
  divisa: string;
  /** Las de sus cuentas activas. */
  divisas: readonly string[];
  categorias: readonly { id: string; nombre: string; es_ingreso: boolean; oculta: boolean; subcategorias: readonly { id: string; nombre: string; oculta: boolean }[] }[];
  grupos: readonly { id: string; nombre: string; archivado: boolean; personas: readonly { nombre: string }[] }[];
}

export type Periodo = "weekly" | "monthly" | "yearly";
export type FrecuenciaDicha = "daily" | Periodo | "once";

/** Lo que la frase ya dice. Cada formulario toma lo suyo. */
export interface Dicho {
  nombre?: string;
  monto?: number;
  divisa?: string;
  periodo?: Periodo;
  /** Subcategorías elegidas: las nombradas o, si nombró la categoría, todas las suyas. */
  subcategorias?: string[];
  frecuencia?: FrecuenciaDicha;
  cada?: number;
  dia?: number;
  /** El `tipo` de cuenta que guarda Yala. */
  tipoDeCuenta?: "Tarjeta de crédito" | "Cuenta de ahorros" | "Cuenta corriente" | "Efectivo";
  /** «Agrega una subcategoría en Mascotas»: la categoría donde va. */
  esSubcategoria?: boolean;
  categoria?: string;
  nombres?: string[];
  tipoDeFavorito?: "gasto" | "ingreso" | "transferencia";
  grupo?: string;
  /** Con quiénes fue el gasto de grupo, como se dijeron; `@me` es quien escribe (YAL-936). */
  personas?: string[];
}

export type Intencion = { tipo: "crear"; que: CosaQueCrear; dicho: Dicho } | { tipo: "registrar" } | { tipo: "preguntar" } | { tipo: "ambiguo" } | { tipo: "duda" };

// ─── El texto ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Minúsculas y sin tildes, como `ChatGuidedIntentDetector.fold`. */
export function plegar(s: string): string {
  return s.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().replaceAll("ł", "l").replaceAll("\u00a0", " ").trim();
}

const casa = (s: string, patrones: readonly RegExp[]) => patrones.some((r) => r.test(s));
const conCifra = (s: string) => /\d/.test(s);
const sinPuntos = (s: string) => s.replace(/^[\p{P}\p{S}]+|[\p{P}\p{S}]+$/gu, "");
const inicial = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);
const palabrasDe = (s: string) => s.split(/\s+/).filter(Boolean);
/** `findLastIndex`, que los navegadores de 2022 no traen. */
function ultimoDonde(l: readonly string[], f: (w: string, i: number) => boolean): number {
  for (let i = l.length - 1; i >= 0; i--) if (f(l[i]!, i)) return i;
  return -1;
}
const escapar = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/** Dónde aparece esa palabra entera («pan» no casa con «pantalón»), o -1. */
export function donde(palabra: string, plegada: string): number {
  return palabra ? plegada.search(new RegExp(`(?<![\\p{L}\\p{N}])${escapar(palabra)}(?![\\p{L}\\p{N}])`, "u")) : -1;
}

/** Una pregunta sobre lo que ya hay. «¿Me ayudas a crear un presupuesto?» es un pedido. */
export function esPregunta(s: string): boolean {
  if (casa(s.replace(/^[¿¡\s]+/, ""), P.statusQuestionPatterns)) return true;
  return (s.startsWith("¿") || /[?？]$/.test(s)) && !casa(s, P.creationVerbPatterns);
}

// ─── Las piezas ───────────────────────────────────────────────────────────────────────────────────────────────

/** «1,200.50» → 1200.5 · «1.200,50» → 1200.5 · «1,200» → 1200 · «12,5» → 12.5. */
export function numeroEscrito(s: string): number | null {
  const [c, p] = [s.lastIndexOf(","), s.lastIndexOf(".")];
  let n = s;
  if (c >= 0 && p >= 0) {
    const decimal = c > p ? "," : ".";
    n = s.replaceAll(decimal === "," ? "." : ",", "").replace(decimal, ".");
  } else if (c >= 0 || p >= 0) {
    const sep = c >= 0 ? "," : ".";
    n = s.split(sep).length === 2 && s.length - s.lastIndexOf(sep) - 1 !== 3 ? s.replace(sep, ".") : s.replaceAll(sep, "");
  }
  const v = Number(n);
  return Number.isFinite(v) ? v : null;
}

const MONTO = /(s\/\.?|r\$|\$|€|£|¥|usd|pen|eur)?\s*(\d+(?:[.,]\d+)*)\s*(k\b|mil\b|lucas\b|万|萬|千)?\s*(soles|sol\b|dolares|dollars|bucks|usd|euros?|eur|pesos|reales|reais|pen|s\/|libras|pounds|€|£|¥|zl\b|円|元)?/gi;
const TIEMPO = /^\s*(dias?|semanas?|meses|mes|anos?|veces|horas?|days?|weeks?|months?|years?|times|hours?|semaines?|mois|jours?|wochen|tage|monate|jahre|giorni|settimane|mesi|vezes|dagen|weken|maanden|dni|tygodni\w*|miesi\w*|%)/i;

interface MontoDicho {
  valor: number;
  conMoneda: boolean;
  /** Las cifras a secas, sin moneda ni «mil» ni «万». */
  crudo: string;
}

/** Los montos de la frase, sin las cantidades de tiempo («2 semanas»). */
function montos(s: string): MontoDicho[] {
  const out: MontoDicho[] = [];
  for (const m of s.matchAll(MONTO)) {
    if (TIEMPO.test(s.slice(m.index + m[0].length))) continue;
    const v = numeroEscrito(m[2]!);
    if (v === null || v <= 0) continue;
    out.push({ valor: m[3] ? v * (/[万萬]/.test(m[3]) ? 10_000 : 1000) : v, conMoneda: !!(m[1] || m[4]), crudo: m[2]! });
  }
  return out;
}

/** El número que lleva moneda al lado; si ninguno, el mayor. */
export function montoDicho(s: string): number | null {
  const todos = montos(s);
  return todos.find((m) => m.conMoneda)?.valor ?? (todos.length ? Math.max(...todos.map((m) => m.valor)) : null);
}

const MONEDAS: readonly [RegExp, string][] = [
  [/(s\/|\bsoles?\b|\bpen\b)/, "PEN"],
  [/(\bdolares?\b|\bdollars?\b|\busd\b|\bbucks\b|us\$)/, "USD"],
  [/(€|\beuros?\b|\beur\b)/, "EUR"],
  [/(r\$|\breales\b|\breais\b|\bbrl\b)/, "BRL"],
  [/(£|\blibras\b|\bpounds?\b|\bgbp\b)/, "GBP"],
  [/(\bzl\b|\bzlotys?\b|\bpln\b)/, "PLN"],
];

/** La moneda nombrada. El «$» a secas no decide: lo usan muchas. */
export function monedaDicha(s: string, principal: string): string | null {
  const m = MONEDAS.find(([r]) => r.test(s));
  if (m) return m[1];
  return /\bpesos?\b/.test(s) && ["MXN", "ARS", "COP", "CLP", "UYU", "DOP", "PHP"].includes(principal) ? principal : null;
}

export function periodoDicho(s: string): Periodo | null {
  if (casa(s, P.weeklyPatterns)) return "weekly";
  if (casa(s, P.yearlyPatterns)) return "yearly";
  return casa(s, P.monthlyPatterns) ? "monthly" : null;
}

const CADA: readonly [string, FrecuenciaDicha][] = [
  ["(?:dias|days|dia|day)", "daily"],
  ["(?:semanas|weeks|semana|week)", "weekly"],
  ["(?:meses|months|mes|month|mois|monate|mesi|maanden)", "monthly"],
];

/** «cada 2 semanas», «cada 15 días», «quincenal». `texto`: lo que se quita antes de buscar el monto. */
function cadaCuanto(s: string): { frecuencia: FrecuenciaDicha; cada: number; texto: string } | null {
  for (const [unidad, frecuencia] of CADA) {
    const m = new RegExp(`\\b(?:cada|every|a\\s+cada|toutes\\s+les|alle|ogni|elke|co)\\s+(\\d{1,3})\\s+${unidad}\\b`).exec(s);
    const n = Number(m?.[1]);
    if (m && n >= 1 && n <= 365) return { frecuencia, cada: n, texto: m[0] };
  }
  const q = /\b(quincenal(?:es|mente)?|cada\s+otra\s+semana|every\s+other\s+week|biweekly|bi-weekly|fortnightly|quinzenal)\b/.exec(s);
  return q ? { frecuencia: "weekly", cada: 2, texto: q[0] } : null;
}

const DIA_DEL_MES = [
  /\b(?:el\s+)?dia\s+(\d{1,2})\b/,
  /\bel\s+(\d{1,2})\s+de\s+cada\s+mes\b/,
  /\b(?:todos\s+los|cada)\s+(\d{1,2})\b(?!\s*(?:soles|dolares|euros|pesos|%|s\/|usd|eur|\.|,\d|dias|semanas|meses|anos))/,
  /\bel\s+(\d{1,2})\b(?=\s*(?:$|de\s+cada|del\s+mes|,|\.|y\b))/,
  /\bon\s+the\s+(\d{1,2})(?:st|nd|rd|th)?\b/,
  /\bevery\s+(\d{1,2})(?:st|nd|rd|th)\b/,
  /\ble\s+(\d{1,2})\s+(?:de\s+chaque|du)\s+mois\b/,
  /\b(?:am|jede[mn]?|kazdego)\s+(\d{1,2})\.(?=\s)/,
  /(?:毎月|每月|每个月)\s*(\d{1,2})\s*[日号]/,
];

function diaDelMes(s: string): { dia: number; texto: string } | null {
  for (const r of DIA_DEL_MES) {
    const m = r.exec(s);
    const n = Number(m?.[1]);
    if (m && n >= 1 && n <= 31) return { dia: n, texto: m[0] };
  }
  return null;
}

/** Lo que sigue a «llamada», «que se llame», «called»: hasta cuatro palabras, con la mayúscula de la frase. */
export function nombreLlamado(texto: string): string | null {
  const crudas = palabrasDe(texto);
  const pleg = crudas.map((w) => sinPuntos(plegar(w)));
  const ancla = ultimoDonde(pleg, (w) => P.calledAnchors.has(w));
  if (ancla < 0) return null;
  const out: string[] = [];
  for (let i = ancla + 1; i < crudas.length && out.length < 4; i++) {
    const w = pleg[i]!;
    if (out.length === 0 && P.calledSkips.has(w)) continue;
    if (!w || P.nameStopsAfterCalled.has(w) || conCifra(w)) break;
    out.push(sinPuntos(crudas[i]!));
  }
  return out.length ? inicial(out.join(" ")) : null;
}

/** El nombre del pago: lo que sigue a «pagar», «pago de», «suscripción a», hasta una cifra o una palabra de tiempo. */
export function nombreDelPago(texto: string): string | null {
  const crudas = palabrasDe(texto);
  const pleg = crudas.map((w) => sinPuntos(plegar(w)));
  const ancla = pleg.findIndex((w) => P.nameAnchors.has(w));
  if (ancla < 0) return null;
  const out: string[] = [];
  for (let i = ancla + 1; i < crudas.length && out.length < 3; i++) {
    const w = pleg[i]!;
    if (out.length === 0 && P.nameSkips.has(w)) continue;
    if (!w || conCifra(w) || P.nameStops.has(w) || crudas[i]!.startsWith("$")) break;
    out.push(sinPuntos(crudas[i]!));
  }
  return out.length ? inicial(out.join(" ")) : null;
}

/** Nombres separados por comas o «y»: «Veterinario y Comida» → [Veterinario, Comida]. */
function listaDeNombres(crudas: readonly string[]): string[] {
  const out: string[] = [];
  let actual: string[] = [];
  const cerrar = () => {
    if (actual.length) out.push(inicial(actual.join(" ")));
    actual = [];
  };
  for (const cruda of crudas) {
    const limpia = sinPuntos(cruda);
    const w = plegar(limpia);
    if (!w) continue;
    if (P.joinWords.has(w)) cerrar();
    else if (actual.length > 0 || !P.nameFillers.has(w)) {
      if (actual.length < 3) actual.push(limpia);
      if (cruda.endsWith(",")) cerrar();
    }
  }
  cerrar();
  return out.filter((n, i) => out.findIndex((x) => plegar(x) === plegar(n)) === i);
}

// ─── Las categorías ───────────────────────────────────────────────────────────────────────────────────────────

/** Las palabras del día a día de una categoría sembrada («café» → Restaurantes), en el idioma de la página. */
function delDiaADia(nombre: string, idioma: string): readonly string[] {
  const n = plegar(nombre);
  const semilla = Object.keys(NOMBRES).find((k) => NOMBRES[k]!.includes(n));
  return semilla ? (PALABRAS[idioma]?.[semilla] ?? []) : [];
}

type Cat = Catalogo["categorias"][number];

function subcategoriasNombradas(s: string, c: Catalogo, deIngreso?: boolean): { cat: Cat; id: string; nombre: string; porNombre: boolean; pos: number }[] {
  return c.categorias
    .filter((k) => !k.oculta && (deIngreso === undefined || k.es_ingreso === deIngreso))
    .flatMap((cat) =>
      cat.subcategorias.flatMap((x) => {
        if (x.oculta) return [];
        const n = plegar(x.nombre);
        const porNombre = n.length >= 3 ? donde(n, s) : -1;
        const otras = delDiaADia(x.nombre, c.idioma).filter((w) => w.length >= 3).map((w) => donde(w, s)).filter((p) => p >= 0);
        const pos = porNombre >= 0 ? porNombre : otras.length ? Math.min(...otras) : -1;
        return pos >= 0 ? [{ cat, id: x.id, nombre: x.nombre, porNombre: porNombre >= 0, pos }] : [];
      }),
    )
    .sort((a, b) => a.pos - b.pos);
}

/**
 * Lo que un presupuesto cuenta: «taxi» nombra una subcategoría y solo esa entra; «comida» es una palabra del día a día y entra toda su
 * categoría, como en el iPhone.
 */
function delPresupuesto(s: string, c: Catalogo): { ids: string[]; nombre: string | null } {
  const ids: string[] = [];
  const nombres: string[] = [];
  const subs = subcategoriasNombradas(s, c, false);
  for (const cat of c.categorias) {
    if (cat.oculta || cat.es_ingreso) continue;
    const n = plegar(cat.nombre);
    const entera = n.length >= 3 && donde(n, s) >= 0;
    const suyas = subs.filter((x) => x.cat.id === cat.id);
    const sueltas = suyas.filter((x) => x.porNombre);
    if (!entera && suyas.length === 0) continue;
    if (!entera && sueltas.length > 0) {
      ids.push(...sueltas.map((x) => x.id));
      nombres.push(...sueltas.map((x) => x.nombre));
    } else {
      ids.push(...cat.subcategorias.filter((x) => !x.oculta).map((x) => x.id));
      nombres.push(cat.nombre);
    }
  }
  return { ids, nombre: nombres.length ? nombres.slice(0, 2).join(", ") : null };
}

// ─── Qué se pide crear ────────────────────────────────────────────────────────────────────────────────────────

/** `ChatGuidedIntentDetector.kind(of:)` y `detect`: qué guiado, o `null`. */
export function queCrear(texto: string, c: Catalogo): CosaQueCrear | null {
  const s = plegar(texto);
  if (!s || esPregunta(s) || casa(s, P.viewingPatterns)) return null;
  const lo_pide = casa(s, P.creationVerbPatterns) || conCifra(s);
  if (casa(s, P.budgetNounPatterns)) return lo_pide ? "presupuesto" : null;
  if (casa(s, P.favoriteRequestPatterns)) return "favorito";
  if (casa(s, P.categoryRequestPatterns)) return "categoria";
  if (casa(s, P.accountRequestPatterns) && !casa(s, P.notAnAccountPatterns)) return "cuenta";
  if (casa(s, P.groupCreatePatterns)) return "grupo";
  if (casa(s, P.openingBalancePatterns)) return "deuda_de_antes";
  if (conCifra(s) && casa(s, P.groupExpensePatterns)) return "gasto_de_grupo";
  if (casa(s, P.paymentRequestPatterns)) return "pago";
  if (casa(s, P.scheduledPaymentPatterns) && lo_pide) return "pago";
  if (casa(s, P.budgetSavingPatterns)) return "presupuesto";
  return montoDicho(s) !== null && grupoDeLaFrase(s, c, true) ? "gasto_de_grupo" : null;
}

/** El grupo nombrado, o el único donde está la persona nombrada detrás de «con» o «entre». `soloPersonas`: no mira nombres de grupo. */
function grupoDeLaFrase(s: string, c: Catalogo, soloPersonas = false): string | null {
  const vivos = c.grupos.filter((g) => !g.archivado);
  const nombrados = vivos.filter((g) => plegar(g.nombre).length >= 3 && donde(plegar(g.nombre), s) >= 0);
  if (!soloPersonas && nombrados.length === 1) return nombrados[0]!.id;
  const fichas = s.split(/[\s,;]+/).map(sinPuntos).filter(Boolean);
  const conEsa = vivos.filter((g) =>
    g.personas.some((p) => {
      const n = plegar(p.nombre).split(/\s+/)[0] ?? "";
      const i = n.length >= 3 ? fichas.indexOf(n) : -1;
      return i > 0 && fichas.slice(Math.max(0, i - 3), i).some((w) => P.groupCompanyWords.has(w));
    }),
  );
  return conEsa.length === 1 ? conEsa[0]!.id : null;
}

/** «grupo para el viaje a Cusco» → «Viaje a Cusco». */
function nombreDelGrupo(texto: string): string | null {
  const crudas = palabrasDe(texto);
  const pleg = crudas.map((w) => sinPuntos(plegar(w)));
  const sust = pleg.findIndex((w) => P.groupNounWords.has(w));
  const ancla = sust < 0 ? -1 : pleg.findIndex((w, i) => i > sust && P.groupForWords.has(w));
  if (ancla < 0) return null;
  const out: string[] = [];
  for (let i = ancla + 1; i < crudas.length && out.length < 4; i++) {
    const w = pleg[i]!;
    if (!w || P.groupStopWords.has(w) || conCifra(w)) break;
    if (out.length === 0 && P.groupArticles.has(w)) continue;
    out.push(sinPuntos(crudas[i]!));
  }
  return out.length ? inicial(out.join(" ")) : null;
}

/** Lo que fue un gasto de grupo: lo que sigue a la cifra («120 de la cena» → «Cena») o lo que la precede. */
export function descripcionDelGasto(texto: string, grupo: string | null): string | null {
  const crudas = palabrasDe(texto);
  const pleg = crudas.map((w) => sinPuntos(plegar(w)));
  const num = pleg.findIndex(conCifra);
  if (num < 0) return null;
  const suelta = (w: string) => P.groupLinkWords.has(w) || P.groupArticles.has(w);
  const juntar = (desde: number, hasta: number): string | null => {
    const out: string[] = [];
    for (let i = desde; i < hasta && out.length < 4; i++) {
      const w = pleg[i]!;
      // Detrás de «con» o «entre» van las personas.
      if (P.groupCompanyWords.has(w)) break;
      if (out.length === 0 && (!w || P.groupCurrencyWords.has(w) || P.groupStopWords.has(w) || suelta(w))) continue;
      if (!w || conCifra(w) || P.groupStopWords.has(w) || P.groupCurrencyWords.has(w) || P.groupExpenseVerbs.has(w) || /^(divid|repart|split|partir)/.test(w)) break;
      out.push(sinPuntos(crudas[i]!));
      if (/[,;]$/.test(crudas[i]!)) break;
    }
    while (out.length && suelta(plegar(out[out.length - 1]!))) out.pop();
    const n = out.join(" ");
    return n && (!grupo || plegar(n) !== plegar(grupo)) ? inicial(n) : null;
  };
  return juntar(num + 1, pleg.length) ?? juntar(ultimoDonde(pleg.slice(0, num), (w) => P.groupExpenseVerbs.has(w)) + 1, num);
}

const TIPOS_DE_CUENTA: readonly [RegExp, NonNullable<Dicho["tipoDeCuenta"]>][] = [
  [/\b(tarjetas?|credit\s*cards?|cards?|cartao|cartoes|cartes?|kreditkarten?|karten?|carta|kaart|creditcard|kart[ay])\b|カード|信用卡/, "Tarjeta de crédito"],
  [/\b(ahorros?|savings|poupanca|epargne|spar\w*|risparmi\w*|spaar\w*|oszczednosc\w*)\b|貯蓄|储蓄/, "Cuenta de ahorros"],
  [/\b(corriente|checking|current\s+account|conta\s+corrente|compte\s+courant|girokonto|conto\s+corrente|betaalrekening|konto\s+osobiste)\b|当座|活期/, "Cuenta corriente"],
  [/\b(efectivo|cash|dinheiro|especes|bargeld|contanti|contant|gotowk\w*)\b|現金|现金/, "Efectivo"],
];

const TIPOS_DE_FAVORITO: readonly [RegExp, NonNullable<Dicho["tipoDeFavorito"]>][] = [
  [/\b(transferencias?|transfers?|virements?|uberweisung\w*|trasferiment\w*|overschrijving\w*|przelew\w*)\b|振替|转账/, "transferencia"],
  [/\b(ingresos?|incomes?|receitas?|revenus?|einnahmen?|entrat[ae]|inkomsten?|przychod\w*|sueldo|salario|salary)\b|収入|收入/, "ingreso"],
  [/\b(gastos?|expenses?|despesas?|depenses?|ausgaben?|spes[ae]|uitgaven?|wydat\w*)\b|支出/, "gasto"],
];

const SUSTANTIVO_CATEGORIA = /^(sub-?|sous-|unter|sotto|pod)?(categorias?|categor(?:y|ies)|categories?|categori[ae]|categorieen|kategorie[n]?|kategori\w*)$/;

/** Lo que la frase ya dice de eso que quiere crear. */
export function loDicho(que: CosaQueCrear, texto: string, c: Catalogo): Dicho {
  const s = plegar(texto);
  const d: Dicho = {};
  const moneda = monedaDicha(s, c.divisa);
  if (moneda) d.divisa = moneda;
  const monto = montoDicho(s);
  switch (que) {
    case "presupuesto": {
      if (monto !== null) d.monto = monto;
      const p = periodoDicho(s);
      if (p) d.periodo = p;
      const cats = delPresupuesto(s, c);
      if (cats.ids.length) d.subcategorias = cats.ids;
      const nombre = nombreLlamado(texto) ?? cats.nombre;
      if (nombre) d.nombre = nombre;
      return d;
    }
    case "pago": {
      const cada = cadaCuanto(s);
      const sinCada = cada ? s.replace(cada.texto, " ") : s;
      const dia = diaDelMes(sinCada);
      // «Cada día 1» y «todo dia 5» son una vez al mes, aunque empiecen como «cada día».
      const f = cada?.frecuencia ?? (casa(s, P.oncePatterns) ? "once" : !dia && casa(s, P.dailyPatterns) ? "daily" : (periodoDicho(sinCada) ?? (dia ? "monthly" : null)));
      if (f) d.frecuencia = f;
      if (cada) d.cada = cada.cada;
      if (dia && f === "monthly") d.dia = dia.dia;
      const m = montoDicho(dia ? sinCada.replace(dia.texto, " ") : sinCada);
      if (m !== null) d.monto = m;
      const nombre = nombreLlamado(texto) ?? nombreDelPago(texto);
      if (nombre) d.nombre = nombre;
      const subs = subcategoriasNombradas(s, c, false);
      if (subs.length === 1) d.subcategorias = [subs[0]!.id];
      return d;
    }
    case "cuenta": {
      const tipo = TIPOS_DE_CUENTA.find(([r]) => r.test(s))?.[1];
      if (tipo) d.tipoDeCuenta = tipo;
      const nombre = nombreLlamado(texto);
      if (nombre) d.nombre = nombre;
      // «Una tarjeta con límite de 5000» no dice lo que se debe.
      if (monto !== null && tipo !== "Tarjeta de crédito" && (moneda || new Set([...c.divisas, c.divisa]).size <= 1)) d.monto = monto;
      return d;
    }
    case "categoria": {
      const crudas = palabrasDe(texto);
      const pleg = crudas.map((w) => sinPuntos(plegar(w)));
      d.esSubcategoria = casa(s, P.subcategoryNounPattern);
      const sust = pleg.findIndex((w) => SUSTANTIVO_CATEGORIA.test(w));
      if (sust < 0) return d;
      let fin = pleg.length;
      if (d.esSubcategoria) {
        const en = ultimoDonde(pleg, (w, i) => i > sust && P.insideWords.has(w));
        if (en > 0) {
          const resto = pleg.slice(en + 1).join(" ");
          const madre = c.categorias.find((k) => plegar(k.nombre).length >= 3 && donde(plegar(k.nombre), resto) >= 0);
          if (madre) d.categoria = madre.id;
          fin = en;
        }
        const nombres = listaDeNombres(crudas.slice(sust + 1, fin));
        if (nombres[0]) d.nombre = nombres[0];
        return d;
      }
      const con = pleg.findIndex((w, i) => i > sust && P.withWords.has(w));
      const nombres = listaDeNombres(crudas.slice(sust + 1, con > 0 ? con : fin));
      if (nombres[0]) d.nombre = nombres[0];
      if (con > 0) d.nombres = listaDeNombres(crudas.slice(con + 1));
      return d;
    }
    case "favorito": {
      const tipo = TIPOS_DE_FAVORITO.find(([r]) => r.test(s))?.[1];
      if (tipo) d.tipoDeFavorito = tipo;
      if (monto !== null) d.monto = monto;
      const nombre = nombreLlamado(texto);
      if (nombre) d.nombre = nombre;
      const subs = subcategoriasNombradas(s, c, tipo === "ingreso");
      if (tipo !== "transferencia" && subs.length === 1) d.subcategorias = [subs[0]!.id];
      return d;
    }
    case "grupo": {
      const nombre = nombreLlamado(texto) ?? nombreDelGrupo(texto);
      if (nombre) d.nombre = nombre;
      return d;
    }
    case "gasto_de_grupo":
    case "deuda_de_antes": {
      if (monto !== null) d.monto = monto;
      const grupo = grupoDeLaFrase(s, c);
      if (grupo) d.grupo = grupo;
      const nombre = que === "gasto_de_grupo" ? descripcionDelGasto(texto, c.grupos.find((g) => g.id === grupo)?.nombre ?? null) : null;
      if (nombre) d.nombre = nombre;
      const personas = que === "gasto_de_grupo" ? personasDelGasto(texto, c, grupo) : [];
      if (personas.length) d.personas = personas;
      return d;
    }
  }
}

const YO_DICHO = new Set(["yo", "mi", "me", "i", "eu", "mim", "moi", "ich", "mir", "io", "ik", "mij", "ja", "mna"]);
/** «Entre» reparte solo entre los nombrados; «con» suma a quien escribe. */
const ENTRE = new Set(["entre", "between", "zwischen", "tra", "fra"]);
/** Con lo que se paga, no con quién. */
const MEDIOS = new Set(["yape", "plin", "visa", "mastercard", "amex", "tarjeta", "efectivo", "paypal", "bizum", "nequi", "daviplata", "pix", "twint", "blik", "apple", "google", "bcp", "bbva", "interbank", "scotiabank", "nubank", "revolut"]);

/**
 * «Con Ana y Bruno» → `@me`, «Ana», «Bruno»; «entre Ana y Bruno» → los dos. Un nombre es una palabra con mayúscula, o en minúscula si así
 * se llama alguien del grupo. Vacío si no se nombró a nadie.
 */
export function personasDelGasto(texto: string, c: Catalogo, grupo: string | null | undefined): string[] {
  const crudas = palabrasDe(texto.replace(/[,;&]/g, " , "));
  const pleg = crudas.map((w) => sinPuntos(plegar(w)));
  const delGrupo = new Set((c.grupos.find((g) => g.id === grupo)?.personas ?? []).map((p) => plegar(p.nombre).split(/\s+/)[0]!));
  // «en» une nombres en neerlandés; en los demás idiomas dice dónde («con Ana en Starbucks»).
  const une = (i: number) => crudas[i] === "," || (P.groupJoinWords.has(pleg[i]!) && (pleg[i] !== "en" || c.idioma.startsWith("nl")));
  const esNombre = (i: number) => {
    const w = pleg[i];
    return !!w && !MEDIOS.has(w) && !conCifra(w) && (delGrupo.has(w) || /^\p{Lu}/u.test(sinPuntos(crudas[i]!)));
  };
  const salen: string[] = [];
  const pon = (n: string) => (salen.includes(n) ? null : salen.push(n));
  for (let i = 0; i < pleg.length; i++) {
    if (!P.groupCompanyWords.has(pleg[i]!)) continue;
    const dichos: string[] = [];
    for (let j = i + 1; j < pleg.length; j++) {
      if (une(j)) continue;
      if (YO_DICHO.has(pleg[j]!)) dichos.push("@me");
      else if (P.groupArticles.has(pleg[j]!) && j + 1 < pleg.length && esNombre(j + 1)) continue;
      else if (esNombre(j)) {
        // «Ana Torres»: nombre y apellido seguidos son una persona.
        let nombre = sinPuntos(crudas[j]!);
        while (j + 1 < pleg.length && /^\p{Lu}/u.test(crudas[j + 1]!) && esNombre(j + 1) && !delGrupo.has(pleg[j + 1]!)) nombre += ` ${sinPuntos(crudas[++j]!)}`;
        dichos.push(nombre);
      } else break;
    }
    if (!dichos.some((n) => n !== "@me")) continue;
    if (!ENTRE.has(pleg[i]!)) pon("@me");
    dichos.forEach(pon);
  }
  return salen;
}

// ─── Anotar o preguntar ───────────────────────────────────────────────────────────────────────────────────────

/** Un gasto o un ingreso que ya pasó, en primera persona (sin tildes). «Gasté», «me pagaron», «I bought», «j'ai payé». */
const YA_PASO = [
  /\b(gaste|pague|compre|cobre|recibi|deposite|me\s+(pagaron|depositaron|cobraron|costo))\b/,
  /\b(i\s+(just\s+)?(spent|paid|bought|got|received)|(spent|paid|bought|received)\b.*\d|got\s+paid)\b/,
  /\b(gastei|paguei|comprei|recebi)\b/,
  /\bj'?ai\s+(depense|paye|achete|recu)\b/,
  /\bich\s+habe\b.*\b(ausgegeben|bezahlt|gekauft|bekommen)\b/,
  /\bho\s+(speso|pagato|comprato|ricevuto)\b/,
  /\bik\s+heb\b.*\b(uitgegeven|betaald|gekocht|gekregen)\b/,
  /\b(wydal[ae]m|zaplacil[ae]m|kupil[ae]m|dostal[ae]m)\b/,
  /(使った|払った|買った|花了|付了|买了)/,
];

/** Habla de lo que ya hay, no de algo que anotar: el modelo lo contesta. */
const DE_ANALISIS =
  /\b(gastos|ingresos|categorias?|cuentas?|presupuestos?|resumen|promedio|total|top|ultim[oa]s?|mes|meses|semanas?|ano|anos|compara\w*|mas\s+que|menos\s+que|ahorr\w*|meta|metas|saldo|deuda|reporte|consejos?|ayuda|expenses|income|categor(?:y|ies)|accounts?|budgets?|summary|average|last|month|months|weeks?|years?|compare|more\s+than|less\s+than|saving|savings|balance|debt|report|tips?|help|despesas|receitas|contas?|orcamento|resumo|media|ultimos|depenses|revenus|comptes?|budget|moyenne|dernier\w*|mois|ausgaben|einnahmen|konten|konto|durchschnitt|letzte\w*|monat\w*|spese|entrate|conti|conto|mese|mesi|uitgaven|inkomsten|rekening\w*|maand\w*|wydatki|przychody|miesiac\w*)\b/;

/** Empieza pidiendo algo que no es anotar: «dime», «muéstrame», «explícame», «quiero gastar menos». */
const PIDE =
  /^(dime|di|dame|muestra\w*|ensena\w*|explica\w*|calcula\w*|resume\w*|analiza\w*|quiero|puedo|puedes|necesito|debo|deberia|si|hola|gracias|tell|show|give|explain|calculate|analy[sz]e|can|could|should|if|hi|hello|thanks|i\s+want|i\s+need|me\s+diga|mostra\w*|montre\w*|zeig\w*|mostrami|toon|pokaz)\b/;

/** «Almuerzo 25», «Taxi 18 y café 9»: por cada cifra, de una a cinco palabras, y nada más. */
export function esFraseCorta(s: string): boolean {
  const todos = montos(s);
  if (todos.length === 0 || todos.length > 12 || DE_ANALISIS.test(s) || PIDE.test(s)) return false;
  // Un año suelto («viaje 2025») no es un monto.
  if (todos.some((m) => !m.conMoneda && /^(19|20)\d\d$/.test(m.crudo))) return false;
  // Una hora, una fecha o un porcentaje tampoco.
  if (/\d\s*[:/%]\s*\d|\d\s*%|\b(del?|al)\s+\d/.test(s.replace(/s\/\.?/g, ""))) return false;
  const palabras = palabrasDe(s.replace(MONTO, " ").replace(/[,;+&]/g, " ")).filter((w) => /\p{L}/u.test(w));
  return palabras.length >= 1 && palabras.length <= todos.length * 5;
}

/** «50 soles en mercado»: un monto delante y sin verbo. Puede ser un gasto o una duda, y se pregunta, como en el iPhone. */
const MONTO_DELANTE = /^\D{0,4}\d[\d.,]*\s*(k|mil|\p{L}+)?\s+(en|on|em|fur|bei|per|per\s+il|voor|na|pour|chez|at)\s+\p{L}/u;

/** «Recuérdame pagar…» en cada idioma: los patrones de la app cubren menos formas. `plegar` quita el dakuten: «リマインド» llega sin él. */
const RECORDATORIO = /\b(recuerdame|recordame|recordarme|remind\s+me|lembre-me|me\s+lembr[ea]|lembra-me|rappelle(z)?-moi|erinner[ne]?\s+mich|ricordami|herinner\s+me|przypom(nij|inaj)\s+mi)\b|リマイン|提醒/;

/** Qué quiere hacer con esa frase. */
export function intencionDe(texto: string, c: Catalogo): Intencion {
  const que = queCrear(texto, c);
  if (que) return { tipo: "crear", que, dicho: loDicho(que, texto, c) };
  const s = plegar(texto);
  if (!s) return { tipo: "duda" };
  const sinSignos = s.replace(/^[¿¡\s]+/, "");
  const pregunta = s.startsWith("¿") || /[?？]$/.test(s) || casa(sinSignos, P.unambiguousQuestionOpenings) || casa(sinSignos, P.affordabilityOpenings) || esPregunta(s);
  if (pregunta) return casa(s, P.registerVerbPatterns) ? { tipo: "duda" } : { tipo: "preguntar" };
  if (montoDicho(s) === null) return { tipo: "duda" };
  if (RECORDATORIO.test(s)) return { tipo: "crear", que: "pago", dicho: loDicho("pago", texto, c) };
  if (casa(s, P.registerVerbPatterns)) return { tipo: "registrar" };
  if (YA_PASO.some((r) => r.test(s)) && !DE_ANALISIS.test(s)) return { tipo: "registrar" };
  if (esFraseCorta(s)) return MONTO_DELANTE.test(s) ? { tipo: "ambiguo" } : { tipo: "registrar" };
  return { tipo: "duda" };
}
