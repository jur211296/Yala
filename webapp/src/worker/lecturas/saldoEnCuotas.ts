/**
 * Una parte del saldo inicial de una tarjeta, en cuotas: cuánto se puede pasar, cómo queda y qué se anota en `meta_ref`. Port de
 * `SaldoInicialEnCuotasLogic` y de lo que decide `SaldoInicialEnCuotasService` (iPhone), con sus mismos textos guardados: el
 * teléfono y la web leen lo que escribió el otro. Sin red. Lo escribe `escrituraSaldoEnCuotas.ts`.
 *
 * Lo que debes no cambia: el saldo inicial baja lo que sube la parte, al céntimo.
 */
import { addMonths, type Day } from "../../../../shared-core/src/logic/dates";
import { num } from "../../../../shared-core/src/logic/types";
import { centimos, diaValido, fechaDeCuota, plan, type DiasTarjeta } from "./cuotasCalculo";

export const CUOTAS_QUE_QUEDAN_MAX = 60;
/** Cuántas fechas se ofrecen para la próxima cuota. */
const CUANTAS_PROXIMAS = 12;

// ─── Lo anotado en `meta_ref` ──────────────────────────────────────────────────────────────────────────────────

/** Lo que una parte dice de sí misma: de qué cuenta salió, su clave y cuántos céntimos salieron. */
export interface Marca {
  /** El id de la cuenta, en minúsculas. */
  cuenta: string;
  clave: string;
  centavos: number;
}

// El iPhone escribe el identificador en mayúsculas (`uuidString`).
export const textoDeMarca = (m: Marca): string => `saldoEnCuotas:${m.cuenta.toUpperCase()}:${m.clave}:${m.centavos}`;

export function leerMarca(metaRef: string | null | undefined): Marca | null {
  const m = /^saldoEnCuotas:([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}):([^:]+):(-?\d+)$/i.exec(metaRef ?? "");
  return m ? { cuenta: m[1]!.toLowerCase(), clave: m[2]!, centavos: Number(m[3]) } : null;
}

/** Lo que un saldo inicial ya tiene descontado, con lo que se devolvió y cuándo se escribió. */
export interface Descontado {
  partes: Map<string, number>;
  devueltas: Set<string>;
  edicion: number;
  version: number;
  desempate: number;
}

const vacio = (): Descontado => ({ partes: new Map(), devueltas: new Set(), edicion: 0, version: 0, desempate: 0 });
const copia = (d: Descontado): Descontado => ({ ...d, partes: new Map(d.partes), devueltas: new Set(d.devueltas) });

export function textoDeDescontado(d: Descontado): string {
  const todo = new Map(d.partes);
  for (const clave of d.devueltas) todo.set(`v${clave}`, 1);
  for (const k of ["edicion", "version", "desempate"] as const) if (d[k] !== 0) todo.set(k, d[k]);
  return `saldoInicial:${[...todo].sort(([a], [b]) => (a < b ? -1 : 1)).map(([k, v]) => `${k}=${v}`).join(",")}`;
}

/** `null`: un saldo inicial sin lista, o con una que no se entiende. No se adivina. */
export function leerDescontado(metaRef: string | null | undefined): Descontado | null {
  if (!metaRef?.startsWith("saldoInicial:")) return null;
  const d = vacio();
  for (const par of metaRef.slice("saldoInicial:".length).split(",").filter(Boolean)) {
    const m = /^([^=]+)=(-?\d+)$/.exec(par);
    if (!m) return null;
    const [clave, v] = [m[1]!, Number(m[2])];
    if (clave === "edicion" || clave === "version" || clave === "desempate") d[clave] = v;
    else if (clave.startsWith("v")) d.devueltas.add(clave.slice(1));
    else d.partes.set(clave, v);
  }
  return d;
}

// ─── Las filas de la cuenta ────────────────────────────────────────────────────────────────────────────────────

export interface FilaDeSaldo {
  sync_id: string;
  amount: number | string | null;
  currency_code: string | null;
  balance_adjustment_type: string | null;
  installment_count: number | null;
  meta_ref?: string | null;
  created_at: string | null;
}

export const esParte = (f: Pick<FilaDeSaldo, "balance_adjustment_type" | "installment_count">): boolean => f.balance_adjustment_type === "adjustment" && f.installment_count !== null && f.installment_count !== undefined;
const importe = (f: Pick<FilaDeSaldo, "amount">) => centimos(num(f.amount) ?? 0);

/** La clave de una parte y cuántos céntimos salieron del saldo inicial. Una de antes no lo dice: vale su importe. */
export function identidad(f: FilaDeSaldo, cuenta: string): { clave: string; centavos: number } {
  const suyo = Math.abs(importe(f));
  const marca = leerMarca(f.meta_ref);
  if (!marca) return { clave: `a${Math.floor(Date.parse(f.created_at ?? "") / 1000) || 0}`, centavos: suyo };
  return { clave: marca.clave, centavos: marca.cuenta === cuenta ? marca.centavos : suyo };
}

export interface SaldoDeTarjeta<F extends FilaDeSaldo> {
  /** `null`: se borró. */
  saldo: F | null;
  partes: F[];
  /** Lo que debe el saldo inicial, en céntimos y con signo, con lo que otro teléfono dejó por descontar. */
  centavos: number;
  /** Lo que tiene descontado. */
  lista: Descontado;
  /** Lo descontado aún no estaba en su importe: hay que escribirlo. */
  porDescontar: number | null;
}

/** El saldo inicial de una cuenta y sus partes. `null`: hay más de uno y no se sabe de cuál descontar (lo funde el iPhone). */
export function saldoDeTarjeta<F extends FilaDeSaldo>(filas: readonly F[], cuenta: string): SaldoDeTarjeta<F> | null {
  const saldos = filas.filter((f) => f.balance_adjustment_type === "initial_balance");
  if (saldos.length > 1) return null;
  const saldo = saldos[0] ?? null;
  const partes = filas.filter(esParte);
  const guardada = leerDescontado(saldo?.meta_ref);
  let porDescontar: number | null = null;
  let lista = guardada ? copia(guardada) : vacio();
  if (saldo && guardada) {
    // `completarPendientes`: las partes que llegaron de otro teléfono y las que constan devueltas y ya no están.
    let falta = 0;
    let cambia = false;
    for (const p of partes) {
      const marca = leerMarca(p.meta_ref);
      if (marca?.cuenta !== cuenta || p.currency_code !== saldo.currency_code || lista.partes.get(marca.clave) === marca.centavos) continue;
      falta += marca.centavos - (lista.partes.get(marca.clave) ?? 0);
      lista.partes.set(marca.clave, marca.centavos);
      cambia = true;
    }
    const vivas = new Set(partes.map((p) => identidad(p, cuenta).clave));
    for (const clave of lista.devueltas) {
      const antes = lista.partes.get(clave);
      if (vivas.has(clave) || antes === undefined) continue;
      falta -= antes;
      lista.partes.delete(clave);
      cambia = true;
    }
    if (cambia) porDescontar = falta;
  }
  // Las partes de antes también cuentan; una de esta cuenta que siga sin descontar, no.
  for (const p of partes) {
    if (guardada && leerMarca(p.meta_ref)?.cuenta === cuenta) continue;
    const { clave, centavos } = identidad(p, cuenta);
    lista = copia(lista);
    lista.partes.set(clave, centavos);
  }
  return { saldo, partes, centavos: (saldo ? importe(saldo) : 0) + (porDescontar ?? 0), lista, porDescontar };
}

// ─── Cuánto y cómo queda ───────────────────────────────────────────────────────────────────────────────────────

/** Lo que se puede pasar: lo que debe el saldo inicial y lo que ya tiene la parte que se edita. Con su signo; en unidades. */
export const disponible = (saldoInicial: number, parteActual = 0): number => Math.max(0, -(centimos(saldoInicial) + centimos(parteActual))) / 100;

/** Cómo queda al dejar `monto` en cuotas: la suma no cambia, al céntimo. */
export function reparto(saldoInicial: number, parteActual: number, monto: number): { saldoInicial: number; parte: number } {
  const parte = -Math.abs(centimos(monto));
  return { saldoInicial: (centimos(saldoInicial) + centimos(parteActual) - parte) / 100, parte: parte / 100 };
}

export type Problema = "monto" | "pasa" | "cuotas";
export function problema(monto: number, cuotas: number, puede: number): Problema | null {
  if (!Number.isFinite(monto) || centimos(monto) <= 0) return "monto";
  if (centimos(monto) > centimos(puede)) return "pasa";
  return Number.isInteger(cuotas) && cuotas >= 1 && cuotas <= CUOTAS_QUE_QUEDAN_MAX ? null : "cuotas";
}

/** La cuota de cada mes, sin intereses; y al revés, el monto que dan `cuotas` de esa cuota. */
export const cuotaDe = (monto: number, cuotas: number): number => plan(monto, 0, cuotas)?.cuota ?? 0;
export const montoDeCuota = (cuota: number, cuotas: number): number => (cuota > 0 && cuotas > 0 ? (centimos(cuota) * cuotas) / 100 : 0);

/**
 * Las fechas de la próxima cuota: el pago abierto de la tarjeta (el primero que no pasó, hoy incluido) y los once siguientes.
 * Vacío sin día de pago: la fecha se elige a mano.
 */
export function proximasCuotas(dias: DiasTarjeta, hoy: Day): Day[] {
  const pago = diaValido(dias.pago);
  if (pago === null) return [];
  // Se paga una vez al mes, así que el corte no lo cambia: el pago del corte ya cerrado es el próximo día de pago.
  const primera: Day = `${(pago >= Number(hoy.slice(8)) ? hoy : addMonths(hoy, 1)).slice(0, 7)}-${String(pago).padStart(2, "0")}`;
  return Array.from({ length: CUANTAS_PROXIMAS }, (_, i) => fechaDeCuota(i + 1, primera));
}
