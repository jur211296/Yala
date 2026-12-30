/**
 * Grupos: la lista, buscar y los mismos nombres que la app (YAL-879). Buscar y el orden repiten los casos de
 * `YalaTests/Paridad3GruposLista/`: si cambias uno, cambia el otro.
 */
import { createElement } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buscarGastos, buscarPagos, movimientosDe, porDia, type GrupoDetalle, type GruposLista } from "../../src/client/app/api";
import { GRUPOS_DE_ICONOS, iconoLucide } from "../../src/client/app/simbolos";
import { TEXTOS as TEXTOS_LISTA } from "../../src/client/i18n/areas/grupos-lista";
import { texts } from "../../src/client/i18n";
import { netoDe, type GroupsReaderBinding, type WebGroupRows, type WebGroupsResult } from "../../src/worker/groups";
import { world } from "../fakes";

// Las pantallas son `.tsx`, que el tsconfig del servidor no mira: se cargan por su dirección.
const { Cabecera, iconoDeReparto, TAB_DE_ENTRADA, TABS_GRUPO } = (await import(/* @vite-ignore */ new URL("../../src/client/app/Grupos.tsx", import.meta.url).href)) as {
  Cabecera: (p: { resumen: GruposLista["resumen"] }) => null;
  iconoDeReparto: (tipo: string | null) => string;
  TAB_DE_ENTRADA: string;
  TABS_GRUPO: readonly string[];
};

const t = texts();
const gasto = (id: string, over: Partial<GrupoDetalle["gastos"][number]>) =>
  ({ id, descripcion: id, nota: null, categoria: null, pagadoPor: "Ana", importe: 1, divisa: "PEN", fecha: "2026-01-12T12:00:00Z", ...over }) as GrupoDetalle["gastos"][number];
const pago = (id: string, over: Partial<GrupoDetalle["pagos"][number]>) =>
  ({ id, de: "Ana", a: "Bruno", nota: null, importe: 1, divisa: "PEN", fecha: "2026-01-12T15:00:00Z", confirmado: true, prestamo: false, ...over }) as GrupoDetalle["pagos"][number];

const GASTOS = [
  gasto("cena", { descripcion: "Cena de fin de año", pagadoPor: "Carla", importe: 120, categoria: "Comida" }),
  gasto("luz", { descripcion: "Recibo", pagadoPor: "Bruno", importe: 160, nota: "Lo de diciembre", categoria: "Servicios", fecha: "2026-01-11T12:00:00Z" }),
  gasto("taxi", { descripcion: "Taxi", importe: 12, fecha: "2026-01-10T12:00:00Z" }),
];
const PAGOS = [pago("p50", { importe: 50, nota: "Yapeado el martes" }), pago("p7", { importe: 7, confirmado: false })];

describe("buscar en un grupo (GRU-28)", () => {
  const encuentra = (q: string) => [...buscarGastos(GASTOS, q), ...buscarPagos(PAGOS, q, (p) => (p.prestamo ? "Préstamo" : "Pago"))].map((x) => x.id);
  it("«120» encuentra la cena de S/ 120, y «S/ 50», el pago", () => {
    expect(encuentra("120")).toEqual(["cena"]);
    expect(encuentra("S/ 50")).toEqual(["p50"]);
  });
  it("por nota, categoría, quien pagó o cobró y el nombre del pago", () => {
    expect(encuentra("diciembre")).toEqual(["luz"]);
    expect(encuentra("servicios")).toEqual(["luz"]);
    expect(encuentra("YAPEADO")).toEqual(["p50"]);
    expect(encuentra("bruno")).toEqual(["luz", "p50", "p7"]);
    expect(encuentra("pago")).toEqual(["p50", "p7"]);
    expect(encuentra("cena carla")).toEqual(["cena"]);
    expect(encuentra("cena bruno")).toEqual([]);
  });
  it("sin texto sale todo y lo que no está, nada", () => {
    expect(encuentra("  ")).toHaveLength(5);
    expect(encuentra("hotel")).toEqual([]);
  });
});

describe("las pestañas del grupo (GRU-32)", () => {
  it("Gastos · Saldos · Estadísticas, y se abre en Gastos", () => {
    expect(TABS_GRUPO).toEqual(["gastos", "saldos", "estadisticas"]);
    expect(TAB_DE_ENTRADA).toBe("gastos");
  });
  it("un pago confirmado del martes sale entre los gastos del martes; uno sin confirmar, no", () => {
    const dias = porDia(movimientosDe(GASTOS, PAGOS));
    expect(dias.map((d) => d.gastos.map((m) => (m.tipo === "gasto" ? m.gasto.id : m.pago.id)))).toEqual([["p50", "cena"], ["luz"], ["taxi"]]);
  });
});

describe("el neto de la cabecera (GRU-36)", () => {
  const enSoles = { divisa: "PEN", hoy: "2026-12-30", libro: buildRateBook([{ date_key: "2026-12-30", base: "USD", rates: { PEN: 3.75 } } as never]) };
  const resumen = (over: Partial<GruposLista["resumen"]>): GruposLista["resumen"] => ({ teDeben: [], debes: [], pagosPorConfirmar: 0, ...over });
  const pinta = (r: GruposLista["resumen"]) => renderToStaticMarkup(createElement(Cabecera, { resumen: r })).replace(/<[^>]+>/g, " ").replace(/\s+/g, " ");

  it("te deben US$ 100 y debes S/ 80 a 3.75: te deben S/ 295", () => {
    expect(netoDe([{ divisa: "USD", importe: 100 }], [{ divisa: "PEN", importe: 80 }], enSoles)).toMatchObject({ sentido: "teDeben", importe: 295, divisa: "PEN" });
    expect(netoDe([], [{ divisa: "PEN", importe: 80 }], enSoles)).toMatchObject({ sentido: "debes", importe: 80 });
    expect(netoDe([{ divisa: "PEN", importe: 80 }], [{ divisa: "PEN", importe: 80 }], enSoles)).toMatchObject({ sentido: "aMano", importe: 0 });
  });
  it("sin nada pendiente o sin tasa de una moneda, no hay neto", () => {
    expect(netoDe([], [], enSoles)).toBeNull();
    expect(netoDe([{ divisa: "XXX", importe: 100 }], [], enSoles)).toBeNull();
  });
  it("la cabecera enseña el neto, los dos lados y lo de los archivados aparte", () => {
    const html = pinta(resumen({ teDeben: [{ divisa: "USD", importe: 100 }], debes: [{ divisa: "PEN", importe: 80 }], neto: { sentido: "teDeben", importe: 295, divisa: "PEN", estimado: false }, archivados: { teDeben: [{ divisa: "PEN", importe: 45 }], debes: [] } }));
    expect(html).toContain(t.grp.netoTeDeben("PEN"));
    expect(html).toMatch(/295/);
    expect(html).toContain(t.grp.rotTeDeben);
    expect(html).toContain(t.grp.rotDebes);
    expect(html).toMatch(/45[.,]00 que te deben en grupos archivados/);
  });
  it("de un servidor anterior, sin neto ni archivados, la cabecera es la de siempre", () => {
    const html = pinta(resumen({ debes: [{ divisa: "PEN", importe: 80 }] }));
    expect(html).toContain(t.grp.rotDebes);
    expect(html).not.toContain(t.grp.netoDebes("PEN"));
  });
});

describe("lo que manda el servidor en la lista (GRU-36, GRU-37 y GRU-38)", () => {
  const g = (id: string, name: string, meta: Record<string, unknown> = {}, over: Partial<WebGroupRows> = {}): WebGroupRows => ({
    group_id: id,
    me: "m-ana",
    group: { group_id: id, name, currency_code: "PEN", simplify_debts: true, show_debts_in_single_currency: false, is_archived: false, ...meta },
    members: [
      { member_key: "m-ana", display_name: "Ana", role: "admin", status: "active", user_id: "a" },
      { member_key: "m-bruno", display_name: "Bruno", role: "member", status: "active", user_id: "b" },
    ],
    expenses: [],
    shares: [],
    settlements: [],
    ...over,
  });
  const deuda = (importe: string, divisa = "PEN") => ({
    expenses: [{ sync_id: "e", amount: importe, currency_code: divisa, paid_by_member_key: "m-ana", expense_description: "x", date: "2026-12-10T12:00:00Z" }],
    shares: [{ expense_id: "e", member_key: "m-bruno", amount: importe }],
  });
  async function lista(grupos: WebGroupRows[], kind: "complete" | "groups_only" = "complete"): Promise<GruposLista> {
    const lector: GroupsReaderBinding = { snapshot: async (): Promise<WebGroupsResult> => ({ ok: true, groups: grupos, truncated: false }) };
    const w = await world({ GATEWAY_GROUPS: lector });
    const ana = w.supabase.addUser({ email: "ana@yala.test", kind });
    if (kind === "complete") w.supabase.seed("accounts", ana, [{ sync_id: "c1", name: "Cuenta", currency_code: "PEN" }]);
    await w.socialLogin(ana);
    return (await (await w.browser.request("/api/grupos")).json()) as GruposLista;
  }

  it("por nombre sin mirar mayúsculas ni tildes, y los archivados al final", async () => {
    const nombres = ["Zorritos", "depa", "Ático", "Asado", "Viaje 10", "Viaje 2", "Cusco"].map((n, i) => g(`g${i}`, n, {}, n === "Zorritos" ? deuda("100") : {}));
    const l = await lista([g("viejo", "Abril", { is_archived: true }), ...nombres]);
    expect(l.grupos.map((x) => x.nombre)).toEqual(["Asado", "Ático", "Cusco", "depa", "Viaje 2", "Viaje 10", "Zorritos", "Abril"]);
  });
  it("dos personas que piden entrar se cuentan en su grupo y no como miembros", async () => {
    const con = g("g1", "Cusco");
    con.members = [...con.members, ...["x", "y"].map((k) => ({ member_key: k, display_name: k, role: "member", status: "pendingApproval", user_id: k }))];
    const [uno, otro] = (await lista([con, g("g2", "Depa")])).grupos;
    expect([uno!.pendientes, uno!.miembros, otro!.pendientes]).toEqual([2, 2, 0]);
  });
  it("lo de los archivados va aparte y no entra en el neto; una cuenta solo Grupos no lleva neto", async () => {
    const grupos = [g("g1", "Depa", {}, deuda("30")), g("g2", "Viejo", { is_archived: true }, deuda("45"))];
    const l = await lista(grupos);
    expect(l.resumen.neto).toMatchObject({ sentido: "teDeben", importe: 30, divisa: "PEN" });
    expect(l.resumen.archivados).toEqual({ teDeben: [{ divisa: "PEN", importe: 45 }], debes: [] });
    expect((await lista(grupos, "groups_only")).resumen.neto).toBeNull();
  });
});

describe("los íconos (GRU-41 y GRU-60)", () => {
  it("un gasto sin categoría dice cómo se reparte, como la app", () => {
    expect(["equal", "percentage", "exact", "shares", null, "otro"].map((x) => iconoDeReparto(x))).toEqual(["equal.circle.fill", "percent", "number", "chart.pie.fill", "equal.circle.fill", "equal.circle.fill"]);
    const dibujos = ["equal.circle.fill", "percent", "number", "chart.pie.fill"].map((s) => iconoLucide(s));
    expect(new Set(dibujos).size).toBe(4);
  });
  it("el grupo se elige entre todos los íconos de la app, el de fábrica incluido", () => {
    const todos = GRUPOS_DE_ICONOS.flatMap((x) => x.iconos);
    expect(todos.length).toBeGreaterThan(150);
    expect(todos).toContain("person.2.fill");
  });
});

describe("el verde sobre la fila elegida (GRU-64)", () => {
  type RGB = [number, number, number];
  const luz = (c: RGB) => {
    const [r, g, b] = c.map((v) => (v / 255 <= 0.03928 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4)) as RGB;
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  const contraste = (a: RGB, b: RGB) => (Math.max(luz(a), luz(b)) + 0.05) / (Math.min(luz(a), luz(b)) + 0.05);
  const mezcla = (a: RGB, b: RGB, de: number) => a.map((v, i) => v * de + b[i]! * (1 - de)) as RGB;
  it("llega a 4,5:1 en claro; con el turquesa de siempre se quedaba en 4,44", () => {
    const fila = mezcla([96, 99, 241], [255, 255, 255], 0.11);
    const verde: RGB = [15, 122, 128];
    const tinta: RGB = [17, 17, 20];
    expect(contraste(verde, fila)).toBeLessThan(4.5);
    expect(contraste(mezcla(verde, tinta, 0.85), fila)).toBeGreaterThanOrEqual(4.5);
  });
});

describe("los mismos nombres que la app (GRU-33)", () => {
  it("en español", () => {
    expect([t.grp.quienDebe, t.grp.noParticipas, t.grp.miembros]).toEqual(["Para quedar a mano", "No participaste", "Miembros"]);
    expect(TEXTOS_LISTA.es.compartido).toBe("Compartido");
  });
});
