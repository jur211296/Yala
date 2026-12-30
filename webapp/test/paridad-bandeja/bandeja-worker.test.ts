/** Paridad de la Bandeja (YAL-821), por el Worker: cada `it` lleva el ejemplo de su ticket. */
import { describe, expect, it } from "vitest";
import { ALQUILER, BCP, D, lazo, montar, NETFLIX, REGISTRO_UNIDO, SUB, tocar, TX, type Fila } from "./montaje";

const GUARDAR_ALQUILER = { id: D.alquiler, tipo: "gasto", importe: 1500, cuenta: BCP, subcategoria: SUB, fecha: "2027-01-15" };
const GUARDAR_WONG = { id: D.wong, tipo: "gasto", importe: 89.9, cuenta: BCP, subcategoria: SUB, fecha: "2027-01-14" };
const plano = (c: unknown): Fila => Object.assign({}, ...Object.values(c as Record<string, Fila>));

describe("BAN-01 · pendientes de un pago planificado o unidos", () => {
  it("Alquiler de S/ 1,500 que vence hoy: «Guardar» crea el registro y deja el pago hecho, en una llamada", async () => {
    const { post, llamadas } = await montar();
    const r = await post("/api/bandeja/aprobar", GUARDAR_ALQUILER);
    expect(r.status).toBe(200);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_approve_linked_draft", "web_learn_choice"]);
    const a = llamadas[0]!.args;
    expect(plano(a.p_tx_fields)).toMatchObject({ amount: "-1500.0000", scheduled_payment_ref: ALQUILER, local_day: "2027-01-15" });
    expect(a.p_cols).toMatchObject({ account_ref: BCP, cached_account_name: "BCP", cached_subcategory_name: "Hogar" });
    expect(a.p_payment).toEqual({
      id: ALQUILER,
      expect: { last_paid_date: null, next_due_date: "2027-01-15T05:00:00.000Z", is_active: true, skipped_dates_raw: null },
      set: { last_paid_date: "2027-01-15T05:00:00.000Z", next_due_date: "2027-02-15T05:00:00.000Z" },
    });
  });

  it("descartarlo salta esa fecha y el pago pasa a la siguiente", async () => {
    const { post, llamadas } = await montar();
    expect((await post("/api/bandeja/descartar", { id: D.alquiler })).status).toBe(200);
    expect(llamadas[0]!.fn).toBe("web_discard_linked_draft");
    expect((llamadas[0]!.args.p_payment as Fila).set).toEqual({ skipped_dates_raw: ["2027-01-15"], next_due_date: "2027-02-15T05:00:00.000Z" });
  });

  it("si otro pendiente retiene la misma fecha, descartar uno no toca el pago", async () => {
    const gemelo = "dddddddd-0000-4000-8000-0000000000aa";
    const { post, llamadas } = await montar({
      cambiar: (sb) => {
        const t = (sb as unknown as { tables: Map<string, Fila[]> }).tables;
        const b = t.get("inbox_drafts")!.find((x) => x.sync_id === D.alquiler)!;
        t.get("inbox_drafts")!.push({ ...b, sync_id: gemelo });
        t.get("inbox_draft_links")!.push({ ...lazo({ sync_id: gemelo, status_raw: "pending", source_type_raw: "scheduledPayment", payment_ref: ALQUILER }), user_id: b.user_id, deleted: false });
      },
    });
    await post("/api/bandeja/descartar", { id: D.alquiler });
    expect((llamadas[0]!.args.p_payment as Fila).set).toEqual({});
  });

  it("editar uno planificado y uno unido va por la función que los admite; uno suelto, por la de siempre", async () => {
    const { post, llamadas } = await montar();
    await post("/api/bandeja/editar", { id: D.alquiler, nota: "Alquiler enero" });
    await post("/api/bandeja/editar", { id: D.unido, importe: 21 });
    await post("/api/bandeja/editar", { id: D.suelto, nota: "Taxi casa" });
    expect(llamadas.map((l) => l.fn)).toEqual(["web_edit_linked_draft", "web_edit_linked_draft", "web_update_inbox_draft"]);
    expect(llamadas[1]!.args.p_cols).toEqual({ amount: "-21.0000" });
  });

  it("la Bandeja los da por editables con el SQL; sin él, solo para leer y sin preguntas, y lo suelto sigue igual", async () => {
    const con = await (await montar()).bandeja();
    const de = (l: typeof con.pendientes, id: string) => l.find((b) => b.sync_id === id)!;
    expect(de(con.pendientes, D.alquiler)).toMatchObject({ enlazado: true, sePuede: true, pago: { nombre: "Alquiler", antes: null } });
    expect(de(con.pendientes, D.unido)).toMatchObject({ enlazado: true, sePuede: true });
    const m = await montar({ sinSql: true });
    const sin = await m.bandeja();
    expect(de(sin.pendientes, D.alquiler)).toMatchObject({ enlazado: true, sePuede: false });
    expect(de(sin.pendientes, D.unido)).toMatchObject({ enlazado: true, sePuede: false });
    expect(de(sin.pendientes, D.suelto)).toMatchObject({ enlazado: false, sePuede: true });
    expect(sin.preguntas).toEqual({ parejas: [], pagos: [], planificados: [] });
    expect((await m.archivados()).every((b) => b.archivo === null)).toBe(true);
    expect((await m.post("/api/bandeja/aprobar", { ...GUARDAR_WONG, id: D.suelto, importe: 7 })).status).toBe(200);
    expect(await m.post("/api/bandeja/devolver", { id: D.descartado })).toMatchObject({ status: 409, body: { error: "escritura_apagada" } });
  });
});

describe("BAN-02 · un posible duplicado se pregunta", () => {
  it("Wong S/ 89.90 a mano y por Apple Pay: no se guarda, y dice cuál es el parecido", async () => {
    const { post, bandeja, llamadas } = await montar();
    expect((await bandeja()).pendientes.find((b) => b.sync_id === D.wong)?.yaRegistrado).toMatchObject({ nota: "Wong", importe: -89.9, dia: "2027-01-14" });
    const r = await post("/api/bandeja/aprobar", GUARDAR_WONG);
    expect(r).toMatchObject({ status: 409, body: { error: "duplicado", registro: { nota: "Wong", importe: -89.9, divisa: "PEN", dia: "2027-01-14" } } });
    expect(llamadas).toEqual([]);
    expect((await post("/api/bandeja/aprobar", { ...GUARDAR_WONG, aunqueSeParezca: true })).status).toBe(200);
    expect(llamadas.map((l) => l.fn)).toEqual(["web_update_inbox_draft", "web_approve_inbox_draft", "web_learn_choice"]);
  });

  it("compara con los datos corregidos: un taxi de S/ 7 que se corrige a S/ 89.90 avisa, y Wong corregido a S/ 95 no", async () => {
    const { post } = await montar();
    expect((await post("/api/bandeja/aprobar", { ...GUARDAR_WONG, id: D.suelto })).status).toBe(409);
    expect((await post("/api/bandeja/aprobar", { ...GUARDAR_WONG, importe: 95 })).status).toBe(200);
  });

  it("si el registro salió de otro aviso de Apple Pay es otra compra igual: no avisa", async () => {
    const { post, bandeja } = await montar({
      cambiar: (sb) => tocar("inbox_draft_links", D.guardado, { source_type_raw: "applePay", approved_ref: TX.wong })(sb),
    });
    expect((await bandeja()).pendientes.find((b) => b.sync_id === D.wong)?.yaRegistrado).toBeNull();
    expect((await post("/api/bandeja/aprobar", GUARDAR_WONG)).status).toBe(200);
  });
});

describe("BAN-05 y BAN-12 · Archivados", () => {
  it("el gasto de S/ 200 descartado por error vuelve; el guardado abre su registro; si se borró, vuelve a pendientes", async () => {
    const { archivados, post, llamadas } = await montar();
    const de = Object.fromEntries((await archivados()).map((b) => [b.sync_id, b.archivo]));
    expect(de[D.descartado]).toEqual({ registro: null, devolver: true, eliminar: true });
    expect(de[D.guardado]).toEqual({ registro: TX.guardado, devolver: false, eliminar: true });
    expect(de[D.sinRegistro]).toEqual({ registro: null, devolver: true, eliminar: true });
    expect((await post("/api/bandeja/devolver", { id: D.descartado })).status).toBe(200);
    expect(llamadas[0]).toMatchObject({ fn: "web_return_draft", args: { p_sync_id: D.descartado, p_needs: [], p_payment: null } });
    expect((await post("/api/bandeja/eliminar", { id: D.descartado })).status).toBe(200);
    expect(llamadas[1]).toMatchObject({ fn: "web_delete_draft", args: { p_sync_id: D.descartado } });
  });

  it("un pago descartado que vuelve recupera su fecha, y dice lo que aún le falta", async () => {
    const { post, llamadas } = await montar({
      cambiar: (sb) => {
        tocar("inbox_drafts", D.alquiler, { status_raw: "rejected", account_ref: null })(sb);
        tocar("inbox_draft_links", D.alquiler, { status_raw: "rejected" })(sb);
        tocar("scheduled_payments", ALQUILER, { skipped_dates_raw: ["2027-01-15"], next_due_date: "2027-02-15T05:00:00.000Z" })(sb);
      },
    });
    await post("/api/bandeja/devolver", { id: D.alquiler });
    expect(llamadas[0]!.args.p_needs).toEqual(["account"]);
    expect((llamadas[0]!.args.p_payment as Fila).set).toEqual({ skipped_dates_raw: [] });
  });
});

describe("BAN-09 · «¿Es el mismo gasto?»", () => {
  it("café de S/ 12 por Apple Pay y por correo: pregunta, y «Es el mismo» los une con las dos fuentes", async () => {
    const { bandeja, post, llamadas } = await montar();
    const { parejas } = (await bandeja()).preguntas;
    expect(parejas).toEqual([expect.objectContaining({ sostiene: D.cafePay, llega: D.cafeCorreo })]);
    expect((await post("/api/bandeja/unir", { sostiene: D.cafePay, llega: D.cafeCorreo })).status).toBe(200);
    const a = llamadas[0]!.args;
    expect(llamadas[0]!.fn).toBe("web_join_drafts");
    expect(a).toMatchObject({ p_holder_id: D.cafePay, p_arriving_id: D.cafeCorreo, p_new_holder: null });
    expect(a.p_cols).toMatchObject({ note: "Cafe Altomayo", amount: "-12.0000", date: "2027-01-15T13:00:00.000Z", cached_currency_code: "PEN", needs_user_input: ["account", "subcategory"] });
    expect(a.p_join).toMatchObject({
      source: { source: "applePay", currencyCode: "PEN", hasExactTime: true },
      member: { facts: { source: "bankEmail", last4: "4321" }, sourceTypeRaw: "emailAlert", fields: { note: "ALTOMAYO SAC", amount: -12 } },
      expect: { arriving_amount: -12, holder_amount: -12, arriving_members: 0, holder_members: 0 },
    });
  });

  it("«Separar» devuelve cada fuente como pendiente aparte, y al que sostenía lo que tenía antes", async () => {
    const { post, llamadas } = await montar();
    const r = await post("/api/bandeja/separar", { id: D.unido });
    expect(r.status).toBe(200);
    const a = llamadas[0]!.args as { p_cols: Fila; p_members: { id: string; cols: Fila }[] };
    // El importe era del correo y la categoría también: vuelven a lo de Apple Pay.
    expect(a.p_cols).toMatchObject({ amount: "-20.0000", subcategory_ref: null, needs_user_input: ["subcategory"] });
    expect(a.p_cols).not.toHaveProperty("note");
    expect(a.p_members).toHaveLength(1);
    expect(a.p_members[0]!.cols).toMatchObject({ note: "TAMBO SAC", amount: "-20.5000", source_type_raw: "emailAlert", evidence: "BCP · ****4321", created_at: "2027-01-13T16:00:00.000Z", confidence_amount: "1.0" });
    expect(r.body.separados).toEqual([{ id: D.unido, importe: -20 }, { id: a.p_members[0]!.id, importe: -20.5 }]);
  });

  it("lo que la persona cambió después de unir se queda al separar", async () => {
    const { post, llamadas } = await montar({ cambiar: tocar("inbox_drafts", D.unido, { amount: -25, note: "Tambo y taxi" }) });
    await post("/api/bandeja/separar", { id: D.unido });
    expect(llamadas[0]!.args.p_cols).not.toHaveProperty("amount");
    expect(llamadas[0]!.args.p_cols).not.toHaveProperty("note");
  });
});

describe("BAN-10 · «¿Es tu pago «Netflix»?»", () => {
  it("Netflix de S/ 44.90: pregunta con su estimado y «Sí» lo enlaza creando su pendiente", async () => {
    const { bandeja, post, llamadas } = await montar();
    const { pagos, planificados } = (await bandeja()).preguntas;
    expect(pagos).toEqual([expect.objectContaining({ llega: D.netflix, pago: NETFLIX, nivel: 1 })]);
    expect(planificados).toEqual([{ id: NETFLIX, nombre: "Netflix", importe: -42, divisa: "PEN", estimado: true, vence: "2027-01-16", borrador: null }]);
    expect((await post("/api/bandeja/es-pago", { id: D.netflix, pago: NETFLIX })).status).toBe(200);
    const a = llamadas[0]!.args;
    expect(a.p_new_holder).toMatchObject({ note: "Netflix", amount: "-42.0000", source_type_raw: "subscription", source_scheduled_payment_ref: NETFLIX, date: "2027-01-16T05:00:00.000Z" });
    // Conserva el nombre, la cuenta y la categoría del pago; el importe y la fecha son los del banco.
    expect(a.p_cols).toMatchObject({ note: "Netflix", amount: "-44.9000", date: "2027-01-15T05:00:00.000Z", cached_currency_code: "PEN" });
    expect(a.p_join).toMatchObject({ source: { source: "planned" }, estimate: true, expect: { next_due: "2027-01-16T05:00:00.000Z", holder_amount: -42 } });
  });

  it("ya enlazado, la fila sabe el estimado de antes, y el comercio queda aprendido", async () => {
    const unido = {
      ...REGISTRO_UNIDO,
      holderSource: { source: "planned", currencyCode: "PEN", hasExactTime: false },
      holderBefore: { note: "Netflix", amount: -42, date: Date.parse("2027-01-16T05:00:00.000Z") },
      holderIsEstimate: true,
      members: [{ ...REGISTRO_UNIDO.members[0]!, fields: { note: "NFLX DIGITAL", amount: -44.9 } }],
    };
    const { bandeja, post, llamadas } = await montar({
      cambiar: (sb) => {
        tocar("inbox_drafts", D.unido, { source_type_raw: "subscription", note: "Netflix", amount: -44.9 })(sb);
        tocar("inbox_draft_links", D.unido, { source_type_raw: "subscription", payment_ref: NETFLIX, join_info: unido })(sb);
      },
    });
    const b = await bandeja();
    expect(b.pendientes.find((x) => x.sync_id === D.unido)?.pago).toEqual({ id: NETFLIX, nombre: "Netflix", antes: -42 });
    // Guardarlo paga la ocurrencia del 16, no la fecha del banco.
    await post("/api/bandeja/aprobar", { id: D.unido, tipo: "gasto", importe: 44.9, cuenta: BCP, subcategoria: SUB, fecha: "2027-01-13" });
    expect((llamadas[0]!.args.p_payment as Fila).set).toEqual({ last_paid_date: "2027-01-13T15:00:00.000Z", next_due_date: "2027-02-16T05:00:00.000Z" });
  });
});
