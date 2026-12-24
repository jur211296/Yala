/**
 * Una tarjeta apuntada en Yala después de su último corte (YAL-740): su saldo inicial ya venía en el estado de cuenta del
 * banco, así que se paga en ese corte mientras el pago siga abierto. Con el pago ya pasado va como gastado desde el corte. Son
 * los casos de `TarjetaCreadaAMitadDeCicloTests` de la app, y la lectura entera con el servidor de mentira.
 */
import { describe, expect, it } from "vitest";
import type { DetalleDeCuenta } from "../../src/worker/lecturas/cuentas";
import { cicloDe, estadoDeCuenta, estadoDelPago, type Asiento } from "../../src/worker/lecturas/tarjeta";
import { world } from "../fakes";

describe("la regla, como en la app", () => {
  /** Debes 4,000 (o parte de ellos en cuotas) y apuntas la tarjeta el día `apuntada`; el saldo inicial queda el 1 de diciembre. */
  const leer = (apuntada: string, corte: number, pago: number, enCuotas: boolean, dia = "2026-12-01", hoy = apuntada) => {
    const ciclo = cicloDe(corte, pago, hoy)!;
    const base = { dia, ajuste: true, apuntada };
    // 3,600 en 6 cuotas de 600, la próxima el 5 de diciembre.
    const asientos: Asiento[] = enCuotas
      ? [{ ...base, importe: -400 }, { ...base, importe: -3600, cuotas: { monto: 3600, cuotas: 6, tea: 0, primerPago: "2026-12-05" } }]
      : [{ ...base, importe: -4000 }];
    const e = estadoDeCuenta(asientos, ciclo, hoy);
    expect(e.deuda).toBe(4000);
    expect(e.facturado + e.proximo_corte + e.en_cuotas).toBeCloseTo(4000, 5);
    return { ...e, pago: estadoDelPago([e.facturado], ciclo, hoy) };
  };

  it.each([false, true])("corte 20, pago 5, creada el 3 o el mismo día del pago: ya está facturado (en cuotas: %s)", (c) => {
    for (const creada of ["2026-12-03", "2026-12-05"]) {
      expect(leer(creada, 20, 5, c)).toMatchObject({ facturado: c ? 1000 : 4000, proximo_corte: 0, pago: "por_pagar" });
    }
  });

  it.each([false, true])("con el pago ya pasado va al próximo corte y nunca dice «Venció» (en cuotas: %s)", (c) => {
    expect(leer("2026-12-03", 10, 28, c)).toMatchObject({ facturado: 0, pago: "nada" });
    expect(leer("2026-12-08", 20, 5, c)).toMatchObject({ facturado: 0, pago: "nada" });
  });

  it.each([false, true])("un saldo inicial anterior al corte no cambia (en cuotas: %s)", (c) => {
    expect(leer("2026-12-08", 20, 5, c, "2026-11-01")).toMatchObject({ facturado: c ? 1000 : 4000, pago: "vencido" });
  });

  it("sin saber cuándo se apuntó, o si es una compra, manda la fecha", () => {
    const ciclo = cicloDe(20, 5, "2026-12-03")!;
    expect(estadoDeCuenta([{ dia: "2026-12-01", importe: -4000, ajuste: true }], ciclo, "2026-12-03")).toMatchObject({ facturado: 0, proximo_corte: 4000 });
  });
});

describe("/api/cuentas/detalle", () => {
  const id = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
  const visa = id(1);
  const tx = (n: number, importe: number, dia: string, creado: string, o: object = {}) => ({
    sync_id: id(n), date: `${dia}T15:00:00Z`, local_day: dia, created_at: creado, amount: importe, currency_code: "PEN", note: null, category_ref: null, subcategory_ref: null,
    account_ref: visa, tag_refs: null, amount_in_preferred_currency: importe, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null,
    scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, installment_count: null,
    installment_annual_rate: null, installment_first_due_date: null, ...o,
  });
  /** Hoy es 15 de enero de 2027 en Lima: con corte 10 y pago 5, el pago abierto es el del 5 de febrero. */
  const linea = async (txs: Record<string, unknown>[], romper = false) => {
    const m = await world();
    const ana = m.supabase.addUser({ email: "ana@yala.test" });
    m.supabase.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
    m.supabase.seed("accounts", ana, [{
      sync_id: visa, name: "Visa", currency_code: "PEN", type: "Tarjeta de crédito", color_hex: "#111111", icon_name: "creditcard.fill", is_archived: false,
      exclude_from_statistics: false, is_system_account: false, sort_order: 0, parent_account_id: null, credit_card_statement_day: 10, credit_card_payment_day: 5,
    }]);
    m.supabase.seed("tx_items", ana, txs);
    if (romper) {
      const { tables, calls } = m.supabase;
      const get = tables.get.bind(tables);
      tables.get = (tabla) => {
        if (calls.at(-1)!.search.includes("select=sync_id%2Ccreated_at&") || calls.at(-1)!.search.includes("select=sync_id,created_at&")) throw new Error("400");
        return get(tabla);
      };
    }
    await m.socialLogin(ana);
    const r = await m.browser.request(`/api/cuentas/detalle?id=${visa}&periodo=mes`);
    return ((await r.json()) as DetalleDeCuenta).tarjeta;
  };
  const inicial = { balance_adjustment_type: "initial_balance" };

  it("el saldo inicial apuntado después del corte sale en «Pagas en el corte»", async () => {
    // Apuntada el 14 a las 23:00 de Lima, que en UTC ya es 15.
    const t = await linea([tx(2, -4000, "2027-01-12", "2027-01-15T04:00:00Z", inicial), tx(3, -50, "2027-01-13", "2027-01-13T15:00:00Z")]);
    expect(t).toMatchObject({ tipo: "estado", pago: "por_pagar", lineas: [{ facturado: 4000, proximo_corte: 50, deuda: 4050 }] });
  });

  it("lo pasado a cuotas días después cuenta como el saldo del que sale, y un ajuste normal no", async () => {
    const t = await linea([
      tx(2, -400, "2027-01-12", "2027-01-12T15:00:00Z", inicial),
      tx(3, -3600, "2027-01-12", "2027-01-15T15:00:00Z", { balance_adjustment_type: "adjustment", installment_count: 6, installment_first_due_date: "2027-02-05T05:00:00Z" }),
      tx(4, -50, "2027-01-13", "2027-01-13T15:00:00Z", { balance_adjustment_type: "adjustment" }),
    ]);
    expect(t).toMatchObject({ lineas: [{ facturado: 1000, proximo_corte: 50, en_cuotas: 3000, deuda: 4050 }] });
  });

  it("si esa lectura falla lo dice, en vez de dar otra cifra", async () => {
    expect(await linea([tx(2, -4000, "2027-01-12", "2027-01-15T04:00:00Z", inicial)], true)).toEqual({ tipo: "fallo" });
  });
});
