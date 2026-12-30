import type { PropuestaDePago } from "../../../worker/lecturas/repetidosTipos";

/** El formulario del pago con lo que ya se sabe; los avisos, los de fábrica. */
export function borradorDePropuesta(p: PropuestaDePago) {
  return {
    nombre: p.nombre,
    monto: Number.isInteger(p.importe) ? String(p.importe) : p.importe.toFixed(2),
    divisa: p.divisa,
    cuenta: p.cuenta ?? "",
    subcategoria: p.subcategoria ?? "",
    fecha: p.proxima,
    ...(p.cadencia.tipo === "mensual" ? { frecuencia: "monthly" as const, dia_del_mes: p.cadencia.dia } : { frecuencia: "weekly" as const, dias_semana: [p.cadencia.dia] }),
    suscripcion: p.suscripcion,
    variable: p.variable,
  };
}
