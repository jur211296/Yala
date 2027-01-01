/**
 * Escritura directa en la nube personal, parte 1 (base): el SQL de web6_01 y su marcha atrás (lectura estática: aquí no
 * hay Postgres), el reloj HLC de la web, el empaquetado por unidad de coherencia, la llamada a PostgREST con su mapa de
 * errores y la renovación del token, la lista cerrada de salida y el enchufe en `app.ts`.
 *
 * El comportamiento del SQL (guard, freeze, transferencias, Bandeja, reloj subido por encima de la fila…) lo prueba
 * `sql/correr.sh` contra un Postgres local y efímero con un `apply_delta` de imitación. No corre en vitest (pide Postgres).
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import manifestJson from "../../../capability_manifest.json";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { isAllowedEgress } from "../../src/worker/egress";
import {
  conRenovacion,
  empaquetar,
  ENTIDADES_ESCRIBIBLES,
  esC1,
  formatoC1,
  gruposDe,
  leerRespuesta,
  nodoWeb,
  RelojHlc,
  respuestaDeError,
  WEB_RPCS,
  type EscrituraResult,
} from "../../src/worker/escrituraPersonal";
import type { MapaDeEscritura, RutaDeEscritura } from "../../src/worker/rutasEscritura";
import { RUTAS_DE_ESCRITURA } from "../../src/worker/rutasEscritura";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, SB_URL, TURNSTILE_OK, type TestUser } from "../fakes";

const SQL = readFileSync(new URL("../../supabase/web6_01_escritura_personal.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web6_01_rollback.sql", import.meta.url), "utf8");
/** Sin comentarios de línea: lo que de verdad ejecuta Postgres. */
const sinComentarios = (s: string) => s.replace(/--[^\n]*/g, "");
const CODIGO = sinComentarios(SQL);
const CODIGO_ROLLBACK = sinComentarios(ROLLBACK);

/** El cuerpo de `create or replace function public.<fn>(` hasta su `$$;`. */
function cuerpo(fn: string): string {
  const ini = CODIGO.indexOf(`create or replace function public.${fn}(`);
  expect(ini, `falta ${fn}`).toBeGreaterThanOrEqual(0);
  const fin = CODIGO.indexOf("$$;", ini);
  return CODIGO.slice(ini, fin);
}

/** Las firmas de los `grant execute … to yala_web`: nombre → tipos sin espacios. */
function firmasConcedidas(): Map<string, string> {
  const out = new Map<string, string>();
  for (const m of CODIGO.matchAll(/grant execute on function public\.(\w+)\(([^)]*)\) to ([\w, ]+);/g)) {
    expect(m[3]!.trim(), `${m[1]} se concede a ${m[3]}`).toBe("yala_web");
    out.set(m[1]!, m[2]!.replace(/\s+/g, ""));
  }
  return out;
}

describe("web6_01 · el SQL (lectura estática)", () => {
  it("las 17 funciones existen, son SECURITY DEFINER con search_path fijo y lo primero es el guard", () => {
    expect(WEB_RPCS).toHaveLength(17);
    for (const fn of WEB_RPCS) {
      const c = cuerpo(fn);
      expect(c, fn).toMatch(/\n\s*security definer\s*\n/);
      expect(c, fn).toMatch(/\n\s*set search_path = public\s*\n/);
      // Lo primero que toca datos (en `declare` o tras `begin`) es el guard: nada se lee ni se escribe antes. Las funciones
      // puras sobre el jsonb de entrada (`web_personal_field`…) no leen tablas y pueden ir antes.
      const puras = new Set(["web_personal_field", "web_personal_touches", "web_personal_has_value", "web_personal_currency_ok", "web_personal_name_ok", "web_personal_is_c1"]);
      const dentro = c.slice(c.indexOf("as $$"));
      const primera = [...dentro.matchAll(/public\.(web_personal_\w+|apply_delta)\(/g)].map((m) => m[1]!).find((f) => !puras.has(f));
      expect(primera, fn).toBe("web_personal_write_guard");
    }
  });

  it("EXECUTE solo para yala_web, en las 17 y en nada más; y se le quita a public, anon, authenticated y al conector", () => {
    const concedidas = firmasConcedidas();
    expect([...concedidas.keys()].sort()).toEqual([...WEB_RPCS].sort());
    for (const [fn, tipos] of concedidas) {
      const revoke = new RegExp(`revoke execute on function public\\.${fn}\\(${tipos.split(",").join(",\\s*")}\\) from public, anon, authenticated, yala_mcp_reader;`);
      expect(CODIGO, fn).toMatch(revoke);
    }
    // Ningún permiso de tabla nuevo, y nada para el conector.
    expect(CODIGO).not.toMatch(/grant\s+(insert|update|delete|all)\b/i);
    expect(CODIGO).not.toMatch(/to\s+yala_mcp_reader/i);
    expect(CODIGO).not.toMatch(/\bto\s+(anon|authenticated|public)\s*;/i);
  });

  it("las funciones internas no las ejecuta nadie de fuera, tampoco yala_web", () => {
    const internas = [...CODIGO.matchAll(/create or replace function public\.(web_personal_\w+)\(/g)].map((m) => m[1]!);
    expect(internas.length).toBeGreaterThanOrEqual(15);
    for (const fn of internas) {
      expect(CODIGO, fn).toMatch(new RegExp(`revoke execute on function public\\.${fn}\\([^)]*\\) from public, anon, authenticated, yala_mcp_reader, yala_web;`));
      expect(CODIGO_ROLLBACK, fn).toMatch(new RegExp(`drop function if exists public\\.${fn}\\(`));
    }
  });

  it("el guard: token de la web con rol yala_web, cuenta completa, y la cuenta congelada se rechaza con yala_account_reverting", () => {
    const g = cuerpo("web_personal_write_guard");
    expect(g).toContain("public.yala_is_web_reader()");
    expect(g).toContain("->> 'role', '') <> 'yala_web'");
    expect(g).toContain("v_kind is distinct from 'complete'");
    expect(g).toMatch(/reverse_frozen_at/);
    expect(g).toMatch(/if v_frozen is not null then\s+raise exception 'yala_account_reverting' using errcode = 'P0001';/);
  });

  it("se escribe solo por apply_delta: ningún INSERT, UPDATE ni DELETE directo en una tabla", () => {
    expect(CODIGO).not.toMatch(/\binsert\s+into\b/i);
    expect(CODIGO).not.toMatch(/\bupdate\s+public\./i);
    expect(CODIGO).not.toMatch(/\bdelete\s+from\b/i);
    const apply = cuerpo("web_personal_apply");
    expect(apply).toContain("public.apply_delta(p_entity, p_sync_id, 'upsert', p_fields, v_fh, v_hlc, 1)");
    expect(apply).toContain("public.apply_delta(p_entity, p_sync_id, 'tombstone'");
    // Las operaciones no llaman a apply_delta a pelo: pasan por el núcleo, que sube el reloj y valida la forma.
    for (const fn of WEB_RPCS) expect(cuerpo(fn), fn).not.toContain("apply_delta(");
  });

  it("los grupos de coherencia del SQL son los del manifest, y las tablas las mismas que en el Worker", () => {
    const literal = /c_groups constant jsonb := '(\{[\s\S]*?\})'::jsonb;/.exec(CODIGO)?.[1];
    expect(literal).toBeTruthy();
    const sql = JSON.parse(literal!) as Record<string, Record<string, string[]>>;
    const manifest = manifestJson as unknown as { coherence_groups: Record<string, { entity: string; columns: string[] }> };
    const esperado: Record<string, Record<string, string[]>> = {};
    for (const [g, d] of Object.entries(manifest.coherence_groups)) (esperado[d.entity] ??= {})[g] = [...d.columns].sort();
    for (const e of Object.values(sql)) for (const g of Object.keys(e)) e[g] = [...e[g]!].sort();
    expect(sql).toEqual(esperado);
    const entidades = /select array\[([^\]]*)\]::text\[\]/.exec(cuerpo("web_personal_entities"))?.[1] ?? "";
    expect([...entidades.matchAll(/'(\w+)'/g)].map((m) => m[1])).toEqual([...ENTIDADES_ESCRIBIBLES]);
  });

  it("el bloque de verificación revisa las 17 firmas, los roles que no deben ejecutar y los permisos de tabla", () => {
    const verify = CODIGO.slice(CODIGO.indexOf("do $verify$"));
    const lista = /c_rpcs constant text\[\] := array\[([\s\S]*?)\];/.exec(verify)?.[1] ?? "";
    const firmas = [...lista.matchAll(/'public\.(\w+)\(([^)]*)\)'/g)].map((m) => [m[1]!, m[2]!] as const);
    const concedidas = firmasConcedidas();
    expect(new Map(firmas)).toEqual(concedidas);
    expect(verify).toContain("has_function_privilege('yala_web', v_sig, 'EXECUTE')");
    expect(verify).toContain("array['anon', 'authenticated', 'yala_mcp_reader']");
    expect(verify).toContain("prosecdef");
    expect(verify).toMatch(/has_table_privilege\('yala_web', 'public\.' \|\| v_tbl, v_priv\)/);
    expect(verify).toMatch(/has_any_column_privilege\('yala_web'/);
    for (const t of ["tx_items", "inbox_drafts", "accounts", "budgets", "savings_goals", "scheduled_payments", "user_preferences"]) expect(verify).toContain(`'${t}'`);
  });

  it("la marcha atrás quita el permiso y borra las 17 con su firma exacta, y comprueba que no queda ninguna", () => {
    for (const [fn, tipos] of firmasConcedidas()) {
      expect(CODIGO_ROLLBACK, fn).toMatch(new RegExp(`drop function if exists public\\.${fn}\\(${tipos.split(",").join(",\\s*")}\\);`));
      expect(CODIGO_ROLLBACK, fn).toContain(`'public.${fn}(${tipos})'`);
    }
    expect(CODIGO_ROLLBACK).toContain("revoke execute on function %s from yala_web");
    expect(CODIGO_ROLLBACK).toContain("do $verify$");
    // No toca el rol, el hook ni el conector.
    expect(CODIGO_ROLLBACK).not.toMatch(/drop role|yala_mcp_access_token_hook|from yala_mcp_reader/);
  });

  it("es idempotente: create or replace y drop if exists, nada que falle al repetirse", () => {
    expect(CODIGO).not.toMatch(/\bcreate function\b/i);
    expect(CODIGO).not.toMatch(/\bcreate role\b/i);
    expect(CODIGO_ROLLBACK).not.toMatch(/drop function (?!if exists)/i);
  });
});

describe("el reloj HLC de la web", () => {
  const SQL_C1 = /p_hlc ~ '(\^[^']+\$)'/.exec(cuerpo("web_personal_is_c1"))?.[1];

  it("formato c1, el mismo patrón que acepta la base", () => {
    const h = formatoC1(Date.UTC(2026, 11, 17, 15, 4, 5, 6), 0x2a, "0eb0123456789abc");
    expect(h).toBe("2026-12-17T15:04:05.006Z-002a-0eb0123456789abc");
    expect(esC1(h)).toBe(true);
    expect(SQL_C1).toBeTruthy();
    expect(new RegExp(SQL_C1!).test(h)).toBe(true);
    for (const malo of ["2026-12-17T15:04:05Z-0000-0eb0123456789abc", "2026-12-17T15:04:05.006Z-02A-0eb0123456789abc", "x"]) {
      expect(esC1(malo), malo).toBe(false);
      expect(new RegExp(SQL_C1!).test(malo), malo).toBe(false);
    }
  });

  it("el nodo de la web: 16 hex que empiezan por 0eb, estable por sesión y distinto entre sesiones", async () => {
    const a = await nodoWeb("pid-a");
    expect(a).toMatch(/^0eb[0-9a-f]{13}$/);
    expect(await nodoWeb("pid-a")).toBe(a);
    expect(await nodoWeb("pid-b")).not.toBe(a);
    expect(() => new RelojHlc("0EB")).toThrow();
  });

  it("nunca repite ni retrocede: mismo milisegundo, reloj hacia atrás y contador desbordado", () => {
    let ms = Date.UTC(2026, 11, 17, 12, 0, 0, 0);
    const reloj = new RelojHlc("0eb0000000000001", () => ms);
    const vistos: string[] = [reloj.siguiente(), reloj.siguiente()];
    expect(vistos[0]).toBe("2026-12-17T12:00:00.000Z-0000-0eb0000000000001");
    expect(vistos[1]).toBe("2026-12-17T12:00:00.000Z-0001-0eb0000000000001");
    ms -= 5000; // la pared retrocede
    vistos.push(reloj.siguiente());
    expect(vistos[2]).toBe("2026-12-17T12:00:00.000Z-0002-0eb0000000000001");
    ms += 10_000;
    vistos.push(reloj.siguiente());
    expect(vistos[3]).toBe("2026-12-17T12:00:05.000Z-0000-0eb0000000000001");
    for (let i = 0; i < 0x10000; i++) vistos.push(reloj.siguiente());
    const ultimo = vistos[vistos.length - 1]!;
    expect(ultimo).toBe("2026-12-17T12:00:05.001Z-0000-0eb0000000000001");
    for (let i = 1; i < vistos.length; i++) expect(vistos[i]! > vistos[i - 1]!).toBe(true);
    expect(vistos.every(esC1)).toBe(true);
  });
});

describe("el empaquetado por unidad de coherencia", () => {
  const dinero = { amount: -25.5, amount_in_preferred_currency: -25.5, exchange_rate: 1, preferred_currency_code: "PEN", is_exchange_rate_provisional: false };

  it("un registro: `money` entero en su unidad, el resto una columna por unidad, y el dinero como texto con su escala", () => {
    const r = empaquetar("tx_items", { ...dinero, note: "almuerzo", account_ref: "aaaaaaaa-0000-4000-8000-00000000000a" });
    expect(r).toEqual({
      ok: true,
      campos: {
        money: { amount: "-25.5000", amount_in_preferred_currency: "-25.5000", exchange_rate: "1.00000000", preferred_currency_code: "PEN", is_exchange_rate_provisional: false },
        note: { note: "almuerzo" },
        account_ref: { account_ref: "aaaaaaaa-0000-4000-8000-00000000000a" },
      },
      unidades: ["money", "note", "account_ref"],
    });
  });

  it("los cuatro grupos del manifest: `money` y `tx_split` en registros, `budget` en presupuestos, `split` en pagos programados", () => {
    expect(Object.keys(gruposDe("tx_items")).sort()).toEqual(["money", "tx_split"]);
    expect(Object.keys(gruposDe("budgets"))).toEqual(["budget"]);
    expect(Object.keys(gruposDe("scheduled_payments"))).toEqual(["split"]);
    expect(gruposDe("accounts")).toEqual({});
    const pago = empaquetar("scheduled_payments", { name: "Luz", amount: 80, split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null });
    expect(pago.ok && pago.campos.split).toEqual({ amount: "80.0000", split_type: null, split_total_amount: null, split_participant_ids_raw: null, split_values_raw: null });
    const presupuesto = empaquetar("budgets", { limit_amount: 500, currency_code: "PEN", natures: [], subcategory_ids: [], account_ids: [], tag_refs: [] });
    expect(presupuesto.ok && presupuesto.unidades).toEqual(["budget"]);
    // `[]` viaja explícito dentro de un grupo: quitarlo lo dejaría a medias (DIFERIDOS #25).
    expect(presupuesto.ok && presupuesto.campos.budget!.tag_refs).toEqual([]);
  });

  it("un grupo a medias no sale: ni el importe solo, ni el importe de un pago programado sin su `split`", () => {
    expect(empaquetar("tx_items", { amount: -1 })).toEqual({ ok: false, campo: "amount_in_preferred_currency", motivo: "grupo_incompleto" });
    expect(empaquetar("scheduled_payments", { amount: 10 })).toMatchObject({ ok: false, motivo: "grupo_incompleto" });
    expect(empaquetar("budgets", { limit_amount: 1, currency_code: "PEN" })).toMatchObject({ ok: false, motivo: "grupo_incompleto" });
  });

  it("columnas del servidor, de identidad, desconocidas o de otra tabla, y entidades que la web no escribe", () => {
    for (const col of ["user_id", "server_seq", "hlc", "field_hlcs", "deleted", "deleted_hlc", "schema_version", "updated_at", "sync_id"]) {
      expect(empaquetar("tx_items", { [col]: "x" }), col).toEqual({ ok: false, campo: col, motivo: "columna" });
    }
    expect(empaquetar("tx_items", { nada: 1 })).toMatchObject({ ok: false, motivo: "columna" });
    expect(empaquetar("tags", { amount: 1 })).toMatchObject({ ok: false, motivo: "columna" });
    expect(empaquetar("tx_items", { toString: 1 })).toMatchObject({ ok: false, motivo: "columna" });
    expect(empaquetar("merchant_memory", { name: "x" })).toMatchObject({ ok: false, motivo: "entidad" });
    expect(empaquetar("tags", {})).toMatchObject({ ok: false, motivo: "columna" });
  });

  it("números: sin NaN ni infinitos, sin coma flotante sucia, y un texto decimal bien formado pasa tal cual", () => {
    expect(empaquetar("tx_items", { ...dinero, amount: Number.NaN })).toMatchObject({ ok: false, campo: "amount", motivo: "numero" });
    expect(empaquetar("tx_items", { ...dinero, amount: Infinity })).toMatchObject({ ok: false, motivo: "numero" });
    expect(empaquetar("tx_items", { ...dinero, amount: "NaN" })).toMatchObject({ ok: false, motivo: "numero" });
    expect(empaquetar("tx_items", { ...dinero, amount: "1e5" })).toMatchObject({ ok: false, motivo: "numero" });
    const r = empaquetar("tx_items", { ...dinero, amount: 0.1 + 0.2, exchange_rate: "3.75" });
    expect(r.ok && r.campos.money).toMatchObject({ amount: "0.3000", exchange_rate: "3.75" });
    const meta = empaquetar("savings_goals", { target_amount: null, name: "Viaje" });
    expect(meta.ok && meta.campos.target_amount).toEqual({ target_amount: null });
  });
});

describe("la llamada y sus errores", () => {
  const json = (status: number, body: unknown) => new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

  it("cada error de la base a su error de la web", async () => {
    const casos: [Response, EscrituraResult][] = [
      [json(200, { op: "upsert", noop: false }), { ok: true, value: { op: "upsert", noop: false } }],
      [json(400, { code: "P0001", message: "yala_account_reverting" }), { ok: false, error: "reverting", detail: "yala_account_reverting" }],
      [json(400, { code: "P0001", message: "yala_bad_request" }), { ok: false, error: "invalid", detail: "yala_bad_request" }],
      [json(400, { code: "P0001", message: "yala_not_found" }), { ok: false, error: "not_found", detail: "yala_not_found" }],
      [json(400, { code: "P0001", message: "yala_not_allowed" }), { ok: false, error: "not_allowed", detail: "yala_not_allowed" }],
      [json(400, { code: "P0001", message: "yala_conflict" }), { ok: false, error: "conflict", detail: "yala_conflict" }],
      [json(400, { code: "P0001", message: "yala_not_authorized" }), { ok: false, error: "not_allowed", detail: "yala_not_authorized" }],
      [json(400, { code: "22P02", message: "invalid input syntax for type uuid" }), { ok: false, error: "invalid", detail: "22P02" }],
      [json(403, { code: "42501", message: "permission denied for function web_upsert_tag" }), { ok: false, error: "role" }],
      [json(401, { code: "42501", message: "permission denied" }), { ok: false, error: "role" }],
      [json(401, { code: "PGRST303", message: "JWT expired" }), { ok: false, error: "token", detail: "PGRST303" }],
      [json(404, { code: "PGRST202", message: "Could not find the function" }), { ok: false, error: "disabled" }],
      [json(429, {}), { ok: false, error: "rate" }],
      [json(503, {}), { ok: false, error: "upstream", detail: "503" }],
      [new Response("no es json", { status: 502 }), { ok: false, error: "upstream", detail: "502" }],
    ];
    for (const [res, esperado] of casos) expect(await leerRespuesta(res)).toEqual(esperado);
  });

  it("la respuesta a la página: 409 si la cuenta está volviendo a iCloud, 400, 404, 403, 429 y 503", () => {
    expect(respuestaDeError({ error: "reverting" })).toEqual({ status: 409, body: { error: "cuenta_en_reversa" } });
    expect(respuestaDeError({ error: "invalid", campo: "importe" })).toEqual({ status: 400, body: { error: "entrada", campo: "importe" } });
    expect(respuestaDeError({ error: "invalid" })).toEqual({ status: 400, body: { error: "entrada" } });
    expect(respuestaDeError({ error: "not_found" })).toEqual({ status: 404, body: { error: "no_existe" } });
    expect(respuestaDeError({ error: "not_allowed" })).toEqual({ status: 403, body: { error: "no_permitido" } });
    expect(respuestaDeError({ error: "role" })).toEqual({ status: 403, body: { error: "sin_permiso_de_escritura" } });
    expect(respuestaDeError({ error: "conflict" })).toEqual({ status: 409, body: { error: "conflicto" } });
    expect(respuestaDeError({ error: "disabled" })).toEqual({ status: 409, body: { error: "escritura_apagada" } });
    expect(respuestaDeError({ error: "rate" })).toEqual({ status: 429, body: { error: "limite" }, retryAfter: 60 });
    expect(respuestaDeError({ error: "upstream" })).toEqual({ status: 503, body: { error: "no_disponible", motivo: "upstream" }, retryAfter: 30 });
    expect(respuestaDeError({ error: "token" })).toEqual({ status: 503, body: { error: "no_disponible", motivo: "token" }, retryAfter: 30 });
  });

  it("renueva el token UNA vez si responde `role`, y nunca por otro error", async () => {
    const tokens: string[] = [];
    let renovaciones = 0;
    const llamar = async (t: string): Promise<EscrituraResult> => {
      tokens.push(t);
      return t === "viejo" ? { ok: false, error: "role" } : { ok: true, value: {} };
    };
    expect(await conRenovacion("viejo", llamar, async () => (renovaciones++, "nuevo"))).toEqual({ ok: true, value: {} });
    expect([tokens, renovaciones]).toEqual([["viejo", "nuevo"], 1]);

    tokens.length = 0;
    expect(await conRenovacion("viejo", llamar, async () => null)).toEqual({ ok: false, error: "role" });
    expect(tokens).toEqual(["viejo"]);

    // Tras renovar, sigue `role`: no se renueva otra vez.
    renovaciones = 0;
    expect(await conRenovacion("viejo", llamar, async () => (renovaciones++, "viejo"))).toEqual({ ok: false, error: "role" });
    expect(renovaciones).toBe(1);

    renovaciones = 0;
    const congelada = async (): Promise<EscrituraResult> => ({ ok: false, error: "reverting" });
    expect(await conRenovacion("t", congelada, async () => (renovaciones++, "otro"))).toEqual({ ok: false, error: "reverting" });
    expect(renovaciones).toBe(0);
  });
});

describe("la lista cerrada de salida", () => {
  const env = makeEnv();
  const ok = (method: string, url: string) => isAllowedEgress(env, method, new URL(url));

  it("deja llamar por POST a las 17 funciones, por su nombre exacto y sin parámetros en la dirección", () => {
    for (const fn of WEB_RPCS) {
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(true);
      expect(ok("GET", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(false);
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}?select=*`), fn).toBe(false);
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}x`), fn).toBe(false);
    }
    for (const fn of ["apply_delta", "web_personal_apply", "web_personal_write_guard", "web_add_group_expense", "claim_account"]) {
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(false);
    }
    expect(ok("POST", `https://otro.supabase.co/rest/v1/rpc/web_upsert_tag`)).toBe(false);
  });
});

// ─── El enchufe en app.ts ──────────────────────────────────────────────────────────────────────────────────────

type Llamada = { fn: string; role: string; args: Record<string, unknown> };

function rolDe(auth: string | null): string {
  const token = (auth ?? "").replace(/^Bearer /, "");
  return (JSON.parse(atob(token.split(".")[1]!.replace(/-/g, "+").replace(/_/g, "/"))) as { role: string }).role;
}

/** Una ruta de prueba: crea una etiqueta con el reloj de la sesión. */
const RUTA_PRUEBA: RutaDeEscritura = {
  async escribir({ cuerpo, reloj, rpc }) {
    const nombre = (cuerpo as { nombre?: unknown }).nombre;
    if (typeof nombre !== "string") return { ok: false, error: "invalid", campo: "nombre" };
    const p = empaquetar("tags", { name: nombre });
    if (!p.ok) return { ok: false, error: "invalid", campo: p.campo };
    const r = await rpc("web_upsert_tag", { p_sync_id: "eeeeeeee-0000-4000-8000-000000000001", p_fields: p.campos, p_row_hlc: reloj.siguiente() });
    return r.ok ? { ok: true, status: 201, body: { hecho: true } } : r;
  },
};

async function montar(opts: { kind?: "complete" | "groups_only"; oldRole?: boolean; responder?: (l: Llamada) => Response } = {}) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  const clock = { now: 1_800_000_000 };
  supabase.now = () => clock.now;
  supabase.oldWebRole = opts.oldRole === true;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const role = rolDe(new Headers(init?.headers).get("Authorization"));
      const l = { fn, role, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      // Como PostgREST con web6_01: solo `yala_web` ejecuta.
      if (role !== "yala_web") return Response.json({ code: "42501", message: `permission denied for function ${fn}` }, { status: 403 });
      return opts.responder?.(l) ?? Response.json({ op: "upsert", noop: false, created: true });
    }
    return supabase.fetcher(input, init);
  };
  const escritura: MapaDeEscritura = new Map([["/api/prueba/etiqueta", RUTA_PRUEBA]]);
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    nowMs: () => Date.UTC(2026, 11, 17, 12, 0, 0, 0),
    escritura,
  });
  const call = (req: Request) => app.fetch(req, env);
  const browser = new Browser(call);
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: opts.kind ?? "complete" });
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { supabase, browser, llamadas, call };
}

async function post(b: Browser, path: string, body: unknown, headers: Record<string, string> = {}) {
  const raw = typeof body === "string" ? body : JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE, ...headers },
  });
}

describe("app.ts · las rutas de escritura directa", () => {
  it("las rutas registradas son las de registros (parte 2), la Bandeja (parte 3), cuentas y catálogos (parte 4), planificación (parte 5), importar (paridad 1), el conciliador (paridad 2), favoritos (paridad 3), preferencias (paridad 7), correo y alertas (paridad 8) y partir y repetir un registro (YAL-850)", () => {
    expect([...RUTAS_DE_ESCRITURA.keys()]).toEqual([
      "/api/movimientos/crear",
      "/api/movimientos/editar",
      "/api/movimientos/borrar",
      "/api/movimientos/devoluciones/ver",
      "/api/movimientos/varios/ver",
      "/api/movimientos/varios/editar",
      "/api/movimientos/varios/deshacer",
      "/api/movimientos/varios/borrar",
      "/api/movimientos/sin-cuenta/ver",
      "/api/movimientos/sin-cuenta/mover",
      "/api/movimientos/partir/ver",
      "/api/movimientos/partir",
      "/api/movimientos/recurrente/ver",
      "/api/movimientos/recurrente",
      "/api/movimientos/vincular",
      "/api/bandeja/aprobar",
      "/api/bandeja/editar",
      "/api/bandeja/descartar",
      "/api/bandeja/digitos",
      "/api/bandeja/devolver",
      "/api/bandeja/eliminar",
      "/api/bandeja/unir",
      "/api/bandeja/es-pago",
      "/api/bandeja/separar",
      // Completar los de grupo, llevar uno a un grupo y transferencias (YAL-852).
      "/api/bandeja/grupo", "/api/bandeja/grupo/completar", "/api/bandeja/grupo/enlazar", "/api/bandeja/grupo/monto", "/api/bandeja/a-grupo", "/api/bandeja/transferir",
      "/api/cuentas/guardar",
      "/api/cuentas/archivar",
      "/api/cuentas/contenido",
      "/api/cuentas/saldo",
      "/api/cuentas/eliminar/ver",
      "/api/cuentas/eliminar",
      "/api/cuentas/moneda/ver",
      "/api/cuentas/moneda",
      "/api/cuentas/orden",
      "/api/cuentas/dinero",
      "/api/cuentas/diseno",
      "/api/cuentas/linea",
      "/api/cuentas/vincular",
      "/api/cuentas/separar",
      "/api/categorias/guardar",
      "/api/subcategorias/guardar",
      "/api/etiquetas/guardar",
      "/api/categorias/eliminar/ver",
      "/api/categorias/eliminar",
      "/api/etiquetas/eliminar/ver",
      "/api/etiquetas/eliminar",
      "/api/presupuestos/guardar",
      "/api/presupuestos/borrar",
      // Las alertas y los favoritos (YAL-870).
      "/api/presupuestos/alertas",
      "/api/presupuestos/favoritos",
      // Al terminar Pro, qué se conserva (YAL-860).
      "/api/plan/conservar",
      "/api/metas/guardar",
      "/api/metas/borrar",
      "/api/metas/usar",
      "/api/metas/salio",
      "/api/metas/tasa",
      "/api/metas/interes",
      "/api/pagos/guardar",
      "/api/pagos/borrar",
      "/api/pagos/pagar",
      "/api/pagos/pagar/deshacer",
      "/api/pagos/asociar",
      "/api/pagos/soltar",
      "/api/pagos/saltar",
      "/api/pagos/apuntar-en-grupo",
      "/api/pagos/foto",
      "/api/importar/previsualizar",
      "/api/importar/confirmar",
      "/api/conciliador/analizar",
      "/api/conciliador/aplicar",
      "/api/conciliador/usar",
      "/api/favoritos/listar",
      "/api/favoritos/guardar",
      "/api/favoritos/borrar",
      "/api/cuotas/guardar",
      "/api/cuotas/cerrar",
      "/api/cuotas/adelantar",
      "/api/cuotas/saldo/guardar",
      "/api/cuotas/saldo/devolver",
      // Ventas en cuotas (YAL-855).
      "/api/ventas/guardar", "/api/ventas/cobrar", "/api/ventas/borrar", "/api/prestamos/guardar", "/api/prestamos/terminar", "/api/prestamos/borrar", "/api/personas/cuenta",
      "/api/preferencias/guardar",
      "/api/divisas/guardar",
      "/api/flujo-de-caja/crear", "/api/flujo-de-caja/linea/agregar", "/api/flujo-de-caja/linea/calculo", "/api/flujo-de-caja/linea/borrar",
      "/api/flujo-de-caja/meses", "/api/flujo-de-caja/considerar", "/api/flujo-de-caja/reiniciar",
      // El permiso de Yala IA (YAL-861).
      "/api/ia/permisos/guardar",
      "/api/correo/estado",
      "/api/correo/activar",
      "/api/correo/reglas",
      // «Tu IA» (YAL-884).
      "/api/ia-conectadas/listar",
      "/api/ia-conectadas/quitar",
      "/api/alertas/listar",
      "/api/alertas/guardar",
      "/api/alertas/borrar",
    ]);
  });

  it("una ruta registrada escribe con el token de la sesión, su HLC c1 del nodo de la web y las unidades empaquetadas", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/prueba/etiqueta", { nombre: "Casa" });
    expect(res.status).toBe(201);
    expect(await res.json()).toEqual({ hecho: true });
    expect(llamadas).toHaveLength(1);
    const { fn, role, args } = llamadas[0]!;
    expect([fn, role]).toEqual(["web_upsert_tag", "yala_web"]);
    expect(args.p_fields).toEqual({ name: { name: "Casa" } });
    expect(args.p_row_hlc).toMatch(/^2026-12-17T12:00:00\.000Z-0000-0eb[0-9a-f]{13}$/);
  });

  it("un token de antes de web3_02 se renueva una vez y se repite; la cookie sigue valiendo con el token nuevo", async () => {
    const { browser, llamadas, supabase } = await montar({ oldRole: true });
    supabase.oldWebRole = false; // el hook ya da `yala_web` al renovar
    const res = await post(browser, "/api/prueba/etiqueta", { nombre: "Casa" });
    expect(res.status).toBe(201);
    expect(llamadas.map((l) => l.role)).toEqual(["yala_mcp_reader", "yala_web"]);
    // La segunda escritura ya sale con el token guardado: sin otra renovación.
    expect((await post(browser, "/api/prueba/etiqueta", { nombre: "Otra" })).status).toBe(201);
    expect(llamadas.map((l) => l.role)).toEqual(["yala_mcp_reader", "yala_web", "yala_web"]);
  });

  it("si al renovar sigue sin el rol, no insiste: 403 sin_permiso_de_escritura", async () => {
    const { browser, llamadas } = await montar({ oldRole: true });
    const res = await post(browser, "/api/prueba/etiqueta", { nombre: "Casa" });
    expect([res.status, await res.json()]).toEqual([403, { error: "sin_permiso_de_escritura" }]);
    expect(llamadas).toHaveLength(2);
  });

  it("cuenta volviendo a iCloud: 409 cuenta_en_reversa", async () => {
    const { browser } = await montar({ responder: () => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }) });
    const res = await post(browser, "/api/prueba/etiqueta", { nombre: "Casa" });
    expect([res.status, await res.json()]).toEqual([409, { error: "cuenta_en_reversa" }]);
  });

  it("sin web6_01 aplicado (la función no existe): 409 escritura_apagada", async () => {
    const { browser } = await montar({ responder: () => Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 }) });
    const res = await post(browser, "/api/prueba/etiqueta", { nombre: "Casa" });
    expect([res.status, await res.json()]).toEqual([409, { error: "escritura_apagada" }]);
  });

  it("lo que la ruta rechaza no llega a la base: 400 con el campo", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/prueba/etiqueta", { nombre: 7 });
    expect([res.status, await res.json()]).toEqual([400, { error: "entrada", campo: "nombre" }]);
    expect(llamadas).toHaveLength(0);
  });

  it("cuenta solo Grupos, otro origen, cuerpo que no es JSON, sin sesión y dirección desconocida", async () => {
    const soloGrupos = await montar({ kind: "groups_only" });
    expect(await (await post(soloGrupos.browser, "/api/prueba/etiqueta", { nombre: "Casa" })).json()).toEqual({ error: "solo_grupos" });
    expect(soloGrupos.llamadas).toHaveLength(0);

    const { browser, llamadas, call } = await montar();
    expect((await post(browser, "/api/prueba/etiqueta", { nombre: "Casa" }, { Origin: "https://malo.test" })).status).toBe(403);
    expect((await post(browser, "/api/prueba/etiqueta", "no-json")).status).toBe(400);
    expect((await post(browser, "/api/prueba/otra", { nombre: "Casa" })).status).toBe(404);
    expect(llamadas).toHaveLength(0);

    const anonimo = new Browser(call);
    expect((await post(anonimo, "/api/prueba/etiqueta", { nombre: "Casa" })).status).toBe(401);
  });
});
