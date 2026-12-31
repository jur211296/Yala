/**
 * Una nube que guarda de verdad las etiquetas, las categorías y las metas (YAL-871), sobre las tablas de `FakeSupabase`: para mirar lo
 * que queda y no solo lo que se manda. Lo que hace la función de web9_25 en la base está en `sql/correr.sh`.
 */
import type { FakeSupabase, TestUser } from "../fakes";
import { plano, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";

type Fila = Record<string, unknown>;
const TABLA: Readonly<Record<string, string>> = { web_upsert_tag: "tags", web_upsert_category: "categories", web_upsert_subcategory: "subcategories", web_upsert_savings_goal: "savings_goals" };
const NO_ESTA = () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });

export function nubeDeCatalogos(sb: FakeSupabase, ana: TestUser, sin9_25 = false): (l: Llamada) => Response | undefined {
  const tablas = (sb as unknown as { tables: Map<string, Fila[]> }).tables;
  const tabla = (t: string) => {
    if (!tablas.has(t)) tablas.set(t, []);
    return tablas.get(t)!;
  };
  const numeros = (o: Fila) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v]));
  const guardar = (t: string, id: unknown, campos: Fila) => {
    const f = tabla(t).find((x) => String(x.sync_id).toLowerCase() === String(id).toLowerCase() && x.deleted !== true);
    if (f) Object.assign(f, campos);
    else sb.seed(t, ana, [{ sync_id: id, ...campos }]);
    return !f;
  };
  return ({ fn, args }) => {
    if (fn === "web_set_tags_order") {
      if (sin9_25) return NO_ESTA();
      const p = tabla("user_preferences").find((x) => x.key === "tagsSortOrderNames" && x.user_id === ana.id);
      if (p) p.value = args.p_names;
      else sb.seed("user_preferences", ana, [{ key: "tagsSortOrderNames", value: args.p_names }]);
      return Response.json({ applied: true });
    }
    if (fn === "web_create_category") {
      guardar("categories", args.p_id, numeros(plano(args.p_fields)));
      guardar("subcategories", args.p_sub_id, numeros(plano(args.p_sub_fields)));
      return Response.json({ op: "upsert", noop: false, created: true });
    }
    const t = TABLA[fn];
    if (!t) return undefined;
    return Response.json({ op: "upsert", sync_id: args.p_sync_id, noop: false, created: guardar(t, args.p_sync_id, numeros(plano(args.p_fields))) });
  };
}
