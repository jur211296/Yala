/**
 * Paridad de Yala web con iOS, parte 7 de 9: personalizar el Panel, las preferencias y la tarjeta de perfil, guardado
 * directo en la nube y bajado por el iPhone como si viniera de otro teléfono.
 *
 * - El SQL de web7_03 y su marcha atrás, en lectura estática (aquí no hay Postgres): la función cerrada, su lista blanca
 *   (la misma que la del Worker), el guard de web6_01, los permisos y la verificación.
 * - La lista cerrada de funciones y de salida.
 * - `POST /api/preferencias/guardar` de punta a punta con la nube de imitación: una llamada por clave, en orden, con su
 *   HLC c1; lo que no es de la lista blanca o no tiene la forma de la app es 400 sin llamar a la base.
 * - La lógica de la página: el orden y lo oculto del Panel (respetando lo que la web no pinta), el texto de cada
 *   preferencia y el del perfil como lo escribe la app, y la ida y vuelta: lo que la web guarda, la web lo lee igual.
 * - Los textos nuevos en los 16 idiomas.
 */
import { readFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import {
  edicionDelPanel,
  estiloDeLaApp,
  mover,
  PERFIL_SIMBOLOS,
  textoDePreferencia,
  textosDelPanel,
  textosDelPerfil,
  type EdicionPerfil,
} from "../../src/client/app/preferencias";
import { iconoLucide } from "../../src/client/app/simbolos";
import { TEXTOS as TEXTOS_PANEL } from "../../src/client/i18n/areas/panel";
import { TEXTOS as TEXTOS_PREFERENCIAS } from "../../src/client/i18n/areas/preferencias";
import { LANGS } from "../../src/client/i18n";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { isAllowedEgress } from "../../src/worker/egress";
import { WEB_RPCS, WEB_RPCS_FAVORITOS, WEB_RPCS_PREFERENCIAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import { CLAVES_ESCRIBIBLES, leerPreferencias, preferenciaValida, PREFERENCIAS_DE_FABRICA, type Preferencias } from "../../src/worker/lecturas/preferencias";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, SB_URL, TURNSTILE_OK } from "../fakes";

const SQL = readFileSync(new URL("../../supabase/web7_03_preferencias_escritura.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web7_03_rollback.sql", import.meta.url), "utf8");
const sinComentarios = (s: string) => s.replace(/--[^\n]*/g, "");
const CODIGO = sinComentarios(SQL);
const CODIGO_ROLLBACK = sinComentarios(ROLLBACK);

function cuerpo(fn: string): string {
  const ini = CODIGO.indexOf(`create or replace function public.${fn}(`);
  expect(ini, `falta ${fn}`).toBeGreaterThanOrEqual(0);
  return CODIGO.slice(ini, CODIGO.indexOf("$$;", ini));
}

// ─── El SQL ────────────────────────────────────────────────────────────────────────────────────────────────────

describe("web7_03 · el SQL (lectura estática)", () => {
  it("web_apply_pref es SECURITY DEFINER con search_path fijo; lo primero es el guard de web6_01 y escribe por apply_pref", () => {
    const c = cuerpo("web_apply_pref");
    expect(c).toMatch(/\n\s*security definer\s*\n/);
    expect(c).toMatch(/\n\s*set search_path = public\s*\n/);
    const dentro = c.slice(c.indexOf("as $$"));
    expect([...dentro.matchAll(/public\.(\w+)\(/g)].map((m) => m[1])[0]).toBe("web_personal_write_guard");
    // El valor viaja como TEXTO (`PrefValueCodec`): solo un jsonb de tipo string, desenvuelto.
    expect(dentro).toContain("jsonb_typeof(p_value) <> 'string'");
    expect(dentro).toContain("v_text := p_value #>> '{}'");
    expect(dentro).toContain("return public.apply_pref(p_key, v_text, p_hlc)");
    // La clave, de la lista blanca; el valor, de su forma; el HLC, c1.
    expect(dentro).toContain("not (p_key = any (public.web_pref_keys()))");
    expect(dentro).toContain("not public.web_pref_value_ok(p_key, v_text)");
    expect(dentro).toContain(String.raw`'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$'`);
    expect(dentro).toContain("raise exception 'yala_bad_request' using errcode = 'P0001'");
    // Nunca escribe la tabla a pelo.
    expect(CODIGO).not.toMatch(/(insert into|update|delete from)\s+public\.user_preferences/i);
  });

  it("la lista blanca de la base es la del Worker sin las dos de Tendencias (las añade web9_02) ni las tres de Compartido (web9_06) ni las de «Mi mes» (web9_15), y deja fuera el idioma, la zona y los consentimientos", () => {
    const lista = /select array\[([\s\S]*?)\]::text\[\]/.exec(cuerpo("web_pref_keys"))?.[1] ?? "";
    const claves = [...lista.matchAll(/'(\w+)'/g)].map((m) => m[1]);
    expect(claves).toEqual(CLAVES_ESCRIBIBLES.filter((k) => !k.startsWith("panelTendencias") && !k.startsWith("includeGroup") && !k.startsWith("cicloDeCobro")));
    expect(claves).toHaveLength(15);
    for (const fuera of ["appLanguageOverride", "timeZoneIdentifier", "cloudConsentAcceptedAt", "cloudConsentTextVersion", "voiceLanguage", "accountCardDesigns"]) {
      expect(claves, fuera).not.toContain(fuera);
      expect(preferenciaValida(fuera, "x"), fuera).toBe(false);
    }
    // Cada clave de la lista tiene su rama de valor en la base.
    const valor = cuerpo("web_pref_value_ok");
    for (const k of claves) expect(valor, k).toContain(`'${k}'`);
    expect(valor).toMatch(/else\s+return false;/);
  });

  it("EXECUTE solo para yala_web en web_apply_pref; las dos internas, para nadie; ningún permiso de tabla", () => {
    const concedidas = [...CODIGO.matchAll(/grant execute on function public\.(\w+)\(([^)]*)\) to ([\w, ]+);/g)].map((m) => [m[1], m[2]!.replace(/\s+/g, ""), m[3]!.trim()]);
    expect(concedidas).toEqual([["web_apply_pref", "text,jsonb,text", "yala_web"]]);
    expect(CODIGO).toContain("revoke execute on function public.web_apply_pref(text, jsonb, text) from public, anon, authenticated, yala_mcp_reader;");
    expect(CODIGO).toContain("revoke execute on function public.web_pref_keys() from public, anon, authenticated, yala_mcp_reader, yala_web;");
    expect(CODIGO).toContain("revoke execute on function public.web_pref_value_ok(text, text) from public, anon, authenticated, yala_mcp_reader, yala_web;");
    expect(CODIGO).not.toMatch(/grant (select|insert|update|delete|all)/i);
    expect(CODIGO).not.toMatch(/yala_mcp_reader[^;]*grant|grant[^;]*yala_mcp_reader/i);
    for (const fn of ["web_pref_keys", "web_pref_value_ok"]) expect(cuerpo(fn), fn).not.toContain("security definer");
  });

  it("la guarda de arriba exige web6_01, apply_pref, la tabla y el rol; la verificación de abajo revisa firma, permisos y lista", () => {
    const guarda = CODIGO.slice(0, CODIGO.indexOf("create or replace function"));
    expect(guarda).toContain("to_regprocedure('public.web_personal_write_guard()') is null");
    expect(guarda).toContain("to_regprocedure('public.apply_pref(text,text,text)') is null");
    expect(guarda).toContain("to_regclass('public.user_preferences') is null");
    expect(guarda).toContain("rolname = 'yala_web'");
    const verify = CODIGO.slice(CODIGO.indexOf("do $verify$"));
    expect(verify).toContain("prosecdef");
    expect(verify).toContain("'search_path=public' = any (v_config)");
    expect(verify).toContain("has_function_privilege('yala_web', c_sig, 'EXECUTE')");
    expect(verify).toContain("array['anon', 'authenticated', 'yala_mcp_reader']");
    expect(verify).toContain("public.web_pref_value_ok('timeZoneIdentifier', 'America/Lima')");
    expect(verify).toContain("array_length(public.web_pref_keys(), 1) <> 15");
    expect(verify).toMatch(/has_table_privilege\('yala_web', 'public\.user_preferences', v_priv\)/);
  });

  it("la marcha atrás quita el EXECUTE y borra las tres, sin tocar apply_pref, web6_01 ni las filas guardadas; es idempotente", () => {
    for (const firma of ["web_apply_pref(text, jsonb, text)", "web_pref_value_ok(text, text)", "web_pref_keys()"]) {
      expect(CODIGO_ROLLBACK, firma).toContain(`drop function if exists public.${firma};`);
    }
    expect(CODIGO_ROLLBACK).toContain("revoke execute on function public.web_apply_pref(text, jsonb, text) from yala_web;");
    expect(CODIGO_ROLLBACK).toContain("to_regprocedure('public.web_apply_pref(text,jsonb,text)') is not null");
    expect(CODIGO_ROLLBACK).not.toMatch(/apply_pref\(text, text, text\)|web_personal_|delete from|truncate/i);
    expect(CODIGO_ROLLBACK).toContain("do $verify$");
  });
});

// ─── La lista cerrada ──────────────────────────────────────────────────────────────────────────────────────────

describe("la lista cerrada", () => {
  const env = makeEnv();
  const ok = (method: string, url: string) => isAllowedEgress(env, method, new URL(url));

  it("web_apply_pref va aparte de las de web6_01 y web7_01, sale solo por POST y por su nombre exacto; apply_pref a pelo, no", () => {
    expect([...WEB_RPCS_PREFERENCIAS]).toEqual(["web_apply_pref"]);
    expect(WEB_RPCS).toHaveLength(17);
    expect(WEB_RPCS_FAVORITOS).toHaveLength(3);
    expect(WEB_RPCS_TODAS).toContain("web_apply_pref");
    expect(ok("POST", `${SB_URL}/rest/v1/rpc/web_apply_pref`)).toBe(true);
    expect(ok("GET", `${SB_URL}/rest/v1/rpc/web_apply_pref`)).toBe(false);
    expect(ok("POST", `${SB_URL}/rest/v1/rpc/web_apply_pref?select=*`)).toBe(false);
    expect(ok("POST", `${SB_URL}/rest/v1/rpc/apply_pref`)).toBe(false);
    expect(ok("POST", `${SB_URL}/rest/v1/user_preferences`)).toBe(false);
  });
});

// ─── La ruta ───────────────────────────────────────────────────────────────────────────────────────────────────

const AHORA_MS = Date.parse("2026-12-18T15:00:00.000Z");
// La sesión se firma con este reloj y `jose` la comprueba con el de la máquina: sin fijarlo, la prueba caducaba una hora
// después de AHORA_MS (empezó a fallar el 18-dic a las 16:00 UTC).
beforeAll(() => vi.useFakeTimers({ toFake: ["Date"], now: AHORA_MS }));
afterAll(() => vi.useRealTimers());

interface Llamada {
  fn: string;
  args: Record<string, unknown>;
}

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
      return Response.json({ applied: true });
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
  const ana = supabase.addUser({ email: "ana@yala.test", kind: "complete" });
  supabase.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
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

const C1 = /^2026-12-18T15:00:00\.000Z-[0-9a-f]{4}-[0-9a-f]{16}$/;

describe("POST /api/preferencias/guardar", () => {
  it("una llamada a web_apply_pref por clave, en el orden en que llegan, con el texto de la app y un HLC c1 creciente", async () => {
    const { browser, llamadas } = await montar((l) => (l.args.p_key === "showVariations" ? Response.json({ applied: false }) : undefined));
    const prefs = {
      panelSectionsOrder: "latestRecords,tendencias,distribucion,planificacion,tools",
      panelSectionsHidden: "health",
      showVariations: "false",
      userProfileStyle: '{"a":"#6366F1","k":"initials"}',
    };
    const res = await post(browser, "/api/preferencias/guardar", { prefs });
    expect(res.status).toBe(200);
    // `aplicadas`: las que ganaron el LWW; una que pierde ante un cambio más nuevo del iPhone se queda fuera.
    expect(await res.json()).toEqual({ guardadas: Object.keys(prefs), aplicadas: ["panelSectionsOrder", "panelSectionsHidden", "userProfileStyle"] });
    expect(llamadas.map((l) => [l.fn, l.args.p_key, l.args.p_value])).toEqual(Object.entries(prefs).map(([k, v]) => ["web_apply_pref", k, v]));
    const hlcs = llamadas.map((l) => String(l.args.p_hlc));
    for (const h of hlcs) expect(h).toMatch(C1);
    expect([...hlcs].sort()).toEqual(hlcs);
    expect(new Set(hlcs).size).toBe(hlcs.length);
  });

  it("lo que no es de la lista blanca o no tiene la forma de la app es 400 con su campo, sin llamar a la base", async () => {
    const { browser, llamadas } = await montar();
    const casos: [unknown, string][] = [
      [{}, "prefs"],
      [{ prefs: {} }, "prefs"],
      [{ prefs: [] }, "prefs"],
      [{ prefs: { appLanguageOverride: "es" } }, "appLanguageOverride"],
      [{ prefs: { timeZoneIdentifier: "Europe/Madrid" } }, "timeZoneIdentifier"],
      [{ prefs: { cloudConsentAcceptedAt: "1" } }, "cloudConsentAcceptedAt"],
      [{ prefs: { decimalPlaces: "3" } }, "decimalPlaces"],
      [{ prefs: { decimalPlaces: 2 } }, "decimalPlaces"],
      [{ prefs: { panelSectionsOrder: "accounts,tendencias" } }, "panelSectionsOrder"],
      [{ prefs: { userName: "" } }, "userName"],
      [{ prefs: { userName: " Ana" } }, "userName"],
      [{ prefs: { defaultCurrencyCode: "XYZ" } }, "defaultCurrencyCode"],
      [{ prefs: { defaultPeriod: "custom" } }, "defaultPeriod"],
      [{ prefs: { userProfileStyle: '{"k":"symbol","x":1}' } }, "userProfileStyle"],
      // Una mala entre buenas: no se guarda ninguna.
      [{ prefs: { showVariations: "true", firstWeekday: "7" } }, "firstWeekday"],
    ];
    for (const [cuerpo, campo] of casos) {
      const res = await post(browser, "/api/preferencias/guardar", cuerpo);
      expect([res.status, await res.json()], JSON.stringify(cuerpo)).toEqual([400, { error: "entrada", campo }]);
    }
    expect(llamadas).toEqual([]);
  });

  it("sin web7_03 aplicada responde escritura_apagada; con la cuenta volviendo a iCloud, cuenta_en_reversa; un valor que la base rechaza, 400", async () => {
    const apagada = await montar(() => Response.json({ code: "PGRST202", message: "not found" }, { status: 404 }));
    const r1 = await post(apagada.browser, "/api/preferencias/guardar", { prefs: { colorfulIcons: "false" } });
    expect([r1.status, await r1.json()]).toEqual([409, { error: "escritura_apagada" }]);
    const reversa = await montar(() => Response.json({ code: "P0001", message: "yala_account_reverting" }, { status: 400 }));
    const r2 = await post(reversa.browser, "/api/preferencias/guardar", { prefs: { colorfulIcons: "false" } });
    expect([r2.status, await r2.json()]).toEqual([409, { error: "cuenta_en_reversa" }]);
    const mala = await montar(() => Response.json({ code: "P0001", message: "yala_bad_request" }, { status: 400 }));
    const r3 = await post(mala.browser, "/api/preferencias/guardar", { prefs: { colorfulIcons: "false" } });
    expect([r3.status, await r3.json()]).toEqual([400, { error: "entrada" }]);
  });
});

// ─── La lógica de la página ───────────────────────────────────────────────────────────────────────────────────

const conPanel = (filas: Record<string, string>): Preferencias => leerPreferencias(Object.entries({ defaultCurrencyCode: "PEN", ...filas }).map(([key, value]) => ({ key, value })) as never);

describe("Configurar Panel: orden y visibilidad", () => {
  it("sin preferencias del Panel parte del orden de fábrica de la app (el que ve el iPhone), con «Herramientas» apagada", () => {
    const e = edicionDelPanel(PREFERENCIAS_DE_FABRICA);
    expect(e.cuentas && e.salud).toBe(true);
    expect(e.secciones).toEqual(["tendencias", "distribucion", "planificacion", "latestRecords", "tools"].map((id) => ({ id, visible: id !== "tools" })));
    expect(e.planificacion).toEqual([
      { id: "pagos_planificados", visible: true },
      { id: "presupuestos", visible: true },
    ]);
  });

  it("mover sube y baja de a uno; fuera de la lista no cambia nada", () => {
    expect(mover(["a", "b", "c"], 2, -1)).toEqual(["a", "c", "b"]);
    expect(mover(["a", "b", "c"], 0, 1)).toEqual(["b", "a", "c"]);
    expect(mover(["a", "b", "c"], 0, -1)).toEqual(["a", "b", "c"]);
    expect(mover(["a", "b", "c"], 2, 1)).toEqual(["a", "b", "c"]);
  });

  it("guarda el orden completo de la app, con «Herramientas» en su puesto y con lo oculto que tenía", () => {
    const p = conPanel({ panelSectionsOrder: "tendencias,tools,latestRecords,distribucion,planificacion", panelSectionsHidden: "tools,distribucion" });
    const e = edicionDelPanel(p);
    expect(e.secciones.map((s) => s.id)).toEqual(["tendencias", "tools", "latestRecords", "distribucion", "planificacion"]);
    expect(e.secciones.find((s) => s.id === "distribucion")?.visible).toBe(false);
    // Sube «Planificación» al primer puesto, enciende «Distribución» y apaga la salud y «Pagos planificados».
    const editada = {
      ...e,
      salud: false,
      secciones: mover(mover(mover(mover(e.secciones, 4, -1), 3, -1), 2, -1), 1, -1).map((s) => (s.id === "distribucion" ? { ...s, visible: true } : s)),
      planificacion: e.planificacion.map((w) => (w.id === "pagos_planificados" ? { ...w, visible: false } : w)),
    };
    expect(editada.secciones.map((s) => s.id)).toEqual(["planificacion", "tendencias", "tools", "latestRecords", "distribucion"]);
    const textos = textosDelPanel(editada);
    expect(textos).toEqual({
      panelSectionsOrder: "planificacion,tendencias,tools,latestRecords,distribucion",
      panelSectionsHidden: "health,tools",
      panelTendenciasOrder: "tendencia_saldo,flujo_efectivo,gasto_por_dia",
      panelTendenciasHidden: "",
      panelPlanificacionOrder: "presupuestos,pagos_planificados",
      panelPlanificacionHidden: "pagos_planificados",
    });
    for (const [k, v] of Object.entries(textos)) expect(preferenciaValida(k, v), k).toBe(true);
  });

  it("ida y vuelta: lo que la web guarda, la web lo lee igual (y el iPhone, que lee las mismas filas)", () => {
    const p = conPanel({});
    const e = edicionDelPanel(p);
    const editada = { ...e, cuentas: false, secciones: mover(e.secciones, 3, -1), planificacion: mover(e.planificacion, 1, -1) };
    const leida = conPanel(textosDelPanel(editada));
    expect(edicionDelPanel(leida)).toEqual(editada);
    expect(leida.panel?.ocultas).toEqual(["accounts", "tools"]);
  });
});

describe("Personalización: el texto de cada preferencia", () => {
  it("cada ajuste va con la clave y el texto de la app (`PrefValueCodec`), y la web lo vuelve a leer igual", () => {
    const casos: [Parameters<typeof textoDePreferencia>[0], unknown, Record<string, string>][] = [
      ["decimales", 0, { decimalPlaces: "0" }],
      ["formato", "codigo", { currencyDisplayFormat: "code" }],
      ["formato", "simbolo", { currencyDisplayFormat: "symbol" }],
      ["variaciones", false, { showVariations: "false" }],
      ["soloGastos", true, { expensesOnlyMode: "true" }],
      ["iconosDeColor", false, { colorfulIcons: "false" }],
      ["primerDia", 1, { firstWeekday: "1" }],
      ["periodo", "30dias", { defaultPeriod: "last30Days" }],
      ["periodo", "anio_pasado", { defaultPeriod: "lastYear" }],
      ["divisa", "USD", { defaultCurrencyCode: "USD" }],
    ];
    for (const [campo, valor, esperado] of casos) {
      const t = textoDePreferencia(campo, valor);
      expect(t, `${campo}=${String(valor)}`).toEqual(esperado);
      const [[k, v]] = Object.entries(t!) as [[string, string]];
      expect(preferenciaValida(k, v), k).toBe(true);
    }
    const leida = conPanel({ decimalPlaces: "0", currencyDisplayFormat: "code", showVariations: "false", defaultPeriod: "last30Days", firstWeekday: "1", expensesOnlyMode: "true", colorfulIcons: "false", defaultCurrencyCode: "USD" });
    expect(leida).toMatchObject({ decimales: 0, formato: "codigo", variaciones: false, periodo: "30dias", primerDia: 1, soloGastos: true, iconosDeColor: false, divisa: "USD" });
  });

  it("lo que la app no sabe leer no produce nada", () => {
    expect(textoDePreferencia("decimales", 3)).toBeNull();
    expect(textoDePreferencia("periodo", "personalizado")).toBeNull();
    expect(textoDePreferencia("primerDia", 7)).toBeNull();
    expect(textoDePreferencia("divisa", "usd")).toBeNull();
  });
});

describe("Editar perfil: lo que se guarda", () => {
  const base: EdicionPerfil = { nombre: "Ana Torres", tipo: "simbolo", simbolo: "person.fill", emoji: null, color: null, tarjeta: null };

  it("el estilo como lo escribe la app: el de siempre es \"\", y si no, JSON con las claves en orden (a, e, k, t)", () => {
    expect(estiloDeLaApp(base)).toBe("");
    expect(estiloDeLaApp({ ...base, tipo: "iniciales", color: "#6366f1" })).toBe('{"a":"#6366F1","k":"initials"}');
    expect(estiloDeLaApp({ ...base, tipo: "emoji", emoji: "🦊", color: "#FF0080", tarjeta: "aurora" })).toBe('{"a":"#FF0080","e":"🦊","k":"emoji","t":"aurora"}');
    // El emoji se guarda aunque el avatar vuelva al símbolo, como en la app.
    expect(estiloDeLaApp({ ...base, emoji: "🦊" })).toBe('{"e":"🦊","k":"symbol"}');
  });

  it("el nombre viaja limpio y, vacío, queda el de serie, como en la app; todo pasa la lista blanca", () => {
    const t = textosDelPerfil({ ...base, nombre: "  Ana \u0007  Torres ", tipo: "emoji", emoji: "🐼", tarjeta: "forest" }, "Usuario");
    expect(t).toEqual({ userName: "Ana Torres", userProfileIcon: "person.fill", userProfileStyle: '{"e":"🐼","k":"emoji","t":"forest"}' });
    for (const [k, v] of Object.entries(t)) expect(preferenciaValida(k, v), k).toBe(true);
    expect(textosDelPerfil({ ...base, nombre: "   " }, "Usuario")).toEqual({ userName: "Usuario", userProfileIcon: "person.fill", userProfileStyle: "" });
  });

  it("ida y vuelta: la tarjeta de perfil que la web guarda es la que la web lee", () => {
    const t = textosDelPerfil({ ...base, tipo: "emoji", emoji: "🦊", color: "#10B981", tarjeta: "midnight", simbolo: "star.fill" }, "Usuario");
    expect(conPanel(t).perfil).toEqual({ simbolo: "star.fill", tipo: "emoji", emoji: "🦊", color: "#10B981", tarjeta: "midnight", nombre: "Ana Torres" });
  });

  it("los símbolos que ofrece la web son de la app y la web los sabe dibujar", () => {
    const respaldo = iconoLucide("__ninguno__");
    for (const s of PERFIL_SIMBOLOS) expect(iconoLucide(s, "__ninguno__"), s).not.toBe(respaldo);
    expect(PERFIL_SIMBOLOS).toHaveLength(36);
  });
});

// ─── Los textos ────────────────────────────────────────────────────────────────────────────────────────────────

describe("textos de la paridad 7", () => {
  it("los 16 idiomas traen los textos de «Configurar Panel» y de «Editar perfil», sin vacíos", () => {
    const panel = ["configurar", "configurarPie", "restablecerOrden", "salud", "herramientas"] as const;
    const perfil = ["notaSincronizada", "editarPerfil", "nombre", "tarjetaPerfil", "tuAvatar", "queLleva", "tipoSimbolo", "tipoEmoji", "tipoIniciales", "necesitaNombre", "colorAvatar", "delTema", "fondoTarjeta", "tuColor", "perfilDeSiempre"] as const;
    for (const { code } of LANGS) {
      const tp = TEXTOS_PANEL[code];
      for (const k of panel) expect(tp[k], `${code} ${k}`).toMatch(/\S/);
      for (const k of ["accounts", "health", "tendencias", "distribucion", "planificacion", "latestRecords", "tools"] as const) expect(tp.desc[k], `${code} desc.${k}`).toMatch(/\S/);
      const tpr = TEXTOS_PREFERENCIAS[code];
      for (const k of perfil) expect(tpr[k], `${code} ${k}`).toMatch(/\S/);
    }
    expect(TEXTOS_PANEL.en.configurar).toBe("Configure Panel");
    expect(TEXTOS_PREFERENCIAS.es.editarPerfil).toBe("Editar perfil");
  });
});
