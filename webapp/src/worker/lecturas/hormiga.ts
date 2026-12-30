/**
 * «Gastos hormiga»: compras pequeñas que se repiten y que, sumadas, pesan. Port de `AntExpensesCalculator`
 * (`Yala/App/Logic/Calculators/AntExpensesCalculator.swift`), la regla sin IA; los casos de sus tests están en
 * `test/estadisticas-categorias.test.ts` con los mismos números.
 *
 * - Entra un gasto de verdad: ni ingresos, ni ajustes de saldo o transferencias, ni devoluciones, ni pagos planificados.
 * - «Pequeño» es hasta la MEDIANA de los gastos del período: un importe fijo no sirve para todas las divisas.
 * - Se agrupa por la nota normalizada; sin nota, por la subcategoría. Sin ninguna de las dos no hay qué nombrar.
 * - Cuenta lo que se repite tres veces o más.
 */
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { canonicalMerchant } from "../../../../shared-core/src/logic/merchant";
import { num, round2, type TxRow } from "../../../../shared-core/src/logic/types";
import type { Hormiga } from "../../client/app/estadisticas/tipos";

/** Veces que una compra tiene que repetirse. */
export const MIN_VECES = 3;
/** Gastos mínimos para que la mediana diga algo. */
const MIN_GASTOS = 6;
/** Días que tienen que haber pasado para hablar de ritmo: un café el día 1 no lo es (`AntExpensesPaceLogic`). */
const DIAS_PARA_UN_RITMO = 3;
/** Un período de entre 28 y 31 días ya es un mes: su total no se estima. */
const COMO_UN_MES = [28, 31] as const;

export interface GastoHormiga {
  tx: Pick<TxRow, "amount" | "note" | "scheduled_payment_ref" | "balance_adjustment_type">;
  ingreso: boolean;
  subcategoria: string | null;
  /** Su magnitud en la divisa de la pantalla, y cuánto de ella salió de una tasa aproximada. */
  importe: number;
  aprox: number;
}

function grupoDe({ tx, subcategoria }: GastoHormiga): { clave: string; nombre: string; sub: string | null } | null {
  const nota = tx.note?.trim();
  const comercio = canonicalMerchant(nota);
  if (nota && comercio) return { clave: `nota:${comercio}`, nombre: nota, sub: null };
  return subcategoria ? { clave: `sub:${subcategoria.toUpperCase()}`, nombre: subcategoria, sub: subcategoria } : null;
}

/** La grafía que más se usó; a igualdad, la primera por orden alfabético. */
function masUsada(veces: Map<string, number>): string {
  return [...veces].sort(([a, x], [b, y]) => y - x || (a < b ? -1 : 1))[0]![0];
}

function mediana(v: number[]): number {
  const o = [...v].sort((a, b) => a - b);
  const m = Math.floor(o.length / 2);
  return o.length % 2 === 0 ? (o[m - 1]! + o[m]!) / 2 : o[m]!;
}

/**
 * A qué ritmo van (`AntExpensesPaceLogic.pace`): en el mes en curso (o en «Mi mes»), en cuánto cierran; en un período que no es un
 * mes, lo que sale en 30 días. `delMes`: los días del mes entero si el período es el mes que corre, o `null`.
 */
export function ritmoHormiga(total: number, dias: number, delMes: number | null): Hormiga["ritmo"] {
  if (!(total > 0) || dias < DIAS_PARA_UN_RITMO) return null;
  if (delMes !== null) return dias < delMes ? { tipo: "cierra", importe: round2((total / dias) * delMes) } : null;
  if (dias >= COMO_UN_MES[0] && dias <= COMO_UN_MES[1]) return null;
  return { tipo: "al_mes", importe: round2((total / dias) * 30) };
}

/** `dias`: los del período, los mismos del gasto medio diario. `delMes`: el de `ritmoHormiga`. */
export function gastosHormiga(gastos: readonly GastoHormiga[], dias: number, delMes: number | null = null): Hormiga | null {
  const compras = gastos.flatMap((g) => {
    const { tx } = g;
    if (g.ingreso || tx.balance_adjustment_type || tx.scheduled_payment_ref || (num(tx.amount) ?? 0) >= 0 || g.importe <= 0) return [];
    const grupo = grupoDe(g);
    return grupo ? [{ ...grupo, nota: tx.note, importe: g.importe, aprox: g.aprox }] : [];
  });
  if (compras.length < MIN_GASTOS) return null;
  const tope = mediana(compras.map((c) => c.importe));

  const grupos = new Map<string, { nombres: Map<string, number>; notas: Set<string>; sub: string | null; veces: number; total: number; aprox: number }>();
  for (const c of compras) {
    if (c.importe > tope) continue;
    const g = grupos.get(c.clave) ?? { nombres: new Map(), notas: new Set(), sub: c.sub, veces: 0, total: 0, aprox: 0 };
    g.nombres.set(c.nombre, (g.nombres.get(c.nombre) ?? 0) + 1);
    if (c.nota != null) g.notas.add(c.nota);
    g.veces += 1;
    g.total += c.importe;
    g.aprox += c.aprox;
    grupos.set(c.clave, g);
  }
  const repetidos = [...grupos].filter(([, g]) => g.veces >= MIN_VECES).sort(([a, x], [b, y]) => y.total - x.total || y.veces - x.veces || (a < b ? -1 : 1));
  if (repetidos.length === 0) return null;

  const suma = (f: "total" | "veces" | "aprox") => repetidos.reduce((s, [, g]) => s + g[f], 0);
  const total = suma("total");
  return {
    total: round2(total),
    compras: suma("veces"),
    aproximado: marksApproximate(suma("aprox"), total),
    tope: round2(tope),
    ritmo: ritmoHormiga(total, dias, delMes),
    grupos: repetidos.map(([, g]) => ({ nombre: masUsada(g.nombres), veces: g.veces, total: round2(g.total), aproximado: marksApproximate(g.aprox, g.total), notas: [...g.notas].sort(), sub: g.sub })),
  };
}
