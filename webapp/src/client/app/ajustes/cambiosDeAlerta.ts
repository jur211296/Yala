/**
 * Qué viaja al guardar una alerta desde la web: solo lo que cambió y solo lo que su tipo deja cambiar
 * (la misma regla que la base comprueba en web_upsert_notification_item). Va aparte del componente para que la
 * prueba lo importe sin JSX.
 */
import type { Alerta, DatosAlerta } from "../api";
import { PUEDE } from "../../../worker/lecturas/alertas";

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
