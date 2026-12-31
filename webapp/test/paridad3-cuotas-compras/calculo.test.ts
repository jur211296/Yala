/** YAL-916: los ejemplos de PAGO-58 a PAGO-65 dan en la web lo mismo que en el iPhone. Solo cálculo. */
import { describe, expect, it } from "vitest";
import { baseGuardada, corteYaCerro, cuotasQueYaCorrieron, fraseDeLaPrimera, plan, primeraCuota, teaDesdeCuota, terminos } from "../../src/worker/lecturas/cuotasCalculo";
import { apuntesDeInteres, fechaDelInteres, leerMarcaDeInteres, marcaDeInteres, marcasDeLaCompra, reconciliarIntereses, type InteresGuardado } from "../../src/worker/lecturas/cuotasIntereses";
import { cuotaDe, disponible, identidad, leerDescontado, leerMarca, montoDeCuota, problema, proximasCuotas, reparto, saldoDeTarjeta, textoDeDescontado, textoDeMarca, type FilaDeSaldo } from "../../src/worker/lecturas/saldoEnCuotas";

const DIAS = { corte: 10, pago: 5 };
const VISA = "aaaaaaaa-0000-4000-8000-000000000011";

describe("PAGO-58: la TEA que sale de la cuota del banco", () => {
  it("S/ 290 al mes por S/ 3,000 en 12: con esa TEA la cuota vuelve a ser 290", () => {
    const r = teaDesdeCuota(3000, 290, 12);
    expect(r.tipo).toBe("tea");
    const tea = r.tipo === "tea" ? r.tea : 0;
    expect(tea).toBeCloseTo(0.3231, 3);
    expect(plan(3000, tea, 12)!.cuota).toBe(290);
  });
});

describe("PAGO-60 y PAGO-61: la primera cuota y su frase", () => {
  const compra = "2026-12-05";
  const hoy = "2026-12-29";
  it("compra del 5-dic, corte el 10, hoy 29-dic: 5-ene si ya iba, 5-feb si la pasa ahora", () => {
    expect(corteYaCerro(compra, hoy, DIAS)).toBe(true);
    expect(primeraCuota(compra, DIAS, 0, { hoy, base: "ya_iba" })).toBe("2027-01-05");
    expect(primeraCuota(compra, DIAS, 0, { hoy, base: "la_paso_ahora" })).toBe("2027-02-05");
    expect(baseGuardada("2027-01-05", compra, hoy, DIAS)).toEqual({ base: "ya_iba", gracia: 0 });
  });
  it("con el corte abierto, o sin día de pago, no se pregunta", () => {
    expect(corteYaCerro("2026-12-20", hoy, DIAS)).toBe(false);
    expect(corteYaCerro(compra, hoy, { corte: null, pago: null })).toBe(false);
    expect(corteYaCerro(compra, hoy, { corte: null, pago: 5 })).toBe(false);
    expect(corteYaCerro("2026-11-20", hoy, { corte: null, pago: 5 })).toBe(true);
  });
  it("cada caso dice de dónde sale", () => {
    expect(fraseDeLaPrimera("2026-12-20", DIAS, 0)).toEqual({ tipo: "corte", corte: "2027-01-10", pago: "2027-02-05", gracia: 0 });
    expect(fraseDeLaPrimera("2026-12-20", DIAS, 2)).toEqual({ tipo: "corte", corte: "2027-01-10", pago: "2027-04-05", gracia: 2 });
    expect(fraseDeLaPrimera(compra, DIAS, 0, { hoy, base: "la_paso_ahora" })).toEqual({ tipo: "corte_cerrado", compra, corteDeLaCompra: "2026-12-10", corte: "2027-01-10", pago: "2027-02-05" });
    expect(fraseDeLaPrimera(compra, DIAS, 0, { hoy, base: "ya_iba" })).toEqual({ tipo: "corte", corte: "2026-12-10", pago: "2027-01-05", gracia: 0 });
    expect(fraseDeLaPrimera("2026-09-25", DIAS, 0, { hoy, base: "ya_iba" })).toEqual({ tipo: "ya_corre", corte: "2026-10-10", pago: "2026-11-05" });
    expect(fraseDeLaPrimera("2026-12-20", { corte: null, pago: 5 }, 0)).toEqual({ tipo: "solo_pago", pago: "2027-01-05", desdeHoy: false, gracia: 0 });
    expect(fraseDeLaPrimera("2026-12-20", { corte: null, pago: null }, 1)).toEqual({ tipo: "sin_fechas", cuenta: "2027-01-20", desdeHoy: false, pago: "2027-02-20", gracia: 1 });
  });
  it("la laptop del 25 de septiembre va el 11 de diciembre por la 2 de 12", () => {
    expect(cuotasQueYaCorrieron("2026-11-05", 12, "2026-12-11")).toBe(2);
    expect(cuotasQueYaCorrieron("2027-02-05", 12, "2026-12-11")).toBe(0);
  });
});

describe("PAGO-62: S/ 100 en 3 sin intereses", () => {
  it("33.33, 33.33 y 33.34", () => {
    expect(plan(100, 0, 3)!.filas.map((f) => f.cuota)).toEqual([33.33, 33.33, 33.34]);
  });
});

describe("PAGO-63: los intereses de cada corte", () => {
  const t = terminos(-3000, 12, 0.455, "2026-11-05")!;
  it("una compra de octubre de S/ 3,000 en 12 con TEA 45.5 %: el interés va en el corte que lo cobra", () => {
    const a = apuntesDeInteres(t, DIAS);
    expect(a).toHaveLength(12);
    expect(a[0]).toEqual({ cuota: 1, fecha: "2026-10-10", monto: plan(3000, 0.455, 12)!.filas[0]!.interes });
    expect(a[0]!.monto).toBeCloseTo(95.21, 1);
    expect(a.slice(1, 4).map((x) => x.fecha)).toEqual(["2026-11-10", "2026-12-10", "2027-01-10"]);
    expect(reconciliarIntereses(a, "2026-12-31", []).crear.map((x) => x.cuota)).toEqual([1, 2, 3]);
  });
  it("con el pago en el mismo mes del corte, y sin días", () => {
    expect(fechaDelInteres("2026-11-25", { corte: 10, pago: 25 })).toBe("2026-11-10");
    expect(fechaDelInteres("2027-01-05", DIAS)).toBe("2026-12-10");
    expect(fechaDelInteres("2027-01-05", { corte: null, pago: 5 })).toBe("2027-01-05");
    expect(fechaDelInteres("2027-01-05", { corte: 31, pago: 5 })).toBe("2027-01-05");
  });
  it("sin intereses no hay ninguno, y las adelantadas no lo llevan", () => {
    expect(apuntesDeInteres({ ...t, tea: 0 }, DIAS)).toEqual([]);
    expect(apuntesDeInteres(terminos(-3000, 12, 0.455, "2026-11-05", 2)!, DIAS).map((x) => x.cuota)).toEqual([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
  });
  it("corrige lo cambiado, borra lo que sobra y de dos copias deja la primera", () => {
    const a = apuntesDeInteres(t, DIAS);
    const g = (id: string, cuota: number, creado: number, over: Partial<InteresGuardado> = {}): InteresGuardado => ({ id, cuota, fecha: a[cuota - 1]?.fecha ?? "2027-01-10", monto: a[cuota - 1]?.monto ?? 1, creado, ...over });
    const r = reconciliarIntereses(a, "2026-12-31", [g("b", 1, 2), g("a", 1, 1), g("c", 2, 5, { monto: 1 }), g("d", 13, 5), g("e", 4, 5)]);
    expect(r).toEqual({ crear: [a[2]], corregir: [{ id: "c", apunte: a[1] }], borrar: ["b", "d"] });
    expect(reconciliarIntereses(a, "2026-10-01", [g("a", 1, 1), g("b", 1, 1)])).toEqual({ crear: [], corregir: [], borrar: [] });
    expect(reconciliarIntereses([], "2026-12-31", [g("a", 1, 1)]).borrar).toEqual(["a"]);
  });
  it("la marca es la del iPhone, y ±1 ms es la misma compra", () => {
    expect(marcaDeInteres(1_796_000_000_123, 3)).toBe("cuotaInteres:1796000000123:3");
    expect(leerMarcaDeInteres("cuotaInteres:1796000000123:3")).toEqual({ compraMs: 1_796_000_000_123, cuota: 3 });
    expect(leerMarcaDeInteres("uso:X")).toBeNull();
    const casa = new RegExp(marcasDeLaCompra(1_796_000_000_123));
    expect(["cuotaInteres:1796000000122:1", "cuotaInteres:1796000000124:12", "cuotaInteres:1796000000125:1", "cuotaInteres:17960000001230:1"].map((x) => casa.test(x))).toEqual([true, true, false, false]);
  });
});

describe("PAGO-65: una parte del saldo inicial", () => {
  const fila = (over: Partial<FilaDeSaldo>): FilaDeSaldo => ({ sync_id: "x", amount: -1000, currency_code: "PEN", balance_adjustment_type: "initial_balance", installment_count: null, meta_ref: null, created_at: "2026-08-01T17:00:00.500Z", ...over });
  const parte = (clave: string, centavos: number, over: Partial<FilaDeSaldo> = {}) => fila({ sync_id: clave, amount: -centavos / 100, balance_adjustment_type: "adjustment", installment_count: 6, meta_ref: textoDeMarca({ cuenta: VISA, clave, centavos }), ...over });

  it("lo que debes no cambia, al céntimo", () => {
    expect(disponible(-2500.1)).toBe(2500.1);
    expect(disponible(300)).toBe(0);
    expect(reparto(-2500.1, 0, 1200)).toEqual({ saldoInicial: -1300.1, parte: -1200 });
    expect(reparto(-1300.1, -1200, 900)).toEqual({ saldoInicial: -1600.1, parte: -900 });
    expect([problema(0, 6, 10), problema(11, 6, 10), problema(10, 0, 10), problema(10, 61, 10), problema(10, 1, 10)]).toEqual(["monto", "pasa", "cuotas", "cuotas", null]);
  });
  it("la cuota y el monto se calculan uno del otro", () => {
    expect(cuotaDe(1200, 6)).toBe(200);
    expect(montoDeCuota(210.55, 6)).toBe(1263.3);
  });
  it("la próxima cuota es el pago abierto de la tarjeta, hoy incluido, y once más", () => {
    expect(proximasCuotas(DIAS, "2026-12-31").slice(0, 2)).toEqual(["2027-01-05", "2027-02-05"]);
    expect(proximasCuotas(DIAS, "2027-01-05")[0]).toBe("2027-01-05");
    expect(proximasCuotas(DIAS, "2027-01-06")).toHaveLength(12);
    expect(proximasCuotas({ corte: 10, pago: null }, "2026-12-31")).toEqual([]);
  });
  it("lee y escribe lo anotado igual que el iPhone", () => {
    expect(textoDeMarca({ cuenta: VISA, clave: "1A2B3C4D", centavos: 120000 })).toBe("saldoEnCuotas:AAAAAAAA-0000-4000-8000-000000000011:1A2B3C4D:120000");
    expect(leerMarca("saldoEnCuotas:AAAAAAAA-0000-4000-8000-000000000011:1A2B3C4D:120000")).toEqual({ cuenta: VISA, clave: "1A2B3C4D", centavos: 120000 });
    const texto = "saldoInicial:1A2B3C4D=120000,desempate=7,edicion=5,v9F=1,version=6";
    expect(textoDeDescontado(leerDescontado(texto)!)).toBe(texto);
    expect([leerDescontado(null), leerDescontado("saldoInicial:a=b"), leerDescontado("uso:x")]).toEqual([null, null, null]);
  });
  it("una parte de antes se reconoce por el segundo en que se creó", () => {
    expect(identidad(parte("x", 5000, { meta_ref: null }), VISA)).toEqual({ clave: `a${Date.parse("2026-08-01T17:00:00Z") / 1000}`, centavos: 5000 });
  });
  it("descuenta la parte que llegó de otro teléfono y devuelve la que consta devuelta", () => {
    const llego = saldoDeTarjeta([fila({ amount: -1000, meta_ref: "saldoInicial:A=20000" }), parte("A", 20000), parte("B", 30000)], VISA)!;
    expect([llego.porDescontar, llego.centavos, [...llego.lista.partes]]).toEqual([30000, -70000, [["A", 20000], ["B", 30000]]]);
    const devuelta = saldoDeTarjeta([fila({ amount: -1000, meta_ref: "saldoInicial:A=20000,vA=1" })], VISA)!;
    expect([devuelta.porDescontar, devuelta.centavos]).toEqual([-20000, -120000]);
    expect(saldoDeTarjeta([fila({ meta_ref: "saldoInicial:A=20000" }), parte("A", 20000)], VISA)!.porDescontar).toBeNull();
    expect(saldoDeTarjeta([fila({}), fila({ sync_id: "y" })], VISA)).toBeNull();
  });
});
