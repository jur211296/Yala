import { afterEach, describe, expect, it, vi } from "vitest";
import app from "../src/index";
import { eventRejection, parseMetricsBody, samplingIndex } from "../src/metrics";

/**
 * Lote 4 de 2.3 · card «Telemetría: algunos eventos se apuntan como enviados y no llegan a Analytics Engine».
 *
 * Hasta este lote un solo evento inválido devolvía 400 para el LOTE ENTERO, y el cliente (`MetricsClient`, 4xx =
 * `.dropped`) lo retiraba de la cola con todos los eventos buenos que viajaban con él: quedaban apuntados como enviados
 * (`metrics.useDays`, `metrics.onceEmitted`) y no llegaban nunca a Analytics Engine. Ahora se escriben los válidos y solo
 * se rechaza el malo; un lote sin ningún válido sigue siendo 400 (lo fija la tabla de `metrics.test.ts`).
 */

const INSTALL = "ed1644d60b472795";

function makeDataset() {
  return { writeDataPoint: vi.fn<(p: { blobs?: string[] }) => void>() };
}

function post(body: unknown, env: Record<string, unknown>) {
  return app.request(
    "/metrics",
    { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body) },
    env,
  );
}

afterEach(() => vi.restoreAllMocks());

describe("POST /metrics — cada evento es su propia muestra en Analytics Engine", () => {
  // La causa medida (staging, 2026-11-28): con `indexes [install]` AE muestreaba las ráfagas de una instalación y guardaba una
  // fila con `_sample_interval = 2` en lugar de dos eventos distintos. El índice es la clave de muestreo: por evento.
  it("un lote de una instalación escribe un índice DISTINTO por evento", async () => {
    const ds = makeDataset();
    const events = [{ e: "use", n: "alta.paso.confirmation" }, { e: "register", n: "local", d: "initial" },
      { e: "use", n: "alta.termina" }, { e: "use", n: "panel" }, { e: "use", n: "primeros.pasos.ve" }, { e: "ping" }];
    await post({ v: 1, install: INSTALL, events }, { METRICS: ds });
    const indexes = ds.writeDataPoint.mock.calls.map((c) => (c[0] as { indexes?: string[] }).indexes?.[0]);
    expect(new Set(indexes).size).toBe(events.length);
    expect(indexes).toContain(`${INSTALL}|use|panel`);
    expect(indexes).toContain(`${INSTALL}|ping|`);
  });

  it("el índice cabe en los 96 bytes de AE con el install y el nombre más largos", () => {
    const index = samplingIndex("f".repeat(64), { e: "canary", n: "a".repeat(64) });
    expect(index.length).toBeLessThanOrEqual(96);
    expect(index).toBe(`${"f".repeat(16)}|canary|${"a".repeat(64)}`);
  });
});

describe("POST /metrics — un evento malo ya no tumba el lote", () => {
  it("el lote medido: los `use` buenos entran aunque viaje un canario con detalle vacío", async () => {
    const ds = makeDataset();
    const log = vi.spyOn(console, "log").mockImplementation(() => {});
    const res = await post(
      {
        v: 1,
        install: INSTALL,
        app: "2.3",
        events: [
          { e: "use", n: "panel" },
          { e: "canary", n: "algunCanario", d: "" },
          { e: "use", n: "primeros.pasos.ve" },
        ],
      },
      { METRICS: ds },
    );
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true, accepted: 2, rejected: 1 });
    expect(ds.writeDataPoint).toHaveBeenCalledTimes(2);
    expect(ds.writeDataPoint.mock.calls.map((c) => c[0].blobs?.[1])).toEqual(["panel", "primeros.pasos.ve"]);
    // El rechazo deja rastro en `wrangler tail`, sin el detalle.
    expect(log).toHaveBeenCalledWith(
      "[metrics] evento rechazado motivo=empty_detail e=canary n=algunCanario indice=1",
    );
  });

  it("cada motivo de rechazo, uno a uno, deja pasar al evento bueno de al lado", async () => {
    vi.spyOn(console, "log").mockImplementation(() => {});
    const malos: [unknown, string][] = [
      [{ e: "purchase" }, "unknown_kind"],
      [{ e: "use" }, "use_without_name"],
      [{ e: "use", n: "con espacio" }, "bad_name"],
      [{ e: "canary", n: "a".repeat(65) }, "bad_name"],
      [{ e: "canary", n: "ok", d: "" }, "empty_detail"],
      [{ e: "canary", n: "ok", d: "a".repeat(129) }, "long_detail"],
      [{ e: "canary", n: "ok", d: 3 }, "bad_detail"],
      [{ e: "canary", n: "ok", x: "1" }, "bad_value"],
      ["texto", "not_object"],
    ];
    for (const [malo, motivo] of malos) {
      expect(eventRejection(malo), JSON.stringify(malo)).toBe(motivo);
      const ds = makeDataset();
      const res = await post({ v: 1, install: INSTALL, events: [malo, { e: "ping" }] }, { METRICS: ds });
      expect(res.status, JSON.stringify(malo)).toBe(200);
      expect(await res.json()).toEqual({ ok: true, accepted: 1, rejected: 1 });
      expect(ds.writeDataPoint).toHaveBeenCalledTimes(1);
      expect(ds.writeDataPoint.mock.calls[0][0].blobs?.[0]).toBe("ping");
    }
  });

  it("un lote limpio responde exactamente lo de antes (sin `rejected`)", async () => {
    const ds = makeDataset();
    const res = await post({ v: 1, install: INSTALL, events: [{ e: "ping" }, { e: "use", n: "panel" }] }, { METRICS: ds });
    expect(await res.json()).toEqual({ ok: true, accepted: 2 });
  });

  it("un lote sin ningún evento válido sigue siendo 400 y no escribe nada", async () => {
    const ds = makeDataset();
    vi.spyOn(console, "log").mockImplementation(() => {});
    const res = await post(
      { v: 1, install: INSTALL, events: [{ e: "canary", n: "ok", d: "" }, { e: "purchase" }] },
      { METRICS: ds },
    );
    expect(res.status).toBe(400);
    expect(ds.writeDataPoint).not.toHaveBeenCalled();
  });

  it("parseMetricsBody separa válidos y rechazados conservando el orden de los válidos", () => {
    const parsed = parseMetricsBody(
      JSON.stringify({
        v: 1,
        install: INSTALL,
        events: [{ e: "use", n: "a" }, { e: "canary", n: "x", d: "" }, { e: "use", n: "b" }],
      }),
    );
    expect(typeof parsed).toBe("object");
    if (typeof parsed === "string") return;
    expect(parsed.body.events.map((e) => e.n)).toEqual(["a", "b"]);
    expect(parsed.rejected).toEqual([{ index: 1, reason: "empty_detail", e: "canary", n: "x" }]);
  });

  it("el log no deja pasar caracteres raros de un nombre inválido", () => {
    const parsed = parseMetricsBody(
      JSON.stringify({ v: 1, install: INSTALL, events: [{ e: "ping" }, { e: "use", n: "a b\nc" }] }),
    );
    if (typeof parsed === "string") throw new Error(parsed);
    expect(parsed.rejected[0].n).toBe("a?b?c");
  });

  it("binding ausente con rechazos: 200 con accepted 0 y el recuento de rechazos", async () => {
    vi.spyOn(console, "log").mockImplementation(() => {});
    const res = await post({ v: 1, install: INSTALL, events: [{ e: "ping" }, { e: "purchase" }] }, {});
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ ok: true, accepted: 0, rejected: 1 });
  });
});
