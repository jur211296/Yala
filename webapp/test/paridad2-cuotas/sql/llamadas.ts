/**
 * Lo que manda el Worker de verdad, como SQL: crea una venta, cobra una parte, la edita, cobra una entera y la borra. Lo corre
 * `correr.sh` después de `casos.sql`, contra el mismo Postgres efímero, para que un campo que el SQL no admita no llegue a nadie.
 *   npx vite-node test/paridad2-cuotas/sql/llamadas.ts > llamadas.sql
 */
import { abrir, BCP, CAT, SUB, ZONA, type Fila } from "../nube";

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${(typeof v === "object" ? JSON.stringify(v) : String(v)).replace(/'/g, "''")}'`);
console.log = () => undefined;
const n = await abrir();
const pedir = async (ruta: string, cuerpo: object): Promise<Fila> => {
  const [estado, r] = await n.pedir(ruta, cuerpo);
  if (estado >= 300) throw new Error(`${ruta}: ${estado} ${JSON.stringify(r)}`);
  return r;
};
const datos = { titulo: "Cámara d'or", total: 1000, cuotas: 3, primera: "2027-01-10", cuenta: BCP, subcategoria: SUB.sueldo, modo: "devolucion", persona: ZONA.diego };
const { id } = await pedir("/api/ventas/guardar", datos);
await pedir("/api/ventas/cobrar", { id, monto: 100.5, fecha: "2027-01-14", cobrado: 0 });
await pedir("/api/ventas/guardar", { ...datos, id, cobrado: 100.5, total: 900, modo: "ingreso", persona: null, subcategoria: null });
await pedir("/api/ventas/cobrar", { id, monto: 799.5, fecha: "2027-01-15", cobrado: 100.5 });
await pedir("/api/ventas/borrar", { id, con_cobros: false });

const FIRMA: Record<string, string> = { p_sync_id: "uuid", p_tx_id: "uuid", p_fields: "jsonb", p_tx_fields: "jsonb", p_drafts: "jsonb", p_collected: "numeric", p_with_collected: "boolean" };
const llamadas = n.llamadas.filter((l) => /^web_(save|collect|delete)_sale$/.test(l.fn));
if (llamadas.length !== 5) throw new Error(`esperaba 5 llamadas, hubo ${llamadas.length}`);
// El reloj de la nube falsa es el de enero de 2027: aquí la marca la pone la base.
const sql = llamadas.map(({ fn, args }) => `select public.${fn}(${Object.entries(args).map(([k, v]) => (k === "p_row_hlc" ? "p_row_hlc => prueba.h()" : `${k} => ${lit(v)}::${FIRMA[k]}`)).join(", ")});`);
process.stdout.write(`reset role;
-- casos.sql lo dejó borrado.
update public.split_groups set is_archived = false, deleted = false where group_id = '${ZONA.diego}';
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values (prueba.r('A')::uuid, '${BCP}', 'BCP web', 'PEN', false, false, public.server_hlc());
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, '${CAT.ingresos}', 'Ingresos web', true, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (prueba.r('A')::uuid, '${SUB.sueldo}', 'Sueldo', '${CAT.ingresos}', public.server_hlc());
insert into prueba.v values ('W', '${id}');
select prueba.como('A');
set role yala_web;
${sql.slice(0, 2).join("\n")}
select prueba.ok(prueba.venta('W') = 'Cámara d''or · 232.83 · 2027-01-10 · 1000.00/3 · ${ZONA.diego}', 'creada y con una parte cobrada: ' || prueba.venta('W'));
${sql.slice(2, 4).join("\n")}
reset role;
select prueba.ok((select not is_active and amount = 300 and sale_counts_as is null and sale_person_zone_id is null and subcategory_ref is null from public.scheduled_payments where sync_id = '${id}'), 'editada y cobrada entera');
select prueba.ok((select count(*) = 2 and sum(amount) = 900 from public.tx_items where scheduled_payment_ref = '${id}'), 'los dos cobros');
set role yala_web;
${sql[4]}
reset role;
select prueba.ok((select deleted from public.scheduled_payments where sync_id = '${id}') and not exists (select 1 from public.tx_items where scheduled_payment_ref = '${id}'), 'borrada, con los cobros sueltos');
select 'llamadas web9_14: verdes';
`);
