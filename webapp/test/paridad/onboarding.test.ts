/**
 * Paridad de Yala web con iOS, parte 9 de 9: el alta desde la web. Quien nunca activó la nube en el iPhone crea su cuenta
 * en la web (activar → divisa → cuentas con saldo inicial → categorías → Panel), y quien ya la tenía entra directo.
 *
 * - El SQL de web7_05 y su marcha atrás, en lectura estática (el comportamiento, contra Postgres local, lo prueba
 *   `test/paridad/sql/onboarding.sh`): las tres funciones cerradas, su guardia, los permisos y la verificación.
 * - La semilla de categorías es la de iOS, al día con su generador, en los 16 idiomas.
 * - Lo que arma el Worker: validar el alta, las filas (semilla, cuentas y saldo inicial) y la fecha del saldo.
 * - De punta a punta con la nube de imitación: una cuenta sin nube entra al alta, la activa, la termina y queda dentro;
 *   sin web7_05 sigue el «activa la nube en el iPhone» de siempre; una cuenta completa salta al Panel; y lo personal está
 *   cerrado mientras el alta no termina.
 * - Los textos nuevos en los 16 idiomas.
 */
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";
import { divisaSugerida, leerSaldo, TIPOS_DEL_ALTA as TIPOS_DE_LA_PAGINA } from "../../src/client/app/alta";
import { LANGS } from "../../src/client/i18n";
import { TEXTOS as TEXTOS_ALTA } from "../../src/client/i18n/areas/onboarding";
import { createApp } from "../../src/worker/app";
import { makeAppVerifier } from "../../src/worker/device";
import { isAllowedEgress } from "../../src/worker/egress";
import { empaquetar, WEB_RPCS_ALTA, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import { fechaDelSaldo, leerAlta, paqueteDelAlta, TIPOS_DEL_ALTA, type DatosDelAlta } from "../../src/worker/onboarding";
import { NOMBRES_SEMILLA, SEMILLA } from "../../src/worker/semillaCategorias";
import { makeReaderVerifier } from "../../src/worker/verify";
import { BASE, Browser, FakeSupabase, makeEnv, SB_URL, TURNSTILE_OK } from "../fakes";

const SQL = readFileSync(new URL("../../supabase/web7_05_onboarding_web.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web7_05_rollback.sql", import.meta.url), "utf8");
const sinComentarios = (s: string) => s.replace(/--[^\n]*/g, "");
const CODIGO = sinComentarios(SQL);
const CODIGO_ROLLBACK = sinComentarios(ROLLBACK);

function cuerpo(fn: string): string {
  const ini = CODIGO.indexOf(`create or replace function public.${fn}(`);
  expect(ini, `falta ${fn}`).toBeGreaterThanOrEqual(0);
  return CODIGO.slice(ini, CODIGO.indexOf("$$;", ini));
}

// ─── El SQL ────────────────────────────────────────────────────────────────────────────────────────────────────

describe("web7_05 · el SQL (lectura estática)", () => {
  it("las tres de la web son SECURITY DEFINER con search_path fijo y exigen el token de la web", () => {
    for (const fn of ["web_activate_cloud_account", "web_onboarding_state", "web_onboarding_seed"]) {
      const c = cuerpo(fn);
      expect(c, fn).toMatch(/\n\s*security definer\s*\n/);
      expect(c, fn).toMatch(/\n\s*set search_path = public\s*\n/);
    }
    for (const fn of ["web_activate_cloud_account", "web_onboarding_state"]) {
      const c = cuerpo(fn);
      expect(c, fn).toContain("not public.yala_is_web_reader()");
      expect(c, fn).toContain("coalesce((select auth.jwt()) ->> 'role', '') <> 'yala_web'");
      expect(c, fn).toContain("raise exception 'yala_not_authorized'");
    }
    // La semilla: lo primero, el guard de web6_01 (cuenta completa, sin congelar); después, solo si está pendiente.
    const seed = cuerpo("web_onboarding_seed");
    expect(seed).toContain("v_uid uuid := public.web_personal_write_guard();");
    expect(seed.indexOf("pg_advisory_xact_lock")).toBeLessThan(seed.indexOf("public.web_onboarding_state()"));
    expect(seed).toContain("return jsonb_build_object('state', 'ya_hecho')");
  });

  it("activar delega en claim_account como un alta nacida en la nube y rechaza antes la cuenta que volvió a iCloud", () => {
    const c = cuerpo("web_activate_cloud_account");
    expect(c).toContain("public.claim_account(p_device_id => p_device_id, p_provider => p_provider, p_migration => false,");
    expect(c).toContain("p_kind => 'complete', p_recutover => false)");
    expect(c.indexOf("yala_account_reverting")).toBeLessThan(c.indexOf("public.claim_account("));
    expect(c).toContain("v_frozen is not null or v_reverted is not null");
    expect(c).toContain("p_device_id !~ '^web:[A-Za-z0-9_-]{6,64}$'");
    expect(c).toContain("p_provider not in ('apple', 'google', 'email')");
    expect(c).toContain("'claiming_in_progress'");
    // No escribe profiles a pelo: todo lo hace claim_account.
    expect(CODIGO).not.toMatch(/(insert into|update|delete from)\s+public\.profiles/i);
  });

  it("pendiente = completa, nacida en la web, sin teléfono que entrara, sin ida ni vuelta, y vacía", () => {
    const c = cuerpo("web_onboarding_state");
    for (const cond of [
      "v_p.kind = 'complete'",
      "coalesce(v_p.leader_device_id, '') like 'web:%'",
      "v_p.personal_adopted_at is null",
      "v_p.migrated_at is null",
      "not coalesce(v_p.migration_in_progress, false)",
      "not coalesce(v_p.reverse_in_progress, false)",
      "v_p.reverse_frozen_at is null",
      "public.web_onboarding_virgin(v_uid)",
    ])
      expect(c, cond).toContain(cond);
    const virgen = cuerpo("web_onboarding_virgin");
    for (const t of ["public.categories", "public.accounts", "public.tx_items"]) expect(virgen, t).toContain(t);
    expect(virgen).toContain("not coalesce(c.is_system, false)");
  });

  it("la semilla: columnas en lista blanca, sin is_system; cuentas por web_upsert_account; el saldo inicial, siempre initial_balance", () => {
    const c = cuerpo("web_onboarding_seed");
    expect(c).not.toMatch(/'is_system'/);
    expect(c).toContain("perform public.web_upsert_account(v_id, v_item -> 'fields', p_row_hlc);");
    expect(c).toContain("jsonb_array_length(p_rows -> 'accounts') not between 1 and 5");
    expect(c).toMatch(/'balance_adjustment_type',\s*jsonb_build_object\('balance_adjustment_type', 'initial_balance'\)/);
    // `balance_adjustment_type` no viene del paquete: lo pone la base, y solo ese valor.
    expect(/c_tx_cols constant text\[\] := array\[([^\]]*)\]/.exec(c)?.[1]).not.toContain("balance_adjustment_type");
    expect(c).toContain("perform public.web_personal_check_tx(v_fields, null);");
    // Un saldo por cuenta, de una cuenta del paquete, en su divisa y distinto de cero.
    expect(c).toContain("not (v_acc = any (v_accounts)) or v_acc = any (v_opened)");
    expect(c).toContain("upper(v_cur) is distinct from upper(public.web_personal_field(v_fields, 'currency_code') #>> '{}')");
    expect(c).toContain("coalesce((public.web_personal_field(v_fields, 'amount') #>> '{}')::numeric, 0) = 0");
    // Cada subcategoría cuelga de una categoría de este mismo paquete.
    expect(c).toContain("::uuid = any (v_cats))");
  });

  it("EXECUTE solo para yala_web en las tres; las internas, para nadie; ningún permiso de tabla", () => {
    const concedidas = [...CODIGO.matchAll(/grant execute on function public\.(\w+)\(([^)]*)\) to ([\w, ]+);/g)].map((m) => [m[1], m[3]!.trim()]);
    expect(concedidas).toEqual([
      ["web_activate_cloud_account", "yala_web"],
      ["web_onboarding_state", "yala_web"],
      ["web_onboarding_seed", "yala_web"],
    ]);
    for (const firma of ["web_activate_cloud_account(text, text)", "web_onboarding_state()", "web_onboarding_seed(jsonb, text)"]) {
      expect(CODIGO, firma).toContain(`revoke execute on function public.${firma} from public, anon, authenticated, yala_mcp_reader;`);
    }
    for (const firma of ["web_onboarding_virgin(uuid)", "web_onboarding_row_id(jsonb)", "web_onboarding_cols_ok(jsonb, text[])"]) {
      expect(CODIGO, firma).toContain(`revoke execute on function public.${firma} from public, anon, authenticated, yala_mcp_reader, yala_web;`);
    }
    expect(CODIGO).not.toMatch(/grant (select|insert|update|delete|all)/i);
  });

  it("la guarda de arriba exige claim_account de cinco argumentos, web6_01, web3_01 y el rol; la verificación revisa permisos", () => {
    const guarda = CODIGO.slice(0, CODIGO.indexOf("create or replace function"));
    expect(guarda).toContain("to_regprocedure('public.claim_account(text,text,boolean,text,boolean)') is null");
    expect(guarda).toContain("to_regprocedure('public.web_personal_write_guard()') is null");
    expect(guarda).toContain("to_regprocedure('public.yala_is_web_reader()') is null");
    expect(guarda).toContain("rolname = 'yala_web'");
    const verify = CODIGO.slice(CODIGO.indexOf("do $verify$"));
    expect(verify).toContain("prosecdef");
    expect(verify).toContain("has_function_privilege('yala_web', v_sig, 'EXECUTE')");
    expect(verify).toContain("array['anon', 'authenticated', 'yala_mcp_reader', 'yala_web']");
    expect(verify).toContain("has_table_privilege('yala_web', 'public.profiles', 'INSERT')");
  });

  it("la marcha atrás borra las seis, sin tocar claim_account ni las filas; es idempotente", () => {
    for (const firma of [
      "web_onboarding_seed(jsonb, text)",
      "web_onboarding_state()",
      "web_activate_cloud_account(text, text)",
      "web_onboarding_cols_ok(jsonb, text[])",
      "web_onboarding_row_id(jsonb)",
      "web_onboarding_virgin(uuid)",
    ]) {
      expect(CODIGO_ROLLBACK, firma).toContain(`drop function if exists public.${firma};`);
    }
    expect(CODIGO_ROLLBACK).not.toMatch(/drop function[^;]*claim_account/);
    expect(CODIGO_ROLLBACK).not.toMatch(/(delete from|truncate|update)\s/i);
    expect(CODIGO_ROLLBACK).toContain("to_regprocedure('public.claim_account(text,text,boolean,text,boolean)') is null");
  });

  it("la prueba de comportamiento contra Postgres local existe y cubre los casos de la cuenta", () => {
    const casos = readFileSync(new URL("./sql/onboarding_casos.sql", import.meta.url), "utf8");
    expect(existsSync(new URL("./sql/onboarding.sh", import.meta.url))).toBe(true);
    for (const caso of ["A: activar crea la cuenta completa", "A: repetir no siembra dos veces", "C: la web no siembra encima", "yala_account_reverting", "yala_conflict", "paquetes malos: nada escrito"])
      expect(casos, caso).toContain(caso);
  });
});

// ─── La lista cerrada ──────────────────────────────────────────────────────────────────────────────────────────

describe("web7_05 · la lista cerrada de funciones y de salida", () => {
  const env = makeEnv();
  const ok = (method: string, url: string) => isAllowedEgress(env, method, new URL(url));
  it("las tres del alta están en la lista y la salida las deja pasar por su nombre exacto; claim_account, no", () => {
    expect([...WEB_RPCS_ALTA]).toEqual(["web_activate_cloud_account", "web_onboarding_state", "web_onboarding_seed"]);
    for (const fn of WEB_RPCS_ALTA) {
      expect(WEB_RPCS_TODAS).toContain(fn);
      expect(ok("POST", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(true);
      expect(ok("GET", `${SB_URL}/rest/v1/rpc/${fn}`), fn).toBe(false);
    }
    expect(ok("POST", `${SB_URL}/rest/v1/rpc/claim_account`)).toBe(false);
    expect(ok("POST", `${SB_URL}/rest/v1/rpc/web_onboarding_virgin`)).toBe(false);
  });
});

// ─── La semilla ────────────────────────────────────────────────────────────────────────────────────────────────

describe("la semilla de categorías es la de iOS", () => {
  it("11 categorías y 62 subcategorías; «Otros» lleva «Ajuste de saldo», con los nombres en los 16 idiomas", () => {
    expect(SEMILLA).toHaveLength(11);
    expect(SEMILLA.reduce((n, c) => n + c.subcategorias.length, 0)).toBe(62);
    const otros = SEMILLA.find((c) => c.clave === "category.other");
    expect(otros?.subcategorias.map((s) => s.clave)).toEqual(["subcategory.balanceAdjustment", "subcategory.accountTransferOther"]);
    expect(Object.keys(NOMBRES_SEMILLA).sort()).toEqual(LANGS.map((l) => l.code).sort());
    const claves = [...SEMILLA.map((c) => c.clave), ...SEMILLA.flatMap((c) => c.subcategorias.map((s) => s.clave)), "account.initialBalanceNote"];
    for (const [idioma, nombres] of Object.entries(NOMBRES_SEMILLA)) for (const k of claves) expect(nombres[k], `${idioma} ${k}`).toBeTruthy();
    expect(NOMBRES_SEMILLA.es!["category.food"]).toBe("Alimentación");
    expect(NOMBRES_SEMILLA.en!["subcategory.balanceAdjustment"]).toBeTruthy();
  });

  it("el fichero generado está al día con CategorySeed.swift y los Localizable de iOS", () => {
    const script = new URL("../../scripts/semilla_categorias.py", import.meta.url).pathname;
    let python = true;
    try {
      execFileSync("python3", ["--version"], { stdio: "ignore" });
    } catch {
      python = false;
    }
    if (!python) return;
    expect(() => execFileSync("python3", [script, "--comprobar"], { stdio: "ignore" })).not.toThrow();
  });
});

// ─── Lo que arma el Worker ─────────────────────────────────────────────────────────────────────────────────────

const AHORA_MS = Date.parse("2026-12-18T15:00:00.000Z");
// La sesión se firma con este reloj y `jose` la comprueba con el de la máquina: sin fijarlo, la prueba caducaba una hora
// después de AHORA_MS (empezó a fallar el 18-dic a las 16:00 UTC).
beforeAll(() => vi.useFakeTimers({ toFake: ["Date"], now: AHORA_MS }));
afterAll(() => vi.useRealTimers());
const DATOS: DatosDelAlta = {
  divisa: "PEN",
  cuentas: [
    { nombre: "Efectivo", tipo: "Efectivo", saldo: 120.5 },
    { nombre: "BCP", tipo: "Cuenta corriente", saldo: 0 },
  ],
  categorias: true,
  idioma: "es",
  zona: "America/Lima",
};

describe("el alta en el Worker", () => {
  it("valida el cuerpo: divisa conocida, de 1 a 5 cuentas con nombre, tipo del alta y saldo con hasta dos decimales", () => {
    expect(leerAlta({ ...DATOS })).toEqual({ ok: true, v: DATOS });
    expect(leerAlta({ ...DATOS, divisa: "XXX" })).toMatchObject({ ok: false, campo: "divisa" });
    expect(leerAlta({ ...DATOS, cuentas: [] })).toMatchObject({ ok: false, campo: "cuentas" });
    expect(leerAlta({ ...DATOS, cuentas: Array.from({ length: 6 }, (_, i) => ({ nombre: `C${i}`, tipo: "General", saldo: 0 })) })).toMatchObject({ ok: false, campo: "cuentas" });
    expect(leerAlta({ ...DATOS, cuentas: [{ nombre: "  ", tipo: "General", saldo: 0 }] })).toMatchObject({ ok: false, campo: "nombre" });
    // Desde YAL-882 la tarjeta también, como en la app; un tipo que no existe, no.
    expect(leerAlta({ ...DATOS, cuentas: [{ nombre: "Visa", tipo: "Tarjeta de crédito", saldo: -80 }] }).ok).toBe(true);
    expect(leerAlta({ ...DATOS, cuentas: [{ nombre: "Visa", tipo: "Inversión", saldo: 0 }] })).toMatchObject({ ok: false, campo: "tipo" });
    expect(leerAlta({ ...DATOS, cuentas: [{ nombre: "A", tipo: "General", saldo: 1.234 }] })).toMatchObject({ ok: false, campo: "saldo" });
    expect(leerAlta({ ...DATOS, cuentas: [{ nombre: "A", tipo: "General", saldo: 0.29 }] }).ok).toBe(true);
    expect(leerAlta({ ...DATOS, cuentas: [{ nombre: "Caja", tipo: "General", saldo: 0 }, { nombre: "caja", tipo: "Efectivo", saldo: 0 }] })).toMatchObject({ ok: false, campo: "nombre_repetido" });
    expect(leerAlta({ ...DATOS, categorias: "si" })).toMatchObject({ ok: false, campo: "categorias" });
    // Idioma o zona que no se conocen: los de siempre, sin fallar.
    expect(leerAlta({ ...DATOS, idioma: "klingon", zona: "Marte/Olimpo" })).toMatchObject({ ok: true, v: { idioma: "es", zona: "UTC" } });
  });

  it("la página ofrece los mismos tipos que acepta el Worker", () => {
    expect(TIPOS_DE_LA_PAGINA.map((t) => t.valor)).toEqual([...TIPOS_DEL_ALTA]);
  });

  it("el saldo inicial se fecha el día 1 del mes a medianoche de tu zona, como en la app", () => {
    expect(fechaDelSaldo(AHORA_MS, "America/Lima")).toEqual({ date: "2026-12-01T05:00:00.000Z", local_day: "2026-12-01" });
    expect(fechaDelSaldo(Date.parse("2026-12-01T03:00:00.000Z"), "America/Lima")).toEqual({ date: "2026-11-01T05:00:00.000Z", local_day: "2026-11-01" });
    expect(fechaDelSaldo(AHORA_MS, "Europe/Madrid")).toEqual({ date: "2026-11-30T23:00:00.000Z", local_day: "2026-12-01" });
  });

  it("con las categorías de siempre: toda la semilla, con is_default_seed y su orden; las cuentas y el saldo de la que no está en cero", () => {
    let n = 0;
    const p = paqueteDelAlta(DATOS, AHORA_MS, () => `00000000-0000-4000-8000-${String(++n).padStart(12, "0")}`);
    expect(p.categories).toHaveLength(11);
    expect(p.subcategories).toHaveLength(62);
    expect(p.categories[0]!.fields).toEqual({
      name: { name: "Alimentación" },
      color_hex: { color_hex: "#22C55E" },
      is_income: { is_income: false },
      is_default_seed: { is_default_seed: true },
      is_visible: { is_visible: true },
      sort_order: { sort_order: 0 },
      icon_name: { icon_name: "cart.fill" },
    });
    // Cada subcategoría cuelga de una categoría del paquete.
    const ids = new Set(p.categories.map((c) => c.id));
    for (const s of p.subcategories) expect(ids.has(s.fields.category_ref!.category_ref as string)).toBe(true);
    expect(p.accounts.map((a) => a.fields.name!.name)).toEqual(["Efectivo", "BCP"]);
    expect(p.accounts[0]!.fields.currency_code).toEqual({ currency_code: "PEN" });
    // Solo la cuenta con saldo lleva su registro de ajuste, en «Ajuste de saldo» de «Otros».
    expect(p.opening).toHaveLength(1);
    const o = p.opening[0]!.fields;
    const otros = p.categories.find((c) => c.fields.name!.name === "Otros")!;
    const ajuste = p.subcategories.find((s) => s.fields.name!.name === NOMBRES_SEMILLA.es!["subcategory.balanceAdjustment"])!;
    expect(o.account_ref).toEqual({ account_ref: p.accounts[0]!.id });
    expect(o.category_ref).toEqual({ category_ref: otros.id });
    expect(o.subcategory_ref).toEqual({ subcategory_ref: ajuste.id });
    expect(o.money).toEqual({
      amount: "120.5000",
      amount_in_preferred_currency: "120.5000",
      preferred_currency_code: "PEN",
      exchange_rate: "1.00000000",
      is_exchange_rate_provisional: false,
    });
    expect(o.date).toEqual({ date: "2026-12-01T05:00:00.000Z" });
    expect(o.note).toEqual({ note: NOMBRES_SEMILLA.es!["account.initialBalanceNote"] });
    // El tipo de ajuste no viaja: lo pone la base.
    expect(o).not.toHaveProperty("balance_adjustment_type");
    // Lo que manda el Worker empaqueta igual que cualquier otra escritura de la web.
    expect(empaquetar("tx_items", { amount: 1, amount_in_preferred_currency: 1, preferred_currency_code: "PEN", exchange_rate: 1, is_exchange_rate_provisional: false }).ok).toBe(true);
  });

  it("sin categorías: solo «Otros», con su lugar de la semilla, para poder poner el saldo inicial; y en el idioma de la página", () => {
    const p = paqueteDelAlta({ ...DATOS, categorias: false, idioma: "en" }, AHORA_MS);
    expect(p.categories).toHaveLength(1);
    expect(p.categories[0]!.fields.name).toEqual({ name: NOMBRES_SEMILLA.en!["category.other"] });
    expect(p.categories[0]!.fields.sort_order).toEqual({ sort_order: 10 });
    expect(p.subcategories).toHaveLength(2);
    expect(p.opening[0]!.fields.subcategory_ref).toEqual({ subcategory_ref: p.subcategories[0]!.id });
  });
});

// ─── La página ─────────────────────────────────────────────────────────────────────────────────────────────────

describe("el alta en la página", () => {
  it("la divisa sugerida sale del país del navegador; sin país conocido, dólares", () => {
    expect(divisaSugerida(["es-PE"])).toBe("PEN");
    expect(divisaSugerida(["de-DE"])).toBe("EUR");
    expect(divisaSugerida(["en"])).toBe("USD");
    expect(divisaSugerida(["xx-ZZ", "es-MX"])).toBe("MXN");
    expect(divisaSugerida([])).toBe("USD");
  });

  it("el saldo se escribe con coma o punto, vacío es cero, y lo demás no vale", () => {
    expect(leerSaldo("")).toBe(0);
    expect(leerSaldo("1250,50")).toBe(1250.5);
    expect(leerSaldo("1,250.50")).toBe(1250.5);
    expect(leerSaldo("-30")).toBe(-30);
    expect(leerSaldo("12.345")).toBeNull();
    expect(leerSaldo("abc")).toBeNull();
  });

  it("los textos del alta están en los 16 idiomas, sin huecos", () => {
    const claves = Object.keys(TEXTOS_ALTA.es);
    expect(Object.keys(TEXTOS_ALTA).sort()).toEqual(LANGS.map((l) => l.code).sort());
    for (const [idioma, textos] of Object.entries(TEXTOS_ALTA)) {
      expect(Object.keys(textos).sort(), idioma).toEqual([...claves].sort());
      for (const k of claves) expect((textos as Record<string, string>)[k], `${idioma} ${k}`).toBeTruthy();
      expect(textos.paso, idioma).toMatch(/\{n\}[\s\S]*\{t\}/);
    }
  });
});

// ─── De punta a punta ──────────────────────────────────────────────────────────────────────────────────────────

interface Llamada {
  fn: string;
  args: Record<string, unknown>;
  token: string;
}

type Estado = { kind: string; pendiente: boolean } | "apagada";

async function montar(opciones: { kind: "complete" | "groups_only" | null; estado: Estado; responder?: (l: Llamada) => Response | undefined }) {
  const supabase = await FakeSupabase.create();
  const env = makeEnv();
  const clock = { now: AHORA_MS / 1000 };
  supabase.now = () => clock.now;
  const llamadas: Llamada[] = [];
  let estado = opciones.estado;
  const fetcher = async (input: Request | string | URL, init?: RequestInit) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    const fn = /^\/rest\/v1\/rpc\/(web_\w+)$/.exec(url.pathname)?.[1];
    if (fn && (init?.method ?? "GET").toUpperCase() === "POST") {
      const token = new Headers(init?.headers).get("Authorization") ?? "";
      const l = { fn, args: JSON.parse(String(init?.body)) as Record<string, unknown>, token };
      llamadas.push(l);
      const propia = opciones.responder?.(l);
      if (propia) return propia;
      if (estado === "apagada") return Response.json({ code: "PGRST202", message: "not found" }, { status: 404 });
      if (fn === "web_onboarding_state") return Response.json(estado);
      if (fn === "web_activate_cloud_account") {
        estado = { kind: "complete", pendiente: true };
        return Response.json({ state: "created", kind: "complete" });
      }
      if (fn === "web_onboarding_seed") {
        estado = { kind: "complete", pendiente: false };
        return Response.json({ state: "creada", categories: 11, subcategories: 62, accounts: 2, opening: 1 });
      }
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
  const ana = supabase.addUser({ email: "ana@yala.test", kind: opciones.kind });
  /** Entra con Google en un navegador limpio (otra pestaña privada, otro equipo). */
  async function entrar(b: Browser) {
    const start = await b.request("/auth/start", { form: { provider: "google", "cf-turnstile-response": TURNSTILE_OK } });
    const to = new URL(start.headers.get("Location") ?? "");
    const back = new URL(to.searchParams.get("redirect_to") ?? "");
    back.searchParams.set("code", supabase.socialCode(ana, to.searchParams.get("code_challenge") ?? ""));
    return b.request(back.toString());
  }
  const entrada = await entrar(browser);
  const otroNavegador = () => new Browser((req: Request) => app.fetch(req, env));
  return { browser, llamadas, entrada, supabase, ana, entrar, otroNavegador };
}

async function post(b: Browser, path: string, body: unknown) {
  const raw = JSON.stringify(body);
  return b.request(path, {
    method: "POST",
    body: raw,
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(raw).length), Origin: BASE },
  });
}

const me = async (b: Browser) => (await b.request("/api/me")).json() as Promise<Record<string, unknown>>;
const COMPLETAR = { divisa: "PEN", cuentas: [{ nombre: "Efectivo", tipo: "Efectivo", saldo: 120.5 }], categorias: true, idioma: "es", zona: "America/Lima" };

describe("el alta de punta a punta", () => {
  it("una cuenta sin nube entra al alta, la activa, la termina y queda dentro, sin la marca", async () => {
    const { browser, llamadas, entrada } = await montar({ kind: null, estado: { kind: "none", pendiente: false } });
    expect(entrada.status).toBe(303);
    expect(entrada.headers.get("Location")).toBe("/");
    expect(await me(browser)).toMatchObject({ alta: true });
    // Mientras tanto, nada personal.
    const panel = await browser.request("/api/panel");
    expect(panel.status).toBe(409);
    expect(await panel.json()).toEqual({ error: "alta_pendiente" });
    expect((await post(browser, "/api/cuentas/guardar", { nombre: "X", divisa: "PEN" })).status).toBe(409);

    const activar = await post(browser, "/api/onboarding/activar", {});
    expect(activar.status).toBe(200);
    expect(await activar.json()).toEqual({ activada: true });
    const act = llamadas.find((l) => l.fn === "web_activate_cloud_account")!;
    expect(act.args).toEqual({ p_device_id: expect.stringMatching(/^web:[A-Za-z0-9_-]{6,64}$/), p_provider: "google" });

    const completar = await post(browser, "/api/onboarding/completar", COMPLETAR);
    expect(completar.status).toBe(201);
    expect(await completar.json()).toEqual({ estado: "creada" });
    // La divisa principal primero y al final la semilla, que cierra el alta (YAL-882).
    const orden = llamadas.map((l) => l.fn).filter((f) => f !== "web_onboarding_state");
    expect(orden).toEqual(["web_activate_cloud_account", "web_apply_pref", "web_onboarding_seed"]);
    const seed = llamadas.find((l) => l.fn === "web_onboarding_seed")!;
    expect(seed.args.p_row_hlc).toMatch(/^2026-12-18T15:00:00\.000Z-[0-9a-f]{4}-[0-9a-f]{16}$/);
    const filas = seed.args.p_rows as { categories: unknown[]; subcategories: unknown[]; accounts: unknown[]; opening: unknown[] };
    expect([filas.categories.length, filas.subcategories.length, filas.accounts.length, filas.opening.length]).toEqual([11, 62, 1, 1]);
    expect(llamadas.find((l) => l.fn === "web_apply_pref")!.args).toMatchObject({ p_key: "defaultCurrencyCode", p_value: "PEN" });

    // Terminado: la marca se fue, y ya no se puede volver a correr el alta.
    expect(await me(browser)).not.toHaveProperty("alta");
    expect((await post(browser, "/api/onboarding/activar", {})).status).toBe(409);
  });

  it("sin web7_05 aplicada, la cuenta sin nube sigue sin entrar: «activa la nube en el iPhone», como antes", async () => {
    const { browser, entrada, llamadas } = await montar({ kind: null, estado: "apagada" });
    expect(entrada.headers.get("Location")).toBe("/?aviso=sin-nube");
    expect(llamadas.map((l) => l.fn)).toEqual(["web_onboarding_state"]);
    expect((await browser.request("/api/me")).status).toBe(401);
  });

  it("una cuenta completa de siempre entra directo al Panel, sin alta; las rutas del alta le contestan 409", async () => {
    const { browser, entrada, llamadas } = await montar({ kind: "complete", estado: { kind: "complete", pendiente: false } });
    expect(entrada.headers.get("Location")).toBe("/");
    // Ni una llamada de más al entrar: el alta no le cuesta nada a quien ya tenía la cuenta.
    expect(llamadas).toEqual([]);
    expect(await me(browser)).not.toHaveProperty("alta");
    expect((await post(browser, "/api/onboarding/activar", {})).status).toBe(409);
    expect((await post(browser, "/api/onboarding/completar", COMPLETAR)).status).toBe(409);
  });

  it("la que activó la web y cerró a medias vuelve al alta al entrar otra vez; al terminarla, ya no", async () => {
    const { browser, ana, entrar, otroNavegador, llamadas } = await montar({ kind: null, estado: { kind: "none", pendiente: false } });
    expect((await post(browser, "/api/onboarding/activar", {})).status).toBe(200);
    ana.kind = "complete"; // lo que hizo claim_account en la base
    const segundo = otroNavegador();
    await entrar(segundo);
    expect(await me(segundo)).toMatchObject({ alta: true });
    // Una cuenta completa no pregunta a la base por el alta: la marca vive en el KV del Worker.
    expect(llamadas.filter((l) => l.fn === "web_onboarding_state")).toHaveLength(1);
    expect((await post(segundo, "/api/onboarding/completar", COMPLETAR)).status).toBe(201);
    const tercero = otroNavegador();
    await entrar(tercero);
    expect(await me(tercero)).not.toHaveProperty("alta");
  });

  it("«solo Grupos» entra como siempre, sin preguntar por el alta", async () => {
    const { browser, llamadas } = await montar({ kind: "groups_only", estado: { kind: "groups_only", pendiente: false } });
    expect(await me(browser)).toMatchObject({ soloGrupos: true });
    expect(await me(browser)).not.toHaveProperty("alta");
    expect(llamadas).toEqual([]);
  });

  it("los errores de la base se traducen: congelada, otro teléfono migrando, sin web7_05 y nombre repetido", async () => {
    const error = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });
    const casos: [string, Response, number, Record<string, unknown>][] = [
      ["congelada", error("yala_account_reverting"), 409, { error: "cuenta_en_reversa" }],
      ["migrando", error("yala_conflict"), 409, { error: "conflicto" }],
      ["apagada", Response.json({ code: "PGRST202" }, { status: 404 }), 409, { error: "escritura_apagada" }],
    ];
    for (const [nombre, respuesta, status, body] of casos) {
      const { browser } = await montar({ kind: null, estado: { kind: "none", pendiente: false }, responder: (l) => (l.fn === "web_activate_cloud_account" ? respuesta.clone() : undefined) });
      const r = await post(browser, "/api/onboarding/activar", {});
      expect(r.status, nombre).toBe(status);
      expect(await r.json(), nombre).toEqual(body);
      expect(await me(browser), nombre).toMatchObject({ alta: true });
    }
    const { browser, llamadas } = await montar({ kind: null, estado: { kind: "none", pendiente: false } });
    const r = await post(browser, "/api/onboarding/completar", { ...COMPLETAR, cuentas: [{ nombre: "Caja", tipo: "General", saldo: 0 }, { nombre: "CAJA", tipo: "General", saldo: 0 }] });
    expect(r.status).toBe(400);
    expect(await r.json()).toEqual({ error: "entrada", campo: "nombre_repetido" });
    expect(llamadas.some((l) => l.fn === "web_onboarding_seed")).toBe(false);
  });

  it("un reintento con la respuesta perdida no siembra dos veces: `ya_hecho` y la marca se va igual", async () => {
    const { browser } = await montar({
      kind: null,
      estado: { kind: "none", pendiente: false },
      responder: (l) => (l.fn === "web_onboarding_seed" ? Response.json({ state: "ya_hecho" }) : undefined),
    });
    const r = await post(browser, "/api/onboarding/completar", COMPLETAR);
    expect(r.status).toBe(200);
    expect(await r.json()).toEqual({ estado: "ya_hecho" });
    expect(await me(browser)).not.toHaveProperty("alta");
  });
});
