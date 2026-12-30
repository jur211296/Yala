/**
 * El montaje de las pruebas del lote del 18-dic (conciliador con la gratis del mes, saldo inicial y aviso de grupos): el
 * Worker real con la nube falsa, las funciones `web_*` grabadas y la D1 en memoria con la migración 0011 si se pide.
 */
import { readFileSync } from "node:fs";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import type { Env } from "../../src/worker/env";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, MemoryD1, TURNSTILE_OK, type TestUser } from "../fakes";

export type Llamada = { fn: string; args: Record<string, unknown> };

export const MIGRACION_0011 = readFileSync(new URL("../../../gateway/migrations/0011_conciliador_web_uso.sql", import.meta.url), "utf8");

/** Una D1 en memoria; con `conTabla`, con la migración 0011 aplicada. */
export function d1(conTabla = true): MemoryD1 {
  const db = new MemoryD1();
  if (conTabla) db.db.exec(MIGRACION_0011);
  return db;
}

export interface Montaje {
  browser: Browser;
  llamadas: Llamada[];
  ana: TestUser;
  supabase: FakeSupabase;
}

/**
 * Una sesión de Ana a la hora `ahoraMs`, con lo que siembre `sembrar`. `responder` contesta una función `web_*` a mano
 * (sin él, como la base cuando todo va bien).
 */
export async function montar(o: {
  ahoraMs: number;
  db?: MemoryD1;
  sembrar?: (sb: FakeSupabase, ana: TestUser) => void;
  responder?: (l: Llamada) => Response | undefined;
  usuario?: TestUser;
  supabase?: FakeSupabase;
  /** Otros bindings del Worker (el gateway de Grupos). */
  env?: Partial<Env>;
}): Promise<Montaje> {
  const supabase = o.supabase ?? (await FakeSupabase.create());
  const env = makeEnv({ ...(o.db ? { DRAFTS_DB: o.db as unknown as D1Database } : {}), ...o.env });
  const clock = { now: o.ahoraMs / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = o.responder?.(l);
      if (propia) return propia;
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id ?? l.args.p_tx_id, hlc: l.args.p_row_hlc, noop: false, created: true });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({ fetcher, verify: makeReaderVerifier(env, supabase.jwks), appVerify: makeAppVerifier(env, supabase.jwks), nowSec: () => clock.now, nowMs: () => o.ahoraMs });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = o.usuario ?? supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  if (!o.usuario) o.sembrar?.(supabase, ana);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas, ana, supabase };
}

export async function post(b: Browser, path: string, body: unknown): Promise<Response> {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

/** Los campos de una función `web_*`, sin las unidades. */
export const plano = (campos: unknown) => Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>)) as Record<string, unknown>;
