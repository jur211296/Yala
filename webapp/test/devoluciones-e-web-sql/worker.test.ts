/** YAL-929 en el Worker: unir, quitar y eliminar devoluciones, la Bandeja, varios a la vez, y la web sin web9_35 aplicada. */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { DEVOLUCION_DE_GASTO } from "../../src/worker/escrituraBandeja";
import { WEB_RPCS_DEVOLUCIONES, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import { NOMBRES_SEMILLA } from "../../src/worker/semillaCategorias";
import { plano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { abrir, CENA, DE_ANA, DE_GRUPO, HOTEL, HOY, HUERFANA, INGRESO, NO_ESTA, SUB, SUB_REEMBOLSOS, TRASPASO, YAPE, type Nube } from "./nube";
import { BCP } from "../paridad2-pagos-metas/nube";

const SQL = readFileSync(new URL("../../supabase/web9_35_devoluciones_de_gasto.sql", import.meta.url), "utf8");
const SQL_BASE = readFileSync(new URL("../../supabase/web6_01_escritura_personal.sql", import.meta.url), "utf8");
const ROLLBACK = readFileSync(new URL("../../supabase/web9_35_devoluciones_de_gasto_rollback.sql", import.meta.url), "utf8");
const APAGADA = [409, { error: "escritura_apagada" }];

/** Lo que se mandó a escribir, sin las lecturas. */
const escrito = (n: Nube) => n.llamadas.filter((l) => !/_contents$/.test(l.fn)).map((l) => l.fn);
const ultima = (n: Nube) => n.llamadas[n.llamadas.length - 1]! as { fn: string; args: Record<string, any> };
const ingreso = (over: object = {}) => ({ tipo: "ingreso", importe: 30, cuenta: BCP, fecha: HOY, nota: "Ana", ...over });
const campo = (c: string) => [400, expect.objectContaining({ campo: c })];

describe("crear un ingreso como devolución", () => {
  it("queda unido a su gasto en un solo paso, sin elegir categoría", async () => {
    const n = await abrir();
    const [status, body] = await n.pedir("/api/movimientos/crear", ingreso({ devolucion_de: CENA }));
    expect(status).toBe(201);
    expect(escrito(n)).toEqual(["web_link_refund"]);
    const { args } = ultima(n);
    expect(args).toMatchObject({ p_sync_id: body.id, p_expense_id: CENA });
    const campos = plano(args.p_fields);
    expect(campos).toMatchObject({ amount: "30.0000", note: "Ana", account_ref: BCP, local_day: HOY });
    expect(Object.keys(campos)).not.toEqual(expect.arrayContaining(["category_ref"]));
    expect(Object.keys(campos)).not.toContain("refund_bag_id");
  });
  it("un ingreso sin gasto se guarda como siempre, también con `null`", async () => {
    const n = await abrir();
    for (const extra of [{}, { devolucion_de: null }]) expect((await n.pedir("/api/movimientos/crear", ingreso({ subcategoria: SUB.sueldo, ...extra })))[0]).toBe(201);
    expect(escrito(n)).toEqual(["web_upsert_tx_item", "web_upsert_tx_item"]);
    expect(await n.pedir("/api/movimientos/crear", ingreso())).toEqual(campo("subcategoria"));
  });
  it("no vale un gasto de grupo, una transferencia, un ingreso, uno que no está ni un gasto como devolución", async () => {
    const n = await abrir();
    for (const g of [DE_GRUPO, TRASPASO, INGRESO, NO_ESTA, "x", 7]) expect([g, ...(await n.pedir("/api/movimientos/crear", ingreso({ devolucion_de: g })))]).toEqual([g, ...campo("devolucion_de")]);
    expect(await n.pedir("/api/movimientos/crear", ingreso({ tipo: "gasto", subcategoria: SUB.servicios, devolucion_de: CENA }))).toEqual(campo("devolucion_de"));
    expect(escrito(n)).toEqual([]);
  });
  it("si el gasto cambió mientras se elegía, lo dice como el gasto", async () => {
    const n = await abrir();
    for (const message of ["yala_not_allowed", "yala_not_found"]) {
      n.forzar("web_link_refund", () => Response.json({ code: "P0001", message }, { status: 400 }));
      expect(await n.pedir("/api/movimientos/crear", ingreso({ devolucion_de: CENA }))).toEqual(campo("devolucion_de"));
    }
  });
});

describe("editar", () => {
  const de = (id: string, importe: number, fecha: string, over: object = {}) => ({ id, tipo: "ingreso", importe, cuenta: BCP, fecha, ...over });
  it("une un ingreso que ya estaba, con o sin otros cambios", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/movimientos/editar", de(INGRESO, 25, "2027-01-12", { devolucion_de: HOTEL }))).toEqual([200, { id: INGRESO }]);
    expect(ultima(n)).toMatchObject({ fn: "web_link_refund", args: { p_sync_id: INGRESO, p_expense_id: HOTEL, p_fields: null } });
    await n.pedir("/api/movimientos/editar", de(INGRESO, 20, "2027-01-12", { devolucion_de: HOTEL, subcategoria: SUB.sueldo }));
    const campos = plano(ultima(n).args.p_fields);
    expect(campos.amount).toBe("20.0000");
    expect(campos).not.toHaveProperty("subcategory_ref");
  });
  it("un gasto se vuelve devolución de otro: entra dinero", async () => {
    const n = await abrir();
    await n.pedir("/api/movimientos/editar", de(HOTEL, 200, "2027-01-08", { devolucion_de: CENA }));
    expect(ultima(n)).toMatchObject({ fn: "web_link_refund", args: { p_sync_id: HOTEL, p_expense_id: CENA } });
    expect(plano(ultima(n).args.p_fields).amount).toBe("200.0000");
    expect(await n.pedir("/api/movimientos/editar", de(CENA, 100, "2027-01-10", { devolucion_de: CENA }))).toEqual(campo("devolucion_de"));
  });
  it("quitar de este gasto: la base la deja en «Reembolsos», o en la que se elija", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/movimientos/editar", de(DE_ANA, 30, "2027-01-11", { devolucion_de: null }))).toEqual([200, { id: DE_ANA }]);
    expect(ultima(n)).toMatchObject({ fn: "web_unlink_refund", args: { p_sync_id: DE_ANA, p_fields: null } });
    // La categoría del gasto que aún trae el formulario no cuenta como elegida.
    await n.pedir("/api/movimientos/editar", de(DE_ANA, 30, "2027-01-11", { devolucion_de: null, subcategoria: SUB.servicios }));
    expect(ultima(n)).toMatchObject({ fn: "web_unlink_refund", args: { p_fields: null } });
    await n.pedir("/api/movimientos/editar", de(DE_ANA, 30, "2027-01-11", { devolucion_de: null, subcategoria: SUB.sueldo }));
    expect(plano(ultima(n).args.p_fields).subcategory_ref).toBe(SUB.sueldo);
    // Un ingreso suelto no tiene de dónde quitarse.
    expect((await n.pedir("/api/movimientos/editar", de(INGRESO, 25, "2027-01-12", { devolucion_de: null })))[1]).toEqual({ id: INGRESO, sin_cambios: true });
  });
  it("elegirle otra categoría la saca de su gasto; otro cambio, no; y una cuyo gasto no llegó conserva su unión", async () => {
    const n = await abrir();
    await n.pedir("/api/movimientos/editar", { id: DE_ANA, tipo: "ingreso", importe: 30, cuenta: BCP, fecha: "2027-01-11", subcategoria: SUB.sueldo });
    expect(ultima(n).fn).toBe("web_unlink_refund");
    await n.pedir("/api/movimientos/editar", { id: DE_ANA, tipo: "gasto", importe: 35, cuenta: BCP, fecha: "2027-01-11", subcategoria: SUB.servicios });
    expect(ultima(n).fn).toBe("web_upsert_tx_item");
    expect(plano(ultima(n).args.p_fields).amount).toBe("35.0000");
    await n.pedir("/api/movimientos/editar", { id: HUERFANA, tipo: "ingreso", importe: 15, cuenta: BCP, fecha: "2027-01-11", subcategoria: SUB.sueldo });
    expect(ultima(n).fn).toBe("web_upsert_tx_item");
  });
  it("quitarle el gasto a una que no lo ve no hace nada; y sin su gasto puede pasar a ser un gasto", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/movimientos/editar", de(HUERFANA, 15, "2027-01-11", { devolucion_de: null }))).toEqual([200, { id: HUERFANA, sin_cambios: true }]);
    await n.pedir("/api/movimientos/editar", { id: DE_ANA, tipo: "gasto", importe: 30, cuenta: BCP, fecha: "2027-01-11", subcategoria: SUB.servicios, devolucion_de: null });
    expect(ultima(n).fn).toBe("web_upsert_tx_item");
    expect(plano(ultima(n).args.p_fields).amount).toBe("-30.0000");
  });
  it("si desaparece mientras se guarda, dice si era el gasto o el registro", async () => {
    const n = await abrir();
    const falta = () => Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 });
    n.forzar("web_link_refund", falta);
    expect(await n.pedir("/api/movimientos/editar", de(INGRESO, 25, "2027-01-12", { devolucion_de: HOTEL }))).toEqual(campo("devolucion_de"));
    n.forzar("web_link_refund", () => ((n.fila("tx_items", INGRESO).deleted = true), falta()));
    expect((await n.pedir("/api/movimientos/editar", de(INGRESO, 25, "2027-01-12", { devolucion_de: HOTEL })))[0]).toBe(404);
  });
  it("cambiar la categoría del gasto es una edición normal: la base lleva a las suyas", async () => {
    const n = await abrir();
    await n.pedir("/api/movimientos/editar", { id: CENA, tipo: "gasto", importe: 100, cuenta: BCP, fecha: "2027-01-10", subcategoria: SUB.viajes });
    expect(escrito(n)).toEqual(["web_upsert_tx_item"]);
  });
});

describe("eliminar", () => {
  it("dice cuántas quedan, y elimina solo el gasto o todo", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/movimientos/devoluciones/ver", { ids: [CENA] })).toEqual([200, { quedan: 1, sueltas: [DE_ANA], siguen: [], reembolsos: "Reembolsos" }]);
    expect((await n.pedir("/api/movimientos/devoluciones/ver", { ids: [DE_ANA] }))[1].siguen).toEqual([DE_ANA]);
    expect(await n.pedir("/api/movimientos/borrar", { id: CENA, devoluciones: "soltar" })).toEqual([200, { id: CENA, borrados: 1 }]);
    expect(ultima(n).args).toMatchObject({ p_ids: [CENA], p_refunds: false });
    expect(await n.pedir("/api/movimientos/borrar", { id: CENA, devoluciones: "eliminar" })).toEqual([200, { id: CENA, borrados: 2 }]);
    expect(ultima(n).args).toMatchObject({ p_ids: [CENA], p_refunds: true });
  });
  it("sin decirlo, el camino de siempre; y lo que no vale, no", async () => {
    const n = await abrir();
    expect((await n.pedir("/api/movimientos/borrar", { id: CENA }))[0]).toBe(200);
    expect(ultima(n).fn).toBe("web_delete_tx_item");
    expect(await n.pedir("/api/movimientos/borrar", { id: CENA, devoluciones: "todas" })).toEqual(campo("devoluciones"));
    expect((await n.pedir("/api/movimientos/borrar", { id: DE_GRUPO, devoluciones: "eliminar" }))[0]).toBe(403);
    expect((await n.pedir("/api/movimientos/borrar", { id: NO_ESTA, devoluciones: "eliminar" }))[0]).toBe(404);
    for (const ids of [[], ["x"], null, Array(1001).fill(CENA)]) expect((await n.pedir("/api/movimientos/devoluciones/ver", { ids }))[0]).toBe(400);
  });
  it("varios a la vez", async () => {
    const n = await abrir();
    expect(await n.pedir("/api/movimientos/varios/borrar", { ids: [CENA, HOTEL, DE_GRUPO], devoluciones: "eliminar" })).toEqual([200, { borrados: 3, de_grupo: 1 }]);
    expect(ultima(n)).toMatchObject({ fn: "web_delete_with_refunds", args: { p_ids: [CENA, HOTEL, DE_GRUPO], p_refunds: true } });
    expect(await n.pedir("/api/movimientos/varios/borrar", { ids: [CENA], devoluciones: 1 })).toEqual(campo("devoluciones"));
    await n.pedir("/api/movimientos/varios/borrar", { ids: [HOTEL] });
    expect(ultima(n).fn).toBe("web_delete_records");
  });
});

describe("editar varios", () => {
  const cambiar = (n: Nube, ids: string[], cambios: object) => n.pedir("/api/movimientos/varios/editar", { ids, cambios });
  const editadas = (n: Nube) => (ultima(n).args.p_edits as { id: string; fields: object }[]).map((e) => [e.id, Object.keys(plano(e.fields)).sort()]);
  it("una devolución sin su gasto conserva la categoría de él; lo demás sí cambia", async () => {
    const n = await abrir();
    const [status, body] = await cambiar(n, [DE_ANA, HOTEL], { subcategoria: SUB.servicios, nota: "x" });
    expect([status, body.cambiados, body.siguen]).toEqual([200, 2, 1]);
    expect(editadas(n)).toEqual(expect.arrayContaining([[DE_ANA, ["note"]], [HOTEL, ["category_ref", "note", "subcategory_ref"]]]));
    expect(await cambiar(n, [DE_ANA], { subcategoria: SUB.viajes })).toEqual([200, { cambiados: 0, deshacer: [], siguen: 1 }]);
  });
  it("con su gasto, cambian los dos; y un gasto solo ni pregunta", async () => {
    const n = await abrir();
    const [, body] = await cambiar(n, [CENA, DE_ANA], { subcategoria: SUB.viajes });
    expect([body.cambiados, body.siguen]).toEqual([2, undefined]);
    const antes = n.llamadas.length;
    await cambiar(n, [HOTEL], { subcategoria: SUB.servicios });
    expect(n.llamadas.slice(antes).map((l) => l.fn)).toEqual(["web_records_contents", "web_edit_records"]);
  });
});

describe("guardar un ingreso de la Bandeja como devolución", () => {
  const aprobar = (n: Nube, over: object = {}) => n.pedir("/api/bandeja/aprobar", { id: YAPE, tipo: "ingreso", importe: 25, cuenta: BCP, fecha: "2027-01-14", devolucion_de: CENA, idioma: "es", ...over });
  it("el ingreso, su unión y el pendiente van juntos, y no se aprende el comercio", async () => {
    const n = await abrir();
    const [status, body] = await aprobar(n);
    expect(status).toBe(200);
    expect(escrito(n)).toEqual(["web_approve_refund_draft"]);
    const { args } = ultima(n);
    expect(args).toMatchObject({ p_draft_id: YAPE, p_tx_id: body.registro, p_expense_id: CENA, p_payment: null });
    expect(args.p_cols).toMatchObject({ account_ref: BCP, subcategory_ref: null, cached_account_name: "BCP", cached_subcategory_name: "Devolución de gasto • Cena con amigos", cached_subcategory_icon: "arrow.uturn.backward" });
    expect(plano(args.p_tx_fields)).not.toHaveProperty("subcategory_ref");
  });
  it("sin nota, el nombre es el de la categoría del gasto, en el idioma de la página", async () => {
    const n = await abrir();
    await aprobar(n, { devolucion_de: HOTEL, idioma: "ja" });
    expect(ultima(n).args.p_cols.cached_subcategory_name).toBe("支出の返金 • Viajes");
  });
  it("un gasto que no vale no guarda nada; si el gasto desaparece a medias, el pendiente sigue ahí", async () => {
    const n = await abrir();
    expect(await aprobar(n, { devolucion_de: DE_GRUPO })).toEqual(campo("devolucion_de"));
    expect(await aprobar(n, { tipo: "gasto" })).toEqual(campo("devolucion_de"));
    expect(escrito(n)).toEqual([]);
    n.forzar("web_approve_refund_draft", () => Response.json({ code: "P0001", message: "yala_not_found" }, { status: 400 }));
    expect(await aprobar(n)).toEqual([409, { error: "cambio" }]);
  });
  it("un ingreso normal entra como siempre", async () => {
    const n = await abrir();
    expect((await aprobar(n, { devolucion_de: undefined, subcategoria: SUB.sueldo }))[0]).toBe(200);
    expect(escrito(n)).toEqual(["web_update_inbox_draft", "web_approve_inbox_draft", "web_learn_choice"]);
  });
});

describe("sin web9_35 aplicada", () => {
  it("solo las devoluciones contestan que aún no están activadas", async () => {
    const n = await abrir({ sin9_35: true });
    expect(await n.pedir("/api/movimientos/crear", ingreso({ devolucion_de: CENA }))).toEqual(APAGADA);
    expect(await n.pedir("/api/movimientos/editar", { id: DE_ANA, tipo: "ingreso", importe: 30, cuenta: BCP, fecha: "2027-01-11", devolucion_de: null })).toEqual(APAGADA);
    expect(await n.pedir("/api/movimientos/borrar", { id: CENA, devoluciones: "soltar" })).toEqual(APAGADA);
    expect(await n.pedir("/api/movimientos/varios/borrar", { ids: [CENA], devoluciones: "eliminar" })).toEqual(APAGADA);
    expect(await n.pedir("/api/movimientos/devoluciones/ver", { ids: [CENA] })).toEqual(APAGADA);
    expect(await n.pedir("/api/bandeja/aprobar", { id: YAPE, tipo: "ingreso", importe: 25, cuenta: BCP, fecha: "2027-01-14", devolucion_de: CENA })).toEqual(APAGADA);
  });
  it.each([{}, { sinColumna: true }])("lo demás sigue: crear, editar, categoría de una devolución, varios, eliminar y la Bandeja (%j)", async (o) => {
    const n = await abrir({ sin9_35: true, ...o });
    expect((await n.pedir("/api/movimientos/crear", ingreso({ subcategoria: SUB.sueldo })))[0]).toBe(201);
    expect((await n.pedir("/api/movimientos/editar", { id: DE_ANA, tipo: "ingreso", importe: 30, cuenta: BCP, fecha: "2027-01-11", subcategoria: SUB.sueldo }))[0]).toBe(200);
    expect(ultima(n).fn).toBe("web_upsert_tx_item");
    expect((await n.pedir("/api/movimientos/varios/editar", { ids: [HUERFANA, HOTEL], cambios: { subcategoria: SUB.servicios } }))[0]).toBe(200);
    expect((await n.pedir("/api/bandeja/aprobar", { id: YAPE, tipo: "ingreso", importe: 25, cuenta: BCP, fecha: "2027-01-14", subcategoria: SUB.sueldo }))[0]).toBe(200);
    expect((await n.pedir("/api/movimientos/varios/borrar", { ids: [HOTEL] }))[0]).toBe(200);
    expect((await n.pedir("/api/movimientos/borrar", { id: CENA }))[0]).toBe(200);
  });
});

describe("el SQL", () => {
  const cuerpo = (sql: string, fn: string) => new RegExp(`create or replace function public\\.${fn}\\([\\s\\S]*?\\n\\$\\$;`).exec(sql)![0];
  it("las cinco funciones, y ninguna más, están en la lista de la web", () => {
    const dadas = /foreach v_sig in array array\['web_link_refund[\s\S]*?\] loop/.exec(SQL)![0].match(/web_\w+(?=\()/g)!;
    expect([...dadas].sort()).toEqual([...WEB_RPCS_DEVOLUCIONES].sort());
    expect(WEB_RPCS_TODAS).toEqual(expect.arrayContaining([...WEB_RPCS_DEVOLUCIONES]));
  });
  it("«Reembolsos» se busca en los idiomas de la semilla", () => {
    const lista = /s\.name = any \(array\[(.*?)\]\)/.exec(SQL)![1]!.match(/'([^']+)'/g)!.map((x) => x.slice(1, -1));
    const deLaSemilla = new Set(Object.values(NOMBRES_SEMILLA).map((t) => t["subcategory.refunds"]));
    expect(new Set(lista)).toEqual(deLaSemilla);
  });
  it("la marcha atrás devuelve las dos funciones de web6_01 letra por letra", () => {
    for (const fn of ["web_personal_apply", "web_personal_check_tx"]) {
      expect(cuerpo(ROLLBACK, fn)).toBe(cuerpo(SQL_BASE, fn));
      expect(cuerpo(SQL, fn)).not.toBe(cuerpo(SQL_BASE, fn));
    }
  });
  it("el nombre en la Bandeja es el del iPhone en los 16 idiomas", () => {
    const idiomas = Object.keys(DEVOLUCION_DE_GASTO);
    expect(idiomas).toHaveLength(16);
    for (const i of idiomas) {
      const textos = readFileSync(new URL(`../../../Yala/Resources/${i}.lproj/DevolucionesEIngresoIphone.strings`, import.meta.url), "utf8");
      expect([i, DEVOLUCION_DE_GASTO[i]]).toEqual([i, /"devolucion\.ingreso\.nombre" = "(.*)";/.exec(textos)![1]]);
    }
  });
});
