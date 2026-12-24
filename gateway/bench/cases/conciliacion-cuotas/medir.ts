/**
 * La tabla de compras en cuotas de un estado de cuenta INVENTADO, leída con el modelo de `statement.read` (YAL-715).
 *
 *   cd gateway && npx vite-node bench/cases/conciliacion-cuotas/medir.ts [-- --reps 3]
 *
 * La petición es la de la app (se lee del Swift). Comprueba que las filas de la tabla llegan enteras en `installments`, que no
 * se cuelan en `transactions` y que los movimientos siguen completos. Gasta del saldo del banco: ~0,003 USD por lectura.
 */
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { ADAPTERS } from "../../../src/ai/providers";
import { ROUTES, type ManagedRoute } from "../../../src/ai/routes";
import { photoSystemPrompt } from "../../lib/appRequests";
import { interpolate, readRepoFile, swiftMultilineAfter } from "../../lib/swift";

const TABLA = [
  ["2026-09-14", 2400, 3, 12, 182.6, 51.74, 234.34], ["2026-10-03", 900, 2, 6, 150, 0, 150],
  ["2026-05-28", 450, 6, 6, 75, 0, 75], ["2026-07-19", 3150, 4, 18, 139.55, 78.12, 217.67],
];
const MOVIMIENTOS = [-18.4, -147.44, -32.8, 850, -44.9, -14.5, -150, -89.9];
const CAMPOS = ["purchaseDate", "originalAmount", "current", "total", "principal", "interest", "monthlyAmount"] as const;

const vision = readRepoFile("Yala/App/Services/ImageVision/ImageVisionService.swift");
const bloque = (marca: string) => swiftMultilineAfter(vision, marca).replace(/\\\n/g, "");
const user = interpolate(bloque("func makeStatementTextQuery("), {
  "Self.installmentRules": bloque("static let installmentRules"),
  "currentDayAndDateString()": "Wednesday, 2026-11-25",
  text: readFileSync(new URL("tarjeta-con-tabla.txt", import.meta.url), "utf8"),
});
const messages = [{ role: "system", content: photoSystemPrompt("2026-11-25", { main: "PEN", accounts: ["PEN"] }) }, { role: "user", content: user }];
const ordenar = (xs: number[]) => [...xs].sort((a, b) => a - b).join(" ");
const i = process.argv.indexOf("--reps");

for (let rep = 0; rep < Number(i >= 0 ? process.argv[i + 1] : 1); rep++) {
  const keys = { openai: readFileSync(`${homedir()}/Secrets/yala-ai-bench/openai.key`, "utf8").trim() };
  const t0 = performance.now();
  const res = await ADAPTERS.openai.send({ messages } as never, ROUTES["statement.read"] as ManagedRoute, { keys });
  const json = JSON.parse(JSON.parse(res.body).choices?.[0]?.message?.content ?? "{}");
  const filas = (json.installments ?? []) as Record<string, unknown>[];
  const bien = TABLA.filter((f) => filas.some((g) => CAMPOS.every((c, k) => (g[c] ?? 0) === f[k]))).length;
  const importes = (json.transactions ?? []).map((t: { amount: number }) => t.amount);
  console.log(`${res.status} ${((performance.now() - t0) / 1000).toFixed(1)}s · tabla ${bien}/${TABLA.length} (${filas.length} leídas) · movimientos ${ordenar(importes) === ordenar(MOVIMIENTOS) ? "exactos" : `DISTINTOS: ${ordenar(importes)}`} · ${res.usage?.outputTokens} tokens`);
  if (bien < TABLA.length) console.log(JSON.stringify(filas));
}
