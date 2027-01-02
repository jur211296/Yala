/**
 * Devoluciones de gastos desde ChatGPT y Yala IA (YAL-932). Lo que fija, por gravedad si se rompiera:
 *  - S/ 100 con S/ 85 devueltos: 15 de gasto en el mes del gasto y 0 de ingreso, con `buscar_movimientos` diciendo lo mismo;
 *  - una devolución pedida por chat solo deja un borrador en la cola, con el gasto que nombró la persona; nunca escribe en la nube;
 *  - con varios gastos posibles no se crea nada: se enseñan para elegir. Con ninguno, un error;
 *  - nada se deduce: un ingreso sin `devolucion_de` sigue siendo un ingreso normal, aunque haya un gasto del mismo monto.
 */
import { describe, expect, it } from "vitest";
import type { TxRow } from "../../src/logic/types";
import { account, category, subcategory, tx, uuid } from "../fixtures";
import { FakeQueue } from "../fakeQueue";
import { callTool, connect, isDataRead, world } from "../helpers";

const [VISA, SUELDO, GRUPOS] = [uuid(9501), uuid(9502), uuid(9503)];
const [COMIDA, INGRESOS] = [uuid(9511), uuid(9512)];
const [CENAS, DELIVERY, SALARIO] = [uuid(9521), uuid(9522), uuid(9523)];
const [CENA, RAPPI, PEDIDO, YAPE] = [uuid(9531), uuid(9532), uuid(9533), uuid(9534)];
const VENTA = uuid(9541);

const mov = (dia: string, amount: number, o: Partial<TxRow> = {}) =>
  tx({
    date: `${dia}T17:00:00Z`, local_day: dia, amount, account_ref: VISA, category_ref: COMIDA, subcategory_ref: CENAS,
    preferred_currency_code: "PEN", amount_in_preferred_currency: amount, ...o,
  });

const MESA = [
  mov("2026-12-30", -100, { sync_id: CENA, note: "Cena con amigos", refund_bag_id: "mesa" }),
  mov("2027-01-02", 60, { sync_id: YAPE, note: "Yape de Ana", account_ref: SUELDO, refund_bag_id: "mesa" }),
  mov("2027-01-03", 25, { note: "Yape de Luis", account_ref: SUELDO, refund_bag_id: "mesa" }),
];
const DELIVERIES = [
  mov("2026-12-28", -40, { sync_id: RAPPI, note: "Rappi", subcategory_ref: DELIVERY }),
  mov("2026-12-20", -55, { sync_id: PEDIDO, note: "Delivery de sushi" }),
];

/** Lo que PostgREST haría con los filtros que pide esta herramienta: el doble de Supabase no filtra. */
function filtrar(filas: TxRow[], search: string): TxRow[] {
  const ids = (v: string) => v.replace(/^\(|\)$/g, "").split(",").map((x) => x.replace(/"/g, ""));
  return filas.filter((t) => {
    const f = t as unknown as Record<string, unknown>;
    for (const [k, v] of new URLSearchParams(search)) {
      if (["select", "order", "limit", "offset", "deleted"].includes(k)) continue;
      if (k === "or") {
        const texto = /note\.ilike\."\*(.*?)\*"/.exec(v)?.[1]?.toLowerCase();
        const cats = /category_ref\.in\.\(([^)]*)\)/.exec(v.replace(/subcategory_ref\.in\.\([^)]*\)/, ""))?.[1]?.split(",") ?? [];
        const subs = /subcategory_ref\.in\.\(([^)]*)\)/.exec(v)?.[1]?.split(",") ?? [];
        if (!((texto && (t.note ?? "").toLowerCase().includes(texto)) || cats.includes(t.category_ref ?? "") || subs.includes(t.subcategory_ref ?? ""))) return false;
      } else if (v === "is.null") {
        if (f[k] != null) return false;
      } else if (v === "not.is.null") {
        if (f[k] == null) return false;
      } else if (v.startsWith("in.")) {
        if (!ids(v.slice(3)).includes(String(f[k]))) return false;
      } else if (v.startsWith("eq.")) {
        if (f[k] !== v.slice(3)) return false;
      } else if (v === "lt.0") {
        if (!(Number(f[k]) < 0)) return false;
      } else if (/^(gte|lt)\.\d{4}-/.test(v)) {
        const [op, dia] = [v.split(".")[0], v.slice(v.indexOf(".") + 1)];
        if (op === "gte" ? String(f[k]) < dia : String(f[k]) >= dia) return false;
      }
    }
    return true;
  }).sort((a, b) => String(b.date).localeCompare(String(a.date)));
}

async function conectado(filas: TxRow[], extra: Record<string, unknown[]> = {}) {
  const queue = new FakeQueue();
  const w = await world({ env: { CONNECTOR_DRAFTS: queue }, now: () => new Date("2027-01-05T20:00:00Z") });
  const { tokens } = await connect(w);
  w.supabase.rows = {
    accounts: [account({ sync_id: VISA, name: "Visa" }), account({ sync_id: SUELDO, name: "Cuenta sueldo" }), account({ sync_id: GRUPOS, name: "Viaje", is_system_account: true })],
    categories: [category({ sync_id: COMIDA, name: "Comida" }), category({ sync_id: INGRESOS, name: "Ingresos", is_income: true })],
    subcategories: [
      subcategory({ sync_id: CENAS, name: "Cenas", category_ref: COMIDA }),
      subcategory({ sync_id: DELIVERY, name: "Delivery", category_ref: COMIDA }),
      subcategory({ sync_id: SALARIO, name: "Salario", category_ref: INGRESOS }),
    ],
    tags: [], exchange_rates: [], inbox_drafts: [], scheduled_payments: [],
    user_preferences: [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }],
    ...extra,
  };
  Object.defineProperty(w.supabase.rows, "tx_items", {
    enumerable: true,
    get: () => filtrar(filas, w.supabase.calls.filter((c) => c.path.endsWith("/tx_items")).at(-1)?.search ?? ""),
  });
  const pedir = async (nombre: string, args: Record<string, unknown>) => {
    const { body } = await callTool(w, tokens.access_token, nombre, args);
    const text = body?.result.content[0]?.text ?? "";
    return { error: body?.result.isError === true, text, data: (body?.result.isError ? {} : JSON.parse(text)) as Record<string, any> };
  };
  return { pedir, queue, w };
}

describe("las cifras del conector", () => {
  it("S/ 100 con S/ 85 devueltos: 15 de gasto en diciembre, y enero sin ingresos ni gastos", async () => {
    const { pedir } = await conectado(MESA);
    const diciembre = (await pedir("resumen_periodo", { periodo: "mes_pasado" })).data;
    expect([diciembre.gastos, diciembre.ingresos]).toEqual([15, 0]);
    expect(diciembre.top_categorias_gasto).toMatchObject([{ categoria: "Comida", importe: 15 }]);
    const enero = (await pedir("resumen_periodo", { periodo: "mes_actual" })).data;
    expect([enero.gastos, enero.ingresos]).toEqual([0, 0]);
  });

  it("el gasto dice total, devuelto y «mi parte»; la devolución, qué es y de qué gasto", async () => {
    const { pedir } = await conectado(MESA);
    const { movimientos } = (await pedir("buscar_movimientos", {})).data;
    const de = (id: string) => movimientos.find((m: { id: string }) => m.id === id);
    expect(de(CENA)).toMatchObject({ tipo: "gasto", importe: -100, devoluciones: { total: 100, devuelto: 85, mi_parte: 15 } });
    expect(de(YAPE)).toMatchObject({ tipo: "devolucion_de_gasto", importe: 60, devolucion_de: { id: CENA, nombre: "Cena con amigos", fecha: "2026-12-30" } });
  });

  it("devuelto de más: «mi parte» queda a favor", async () => {
    const { pedir } = await conectado([...MESA, mov("2027-01-04", 20, { refund_bag_id: "mesa" })]);
    const { movimientos } = (await pedir("buscar_movimientos", {})).data;
    expect(movimientos.find((m: { id: string }) => m.id === CENA).devoluciones).toEqual({ total: 100, devuelto: 105, mi_parte: -5 });
  });

  it("una devolución en otra moneda resta en la del gasto; sin la tasa de su día, lo dice", async () => {
    const dolares = mov("2027-01-02", 10, { currency_code: "USD", amount_in_preferred_currency: 38, refund_bag_id: "mesa" });
    const con = (t: TxRow) => conectado([MESA[0]!, t]).then(({ pedir }) => pedir("buscar_movimientos", {}));
    const gasto = (r: Awaited<ReturnType<typeof con>>) => r.data.movimientos.find((m: { id: string }) => m.id === CENA).devoluciones;
    expect(gasto(await con(dolares))).toEqual({ total: 100, devuelto: 38, mi_parte: 62 });
    expect(gasto(await con({ ...dolares, is_exchange_rate_provisional: true }))).toMatchObject({ total: 100, aproximado: true });
  });

  it("un movimiento sin unión, o cuya otra mitad no llegó, sale como antes", async () => {
    const { pedir } = await conectado([DELIVERIES[0]!, mov("2027-01-02", 30, { refund_bag_id: "huerfana" })]);
    const { movimientos } = (await pedir("buscar_movimientos", {})).data;
    expect(movimientos.map((m: { tipo: string }) => m.tipo)).toEqual(["gasto", "gasto"]);
    for (const m of movimientos) expect(Object.keys(m)).not.toEqual(expect.arrayContaining([expect.stringMatching(/^devoluc/)]));
  });
});

describe("apuntar una devolución por chat", () => {
  it("por el id del gasto: deja un borrador unido a él, sin escribir en la nube", async () => {
    const { pedir, queue, w } = await conectado([...MESA, ...DELIVERIES]);
    const r = await pedir("apuntar_movimiento", { importe: 30, nota: "Yape de Ana", cuenta: "sueldo", devolucion_de: RAPPI, categoria: "Salario" });
    expect(r.error, r.text).toBe(false);
    expect(queue.calls).toHaveLength(1);
    expect(queue.calls[0]!.payload).toMatchObject({ kind: "income", amount: 30, account_id: SUELDO, subcategory_id: null, refund_of: RAPPI, refund_of_name: "Rappi" });
    expect(r.data).toMatchObject({
      resultado: "borrador_en_bandeja",
      falta: [],
      borrador: { tipo: "ingreso", categoria: "Devolución de gasto • Rappi", devolucion_de: { id: RAPPI, importe: 40, fecha: "2026-12-28", cuenta: "Visa" } },
    });
    expect(r.data.avisos.join(" ")).toContain("Hasta entonces el gasto no cambia");
    for (const c of w.supabase.calls.filter(isDataRead)) expect(c.method).toBe("GET");
  });

  it("«del delivery» encaja con dos gastos (por la nota y por la categoría): se enseñan y no se crea nada", async () => {
    const { pedir, queue } = await conectado([...MESA, ...DELIVERIES]);
    const r = await pedir("apuntar_movimiento", { importe: 30, devolucion_de: "delivery" });
    expect(r.data.resultado).toBe("elige_gasto");
    expect(r.data.gastos.map((g: { id: string }) => g.id)).toEqual([RAPPI, PEDIDO]);
    expect(queue.calls).toEqual([]);
  });

  it("con palabras que solo encajan con uno, ese", async () => {
    const { pedir, queue } = await conectado([...MESA, ...DELIVERIES]);
    expect((await pedir("apuntar_movimiento", { importe: 30, devolucion_de: "sushi" })).error).toBe(false);
    expect(queue.calls[0]!.payload.refund_of).toBe(PEDIDO);
  });

  it("no ofrece ingresos, transferencias, gastos de grupo, cuentas de grupo ni ventas que se devuelven", async () => {
    const no = [
      mov("2027-01-02", 30, { note: "taxi" }),
      mov("2027-01-02", -30, { note: "taxi", transfer_pair_id: uuid(1) }),
      mov("2027-01-02", -30, { note: "taxi", split_expense_id: uuid(2) }),
      mov("2027-01-02", -30, { note: "taxi", balance_adjustment_type: "initial" }),
      mov("2027-01-02", -30, { note: "taxi", account_ref: GRUPOS }),
      mov("2027-01-02", -30, { note: "taxi", scheduled_payment_ref: VENTA }),
    ];
    const { pedir, queue } = await conectado(no, { scheduled_payments: [{ sync_id: VENTA, sale_total: 300, sale_counts_as: "repayment" }] });
    for (const devolucion_de of ["taxi", ...no.map((t) => t.sync_id)]) {
      const r = await pedir("apuntar_movimiento", { importe: 30, devolucion_de });
      expect(r.error, devolucion_de).toBe(true);
    }
    expect(queue.calls).toEqual([]);
  });

  it("como gasto no vale, y sin texto útil tampoco", async () => {
    const { pedir, queue } = await conectado(DELIVERIES);
    expect((await pedir("apuntar_movimiento", { importe: 30, tipo: "gasto", devolucion_de: RAPPI })).error).toBe(true);
    expect((await pedir("apuntar_movimiento", { importe: 30, devolucion_de: "***" })).error).toBe(true);
    expect(queue.calls).toEqual([]);
  });

  it("nada se deduce: un ingreso del mismo monto que un gasto entra como ingreso normal", async () => {
    const { pedir, queue } = await conectado(DELIVERIES);
    const r = await pedir("apuntar_movimiento", { importe: 40, tipo: "ingreso", nota: "Yape de Ana" });
    expect(queue.calls[0]!.payload).not.toHaveProperty("refund_of");
    expect(r.data.falta).toContain("categoría");
  });

  it("si el yape ya está apuntado, no crea otro y dice cómo marcarlo", async () => {
    const { pedir, queue } = await conectado(DELIVERIES);
    queue.next = { ok: false, reason: "possible_duplicate", matches: [] };
    const r = await pedir("apuntar_movimiento", { importe: 30, devolucion_de: RAPPI });
    expect(r.data.resultado).toBe("posible_duplicado");
    expect(r.data.avisos.join(" ")).toContain("Devolución de un gasto registrado");
  });

  it("ver_bandeja enseña la que espera en la cola como devolución de su gasto", async () => {
    const { pedir, queue } = await conectado([]);
    queue.queued = [{
      fuente: "ia", ia: "ChatGPT", kind: "income", amount: 30, currency: "PEN", merchant: "Yape de Ana", date: "2027-01-05", account_ref: SUELDO, account_name: null,
      subcategory_ref: null, subcategory_name: null, bank: null, account_last4: null, created_at: "2027-01-05T19:00:00Z", refund_of_name: "Rappi",
    }];
    expect((await pedir("ver_bandeja", {})).data.en_cola[0].categoria).toBe("Devolución de gasto • Rappi");
  });
});
