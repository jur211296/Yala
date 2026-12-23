import { readRepoFile, swiftMultilineAfter } from "./swift";
import type { Grade } from "./grading";

/**
 * `statement.match` — la segunda pasada del conciliador (2.4, YAL-712, `ConciliadorIA`). El mensaje de sistema se lee del
 * Swift; el del usuario replica `ConciliadorIA.peticion` línea a línea (si cambias una, cambia la otra). Datos inventados.
 */
export interface MatchCase {
  id: string;
  /** Qué mide el caso, en una frase. */
  mide: string;
  moneda: string;
  /** [id, fecha con día de la semana, monto, texto del banco, nombre leído] */
  banco: [string, string, number, string, string][];
  /** [id, fecha con día de la semana, monto, nombre, categoría, nota] */
  yala: [string, string, number, string, string | null, string | null][];
  /** Los pares correctos, «b1=y1». Vacío: no hay ninguno y preguntar molesta. */
  expect: string[];
}

export const CONFIANZA_MINIMA = 0.6;

let cachedSystem: string | null = null;
export function matchSystemPrompt(): string {
  cachedSystem ??= swiftMultilineAfter(readRepoFile("Yala/App/Logic/Conciliador/ConciliadorIA.swift"), "static let sistema = ");
  return cachedSystem;
}

export function matchUserPrompt(c: MatchCase): string {
  return [
    `Moneda: ${c.moneda}`,
    "",
    "Cobros del banco (id | fecha | monto | texto del banco | nombre leído):",
    ...c.banco.map(([id, f, m, crudo, nombre]) => `- ${id} | ${f} | ${m.toFixed(2)} | ${crudo} | ${nombre}`),
    "",
    "Registros de Yala (id | fecha | monto | nombre | categoría | nota):",
    ...c.yala.map(([id, f, m, nombre, cat, nota]) => `- ${id} | ${f} | ${m.toFixed(2)} | ${nombre} | ${cat ?? "-"} | ${nota ?? "-"}`),
  ].join("\n");
}

export function matchBody(c: MatchCase): Record<string, unknown> {
  return {
    messages: [
      { role: "system", content: matchSystemPrompt() },
      { role: "user", content: matchUserPrompt(c) },
    ],
    model: "gpt-4.1-mini",
    response_format: { type: "json_object" },
    temperature: 0,
    stream: false,
  };
}

/** Lo que acepta la app: confianza de sobra, ids conocidos y cada id una vez, el más seguro primero. */
export function gradeMatch(content: string, c: MatchCase): Grade {
  let raw: { pairs?: { bank_id?: unknown; yala_id?: unknown; confidence?: unknown }[] };
  try {
    raw = JSON.parse(content);
  } catch {
    return { pass: false, appParsed: false, detail: { error: "json" } };
  }
  if (!Array.isArray(raw.pairs)) return { pass: false, appParsed: false, detail: { error: "forma" } };
  const usados = new Set<string>();
  const dichos: string[] = [];
  const conf = (p: { confidence?: unknown }) => (typeof p.confidence === "number" ? p.confidence : 0);
  for (const p of [...raw.pairs].filter((x) => conf(x) >= CONFIANZA_MINIMA).sort((a, b) => conf(b) - conf(a))) {
    const b = String(p.bank_id), y = String(p.yala_id);
    if (!c.banco.some((x) => x[0] === b) || !c.yala.some((x) => x[0] === y) || usados.has(b) || usados.has(y)) continue;
    usados.add(b).add(y);
    dichos.push(`${b}=${y}`);
  }
  // Lo que se pierde acaba duplicado; lo que sobra es una pregunta de más.
  const perdidos = c.expect.filter((x) => !dichos.includes(x));
  const deMas = dichos.filter((x) => !c.expect.includes(x));
  return { pass: perdidos.length === 0 && deMas.length === 0, appParsed: true, detail: { dichos, perdidos, deMas } };
}
