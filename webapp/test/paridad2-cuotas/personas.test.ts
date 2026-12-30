/** Las ventas en la ficha de una persona, el nombre del comprador y las de Planificados (PAGO-09, PAGO-10 y PAGO-70). */
import { describe, expect, it } from "vitest";
import { cifra, SIN_GRUPO, TODOS, ventasEnFiltro } from "../../src/worker/lecturas/personas";
import { abrir, VENTA, ZONA, type Nube } from "./nube";

const ficha = async (n: Nube, nombre: string) => {
  const { personas } = await n.leer("/api/grupos");
  const p = [...personas.activas, ...personas.liquidadas].find((x: { nombre: string }) => x.nombre === nombre);
  return n.leer(`/api/grupos/detalle?id=${p.id}`);
};

describe("lo que alguien te debe por una venta", () => {
  it("Diego debe S/ 100 de una cena y S/ 1,500 de la venta: «te debe S/ 1,600»", async () => {
    const d = await ficha(await abrir(), "Diego");
    expect(d.ventas).toEqual([{ id: VENTA.iphone, titulo: "iPhone 13", divisa: "PEN", faltan: 1500 }]);
    expect(cifra(d.cortes, TODOS)).toMatchObject({ teDebe: [{ divisa: "PEN", importe: 100 }], debes: [] });
    expect(cifra(d.cortes, TODOS, d.ventas)).toMatchObject({ teDebe: [{ divisa: "PEN", importe: 1600 }], debes: [] });
  });

  it("sale en «Sin grupo» y no en el filtro de un grupo de verdad; lo cobrado del todo no sale", async () => {
    const n = await abrir();
    const d = await ficha(n, "Diego");
    expect(ventasEnFiltro(d.ventas, SIN_GRUPO)).toHaveLength(1);
    expect(ventasEnFiltro(d.ventas, ZONA.cusco)).toEqual([]);
    await n.pedir("/api/ventas/cobrar", { id: VENTA.iphone, monto: 1500, fecha: "2027-01-15" });
    expect((await ficha(n, "Diego")).ventas).toEqual([]);
  });

  it("si tú le debes, la venta lo compensa; en otra moneda va aparte", () => {
    const v = (faltan: number, divisa = "PEN") => ({ id: "x", titulo: "x", divisa, faltan });
    expect(cifra([], TODOS, [v(50), v(20, "USD")]).teDebe).toEqual([{ divisa: "PEN", importe: 50 }, { divisa: "USD", importe: 20 }]);
  });

  it("si las ventas no se pueden leer, la ficha sale igual", async () => {
    const n = await abrir();
    n.supabase.readerTables.delete("scheduled_payments");
    const d = await ficha(n, "Diego");
    expect(d.nombre).toBe("Diego");
    expect(d.ventas).toEqual([]);
  });
});

describe("a quién le vendiste", () => {
  it("la lista de grupos trae a tus personas con su nombre y el tuyo, sin las archivadas ni los grupos", async () => {
    expect((await (await abrir()).leer("/api/grupos")).personas.compradores).toEqual([
      { grupo: ZONA.diego, nombre: "Diego", miNombre: "Ana" },
      { grupo: ZONA.rosa, nombre: "Rosa", miNombre: "Ana" },
    ]);
  });

  it("las ventas solas, para Planificados", async () => {
    const { ventas } = await (await abrir()).leer("/api/ventas");
    expect(ventas.por_cobrar.map((v: { id: string }) => v.id).sort()).toEqual(Object.values(VENTA).sort());
    expect(ventas.por_cobrar.find((v: { id: string }) => v.id === VENTA.iphone)).toMatchObject({ persona: ZONA.diego, este_mes: 300 });
  });
});
