/**
 * «Por pagar» suma lo mismo en los dos lados (`2026-12-29-paridad-pagos-lo-que-falta-pagar`): cada ejemplo del ticket, por la
 * lectura que usan Pagos y la tarjeta del Panel, y lo que decide el cliente.
 */
import { describe, expect, it } from "vitest";
import { buildRateBook } from "../../../shared-core/src/logic/fx";
import { buildLookup } from "../../../shared-core/src/logic/lookup";
import type { DatosPago, PagoEditable } from "../../src/client/app/api";
import { calcularMes, type Contexto, type FechaDePago, type MesDePagos } from "../../src/worker/lecturas/pagos";
import type { Periodo } from "../../src/worker/lecturas/periodos";
import { lima, montar, P, pago, registro, TZ } from "./montaje";

// Como en `panel-tarjetas.test.ts`: la suite del Worker no compila JSX, así que las pantallas se cargan en marcha.
(globalThis as { React?: unknown }).React = (await import("react")).default;
interface Tarjetas {
  mesDeLosPagos(p: Periodo, hoy: string): string | null;
  proximosPagos(p: Pick<MesDePagos, "fechas" | "siguientes">, f: string): FechaDePago[];
}
type Borrador = { fecha: string; monto: string; nombre: string; cuenta: string; hasta: string; dia_del_mes: number; dias_semana: number[]; dias_elegidos: boolean; frecuencia: string };
interface Formulario {
  borradorDePago(p: PagoEditable | null, divisa: string, hoy: string): Borrador;
  conFecha(b: Borrador, fecha: string): Borrador;
  datosDePago(b: Borrador, antes: Borrador | null, hoy?: string): DatosPago | string;
}
const RUTAS = ["../../src/client/app/panel/Tarjetas", "../../src/client/app/PagoDetalle", "../../src/client/app/Pagos"];
const { mesDeLosPagos, proximosPagos } = (await import(/* @vite-ignore */ RUTAS[0]!)) as Tarjetas;
const { borradorDePago, conFecha, datosDePago } = (await import(/* @vite-ignore */ RUTAS[1]!)) as Formulario;
const { conSigno } = (await import(/* @vite-ignore */ RUTAS[2]!)) as { conSigno(x: { importe: number; movimiento: string }): number };

const mensual = (id: string, dia: number, amount: number, o: Record<string, unknown> = {}) => pago({ sync_id: id, amount, day_of_month: dia, next_due_date: lima(`2026-12-${String(dia).padStart(2, "0")}`), ...o });

describe("PAGO-02 · la cifra grande incluye lo vencido", () => {
  it("100 vencidos y 200 que vencen mañana: 300 por pagar", async () => {
    const s = await montar("2026-12-29", [mensual(P.a, 10, 100), mensual(P.b, 30, 200)]);
    expect((await s.leer<MesDePagos>("/api/pagos/mes")).totales.todos).toMatchObject({ por_pagar: 300, vencido: 100, pagado: 0, total: 300 });
  });
});

describe("PANEL-03 · el mes a la vista, con sus vencidos", () => {
  const pagos = [mensual(P.a, 10, 120, { name: "Luz" }), pago({ sync_id: P.b, name: "Alquiler", amount: 1500, day_of_month: 5, next_due_date: lima("2027-01-05"), last_paid_date: lima("2026-12-05") })];
  const s = montar("2026-12-29", pagos, [registro(1, P.b, "2026-12-05", -1500)]);

  it("luz de 120 vencida y alquiler el 5 de enero: faltan 120, no 1,500", async () => {
    const m = await (await s).leer<MesDePagos>("/api/pagos/mes");
    expect(m.totales.todos).toMatchObject({ por_pagar: 120, pagado: 1500 });
    // La lista trae el vencido primero y el alquiler de enero después, sin sumarlo.
    expect(proximosPagos(m, "todos").map((x) => [x.nombre, x.dia, x.estado])).toEqual([["Luz", "2026-12-10", "vencido"], ["Alquiler", "2027-01-05", "proximo"]]);
  });

  it("con «Mes pasado», ese mes y sin adelantar el siguiente", async () => {
    const m = await (await s).leer<MesDePagos>(`/api/pagos/mes?mes=${mesDeLosPagos({ tipo: "pasado" }, "2026-12-29")}`);
    expect([m.mes, m.siguientes]).toEqual(["2026-11", []]);
  });

  it("qué mes mira cada período, como la app", () => {
    const de = (p: Periodo, hoy = "2027-01-15") => mesDeLosPagos(p, hoy);
    expect((["semana", "7dias", "30dias", "mes", "anio", "todo"] as const).map((tipo) => de({ tipo }))).toEqual(Array(6).fill(null));
    expect([de({ tipo: "pasado" }), de({ tipo: "anio_pasado" })]).toEqual(["2026-12", "2026-01"]);
    expect(de({ tipo: "rango", desde: "2026-05-10", hasta: "2026-08-01" })).toBe("2026-05");
    expect(de({ tipo: "rango", desde: "2027-01-02", hasta: "2027-01-05" })).toBeNull();
  });
});

describe("PANEL-25 y PAGO-36 · el avance y el selector", () => {
  it("600 de 1,000 ya pagados, y cada filtro con lo suyo", async () => {
    const s = await montar("2027-01-15", [mensual(P.a, 5, 600), mensual(P.b, 20, 400, { payment_category: "subscription" })], [registro(1, P.a, "2027-01-05", -600)]);
    const m = await s.leer<MesDePagos>("/api/pagos/mes");
    expect(m.totales.todos).toMatchObject({ pagado: 600, por_pagar: 400, total: 1000 });
    expect(m.totales.suscripciones).toMatchObject({ pagado: 0, por_pagar: 400, total: 400 });
    expect(proximosPagos(m, "suscripciones").map((x) => x.id)).toEqual([P.b]);
    expect(proximosPagos(m, "recurrentes").map((x) => [x.id, x.dia])).toEqual([[P.a, "2027-02-05"]]);
  });

  it("los pausados no suman ni salen en lo que viene", async () => {
    const m = await (await montar("2027-01-15", [mensual(P.a, 20, 60, { is_active: false })])).leer<MesDePagos>("/api/pagos/mes");
    expect([m.totales.todos.total, proximosPagos(m, "todos")]).toEqual([0, []]);
  });
});

describe("PAGO-48 y PAGO-49 · cuándo una cifra lleva «≈»", () => {
  it("la luz estimada marca su fila y lo que falta; pagada, ya no", async () => {
    const luz = mensual(P.a, 20, 90, { is_variable_amount: true });
    const antes = await (await montar("2027-01-15", [luz, mensual(P.b, 5, 50)], [registro(1, P.b, "2027-01-05", -50)])).leer<MesDePagos>("/api/pagos/mes");
    expect(antes.fechas.map((f) => [f.id, f.estimado])).toEqual([[P.b, false], [P.a, true]]);
    expect(antes.totales.todos).toMatchObject({ aprox: { pagado: false, por_pagar: true, vencido: false, total: true }, tasa_dudosa: false });
    const pagada = await (await montar("2027-01-21", [luz], [registro(1, P.a, "2027-01-20", -87)])).leer<MesDePagos>("/api/pagos/mes");
    expect([pagada.fechas[0]!.estimado, pagada.totales.todos.aprox.pagado]).toEqual([false, false]);
  });

  // Sin tasas guardadas se usa la tabla fija de la app: nunca es la de hoy, así que toda conversión es aproximada.
  const c: Contexto = { hoy: "2026-12-15", hoyUtc: "2026-12-15", tz: TZ, fw: 2, divisa: "PEN", tasas: buildRateBook([]) };
  const conDolares = (usd: number) => calcularMes([mensual(P.a, 20, 3000), mensual(P.b, 21, usd, { currency_code: "USD" })], [], buildLookup({}), "2026-12-01", c).totales.todos;
  it("US$ 1 entre S/ 3,000 no la enciende; US$ 100, sí", () => {
    expect([conDolares(1).aprox.por_pagar, conDolares(1).tasa_dudosa]).toEqual([false, false]);
    expect([conDolares(100).aprox.por_pagar, conDolares(100).tasa_dudosa]).toEqual([true, true]);
  });
});

describe("PAGO-50 · el signo de la lista", () => {
  it("un gasto resta y un ingreso suma", () => {
    expect([conSigno({ importe: 45, movimiento: "gasto" }), conSigno({ importe: 45, movimiento: "ingreso" })]).toEqual([-45, 45]);
  });
});

describe("el formulario del pago (PAGO-03, 17, 18 y 29)", () => {
  const guardado = { id: P.a, nombre: "Luz", monto: 90, divisa: "PEN", tipo: "expense", cuenta: "c", subcategoria: "s", nota: "", recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2027-02-28", hasta: null, dia_del_mes: 31, dias_semana: [], mes_anual: null, dia_anual: null, activo: true, bloqueado: false, suscripcion: false, variable: false, aviso_el_dia: true, aviso_dias_antes: 3, etiquetas: [], logo: null, foto: null, compartido: null } as PagoEditable;

  it("poner «Hasta» manda el 31, no el 28", () => {
    const antes = borradorDePago(guardado, "PEN", "2027-02-10");
    expect(datosDePago({ ...antes, hasta: "2027-12-31" }, antes)).toEqual({ hasta: "2027-12-31", dia_del_mes: 31 });
    expect(datosDePago({ ...antes, nombre: "Agua" }, antes)).toEqual({ nombre: "Agua" });
  });

  it("los días siguen a la fecha hasta que se eligen", () => {
    const nuevo = borradorDePago(null, "PEN", "2027-02-10");
    expect([nuevo.dia_del_mes, conFecha(nuevo, "2027-02-12").dia_del_mes]).toEqual([10, 12]);
    const elegido = { ...nuevo, dia_del_mes: 31, dias_elegidos: true };
    expect(conFecha(elegido, "2027-02-12")).toMatchObject({ fecha: "2027-02-12", dia_del_mes: 31 });
  });

  it("solo viajan los días de su frecuencia, y uno nuevo no empieza ayer", () => {
    const b = { ...borradorDePago(null, "PEN", "2027-02-10"), nombre: "Clases", monto: "30", cuenta: "c", subcategoria: "s", frecuencia: "weekly", dias_semana: [2, 5], dias_elegidos: true };
    const d = datosDePago(b, null, "2027-02-10") as DatosPago;
    expect([d.dias_semana, d.dia_del_mes, d.mes_anual]).toEqual([[2, 5], undefined, undefined]);
    expect(datosDePago({ ...b, fecha: "2027-02-09" }, null, "2027-02-10")).toBe("fechaPasada");
  });
});
