/**
 * El dinero de las metas de ahorro (lote 13 de la auditoría del 16-dic-2026). Port de `MetasCalculo.swift` y
 * `MetasEntradas.swift` (Yala/App/Logic/Metas24/), con sus casos en `test/metas.test.ts`. Puro: no lee la nube ni el reloj.
 *
 * Lo que eligió Jürgen el 10-dic-2026 para la app, y que aquí solo se lee:
 * - la meta arranca con lo que ya había en sus cuentas (el apartado inicial) y luego se llena con lo que entra;
 * - de cada ingreso a una cuenta de metas, cada meta atada a esa cuenta recibe su monto fijo AL MES, en el orden de la
 *   lista; lo que sobra queda «sin asignar»;
 * - si la cuenta baja por un gasto ajeno, primero se usa lo sin asignar y luego la app pregunta de qué meta sale.
 *
 * El reparto no se guarda: se deriva del historial cada vez. Todo va en CÉNTIMOS enteros de la divisa de cada cuenta.
 * El mes es el del calendario en la zona de la persona: se agrupa por año y mes, nunca por intervalos que compartan borde.
 * Los instantes van en milisegundos; un mes, como «2026-03».
 */
import { dayInZone, type Day } from "../../../../shared-core/src/logic/dates";

// ─── Meses ─────────────────────────────────────────────────────────────────────────────────────────────────────

/** Año y mes, «2026-03». Se comparan como texto. */
export type Mes = string;

export function mesDe(ms: number, tz: string): Mes {
  return dayInZone(new Date(ms), tz).slice(0, 7);
}

const indice = (m: Mes) => Number(m.slice(0, 4)) * 12 + Number(m.slice(5, 7)) - 1;
const deIndice = (i: number): Mes => `${String(Math.floor(i / 12)).padStart(4, "0")}-${String((i % 12) + 1).padStart(2, "0")}`;

export function sumarMeses(m: Mes, n: number): Mes {
  return deIndice(indice(m) + n);
}

/** Meses de `a` a `b` (positivo si `b` es después). */
export function mesesHasta(a: Mes, b: Mes): number {
  return indice(b) - indice(a);
}

// ─── Céntimos ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Redondeo a entero, la mitad lejos del cero, como `MetasCalculo.redondear`. */
export function redondear(v: number): number {
  if (!Number.isFinite(v) || Math.abs(v) >= 9e17) return 0;
  return Math.trunc(v + (v >= 0 ? 0.5 : -0.5));
}

export const cents = (v: number) => (Number.isFinite(v) ? redondear(v * 100) : 0);
export const importe = (c: number) => c / 100;

const factorUtil = (f: number | undefined) => f !== undefined && Number.isFinite(f) && f > 0 && f !== 1;
export const convertir = (c: number, f?: number) => (factorUtil(f) ? redondear(c * f!) : c);
export const desconvertir = (c: number, f?: number) => (factorUtil(f) ? redondear(c / f!) : c);

// ─── Entradas ──────────────────────────────────────────────────────────────────────────────────────────────────

export type TipoDeAjuste = "agregar" | "retirar" | "usar" | "baja" | "interes";

/** Un movimiento que decidió la persona. `monto` con signo, en céntimos de la divisa de `cuenta`. */
export interface Ajuste {
  tipo: TipoDeAjuste;
  cuenta: string;
  monto: number;
  fecha: number;
}

export interface Meta {
  id: string;
  objetivo: number;
  montoMensual: number;
  /** En el orden elegido. */
  cuentas: string[];
  creada: number;
  /** Lo apartado de lo que ya había en cada cuenta al crearla. */
  inicial?: Record<string, number>;
  ajustes?: Ajuste[];
  /** Cuenta → divisa de la meta (multiplica). Sin entrada, la cuenta está en la divisa de la meta. */
  factor?: Record<string, number>;
}

/** Un ingreso que se reparte. `orden` desempata dos de la misma fecha (el orden de alta). */
export interface Entrada {
  cuenta: string;
  monto: number;
  fecha: number;
  orden?: number;
}

// ─── El estado ─────────────────────────────────────────────────────────────────────────────────────────────────

export class Estado {
  /** Lo apartado de cada meta en cada cuenta, en céntimos de la cuenta. */
  readonly apartado = new Map<string, Map<string, number>>();
  /** Lo que el reparto automático dio a cada meta en cada mes, en céntimos de la meta. */
  readonly repartidoPorMes = new Map<string, Map<Mes, number>>();

  apartadoEn(meta: string, cuenta: string): number {
    return this.apartado.get(meta)?.get(cuenta) ?? 0;
  }

  /** Todo lo apartado de una meta; `factor` pasa cada cuenta a la divisa de la meta. */
  total(meta: string, factor: Record<string, number> = {}): number {
    let suma = 0;
    for (const [cuenta, monto] of this.apartado.get(meta) ?? []) suma += convertir(monto, factor[cuenta]);
    return suma;
  }

  /** Todo lo apartado por las metas en una cuenta. */
  enMetas(cuenta: string): number {
    let suma = 0;
    for (const porCuenta of this.apartado.values()) suma += porCuenta.get(cuenta) ?? 0;
    return suma;
  }

  repartido(meta: string, mes: Mes): number {
    return this.repartidoPorMes.get(meta)?.get(mes) ?? 0;
  }

  sumar(meta: string, cuenta: string, monto: number): void {
    const m = this.apartado.get(meta) ?? new Map<string, number>();
    m.set(cuenta, (m.get(cuenta) ?? 0) + monto);
    this.apartado.set(meta, m);
  }

  anotarReparto(meta: string, mes: Mes, monto: number): void {
    const m = this.repartidoPorMes.get(meta) ?? new Map<Mes, number>();
    m.set(mes, (m.get(mes) ?? 0) + monto);
    this.repartidoPorMes.set(meta, m);
  }
}

/**
 * Recorre metas e ingresos en orden de fecha. Cada ingreso reparte, en el orden de `metas`, el monto del mes que le falte a
 * cada meta atada a esa cuenta, sin pasarse de lo que entró ni de lo que le falta a la meta. Un ingreso anterior a la
 * meta no la llena: eso ya está en su apartado inicial.
 */
export function estado(metas: readonly Meta[], entradas: readonly Entrada[], tz: string): Estado {
  const e = new Estado();
  for (const meta of metas) {
    const porCuenta = new Map<string, number>();
    for (const [cuenta, monto] of Object.entries(meta.inicial ?? {})) if (monto !== 0) porCuenta.set(cuenta, monto);
    e.apartado.set(meta.id, porCuenta);
  }

  type Evento = { fecha: number; orden: number } & ({ tipo: "entrada"; entrada: Entrada } | { tipo: "ajuste"; meta: string; ajuste: Ajuste });
  const eventos: Evento[] = entradas
    .filter((x) => x.monto > 0)
    .map((x) => ({ tipo: "entrada" as const, entrada: x, fecha: x.fecha, orden: x.orden ?? x.fecha }));
  for (const meta of metas) for (const a of meta.ajustes ?? []) eventos.push({ tipo: "ajuste", meta: meta.id, ajuste: a, fecha: a.fecha, orden: a.fecha });
  eventos.sort((a, b) => a.fecha - b.fecha || a.orden - b.orden);

  for (const ev of eventos) {
    if (ev.tipo === "ajuste") {
      e.sumar(ev.meta, ev.ajuste.cuenta, ev.ajuste.monto);
      continue;
    }
    const { entrada } = ev;
    let queda = entrada.monto;
    const mes = mesDe(entrada.fecha, tz);
    for (const meta of metas) {
      if (queda <= 0) break;
      if (!meta.cuentas.includes(entrada.cuenta) || meta.creada > entrada.fecha) continue;
      const f = meta.factor?.[entrada.cuenta];
      // El monto del mes y lo repartido van en la divisa de la meta; `toca`, en la de la cuenta.
      const faltaMes = desconvertir(Math.max(0, meta.montoMensual - e.repartido(meta.id, mes)), f);
      const faltaObjetivo = desconvertir(Math.max(0, meta.objetivo - e.total(meta.id, meta.factor)), f);
      const toca = Math.min(queda, faltaMes, faltaObjetivo);
      if (toca <= 0) continue;
      e.sumar(meta.id, entrada.cuenta, toca);
      e.anotarReparto(meta.id, mes, convertir(toca, f));
      queda -= toca;
    }
  }
  return e;
}

// ─── Lo sin asignar y la cuenta que baja ───────────────────────────────────────────────────────────────────────

/** Lo que hay en la cuenta sin meta. Negativo si la cuenta bajó por debajo de lo apartado. */
export function sinAsignar(saldo: number, cuenta: string, e: Estado): number {
  return saldo - e.enMetas(cuenta);
}

export interface Baja {
  cuenta: string;
  faltan: number;
  metas: string[];
}

/** Si la cuenta quedó por debajo de lo que tienen sus metas: cuánto falta y qué metas tienen dinero ahí. */
export function baja(saldo: number, cuenta: string, metas: readonly Meta[], e: Estado): Baja | null {
  const libre = sinAsignar(saldo, cuenta, e);
  if (libre >= 0) return null;
  const conDinero = metas.map((m) => m.id).filter((id) => e.apartadoEn(id, cuenta) > 0);
  return conDinero.length ? { cuenta, faltan: -libre, metas: conDinero } : null;
}

/** La respuesta a «¿de qué meta salen?»: nunca más de lo que la meta tiene en esa cuenta. */
export function descuento(meta: string, b: Baja, e: Estado): number {
  return Math.min(b.faltan, Math.max(0, e.apartadoEn(meta, b.cuenta)));
}

// ─── El interés ────────────────────────────────────────────────────────────────────────────────────────────────

/** TEM a partir de la TREA (fracción). 0 o menos = sin interés. */
export function tasaMensual(trea: number): number {
  if (!(trea > 0) || !Number.isFinite(trea)) return 0;
  return Math.pow(1 + trea, 1 / 12) - 1;
}

/** El interés de un mes sobre `saldo` a `trea`, en céntimos. Es una proyección: no cambia ningún saldo. */
export function interesDelMes(saldo: number, trea: number): number {
  return saldo > 0 ? redondear(saldo * tasaMensual(trea)) : 0;
}

const diaUtc = (d: Day) => Date.UTC(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10)));

/** El interés de un depósito a plazo de `desde` a `vence`, en céntimos. Año de 360 días, como la TREA de la SBS. */
export function interesHastaVencer(saldo: number, trea: number, desde: number, vence: number, tz: string): number {
  if (!(saldo > 0) || !(trea > 0) || !Number.isFinite(trea) || !(vence > desde)) return 0;
  const dias = Math.round((diaUtc(dayInZone(new Date(vence), tz)) - diaUtc(dayInZone(new Date(desde), tz))) / 86_400_000);
  return dias > 0 ? redondear(saldo * (Math.pow(1 + trea, dias / 360) - 1)) : 0;
}

/** Reparte un interés registrado entre las metas de la cuenta, en proporción; la última absorbe el residuo. */
export function repartoDeInteres(monto: number, saldo: number, cuenta: string, metas: readonly string[], e: Estado): Record<string, number> {
  if (!(monto > 0) || !(saldo > 0)) return {};
  const tienen = metas.map((id) => [id, Math.max(0, e.apartadoEn(id, cuenta))] as const).filter(([, v]) => v > 0);
  const enMetas = tienen.reduce((s, [, v]) => s + v, 0);
  if (enMetas <= 0) return {};
  const paraMetas = redondear((monto * enMetas) / Math.max(saldo, enMetas));
  const out: Record<string, number> = {};
  let dado = 0;
  tienen.forEach(([id, v], i) => {
    const parte = i === tienen.length - 1 ? paraMetas - dado : redondear((paraMetas * v) / enMetas);
    out[id] = parte;
    dado += parte;
  });
  return out;
}

// ─── Cuándo llegas ─────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que entró a la meta en `mes`: lo repartido de lo que entró a sus cuentas más lo agregado a mano. */
export function entro(meta: Meta, e: Estado, mes: Mes, tz: string): number {
  const agregado = (meta.ajustes ?? [])
    .filter((a) => a.tipo === "agregar" && mesDe(a.fecha, tz) === mes)
    .reduce((s, a) => s + convertir(a.monto, meta.factor?.[a.cuenta]), 0);
  return e.repartido(meta.id, mes) + agregado;
}

/** Promedio de lo que entró en los 3 meses completos antes de hoy (con la meta ya creada); sin nada, su monto del mes. */
export function ritmo(meta: Meta, e: Estado, hoy: number, tz: string): number {
  const actual = mesDe(hoy, tz);
  const creada = mesDe(meta.creada, tz);
  const meses = [1, 2, 3].map((n) => sumarMeses(actual, -n)).filter((m) => m >= creada);
  if (!meses.length) return meta.montoMensual;
  const suma = meses.reduce((s, m) => s + entro(meta, e, m, tz), 0);
  // División entera hacia cero, como `Int64 /`.
  const promedio = Math.trunc(suma / meses.length);
  return promedio > 0 ? promedio : meta.montoMensual;
}

/** El mes en que llega a `objetivo` a `ritmo` con interés `tasa`; `null` si no llega en 20 años; el actual si ya llegó. */
export function llegas(actual: number, objetivo: number, ritmoMes: number, tasa: number, hoy: number, tz: string): Mes | null {
  const mes = mesDe(hoy, tz);
  if (actual >= objetivo) return mes;
  let lleva = actual;
  for (let i = 1; i <= 240; i++) {
    lleva = lleva * (1 + Math.max(0, tasa)) + Math.max(0, ritmoMes);
    if (lleva >= objetivo) return sumarMeses(mes, i);
  }
  return null;
}

export interface Barra {
  mes: Mes;
  monto: number;
  proyectada: boolean;
  /** El mes en que llega al objetivo. */
  llega: boolean;
}

/** `historia` meses completos antes de hoy (lo que entró) y `futuro` desde el actual (el ritmo más el interés). */
export function barras(meta: Meta, e: Estado, tasa: number, hoy: number, tz: string, historia = 3, futuro = 5): Barra[] {
  const actual = mesDe(hoy, tz);
  const creada = mesDe(meta.creada, tz);
  const r = ritmo(meta, e, hoy, tz);
  const total = e.total(meta.id, meta.factor);
  const llegaEn = llegas(total, meta.objetivo, r, tasa, hoy, tz);
  const out: Barra[] = [];
  for (let atras = Math.max(1, historia); atras >= 1; atras--) {
    const mes = sumarMeses(actual, -atras);
    out.push({ mes, monto: mes >= creada ? entro(meta, e, mes, tz) : 0, proyectada: false, llega: false });
  }
  let lleva = total;
  for (let adelante = 0; adelante < Math.max(1, futuro); adelante++) {
    const mes = sumarMeses(actual, adelante);
    const monto = total >= meta.objetivo ? 0 : redondear(lleva * Math.max(0, tasa)) + Math.max(0, r);
    lleva += monto;
    out.push({ mes, monto, proyectada: true, llega: llegaEn === mes && total < meta.objetivo });
  }
  return out;
}

/** Cuánto hace falta al mes para llegar en `fecha`, redondeado al céntimo hacia arriba; con la fecha ya aquí, todo. */
export function necesitasAlMes(actual: number, objetivo: number, fecha: number, hoy: number, tz: string): number {
  const falta = Math.max(0, objetivo - actual);
  if (falta <= 0) return 0;
  const meses = mesesHasta(mesDe(hoy, tz), mesDe(fecha, tz));
  if (meses <= 0) return falta;
  return Math.trunc((falta + meses - 1) / meses);
}

// ─── El Flujo de caja y la tasa de ahorro ──────────────────────────────────────────────────────────────────────

/** Lo que la regla aparta en `mes`: un mes pasado, lo repartido; uno por venir, el monto de cada meta que aún no llega. */
export function paraMetas(mes: Mes, metas: readonly Meta[], e: Estado, hoy: number, tz: string): number {
  const actual = mesDe(hoy, tz);
  if (mes < actual) return metas.reduce((s, m) => s + e.repartido(m.id, mes), 0);
  let total = 0;
  for (const meta of metas) {
    if (mesDe(meta.creada, tz) > mes) continue;
    let falta = Math.max(0, meta.objetivo - e.total(meta.id, meta.factor));
    for (let cursor = actual; cursor <= mes && falta > 0; cursor = sumarMeses(cursor, 1)) {
      const ya = cursor === actual ? e.repartido(meta.id, cursor) : 0;
      const aparta = Math.min(falta, Math.max(0, meta.montoMensual - ya));
      if (cursor === mes) total += aparta;
      falta -= aparta;
    }
  }
  return total;
}

/** Qué parte de lo que entró en `mes` fue a las metas, de 0 a 1. `null` sin ingresos. */
export function tasaDeAhorro(mes: Mes, metas: readonly Meta[], e: Estado, ingresos: number): number | null {
  if (!(ingresos > 0)) return null;
  const apartado = metas.reduce((s, m) => s + e.repartido(m.id, mes), 0);
  return Math.min(1, apartado / ingresos);
}

// ─── Lo que entra y los «Usar» (`MetasEntradas`) ───────────────────────────────────────────────────────────────

/** `meta_ref` de un registro: «uso:<id de la meta>» o «interes» (`MetaRef.swift`). */
export const USO = "uso:";
export const INTERES = "interes";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** La meta de la que salió un gasto (en minúsculas), o `null` si el registro no es un «Usar». */
export function metaDeUso(ref: string | null | undefined): string | null {
  if (!ref?.startsWith(USO)) return null;
  const id = ref.slice(USO.length);
  return UUID.test(id) ? id.toLowerCase() : null;
}

export const esUso = (ref: string | null | undefined) => ref?.startsWith(USO) === true;
export const esInteres = (ref: string | null | undefined) => ref === INTERES;

/** Lo que hace falta de un registro para decidir. `monto` en la divisa de su cuenta. */
export interface Fila {
  cuenta: string | null;
  monto: number;
  fecha: number;
  creado: number;
  esIngreso: boolean;
  tipoAjuste: string | null;
  parTransferencia: string | null;
  metaRef: string | null;
}

/** Las entradas que se reparten, en céntimos de la cuenta. */
export function entradas(filas: readonly Fila[], cuentasDeMetas: ReadonlySet<string>, hasta: number): Entrada[] {
  const cuentasPorPar = new Map<string, Set<string>>();
  for (const f of filas) {
    if (f.tipoAjuste !== "transfer" || !f.parTransferencia || !f.cuenta) continue;
    const s = cuentasPorPar.get(f.parTransferencia) ?? new Set<string>();
    s.add(f.cuenta);
    cuentasPorPar.set(f.parTransferencia, s);
  }
  const out: Entrada[] = [];
  for (const f of filas) {
    if (!f.cuenta || !cuentasDeMetas.has(f.cuenta)) continue;
    if (f.fecha > hasta || !(f.monto > 0) || esInteres(f.metaRef)) continue;
    if (f.tipoAjuste === "initial_balance" || f.tipoAjuste === "adjustment") continue;
    if (f.tipoAjuste === "transfer") {
      // Sin par legible no se sabe si viene de otra cuenta de metas: no se reparte.
      const cuentas = f.parTransferencia ? cuentasPorPar.get(f.parTransferencia) : undefined;
      if (!cuentas) continue;
      const origen = [...cuentas].filter((c) => c !== f.cuenta);
      if (!origen.length || origen.some((c) => cuentasDeMetas.has(c))) continue;
    } else if (!f.esIngreso) continue;
    const c = cents(f.monto);
    if (c > 0) out.push({ cuenta: f.cuenta, monto: c, fecha: f.fecha, orden: f.creado });
  }
  return out;
}

/** Los gastos «Usar» de cada meta, como ajustes: solo en una cuenta de la meta y hasta `hasta`. */
export function usos(filas: readonly Fila[], metas: readonly Meta[], hasta: number): Map<string, Ajuste[]> {
  const cuentasPorMeta = new Map(metas.map((m) => [m.id, new Set(m.cuentas)]));
  const out = new Map<string, Ajuste[]>();
  for (const f of filas) {
    const id = metaDeUso(f.metaRef);
    if (!id || !f.cuenta || !cuentasPorMeta.get(id)?.has(f.cuenta) || f.fecha > hasta) continue;
    const c = cents(f.monto);
    if (c === 0) continue;
    out.set(id, [...(out.get(id) ?? []), { tipo: "usar", cuenta: f.cuenta, monto: c, fecha: f.fecha }]);
  }
  return out;
}
