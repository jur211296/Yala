/** EST-68 y EST-69 · los préstamos con personas en el flujo, lo que va a tus metas y el pago de las tarjetas. */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { beforeAll, describe, expect, it, vi } from "vitest";
import type { WebGroupRows } from "../../src/worker/groups";
import { metasDeUnMes } from "../../src/worker/lecturas/flujoExtras";
import type { FlujoDeCaja, MesDelFlujo } from "../../src/worker/lecturas/flujo";
import type { MetaLeida } from "../../src/worker/lecturas/metas";
import { abrir, CUENTA, filas, LINEA, SUB, type Fila, type Filas } from "./nube";

vi.mock("../../src/client/app/Shell", () => ({ NoCargo: () => null, Desactualizado: () => null, ultimoPedido: () => () => () => undefined }));
// La hoja de verdad necesita un navegador: aquí importa lo que lleva dentro.
vi.mock("../../src/client/app/Hoja", () => ({ Hoja: ({ children }: { children: unknown }) => children }));
const cargar = (f: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${f}`, import.meta.url).href);
const texto = (html: string) => html.replace(/<[^>]+>/g, " ").replace(/&#x27;/g, "'").replace(/[\u00a0\u202f]/g, " ").replace(/\s+/g, " ");
const pintar = (C: unknown, props: Record<string, unknown>) => renderToStaticMarkup(createElement(C as never, props as never));
beforeAll(async () => {
  (globalThis as { React?: unknown }).React = (await import("react")).default;
});

const deMes = (d: FlujoDeCaja, mes: string) => d.meses.find((m) => m.mes === `${mes}-01`)!;
/** Empieza, entra, sale y lo que movió el saldo dan el cierre. */
const cuadra = (m: MesDelFlujo) => expect(m.empieza! + m.entro + m.falta_entrar - m.salio - m.falta_salir + m.movio.reduce((a, x) => a + x.importe, 0)).toBeCloseTo(m.cierra!, 1);

// ─── EST-68 ────────────────────────────────────────────────────────────────────────────────────────────────────

const GRUPOS = "99999999-0000-4000-8000-000000000001";
interface Pago {
  /** «Le presté», «Me prestó», o lo que me abona. */
  que: "le" | "me" | "abono";
  monto: number;
  el: string;
  para?: string;
  /** Su dinero espera en la Bandeja: no está en ninguna cuenta. */
  bandeja?: boolean;
  divisa?: string;
}

/** El mundo de `PrestamosFlujoSaldoTests`: BCP con S/ 1,000, Diego como persona y un plan sin líneas. */
async function mundo(pagos: Pago[], conGrupos: boolean, ahora = "2026-12-15T17:00:00Z") {
  const id = (n: number) => `dddddddd-0000-4000-8000-${String(n).padStart(12, "0")}`;
  const settlements: Fila[] = [];
  const tx: Fila[] = [{ sync_id: "inicial", date: "2026-11-03T15:00:00Z", amount: 1000, currency_code: "PEN", account_ref: CUENTA, balance_adjustment_type: "initial_balance" }];
  pagos.forEach((p, i) => {
    const sale = p.que === "le";
    settlements.push({ sync_id: id(i), from_member_key: sale ? "yo" : "diego", to_member_key: sale ? "diego" : "yo", amount: p.monto.toFixed(4), currency_code: p.divisa ?? "PEN", date: `${p.el}T15:00:00Z`, is_confirmed: true, is_loan: p.que !== "abono", loan_due_date: p.para ? `${p.para}T15:00:00Z` : null, note: null });
    if (p.bandeja) return;
    // En la nube, el pago lleva su id en mayúsculas, como lo guarda la app.
    const fila = (cuenta: string, signo: number) => ({ sync_id: `${cuenta.slice(0, 4)}-${i}`, date: `${p.el}T15:00:00Z`, amount: signo * p.monto, currency_code: p.divisa ?? "PEN", account_ref: cuenta, split_settlement_id: id(i).toUpperCase() });
    tx.push(fila(CUENTA, sale ? -1 : 1), fila(GRUPOS, sale ? 1 : -1));
  });
  const base = filas();
  const rows: Filas = {
    ...base,
    accounts: [base.accounts![0]!, { ...base.accounts![0]!, sync_id: GRUPOS, name: "Grupos", is_system_account: true }],
    cashflow_plans: [{ ...base.cashflow_plans![0]!, default_months_ahead: 1, default_months_back: 0 }],
    cashflow_lines: [], cashflow_overrides: [], scheduled_payments: [], tx_items: tx,
    user_preferences: [["defaultCurrencyCode", "PEN"], ["timeZoneIdentifier", "America/Lima"], ["includeGroupsInPanelTotal", String(conGrupos)]].map(([key, value]) => ({ key, value })),
    split_settlements: settlements.map((s) => ({ sync_id: s.sync_id, group_id: "SplitGroup-diego", is_loan: s.is_loan })),
  };
  const grupo = { group_id: "SplitGroup-diego", me: "yo", group: { is_person: true }, members: [{ member_key: "yo", display_name: "Ana" }, { member_key: "diego", display_name: "Diego" }], expenses: [], shares: [], settlements } as unknown as WebGroupRows;
  const n = await abrir(rows, { grupos: [grupo], ahora });
  const d = (await n.pedir("/api/flujo-de-caja"))[1] as FlujoDeCaja;
  return { d, dic: deMes(d, "2026-12"), ene: deMes(d, "2027-01") };
}

describe("EST-68 · los préstamos con personas", () => {
  it("el ejemplo del ticket: Ana te devuelve S/ 500 el 15 de enero y enero cierra S/ 500 más alto", async () => {
    const con = await mundo([{ que: "le", monto: 500, el: "2026-12-05", para: "2027-01-15" }], false);
    const sin = await mundo([{ que: "le", monto: 500, el: "2026-12-05" }], false);
    expect(con.ene.cierra! - sin.ene.cierra!).toBe(500);
    expect(con.ene).toMatchObject({ falta_entrar: 500, prestamos: [{ persona: "Diego", sentido: "lePreste", importe: 500, fecha: "2027-01-15" }] });
    expect(con.d.prestamos_leidos).toBe(true);
    cuadra(con.ene);
  });

  // Los casos de `PrestamosFlujoSaldoTests`, con las cifras de la app: cierre de diciembre y de enero, sin y con Grupos en el saldo.
  const casos: [string, Pago[], [number, number], [number, number]][] = [
    ["devuelve este mes", [{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-28" }], [1000, 1000], [1000, 1000]],
    ["«Me prestó»", [{ que: "me", monto: 200, el: "2026-12-05", para: "2026-12-20" }], [1000, 1000], [1000, 1000]],
    ["para enero", [{ que: "le", monto: 500, el: "2026-12-05", para: "2027-01-10" }], [500, 1000], [1000, 1000]],
    ["sin fecha", [{ que: "le", monto: 120, el: "2026-12-05" }], [880, 880], [1000, 1000]],
    ["vencido: se espera mañana", [{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-10" }], [1000, 1000], [1000, 1000]],
    ["saldado", [{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-28" }, { que: "abono", monto: 500, el: "2026-12-09" }], [1000, 1000], [1000, 1000]],
    ["con un abono parcial", [{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-28" }, { que: "abono", monto: 150, el: "2026-12-09" }], [1000, 1000], [1000, 1000]],
    ["prestado por delante", [{ que: "le", monto: 500, el: "2026-12-28", para: "2027-01-10" }], [500, 1000], [1000, 1000]],
    ["un abono por delante", [{ que: "le", monto: 500, el: "2026-12-05", para: "2027-01-10" }, { que: "abono", monto: 500, el: "2026-12-28" }], [1000, 1000], [1000, 1000]],
    ["un abono parcial por delante", [{ que: "le", monto: 500, el: "2026-12-05", para: "2027-01-10" }, { que: "abono", monto: 150, el: "2026-12-28" }], [650, 1000], [1000, 1000]],
    ["«Me prestó» por delante", [{ que: "me", monto: 200, el: "2026-12-20", para: "2027-01-10" }], [1200, 1000], [1000, 1000]],
    ["un regreso puesto antes que el préstamo", [{ que: "le", monto: 500, el: "2027-01-05", para: "2026-12-29" }], [1000, 1000], [1000, 1000]],
    ["con el dinero en la Bandeja", [{ que: "me", monto: 200, el: "2026-12-20", para: "2027-01-10", bandeja: true }], [1000, 1000], [1000, 1000]],
  ];
  it.each(casos)("%s: cierra lo mismo que el iPhone", async (_, pagos, sin, con) => {
    for (const [grupos, cierres] of [[false, sin], [true, con]] as const) {
      const { dic, ene } = await mundo(pagos, grupos);
      expect([dic.cierra, ene.cierra], `Grupos en el saldo: ${grupos}`).toEqual(cierres);
      cuadra(dic);
      cuadra(ene);
    }
  });
  it("lo que ya está en el saldo se dice aparte, y no se cuenta dos veces", async () => {
    const { dic } = await mundo([{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-28" }], true);
    expect(dic.prestamos[0]!.ya_en_el_saldo).toBe(true);
    expect(dic.movio).toContainEqual({ motivo: "prestamos", importe: -500 });
  });
  it("lo que falta, en qué mes y en qué orden", async () => {
    const importes = (m: MesDelFlujo) => m.prestamos.map((p) => p.importe);
    const parcial = await mundo([{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-28" }, { que: "abono", monto: 150, el: "2026-12-09" }], false);
    expect(importes(parcial.dic)).toEqual([350]);
    const saldado = await mundo([{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-28" }, { que: "abono", monto: 500, el: "2026-12-09" }], false);
    expect(importes(saldado.dic)).toEqual([]);
    const varios = await mundo([{ que: "le", monto: 100, el: "2026-12-01" }, { que: "le", monto: 200, el: "2026-12-02", para: "2026-12-28" }, { que: "me", monto: 300, el: "2026-12-03", para: "2026-12-20" }], false);
    expect(varios.dic.prestamos.map((p) => [p.sentido, p.fecha])).toEqual([["mePresto", "2026-12-20"], ["lePreste", "2026-12-28"], ["lePreste", null]]);
    // Sin fecha se enseña y no suma.
    expect([varios.dic.falta_entrar, varios.dic.falta_salir]).toEqual([200, 300]);
  });
  it("vencido el último día del mes pasa al siguiente", async () => {
    const { dic, ene } = await mundo([{ que: "le", monto: 500, el: "2026-12-05", para: "2026-12-10" }], false, "2026-12-31T17:00:00Z");
    expect([dic.prestamos.length, ene.prestamos.length, dic.cierra]).toEqual([0, 1, 500]);
  });
  it("si Grupos no contesta, el flujo sale igual y lo dice", async () => {
    const n = await abrir();
    const d = (await n.pedir("/api/flujo-de-caja"))[1] as FlujoDeCaja;
    expect([d.hay_plan, d.prestamos_leidos]).toEqual([true, false]);
    expect((await mundo([], false)).d.prestamos_leidos).toBe(true);
  });
  it("cada uno sale en su lado, con su fecha o «Sin fecha»", async () => {
    const { dic } = await mundo([{ que: "le", monto: 100, el: "2026-12-01" }, { que: "me", monto: 300, el: "2026-12-03", para: "2026-12-20" }], false);
    const { PrestamosDelMes } = await cargar("flujo/ExtrasDelMes.tsx");
    expect(texto(pintar(PrestamosDelMes, { m: dic, lado: "ingresos", divisa: "PEN" }))).toMatch(/Diego te devuelve Sin fecha S\/ 100/);
    expect(texto(pintar(PrestamosDelMes, { m: dic, lado: "gastos", divisa: "PEN" }))).toMatch(/A Diego 20 dic\.? S\/ 300/);
  });
});

// ─── EST-69 ────────────────────────────────────────────────────────────────────────────────────────────────────

describe("EST-69 · lo que va a tus metas", () => {
  type Meta = Pick<MetaLeida, "nombre" | "divisa" | "cumplida" | "llegas" | "aparta">;
  const meta = (nombre: string, aparta: number, mas: Partial<Meta> = {}): Meta => ({ nombre, divisa: "PEN", cumplida: false, llegas: null, aparta: { "2027-01": aparta }, ...mas });
  const mes = (queda: number, lista: Meta[], exacta = true) => metasDeUnMes("2027-01", queda, lista, "PEN", (v) => ({ valor: v * 3.75, exacta }));

  it("el ejemplo del ticket: te quedan S/ 800, aportas 300 a «Viaje» y después te quedarían 500", () => {
    expect(mes(800, [meta("Viaje", 300)])).toEqual({ para: 300, aproximado: false, despues: 500, despues_aproximado: false, llegan: [] });
  });
  it("los casos de `MetasEnFlujoTests`", () => {
    expect(mes(4000, [meta("Fondo", 500), meta("Viaje a Cusco", 300)])).toMatchObject({ para: 800, despues: 3200 });
    expect(mes(4000, [meta("Fondo", 500, { cumplida: true })])).toBeNull();
    expect(mes(4000, [])).toBeNull();
    expect(mes(4000, [meta("Viaje", 100, { divisa: "USD" })], false)).toMatchObject({ para: 375, aproximado: true });
    expect(mes(4000, [meta("Viaje", 100, { divisa: "USD" })])).toMatchObject({ para: 375, aproximado: false, despues_aproximado: false });
    const dos = [meta("Fondo", 2000), meta("Viaje", 5, { divisa: "USD" })];
    expect(mes(2030, dos, false)).toMatchObject({ para: 2018.75, aproximado: false, despues: 11.25, despues_aproximado: true });
    expect(mes(6000, dos, false)).toMatchObject({ aproximado: false, despues_aproximado: false });
    expect(mes(4000, [meta("Viaje a Cusco", 0, { llegas: "2027-01" }), meta("Fondo", 500, { llegas: "2027-09" })])!.llegan).toEqual(["Viaje a Cusco"]);
  });

  const conMetas = (): Filas => ({
    ...filas(),
    savings_goals: [{ sync_id: "77777777-0000-4000-8000-000000000001", name: "Viaje", target_amount: 600, monthly_amount: 300, currency_code: "PEN", account_ids_raw: CUENTA, is_archived: false, sort_order: 1, created_at: "2026-12-17T17:00:00Z" }],
  });
  it("sale con las metas de verdad, y el mes sigue cerrando en lo mismo", async () => {
    const [con, sin] = await Promise.all([conMetas(), filas()].map(async (r) => (await (await abrir(r)).pedir("/api/flujo-de-caja"))[1] as FlujoDeCaja));
    const ene = deMes(con!, "2027-01");
    const queda = ene.falta_entrar - ene.falta_salir;
    expect(ene.metas!.para).toBe(300);
    expect(ene.metas!.despues).toBeCloseTo(queda - 300, 2);
    // Con S/ 600 de objetivo, diciembre y enero la llenan.
    expect(deMes(con!, "2027-02").metas?.para ?? 0).toBe(0);
    expect(con!.meses.map((m) => m.cierra)).toEqual(sin!.meses.map((m) => m.cierra));
    expect(sin!.meses.every((m) => m.metas === null)).toBe(true);
    const { MetasYTarjetas } = await cargar("flujo/ExtrasDelMes.tsx");
    expect(texto(pintar(MetasYTarjetas, { m: ene, divisa: "PEN" }))).toMatch(/Para metas Después de tus metas: S\/ [\d.,]+ S\/ -300/);
  });
});

describe("EST-69 · el pago de la tarjeta", () => {
  it("sale en el mes en que se paga, con lo facturado, y no se resta otra vez", async () => {
    const VISA = "88888888-0000-4000-8000-000000000001";
    const rows = filas();
    const cierre = (await (await abrir(rows)).pedir("/api/flujo-de-caja"))[1] as FlujoDeCaja;
    rows.accounts!.push({ ...rows.accounts![0]!, sync_id: VISA, name: "Visa", type: "Tarjeta de crédito", exclude_from_statistics: true, credit_card_statement_day: 15, credit_card_payment_day: 5 });
    const compra = (n: number, dia: string, amount: number) => ({ sync_id: `visa-${n}`, date: `${dia}T17:00:00Z`, amount, currency_code: "PEN", account_ref: VISA, category_ref: null, subcategory_ref: SUB.super, amount_in_preferred_currency: amount, preferred_currency_code: "PEN" });
    rows.tx_items!.push(compra(1, "2026-12-10", -420), compra(2, "2026-12-17", -80));
    const d = (await (await abrir(rows)).pedir("/api/flujo-de-caja"))[1] as FlujoDeCaja;
    expect(d.meses.filter((m) => m.tarjetas.length).map((m) => [m.mes, m.tarjetas])).toEqual([["2027-01-01", [{ id: VISA, nombre: "Visa", fecha: "2027-01-05", importes: [{ importe: 420, divisa: "PEN" }] }]]]);
    expect(deMes(d, "2027-01").cierra).toBe(deMes(cierre, "2027-01").cierra);
    const { MetasYTarjetas } = await cargar("flujo/ExtrasDelMes.tsx");
    expect(texto(pintar(MetasYTarjetas, { m: deMes(d, "2027-01"), divisa: "PEN" }))).toMatch(/Pago de Visa · 5 ene\.? Ya está en tus gastos .*S\/ 420/);
  });
});

// ─── La hoja de lo no considerado ──────────────────────────────────────────────────────────────────────────────

describe("EST-65 · la hoja", () => {
  const hoja = async (mes: string, rows = filas()) => {
    const d = (await (await abrir(rows)).pedir("/api/flujo-de-caja"))[1] as FlujoDeCaja;
    return pintar((await cargar("flujo/OtrosDelMes.tsx")).HojaOtros, { m: deMes(d, mes), lado: "gastos", divisa: "PEN", hoy: d.hoy, onCambio: () => undefined, onCerrar: () => undefined });
  };
  it("este mes: cada subcategoría con su «+»; un mes que viene, además, «Considerar a futuro»", async () => {
    const dic = await hoja("2026-12");
    expect(texto(dic)).toMatch(/Gastos no considerados.*Total en diciembre.*Ocio.*Cine/);
    expect(dic).toContain('aria-label="Agregar Cine al plan"');
    expect(dic).not.toContain('role="switch"');
    const ene = await hoja("2027-01");
    expect(texto(ene)).toMatch(/Cine Se repite cada mes: día 7, en 6 de 6 meses/);
    expect(ene).toMatch(/role="switch"[^>]*checked/);
  });
  it("lo anotado en una categoría sin decir en qué no se agrega: perdería el detalle", async () => {
    const rows = filas();
    rows.cashflow_lines = rows.cashflow_lines!.filter((l) => ![LINEA.restaurantes, LINEA.super].includes(l.sync_id as string));
    const html = await hoja("2026-12", rows);
    expect(texto(html)).toMatch(/Sin subcategoría Anotado en Comida sin subcategoría/);
    expect(html.match(/aria-label="Agregar [^"]+"/g)!.sort()).toEqual(['aria-label="Agregar Cine al plan"', 'aria-label="Agregar Restaurantes al plan"', 'aria-label="Agregar Supermercado al plan"']);
  });
});
