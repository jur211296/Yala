/**
 * Una nube que guarda de verdad lo de las cuentas (YAL-869), sobre las tablas de `FakeSupabase`: para mirar lo que queda y no solo lo que
 * se manda. Lo que hacen las funciones de web9_24 está en `sql/correr.sh`; las de web6_01 y web9_07, en sus carpetas.
 */
import type { FakeSupabase, TestUser } from "../fakes";
import { plano, type Llamada } from "../lote-web-conciliador-cuentas-grupos/montaje";

type Fila = Record<string, unknown>;
const error = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });
const NO_ESTA = () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });

export function nubeDeCuentas(sb: FakeSupabase, ana: TestUser, sin9_23 = false): (l: Llamada) => Response | undefined {
  const tablas = (sb as unknown as { tables: Map<string, Fila[]> }).tables;
  const tabla = (t: string) => {
    if (!tablas.has(t)) tablas.set(t, []);
    return tablas.get(t)!;
  };
  const numeros = (o: Fila) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v]));
  const cuenta = (id: unknown) => tabla("accounts").find((c) => String(c.sync_id).toLowerCase() === String(id).toLowerCase() && c.deleted !== true);
  const pref = (key: string) => tabla("user_preferences").find((p) => p.key === key && p.user_id === ana.id);
  const poner = (key: string, value: string) => {
    const p = pref(key);
    if (p) p.value = value;
    else sb.seed("user_preferences", ana, [{ key, value }]);
    return Response.json({ applied: true });
  };
  const bien = (id: unknown, created = false) => Response.json({ op: "upsert", sync_id: id, noop: false, created });

  return ({ fn, args }) => {
    if (sin9_23 && /^web_set_account(s_order|_money|_design)$/.test(fn)) return NO_ESTA();
    switch (fn) {
      case "web_upsert_account": {
        const f = cuenta(args.p_sync_id);
        if (f?.is_system_account === true) return error("yala_not_allowed");
        const campos = numeros(plano(args.p_fields));
        if (f) Object.assign(f, campos);
        else sb.seed("accounts", ana, [{ sync_id: args.p_sync_id, is_system_account: false, parent_account_id: null, ...campos }]);
        return bien(args.p_sync_id, !f);
      }
      case "web_archive_account": {
        const f = cuenta(args.p_sync_id);
        if (!f) return error("yala_not_found");
        if (f.is_system_account === true) return error("yala_not_allowed");
        f.is_archived = args.p_archived;
        return bien(args.p_sync_id);
      }
      case "web_set_initial_balance":
        sb.seed("tx_items", ana, [{ sync_id: args.p_tx_id, balance_adjustment_type: "initial_balance", ...numeros(plano(args.p_fields)) }]);
        return bien(args.p_tx_id, true);
      case "web_set_accounts_order":
        return poner("accountsSortOrderNames", String(args.p_names));
      case "web_set_account_money": {
        const id = String(args.p_account).toUpperCase();
        const otras = String(pref("panelMoneyAccountOverrides")?.value ?? "").split(",").filter((x) => x && !x.startsWith(id));
        return poner("panelMoneyAccountOverrides", [...otras, ...(args.p_counts === null ? [] : [`${id}:${args.p_counts ? 1 : 0}`])].sort().join(","));
      }
      case "web_set_account_design": {
        const todos = JSON.parse(String(pref("accountCardDesigns")?.value || "{}")) as Fila;
        delete todos[String(args.p_account).toUpperCase()];
        if (args.p_design) todos[String(args.p_account).toUpperCase()] = args.p_design;
        return poner("accountCardDesigns", Object.keys(todos).length > 0 ? JSON.stringify(todos) : "");
      }
      case "web_set_secondary_currencies":
        return poner("secondaryCurrencies", String(args.p_value));
      case "web_account_contents": {
        const c = cuenta(args.p_account_id);
        if (!c) return error("yala_not_found");
        const tx = tabla("tx_items").filter((t) => t.account_ref === c.sync_id && t.deleted !== true).map((t) => ({
          id: t.sync_id, date: t.date, local_day: t.local_day, amount: t.amount, currency: t.currency_code, type: t.balance_adjustment_type ?? null, blocked: null, group: false, partner: null,
          partner_account: null, partner_amount: null, partner_date: null, split_type: null, split_total: null, split_mine: null, installments: null, created_at: t.created_at ?? t.date, meta_ref: null,
        }));
        return Response.json({
          account: { id: c.sync_id, name: c.name, type: c.type, currency: c.currency_code, archived: c.is_archived === true, system: c.is_system_account === true, parent: c.parent_account_id ?? null },
          tx, drafts: [], scheduled: [], favorites: [], budgets: [], huella: "0123456789abcdef0123456789abcdef",
        });
      }
      default:
        return undefined;
    }
  };
}
