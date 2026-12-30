/**
 * Elegir varios registros (YAL-849): borrar, cambiar, deshacer y encontrar repetidos, con los ejemplos de los tickets. Las
 * reglas son las de `RecordBulkActionLogicTests`, `RecordsBulkUndo23Tests` y `RecordsDuplicateLogic` de la app.
 */
import { describe, expect, it } from "vitest";
import type { LoElegido, ParaDeshacer, ResumenRegistros } from "../../src/client/app/api";
import { gruposDeRepetidos, planDeQuitar, type Candidato, type Elegible } from "../../src/worker/lecturas/registros";
import { montar, post, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { AHORA, BCP, CAT, EFECTIVO, sembrar, SUB, T, TRABAJO, VIAJE, WISE } from "./datos";
import { nube } from "./nube";

async function abrir(sin9_09 = false) {
  let responder: ReturnType<typeof nube> | undefined;
  const m = await montar({ ahoraMs: AHORA, sembrar: (sb, ana) => (sembrar(sb, ana), (responder = nube(sb, sin9_09))), responder: (l) => responder?.(l) });
  const fila = (id: string) => (m.supabase as unknown as { tables: Map<string, Record<string, unknown>[]> }).tables.get("tx_items")!.find((t) => t.sync_id === id)!;
  return { ...m, fila };
}
const varios = async <R>(m: Montaje, que: string, body: object): Promise<[number, R]> => {
  const r = await post(m.browser, `/api/movimientos/varios/${que}`, body);
  return [r.status, (await r.json()) as R];
};
const pedir = async <R>(m: Montaje, ruta: string): Promise<R> => (await (await m.browser.request(ruta)).json()) as R;
type Editado = { cambiados: number; deshacer: ParaDeshacer };

describe("elegir y borrar (REG-08)", () => {
  it("«Seleccionar los N»: todos los del período con los filtros puestos, con su pareja y si son de un grupo", async () => {
    const m = await abrir();
    const { registros } = await pedir<{ registros: Elegible[] }>(m, "/api/registros/seleccion?periodo=mes");
    const de = (id: string) => registros.find((r) => r.id === id)!;
    expect(registros).toHaveLength(19);
    expect(de(T.sale).par).toBe(de(T.entra).par);
    expect([T.pagado, T.prestamo, T.pago, T.otros1].map((id) => de(id).de_grupo)).toEqual([true, true, true, false]);
    expect(de(T.dolares)).toMatchObject({ dia: "2027-01-14", importe: -10, divisa: "USD", en_preferida: -40 });
    const filtrados = await pedir<{ registros: Elegible[] }>(m, `/api/registros/seleccion?periodo=mes&categoria=${SUB.otros}`);
    expect(filtrados.registros.map((r) => r.id).sort()).toEqual([T.otros1, T.otros2, T.viaje, T.dolares, T.miParte].sort());
  });

  it("borra varios de una vez, con la otra pata de una transferencia, y deja lo de un grupo", async () => {
    const m = await abrir();
    expect(await varios(m, "borrar", { ids: [T.otros1, T.otros2, T.sale, T.pagado] })).toEqual([200, { borrados: 4, de_grupo: 1 }]);
    expect([T.otros1, T.otros2, T.sale, T.entra, T.pagado].map((id) => m.fila(id).deleted === true)).toEqual([true, true, true, true, false]);
    expect(m.llamadas).toHaveLength(1);
  });

  it("mil caben en una petición; mil uno, no, ni una lista vacía o rara", async () => {
    const m = await abrir();
    const muchos = (n: number) => Array.from({ length: n }, (_, i) => `99999999-0000-4000-8000-${String(i).padStart(12, "0")}`);
    expect((await varios(m, "borrar", { ids: muchos(1000) }))[0]).toBe(200);
    for (const ids of [muchos(1001), [], ["x"], "x"]) expect((await varios(m, "borrar", { ids }))[0]).toBe(400);
  });

  it("lo que espera su borrado no sale ni suma (REG-11)", async () => {
    const m = await abrir();
    const antes = await pedir<ResumenRegistros>(m, "/api/registros/resumen?periodo=mes");
    const sin = await pedir<ResumenRegistros>(m, `/api/registros/resumen?periodo=mes&sin=${T.uber1}`);
    expect(antes.gastos - sin.gastos).toBeCloseTo(26, 2);
    expect(antes.registros - sin.registros).toBe(1);
  });
});

describe("editar varios (REG-09)", () => {
  it("de «Otros» a «Transporte» en una sola acción, y «Deshacer» lo devuelve", async () => {
    const m = await abrir();
    const ids = [T.otros1, T.otros2, T.viaje];
    const [status, r] = await varios<Editado>(m, "editar", { ids, cambios: { subcategoria: SUB.taxi } });
    expect([status, r.cambiados]).toEqual([200, 3]);
    for (const id of ids) expect(m.fila(id)).toMatchObject({ subcategory_ref: SUB.taxi, category_ref: CAT.transporte });
    expect(await varios(m, "deshacer", { registros: r.deshacer })).toEqual([200, { devueltos: 3, saltados: 0 }]);
    for (const id of ids) expect(m.fila(id)).toMatchObject({ subcategory_ref: SUB.otros, category_ref: CAT.otros });
  });

  it("«Deshacer» no pisa lo que alguien cambió después", async () => {
    const m = await abrir();
    const [, r] = await varios<Editado>(m, "editar", { ids: [T.otros1, T.otros2], cambios: { nota: "Varios" } });
    Object.assign(m.fila(T.otros1), { note: "Desde el iPhone", server_seq: 99_999 });
    expect(await varios(m, "deshacer", { registros: r.deshacer })).toEqual([200, { devueltos: 1, saltados: 1 }]);
    expect([m.fila(T.otros1).note, m.fila(T.otros2).note]).toEqual(["Desde el iPhone", "Peaje"]);
  });

  it("a una cuenta en otra moneda: cada importe se convierte con la tasa de su día, y «Mi parte» con él", async () => {
    const m = await abrir();
    const [, r] = await varios<Editado>(m, "editar", { ids: [T.dolares, T.otros1], cambios: { cuenta: BCP } });
    expect(r.cambiados).toBe(1);
    expect(m.fila(T.dolares)).toMatchObject({ account_ref: BCP, currency_code: "PEN", amount: -40, amount_in_preferred_currency: -40, exchange_rate: 1, split_total_amount: 80, split_my_value: 2 });
    await varios(m, "deshacer", { registros: r.deshacer });
    expect(m.fila(T.dolares)).toMatchObject({ account_ref: WISE, currency_code: "USD", amount: -10, amount_in_preferred_currency: -40, exchange_rate: 4, split_total_amount: 20 });
  });

  it("sin tipo de cambio de esos días no se mueve nada", async () => {
    const m = await abrir();
    m.fila(T.dolares).date = "2026-01-02T17:00:00.000Z";
    expect(await varios(m, "editar", { ids: [T.dolares, T.otros1], cambios: { cuenta: EFECTIVO } })).toEqual([400, { error: "entrada", campo: "tasa" }]);
    expect(m.fila(T.otros1).account_ref).toBe(BCP);
  });

  it("etiquetas y nota: se suman o se quitan, y pasan a la otra pata de una transferencia", async () => {
    const m = await abrir();
    await varios(m, "editar", { ids: [T.viaje, T.sale, T.saleUsd], cambios: { poner: [TRABAJO], quitar: [VIAJE], nota: "" } });
    expect(m.fila(T.viaje)).toMatchObject({ tag_refs: [TRABAJO], note: null });
    expect(m.fila(T.entra)).toMatchObject({ tag_refs: [TRABAJO], note: "Transferencia de BCP" });
    // Las dos patas decían lo mismo: la nota se va de las dos.
    expect(m.fila(T.entraUsd)).toMatchObject({ tag_refs: [TRABAJO], note: null });
  });

  it("el monto conserva el signo de cada uno y va a las dos patas", async () => {
    const m = await abrir();
    const [, r] = await varios<Editado>(m, "editar", { ids: [T.otros1, T.entra], cambios: { monto: 12.5 } });
    expect(r.cambiados).toBe(2);
    expect([T.otros1, T.sale, T.entra].map((id) => m.fila(id).amount)).toEqual([-12.5, -12.5, 12.5]);
  });

  it("basta uno que no lo admite para no cambiar ninguno, y dice por qué", async () => {
    const m = await abrir();
    const casos: [string[], object, string][] = [
      [[T.otros1, T.sale], { subcategoria: SUB.taxi }, "transferencia_categoria"],
      [[T.otros1, T.sale], { cuenta: EFECTIVO }, "transferencia_cuenta"],
      [[T.otros1, T.saleUsd], { monto: 5 }, "transferencia_monto"],
      [[T.otros1, T.pagado], { nota: "x" }, "grupo"],
      [[T.otros1, T.pagado], { monto: 5 }, "grupo"],
      [[T.otros1, T.pagado], { cuenta: WISE }, "grupo"],
      [[T.otros1, T.parte], { cuenta: EFECTIVO }, "grupo"],
      [[T.otros1, T.pago], { poner: [VIAJE] }, "grupo"],
      [[T.otros1, T.receta], { subcategoria: SUB.taxi }, "receta"],
      [[T.otros1, T.dolares], { monto: 5 }, "divisa"],
    ];
    for (const [ids, cambios, campo] of casos) expect(await varios(m, "editar", { ids, cambios }), campo).toEqual([400, { error: "entrada", campo }]);
    expect(m.fila(T.otros1)).toMatchObject({ note: "Bus", amount: -10, account_ref: BCP, subcategory_ref: SUB.otros });
    expect(m.llamadas.some((l) => l.fn === "web_edit_records")).toBe(false);
    // Un gasto de grupo que pagaste tú sí se clasifica y se mueve en lote, en su moneda.
    expect((await varios(m, "editar", { ids: [T.otros1, T.pagado], cambios: { subcategoria: SUB.taxi, cuenta: EFECTIVO } }))[0]).toBe(200);
  });

  it("dice qué tienen hoy los elegidos y qué no se les puede cambiar", async () => {
    const m = await abrir();
    const [, v] = await varios<LoElegido>(m, "ver", { ids: [T.otros1, T.viaje, T.sale] });
    expect(v).toMatchObject({ n: 3, cuentas: [BCP], subcategorias: expect.arrayContaining([SUB.otros, null]), nota: { igual: false }, monto: null, divisas: ["PEN"], lado: "gasto", etiquetas: { todas: [], algunas: [VIAJE] } });
    expect(v.bloqueos).toEqual({ cuenta: "transferencia_cuenta", subcategoria: "transferencia_categoria", etiquetas: null, nota: null, monto: null });
    const [, iguales] = await varios<LoElegido>(m, "ver", { ids: [T.uber1, T.uberEfectivo] });
    expect(iguales).toMatchObject({ nota: { igual: true, valor: "Uber" }, monto: 26, subcategorias: [SUB.taxi] });
  });

  it("si uno se borró mientras tanto, conflicto; y sin web9_09, que todavía no se puede", async () => {
    const m = await abrir();
    m.fila(T.otros2).deleted = true;
    expect(await varios(m, "editar", { ids: [T.otros1, T.otros2], cambios: { nota: "x" } })).toEqual([409, { error: "conflicto" }]);
    const sin = await abrir(true);
    for (const que of ["ver", "borrar"]) expect(await varios(sin, que, { ids: [T.otros1] })).toEqual([409, { error: "escritura_apagada" }]);
  });
});

describe("los repetidos (REG-10)", () => {
  const CUATRO = "por=monto,nota,subcategoria,fecha";
  type Repetidos = { grupos: { id: string }[][]; quitar: string[]; de_grupo: number };

  it("dos «Uber S/ 26.00» el mismo día: un grupo, y se quita el apuntado después", async () => {
    const m = await abrir();
    const r = await pedir<Repetidos>(m, `/api/registros/repetidos?periodo=mes&${CUATRO}`);
    // El de efectivo no es una copia: es otra cuenta.
    expect(r.grupos.map((g) => g.map((x) => x.id))).toEqual([[T.uber1, T.uber2]]);
    expect([r.quitar, r.de_grupo]).toEqual([[T.uber2], 0]);
  });

  it("con menos criterios salen más; sin ninguno, nada; y uno que no existe, 400", async () => {
    const m = await abrir();
    const r = await pedir<Repetidos>(m, "/api/registros/repetidos?periodo=mes&por=subcategoria");
    expect(r.grupos.length).toBeGreaterThan(1);
    expect((await pedir<Repetidos>(m, "/api/registros/repetidos?periodo=mes")).grupos).toEqual([]);
    expect((await m.browser.request("/api/registros/repetidos?por=color")).status).toBe(400);
  });

  const c = (id: string, o: Partial<Candidato> = {}): Candidato => ({ id, importe: -26, divisa: "PEN", nota: "Uber", subcategoria: "s", dia: "2027-01-14", fecha: "2027-01-14T17:00:00Z", creado: `2027-01-14T1${id}:00:00Z`, borrable: true, cuenta: "a", ...o });
  const todo = ["monto", "nota", "subcategoria", "fecha"] as const;

  it("se queda el de un grupo, que no se puede borrar; si no, el creado primero", () => {
    expect(gruposDeRepetidos([c("2"), c("1")], todo)[0]!.map((x) => x.id)).toEqual(["1", "2"]);
    const g = gruposDeRepetidos([c("1"), c("2", { borrable: false }), c("3", { borrable: false })], todo);
    expect(g[0]![0]!.id).toBe("2");
    expect(planDeQuitar(g)).toEqual({ quitar: ["1"], de_grupo: 1 });
  });

  it("ni un ingreso con un gasto, ni 26 dólares con 26 soles, ni otra cuenta", () => {
    for (const o of [{ importe: 26 }, { divisa: "USD" }, { cuenta: "b" }, { dia: "2027-01-13" }, { nota: "Cabify" }]) expect(gruposDeRepetidos([c("1"), c("2", o)], todo)).toEqual([]);
    expect(gruposDeRepetidos([c("1"), c("2", { nota: "  UBER " })], todo)).toHaveLength(1);
  });
});
