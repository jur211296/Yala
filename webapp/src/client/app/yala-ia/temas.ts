/**
 * «Temas de conversación» (YAL-861, BAN-45), con la regla de la app (`ChatTopicAreasLogic`): Gastos y Apuntar siempre;
 * Presupuestos y Pagos planificados, si la persona tiene alguno. Se arma con sus nombres y sin usar la IA.
 */
import { tYalaIa as ty } from "../../i18n/areas/yala-ia";

export interface LoQueTiene {
  /** Sus categorías de gasto del mes, de más a menos. */
  categorias: readonly string[];
  /** Las subcategorías que más apunta. */
  subcategorias: readonly string[];
  presupuestos: readonly string[];
  pagos: readonly string[];
}

export interface Tema {
  area: string;
  /** `envia`: se pregunta al tocarlo. Los de apuntar se escriben en la caja: su monto es de ejemplo. */
  ejemplos: { texto: string; envia: boolean }[];
}

export function temasDe(l: LoQueTiene): Tema[] {
  const envia = (texto: string) => ({ texto, envia: true });
  const out: Tema[] = [
    { area: ty.areaGastos, ejemplos: [envia(ty.temaMas), ...(l.categorias[0] ? [envia(ty.temaCategoria(l.categorias[0]))] : []), envia(ty.temaMesPasado)] },
  ];
  const p = l.presupuestos[0];
  if (p) out.push({ area: ty.areaPresupuestos, ejemplos: [envia(ty.temaQueda(p)), envia(l.presupuestos.length > 1 ? ty.temaPeor : ty.temaVoyBien(p))] });
  if (l.pagos[0]) out.push({ area: ty.areaPagos, ejemplos: [envia(ty.temaSemana), envia(ty.temaCuando(l.pagos[0]))] });
  const apuntar = l.subcategorias.slice(0, 2).map(ty.temaGaste);
  if (apuntar.length < 2) apuntar.push(ty.temaGasteAlgo);
  out.push({ area: ty.areaApuntar, ejemplos: apuntar.map((texto) => ({ texto, envia: false })) });
  return out;
}

/** De más a menos veces; a igual número, por nombre. */
export function masRepetidas(nombres: readonly (string | null)[]): string[] {
  const n = new Map<string, number>();
  for (const x of nombres) if (x) n.set(x, (n.get(x) ?? 0) + 1);
  return [...n].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])).map(([k]) => k);
}
