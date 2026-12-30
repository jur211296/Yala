/**
 * La nube de prueba de YAL-863: las rutas de verdad con las filas de YAL-862 (`../paridad2-flujo-consulta/nube.ts`), las tablas del plan y
 * las tres funciones de web9_19, que aquí hacen lo justo para ver qué queda (las de verdad: `sql/correr.sh`). Hoy es el 18 de
 * diciembre de 2026.
 */
import { InvalidInputError } from "../../../shared-core/src/logic/dates";
import { leerRespuesta, RelojHlc, respuestaDeError } from "../../src/worker/escrituraPersonal";
import type { WebGroupRows } from "../../src/worker/groups";
import { lectorDePrestamos } from "../../src/worker/prestamosDelFlujo";
import { rutaDeLectura } from "../../src/worker/rutas";
import { rutaDeEscritura } from "../../src/worker/rutasEscritura";
import { plano, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { AHORA, contexto, filas, type Filas } from "../paridad2-flujo-consulta/nube";

export { AHORA, CAT, CUENTA, filas, LINEA, PAGO, SUB, type Filas } from "../paridad2-flujo-consulta/nube";
export type Fila = Record<string, any>;

const PREFERENCIAS = [["defaultCurrencyCode", "PEN"], ["timeZoneIdentifier", "America/Lima"], ["firstWeekday", "2"]].map(([key, value]) => ({ key, value }));
const DEL_PLAN = ["cashflow_plans", "cashflow_lines", "cashflow_overrides"];
export const sinPlan = (rows: Filas = filas()): Filas => ({ ...rows, cashflow_plans: [], cashflow_lines: [], cashflow_overrides: [] });
const error = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });

export interface Nube {
  /** Con cuerpo, POST; sin él, GET. */
  pedir: (ruta: string, cuerpo?: object) => Promise<[number, any]>;
  llamadas: Llamada[];
  vivas: (tabla: string) => Fila[];
  pref: () => string | undefined;
}

export async function abrir(rows: Filas = filas(), o: { sin9_19?: boolean; grupos?: WebGroupRows[]; ahora?: string } = {}): Promise<Nube> {
  const tablas: Record<string, Fila[]> = { cashflow_plans: [], cashflow_lines: [], cashflow_overrides: [], split_settlements: [], savings_goals: [], user_preferences: [...PREFERENCIAS], ...structuredClone(rows) };
  const tabla = (t: string) => (tablas[t] ??= []);
  const responder = ({ fn, args: a }: Llamada): Response => {
    if (o.sin9_19) return Response.json({ code: "PGRST202" }, { status: 404 });
    const poner = (t: string, id: string, campos: unknown) => {
      const r = tabla(t).find((x) => x.sync_id === id);
      if (campos === null) return void Object.assign(r!, { deleted: true });
      const valores = Object.fromEntries(Object.entries(plano(campos)).map(([k, v]) => [k, typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v]));
      if (r) Object.assign(r, valores);
      else tabla(t).push({ sync_id: id, ...valores });
    };
    const pref = (value: string) => {
      const r = tabla("user_preferences").find((x) => x.key === "cashFlowFutureExcludedFixed");
      if (r) r.value = value;
      else tabla("user_preferences").push({ key: "cashFlowFutureExcludedFixed", value });
    };
    if (fn === "web_cashflow_excluded") pref(a.p_value as string);
    if (fn === "web_reset_cashflow") {
      for (const t of DEL_PLAN) for (const r of tabla(t)) r.deleted = true;
      pref("");
    }
    if (fn === "web_write_cashflow") {
      const hay = tabla("cashflow_plans").filter((x) => !x.deleted);
      if (!hay.some((x) => x.sync_id === a.p_plan_id) && hay.length) return error("yala_conflict");
      if (a.p_plan) poner("cashflow_plans", a.p_plan_id as string, a.p_plan);
      for (const x of (a.p_lines ?? []) as Fila[]) poner("cashflow_lines", x.id, x.fields);
      for (const x of (a.p_months ?? []) as Fila[]) poner("cashflow_overrides", x.id, x.fields);
    }
    return Response.json({ op: "upsert", noop: false });
  };
  const nowMs = Date.parse(o.ahora ?? AHORA);
  const llamadas: Llamada[] = [];
  const reloj = new RelojHlc("0eb0000000000001", () => nowMs);
  const lector = () => ({ ...contexto(Object.fromEntries(Object.entries(tablas).map(([t, xs]) => [t, xs.filter((x) => !x.deleted)]))), now: new Date(nowMs) });
  const binding = o.grupos && { snapshot: async (_t: string, only?: string) => ({ ok: true as const, truncated: false, groups: o.grupos!.filter((g) => !only || g.group_id === only) }) };
  const env = {} as never;
  return {
    llamadas,
    vivas: (t) => tabla(t).filter((x) => !x.deleted),
    pref: () => tabla("user_preferences").find((x) => x.key === "cashFlowFutureExcludedFixed")?.value,
    pedir: async (ruta, cuerpo) => {
      const url = new URL(ruta, "https://yala.test");
      const ctx = lector();
      try {
        if (!cuerpo) return [200, await rutaDeLectura(url.pathname)!.leer({ lector: ctx, q: url.searchParams, env, sub: "ana", nowMs, prestamos: lectorDePrestamos(ctx, binding, "token") })];
        const rpc = (fn: string, args: Record<string, unknown>) => {
          llamadas.push({ fn, args });
          return leerRespuesta(responder({ fn, args }));
        };
        const r = await rutaDeEscritura(url.pathname)!.escribir({ cuerpo, sub: "ana", nowMs, env, reloj, rpc, lector: ctx });
        if (r.ok) return [r.status ?? 200, r.body];
        const e = respuestaDeError(r);
        return [e.status, e.body];
      } catch (e) {
        if (e instanceof InvalidInputError) return [400, { error: "entrada" }];
        throw e;
      }
    },
  };
}
