import { describe, expect, it } from "vitest";
import type { RawData } from "../src/ae";
import { summarize, type MetricRow } from "../src/summarize";
import { compareVersions, fetchPublishedVersion, isTestVersion } from "../src/versions";

const empty = (): RawData => ({ pings: [], registers: [], uses: [], canaries: [], gatewayCanaries: [], serverEvents: [], ai: [] });
const pick = (rows: MetricRow[], metric: string, day: string, dim = "") => rows.find((r) => r.metric === metric && r.day === day && r.dim === dim);
const D = "2026-12-15";

describe("versiones de prueba", () => {
  it("lo que no es versión y lo mayor que la publicada son pruebas; el app vacío (2.0) cuenta", () => {
    expect(isTestVersion("lote4-prueba", "2.3.1")).toBe(true);
    expect(isTestVersion("2.4", "2.3.1")).toBe(true);
    expect(isTestVersion("2.3.1", "2.3.1")).toBe(false);
    expect(isTestVersion("2.3", "2.3.1")).toBe(false);
    expect(isTestVersion("2.10", "2.9")).toBe(true);
    expect(isTestVersion("", "2.3.1")).toBe(false);
    // Sin saber la publicada, solo se aparta lo que no es versión.
    expect(isTestVersion("2.4", null)).toBe(false);
    expect(isTestVersion("lote4-prueba", null)).toBe(true);
    expect(compareVersions("2.3", "2.3.0")).toBe(0);
  });

  it("el resumen no cuenta pruebas en ningún número y dice cuántos aparatos quedaron fuera", () => {
    const raw = empty();
    raw.pings.push({ day: D, install: "A", app: "2.3.1" }, { day: D, install: "T", app: "2.4" }, { day: D, install: "Q", app: "lote4-prueba" });
    raw.uses.push({ day: D, install: "A", app: "2.3.1", fn: "panel" }, { day: D, install: "T", app: "2.4", fn: "panel" });
    raw.canaries.push({ day: D, install: "T", app: "2.4", name: "x", n: 5 });
    raw.registers.push({ day: D, install: "T", app: "2.4", kind: "local", mode: "full", n: 1 });
    const rows = summarize(raw, [D], D, { published: "2.3.1" });
    expect(pick(rows, "active", D)?.value).toBe(1);
    expect(pick(rows, "use", D, "panel")?.value).toBe(1);
    expect(pick(rows, "canary", D, "x")).toBeUndefined();
    expect(pick(rows, "alta", D, "local")).toBeUndefined();
    expect(pick(rows, "version7", D, "2.4")).toBeUndefined();
    expect(pick(rows, "test7", D, "2.4")?.value).toBe(1);
    expect(pick(rows, "test7", D, "lote4-prueba")?.value).toBe(1);
    expect(pick(rows, "versions_filter", D, "2.3.1")?.value).toBe(1);
  });

  it("la App Store: versión publicada, o null si falla o trae basura (nunca lanza)", async () => {
    const ok = (body: unknown) => (async () => new Response(JSON.stringify(body), { status: 200 })) as unknown as typeof fetch;
    expect(await fetchPublishedVersion(ok({ resultCount: 1, results: [{ version: "2.3.1" }] }))).toBe("2.3.1");
    expect(await fetchPublishedVersion(ok({ resultCount: 0, results: [] }))).toBeNull();
    expect(await fetchPublishedVersion(ok({ results: [{ version: "<b>" }] }))).toBeNull();
    expect(await fetchPublishedVersion((async () => new Response("x", { status: 503 })) as unknown as typeof fetch)).toBeNull();
    expect(await fetchPublishedVersion((async () => { throw new Error("red"); }) as unknown as typeof fetch)).toBeNull();
  });
});
