/**
 * La nube de prueba de YAL-860: Ana con las cuentas y los presupuestos que se pidan y el plan que toque. Archivar y desactivar
 * hacen aquí lo justo para ver qué queda. Hoy es el 15 de enero de 2027.
 */
import type { Env } from "../../src/worker/env";
import { d1, montar, plano, post, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";

export const AHORA = Date.UTC(2027, 0, 15, 17);
export const DIA = 86_400_000;
export const id = (n: number, de: "c" | "b" = "c") => `${de === "c" ? "c0000000" : "b0000000"}-0000-4000-8000-${String(n).padStart(12, "0")}`;
type Fila = Record<string, unknown>;

export const cuenta = (n: number, extra: Fila = {}): Fila => ({
  sync_id: id(n), name: `Cuenta ${n}`, currency_code: "PEN", type: "general", is_archived: false, exclude_from_statistics: false,
  is_system_account: false, parent_account_id: null, initial_balance: 0, color_hex: "#16A34A", icon_name: "banknote", ...extra,
});
export const presupuesto = (n: number, extra: Fila = {}): Fila => ({
  sync_id: id(n, "b"), name: `Presupuesto ${n}`, currency_code: "PEN", limit_amount: 100 * n, period_type: "monthly", start_date: null, end_date: null,
  natures: [], subcategory_ids: [], account_ids: [], tag_refs: [], is_active: true, include_shared_expenses: false, is_favorite: false, favorite_order: 0,
  created_at: `2026-0${n}-01T10:00:00Z`, ...extra,
});

export interface Nube extends Montaje {
  pedir: (ruta: string, cuerpo: object) => Promise<readonly [number, Fila]>;
  leer: (ruta: string) => Promise<readonly [number, Fila]>;
  filas: (t: string) => Fila[];
  escritas: () => string[];
}

export async function abrir(o: {
  cuentas?: Fila[];
  presupuestos?: Fila[];
  /** Cuándo vence Pro, en días desde hoy. Sin él, nunca lo tuvo. */
  pro?: number;
  /** La D1 no contesta. */
  sinPlan?: boolean;
  env?: Partial<Env>;
}): Promise<Nube> {
  const db = d1();
  const m = await montar({
    ahoraMs: AHORA,
    db,
    env: o.env,
    sembrar: (sb, quien) => {
      sb.seed("accounts", quien, (o.cuentas ?? []) as never);
      sb.seed("budgets", quien, (o.presupuestos ?? []) as never);
      if (o.pro !== undefined) db.derecho(quien.id.toLowerCase(), "com.yala.pro.yearly", o.pro === -Infinity ? 0 : AHORA + o.pro * DIA);
    },
    responder: ({ fn, args }) => {
      const tabla = fn === "web_archive_account" ? "accounts" : fn === "web_upsert_budget" ? "budgets" : null;
      const fila = tabla && (m.supabase.tables.get(tabla) as unknown as Fila[]).find((f) => f.sync_id === args.p_sync_id);
      if (fila && tabla === "accounts") fila.is_archived = args.p_archived;
      if (fila && tabla === "budgets") Object.assign(fila, plano(args.p_fields));
      return undefined;
    },
  });
  if (o.sinPlan) db.db.exec("DROP TABLE account_entitlements");
  return {
    ...m,
    pedir: async (ruta, cuerpo) => {
      const r = await post(m.browser, ruta, cuerpo);
      return [r.status, (await r.json()) as Fila] as const;
    },
    leer: async (ruta) => {
      const r = await m.browser.request(ruta);
      return [r.status, (await r.json()) as Fila] as const;
    },
    filas: (t) => m.supabase.tables.get(t) as unknown as Fila[],
    escritas: () => m.llamadas.map((l) => l.fn),
  };
}
