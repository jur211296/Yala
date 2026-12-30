/**
 * El pendiente de un pago planificado que se comparte (GRU-54): el alquiler de cada mes entre tres. Se aprueba con la misma hoja que
 * en el detalle del pago (`pagos/ApuntarEnGrupo.tsx`): el gasto entero va al grupo con el reparto guardado, el pago pasa a su próxima
 * fecha y el pendiente sale de la Bandeja. En el iPhone, el mismo pendiente abre el formulario de gasto del grupo ya relleno.
 */
import { useState } from "react";
import type { Borrador } from "../../worker/lecturas/bandeja";
import type { DetalleDePago } from "../../worker/lecturas/pagos";
import { tPagos } from "../i18n/areas/pagos";
import { tPagoForm } from "../i18n/areas/pagos-formulario";
import { getJson } from "./api";
import { textoDeFallo } from "./formulario";
import { ApuntarEnGrupo } from "./pagos/ApuntarEnGrupo";

export function ApuntarPendienteDeGrupo({ b, onHecho }: { b: Borrador; onHecho: (mensaje: string, resuelto: boolean) => void }) {
  const [d, setD] = useState<DetalleDePago | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const abrir = async () => {
    setOcupado(true);
    setError(null);
    try {
      const { pago } = await getJson<{ pago: DetalleDePago | null }>(`/api/pagos/detalle?id=${encodeURIComponent(b.pago!.id)}`);
      if (pago?.compartido) setD(pago);
      else setError(tPagos.noEncontrado);
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <div className="bd-bloque">
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void abrir()}>
        {tPagoForm.apuntarEnGrupo}
      </button>
      {d ? <ApuntarEnGrupo d={d} dia={b.dia!} onCerrar={() => setD(null)} onHecho={(h) => onHecho(h.texto, true)} /> : null}
    </div>
  );
}
