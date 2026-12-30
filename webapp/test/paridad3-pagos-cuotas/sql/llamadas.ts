/**
 * Lo que manda el Worker de verdad, como SQL: crea un pago compartido, le cambia el total, lo apunta en el grupo y crea uno propio con
 * logo, foto y etiquetas. Lo corre `correr.sh` después de `casos.sql`, contra el mismo Postgres efímero.
 *   npx vite-node test/paridad3-pagos-cuotas/sql/llamadas.ts > llamadas.sql
 */
import type { ScheduleRow } from "../../../../shared-core/src/logic/schedule";
import { CTA, type Llamada, SUB } from "../../paridad-pagos/montaje";
import { DEPA, internet, LUIS, montar, PIA, YO } from "../montaje";

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${(typeof v === "object" ? JSON.stringify(v) : String(v)).replace(/'/g, "''")}'`);
console.log = () => undefined;
const bien = <T extends { status: number; body: Record<string, unknown> }>(r: T): T => {
  if (r.status >= 300) throw new Error(`${r.status} ${JSON.stringify(r.body)}`);
  return r;
};
const compartido = { grupo: DEPA, divisa: "PEN", tipo: "equal", participantes: [YO, LUIS, PIA], valores: {} };
const base = { tipo: "expense", recurrente: true, frecuencia: "monthly", cada: 1, fecha: "2027-01-05", dia_del_mes: 5 };
const a = await montar("2027-01-05");
const { id } = bien(await a.guardar({ ...base, nombre: "Internet d'or", monto: 120, compartido })).body as { id: string };
const propio = bien(await a.guardar({ ...base, nombre: "Netflix", monto: 45, cuenta: CTA, subcategoria: SUB, suscripcion: true, foto: "16e6a7fc-fb81-4ff2-bd80-69988919a04c.jpg" })).body as { id: string };
const b = await montar("2027-01-05", [internet({ sync_id: id } as Partial<ScheduleRow> & { sync_id: string })]);
bien(await b.guardar({ id, monto: 150, compartido }));
bien(await b.mandar("/api/pagos/apuntar-en-grupo", { id, dia: "2027-01-05" }));

const FIRMA: Record<string, string> = { p_sync_id: "uuid", p_fields: "jsonb", p_payment: "jsonb", p_drafts: "uuid[]" };
const sql = ({ fn, args }: Llamada) =>
  `select public.${fn}(${Object.entries(args).map(([k, v]) => (k === "p_row_hlc" ? "p_row_hlc => prueba.h()" : `${k} => ${k === "p_drafts" ? "'{}'" : lit(v)}::${FIRMA[k]}`)).join(", ")});`;
const [crea, suscripcion] = a.llamadas.map(sql);
const [cambia, comprueba, mueve] = b.llamadas.map(sql);
if (a.llamadas.length !== 2 || b.llamadas.length !== 3) throw new Error(`llamadas: ${a.llamadas.length} y ${b.llamadas.length}`);
process.stdout.write(`reset role;
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values (prueba.r('A')::uuid, '${CTA}', 'BCP web', 'PEN', false, false, public.server_hlc());
insert into public.categories (user_id, sync_id, name, is_income, hlc) values (prueba.r('A')::uuid, 'bbbbbbbb-0000-4000-8000-000000000001', 'Hogar', false, public.server_hlc());
insert into public.subcategories (user_id, sync_id, name, category_ref, hlc) values (prueba.r('A')::uuid, '${SUB}', 'Servicios', 'bbbbbbbb-0000-4000-8000-000000000001', public.server_hlc());
insert into prueba.v values ('W', '${id}'), ('N', '${propio.id}');
select prueba.como('A');
set role yala_web;
${crea}
select prueba.ok(prueba.pago('W') = 'Internet d''or · 40.00/120.00 · 2027-01-05 · SplitGroup-depa', 'creado: ' || prueba.pago('W'));
${cambia}
select prueba.ok(prueba.pago('W') like '% · 50.00/150.00 · %', 'cambia el total: ' || prueba.pago('W'));
${comprueba}
${mueve}
select prueba.ok(prueba.pago('W') like '% · 2027-02-05 · %', 'pasa a febrero: ' || prueba.pago('W'));
${suscripcion}
reset role;
select prueba.ok((select payment_category || ' ' || notify_days_before || ' ' || brand_logo_id || ' ' || custom_logo_ref from public.scheduled_payments where sync_id = '${propio.id}') = 'subscription 3 none 16e6a7fc-fb81-4ff2-bd80-69988919a04c.jpg', 'la suscripción, con sus avisos y su foto');
select 'llamadas web9_23: verdes';
`);
