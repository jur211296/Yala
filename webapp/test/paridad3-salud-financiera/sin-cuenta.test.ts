/** Mover los registros sin cuenta desde la web (PANEL-34): lo que se enseña, lo que se manda a la base y lo que no se puede. */
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import type { RegistrosSinCuenta } from "../../src/client/app/api";
import { WEB_RPCS_SIN_CUENTA, WEB_RPCS_TODAS } from "../../src/worker/escrituraPersonal";
import { montar, post, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { cta, id } from "../paridad3-estadisticas-resumen/nube";

const HUELLA = "0123456789abcdef0123456789abcdef";
const fila = (n: string, over: object = {}) => ({ id: id(`sc ${n}`), date: "2026-12-20T17:00:00Z", local_day: "2026-12-20", amount: -230, note: n, currency: "PEN", type: null, subcategory: null, category: null, blocked: null, group: false, partner: null, partner_account: null, inside: false, split_type: null, split_total: null, split_mine: null, ...over });
const TX = [fila("Wong"), fila("", { note: "  ", category: id("Comida"), amount: "-48.9000" }), fila("Amazon", { currency: "USD", amount: "-20.0000" }), fila("A Wise", { currency: "USD", amount: "-10", blocked: "transfer", partner: id("p"), partner_account: id("Wise") })];
const VER = "/api/movimientos/sin-cuenta/ver";
const MOVER = "/api/movimientos/sin-cuenta/mover";

async function abrir({ tx = TX as unknown[], tasa = "2026-12-20", responder }: { tx?: unknown[]; tasa?: string; responder?: (l: Llamada) => Response | undefined } = {}) {
  const m = await montar({
    ahoraMs: Date.UTC(2027, 0, 15, 17),
    sembrar: (sb, ana) => {
      sb.seed("accounts", ana, [cta("Wise", { currency_code: "USD" }), cta("BCP"), cta("Archivada", { is_archived: true }), cta("Grupos", { is_system_account: true })]);
      sb.seed("categories", ana, [{ sync_id: id("Comida"), name: "Comida", is_income: false, is_visible: true, sort_order: 1 }]);
      sb.seed("user_preferences", ana, [{ key: "defaultCurrencyCode", value: "PEN" }, { key: "timeZoneIdentifier", value: "America/Lima" }]);
      sb.seed("exchange_rates", ana, [{ sync_id: id("tasa"), date_key: tasa, base: "USD", rates: { USD: 1, PEN: 3.4 }, timestamp: `${tasa}T10:00:00Z` }]);
    },
    responder: (l) => responder?.(l) ?? (l.fn === "web_orphan_records" ? Response.json({ huella: HUELLA, tx }) : l.fn === "web_adopt_orphans" ? Response.json({ moved: 4, converted: 1, collapsed: 0 }) : undefined),
  });
  const pedir = async (ruta: string, cuerpo: object = {}) => {
    const r = await post(m.browser, ruta, cuerpo);
    return [r.status, (await r.json()) as Record<string, unknown>] as const;
  };
  return { ...m, pedir };
}

describe("PANEL-34 · mover los registros sin cuenta", () => {
  it("enseña cuáles son y a qué cuentas pueden pasar, antes las de su moneda; sin archivadas ni la de grupos", async () => {
    const [estado, cuerpo] = await (await abrir()).pedir(VER);
    const d = cuerpo as unknown as RegistrosSinCuenta;
    expect([estado, d.n, d.huella]).toEqual([200, 4, HUELLA]);
    // La nota y, sin ella, su categoría.
    expect(d.registros.map((r) => [r.nombre, r.dia, r.importe, r.divisa])).toEqual([["Wong", "2026-12-20", -230, "PEN"], ["Comida", "2026-12-20", -48.9, "PEN"], ["Amazon", "2026-12-20", -20, "USD"], ["A Wise", "2026-12-20", -10, "USD"]]);
    expect(d.destinos).toEqual([
      { id: id("BCP"), nombre: "BCP", divisa: "PEN", quedan: 4, convierte: 1, tal_cual: 1, quitadas: 0, faltan_tasas: false },
      { id: id("Wise"), nombre: "Wise", divisa: "USD", quedan: 3, convierte: 2, tal_cual: 0, quitadas: 1, faltan_tasas: false },
    ]);
  });
  it("al moverlos convierte los de otra moneda con la tasa de su día, y nunca una transferencia", async () => {
    const m = await abrir();
    expect(await m.pedir(MOVER, { a: id("BCP"), divisa: "PEN", huella: HUELLA })).toEqual([200, { movidos: 4 }]);
    const { args } = m.llamadas.at(-1)!;
    expect(args).toMatchObject({ p_to: id("BCP"), p_huella: HUELLA });
    expect(args.p_conv).toEqual({ tx_items: { [id("sc Amazon")]: { amount: "-68.0000", amount_in_preferred_currency: "-68.0000", exchange_rate: "1.00000000", preferred_currency_code: "PEN", is_exchange_rate_provisional: false } } });
  });
  it("si algo cambió desde que se enseñó, no se mueve nada", async () => {
    const m = await abrir();
    expect((await m.pedir(MOVER, { a: id("BCP"), divisa: "PEN", huella: "f".repeat(32) }))[0]).toBe(409);
    expect((await m.pedir(MOVER, { a: id("BCP"), divisa: "USD", huella: HUELLA }))[0]).toBe(409);
    expect((await (await abrir({ tx: [] })).pedir(MOVER, { a: id("BCP"), divisa: "PEN", huella: HUELLA }))[0]).toBe(409);
    expect(m.llamadas.some((l) => l.fn === "web_adopt_orphans")).toBe(false);
  });
  it("ni a una archivada, ni a la de grupos, ni sin el tipo de cambio de su día", async () => {
    const m = await abrir({ tasa: "2026-12-01" });
    for (const a of ["Archivada", "Grupos", "Otra"]) expect((await m.pedir(MOVER, { a: id(a), divisa: "PEN", huella: HUELLA }))[0], a).toBe(403);
    expect(await m.pedir(MOVER, { a: id("BCP"), divisa: "PEN", huella: HUELLA })).toEqual([400, { error: "entrada", campo: "tasas" }]);
    expect(await m.pedir(MOVER, { a: "bcp", divisa: "PEN", huella: HUELLA })).toEqual([400, { error: "entrada", campo: "a" }]);
    expect(m.llamadas.some((l) => l.fn === "web_adopt_orphans")).toBe(false);
  });
  it("sin web9_30 lo dice, y el Panel sigue en pie", async () => {
    const m = await abrir({ responder: () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 }) });
    expect(await m.pedir(VER)).toEqual([409, { error: "escritura_apagada" }]);
    expect((await m.browser.request("/api/panel")).status).toBe(200);
  });
  it("sus dos funciones son las que el SQL abre a la web", () => {
    const sql = readFileSync(new URL("../../supabase/web9_30_paridad_sin_cuenta.sql", import.meta.url), "utf8");
    expect([...sql.matchAll(/grant execute on function public\.(\w+)\([^;]*\) to yala_web;/g)].map((x) => x[1]).sort()).toEqual([...WEB_RPCS_SIN_CUENTA].sort());
    for (const fn of WEB_RPCS_SIN_CUENTA) expect(WEB_RPCS_TODAS).toContain(fn);
  });
});
