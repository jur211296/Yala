/**
 * Lo que manda el Worker de verdad, como SQL: crea el plan de la propuesta, agrega una línea, la cambia de todas las formas, apaga un fijo,
 * cambia los meses y reinicia. Lo corre `correr.sh` después de `casos.sql`, contra el mismo Postgres efímero.
 *   npx vite-node test/paridad2-flujo-editar/sql/llamadas.ts > llamadas.sql
 */
import { abrir, filas, PAGO, sinPlan, SUB, type Fila } from "../nube";

const lit = (v: unknown): string => (v === null || v === undefined ? "null" : `'${(typeof v === "object" ? JSON.stringify(v) : String(v)).replace(/'/g, "''")}'`);
console.log = () => undefined;
const rows = sinPlan();
const n = await abrir(rows);
const pedir = async (ruta: string, cuerpo?: object): Promise<Fila> => {
  const [estado, r] = await n.pedir(ruta, cuerpo);
  if (estado >= 300) throw new Error(`${ruta}: ${estado} ${JSON.stringify(r)}`);
  return r;
};
const { lineas } = await pedir("/api/flujo-de-caja/propuesta");
await pedir("/api/flujo-de-caja/crear", { lineas: lineas.map((l: Fila) => ({ clave: l.clave, metodo: l.metodo })) });
const cine = n.vivas("cashflow_lines").find((l) => l.subcategory_ref === SUB.cine)!;
await pedir("/api/flujo-de-caja/linea/borrar", { linea: cine.sync_id });
const { id } = await pedir("/api/flujo-de-caja/linea/agregar", { subcategoria: SUB.cine, metodo: "average3m", nombre: "Cine d'autor" });
const cambiar = (cuerpo: object) => pedir("/api/flujo-de-caja/linea/calculo", { linea: id, mes: "2027-01", ...cuerpo });
await cambiar({ metodo: "manual", monto: 85.5, alcance: "desde" });
await cambiar({ metodo: "manual", monto: 0, alcance: "mes" });
await cambiar({ metodo: "scheduled", pagos: [PAGO.netflix, PAGO.icloud], extra: 12.3 });
await cambiar({ metodo: "manual", monto: 20, moneda: "USD" });
await cambiar({ metodo: "average6m" });
await cambiar({ metodo: "manual", monto: 99, alcance: "todos" });
await pedir("/api/flujo-de-caja/meses", { adelante: 12, atras: 1 });
await pedir("/api/flujo-de-caja/considerar", { clave: "out|n|gimnasio d'oro", si: false });
await pedir("/api/flujo-de-caja/reiniciar", {});

const FIRMA: Record<string, string> = { p_plan_id: "uuid", p_plan: "jsonb", p_lines: "jsonb", p_months: "jsonb", p_value: "text" };
const sql = n.llamadas.filter((l) => /cashflow/.test(l.fn)).map(({ fn, args }) => `select public.${fn}(${Object.entries(args).map(([k, v]) => (k === "p_row_hlc" ? "p_row_hlc => prueba.h()" : `${k} => ${lit(v)}::${FIRMA[k]}`)).join(", ")});`);
const fila = (t: string, cols: string[], x: Fila) => `insert into public.${t} (user_id, hlc, ${cols.join(", ")}) values (prueba.r('A')::uuid, public.server_hlc(), ${cols.map((c) => lit(x[c])).join(", ")});`;
const base = filas();
process.stdout.write(`reset role;
${base.categories!.map((x) => fila("categories", ["sync_id", "name", "is_income"], x)).join("\n")}
${base.subcategories!.map((x) => fila("subcategories", ["sync_id", "name", "category_ref"], x)).join("\n")}
${base.scheduled_payments!.map((x) => fila("scheduled_payments", ["sync_id", "name", "amount", "currency_code"], x)).join("\n")}
select prueba.como('A');
set role yala_web;
${sql.slice(0, -1).join("\n")}
select prueba.ok(prueba.lineas() like '%Cine d''autor manual 99.00%' and prueba.lineas() not like '%Cine d''autor manual 99.00 2%' and prueba.sueltos() = 0, 'así queda la línea: ' || prueba.lineas());
select prueba.ok(prueba.planes() = '12/1' and prueba.pref() = '["out|n|gimnasio d''oro"]', 'los meses y lo apagado');
${sql.at(-1)}
reset role;
select prueba.ok(prueba.lineas() is null and prueba.planes() is null, 'reiniciado');
select 'llamadas web9_19: verdes';
`);
