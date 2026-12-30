/**
 * «Mi mes» (YAL-858): sus fechas escritas y la hoja «¿Qué día te pagan?», como `CicloDeCobroDiaSheet` de la app. El día se
 * guarda en la cuenta: al volver a leer las preferencias, `Shell` pide de nuevo lo que se ve.
 *
 * Referencias de Mobbin: Buddy («Month starts on: day 2» junto a los tipos de período) y Fabric (la rejilla de días en una
 * hoja, con Cancelar y Guardar abajo).
 */
import "./mi-mes.css";
import { useId, useState } from "react";
import { X } from "lucide-react";
import { locale, texts } from "../i18n";
import { tAjustes } from "../i18n/areas/ajustes";
import { tMiMes as tm } from "../i18n/areas/mi-mes";
import { PAY_CYCLE_KEYS, payCycle } from "../../../../shared-core/src/logic/payCycle";
import { textoDeFallo } from "./formulario";
import { Hoja } from "./Hoja";
import { guardarYRecargar, prefs } from "./preferencias";

const t = texts();

const fecha = (day: string) => new Date(Number(day.slice(0, 4)), Number(day.slice(5, 7)) - 1, Number(day.slice(8, 10)));

/** «25 dic – 24 ene». Sin año aunque cruce de uno a otro: es siempre el de ahora o uno vecino (`CicloDeCobroLogic.datesText`). */
export function fechasDelCiclo({ desde, hasta }: { desde: string; hasta: string }): string {
  // `formatRange` añade los años por su cuenta cuando son distintos, y en español escribe «de» solo si son del mismo año.
  const f = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short" });
  const dia = (d: string) => f.format(fecha(d)).replace(/\.$/, "");
  return `${dia(desde)} – ${dia(hasta)}`;
}

/** «¿Qué día te pagan?». Enseña al momento las fechas que saldrían con cada día. Sin nada elegido la primera vez. */
export function HojaDiaDeCobro({ hoy, onClose, onGuardado }: { hoy: string; onClose: () => void; onGuardado: () => void }) {
  const uid = useId();
  const [dia, setDia] = useState<number | null>(prefs().diaDeCobro);
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const guardar = async () => {
    if (dia === null || guardando) return;
    setGuardando(true);
    setError(null);
    try {
      if (dia !== prefs().diaDeCobro) await guardarYRecargar({ [PAY_CYCLE_KEYS.day]: String(dia) });
      onGuardado();
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setGuardando(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja mm-hoja" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tm.titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="mm-dias" role="group" aria-label={tm.titulo}>
        {Array.from({ length: 31 }, (_, i) => i + 1).map((n) => (
          <button key={n} type="button" aria-pressed={n === dia} aria-label={tm.dia(n)} onClick={() => setDia(n)}>
            {n}
          </button>
        ))}
      </div>
      <div className="mm-que">
        <p className="mm-fechas" aria-live="polite">
          {dia === null ? null : `${tm.nombre}: ${fechasDelCiclo(payCycle(hoy, dia))}`}
        </p>
        <p>{tm.explicacion}</p>
        {dia !== null && dia > 28 ? <p>{tm.mesesCortos}</p> : null}
        <p>{tm.tarjetas}</p>
      </div>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onClose}>
          {t.app.cancelar}
        </button>
        <button className="btn-p" type="button" onClick={() => void guardar()} disabled={dia === null || guardando} aria-busy={guardando || undefined}>
          {tAjustes.edicion.guardar}
        </button>
      </div>
    </Hoja>
  );
}
