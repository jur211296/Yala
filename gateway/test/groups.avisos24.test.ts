/**
 * Notificaciones 2.4 (parte 1): qué aviso de grupo suena (`groupNoticeLevel`) y los campos que se suman al `aps`
 * (`groupNoticeApsFields`). Offline y puro.
 */
import { describe, expect, it } from "vitest";
import { groupNoticeApsFields, groupNoticeLevel, type GroupNoticeAlert } from "../src/groups/notice";

const alert = (locKey: string): GroupNoticeAlert => ({ title: "Depa Miraflores", locKey, locArgs: [] });
const k = (name: string) => `notifications.groups.push.${name}`;

describe("groupNoticeLevel", () => {
  it("un gasto nuevo suena: te puede tocar pagar", () => {
    expect(groupNoticeLevel(alert(k("expenseAdded")))).toBe("active");
    expect(groupNoticeLevel(alert(k("expenseAddedNoConcept")))).toBe("active");
    expect(groupNoticeLevel(alert(k("openingAdded")))).toBe("active");
  });

  it("la actividad que no pide nada llega sin sonar", () => {
    for (const name of [
      "expenseEdited", "expenseEditedNoConcept", "expenseDeleted", "settlementAdded", "settlementEdited",
      "settlementDeleted", "openingEdited", "groupUpdated", "several",
    ]) {
      expect(groupNoticeLevel(alert(k(name)))).toBe("passive");
    }
  });

  it("el genérico (sin texto concreto) tampoco suena", () => {
    expect(groupNoticeLevel(null)).toBe("passive");
  });
});

describe("groupNoticeApsFields", () => {
  it("siempre pasa por la extensión (mutable-content) con su nivel", () => {
    expect(groupNoticeApsFields(alert(k("expenseAdded")))).toEqual({
      "mutable-content": 1,
      "interruption-level": "active",
    });
    expect(groupNoticeApsFields(null)).toEqual({ "mutable-content": 1, "interruption-level": "passive" });
  });
});
