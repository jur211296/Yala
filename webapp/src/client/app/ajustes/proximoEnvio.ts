/**
 * Cuándo llega el próximo resumen semanal o mensual y qué días cuenta (EST-75). Port de `ReportUpcomingLogic` y de los tramos de
 * `ReportNotificationService.getIntervalForReportType`; la frase es la del editor de la app (`L10n.UXL11D.upcomingLine`). El aviso
 * lo manda el iPhone: la hora y el día se cuentan aquí con la zona de este navegador.
 */
import { locale } from "../../i18n";
import { tCorreo } from "../../i18n/areas/correoAlertas";
import type { Alerta } from "../api";

type Reporte = NonNullable<Alerta["reporte"]>;

export interface Envio {
  cuando: Date;
  /** El primer y el último día que cuenta. */
  desde: Date;
  hasta: Date;
}

const masDias = (d: Date, n: number) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);

/** `null` para los demás avisos: el diario ya dice a qué hora llega y de qué día habla. */
export function proximoEnvio(tipo: Alerta["tipo"], dia: Reporte["dia"], hora: number, minuto: number, ahora: Date): Envio | null {
  if (tipo !== "weeklyReport" && tipo !== "monthlyReport") return null;
  const toca = (d: Date) => {
    if (tipo === "weeklyReport") return d.getDay() === (dia === "sunday" ? 0 : 1);
    return dia === "firstDay" ? d.getDate() === 1 : masDias(d, 1).getDate() === 1;
  };
  // Si hoy es el día y la hora aún no llegó, es hoy. El mes más largo tiene 31 días.
  for (let i = 0; i <= 32; i++) {
    const d = masDias(ahora, i);
    const cuando = new Date(d.getFullYear(), d.getMonth(), d.getDate(), hora, minuto);
    if (cuando < ahora || !toca(d)) continue;
    // El lunes cuenta la semana que acaba de cerrar; el domingo, hoy y los seis días anteriores.
    if (tipo === "weeklyReport") return dia === "sunday" ? { cuando, desde: masDias(d, -6), hasta: d } : { cuando, desde: masDias(d, -7), hasta: masDias(d, -1) };
    // El día 1 cuenta el mes anterior; el último día, el mes que se cierra.
    return dia === "firstDay" ? { cuando, desde: new Date(d.getFullYear(), d.getMonth() - 1, 1), hasta: masDias(d, -1) } : { cuando, desde: new Date(d.getFullYear(), d.getMonth(), 1), hasta: d };
  }
  return null;
}

/** «El lunes a las 9:00, con lo que gastaste del lunes 6 al domingo 12». */
export function fraseDelEnvio(tipo: Alerta["tipo"], { dato, dia }: Reporte, hora: number, minuto: number, ahora = new Date()): string | null {
  const e = proximoEnvio(tipo, dia, hora, minuto, ahora);
  if (!e) return null;
  const f = (d: Date, forma: Intl.DateTimeFormatOptions) => {
    const x = new Intl.DateTimeFormat(locale(), forma).format(d);
    // Dentro de una frase, los días y los meses van en minúscula en estos idiomas.
    return /^(es|pt|fr|it|nl|pl)/.test(locale()) ? x.toLocaleLowerCase(locale()) : x;
  };
  const aLas = new Intl.DateTimeFormat(locale(), { timeStyle: "short" }).format(e.cuando);
  const { semana, mes } = tCorreo.alertas.proximo;
  if (tipo === "monthlyReport") return mes[dato](f(e.cuando, { day: "numeric", month: "long" }), aLas, f(e.desde, { month: "long" }));
  const conDia = (d: Date) => f(d, { weekday: "long", day: "numeric" });
  const elDia = f(e.cuando, { weekday: "long" });
  return dato === "balance" ? semana.balance(elDia, aLas, conDia(e.hasta)) : semana[dato](elDia, aLas, conDia(e.desde), conDia(e.hasta));
}
