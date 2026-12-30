/** Lo que la hoja de una cuenta lee y manda (YAL-847), con los ejemplos de los tickets, y web9_07 por fuera. */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { correccionVacia, leerDeuda, leerLimite, leerMagnitud, planDeCorreccion, porCorregir } from "../../src/client/app/cuentaLogica";
import { WEB_RPCS_CUENTAS, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";

const fuente = (r: string) => readFileSync(new URL(`../../${r}`, import.meta.url), "utf8");

describe("el límite de la tarjeta (CTA-30)", () => {
  it("«8,000» son ocho mil", () => {
    expect(leerLimite("8,000", "es-PE")).toBe(8000);
    expect(leerLimite("8,000.50", "es-PE")).toBe(8000.5);
    expect(leerLimite("8.000", "es-ES")).toBe(8000);
    expect(leerLimite("8000", "es-PE")).toBe(8000);
    expect(leerLimite("", "es-PE")).toBeNull();
  });
  it("lo dudoso no se adivina: tres cifras tras el separador decimal de tu región", () => {
    for (const [t, region] of [["8.000", "es-PE"], ["8,000", "es-ES"], ["8,00,0", "es-PE"], ["ocho", "es-PE"], ["8.005", "es-MX"]] as const) expect(leerLimite(t, region)).toBe("malo");
    // Con dos grupos o con los dos separadores ya no hay duda.
    expect(leerMagnitud("1.234.567", "es-PE")).toBe(1234567);
    expect(leerMagnitud("1.234,50", "es-PE")).toBe(1234.5);
    expect(leerMagnitud("0.125", "es-PE")).toBeNull();
  });
  it("la hoja no vuelve a cambiar la coma por un punto", () => {
    const hoja = fuente("src/client/app/CuentaDetalle.tsx");
    expect(hoja).not.toContain('.replace(",", ".")');
    expect(fuente("src/client/app/cuentaBorrador.ts")).toMatch(/const limite = b\.tipo === "Tarjeta de crédito" && !esLinea \? leerLimite\(b\.limite\) : null;/);
  });
});

describe("el saldo al crear (CTA-31)", () => {
  it("una deuda de 300 en una tarjeta se escribe sin signo y se guarda en negativo", () => {
    expect(leerDeuda("300")).toBe(-300);
    expect(leerDeuda("-300")).toBe(-300);
    expect(leerDeuda("1,500")).toBe(-1500);
    expect(Object.is(leerDeuda("0"), 0)).toBe(true);
    expect(leerDeuda("")).toBe(0);
    expect(leerDeuda("abc")).toBeNull();
  });
  it("las demás cuentas aceptan la coma de miles y conservan su signo", async () => {
    const { leerSaldo } = await import("../../src/client/app/alta");
    expect(leerSaldo("1,500")).toBe(1500);
    expect(leerSaldo("-1,500.25")).toBe(-1500.25);
    expect(leerSaldo("12,50")).toBe(12.5);
  });
});

describe("el plan para corregir (CTA-20)", () => {
  const m = { id: "a", nombre: "BCP", divisa: "PEN", saldo: 500, partida: 700, con_partida: true, vacia: false };
  const c = { texto: "", positivo: true, modo: "ajuste" as const, fecha: "2026-12-29" };
  it("de 500 a 480: diferencia de −20 y partida de 680", () => {
    expect(planDeCorreccion(m, { ...c, texto: "480" })).toEqual({ objetivo: 480, diferencia: -20, partida: 680, corrige: true });
  });
  it("vacío no toca nada, lo mismo cuadra y lo que no se entiende se dice", () => {
    expect(planDeCorreccion(m, c)).toBeNull();
    expect(planDeCorreccion(m, { ...c, texto: "500.00" })).toMatchObject({ corrige: false });
    expect(planDeCorreccion(m, { ...c, texto: "5+5" })).toBe("malo");
  });
  it("con «Consumido», en negativo; el céntimo cuenta aunque el doble no sea exacto", () => {
    expect(planDeCorreccion({ ...m, saldo: -900, partida: -900 }, { ...c, texto: "950", positivo: false })).toMatchObject({ objetivo: -950, diferencia: -50 });
    expect(planDeCorreccion({ ...m, saldo: 1000 }, { ...c, texto: "1000.01" })).toMatchObject({ corrige: true, diferencia: 0.01 });
  });
});

describe("lo que se corrige al guardar", () => {
  const c = (texto: string) => ({ texto, positivo: true, modo: "ajuste" as const, fecha: "2026-12-29" });
  const bcp = { id: "a", nombre: "Visa", divisa: "PEN", saldo: 900, partida: 900, con_partida: true, vacia: false };
  const usd = { ...bcp, id: "b", divisa: "USD", saldo: 20 };
  it("al cambiar la moneda, lo escrito en la de antes no se guarda en la nueva; lo de una línea sí", () => {
    expect(porCorregir([bcp, usd], { a: c("1000"), b: c("30") }, "a").map((x) => x.m.id)).toEqual(["b"]);
    expect(porCorregir([bcp], { a: c("1000") }, null)).toHaveLength(1);
  });
  it("en una cuenta sin registros el saldo escrito no se pierde al cambiar de moneda", () => {
    expect(porCorregir([{ ...bcp, saldo: 0, partida: 0, con_partida: false, vacia: true }], { a: c("1000") }, "a")[0]?.plan.objetivo).toBe(1000);
  });
  it("la forma marcada al abrir es la de la app: sin saldo de partida, ponerlo", () => {
    expect(correccionVacia(bcp, "2026-12-29")).toMatchObject({ modo: "ajuste", positivo: true });
    expect(correccionVacia({ ...bcp, saldo: -5, con_partida: false }, "2026-12-29")).toMatchObject({ modo: "partida", positivo: false });
  });
  it("los datos se guardan antes que la moneda: un nombre repetido no llega tras una conversión que no se deshace", () => {
    const hoja = fuente("src/client/app/CuentaDetalle.tsx");
    const guardar = hoja.slice(hoja.indexOf("const guardar = async"), hoja.indexOf("const enviar = async"));
    expect(guardar.indexOf("await guardarCuenta(")).toBeGreaterThan(0);
    expect(guardar.indexOf("await guardarCuenta(")).toBeLessThan(guardar.indexOf("await cambiarMoneda("));
    expect(guardar.indexOf("await cambiarMoneda(")).toBeLessThan(guardar.indexOf("await corregirSaldo("));
  });
});

describe("web9_07", () => {
  const sql = fuente("supabase/web9_07_paridad_cuentas.sql");
  const atras = fuente("supabase/web9_07_paridad_cuentas_rollback.sql");
  const definidas = [...new Set([...sql.matchAll(/create or replace function public\.(\w+)/g)].map((m) => m[1]!))];
  it("las cuatro que llama la web están en la lista cerrada de salida, y solo a ellas se les da permiso", () => {
    expect([...sql.matchAll(/grant execute on function public\.(\w+)\([^;]*\) to yala_web;/g)].map((m) => m[1]).sort()).toEqual([...WEB_RPCS_CUENTAS].sort());
    for (const fn of WEB_RPCS_CUENTAS) expect(WEB_RPCS_TODAS).toContain(fn);
  });
  it("no redefine nada de otra migración, y la marcha atrás borra todas las suyas", () => {
    expect(definidas.every((f) => f.startsWith("web_account_") || (WEB_RPCS_CUENTAS as readonly string[]).includes(f))).toBe(true);
    for (const f of definidas) expect(atras).toContain(`drop function if exists public.${f}(`);
  });
});
