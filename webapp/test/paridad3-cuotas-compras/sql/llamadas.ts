/**
 * Lo que manda el Worker de verdad, como SQL: pasa a cuotas una parte del saldo inicial, la cambia y la devuelve, y con un gasto en
 * cuotas apunta sus intereses. Lo corre `correr.sh` contra el Postgres efímero.
 *   npx vite-node test/paridad3-cuotas-compras/sql/llamadas.ts > llamadas.sql
 */
import { abrir, gasto, saldoInicial, VISA, type Nube } from "../nube";

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${(typeof v === "object" ? JSON.stringify(v) : String(v)).replace(/'/g, "''")}'`);
const FIRMA: Record<string, string> = { p_sync_id: "uuid", p_fields: "jsonb", p_account_id: "uuid", p_before: "numeric", p_after: "numeric", p_rows: "jsonb" };
const SALDO = "dddddddd-0000-4000-8001-000000000001";
const LAPTOP = "dddddddd-0000-4000-8001-000000000002";
const T0 = "2026-12-17T09:00:00.000Z-0000-0000000000000001";
const U = "11111111-1111-1111-1111-111111111111";

console.log = () => undefined;
const n: Nube = await abrir("2026-12-31", [saldoInicial(SALDO, "2026-09-01", 2500.1), gasto(LAPTOP, "2026-10-05", 3000, "L'aptop")]);
let hechas = 0;
async function pasos(ruta: string, cuerpo: object): Promise<{ sql: string; body: any }> {
  const [status, body] = await n.pedir(ruta, cuerpo);
  if (status >= 300) throw new Error(`${ruta}: ${status} ${JSON.stringify(body)}`);
  const nuevas = n.llamadas.slice(hechas);
  hechas = n.llamadas.length;
  return { body, sql: nuevas.map(({ fn, args }) => `select public.${fn}(${Object.entries(args).map(([k, v]) => (k === "p_row_hlc" ? "p_row_hlc => t_h()" : `${k} => ${lit(v)}::${FIRMA[k]}`)).join(", ")});`).join("\n") };
}
const pasa = await pasos("/api/cuotas/saldo/guardar", { tarjeta: VISA, monto: 1200, cuotas: 6, proxima: "2027-01-05", idioma: "es" });
const cambia = await pasos("/api/cuotas/saldo/guardar", { id: pasa.body.id, monto: 900, cuotas: 3, proxima: "2027-02-05", idioma: "es" });
const devuelve = await pasos("/api/cuotas/saldo/devolver", { id: pasa.body.id, idioma: "es" });
const convierte = await pasos("/api/cuotas/guardar", { id: LAPTOP, cuotas: 12, tea: 0.455, gracia: 0, base: "ya_iba", idioma: "es" });
const quita = await pasos("/api/cuotas/cerrar", { id: LAPTOP });

process.stdout.write(`reset role;
insert into public.accounts (user_id, sync_id, name, currency_code, is_archived, is_system_account, hlc) values ('${U}', '${VISA}', 'Visa web', 'PEN', false, false, '${T0}');
insert into public.tx_items (user_id, sync_id, amount, currency_code, date, account_ref, balance_adjustment_type, hlc) values
 ('${U}', '${SALDO}', -2500.10, 'PEN', '2026-09-01T17:00:00Z', '${VISA}', 'initial_balance', '${T0}'), ('${U}', '${LAPTOP}', -3000, 'PEN', '2026-10-05T17:00:00Z', '${VISA}', null, '${T0}');
select set_config('request.jwt.claims', '{"sub":"${U}","role":"yala_web","client_id":"03e0f13b-818f-4a93-8e69-701ea6343fda"}', false);
set role yala_web;
${pasa.sql}
select t_ok(t_foto('${VISA}') = 'adjustment -1200.00 6; initial_balance -1300.10; - -3000.00', 'la web la pasa: ' || t_foto('${VISA}'));
${cambia.sql}
select t_ok(t_foto('${VISA}') = 'adjustment -900.00 3; initial_balance -1600.10; - -3000.00', 'la web la cambia: ' || t_foto('${VISA}'));
${devuelve.sql}
select t_ok(t_foto('${VISA}') = 'initial_balance -2500.10; - -3000.00', 'la web la devuelve: ' || t_foto('${VISA}'));
${convierte.sql}
select t_ok(t_intereses('${VISA}') = '2026-10-10,2026-11-10,2026-12-10', 'la web apunta los intereses: ' || t_intereses('${VISA}'));
${quita.sql}
select t_ok(t_foto('${VISA}') = 'initial_balance -2500.10; - -3000.00', 'sin cuotas no quedan intereses: ' || t_foto('${VISA}'));
reset role;
select 'LLAMADAS VERDES';
`);
