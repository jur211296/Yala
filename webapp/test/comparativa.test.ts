/**
 * Reportes › Comparativa (lote 19 de la auditoría del 16-dic-2026).
 *
 * El primer bloque son los casos de `PivotTableCalculatorTests` de la app, con sus números. Después, lo que la web añade
 * (el orden por cambio, el lado heredado, la tarjeta con varias divisas, los niveles y con qué se compara), y al final la
 * lectura contra la nube falsa: el total de la tabla es el de Estadísticas en el mismo período y con los mismos filtros.
 */
import { beforeAll, describe, expect, it, vi } from "vitest";
import { statsPeriods } from "../../shared-core/src/logic/stats";
import type { Filtros } from "../src/client/app/api";
import type { Estadisticas } from "../src/client/app/estadisticas/tipos";
import { aplanar, cambioMostrado, conQueSeCompara, construirArbol, DIMENSIONES, eligeContra, leerNiveles, mesesDeHistoria, netoDe, type Comparativa, type Mov, type Nodo, type Ref } from "../src/worker/lecturas/comparativa";
import { anteriorA } from "../src/worker/lecturas/estadisticas";
import type { Calendario, Periodo } from "../src/worker/lecturas/periodos";
import { world, type World } from "./fakes";
import { tReportes } from "../src/client/i18n/areas/reportes";

// La pantalla importa `Shell` y la Gota (con íconos JSX al cargar); aquí solo se prueban sus funciones puras.
vi.mock("../src/client/app/Shell", () => ({ NoCargo: () => null, Desactualizado: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
vi.mock("../src/client/app/mascota/Vacio", () => ({ Vacio: () => null }));
const pantalla = (await import(/* @vite-ignore */ new URL("../src/client/app/Reportes.tsx", import.meta.url).href)) as {
  nombreFila: (n: Pick<Nodo, "dimension" | "clave" | "nombre">) => string;
  nombreTramo: (l: { desde: string; hasta: string }, hoy: string) => string;
  csvComparativa: (d: Comparativa, hoy: string) => string;
  DIMENSIONES: readonly string[];
  leerNiveles: typeof leerNiveles;
  cambioMostrado: typeof cambioMostrado;
  aplanar: typeof aplanar;
  eligeContra: typeof eligeContra;
  accesoDe: (n: readonly string[]) => string | null;
  hijosQueSeAbren: (n: Nodo) => Nodo[];
  guardado: (ingresos: number, neto: number) => number | null;
  cifrasDe: (d: Pick<Comparativa, "arbol" | "neto">) => Record<"ingresos" | "gastos" | "neto" | "guardaste", { ahora: number | null; antes: number | null }>;
  loQueMovio: (c: readonly Nodo[], tope?: number) => { nodo: Nodo; cambio: number }[];
  loQueMasCambio: (c: readonly Nodo[]) => { nodo: Nodo; categoria: Nodo; cambio: number }[];
  filtrosDeFila: (camino: readonly Pick<Nodo, "dimension" | "clave">[], filtros: Filtros) => Filtros | null;
  enRegistros: (filtros: Filtros | null, p: Periodo, home: string) => { url: string; texto: string } | null;
};

// ─── Las piezas de los tests de Swift ──────────────────────────────────────────────────────────────────────────

const r = (id: string): Ref => ({ id, nombre: id, icono: null, color: null });
/** Como `makeTransaction` de Swift: en USD, con el convertido igual al importe salvo que se diga otro. */
function mov(importe: number, o: Partial<Mov> & { ingresoCat?: boolean } = {}): Mov {
  const { ingresoCat, ...resto } = o;
  // La regla de la app: la categoría manda; sin categoría, el signo.
  const ingreso = ingresoCat ?? importe >= 0;
  return { ingreso, importe, aprox: 0, nativo: importe, divisa: "USD", categoria: null, subcategoria: null, cuenta: null, tarjeta: null, etiquetas: [], necesidad: "sin_clasificacion", ...resto };
}
const salary = r("Salary");
const food = r("Food");
const transport = r("Transport");
const de = (nodos: Nodo[], nombre: string) => nodos.find((n) => n.nombre === nombre || n.clave === nombre);

describe("los casos de `PivotTableCalculatorTests`", () => {
  it("un nivel, tipo: ingresos y gastos", () => {
    const t = construirArbol([mov(1000, { categoria: salary, ingresoCat: true }), mov(-200, { categoria: food }), mov(-150, { categoria: food })], [], ["tipo"], "USD");
    expect(t).toHaveLength(2);
    expect(t[0]).toMatchObject({ clave: "ingreso", ingreso: true, importe: 1000 });
    expect(t[1]).toMatchObject({ clave: "gasto", ingreso: false, importe: -350 });
  });

  it("un nivel, categoría", () => {
    const t = construirArbol([mov(-100, { categoria: food }), mov(-50, { categoria: food }), mov(-30, { categoria: transport })], [], ["categoria"], "USD");
    expect(t).toHaveLength(2);
    expect(de(t, "Food")?.importe).toBe(-150);
  });

  it("dos niveles, tipo › categoría", () => {
    const t = construirArbol([mov(2000, { categoria: salary, ingresoCat: true }), mov(-300, { categoria: food }), mov(-100, { categoria: transport })], [], ["tipo", "categoria"], "USD");
    expect(t).toHaveLength(2);
    expect(t[0]!.hijos.map((h) => h.nombre)).toEqual(["Salary"]);
    expect(t[1]!.hijos).toHaveLength(2);
  });

  it("un movimiento con dos etiquetas va a las dos", () => {
    const t = construirArbol([mov(-100, { etiquetas: [r("Work"), r("Personal")] })], [], ["etiqueta"], "USD");
    expect(t).toHaveLength(2);
    expect(de(t, "Work")?.importe).toBe(-100);
    expect(de(t, "Personal")?.importe).toBe(-100);
  });

  it("con el período anterior: −150 frente a −100 es un 50 % más", () => {
    const [f] = construirArbol([mov(-150, { categoria: food })], [mov(-100, { categoria: food })], ["categoria"], "USD");
    expect(f).toMatchObject({ importe: -150, anterior: -100, variacion: 50 });
  });

  it("sin nada antes no hay anterior ni variación", () => {
    const [f] = construirArbol([mov(-100, { categoria: food })], [], ["categoria"], "USD");
    expect(f).toMatchObject({ anterior: null, variacion: null });
  });

  it("sin movimientos, nada", () => expect(construirArbol([], [], ["tipo"], "USD")).toEqual([]));

  it("por divisa suma en la divisa de cada uno", () => {
    const t = construirArbol([mov(-100, { divisa: "USD", importe: -380 }), mov(-200, { divisa: "EUR", importe: -760, nativo: -200 })], [], ["divisa"], "PEN");
    expect(t).toHaveLength(2);
    expect(de(t, "USD")).toMatchObject({ importe: -100, divisa: "USD" });
    expect(de(t, "EUR")).toMatchObject({ importe: -200, divisa: "EUR" });
  });

  it("aplanada, cada fila con su nivel", () => {
    const filas = aplanar(construirArbol([mov(-50, { categoria: r("Parent"), subcategoria: r("Child") })], [], ["categoria", "subcategoria"], "USD"));
    expect(filas.map((f) => [f.nodo.nombre, f.nivel])).toEqual([["Parent", 0], ["Child", 1]]);
  });

  it("el neto: 1000 − 600 = 400 frente a 800 − 500 = 300", () => {
    const n = netoDe([mov(1000, { ingresoCat: true }), mov(-600)], [mov(800, { ingresoCat: true }), mov(-500)]);
    expect(n).toMatchObject({ actual: 400, anterior: 300 });
    expect(n.variacion).not.toBeNull();
  });
});

describe("lo que añade la web", () => {
  it("comparando, dentro de Gastos van por lo que cambiaron (un +205 % sobre poco no tapa lo grande)", () => {
    const hogar = r("Hogar");
    const ropa = r("Ropa");
    const ahora = [mov(-219, { categoria: hogar }), mov(-76, { categoria: ropa }), mov(-500, { categoria: food })];
    const antes = [mov(-76, { categoria: hogar }), mov(-25, { categoria: ropa }), mov(-520, { categoria: food })];
    const [gastos] = construirArbol(ahora, antes, ["tipo", "categoria"], "USD", { porCambio: true });
    expect(gastos!.hijos.map((h) => [h.nombre, cambioMostrado(h)])).toEqual([["Hogar", 143], ["Ropa", 51], ["Food", -20]]);
    // Sin comparar, por importe.
    const [sinComparar] = construirArbol(ahora, antes, ["tipo", "categoria"], "USD");
    expect(sinComparar!.hijos.map((h) => h.nombre)).toEqual(["Food", "Hogar", "Ropa"]);
  });

  it("una etiqueta debajo de Ingresos es de ingresos y se lee en positivo", () => {
    const t = construirArbol([mov(1000, { categoria: salary, ingresoCat: true, etiquetas: [r("Trabajo")] })], [], ["tipo", "etiqueta"], "USD");
    expect(t[0]!.hijos[0]).toMatchObject({ nombre: "Trabajo", ingreso: true, importe: 1000 });
    expect(cambioMostrado(t[0]!.hijos[0]!)).toBe(1000);
  });

  it("«Sin categoría» con un ingreso y un gasto son dos filas, una en cada lado", () => {
    const t = construirArbol([mov(30), mov(-22)], [], ["tipo", "categoria"], "USD");
    expect(t.map((n) => [n.clave, n.hijos.map((h) => [h.clave, h.importe])])).toEqual([
      ["ingreso", [[null, 30]]],
      ["gasto", [[null, -22]]],
    ]);
  });

  it("dos categorías con el mismo nombre no se juntan", () => {
    const t = construirArbol([mov(-1, { categoria: { ...food, id: "a" } }), mov(-2, { categoria: { ...food, id: "b" } })], [], ["categoria"], "USD");
    expect(t).toHaveLength(2);
  });

  it("una tarjeta con varias divisas es una fila en la principal, con «≈»; con todo en una divisa, en esa", () => {
    const visa = r("Visa");
    const pen = mov(-120, { divisa: "PEN", tarjeta: visa, cuenta: visa });
    const usd = mov(-38, { divisa: "USD", nativo: -10, tarjeta: visa, cuenta: r("Visa USD") });
    const [mezcla] = construirArbol([pen, usd], [], ["cuenta"], "PEN");
    expect(mezcla).toMatchObject({ nombre: "Visa", importe: -158, divisa: "PEN", aproximado: true });
    const [soloDolares] = construirArbol([usd], [], ["cuenta"], "PEN");
    expect(soloDolares).toMatchObject({ nombre: "Visa", importe: -10, divisa: "USD", aproximado: false });
  });

  it("una cuenta normal suma en su divisa", () => {
    const [c] = construirArbol([mov(-38, { divisa: "USD", nativo: -10, cuenta: r("Dólares") })], [], ["cuenta"], "PEN");
    expect(c).toMatchObject({ importe: -10, divisa: "USD" });
  });

  it("los ids de las filas no se repiten y no cambian entre lecturas", () => {
    const movs = [mov(-1, { categoria: food, etiquetas: [r("A"), r("B")] }), mov(5, { categoria: salary, ingresoCat: true })];
    const ids = (t: Nodo[]) => aplanar(t).map((f) => f.nodo.id);
    const a = ids(construirArbol(movs, [], ["tipo", "etiqueta", "categoria"], "USD"));
    expect(new Set(a).size).toBe(a.length);
    expect(ids(construirArbol(movs, [], ["tipo", "etiqueta", "categoria"], "USD"))).toEqual(a);
  });

  it("plegada, una fila no enseña lo de debajo", () => {
    const t = construirArbol([mov(-50, { categoria: food, subcategoria: r("Pan") })], [], ["tipo", "categoria", "subcategoria"], "USD");
    expect(aplanar(t, new Set()).map((f) => f.nodo.clave)).toEqual(["gasto"]);
    expect(aplanar(t, new Set([t[0]!.id])).map((f) => f.nodo.clave)).toEqual(["gasto", "Food"]);
  });

  it.each<[string | null, string[] | null]>([
    [null, ["tipo", "categoria"]],
    ["", ["tipo", "categoria"]],
    ["tipo", ["tipo"]],
    ["etiqueta,tipo,divisa", ["tipo", "etiqueta", "divisa"]],
    ["categoria,categoria", null],
    ["categoria,lugar", null],
  ])("los niveles «%s»", (raw, esperado) => expect(leerNiveles(raw)).toEqual(esperado));
});

describe("seis meses por fila", () => {
  it("son los seis que terminan en el del período: enteros, y el que va en curso hasta hoy", () => {
    const de6 = (desde: string, hasta: string, hoy: string) => mesesDeHistoria({ desde, hasta }, hoy).map((m) => [m.desde, m.hasta]);
    expect(de6("2027-01-01", "2027-01-15", "2027-01-15")).toEqual([
      ["2026-08-01", "2026-08-31"], ["2026-09-01", "2026-09-30"], ["2026-10-01", "2026-10-31"], ["2026-11-01", "2026-11-30"], ["2026-12-01", "2026-12-31"], ["2027-01-01", "2027-01-15"],
    ]);
    // Un rango a mitad de un mes pasado: ese mes va entero.
    expect(de6("2026-02-03", "2026-02-10", "2027-01-15").at(-1)).toEqual(["2026-02-01", "2026-02-28"]);
    // Uno que pasa de hoy llega hasta donde llega el rango.
    expect(de6("2027-01-01", "2027-01-20", "2027-01-15").at(-1)).toEqual(["2027-01-01", "2027-01-20"]);
  });

  it("cada fila lleva lo suyo de cada mes; lo que solo está en la historia no abre fila", () => {
    const meses = [[mov(-10, { categoria: food }), mov(-70, { categoria: transport })], [mov(-20, { categoria: food }), mov(900, { categoria: salary, ingresoCat: true })]];
    const t = construirArbol([mov(-20, { categoria: food })], [], ["tipo", "categoria"], "USD", { meses });
    expect(t).toHaveLength(1);
    expect(t[0]!.historia).toEqual([-80, -20]);
    expect(t[0]!.hijos.map((h) => [h.nombre, h.historia])).toEqual([["Food", [-10, -20]]]);
  });

  it("una fila en su divisa que tuvo otra en algún mes trae su historia en la principal", () => {
    const visa = r("Visa");
    const usd = mov(-10, { cuenta: visa, tarjeta: visa, divisa: "USD", nativo: -10, importe: -38 });
    const pen = mov(-50, { cuenta: visa, tarjeta: visa, divisa: "PEN", nativo: -50 });
    expect(construirArbol([usd], [], ["cuenta"], "PEN", { meses: [[usd], [usd]] })[0]).toMatchObject({ importe: -10, historia: [-10, -10] });
    expect(construirArbol([usd], [], ["cuenta"], "PEN", { meses: [[pen], [usd]] })[0]).toMatchObject({ importe: -10, historia: [-50, -38] });
  });
});

describe("con qué se compara", () => {
  const p = (tipo: Periodo["tipo"], o: Partial<Periodo> = {}): Periodo => ({ tipo, ...o });
  it("con el período anterior es el alineado de Estadísticas, el de `statsPeriods`, los 731 días", () => {
    for (let i = 0; i < 731; i++) {
      const cal: Calendario = { hoy: new Date(Date.UTC(2027, 0, 1 + i)).toISOString().slice(0, 10), primerDia: 2 };
      for (const [tipo, suyo] of [["mes", "mes_actual"], ["pasado", "mes_pasado"], ["anio", "anio_actual"]] as const) {
        const { desde, hasta } = statsPeriods(suyo, cal.hoy).anterior;
        expect(conQueSeCompara(p(tipo), "anterior", cal), `${tipo} ${cal.hoy}`).toEqual({ desde, hasta });
      }
      for (const tipo of ["semana", "7dias", "30dias", "anio_pasado"] as const) expect(conQueSeCompara(p(tipo), "anterior", cal)).toEqual(anteriorA(p(tipo), cal));
    }
  });
  it.each<[string, Periodo, string, [string, string] | null]>([
    ["este mes → los mismos días de hace un año", p("mes"), "2027-01-15", ["2026-01-01", "2026-01-15"]],
    ["mes pasado → el mismo mes de hace un año", p("pasado"), "2027-03-10", ["2026-02-01", "2026-02-28"]],
    ["el 29 de febrero → el 28", p("rango", { desde: "2028-02-29", hasta: "2028-02-29" }), "2028-03-01", ["2027-02-28", "2027-02-28"]],
    ["esta semana (miércoles) → los mismos días de hace un año", p("semana"), "2026-07-08", ["2025-07-06", "2025-07-08"]],
    ["este año → el año anterior, igual que «anterior»", p("anio"), "2026-12-31", ["2025-01-01", "2025-12-31"]],
    ["todo el tiempo no se compara", p("todo"), "2026-04-15", null],
  ])("con el año pasado: %s", (_, periodo, hoy, esperado) => {
    const x = conQueSeCompara(periodo, "anio", { hoy, primerDia: 2 });
    expect(x && [x.desde, x.hasta]).toEqual(esperado);
  });
});

// ─── Contra la nube falsa ──────────────────────────────────────────────────────────────────────────────────────

const ids = new Map<string, string>();
const id = (s: string) => {
  if (!ids.has(s)) ids.set(s, `00000000-0000-4000-8000-${String(ids.size + 1).padStart(12, "0")}`);
  return ids.get(s)!;
};

// Hoy es el viernes 15 de enero de 2027 en Lima (`world()`). Las mismas filas que la prueba de Estadísticas.
function sembrar(w: World, quien: Parameters<World["supabase"]["seed"]>[1]) {
  const look = { icon_name: null, color_hex: null };
  const cuenta = (s: string, over: object = {}) => ({ sync_id: id(s), name: s, currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, ...look, ...over });
  w.supabase.seed("accounts", quien, [cuenta("BCP"), cuenta("Visa"), cuenta("Visa dólares", { currency_code: "USD", parent_account_id: id("Visa") }), cuenta("Oculta", { exclude_from_statistics: true })]);
  const categoria = (s: string, is_income = false, over: object = {}) => ({ sync_id: id(s), name: s, is_income, is_visible: true, sort_order: 1, ...look, ...over });
  w.supabase.seed("categories", quien, [categoria("Comida", false, { icon_name: "fork.knife", color_hex: "#F59E0B" }), categoria("Transporte"), categoria("Ingresos", true)]);
  const subc = (s: string, c: string, nature_raw_value: string | null) => ({ sync_id: id(s), name: s, category_ref: id(c), nature_raw_value, is_visible: true, sort_order: 1, is_system: false, is_default_seed: false, ...look });
  w.supabase.seed("subcategories", quien, [subc("Restaurantes", "Comida", "opcional"), subc("Mercado", "Comida", "esencial"), subc("Taxi", "Transporte", "prioritaria")]);
  w.supabase.seed("tags", quien, [{ sync_id: id("Cusco"), name: "Cusco" }]);
  w.supabase.seed("user_preferences", quien, [
    { key: "defaultCurrencyCode", value: "PEN" },
    { key: "timeZoneIdentifier", value: "America/Lima" },
  ]);
  const m = (nota: string, dia: string, amount: number, cta: string | null, c: string | null, s: string | null, over: object = {}) => ({
    sync_id: id(`tx ${nota}`), date: `${dia}T17:00:00Z`, local_day: dia, amount, currency_code: "PEN", note: nota, category_ref: c && id(c), subcategory_ref: s && id(s), account_ref: cta && id(cta), tag_refs: null,
    amount_in_preferred_currency: amount, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
  });
  w.supabase.seed("tx_items", quien, [
    m("Almuerzo", "2027-01-14", -60, "BCP", "Comida", "Restaurantes", { tag_refs: [id("Cusco")] }),
    m("Plaza Vea", "2027-01-12", -120, "Visa", "Comida", "Mercado"),
    m("Devolución", "2027-01-06", 20, "BCP", "Comida", "Mercado"),
    m("Uber", "2027-01-13", -10, "Visa dólares", "Transporte", "Taxi", { currency_code: "USD", amount_in_preferred_currency: -38 }),
    m("Sin categoría", "2027-01-02", -22, "BCP", null, null),
    m("Sueldo", "2027-01-01", 5000, "BCP", "Ingresos", null),
    m("Ahorro", "2027-01-05", -300, "BCP", null, null, { balance_adjustment_type: "transfer" }),
    m("No cuenta", "2027-01-05", -999, "Oculta", "Comida", null),
    m("Sin cuenta", "2027-01-05", -7, null, "Comida", null),
    m("Cena", "2026-12-10", -80, "BCP", "Comida", "Restaurantes"),
    m("Navidad", "2026-12-20", -500, "BCP", "Comida", "Restaurantes"),
    m("Año pasado", "2026-01-08", -45, "BCP", "Comida", "Restaurantes"),
    m("Lima en dólares", "2026-11-10", -100, "Visa dólares", "Transporte", "Taxi", { currency_code: "USD", amount_in_preferred_currency: 0 }),
    m("Viejo", "2021-03-05", -11, "BCP", "Transporte", "Taxi"),
  ]);
}

describe("la lectura", () => {
  let w: World;
  const pedir = (ruta: string, q: Record<string, string>) => w.browser.request(`${ruta}?${new URLSearchParams(q)}`);
  const leer = async (q: Record<string, string> = {}) => {
    const res = await pedir("/api/reportes/comparativa", q);
    expect(res.status).toBe(200);
    return (await res.json()) as Comparativa;
  };
  const est = async (q: Record<string, string>) => (await (await pedir("/api/estadisticas", q)).json()) as Estadisticas;
  const raiz = (c: Comparativa, clave: "ingreso" | "gasto") => c.arbol.find((n) => n.clave === clave);
  beforeAll(async () => {
    w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    sembrar(w, ana);
    await w.socialLogin(ana);
  });

  it("este mes, comparado con los mismos días de diciembre y por lo que cambió", async () => {
    const c = await leer({ periodo: "mes" });
    expect(c).toMatchObject({ divisa: "PEN", niveles: ["tipo", "categoria"], actual: { desde: "2027-01-01", hasta: "2027-01-15" }, anterior: { desde: "2026-12-01", hasta: "2026-12-15" } });
    expect(c.neto).toMatchObject({ actual: 4780, anterior: -80 });
    expect(raiz(c, "ingreso")).toMatchObject({ importe: 5000, anterior: null });
    const gastos = raiz(c, "gasto")!;
    expect(gastos).toMatchObject({ importe: -220, anterior: -80, variacion: 175 });
    expect(gastos.hijos.map((h) => [h.nombre, h.importe, h.anterior])).toEqual([["Comida", -160, -80], ["Transporte", -38, null], [null, -22, null]]);
    expect(gastos.hijos[0]).toMatchObject({ icono: "fork.knife", color: "#F59E0B" });
  });

  it.each(["semana", "7dias", "30dias", "mes", "pasado", "anio", "anio_pasado", "todo", "2026-12-20_2026-12-20"])("%s: el total es el de Estadísticas", async (periodo) => {
    const [c, e] = await Promise.all([leer({ periodo }), est({ periodo })]);
    expect(raiz(c, "gasto")?.importe ?? 0).toBe(-e.resumen.gastos);
    expect(raiz(c, "ingreso")?.importe ?? 0).toBe(e.resumen.ingresos);
    expect(c.neto.actual).toBe(e.resumen.neto);
    expect(c.anterior).toEqual(e.resumen.anterior);
  });

  it("por necesidad: la puesta a mano manda sobre la de la subcategoría (`effectiveNeed`)", async () => {
    const otro = await world();
    const eva = otro.supabase.addUser({ email: "eva@yala.test" });
    sembrar(otro, eva);
    const gasto = (nota: string, need_override: string | null, over: object = {}) => ({
      sync_id: id(`tx ${nota}`), date: "2027-01-10T17:00:00Z", local_day: "2027-01-10", amount: -10, currency_code: "PEN", note: nota, category_ref: id("Comida"), subcategory_ref: id("Restaurantes"), account_ref: id("BCP"), tag_refs: null,
      amount_in_preferred_currency: -10, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, need_override, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null, ...over,
    });
    otro.supabase.seed("tx_items", eva, [gasto("Cena con el médico", "esencial"), gasto("Sin subcategoría", "prioritaria", { subcategory_ref: null }), gasto("Rara", "otra")]);
    await otro.socialLogin(eva);
    const c = (await (await otro.browser.request("/api/reportes/comparativa?periodo=2027-01-10_2027-01-10&niveles=tipo,necesidad")).json()) as Comparativa;
    expect(Object.fromEntries(raiz(c, "gasto")!.hijos.map((h) => [h.clave, h.importe]))).toEqual({ esencial: -10, prioritaria: -10, sin_clasificacion: -10 });
  });

  it.each<[string, () => Record<string, string>]>([
    ["una cuenta", () => ({ cuenta: id("BCP") })],
    ["una tarjeta con su línea en dólares", () => ({ cuenta: id("Visa") })],
    ["sin una etiqueta", () => ({ no_etiqueta: id("Cusco") })],
    ["una necesidad", () => ({ necesidad: "prioritaria" })],
    ["ocultar una categoría", () => ({ no_categoria: id("Comida") })],
  ])("filtro: %s, también cuadra con Estadísticas", async (_, q) => {
    const [c, e] = await Promise.all([leer({ periodo: "mes", ...q() }), est({ periodo: "mes", ...q() })]);
    expect(raiz(c, "gasto")?.importe ?? 0).toBe(-e.resumen.gastos);
  });

  it("cada nivel suma lo mismo que su fila de arriba", async () => {
    for (const niveles of ["tipo,categoria,subcategoria", "tipo,necesidad", "tipo,etiqueta,categoria", "tipo,divisa,categoria"]) {
      const c = await leer({ periodo: "mes", niveles });
      for (const { nodo } of aplanar(c.arbol)) {
        // «Moneda» y «Cuenta» suman en la divisa de la fila; lo demás, en la principal.
        const enOtraDivisa = (n: Nodo) => n.dimension === "divisa" || n.dimension === "cuenta";
        if (nodo.hijos.length === 0 || enOtraDivisa(nodo) || nodo.hijos.some(enOtraDivisa)) continue;
        expect(nodo.hijos.reduce((s, h) => s + h.importe, 0), `${niveles} ${nodo.id}`).toBeCloseTo(nodo.importe, 2);
      }
    }
  });

  it("por cuenta, la tarjeta con su línea en dólares es una fila, en soles y con «≈»", async () => {
    const c = await leer({ periodo: "mes", niveles: "tipo,cuenta" });
    expect(raiz(c, "gasto")!.hijos.map((h) => [h.nombre, h.importe, h.divisa, h.aproximado])).toEqual([["Visa", -158, "PEN", true], ["BCP", -62, "PEN", false]]);
  });

  it("con el año pasado: los mismos días de enero de 2026", async () => {
    const c = await leer({ periodo: "mes", contra: "anio" });
    expect(c.anterior).toEqual({ desde: "2026-01-01", hasta: "2026-01-15" });
    expect(raiz(c, "gasto")!.anterior).toBe(-45);
  });

  it("seis meses de historia, con los meses en cero en su sitio, y las categorías aunque la tabla vaya por cuenta", async () => {
    const c = await leer({ periodo: "mes", niveles: "tipo,cuenta" });
    expect(c.meses.map((m) => [m.mes, m.ingresos, m.gastos])).toEqual([["2026-08", 0, 0], ["2026-09", 0, 0], ["2026-10", 0, 0], ["2026-11", 0, expect.any(Number)], ["2026-12", 0, 580], ["2027-01", 5000, 220]]);
    expect(raiz(c, "gasto")!.historia.slice(-2)).toEqual([-580, -220]);
    expect(raiz(c, "gasto")!.hijos.find((h) => h.nombre === "BCP")!.historia).toEqual([0, 0, 0, 0, -580, -62]);
    expect(c.categorias.map((h) => [h.nombre, h.importe, h.anterior])).toEqual([["Comida", -160, -80], ["Transporte", -38, null], [null, -22, null]]);
    expect(c.categorias[0]!.hijos.map((h) => h.nombre)).toContain("Mercado");
  });

  it("la historia no cambia los totales ni con qué se compara, tampoco lejos de hoy", async () => {
    const c = await leer({ periodo: "2021-03-01_2021-03-31" });
    expect(raiz(c, "gasto")).toMatchObject({ importe: -11, anterior: null, historia: [0, 0, 0, 0, 0, -11] });
    const todo = await leer({ periodo: "todo" });
    expect(todo.categorias).toEqual([]);
    expect(todo.meses.at(-1)).toEqual({ mes: "2027-01", ingresos: 5000, gastos: 220 });
  });

  it("sin divisa guardada, la historia no decide en cuál se suma", async () => {
    const otro = await world();
    const leo = otro.supabase.addUser({ email: "leo@yala.test" });
    const g = (n: number, dia: string, divisa: string) => ({
      sync_id: id(`leo ${n}`), date: `${dia}T17:00:00Z`, local_day: dia, amount: -10, currency_code: divisa, note: null, category_ref: null, subcategory_ref: null, account_ref: id("Efectivo"), tag_refs: null,
      amount_in_preferred_currency: -10, preferred_currency_code: divisa, is_exchange_rate_provisional: false, need_override: null, scheduled_payment_ref: null, balance_adjustment_type: null, transfer_pair_id: null, split_expense_id: null, split_lines_raw: null,
    });
    otro.supabase.seed("accounts", leo, [{ sync_id: id("Efectivo"), name: "Efectivo", currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, icon_name: null, color_hex: null }]);
    otro.supabase.seed("user_preferences", leo, [{ key: "timeZoneIdentifier", value: "America/Lima" }]);
    otro.supabase.seed("tx_items", leo, [g(1, "2027-01-10", "PEN"), g(2, "2026-09-10", "USD"), g(3, "2026-09-11", "USD"), g(4, "2026-09-12", "USD")]);
    await otro.socialLogin(leo);
    const c = (await (await otro.browser.request("/api/reportes/comparativa?periodo=mes")).json()) as Comparativa;
    expect(c.divisa).toBe("PEN");
    expect(c.neto.actual).toBe(-10);
  });

  it("en «Este año» solo se compara con el año anterior", async () => {
    const c = await leer({ periodo: "anio", contra: "anio" });
    expect(c.contra).toBe("anterior");
  });

  it("«Todo el tiempo» no compara ni ordena por cambio", async () => {
    const c = await leer({ periodo: "todo" });
    expect(c.anterior).toBeNull();
    expect(c.neto.anterior).toBeNull();
    expect(aplanar(c.arbol).every(({ nodo }) => nodo.anterior === null && nodo.variacion === null)).toBe(true);
  });

  it("«Solo gastos» deja fuera los ingresos, también del neto", async () => {
    const c = await leer({ periodo: "mes", solo_gastos: "1" });
    expect(c.arbol.map((n) => n.clave)).toEqual(["gasto"]);
    expect(c.neto.actual).toBe(-220);
  });

  it("un período sin datos es una tabla vacía, no un error", async () => {
    const c = await leer({ periodo: "2019-01-01_2019-01-31" });
    expect(c.arbol).toEqual([]);
    expect(c.neto).toMatchObject({ actual: 0, anterior: null });
  });

  it.each<Record<string, string>>([{ periodo: "ayer" }, { contra: "siglo" }, { niveles: "categoria,categoria" }, { niveles: "lugar" }])("una consulta mal escrita es un 400: %o", async (q) => {
    expect((await pedir("/api/reportes/comparativa", q)).status).toBe(400);
  });

  it("sin sesión, 401", async () => {
    const otro = await world();
    expect((await otro.browser.request("/api/reportes/comparativa")).status).toBe(401);
  });
});

describe("la pantalla", () => {
  const tr = tReportes;
  it("cada fila se nombra en el idioma de la página, con «Sin …» para lo que no tiene", () => {
    const f = (dimension: Nodo["dimension"], clave: string | null, nombre: string | null = null) => pantalla.nombreFila({ dimension, clave, nombre });
    expect(f("tipo", "ingreso")).toBe(tr.ingresos);
    expect(f("tipo", "gasto")).toBe(tr.gastos);
    expect(f("categoria", null)).toBe(tr.sinCategoria);
    expect(f("subcategoria", null)).toBe(tr.sinSubcategoria);
    expect(f("etiqueta", null)).toBe(tr.sinEtiqueta);
    expect(f("cuenta", null)).toBe(tr.sinCuenta);
    expect(f("categoria", "c1", "Comida")).toBe("Comida");
    expect(f("divisa", "PEN")).toBe("PEN");
    expect(f("necesidad", "sin_clasificacion")).not.toBe("sin_clasificacion");
  });

  it("los tramos se nombran como un mes, un año o un rango", () => {
    expect(pantalla.nombreTramo({ desde: "2027-01-01", hasta: "2027-12-31" }, "2027-01-15")).toBe("2027");
    expect(pantalla.nombreTramo({ desde: "2026-12-01", hasta: "2026-12-31" }, "2027-01-15")).toMatch(/2026/);
    // Un tramo parcial del año en curso no repite el año; uno del año pasado sí.
    expect(pantalla.nombreTramo({ desde: "2027-01-01", hasta: "2027-01-15" }, "2027-01-15")).not.toMatch(/2027/);
    expect(pantalla.nombreTramo({ desde: "2026-01-01", hasta: "2026-01-15" }, "2027-01-15")).toMatch(/2026/);
  });

  it("el CSV trae la tabla entera desplegada, los gastos sin signo y el neto al final", async () => {
    const w = await world();
    const ana = w.supabase.addUser({ email: "ana@yala.test" });
    sembrar(w, ana);
    await w.socialLogin(ana);
    const leer = async (q: string) => (await (await w.browser.request(`/api/reportes/comparativa?${q}`)).json()) as Comparativa;
    const d = await leer("periodo=mes&niveles=tipo,categoria");
    const csv = pantalla.csvComparativa(d, "2027-01-15");
    expect(csv.startsWith("\uFEFF")).toBe(true);
    const filas = csv.slice(1).trim().split("\n");
    expect(filas).toHaveLength(1 + aplanar(d.arbol).length + 1);
    expect(filas[0]).toContain(tr.cambio);
    const gastos = filas.find((f) => f.startsWith(`1,${tr.gastos},`))!;
    expect(gastos).toBe(`1,${tr.gastos},PEN,220.00,80.00,140.00,175.00`);
    expect(filas.at(-1)).toBe(`,${tr.teQuedo},PEN,4780.00,-80.00,4860.00,6075.00`);
    // Sin período anterior, sin sus columnas.
    const todo = await leer("periodo=todo");
    expect(pantalla.csvComparativa(todo, "2027-01-15").split("\n")[0]!.split(",")).toHaveLength(4);
  });
});

describe("lo que dice la pantalla de los datos", () => {
  const cat = (n: string, ahora: number, antes: number | null, subs: [string | null, number, number | null][] = []): Nodo => {
    const nodo = (dimension: Nodo["dimension"], clave: string | null, importe: number, anterior: number | null, hijos: Nodo[] = []): Nodo => ({
      id: `${n}/${clave}`, dimension, clave, nombre: clave, icono: null, color: null, ingreso: false, importe: -importe, anterior: anterior === null ? null : -anterior, variacion: null, divisa: null, aproximado: false, anteriorAproximado: false, historia: [], hijos,
    });
    return nodo("categoria", n, ahora, antes, subs.map(([s, a, b]) => nodo("subcategoria", s, a, b)));
  };

  it("«Qué movió tu gasto»: las que más cambiaron, de la que más subió a la que más bajó, sin las que siguen igual", () => {
    const lista = [cat("A", 10, 5), cat("B", 0, 100), cat("C", 50, 50), cat("D", 30, null), cat("E", 1, 2)];
    expect(pantalla.loQueMovio(lista).map((x) => [x.nodo.clave, x.cambio])).toEqual([["D", 30], ["A", 5], ["E", -1], ["B", -100]]);
    expect(pantalla.loQueMovio(lista, 2).map((x) => x.nodo.clave)).toEqual(["D", "B"]);
  });

  it("«Lo que más cambió»: tres subcategorías, para arriba o para abajo", () => {
    const lista = [cat("A", 0, 0, [["a1", 10, 0], ["a2", 5, 200], ["a3", 7, 7]]), cat("B", 0, 0, [[null, 90, 40], ["b1", 3, 0]])];
    expect(pantalla.loQueMasCambio(lista).map((x) => [x.categoria.clave, x.nodo.clave, x.cambio])).toEqual([["A", "a2", -195], ["B", null, 50], ["A", "a1", 10]]);
  });

  it("«Guardaste»: el % de lo que entró; gastar de más es 0 y sin ingresos no hay cifra", () => {
    expect(pantalla.guardado(1000, 340)).toBe(34);
    expect(pantalla.guardado(1000, -50)).toBe(0);
    expect(pantalla.guardado(0, -50)).toBeNull();
  });

  it("las cifras: un lado sin nada en el período anterior fue cero; sin nada en ninguno, no hay «antes»", () => {
    const arbol = construirArbol([mov(1000), mov(-200)], [mov(-100)], ["tipo"], "USD");
    expect(pantalla.cifrasDe({ arbol, neto: netoDe([mov(1000), mov(-200)], [mov(-100)]) })).toMatchObject({ ingresos: { ahora: 1000, antes: 0 }, gastos: { ahora: 200, antes: 100 }, neto: { ahora: 800, antes: -100 }, guardaste: { ahora: 80, antes: null } });
    expect(pantalla.cifrasDe({ arbol, neto: netoDe([mov(1000)], []) }).gastos.antes).toBeNull();
  });

  it("los tres accesos se reconocen por sus niveles; el resto es «Desglosar»", () => {
    expect(["tipo,categoria,subcategoria", "tipo,categoria", "tipo,necesidad", "tipo,cuenta", "tipo", "tipo,cuenta,categoria", "tipo,etiqueta"].map((n) => pantalla.accesoDe(n.split(",")))).toEqual(["categoria", "categoria", "necesidad", "cuenta", null, null, null]);
  });

  it("una categoría cuya única fila de debajo es «Sin subcategoría» no se abre", () => {
    expect(pantalla.hijosQueSeAbren(cat("A", 1, 1, [[null, 1, 1]]))).toEqual([]);
    expect(pantalla.hijosQueSeAbren(cat("A", 1, 1, [[null, 1, 1], ["a1", 1, 1]]))).toHaveLength(2);
  });

  it("una fila lleva a Registros solo si su filtro cabe en la dirección", () => {
    const ir = (...c: [Nodo["dimension"], string | null][]) => pantalla.enRegistros(pantalla.filtrosDeFila(c.map(([dimension, clave]) => ({ dimension, clave })), {}), { tipo: "mes" }, "panel")?.url ?? null;
    const q = (u: string | null) => Object.fromEntries(new URL(u!, "https://x").searchParams);
    expect(q(ir(["tipo", "gasto"], ["categoria", "c1"], ["subcategoria", "s1"]))).toEqual({ periodo: "mes", categoria: "s1" });
    expect(q(ir(["tipo", "gasto"], ["cuenta", "k1"], ["categoria", "c1"]))).toEqual({ periodo: "mes", cuenta: "k1", categoria: "c1" });
    expect(ir(["tipo", "gasto"])).toBeNull();
    expect(ir(["tipo", "gasto"], ["categoria", null])).toBeNull();
    expect(ir(["tipo", "gasto"], ["necesidad", "esencial"])).toBeNull();
  });
});

describe("las copias de la página dicen lo mismo que el servidor", () => {
  it("niveles, cambio, plegado y con qué se compara", () => {
    expect(pantalla.DIMENSIONES).toEqual([...DIMENSIONES]);
    for (const raw of [null, "", "tipo", "categoria", "tipo,categoria,subcategoria", "cuenta,tipo,divisa", "categoria,categoria", "lugar", DIMENSIONES.join(","), `${DIMENSIONES.join(",")},tipo`]) {
      expect(pantalla.leerNiveles(raw), String(raw)).toEqual(leerNiveles(raw));
    }
    for (const n of [
      { ingreso: true, importe: 100, anterior: 80 },
      { ingreso: false, importe: -100.005, anterior: -80 },
      { ingreso: false, importe: -50, anterior: null },
      { ingreso: true, importe: 0.1 + 0.2, anterior: 0.3 },
    ]) {
      expect(pantalla.cambioMostrado(n)).toBe(cambioMostrado(n));
    }
    const arbol = construirArbol([mov(-30, { categoria: r("A") }), mov(-20, { categoria: r("B") }), mov(500)], [mov(-10, { categoria: r("A") })], ["tipo", "categoria"], "USD", { porCambio: true });
    expect(pantalla.aplanar(arbol)).toEqual(aplanar(arbol));
    const abiertas = new Set([arbol[1]!.id]);
    expect(pantalla.aplanar(arbol, abiertas)).toEqual(aplanar(arbol, abiertas));
    for (const tipo of ["hoy", "semana", "mes", "pasado", "anio", "anio_pasado", "todo"] as const) {
      expect(pantalla.eligeContra({ tipo } as Periodo), tipo).toBe(eligeContra({ tipo } as Periodo));
    }
  });
});
