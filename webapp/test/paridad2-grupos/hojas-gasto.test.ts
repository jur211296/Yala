/**
 * Repartir un gasto de grupo de cuatro formas, con categoría y en otra moneda (YAL-902). Cada bloque es una diferencia de la
 * auditoría del 29-dic-2026 con su ejemplo. Lo que calcula la página se manda por el Worker de verdad.
 */
import { describe, expect, it } from "vitest";
import type { Deuda } from "../../src/client/app/saldosDeGrupo";
import type { GrupoDetalle } from "../../src/client/app/api";
import type { Parte } from "../../../shared-core/src/logic/groupSplitModes";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import type { GroupsReaderBinding, WebGroupRows } from "../../src/worker/groups";
import { parseExactExpense, parseExpense, parseExpenseEdit, parseMoveRecord, writeErrorResponse, type GroupsWriterBinding } from "../../src/worker/groupsWrite";
import { world } from "../fakes";

// Las pantallas se importan así para que el tsconfig del Worker no las compile.
const pantalla = (n: string) => import(/* @vite-ignore */ new URL(`../../src/client/app/${n}.tsx`, import.meta.url).href);
type Reparto = { modo: string; marcados: readonly string[]; valores: Record<string, string> };
type Rapida = { id: string; paga: string; marcados: string[] };
const R = (await pantalla("RepartoGasto")) as {
  repartoNuevo: (d: string | undefined, claves: string[]) => Reparto;
  repartoGuardado: (g: object, orden: string[]) => Reparto;
  partesDelReparto: (r: Reparto, total: number | null, orden: string[]) => Parte[] | null;
  participan: (r: Reparto, orden: string[]) => string[];
  conModo: (r: Reparto, modo: string, total: number | null, orden: string[], paga: string) => Reparto;
  mismoReparto: (a: Reparto, b: Reparto, orden: string[]) => boolean;
  insigniaDe: (r: Reparto, total: number | null, orden: string[]) => unknown;
  cuerpoDelReparto: (r: Reparto, p: Parte[]) => Record<string, unknown>;
  opcionesRapidas: (yo: string, otra: string) => Rapida[];
  rapidaDe: (r: Reparto, paga: string, yo: string, otra: string) => Rapida | null;
  soloNumero: (modo: string, x: string) => string;
  idDeCategoria: (cats: unknown, nombre: string | null) => string;
};
const { MONEDAS, monedasPara } = (await pantalla("GrupoGestion")) as { MONEDAS: readonly string[]; monedasPara: (d: string[]) => string[] };
const { deudaEn } = (await pantalla("Grupos")) as { deudaEn: (d: Pick<Deuda, "importe" | "divisa">, divisa: string, data: object) => number | null };

const G = "SplitGroup-paracas";
const YO = "11111111-0000-4000-8000-000000000001";
const ANA = "22222222-0000-4000-8000-000000000002";
const LUIS = "33333333-0000-4000-8000-000000000003";
const ORDEN = [ANA, YO, LUIS];
const cena: Reparto = { modo: "percentage", marcados: [], valores: { [YO]: "70", [ANA]: "30" } };
const montos = (p: Parte[] | null) => p && Object.fromEntries(p.map((x) => [x.member, x.amount]));

describe("GRU-05 · los cuatro modos", () => {
  it("la cena de S/ 100 al 70/30 son 70 y 30; a S/ 120, 84 y 36", () => {
    expect(montos(R.partesDelReparto(cena, 100, ORDEN))).toEqual({ [YO]: 70, [ANA]: 30 });
    expect(montos(R.partesDelReparto(cena, 120, ORDEN))).toEqual({ [YO]: 84, [ANA]: 36 });
  });

  it("cambiar de modo conserva lo repartido, y en monto exacto cambiar el importe no lo toca: dice lo que sobra", () => {
    const exacto = R.conModo(cena, "exact", 100, ORDEN, YO);
    expect(exacto.valores).toEqual({ [YO]: "70.00", [ANA]: "30.00" });
    expect(R.insigniaDe(exacto, 100, ORDEN)).toEqual({ caso: "cuadra" });
    expect(R.insigniaDe(exacto, 90, ORDEN)).toEqual({ caso: "sobra", cuanto: 10 });
    expect(R.insigniaDe(exacto, 120, ORDEN)).toEqual({ caso: "falta", cuanto: 20 });
    expect(R.partesDelReparto(exacto, 120, ORDEN)).toBeNull();
    expect(R.conModo(cena, "shares", 100, ORDEN, YO).valores).toEqual({ [YO]: "7", [ANA]: "3" });
    expect([...R.conModo(cena, "equal", 100, ORDEN, YO).marcados]).toEqual([ANA, YO]);
  });

  it("lo que no cuadra no da partes; en partes iguales no hay insignia, y sin nadie tampoco hay partes", () => {
    const corto = { ...cena, valores: { [YO]: "70", [ANA]: "20" } };
    expect(R.insigniaDe(corto, 100, ORDEN)).toEqual({ caso: "falta", cuanto: 10 });
    expect(R.partesDelReparto(corto, 100, ORDEN)).toBeNull();
    const iguales = R.repartoNuevo("equal", ORDEN);
    expect(R.insigniaDe(iguales, 100, ORDEN)).toBeNull();
    expect(R.partesDelReparto({ ...iguales, marcados: [] }, 100, ORDEN)).toBeNull();
  });

  it("un gasto nuevo abre en el modo del grupo, y uno desconocido en partes iguales", () => {
    expect(R.repartoNuevo("shares", ORDEN).valores).toEqual({ [ANA]: "1", [YO]: "1", [LUIS]: "1" });
    expect(R.insigniaDe(R.repartoNuevo("percentage", ORDEN), null, ORDEN)).toEqual({ caso: "cuadra" });
    expect(R.repartoNuevo("otro", ORDEN).modo).toBe("equal");
    expect(R.repartoNuevo(undefined, ORDEN).modo).toBe("equal");
  });

  it("al reabrir vuelve en su modo con sus porcentajes, y sin tocarlo es el mismo reparto", () => {
    const g = { tipoGuardado: "percentage", reparto: { tipo: "percentage" }, importe: 100, pagadoPorClave: YO, partes: [{ clave: YO, importe: 70 }, { clave: ANA, importe: 30 }, { clave: LUIS, importe: 0 }] };
    const r = R.repartoGuardado(g, ORDEN);
    expect(r).toEqual({ modo: "percentage", marcados: [ANA, YO], valores: { [ANA]: "30", [YO]: "70" } });
    expect(R.mismoReparto(r, { ...r, valores: { [ANA]: "30.0", [YO]: "70" } }, ORDEN)).toBe(true);
    expect(R.mismoReparto(r, { ...r, valores: { [ANA]: "40", [YO]: "60" } }, ORDEN)).toBe(false);
    expect(R.mismoReparto(r, R.conModo(r, "equal", 100, ORDEN, YO), ORDEN)).toBe(false);
  });

  it("las proporciones son enteras; los montos aceptan coma y punto", () => {
    expect(R.soloNumero("shares", "2,5a")).toBe("25");
    expect(R.soloNumero("exact", "S/ 12,50")).toBe("12,50");
  });
});

describe("GRU-58 · un grupo de dos, de un toque", () => {
  it("las cuatro guardan partes iguales con quien participa", () => {
    const envio = (id: string) => {
      const o = R.opcionesRapidas(YO, ANA).find((x) => x.id === id)!;
      const r = { modo: "equal", marcados: o.marcados, valores: {} };
      return { paga: o.paga, ...R.cuerpoDelReparto(r, R.partesDelReparto(r, 40, [ANA, YO])!) };
    };
    expect(envio("tuMitad")).toEqual({ paga: YO, participantes: [ANA, YO] });
    expect(envio("tuTodo")).toEqual({ paga: YO, participantes: [ANA] });
    expect(envio("otroMitad")).toEqual({ paga: ANA, participantes: [ANA, YO] });
    expect(envio("otroTodo")).toEqual({ paga: ANA, participantes: [YO] });
  });

  it("reconoce la elegida, y un 70/30 no es ninguna", () => {
    for (const o of R.opcionesRapidas(YO, ANA)) expect(R.rapidaDe({ modo: "equal", marcados: [...o.marcados].reverse(), valores: {} }, o.paga, YO, ANA)?.id).toBe(o.id);
    expect(R.rapidaDe(cena, YO, YO, ANA)).toBeNull();
    // Pagaste lo tuyo: no te debe nadie, y no es ninguna de las cuatro.
    expect(R.rapidaDe({ modo: "equal", marcados: [YO], valores: {} }, YO, YO, ANA)).toBeNull();
  });
});

describe("GRU-07 · la categoría va por su nombre", () => {
  const cats = [{ id: "c1", nombre: "Comida", oculta: false, es_ingreso: false, icono: null, color: null, subcategorias: [{ id: "s1", nombre: "Restaurantes", oculta: false, icono: null }] }];
  it("se encuentra sin mirar mayúsculas; la de otra persona no se inventa", () => {
    expect(R.idDeCategoria(cats, "restaurantes")).toBe("s1");
    expect(R.idDeCategoria(cats, "Mascotas")).toBe("");
    expect(R.idDeCategoria(null, "Restaurantes")).toBe("");
  });
});

describe("GRU-09 · las 54 monedas", () => {
  it("primero las del grupo y después las demás, sin repetir", () => {
    expect([...MONEDAS].sort()).toEqual(Object.keys(STATIC_RATES_PER_USD).sort());
    const m = monedasPara(["CLP", "USD"]);
    expect(m.slice(0, 4)).toEqual(["CLP", "USD", "PEN", "EUR"]);
    expect(m).toHaveLength(54);
  });
});

// ─── El Worker ──────────────────────────────────────────────────────────────────────────────────────────────────

const base = { grupo: G, id: "aaaaaaaa-0000-4000-8000-000000000001", descripcion: "Cena", importe: 120, divisa: "PEN", pagadoPor: YO, fecha: "2026-12-20T17:00:00Z" };
const partes = [{ clave: YO, importe: 84 }, { clave: ANA, importe: 36 }];

describe("lo que acepta el Worker", () => {
  it("un gasto con sus partes, su modo y su categoría, sin `participants`", () => {
    const r = parseExpense({ ...base, partes, reparto: "percentage", categoria: " Restaurantes " });
    expect(r).toMatchObject({ ok: true, value: { split: "percentage", category: "Restaurantes", parts: [{ member: YO, amount: 84 }, { member: ANA, amount: 36 }] } });
    expect(r.ok && "participants" in r.value).toBe(false);
    expect(parseExpense({ ...base, participantes: [YO], categoria: null })).toMatchObject({ ok: true, value: { participants: [YO] } });
  });

  it("no pasa lo que no suma, sin modo, con un modo raro o con una categoría larguísima", () => {
    const campo = (b: object) => { const r = parseExpense({ ...base, ...b }); return r.ok ? null : r.campo; };
    expect(campo({ partes: [partes[0]], reparto: "exact" })).toBe("partes");
    expect(campo({ partes: [], reparto: "exact" })).toBe("partes");
    expect(campo({ partes })).toBe("reparto");
    expect(campo({ partes, reparto: "equal" })).toBe("reparto");
    expect(campo({ participantes: [YO], categoria: "x".repeat(121) })).toBe("categoria");
    expect(campo({})).toBe("participantes");
  });

  it("al editar, sin tocar el reparto no va el modo, y la categoría distingue «igual», «otra» y «ninguna»", () => {
    const e = (b: object) => { const r = parseExpenseEdit({ ...base, edicion: base.id, partes, ...b }); if (!r.ok) throw new Error(r.campo); return r.value; };
    expect("split" in e({})).toBe(false);
    expect("category" in e({})).toBe(false);
    expect(e({ reparto: "shares", categoria: "Taxi" })).toMatchObject({ split: "shares", category: "Taxi" });
    expect(e({ categoria: null }).category).toBeNull();
    expect(() => e({ reparto: "equal" })).toThrow("reparto");
    expect(() => e({ categoria: "" })).toThrow("categoria");
  });

  it("ni la boleta ni «pasar a un grupo» toman las partes o la categoría que mande la página", () => {
    const raro = { ...base, partes, reparto: "percentage", categoria: "Otra", participantes: [YO, ANA] };
    const movido = parseMoveRecord(raro, { id: "r1", importe: 50, divisa: "PEN", fecha: base.fecha, categoria: "Taxi" });
    expect(movido).toMatchObject({ ok: true, value: { category: "Taxi", participants: [YO, ANA], amount: 50 } });
    expect(movido.ok && "parts" in movido.value).toBe(false);
    expect(parseExactExpense({ ...raro, cuotas: [{ persona: YO, importe: 120 }] }).ok).toBe(true);
    expect(writeErrorResponse({ error: "invalid", detail: "category" }).body.campo).toBe("categoria");
  });
});

async function abrir(unaMoneda: boolean) {
  const filas: WebGroupRows = {
    group_id: G, me: YO,
    group: { group_id: G, name: "Paracas", currency_code: "PEN", show_debts_in_single_currency: unaMoneda, default_split_type: "shares" },
    members: [[YO, "Jürgen"], [ANA, "Ana"]].map(([k, n]) => ({ member_key: k, user_id: k, display_name: n, role: "member", status: "active" })),
    expenses: [{ sync_id: "e1", amount: "760.0000", currency_code: "PEN", paid_by_member_key: ANA, is_settled: false, expense_description: "Hotel", date: "2026-12-20T17:00:00Z", split_type: "equal" }],
    shares: [YO, ANA].map((k) => ({ sync_id: `s-${k}`, expense_id: "e1", member_key: k, amount: "380.0000" })),
    settlements: [],
  };
  const lector: GroupsReaderBinding = { snapshot: async () => ({ ok: true, truncated: false, groups: [filas] }) };
  const llegaron: unknown[] = [];
  const escritor = { addExpense: async (_t: string, i: unknown) => (llegaron.push(i), { ok: true, status: "applied" }) } as unknown as GroupsWriterBinding;
  const w = await world({ GATEWAY_GROUPS: lector, GATEWAY_GROUPS_WRITER: escritor });
  await w.socialLogin(w.supabase.addUser({ email: "x@yala.test", kind: "complete" }));
  const d = (await (await w.browser.request(`/api/grupos/detalle?id=${G}`)).json()) as GrupoDetalle;
  return { w, d, llegaron };
}

describe("GRU-25 · saldar en otra moneda propone la deuda entera", () => {
  it("con «una sola moneda», S/ 380 son unos US$ 100, y las estadísticas siguen con sus tasas", async () => {
    const { d } = await abrir(true);
    expect(d.repartoPorDefecto).toBe("shares");
    expect(Object.keys(d.cambio!)).toHaveLength(53);
    expect(Object.keys(d.tasas)).not.toContain("JPY");
    const deuda = d.deudas[0]!;
    expect([deuda.importe, deuda.divisa]).toEqual([380, "PEN"]);
    expect(deudaEn(deuda, "PEN", d)).toBe(380);
    expect(deudaEn(deuda, "USD", d)).toBeCloseTo(380 / d.cambio!.USD!, 2);
    expect(deudaEn(deuda, "USD", d)).toBeGreaterThan(90);
    expect(deudaEn(deuda, "USD", d)).toBeLessThan(115);
  });

  it("sin «una sola moneda» no se convierte nada", async () => {
    const { d } = await abrir(false);
    expect(d.cambio).toBeNull();
    expect(deudaEn(d.deudas[0]!, "USD", d)).toBeNull();
  });
});

it("de la página al gateway: el 70/30 de S/ 120 con su categoría", async () => {
  const { w, llegaron } = await abrir(false);
  const cuerpo = { ...base, categoria: "Restaurantes", ...R.cuerpoDelReparto(cena, R.partesDelReparto(cena, 120, ORDEN)!) };
  const r = await w.browser.request("/api/grupos/gasto", {
    method: "POST",
    body: JSON.stringify(cuerpo),
    headers: { "Content-Type": "application/json", "Content-Length": String(new TextEncoder().encode(JSON.stringify(cuerpo)).length), Origin: w.browser.origin },
  });
  expect(r.status).toBe(201);
  expect(llegaron).toMatchObject([{ split: "percentage", category: "Restaurantes", parts: [{ member: ANA, amount: 36 }, { member: YO, amount: 84 }] }]);
});
