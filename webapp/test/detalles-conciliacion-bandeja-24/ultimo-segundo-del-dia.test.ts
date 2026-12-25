/** Un registro apuntado en el último segundo del día tiene que caer en un período de la app (YAL-747). */
import { afterEach, describe, expect, it, vi } from "vitest";
import { instantFor, todayKey } from "../../src/client/app/format";
import { instanteDe, instanteGuardable } from "../../src/worker/escrituraMovimientos";

const LIMA = "America/Lima";
/** 15-ene-2027 en Lima acaba a las 05:00Z del 16. */
const MEDIANOCHE = Date.parse("2027-01-16T05:00:00.000Z");

describe("el último segundo del día", () => {
  it("lo de después de las 23:59:59 en punto se guarda a las 23:59:59", () => {
    expect(instanteGuardable(MEDIANOCHE - 1, LIMA)).toBe("2027-01-16T04:59:59.000Z");
    expect(instanteGuardable(MEDIANOCHE - 500, LIMA)).toBe("2027-01-16T04:59:59.000Z");
  });

  it("la medianoche y el resto del día no se mueven", () => {
    expect(instanteGuardable(MEDIANOCHE, LIMA)).toBe("2027-01-16T05:00:00.000Z");
    expect(instanteGuardable(MEDIANOCHE - 1000, LIMA)).toBe("2027-01-16T04:59:59.000Z");
    expect(instanteGuardable(MEDIANOCHE - 1500, LIMA)).toBe("2027-01-16T04:59:58.500Z");
  });

  it("un registro de hoy pasa por ahí", () => {
    const c = { tz: LIMA, hoy: "2027-01-15", preferida: "PEN" } as Parameters<typeof instanteDe>[1];
    expect(instanteDe("2027-01-15", c, MEDIANOCHE - 300)).toBe("2027-01-16T04:59:59.000Z");
  });

  it("un gasto de grupo de hoy va en segundos justos", () => {
    vi.useFakeTimers({ now: new Date(2027, 0, 15, 23, 59, 59, 700) });
    expect(instantFor(todayKey())).toBe(new Date(2027, 0, 15, 23, 59, 59).toISOString());
    expect(instantFor("2027-01-10")).toBe(new Date(2027, 0, 10, 12).toISOString());
  });

  afterEach(() => vi.useRealTimers());
});
