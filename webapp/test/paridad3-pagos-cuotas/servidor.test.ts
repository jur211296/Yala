/** Lo que el Worker guarda y lee de un pago (YAL-872): suscripción, avisos, moneda, logo, foto y el pago que se comparte. */
import { describe, expect, it } from "vitest";
import type { PagoEditable } from "../../src/client/app/api";
import type { DetalleDePago, MesDePagos } from "../../src/worker/lecturas/pagos";
import { CTA, lima, P, pago, SUB } from "../paridad-pagos/montaje";
import { DEPA, internet, LUIS, montar, PIA, refs, YO } from "./montaje";

const HOY = "2027-01-02";
const base = { nombre: "Netflix", monto: 45, tipo: "expense", cuenta: CTA, subcategoria: SUB, recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2027-01-05", dia_del_mes: 5 };
const compartido = { grupo: DEPA, divisa: "PEN", tipo: "equal", participantes: [YO, LUIS, PIA], valores: {} };
const jpeg = btoa(String.fromCharCode(0xff, 0xd8, 0xff, 0xe0, ...Array(60).fill(7), 0xff, 0xd9));

describe("guardar un pago", () => {
  it("PAGO-19 y 22 · Netflix queda como suscripción y avisa el día y 3 días antes", async () => {
    const n = await montar(HOY);
    expect((await n.guardar({ ...base, suscripcion: true })).status).toBe(201);
    expect(n.llamadas.at(-1)!.fn).toBe("web_upsert_scheduled_payment");
    expect(n.escrito()).toMatchObject({ payment_category: "subscription", notify_on_due_date: true, notify_days_before: 3, currency_code: "PEN" });
  });
  it("PAGO-19 · sale en Suscripciones y en su total del mes", async () => {
    const n = await montar(HOY, [pago({ sync_id: P.a, name: "Netflix", amount: 45, payment_category: "subscription", next_due_date: lima("2027-01-05"), day_of_month: 5 })]);
    const m = await n.leer<MesDePagos>("/api/pagos/mes?mes=2027-01");
    expect(m.suscripciones.map((s) => s.nombre)).toEqual(["Netflix"]);
    expect(JSON.stringify(m)).toContain("45");
  });
  it("PAGO-21 · solo los días de aviso de la app; PAGO-30 · sus topes", async () => {
    const n = await montar(HOY);
    expect((await n.guardar({ ...base, aviso_dias_antes: 30, aviso_el_dia: false })).status).toBe(201);
    expect(n.escrito()).toMatchObject({ notify_on_due_date: false, notify_days_before: 30 });
    expect((await n.guardar({ ...base, aviso_dias_antes: 4 })).status).toBe(400);
    expect((await n.guardar({ ...base, frecuencia: "yearly", cada: 6 })).status).toBe(400);
    expect((await n.guardar({ ...base, frecuencia: "daily", cada: 30 })).status).toBe(201);
  });
  it("PAGO-27 y 28 · la moneda es la de la cuenta, y la subcategoría se pide", async () => {
    const n = await montar(HOY);
    await n.guardar({ ...base, divisa: "USD" });
    expect(n.escrito().currency_code).toBe("PEN");
    const { subcategoria: _s, ...sin } = base;
    expect((await n.guardar(sin)).body).toMatchObject({ campo: "subcategoria" });
  });
  it("un nombre de más de 120 letras va por la función de web9_23, y sin ella se dice", async () => {
    const largo = "a".repeat(150);
    const n = await montar(HOY);
    await n.guardar({ ...base, nombre: largo });
    expect(n.llamadas.at(-1)!.fn).toBe("web_save_payment");
    const sin = await montar(HOY, [], { sinSQL: true });
    expect((await sin.guardar({ ...base, nombre: largo })).status).toBe(409);
    expect((await sin.guardar(base)).status).toBe(201);
  });
});

describe("PAGO-25 · logo y foto", () => {
  it("la foto sube a su carpeta, se guarda con el pago y se puede leer", async () => {
    const fotos = new Map<string, BodyInit>();
    const n = await montar(HOY, [], { fotos });
    const r = await n.mandar("/api/pagos/foto", { foto: jpeg });
    expect(r.status).toBe(201);
    const ref = r.body.foto as string;
    expect([...fotos.keys()]).toEqual([`scheduled-payment-logos/${n.ana.id.toLowerCase()}/${ref}`]);
    await n.guardar({ ...base, foto: ref });
    expect(n.escrito()).toMatchObject({ custom_logo_ref: ref, brand_logo_id: "none" });
    const v = await n.pedir(`/api/pagos/foto?ref=${ref}`);
    expect([v.status, v.headers.get("Content-Type"), v.headers.get("X-Content-Type-Options")]).toEqual([200, "image/jpeg", "nosniff"]);
  });
  it("solo un JPEG, y solo su nombre", async () => {
    const n = await montar(HOY, [], { fotos: new Map() });
    expect((await n.mandar("/api/pagos/foto", { foto: btoa("<svg/>") })).status).toBe(400);
    expect((await n.pedir("/api/pagos/foto?ref=../otra/x.jpg")).status).toBe(400);
    expect((await n.guardar({ ...base, foto: "../x.jpg" })).status).toBe(400);
    expect((await n.guardar({ ...base, logo: "<script>" })).status).toBe(400);
  });
  it("la lista lleva el logo elegido y lo compartido", async () => {
    const n = await montar(HOY, [internet({ brand_logo_id: "movistar" })]);
    const m = await n.leer<MesDePagos>("/api/pagos/mes?mes=2027-01");
    expect(m.fechas[0]).toMatchObject({ logo: "movistar", importe: 40, compartido: { total: 120, entre: 3 } });
  });
});

describe("PAGO-24 · compartir con un grupo", () => {
  it("Internet de S/ 120 entre 3: se guardan tus S/ 40, el total y el reparto con los ids de la app", async () => {
    const n = await montar(HOY);
    expect((await n.guardar({ ...base, nombre: "Internet", monto: 120, cuenta: undefined, subcategoria: undefined, compartido })).status).toBe(201);
    expect(n.llamadas.at(-1)!.fn).toBe("web_save_payment");
    const e = n.escrito();
    expect([Number(e.amount), Number(e.split_total_amount), e.split_type, e.group_zone_id]).toEqual([40, 120, "equal", DEPA]);
    expect(String(e.split_participant_ids_raw).toUpperCase().split(",").sort()).toEqual(refs.map((r) => r.toUpperCase()).sort());
  });
  it("sin web9_23 lo dice y no guarda nada a medias", async () => {
    const n = await montar(HOY, [], { sinSQL: true });
    expect((await n.guardar({ ...base, monto: 120, compartido })).status).toBe(409);
    expect(n.llamadas).toEqual([]);
  });
  it("se vuelve a abrir con su reparto, y un grupo ajeno no vale", async () => {
    const n = await montar(HOY, [internet()]);
    const { pago: p } = await n.leer<{ pago: PagoEditable }>(`/api/planificacion/editable?tipo=pago&id=${P.a}`);
    expect(p).toMatchObject({ monto: 40, bloqueado: false, compartido: { grupo: DEPA, total: 120, tipo: "equal" } });
    expect(p.compartido!.participantes.map((x) => x.toLowerCase()).sort()).toEqual(refs.map((x) => x.toLowerCase()).sort());
    expect((await n.guardar({ ...base, monto: 120, compartido: { ...compartido, grupo: "SplitGroup-otro" } })).status).toBeGreaterThanOrEqual(400);
    expect((await n.guardar({ id: P.a, monto: 150 })).body).toMatchObject({ campo: "reparto" });
  });
});

describe("«Apuntar en el grupo»", () => {
  const hacer = (n: Awaited<ReturnType<typeof montar>>, o: object = {}) => n.mandar("/api/pagos/apuntar-en-grupo", { id: P.a, dia: "2027-01-05", ...o });
  it("el gasto entero va al grupo, repartido, y el pago pasa a febrero", async () => {
    const n = await montar("2027-01-05", [internet()]);
    const r = await hacer(n);
    expect(r.body).toMatchObject({ grupo: DEPA, estado: "hecho" });
    expect(n.gastos).toHaveLength(1);
    expect(n.gastos[0]).toMatchObject({ groupId: DEPA, description: "Internet", amount: 120, currency: "PEN", paidBy: YO });
    expect(n.gastos[0]!.parts.map((x) => x.amount)).toEqual([40, 40, 40]);
    expect(n.llamadas.at(-1)!.args.p_payment).toMatchObject({ set: { next_due_date: "2027-02-05T05:00:00.000Z" } });
    // Otra vez, porque no llegó la respuesta: el mismo gasto, no dos.
    await hacer(n);
    expect(n.gastos).toHaveLength(1);
  });
  it("uno que cambia cada vez se apunta con lo que costó", async () => {
    const n = await montar("2027-01-05", [internet({ is_variable_amount: true })]);
    await hacer(n, { total: 100 });
    expect(n.gastos[0]!.parts.map((x) => x.amount).sort()).toEqual([33.33, 33.33, 33.34]);
  });
  it("si alguien ya no está, el iPhone se adelantó o falta el SQL, no escribe en el grupo", async () => {
    const sinPia = await montar("2027-01-05", [internet()], { miembros: [YO, LUIS] });
    expect((await hacer(sinPia)).body).toMatchObject({ campo: "personas" });
    const conflicto = await montar("2027-01-05", [internet()], { conflicto: true });
    expect((await hacer(conflicto)).status).toBe(409);
    const sinSQL = await montar("2027-01-05", [internet()], { sinSQL: true });
    expect((await hacer(sinSQL)).status).toBe(409);
    expect([...sinPia.gastos, ...conflicto.gastos, ...sinSQL.gastos]).toEqual([]);
  });
  it("el detalle dice el total, entre cuántos y sus etiquetas", async () => {
    const n = await montar("2027-01-05", [internet()]);
    const { pago: d } = await n.leer<{ pago: DetalleDePago }>(`/api/pagos/detalle?id=${P.a}`);
    expect(d).toMatchObject({ importe: 40, compartido: { total: 120, entre: 3, tipo: "equal" } });
  });
});
