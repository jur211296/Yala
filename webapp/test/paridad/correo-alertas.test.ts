/**
 * Paridad de Yala web con iOS, parte 8 de 9 (YAL-589): el correo del banco, las reglas de captura y las notificaciones.
 *
 * - El SQL de web7_04 y su marcha atrás, en lectura estática. Su comportamiento (guard, qué deja cada tipo, reloj,
 *   tombstone, idempotencia y marcha atrás en los dos órdenes con web7_01) lo prueba `sql/alertas.sh` contra un Postgres
 *   local y efímero; no corre en vitest.
 * - La lista cerrada de funciones y de salida.
 * - El correo: la entrada del gateway con un stub (estado, activar, apagado, caído y la renovación por `role`).
 * - Las reglas de captura: el JSON que escribe la app (claves ordenadas, fechas sin milisegundos, UUID en mayúsculas),
 *   las entradas que esta versión no entiende se conservan, repetidas fuera, topes, y la ruta por `web_upsert_account`.
 * - Las alertas: listar, crear un recordatorio propio, editar solo lo que su tipo deja y borrar.
 * - Los textos en los 16 idiomas.
 */
import { readFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { cambiosDeAlerta } from "../../src/client/app/ajustes/cambiosDeAlerta";
import { TEXTOS } from "../../src/client/i18n/areas/correoAlertas";
import { createApp } from "../../src/worker/app";
import { clienteCorreo, reglasDelCuerpo, type MailSettingsBinding, type ResultadoCorreo } from "../../src/worker/correoBanco";
import { makeAppVerifier } from "../../src/worker/device";
import { isAllowedEgress } from "../../src/worker/egress";
import { ENTIDADES_CON_ALERTAS, ENTIDADES_CON_FAVORITOS, WEB_RPCS_ALERTAS, WEB_RPCS_TODAS, empaquetar } from "../../src/worker/escrituraPersonal";
import { alertaDeFila, columnasDeAlerta, type Alerta } from "../../src/worker/escrituraAlertas";
import { escribirReglas, isoSwift, leerReglas, mismaCondicion, type Regla } from "../../src/worker/lecturas/reglasCaptura";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, TURNSTILE_OK, type TestUser } from "../fakes";

const SQL = readFileSync(new URL("../../supabase/web7_04_notificaciones_escritura.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web7_04_rollback.sql", import.meta.url), "utf8");
const sinComentarios = (s: string) => s.replace(/--[^\n]*/g, "");
const CODIGO = sinComentarios(SQL);
const CODIGO_ROLLBACK = sinComentarios(ROLLBACK);

function cuerpo(fn: string): string {
  const ini = CODIGO.indexOf(`create or replace function public.${fn}(`);
  expect(ini, `falta ${fn}`).toBeGreaterThanOrEqual(0);
  return CODIGO.slice(ini, CODIGO.indexOf("$$;", ini));
}

// ─── El SQL ────────────────────────────────────────────────────────────────────────────────────────────────────

describe("web7_04 · el SQL (lectura estática)", () => {
  it("las tres funciones públicas son SECURITY DEFINER con search_path fijo y empiezan por el guard de web6_01", () => {
    expect([...WEB_RPCS_ALERTAS]).toEqual(["web_list_notification_items", "web_upsert_notification_item", "web_delete_notification_item"]);
    for (const fn of WEB_RPCS_ALERTAS) {
      const c = cuerpo(fn);
      expect(c, fn).toMatch(/\n\s*security definer\s*\n/);
      expect(c, fn).toMatch(/\n\s*set search_path = public\s*\n/);
      expect(c.slice(c.indexOf("as $$")), fn).toMatch(/^as \$\$[\s\S]*?public\.web_personal_write_guard\(\)/);
      expect(c, fn).not.toContain("apply_delta(");
    }
    expect(cuerpo("web_upsert_notification_item")).toContain("public.web_personal_apply('notification_items', p_sync_id, 'upsert', p_fields, p_row_hlc)");
    expect(cuerpo("web_delete_notification_item")).toContain("public.web_personal_apply('notification_items', p_sync_id, 'tombstone', null, p_row_hlc)");
  });

  it("EXECUTE solo para yala_web en las tres públicas; las ayudantes no se conceden a nadie", () => {
    const concedidas = [...CODIGO.matchAll(/grant execute on function public\.(\w+)\([^)]*\) to ([\w, ]+);/g)].map((m) => [m[1], m[2]!.trim()]);
    expect(concedidas.map(([f]) => f).sort()).toEqual([...WEB_RPCS_ALERTAS].sort());
    for (const [, a] of concedidas) expect(a).toBe("yala_web");
    for (const fn of ["web_notification_text_ok", "web_notification_int_ok", "web_notification_weekdays_ok"]) {
      expect(CODIGO).toMatch(new RegExp(`revoke (all|execute) on function public\\.${fn}\\([^)]*\\) from public`));
    }
    expect(CODIGO).not.toMatch(/grant (select|insert|update|delete)/i);
  });

  it("al crear solo recordatorios propios; tipo y fecha de creación no cambian; borrar solo los propios", () => {
    const up = cuerpo("web_upsert_notification_item");
    expect(up).toMatch(/type_raw[\s\S]*'custom'/);
    expect(up).toContain("created_at");
    expect(up).toContain("not_allowed");
    expect(cuerpo("web_delete_notification_item")).toMatch(/'custom'/);
  });

  it("web7_04 añade notification_items a la lista que haya (no la reescribe fija); la marcha atrás solo la quita", () => {
    expect(CODIGO).toContain("public.web_personal_entities()");
    expect(CODIGO).toContain("'notification_items'");
    expect(CODIGO_ROLLBACK).toContain("array_remove(");
    expect(CODIGO_ROLLBACK).toMatch(/drop function if exists public\.web_upsert_notification_item/);
    expect(CODIGO_ROLLBACK).toMatch(/drop function if exists public\.web_delete_notification_item/);
    expect(CODIGO_ROLLBACK).toMatch(/drop function if exists public\.web_list_notification_items/);
  });
});

describe("la lista cerrada", () => {
  it("las tres de alertas salen por POST; favoritos no cambia; empaquetar acepta notification_items", () => {
    for (const fn of WEB_RPCS_ALERTAS) {
      expect(WEB_RPCS_TODAS).toContain(fn);
      const env = makeEnv();
      expect(isAllowedEgress(env, "POST", new URL(`/rest/v1/rpc/${fn}`, env.SUPABASE_URL))).toBe(true);
      expect(isAllowedEgress(env, "GET", new URL(`/rest/v1/rpc/${fn}`, env.SUPABASE_URL))).toBe(false);
    }
    expect(ENTIDADES_CON_FAVORITOS).not.toContain("notification_items");
    expect(ENTIDADES_CON_ALERTAS).toContain("notification_items");
    const p = empaquetar("notification_items", { name: "Agua", hour: 9, weekdays_raw: ["2", "4"] });
    expect(p.ok).toBe(true);
  });
});

// ─── El correo: el cliente de la entrada del gateway ────────────────────────────────────────────────────────────

const ESTADO: ResultadoCorreo = { ok: true, direccion: "auto+k3j9x2@yalainbox.com", ultimaRecepcionMs: 1_700_000_000_000, gmailCodigo: null, gmailEnlace: null };

describe("clienteCorreo", () => {
  it("pasa el token de la sesión; un `role` renueva UNA vez y reintenta con el nuevo", async () => {
    const binding: MailSettingsBinding = {
      estado: vi.fn(async (t: string) => (t === "nuevo" ? ESTADO : { ok: false as const, error: "role" as const })),
      activar: vi.fn(async () => ESTADO),
    };
    const renovar = vi.fn(async () => "nuevo");
    const c = clienteCorreo(binding, () => "viejo", renovar);
    expect(await c.estado()).toEqual(ESTADO);
    expect(binding.estado).toHaveBeenNthCalledWith(1, "viejo");
    expect(binding.estado).toHaveBeenNthCalledWith(2, "nuevo");
    expect(renovar).toHaveBeenCalledTimes(1);
  });

  it("sin renovación posible devuelve el `role`; un throw del binding es `upstream`; otros errores no renuevan", async () => {
    const roto: MailSettingsBinding = { estado: async () => ({ ok: false, error: "role" }), activar: async () => { throw new Error("caído"); } };
    const renovar = vi.fn(async () => null);
    const c = clienteCorreo(roto, () => "t", renovar);
    expect(await c.estado()).toEqual({ ok: false, error: "role" });
    expect(await c.activar()).toEqual({ ok: false, error: "upstream" });
    const apagado = clienteCorreo({ estado: async () => ({ ok: false, error: "disabled" }), activar: async () => ESTADO }, () => "t", renovar);
    expect(await apagado.estado()).toEqual({ ok: false, error: "disabled" });
    expect(renovar).toHaveBeenCalledTimes(1);
  });
});

// ─── Las reglas de captura ──────────────────────────────────────────────────────────────────────────────────────

const R1 = "0F6B2C51-3C1A-4E0B-9A63-6B1D4C2E7A10";
const R2 = "1A2B3C4D-0000-4000-8000-00000000AA02";
const GUARDADAS = JSON.stringify([
  { createdAt: "2026-11-21T12:00:00Z", id: R1, kind: "text", mode: "together", value: "zip visa" },
  { createdAt: "2026-11-22T12:00:00Z", id: R2, kind: "merchant", mode: "allWords", value: "Tottus" },
  { createdAt: "2026-11-23T12:00:00Z", id: "2B000000-0000-4000-8000-000000000003", kind: "nfc", mode: "allWords", value: "algo del futuro", extra: { b: 1, a: 2 } },
]);

describe("reglas de captura (`AccountCaptureRule`)", () => {
  it("lee lo que guarda la app y aparta lo que no entiende; un JSON roto o vacío es «sin reglas»", () => {
    const { reglas, desconocidas } = leerReglas(GUARDADAS);
    expect(reglas.map((r) => [r.id, r.tipo, r.modo, r.valor])).toEqual([
      [R1, "text", "together", "zip visa"],
      [R2, "merchant", "allWords", "Tottus"],
    ]);
    expect(desconocidas).toHaveLength(1);
    expect(leerReglas("{roto")).toEqual({ reglas: [], desconocidas: [] });
    expect(leerReglas(null)).toEqual({ reglas: [], desconocidas: [] });
  });

  it("escribe como la app: claves ordenadas (también en lo desconocido), y `null` si no queda nada", () => {
    const { reglas, desconocidas } = leerReglas(GUARDADAS);
    const raw = escribirReglas(reglas, desconocidas)!;
    expect(raw.startsWith('[{"createdAt":"2026-11-21T12:00:00Z","id":"' + R1 + '","kind":"text","mode":"together","value":"zip visa"}')).toBe(true);
    expect(raw).toContain('"extra":{"a":2,"b":1}');
    expect(escribirReglas([], [])).toBeNull();
  });

  it("las fechas van sin milisegundos (el `.iso8601` de Swift no los lee)", () => {
    expect(isoSwift(Date.parse("2026-12-18T15:00:00.987Z"))).toBe("2026-12-18T15:00:00Z");
  });

  it("del cuerpo: las que existían guardan su fecha; las nuevas, id en mayúsculas y la de ahora; repetidas fuera; topes", () => {
    const antes = leerReglas(GUARDADAS).reglas;
    const ahora = Date.parse("2026-12-18T15:00:00.500Z");
    const r = reglasDelCuerpo(
      [
        { id: R1.toLowerCase(), tipo: "text", valor: "  zip   visa ", modo: "together" },
        { tipo: "applePay", valor: "Visa Interbank" },
        { tipo: "merchant", valor: "TOTTUS" },
      ],
      antes,
      ahora,
    );
    expect(r.ok).toBe(true);
    if (!r.ok) return;
    expect(r.reglas[0]).toEqual({ id: R1, tipo: "text", valor: "zip visa", modo: "together", creada: "2026-11-21T12:00:00Z" });
    expect(r.reglas[1]!.id).toMatch(/^[0-9A-F-]{36}$/);
    expect(r.reglas[1]!.creada).toBe("2026-12-18T15:00:00Z");
    expect(r.reglas[1]!.modo).toBe("allWords");
    expect(r.reglas).toHaveLength(3);
    // La misma condición dos veces (sin tildes ni mayúsculas) se queda una.
    const dup = reglasDelCuerpo([{ tipo: "merchant", valor: "Café" }, { tipo: "merchant", valor: "cafe" }], [], ahora);
    expect(dup.ok && dup.reglas.length).toBe(1);
    expect(reglasDelCuerpo([{ tipo: "merchant", valor: "x".repeat(61) }], [], ahora)).toEqual({ ok: false, error: "invalid", campo: "valor" });
    expect(reglasDelCuerpo([{ tipo: "nfc", valor: "x" }], [], ahora)).toEqual({ ok: false, error: "invalid", campo: "tipo" });
    expect(reglasDelCuerpo(Array.from({ length: 31 }, (_, i) => ({ tipo: "merchant", valor: `c${i}` })), [], ahora)).toEqual({ ok: false, error: "invalid", campo: "reglas" });
  });

  it("misma condición: el modo solo cuenta en las de texto", () => {
    const a: Pick<Regla, "tipo" | "valor" | "modo"> = { tipo: "text", valor: "Zip", modo: "allWords" };
    expect(mismaCondicion(a, { tipo: "text", valor: "zíp", modo: "allWords" })).toBe(true);
    expect(mismaCondicion(a, { tipo: "text", valor: "zip", modo: "together" })).toBe(false);
    expect(mismaCondicion({ tipo: "merchant", valor: "a", modo: "allWords" }, { tipo: "merchant", valor: "A", modo: "together" })).toBe(true);
  });
});

// ─── Las alertas, lógica ────────────────────────────────────────────────────────────────────────────────────────

const ALERTA = (n: number) => `77777777-0000-4000-8000-${String(n).padStart(12, "0")}`;
const FILAS_ALERTAS = [
  { sync_id: ALERTA(1), type_raw: "endOfDay", name: "", text: "¿Cómo te fue hoy?", hour: 21, minute: 0, is_active: true, icon_name: "moon.fill", color_hex: "#5E5CE6", sort_order: 0, weekdays_raw: null },
  { sync_id: ALERTA(2), type_raw: "weeklyReport", name: "", text: "", hour: 9, minute: 30, is_active: false, icon_name: "chart.bar.fill", color_hex: "#30D158", sort_order: 3, report_data_type: "income", report_day_preference: "sunday" },
  { sync_id: ALERTA(3), type_raw: "custom", name: "Agua", text: "Paga el agua", hour: 8, minute: 15, is_active: true, icon_name: "drop.fill", color_hex: "#64D2FF", sort_order: 100, weekdays_raw: ["2", "4"] },
  { sync_id: ALERTA(4), type_raw: "groups", hour: 0, minute: 0, is_active: true },
  { sync_id: "roto", type_raw: "custom" },
];

describe("alertas: lectura y validación", () => {
  it("una fila de la nube → lo que ve la página; días vacíos o los siete son «todos»", () => {
    const a = FILAS_ALERTAS.map((f, i) => alertaDeFila(f as Record<string, unknown>, i));
    expect(a[4]).toBeNull();
    expect(a[0]).toMatchObject({ tipo: "endOfDay", hora: 21, activa: true, dias: null, reporte: null });
    expect(a[1]).toMatchObject({ tipo: "weeklyReport", reporte: { dato: "income", dia: "sunday" } });
    expect(a[2]).toMatchObject({ tipo: "custom", nombre: "Agua", dias: [2, 4] });
    expect(alertaDeFila({ sync_id: ALERTA(9), type_raw: "custom", weekdays_raw: ["1", "2", "3", "4", "5", "6", "7"] }, 0)?.dias).toBeNull();
  });

  it("cada tipo deja lo suyo: el nombre solo en los propios, el texto en los recordatorios, el reporte en los reportes", () => {
    expect(columnasDeAlerta({ nombre: "X" }, "endOfDay", false)).toEqual({ ok: false, error: "not_allowed", campo: "nombre" });
    expect(columnasDeAlerta({ texto: "Hola" }, "weeklyReport", false)).toEqual({ ok: false, error: "not_allowed", campo: "texto" });
    expect(columnasDeAlerta({ hora: 9 }, "groups", false)).toEqual({ ok: false, error: "not_allowed", campo: "hora" });
    expect(columnasDeAlerta({ reporte: { dato: "expenses", dia: "lastDay" } }, "weeklyReport", false)).toEqual({ ok: false, error: "invalid", campo: "reporte" });
    expect(columnasDeAlerta({ dias: [1, 2, 3, 4, 5, 6, 7] }, "custom", false)).toEqual({ ok: true, plano: { weekdays_raw: null } });
    expect(columnasDeAlerta({ dias: [4, 2, 2] }, "dailyReport", false)).toEqual({ ok: true, plano: { weekdays_raw: ["2", "4"] } });
    expect(columnasDeAlerta({ activa: false }, "groups", false)).toEqual({ ok: true, plano: { is_active: false } });
    expect(columnasDeAlerta({ nombre: "x".repeat(31), texto: "t", hora: 1, minuto: 0 }, "custom", true)).toEqual({ ok: false, error: "invalid", campo: "nombre" });
  });

  it("la página manda solo lo que cambió, y solo lo que el tipo deja", () => {
    const antes = alertaDeFila(FILAS_ALERTAS[1] as Record<string, unknown>, 0) as Alerta;
    const igual = { nombre: "", texto: "", hora: 9, minuto: 30, activa: false, icono: antes.icono, color: antes.color, dias: null, reporte: { dato: "income" as const, dia: "sunday" as const } };
    expect(cambiosDeAlerta(antes, igual)).toEqual({ id: ALERTA(2) });
    expect(cambiosDeAlerta(antes, { ...igual, hora: 10, activa: true, nombre: "No viaja", reporte: { dato: "income", dia: "monday" } })).toEqual({
      id: ALERTA(2),
      hora: 10,
      activa: true,
      reporte: { dato: "income", dia: "monday" },
    });
  });
});

// ─── Las rutas, de punta a punta ────────────────────────────────────────────────────────────────────────────────

const AHORA_MS = Date.parse("2026-12-18T15:00:00.000Z");
// La sesión se firma con este reloj y `jose` la comprueba con el de la máquina: sin fijarlo, la prueba caducaba una hora
// después de AHORA_MS (empezó a fallar el 18-dic a las 16:00 UTC).
beforeAll(() => vi.useFakeTimers({ toFake: ["Date"], now: AHORA_MS }));
afterAll(() => vi.useRealTimers());
const CUENTA = "aaaaaaaa-0000-4000-8000-000000000001";
const OTRA = "aaaaaaaa-0000-4000-8000-000000000002";

interface Llamada {
  fn: string;
  args: Record<string, unknown>;
}

async function montar(opciones: { correo?: MailSettingsBinding | null; responder?: (l: Llamada) => Response | undefined } = {}) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  if (opciones.correo !== null) (env as unknown as Record<string, unknown>).GATEWAY_WEB_MAIL = opciones.correo ?? { estado: async () => ESTADO, activar: async () => ESTADO };
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown> };
      llamadas.push(l);
      const propia = opciones.responder?.(l);
      if (propia) return propia;
      if (fn === "web_list_notification_items") return Response.json(FILAS_ALERTAS);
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
  supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }]);
  supabase.seed("accounts", ana, [
    { sync_id: CUENTA, name: "BCP Visa", currency_code: "PEN", is_archived: false, capture_rules_raw: GUARDADAS },
    { sync_id: OTRA, name: "Ahorros", currency_code: "PEN", is_archived: true, capture_rules_raw: null },
  ]);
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

describe("POST /api/correo/estado y /api/correo/activar", () => {
  it("la dirección del gateway y las cuentas con sus reglas (vivas primero)", async () => {
    const { browser } = await montar();
    const res = await post(browser, "/api/correo/estado", {});
    expect(res.status).toBe(200);
    const body = (await res.json()) as { correo: unknown; cuentas: { id: string; nombre: string; archivada: boolean; reglas: Regla[] }[] };
    expect(body.correo).toEqual({ direccion: "auto+k3j9x2@yalainbox.com", ultimaRecepcionMs: 1_700_000_000_000, gmailCodigo: null, gmailEnlace: null });
    expect(body.cuentas.map((c) => [c.nombre, c.archivada, c.reglas.length])).toEqual([
      ["BCP Visa", false, 2],
      ["Ahorros", true, 0],
    ]);
  });

  it("con el gateway apagado o sin el binding, `correo: null` con su motivo; las reglas siguen", async () => {
    const apagado = await montar({ correo: { estado: async () => ({ ok: false, error: "disabled" }), activar: async () => ({ ok: false, error: "disabled" }) } });
    const r1 = (await (await post(apagado.browser, "/api/correo/estado", {})).json()) as { correo: unknown; motivo: string; cuentas: unknown[] };
    expect([r1.correo, r1.motivo, r1.cuentas.length]).toEqual([null, "apagado", 2]);
    const sin = await montar({ correo: null });
    const r2 = (await (await post(sin.browser, "/api/correo/estado", {})).json()) as { correo: unknown; motivo: string };
    expect([r2.correo, r2.motivo]).toEqual([null, "no_disponible"]);
    const a = await post(sin.browser, "/api/correo/activar", {});
    expect(a.status).toBeGreaterThanOrEqual(400);
  });

  it("activar crea (idempotente en el gateway) y devuelve la dirección; no llama a ninguna función de la base", async () => {
    const activar = vi.fn(async () => ESTADO);
    const { browser, llamadas } = await montar({ correo: { estado: async () => ({ ...ESTADO, direccion: null }) as ResultadoCorreo, activar } });
    const res = await post(browser, "/api/correo/activar", {});
    expect(res.status).toBe(200);
    expect(((await res.json()) as { correo: { direccion: string } }).correo.direccion).toBe("auto+k3j9x2@yalainbox.com");
    expect(activar).toHaveBeenCalledTimes(1);
    expect(llamadas).toEqual([]);
  });
});

describe("POST /api/correo/reglas", () => {
  it("reemplaza las reglas por web_upsert_account y conserva la entrada que esta versión no entiende", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/correo/reglas", { cuenta: CUENTA, reglas: [{ id: R2, tipo: "merchant", valor: "Tottus" }, { tipo: "applePay", valor: "Visa BCP" }] });
    expect(res.status).toBe(200);
    expect(llamadas).toHaveLength(1);
    expect(llamadas[0]!.fn).toBe("web_upsert_account");
    expect(llamadas[0]!.args.p_sync_id).toBe(CUENTA);
    const raw = String(plano(llamadas[0]!.args.p_fields).capture_rules_raw);
    const lista = JSON.parse(raw) as Record<string, unknown>[];
    expect(lista.map((e) => e.kind)).toEqual(["merchant", "applePay", "nfc"]);
    expect(lista[0]).toEqual({ createdAt: "2026-11-22T12:00:00Z", id: R2, kind: "merchant", mode: "allWords", value: "Tottus" });
    expect(lista[1]!.createdAt).toBe("2026-12-18T15:00:00Z");
  });

  it("sin cambios (aunque lo guardado no tenga las claves en orden) no llama a la base; una cuenta que no es suya es 404; lo que no vale, 400 con su campo", async () => {
    const { browser, llamadas } = await montar();
    const igual = leerReglas(GUARDADAS).reglas.map((r) => ({ id: r.id, tipo: r.tipo, valor: r.valor, modo: r.modo }));
    const r1 = await post(browser, "/api/correo/reglas", { cuenta: CUENTA, reglas: igual });
    expect(((await r1.json()) as { sin_cambios: boolean }).sin_cambios).toBe(true);
    expect(llamadas).toHaveLength(0);
    const r2 = await post(browser, "/api/correo/reglas", { cuenta: "aaaaaaaa-0000-4000-8000-0000000000ff", reglas: [] });
    expect(r2.status).toBe(404);
    const r3 = await post(browser, "/api/correo/reglas", { cuenta: CUENTA, reglas: [{ tipo: "merchant", valor: "" }] });
    expect([r3.status, ((await r3.json()) as { campo: string }).campo]).toEqual([400, "valor"]);
  });
});

describe("POST /api/alertas/*", () => {
  it("listar: las alertas en su orden; lo ilegible se salta", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/alertas/listar", {});
    expect(res.status).toBe(200);
    const { alertas } = (await res.json()) as { alertas: Alerta[] };
    expect(alertas.map((a) => a.tipo)).toEqual(["endOfDay", "weeklyReport", "custom", "groups"]);
    expect(llamadas).toEqual([{ fn: "web_list_notification_items", args: {} }]);
  });

  it("sin web7_04 aplicada responde escritura_apagada", async () => {
    const { browser } = await montar({ responder: () => Response.json({ code: "PGRST202", message: "not found" }, { status: 404 }) });
    const r = await post(browser, "/api/alertas/listar", {});
    expect([r.status, await r.json()]).toEqual([409, { error: "escritura_apagada" }]);
  });

  it("crear un recordatorio propio: lo que pone la app (custom, encendido, campana, color y al final) y la fecha del Worker", async () => {
    const { browser, llamadas } = await montar();
    const res = await post(browser, "/api/alertas/guardar", { nombre: " Luz ", texto: "Paga la luz", hora: 19, minuto: 5, dias: [6, 2] });
    expect(res.status).toBe(201);
    const l = llamadas[0]!;
    expect(l.fn).toBe("web_upsert_notification_item");
    expect(String(l.args.p_row_hlc)).toMatch(/^2026-12-18T15:00:00\.000Z-/);
    expect(plano(l.args.p_fields)).toEqual({
      name: "Luz",
      text: "Paga la luz",
      hour: 19,
      minute: 5,
      weekdays_raw: ["2", "6"],
      type_raw: "custom",
      created_at: "2026-12-18T15:00:00.000Z",
      is_active: true,
      icon_name: "bell.fill",
      color_hex: "#64D2FF",
      sort_order: 100,
    });
  });

  it("editar mira el tipo de la fila: en un reporte, el nombre no; la hora y el reporte sí", async () => {
    const { browser, llamadas } = await montar();
    const no = await post(browser, "/api/alertas/guardar", { id: ALERTA(2), nombre: "X" });
    expect([no.status, await no.json()]).toEqual([403, { error: "no_permitido" }]);
    const si = await post(browser, "/api/alertas/guardar", { id: ALERTA(2), hora: 7, reporte: { dato: "balance", dia: "monday" } });
    expect(si.status).toBe(200);
    const ultima = llamadas[llamadas.length - 1]!;
    expect(plano(ultima.args.p_fields)).toEqual({ hour: 7, report_data_type: "balance", report_day_preference: "monday" });
  });

  it("borrar: tombstone con su reloj; sin id válido, 400", async () => {
    const { browser, llamadas } = await montar();
    const r = await post(browser, "/api/alertas/borrar", { id: ALERTA(3).toUpperCase() });
    expect(r.status).toBe(200);
    expect(llamadas[0]!.fn).toBe("web_delete_notification_item");
    expect(llamadas[0]!.args.p_sync_id).toBe(ALERTA(3));
    const mal = await post(browser, "/api/alertas/borrar", { id: "x" });
    expect(mal.status).toBe(400);
  });
});

describe("textos del correo y las alertas", () => {
  it("los 16 idiomas; los ejemplos de las reglas llevan valor y cuenta", () => {
    expect(Object.keys(TEXTOS)).toHaveLength(16);
    expect(TEXTOS.es.reglas.ej.merchant("Tottus", "BCP")).toBe("Un pago en «Tottus» irá a BCP.");
    expect(TEXTOS.en.correo.ultimo("ayer")).toContain("ayer");
    expect(TEXTOS.es.reglas.cuantas(3)).toBe("Reglas: 3");
  });
});
