/**
 * Las cifras del Panel, iguales a las del iPhone, y «Solo gastos» en ellas (YAL-827). Cada `describe` es una diferencia de la
 * auditoría de paridad del 29-dic-2026, con su ejemplo. PANEL-11 se arregló en el iPhone: su prueba es
 * `YalaTests/ParidadPanel/GastoDelMesHastaHoyTests.swift`.
 */
import { beforeAll, describe, expect, it } from "vitest";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import type { AccountRow } from "../../../shared-core/src/logic/types";
import type { Tendencias } from "../../src/worker/lecturas/tendencias";
import { TEXTOS } from "../../src/client/i18n/areas/panel";
import { cifraDeCuenta } from "../../src/client/app/panel/cuentas";
import { inicioDeMes } from "../../src/client/app/panel/inicioDeMes";
import { resumenCambio, type MovCambio, type ResumenCambio } from "../../src/worker/lecturas/cambio";
import type { Cuentas } from "../../src/worker/lecturas/cuentas";
import { notaTotal } from "../../src/worker/lecturas/saludCalculo";
import type { SaludFinanciera } from "../../src/worker/lecturas/saludFinanciera";
import { world, type World } from "../fakes";

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};
const look = { icon_name: null, color_hex: null };
const cuenta = (s: string, o: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...o });

let n = 0;
/** Un movimiento a mediodía de Lima. `registrado`: cuándo se apuntó. */
const mov = (nota: string, dia: string, amount: number, cta: string, o: Record<string, unknown> & { registrado?: string } = {}) => {
  const { registrado = `${dia}T17:00:00Z`, ...resto } = o;
  return {
    sync_id: id(`tx ${++n}`), date: `${dia}T17:00:00Z`, created_at: registrado, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: id(amount > 0 ? "Sueldo" : "Comida"), subcategory_ref: null, account_ref: id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...resto,
  };
};

interface Datos {
  hoy: string;
  cuentas: object[];
  movs: object[];
  prefs?: Record<string, string>;
}

async function mundo({ hoy, cuentas, movs, prefs = {} }: Datos): Promise<{ w: World; pedir: <T>(ruta: string, q?: Record<string, string>) => Promise<T> }> {
  const w = await world();
  const ana = w.supabase.addUser({ email: `ana-${++n}@yala.test` });
  w.supabase.seed("accounts", ana, cuentas as Record<string, unknown>[]);
  w.supabase.seed("categories", ana, [
    { sync_id: id("Comida"), name: "Comida", is_income: false, is_visible: true, sort_order: 1, ...look },
    { sync_id: id("Sueldo"), name: "Sueldo", is_income: true, is_visible: true, sort_order: 2, ...look },
  ]);
  w.supabase.seed("user_preferences", ana, Object.entries({ defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", ...prefs }).map(([key, value]) => ({ key, value })));
  w.supabase.seed("tx_items", ana, movs as Record<string, unknown>[]);
  await w.socialLogin(ana);
  // Después de entrar: la sesión nace con el reloj de `world()`.
  w.clock.now = Date.parse(`${hoy}T17:00:00Z`) / 1000;
  const pedir = async <T>(ruta: string, q: Record<string, string> = {}) => {
    const r = await w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
    expect(r.status).toBe(200);
    return (await r.json()) as T;
  };
  return { w, pedir };
}

const sumaDias = (dia: string, k: number) => new Date(Date.parse(`${dia}T12:00:00Z`) + k * 86_400_000).toISOString().slice(0, 10);

// ─── PANEL-02 ──────────────────────────────────────────────────────────────────────────────────────────────────

describe("«Últimos registros»: lo que se registró más recientemente, dentro del período (PANEL-02)", () => {
  type Ultimos = { movimientos: { id: string; nota?: string | null }[] };
  let pedir: Awaited<ReturnType<typeof mundo>>["pedir"];
  const olvidado = mov("Olvidado", "2026-12-01", -35, "BCP", { registrado: "2026-12-29T16:00:00Z" });
  const noviembre = mov("Noviembre", "2026-11-20", -10, "BCP", { registrado: "2026-11-20T17:00:00Z" });
  const cine = mov("Cine", "2026-12-28", -20, "Visa", { registrado: "2026-12-28T17:00:00Z" });
  const sueldo = mov("Sueldo", "2026-12-27", 3000, "BCP");
  const traspaso = mov("Traspaso", "2026-12-28", -100, "BCP", { balance_adjustment_type: "transfer" });
  beforeAll(async () => {
    const antes = ["20", "21", "22", "23", "24"].map((d) => mov(`Día ${d}`, `2026-12-${d}`, -5, "BCP"));
    ({ pedir } = await mundo({ hoy: "2026-12-29", cuentas: [cuenta("BCP"), cuenta("Visa")], movs: [...antes, noviembre, cine, sueldo, traspaso, olvidado] }));
  });
  const vistos = async (q: Record<string, string>) => (await pedir<Ultimos>("/api/panel/ultimos", q)).movimientos.map((m) => m.id);

  it("el gasto del 1 de diciembre registrado hoy, 29, sale el primero; cinco en total y sin traspasos", async () => {
    const l = await vistos({ periodo: "mes" });
    expect(l).toHaveLength(5);
    expect(l.slice(0, 3)).toEqual([olvidado.sync_id, cine.sync_id, sueldo.sync_id]);
    expect(l).not.toContain(traspaso.sync_id);
  });
  it("con «Mes pasado», ninguno de diciembre", async () => {
    expect(await vistos({ periodo: "pasado" })).toEqual([noviembre.sync_id]);
  });
  it("sigue los filtros del Panel y, en «Solo gastos», deja fuera los ingresos", async () => {
    expect(await vistos({ periodo: "mes", cuenta: id("Visa") })).toEqual([cine.sync_id]);
    expect(await vistos({ periodo: "mes", tipo: "gasto" })).not.toContain(sueldo.sync_id);
  });
});

// ─── PANEL-07 ──────────────────────────────────────────────────────────────────────────────────────────────────

describe("lo ganado por el tipo de cambio cuenta los dólares comprados con un traspaso (PANEL-07)", () => {
  const HOY = "2026-12-29";
  const cuentas = [cuenta("Soles"), cuenta("Dólares", { currency_code: "USD" }), cuenta("Más dólares", { currency_code: "USD" })] as unknown as AccountRow[];
  const tasas = buildRateBook([{ sync_id: "r", date_key: HOY, base: "USD", rates: { USD: 1, PEN: 3.8 }, timestamp: null } as never]);
  const pata = (cta: string, amount: number, code: string, pareja: string | null, dia = "2026-12-10") =>
    ({ account_ref: id(cta), amount, currency_code: code, date: `${dia}T17:00:00Z`, local_day: dia, amount_in_preferred_currency: null, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, balance_adjustment_type: "transfer", transfer_pair_id: pareja }) as MovCambio;
  const correr = (movs: MovCambio[], vale?: (c: string) => boolean): ResumenCambio | null => resumenCambio(cuentas, movs, "PEN", tasas, { hoyUtc: HOY, hoy: HOY, tz: "UTC", ...(vale ? { vale } : {}) });

  it("S/ 3,700 a US$ 1,000 y hoy el dólar a 3.80: S/ 100 ganados", () => {
    const f = correr([pata("Soles", -3700, "PEN", "P1"), pata("Dólares", 1000, "USD", " p1 ")])!.filas[0]!;
    expect(f.tasa_entrada).toBeCloseTo(3.7, 6);
    expect(f.resultado).toBeCloseTo(100, 6);
  });
  it("mover dólares entre cuentas en dólares no crea otra compra", () => {
    const l = [pata("Soles", -3700, "PEN", "P1"), pata("Dólares", 1000, "USD", "P1"), pata("Dólares", -400, "USD", "P2", "2026-12-11"), pata("Más dólares", 400, "USD", "P2", "2026-12-11")];
    expect(correr(l)!.filas[0]!.resultado).toBeCloseTo(100, 6);
  });
  it("con el filtro en la cuenta en dólares, la pata en soles de la cuenta que queda fuera da la tasa", () => {
    const l = [pata("Soles", -3700, "PEN", "P1"), pata("Dólares", 1000, "USD", "P1")];
    expect(correr(l, (c) => c === id("Dólares"))!.filas[0]!.resultado).toBeCloseTo(100, 6);
    expect(correr(l, (c) => c === id("Soles"))).toBeNull();
  });
});

// ─── PANEL-08 y 10 ─────────────────────────────────────────────────────────────────────────────────────────────

describe("el saldo y lo gastado de cada cuenta", () => {
  let pedir: Awaited<ReturnType<typeof mundo>>["pedir"];
  beforeAll(async () => {
    ({ pedir } = await mundo({
      hoy: "2026-12-29",
      cuentas: [cuenta("BCP"), cuenta("Interbank"), cuenta("Visa", { type: "Tarjeta de crédito" })],
      movs: [
        mov("Inicial", "2026-11-01", 1650, "BCP", { balance_adjustment_type: "initial_balance" }),
        mov("Mercado", "2026-12-05", -470, "BCP"),
        // Una devolución resta de lo gastado.
        mov("Devolución", "2026-12-06", 20, "BCP", { category_ref: id("Comida") }),
        mov("Inicial", "2026-11-01", 4100, "Interbank", { balance_adjustment_type: "initial_balance" }),
        mov("Inicial", "2026-11-01", -300, "Visa", { balance_adjustment_type: "initial_balance" }),
      ],
    }));
  });

  it("5,000 en total y 1,200 en BCP: filtrando por BCP, «Tu saldo hoy» y «Tu dinero hoy» son 1,200 (PANEL-08)", async () => {
    const todas = await pedir<Cuentas>("/api/cuentas");
    expect(todas).toMatchObject({ saldo: { importe: 5000 }, filtradas: null });
    const bcp = await pedir<Cuentas>("/api/cuentas", { cuenta: id("BCP") });
    expect(bcp).toMatchObject({ saldo: { importe: 1200 }, filtradas: [id("BCP")] });
    // Con la tarjeta también filtrada, la deuda resta del saldo y no de «Tu dinero hoy».
    expect(await pedir<Cuentas>("/api/cuentas", { cuenta: `${id("BCP")},${id("Visa")}` })).toMatchObject({ saldo: { importe: 900 }, dinero: { importe: 1200 } });
    expect((await pedir<Cuentas>("/api/cuentas", { no_cuenta: id("BCP") })).saldo.importe).toBe(3800);
    // Las tarjetas de cuentas siguen todas.
    expect(bcp.cuentas).toHaveLength(3);
  });

  it("BCP con 1,200 de saldo y 450 gastados este mes: en «Solo gastos» enseña 450 (PANEL-10)", async () => {
    const d = await pedir<Cuentas>("/api/cuentas", { gastado: "mes" });
    const bcp = d.cuentas.find((c) => c.nombre === "BCP")!;
    expect(d.gastado_en).toBe("mes");
    expect(cifraDeCuenta(bcp, true)).toEqual({ importe: 450, total: false });
    expect(cifraDeCuenta(bcp, false)).toEqual({ importe: 1200, total: false });
    expect(cifraDeCuenta((await pedir<Cuentas>("/api/cuentas", { gastado: "pasado" })).cuentas.find((c) => c.nombre === "BCP")!, true)!.importe).toBe(0);
  });
  it("mientras lo gastado no llega, no se enseña el saldo en su lugar", () => {
    expect(cifraDeCuenta({ saldo: 1200, total: null }, true)).toBeNull();
  });
});

// ─── PANEL-09 ──────────────────────────────────────────────────────────────────────────────────────────────────

describe("en «Solo gastos», la cifra grande es la del período elegido (PANEL-09)", () => {
  it("«Mes pasado» con 2,400 gastados en noviembre: 2,400, y lo de octubre para comparar", async () => {
    const { pedir } = await mundo({
      hoy: "2026-12-29",
      cuentas: [cuenta("BCP")],
      movs: [mov("Alquiler", "2026-11-03", -2400, "BCP"), mov("Mercado", "2026-12-05", -300, "BCP"), mov("Octubre", "2026-10-05", -2000, "BCP")],
    });
    const d = await pedir<Tendencias>("/api/estadisticas/tendencias", { periodo: "pasado" });
    expect(d.total.gastos).toBe(2400);
    expect(d.total_anterior?.gastos).toBe(2000);
    expect(d.limites).toMatchObject({ desde: "2026-11-01", hasta: "2026-11-30" });
  });
});

// ─── PANEL-04 y 12 ─────────────────────────────────────────────────────────────────────────────────────────────

describe("la nota de salud financiera", () => {
  const diario = (dias: number, hoy: string, falta?: number) => Array.from({ length: dias }, (_, k) => k).filter((k) => k !== falta).map((k) => mov("Café", sumaDias(hoy, -k), -5, "BCP"));

  it("«Solo gastos» llega a la nota y «Lo que te queda» no cuenta (PANEL-04)", async () => {
    const movs = [...diario(20, "2026-12-29"), mov("Sueldo", "2026-12-01", 3000, "BCP")];
    const con = await (await mundo({ hoy: "2026-12-29", cuentas: [cuenta("BCP")], movs, prefs: { expensesOnlyMode: "true" } })).pedir<SaludFinanciera>("/api/salud-financiera", { periodo: "mes" });
    const sin = await (await mundo({ hoy: "2026-12-29", cuentas: [cuenta("BCP")], movs })).pedir<SaludFinanciera>("/api/salud-financiera", { periodo: "mes" });
    expect([con.solo_gastos, sin.solo_gastos]).toEqual([true, false]);
    expect(con.hoja.te_queda).toBeNull();
    expect(sin.hoja.te_queda).not.toBeNull();
  });
  it("Presupuestos 100, Ritmo 100, Compromisos 60 y Lo que te queda 30: 75, y 86 en «Solo gastos» (PANEL-04)", () => {
    const p = { budget: 100, activity: 100, bills: 60 };
    expect(notaTotal({ ...p, savings: 30 })).toBe(75);
    expect(notaTotal({ ...p, savings: null })).toBe(86);
  });

  it("200 días seguidos registrando: la racha dice 200, no 120 (PANEL-12)", async () => {
    const { pedir } = await mundo({ hoy: "2026-12-29", cuentas: [cuenta("BCP")], movs: diario(200, "2026-12-29") });
    expect((await pedir<SaludFinanciera>("/api/salud-financiera", { periodo: "mes" })).hoja.ritmo.racha).toBe(200);
  });
  it("y se corta donde faltó un día, también más atrás de lo que se lee de entrada", async () => {
    const { pedir } = await mundo({ hoy: "2026-12-29", cuentas: [cuenta("BCP")], movs: diario(400, "2026-12-29", 350) });
    expect((await pedir<SaludFinanciera>("/api/salud-financiera", { periodo: "mes" })).hoja.ritmo.racha).toBe(350);
  });
});

// ─── PANEL-36 ──────────────────────────────────────────────────────────────────────────────────────────────────

describe("los días 1 y 2 de «Este mes» (PANEL-36)", () => {
  it("el 1 y el 2 de diciembre dicen el día, y del 3 en adelante no hay línea", () => {
    expect(inicioDeMes({ tipo: "mes" }, { hoy: "2026-12-01" })).toEqual({ dia: 1, dias: 31, anterior: "2026-11-01", otroAnio: false });
    expect(inicioDeMes({ tipo: "mes" }, { hoy: "2026-12-02" })).toMatchObject({ dia: 2 });
    expect(inicioDeMes({ tipo: "mes" }, { hoy: "2026-12-03" })).toBeNull();
  });
  it("solo con «Este mes», y en enero el mes anterior lleva su año", () => {
    expect(inicioDeMes({ tipo: "30dias" }, { hoy: "2026-12-01" })).toBeNull();
    expect(inicioDeMes({ tipo: "mes" }, { hoy: "2027-01-01" })).toMatchObject({ anterior: "2026-12-01", otroAnio: true });
    expect(inicioDeMes({ tipo: "mes" }, { hoy: "2028-02-02" })).toMatchObject({ dias: 29 });
  });
  it("lo dice como la app, también en inglés y en japonés", () => {
    const frase = (l: "es" | "en" | "ja", mes: string) => [TEXTOS[l].inicioDeMes.dia(1, 31), TEXTOS[l].inicioDeMes.ultimos30, TEXTOS[l].inicioDeMes.ver(mes)];
    expect(frase("es", "noviembre")).toEqual(["Día 1 de 31", "Ver últimos 30 días", "Ver noviembre"]);
    expect(frase("en", "November")).toEqual(["Day 1 of 31", "See last 30 days", "See November"]);
    expect(frase("ja", "11月")[0]).toBe("31日中1日目");
  });
});
