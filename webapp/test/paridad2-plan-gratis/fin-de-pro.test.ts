/** AJU-11: al terminar Pro, la persona elige qué 4 cuentas y 3 presupuestos se quedan; lo demás se archiva o queda inactivo. */
import { describe, expect, it } from "vitest";
import { alternar, porElegir, type LimitesDelPlan } from "../../src/client/app/planGratis";
import { abrir, cuenta, id, presupuesto } from "./nube";

const CONSERVAR = "/api/plan/conservar";
const seis = () => [1, 2, 3, 4, 5, 6].map((n) => cuenta(n));
const cinco = () => [1, 2, 3, 4, 5].map((n) => presupuesto(n));
const eleccion = { cuentas: [id(2), id(3), id(5), id(6)], presupuestos: [id(1, "b"), id(2, "b"), id(3, "b")] };
const limites = async (n: Awaited<ReturnType<typeof abrir>>) => (await n.leer("/api/plan/limites"))[1] as unknown as LimitesDelPlan;

describe("el ejemplo del ticket: vence Pro con 6 cuentas y 5 presupuestos", () => {
  it("la web lo pide, con las cuentas por nombre y los presupuestos del más nuevo al más viejo", async () => {
    const l = await limites(await abrir({ cuentas: seis(), presupuestos: cinco(), pro: -3 }));
    expect(l).toMatchObject({ pro: false, termino: true });
    expect(porElegir(l)).toEqual({ cuentas: true, presupuestos: true });
    expect(l.cuentas.map((c) => c.nombre)).toEqual([1, 2, 3, 4, 5, 6].map((n) => `Cuenta ${n}`));
    expect(l.presupuestos.map((b) => b.nombre)).toEqual([5, 4, 3, 2, 1].map((n) => `Presupuesto ${n}`));
  });

  it("se quedan los elegidos, lo demás se archiva o queda inactivo y nada se borra", async () => {
    const n = await abrir({ cuentas: seis(), presupuestos: cinco(), pro: -3 });
    expect(await n.pedir(CONSERVAR, eleccion)).toEqual([200, { archivadas: 2, inactivos: 2 }]);
    expect(n.filas("accounts").filter((c) => !c.is_archived).map((c) => c.sync_id)).toEqual(eleccion.cuentas);
    expect(n.filas("budgets").filter((b) => b.is_active).map((b) => b.sync_id)).toEqual(eleccion.presupuestos);
    expect([n.filas("accounts").length, n.filas("budgets").length]).toEqual([6, 5]);
    expect(new Set(n.escritas())).toEqual(new Set(["web_archive_account", "web_upsert_budget"]));
    expect(porElegir(await limites(n))).toBeNull();
  });

  it("al archivar una tarjeta en dos monedas se va con su línea, la línea primero", async () => {
    const tarjeta = cuenta(1, { type: "Tarjeta de crédito" });
    const linea = cuenta(9, { name: "Cuenta 1", type: "Tarjeta de crédito", currency_code: "USD", parent_account_id: id(1) });
    const n = await abrir({ cuentas: [tarjeta, linea, ...seis().slice(1)], pro: -3 });
    expect((await n.pedir(CONSERVAR, eleccion))[1]).toEqual({ archivadas: 2, inactivos: 0 });
    expect(n.llamadas.map((l) => l.args.p_sync_id)).toEqual([id(9), id(1), id(4)]);
  });
});

describe("cuándo no se pide ni se toca nada", () => {
  it("con Pro, sin haberlo tenido, recién vencido o si todo cabe", async () => {
    const casos = [
      { cuentas: seis(), presupuestos: cinco(), pro: 30 },
      { cuentas: seis(), presupuestos: cinco() },
      // Puede ser una renovación que Apple aún no avisó: se espera un día.
      { cuentas: seis(), presupuestos: cinco(), pro: -0.5 },
      { cuentas: seis().slice(0, 4), presupuestos: cinco().slice(0, 3), pro: -3 },
    ];
    for (const c of casos) expect(porElegir(await limites(await abrir(c))), JSON.stringify(c.pro)).toBeNull();
    for (const c of casos.slice(0, 3)) {
      const n = await abrir(c);
      expect((await n.pedir(CONSERVAR, eleccion))[0]).toBeGreaterThanOrEqual(400);
      expect(n.escritas()).toEqual([]);
    }
  });

  it("devuelta (vence en 0), termina en el momento", async () => {
    expect((await limites(await abrir({ cuentas: seis(), pro: -Infinity }))).termino).toBe(true);
  });

  it("si el plan no se puede leer, no archiva", async () => {
    const n = await abrir({ cuentas: seis(), presupuestos: cinco(), pro: -3, sinPlan: true });
    expect((await n.pedir(CONSERVAR, eleccion))[0]).toBeGreaterThanOrEqual(500);
    expect(n.escritas()).toEqual([]);
  });

  it("una elección corta, larga, repetida o con una que no existe no archiva nada", async () => {
    const n = await abrir({ cuentas: seis(), presupuestos: cinco(), pro: -3 });
    for (const cuentas of [[id(1)], seis().map((c) => c.sync_id), [id(1), id(1), id(2), id(3)], [id(1), id(2), id(3), id(99)], "todas", undefined]) {
      expect(await n.pedir(CONSERVAR, { ...eleccion, cuentas })).toEqual([400, { error: "entrada", campo: "cuentas" }]);
    }
    expect(await n.pedir(CONSERVAR, { cuentas: eleccion.cuentas })).toEqual([400, { error: "entrada", campo: "presupuestos" }]);
    expect(n.escritas()).toEqual([]);
  });
});

it("tocar una fila: quita, elige, o dice que no cabe", () => {
  expect(alternar(["a", "b"], "a", 2)).toEqual(["b"]);
  expect(alternar(["a"], "b", 2)).toEqual(["a", "b"]);
  expect(alternar(["a", "b"], "c", 2)).toBe("lleno");
});
