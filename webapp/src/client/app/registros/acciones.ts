/**
 * Qué se puede hacer con un registro desde su menú y su detalle (YAL-850): `RecordContextActionLogic` y
 * `RecurringFromRecordLogic.offersMakeRecurring` de la app. Lo de un grupo lo manda el grupo: ni se duplica, ni se repite, ni se
 * borra aquí. Sin JSX, para probarlo sin navegador.
 */
import type { DetalleRegistro as Extra } from "../../../worker/lecturas/registros";
import type { Movimiento } from "../api";

export interface Acciones {
  editar: boolean;
  duplicar: boolean;
  recurrente: boolean;
  categoria: boolean;
  /** Pasar a cuotas: el gasto, o una parte del saldo inicial de la tarjeta (YAL-916). */
  cuotas?: "compra" | "saldo";
  /** `grupo`: sale apagado, con el porqué. */
  eliminar: "si" | "grupo";
}

type Fila = Pick<Movimiento, "tipo" | "gasto_de_grupo" | "devolucion">;

/**
 * `extra` en `null`: el detalle aún no llegó. Un gasto o un ingreso tuyo ya se sabe qué admite (salvo si es de un recurrente); lo
 * demás depende del detalle: `null`.
 */
export function accionesDe(m: Fila, extra: (Pick<Extra, "edicion" | "pago_planificado"> & Partial<Pick<Extra, "a_cuotas">>) | null): Acciones | null {
  const propio = m.tipo === "gasto" || m.tipo === "ingreso";
  if (!extra) return propio && !m.gasto_de_grupo ? { editar: true, duplicar: true, recurrente: false, categoria: !m.devolucion, eliminar: "si" } : null;
  const { clase, receta } = extra.edicion;
  const deGrupo = clase === "pagado" || clase === "parte" || clase === "nada";
  return {
    editar: clase !== "nada",
    // Un ajuste de saldo no se duplica: la copia tendría que ser un gasto o un ingreso con otra categoría.
    duplicar: clase === "todo" || clase === "transferencia",
    // Una devolución no se repite, y su categoría es la de su gasto.
    recurrente: clase === "todo" && !extra.pago_planificado && !m.devolucion,
    categoria: !m.devolucion && !receta && (clase === "todo" || clase === "pagado" || clase === "parte"),
    ...(extra.a_cuotas ? { cuotas: extra.a_cuotas.que } : {}),
    eliminar: deGrupo ? "grupo" : "si",
  };
}
