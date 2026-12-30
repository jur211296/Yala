/** Pasar un registro a un grupo (REG-19): lo que la web le pide al gateway. El monto, la moneda y la fecha salen del registro. */
import { describe, expect, it } from "vitest";
import type { GroupsWriterBinding, WebMoveRecordInput, WebWriteResult } from "../../src/worker/groupsWrite";
import { parseMoveRecord } from "../../src/worker/groupsWrite";
import { T } from "../paridad2-registros/datos";
import { abrir, G, pedir } from "./nube";

const GASTO = "0f8e2c1a-1111-4222-8333-444455556666";
const cuerpo = (registro: string, over: object = {}) => ({ registro, grupo: "SplitGroup-cusco", id: GASTO, descripcion: "Cena", participantes: ["m-ana", "m-beto"], ...over });

describe("lo que se manda", () => {
  it("la página no decide el monto, la moneda, la fecha ni quién pagó", () => {
    const registro = { id: T.viaje, importe: 30, divisa: "PEN", fecha: "2027-01-14T17:00:00.000Z", categoria: "Otros" };
    expect(parseMoveRecord(cuerpo(T.viaje, { importe: 1, divisa: "USD", fecha: "2020-01-01", pagadoPor: "m-beto" }), registro)).toEqual({
      ok: true,
      value: { groupId: "SplitGroup-cusco", id: GASTO, description: "Cena", amount: 30, currency: "PEN", date: "2027-01-14T17:00:00.000Z", participants: ["m-ana", "m-beto"], record: T.viaje, category: "Otros" },
    });
    expect(parseMoveRecord(cuerpo(T.viaje, { descripcion: " " }), registro)).toEqual({ ok: false, campo: "descripcion" });
  });

  it("sin el gateway nuevo dice que todavía no se puede y no escribe nada", async () => {
    const m = await abrir();
    expect(await pedir(m, "/api/grupos/registro", cuerpo(T.viaje))).toEqual([409, { error: "escritura_apagada" }]);
    expect(m.fila(T.viaje).split_expense_id).toBeNull();
  });
});

describe("con el gateway", () => {
  const conGateway = async (r: WebWriteResult = { ok: true, status: "applied" }) => {
    const pedidos: WebMoveRecordInput[] = [];
    const m = await abrir({ gateway: { moveRecord: async (_t: string, i: WebMoveRecordInput) => (pedidos.push(i), r) } as unknown as GroupsWriterBinding });
    return { m, pedidos };
  };
  it("lee el registro y pide el gasto con lo suyo", async () => {
    const { m, pedidos } = await conGateway();
    expect(await pedir(m, "/api/grupos/registro", cuerpo(T.viaje))).toEqual([201, { estado: "hecho" }]);
    expect(pedidos).toEqual([{ groupId: "SplitGroup-cusco", id: GASTO, description: "Cena", amount: 30, currency: "PEN", date: "2027-01-14T17:00:00.000Z", participants: ["m-ana", "m-beto"], record: T.viaje, category: "Otros" }]);
  });
  it("un ingreso, una transferencia, un ajuste o uno que no está no llegan al gateway", async () => {
    const { m, pedidos } = await conGateway();
    for (const id of [T.entra, T.sale, T.ajuste, T.prestamo]) expect(await pedir(m, "/api/grupos/registro", cuerpo(id))).toEqual([403, { error: "no_permitido", motivo: "registro" }]);
    expect((await pedir(m, "/api/grupos/registro", cuerpo(GASTO)))[0]).toBe(404);
    expect((await pedir(m, "/api/grupos/registro", cuerpo("x")))[0]).toBe(400);
    expect(pedidos).toHaveLength(0);
  });
  it("lo que rechaza la base llega con su motivo", async () => {
    const { m } = await conGateway({ ok: false, error: "not_allowed", detail: "record" });
    expect(await pedir(m, "/api/grupos/registro", cuerpo(G.super))).toEqual([403, { error: "no_permitido", motivo: "registro" }]);
  });
});
