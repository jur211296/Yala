/** Las subcategorías que Yala usa para sus propios movimientos (`Subcategory.isAnySystem` de la app). */
import { NOMBRES_TRANSFERENCIA } from "./escrituraMovimientos";

/** `Subcategory.balanceAdjustmentNames`: con ellos la app reconoce una subcategoría de ajustes que ella misma sembró. */
export const NOMBRES_AJUSTE: ReadonlySet<string> = new Set([
  "Ajustes de saldo", "Balance adjustments", "Balance adjustment", "Saldoanpassungen", "Saldoanpassung",
  "Ajustements de solde", "Ajustement de solde", "Rettifiche del saldo", "Aggiustamento saldo", "Ajuste de saldo",
  "Saldo-aanpassing", "Korekta salda", "残高調整", "余额调整",
]);

/** ¿Es de sistema? `Subcategory.isAnySystem`, con la misma regla que `web_category_system_sub`. */
export const deSistema = (s: { name: string | null; is_system?: boolean | null; is_default_seed?: boolean | null }): boolean =>
  s.is_system === true || (s.is_default_seed === true && (NOMBRES_AJUSTE.has(s.name ?? "") || NOMBRES_TRANSFERENCIA.has(s.name ?? "")));
