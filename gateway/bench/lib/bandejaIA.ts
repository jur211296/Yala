import { readRepoFile, swiftMultilineAfter } from "./swift";
import type { Grade } from "./grading";

/**
 * `inbox.enrich` — la capa de IA liviana de la Bandeja (2.3.1, `BandejaIALogica`). El mensaje de sistema se lee del Swift
 * (`static let sistema = """…"""`); el del usuario replica `BandejaIALogica.peticion` línea a línea (si cambias una, cambia
 * la otra: el test `BandejaIABancoCasosTests` lee estos casos con la regla de la app).
 */

export interface InboxCandidate {
  id: string;
  nombre: string;
  importe: number;
  divisa: string | null;
  estimado: boolean;
  fecha: string;
  cuenta: string | null;
}

export interface InboxEnrichCase {
  id: string;
  via: "Apple Pay" | "aviso del banco" | "correo del banco";
  comercio: string;
  importe: number;
  divisa: string | null;
  fecha: string;
  medio: string | null;
  gasto: string[];
  cuentas: { nombre: string; clase: string; divisa: string }[];
  candidatas: InboxCandidate[];
  expect: {
    /** Nombres limpios aceptados (sin mayúsculas ni tildes); `null` dentro = se acepta que no dé nombre. */
    nombre: (string | null)[];
    subcategoria?: string | null;
    cuenta?: string | null;
    pareja: string | null;
  };
  /** Lo que da HOY la regla sin IA (`BandejaPlanificadoMatchLogic`), fijado por `BandejaIABancoCasosTests`. */
  reglas: { pareja: string | null };
}

let cachedSystem: string | null = null;
export function inboxSystemPrompt(): string {
  if (cachedSystem) return cachedSystem;
  const src = readRepoFile("Yala/App/Logic/BandejaIA/BandejaIALogica.swift");
  cachedSystem = swiftMultilineAfter(src, "static let sistema = ");
  return cachedSystem;
}

const money = (n: number, cur: string | null) => `${n.toFixed(2)}${cur ? ` ${cur}` : ""}`;

/** Réplica de `BandejaIALogica.peticion`. */
export function inboxUserPrompt(c: InboxEnrichCase): string {
  const l: string[] = ["Cargo:"];
  l.push(`- Vía: ${c.via}`);
  l.push(`- Comercio: ${c.comercio}`);
  l.push(`- Importe: ${money(c.importe, c.divisa)}`);
  l.push(`- Fecha: ${c.fecha}`);
  if (c.medio && c.medio.trim()) l.push(`- Medio de pago: ${c.medio.trim()}`);
  if (c.gasto.length > 0) l.push(`\nSubcategorías de GASTO de la persona: ${c.gasto.join(", ")}`);
  if (c.cuentas.length > 0) {
    l.push("\nCuentas de la persona (nombre | clase | divisa):");
    for (const a of c.cuentas) l.push(`- ${a.nombre} | ${a.clase} | ${a.divisa}`);
  }
  if (c.candidatas.length === 0) {
    l.push("\nCandidatas: ninguna.");
  } else {
    l.push("\nCandidatas (id | nombre | importe | fecha | cuenta):");
    for (const k of c.candidatas) {
      l.push(`- ${k.id} | ${k.nombre} | ${money(k.importe, k.divisa)}${k.estimado ? " (estimado)" : " (fijo)"} | ${k.fecha} | ${k.cuenta ?? "sin cuenta"}`);
    }
  }
  return l.join("\n");
}

export function inboxEnrichBody(c: InboxEnrichCase): Record<string, unknown> {
  return {
    messages: [
      { role: "system", content: inboxSystemPrompt() },
      { role: "user", content: inboxUserPrompt(c) },
    ],
    model: "gpt-4.1-mini",
    response_format: { type: "json_object" },
    temperature: 0,
    stream: false,
  };
}

const fold = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").trim().toLowerCase();
const num = (v: unknown) => (typeof v === "number" && Number.isFinite(v) ? v : 0);

/** Réplica de `BandejaIALogica.resultado` (nombre válido, listas y confianza ≥ 0,5 para la pareja) y la nota del caso. */
export function gradeInboxEnrich(content: string, c: InboxEnrichCase): Grade {
  let raw: Record<string, unknown>;
  try {
    raw = JSON.parse(content) as Record<string, unknown>;
  } catch {
    return { pass: false, appParsed: false, detail: { error: "json" } };
  }
  const str = (v: unknown) => (typeof v === "string" && v.trim() ? v.trim() : null);
  let nombre = str(raw.merchant_name);
  if (nombre && (nombre.length > 40 || !/\p{L}/u.test(nombre))) nombre = null;
  const inList = (v: string | null, list: string[]) => (v ? (list.find((x) => fold(x) === fold(v)) ?? null) : null);
  const sub = inList(str(raw.subcategory), c.gasto);
  const cuenta = inList(str(raw.account), c.cuentas.map((a) => a.nombre));
  const pid = str(raw.match)?.toLowerCase() ?? null;
  const pareja = pid && num(raw.match_confidence) >= 0.5 && c.candidatas.some((k) => k.id === pid) ? pid : null;

  const nameOK = c.expect.nombre.some((n) => (n === null ? nombre === null : nombre !== null && fold(n) === fold(nombre)));
  const subOK = c.expect.subcategoria === undefined || (c.expect.subcategoria === null ? sub === null : sub === c.expect.subcategoria);
  const accOK = c.expect.cuenta === undefined || (c.expect.cuenta === null ? cuenta === null : cuenta === c.expect.cuenta);
  const matchOK = pareja === c.expect.pareja;
  // Lo de antes: el nombre tal como llegaba y la pareja de la regla.
  const nameBefore = c.expect.nombre.some((n) => n !== null && fold(n) === fold(c.comercio));
  const matchBefore = c.reglas.pareja === c.expect.pareja;
  return {
    pass: nameOK && subOK && accOK && matchOK,
    appParsed: true,
    detail: { nombre, sub, cuenta, pareja, nameOK, subOK, accOK, matchOK, nameBefore, matchBefore },
  };
}
