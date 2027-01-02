/** YAL-931 en el Worker: «Mi parte» en cada fila y en el detalle, las devoluciones que quedarían sueltas y la unión en el archivo. */
import { describe, expect, it } from "vitest";
import { abrir as abrirBase, BOLSA, CAT, CENA, DE_ANA, DE_GRUPO, HOTEL, HUERFANA, INGRESO, SUB, type Fila, type Nube } from "../devoluciones-e-web-sql/nube";
import { registro, WISE } from "../paridad2-pagos-metas/nube";

const id = (x: number) => `dddddddd-0000-4000-8931-${String(x).padStart(12, "0")}`;
const LUIS = id(1);
const BETO = id(2);
const TAXI = id(3);
const CARLA = id(4);
const NUEVA_YORK = id(5);
const DIEGO = id(6);
const casa = { category_ref: CAT.casa, subcategory_ref: SUB.servicios };

/** S/ 100 pagados y S/ 85 devueltos (30 + 30 + 25), un taxi con 10 de más y una cena en dólares devuelta en soles. */
async function abrir(mas: Fila[] = [], o: { sin9_35?: boolean } = {}): Promise<Nube> {
  const n = await abrirBase(o);
  const filas = n.tabla("tx_items");
  const filaBase = filas[0]!;
  for (const f of [
    registro(LUIS, "2027-01-11", 30, "Luis", { ...casa, refund_bag_id: BOLSA }),
    registro(BETO, "2027-01-12", 25, "Beto Yape", { ...casa, refund_bag_id: BOLSA }),
    registro(TAXI, "2027-01-07", -50, "Taxi", { ...casa, refund_bag_id: "TAXI" }),
    registro(CARLA, "2027-01-08", 60, "Carla", { ...casa, refund_bag_id: "TAXI" }),
    registro(NUEVA_YORK, "2027-01-06", -40, "Cena en Nueva York", { ...casa, currency_code: "USD", amount_in_preferred_currency: -160, exchange_rate: 4, account_ref: WISE, refund_bag_id: "NY" }),
    registro(DIEGO, "2027-01-09", 72, "Diego", { ...casa, refund_bag_id: "NY" }),
    ...mas,
  ]) filas.push({ ...filaBase, ...f, user_id: filaBase.user_id, deleted: false });
  return n;
}
const lista = async (n: Nube): Promise<Map<string, any>> => new Map((await n.leer("/api/registros?periodo=mes")).movimientos.map((m: any) => [m.id, m]));
const detalle = async (n: Nube, x: string) => (await n.leer(`/api/registros?id=${x}&detalle=1`)).detalle;

describe("cada fila", () => {
  it("el gasto trae «Mi parte» y la devolución, su gasto", async () => {
    const m = await lista(await abrir());
    expect(m.get(CENA)).toMatchObject({ importe: -100, mi_parte: { importe: 15, aprox: false } });
    for (const d of [DE_ANA, LUIS, BETO]) expect(m.get(d).devolucion).toEqual({ gasto: CENA, nombre: "Cena con amigos" });
    expect(m.get(DE_ANA).mi_parte).toBeUndefined();
  });
  it("si te devolvieron de más, lo que queda es negativo; en otra moneda, aproximado", async () => {
    const m = await lista(await abrir());
    expect(m.get(TAXI).mi_parte).toEqual({ importe: -10, aprox: false });
    expect(m.get(NUEVA_YORK).mi_parte.aprox).toBe(true);
    expect(m.get(NUEVA_YORK).mi_parte.importe).toBeGreaterThan(0);
    expect(m.get(NUEVA_YORK).mi_parte.importe).toBeLessThan(40);
  });
  it("sin unión, huérfana o de grupo: como siempre", async () => {
    const n = await abrir();
    n.fila("tx_items", DE_GRUPO).refund_bag_id = "G";
    n.tabla("tx_items").push({ ...n.fila("tx_items", DE_ANA), sync_id: id(9), refund_bag_id: "G" });
    const m = await lista(n);
    for (const x of [HOTEL, INGRESO, HUERFANA, DE_GRUPO]) {
      expect(m.get(x).mi_parte).toBeUndefined();
      expect(m.get(x).devolucion).toBeUndefined();
    }
    expect(m.get(id(9)).devolucion).toMatchObject({ gasto: DE_GRUPO });
  });
  it("con dos gastos en la misma unión solo manda el más antiguo", async () => {
    const m = await lista(await abrir([registro(id(8), "2027-01-13", -20, "Copia", { ...casa, refund_bag_id: BOLSA })]));
    expect(m.get(CENA).mi_parte).toBeDefined();
    expect(m.get(id(8)).mi_parte).toBeUndefined();
  });
});

describe("el detalle", () => {
  it("S/ 100 pagados y S/ 85 devueltos: te quedan S/ 15, con cada devolución", async () => {
    const d = await detalle(await abrir(), CENA);
    expect(d.mi_parte).toMatchObject({ total: 100, devuelto: 85, mi_parte: 15, de_mas: 0, devuelto_aprox: false });
    expect(d.mi_parte.devoluciones.map((x: any) => [x.nombre, x.importe, x.fecha]).sort()).toEqual([["Ana", 30, "2027-01-11"], ["Beto Yape", 25, "2027-01-12"], ["Luis", 30, "2027-01-11"]]);
  });
  it("la devolución trae el día de su gasto; lo demás, nada", async () => {
    const n = await abrir();
    expect((await detalle(n, DE_ANA)).gasto).toEqual({ id: CENA, fecha: "2027-01-10" });
    const hotel = await detalle(n, HOTEL);
    expect([hotel.gasto, hotel.mi_parte]).toEqual([undefined, undefined]);
  });
  it("lo devuelto de más, y lo que llegó en otra moneda", async () => {
    const n = await abrir();
    expect((await detalle(n, TAXI)).mi_parte).toMatchObject({ mi_parte: -10, de_mas: 10 });
    expect((await detalle(n, NUEVA_YORK)).mi_parte).toMatchObject({ mi_parte_aprox: true, devoluciones: [{ id: DIEGO, original: { importe: 72, divisa: "PEN" } }] });
  });
});

describe("al eliminar", () => {
  const ver = async (n: Nube, ids: string[]) => n.pedir("/api/movimientos/devoluciones/ver", { ids });
  it("dice cuáles quedarían sueltas; las ya elegidas no cuentan", async () => {
    const n = await abrir();
    const [, todas] = await ver(n, [CENA]);
    expect([...todas.sueltas].sort()).toEqual([DE_ANA, LUIS, BETO].sort());
    expect(todas.reembolsos).toBe("Reembolsos");
    expect((await ver(n, [CENA, DE_ANA]))[1].sueltas).toHaveLength(2);
    expect((await ver(n, [DE_ANA]))[1].sueltas).toEqual([]);
  });
  it("sin el SQL aplicado, se dice que está apagada y se elimina como siempre", async () => {
    expect((await ver(await abrir([], { sin9_35: true }), [CENA]))[1]).toEqual({ error: "escritura_apagada" });
  });
});

describe("el archivo", () => {
  it("el gasto y sus devoluciones llevan el mismo refund_id; lo demás, vacío", async () => {
    const r = await (await abrir()).leer("/api/registros?periodo=mes&exportar=1");
    const de = new Map<string, string>(r.movimientos.map((m: any) => [m.nota, (r.columnas?.[m.id] ?? m.columnas)?.refund_id]));
    expect(de.get("Cena con amigos")).toBe(BOLSA);
    expect([de.get("Ana"), de.get("Beto Yape")]).toEqual([BOLSA, BOLSA]);
    expect(de.get("Beto")).toBe("");
  });
});
