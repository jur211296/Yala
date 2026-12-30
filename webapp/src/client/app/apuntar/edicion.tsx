/**
 * Lo que la hoja de editar tiene de más (YAL-849): el detalle del registro, con el que se sabe qué se puede cambiar, y el
 * control de la necesidad, como en el editor de la app.
 */
import { useEffect, useState } from "react";
import type { DetalleRegistro } from "../../../worker/lecturas/registros";
import { texts } from "../../i18n";
import { getJson, type Necesidad, type PaginaRegistros } from "../api";

const t = texts();

/** El detalle de un registro que ya existe. `fallo`: no llegó; se puede volver a pedir. */
export function useDetalleParaEditar(id: string | null): { detalle: DetalleRegistro | null; fallo: boolean; reintentar: () => void } {
  const [leido, setLeido] = useState<{ id: string; detalle: DetalleRegistro | null } | null>(null);
  const [intento, setIntento] = useState(0);
  useEffect(() => {
    if (!id) return;
    let vigente = true;
    setLeido(null);
    getJson<PaginaRegistros>(`/api/registros?${new URLSearchParams({ id, detalle: "1" }).toString()}`).then(
      (r) => vigente && setLeido({ id, detalle: r.detalle ?? null }),
      () => vigente && setLeido({ id, detalle: null }),
    );
    return () => {
      vigente = false;
    };
  }, [id, intento]);
  const suyo = leido?.id === id ? leido : null;
  return { detalle: suyo?.detalle ?? null, fallo: suyo !== null && suyo.detalle === null, reintentar: () => setIntento((n) => n + 1) };
}

export const COLOR_NECESIDAD: Record<Necesidad, string> = { esencial: "#F59E0B", prioritaria: "#8B5CF6", opcional: "#FB7185", sin_clasificacion: "#8E8E93" };
const NECESIDADES = Object.keys(COLOR_NECESIDAD) as Necesidad[];
export const esNecesidad = (v: unknown): v is Necesidad => typeof v === "string" && v in COLOR_NECESIDAD;

/** Las cuatro necesidades. Elegir la que ya trae la categoría quita la puesta a mano (`null`). */
export function SelectorNecesidad({ valor, deCategoria, nombre, onCambio }: { valor: string | null; deCategoria: Necesidad; nombre: string; onCambio: (v: string | null) => void }) {
  const puesta = esNecesidad(valor) ? valor : deCategoria;
  return (
    <div className="nr-sug" role="group" aria-label={nombre}>
      {NECESIDADES.map((n) => (
        <button key={n} type="button" className="nr-chip nr-nec" aria-pressed={puesta === n} style={{ ["--dot" as string]: COLOR_NECESIDAD[n] }} onClick={() => onCambio(n === deCategoria ? null : n)}>
          {t.app.necesidades[n] ?? n}
        </button>
      ))}
    </div>
  );
}
