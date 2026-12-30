/**
 * La nube de prueba de YAL-859: la persona de YAL-851 (`../paridad2-pagos-metas/nube.ts`) con su moneda principal en soles, o una
 * cuenta solo de Grupos. Las funciones de web9_18 hacen aquí lo justo para ver qué queda (las de verdad: `sql/correr.sh`), y el
 * gateway es un doble con `deleteAccount`. Hoy es el 15 de enero de 2027.
 */
import type { Env } from "../../src/worker/env";
import type { GroupsWriterBinding, WebWriteResult } from "../../src/worker/groupsWrite";
import { FakeSupabase, type TestUser } from "../fakes";
import { montar, post, type Llamada, type Montaje } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { AHORA, sembrar, type Fila } from "../paridad2-pagos-metas/nube";

export type { Fila } from "../paridad2-pagos-metas/nube";

export interface Opciones {
  kind?: "complete" | "groups_only";
  /** Con qué entró la persona, como lo dice `GET /user`. */
  proveedor?: string;
  /** Las secundarias guardadas («USD,EUR»). */
  secundarias?: string;
  soloGastos?: boolean;
  /** La base aún no tiene web9_18. */
  sin9_18?: boolean;
  /** El gateway aún no conoce `deleteAccount` (como un binding de verdad: la llamada falla). */
  gatewayViejo?: boolean;
  env?: Partial<Env>;
  ahoraMs?: number;
}

export interface Nube extends Montaje {
  pref: (clave: string) => string | null;
  pedir: (ruta: string, cuerpo: object) => Promise<readonly [number, Fila]>;
  leer: (ruta: string) => Promise<readonly [number, Fila]>;
  /** Lo que contesta una función de la base a partir de ahora. */
  forzar: (fn: string, r: (a: Fila) => Response) => void;
  /** Lo que contesta el gateway al eliminar; `null`: lo de siempre. */
  alEliminar: (r: (() => WebWriteResult | Promise<WebWriteResult>) | null) => void;
  /** Los tokens con los que se pidió eliminar la cuenta. */
  eliminadas: string[];
  existe: () => boolean;
  borrarCuenta: () => void;
}

export async function abrir(o: Opciones = {}): Promise<Nube> {
  const sb = await FakeSupabase.create();
  const kind = o.kind ?? "complete";
  const ana: TestUser = sb.addUser({ email: "ana@yala.test", name: "Ana Torres", kind, provider: o.proveedor ?? "google" });
  if (kind === "complete") {
    sembrar(sb, ana);
    if (o.secundarias) sb.seed("user_preferences", ana, [{ key: "secondaryCurrencies", value: o.secundarias }]);
    if (o.soloGastos) sb.seed("user_preferences", ana, [{ key: "expensesOnlyMode", value: "true" }]);
  }
  const prefs = () => (sb.tables.get("user_preferences") ?? sb.tables.set("user_preferences", []).get("user_preferences")!) as Fila[];
  const pref = (key: string) => (prefs().find((r) => r.key === key && r.user_id === ana.id)?.value as string | undefined) ?? null;
  const poner = (key: string, value: string) => {
    const r = prefs().find((x) => x.key === key && x.user_id === ana.id);
    if (r) r.value = value;
    else prefs().push({ key, value, user_id: ana.id, deleted: false });
  };
  const borrarCuenta = () => {
    sb.users.delete(ana.email);
    for (const [k, s] of sb.sessions) if (s.userId === ana.id) sb.sessions.delete(k);
  };
  const forzadas = new Map<string, (a: Fila) => Response>();
  let alEliminar: (() => WebWriteResult | Promise<WebWriteResult>) | null = null;
  const eliminadas: string[] = [];
  let pendiente = false;
  const responder = (l: Llamada): Response | undefined => {
    const a = l.args as Fila;
    const forzada = forzadas.get(l.fn);
    if (forzada) return forzada(a);
    switch (l.fn) {
      case "web_apply_pref":
        poner(a.p_key, a.p_value);
        return Response.json({ applied: true });
      case "web_set_secondary_currencies":
        if (o.sin9_18) return Response.json({ code: "PGRST202" }, { status: 404 });
        poner("secondaryCurrencies", a.p_value);
        return Response.json({ applied: true });
      case "web_onboarding_state":
        return Response.json({ kind: ana.kind, pendiente });
      case "web_activate_cloud_account":
        ana.kind = "complete";
        pendiente = true;
        return Response.json({ state: "created", kind: "complete" });
      case "web_onboarding_seed":
        pendiente = false;
        return Response.json({ state: "creada", categories: 11, subcategories: 62, accounts: 1, opening: 1 });
      default:
        return undefined;
    }
  };
  const escritor = {
    deleteAccount: async (token: string): Promise<WebWriteResult> => {
      if (o.gatewayViejo) throw new TypeError('The RPC receiver does not implement the method "deleteAccount".');
      eliminadas.push(token);
      if (alEliminar) return alEliminar();
      if (o.sin9_18) return { ok: false, error: "disabled" };
      borrarCuenta();
      return { ok: true, status: "applied" };
    },
  } as unknown as GroupsWriterBinding;
  const m = await montar({ ahoraMs: o.ahoraMs ?? AHORA, supabase: sb, usuario: ana, responder, env: { GATEWAY_GROUPS_WRITER: escritor as unknown as Env["GATEWAY_GROUPS_WRITER"], ...o.env } });
  const dato = async (r: Response) => [r.status, (await r.json()) as Fila] as const;
  return {
    ...m,
    pref,
    pedir: async (ruta, cuerpo) => dato(await post(m.browser, ruta, cuerpo)),
    leer: async (ruta) => dato(await m.browser.request(ruta)),
    forzar: (fn, r) => void forzadas.set(fn, r),
    alEliminar: (r) => void (alEliminar = r),
    eliminadas,
    existe: () => sb.users.has(ana.email),
    borrarCuenta,
  };
}
