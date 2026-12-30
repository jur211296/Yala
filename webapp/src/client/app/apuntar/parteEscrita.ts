/** «Mi parte», sin pantalla: leer lo escrito y decir de dónde sale. */
import { calcularParte, type Parte, type TipoDeParte } from "../../../worker/miParte";
import { localeNumeros } from "../../i18n";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { moneyCompleto } from "../format";
import { importeDeLaCuenta } from "../importe";

/** «Tu parte de S/ 120.00 · ÷ 3 personas» (`SplitSummaryLogic.chipText`). */
export function textoDeParte(p: Parte, divisa: string): string {
  const total = moneyCompleto(p.total, divisa);
  if (p.tipo === "equal") return tv.parteIguales(total, p.valor);
  if (p.tipo === "percentage") return tv.partePorcentaje(total, new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 2 }).format(p.valor));
  if (p.tipo === "shares") return tv.partePartes(total, p.valor, p.de ?? 0);
  return tv.parteExacta(total);
}

const entero = (s: string) => (/^\d{1,6}$/.test(s.trim()) ? Number(s) : Number.NaN);

/** Los datos escritos, o `null` si aún no dan una parte. */
export function parteEscrita(tipo: TipoDeParte, total: string, valor: string, de: string): Parte | null {
  const conDecimales = (s: string) => importeDeLaCuenta(s) ?? Number.NaN;
  const p: Parte = {
    tipo,
    total: conDecimales(total),
    valor: tipo === "equal" || tipo === "shares" ? entero(valor) : conDecimales(valor),
    de: tipo === "shares" ? entero(de) : null,
  };
  return calcularParte(p) === null ? null : p;
}
