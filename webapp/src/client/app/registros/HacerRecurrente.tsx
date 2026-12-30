/**
 * «Hacer recurrente» un registro (`RecurringFromRecordSheet` de la app): si ya hay un pago planificado parecido, primero se ofrece
 * vincularlo; si no, o si la persona prefiere otro, el formulario de siempre con lo del registro ya puesto. En los dos casos el
 * registro queda como un pago del recurrente y no se crea ningún gasto más.
 */
import { useEffect, useState } from "react";
import { X } from "lucide-react";
import { texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tAcciones as ta } from "../../i18n/areas/registros-acciones";
import { motivoDeEscritura, verRecurrente, vincularAPago, type Movimiento, type ParaRecurrente } from "../api";
import { dayLabel, moneyCompleto } from "../format";
import { Hoja } from "../Hoja";
import { HojaFormPago } from "../PagoDetalle";
import "./acciones.css";

const t = texts();
const fallo = (err: unknown) => (tApuntar.noGuardado as Record<string, string>)[motivoDeEscritura(err)] ?? tApuntar.noGuardado.otro;

export function HacerRecurrente({ m, onClose, onHecho }: { m: Pick<Movimiento, "id">; onClose: () => void; onHecho: (aviso: string) => void }) {
  const [d, setD] = useState<ParaRecurrente | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [intento, setIntento] = useState(0);
  const [otro, setOtro] = useState(false);
  const [guardando, setGuardando] = useState(false);
  useEffect(() => {
    let vigente = true;
    setError(null);
    verRecurrente(m.id).then(
      (r) => vigente && setD(r),
      (err: unknown) => vigente && setError(fallo(err)),
    );
    return () => {
      vigente = false;
    };
  }, [m.id, intento]);

  if (d && (otro || !d.parecido)) {
    return <HojaFormPago id={null} divisa={d.registro.divisa} desde={{ registro: m.id, inicial: d.registro }} onCerrar={onClose} onGuardado={() => onHecho(ta.recurrenteCreado)} />;
  }
  const p = d?.parecido;
  const vincular = async () => {
    if (!p || guardando) return;
    setGuardando(true);
    setError(null);
    try {
      await vincularAPago(m.id, p.id);
      onHecho(ta.vinculado(p.nombre));
    } catch (err) {
      setError(fallo(err));
      setGuardando(false);
    }
  };
  return (
    <Hoja className="acc-hoja" etiquetadaPor="rec-t" onClose={onClose}>
      <div className="det-h">
        <h2 id="rec-t">{ta.hacerRecurrente}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {p ? (
        <>
          <h3>{ta.yaTienes}</h3>
          <p className="acc-texto">{ta.yaTienesTexto}</p>
          <div className="acc-pago">
            <span className="fila-t">
              <b>{p.nombre}</b>
              {p.proxima ? <span>{ta.proximoCobro(dayLabel(p.proxima))}</span> : null}
            </span>
            <b className="nr-tapa">{moneyCompleto(p.monto, p.divisa)}</b>
          </div>
        </>
      ) : error ? null : (
        <div aria-busy="true">
          <div className="skel" style={{ width: "60%" }} />
          <div className="skel" />
        </div>
      )}
      {error ? (
        <p className="err" role="alert">
          {error}{" "}
          {p ? null : (
            <button className="btn-s" type="button" onClick={() => setIntento((n) => n + 1)}>
              {t.app.reintentar}
            </button>
          )}
        </p>
      ) : null}
      {p ? (
        <div className="acc-botones">
          <button className="btn-p" type="button" onClick={() => void vincular()} disabled={guardando} aria-busy={guardando}>
            {guardando ? tApuntar.guardando : ta.vincularA(p.nombre)}
          </button>
          <button className="btn-s" type="button" onClick={() => setOtro(true)} disabled={guardando}>
            {ta.crearOtro}
          </button>
        </div>
      ) : null}
    </Hoja>
  );
}
