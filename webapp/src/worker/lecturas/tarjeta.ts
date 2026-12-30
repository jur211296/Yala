/**
 * El estado de cuenta de una tarjeta de crédito: el ciclo, lo que pagas en el corte, lo gastado desde entonces, lo que está
 * en cuotas y cuánto de la línea usas. Aquí no se lee nada: todo entra por parámetro (`cuentas.ts` lo trae).
 *
 * Port de `CreditCardStatementLogic` y de `HojaCuentaTarjetaLogica.usoDeLinea` (`Yala/App/`), con los casos de sus tests en
 * `test/cuentas.test.ts`. Falta a propósito lo que solo hace el iPhone: los avisos antes de pagar.
 *
 * Las fechas son días en la zona de la persona, así que un movimiento de la medianoche del día siguiente al corte cae en un
 * solo lado. Se suma en diezmilésimas enteras: es lo que guarda la nube, y una divisa de tres decimales no se recorta.
 */
import { addDays, addMonths, type Day } from "../../../../shared-core/src/logic/dates";
import { capitalFacturado, centimos, type Compra, type Terminos } from "./cuotasCalculo";

// ─── El ciclo ──────────────────────────────────────────────────────────────────────────────────────────────────

export interface Ciclo {
  /** El último corte: el día de corte más reciente que no está en el futuro. Lo de ese día entra. */
  corte: Day;
  /** Cuándo se paga lo de ese corte: el primer día de pago posterior a él. */
  pago: Day;
  siguiente: Day;
}

const valido = (d: number | null): d is number => d !== null && Number.isInteger(d) && d >= 1 && d <= 28;
const dia = (mes: Day, d: number): Day => `${mes.slice(0, 7)}-${String(d).padStart(2, "0")}`;

/** El ciclo de hoy, o `null` si la tarjeta no tiene los dos días (del 1 al 28, como en la app). */
export function cicloDe(corte: number | null, pago: number | null, hoy: Day): Ciclo | null {
  if (!valido(corte) || !valido(pago)) return null;
  const mes = Number(hoy.slice(8)) >= corte ? addMonths(hoy, 0) : addMonths(hoy, -1);
  const otro = addMonths(mes, 1);
  return { corte: dia(mes, corte), pago: dia(pago > corte ? mes : otro, pago), siguiente: dia(otro, corte) };
}

// ─── Lo que debes ──────────────────────────────────────────────────────────────────────────────────────────────

/** Un movimiento de una divisa de la tarjeta. */
export interface Asiento {
  /** `null`: sin fecha que leer. Cuenta como de antes del corte, igual que en el saldo. */
  dia: Day | null;
  importe: number;
  /** Saldo inicial o ajuste: cuenta en el saldo, no como pago. Una transferencia no lo es: es como se paga una tarjeta. */
  ajuste: boolean;
  /** Una compra en cuotas, que el banco cobra por partes. */
  cuotas?: Terminos | null;
  /** Solo en el saldo inicial y en lo pasado a cuotas de él: qué día se apuntó la tarjeta en Yala. */
  apuntada?: Day | null;
}

/**
 * Si entra en la deuda del corte (`CreditCardStatementLogic.Entry.isInStatement`). Un movimiento entra por su fecha. El saldo
 * inicial de una tarjeta apuntada después del corte también, mientras el pago de ese corte siga abierto, su mismo día
 * incluido: esa deuda ya venía en el estado de cuenta del banco. Con el pago ya pasado no: saldría «Venció» en una tarjeta
 * recién creada.
 */
function entraEnElCorte(a: Asiento, ciclo: Ciclo): boolean {
  if (a.dia === null || a.dia <= ciclo.corte) return true;
  if (!a.apuntada) return false;
  return (a.dia > a.apuntada ? a.dia : a.apuntada) <= ciclo.pago;
}

export interface EstadoDeCuenta {
  /** Lo que se debía al cerrar el corte y lo que entró desde entonces. */
  deuda_al_corte: number;
  pagado: number;
  deuda: number;
  /** «Pagas en el corte»: lo que falta de ese corte. */
  facturado: number;
  /** «Próximo corte»: solo lo gastado desde el corte. */
  proximo_corte: number;
  /** «En cuotas»: lo que las cuotas aún no cobran. Los tres suman `deuda`. */
  en_cuotas: number;
}

const entero = (v: number) => Math.round(v * 10_000);
/** Tres decimales, los de la divisa que más tiene. */
const importe = (v: number) => Math.round(v / 10) / 1000;

/** El capital que una compra aún no cobra, pasado el pago de ese mes (las cuotas adelantadas ya se cobraron). */
function porFacturar(t: Terminos, pago: Day): number {
  return Math.max(0, centimos(t.monto) - centimos(capitalFacturado(t, pago))) * 100;
}

export function estadoDeCuenta(asientos: readonly Asiento[], ciclo: Ciclo, hoy: Day): EstadoDeCuenta {
  let alCorte = 0;
  let total = 0;
  let pagado = 0;
  // De lo que se debía al corte, lo que las cuotas aún no cobran; lo que no cobran ni en el siguiente; y la cuota de ese.
  let aplazado = 0;
  let despues = 0;
  let cuotaSiguiente = 0;
  const pagoSiguiente = addMonths(ciclo.pago, 1);
  for (const a of asientos) {
    if (a.dia !== null && a.dia > hoy) continue;
    const v = entero(a.importe);
    const enElCorte = entraEnElCorte(a, ciclo);
    total += v;
    if (enElCorte) alCorte += v;
    else if (v > 0 && !a.ajuste) pagado += v;
    if (a.cuotas && a.importe < 0) {
      const trasEste = porFacturar(a.cuotas, ciclo.pago);
      const trasSiguiente = porFacturar(a.cuotas, pagoSiguiente);
      if (enElCorte) aplazado += trasEste;
      despues += trasSiguiente;
      cuotaSiguiente += Math.max(0, trasEste - trasSiguiente);
    }
  }
  const deudaAlCorte = Math.max(0, -alCorte);
  const deuda = Math.max(0, -total);
  const facturado = Math.min(deuda, Math.max(0, deudaAlCorte - aplazado - pagado));
  const porVenir = Math.min(Math.max(0, deuda - facturado), despues);
  const sinFacturar = Math.max(0, deuda - facturado - porVenir);
  // Un pago de más baja primero lo gastado desde el corte: la cuota siguiente se queda con lo que quepa.
  const siguiente = Math.min(sinFacturar, cuotaSiguiente);
  return {
    deuda_al_corte: importe(deudaAlCorte),
    pagado: importe(pagado),
    deuda: importe(deuda),
    facturado: importe(facturado),
    proximo_corte: importe(sinFacturar - siguiente),
    en_cuotas: importe(siguiente + porVenir),
  };
}

/** Qué se dice de lo facturado. Basta con que una divisa tenga algo por pagar. */
export function estadoDelPago(facturado: readonly number[], ciclo: Ciclo, hoy: Day): "por_pagar" | "vencido" | "nada" {
  if (!facturado.some((v) => v > 0)) return "nada";
  return ciclo.pago >= hoy ? "por_pagar" : "vencido";
}

// ─── La línea de crédito ───────────────────────────────────────────────────────────────────────────────────────

export interface UsoDeLinea {
  divisa: string;
  limite: number;
  usado: number;
  /** Nunca negativo. */
  disponible: number;
  /** Las divisas que hubo que convertir a la del límite. */
  convertidas: string[];
}

/**
 * Cuánto de la línea usas, en la divisa del límite. Lo que está en cuotas también la ocupa. Un saldo a favor en una divisa
 * no descuenta de otra. `null`: sin límite, o sin un tipo de cambio de verdad (`convertir` devuelve `null`).
 */
export function usoDeLinea(deudas: readonly { divisa: string; importe: number }[], limite: number | null, divisa: string, convertir: (importe: number, desde: string) => number | null): UsoDeLinea | null {
  if (limite === null || !Number.isFinite(limite) || limite <= 0 || deudas.length === 0) return null;
  let usado = 0;
  const convertidas: string[] = [];
  for (const d of deudas) {
    if (d.importe <= 0) continue;
    if (d.divisa === divisa) {
      usado += d.importe;
      continue;
    }
    const v = convertir(d.importe, d.divisa);
    if (v === null || !Number.isFinite(v) || v < 0) return null;
    usado += v;
    if (!convertidas.includes(d.divisa)) convertidas.push(d.divisa);
  }
  usado = Math.round(usado * 100) / 100;
  return { divisa, limite, usado, disponible: Math.max(0, Math.round((limite - usado) * 100) / 100), convertidas };
}

// ─── Lo que ve la página ───────────────────────────────────────────────────────────────────────────────────────

export type Tarjeta =
  | {
      tipo: "estado";
      ciclo: Ciclo;
      pago: ReturnType<typeof estadoDelPago>;
      /** Una por divisa: el banco las factura por separado y no se suman. */
      lineas: ({ divisa: string } & EstadoDeCuenta)[];
      uso: UsoDeLinea | null;
      /** Las que siguen en curso, la más reciente primero. */
      cuotas: Compra[];
      /** «Este corte bajan»: lo que esas cuotas suman al pago abierto, por divisa. */
      cuotas_corte: { divisa: string; importe: number }[];
    }
  /** Le faltan los días de corte y de pago, que se ponen en el iPhone. El uso de la línea no los necesita. */
  | { tipo: "sin_fechas"; uso: UsoDeLinea | null }
  /** No se pudo leer: sin las cuotas o sin los días, la cifra saldría mal. */
  | { tipo: "fallo" };
