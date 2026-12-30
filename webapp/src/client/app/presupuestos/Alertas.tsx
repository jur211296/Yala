/**
 * Las alertas de un presupuesto (`BudgetEditorView.alertSection` de la app): el interruptor, los porcentajes de siempre y los propios. Y
 * el interruptor general de «Alertas de presupuesto», sin el que el iPhone no manda ninguna.
 */
import { useId, useState } from "react";
import { Check, Plus } from "lucide-react";
import { localeNumeros } from "../../i18n";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { guardarAlertasDePresupuesto, motivoDeEscritura } from "../api";
import { Campo, Campos, Interruptor, textoDeFallo } from "../formulario";
import { anotarPreferencia, usePreferencias } from "../preferencias";

const ta = tPres.alertas;

/** Las que propone la app al crear. */
export const ALERTAS_AL_CREAR: readonly number[] = [75, 100];
const DE_SIEMPRE: readonly number[] = [50, 75, 90, 100];

const pct = (v: number) => `${new Intl.NumberFormat(localeNumeros()).format(v)} %`;
/** «75 %, 100 %», o «Sin avisos». */
export const alertasEnTexto = (alertas: readonly number[]): string => (alertas.length > 0 ? alertas.map(pct).join(", ") : tPres.asistente.sinAvisos);

/** Un porcentaje escrito a mano: entero, de 1 a 100. */
export const porcentajePropio = (v: string): number | null => (/^\d{1,3}$/.test(v.trim()) && Number(v) >= 1 && Number(v) <= 100 ? Number(v) : null);

export function CampoAlertas({ valor, onChange }: { valor: readonly number[]; onChange: (v: number[]) => void }) {
  const uid = useId();
  const [propio, setPropio] = useState("");
  /** Lo que había al apagar: encender otra vez lo devuelve. */
  const [antes, setAntes] = useState<readonly number[]>(ALERTAS_AL_CREAR);
  const poner = (v: Iterable<number>) => onChange([...new Set(v)].sort((a, b) => a - b));
  const nuevo = porcentajePropio(propio);
  const agregar = () => {
    if (nuevo === null) return;
    poner([...valor, nuevo]);
    setPropio("");
  };
  return (
    <Campos titulo={ta.titulo}>
      <Interruptor
        etiqueta={ta.encender}
        valor={valor.length > 0}
        onChange={(on) => {
          if (!on) setAntes(valor);
          poner(on ? antes : []);
        }}
      />
      {valor.length > 0 ? (
        <>
          <div className="fm-campo fm-col">
            <span>{ta.umbrales}</span>
            <div className="fm-chips" role="group" aria-label={ta.umbrales}>
              {[...new Set([...DE_SIEMPRE, ...valor])]
                .sort((a, b) => a - b)
                .map((v) => {
                  const on = valor.includes(v);
                  return (
                    <button
                      key={v}
                      type="button"
                      aria-pressed={on}
                      onClick={() => {
                        const sin = valor.filter((x) => x !== v);
                        if (on && sin.length === 0) setAntes(valor);
                        poner(on ? sin : [...valor, v]);
                      }}
                    >
                      {on ? <Check aria-hidden={true} focusable={false} /> : null}
                      {pct(v)}
                    </button>
                  );
                })}
            </div>
          </div>
          <Campo etiqueta={ta.otro} htmlFor={`${uid}-o`}>
            <input
              id={`${uid}-o`}
              inputMode="numeric"
              value={propio}
              placeholder={ta.rango}
              autoComplete="off"
              onChange={(e) => setPropio(e.target.value)}
              onKeyDown={(e) => {
                if (e.key !== "Enter") return;
                e.preventDefault();
                agregar();
              }}
            />
            <span aria-hidden="true">%</span>
            <button className="btn-s pre-al-mas" type="button" disabled={nuevo === null} onClick={agregar}>
              <Plus aria-hidden={true} focusable={false} />
              {ta.agregar}
            </button>
          </Campo>
        </>
      ) : null}
    </Campos>
  );
}

/** Enciende o apaga el general y devuelve el texto del fallo, o `null`. Sin la migración aplicada, se enciende en el iPhone. */
export function useAlertasGenerales(): { encendidas: boolean; ocupado: boolean; error: string | null; cambiar: (v: boolean) => void } {
  const { alertasDePresupuesto } = usePreferencias();
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const cambiar = (v: boolean) => {
    setOcupado(true);
    setError(null);
    guardarAlertasDePresupuesto(v)
      .then(
        (r) => anotarPreferencia({ alertasDePresupuesto: r.encendidas }),
        (err: unknown) => setError(motivoDeEscritura(err) === "apagada" ? ta.enElIphone : textoDeFallo(err, {})),
      )
      .finally(() => setOcupado(false));
  };
  return { encendidas: alertasDePresupuesto, ocupado, error, cambiar };
}

/** «Están apagadas en Notificaciones», con el botón que las enciende. Nada si ya lo están. */
export function AlertasApagadas() {
  const { encendidas, ocupado, error, cambiar } = useAlertasGenerales();
  if (encendidas) return null;
  return (
    <div className="pre-al-no">
      <p role={error ? "alert" : undefined}>{error ?? ta.apagadas}</p>
      <button className="btn-s" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => cambiar(true)}>
        {ta.activar}
      </button>
    </div>
  );
}
