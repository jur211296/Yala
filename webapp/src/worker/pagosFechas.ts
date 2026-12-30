/**
 * Qué le pasa a un pago planificado cuando se resuelve una de sus fechas desde Planificación (YAL-851). Puro: sin lecturas.
 *
 * Port de `ScheduledPaymentsViewModel.associateTransaction`, `ScheduledDraftOccurrenceLogic.retiresOnResolving`,
 * `ScheduledPaymentDraftService.processDuePayments` y `ScheduledPaymentDetailLogic.isLinkCandidate` de la app. Guardar el
 * pendiente de la Bandeja está en `bandejaPagos.ts`.
 */
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { avanzar, esOcurrencia, ocurrenciaRetenida, puntero, resuelta, saltada, tieneRegistro, type Calendario, type CambioDePago, type Enlazada, type PagoDeBandeja } from "./bandejaPagos";

const enDia = (instante: string | null, dia: Day, tz: string) => !!instante && dayInZone(instante, tz) === dia;

/**
 * Lo que la app hace al abrirse: pasa de largo las fechas ya resueltas (saltadas, pagadas ese día o después, o con su
 * registro). Quien solo usa la web no tiene ese arranque, y el pago siguiente contaría para una fecha que ya no toca. Una
 * saltada se pasa también si aún no llega; lo pagado, solo hasta hoy.
 */
export function ponerAlDia(p: PagoDeBandeja, enlazadas: Enlazada[], hoy: Day, cal: Calendario): CambioDePago {
  let actual = p;
  const cambio: CambioDePago = {};
  for (let i = 0; i < 1000 && actual.is_active !== false; i++) {
    const dia = puntero(actual, cal.tz);
    if (!dia) break;
    const pagada = dia <= hoy && ((!!actual.last_paid_date && dayInZone(actual.last_paid_date, cal.tz) >= dia) || tieneRegistro(actual, dia, enlazadas, cal));
    if (!pagada && !saltada(actual, dia, cal.tz)) break;
    const paso = avanzar(actual, cal);
    if (!paso.next_due_date && paso.is_active === undefined) break;
    Object.assign(cambio, paso);
    actual = { ...actual, ...paso };
  }
  return cambio;
}

/** «Ya lo apunté»: `registro` cubre la fecha `dia`. `enlazadas`: los registros que el pago ya tenía. */
export function alAsociar(p: PagoDeBandeja, dia: Day, registro: Enlazada, enlazadas: Enlazada[], cal: Calendario): CambioDePago {
  const proxima = puntero(p, cal.tz);
  if (!proxima) return { last_paid_date: registro.fecha };
  const atrasada = dia < proxima && esOcurrencia(p, dia, proxima, cal);
  const cubierta = saltada(p, dia, cal.tz) || enDia(p.last_paid_date, dia, cal.tz) || enlazadas.some((e) => e.id !== registro.id && enDia(e.fecha, dia, cal.tz));
  const avanza = !atrasada || cubierta;
  const ocurrencia = zonedDayStartUtc(dia, cal.tz).toISOString();
  return resuelta(p, { ocurrencia, pagado: avanza ? registro.fecha : ocurrencia, avanza }, cal);
}

/** ¿El pendiente con fecha `fecha` sobra al resolver `dia`? Solo el de ese día. `p`: el pago antes de resolverla. */
export function seRetira(p: PagoDeBandeja, fecha: string, dia: Day, cal: Calendario): boolean {
  const suya = dayInZone(fecha, cal.tz);
  if (suya === dia) return true;
  const proxima = puntero(p, cal.tz);
  const retenida = ocurrenciaRetenida(p, suya, cal);
  if (!proxima || !retenida) return false;
  const yaCubierta = retenida < proxima && (enDia(p.last_paid_date, retenida, cal.tz) || saltada(p, retenida, cal.tz));
  return (yaCubierta ? proxima : retenida) === dia;
}

/** Días a cada lado de la fecha en los que se ofrecen registros (`linkWindowDays`). */
export const VENTANA = 15;
export const ventana = (dia: Day): { desde: Day; hasta: Day } => ({ desde: addDays(dia, -VENTANA), hasta: addDays(dia, VENTANA) });

export interface Candidato {
  nota: string | null;
  subcategoria: string | null;
  cuenta: string | null;
  divisa: string;
  importe: number;
  fecha: string;
}

/** El orden de `fetchCandidateTransactions`: por nota, subcategoría, moneda, cuenta, monto parecido y lo más reciente. */
export function porParecido(p: { nombre: string; subcategoria: string | null; cuenta: string | null; divisa: string; importe: number }) {
  const llano = (s: string) => s.toLocaleLowerCase();
  const nombre = llano(p.nombre.trim());
  const puntos = (c: Candidato) => [
    nombre !== "" && llano(c.nota ?? "").includes(nombre) ? 0 : 1,
    !p.subcategoria || c.subcategoria === p.subcategoria ? 0 : 1,
    c.divisa === p.divisa ? 0 : 1,
    !p.cuenta || c.cuenta === p.cuenta ? 0 : 1,
    Math.abs(Math.abs(c.importe) - Math.abs(p.importe)),
    -Date.parse(c.fecha),
  ];
  return (a: Candidato, b: Candidato): number => {
    const [x, y] = [puntos(a), puntos(b)];
    const i = x.findIndex((v, k) => v !== y[k]);
    return i === -1 ? 0 : x[i]! - y[i]!;
  };
}
