/**
 * El total de los pagos de un día, en su cabecera (PAGO-39): una cifra por divisa, sin convertir, para que diga lo mismo que las filas
 * de debajo. Es `ScheduledPaymentCalendarLogic.dayTotals` de la app.
 */
import type { FechaDePago } from "../../../worker/lecturas/pagos";
import { moneyCompleto } from "../format";

export function totalDelDia(fechas: readonly Pick<FechaDePago, "importe" | "divisa" | "pagado_con" | "estimado">[]): string {
  const total = new Map<string, { v: number; aprox: boolean }>();
  for (const f of fechas) {
    const { importe, divisa } = f.pagado_con ?? f;
    const x = total.get(divisa) ?? { v: 0, aprox: false };
    total.set(divisa, { v: x.v + Math.abs(importe), aprox: x.aprox || f.estimado });
  }
  return [...total].map(([divisa, x]) => `${x.aprox ? "≈ " : ""}${moneyCompleto(x.v, divisa)}`).join(" + ");
}
