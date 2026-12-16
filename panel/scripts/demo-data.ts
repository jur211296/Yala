/**
 * Datos de PRUEBA para pintar el panel sin leer Analytics Engine (`npm run preview -- <html> --demo`). Sintéticos y
 * fijos (semilla constante): misma salida en cada corrida, para comparar capturas de antes y después. Nada de aquí sale
 * de un aparato real.
 *
 * Trae a propósito aparatos de versiones de prueba (`2.4`, sin publicar, y `lote4-prueba`) para ver que el panel los deja
 * fuera, y llamadas de IA de varias tareas y modelos para el costo por función.
 */
import { addDays, dayRange } from "../src/days";
import type { RawData } from "../src/ae";

export const DEMO_LAST_DAY = "2026-12-15";
export const DEMO_PUBLISHED = "2.3.1";

function rng(seed: number): () => number {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 2 ** 32;
  };
}

const FUNCTIONS = ["panel", "registros", "presupuestos", "estadisticas", "grupos", "chat", "voz", "foto"];
const CANARIES = ["cloudkitExportSucceeded", "routingIntentDeferred", "cloudkitExportFailed", "budgetFiltersAppearEmpty"];
const AI_TASKS: [string, string, number, number, number][] = [
  // tarea, modelo, llamadas/día de media, tokens de entrada y de salida por llamada
  ["mail.read", "gpt-6-luna", 5, 2200, 210],
  ["photo.read", "gpt-6-luna", 1.2, 3150, 150],
  ["insights.cards", "gpt-6-luna", 0.8, 2150, 810],
  ["chat.answer", "gpt-6.1-sol", 0.6, 4200, 520],
  ["trends.summary", "gpt-6.1-sol", 0.35, 1440, 280],
  ["text.parse", "gpt-6-luna", 0.5, 3300, 180],
  ["voice.transcribe", "gpt-transcribe", 0.5, 0, 0],
  ["receipt.photo", "gpt-6-luna", 0.2, 2340, 345],
];

export function demoRawData(from: string, toInclusive: string): RawData {
  const r = rng(20261216);
  const days = dayRange(from, toInclusive);
  const raw: RawData = { pings: [], registers: [], uses: [], canaries: [], gatewayCanaries: [], serverEvents: [], ai: [] };
  const installs = Array.from({ length: 70 }, (_, i) => {
    const app = i < 6 ? "2.4" : i === 6 ? "lote4-prueba" : i < 30 ? "2.3" : "2.3.1";
    const start = days[Math.floor(r() * (days.length - 10))];
    return { id: `demo${String(i).padStart(12, "0")}`, app, start, p: i < 7 ? 0.9 : 0.25 + r() * 0.55 };
  });
  for (const inst of installs) {
    raw.registers.push({ day: inst.start, install: inst.id, app: inst.app, kind: r() < 0.6 ? "cloud" : "local", mode: "bornCloud", n: 1 } as RawData["registers"][number]);
    for (const day of days) {
      if (day < inst.start || r() > inst.p) continue;
      raw.pings.push({ day, install: inst.id, app: inst.app });
      for (const fn of FUNCTIONS) if (r() < 0.35) raw.uses.push({ day, install: inst.id, app: inst.app, fn } as RawData["uses"][number]);
      for (const name of CANARIES) {
        if (r() < (name === "cloudkitExportFailed" ? 0.02 : 0.12)) {
          raw.canaries.push({ day, install: inst.id, app: inst.app, name, n: 1 + Math.floor(r() * 3) } as RawData["canaries"][number]);
        }
      }
    }
  }
  for (const day of days) {
    if (r() < 0.3) raw.gatewayCanaries.push({ day, name: "groupFanoutFailed", x: 1 });
    if (r() < 0.2) raw.serverEvents.push({ day, name: "aiQuotaExhausted", detail: r() < 0.5 ? "free|voice" : "pro|chat", n: 1 });
    for (const [task, model, perDay, inT, outT] of AI_TASKS) {
      const n = Math.round(perDay * (0.4 + r() * 1.2) * (day >= addDays(toInclusive, -20) ? 1.4 : 1));
      if (n > 0) {
        raw.ai.push({
          day,
          task,
          provider: "openai",
          model,
          ok: true,
          n,
          inputTokens: n * inT,
          cachedTokens: Math.round(n * inT * 0.2),
          outputTokens: n * outT,
        });
      }
      if (r() < 0.04) raw.ai.push({ day, task, provider: "openai", model, ok: false, n: 1, inputTokens: 0, cachedTokens: 0, outputTokens: 0 });
    }
  }
  return raw;
}
