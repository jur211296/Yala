/**
 * Paridad de Yala web con iOS, parte 3 de 9: los favoritos.
 *
 * - El SQL de web7_01 y su marcha atrás, en lectura estática (aquí no hay Postgres). Su comportamiento (guard, dominio,
 *   reloj subido por encima de la fila, tombstone, idempotencia y marcha atrás) lo prueba `sql/correr.sh` contra un
 *   Postgres local y efímero; no corre en vitest.
 * - La lista cerrada de funciones y de salida.
 * - Las tres rutas de punta a punta (`/api/favoritos/listar`, `guardar` y `borrar`) con la nube de imitación.
 * - La lógica de la página: qué ofrece la fila de Nuevo registro, cuándo se registra en un toque y qué registro crea
 *   (también de punta a punta por `/api/movimientos/crear`), qué viaja al editar y al reordenar.
 * - Los textos en los 16 idiomas.
 */
import { readFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import {
  cambiosDeFavorito,
  cambiosDeOrden,
  favoritosDelTipo,
  listoParaRegistrar,
  moverFavorito,
  registroDeFavorito,
  type Favorito,
} from "../../src/client/app/api";
import { TEXTOS_FAVORITOS } from "../../src/client/i18n/areas/apuntar";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { isAllowedEgress } from "../../src/worker/egress";
import { columnasDeFavorito, favoritoDeFila } from "../../src/worker/escrituraFavoritos";
import { ENTIDADES_CON_FAVORITOS, WEB_RPCS, WEB_RPCS_FAVORITOS, empaquetar } from "../../src/worker/escrituraPersonal";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, SB_URL, TURNSTILE_OK, type TestUser } from "../fakes";

const SQL = readFileSync(new URL("../../supabase/web7_01_favoritos_escritura.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web7_01_rollback.sql", import.meta.url), "utf8");
const sinComentarios = (s: string) => s.replace(/--[^\n]*/g, "");
const CODIGO = sinComentarios(SQL);
const CODIGO_ROLLBACK = sinComentarios(ROLLBACK);

function cuerpo(fn: string): string {
  const ini = CODIGO.indexOf(`create or replace function public.${fn}(`);
  expect(ini, `falta ${fn}`).toBeGreaterThanOrEqual(0);
  return CODIGO.slice(ini, CODIGO.indexOf("$$;", ini));
}

function firmasConcedidas(): Map<string, string> {
  const out = new Map<string, string>();
  for (const m of CODIGO.matchAll(/grant execute on function public\.(\w+)\(([^)]*)\) to ([\w, ]+);/g)) {
    expect(m[3]!.trim(), `${m[1]} se concede a ${m[3]}`).toBe("yala_web");
    out.set(m[1]!, m[2]!.replace(/\s+/g, ""));
  }
  return out;
}

// ─── El SQL ────────────────────────────────────────────────────────────────────────────────────────────────────

describe("web7_01 · el SQL (lectura estática)", () => {
  it("las tres funciones son SECURITY DEFINER con search_path fijo, y lo primero que tocan es el guard de web6_01", () => {
    expect([...WEB_RPCS_FAVORITOS]).toEqual(["web_list_favorite_payments", "web_upsert_favorite_payment", "web_delete_favorite_payment"]);
    for (const fn of WEB_RPCS_FAVORITOS) {
      const c = cuerpo(fn);
      expect(c, fn).toMatch(/\n\s*security definer\s*\n/);
      expect(c, fn).toMatch(/\n\s*set search_path = public\s*\n/);
      const puras = new Set(["web_personal_field", "web_personal_touches", "web_personal_has_value", "web_personal_currency_ok", "web_personal_name_ok"]);
      const dentro = c.slice(c.indexOf("as $$"));
      const primera = [...dentro.matchAll(/public\.(web_personal_\w+|apply_delta)\(/g)].map((m) => m[1]!).find((f) => !puras.has(f));
      expect(primera, fn).toBe("web_personal_write_guard");
      // Se escribe por el núcleo de web6_01, nunca con `apply_delta` a pelo.
      expect(c, fn).not.toContain("apply_delta(");
    }
    expect(cuerpo("web_upsert_favorite_payment")).toContain("public.web_personal_apply('favorite_payments', p_sync_id, 'upsert', p_fields, p_row_hlc)");
    expect(cuerpo("web_delete_favorite_payment")).toContain("public.web_personal_apply('favorite_payments', p_sync_id, 'tombstone', null, p_row_hlc)");
    expect(cuerpo("web_list_favorite_payments")).toMatch(/where f\.user_id = v_uid and f\.deleted = false/);
  });

  it("EXECUTE solo para yala_web en las tres; se les quita a public, anon, authenticated y al conector; ningún permiso de tabla", () => {
    const concedidas = firmasConcedidas();
    expect([...concedidas.keys()].sort()).toEqual([...WEB_RPCS_FAVORITOS].sort());
    for (const [fn, tipos] of concedidas) {
      const firma = tipos ? tipos.split(",").join(",\\s*") : "";
      expect(CODIGO, fn).toMatch(new RegExp(`revoke execute on function public\\.${fn}\\(${firma}\\) from public, anon, authenticated, yala_mcp_reader;`));
    }
    expect(CODIGO).not.toMatch(/grant\s+(select|insert|update|delete|all)\b/i);
    expect(CODIGO).not.toMatch(/to\s+yala_mcp_reader/i);
    expect(CODIGO).not.toMatch(/\bto\s+(anon|authenticated|public)\s*;/i);
    // La interna que se redefine sigue sin EXECUTE para nadie de fuera.
    expect(CODIGO).toContain("revoke execute on function public.web_personal_entities() from public, anon, authenticated, yala_mcp_reader, yala_web;");
  });

  it("web_personal_entities() suma favorite_payments a las nueve de web6_01, igual que el Worker", () => {
    const lista = /select array\[([^\]]*)\]::text\[\]/.exec(cuerpo("web_personal_entities"))?.[1] ?? "";
    expect([...lista.matchAll(/'(\w+)'/g)].map((m) => m[1])).toEqual([...ENTIDADES_CON_FAVORITOS]);
  });

  it("el dominio de FavoritePayment: tipo, monto, naturaleza, nota, orden, divisa, referencias vivas y destino distinto", () => {
    const c = cuerpo("web_upsert_favorite_payment");
    expect(c).toContain("not in ('expense', 'income', 'transfer')");
    expect(c).toContain("(v_amount #>> '{}')::numeric <= 0");
    expect(c).toContain("not in ('esencial', 'prioritaria', 'opcional', 'sin_clasificacion')");
    expect(c).toContain("length(v_note #>> '{}') > 500");
    expect(c).toContain("(v_order #>> '{}')::integer > 100000");
    expect(c).toContain("web_personal_currency_ok(public.web_personal_field(p_fields, 'currency_code'))");
    for (const [tabla, col] of [["accounts", "account_ref"], ["accounts", "destination_account_ref"], ["subcategories", "subcategory_ref"]]) {
      expect(c).toContain(`web_personal_ref_ok('${tabla}', public.web_personal_field(p_fields, '${col}'))`);
    }
    expect(c).toContain("web_personal_refs_ok('tags', public.web_personal_field(p_fields, 'tag_refs'))");
    expect(c).toContain("lower(v_origin) = lower(v_dest)");
    expect(c).toMatch(/web_personal_name_ok\(public\.web_personal_field\(p_fields, 'name'\), 120\)/);
  });

  it("la guarda de arriba exige web6_01 y g24_01; la verificación de abajo revisa las tres firmas y los permisos", () => {
    const guarda = CODIGO.slice(0, CODIGO.indexOf("create or replace function"));
    expect(guarda).toContain("to_regprocedure('public.web_personal_write_guard()') is null");
    expect(guarda).toContain("column_name = 'destination_account_ref'");
    const verify = CODIGO.slice(CODIGO.indexOf("do $verify$"));
    const lista = /c_rpcs constant text\[\] := array\[([\s\S]*?)\];/.exec(verify)?.[1] ?? "";
    const firmas = new Map([...lista.matchAll(/'public\.(\w+)\(([^)]*)\)'/g)].map((m) => [m[1]!, m[2]!] as const));
    expect(firmas).toEqual(firmasConcedidas());
    expect(verify).toContain("has_function_privilege('yala_web', v_sig, 'EXECUTE')");
    expect(verify).toContain("array['anon', 'authenticated', 'yala_mcp_reader']");
    expect(verify).toContain("prosecdef");
    expect(verify).toMatch(/has_table_privilege\('yala_web', 'public\.favorite_payments', v_priv\)/);
    expect(verify).toMatch(/'favorite_payments' = any \(public\.web_personal_entities\(\)\)/);
  });

  it("la marcha atrás quita el EXECUTE, borra las tres y devuelve web_personal_entities() a sus nueve tablas, sin tocar web6_01", () => {
    for (const fn of WEB_RPCS_FAVORITOS) expect(CODIGO_ROLLBACK, fn).toMatch(new RegExp(`drop function if exists public\\.${fn}\\(`));
    expect(CODIGO_ROLLBACK).toContain("revoke execute on function %s from yala_web");
    const nueve = /select array\[([^\]]*)\]::text\[\]/.exec(CODIGO_ROLLBACK)?.[1] ?? "";
    expect([...nueve.matchAll(/'(\w+)'/g)].map((m) => m[1])).toEqual([...ENTIDADES_CON_FAVORITOS].filter((e) => e !== "favorite_payments"));
    expect(CODIGO_ROLLBACK).not.toMatch(/drop function if exists public\.web_(personal|upsert_tx|delete_tx)/);
    expect(CODIGO_ROLLBACK).toContain("do $verify$");
  });
});

// ─── Funciones y salida ────────────────────────────────────────────────────────────────────────────────────────

describe("la lista cerrada", () => {
  const env = makeEnv();
  const ok = (method: string, url: string) => isAllowedEgress(env, method, new URL(url));

  it("las 17 de web6_01 siguen intactas y aparte; las tres de favoritos salen por POST y por su nombre exacto", () => {
    expect(WEB_RPCS).toHaveLength(17);
    for (const fn of WEB_RPCS_FAVORITOS) {
      expect(WEB_RPCS as readonly string[]).not.toContain(fn);
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(true);
      expect(ok("GET", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(false);
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}?select=*`), fn).toBe(false);
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}x`), fn).toBe(false);
    }
  });

  it("empaquetar acepta favorite_payments, una columna por unidad, con el monto a cuatro decimales; rechaza las del servidor", () => {
    const p = empaquetar("favorite_payments", { name: "Café", amount: 8.5, tag_refs: [] });
    expect(p).toEqual({ ok: true, campos: { name: { name: "Café" }, amount: { amount: "8.5000" }, tag_refs: { tag_refs: [] } }, unidades: ["name", "amount", "tag_refs"] });
    expect(empaquetar("favorite_payments", { hlc: "x" })).toMatchObject({ ok: false, motivo: "columna" });
    expect(empaquetar("favorite_payments", { color: "x" })).toMatchObject({ ok: false, motivo: "columna" });
  });
});

// ─── Las rutas ─────────────────────────────────────────────────────────────────────────────────────────────────

const AHORA_MS = Date.parse("2026-12-18T15:00:00.000Z");
// La sesión se firma con este reloj y `jose` la comprueba con el de la máquina: sin fijarlo, la prueba caducaba una hora
// después de AHORA_MS (empezó a fallar el 18-dic a las 16:00 UTC).
beforeAll(() => vi.useFakeTimers({ toFake: ["Date"], now: AHORA_MS }));
afterAll(() => vi.useRealTimers());
const PEN = "aaaaaaaa-0000-4000-8000-000000000001";
const USD = "aaaaaaaa-0000-4000-8000-000000000002";
const VIEJA = "aaaaaaaa-0000-4000-8000-000000000003";
const SUB_CAFE = "cccccccc-0000-4000-8000-000000000001";
const CAT_COMIDA = "bbbbbbbb-0000-4000-8000-000000000001";
const ETIQUETA = "eeeeeeee-0000-4000-8000-000000000001";
const FAV = (n: number) => `99999999-0000-4000-8000-${String(n).padStart(12, "0")}`;

interface Llamada {
  fn: string;
  args: Record<string, unknown>;
}

/** Lo que devuelve `web_list_favorite_payments()`: filas como las de PostgREST, en su orden. */
const FILAS = [
  { sync_id: FAV(1), name: "Café", transaction_type: "expense", amount: "8.5000", note: null, account_ref: PEN, destination_account_ref: null, subcategory_ref: SUB_CAFE, tag_refs: [ETIQUETA], need_override: "opcional", currency_code: "PEN", created_at: "2026-12-01T00:00:00+00:00", display_order: 0, hlc: "h", deleted: false, server_seq: 3 },
  { sync_id: FAV(2), name: "Ahorro", transaction_type: "transfer", amount: "100", note: "mensual", account_ref: PEN, destination_account_ref: USD, subcategory_ref: null, tag_refs: null, need_override: null, currency_code: "PEN", created_at: "2026-12-02T00:00:00+00:00", display_order: 1 },
  { sync_id: FAV(3), name: "Sueldo", transaction_type: "income", amount: null, note: "", account_ref: null, subcategory_ref: null, tag_refs: null, need_override: null, currency_code: null, created_at: "2026-12-03T00:00:00+00:00", display_order: null },
  { sync_id: "no-uuid", name: "roto" },
];

async function montar(responder?: (l: Llamada) => Response | undefined) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = responder?.(l);
      if (propia) return propia;
      if (fn === "web_list_favorite_payments") return Response.json(FILAS);
      return Response.json({ op: "upsert", sync_id: l.args.p_sync_id, hlc: l.args.p_row_hlc, noop: false, created: true });
    }
    return supabase.fetcher(input, init);
  };
  const app = createApp({
    fetcher,
    verify: makeReaderVerifier(env, supabase.jwks),
    appVerify: makeAppVerifier(env, supabase.jwks),
    nowSec: () => clock.now,
    nowMs: () => AHORA_MS,
  });
  const browser = new Browser((req: Request) => app.fetch(req, env));
  const ana: TestUser = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  supabase.seed("accounts", ana, [
    { sync_id: PEN, name: "BCP", currency_code: "PEN", is_archived: false },
    { sync_id: USD, name: "Dólares", currency_code: "USD", is_archived: false },
    { sync_id: VIEJA, name: "Vieja", currency_code: "PEN", is_archived: true },
  ]);
  supabase.seed("categories", ana, [{ sync_id: CAT_COMIDA, name: "Comida", is_income: false }]);
  supabase.seed("subcategories", ana, [{ sync_id: SUB_CAFE, name: "Café", category_ref: CAT_COMIDA }]);
  supabase.seed("tags", ana, [{ sync_id: ETIQUETA, name: "Oficina" }]);
  const start = await browser.request("/auth/start", { form: { provider: "apple", "cf-turnstile-response": TURNSTILE_OK } });
  const to = new URL(start.headers.get("Location") ?? "");
  const back = new URL(to.searchParams.get("redirect_to") ?? "");
  back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
  await browser.request(back.toString());
  return { browser, llamadas };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const plano = (campos: unknown) => Object.assign({}, ...Object.values(campos as Record<string, Record<string, unknown>>)) as Record<string, unknown>;

describe("POST /api/favoritos/listar", () => {
  it("los favoritos en el orden de la nube, con los nombres de la web; lo ilegible se salta", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/favoritos/listar", {});
    expect(res.status).toBe(200);
    const { favoritos } = (await res.json()) as { favoritos: Favorito[] };
    expect(llamadas).toEqual([{ fn: "web_list_favorite_payments", args: {} }]);
    expect(favoritos).toEqual([
      { id: FAV(1), nombre: "Café", tipo: "gasto", importe: 8.5, nota: null, cuenta: PEN, destino: null, subcategoria: SUB_CAFE, etiquetas: [ETIQUETA], naturaleza: "opcional", divisa: "PEN", orden: 0 },
      { id: FAV(2), nombre: "Ahorro", tipo: "transferencia", importe: 100, nota: "mensual", cuenta: PEN, destino: USD, subcategoria: null, etiquetas: [], naturaleza: null, divisa: "PEN", orden: 1 },
      { id: FAV(3), nombre: "Sueldo", tipo: "ingreso", importe: null, nota: null, cuenta: null, destino: null, subcategoria: null, etiquetas: [], naturaleza: null, divisa: null, orden: 2 },
    ]);
  });

  it("sin web7_01 aplicada (la función no existe) responde escritura_apagada; con la cuenta volviendo a iCloud, cuenta_en_reversa", async () => {
    const apagada = await montar(() => Response.json({ code: "PGRST202", message: "not found" }, { status: 404 }));
    const r1 = await post(apagada.browser, "/api/favoritos/listar", {});
    expect([r1.status, await r1.json()]).toEqual([409, { error: "escritura_apagada" }]);
    const reversa = await montar(() => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }));
    const r2 = await post(reversa.browser, "/api/favoritos/listar", {});
    expect([r2.status, await r2.json()]).toEqual([409, { error: "cuenta_en_reversa" }]);
  });
});

describe("POST /api/favoritos/guardar", () => {
  it("crear: un id nuevo, nombre y tipo, la fecha de creación del Worker, el monto a cuatro decimales y su HLC de la web", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/favoritos/guardar", {
      nombre: "  Café   de la tarde ",
      tipo: "gasto",
      importe: 8.499,
      cuenta: PEN.toUpperCase(),
      subcategoria: SUB_CAFE,
      etiquetas: [ETIQUETA, ETIQUETA],
      naturaleza: "opcional",
      divisa: "pen",
      nota: "con leche",
      orden: 4,
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as { id: string; creado: boolean };
    expect(body.creado).toBe(true);
    expect(body.id).toMatch(/^[0-9a-f-]{36}$/);
    expect(llamadas).toHaveLength(1);
    const l = llamadas[0]!;
    expect(l.fn).toBe("web_upsert_favorite_payment");
    expect(l.args.p_sync_id).toBe(body.id);
    expect(String(l.args.p_row_hlc)).toMatch(/^2026-12-18T15:00:00\.000Z-[0-9a-f]{4}-0eb[0-9a-f]{13}$/);
    expect(plano(l.args.p_fields)).toEqual({
      name: "Café de la tarde",
      transaction_type: "expense",
      amount: "8.5000",
      account_ref: PEN,
      subcategory_ref: SUB_CAFE,
      tag_refs: [ETIQUETA],
      need_override: "opcional",
      currency_code: "PEN",
      note: "con leche",
      display_order: 4,
      created_at: "2026-12-18T15:00:00.000Z",
    });
  });

  it("editar: solo lo que llega (reordenar es `{id, orden}`), y `null` quita el valor", async () => {
    const { browser, llamadas } = await montar();
    const r1 = await post(browser, "/api/favoritos/guardar", { id: FAV(1), orden: 3 });
    expect([r1.status, await r1.json()]).toEqual([200, { id: FAV(1), creado: false }]);
    expect(llamadas[0]!.args.p_fields).toEqual({ display_order: { display_order: 3 } });
    await post(browser, "/api/favoritos/guardar", { id: FAV(1), importe: null, nota: "", destino: null });
    expect(plano(llamadas[1]!.args.p_fields)).toEqual({ amount: null, note: null, destination_account_ref: null });
    // Sin nada que cambiar no se llama a la base.
    const r3 = await post(browser, "/api/favoritos/guardar", { id: FAV(1) });
    expect([r3.status, await r3.json(), llamadas.length]).toEqual([200, { id: FAV(1), sin_cambios: true }, 2]);
  });

  it("lo que no vale es 400 con su campo, sin llamar a la base", async () => {
    const { browser, llamadas } = await montar();
    const casos: [unknown, string][] = [
      [{ tipo: "gasto" }, "nombre"],
      [{ nombre: "X" }, "tipo"],
      [{ nombre: "X", tipo: "expense" }, "tipo"],
      [{ nombre: "X", tipo: "gasto", importe: 0 }, "importe"],
      [{ nombre: "X", tipo: "gasto", importe: -3 }, "importe"],
      [{ nombre: "X", tipo: "gasto", importe: "8" }, "importe"],
      [{ nombre: "X".repeat(121), tipo: "gasto" }, "nombre"],
      [{ nombre: "X", tipo: "gasto", nota: "x".repeat(501) }, "nota"],
      [{ nombre: "X", tipo: "transferencia", cuenta: PEN, destino: PEN }, "destino"],
      [{ nombre: "X", tipo: "gasto", cuenta: "bcp" }, "cuenta"],
      [{ nombre: "X", tipo: "gasto", etiquetas: ["x"] }, "etiquetas"],
      [{ nombre: "X", tipo: "gasto", naturaleza: "lujo" }, "naturaleza"],
      [{ nombre: "X", tipo: "gasto", divisa: "XXX" }, "divisa"],
      [{ nombre: "X", tipo: "gasto", orden: 1.5 }, "orden"],
      [{ nombre: "X", tipo: "gasto", orden: -1 }, "orden"],
      [{ id: "1", orden: 1 }, "id"],
    ];
    for (const [cuerpo, campo] of casos) {
      const r = await post(browser, "/api/favoritos/guardar", cuerpo);
      expect([r.status, await r.json()], JSON.stringify(cuerpo)).toEqual([400, { error: "entrada", campo }]);
    }
    expect(llamadas).toEqual([]);
  });

  it("los errores de la base: una referencia muerta (yala_bad_request) es 400; uno que ya no está, 404", async () => {
    const malo = await montar(() => Response.json({ code: "P0001", message: "yala_bad_request" }, { status: 400 }));
    expect((await post(malo.browser, "/api/favoritos/guardar", { nombre: "X", tipo: "gasto", cuenta: VIEJA })).status).toBe(400);
    const ido = await montar(() => Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 }));
    const r = await post(ido.browser, "/api/favoritos/guardar", { id: FAV(9), nombre: "X" });
    expect([r.status, await r.json()]).toEqual([404, { error: "no_existe" }]);
  });
});

describe("POST /api/favoritos/borrar", () => {
  it("tombstone por web_delete_favorite_payment, con su HLC; sin id válido, 400", async () => {
    const { browser, llamadas } = await montar();
    const r = await post(browser, "/api/favoritos/borrar", { id: FAV(2).toUpperCase() });
    expect([r.status, await r.json()]).toEqual([200, { id: FAV(2), borrado: true }]);
    expect(llamadas[0]!.fn).toBe("web_delete_favorite_payment");
    expect(Object.keys(llamadas[0]!.args).sort()).toEqual(["p_row_hlc", "p_sync_id"]);
    expect((await post(browser, "/api/favoritos/borrar", {})).status).toBe(400);
  });
});

// ─── Usar un favorito ──────────────────────────────────────────────────────────────────────────────────────────

const f = (o: Partial<Favorito>): Favorito => ({
  id: FAV(1),
  nombre: "Café",
  tipo: "gasto",
  importe: 8.5,
  nota: null,
  cuenta: PEN,
  destino: null,
  subcategoria: SUB_CAFE,
  etiquetas: [],
  naturaleza: null,
  divisa: "PEN",
  orden: 0,
  ...o,
});
const CUENTAS = [
  { id: PEN, nombre: "BCP", divisa: "PEN", archivada: false },
  { id: USD, nombre: "Dólares", divisa: "USD", archivada: false },
  { id: VIEJA, nombre: "Vieja", divisa: "PEN", archivada: true },
];
const TEXTOS = { transferenciaA: (x: string) => `Transferencia a ${x}`, transferenciaDe: (x: string) => `Transferencia de ${x}` };

describe("la fila de Nuevo registro y «Registrar ahora»", () => {
  it("la fila ofrece solo los del tipo elegido, en su orden", () => {
    const lista = [f({ id: "a" }), f({ id: "b", tipo: "transferencia" }), f({ id: "c" }), f({ id: "d", tipo: "ingreso" })];
    expect(favoritosDelTipo(lista, "gasto").map((x) => x.id)).toEqual(["a", "c"]);
    expect(favoritosDelTipo(lista, "transferencia").map((x) => x.id)).toEqual(["b"]);
  });

  it("se registra en un toque con monto y cuenta viva; una transferencia, además con destino vivo y distinto", () => {
    expect(listoParaRegistrar(f({}), CUENTAS)).toBe(true);
    expect(listoParaRegistrar(f({ importe: null }), CUENTAS)).toBe(false);
    expect(listoParaRegistrar(f({ cuenta: null }), CUENTAS)).toBe(false);
    expect(listoParaRegistrar(f({ cuenta: VIEJA }), CUENTAS)).toBe(false);
    expect(listoParaRegistrar(f({ cuenta: "ya-no-existe" }), CUENTAS)).toBe(false);
    expect(listoParaRegistrar(f({ tipo: "transferencia", destino: USD }), CUENTAS)).toBe(true);
    expect(listoParaRegistrar(f({ tipo: "transferencia", destino: null }), CUENTAS)).toBe(false);
    expect(listoParaRegistrar(f({ tipo: "transferencia", destino: VIEJA }), CUENTAS)).toBe(false);
    expect(listoParaRegistrar(f({ tipo: "transferencia", destino: PEN }), CUENTAS)).toBe(false);
  });

  it("el registro: hoy, la nota o el nombre, la divisa del favorito o de la cuenta, sus etiquetas; la transferencia con sus dos notas", () => {
    expect(registroDeFavorito(f({ etiquetas: [ETIQUETA], divisa: null }), CUENTAS, "2026-12-18", TEXTOS)).toEqual({
      tipo: "gasto",
      importe: 8.5,
      divisa: "PEN",
      cuenta: PEN,
      subcategoria: SUB_CAFE,
      nota: "Café",
      fecha: "2026-12-18",
      etiquetas: [ETIQUETA],
    });
    expect(registroDeFavorito(f({ nota: "  con leche ", divisa: "USD" }), CUENTAS, "2026-12-18", TEXTOS)).toMatchObject({ nota: "con leche", divisa: "USD" });
    expect(registroDeFavorito(f({ tipo: "transferencia", destino: USD, subcategoria: null, importe: 100 }), CUENTAS, "2026-12-18", TEXTOS)).toEqual({
      tipo: "transferencia",
      importe: 100,
      cuenta: PEN,
      cuenta_destino: USD,
      importe_destino: null,
      nota: "Café",
      nota_salida: "Transferencia a Dólares",
      nota_entrada: "Transferencia de BCP",
      fecha: "2026-12-18",
    });
    expect(registroDeFavorito(f({ importe: null }), CUENTAS, "2026-12-18", TEXTOS)).toBeNull();
  });

  it("de punta a punta: «Registrar ahora» crea el gasto en la nube por web_upsert_tx_item, con signo, cuenta, categoría y etiquetas", async () => {
    const { browser, llamadas } = await montar();
    const lista = (await (await post(browser, "/api/favoritos/listar", {})).json()) as { favoritos: Favorito[] };
    const cafe = lista.favoritos[0]!;
    const datos = registroDeFavorito(cafe, CUENTAS, "2026-12-18", TEXTOS)!;
    const res = await post(browser, "/api/movimientos/crear", datos);
    expect(res.status).toBe(201);
    const tx = llamadas.find((l) => l.fn === "web_upsert_tx_item")!;
    const p = plano(tx.args.p_fields);
    expect(p).toMatchObject({ amount: "-8.5000", currency_code: "PEN", account_ref: PEN, subcategory_ref: SUB_CAFE, note: "Café", tag_refs: [ETIQUETA] });
  });
});

describe("editar y ordenar desde la página", () => {
  it("al editar viaja solo lo que cambió (listas por contenido); uno nuevo, todo", () => {
    const antes = f({ etiquetas: [ETIQUETA] });
    const ahora = { nombre: "Café", tipo: "gasto" as const, importe: 9, nota: null, cuenta: PEN, destino: null, subcategoria: SUB_CAFE, divisa: "PEN" };
    expect(cambiosDeFavorito(antes, ahora)).toEqual({ id: FAV(1), importe: 9 });
    expect(cambiosDeFavorito(antes, { ...ahora, importe: 8.5, etiquetas: [ETIQUETA] })).toEqual({ id: FAV(1) });
    expect(cambiosDeFavorito(antes, { ...ahora, importe: 8.5, etiquetas: [] })).toEqual({ id: FAV(1), etiquetas: [] });
    expect(cambiosDeFavorito(null, ahora)).toEqual(ahora);
  });

  it("mover cambia dos de sitio; solo viajan las posiciones que cambian, renumeradas aunque el iPhone traiga huecos o repetidos", () => {
    const lista = [f({ id: "a", orden: 0 }), f({ id: "b", orden: 0 }), f({ id: "c", orden: 7 })];
    const movida = moverFavorito(lista, "c", -1);
    expect(movida.map((x) => x.id)).toEqual(["a", "c", "b"]);
    expect(cambiosDeOrden(lista, movida)).toEqual([
      { id: "c", orden: 1 },
      { id: "b", orden: 2 },
    ]);
    expect(moverFavorito(lista, "a", -1).map((x) => x.id)).toEqual(["a", "b", "c"]);
    expect(moverFavorito(lista, "zz", 1).map((x) => x.id)).toEqual(["a", "b", "c"]);
  });

  it("el Worker lee lo que manda la página igual que la ruta (columnas), y una fila de la nube igual que la lista", () => {
    expect(columnasDeFavorito({ nombre: "X", tipo: "ingreso" }, true)).toEqual({ ok: true, plano: { name: "X", transaction_type: "income" } });
    expect(columnasDeFavorito({ orden: 2 }, false)).toEqual({ ok: true, plano: { display_order: 2 } });
    expect(favoritoDeFila({ sync_id: FAV(5), transaction_type: "raro", amount: "0", display_order: "x" }, 4)).toMatchObject({ tipo: "gasto", importe: null, orden: 4 });
  });
});

// ─── Textos ────────────────────────────────────────────────────────────────────────────────────────────────────

describe("textos de favoritos", () => {
  it("los 16 idiomas con las mismas claves; los que no son español, traducidos", () => {
    const es = TEXTOS_FAVORITOS.es;
    const claves = Object.keys(es).sort();
    const idiomas = Object.keys(TEXTOS_FAVORITOS);
    expect(idiomas).toHaveLength(16);
    for (const [l, tx] of Object.entries(TEXTOS_FAVORITOS)) {
      expect(Object.keys(tx).sort(), l).toEqual(claves);
      for (const [k, v] of Object.entries(tx)) {
        const texto = typeof v === "function" ? (v as (x: string) => string)("Café") : v;
        expect(typeof texto, `${l}.${k}`).toBe("string");
        expect((texto as string).trim().length, `${l}.${k}`).toBeGreaterThan(0);
        if (typeof v === "function") expect(texto, `${l}.${k}`).toContain("Café");
      }
      if (!l.startsWith("es")) {
        expect(tx.registrarAhora, l).not.toBe(es.registrarAhora);
        expect(tx.faltaParaRegistrar, l).not.toBe(es.faltaParaRegistrar);
      }
    }
    expect(TEXTOS_FAVORITOS["en-GB"].titulo).toBe("Favourites");
    expect(TEXTOS_FAVORITOS["es-AR"].vacio).toBe("Aún no tenés favoritos");
  });
});
