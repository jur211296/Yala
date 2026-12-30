/**
 * Lo que manda el Worker de verdad, como SQL: crea un préstamo con su desembolso, lo edita, lo termina y lo elimina. Lo corre
 * `correr.sh` después de `casos.sql`, contra el mismo Postgres efímero, para que un campo que el SQL no admita no llegue a nadie.
 *   npx vite-node test/paridad2-prestamos-banco/sql/llamadas.ts > llamadas.sql
 */
import { abrir, BCP, CAT, SUB, type Fila } from "../nube";

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${(typeof v === "object" ? JSON.stringify(v) : String(v)).replace(/'/g, "''")}'`);
console.log = () => undefined;
const n = await abrir({ sinPrestamos: true });
const pedir = async (ruta: string, cuerpo: object): Promise<Fila> => {
  const [estado, r] = await n.pedir(ruta, cuerpo);
  if (estado >= 300) throw new Error(`${ruta}: ${estado} ${JSON.stringify(r)}`);
  return r;
};
const datos = { nombre: "Laptop d'or", monto: 5000, tea: 0.35, cuotas: 12, dia: 10, primera: "2026-11-10", pagadas: 2, cuota: 500, cuenta: BCP, subcategoria: SUB.servicios };
const { id } = await pedir("/api/prestamos/guardar", { ...datos, desembolso: { fecha: "2026-10-12", nota: "Desembolso · Laptop d'or" } });
await pedir("/api/prestamos/guardar", { ...datos, id, visto: "2027-01-10", nombre: "Laptop", cuota: null });
await pedir("/api/prestamos/terminar", { id, visto: "2027-01-10", nota: "Pago final · Laptop" });
await pedir("/api/prestamos/borrar", { id });

const FIRMA: Record<string, string> = { p_sync_id: "uuid", p_tx_id: "uuid", p_fields: "jsonb", p_tx_fields: "jsonb", p_drafts: "jsonb", p_next_due: "timestamptz" };
const llamadas = n.llamadas.filter((l) => /^web_(save_loan|finish_loan|delete_scheduled_payment)$/.test(l.fn));
if (llamadas.length !== 4) throw new Error(`esperaba 4 llamadas, hubo ${llamadas.length}`);
// El reloj de la nube falsa es el de enero de 2027: aquí la marca la pone la base. Los pendientes, los de la nube falsa: aquí no están.
const sql = llamadas.map(({ fn, args }) => `select public.${fn}(${Object.entries(args).map(([k, v]) => (k === "p_row_hlc" ? "p_row_hlc => prueba.h()" : `${k} => ${lit(k === "p_drafts" ? [] : v)}::${FIRMA[k]}`)).join(", ")});`);
process.stdout.write(`reset role;
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values (prueba.r('A')::uuid, '${BCP}', 'BCP web', 'PEN', false, false, public.server_hlc());
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, '${CAT.casa}', 'Servicios web', false, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (prueba.r('A')::uuid, '${SUB.servicios}', 'Servicios', '${CAT.casa}', public.server_hlc());
insert into prueba.v values ('W', '${id}');
select prueba.como('A');
set role yala_web;
${sql[0]}
select prueba.ok(prueba.prestamo('W') = 'Laptop d''or · 500.00 · 2027-01-10 · 5000.00/12 · 0.3500', 'creado: ' || prueba.prestamo('W'));
${sql[1]}
select prueba.ok(prueba.prestamo('W') = 'Laptop · 488.39 · 2027-01-10 · 5000.00/12 · 0.3500', 'editado: ' || prueba.prestamo('W'));
${sql[2]}
select prueba.ok(prueba.prestamo('W') = 'Laptop · 488.39 · 2027-11-10 · 5000.00/12 · 0.3500 · apagado', 'terminado: ' || prueba.prestamo('W'));
${sql[3]}
reset role;
select prueba.ok((select string_agg(note || ' ' || amount::numeric(10,2), ', ' order by amount) from public.tx_items where not deleted and account_ref = '${BCP}') = 'Pago final · Laptop -4267.30, Desembolso · Laptop d''or 5000.00', 'sus dos registros se quedan');
select 'llamadas web9_15: verdes';
`);
