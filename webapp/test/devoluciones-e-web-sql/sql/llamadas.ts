/**
 * Lo que manda el Worker de verdad, como SQL: crea una devolución, la edita, guarda otra desde la Bandeja, cambia la categoría del gasto,
 * edita varios, quita una y elimina el gasto con las suyas. Lo corre `correr.sh` contra el Postgres efímero.
 *   npx vite-node test/devoluciones-e-web-sql/sql/llamadas.ts > llamadas.sql
 */
import { BCP } from "../../paridad2-pagos-metas/nube";
import { abrir, CAT, CENA, DE_ANA, HOTEL, INGRESO, SUB, SUB_REEMBOLSOS, YAPE } from "../nube";

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${(typeof v === "object" ? JSON.stringify(v) : String(v)).replace(/'/g, "''")}'`);
const FIRMA: Record<string, string> = {
  p_sync_id: "uuid", p_expense_id: "uuid", p_draft_id: "uuid", p_tx_id: "uuid", p_fields: "jsonb", p_tx_fields: "jsonb", p_cols: "jsonb", p_payment: "jsonb", p_edits: "jsonb", p_undo: "boolean", p_refunds: "boolean",
};
const U = "11111111-1111-1111-1111-111111111111";
const T0 = "2026-12-17T09:00:00.000Z-0000-0000000000000001";

console.log = () => undefined;
const n = await abrir();
let hechas = 0;
async function pasos(ruta: string, cuerpo: object): Promise<{ sql: string; body: any }> {
  const [status, body] = await n.pedir(ruta, cuerpo);
  if (status >= 300) throw new Error(`${ruta}: ${status} ${JSON.stringify(body)}`);
  const nuevas = n.llamadas.slice(hechas).filter((l) => !/_contents$|web_learn/.test(l.fn));
  hechas = n.llamadas.length;
  const valor = (k: string, v: unknown) => {
    if (k === "p_row_hlc") return "p_row_hlc => t_h()";
    if (k === "p_ids") return `p_ids => '{${(v as string[]).join(",")}}'::uuid[]`;
    // La versión de cada fila es la de la base de verdad.
    if (k === "p_edits") return `p_edits => (select jsonb_agg(e || jsonb_build_object('seq', t_seq(e ->> 'id'))) from jsonb_array_elements(${lit(v)}::jsonb) e)`;
    return `${k} => ${lit(v)}::${FIRMA[k]}`;
  };
  return { body, sql: nuevas.map(({ fn, args }) => `select public.${fn}(${Object.entries(args).map(([k, v]) => valor(k, v)).join(", ")});`).join("\n") };
}

const ingreso = { tipo: "ingreso", cuenta: BCP, nota: "L'Ana" };
const crea = await pasos("/api/movimientos/crear", { ...ingreso, importe: 30, fecha: "2027-01-15", devolucion_de: CENA });
const une = await pasos("/api/movimientos/editar", { ...ingreso, id: INGRESO, importe: 20, fecha: "2027-01-12", devolucion_de: CENA });
const bandeja = await pasos("/api/bandeja/aprobar", { ...ingreso, id: YAPE, importe: 25, fecha: "2027-01-14", devolucion_de: CENA, idioma: "es", aunqueSeParezca: true });
const categoria = await pasos("/api/movimientos/editar", { id: CENA, tipo: "gasto", importe: 100, cuenta: BCP, fecha: "2027-01-10", subcategoria: SUB.viajes });
const varios = await pasos("/api/movimientos/varios/editar", { ids: [CENA, DE_ANA], cambios: { subcategoria: SUB.servicios, nota: "mesa" } });
const quita = await pasos("/api/movimientos/editar", { ...ingreso, id: DE_ANA, importe: 30, fecha: "2027-01-11", devolucion_de: null });
const suelta = await pasos("/api/movimientos/borrar", { id: HOTEL, devoluciones: "soltar" });
const elimina = await pasos("/api/movimientos/varios/borrar", { ids: [CENA], devoluciones: "eliminar" });

process.stdout.write(`reset role;
create function public.t_seq(p_id text) returns bigint language sql security definer as $$ select server_seq from public.tx_items where sync_id = p_id::uuid $$;
create function public.t_mesa() returns text language sql security definer as $$
  select string_agg(trim_scale(t.amount) || ' ' || s.name || case when t.refund_bag_id is null then '' else ' +' end, '; ' order by t.amount, s.name)
    from public.tx_items t join public.subcategories s on s.sync_id = t.subcategory_ref where t.account_ref = '${BCP}' and not t.deleted $$;
grant execute on function public.t_seq(text), public.t_mesa() to public;
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values ('${U}', '${BCP}', 'BCP web', 'PEN', false, false, '${T0}');
insert into public.categories (user_id, sync_id, name, is_income, hlc) values ('${U}', '${CAT.casa}', 'Casa', false, '${T0}'), ('${U}', '${CAT.ingresos}', 'Ingresos web', true, '${T0}');
update public.subcategories set deleted = true where name = 'Reembolsos';
insert into public.subcategories (user_id, sync_id, name, category_ref, is_system, is_default_seed, hlc) values
 ('${U}', '${SUB.servicios}', 'Servicios', '${CAT.casa}', false, true, '${T0}'), ('${U}', '${SUB.viajes}', 'Viajes', '${CAT.casa}', false, true, '${T0}'),
 ('${U}', '${SUB.sueldo}', 'Sueldo', '${CAT.ingresos}', false, true, '${T0}'), ('${U}', '${SUB_REEMBOLSOS}', 'Reembolsos', '${CAT.ingresos}', false, true, '${T0}');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, local_day, account_ref, category_ref, subcategory_ref, refund_bag_id, hlc) values
 ('${U}', '${CENA}', -100, 'PEN', '2027-01-10T17:00:00Z', '2027-01-10', '${BCP}', '${CAT.casa}', '${SUB.servicios}', 'WEB-1', '${T0}'),
 ('${U}', '${DE_ANA}', 30, 'PEN', '2027-01-11T17:00:00Z', '2027-01-11', '${BCP}', '${CAT.casa}', '${SUB.servicios}', 'WEB-1', '${T0}'),
 ('${U}', '${HOTEL}', -200, 'PEN', '2027-01-08T17:00:00Z', '2027-01-08', '${BCP}', '${CAT.casa}', '${SUB.viajes}', null, '${T0}'),
 ('${U}', '${INGRESO}', 25, 'PEN', '2027-01-12T17:00:00Z', '2027-01-12', '${BCP}', '${CAT.ingresos}', '${SUB.sueldo}', null, '${T0}');
insert into public.inbox_drafts (user_id, sync_id, amount, note, status_raw, source_type_raw, date, created_at, hlc) values
 ('${U}', '${YAPE}', 25, 'YAPE Beto', 'pending', 'emailAlert', '2027-01-14T05:00:00Z', '2027-01-14T05:00:00Z', '${T0}');
select set_config('request.jwt.claims', '{"sub":"${U}","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_web;
${crea.sql}
${une.sql}
${bandeja.sql}
select t_ok(t_mesa() = '-200 Viajes; -100 Servicios +; 20 Servicios +; 25 Servicios +; 30 Servicios +; 30 Servicios +', 'crear, unir y la Bandeja: ' || t_mesa());
select t_ok((t_d('${YAPE}')).status_raw = 'approved' and (t_d('${YAPE}')).cached_subcategory_name = 'Devolución de gasto • Cena con amigos', 'el pendiente quedó guardado');
${categoria.sql}
select t_ok(t_mesa() = '-200 Viajes; -100 Viajes +; 20 Viajes +; 25 Viajes +; 30 Viajes +; 30 Viajes +', 'siguen al gasto: ' || t_mesa());
${varios.sql}
select t_ok(t_mesa() = '-200 Viajes; -100 Servicios +; 20 Servicios +; 25 Servicios +; 30 Servicios +; 30 Servicios +', 'varios: ' || t_mesa());
${quita.sql}
select t_ok(t_mesa() = '-200 Viajes; -100 Servicios +; 20 Servicios +; 25 Servicios +; 30 Reembolsos; 30 Servicios +', 'quitar: ' || t_mesa());
${suelta.sql}
${elimina.sql}
select t_ok(t_mesa() = '30 Reembolsos', 'eliminar el gasto con las suyas: ' || t_mesa());
reset role;
select 'LLAMADAS VERDES';
`);
