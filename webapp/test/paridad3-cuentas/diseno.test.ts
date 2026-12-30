/** El diseño de una tarjeta (CTA-35), con los mismos casos que `YalaTests/Paridad3Cuentas/`: los colores salen iguales en la app y en la web. */
import { describe, expect, it } from "vitest";
import { aspectoDe, disenoOriginal, disenoParaGuardar, leerDisenos, PLANTILLAS_DE_TARJETA, TU_COLOR, ultimos4Escritos, type Diseno } from "../../src/worker/lecturas/disenoTarjeta";

const TARJETA = "Tarjeta de crédito";
const cara = (d: Partial<Diseno> | null, tipo: string = TARJETA, color = "#6366F1") => aspectoDe({ tipo, color, icono: "creditcard.fill", sistema: false, diseno: d && { ...disenoOriginal(tipo), ...d } });

describe("los colores de la app", () => {
  it.each([
    [cara(null), ["#2B2C53", "#292B65", "#2B2C68"], "#FFFFFF"],
    [cara(null, "Cuenta de ahorros", "#FF0080"), ["#6B133F", "#830042", "#870044"], "#FFFFFF"],
    [cara({ plantilla: "aurora" }), ["#3B1F8F", "#401E89", "#3A2667"], "#FFFFFF"],
    [cara({ plantilla: "gold", color: "#0EA5E9" }), ["#56C0F0", "#199AD4", "#32B3EC", "#4B9FC4"], "#12141A"],
    [cara({ plantilla: "snow", patron: "waves" }), ["#FFFFFF", "#EEF1F6"], "#12141A"],
    [cara({ plantilla: "deOtraVersion" }, TARJETA, "#4CB963"), ["#6CC67F", "#4CB963", "#84AE8D"], "#12141A"],
  ])("caso %#", (a, fondo, texto) => expect([a.fondo, a.texto]).toEqual([fondo, texto]));
  it("sin diseño, el patrón y el chip son los del tipo; las de Grupos van en grafito y sin adornos", () => {
    expect([cara(null).patron, cara(null).chip]).toEqual(["grid", "oro"]);
    expect([cara(null, "Efectivo").patron, cara(null, "Efectivo").chip]).toEqual(["dots", null]);
    expect(aspectoDe({ tipo: "General", color: "#FF0080", icono: "person.3.fill", sistema: true, diseno: { ...disenoOriginal(null), plantilla: "gold", ultimos4: "1256" } })).toMatchObject({ patron: "none", chip: null, ultimos4: null });
  });
  it("las 27 plantillas, con «Tu color» la primera", () => {
    expect(PLANTILLAS_DE_TARJETA).toHaveLength(27);
    expect(PLANTILLAS_DE_TARJETA[0]!.id).toBe(TU_COLOR);
  });
});

describe("lo guardado", () => {
  const ID = "CCCCCCCC-0000-4000-8000-000000000001";
  it("lee lo de la app y tolera lo que no entiende", () => {
    const m = leerDisenos(JSON.stringify({ [ID]: { t: "gold", c: "#0ea5e9", p: "dePapel", ch: true, d: "12" }, basura: { t: "ink" }, "CCCCCCCC-0000-4000-8000-000000000002": { ch: true } }));
    expect([...m]).toEqual([[ID.toLowerCase(), { plantilla: "gold", color: "#0EA5E9", patron: null, icono: null, chip: true, ultimos4: null }]]);
    expect(leerDisenos("no es json").size + leerDisenos("[]").size + leerDisenos("").size + leerDisenos(null).size).toBe(0);
  });
  it("el original no se escribe, y pegar el número entero deja solo cuatro cifras a la vista", () => {
    expect(disenoParaGuardar(disenoOriginal(TARJETA), TARJETA)).toBeNull();
    // El original de una tarjeta lleva chip: en efectivo, ese mismo diseño ya es un cambio.
    expect(disenoParaGuardar(disenoOriginal(TARJETA), "Efectivo")).toEqual({ t: "account", ch: true });
    expect(disenoParaGuardar({ plantilla: "noExiste", chip: true }, TARJETA)).toBe("malo");
    expect(ultimos4Escritos("4111 1111 1111 1256")).toBe("4111");
  });
});
