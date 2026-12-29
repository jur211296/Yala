/**
 * La cifra de una cuenta en el Panel y en la barra lateral. Fuera de «Solo gastos», su saldo; en «Solo gastos», lo gastado en
 * el período (`AccountCardView.isExpensesOnlyMode`). Con líneas en varias divisas, el total en la principal. Sin JSX, para probarla.
 */
import type { GrupoDeCuentas } from "../../../worker/lecturas/cuentas";

type ConCifra = Pick<GrupoDeCuentas, "saldo" | "total" | "gastado" | "total_gastado">;

/** `total`: va en la divisa principal y con «≈». `null`: en «Solo gastos» y lo gastado aún no llegó; el saldo no se enseña. */
export function cifraDeCuenta(c: ConCifra, soloGastos: boolean): { importe: number; total: boolean } | null {
  const [suya, deTodas] = soloGastos ? [c.gastado, c.total_gastado ?? null] : [c.saldo, c.total];
  if (deTodas !== null) return { importe: deTodas, total: true };
  return suya === undefined ? null : { importe: suya, total: false };
}
