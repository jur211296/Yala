/** Traer un grupo de Splitwise o Tricount (GRU-19): los mismos casos que `YalaTests/ImportarGrupo/`, y el archivo de 80 gastos del ticket. */
import { describe, expect, it } from "vitest";
import { cerrarSaldos, deudasDe, ErrorDeImportar, filasDelCsv, importeDe, leerGrupo, monedasDe, nombreDelArchivo, ponibles, porEmparejar, propuestas, textoDelArchivo, type DeudaImportada, type Pendiente } from "../../src/client/app/importarGrupo";

const F = {
  splitwiseCusco: `Date,Description,Category,Cost,Currency,Jürgen,Ana,Luis,Pia
2026-03-01,Hotel en Cusco,Hotel,300.00,PEN,200.00,-100.00,0.00,-100.00
2026-03-02,"Cena, pisco y postre",Dining out,120.00,PEN,-30.00,90.00,-30.00,-30.00
2026-03-03,Taxi al aeropuerto,Taxi,40.00,PEN,-10.00,-10.00,30.00,-10.00
2026-03-04,Pia paid Jürgen,Payment,50.00,PEN,-50.00,0.00,0.00,50.00

2026-03-05,Total balance, , ,PEN,110.00,-20.00,0.00,-90.00`,
  splitwiseTwoCurrencies: `Date,Description,Category,Cost,Currency,Jürgen,Ana,Luis
2026-04-10,"Entradas a
Machu Picchu",Entertainment,90.00,PEN,60.00,-30.00,-30.00
2026-04-11,Tour en dólares,General,45.00,USD,-15.00,30.00,-15.00
,Total balance,,,PEN,60.00,-30.00,-30.00
,Total balance,,,USD,-15.00,30.00,-15.00`,
  splitwiseSemicolonComma: `Date;Description;Category;Cost;Currency;Marta;Joan;Pau
2026-05-01;Bocadillos;Food;25,00;EUR;12,50;-12,50;0,00
;Total balance;;;EUR;12,50;-12,50;0,00`,
  tricountPerPerson: `Title,Amount,Currency,Exchange rate,Amount in EUR,Paid by,Paid for Clara,Paid for Tomás,Paid for Inés,Date & time,Transaction type
Cena,90.00,EUR,1,90.00,Clara,30.00,30.00,30.00,2026-06-01 21:30,Normal
Taxi,20.00,EUR,1,20.00,Tomás,0.00,0.00,20.00,2026-06-02 08:00,Normal
Reembolso,25.00,EUR,1,25.00,Inés,25.00,0.00,0.00,2026-06-03 10:00,Money transfer
Devolución del hotel,30.00,EUR,1,30.00,Clara,10.00,10.00,10.00,2026-06-04 12:00,Income`,
  tricountList: `Paid by;Date;Title;Amount;Currency;Impacted to
Ana;2026-07-01;Super;10,00;USD;Ana, Bea, Caro
Bea;2026-07-02;Helados;6,00;USD;Ana, Caro`,
  tricountShareInDefaultCurrency: `Title,Amount,Currency,Amount in EUR,Paid by,Share Dan,Share Eva,Date
Cena de despedida,100.00,USD,90.00,Dan,30.00,60.00,2026-08-01`,
  splitwiseTotalWithDateInGerman: `Datum,Beschreibung,Kategorie,Kosten,Währung,Lena,Max
2026-02-01,Pizza,Essen,30.00,EUR,15.00,-15.00
2026-02-02,Gesamtbilanz, , ,EUR,15.00,-15.00`,
  splitwiseSameName: `Date,Description,Category,Cost,Currency,Carlos,Carlos
2026-02-01,Taxi,Taxi,20.00,USD,10.00,-10.00`,
  tricountRounding: `Title,Amount,Currency,Paid by,Paid for Ana,Paid for Bea,Paid for Caro,Date
Super,10.00,USD,Ana,3.33,3.33,3.33,2026-07-01
Anulado,0.00,USD,Bea,0.00,0.00,0.00,2026-07-02`,
  notAnExport: `Fecha,Comercio,Monto
2026-01-01,Wong,25.00`,
  unknownCurrency: `Date,Description,Category,Cost,Currency,A,B
2026-01-01,Algo,General,10.00,XYZ,5.00,-5.00`,
  rowDoesNotAddUp: `Date,Description,Category,Cost,Currency,A,B
2026-01-01,Algo,General,10.00,USD,5.00,-4.00`,
  onlyHeaderAndTotal: `Date,Description,Category,Cost,Currency,A,B
,Total balance,,,USD,0.00,0.00`,
};

function fallo(f: () => unknown) {
  try {
    f();
  } catch (e) {
    if (e instanceof ErrorDeImportar) return e.fallo;
    throw e;
  }
  return null;
}
const sin0 = (s: Record<string, Record<string, number>>) =>
  Object.fromEntries(Object.entries(s).map(([d, m]) => [d, Object.fromEntries(Object.entries(m).filter(([, v]) => v !== 0))]).filter(([, m]) => Object.keys(m as object).length > 0));
const tras = (deudas: readonly DeudaImportada[]) => {
  const out: Record<string, Record<string, number>> = {};
  for (const d of deudas) {
    const m = (out[d.moneda] ??= {});
    m[d.aQuien] = (m[d.aQuien] ?? 0) + d.centimos;
    m[d.debe] = (m[d.debe] ?? 0) - d.centimos;
  }
  return out;
};

describe("los lectores dan los mismos saldos que la otra app", () => {
  it("Splitwise, una moneda", () => {
    const g = leerGrupo(F.splitwiseCusco, "viaje-a-cusco_2026-03-05_export.csv");
    expect(g).toEqual({ origen: "splitwise", nombre: "Viaje a cusco", personas: ["Jürgen", "Ana", "Luis", "Pia"], gastos: 3, pagos: 1, desde: "2026-03-01", hasta: "2026-03-04", saldos: { PEN: { Jürgen: 11_000, Ana: -2_000, Luis: 0, Pia: -9_000 } } });
  });
  it("Splitwise, dos monedas y una descripción con salto de línea", () => {
    const g = leerGrupo(F.splitwiseTwoCurrencies, null);
    expect(g.saldos).toEqual({ PEN: { Jürgen: 6_000, Ana: -3_000, Luis: -3_000 }, USD: { Jürgen: -1_500, Ana: 3_000, Luis: -1_500 } });
    expect([g.gastos, monedasDe(g)]).toEqual([2, ["PEN", "USD"]]);
  });
  it("Splitwise con punto y coma y coma decimal, en alemán y con dos personas que se llaman igual", () => {
    expect(leerGrupo(F.splitwiseSemicolonComma, null).saldos).toEqual({ EUR: { Marta: 1_250, Joan: -1_250, Pau: 0 } });
    expect(leerGrupo(F.splitwiseTotalWithDateInGerman, null)).toMatchObject({ gastos: 1, saldos: { EUR: { Lena: 1_500, Max: -1_500 } } });
    expect(leerGrupo(F.splitwiseSameName, null).saldos).toEqual({ USD: { Carlos: 1_000, "Carlos (2)": -1_000 } });
  });
  it("Tricount: por columnas, por lista, en la moneda del tricount y con redondeo", () => {
    expect(leerGrupo(F.tricountPerPerson, null)).toMatchObject({ origen: "tricount", personas: ["Clara", "Tomás", "Inés"], gastos: 3, pagos: 1, saldos: { EUR: { Clara: 1_500, Tomás: 0, Inés: -1_500 } } });
    expect(leerGrupo(F.tricountList, null).saldos).toEqual({ USD: { Ana: 366, Bea: 267, Caro: -633 } });
    expect(leerGrupo(F.tricountShareInDefaultCurrency, null).saldos).toEqual({ EUR: { Dan: 6_000, Eva: -6_000 } });
    expect(leerGrupo(F.tricountRounding, null)).toMatchObject({ gastos: 1, saldos: { USD: { Ana: 666, Bea: -333, Caro: -333 } } });
  });
  it("un CSV de Splitwise con 80 gastos y una deuda pendiente", () => {
    const filas = Array.from({ length: 80 }, (_, i) => `2026-0${1 + (i % 9)}-1${i % 10},Gasto ${i},General,${(9 + i / 100).toFixed(2)},PEN,${((9 + i / 100) * 0.5).toFixed(2)},-${((9 + i / 100) * 0.5).toFixed(2)}`);
    const g = leerGrupo(["Date,Description,Category,Cost,Currency,Ana,Bruno", ...filas, "2026-09-30,Total balance, , ,PEN,1.00,-1.00"].join("\n"), "Depa.csv");
    const esperado = Math.round(Array.from({ length: 80 }, (_, i) => Number(((9 + i / 100) * 0.5).toFixed(2)) * 100).reduce((a, b) => a + b, 0));
    expect([g.gastos, g.saldos]).toEqual([80, { PEN: { Ana: esperado, Bruno: -esperado } }]);
  });
  it("lo que no se puede leer dice por qué", () => {
    expect(fallo(() => leerGrupo(F.notAnExport, null))).toEqual({ tipo: "formato" });
    expect(fallo(() => leerGrupo(F.unknownCurrency, null))).toEqual({ tipo: "moneda", moneda: "XYZ" });
    expect(fallo(() => leerGrupo(F.rowDoesNotAddUp, null))).toEqual({ tipo: "fila", fila: 2 });
    expect(fallo(() => leerGrupo(F.onlyHeaderAndTotal, null))).toEqual({ tipo: "vacio" });
    expect(fallo(() => leerGrupo("Date,Description,Category,Cost,Currency,A,B\n2026-01-01,Algo,General,10.00,USD,cinco,-5.00", null))).toEqual({ tipo: "monto", fila: 2 });
    expect(fallo(() => cerrarSaldos(new Map([["USD", new Map([["A", 10_000_000], ["B", -5_000_000]])]])))).toEqual({ tipo: "saldos", moneda: "USD" });
    expect(fallo(() => textoDelArchivo(new Uint8Array([0, 0, 0xd8, 0])))).toEqual({ tipo: "archivo" });
    expect(textoDelArchivo(new Uint8Array([0x4a, 0x6f, 0x73, 0xe9]))).toBe("José");
  });
  it("un céntimo suelto lo absorbe el saldo mayor", () => {
    expect(cerrarSaldos(new Map([["USD", new Map([["A", 10_005_000], ["B", -10_000_000]])]]))).toEqual({ USD: { A: 1_000, B: -1_000 } });
  });
});

describe("el CSV, los importes y los nombres", () => {
  it.each([["-15.00", -15], ["1,234.56", 1234.56], ["1.234,56", 1234.56], ["12,5", 12.5], ["1,234", 1234], ["1.234.567", 1234567], ["(3.00)", -3], ["S/ 20", 20], ["+7", 7], ["0.00", 0], ["US$ 1 000,50", 1000.5], ["S/. 20", 20], ["kr. 100", 100], ["20 USD", 20], ["-S/ 5", -5]])("%s", (crudo, v) => {
    expect(importeDe(crudo)).toBe(Math.round(v * 1e6));
  });
  it.each(["", "abc", "1-2", "--"])("«%s» no es un importe", (crudo) => expect(importeDe(crudo)).toBeNull());
  it("comillas escapadas, salto de línea dentro, BOM y tabulador", () => {
    expect(filasDelCsv('a,"b ""c""","d\ne"\r\n1,2,3')).toEqual([["a", 'b "c"', "d\ne"], ["1", "2", "3"]]);
    expect(filasDelCsv("\uFEFFx\ty\n1\t2")).toEqual([["x", "y"], ["1", "2"]]);
  });
  it.each([["viaje-a-cusco_2026-03-05_export.csv", "Viaje a cusco"], ["Transactions Depa Miraflores.csv", "Depa Miraflores"], ["tricount_casa_playa.csv", "Casa playa"], ["2026-01-01_export.csv", null]])("%s", (a, n) => expect(nombreDelArchivo(a)).toBe(n));
});

describe("de los saldos a los saldos iniciales", () => {
  it.each(["splitwiseCusco", "splitwiseTwoCurrencies", "splitwiseSemicolonComma", "tricountPerPerson", "tricountList", "tricountShareInDefaultCurrency"] as const)("%s: cada persona queda con su saldo, sin repetir pareja", (k) => {
    const g = leerGrupo(F[k], null);
    const deudas = deudasDe(g.saldos);
    expect(sin0(tras(deudas))).toEqual(sin0(g.saldos));
    expect(new Set(deudas.map((d) => [d.moneda, d.debe, d.aQuien].join("|"))).size).toBe(deudas.length);
    expect(deudas.every((d) => d.centimos > 0)).toBe(true);
  });
  it("emparejar por partes: solo lo que tiene a sus dos personas en el grupo", () => {
    const g = leerGrupo(F.splitwiseCusco, null);
    const p: Pendiente = { origen: g.origen, personas: g.personas, deudas: deudasDe(g.saldos), quienEs: { Jürgen: "m1" } };
    expect(p.deudas.map((d) => [d.debe, d.aQuien, d.centimos])).toEqual([["Pia", "Jürgen", 9_000], ["Ana", "Jürgen", 2_000]]);
    expect([ponibles(p, new Set(["m1"])), porEmparejar(p, new Set(["m1"]))]).toEqual([[], ["Ana", "Pia"]]);
    p.quienEs.Pia = "m2";
    expect(ponibles(p, new Set(["m1"]))).toEqual([]);
    expect(ponibles(p, new Set(["m1", "m2"])).map((x) => [x.debe, x.aQuien])).toEqual([["m2", "m1"]]);
    p.deudas[0]!.puesta = true;
    expect([ponibles(p, new Set(["m1", "m2"])), porEmparejar(p, new Set(["m1", "m2"]))]).toEqual([[], ["Ana"]]);
  });
  it("propone a alguien solo si no hay duda", () => {
    const miembros = [["m1", "Ana María"], ["m2", "luis"], ["m3", "Pía"], ["m4", "Pia"]].map(([clave, nombre]) => ({ clave: clave!, nombre: nombre! }));
    expect(propuestas(["Yo", "Luis", "Pia", "Ana"], miembros, { Yo: "m9" })).toEqual({ Luis: "m2" });
  });
});
