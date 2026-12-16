import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { TASKS } from "../../src/ai/tasks";
import { analyticsEngineSink, usageRecord } from "../../src/ai/usage";
import { MAIL_USAGE_TASK } from "../../src/mail/email";

/**
 * Costo por función de IA (lote T01, 16-dic-2026). El registro de cada llamada ya existía desde el 2026-11-04
 * (`src/ai/usage.ts`, su prueba de fondo en `test/ai.caps-and-usage.test.ts`); aquí se fija lo que necesita el panel
 * para sacar el costo POR FUNCIÓN sin enseñar nada de nadie:
 *   1. el punto que se guarda, para CADA tarea del gateway, lleva solo función, categoría, proveedor, modelo, motivo de
 *      fin, estado, tokens, duración e intentos: nada del contenido ni de la persona;
 *   2. toda tarea tiene su nombre en el panel (`panel/src/labels.ts`), o su fila de costo saldría con el slug.
 */
const PRIVADO = ["supermercado Wong 84,50", "jurgen@example.com", "unit-device-costo", "eyJhbGciOiJIUzI1NiJ9.x.y", "respuesta: gasto"];

function puntoDe(task: string) {
  const points: AnalyticsEngineDataPoint[] = [];
  const sink = analyticsEngineSink({ writeDataPoint: (p: AnalyticsEngineDataPoint) => void points.push(p) } as AnalyticsEngineDataset);
  const info = TASKS[task as keyof typeof TASKS];
  sink.record(
    usageRecord({
      task,
      category: info.category ?? "",
      provider: "openai",
      model: "gpt-6-luna",
      status: 200,
      finishReason: "stop",
      usage: { inputTokens: 1000, cachedInputTokens: 200, outputTokens: 80, reasoningTokens: 0 },
      ms: 900,
      attempts: 1,
    }),
  );
  return { point: points[0], info };
}

describe("costo por función: lo que se guarda de cada llamada", () => {
  const tasks = Object.keys(TASKS);

  it("hay tareas que probar", () => {
    expect(tasks.length).toBeGreaterThan(10);
  });

  it.each(tasks)("%s: función, modelo y tokens de entrada y salida, y nada más", (task) => {
    const { point, info } = puntoDe(task);
    expect(point.blobs).toEqual([task, info.category ?? "", "openai", "gpt-6-luna", "stop"]);
    expect(point.doubles).toEqual([200, 1000, 200, 80, 0, 900, 1, 1]);
    expect(point.indexes).toEqual([task]);
    expect(Object.keys(point).sort()).toEqual(["blobs", "doubles", "indexes"]);
  });

  it("el registro no tiene dónde guardar contenido ni identidad: usageRecord ignora lo que no es suyo", () => {
    // Aunque una ruta le pasara de más (mensajes, respuesta, keyId, JWT, correo), el registro no lo copia.
    const args = {
      task: "chat.answer",
      category: "chat",
      provider: "openai",
      model: "gpt-6.1-sol",
      status: 200,
      finishReason: "stop",
      usage: { inputTokens: 10, cachedInputTokens: 0, outputTokens: 5, reasoningTokens: 0 },
      ms: 1,
      attempts: 1,
      messages: [{ role: "user", content: PRIVADO[0] }],
      email: PRIVADO[1],
      keyId: PRIVADO[2],
      jwt: PRIVADO[3],
      output: PRIVADO[4],
    } as Parameters<typeof usageRecord>[0];
    const dump = JSON.stringify(usageRecord(args));
    for (const s of PRIVADO) expect(dump).not.toContain(s);
  });
});

describe("costo por función: el panel sabe nombrar cada tarea", () => {
  const labels = readFileSync(new URL("../../../panel/src/labels.ts", import.meta.url), "utf8");
  const block = labels.slice(labels.indexOf("export const TASK_LABELS"), labels.indexOf("};", labels.indexOf("export const TASK_LABELS")));
  const named = new Set([...block.matchAll(/"([a-z]+(?:\.[a-z]+)+)":/g)].map((m) => m[1]));

  it.each(Object.keys(TASKS))("%s tiene nombre en panel/src/labels.ts", (task) => {
    expect(named.has(task)).toBe(true);
  });

  it("la lectura de correos (src/mail/email.ts, fuera de TASKS) también", () => {
    expect(named.has(MAIL_USAGE_TASK)).toBe(true);
  });
});
