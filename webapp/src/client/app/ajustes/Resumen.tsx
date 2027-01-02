/**
 * «Qué sale en el resumen» (YAL-884, BAN-47): las partes de Estadísticas › Resumen que se ven, con los mismos grupos que
 * `SmartInsightsSettingsView` en la app. Vale en la web y en el iPhone. «Promedio por día de la semana» no está: ya no cambia nada en
 * ninguno de los dos.
 */
import { useId, useState } from "react";
import { X } from "lucide-react";
import { texts } from "../../i18n";
import { tAjustes } from "../../i18n/areas/ajustes";
import { tAvisos as ta } from "../../i18n/areas/avisos";
import { Campos, Interruptor, textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { guardarYRecargar, textoDelResumen, usePreferencias, type LoQueEnsenaElResumen } from "../preferencias";

const t = texts();
type Parte = keyof LoQueEnsenaElResumen;
const PARTES: readonly (readonly [string, readonly (readonly [Parte, string])[]])[] = [
  [ta.metricas, [["cifras", ta.resumenRapido]]],
  [
    ta.compromisos,
    [
      ["pagos", ta.pagosPendientes],
      ["suscripciones", ta.suscripciones],
      ["presupuestos", ta.enRiesgo],
    ],
  ],
  [
    ta.analisis,
    [
      ["necesidad", ta.necesidad],
      ["observaciones", `${ta.observaciones} · ${t.app.ia}`],
    ],
  ],
];

export function HojaResumen({ onClose }: { onClose: () => void }) {
  const uid = useId();
  const { resumen } = usePreferencias();
  const [local, setLocal] = useState<LoQueEnsenaElResumen | null>(null);
  const [aviso, setAviso] = useState<{ texto: string; error: boolean } | null>(null);
  const ve = local ?? resumen;
  const guardar = async (cambio: Partial<LoQueEnsenaElResumen>) => {
    setLocal({ ...ve, ...cambio });
    setAviso(null);
    try {
      await guardarYRecargar(Object.assign({}, ...Object.entries(cambio).map(([k, v]) => textoDelResumen(k as Parte, v))) as Record<string, string>);
      setAviso({ texto: tAjustes.edicion.guardado, error: false });
    } catch (err) {
      setAviso({ texto: textoDeFallo(err, {}), error: true });
    } finally {
      setLocal(null);
    }
  };
  const todas = Object.values(ve).every(Boolean);
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ta.resumen}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="aj-pie">{ta.resumenDonde(`${t.app.estadisticas} › ${t.est.resumen}`)}</p>
      {aviso ? (
        <p className={aviso.error ? "fm-error" : "aj-pie"} role={aviso.error ? "alert" : "status"}>
          {aviso.texto}
        </p>
      ) : null}
      {PARTES.map(([titulo, filas]) => (
        <Campos key={titulo} titulo={titulo}>
          {filas.map(([parte, nombre]) => (
            <Interruptor key={parte} etiqueta={nombre} valor={ve[parte]} disabled={local !== null} onChange={(v) => void guardar({ [parte]: v })} />
          ))}
        </Campos>
      ))}
      <button className="btn-s" type="button" disabled={todas || local !== null} onClick={() => void guardar({ cifras: true, pagos: true, suscripciones: true, presupuestos: true, necesidad: true, observaciones: true })}>
        {ta.deFabrica}
      </button>
    </Hoja>
  );
}
