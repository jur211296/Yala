/**
 * Lo que la hoja de editar tiene de más (YAL-849): el detalle del registro, con el que se sabe qué se puede cambiar, y los
 * controles de la necesidad y de las etiquetas, como en el editor de la app.
 */
import { useEffect, useState } from "react";
import { ChevronDown, Hash, X } from "lucide-react";
import type { DetalleRegistro } from "../../../worker/lecturas/registros";
import { texts } from "../../i18n";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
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

const COLOR: Record<Necesidad, string> = { esencial: "#F59E0B", prioritaria: "#8B5CF6", opcional: "#FB7185", sin_clasificacion: "#8E8E93" };
const NECESIDADES = Object.keys(COLOR) as Necesidad[];
export const esNecesidad = (v: unknown): v is Necesidad => typeof v === "string" && v in COLOR;

/** Las cuatro necesidades. Elegir la que ya trae la categoría quita la puesta a mano (`null`). */
export function SelectorNecesidad({ valor, deCategoria, nombre, onCambio }: { valor: string | null; deCategoria: Necesidad; nombre: string; onCambio: (v: string | null) => void }) {
  const puesta = esNecesidad(valor) ? valor : deCategoria;
  return (
    <div className="nr-sug" role="group" aria-label={nombre}>
      {NECESIDADES.map((n) => (
        <button key={n} type="button" className="nr-chip nr-nec" aria-pressed={puesta === n} style={{ ["--dot" as string]: COLOR[n] }} onClick={() => onCambio(n === deCategoria ? null : n)}>
          {t.app.necesidades[n] ?? n}
        </button>
      ))}
    </div>
  );
}

/** Las etiquetas puestas, que se quitan con un toque, y las demás para añadir. `catalogo` en `null`: aún no llegaron. */
export function SelectorEtiquetas({ catalogo, elegidas, onCambio }: { catalogo: { id: string; nombre: string }[] | null; elegidas: readonly string[]; onCambio: (ids: string[]) => void }) {
  if (!catalogo) return <div className="skel" style={{ width: 140, height: 36, margin: 0 }} aria-busy="true" />;
  if (catalogo.length === 0) return <p className="nr-pista">{tv.sinEtiquetas}</p>;
  const faltan = catalogo.filter((e) => !elegidas.includes(e.id));
  return (
    <div className="nr-sug" role="group" aria-label={t.app.etiquetas}>
      {catalogo
        .filter((e) => elegidas.includes(e.id))
        .map((e) => (
          <button key={e.id} type="button" className="nr-chip" aria-pressed={true} onClick={() => onCambio(elegidas.filter((x) => x !== e.id))}>
            #{e.nombre}
            <X size={14} aria-hidden={true} focusable={false} />
          </button>
        ))}
      {faltan.length > 0 ? (
        <label className="cap-sel">
          <Hash aria-hidden={true} focusable={false} />
          <select aria-label={tv.disponibles} value="" onChange={(e) => e.target.value && onCambio([...elegidas, e.target.value])}>
            <option value="">{t.app.etiquetas}</option>
            {faltan.map((e) => (
              <option key={e.id} value={e.id}>
                {e.nombre}
              </option>
            ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
      ) : null}
    </div>
  );
}
