import type { Context } from "hono";
import type { Env } from "./env";
import { jsonError } from "./errors";

type Ctx = Context<{ Bindings: Env }>;

/**
 * POST /metrics — ingestión PÚBLICA de telemetría propia mínima (sustituye a TelemetryDeck, 2026-07-17).
 *
 * Cuatro eventos y nada más: `ping` (usuarios activos/día — el cliente garantiza ≤1/día con guard local),
 * `register` (altas/día, n = local|cloud), `canary` (diagnósticos operativos del gate de Modo Nube —
 * la condición de encendido "canarios en cero" se lee de aquí) y `use` (2026-11-06, decisión 1 de la telemetría
 * propia: «usó esta función», n = slug de la función, como mucho uno al día por función — el guard es del
 * cliente, como el del ping). `use` exige `n`. Escribe a Workers Analytics Engine
 * (binding METRICS; dataset yala_metrics_staging / yala_metrics).
 *
 * Un evento inválido ya NO tumba el lote (lote 4 de 2.3, card «algunos eventos se apuntan como enviados y no llegan a
 * Analytics Engine»): hasta entonces un solo evento malo devolvía 400 y el cliente descartaba el lote ENTERO (4xx =
 * `.dropped`), con los eventos buenos que viajaban con él. Ahora se escriben los válidos y se responde 200 con
 * `accepted` y `rejected`; cada rechazo deja un `[metrics] evento rechazado` en el log (motivo, `e`, `n`) para verlo con
 * `wrangler tail`. Solo un lote SIN ningún evento válido (o un body mal formado) sigue siendo 400. Un tipo nuevo se
 * sigue desplegando aquí antes de que un build lo mande: si no, esos eventos se pierden (ya no los demás).
 *
 * Sin auth/attest (molde GET /config): el ping diario corre pre-sesión y los canarios no pueden
 * depender de una sesión viva. Anti-abuso: whitelist de eventos + regex de nombres + caps de tamaño
 * (la cardinalidad de AE es barata y un atacante no puede escribir más que strings acotados).
 * `install` es un hash SHA-256 truncado del seed local del cliente — no reversible, no enlazable a
 * cuenta; JAMÁS llega aquí un userID, email ni dato financiero.
 *
 * Mapeo AE por evento: blobs [e, n, d, appVersion, install], doubles [x], indexes [install|e|n] (`samplingIndex`).
 * Queries de referencia en qa/cloud/README (§ /metrics): SIEMPRE sum(_sample_interval), jamás count() a secas.
 *
 * **El índice es la clave de muestreo de Analytics Engine, y por eso NO es la instalación a secas** (lote 4 de 2.3, card
 * «algunos eventos se apuntan como enviados y no llegan a Analytics Engine»). Medido en staging el 2026-11-28: con
 * `indexes [install]`, AE muestrea las ráfagas de una misma instalación —un lote de varios eventos, o dos lotes en el mismo
 * segundo— guardando UNA fila con `_sample_interval = 2` y descartando la otra. La suma total cuadra, pero el evento
 * descartado desaparece: en la instalación del 13-nov, `alta.paso.purpose`, `panel` y `primeros.pasos.ve` no estaban y sus
 * vecinas llevaban peso 2. Para un embudo por instalación y evento eso es perder el evento. Con el índice por
 * (instalación, tipo, nombre) cada evento es su propia muestra: el cliente ya lo emite como mucho una vez al día por
 * función (o una vez por instalación), así que no hay ráfaga que muestrear dentro de un mismo índice.
 *
 * Binding ausente (env sin configurar / tests): 200 igualmente — el cliente NO debe reintentar en
 * bucle por un fallo de config server-side (molde no-op de fanOutGroupPush).
 */

const EVENT_KINDS = new Set(["ping", "register", "canary", "use"]);
const NAME_RE = /^[A-Za-z0-9_.-]{1,64}$/;
const INSTALL_RE = /^[0-9a-f]{16,64}$/;
const MAX_EVENTS = 25;
const MAX_BODY_BYTES = 8192;
const MAX_DETAIL_CHARS = 128;
const MAX_APP_CHARS = 32;

interface MetricsEventWire {
  e: string;
  n?: string;
  d?: string;
  x?: number;
}

interface MetricsBodyWire {
  v: number;
  install: string;
  app?: string;
  events: MetricsEventWire[];
}

let warnedMissingBinding = false;

/** Máximo de AE para un índice (96 bytes). */
const MAX_INDEX_BYTES = 96;

/**
 * Clave de muestreo de un evento: instalación (sus 16 primeros hex, que es lo que manda el cliente) + tipo + nombre. Cabe en
 * los 96 bytes de AE: 16 + 1 + 8 + 1 + 64 = 90, y todo es ASCII por `INSTALL_RE`/`NAME_RE`.
 */
export function samplingIndex(install: string, ev: MetricsEventWire): string {
  return `${install.slice(0, 16)}|${ev.e}|${ev.n ?? ""}`.slice(0, MAX_INDEX_BYTES);
}

/** Por qué un evento no es válido, o `null` si lo es. Los motivos son fijos y sin datos del evento (van al log). */
export function eventRejection(ev: unknown): string | null {
  if (typeof ev !== "object" || ev === null) return "not_object";
  const e = ev as Record<string, unknown>;
  if (typeof e.e !== "string" || !EVENT_KINDS.has(e.e)) return "unknown_kind";
  if (e.n !== undefined && (typeof e.n !== "string" || !NAME_RE.test(e.n))) return "bad_name";
  if (e.e === "use" && e.n === undefined) return "use_without_name";
  if (e.d !== undefined && typeof e.d !== "string") return "bad_detail";
  if (typeof e.d === "string" && e.d.length === 0) return "empty_detail";
  if (typeof e.d === "string" && e.d.length > MAX_DETAIL_CHARS) return "long_detail";
  if (e.x !== undefined && (typeof e.x !== "number" || !Number.isFinite(e.x))) return "bad_value";
  return null;
}

/** Un evento rechazado: dónde estaba en el lote, el motivo y lo que se puede loguear sin riesgo (e y n recortados). */
export interface RejectedMetricsEvent {
  index: number;
  reason: string;
  e: string;
  n: string;
}

/** El body ya validado: los eventos buenos y los rechazados. Lo escribe solo `parseMetricsBody`. */
export interface ParsedMetricsBody {
  body: MetricsBodyWire;
  rejected: RejectedMetricsEvent[];
}

function loggable(v: unknown): string {
  return typeof v === "string" ? v.slice(0, 64).replace(/[^A-Za-z0-9_.-]/g, "?") : "";
}

/**
 * Valida el body; devuelve los eventos válidos y los rechazados, o un string con el motivo si el BODY entero no vale
 * (JSON, versión, install, app, tamaño, número de eventos) o si ningún evento es válido.
 */
export function parseMetricsBody(raw: string): ParsedMetricsBody | string {
  if (raw.length > MAX_BODY_BYTES) return "body too large";
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    return "invalid JSON";
  }
  if (typeof parsed !== "object" || parsed === null) return "body must be an object";
  const body = parsed as Record<string, unknown>;
  if (body.v !== 1) return "unsupported version";
  if (typeof body.install !== "string" || !INSTALL_RE.test(body.install)) return "invalid install";
  if (body.app !== undefined && (typeof body.app !== "string" || body.app.length > MAX_APP_CHARS)) {
    return "invalid app";
  }
  if (!Array.isArray(body.events) || body.events.length === 0) return "events must be a non-empty array";
  if (body.events.length > MAX_EVENTS) return "too many events";
  const valid: MetricsEventWire[] = [];
  const rejected: RejectedMetricsEvent[] = [];
  body.events.forEach((ev, index) => {
    const reason = eventRejection(ev);
    if (reason === null) {
      valid.push(ev as MetricsEventWire);
    } else {
      const raw = (typeof ev === "object" && ev !== null ? ev : {}) as Record<string, unknown>;
      rejected.push({ index, reason, e: loggable(raw.e), n: loggable(raw.n) });
    }
  });
  if (valid.length === 0) return "invalid event";
  return {
    body: { v: 1, install: body.install, app: body.app as string | undefined, events: valid },
    rejected,
  };
}

export async function handleMetrics(c: Ctx): Promise<Response> {
  const raw = await c.req.text();
  const parsed = parseMetricsBody(raw);
  if (typeof parsed === "string") {
    return jsonError("yala_bad_input", `metrics: ${parsed}`, 400);
  }
  const { body, rejected } = parsed;
  for (const r of rejected) {
    console.log(`[metrics] evento rechazado motivo=${r.reason} e=${r.e} n=${r.n} indice=${r.index}`);
  }

  const dataset = c.env.METRICS;
  if (!dataset) {
    if (!warnedMissingBinding) {
      warnedMissingBinding = true;
      console.log("[metrics] METRICS binding ausente — datapoints descartados (config del env)");
    }
    return c.json(rejected.length ? { ok: true, accepted: 0, rejected: rejected.length } : { ok: true, accepted: 0 });
  }

  for (const ev of body.events) {
    dataset.writeDataPoint({
      blobs: [ev.e, ev.n ?? "", ev.d ?? "", body.app ?? "", body.install],
      doubles: [ev.x ?? 1],
      indexes: [samplingIndex(body.install, ev)],
    });
  }
  // `rejected` solo aparece si hubo rechazos: un lote limpio responde exactamente lo de antes.
  return c.json(
    rejected.length
      ? { ok: true, accepted: body.events.length, rejected: rejected.length }
      : { ok: true, accepted: body.events.length },
  );
}
