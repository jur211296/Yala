/**
 * «Apuntar en el grupo» en el detalle de un pago que se comparte (PAGO-24): el gasto entero va al grupo con el reparto guardado y el
 * pago pasa a su próxima fecha. En el iPhone es su pendiente en la Bandeja. Si el monto cambia cada vez, aquí se corrige.
 */
import { useId, useRef, useState } from "react";
import { X } from "lucide-react";
import type { DetalleDePago } from "../../../worker/lecturas/pagos";
import { texts } from "../../i18n";
import { tCuentas } from "../../i18n/areas/cuentas";
import { tPagoForm as tl } from "../../i18n/areas/pagos-formulario";
import { tPagos as tp } from "../../i18n/areas/pagos";
import { apuntarEnGrupo } from "../api";
import { Campo, Campos, numeroDe, textoDeFallo } from "../formulario";
import { moneyCompleto, named } from "../format";
import { Hoja } from "../Hoja";
import { escribirDireccion } from "../navegacion";
import type { Hecho } from "../PagoFechas";
import { fechaLarga } from "../PagosCalendario";

const t = texts();
const tcf = tCuentas.form;

export function ApuntarEnGrupo({ d, dia, onCerrar, onHecho }: { d: DetalleDePago; dia: string; onCerrar: () => void; onHecho: (h: Hecho) => void }) {
  const total = d.compartido!.total;
  const [monto, setMonto] = useState(total.toFixed(2));
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const montoRef = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  // Con montos exactos por persona, otro total no cuadra: se cambia en el pago.
  const cambia = d.estimado === true && d.compartido!.tipo !== "exact";
  const n = cambia ? numeroDe(monto) : total;
  const apuntar = async () => {
    if (ocupado) return;
    if (n === null || n <= 0) {
      setError(tp.form.errores.monto);
      montoRef.current?.focus();
      return;
    }
    setOcupado(true);
    setError(null);
    try {
      const r = await apuntarEnGrupo(d.id, dia, n === total ? undefined : n);
      onHecho({ texto: tl.apuntado, ver: { texto: tl.verGrupo, url: escribirDireccion({ sec: "grupos", id: r.grupo }, "panel") } });
    } catch (err) {
      setError(textoDeFallo(err, { personas: tl.personasFuera, reparto: tl.eligeDivision, total: tp.form.errores.monto }));
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void apuntar()} inicial={cambia ? montoRef : undefined}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tl.apuntarEnGrupo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        <p className="pag-que">
          <b>{named(d.nombre)}</b>
          <span>{fechaLarga(dia)}</span>
        </p>
        {cambia ? (
          <Campos>
            <Campo etiqueta={`${tl.cuantoCosto} (${d.divisa})`} htmlFor={`${uid}-m`}>
              <input id={`${uid}-m`} ref={montoRef} inputMode="decimal" value={monto} placeholder="0.00" autoComplete="off" onChange={(e) => setMonto(e.target.value)} onFocus={(e) => e.target.select()} />
            </Campo>
          </Campos>
        ) : null}
        <p className="fm-nota">{tl.apuntarNota(moneyCompleto(n ?? total, d.divisa))}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tcf.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? tcf.guardando : tl.apuntarEnGrupo}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
