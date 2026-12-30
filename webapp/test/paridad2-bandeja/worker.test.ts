/** La Bandeja completa los pendientes de grupo, guarda transferencias y lleva uno a un grupo (YAL-852): lo que manda el Worker. */
import { describe, expect, it } from "vitest";
import { otraPierna } from "../../src/worker/escrituraBandejaTransferencia";
import { C, D, G, montar, plano, S, T, TX } from "./montaje";

const de = (n: { sync_id: string }[], id: string) => n.find((b) => b.sync_id === id) as any;

describe("los pendientes de grupo", () => {
  it("cada uno dice qué pide, y la Bandeja que la nube ya sabe completarlos", async () => {
    const { bandeja } = await montar();
    const b = await bandeja();
    expect(b.conGrupos).toBe(true);
    expect([D.cena, D.taxi, D.pago, D.cambio, D.sale].map((x) => de(b.pendientes, x).completar)).toEqual(["classify", "account", "settlement", "change", null]);
  });

  it("sin web9_11 la Bandeja carga igual: los de grupo, para leer, y lo demás se guarda como siempre", async () => {
    const { bandeja, post, ultima } = await montar({ sinSql: true });
    const b = await bandeja();
    expect(b.conGrupos).toBe(false);
    expect(b.pendientes).toHaveLength(7);
    expect(b.pendientes.every((x) => x.completar === null)).toBe(true);
    expect((await post("/api/bandeja/grupo", { id: D.cena })).status).toBeGreaterThanOrEqual(400);
    const r = await post("/api/bandeja/aprobar", { id: D.apple, tipo: "gasto", importe: 180, cuenta: C.bcp, subcategoria: S.restaurantes, fecha: "2026-12-27", etiquetas: [T.cusco], necesidad: "prioritaria" });
    expect(r.status).toBe(200);
    expect(ultima("web_approve_inbox_draft")).toBeDefined();
  });

  it("Lucía añade una cena de S/ 120 en «Viaje a Cusco» y te tocan S/ 40: solo falta la categoría", async () => {
    const { post, ultima } = await montar();
    const { body } = await post("/api/bandeja/grupo", { id: D.cena });
    expect(body).toMatchObject({ clase: "classify", grupo: "Viaje a Cusco", descripcion: "Cena", importe: -40, tuParte: 40, dia: "2026-12-27", pideCategoria: true, categoriaDelGrupo: "Restaurantes", cuentas: [] });
    expect(await post("/api/bandeja/grupo/completar", { id: D.cena })).toMatchObject({ status: 400, body: { campo: "subcategoria" } });
    expect((await post("/api/bandeja/grupo/completar", { id: D.cena, subcategoria: S.sueldo })).status).toBe(400);
    expect((await post("/api/bandeja/grupo/completar", { id: D.cena, subcategoria: S.restaurantes })).status).toBe(200);
    expect(ultima("web_draft_group_classify")).toMatchObject({ p_draft_id: D.cena, p_subcategory: S.restaurantes });
  });

  it("si pagaste tú, el registro va por el total y lo de los demás queda como préstamo: cuentan tus S/ 30", async () => {
    const { post, ultima } = await montar();
    const { body } = await post("/api/bandeja/grupo", { id: D.taxi });
    expect(body).toMatchObject({ clase: "account", importe: -90, tuParte: 30, yaRegistrado: false, pideCategoria: true });
    // Solo tus cuentas en soles: ni la de dólares ni la de Grupos.
    expect(body.cuentas.map((c: { nombre: string }) => c.nombre)).toEqual(["Ahorros", "BCP"]);
    for (const cuenta of [C.dolares, "", undefined]) expect(await post("/api/bandeja/grupo/completar", { id: D.taxi, visto: -90, cuenta, subcategoria: S.mercado })).toMatchObject({ status: 400, body: { campo: "cuenta" } });
    expect((await post("/api/bandeja/grupo/completar", { id: D.taxi, visto: -90, cuenta: C.bcp, subcategoria: S.mercado })).status).toBe(200);
    const a = ultima("web_draft_group_account")!;
    expect(plano(a.p_fields)).toMatchObject({ amount: -90, currency_code: "PEN", account_ref: C.bcp, subcategory_ref: S.mercado, note: "Taxi al aeropuerto", local_day: "2026-12-27" });
    expect(a.p_loan.id).toBe(TX.miParteTaxi);
    expect(plano(a.p_loan.fields)).toMatchObject({ amount: 60, account_ref: C.grupos, subcategory_ref: S.prestamo });
  });

  it("«¿Ya lo apuntaste?» propone los del mismo día y enlaza el elegido", async () => {
    const { post, ultima } = await montar();
    const { body } = await post("/api/bandeja/grupo", { id: D.taxi });
    expect(body.candidatos.map((c: { nota: string }) => c.nota)).toEqual(["Taxi"]);
    expect((await post("/api/bandeja/grupo/enlazar", { id: D.taxi, registro: TX.taxiApuntado, visto: -90 })).status).toBe(200);
    expect(ultima("web_draft_group_link")).toMatchObject({ p_draft_id: D.taxi, p_tx_id: TX.taxiApuntado, p_loan: { id: TX.miParteTaxi } });
  });

  it("un gasto que ya está en tus cuentas solo quita el pendiente", async () => {
    const { post, ultima } = await montar({
      cambiar: (_sb, _g, o) => o[D.taxi]!.legs.push({ id: TX.otroDia, role: "real", amount: -90, classified: true }),
      responder: ({ fn }) => (fn === "web_draft_group_account" ? Response.json({ op: "tombstone", noop: false, already: true }) : undefined),
    });
    expect((await post("/api/bandeja/grupo", { id: D.taxi })).body.yaRegistrado).toBe(true);
    expect((await post("/api/bandeja/grupo/completar", { id: D.taxi })).body).toEqual({ id: D.taxi, ya: true });
    expect(ultima("web_draft_group_account")).toMatchObject({ p_fields: {}, p_loan: null });
  });

  it("un pago del grupo entra en la cuenta elegida, con lo que trae el pendiente", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/bandeja/grupo", { id: D.pago })).body).toMatchObject({ clase: "settlement", importe: 35, persona: "Lucía", pideCategoria: false });
    expect((await post("/api/bandeja/grupo/completar", { id: D.pago, visto: 35, cuenta: C.dolares })).status).toBe(400);
    expect((await post("/api/bandeja/grupo/completar", { id: D.pago, visto: 35, cuenta: C.ahorros })).status).toBe(200);
    const a = ultima("web_draft_group_settle")!;
    expect(plano(a.p_fields)).toMatchObject({ amount: 35, account_ref: C.ahorros, subcategory_ref: S.sueldo, note: "Pago de Lucía" });
    expect(a.p_cols).toMatchObject({ account_ref: C.ahorros, cached_account_name: "Ahorros" });
  });

  it("cambió el monto de un pago: se ajusta al nuevo o se deja", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/bandeja/grupo", { id: D.cambio })).body).toMatchObject({ clase: "change", importe: 35, cambio: { antes: 25, registrado: 25, cuenta: C.bcp } });
    expect((await post("/api/bandeja/grupo/monto", { id: D.cambio })).status).toBe(400);
    expect((await post("/api/bandeja/grupo/monto", { id: D.cambio, ajustar: true, visto: 35 })).status).toBe(200);
    expect(plano({ money: ultima("web_draft_group_change")!.p_money }).amount).toBe(35);
    await post("/api/bandeja/grupo/monto", { id: D.cambio, ajustar: false });
    expect(ultima("web_draft_group_change")!.p_money).toBeNull();
  });

  it("lo que manda la página no cambia el monto, y de un grupo que no es tuyo no se lee nada", async () => {
    const { post, ultima, gs } = await montar();
    await post("/api/bandeja/grupo/completar", { id: D.taxi, visto: -90, cuenta: C.bcp, subcategoria: S.mercado, importe: 1, descripcion: "x" });
    expect(plano(ultima("web_draft_group_account")!.p_fields)).toMatchObject({ amount: -90, note: "Taxi al aeropuerto" });
    gs.splice(0);
    expect((await post("/api/bandeja/grupo", { id: D.cena })).status).toBe(403);
  });
});

describe("guardar como transferencia", () => {
  const datos = { id: D.sale, importe: 500, cuenta: C.bcp, cuenta_destino: C.ahorros, fecha: "2026-12-28", nota_salida: "Transferencia a Ahorros", nota_entrada: "Transferencia de BCP" };
  it("S/ 500 de BCP a Ahorros: pregunta por la otra parte y guarda las dos patas de una vez", async () => {
    const { post, ultima, llamadas, bandeja } = await montar();
    const r = await post("/api/bandeja/transferir", datos);
    expect(r).toMatchObject({ status: 409, body: { error: "otra_parte", pareja: { id: D.entra, importe: 500, divisa: "PEN", cuenta: "Ahorros" } } });
    expect(llamadas).toHaveLength(0);
    expect((await post("/api/bandeja/transferir", { ...datos, pareja: D.entra })).status).toBe(200);
    expect(llamadas).toHaveLength(1);
    const a = ultima("web_draft_to_transfer")!;
    expect(a).toMatchObject({ p_own: "out", p_partner: { id: D.entra } });
    expect(plano(a.p_out_fields)).toMatchObject({ amount: -500, account_ref: C.bcp, subcategory_ref: S.sale, tag_refs: [T.trabajo], note: "Transferencia a cuenta propia" });
    expect(plano(a.p_in_fields)).toMatchObject({ amount: 500, account_ref: C.ahorros, tag_refs: [T.trabajo] });
    const quedan = (await bandeja()).pendientes.map((b) => b.sync_id);
    expect(quedan).not.toContain(D.sale);
    expect(quedan).not.toContain(D.entra);
  });

  it("«No, son distintos» guarda la suya y deja la otra; un abono es la pata que entra", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/bandeja/transferir", { ...datos, pareja: "distinta" })).status).toBe(200);
    expect(ultima("web_draft_to_transfer")!.p_partner).toBeNull();
    const otro = await montar();
    await otro.post("/api/bandeja/transferir", { ...datos, id: D.entra, pareja: "distinta" });
    expect(otro.ultima("web_draft_to_transfer")!.p_own).toBe("in");
  });

  it("entre monedas, la otra pata va a la tasa del día", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/bandeja/transferir", { ...datos, cuenta_destino: C.dolares })).status).toBe(200);
    expect(plano(ultima("web_draft_to_transfer")!.p_in_fields)).toMatchObject({ amount: 125, currency_code: "USD" });
  });

  it("una pata que ya está en tus registros avisa antes", async () => {
    const { post } = await montar({
      cambiar: (sb) => (sb as any).tables.set("tx_items", [{ user_id: (sb as any).tables.get("accounts")[0].user_id, sync_id: TX.otroDia, date: "2026-12-28T15:00:00Z", amount: 500, currency_code: "PEN", account_ref: C.ahorros, note: "Ya entró", deleted: false }]),
    });
    expect(await post("/api/bandeja/transferir", { ...datos, pareja: "distinta" })).toMatchObject({ status: 409, body: { error: "duplicado", registro: { nota: "Ya entró" } } });
    expect((await post("/api/bandeja/transferir", { ...datos, pareja: "distinta", aunqueSeParezca: true })).status).toBe(200);
  });

  it("la misma cuenta a los dos lados, o uno de un grupo, no", async () => {
    const { post } = await montar();
    for (const cuenta_destino of [C.bcp, C.grupos]) expect((await post("/api/bandeja/transferir", { ...datos, cuenta_destino })).status).toBe(400);
    expect((await post("/api/bandeja/transferir", { ...datos, id: D.cena })).status).toBe(403);
  });

  it("la otra parte: mismo día, al revés y única", () => {
    const p = (id: string, importe: number, dia = "d", moneda = "PEN") => ({ id, dia, importe, moneda });
    const mia = p("a", -500);
    expect(otraPierna(mia, [p("b", 500), p("c", 40)])?.id).toBe("b");
    expect(otraPierna(mia, [p("b", 500), p("c", 500)])).toBeNull();
    expect(otraPierna(mia, [p("b", 500, "otro"), p("c", -500)])).toBeNull();
    expect(otraPierna(mia, [p("b", 130, "d", "USD")])?.id).toBe("b");
    expect(otraPierna(mia, [p("b", 130, "d", "USD"), p("c", 90, "d", "USD")])).toBeNull();
  });
});

describe("llevar uno a un grupo", () => {
  const gasto = { grupo: G.cusco, id: G.nuevo, descripcion: "Cena en Maido", importe: 180, divisa: "PEN", pagadoPor: "yo", fecha: "2026-12-28T01:00:00.000Z", participantes: ["yo", "lucia", "beto"] };
  it("la cena de S/ 180 por Apple Pay: queda en BCP y cuentan tus S/ 60", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/grupos/gasto", gasto)).status).toBe(201);
    expect((await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco, gasto: G.nuevo })).status).toBe(200);
    const a = ultima("web_draft_to_group")!;
    expect(a).toMatchObject({ p_draft_id: D.apple, p_group_id: G.cusco, p_expense_id: G.nuevo });
    expect(plano(a.p_fields)).toMatchObject({ amount: -180, account_ref: C.bcp, subcategory_ref: S.restaurantes });
    expect(plano(a.p_loan.fields)).toMatchObject({ amount: 120, account_ref: C.grupos });
  });

  it("si pagó otro, el pendiente se va sin registro en tu cuenta; un gasto que no existe, no", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco, gasto: G.nuevo })).status).toBe(404);
    await post("/api/grupos/gasto", { ...gasto, pagadoPor: "lucia" });
    await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco, gasto: G.nuevo });
    expect(ultima("web_draft_to_group")).toMatchObject({ p_fields: null, p_loan: null, p_tx_id: null });
  });

  it("la lista dice con qué personas ya compartes sin un grupo", async () => {
    const { browser } = await montar();
    const { personas } = (await (await browser.request("/api/grupos")).json()) as { personas: Record<"activas" | "liquidadas", { nombre: string; propio: string | null }[]> };
    expect([...personas.activas, ...personas.liquidadas].map((p) => [p.nombre, p.propio])).toContainEqual(["Lucía", G.lucia]);
  });
});

describe("algo cambió mientras se miraba", () => {
  const gasto = { grupo: G.cusco, descripcion: "Cena en Maido", importe: 180, divisa: "PEN", pagadoPor: "yo", fecha: "2026-12-28T01:00:00.000Z", participantes: ["yo", "lucia", "beto"] };
  const falla = (de: string, message: string) => ({ fn }: { fn: string }) => (fn === de ? Response.json({ code: "P0001", message }, { status: 400 }) : undefined);

  it("antes de crear el gasto se mira si el pendiente sigue ahí, y el gasto lleva siempre el mismo id", async () => {
    const { post, llamadas, tabla } = await montar();
    const uno = await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco });
    expect(uno.status).toBe(200);
    expect(uno.body.gasto).toMatch(/^[0-9a-f-]{36}$/);
    expect(uno.body.gasto).not.toBe(D.apple);
    expect((await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco })).body.gasto).toBe(uno.body.gasto);
    expect(llamadas).toHaveLength(0);
    // Guardado en el iPhone: se dice antes de tocar el grupo.
    tabla("inbox_drafts").find((x) => x.sync_id === D.apple)!.status_raw = "approved";
    expect(await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco })).toMatchObject({ status: 409, body: { error: "conflicto" } });
    expect((await post("/api/bandeja/a-grupo", { id: D.sale, grupo: "ajeno" })).status).toBe(403);
  });

  it("si el iPhone ya dejó tu parte del gasto, esa fila pasa a ser el préstamo", async () => {
    const { post, ultima } = await montar({
      cambiar: (sb) => (sb as any).tables.set("tx_items", [{ user_id: (sb as any).tables.get("accounts")[0].user_id, sync_id: TX.suParte, date: "2026-12-28T01:00:00Z", amount: -60, currency_code: "PEN", account_ref: C.grupos, split_expense_id: G.nuevo.toUpperCase(), deleted: false }]),
    });
    await post("/api/grupos/gasto", { ...gasto, id: G.nuevo });
    expect((await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco, gasto: G.nuevo })).status).toBe(200);
    const a = ultima("web_draft_to_group")!;
    expect(a.p_loan.id).toBe(TX.suParte);
    expect(plano(a.p_loan.fields).amount).toBe(120);
  });

  it("si aun así no cuadra, el pendiente se va y la cuenta la pregunta el iPhone", async () => {
    const { post, llamadas } = await montar({ responder: ({ fn, args }) => (fn === "web_draft_to_group" && args.p_fields ? Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 }) : undefined) });
    await post("/api/grupos/gasto", { ...gasto, id: G.nuevo });
    expect((await post("/api/bandeja/a-grupo", { id: D.apple, grupo: G.cusco, gasto: G.nuevo })).status).toBe(200);
    expect(llamadas.map((l) => !!l.args.p_fields)).toEqual([true, true, false]);
  });

  it("un importe que ya no es el que se vio no se guarda", async () => {
    const { post, llamadas } = await montar();
    const cambio = { status: 409, body: { error: "cambio" } };
    expect(await post("/api/bandeja/grupo/monto", { id: D.cambio, ajustar: true, visto: 30 })).toMatchObject(cambio);
    expect(await post("/api/bandeja/grupo/completar", { id: D.pago, cuenta: C.bcp, visto: 30 })).toMatchObject(cambio);
    expect(await post("/api/bandeja/grupo/completar", { id: D.taxi, cuenta: C.bcp, subcategoria: S.mercado, visto: -80 })).toMatchObject(cambio);
    expect(await post("/api/bandeja/grupo/enlazar", { id: D.taxi, registro: TX.taxiApuntado, visto: -80 })).toMatchObject(cambio);
    expect(llamadas).toHaveLength(0);
  });

  it("lo que cambió fue el registro o la otra parte: el pendiente sigue y no se da por resuelto", async () => {
    const enlazar = await montar({ responder: falla("web_draft_group_link", "yala_not_found") });
    expect(await enlazar.post("/api/bandeja/grupo/enlazar", { id: D.taxi, registro: TX.taxiApuntado, visto: -90 })).toMatchObject({ status: 409, body: { error: "cambio" } });
    const datos = { id: D.sale, importe: 500, cuenta: C.bcp, cuenta_destino: C.ahorros, fecha: "2026-12-28", pareja: D.entra };
    const sin = await montar();
    sin.tabla("inbox_drafts").find((x) => x.sync_id === D.entra)!.status_raw = "approved";
    expect(await sin.post("/api/bandeja/transferir", datos)).toMatchObject({ status: 409, body: { error: "cambio" } });
    const aLaVez = await montar({ responder: falla("web_draft_to_transfer", "yala_conflict") });
    expect(await aLaVez.post("/api/bandeja/transferir", datos)).toMatchObject({ status: 409, body: { error: "cambio" } });
  });

  it("sin nada tuyo aún de ese gasto, lo pagado va con su préstamo", async () => {
    const { post, ultima } = await montar({ cambiar: (_sb, _g, o) => o[D.taxi]!.legs.splice(0) });
    await post("/api/bandeja/grupo/completar", { id: D.taxi, visto: -90, cuenta: C.bcp, subcategoria: S.mercado });
    expect(plano(ultima("web_draft_group_account")!.p_loan.fields).amount).toBe(60);
  });
});

describe("etiquetas y necesidad al guardar", () => {
  it("van en el registro", async () => {
    const { post, ultima } = await montar();
    await post("/api/bandeja/aprobar", { id: D.apple, tipo: "gasto", importe: 180, cuenta: C.bcp, subcategoria: S.restaurantes, fecha: "2026-12-27", etiquetas: [T.cusco, T.trabajo], necesidad: "prioritaria" });
    const a = ultima("web_approve_inbox_draft")!;
    const campos = plano(Object.values(a).find((x) => x && typeof x === "object" && "tag_refs" in (x as object)));
    expect(campos).toMatchObject({ need_override: "prioritaria", tag_refs: [T.cusco, T.trabajo] });
  });
  it("y «Dejar para después» guarda las etiquetas", async () => {
    const { post, ultima } = await montar();
    expect((await post("/api/bandeja/editar", { id: D.apple, etiquetas: [T.cusco] })).status).toBe(200);
    expect(JSON.stringify(ultima("web_update_inbox_draft"))).toContain(T.cusco);
  });
});
