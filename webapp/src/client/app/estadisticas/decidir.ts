/**
 * Qué pide «Para decidir hoy», en qué orden y cuándo se calla (EST-16). Port de `ResumenDecidirLogic`
 * (`Yala/App/Logic/ResumenOpcionB/ResumenOpcionBLogic.swift`). Pura: la página solo pinta lo que sale de aquí.
 */

/** Tres como mucho: más ya no es «decidir hoy». */
const MAXIMO = 3;
/** Desde aquí un presupuesto pide atención, y desde aquí va por delante de lo que falta pagar. */
const CERCA = 80;
const MUY_CERCA = 90;
/** Una subida menor del gasto diario no se menciona. */
const SUBIDA = 5;

export interface PresupuestoParaDecidir {
  id: string;
  nombre: string;
  gastado: number;
  limite: number;
  divisa: string;
  /** El último día de su período. */
  hasta: string;
  /** Hoy incluido; 0 si no está en curso. */
  dias_restantes: number;
  aproximado: boolean;
}

export type Accion =
  | { tipo: "pasado"; p: PresupuestoParaDecidir; exceso: number }
  /** `alDia`: `null` si ya se usó justo todo el límite. */
  | { tipo: "cerca"; p: PresupuestoParaDecidir; porcentaje: number; queda: number; alDia: number | null }
  | { tipo: "pagar"; importe: number; cuantos: number; hasta: string }
  | { tipo: "gasto_diario"; alDia: number; porcentaje: number };

export interface ParaDecidir {
  presupuestos: readonly PresupuestoParaDecidir[];
  pagar: { importe: number; cuantos: number; hasta: string };
  gastoDiario: number;
  /** Cuánto cambió el gasto diario, en %. `null` sin nada con qué comparar o sin «Mostrar variaciones». */
  variacionDiaria: number | null;
}

/** Lo que falta pagar según lo que se enseña: los pagos y las suscripciones se apagan por separado (`insightsShow…`, EST-34). */
export function loQueFaltaPagar(
  p: { pendiente: number; fechas_pendientes: number; suscripciones?: { importe: number; cuantos: number } },
  ve: { pagos: boolean; suscripciones: boolean },
): { importe: number; cuantos: number } {
  const sus = p.suscripciones ?? { importe: 0, cuantos: 0 };
  const otros = { importe: p.pendiente - sus.importe, cuantos: p.fechas_pendientes - sus.cuantos };
  const suma = (de: "importe" | "cuantos") => (ve.pagos ? otros[de] : 0) + (ve.suscripciones ? sus[de] : 0);
  return { importe: Math.round(suma("importe") * 100) / 100, cuantos: suma("cuantos") };
}

/** Lo que queda, con medio céntimo de holgura: una conversión deja «1800.004» y saldría «Te pasaste por S/ 0.00». */
const quedaDe = (p: PresupuestoParaDecidir) => (Math.abs(p.limite - p.gastado) < 0.005 ? 0 : p.limite - p.gastado);

/**
 * Por urgencia: un presupuesto pasado, uno al 90 % o más, lo que falta pagar, uno entre el 80 y el 90 %, y el gasto diario que sube.
 * Dentro de cada escalón, el más usado primero.
 */
export function accionesDeHoy(e: ParaDecidir): Accion[] {
  const uso = (p: PresupuestoParaDecidir) => (p.gastado / p.limite) * 100;
  const vivos = e.presupuestos.filter((p) => p.dias_restantes > 0 && p.limite > 0).sort((a, b) => uso(b) - uso(a));
  const pasados = vivos.filter((p) => quedaDe(p) < 0).map((p): Accion => ({ tipo: "pasado", p, exceso: -quedaDe(p) }));
  const cerca = vivos
    .filter((p) => quedaDe(p) >= 0 && uso(p) >= CERCA)
    .map((p) => ({ tipo: "cerca" as const, p, porcentaje: uso(p), queda: quedaDe(p), alDia: quedaDe(p) > 0 ? quedaDe(p) / p.dias_restantes : null }));
  const pagar: Accion[] = e.pagar.importe > 0 && e.pagar.cuantos > 0 ? [{ tipo: "pagar", ...e.pagar }] : [];
  const diario: Accion[] = e.variacionDiaria !== null && e.variacionDiaria >= SUBIDA ? [{ tipo: "gasto_diario", alDia: e.gastoDiario, porcentaje: e.variacionDiaria }] : [];
  return [...pasados, ...cerca.filter((a) => a.porcentaje >= MUY_CERCA), ...pagar, ...cerca.filter((a) => a.porcentaje < MUY_CERCA), ...diario].slice(0, MAXIMO);
}
