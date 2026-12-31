/** YAL-916 en la página: lo que la hoja calcula y manda, y las frases de la primera cuota. */
import { describe, expect, it } from "vitest";
import { datosDeCuotas, desdeLaCuota, teaElegida, type BorradorCuotas } from "../../src/client/app/api";
import { baseElegida, conTea, diaDeLaPrimera, preguntaLaBase, textoDeLaPrimera, type CompraDeCuotas } from "../../src/client/app/cuotasPrimera";
import { accionesDe } from "../../src/client/app/registros/acciones";
import { fraseDeLaPrimera, plan } from "../../src/worker/lecturas/cuotasCalculo";

const DIAS = { corte: 10, pago: 5 };
const corto = (d: string) => `${Number(d.slice(8))} ${["ene.", "feb."][Number(d.slice(5, 7)) - 1]}`;
const HOY = "2026-12-29";
const borrador = (over: Partial<BorradorCuotas> = {}): BorradorCuotas => ({ nota: "Laptop", monto: "3000", tarjeta: "t", fecha: "2026-12-20", subcategoria: "s", cuotas: 12, conIntereses: true, tea: "", gracia: 0, ...over });

describe("PAGO-58: TEA o cuota del banco", () => {
  it("S/ 290 al mes por S/ 3,000 en 12 manda la TEA que da esa cuota", () => {
    const d = datosDeCuotas(borrador({ desde: "cuota", cuotaBanco: "290" }), true, HOY);
    expect(typeof d === "object" && plan(3000, d.tea, 12)!.cuota).toBe(290);
  });
  it("la que no sirve no se guarda; la de partes iguales va sin intereses", () => {
    const con = (cuotaBanco: string) => datosDeCuotas(borrador({ desde: "cuota", cuotaBanco }), true, HOY);
    expect([con(""), con("100"), con("99999")]).toEqual(["cuota_banco", "cuota_banco", "cuota_banco"]);
    expect(desdeLaCuota({ cuotaBanco: "100", cuotas: 12 }, 3000).tipo).toBe("no_alcanza");
    expect(con("250")).toMatchObject({ tea: 0 });
  });
  it("sin tocar el campo se guarda la TEA entera, no la que se ve redondeada", () => {
    const tea = 0.32311753;
    expect(conTea(tea).tea).toBe("32.3118");
    expect(teaElegida(borrador(conTea(tea)), 3000)).toBe(tea);
    expect(teaElegida(borrador({ ...conTea(tea), tea: "45,5" }), 3000)).toBe(0.455);
  });
});

describe("PAGO-60 y PAGO-61: la pregunta y la frase", () => {
  const compra: CompraDeCuotas = { fecha: "2026-12-05", dias: DIAS, hoy: HOY, yaExiste: true, tarjeta: "t" };
  it("al pasar a cuotas una compra de un corte cerrado se pregunta, con «Ya iba» elegida como en la app", () => {
    expect(preguntaLaBase(compra)).toBe(true);
    expect(baseElegida(compra, {})).toBe("ya_iba");
    expect([diaDeLaPrimera(compra, "ya_iba", 0), diaDeLaPrimera(compra, "la_paso_ahora", 0)]).toEqual(["2027-01-05", "2027-02-05"]);
    expect(preguntaLaBase({ ...compra, yaExiste: false })).toBe(false);
    expect(preguntaLaBase({ ...compra, fecha: "2026-12-20" })).toBe(false);
  });
  it("lo guardado se queda donde estaba si no se toca", () => {
    const c = { ...compra, guardada: { primerPago: "2027-01-07", base: "ya_iba" as const, gracia: 0 } };
    expect(diaDeLaPrimera(c, "ya_iba", 0)).toBe("2027-01-07");
    expect(diaDeLaPrimera(c, "la_paso_ahora", 0)).toBe("2027-02-05");
  });
  it("«Entra en tu corte del 10 ene · la pagas el 5 feb»", () => {
    expect(textoDeLaPrimera(fraseDeLaPrimera("2026-12-20", DIAS, 0), corto)).toBe("Entra en tu corte del 10 ene. · la pagas el 5 feb.");
    expect(textoDeLaPrimera(fraseDeLaPrimera("2026-12-20", { corte: null, pago: null }, 1), corto)).toBe("Tu tarjeta no tiene fechas. Contamos un mes desde la compra: 20 ene. Con 1 mes de gracia, la pagas el 20 feb.");
  });
});

it("PAGO-59: el menú de la fila lo ofrece solo donde se puede", () => {
  const edicion = { clase: "todo", receta: null } as never;
  const gasto = { tipo: "gasto", gasto_de_grupo: false } as never;
  expect(accionesDe(gasto, { edicion, pago_planificado: null, a_cuotas: { que: "compra", tarjeta: "t", monto: 1 } })?.cuotas).toBe("compra");
  expect(accionesDe(gasto, { edicion, pago_planificado: null, a_cuotas: null })?.cuotas).toBeUndefined();
});
