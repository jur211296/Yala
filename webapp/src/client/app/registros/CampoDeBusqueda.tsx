/** En qué campo se busca: los chips de Buscar de la app (`GlobalSearchView.filterChipsBar`), en ⌘K y en Registros. */
import { tFiltros as tf } from "../../i18n/areas/registros-filtros";
import type { CampoDeBusqueda } from "../../../worker/lecturas/registros";
import { CAMPOS } from "../buscarEnCampo";
import "../registros-filtros.css";

export function ChipsDeCampo({ campo, onChange }: { campo: CampoDeBusqueda | undefined; onChange: (c: CampoDeBusqueda | undefined) => void }) {
  return (
    <div className="campos" role="group" aria-label={tf.dondeBuscar}>
      {CAMPOS.map((c) => {
        const suyo = c === "todo" ? undefined : c;
        return (
          <button key={c} type="button" className="campo" aria-pressed={campo === suyo} onClick={() => onChange(suyo)}>
            {tf.campos[c]}
          </button>
        );
      })}
    </div>
  );
}
