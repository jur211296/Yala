/**
 * Lote L23 · card «El servidor acepta un importe NaN al subir cambios, y eso rompe la verificación de integridad de la
 * cuenta o el grupo» (ticket `gateway-push-accepts-non-finite-numbers`).
 *
 * `validateUpsertShape` es la puerta común de `/sync/push`, `/groups/push` y la escritura de Grupos de Yala web: validaba
 * la FORMA (columnas, unidades, grupos enteros) y no el VALOR, así que `"amount":"NaN"` pasaba y Postgres lo guardaba.
 * Ahora un no finito en una columna `decimal_fixed` sale `non_finite_number`, que las dos rutas convierten en 422 con
 * su canario. Mutante: quitar el bucle del valor en cualquiera de los dos manifests pone en rojo su bloque.
 */
import { describe, expect, it } from "vitest";
import { isNonFiniteDecimal, validateUpsertShape } from "../src/sync/manifest";
import { validateUpsertShape as validateGroupUpsertShape } from "../src/groups/manifest";
import { SERVER_CANARIES } from "../src/serverCanary";

const HLC = "2026-12-08T12:00:00.000Z-0001-00000000000000aa";
const NO_FINITOS = ["NaN", "nan", "Infinity", "-Infinity", "+inf", " NaN "];

/** El grupo `money` de un movimiento, entero, con `amount` a elección. */
function moneyGroup(amount: unknown) {
  return {
    amount,
    amount_in_preferred_currency: "10.0000",
    preferred_currency_code: "PEN",
    exchange_rate: "1.00000000",
    is_exchange_rate_provisional: false,
  };
}

describe("L23 · canal personal: un no finito en dinero no entra", () => {
  for (const value of NO_FINITOS) {
    it(`rechaza amount=${JSON.stringify(value)} en tx_items`, () => {
      const err = validateUpsertShape("tx_items", moneyGroup(value), { money: HLC });
      expect(err?.type).toBe("non_finite_number");
      expect(err?.detail).toBe("tx_items.amount");
    });
  }

  it("rechaza también una columna singleton (credit_limit) y la tasa del grupo", () => {
    expect(validateUpsertShape("accounts", { credit_limit: "Infinity" }, { credit_limit: HLC })?.type).toBe(
      "non_finite_number",
    );
    const tasa = { ...moneyGroup("10.0000"), exchange_rate: "NaN" };
    expect(validateUpsertShape("tx_items", tasa, { money: HLC })?.type).toBe("non_finite_number");
  });

  it("gana al grupo partido: el motivo es el valor", () => {
    expect(validateUpsertShape("tx_items", { amount: "NaN" }, { money: HLC })?.type).toBe("non_finite_number");
  });

  it("control: un importe finito, el cero y el negativo pasan", () => {
    for (const ok of ["10.0000", "0", "-25.5", "1e3"]) {
      // "1e3" no es de la app, pero es finito: esta puerta solo mira lo no finito.
      expect(validateUpsertShape("tx_items", moneyGroup(ok), { money: HLC })).toBeNull();
    }
    // Un texto que no es de dinero en una columna que no es `decimal_fixed` no es asunto de esta regla.
    expect(validateUpsertShape("tx_items", { note: "NaN" }, { note: HLC })).toBeNull();
  });

  it("isNonFiniteDecimal: texto y número JS", () => {
    expect(isNonFiniteDecimal(Number.NaN)).toBe(true);
    expect(isNonFiniteDecimal(Number.POSITIVE_INFINITY)).toBe(true);
    expect(isNonFiniteDecimal(12.5)).toBe(false);
    expect(isNonFiniteDecimal(null)).toBe(false);
    expect(isNonFiniteDecimal("12.5000")).toBe(false);
  });
});

describe("L23 · canal de Grupos: un no finito en dinero no entra", () => {
  for (const value of NO_FINITOS) {
    it(`rechaza amount=${JSON.stringify(value)} en split_settlements`, () => {
      const fields = { amount: value, currency_code: "PEN" };
      const err = validateGroupUpsertShape("split_settlements", fields, { smoney: HLC });
      expect(err?.type).toBe("non_finite_number");
    });
  }

  it("rechaza el presupuesto del grupo (singleton) y deja pasar uno finito", () => {
    expect(validateGroupUpsertShape("split_groups", { budget_limit_amount: "-Infinity" }, { budget_limit_amount: HLC })?.type)
      .toBe("non_finite_number");
    expect(validateGroupUpsertShape("split_groups", { budget_limit_amount: "300.0000" }, { budget_limit_amount: HLC }))
      .toBeNull();
  });
});

describe("L23 · los dos canarios están en la lista cerrada", () => {
  it("cloudSyncPushNonFiniteNumber y groupSyncPushNonFiniteNumber", () => {
    expect(SERVER_CANARIES).toContain("cloudSyncPushNonFiniteNumber");
    expect(SERVER_CANARIES).toContain("groupSyncPushNonFiniteNumber");
  });
});
