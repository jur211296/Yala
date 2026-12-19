/**
 * El conciliador de la web con una conciliación gratis al mes y Yala Pro desde la segunda (YAL-602; Jürgen, 18-dic:
 * «uno gratis al mes, lo demás Pro»). De punta a punta por el Worker, con la D1 en memoria y la migración 0011.
 */
import { describe, expect, it } from "vitest";
import { claveDeConciliacion, vuelveLaGratis } from "../../src/worker/conciliador";
import type { FakeSupabase, TestUser } from "../fakes";
import { d1, montar, post } from "./montaje";

/** 15-ene-2027 08:00 UTC: en Lima, 03:00 del 15. */
const ENERO = 1_800_000_000_000;
/** 1-feb-2027 04:30 UTC: en Lima todavía es el 31 de enero, 23:30. */
const FIN_DE_ENERO_EN_LIMA = Date.parse("2027-02-01T04:30:00Z");
/** 1-feb-2027 06:00 UTC: en Lima ya es febrero (01:00). */
const FEBRERO = Date.parse("2027-02-01T06:00:00Z");

const AHORROS = "aaaaaaaa-0000-4000-8000-000000000001";
const VISA = "aaaaaaaa-0000-4000-8000-000000000002";
const NUEVO = "eeeeeeee-0000-4000-8000-000000000001";

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [
    { sync_id: AHORROS, name: "Ahorros", currency_code: "PEN", type: "Cuenta de ahorros", is_archived: false },
    { sync_id: VISA, name: "Visa", currency_code: "PEN", type: "Cuenta corriente", is_archived: false },
  ]);
  sb.seed("tx_items", ana, [{ sync_id: "dddddddd-0000-4000-8000-000000000001", date: "2026-12-03T17:00:00.000Z", local_day: "2026-12-03", amount: -125.4, currency_code: "PEN", note: "Plaza Vea", account_ref: AHORROS }]);
}

const analizar = (m: Awaited<ReturnType<typeof montar>>, cuenta: string) => post(m.browser, "/api/conciliador/analizar", { cuenta });
const usar = (m: Awaited<ReturnType<typeof montar>>, cuenta: string, periodo = "2026-12-01") => post(m.browser, "/api/conciliador/usar", { cuenta, periodo });
const aplicar = (m: Awaited<ReturnType<typeof montar>>, linea: string, periodo?: string) =>
  post(m.browser, "/api/conciliador/aplicar", { linea, ...(periodo ? { periodo } : {}), crear: [[NUEVO, "2026-12-04", -12.5, "NETFLIX.COM"]] });
const cuerpo = async (r: Response) => (await r.json()) as { cupo: { acceso: string; vuelve: string } };
const filas = (db: ReturnType<typeof d1>) => db.db.prepare("SELECT user_id, month_key, used_key FROM conciliador_web_uso").all() as { user_id: string; month_key: string; used_key: string }[];

describe("las piezas", () => {
  it("la gratis vuelve el 1 del mes siguiente, también en diciembre", () => {
    expect(vuelveLaGratis("2027-01-15")).toBe("2027-02-01");
    expect(vuelveLaGratis("2026-12-31")).toBe("2027-01-01");
  });
  it("una conciliación es la cuenta principal y el primer día del período", () => {
    expect(claveDeConciliacion("AAAAAAAA-0000-4000-8000-000000000001", "2026-12-01")).toBe("aaaaaaaa-0000-4000-8000-000000000001|2026-12-01");
  });
});

describe("sin Yala Pro: una gratis al mes", () => {
  it("la primera se gasta al comparar; repetirla no gasta otra; la segunda del mes pide Pro", async () => {
    const db = d1();
    const m = await montar({ ahoraMs: ENERO, db, sembrar });

    const a1 = await analizar(m, AHORROS);
    expect(a1.status).toBe(200);
    expect((await cuerpo(a1)).cupo).toEqual({ acceso: "gratis", vuelve: "2027-02-01" });
    // Analizar no gasta: un PDF que luego no se lee no cuenta.
    expect(filas(db)).toEqual([]);

    const u1 = await usar(m, AHORROS);
    expect(u1.status).toBe(200);
    expect(await u1.json()).toEqual({ cupo: { acceso: "esta", vuelve: "2027-02-01" } });
    expect(filas(db)).toEqual([{ user_id: m.ana.id.toLowerCase(), month_key: "2027-01", used_key: `${AHORROS}|2026-12-01` }]);

    // La misma conciliación otra vez (otro PDF, reabrir la hoja): sigue siendo la gratis.
    expect((await cuerpo(await usar(m, AHORROS))).cupo.acceso).toBe("esta");
    const a2 = await analizar(m, AHORROS);
    expect(a2.status).toBe(200);
    expect((await cuerpo(a2)).cupo.acceso).toBe("esta");
    expect((await aplicar(m, AHORROS, "2026-12-01")).status).toBe(200);

    // Otra cuenta en el mismo mes: el candado, sin datos.
    const a3 = await analizar(m, VISA);
    expect(a3.status).toBe(403);
    expect(await a3.json()).toEqual({ error: "requiere_pro", motivo: "conciliador_mes", vuelve: "2027-02-01" });
    expect((await usar(m, VISA)).status).toBe(403);
    // La misma cuenta, otro período: también es otra conciliación.
    expect((await usar(m, AHORROS, "2026-11-01")).status).toBe(403);
    // Y guardar en la otra cuenta tampoco pasa: no escribe nada.
    const antes = m.llamadas.length;
    expect((await aplicar(m, VISA)).status).toBe(403);
    expect(m.llamadas.length).toBe(antes);
    expect(filas(db)).toHaveLength(1);
  });

  it("el mes es el de tu zona: a las 23:30 del 31 en Lima todavía es enero; a la 01:00 del 1, la gratis vuelve", async () => {
    const db = d1();
    const enero = await montar({ ahoraMs: ENERO, db, sembrar });
    expect((await usar(enero, AHORROS)).status).toBe(200);

    const casi = await montar({ ahoraMs: FIN_DE_ENERO_EN_LIMA, db, usuario: enero.ana, supabase: enero.supabase });
    expect((await analizar(casi, VISA)).status).toBe(403);

    const febrero = await montar({ ahoraMs: FEBRERO, db, usuario: enero.ana, supabase: enero.supabase });
    const a = await analizar(febrero, VISA);
    expect(a.status).toBe(200);
    expect((await cuerpo(a)).cupo).toEqual({ acceso: "gratis", vuelve: "2027-03-01" });
    expect((await usar(febrero, VISA, "2027-01-01")).status).toBe(200);
    expect(filas(db)).toEqual([{ user_id: enero.ana.id.toLowerCase(), month_key: "2027-02", used_key: `${VISA}|2027-01-01` }]);
    // Y la de enero ya no vale en febrero.
    expect((await usar(febrero, AHORROS)).status).toBe(403);
  });

  it("si la página no llamó a «usar», guardar gasta la gratis; después, otra cuenta pide Pro", async () => {
    const db = d1();
    const m = await montar({ ahoraMs: ENERO, db, sembrar });
    expect((await aplicar(m, AHORROS, "2026-12-01")).status).toBe(200);
    expect(filas(db)).toEqual([{ user_id: m.ana.id.toLowerCase(), month_key: "2027-01", used_key: `${AHORROS}|2026-12-01` }]);
    expect((await analizar(m, VISA)).status).toBe(403);
  });

  it("dos pestañas a la vez: solo una se queda con la gratis", async () => {
    const db = d1();
    const m = await montar({ ahoraMs: ENERO, db, sembrar });
    const [a, b] = await Promise.all([usar(m, AHORROS), usar(m, VISA)]);
    expect([a.status, b.status].sort()).toEqual([200, 403]);
    expect(filas(db)).toHaveLength(1);
  });
});

describe("con Yala Pro: sin límite", () => {
  it("concilia todas las cuentas y no deja fila en la D1", async () => {
    const db = d1();
    const m = await montar({ ahoraMs: ENERO, db, sembrar });
    db.derecho(m.ana.id.toLowerCase(), "com.yala.pro.yearly", ENERO + 30 * 86_400_000);
    for (const cuenta of [AHORROS, VISA]) {
      const a = await analizar(m, cuenta);
      expect(a.status).toBe(200);
      expect((await cuerpo(a)).cupo.acceso).toBe("pro");
      expect(await (await usar(m, cuenta)).json()).toEqual({ cupo: { acceso: "pro", vuelve: "2027-02-01" } });
      expect((await aplicar(m, cuenta)).status).toBe(200);
    }
    expect(filas(db)).toEqual([]);
  });

  it("un Pro vencido vuelve a la gratis del mes", async () => {
    const db = d1();
    const m = await montar({ ahoraMs: ENERO, db, sembrar });
    db.derecho(m.ana.id.toLowerCase(), "com.yala.pro.monthly", ENERO - 1);
    expect((await cuerpo(await usar(m, AHORROS))).cupo.acceso).toBe("esta");
    expect((await analizar(m, VISA)).status).toBe(403);
  });
});

describe("sin la migración 0011 no se rompe nada", () => {
  it("no se puede contar: se deja conciliar como antes, todas las veces", async () => {
    const m = await montar({ ahoraMs: ENERO, db: d1(false), sembrar });
    for (const cuenta of [AHORROS, VISA, AHORROS]) {
      const a = await analizar(m, cuenta);
      expect(a.status).toBe(200);
      expect((await cuerpo(a)).cupo.acceso).toBe("sin_conteo");
      expect((await cuerpo(await usar(m, cuenta))).cupo.acceso).toBe("sin_conteo");
      expect((await aplicar(m, cuenta)).status).toBe(200);
    }
  });
});

describe("usar: lo que no vale", () => {
  it("sin período, con una cuenta que no es suya o de sistema", async () => {
    const m = await montar({ ahoraMs: ENERO, db: d1(), sembrar });
    expect((await post(m.browser, "/api/conciliador/usar", { cuenta: AHORROS })).status).toBe(400);
    expect((await post(m.browser, "/api/conciliador/usar", { cuenta: "nada", periodo: "2026-12-01" })).status).toBe(400);
    expect((await usar(m, "ffffffff-0000-4000-8000-000000000009")).status).toBe(404);
  });
});
