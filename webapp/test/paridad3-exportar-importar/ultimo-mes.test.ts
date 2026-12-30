/** REG-64 · «Empieza con tu último mes» en la web (YAL-865): lo que lee del banco y el saldo que deja (`Importar24Logica`). */
import { describe, expect, it } from "vitest";
import { lineasDeTexto } from "../../src/client/app/estadoDeCuentaPdf";
import { CUENTA_NUEVA, leerDelPdf, leerDeTabla, saldoObjetivo } from "../../src/client/app/importar/lecturaUltimoMes";
import { leerCsv } from "../../src/client/app/importarArchivo";

const O = { hoy: "2027-01-15", principal: "PEN", id: (n: number) => `f${n}` };
const pdf = (texto: string, tarjeta = false) => leerDelPdf([lineasDeTexto(texto)], { ...O, tarjeta, mdy: false });

describe("el PDF del banco", () => {
  it("los registros del mes, con el año que el banco no escribe y su signo", () => {
    const r = pdf("20/12 WONG MIRAFLORES -45.90\n02/01 ABONO HABERES 3,500.00");
    expect(r.filas.map((f) => [f.fecha, f.importe, f.divisa, f.cuenta])).toEqual([["2026-12-20", -45.9, "PEN", CUENTA_NUEVA], ["2027-01-02", 3500, "PEN", CUENTA_NUEVA]]);
    expect(r).toMatchObject({ divisa: "PEN", otraMoneda: 0 });
  });

  it("en una tarjeta, lo escrito en positivo es un consumo", () => {
    expect(pdf("20/12 WONG 45.90", true).filas[0]!.importe).toBe(-45.9);
  });

  it("la moneda es la del documento y lo que está en otra no entra: se cuenta", () => {
    const r = pdf("20/12 NETFLIX US$ -9.99\n21/12 SPOTIFY US$ -5.99\n22/12 WONG S/ -45.90");
    expect(r).toMatchObject({ divisa: "USD", otraMoneda: 1 });
    expect(r.filas).toHaveLength(2);
  });

  it("una portada no trae registros", () => {
    expect(pdf("Estimado cliente\nEstado de cuenta de diciembre").filas).toEqual([]);
  });
});

describe("el Excel o CSV", () => {
  const leer = (csv: string) => leerDeTabla(leerCsv(csv), { ...O, orden: "dmy", categorias: [{ id: "c", nombre: "Comida", es_ingreso: false, subcategorias: [{ id: "r", nombre: "Restaurantes" }] }] });

  it("todo va a la cuenta de la guía y las categorías que faltan se crean", () => {
    const r = leer("date,amount,currency,account,category,subcategory\n2027-01-02,-10,PEN,Otra,Comida,Restaurantes\n2027-01-03,-20,PEN,,Mascotas,Veterinario\n2027-02-01,-1,PEN,,,\n2027-01-04,-3,USD,,,\n2027-01-05,-4,PEN,,,")!;
    expect(r.filas.map((f) => [f.importe, f.cuenta])).toEqual([[-10, CUENTA_NUEVA], [-20, CUENTA_NUEVA], [-4, CUENTA_NUEVA]]);
    expect(r.subcategorias.map((s) => s.nombre)).toEqual(["Veterinario"]);
    expect(r).toMatchObject({ divisa: "PEN", otraMoneda: 1 });
  });

  it("sin fecha o sin monto no se puede leer", () => {
    expect(leer("Nombre,Ciudad\nAna,Lima")).toBeNull();
  });
});

describe("el saldo que queda", () => {
  it("en una cuenta nueva, el del banco; sin escribirlo, no se toca", () => {
    expect(saldoObjetivo({ nueva: true, delBanco: 3482.6, antes: null, enBandeja: 0 })).toBe(3482.6);
    expect(saldoObjetivo({ nueva: true, delBanco: null, antes: null, enBandeja: 0 })).toBeNull();
  });

  it("en una que ya existe, el que tenía hoy", () => {
    expect(saldoObjetivo({ nueva: false, delBanco: null, antes: 1200, enBandeja: 0 })).toBe(1200);
  });

  it("lo que va a la Bandeja se descuenta: al aprobarlo, cuadra", () => {
    expect(saldoObjetivo({ nueva: false, delBanco: null, antes: 1200, enBandeja: -45.9 })).toBe(1245.9);
    expect(saldoObjetivo({ nueva: true, delBanco: 100, antes: null, enBandeja: 0.1 + 0.2 })).toBe(99.7);
  });
});
