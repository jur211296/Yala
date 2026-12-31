/**
 * La cifra grande que elige la persona (PANEL-14): cuál se enseña, con qué nombre y con qué marca. Port de `CifraGrandeLogic`: ninguna
 * cuenta nueva; el saldo y el dinero llegan calculados y «Te queda» es la resta de los ingresos y gastos que ya enseña la pantalla.
 * Sin JSX, para probarlo.
 */
import { CIFRAS, type CifraGrande } from "../../worker/lecturas/preferencias";
import type { TipoPeriodo } from "../../worker/lecturas/periodos";
import { tCifra as tc } from "../i18n/areas/cifra-grande";

export { CIFRAS, type CifraGrande };

export interface Figura {
  importe: number;
  aproximado: boolean;
}

/** Menos de medio céntimo es cero: 100,30 − (50,10 + 50,20) no es «Te pasaste por 0,00». */
export const quedaDe = (neto: number, aproximado: boolean): Figura => ({ importe: Math.abs(neto) < 0.005 ? 0 : neto, aproximado });

/** Lo que se pinta: si no te queda, el nombre ya dice «Te pasaste por» y la cifra va sin signo. */
export const pintada = (cifra: CifraGrande, f: Figura): Figura => (cifra === "queda" ? { ...f, importe: Math.abs(f.importe) } : f);

const QUEDA: Partial<Record<TipoPeriodo, string>> = { semana: tc.quedaSemana, mes: tc.quedaMes, anio: tc.quedaAnio, pasado: tc.quedoMes, anio_pasado: tc.quedoAnio };

/** El nombre con su tiempo. En el Panel, el saldo y el dinero son siempre los de hoy. Es también el de cada opción del menú. */
export function nombreDeCifra(cifra: CifraGrande, { periodo, cerrado, enElPanel = false }: { periodo?: TipoPeriodo; cerrado: boolean; enElPanel?: boolean }): string {
  const alCierre = cerrado && !enElPanel;
  if (cifra === "saldo") return alCierre ? tc.saldoAlCierre : tc.saldo;
  if (cifra === "dinero") return alCierre ? tc.dineroAlCierre : tc.dinero;
  return (periodo && QUEDA[periodo]) ?? (cerrado ? tc.quedo : tc.queda);
}

/** El de la cifra que se está enseñando: su nombre, salvo que se gastara más de lo que entró. */
export const rotuloDeCifra = (cifra: CifraGrande, valor: number, o: Parameters<typeof nombreDeCifra>[1]): string => (cifra === "queda" && valor < 0 ? tc.tePasaste : nombreDeCifra(cifra, o));

export const QUE_SUMA: Record<CifraGrande, string> = { saldo: tc.saldoSuma, dinero: tc.dineroSuma, queda: tc.quedaSuma };

/**
 * La línea chica del Panel: la otra cifra de hoy, para que el saldo nunca desaparezca. `dinero` es `null` cuando ninguna cuenta queda
 * fuera: entonces repetiría el saldo.
 */
export function lineaChica(cifra: CifraGrande, saldo: Figura, dinero: Figura | null): { nombre: string; figura: Figura } | null {
  if (cifra === "saldo") return dinero && { nombre: tc.dinero, figura: dinero };
  return cifra === "queda" || dinero ? { nombre: tc.saldo, figura: saldo } : null;
}
