/**
 * Los pagos que se repiten y los que cambiaron (PAGO-33 y PAGO-34), con las reglas del iPhone. No escribe nada.
 *
 * - `detectarRepetidos` es `RecurringPaymentDetector`: cobros con el mismo nombre y un monto parecido, cada mes (3 o más) o cada
 *   semana (4 o más), que aún no son un pago planificado.
 * - `detectarCambios` es `RecurringPaymentChanges`: un pago cuyos dos últimos cobros vienen con otro monto, o que dejó de cobrarse.
 *
 * Lo que la persona contesta («Ahora no», «No es fijo», «Dejar así», «Sigue activo») se queda en su navegador, como en el iPhone se
 * queda en el teléfono (`client/app/pagos/respuestas.ts`). Aquí sale todo lo detectado.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { addDays, addMonths, dayInZone, monthEnd, monthStart, txDay, zonedDayStartUtc, type Day } from "../../../../shared-core/src/logic/dates";
import { categoryOf } from "../../../../shared-core/src/logic/lookup";
import { isIncomeOf } from "../../../../shared-core/src/logic/summary";
import { num, round2 } from "../../../../shared-core/src/logic/types";
import { loadLookup, type ToolContext } from "../../../../shared-core/src/toolCore";
import { normalizarNombre } from "../../client/app/logos/comercios";
import { pagoBloqueado } from "../escrituraPlanificacion";
import { contexto } from "./pagos";
import type { Cadencia, Cambio, Repetido, Repetidos } from "./repetidosTipos";
import { SERVICIOS, servicioDe, servicioDePago, type Servicio } from "./servicios";

// ─── Reglas ──────────────────────────────────────────────────────────────────────────────────────────────────────

export interface Cobro {
  /** El instante, para ordenar. */
  fecha: string;
  dia: Day;
  importe: number;
  divisa: string;
  nombre: string;
  pago?: string | null;
}
export interface Planificado {
  nombre: string;
  logo: string | null;
  importe: number | null;
}
export interface PagoVigilado extends Planificado {
  id: string;
  importe: number;
  divisa: string;
  variable: boolean;
  frecuencia: string;
  cada: number;
  creado: Day;
  pagado: Day | null;
}

const EXACTO = 0.005;
const diasEntre = (a: Day, b: Day) => Math.round((Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000);
const centimos = (n: number) => Math.round(n * 100);
const porFecha = (a: Cobro, b: Cobro) => Date.parse(a.fecha) - Date.parse(b.fecha);
/** El día `dia` del mes de `mes`, o el último si es más corto. */
const diaDelMes = (mes: Day, dia: number): Day => {
  const fin = monthEnd(mes);
  return dia >= Number(fin.slice(8)) ? fin : `${mes.slice(0, 8)}${String(dia).padStart(2, "0")}`;
};
const diaDeSemana = (d: Day) => new Date(`${d}T00:00:00Z`).getUTCDay() + 1;

/** El nombre sin signos ni palabras de solo números («UBER 1234» es «uber»). */
export const nombreDeComercio = (s: string) =>
  normalizarNombre(s)
    .split(" ")
    .filter((x) => !/^\p{N}+$/u.test(x))
    .join(" ");

const RUIDO = new Set(
  "com net pe co mx ar es www inc llc sa sac ltd premium plus family familiar duo individual student estudiante standard basic mensual monthly anual annual subscription suscripcion membership membresia app bill payment pago cobro digital".split(" "),
);
const FORMAS = new Map(SERVICIOS.map((s) => [s.id, [s.nombre, ...s.alias].map(nombreDeComercio).filter(Boolean)]));

/** El servicio de un cobro: detrás de su nombre solo puede ir ruido («Netflix.com», no «Uber Eats»). */
export function servicioDeCobro(nombre: string): Servicio | null {
  const s = servicioDe(nombre);
  if (!s) return null;
  const n = nombreDeComercio(nombre);
  const vale = FORMAS.get(s.id)!.some((f) => n === f || (n.startsWith(`${f} `) && n.slice(f.length + 1).split(" ").every((x) => RUIDO.has(x))));
  return vale ? s : null;
}

interface Identidad {
  servicio: string | null;
  nombre: string;
}
const memo = <T>(f: (s: string) => T) => {
  const m = new Map<string, T>();
  return (s: string): T => {
    if (!m.has(s)) m.set(s, f(s));
    return m.get(s)!;
  };
};
const identidadDeCobro = (n: string): Identidad => ({ servicio: servicioDeCobro(n)?.id ?? null, nombre: nombreDeComercio(n) });
const identidadDePago = (p: Planificado): Identidad => ({ servicio: servicioDePago(p.logo, p.nombre)?.id ?? null, nombre: nombreDeComercio(p.nombre) });
const mismoNombre = (a: string, b: string) => !!a && !!b && (a === b || a.startsWith(`${b} `) || b.startsWith(`${a} `));

/** Dos suscripciones del mismo servicio a la vez (dos cuentas de Netflix) se cobran cruzadas y con montos distintos. */
function seriesCruzadas(cobros: Cobro[]): Cobro[][] | null {
  const porMonto = new Map<number, Cobro[]>();
  for (const c of cobros) porMonto.set(centimos(c.importe), [...(porMonto.get(centimos(c.importe)) ?? []), c]);
  const series = [...porMonto.values()].filter((s) => s.length >= 2);
  const ms = (c: Cobro) => Date.parse(c.fecha);
  const cruzan = series.some((a, i) => series.slice(i + 1).some((b) => ms(a[0]!) < ms(b.at(-1)!) && ms(b[0]!) < ms(a.at(-1)!)));
  return cruzan ? series : null;
}

/** Los últimos cobros que van seguidos y con un monto parecido al último. */
function racha(cobros: Cobro[], exacto: boolean, paso: (antes: Day, despues: Day) => boolean): Cobro[] {
  const ultimo = cobros.at(-1)!;
  let i = cobros.length - 1;
  const parecido = (n: number) => (exacto ? Math.abs(n - ultimo.importe) < EXACTO : Math.abs(n - ultimo.importe) <= ultimo.importe * 0.15 + EXACTO);
  while (i > 0 && paso(cobros[i - 1]!.dia, cobros[i]!.dia) && parecido(cobros[i - 1]!.importe)) i--;
  return cobros.slice(i);
}
export const esPasoMensual = (antes: Day, despues: Day) => Math.abs(diasEntre(diaDelMes(addMonths(antes, 1), Number(antes.slice(8))), despues)) <= 4;

function proximaFecha(ultimo: Day, c: Cadencia, hoy: Day): Day {
  if (c.tipo === "semanal") {
    for (let d = addDays(ultimo, 7); ; d = addDays(d, 7)) if (d >= hoy) return d;
  }
  for (let mes = monthStart(ultimo); ; mes = addMonths(mes, 1)) {
    const d = diaDelMes(mes, c.dia);
    if (d >= hoy && diasEntre(ultimo, d) > 4) return d;
  }
}

function serieDe(clave: string, servicio: Servicio | null, cobros: Cobro[], hoy: Day, conSuNombre: boolean): Repetido | null {
  const mensual = racha(cobros, !!servicio, esPasoMensual);
  const semanal = mensual.length >= 3 ? [] : racha(cobros, !!servicio, (a, b) => Math.abs(diasEntre(a, b) - 7) <= 1);
  const serie = mensual.length >= 3 ? mensual : semanal.length >= 4 ? semanal : null;
  if (!serie) return null;
  const ultimo = serie.at(-1)!;
  const dias = serie.map((c) => Number(c.dia.slice(8))).sort((a, b) => a - b);
  const cadencia: Cadencia = serie === mensual ? { tipo: "mensual", dia: dias[(dias.length - 1) >> 1]!, aprox: new Set(dias).size > 1 } : { tipo: "semanal", dia: diaDeSemana(ultimo.dia) };
  const montos = serie.map((c) => c.importe);
  const escrito = ultimo.nombre.trim();
  return {
    clave,
    nombre: conSuNombre && escrito ? escrito : (servicio?.nombre ?? escrito),
    suscripcion: servicio !== null,
    divisa: ultimo.divisa,
    cadencia,
    veces: serie.length,
    importe: round2(ultimo.importe),
    variable: Math.max(...montos) - Math.min(...montos) >= EXACTO,
    ultimo: ultimo.dia,
    proxima: proximaFecha(ultimo.dia, cadencia, hoy),
  };
}

/** `cobros` lleva cada serie detectada con sus cobros, para la cuenta y la subcategoría. */
export function detectarRepetidos<C extends Cobro>(cobros: readonly C[], planificados: readonly Planificado[], hoy: Day): { r: Repetido; cobros: C[] }[] {
  const pagos = planificados.map((p) => ({ ...identidadDePago(p), importe: p.importe }));
  const identidad = memo(identidadDeCobro);
  const grupos = new Map<string, { servicio: Servicio | null; cobros: C[] }>();
  for (const c of cobros) {
    if (c.importe <= 0 || c.dia > hoy) continue;
    const i = identidad(c.nombre);
    if (!i.nombre) continue;
    const clave = `${i.servicio ? `brand:${i.servicio}` : `name:${i.nombre}`}|${c.divisa}`;
    const g = grupos.get(clave) ?? { servicio: SERVICIOS.find((s) => s.id === i.servicio) ?? null, cobros: [] };
    g.cobros.push(c);
    grupos.set(clave, g);
  }
  const out: { r: Repetido; cobros: C[] }[] = [];
  for (const [clave, g] of grupos) {
    const orden = g.cobros.sort(porFecha);
    const cruzadas = g.servicio ? (seriesCruzadas(orden) as C[][] | null) : null;
    for (const serie of cruzadas ?? [orden]) {
      const ultimo = serie.at(-1)!;
      if (diasEntre(ultimo.dia, hoy) >= 45) continue;
      const i = identidad(ultimo.nombre);
      const yaEsta = pagos.some((p) => {
        if (i.servicio && i.servicio === p.servicio) return !cruzadas || p.importe === null || Math.abs(ultimo.importe - p.importe) < EXACTO;
        return mismoNombre(i.nombre, p.nombre);
      });
      const r = yaEsta ? null : serieDe(cruzadas ? `${clave}|${centimos(ultimo.importe)}` : clave, g.servicio, serie, hoy, !!cruzadas);
      if (r) out.push({ r, cobros: serie });
    }
  }
  return out.sort((a, b) => (a.r.proxima < b.r.proxima ? -1 : a.r.proxima > b.r.proxima ? 1 : a.r.clave < b.r.clave ? -1 : 1));
}

const mismoPrecio = (a: number, b: number) => Math.abs(a - b) <= Math.max(EXACTO, Math.max(a, b) * 0.01);
/** Días sin cobro para preguntar si lo dejaste. */
const SIN_COBRO: Record<string, number> = { monthly: 65, weekly: 20 };

function cambioDe(p: PagoVigilado, cobros: Cobro[], hoy: Day): Cambio | null {
  if (cobros.length < 2) return null;
  const [previo, ultimo] = cobros.slice(-2) as [Cobro, Cobro];
  const limite = p.cada === 1 ? SIN_COBRO[p.frecuencia] : undefined;
  const visto = p.pagado && p.pagado > ultimo.dia ? p.pagado : ultimo.dia;
  if (limite !== undefined && diasEntre(visto, hoy) > limite && diasEntre(p.creado, hoy) > limite) return { pago: p.id, ficha: `stop:${visto}`, tipo: "parado", desde: visto };
  if (p.variable || diasEntre(ultimo.dia, hoy) > 60 || !mismoPrecio(ultimo.importe, previo.importe) || mismoPrecio(ultimo.importe, p.importe)) return null;
  const razon = ultimo.importe / p.importe;
  return razon <= 2 && razon >= 0.5 ? { pago: p.id, ficha: `price:${centimos(ultimo.importe)}`, tipo: "precio", nuevo: round2(ultimo.importe) } : null;
}

export function detectarCambios(pagos: readonly PagoVigilado[], cobros: readonly Cobro[], hoy: Day): Cambio[] {
  const ids = pagos.map(identidadDePago);
  const identidad = memo(identidadDeCobro);
  const suyos = new Map<string, Cobro[]>(pagos.map((p) => [p.id, []]));
  for (const c of cobros) {
    if (c.importe <= 0 || c.dia > hoy) continue;
    let dueno = c.pago ? pagos.find((p) => p.id === c.pago) : undefined;
    if (!dueno) {
      const i = identidad(c.nombre);
      // Con dos pagos del mismo servicio, el del monto más cercano.
      dueno = pagos
        .filter((p, k) => p.divisa === c.divisa && ((i.servicio && i.servicio === ids[k]!.servicio) || mismoNombre(i.nombre, ids[k]!.nombre)))
        .reduce<PagoVigilado | undefined>((m, p) => (!m || Math.abs(p.importe - c.importe) < Math.abs(m.importe - c.importe) ? p : m), undefined);
    }
    if (dueno) suyos.get(dueno.id)!.push(c);
  }
  return pagos.flatMap((p) => cambioDe(p, suyos.get(p.id)!.sort(porFecha), hoy) ?? []);
}

// ─── La lectura ──────────────────────────────────────────────────────────────────────────────────────────────────

const DIAS_ATRAS = 200;
interface FilaCobro {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  currency_code: string | null;
  note: string | null;
  account_ref: string | null;
  category_ref: string | null;
  subcategory_ref: string | null;
  scheduled_payment_ref: string | null;
}
interface FilaDePago {
  sync_id: string;
  name: string | null;
  amount: number | string | null;
  currency_code: string | null;
  transaction_type: string | null;
  is_recurring: boolean | null;
  recurrence_type: string | null;
  recurrence_interval: number | null;
  is_active: boolean | null;
  last_paid_date: string | null;
  created_at: string | null;
}
interface MasDelPago {
  sync_id: string;
  brand_logo_id: string | null;
  custom_logo_ref: string | null;
  is_variable_amount: boolean | null;
  group_zone_id: string | null;
  loan_principal: number | string | null;
  sale_total: number | string | null;
  sale_person_zone_id: string | null;
}

/** `GET /api/pagos/repetidos`. */
export async function pagosRepetidos(ctx: ToolContext): Promise<Repetidos> {
  const { tz, hoy } = await contexto(ctx);
  const [txs, pagos, mas, lookup] = await Promise.all([
    ctx.reader.all<FilaCobro>("tx_items", [
      ["select", "sync_id,date,local_day,amount,currency_code,note,account_ref,category_ref,subcategory_ref,scheduled_payment_ref"],
      NOT_DELETED,
      ["amount", "lt.0"],
      ["transfer_pair_id", "is.null"],
      ["balance_adjustment_type", "is.null"],
      ["split_group_zone_id", "is.null"],
      ["split_expense_id", "is.null"],
      ["split_settlement_id", "is.null"],
      ["date", `gte.${zonedDayStartUtc(addDays(hoy, -DIAS_ATRAS), tz).toISOString()}`],
      ["order", "date.asc,sync_id.asc"],
    ]),
    ctx.reader.all<FilaDePago>("scheduled_payments", [["select", "sync_id,name,amount,currency_code,transaction_type,is_recurring,recurrence_type,recurrence_interval,is_active,last_paid_date,created_at"], NOT_DELETED, ["order", "sync_id.asc"]]),
    ctx.reader.all<MasDelPago>("scheduled_payments", [["select", "sync_id,brand_logo_id,custom_logo_ref,is_variable_amount,group_zone_id,loan_principal,sale_total,sale_person_zone_id"], NOT_DELETED, ["order", "sync_id.asc"]]),
    loadLookup(ctx),
  ]);
  const detalles = new Map(mas.rows.map((m) => [m.sync_id.toLowerCase(), m]));
  const vivos = pagos.rows.map((p) => ({ p, id: p.sync_id.toLowerCase(), m: detalles.get(p.sync_id.toLowerCase()) }));
  const ids = new Set(vivos.map((v) => v.id));
  const cobros = txs.rows.flatMap((t) => {
    const dia = txDay(t, tz);
    if (!dia || !t.date || Date.parse(t.date) > ctx.now.getTime() || isIncomeOf(categoryOf(lookup, t), { amount: t.amount })) return [];
    const pago = t.scheduled_payment_ref?.toLowerCase() ?? null;
    return [{ t, fecha: t.date, dia, importe: Math.abs(num(t.amount) ?? 0), divisa: (t.currency_code ?? "").toUpperCase(), nombre: t.note ?? "", pago }];
  });

  const propuestas = detectarRepetidos(
    // Lo enlazado a un pago que sigue ahí ya está planificado.
    cobros.filter((c) => c.nombre.trim() && !(c.pago && ids.has(c.pago))),
    vivos.map(({ p, m }) => ({ nombre: p.name ?? "", logo: m?.brand_logo_id ?? null, importe: num(p.amount) })),
    hoy,
  ).map(({ r, cobros: suyos }) => {
    const nuevos = suyos.slice(-r.veces).reverse();
    const cuenta = nuevos.map((c) => (c.t.account_ref ? lookup.accounts.get(c.t.account_ref) : undefined)).find((a) => a && !a.is_archived && !a.is_system_account);
    const subcategoria = nuevos.map((c) => c.t.subcategory_ref).find((s) => s && lookup.subcategories.has(s)) ?? null;
    return { ...r, cuenta: cuenta?.sync_id ?? null, cuenta_nombre: cuenta?.name ?? null, subcategoria };
  });

  // Los de un grupo, los préstamos y las ventas se cambian en su sitio.
  const vigilados = vivos.filter(({ p, m }) => m && !m.group_zone_id && !pagoBloqueado(m) && p.is_active !== false && p.is_recurring !== false && (p.transaction_type ?? "expense") === "expense" && (num(p.amount) ?? 0) > 0);
  const cambios = detectarCambios(
    vigilados.map(({ p, id, m }) => ({
      id,
      nombre: p.name ?? "",
      logo: m!.brand_logo_id,
      importe: num(p.amount)!,
      divisa: (p.currency_code ?? "").toUpperCase(),
      variable: m!.is_variable_amount === true,
      frecuencia: p.recurrence_type ?? "monthly",
      cada: Math.max(1, p.recurrence_interval ?? 1),
      // Sin fecha de alta no se sabe si es nuevo: no se pregunta si lo dejaste.
      creado: p.created_at ? dayInZone(p.created_at, tz) : hoy,
      pagado: p.last_paid_date ? dayInZone(p.last_paid_date, tz) : null,
    })),
    cobros.filter((c) => c.nombre.trim() || c.pago),
    hoy,
  ).map((c) => {
    const { p, m } = vigilados.find((v) => v.id === c.pago)!;
    return { ...c, nombre: p.name ?? "", importe: round2(num(p.amount)!), divisa: (p.currency_code ?? "").toUpperCase(), ...(m!.brand_logo_id ? { logo: m!.brand_logo_id } : {}), ...(m!.custom_logo_ref ? { foto: m!.custom_logo_ref } : {}) };
  });
  return { propuestas, cambios };
}
