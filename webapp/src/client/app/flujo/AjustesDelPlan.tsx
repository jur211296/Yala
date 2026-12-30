/** Lo que se cambia del plan entero (EST-66): cuántos meses ver y empezar de nuevo. Y la pregunta antes de quitar una línea. */
import { useId, useState } from "react";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import { postJson } from "../api";
import { Campo, Campos } from "../formulario";
import { Hoja } from "../Hoja";
import { Cabeza, Fallo, useEnvio } from "../Ventas";

const opciones = (de: number, a: number) => Array.from({ length: a - de + 1 }, (_, i) => de + i);

export function HojaMeses({ adelante, atras, onListo, onCerrar }: { adelante: number; atras: number; onListo: () => void; onCerrar: () => void }) {
  const uid = useId();
  const [v, setV] = useState({ adelante: Math.max(1, adelante), atras: Math.min(12, atras) });
  const { error, ocupado, enviar } = useEnvio({});
  const guardar = () =>
    void enviar(async () => {
      await postJson("/api/flujo-de-caja/meses", v);
      onListo();
    });
  const campo = (cual: "adelante" | "atras", de: number, a: number) => (
    <Campo etiqueta={tp.meses[cual]} htmlFor={`${uid}-${cual}`}>
      <select id={`${uid}-${cual}`} value={v[cual]} onChange={(e) => setV((x) => ({ ...x, [cual]: Number(e.target.value) }))}>
        {opciones(de, a).map((n) => (
          <option key={n} value={n}>
            {n}
          </option>
        ))}
      </select>
    </Campo>
  );
  return (
    <Hoja className="fm-hoja" etiquetadaPor={uid} onClose={onCerrar} onSubmit={guardar}>
      <Cabeza id={uid} titulo={tp.meses.titulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <Campos>
          {campo("adelante", 1, 24)}
          {campo("atras", 0, 12)}
        </Campos>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tp.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {tp.calculo.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/** Una pregunta que no se deshace: reiniciar el plan o quitar una línea. */
export function HojaConfirmar({ titulo, pregunta, si, ruta, cuerpo, onListo, onCerrar }: { titulo: string; pregunta: string; si: string; ruta: string; cuerpo: object; onListo: () => void; onCerrar: () => void }) {
  const uid = useId();
  const { error, ocupado, enviar } = useEnvio({});
  const hacer = () =>
    void enviar(async () => {
      await postJson(ruta, cuerpo);
      onListo();
    });
  return (
    <Hoja className="fm-hoja" etiquetadaPor={uid} onClose={onCerrar}>
      <Cabeza id={uid} titulo={titulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <p className="fm-nota">{pregunta}</p>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tp.cancelar}
          </button>
          <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={hacer}>
            {si}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
