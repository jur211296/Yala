/**
 * Capability-set por versión del manifest (`since`) — OFFLINE, contra el manifest real.
 *
 * Por qué existe. `accounts.parent_account_id` (tarjeta con varias divisas, 2026-10-18) es la primera columna
 * personal añadida después del lanzamiento. Hasta ese día `v1` —lo que manda todo iOS hasta 2.1— era el set
 * COMPLETO, y el Merkle serializa un NULL como `key:null`: con la columna en el manifest, la hoja de cada cuenta
 * del servidor la llevaría y la del teléfono 2.1 no ⇒ la tabla `accounts` divergente para siempre en cada teléfono
 * viejo. Estos casos fijan que `v1` sigue siendo exactamente lo de antes y que `v2` añade la columna nueva.
 *
 * Desde el 2026-10-21 (UX 2.2 · L18-8) hay una v3: `cashflow_lines.amount_changes_raw`, los cambios de monto «desde
 * este mes» de una línea del flujo de caja. `v2` es entonces todo menos esa columna, y `v3` el set completo.
 *
 * Desde el 2026-10-25 (card da5d) hay una v4: `favorite_payments.destination_account_ref`, el destino de un favorito de
 * transferencia. `v3` es todo menos esa columna, y `v4` el set completo.
 *
 * Desde el 2026-10-27 (card nmtk) hay una v5: `accounts.credit_card_statement_day` y
 * `accounts.credit_card_reminder_days_before`, el día de corte de una tarjeta y los días de antelación de su aviso. `v4`
 * es todo menos esas dos, y `v5` el set completo.
 *
 * Desde el 2026-11-01 (Grupos B, card 1) hay una v6: `tx_items.split_lines_raw`, la receta de tu parte de un gasto de
 * grupo en líneas. `v5` es todo menos esa columna.
 * Desde el 2026-11-20 hay una v7: `scheduled_payments.custom_logo_ref`, la referencia de la foto del logo propio de un
 * pago planificado. `v6` es todo menos esa columna.
 * Desde el 2026-11-20 (tarde) hay una v8: las cuatro columnas de los límites del flujo de caja atados a varios pagos
 * planificados y en otra moneda (`cashflow_lines.scheduled_payment_ids_raw`, `limit_extra_amount`, `limit_currency_code`,
 * `limit_foreign_amount`). `v7` es todo menos esas cuatro, y `v8` el set completo.
 * Desde el 2026-12-04 hay una v12: `tx_items.subcategory_from_group_id`, la categoría que el grupo le puso a tu registro
 * de un gasto de grupo (la sigue solo si no la tocaste). `v11` es todo menos esa columna.
 * Desde el 2026-12-05 hay una v13: `inbox_drafts.chosen_group_id`, el grupo elegido de un borrador de la Bandeja dejado
 * para después. `v12` es todo menos esa columna.
 * Desde el 2026-12-06 hay una v14: `scheduled_payments.brand_logo_id`, el logo del catálogo elegido a mano en un pago
 * planificado (o «Sin logo»). `v13` es todo menos esa columna.
 * Desde el 2026-12-10 hay una v15: `budgets.limit_rule` y `budgets.limit_rule_percent`, la regla del límite de un
 * presupuesto (fijo, según lo que ganas o según lo que gastas). NULL = fijo y 0.
 * Desde el 2026-12-10 hay una v16: la compra en cuotas con tarjeta (`tx_items.installment_count`,
 * `installment_annual_rate`, `installment_first_due_date`) y el préstamo del banco (`scheduled_payments.loan_principal`,
 * `loan_annual_rate`, `loan_installment_count`, `loan_first_due_date`). `v14` es todo menos esas nueve columnas (las dos de la v15 y las siete de la v16).
 * Desde el 2026-12-10 (Metas 2.4) hay una v17, y es la primera que estrena una TABLA: `savings_goals` entera (`since` de la
 * entidad), más `accounts.annual_yield_rate`, `accounts.term_deposit_maturity` y `tx_items.meta_ref`. Un cliente v16 no
 * recibe ni hashea ninguna fila de `savings_goals`: con la tabla en su Merkle, la raíz de cada teléfono v16 divergiría.
 * Desde el 2026-12-11 hay una v18: la venta en cuotas (`scheduled_payments.sale_total`, `sale_installment_count`,
 * `sale_first_due_date`, `sale_counts_as`, `sale_person_zone_id`), cinco columnas con `since: 18`.
 * Desde el 2026-12-31 hay una v20: `tx_items.refund_bag_id`, la unión entre un gasto y sus devoluciones. Sus casos, con una
 * app anterior y una nueva por las rutas del Worker, en `devoluciones-e-nube/`.
 * Y una v21: `inbox_drafts.ai_suggestion_raw`, lo que propuso Yala IA en un pendiente. `v20` es todo menos esa columna.
 */
import { afterEach, describe, expect, it, vi } from "vitest";
import type { Env } from "../src/env";
import { canonRowC1, merkleColumns } from "../src/sync/canon";
import {
  MANIFEST_VERSION,
  SYNCABLE_ENTITIES,
  columnsUpTo,
  entitiesFor,
  entitiesUpTo,
  manifest,
  projectRowToDelta,
  resolveCapabilitySet,
  validateUpsertShape,
} from "../src/sync/manifest";

const SUB = "11111111-2222-3333-4444-555555555555";
const VALID = "valid-user-jwt";

vi.mock("../src/sync/userauth", async (importOriginal) => {
  const actual = await importOriginal<typeof import("../src/sync/userauth")>();
  return {
    ...actual,
    verifyUserToken: vi.fn(async (_env: Env, token: string) => (token === VALID ? { sub: SUB, token } : null)),
  };
});

const { default: app } = await import("../src/index");

const HLC = "2026-10-18T12:00:00.000Z-0001-00000000000000aa";

/** Las 14 columnas de `savings_goals` (Metas 2.4, v17), todas con `since: 17`. */
const SAVINGS_GOALS_COLUMNS = [
  "account_ids_raw", "color_hex", "completed_at", "created_at", "currency_code", "icon_name", "initial_allocations_raw",
  "is_archived", "monthly_amount", "movements_raw", "name", "sort_order", "target_amount", "target_date",
];

/** Las 12 columnas de `accounts` que existían antes de `parent_account_id` (I5). */
const ACCOUNTS_V1 = [
  "name",
  "currency_code",
  "color_hex",
  "icon_name",
  "type",
  "account_number",
  "adjustment_mode",
  "exclude_from_statistics",
  "is_archived",
  "is_system_account",
  "credit_card_payment_reminder",
  "credit_card_payment_day",
];

const ACCOUNT_ROW = {
  sync_id: "8c1e2f0a-1111-4222-8333-944455556666",
  name: "Visa BCP",
  currency_code: "USD",
  color_hex: "#6366F1",
  icon_name: "creditcard",
  type: "creditCard",
  account_number: null,
  adjustment_mode: "manual",
  exclude_from_statistics: false,
  is_archived: false,
  is_system_account: false,
  credit_card_payment_reminder: false,
  credit_card_payment_day: 5,
  parent_account_id: null,
};

describe("capability-set por versión del manifest", () => {
  it("el Worker anuncia la versión 21, y ninguna columna ni tabla es posterior a ella", () => {
    expect(MANIFEST_VERSION).toBe(21);
    for (const spec of Object.values(manifest.entities) as Array<{ since?: number }>) {
      expect(spec.since ?? 1).toBeLessThanOrEqual(MANIFEST_VERSION);
    }
    for (const spec of Object.values(manifest.entities)) {
      for (const c of Object.values(spec.columns) as Array<{ since?: number }>) {
        expect(c.since ?? 1).toBeLessThanOrEqual(MANIFEST_VERSION);
      }
    }
  });

  it("las columnas posteriores: parent_account_id (2), amount_changes_raw (3), destination_account_ref (4) las dos de la tarjeta (5), la receta de líneas (6), el logo propio (7), los límites del flujo de caja (8), las reglas de captura (9), el límite de la tarjeta (10), lo que la Bandeja unió (11), la categoría que puso el grupo (12), el grupo elegido en la Bandeja (13), el logo del catálogo de un pago (14), la regla del límite de un presupuesto (15), las cuotas y los préstamos del banco (16) las metas (17), las ventas en cuotas (18), las cuotas adelantadas (19) y la unión de un gasto con sus devoluciones (20)", () => {
    const later: string[] = [];
    for (const [entity, spec] of Object.entries(manifest.entities)) {
      for (const [col, c] of Object.entries(spec.columns) as Array<[string, { since?: number }]>) {
        if ((c.since ?? 1) > 1) later.push(`${entity}.${col}@${c.since}`);
      }
    }
    expect(later.sort()).toEqual([
      "accounts.annual_yield_rate@17",
      "accounts.capture_rules_raw@9",
      "accounts.credit_card_reminder_days_before@5",
      "accounts.credit_card_statement_day@5",
      "accounts.credit_limit@10",
      "accounts.parent_account_id@2",
      "accounts.term_deposit_maturity@17",
      "budgets.limit_rule@15",
      "budgets.limit_rule_percent@15",
      "cashflow_lines.amount_changes_raw@3",
      "cashflow_lines.limit_currency_code@8",
      "cashflow_lines.limit_extra_amount@8",
      "cashflow_lines.limit_foreign_amount@8",
      "cashflow_lines.scheduled_payment_ids_raw@8",
      "favorite_payments.destination_account_ref@4",
      "inbox_drafts.ai_suggestion_raw@21",
      "inbox_drafts.chosen_group_id@13",
      "inbox_drafts.join_record_raw@11",
      ...SAVINGS_GOALS_COLUMNS.map((c) => `savings_goals.${c}@17`),
      "scheduled_payments.brand_logo_id@14",
      "scheduled_payments.custom_logo_ref@7",
      "scheduled_payments.loan_annual_rate@16",
      "scheduled_payments.loan_first_due_date@16",
      "scheduled_payments.loan_installment_count@16",
      "scheduled_payments.loan_principal@16",
      "scheduled_payments.sale_counts_as@18",
      "scheduled_payments.sale_first_due_date@18",
      "scheduled_payments.sale_installment_count@18",
      "scheduled_payments.sale_person_zone_id@18",
      "scheduled_payments.sale_total@18",
      "tx_items.installment_annual_rate@16",
      "tx_items.installment_count@16",
      "tx_items.installment_first_due_date@16",
      "tx_items.installment_prepaid_count@19",
      "tx_items.meta_ref@17",
      "tx_items.refund_bag_id@20",
      "tx_items.split_lines_raw@6",
      "tx_items.subcategory_from_group_id@12",
    ]);
  });

  it("v1 = exactamente las columnas de antes en accounts; cashflow_lines, favoritos y tx_items sin las suyas; el resto, enteras", () => {
    const cap = resolveCapabilitySet("v1");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.accounts ?? [])].sort()).toEqual([...ACCOUNTS_V1].sort());
    expect([...(cap.columns!.cashflow_lines ?? [])]).not.toContain("amount_changes_raw");
    expect([...(cap.columns!.favorite_payments ?? [])]).not.toContain("destination_account_ref");
    expect([...(cap.columns!.tx_items ?? [])]).not.toContain("split_lines_raw");
    expect([...(cap.columns!.tx_items ?? [])]).not.toContain("subcategory_from_group_id");
    expect([...(cap.columns!.scheduled_payments ?? [])]).not.toContain("custom_logo_ref");
    expect([...(cap.columns!.scheduled_payments ?? [])]).not.toContain("brand_logo_id");
    expect([...(cap.columns!.inbox_drafts ?? [])]).not.toContain("join_record_raw");
    expect([...(cap.columns!.inbox_drafts ?? [])]).not.toContain("chosen_group_id");
    expect([...(cap.columns!.inbox_drafts ?? [])]).not.toContain("ai_suggestion_raw");
    expect([...(cap.columns!.budgets ?? [])]).not.toContain("limit_rule");
    expect([...(cap.columns!.budgets ?? [])]).not.toContain("limit_rule_percent");
    // La tabla de las metas (v17) no existe para un v1: ni columnas ni entidad.
    expect([...(cap.columns!.savings_goals ?? [])]).toEqual([]);
    expect(cap.entities?.has("savings_goals")).toBe(false);
    const later = new Set(["accounts", "cashflow_lines", "favorite_payments", "tx_items", "scheduled_payments", "inbox_drafts",
      "budgets", "savings_goals"]);
    for (const [entity, spec] of Object.entries(manifest.entities)) {
      if (later.has(entity)) continue;
      expect([...(cap.columns![entity] ?? [])].sort()).toEqual(Object.keys(spec.columns).sort());
    }
  });

  it("v2 = todo menos amount_changes_raw: el enlace de tarjeta sí, los cambios del flujo de caja no", () => {
    const cap = resolveCapabilitySet("v2");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.accounts ?? [])]).toContain("parent_account_id");
    const lines = [...(cap.columns!.cashflow_lines ?? [])];
    expect(lines).not.toContain("amount_changes_raw");
    // Sin amount_changes_raw (v3) ni las cuatro de los límites (v8): solo las columnas de la v1 y la v2.
    expect(lines.sort()).toEqual(
      (Object.entries(manifest.entities.cashflow_lines.columns) as Array<[string, { since?: number }]>)
        .filter(([, c]) => (c.since ?? 1) <= 2).map(([col]) => col).sort(),
    );
  });

  it("v3 = todo menos destination_account_ref: los cambios del flujo de caja sí, el destino del favorito no", () => {
    const cap = resolveCapabilitySet("v3");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.cashflow_lines ?? [])]).toContain("amount_changes_raw");
    const favorites = [...(cap.columns!.favorite_payments ?? [])];
    expect(favorites).not.toContain("destination_account_ref");
    expect(favorites.sort()).toEqual(
      Object.keys(manifest.entities.favorite_payments.columns).filter((c) => c !== "destination_account_ref").sort(),
    );
  });

  it("v4 = todo menos las dos columnas de la tarjeta: el destino del favorito sí", () => {
    const cap = resolveCapabilitySet("v4");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.favorite_payments ?? [])]).toContain("destination_account_ref");
    const accounts = [...(cap.columns!.accounts ?? [])];
    expect(accounts).toContain("parent_account_id");
    expect(accounts.sort()).toEqual(
      Object.keys(manifest.entities.accounts.columns)
        .filter((c) => c !== "credit_card_statement_day" && c !== "credit_card_reminder_days_before"
          && c !== "capture_rules_raw" && c !== "credit_limit"
          && c !== "annual_yield_rate" && c !== "term_deposit_maturity")
        .sort(),
    );
  });

  it("v5 = todo menos la receta de líneas: las columnas de la tarjeta sí", () => {
    const cap = resolveCapabilitySet("v5");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.accounts ?? [])]).toContain("credit_card_statement_day");
    const tx = [...(cap.columns!.tx_items ?? [])];
    expect(tx).not.toContain("split_lines_raw");
    expect(tx.sort()).toEqual(
      Object.keys(manifest.entities.tx_items.columns)
        .filter((c) => c !== "split_lines_raw" && c !== "subcategory_from_group_id" && !c.startsWith("installment_")
          && c !== "meta_ref" && c !== "refund_bag_id").sort(),
    );
  });

  it("v6 = todo menos el logo propio (y el del catálogo, v14): la receta de líneas sí", () => {
    const cap = resolveCapabilitySet("v6");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.tx_items ?? [])]).toContain("split_lines_raw");
    const payments = [...(cap.columns!.scheduled_payments ?? [])];
    expect(payments).not.toContain("custom_logo_ref");
    expect(payments).not.toContain("brand_logo_id");
    expect(payments.sort()).toEqual(
      Object.keys(manifest.entities.scheduled_payments.columns)
        .filter((c) => c !== "custom_logo_ref" && c !== "brand_logo_id" && !c.startsWith("loan_") && !c.startsWith("sale_"))
        .sort(),
    );
  });

  it("el pull de v6 no baja la referencia del logo propio ni su unidad; el de v7 sí", () => {
    const row = { sync_id: "6b2c3d4e-2222-4333-8444-a55566667777", name: "Colegio", custom_logo_ref: "0f5e8a1c-1d2e-4f30-8a4b-5c6d7e8f9a0b.jpg" };
    const stored = { name: HLC, custom_logo_ref: HLC };
    const v6 = projectRowToDelta("scheduled_payments", row, stored, resolveCapabilitySet("v6"));
    expect(v6.fields).not.toHaveProperty("custom_logo_ref");
    expect(v6.field_hlcs).not.toHaveProperty("custom_logo_ref");
    expect(v6.fields.name).toBe("Colegio");
    const v7 = projectRowToDelta("scheduled_payments", row, stored, resolveCapabilitySet("v7"));
    expect(v7.fields.custom_logo_ref).toBe(row.custom_logo_ref);
    expect(v7.field_hlcs.custom_logo_ref).toBe(HLC);
  });

  it("el Merkle de v6 no hashea el logo propio; el de v7 sí (como null en un pago sin foto)", () => {
    const row = { sync_id: "6b2c3d4e-2222-4333-8444-a55566667777", name: "Alquiler", custom_logo_ref: null };
    const v6 = merkleColumns("scheduled_payments", resolveCapabilitySet("v6"));
    expect(v6).not.toContain("custom_logo_ref");
    expect(canonRowC1("scheduled_payments", row, v6)).not.toContain("custom_logo_ref");
    const v7 = merkleColumns("scheduled_payments", resolveCapabilitySet("v7"));
    expect(v7).toContain("custom_logo_ref");
    expect(canonRowC1("scheduled_payments", row, v7)).toContain('"custom_logo_ref":null');
  });

  it("un push con la referencia del logo propio tiene forma válida (columna safe), también al quitarla", () => {
    expect(validateUpsertShape("scheduled_payments", { custom_logo_ref: "a.jpg" }, { custom_logo_ref: HLC })).toBeNull();
    expect(validateUpsertShape("scheduled_payments", { custom_logo_ref: null }, { custom_logo_ref: HLC })).toBeNull();
  });

  it("v7 = todo menos las cuatro de los límites del flujo de caja: el logo propio sí", () => {
    const cap = resolveCapabilitySet("v7");
    expect(cap.columns).toBeDefined();
    expect([...(cap.columns!.scheduled_payments ?? [])]).toContain("custom_logo_ref");
    const lines = [...(cap.columns!.cashflow_lines ?? [])];
    const v8 = ["scheduled_payment_ids_raw", "limit_extra_amount", "limit_currency_code", "limit_foreign_amount"];
    for (const col of v8) expect(lines).not.toContain(col);
    expect(lines).toContain("amount_changes_raw");
    expect(lines.sort()).toEqual(
      Object.keys(manifest.entities.cashflow_lines.columns).filter((c) => !v8.includes(c)).sort(),
    );
  });

  it("el pull de v7 no baja los pagos, el extra ni la moneda del límite; el de v8 sí", () => {
    const ids = "0a1b2c3d-1111-4222-8333-944455556666,1b2c3d4e-2222-4333-8444-a55566667777";
    const row = {
      sync_id: "7c3d4e5f-3333-4444-8555-b66677778888", name: "Suscripciones", scheduled_payment_ids_raw: ids,
      limit_extra_amount: "30.0000", limit_currency_code: "USD", limit_foreign_amount: "500.0000",
    };
    const stored = {
      name: HLC, scheduled_payment_ids_raw: HLC, limit_extra_amount: HLC, limit_currency_code: HLC,
      limit_foreign_amount: HLC,
    };
    const v7 = projectRowToDelta("cashflow_lines", row, stored, resolveCapabilitySet("v7"));
    for (const col of ["scheduled_payment_ids_raw", "limit_extra_amount", "limit_currency_code", "limit_foreign_amount"]) {
      expect(v7.fields).not.toHaveProperty(col);
      expect(v7.field_hlcs).not.toHaveProperty(col);
    }
    expect(v7.fields.name).toBe("Suscripciones");
    const v8 = projectRowToDelta("cashflow_lines", row, stored, resolveCapabilitySet("v8"));
    expect(v8.fields.scheduled_payment_ids_raw).toBe(ids);
    expect(v8.fields.limit_currency_code).toBe("USD");
    expect(v8.field_hlcs.limit_foreign_amount).toBe(HLC);
  });

  it("el Merkle de v7 no hashea las cuatro columnas; el de v8 sí (como null en una línea sin ellas)", () => {
    const row = {
      sync_id: "7c3d4e5f-3333-4444-8555-b66677778888", name: "Renta", scheduled_payment_ids_raw: null,
      limit_extra_amount: null, limit_currency_code: null, limit_foreign_amount: null,
    };
    const v7 = merkleColumns("cashflow_lines", resolveCapabilitySet("v7"));
    expect(v7).not.toContain("limit_currency_code");
    expect(canonRowC1("cashflow_lines", row, v7)).not.toContain("scheduled_payment_ids_raw");
    const v8 = merkleColumns("cashflow_lines", resolveCapabilitySet("v8"));
    expect(v8).toContain("limit_foreign_amount");
    expect(canonRowC1("cashflow_lines", row, v8)).toContain('"scheduled_payment_ids_raw":null');
  });

  it("un push con las cuatro columnas tiene forma válida (columnas safe, cada una su unidad), también al vaciarlas", () => {
    expect(validateUpsertShape("cashflow_lines", { limit_currency_code: "USD", limit_foreign_amount: "500.0000" },
      { limit_currency_code: HLC, limit_foreign_amount: HLC })).toBeNull();
    expect(validateUpsertShape("cashflow_lines", { scheduled_payment_ids_raw: null, limit_extra_amount: null },
      { scheduled_payment_ids_raw: HLC, limit_extra_amount: HLC })).toBeNull();
  });

  it("v21, vN mayor, full y ausente = set completo", () => {
    for (const raw of ["v21", "v99", "full", null]) {
      expect(resolveCapabilitySet(raw)).toEqual({});
    }
  });

  // Las reglas de captura de una cuenta (v9, 2026-11-21, parte 2 de la cuenta sola al leer).
  it("v8 no baja ni hashea las reglas de captura; v9 sí (como null en una cuenta sin reglas)", () => {
    const rules = '[{"createdAt":"2026-11-21T00:00:00Z","id":"0f5e8a1c-1d2e-4f30-8a4b-5c6d7e8f9a0b","kind":"text","mode":"allWords","value":"zip"}]';
    const row = { sync_id: "8d4e5f60-4444-4555-8666-c77788889999", name: "Zip Visa", capture_rules_raw: rules };
    const stored = { name: HLC, capture_rules_raw: HLC };
    const v8 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v8"));
    expect(v8.fields).not.toHaveProperty("capture_rules_raw");
    expect(v8.field_hlcs).not.toHaveProperty("capture_rules_raw");
    const v9 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v9"));
    expect(v9.fields.capture_rules_raw).toBe(rules);
    expect(merkleColumns("accounts", resolveCapabilitySet("v8"))).not.toContain("capture_rules_raw");
    const empty = { sync_id: row.sync_id, name: "Zip Visa", capture_rules_raw: null };
    expect(canonRowC1("accounts", empty, merkleColumns("accounts", resolveCapabilitySet("v9")))).toContain('"capture_rules_raw":null');
    expect(validateUpsertShape("accounts", { capture_rules_raw: null }, { capture_rules_raw: HLC })).toBeNull();
  });

  // La regla del límite de un presupuesto (v15, 2026-12-10, lote 4 de Presupuestos y avisos con IA 2.4).
  it("v14 no baja ni hashea la regla del límite; v15 sí (como null en un presupuesto fijo)", () => {
    const row = { sync_id: "9e5f6071-5555-4666-8777-c88899990000", name: "Comida", limit_rule: "incomePercent", limit_rule_percent: "20.0000" };
    const stored = { name: HLC, limit_rule: HLC, limit_rule_percent: HLC };
    const v14 = projectRowToDelta("budgets", row, stored, resolveCapabilitySet("v14"));
    expect(v14.fields).not.toHaveProperty("limit_rule");
    expect(v14.fields).not.toHaveProperty("limit_rule_percent");
    expect(v14.field_hlcs).not.toHaveProperty("limit_rule");
    expect(v14.field_hlcs).not.toHaveProperty("limit_rule_percent");
    expect(v14.fields.name).toBe("Comida");
    expect([...(resolveCapabilitySet("v14").columns!.scheduled_payments ?? [])]).toContain("brand_logo_id");
    const v15 = projectRowToDelta("budgets", row, stored, resolveCapabilitySet("v15"));
    expect(v15.fields.limit_rule).toBe("incomePercent");
    expect(v15.field_hlcs.limit_rule).toBe(HLC);
    expect(v15.field_hlcs.limit_rule_percent).toBe(HLC);
    expect(merkleColumns("budgets", resolveCapabilitySet("v14"))).not.toContain("limit_rule");
    expect(merkleColumns("budgets", resolveCapabilitySet("v14"))).not.toContain("limit_rule_percent");
    expect(merkleColumns("budgets", resolveCapabilitySet("v15"))).toContain("limit_rule");
    expect(merkleColumns("budgets", resolveCapabilitySet("v15"))).toContain("limit_rule_percent");
    const fixed = { ...row, limit_rule: null, limit_rule_percent: null };
    const canon = canonRowC1("budgets", fixed, merkleColumns("budgets", resolveCapabilitySet("v15")));
    expect(canon).toContain('"limit_rule":null');
    expect(canon).toContain('"limit_rule_percent":null');
  });

  it("un push con la regla del límite tiene forma válida (columnas safe, fuera del grupo budget), también al volver a fijo", () => {
    expect(manifest.coherence_groups.budget.columns).not.toContain("limit_rule");
    expect(manifest.coherence_groups.budget.columns).not.toContain("limit_rule_percent");
    expect(validateUpsertShape("budgets", { limit_rule: "incomePercent", limit_rule_percent: "20.0000" },
      { limit_rule: HLC, limit_rule_percent: HLC })).toBeNull();
    expect(validateUpsertShape("budgets", { limit_rule: null, limit_rule_percent: null },
      { limit_rule: HLC, limit_rule_percent: HLC })).toBeNull();
    expect(validateUpsertShape("budgets", { limit_rule: "typicalSpending" }, { limit_rule: HLC })).toBeNull();
  });

  // La compra en cuotas con tarjeta y el préstamo del banco (v16, 2026-12-10).
  it("v14 no baja ni hashea las cuotas ni el préstamo; v16 sí (como null en un gasto o un pago normal)", () => {
    const tx = { sync_id: "9e5f6a70-5555-4666-8777-c88899990000", note: "Celular", installment_count: 10,
      installment_annual_rate: "0.00000000", installment_first_due_date: "2026-11-05T05:00:00.000Z" };
    const txStored = { note: HLC, installment_count: HLC, installment_annual_rate: HLC, installment_first_due_date: HLC };
    const v14 = projectRowToDelta("tx_items", tx, txStored, resolveCapabilitySet("v14"));
    for (const col of ["installment_count", "installment_annual_rate", "installment_first_due_date"]) {
      expect(v14.fields).not.toHaveProperty(col);
      expect(v14.field_hlcs).not.toHaveProperty(col);
      expect(merkleColumns("tx_items", resolveCapabilitySet("v14"))).not.toContain(col);
      expect(merkleColumns("tx_items", resolveCapabilitySet("v16"))).toContain(col);
    }
    expect(v14.fields.note).toBe("Celular");
    const v16 = projectRowToDelta("tx_items", tx, txStored, resolveCapabilitySet("v16"));
    expect(v16.fields.installment_count).toBe(10);
    expect(v16.field_hlcs.installment_first_due_date).toBe(HLC);
    const plain = { ...tx, installment_count: null, installment_annual_rate: null, installment_first_due_date: null };
    expect(canonRowC1("tx_items", plain, merkleColumns("tx_items", resolveCapabilitySet("v16")))).toContain('"installment_count":null');

    const loan = { sync_id: "0f6a7b80-6666-4777-8888-d9990000aaaa", name: "Préstamo BCP", loan_principal: "10000.0000",
      loan_annual_rate: "0.18500000", loan_installment_count: 24, loan_first_due_date: "2026-01-15T05:00:00.000Z" };
    const loanStored = { name: HLC, loan_principal: HLC, loan_annual_rate: HLC, loan_installment_count: HLC, loan_first_due_date: HLC };
    const p14 = projectRowToDelta("scheduled_payments", loan, loanStored, resolveCapabilitySet("v14"));
    for (const col of ["loan_principal", "loan_annual_rate", "loan_installment_count", "loan_first_due_date"]) {
      expect(p14.fields).not.toHaveProperty(col);
      expect(merkleColumns("scheduled_payments", resolveCapabilitySet("v14"))).not.toContain(col);
      expect(merkleColumns("scheduled_payments", resolveCapabilitySet("v16"))).toContain(col);
    }
    expect([...(resolveCapabilitySet("v14").columns!.scheduled_payments ?? [])]).toContain("brand_logo_id");
    const p16 = projectRowToDelta("scheduled_payments", loan, loanStored, resolveCapabilitySet("v16"));
    expect(p16.fields.loan_installment_count).toBe(24);
    expect(validateUpsertShape("scheduled_payments", { loan_principal: null }, { loan_principal: HLC })).toBeNull();
    expect(validateUpsertShape("tx_items", { installment_count: 6 }, { installment_count: HLC })).toBeNull();
  });

  // Las cuotas adelantadas (v19, 2026-12-18, YAL-598).
  it("v18 no baja ni hashea las cuotas adelantadas; v19 sí (como null en un gasto sin adelanto)", () => {
    const item = { sync_id: "2b8c9d01-8888-4999-8aaa-fbbb0000cccc", installment_count: 6,
      installment_prepaid_count: 2 };
    const itemStored = { installment_count: HLC, installment_prepaid_count: HLC };
    const p18 = projectRowToDelta("tx_items", item, itemStored, resolveCapabilitySet("v18"));
    expect(p18.fields).not.toHaveProperty("installment_prepaid_count");
    expect(p18.field_hlcs).not.toHaveProperty("installment_prepaid_count");
    expect(p18.fields.installment_count).toBe(6);
    expect(merkleColumns("tx_items", resolveCapabilitySet("v18"))).not.toContain("installment_prepaid_count");
    expect(merkleColumns("tx_items", resolveCapabilitySet("v19"))).toContain("installment_prepaid_count");
    const p19 = projectRowToDelta("tx_items", item, itemStored, resolveCapabilitySet("v19"));
    expect(p19.fields.installment_prepaid_count).toBe(2);
    expect(validateUpsertShape("tx_items", { installment_prepaid_count: null },
      { installment_prepaid_count: HLC })).toBeNull();
  });

  // La venta en cuotas (v18, 2026-12-11).
  it("v16 no baja ni hashea la venta en cuotas; v18 sí (como null en un pago normal)", () => {
    const sale = { sync_id: "1a7b8c90-7777-4888-8999-eaaa0000bbbb", name: "iPhone 13", sale_total: "1800.0000",
      sale_installment_count: 6, sale_first_due_date: "2026-10-15T05:00:00.000Z", sale_counts_as: null,
      sale_person_zone_id: "SplitGroup-0000" };
    const saleStored = { name: HLC, sale_total: HLC, sale_installment_count: HLC, sale_first_due_date: HLC,
      sale_counts_as: HLC, sale_person_zone_id: HLC };
    const p16 = projectRowToDelta("scheduled_payments", sale, saleStored, resolveCapabilitySet("v16"));
    for (const col of ["sale_total", "sale_installment_count", "sale_first_due_date", "sale_counts_as", "sale_person_zone_id"]) {
      expect(p16.fields).not.toHaveProperty(col);
      expect(p16.field_hlcs).not.toHaveProperty(col);
      expect(merkleColumns("scheduled_payments", resolveCapabilitySet("v16"))).not.toContain(col);
      expect(merkleColumns("scheduled_payments", resolveCapabilitySet("v18"))).toContain(col);
    }
    expect(p16.fields.name).toBe("iPhone 13");
    expect([...(resolveCapabilitySet("v16").columns!.scheduled_payments ?? [])]).toContain("loan_principal");
    const p18 = projectRowToDelta("scheduled_payments", sale, saleStored, resolveCapabilitySet("v18"));
    expect(p18.fields.sale_installment_count).toBe(6);
    expect(p18.fields.sale_person_zone_id).toBe("SplitGroup-0000");
    expect(validateUpsertShape("scheduled_payments", { sale_total: null, sale_counts_as: "repayment" },
      { sale_total: HLC, sale_counts_as: HLC })).toBeNull();
  });

  // El logo del catálogo elegido a mano en un pago planificado (v14, 2026-12-06).
  it("v13 no baja ni hashea el logo del catálogo de un pago; v14 sí (como null en automático, también «none»)", () => {
    const row = { sync_id: "7d4e5f60-4444-4555-8666-b77788889999", name: "Netflix", brand_logo_id: "netflix", custom_logo_ref: null };
    const stored = { name: HLC, brand_logo_id: HLC };
    const v13 = projectRowToDelta("scheduled_payments", row, stored, resolveCapabilitySet("v13"));
    expect(v13.fields).not.toHaveProperty("brand_logo_id");
    expect(v13.field_hlcs).not.toHaveProperty("brand_logo_id");
    expect(v13.fields.name).toBe("Netflix");
    expect([...(resolveCapabilitySet("v13").columns!.scheduled_payments ?? [])]).toContain("custom_logo_ref");
    expect([...(resolveCapabilitySet("v13").columns!.inbox_drafts ?? [])]).toContain("chosen_group_id");
    const v14 = projectRowToDelta("scheduled_payments", row, stored, resolveCapabilitySet("v14"));
    expect(v14.fields.brand_logo_id).toBe("netflix");
    expect(v14.field_hlcs.brand_logo_id).toBe(HLC);
    expect(merkleColumns("scheduled_payments", resolveCapabilitySet("v13"))).not.toContain("brand_logo_id");
    expect(merkleColumns("scheduled_payments", resolveCapabilitySet("v14"))).toContain("brand_logo_id");
    const auto = { ...row, brand_logo_id: null };
    expect(canonRowC1("scheduled_payments", auto, merkleColumns("scheduled_payments", resolveCapabilitySet("v14")))).toContain('"brand_logo_id":null');
    expect(validateUpsertShape("scheduled_payments", { brand_logo_id: null }, { brand_logo_id: HLC })).toBeNull();
    expect(validateUpsertShape("scheduled_payments", { brand_logo_id: "none" }, { brand_logo_id: HLC })).toBeNull();
    expect(validateUpsertShape("scheduled_payments", { brand_logo_id: "netflix" }, { brand_logo_id: HLC })).toBeNull();
  });

  // El grupo elegido de un borrador de la Bandeja dejado para después (v13, 2026-12-05).
  it("v12 no baja ni hashea el grupo elegido de un borrador; v13 sí (como null en un borrador personal)", () => {
    const groupID = "3c4d5e6f-7777-4888-9999-aaaabbbbcccc";
    const row = { sync_id: "8c3d4e5f-3333-4444-8555-b66677778888", note: "Cena", chosen_group_id: groupID };
    const stored = { note: HLC, chosen_group_id: HLC };
    const v12 = projectRowToDelta("inbox_drafts", row, stored, resolveCapabilitySet("v12"));
    expect(v12.fields).not.toHaveProperty("chosen_group_id");
    expect(v12.field_hlcs).not.toHaveProperty("chosen_group_id");
    expect([...(resolveCapabilitySet("v12").columns!.inbox_drafts ?? [])]).toContain("join_record_raw");
    const v13 = projectRowToDelta("inbox_drafts", row, stored, resolveCapabilitySet("v13"));
    expect(v13.fields.chosen_group_id).toBe(groupID);
    expect(merkleColumns("inbox_drafts", resolveCapabilitySet("v12"))).not.toContain("chosen_group_id");
    expect(merkleColumns("inbox_drafts", resolveCapabilitySet("v13"))).toContain("chosen_group_id");
    const empty = { sync_id: row.sync_id, note: "Cena", chosen_group_id: null };
    expect(canonRowC1("inbox_drafts", empty, merkleColumns("inbox_drafts", resolveCapabilitySet("v13")))).toContain('"chosen_group_id":null');
    expect(validateUpsertShape("inbox_drafts", { chosen_group_id: null }, { chosen_group_id: HLC })).toBeNull();
    expect(validateUpsertShape("inbox_drafts", { chosen_group_id: groupID }, { chosen_group_id: HLC })).toBeNull();
  });

  // Lo que propuso Yala IA en un pendiente (v21, YAL-937).
  it("v20 no baja ni hashea lo que propuso Yala IA; v21 sí (como null en un pendiente sin propuesta)", () => {
    const row = { sync_id: "8c3d4e5f-3333-4444-8555-b66677778888", note: "Tambo", ai_suggestion_raw: "A-1:S-1" };
    const stored = { note: HLC, ai_suggestion_raw: HLC };
    const v20 = projectRowToDelta("inbox_drafts", row, stored, resolveCapabilitySet("v20"));
    expect(v20.fields).not.toHaveProperty("ai_suggestion_raw");
    expect(v20.field_hlcs).not.toHaveProperty("ai_suggestion_raw");
    expect([...(resolveCapabilitySet("v20").columns!.tx_items ?? [])]).toContain("refund_bag_id");
    expect(projectRowToDelta("inbox_drafts", row, stored, resolveCapabilitySet("v21")).fields.ai_suggestion_raw).toBe("A-1:S-1");
    expect(merkleColumns("inbox_drafts", resolveCapabilitySet("v20"))).not.toContain("ai_suggestion_raw");
    const empty = { sync_id: row.sync_id, note: "Tambo", ai_suggestion_raw: null };
    expect(canonRowC1("inbox_drafts", empty, merkleColumns("inbox_drafts", resolveCapabilitySet("v21")))).toContain('"ai_suggestion_raw":null');
    expect(validateUpsertShape("inbox_drafts", { ai_suggestion_raw: "A-1:S-1" }, { ai_suggestion_raw: HLC })).toBeNull();
    expect(validateUpsertShape("inbox_drafts", { ai_suggestion_raw: null }, { ai_suggestion_raw: HLC })).toBeNull();
  });

  // La categoría que el grupo le puso a tu registro (v12, 2026-12-04).
  it("v11 no baja ni hashea la categoría que puso el grupo; v12 sí (como null en un registro sin grupo)", () => {
    const fromGroup = "6A1B2C3D-1111-4222-8333-944455556666";
    const row = { sync_id: "7b2c3d4e-2222-4333-8444-a55566667777", note: "Cena", subcategory_from_group_id: fromGroup };
    const stored = { note: HLC, subcategory_from_group_id: HLC };
    const v11 = projectRowToDelta("tx_items", row, stored, resolveCapabilitySet("v11"));
    expect(v11.fields).not.toHaveProperty("subcategory_from_group_id");
    expect(v11.field_hlcs).not.toHaveProperty("subcategory_from_group_id");
    expect([...(resolveCapabilitySet("v11").columns!.tx_items ?? [])]).toContain("split_lines_raw");
    const v12 = projectRowToDelta("tx_items", row, stored, resolveCapabilitySet("v12"));
    expect(v12.fields.subcategory_from_group_id).toBe(fromGroup);
    expect(merkleColumns("tx_items", resolveCapabilitySet("v11"))).not.toContain("subcategory_from_group_id");
    expect(merkleColumns("tx_items", resolveCapabilitySet("v12"))).toContain("subcategory_from_group_id");
    const empty = { sync_id: row.sync_id, note: "Cena", subcategory_from_group_id: null };
    expect(canonRowC1("tx_items", empty, merkleColumns("tx_items", resolveCapabilitySet("v12")))).toContain('"subcategory_from_group_id":null');
    expect(validateUpsertShape("tx_items", { subcategory_from_group_id: null }, { subcategory_from_group_id: HLC })).toBeNull();
    expect(validateUpsertShape("tx_items", { subcategory_from_group_id: fromGroup }, { subcategory_from_group_id: HLC })).toBeNull();
  });

  // Lo que la Bandeja unió al llegar (v11, 2026-11-24).
  it("v10 no baja ni hashea lo que la Bandeja unió; v11 sí (como null en un borrador sin nada unido)", () => {
    const record = '{"holderAfter":{"note":"Starbucks"},"members":[],"version":1}';
    const row = { sync_id: "1f2e3d4c-6666-4777-8888-999900001111", note: "Starbucks", join_record_raw: record };
    const stored = { note: HLC, join_record_raw: HLC };
    const v10 = projectRowToDelta("inbox_drafts", row, stored, resolveCapabilitySet("v10"));
    expect(v10.fields).not.toHaveProperty("join_record_raw");
    expect(v10.field_hlcs).not.toHaveProperty("join_record_raw");
    const v11 = projectRowToDelta("inbox_drafts", row, stored, resolveCapabilitySet("v11"));
    expect(v11.fields.join_record_raw).toBe(record);
    expect(merkleColumns("inbox_drafts", resolveCapabilitySet("v10"))).not.toContain("join_record_raw");
    expect(merkleColumns("inbox_drafts", resolveCapabilitySet("v11"))).toContain("join_record_raw");
    const empty = { sync_id: row.sync_id, note: "Starbucks", join_record_raw: null };
    expect(canonRowC1("inbox_drafts", empty, merkleColumns("inbox_drafts", resolveCapabilitySet("v11")))).toContain('"join_record_raw":null');
    expect(validateUpsertShape("inbox_drafts", { join_record_raw: null }, { join_record_raw: HLC })).toBeNull();
    expect(validateUpsertShape("inbox_drafts", { join_record_raw: record }, { join_record_raw: HLC })).toBeNull();
  });

  // El límite de una tarjeta de crédito (v10, 2026-11-22).
  it("v9 no baja ni hashea el límite de la tarjeta; v10 sí (como null en una cuenta sin límite)", () => {
    const row = { sync_id: "9e5f6071-5555-4666-8777-d88899990000", name: "Visa QA", credit_limit: "8000.0000" };
    const stored = { name: HLC, credit_limit: HLC };
    const v9 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v9"));
    expect(v9.fields).not.toHaveProperty("credit_limit");
    expect(v9.field_hlcs).not.toHaveProperty("credit_limit");
    const v10 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v10"));
    expect(v10.fields).toHaveProperty("credit_limit");
    expect(merkleColumns("accounts", resolveCapabilitySet("v9"))).not.toContain("credit_limit");
    expect(merkleColumns("accounts", resolveCapabilitySet("v10"))).toContain("credit_limit");
    const empty = { sync_id: row.sync_id, name: "Visa QA", credit_limit: null };
    expect(canonRowC1("accounts", empty, merkleColumns("accounts", resolveCapabilitySet("v10")))).toContain('"credit_limit":null');
    expect(validateUpsertShape("accounts", { credit_limit: null }, { credit_limit: HLC })).toBeNull();
    expect(validateUpsertShape("accounts", { credit_limit: "8000.0000" }, { credit_limit: HLC })).toBeNull();
  });

  it("el pull de v5 no baja la receta de líneas ni su unidad; el de v6 sí", () => {
    const recipe = '{"v":1,"lines":[{"kind":"transfer","amount":"500"},{"kind":"expense","amount":"10"}]}';
    const row = { sync_id: "5a1b2c3d-1111-4222-8333-944455556666", note: "Recarga Sip", split_lines_raw: recipe };
    const stored = { note: HLC, split_lines_raw: HLC };
    const v5 = projectRowToDelta("tx_items", row, stored, resolveCapabilitySet("v5"));
    expect(v5.fields).not.toHaveProperty("split_lines_raw");
    expect(v5.field_hlcs).not.toHaveProperty("split_lines_raw");
    expect(v5.fields.note).toBe("Recarga Sip");
    const v6 = projectRowToDelta("tx_items", row, stored, resolveCapabilitySet("v6"));
    expect(v6.fields.split_lines_raw).toBe(recipe);
    expect(v6.field_hlcs.split_lines_raw).toBe(HLC);
  });

  it("el Merkle de v5 no hashea la receta de líneas; el de v6 sí (como null en un movimiento sin receta)", () => {
    const row = { sync_id: "5a1b2c3d-1111-4222-8333-944455556666", note: "Súper", split_lines_raw: null };
    const v5 = merkleColumns("tx_items", resolveCapabilitySet("v5"));
    expect(v5).not.toContain("split_lines_raw");
    expect(canonRowC1("tx_items", row, v5)).not.toContain("split_lines_raw");
    const v6 = merkleColumns("tx_items", resolveCapabilitySet("v6"));
    expect(v6).toContain("split_lines_raw");
    expect(canonRowC1("tx_items", row, v6)).toContain('"split_lines_raw":null');
  });

  it("un push con la receta de líneas tiene forma válida (columna safe, su propia unidad), también al vaciarla", () => {
    expect(validateUpsertShape("tx_items", { split_lines_raw: '{"v":1}' }, { split_lines_raw: HLC })).toBeNull();
    expect(validateUpsertShape("tx_items", { split_lines_raw: null }, { split_lines_raw: HLC })).toBeNull();
  });

  it("el pull de v4 no baja el día de corte ni los días del aviso; el de v5 sí", () => {
    const row = { ...ACCOUNT_ROW, credit_card_statement_day: 15, credit_card_reminder_days_before: 3 };
    const stored = { name: HLC, credit_card_statement_day: HLC, credit_card_reminder_days_before: HLC };
    const v4 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v4"));
    expect(v4.fields).not.toHaveProperty("credit_card_statement_day");
    expect(v4.fields).not.toHaveProperty("credit_card_reminder_days_before");
    expect(v4.field_hlcs).not.toHaveProperty("credit_card_statement_day");
    const v5 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v5"));
    expect(v5.fields.credit_card_statement_day).toBe(15);
    expect(v5.fields.credit_card_reminder_days_before).toBe(3);
    expect(v5.field_hlcs.credit_card_statement_day).toBe(HLC);
  });

  it("el Merkle de v4 no hashea las columnas de la tarjeta; el de v5 sí (como null en una cuenta sin corte)", () => {
    const v4 = merkleColumns("accounts", resolveCapabilitySet("v4"));
    expect(v4).not.toContain("credit_card_statement_day");
    expect(canonRowC1("accounts", ACCOUNT_ROW, v4)).not.toContain("credit_card_statement_day");
    const v5 = merkleColumns("accounts", resolveCapabilitySet("v5"));
    expect(v5).toContain("credit_card_statement_day");
    expect(canonRowC1("accounts", ACCOUNT_ROW, v5)).toContain('"credit_card_statement_day":null');
  });

  it("un push con las columnas de la tarjeta tiene forma válida (columnas safe, cada una su unidad)", () => {
    const err = validateUpsertShape(
      "accounts",
      { credit_card_statement_day: 15, credit_card_reminder_days_before: 3 },
      { credit_card_statement_day: HLC, credit_card_reminder_days_before: HLC },
    );
    expect(err).toBeNull();
  });

  it("el pull de v3 no baja el destino del favorito; el de v4 sí", () => {
    const destination = "22222222-3333-4444-8555-666666666666";
    const row = {
      sync_id: "7c1e2d3f-1111-4222-8333-944455556666",
      name: "Ahorro del mes",
      destination_account_ref: destination,
    };
    const stored = { name: HLC, destination_account_ref: HLC };
    const v3 = projectRowToDelta("favorite_payments", row, stored, resolveCapabilitySet("v3"));
    expect(v3.fields).not.toHaveProperty("destination_account_ref");
    expect(v3.field_hlcs).not.toHaveProperty("destination_account_ref");
    const v4 = projectRowToDelta("favorite_payments", row, stored, resolveCapabilitySet("v4"));
    expect(v4.fields.destination_account_ref).toBe(destination);
    expect(v4.field_hlcs.destination_account_ref).toBe(HLC);
  });

  it("el pull de v2 no baja los cambios del flujo de caja; el de v3 sí", () => {
    const row = {
      sync_id: "9d2f3a1b-1111-4222-8333-944455556666",
      name: "Salario",
      amount_changes_raw: "2026-11=9000.0",
    };
    const stored = { name: HLC, amount_changes_raw: HLC };
    const v2 = projectRowToDelta("cashflow_lines", row, stored, resolveCapabilitySet("v2"));
    expect(v2.fields).not.toHaveProperty("amount_changes_raw");
    expect(v2.field_hlcs).not.toHaveProperty("amount_changes_raw");
    const v3 = projectRowToDelta("cashflow_lines", row, stored, resolveCapabilitySet("v3"));
    expect(v3.fields.amount_changes_raw).toBe("2026-11=9000.0");
    expect(v3.field_hlcs.amount_changes_raw).toBe(HLC);
  });

  it("v0 se lee como v1 (no deja una tabla sin columnas)", () => {
    expect(resolveCapabilitySet("v0")).toEqual({ columns: columnsUpTo(1), entities: entitiesUpTo(1) });
  });

  it("el Merkle de v1 no hashea la columna nueva y su payload es el de antes (sin la key)", () => {
    const v1 = merkleColumns("accounts", resolveCapabilitySet("v1"));
    expect(v1).not.toContain("parent_account_id");
    const payloadV1 = canonRowC1("accounts", ACCOUNT_ROW, v1);
    expect(payloadV1).not.toContain("parent_account_id");
    // Control: con v2 la key sí entra (como null), que es lo que rompería a un teléfono 2.1 sin esto.
    const v2 = merkleColumns("accounts", resolveCapabilitySet("v2"));
    expect(v2).toContain("parent_account_id");
    expect(canonRowC1("accounts", ACCOUNT_ROW, v2)).toContain('"parent_account_id":null');
  });

  it("el pull de v1 no baja la columna nueva ni su unidad; el de v2 sí", () => {
    const parent = "11111111-2222-4333-8444-555555555555";
    const row = { ...ACCOUNT_ROW, parent_account_id: parent };
    const stored = { name: HLC, parent_account_id: HLC };
    const v1 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v1"));
    expect(v1.fields).not.toHaveProperty("parent_account_id");
    expect(v1.field_hlcs).not.toHaveProperty("parent_account_id");
    expect(v1.fields.name).toBe("Visa BCP");
    const v2 = projectRowToDelta("accounts", row, stored, resolveCapabilitySet("v2"));
    expect(v2.fields.parent_account_id).toBe(parent);
    expect(v2.field_hlcs.parent_account_id).toBe(HLC);
  });

  it("un push con la columna nueva tiene forma válida (columna safe, su propia unidad)", () => {
    const err = validateUpsertShape(
      "accounts",
      { parent_account_id: "11111111-2222-4333-8444-555555555555" },
      { parent_account_id: HLC },
    );
    expect(err).toBeNull();
  });
});

// Metas 2.4 (v17): la primera TABLA posterior al lanzamiento. Un cliente v16 no la recibe en el pull ni la hashea en el
// Merkle; un cliente v17 sí. Mutantes que estos casos matan: recorrer `SYNCABLE_ENTITIES` en el pull o en el Merkle (el v16
// recibe la fila y su raíz cambia), `entitiesUpTo` que ignore el `since` de la entidad, y `resolveCapabilitySet` que no
// devuelva `entities`.
describe("savings_goals es una tabla de la v17", () => {
  const GOAL = {
    sync_id: "5a6b7c8d-1111-4222-8333-944455556666",
    server_seq: 1,
    hlc: HLC,
    deleted: false,
    deleted_hlc: null,
    field_hlcs: Object.fromEntries(SAVINGS_GOALS_COLUMNS.map((c) => [c, HLC])),
    name: "Viaje a Cusco",
    target_amount: "1500.0000",
    target_date: "2027-04-30T05:00:00.000Z",
    monthly_amount: "300.0000",
    currency_code: "PEN",
    account_ids_raw: "8C1E2F0A-1111-4222-8333-944455556666",
    initial_allocations_raw: "",
    movements_raw: "",
    color_hex: "#0E9F8A",
    icon_name: "target",
    sort_order: 0,
    completed_at: null,
    is_archived: false,
    created_at: "2026-12-10T15:00:00.000Z",
  };

  function makeEnv(): Env {
    return {
      ENVIRONMENT: "staging",
      ENFORCE: "observe",
      SUPABASE_URL: "https://metas-unit.local",
      SUPABASE_ANON_KEY: "anon-key-unit",
      JWT_SIGNING_SECRET: "jwt-signing-secret-unit",
    } as unknown as Env;
  }
  const NOOP_CTX = { waitUntil() {}, passThroughOnException() {} } as unknown as ExecutionContext;

  /** PostgREST de mentira: `savings_goals` trae una meta viva solo si `withGoal`; el resto de tablas, vacías. */
  function stubUpstream(withGoal: boolean) {
    const asked: string[] = [];
    vi.stubGlobal(
      "fetch",
      vi.fn(async (input: unknown) => {
        const url = typeof input === "string" ? input : ((input as Request).url ?? String(input));
        const entity = url.split("/rest/v1/")[1].split("?")[0];
        asked.push(entity);
        const rows = entity === "savings_goals" && withGoal ? [GOAL] : [];
        return new Response(JSON.stringify(rows), { status: 200, headers: { "content-type": "application/json" } });
      }),
    );
    return asked;
  }

  async function call(path: string, capability: string | null) {
    const headers: Record<string, string> = { Authorization: `Bearer ${VALID}` };
    if (capability) headers["X-Yala-Capability-Set"] = capability;
    const res = await app.fetch(new Request(`https://gw.local${path}`, { headers }), makeEnv(), NOOP_CTX);
    expect(res.status).toBe(200);
    return res.json() as Promise<Record<string, unknown>>;
  }

  afterEach(() => {
    vi.unstubAllGlobals();
  });

  it("la entidad declara since 17, y v16 la deja fuera; v17, full y ausente la traen", () => {
    expect((manifest.entities.savings_goals as { since?: number }).since).toBe(17);
    expect(entitiesUpTo(16).has("savings_goals")).toBe(false);
    expect(entitiesUpTo(17).has("savings_goals")).toBe(true);
    expect(entitiesFor(resolveCapabilitySet("v16"))).not.toContain("savings_goals");
    expect(entitiesFor(resolveCapabilitySet("v16"))).toHaveLength(SYNCABLE_ENTITIES.length - 1);
    for (const raw of ["v17", "full", null]) {
      expect(entitiesFor(resolveCapabilitySet(raw))).toEqual(SYNCABLE_ENTITIES);
    }
    // Las otras 16 tablas siguen en el mismo orden para el v16.
    expect(entitiesFor(resolveCapabilitySet("v16"))).toEqual(SYNCABLE_ENTITIES.filter((e) => e !== "savings_goals"));
  });

  it("un cliente v16 no recibe filas de savings_goals en el pull, ni se le consulta la tabla", async () => {
    const asked = stubUpstream(true);
    const body = (await call("/sync/pull?since=0", "v16")) as { deltas: Array<{ entity_type: string }> };
    expect(body.deltas.map((d) => d.entity_type)).not.toContain("savings_goals");
    expect(asked).not.toContain("savings_goals");
  });

  it("un cliente v17 sí recibe la meta en el pull, con sus columnas", async () => {
    stubUpstream(true);
    const body = (await call("/sync/pull?since=0", "v17")) as {
      deltas: Array<{ entity_type: string; fields: Record<string, unknown> }>;
    };
    const goal = body.deltas.find((d) => d.entity_type === "savings_goals");
    expect(goal).toBeDefined();
    expect(goal!.fields.name).toBe("Viaje a Cusco");
    expect(goal!.fields.monthly_amount).toBe("300.0000");
  });

  it("la raíz del Merkle de un v16 no lleva savings_goals: es la misma con la meta y sin ella", async () => {
    stubUpstream(true);
    const withGoal = (await call("/sync/merkle", "v16")) as { root: string; entities: Record<string, unknown> };
    expect(Object.keys(withGoal.entities)).not.toContain("savings_goals");
    stubUpstream(false);
    const withoutGoal = (await call("/sync/merkle", "v16")) as { root: string };
    expect(withGoal.root).toBe(withoutGoal.root);
  });

  it("la raíz del Merkle de un v17 sí lleva la meta: cambia con ella y la cuenta", async () => {
    stubUpstream(true);
    const withGoal = (await call("/sync/merkle", "v17")) as {
      root: string;
      entities: Record<string, { count: number }>;
    };
    expect(withGoal.entities.savings_goals.count).toBe(1);
    stubUpstream(false);
    const withoutGoal = (await call("/sync/merkle", "v17")) as { root: string };
    expect(withGoal.root).not.toBe(withoutGoal.root);
  });

  it("v16 no baja ni hashea la TREA, el vencimiento ni la meta de un gasto; v17 sí (como null sin valor)", () => {
    const account = { sync_id: "8d4e5f60-4444-4555-8666-c77788889999", name: "Ahorros", annual_yield_rate: "0.04500000",
      term_deposit_maturity: "2027-06-10T05:00:00.000Z" };
    const stored = { name: HLC, annual_yield_rate: HLC, term_deposit_maturity: HLC };
    const v16 = projectRowToDelta("accounts", account, stored, resolveCapabilitySet("v16"));
    for (const col of ["annual_yield_rate", "term_deposit_maturity"]) {
      expect(v16.fields).not.toHaveProperty(col);
      expect(v16.field_hlcs).not.toHaveProperty(col);
      expect(merkleColumns("accounts", resolveCapabilitySet("v16"))).not.toContain(col);
    }
    const v17 = projectRowToDelta("accounts", account, stored, resolveCapabilitySet("v17"));
    expect(v17.fields.annual_yield_rate).toBe("0.04500000");
    const plain = { sync_id: account.sync_id, name: "Ahorros", annual_yield_rate: null, term_deposit_maturity: null };
    expect(canonRowC1("accounts", plain, merkleColumns("accounts", resolveCapabilitySet("v17")))).toContain('"annual_yield_rate":null');

    const tx = { sync_id: "9e5f6a70-5555-4666-8777-c88899990000", note: "Pasajes", meta_ref: "uso:5a6b7c8d-1111-4222-8333-944455556666" };
    const v16tx = projectRowToDelta("tx_items", tx, { note: HLC, meta_ref: HLC }, resolveCapabilitySet("v16"));
    expect(v16tx.fields).not.toHaveProperty("meta_ref");
    expect(merkleColumns("tx_items", resolveCapabilitySet("v16"))).not.toContain("meta_ref");
    expect(merkleColumns("tx_items", resolveCapabilitySet("v17"))).toContain("meta_ref");
    expect(validateUpsertShape("tx_items", { meta_ref: null }, { meta_ref: HLC })).toBeNull();
    expect(validateUpsertShape("accounts", { annual_yield_rate: "0.04500000" }, { annual_yield_rate: HLC })).toBeNull();
  });

  it("un push de una meta entera tiene forma válida (todas las columnas safe)", () => {
    const fields = Object.fromEntries(SAVINGS_GOALS_COLUMNS.map((c) => [c, (GOAL as Record<string, unknown>)[c]]));
    const fieldHlcs = Object.fromEntries(SAVINGS_GOALS_COLUMNS.map((c) => [c, HLC]));
    expect(validateUpsertShape("savings_goals", fields, fieldHlcs)).toBeNull();
    expect(validateUpsertShape("savings_goals", { target_amount: "NaN" }, { target_amount: HLC })?.type).toBe("non_finite_number");
  });
});
