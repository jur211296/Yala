/**
 * Una compra en cuotas que la conciliación dejó en la Bandeja entra con sus cuotas al aprobarla desde la web (YAL-747), y
 * la fila lo avisa. El iPhone guarda las cuotas en la última línea de la evidencia (`CuotasDelBorrador`).
 */
import { describe, expect, it } from "vitest";
import { TEXTOS } from "../../src/client/i18n/areas/bandeja";
import type { Bandeja } from "../../src/worker/lecturas/bandeja";
import { cuotasDe } from "../../src/worker/lecturas/bandeja";
import type { FakeSupabase, TestUser } from "../fakes";
import { montar, plano, post } from "../lote-web-conciliador-cuentas-grupos/montaje";

const TARJETA = "aaaaaaaa-0000-4000-8000-000000000001";
const DEBITO = "aaaaaaaa-0000-4000-8000-000000000002";
const CATEGORIA = "bbbbbbbb-0000-4000-8000-000000000001";
const SUB = "cccccccc-0000-4000-8000-000000000001";
const EN_CUOTAS = "dddddddd-0000-4000-8000-000000000001";
const SIN_INTERES = "dddddddd-0000-4000-8000-000000000002";
const DE_UNA_VEZ = "dddddddd-0000-4000-8000-000000000003";
/** La misma línea en un borrador que no es del estado de cuenta: ahí la evidencia dice de dónde vino, no cuotas. */
const OTRO_ORIGEN = "dddddddd-0000-4000-8000-000000000004";
const EN_DEBITO = "dddddddd-0000-4000-8000-000000000005";
const AHORA = Date.parse("2027-01-15T15:00:00Z");

function sembrar(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("user_preferences", ana, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  sb.seed("accounts", ana, [
    { sync_id: TARJETA, name: "Visa", currency_code: "PEN", type: "Tarjeta de crédito", is_archived: false },
    { sync_id: DEBITO, name: "BCP", currency_code: "PEN", type: "Cuenta corriente", is_archived: false },
  ]);
  sb.seed("categories", ana, [{ sync_id: CATEGORIA, name: "Casa", is_income: false }]);
  sb.seed("subcategories", ana, [{ sync_id: SUB, name: "Tecnología", category_ref: CATEGORIA, is_system: false, is_default_seed: true }]);
  const borrador = (o: Record<string, unknown>) => ({
    status_raw: "pending",
    note: "Electro Andina",
    amount: -1200,
    date: "2027-01-10T17:00:00.000Z",
    created_at: "2027-01-14T15:00:00.000Z",
    needs_user_input: [],
    source_type_raw: "bankStatement",
    evidence: null,
    account_ref: TARJETA,
    subcategory_ref: SUB,
    ...o,
  });
  sb.seed("inbox_drafts", ana, [
    borrador({ sync_id: EN_CUOTAS, evidence: "ELECTRO ANDINA\ncuotas:12:0.349:2027-02-10" }),
    borrador({ sync_id: SIN_INTERES, evidence: "ELECTRO ANDINA\ncuotas:6:0.0:2027-02-10" }),
    borrador({ sync_id: DE_UNA_VEZ, evidence: "ELECTRO ANDINA" }),
    borrador({ sync_id: OTRO_ORIGEN, source_type_raw: "automation", evidence: "X\ncuotas:12:0.349:2027-02-10" }),
    borrador({ sync_id: EN_DEBITO, account_ref: DEBITO, evidence: "ELECTRO ANDINA\ncuotas:12:0.349:2027-02-10" }),
  ]);
}

const montarBandeja = () => montar({ ahoraMs: AHORA, sembrar });

async function aprobar(id: string, cambios: Record<string, unknown> = {}): Promise<Record<string, unknown>> {
  const { browser, llamadas } = await montarBandeja();
  const res = await post(browser, "/api/bandeja/aprobar", { id, tipo: "gasto", importe: 1200, cuenta: TARJETA, subcategoria: SUB, fecha: "2027-01-10", ...cambios });
  expect(res.status).toBe(200);
  const registro = llamadas.find((l) => l.fn === "web_approve_inbox_draft");
  return plano(registro?.args.p_tx_fields);
}

describe("aprobar en la web una compra en cuotas de la conciliación", () => {
  it("entra con sus cuotas, su TEA y el primer pago exacto del banco, en la zona de la persona", async () => {
    const tx = await aprobar(EN_CUOTAS);
    expect(Number(tx.installment_count)).toBe(12);
    expect(Number(tx.installment_annual_rate)).toBeCloseTo(0.349, 8);
    expect(Date.parse(String(tx.installment_first_due_date))).toBe(Date.parse("2027-02-10T05:00:00Z"));
    expect(Number(tx.amount)).toBe(-1200);
  });

  it("sin intereses, la TEA va vacía, como la guarda el iPhone", async () => {
    const tx = await aprobar(SIN_INTERES);
    expect(Number(tx.installment_count)).toBe(6);
    expect(tx.installment_annual_rate ?? null).toBeNull();
  });

  it("no inventa cuotas: de una vez, de otro origen, o si la cuenta elegida no es una tarjeta", async () => {
    expect(await aprobar(DE_UNA_VEZ)).not.toHaveProperty("installment_count");
    expect(await aprobar(OTRO_ORIGEN)).not.toHaveProperty("installment_count");
    expect(await aprobar(EN_CUOTAS, { cuenta: DEBITO })).not.toHaveProperty("installment_count");
  });

  it("si la cuenta se corrige a la tarjeta al aprobar, las cuotas entran", async () => {
    expect(Number((await aprobar(EN_DEBITO)).installment_count)).toBe(12);
  });
});

describe("la fila de la Bandeja avisa de las cuotas", () => {
  it("dice cuántas son, y no enseña la línea con la que viajan", async () => {
    const { browser } = await montarBandeja();
    const res = await browser.request("/api/bandeja");
    expect(res.status).toBe(200);
    const { pendientes } = (await res.json()) as Bandeja;
    const cuotas = Object.fromEntries(pendientes.map((b) => [b.sync_id, b.cuotas]));
    expect(cuotas).toEqual({ [EN_CUOTAS]: 12, [SIN_INTERES]: 6, [DE_UNA_VEZ]: null, [OTRO_ORIGEN]: null, [EN_DEBITO]: null });
    expect(pendientes.find((b) => b.sync_id === EN_CUOTAS)?.evidence).toBe("ELECTRO ANDINA");
  });

  it("tiene su texto en los 16 idiomas", () => {
    const textos = Object.values(TEXTOS);
    expect(textos).toHaveLength(16);
    for (const t of textos) expect(t.enCuotas(12)).toContain("12");
  });
});

describe("leer la línea de las cuotas", () => {
  it("vale solo si está entera y es la última", () => {
    expect(cuotasDe("X\ncuotas:12:0.349:2027-02-10")).toEqual({ cuotas: 12, tea: 0.349, primerPago: "2027-02-10" });
    expect(cuotasDe("\ncuotas:2:0.0:2027-02-10")?.cuotas).toBe(2);
    for (const mala of [null, "", "X", "cuotas:1:0:2027-02-10", "cuotas:361:0:2027-02-10", "cuotas:12:-1:2027-02-10", "cuotas:12:nan:2027-02-10", "cuotas:12:0.3:2027-02-30", "cuotas:12:0.3", "cuotas:12:0.3:2027-02-10\nX"])
      expect(cuotasDe(mala)).toBeNull();
  });
});
