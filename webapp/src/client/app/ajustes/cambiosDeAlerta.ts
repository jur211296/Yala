/**
 * Qué viaja al guardar una alerta desde la web: solo lo que cambió y solo lo que su tipo deja cambiar
 * (la misma regla que la base comprueba en web_upsert_notification_item). Va aparte del componente para que la
 * prueba lo importe sin JSX.
 */
import type { Alerta, DatosAlerta } from "../api";
import { DATOS_DE_REPORTE, PUEDE, type DatoDeReporte, type DiaDeReporte } from "../../../worker/lecturas/alertas";

/** Una alerta nueva empieza a las 12:00, como en la app (`NotificationEditorSheet.loadNotificationData`). */
export const HORA_DE_FABRICA = 12;

/** La hora que propone la app al elegir el día de un reporte (`updateTimeForDayPreference`). */
export const horaDelDia = (dia: DiaDeReporte): string => ({ monday: "07:00", sunday: "21:00", firstDay: "09:00", lastDay: "20:00" })[dia];

/** Con «Solo gastos», sin saldo ni ingresos (`availableDataTypes`). */
export const datosDelReporte = (soloGastos: boolean): readonly DatoDeReporte[] => (soloGastos ? DATOS_DE_REPORTE.filter((d) => d !== "income" && d !== "balance") : DATOS_DE_REPORTE);

export function cambiosDeAlerta(antes: Alerta | null, ahora: Required<Omit<DatosAlerta, "id" | "orden">>): DatosAlerta {
  const tipo = antes?.tipo ?? "custom";
  const d: DatosAlerta = antes ? { id: antes.id } : {};
  if (PUEDE.nombre(tipo) && (!antes || ahora.nombre !== antes.nombre)) d.nombre = ahora.nombre;
  if (PUEDE.texto(tipo) && (!antes || ahora.texto !== antes.texto)) d.texto = ahora.texto;
  if (PUEDE.hora(tipo) && (!antes || ahora.hora !== antes.hora)) d.hora = ahora.hora;
  if (PUEDE.hora(tipo) && (!antes || ahora.minuto !== antes.minuto)) d.minuto = ahora.minuto;
  if (antes && ahora.activa !== antes.activa) d.activa = ahora.activa;
  if (PUEDE.icono(tipo) && (!antes || ahora.icono !== antes.icono)) d.icono = ahora.icono;
  if (PUEDE.icono(tipo) && (!antes || ahora.color.toUpperCase() !== antes.color.toUpperCase())) d.color = ahora.color;
  if (PUEDE.dias(tipo) && JSON.stringify(ahora.dias) !== JSON.stringify(antes?.dias ?? null)) d.dias = ahora.dias;
  if (PUEDE.reporte(tipo) && (ahora.reporte.dato !== antes?.reporte?.dato || ahora.reporte.dia !== antes?.reporte?.dia)) d.reporte = ahora.reporte;
  return d;
}
