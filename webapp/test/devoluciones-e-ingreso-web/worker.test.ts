/** YAL-930: lo que la web lee para marcar un ingreso como devolución: los gastos que se ofrecen, el elegido y el detalle del ingreso. */
import { describe, expect, it } from "vitest";
import type { GastoElegido, TandaDeGastos } from "../../src/worker/lecturas/elegirGasto";
import { abrir, CENA, DE_ANA, DE_GRUPO, HOTEL, HUERFANA, INGRESO, NO_ESTA, TRASPASO, type Nube } from "../devoluciones-e-web-sql/nube";

const pedir = async (n: Nube, q: Record<string, string>) => {
  const r = await n.browser.request(`/api/registros?${new URLSearchParams(q).toString()}`);
  return [r.status, await r.json()] as const;
};
const todos = async (n: Nube) => {
  const tandas: TandaDeGastos[] = [];
  for (let tanda: string | null = ""; tanda !== null && tandas.length < 9; tanda = tandas[tandas.length - 1]!.siguiente) {
    const [s, t] = await pedir(n, { para: "devolucion", ...(tanda ? { tanda } : {}) });
    expect(s).toBe(200);
    tandas.push(t as TandaDeGastos);
  }
  return tandas;
};

describe("los gastos entre los que se busca", () => {
  it("van todos los tuyos, del más reciente al más antiguo, y ninguno dos veces", async () => {
    const tandas = await todos(await abrir());
    const gastos = tandas.flatMap((t) => t.gastos);
    const ids = gastos.map((g) => g.id);
    expect(ids).toEqual(expect.arrayContaining([CENA, HOTEL]));
    expect(new Set(ids).size).toBe(ids.length);
    for (const g of [DE_ANA, HUERFANA, INGRESO, DE_GRUPO, TRASPASO]) expect(ids).not.toContain(g);
    expect(gastos.every((g) => g.importe < 0)).toBe(true);
    const fechas = gastos.map((g) => g.fecha!);
    expect(fechas).toEqual([...fechas].sort().reverse());
  });

  it("la primera tanda trae los nombres para filtrar; las demás, no", async () => {
    const tandas = await todos(await abrir());
    expect(tandas.length).toBeGreaterThan(1);
    expect(tandas.map((t) => !!t.nombres)).toEqual(tandas.map((_, i) => i === 0));
    expect(tandas[0]!.nombres!.cuentas.length).toBeGreaterThan(0);
    expect(tandas[tandas.length - 1]!.gastos).toEqual([]);
  });

  it("una tanda inventada es un 400", async () => {
    const n = await abrir();
    for (const tanda of ["x", "2027-01-01T00:00:00Z|x", `2027-01-01T00:00:00Z",date.gt.0|${CENA}`]) expect((await pedir(n, { para: "devolucion", tanda }))[0]).toBe(400);
  });
});

describe("el gasto elegido", () => {
  const elegido = async (n: Nube, gasto: string, sin?: string) => (await pedir(n, { para: "devolucion", gasto, ...(sin ? { sin } : {}) }))[1] as GastoElegido;

  it("dice lo que te queda con lo que ya te devolvieron", async () => {
    const n = await abrir();
    expect(await elegido(n, CENA)).toMatchObject({ gasto: { id: CENA, nota: "Cena con amigos" }, mi_parte: 70, duda: 0 });
    expect(await elegido(n, HOTEL)).toMatchObject({ mi_parte: 200 });
  });

  it("al editar una devolución, la suya no cuenta", async () => {
    expect(await elegido(await abrir(), CENA, DE_ANA)).toMatchObject({ mi_parte: 100 });
  });

  it("lo que no puede recibir devoluciones llega sin gasto", async () => {
    const n = await abrir();
    for (const g of [DE_GRUPO, TRASPASO, INGRESO, NO_ESTA]) expect([g, (await elegido(n, g)).gasto]).toEqual([g, null]);
  });
});

describe("el detalle que abre la hoja de editar", () => {
  const detalle = async (id: string) => ((await pedir(await abrir(), { id, detalle: "1" }))[1] as { detalle: { devolucion_de?: string } }).detalle;
  it("una devolución trae su gasto; lo demás, no", async () => {
    expect((await detalle(DE_ANA)).devolucion_de).toBe(CENA);
    for (const id of [CENA, INGRESO, HUERFANA]) expect([id, (await detalle(id)).devolucion_de]).toEqual([id, undefined]);
  });
});
