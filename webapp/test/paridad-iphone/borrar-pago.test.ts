/**
 * PAGO-07 (29-dic-2026): borrar un pago planificado no borra registros y quita su borrador pendiente, y se puede deshacer
 * unos segundos. De punta a punta por `app.ts` con la Bandeja de ejemplo: «Alquiler», S/ 1,500, con su borrador pendiente.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { borradoAplazado } from "../../src/client/app/borradoAplazado";
import type { MesDePagos } from "../../src/worker/lecturas/pagos";
import { ALQUILER, D, montar, NETFLIX, tocar } from "../paridad-bandeja/montaje";

const funciones = (l: { fn: string }[]) => l.map((x) => x.fn);

describe("borrar un pago en la nube", () => {
  it("borra el pago y su borrador pendiente, y ningún registro", async () => {
    const { post, llamadas } = await montar();
    expect(await post("/api/pagos/borrar", { id: ALQUILER })).toEqual({ status: 200, body: { id: ALQUILER, borrada: true } });
    expect(funciones(llamadas)).toEqual(["web_delete_scheduled_payment", "web_discard_linked_draft", "web_delete_draft"]);
    expect(llamadas[1]!.args).toMatchObject({ p_sync_id: D.alquiler, p_occurrence: null, p_payment: null });
    expect(llamadas[2]!.args.p_sync_id).toBe(D.alquiler);
    expect(String(llamadas[2]!.args.p_row_hlc) > String(llamadas[1]!.args.p_row_hlc)).toBe(true);
  });

  it("un pago sin borradores: solo el pago", async () => {
    const { post, llamadas } = await montar();
    await post("/api/pagos/borrar", { id: NETFLIX });
    expect(funciones(llamadas)).toEqual(["web_delete_scheduled_payment"]);
  });

  it("un borrador unido a otro aviso se queda: dentro lleva una compra por revisar", async () => {
    const { post, llamadas } = await montar({ cambiar: tocar("inbox_draft_links", D.unido, { payment_ref: NETFLIX }) });
    await post("/api/pagos/borrar", { id: NETFLIX });
    expect(funciones(llamadas)).toEqual(["web_delete_scheduled_payment"]);
  });

  it("si la base no deja borrar el pago, su borrador no se toca", async () => {
    const { post, llamadas } = await montar({ responder: () => Response.json({ code: "P0001", message: "yala_not_allowed" }, { status: 400 }) });
    expect((await post("/api/pagos/borrar", { id: ALQUILER })).status).toBe(403);
    // La segunda es la de uno compartido con un grupo (web9_23): si tampoco lo deja, se queda como estaba.
    expect(funciones(llamadas)).toEqual(["web_delete_scheduled_payment", "web_delete_shared_payment"]);
  });

  it("si el borrador falla, o la nube no tiene web9_01, el pago queda borrado igual", async () => {
    const falla = await montar({ responder: (l) => (l.fn === "web_discard_linked_draft" ? Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }) : undefined) });
    expect((await falla.post("/api/pagos/borrar", { id: ALQUILER })).status).toBe(200);
    expect(funciones(falla.llamadas)).toEqual(["web_delete_scheduled_payment", "web_discard_linked_draft"]);
    const sin = await montar({ sinSql: true });
    expect((await sin.post("/api/pagos/borrar", { id: ALQUILER })).status).toBe(200);
    expect(funciones(sin.llamadas)).toEqual(["web_delete_scheduled_payment"]);
  });

  it("mientras espera su borrado, no sale en el mes ni cuenta en los totales", async () => {
    const { browser } = await montar();
    const mes = async (q = "") => (await (await browser.request(`/api/pagos/mes${q}`)).json()) as MesDePagos;
    const [con, sin] = [await mes(), await mes(`?sin=${ALQUILER}`)];
    expect(con.fechas.some((f) => f.id === ALQUILER)).toBe(true);
    expect(sin.fechas.some((f) => f.id === ALQUILER)).toBe(false);
    expect(sin.fechas.some((f) => f.id === NETFLIX)).toBe(true);
    expect(con.totales.todos.por_pagar - sin.totales.todos.por_pagar).toBe(1500);
  });
});

describe("«Deshacer»", () => {
  beforeEach(() => void vi.useFakeTimers());
  afterEach(() => void vi.useRealTimers());

  const montaje = (borrar = vi.fn(async (_: string): Promise<unknown> => undefined)) => {
    const alEsperar = vi.fn();
    const alTerminar = vi.fn();
    return { borrar, alEsperar, alTerminar, b: borradoAplazado({ borrar, alEsperar, alTerminar, plazoMs: 5000 }) };
  };

  it("a tiempo, no se borra nada", async () => {
    const { b, borrar, alEsperar } = montaje();
    b.pedir("a");
    await vi.advanceTimersByTimeAsync(4900);
    b.deshacer();
    await vi.advanceTimersByTimeAsync(10_000);
    expect(borrar).not.toHaveBeenCalled();
    expect(alEsperar.mock.calls).toEqual([["a"], [null]]);
  });

  it("al pasar el plazo se borra una vez, y salir de la pantalla borra ya", async () => {
    const { b, borrar, alTerminar } = montaje();
    b.pedir("a");
    await vi.advanceTimersByTimeAsync(5000);
    b.terminar();
    expect(borrar.mock.calls).toEqual([["a"]]);
    expect(alTerminar).toHaveBeenCalledWith(null);
    b.pedir("b");
    b.terminar();
    expect(borrar.mock.calls).toEqual([["a"], ["b"]]);
  });

  it("otro borrado mientras uno espera: el primero se borra y el segundo tiene su plazo", async () => {
    const { b, borrar, alEsperar } = montaje();
    b.pedir("a");
    await vi.advanceTimersByTimeAsync(3000);
    b.pedir("b");
    await vi.advanceTimersByTimeAsync(4000);
    expect(borrar.mock.calls).toEqual([["a"]]);
    expect(alEsperar.mock.lastCall).toEqual(["b"]);
    await vi.advanceTimersByTimeAsync(1000);
    expect(borrar.mock.calls).toEqual([["a"], ["b"]]);
  });

  it("si la nube no lo borra, el pago vuelve y se dice por qué", async () => {
    const error = new Error("no");
    const { b, alEsperar, alTerminar } = montaje(vi.fn(async () => Promise.reject(error)));
    b.pedir("a");
    await vi.advanceTimersByTimeAsync(5000);
    expect(alEsperar.mock.lastCall).toEqual([null]);
    expect(alTerminar).toHaveBeenCalledWith(error);
  });
});
