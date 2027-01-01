/** Los ejemplos de los cinco tickets de la Bandeja (YAL-877), de punta a punta por `app.ts` con la nube falsa. */
import { describe, expect, it } from "vitest";
import { sugeridoDe, sugeridoGuardado, type Bandeja } from "../../src/worker/lecturas/bandeja";
import { borrador, C, DIEZ, E, montar, plano, S, V, type Fila } from "./montaje";

const LAPTOP = { id: E.laptop, tipo: "gasto", importe: 3600, cuenta: V.visa, subcategoria: S.mercado, fecha: "2026-12-29" };
type Todo = Bandeja & { hayMas: boolean; limite: number; total: number; archivados: number | null };
const pedir = async (m: Awaited<ReturnType<typeof montar>>, q = "") => (await (await m.browser.request(`/api/bandeja${q}`)).json()) as Todo;
const muchos = (n: number, o: Fila = {}) => Array.from({ length: n }, (_, i) => borrador(`00000000-0000-4000-8000-${String(9000 + i).padStart(12, "0")}`, { note: `Compra ${i}`, amount: -1, ...o }));

describe("BAN-17 · la laptop de S/ 3,600 llega por Apple Pay", () => {
  it("en 12 cuotas: el registro las lleva, con la primera según el corte y el pago de la tarjeta", async () => {
    const m = await montar();
    const r = await m.post("/api/bandeja/aprobar", { ...LAPTOP, cuotas: { cuotas: 12, tea: 0, gracia: 0 } });
    expect(r.status).toBe(200);
    const tx = plano(m.ultima("web_approve_inbox_draft")!.p_tx_fields);
    expect(tx).toMatchObject({ amount: -3600, installment_count: 12 });
    expect(String(tx.installment_first_due_date)).toMatch(/^2027-02-05/);
  });
  it("sin elegirlas se guarda de una vez; en una cuenta que no es de crédito no valen, ni con un número imposible", async () => {
    const m = await montar();
    expect((await m.post("/api/bandeja/aprobar", { ...LAPTOP, cuenta: C.bcp, cuotas: { cuotas: 12, tea: 0, gracia: 0 } })).status).toBe(400);
    expect((await m.post("/api/bandeja/aprobar", { ...LAPTOP, cuotas: { cuotas: 61, tea: 0, gracia: 0 } })).status).toBe(400);
    expect(m.llamadas).toEqual([]);
    expect((await m.post("/api/bandeja/aprobar", LAPTOP)).status).toBe(200);
    expect(plano(m.ultima("web_approve_inbox_draft")!.p_tx_fields).installment_count ?? null).toBeNull();
  });
});

describe("BAN-14 · diez gastos sin categoría", () => {
  it("se les pone la misma y salen completos", async () => {
    const m = await montar();
    for (const id of DIEZ) expect((await m.post("/api/bandeja/editar", { id, subcategoria: S.mercado })).status).toBe(200);
    const { pendientes } = await pedir(m);
    expect(pendientes.filter((b) => DIEZ.includes(b.sync_id)).map((b) => [b.categoria, b.falta])).toEqual(DIEZ.map(() => ["Supermercado", []]));
  });
});

describe("BAN-13 · descartar y deshacer", () => {
  it("vuelve a pendientes con lo que se había corregido", async () => {
    const m = await montar();
    await m.post("/api/bandeja/editar", { id: DIEZ[0], nota: "Uber al aeropuerto" });
    expect((await m.post("/api/bandeja/descartar", { id: DIEZ[0] })).status).toBe(200);
    expect((await pedir(m)).archivados).toBe(1);
    expect((await m.post("/api/bandeja/devolver", { id: DIEZ[0] })).status).toBe(200);
    const b = await pedir(m);
    expect(b.pendientes.find((x) => x.sync_id === DIEZ[0])?.note).toBe("Uber al aeropuerto");
    expect([b.sePuedeDevolver, b.archivados]).toEqual([true, 0]);
  });
  it("si la nube aún no sabe devolver, la página lo sabe y sigue preguntando", async () => {
    expect((await pedir(await montar({ sinDevolver: true }))).sePuedeDevolver).toBe(false);
  });
});

describe("BAN-24 · 260 pendientes", () => {
  it("dice 260, manda 200 y con el siguiente tramo los manda todos", async () => {
    const m = await montar({ borradores: muchos(260) });
    const a = await pedir(m);
    expect([a.pendientes.length, a.total, a.limite, a.hayMas]).toEqual([200, 260, 200, true]);
    const b = await pedir(m, "?limite=400");
    expect([b.pendientes.length, b.total, b.hayMas]).toEqual([260, 260, false]);
  });
  it("Archivados llega hasta 500, como la app", async () => {
    const m = await montar({ borradores: muchos(520, { status_raw: "rejected" }) });
    const leer = async (n: number) => (await (await m.browser.request(`/api/bandeja/archivados?limite=${n}`)).json()) as { archivados: unknown[]; total: number; hayMas: boolean };
    const a = await leer(200);
    expect([a.archivados.length, a.total, a.hayMas]).toEqual([200, 500, true]);
    const b = await leer(600);
    expect([b.archivados.length, b.total, b.hayMas]).toEqual([500, 500, false]);
  });
  it("un límite raro no rompe nada", async () => {
    const m = await montar();
    for (const q of ["?limite=-1", "?limite=abc", "?limite=1e9"]) expect((await pedir(m, q)).pendientes).toHaveLength(16);
  });
});

describe("BAN-19 · la corrección la recuerda el iPhone", () => {
  it("al guardar se aprende el comercio con su categoría", async () => {
    const m = await montar();
    await m.post("/api/bandeja/aprobar", LAPTOP);
    expect(m.ultima("web_learn_choice")).toMatchObject({ p_crudo: "Laptop Coolbox", p_subcategoria: S.mercado });
  });
  it("sin `web9_26` en la nube, se guarda igual", async () => {
    const m = await montar({ responder: (l) => (l.fn === "web_learn_choice" ? Response.json({ code: "PGRST202", message: "Could not find the function" }, { status: 404 }) : undefined) });
    expect((await m.post("/api/bandeja/aprobar", LAPTOP)).status).toBe(200);
  });
});

describe("BAN-22 · los 4 últimos dígitos", () => {
  it("los lee el servidor del aviso y los guarda en la cuenta elegida; después ya no se ofrecen", async () => {
    const m = await montar();
    const antes = await pedir(m);
    expect(antes.pendientes.find((x) => x.sync_id === E.digitos)?.digitos).toBe("4821");
    expect(antes.conNumero).toEqual([C.bcp]);
    expect((await m.post("/api/bandeja/digitos", { id: E.digitos, cuenta: V.visa })).status).toBe(200);
    expect(plano(m.ultima("web_upsert_account")!.p_fields)).toEqual({ account_number: "••••4821" });
    expect((await pedir(m)).conNumero).toEqual([C.bcp, V.visa]);
  });
  it("no pisa el número que ya tenía, ni vale para uno sin dígitos o una cuenta archivada", async () => {
    const m = await montar();
    for (const cuerpo of [{ id: E.digitos, cuenta: C.bcp }, { id: E.laptop, cuenta: V.visa }, { id: E.digitos, cuenta: V.vieja }]) {
      expect((await m.post("/api/bandeja/digitos", cuerpo)).status).toBeGreaterThanOrEqual(400);
    }
    expect(m.llamadas).toEqual([]);
  });
});

describe("BAN-21 · «Sugerido por Yala IA»", () => {
  it("la marca que sube el iPhone llega con su pendiente, en minúsculas y aunque el instante baile un milisegundo", async () => {
    const ms = Date.parse("2026-12-29T15:05:00.000Z");
    const m = await montar({
      borradores: [borrador(E.laptop, { note: "Laptop" }), borrador(E.ia, { note: "Otro", created_at: "2026-12-29T10:00:00.000Z" })],
      cambiar: (_sb, t) => t("user_preferences").push({ ...t("user_preferences")[0]!, key: "bandejaSugeridosIA", value: `5:X:Y,${ms + 1}:${C.bcp.toUpperCase()}:` }),
    });
    const { pendientes } = await pedir(m);
    expect(Object.fromEntries(pendientes.map((b) => [b.sync_id, b.sugerido]))).toEqual({ [E.laptop]: { cuenta: C.bcp, categoria: null }, [E.ia]: null });
  });
  it.each([["", null], ["1000", null], ["1000::", null], ["1000:A:B:C", null], ["9:A:B,1000:A:B", { cuenta: "a", categoria: "b" }]])("«%s»", (texto, sale) => {
    expect(sugeridoDe(texto, "1970-01-01T00:00:01.000Z")).toEqual(sale);
  });

  const conPreferencia = (value: string) => (_sb: unknown, t: (n: string) => Fila[]) => void t("user_preferences").push({ ...t("user_preferences")[0]!, key: "bandejaSugeridosIA", value });
  const marcas = async (m: Awaited<ReturnType<typeof montar>>, q = "") => Object.fromEntries((await pedir(m, q)).pendientes.map((b) => [b.sync_id, b.sugerido]));

  it("la que guarda el pendiente manda sobre la preferencia; sin ella, vale la preferencia", async () => {
    const ms = Date.parse("2026-12-29T15:05:00.000Z");
    const m = await montar({
      borradores: [
        borrador(E.laptop, { ai_suggestion_raw: `${C.bcp.toUpperCase()}:${S.mercado.toUpperCase()}` }),
        borrador(E.ia, { created_at: "2026-12-29T10:00:00.000Z", ai_suggestion_raw: null }),
      ],
      cambiar: conPreferencia(`${ms}:otra:otra,${Date.parse("2026-12-29T10:00:00.000Z")}::${S.mercado}`),
    });
    expect(await marcas(m)).toEqual({ [E.laptop]: { cuenta: C.bcp, categoria: S.mercado }, [E.ia]: { cuenta: null, categoria: S.mercado } });
  });
  it("con 260 pendientes, todos conservan la suya", async () => {
    const m = await montar({ borradores: muchos(260, { ai_suggestion_raw: `${C.bcp}:` }) });
    const todas = Object.values(await marcas(m, "?limite=400"));
    expect(todas).toHaveLength(260);
    expect(todas.every((s) => s?.cuenta === C.bcp)).toBe(true);
  });
  it("si la nube aún no deja leer la columna, la Bandeja sale con las marcas de la preferencia", async () => {
    const m = await montar({
      borradores: [borrador(E.laptop, { ai_suggestion_raw: "a:b" })],
      cambiar: (sb, t) => {
        sb.deniedColumns.set("inbox_drafts", new Set(["ai_suggestion_raw"]));
        conPreferencia(`${Date.parse("2026-12-29T15:05:00.000Z")}:${C.bcp}:`)(sb, t);
      },
    });
    expect(await marcas(m)).toEqual({ [E.laptop]: { cuenta: C.bcp, categoria: null } });
  });
  it.each([[null, null], ["", null], [":", null], ["A", null], ["A:B:C", null], ["A:", { cuenta: "a", categoria: null }], [":B", { cuenta: null, categoria: "b" }], ["A:B", { cuenta: "a", categoria: "b" }]])("guardada «%s»", (texto, sale) => {
    expect(sugeridoGuardado(texto)).toEqual(sale);
  });
});

describe("BAN-26 · la fecha", () => {
  it("sin fecha no le falta nada y su día es el de llegada; futura no se guarda", async () => {
    const m = await montar();
    const cafe = (await pedir(m)).pendientes.find((x) => x.sync_id === E.sinFecha)!;
    expect([cafe.falta, cafe.dia]).toEqual([[], "2026-12-28"]);
    const datos = { id: E.sinFecha, tipo: "gasto", importe: 14, cuenta: C.bcp, subcategoria: S.restaurantes };
    expect((await m.post("/api/bandeja/aprobar", { ...datos, fecha: "2026-12-30" })).status).toBe(400);
    expect((await m.post("/api/bandeja/aprobar", { ...datos, fecha: "2018-03-01" })).status).toBe(200);
  });
});


describe("BAN-18 · «Guardar y hacer recurrente»", () => {
  it("el registro que devuelve guardar se puede hacer recurrente a continuación", async () => {
    const m = await montar({ borradores: [borrador(E.laptop, { note: "Laptop", amount: -3600 })] });
    const { registro } = (await m.post("/api/bandeja/aprobar", LAPTOP)).body as { registro: string };
    const v = await m.post("/api/movimientos/recurrente/ver", { registro });
    expect(v.status).toBe(200);
    expect(v.body).toMatchObject({ registro: { nombre: "Laptop", monto: 3600, tipo: "expense" } });
  });
});
