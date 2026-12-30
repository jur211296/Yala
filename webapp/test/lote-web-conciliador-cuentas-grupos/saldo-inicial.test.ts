/**
 * El saldo inicial al crear una cuenta en la web (YAL-596): la cuenta por `web_upsert_account` y, justo después, su saldo
 * por `web_set_initial_balance` (web8_01), con lo que pone la app (`InitialBalanceService.setInitialBalance`).
 */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { WEB_RPCS_SALDO, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post } from "./montaje";

const ENERO = 1_800_000_000_000; // 15-ene-2027 08:00 UTC; en Lima, 03:00 del 15.
const CAT_OTROS = "bbbbbbbb-0000-4000-8000-000000000001";
const SUB_AJUSTE = "cccccccc-0000-4000-8000-000000000001";
const EXISTENTE = "aaaaaaaa-0000-4000-8000-000000000001";

function sembrar(conAjuste: boolean) {
  return (sb: FakeSupabase, ana: TestUser) => {
    sb.seed("user_preferences", ana, [
      { key: "defaultCurrencyCode", value: "PEN" },
      { key: "timeZoneIdentifier", value: "America/Lima" },
    ]);
    sb.seed("accounts", ana, [{ sync_id: EXISTENTE, name: "Ahorros", currency_code: "PEN", is_archived: false }]);
    sb.seed("exchange_rates", ana, [{ sync_id: "r1", date_key: "2027-01-01", base: "USD", rates: { USD: 1, PEN: 3.75 }, timestamp: "2027-01-01T06:00:00Z" }]);
    if (conAjuste) {
      sb.seed("categories", ana, [{ sync_id: CAT_OTROS, name: "Otros", is_income: false }]);
      // Sembrada por un iPhone en inglés: se reconoce igual.
      sb.seed("subcategories", ana, [
        { sync_id: "cccccccc-0000-4000-8000-000000000009", name: "Tiendas", category_ref: CAT_OTROS },
        { sync_id: SUB_AJUSTE, name: "Balance adjustment", category_ref: CAT_OTROS },
      ]);
    }
  };
}

describe("crear una cuenta con saldo inicial", () => {
  it("la cuenta y luego su saldo: el día 1 del mes a medianoche de tu zona, en «Ajustes de saldo», con la nota de la app", async () => {
    const m = await montar({ ahoraMs: ENERO, sembrar: sembrar(true) });
    const r = await post(m.browser, "/api/cuentas/guardar", { nombre: "BCP Soles", tipo: "Cuenta de ahorros", divisa: "PEN", saldo: 1250.5, idioma: "es" });
    expect(r.status).toBe(201);
    const body = (await r.json()) as { id: string; creada: boolean; saldo: string };
    expect(body).toMatchObject({ creada: true, saldo: "guardado" });
    expect(m.llamadas.map((l) => l.fn)).toEqual(["web_upsert_account", "web_set_initial_balance"]);
    const s = m.llamadas[1]!.args;
    expect(s.p_account_id).toBe(body.id);
    expect(s.p_tx_id).toMatch(/^[0-9a-f-]{36}$/);
    expect(plano(s.p_fields)).toMatchObject({
      account_ref: body.id,
      currency_code: "PEN",
      note: "Saldo inicial",
      category_ref: CAT_OTROS,
      subcategory_ref: SUB_AJUSTE,
      local_day: "2027-01-01",
      // Medianoche del 1 de enero en Lima (UTC-5).
      date: "2027-01-01T05:00:00.000Z",
    });
    expect((s.p_fields as Record<string, Record<string, unknown>>).money).toMatchObject({ amount: "1250.5000", preferred_currency_code: "PEN" });
    // `balance_adjustment_type` lo pone la base, no la web.
    expect(Object.keys(plano(s.p_fields))).not.toContain("balance_adjustment_type");
  });

  it("en otra divisa: el monto en la de la cuenta y su equivalente en la principal, con la tasa del día", async () => {
    const m = await montar({ ahoraMs: ENERO, sembrar: sembrar(true) });
    const r = await post(m.browser, "/api/cuentas/guardar", { nombre: "Dólares", divisa: "USD", saldo: -200, idioma: "en" });
    expect(r.status).toBe(201);
    const s = m.llamadas[1]!.args;
    expect(plano(s.p_fields)).toMatchObject({ currency_code: "USD", note: "Initial balance" });
    expect((s.p_fields as Record<string, Record<string, unknown>>).money).toMatchObject({ amount: "-200.0000", amount_in_preferred_currency: "-750.0000", preferred_currency_code: "PEN" });
  });

  it("sin «Ajustes de saldo», el saldo va sin categoría", async () => {
    const m = await montar({ ahoraMs: ENERO, sembrar: sembrar(false) });
    expect((await post(m.browser, "/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN", saldo: 80 })).status).toBe(201);
    expect(plano(m.llamadas[1]!.args.p_fields)).toMatchObject({ category_ref: null, subcategory_ref: null });
  });

  it("en cero o sin saldo, solo la cuenta: como antes", async () => {
    const m = await montar({ ahoraMs: ENERO, sembrar: sembrar(true) });
    expect((await post(m.browser, "/api/cuentas/guardar", { nombre: "Caja", divisa: "PEN", saldo: 0 })).status).toBe(201);
    expect((await post(m.browser, "/api/cuentas/guardar", { nombre: "Caja 2", divisa: "PEN" })).status).toBe(201);
    expect(m.llamadas.map((l) => l.fn)).toEqual(["web_upsert_account", "web_upsert_account"]);
  });

  it("sin web8_01 aplicada, la cuenta se crea igual y la respuesta dice que el saldo no se guardó", async () => {
    const m = await montar({
      ahoraMs: ENERO,
      sembrar: sembrar(true),
      responder: (l) => (l.fn === "web_set_initial_balance" ? Response.json({ code: "PGRST202", message: "not found" }, { status: 404 }) : undefined),
    });
    const r = await post(m.browser, "/api/cuentas/guardar", { nombre: "BCP Soles", divisa: "PEN", saldo: 10 });
    expect(r.status).toBe(201);
    expect(await r.json()).toMatchObject({ creada: true, saldo: "no_guardado" });
  });

  it("lo que no vale: más de dos decimales, no número, y un saldo al editar (se corrige por `/api/cuentas/saldo`)", async () => {
    const m = await montar({ ahoraMs: ENERO, sembrar: sembrar(true) });
    for (const saldo of [10.555, "10", 1e16]) {
      const r = await post(m.browser, "/api/cuentas/guardar", { nombre: "X", divisa: "PEN", saldo });
      expect(r.status).toBe(400);
      expect(await r.json()).toMatchObject({ campo: "saldo" });
    }
    const e = await post(m.browser, "/api/cuentas/guardar", { id: EXISTENTE, nombre: "Ahorros 2", saldo: 5 });
    expect(e.status).toBe(400);
    expect(m.llamadas).toEqual([]);
  });

  it("la función está en la lista cerrada de salida", () => {
    expect(WEB_RPCS_SALDO).toContain("web_set_initial_balance");
    expect(WEB_RPCS_TODAS).toContain("web_set_initial_balance");
  });
});

describe("la hoja de Nueva cuenta", () => {
  // `CuentaDetalle.tsx` arrastra el Shell entero (JSX al cargar): se mira su código, y lo que lee el saldo (`leerSaldo`,
  // el del alta) se prueba directo.
  const hoja = readFileSync(new URL("../../src/client/app/CuentaDetalle.tsx", import.meta.url), "utf8");
  it("el campo solo sale al crear y fuera de «Solo gastos», y el saldo se manda solo al crear y si no es cero", () => {
    expect(hoja).toMatch(/\{id \|\| soloGastos \? null : \(\s*<>\s*<Campos>\s*<Campo etiqueta=\{`\$\{deTarjeta \? f\.debesHoy : f\.saldoInicial\} · \$\{b\.divisa\}`\}/);
    expect(readFileSync(new URL("../../src/client/app/cuentaBorrador.ts", import.meta.url), "utf8")).toMatch(/if \(!antes\) \{\s*todo\.divisa = b\.divisa;[\s\S]*?leerDeuda\(b\.saldo\) : leerSaldo\(b\.saldo\);[\s\S]*?if \(saldo !== 0\) \{\s*todo\.saldo = saldo;/);
    expect(hoja).toContain('guardada.saldo === "no_guardado" ? f.creadaSinSaldo : f.creada');
  });
  it("lee el saldo con su signo y coma decimal, y rechaza lo que se lee de dos maneras", async () => {
    const { leerSaldo } = await import("../../src/client/app/alta");
    expect(leerSaldo("1250,50")).toBe(1250.5);
    expect(leerSaldo("-300")).toBe(-300);
    expect(leerSaldo("")).toBe(0);
    expect(leerSaldo("12.345")).toBeNull();
  });
  it("ya no manda a nadie al iPhone para poner el saldo inicial", () => {
    const textos = readFileSync(new URL("../../src/client/i18n/areas/cuentas.ts", import.meta.url), "utf8");
    expect(hoja).not.toMatch(/f\.monedaFija\} \$\{f\.saldoInicial/);
    expect(textos).not.toMatch(/saldo inicial se pone, por ahora, desde el iPhone/);
  });
});

describe("web8_01: la función en la base", () => {
  const sql = readFileSync(new URL("../../supabase/web8_01_saldo_inicial_cuenta.sql", import.meta.url), "utf8");
  const atras = readFileSync(new URL("../../supabase/web8_01_rollback.sql", import.meta.url), "utf8");
  it("SECURITY DEFINER con search_path, EXECUTE solo para yala_web, y la verificación al final", () => {
    expect(sql).toMatch(/create or replace function public\.web_set_initial_balance\(p_account_id uuid, p_tx_id uuid, p_fields jsonb, p_row_hlc text\)[\s\S]*?security definer\s+set search_path = public/);
    expect(sql).toContain("revoke execute on function public.web_set_initial_balance(uuid, uuid, jsonb, text) from public, anon, authenticated, yala_mcp_reader;");
    expect(sql).toContain("grant execute on function public.web_set_initial_balance(uuid, uuid, jsonb, text) to yala_web;");
    expect(sql).toContain("web_personal_write_guard()");
    expect(sql).toContain("web_personal_check_tx(p_fields, null)");
    expect(sql).toContain("'initial_balance'");
    expect(sql).toMatch(/raise notice 'web8_01 OK/);
  });
  it("no redefine nada de web6_01 ni de web7_05", () => {
    const definidas = [...sql.matchAll(/create or replace function (public\.\w+)/g)].map((m) => m[1]);
    expect(definidas).toEqual(["public.web_set_initial_balance"]);
  });
  it("la marcha atrás quita el permiso y la función, y no toca filas", () => {
    expect(atras).toContain("drop function if exists public.web_set_initial_balance(uuid, uuid, jsonb, text);");
    expect(atras).not.toMatch(/\b(delete|update|insert)\b/i);
  });
});
