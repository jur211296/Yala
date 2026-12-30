/**
 * Reportes › Flujo de caja (rediseño de la web, pieza 12).
 *
 * 1. La proyección es la del iPhone: `mcp/test/golden/flujo-parity.json` trae filas de la nube y lo que calcula con ellas
 *    el código de la app (`YalaTests/MCP/WebFlujoParityGoldenTests.swift`). Aquí la lectura entera (`flujoDeCaja`) corre
 *    sobre las mismas filas y tiene que dar lo mismo, al céntimo.
 * 2. Lo que contesta sin permiso y sin plan.
 */
import { describe, expect, it, vi } from "vitest";
import goldenJson from "../../mcp/test/golden/flujo-parity.json";
import { YalaReader } from "../../shared-core/src/data";
import type { ToolContext } from "../../shared-core/src/toolCore";
import { apagados, flujoDeCaja, type Fila, type FilaOtros, type FlujoDeCaja } from "../src/worker/lecturas/flujo";
import { cambiosDe, mesesAislados } from "../src/worker/lecturas/flujoCalculo";
import type { MesDelFlujo } from "../src/worker/lecturas/flujo";
import { tFlujo } from "../src/client/i18n/areas/flujo";
import { escribirDireccion, leerDireccion } from "../src/client/app/navegacion";

// La pantalla, solo por sus funciones puras: el servidor y sus pruebas compilan sin JSX.
vi.mock("../src/client/app/Shell", () => ({ NoCargo: () => null, Desactualizado: () => null, ultimoPedido: () => () => () => undefined }));
vi.mock("../src/client/app/mascota/GotaDice", () => ({ GotaDice: () => null }));
vi.mock("../src/client/app/mascota/Vacio", () => ({ Vacio: () => null }));
const { cascada, comoVa, filasDeLaTabla, masAjustado, mesElegido, queda, sinMeses } = (await import(/* @vite-ignore */ new URL("../src/client/app/FlujoDeCaja.tsx", import.meta.url).href)) as {
  cascada: (m: MesDelFlujo) => { clave: string; importe: number; de: number; a: number }[];
  comoVa: (f: Fila) => { como: string; importe: number } | null;
  filasDeLaTabla: (m: readonly MesDelFlujo[]) => Fila[];
  masAjustado: (m: readonly MesDelFlujo[]) => MesDelFlujo | null;
  mesElegido: (m: readonly MesDelFlujo[], pedido: string | undefined) => MesDelFlujo | undefined;
  queda: (m: MesDelFlujo) => number;
  sinMeses: (d: Pick<FlujoDeCaja, "disponible">) => { titulo: string; texto: string };
};

type Filas = Record<string, Record<string, unknown>[]>;
interface FilaEsperada {
  plan?: number;
  real: number;
  falta: number;
}
interface OtrosEsperado extends FilaEsperada {
  variable: number;
  dentro: Record<string, FilaEsperada>;
}
interface MesEsperado {
  mes: string;
  tipo: string;
  empieza: number | null;
  entro: number;
  falta_entrar: number;
  salio: number;
  falta_salir: number;
  cierra: number | null;
  movio: Record<string, number> | null;
  ingresos: Record<string, FilaEsperada>;
  gastos: Record<string, FilaEsperada>;
  otros_ingresos: OtrosEsperado | null;
  otros_gastos: OtrosEsperado | null;
}
interface Escenario {
  id: string;
  now: string;
  preferredCurrency: string;
  includeGroups: boolean;
  excluded: string[];
  rows: Filas;
  expected: { saldo_hoy: number | null; llevas: number | null; aproximado: boolean; meses: MesEsperado[] };
}
const { scenarios } = goldenJson as unknown as { scenarios: Escenario[] };

/** PostgREST de mentira: cada tabla, sus filas con las columnas pedidas (las que faltan, `null`). `niega`, un 403 en las que empiezan así. */
function contexto(s: Pick<Escenario, "now" | "preferredCurrency" | "includeGroups" | "excluded" | "rows">, niega?: string): ToolContext {
  const tablas: Filas = {
    ...s.rows,
    user_preferences: Object.entries({
      defaultCurrencyCode: s.preferredCurrency,
      timeZoneIdentifier: "UTC",
      firstWeekday: "2",
      includeGroupsInPanelTotal: String(s.includeGroups),
      cashFlowFutureExcludedFixed: JSON.stringify(s.excluded),
    }).map(([key, value]) => ({ key, value })),
  };
  const fetcher = async (url: string | URL | Request) => {
    const u = new URL(String(url));
    const tabla = u.pathname.split("/").at(-1)!;
    if (niega && tabla.startsWith(niega)) return new Response(JSON.stringify({ code: "42501", message: `permission denied for table ${tabla}` }), { status: 403 });
    const cols = (u.searchParams.get("select") ?? "").split(",");
    const desde = Number(u.searchParams.get("offset") ?? 0);
    const filas = (tablas[tabla] ?? []).slice(desde, desde + Number(u.searchParams.get("limit") ?? 1000));
    return Response.json(filas.map((f) => Object.fromEntries(cols.map((c) => [c, f[c] ?? null]))));
  };
  const env = { SUPABASE_URL: "https://ejemplo.supabase.co", SUPABASE_ANON_KEY: "anon" };
  return { reader: new YalaReader(env as never, "token", fetcher as never), env: env as never, now: new Date(s.now) };
}

const CENTIMO = 0.0101;

/** Todas las diferencias de un escenario, de una vez: una cifra suelta no dice dónde empieza el problema. */
function diferencias(real: FlujoDeCaja, s: Escenario): string[] {
  const out: string[] = [];
  const cifra = (donde: string, web: number | null | undefined, app: number | null | undefined) => {
    if ((web ?? null) === null || (app ?? null) === null ? (web ?? null) !== (app ?? null) : Math.abs(web! - app!) > CENTIMO) out.push(`${donde}: web ${web}, app ${app}`);
  };
  const filas = (donde: string, web: Fila[], app: Record<string, FilaEsperada>, conPlan = true) => {
    const suyas = new Map(web.map((f) => [f.id, f]));
    for (const id of new Set([...suyas.keys(), ...Object.keys(app)])) {
      const [w, a] = [suyas.get(id), app[id]];
      cifra(`${donde} ${id} real`, w?.real ?? 0, a?.real ?? 0);
      cifra(`${donde} ${id} falta`, w?.falta ?? 0, a?.falta ?? 0);
      if (conPlan) cifra(`${donde} ${id} plan`, w?.plan, a?.plan);
    }
  };
  const otros = (donde: string, web: FilaOtros | null, app: OtrosEsperado | null) => {
    if (!web || !app) {
      if (web || app) out.push(`${donde}: uno de los dos no lo enseña`);
      return;
    }
    for (const k of ["real", "falta", "variable"] as const) cifra(`${donde} ${k}`, web[k], app[k]);
    filas(`${donde} dentro`, web.dentro, Object.fromEntries(Object.entries(app.dentro).map(([k, v]) => [`o:${k}`, v])), false);
  };
  cifra("saldo_hoy", real.saldo_hoy, s.expected.saldo_hoy);
  cifra("llevas", real.llevas, s.expected.llevas);
  if (real.meses.length !== s.expected.meses.length) out.push(`meses: web ${real.meses.length}, app ${s.expected.meses.length}`);
  s.expected.meses.forEach((a, i) => {
    const w = real.meses[i];
    if (!w || w.mes.slice(0, 7) !== a.mes || w.tipo !== a.tipo) {
      out.push(`mes ${a.mes}: la web trae ${w?.mes} (${w?.tipo})`);
      return;
    }
    for (const k of ["empieza", "entro", "falta_entrar", "salio", "falta_salir", "cierra"] as const) cifra(`${a.mes} ${k}`, w[k], a[k]);
    for (const k of ["ajustes", "transferencias", "grupos", "ventas", "cambio"]) cifra(`${a.mes} movio ${k}`, w.movio.find((m) => m.motivo === k)?.importe ?? 0, a.movio?.[k] ?? 0);
    for (const k of ["ingresos", "gastos"] as const) {
      filas(`${a.mes} ${k}`, w[k], a[k]);
      otros(`${a.mes} otros ${k}`, w[`otros_${k}`], a[`otros_${k}`]);
    }
  });
  return out;
}

describe("la proyección es la del iPhone", () => {
  it.each(scenarios.map((s) => [s.id, s] as const))("%s", async (_, s) => {
    const real = await flujoDeCaja(contexto(s));
    expect(real).toMatchObject({ disponible: true, hay_plan: true, incompleto: false, divisa: s.preferredCurrency });
    expect(diferencias(real, s)).toEqual([]);
    // Un redondeo no enciende el «≈», pero lo que la app marca, la web también.
    expect(real.aproximado).toBe(s.expected.aproximado);
  });

  it("cada mes cuadra: empieza + entra − sale + lo que lo movió = cierra", async () => {
    for (const s of scenarios) {
      for (const m of (await flujoDeCaja(contexto(s))).meses) {
        if (m.empieza === null || m.cierra === null) continue;
        const movio = m.movio.reduce((a, x) => a + x.importe, 0);
        expect(Math.abs(m.empieza + m.entro + m.falta_entrar - m.salio - m.falta_salir + movio - m.cierra), `${s.id} ${m.mes}`).toBeLessThan(0.06);
      }
    }
  });
});

describe("lo que contesta sin plan o sin permiso", () => {
  const s = scenarios[0]!;
  it.each(["cashflow_plans", "cashflow_lines", "cashflow_overrides"])("sin permiso en %s, no está disponible y no es un error", async (tabla) => {
    expect(await flujoDeCaja(contexto(s, tabla))).toMatchObject({ disponible: false, hay_plan: false, meses: [] });
  });
  it("sin permiso en ninguna de las tres, la pantalla dice que aquí todavía no se puede ver", async () => {
    const r = await flujoDeCaja(contexto(s, "cashflow_"));
    expect(r).toMatchObject({ disponible: false, hay_plan: false, meses: [] });
    expect(sinMeses(r).titulo).toBe(tFlujo.noDisponible);
    expect(sinMeses({ disponible: true }).titulo).toBe(tFlujo.sinPlan);
  });
  it("sin plan, lo dice", async () => {
    expect(await flujoDeCaja(contexto({ ...s, rows: { ...s.rows, cashflow_plans: [] } }))).toMatchObject({ disponible: true, hay_plan: false, meses: [] });
  });
  it("otro fallo de la nube sí es un error", async () => {
    await expect(flujoDeCaja(contexto(s, "tx_items"))).rejects.toThrow();
  });
});

describe("piezas sueltas", () => {
  it("los cambios de monto ilegibles se ignoran y el último del mes gana", () => {
    expect(cambiosDe("2026-04=650, 2026-01=500,2026-13=1,mal,2026-04=700,2026-05=-3")).toEqual([
      { mes: "2026-01", monto: 500 },
      { mes: "2026-04", monto: 700 },
    ]);
  });
  it("con menos de tres meses con algo no hay meses aislados", () => {
    expect(mesesAislados(new Map([["2026-01-01", 100], ["2026-02-01", 5000]])).size).toBe(0);
    expect([...mesesAislados(new Map([["2026-01-01", 100], ["2026-02-01", 5000], ["2026-03-01", 110]]))]).toEqual(["2026-02-01"]);
  });
  it("lo apagado ilegible es nada apagado", () => {
    expect(apagados("no es json").size).toBe(0);
    expect([...apagados('["in|n"]')]).toEqual(["in|n"]);
  });
});

describe("la pantalla", () => {
  const fila = (id: string, real: number, falta = 0, plan: number | null = null): Fila => ({ id, nombre: id, icono: null, color: null, real, falta, plan });
  const mes = (m: string, tipo: MesDelFlujo["tipo"], o: Partial<MesDelFlujo> = {}): MesDelFlujo => ({
    mes: `${m}-01`, tipo, empieza: 100, entro: 0, falta_entrar: 0, salio: 0, falta_salir: 0, movio: [], cierra: 100, ingresos: [], gastos: [], otros_ingresos: null, otros_gastos: null, convertidos: null, ...o,
  });
  const dic = mes("2026-12", "real", { salio: 90, cierra: 10 });
  const ene = mes("2027-01", "hoy", { empieza: 100, entro: 50, salio: 30, falta_salir: 10, movio: [{ motivo: "ajustes", importe: -5 }, { motivo: "cambio", importe: 2 }], cierra: 107 });
  const feb = mes("2027-02", "estimado", { falta_entrar: 20, falta_salir: 60 });

  it("abre en el mes de hoy y respeta el de la dirección si está en el plan", () => {
    expect(mesElegido([dic, ene, feb], undefined)).toBe(ene);
    expect(mesElegido([dic, ene, feb], "2027-02")).toBe(feb);
    expect(mesElegido([dic, ene, feb], "2031-02")).toBe(ene);
    expect(mesElegido([], undefined)).toBeUndefined();
  });

  it("la vista y el mes viajan en la dirección", () => {
    const url = escribirDireccion({ sec: "reportes", q: { vista: "flujo", mes: "2027-02" } }, "panel");
    expect(leerDireccion(url, "panel")).toEqual({ sec: "reportes", id: null, q: { vista: "flujo", mes: "2027-02" } });
  });

  it("la cascada encadena cada paso con el anterior y acaba en el cierre", () => {
    const pasos = cascada(ene);
    expect(pasos.map((p) => p.clave)).toEqual(["empieza", "entro", "salio", "falta_salir", "movio", "cierra"]);
    expect(pasos.map((p) => p.importe)).toEqual([100, 50, -30, -10, -3, 107]);
    expect(pasos.at(-2)!.a).toBe(107);
    // Sin cuentas que sumen no hay saldo de partida ni de cierre.
    expect(cascada({ ...ene, empieza: null, cierra: null }).map((p) => p.clave)).toEqual(["entro", "salio", "falta_salir", "movio"]);
  });

  it("el más ajustado se busca de hoy en adelante", () => {
    expect(masAjustado([dic, ene, feb])).toBe(feb);
    expect(queda(feb)).toBe(-40);
    expect(masAjustado([dic])).toBeNull();
  });

  it("dice cómo va cada categoría contra lo planeado", () => {
    expect(comoVa(fila("a", 120, 0, 100))).toEqual({ como: "pasaste", importe: 20 });
    expect(comoVa(fila("a", 60, 40, 100))).toEqual({ como: "faltan", importe: 40 });
    expect(comoVa(fila("a", 100, 0, 100))).toEqual({ como: "justo", importe: 0 });
    expect(comoVa(fila("a", 70, 0, 100))).toEqual({ como: "quedan", importe: 30 });
    expect(comoVa(fila("a", 70))).toBeNull();
  });

  it("la tabla junta las categorías de todos los meses, las no consideradas al final y sin filas en cero", () => {
    const otros = { ...fila("otros", 900), dentro: [], variable: 0 };
    const filas = filasDeLaTabla([{ ...dic, gastos: [fila("a", 10), fila("c", 0)], otros_gastos: otros }, { ...feb, gastos: [fila("a", 0, 5), fila("b", 0, 40)] }]);
    expect(filas.map((f) => f.id)).toEqual(["b", "a", "otros"]);
  });
});
