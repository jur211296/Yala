/**
 * «Tu saldo» dentro de Editar cuenta (YAL-847), como «Editar el saldo» de la app: lo que dice Yala, cuánto tienes de verdad hoy,
 * la diferencia y qué quiere decir, cómo se corrige y en cuánto queda al guardar. En una tarjeta con varias monedas, una a la
 * vez. El cálculo vive en `cuentaLogica.ts`; guardar, en la hoja.
 */
import { useId } from "react";
import { Check, Flag, PlusCircle } from "lucide-react";
import { tCuentas as tc } from "../i18n/areas/cuentas";
import { planDeCorreccion, type Correccion, type MiembroConSaldo } from "./cuentaLogica";
import { Campo, Campos, Segmentos } from "./formulario";
import { money, named } from "./format";

const x = tc.corregir;
const I = { "aria-hidden": true, focusable: false } as const;

export function TuSaldo({
  miembros,
  elegido,
  onElegir,
  correccion,
  onCambio,
  nombre,
  esTarjeta,
  hoy,
}: {
  miembros: readonly MiembroConSaldo[];
  elegido: MiembroConSaldo;
  onElegir: (id: string) => void;
  correccion: Correccion;
  onCambio: (c: Correccion) => void;
  nombre: string;
  esTarjeta: boolean;
  hoy: string;
}) {
  const uid = useId();
  const m = elegido;
  const plan = planDeCorreccion(m, correccion);
  const poner = (c: Partial<Correccion>) => onCambio({ ...correccion, ...c });
  const corrige = plan !== null && plan !== "malo" && plan.corrige;
  const forma = (modo: Correccion["modo"], titulo: string, nota: string, icono: typeof Flag) => {
    const Icono = icono;
    const si = correccion.modo === modo;
    return (
      <button key={modo} className="cta-forma" type="button" role="radio" aria-checked={si} onClick={() => poner({ modo })}>
        <Icono {...I} />
        <span>
          <b>{titulo}</b>
          <small>{nota}</small>
        </span>
        {si ? <Check {...I} /> : null}
      </button>
    );
  };
  return (
    <>
      <Campos titulo={x.titulo}>
        {miembros.length > 1 ? <Segmentos etiqueta={x.divisaQueEditas} opciones={miembros.map((y) => ({ v: y.id, texto: y.divisa }))} valor={m.id} onChange={onElegir} /> : null}
        <Campo etiqueta={x.segunYala}>
          <b className={`amt-s cta-dice${corrige ? " tachado" : ""}`}>{money(m.saldo, m.divisa)}</b>
        </Campo>
        <div className="fm-campo fm-col cta-tienes">
          <label htmlFor={`${uid}-s`}>
            <b>{x.pregunta}</b>
            <small id={`${uid}-n`}>{x.preguntaNota}</small>
          </label>
          <div className="fm-seg" role="radiogroup" aria-label={x.signo}>
            {[true, false].map((v) => (
              <button key={String(v)} type="button" role="radio" aria-checked={correccion.positivo === v} onClick={() => poner({ positivo: v })}>
                {v ? (esTarjeta ? x.aFavor : x.positivo) : esTarjeta ? x.consumido : x.negativo}
              </button>
            ))}
          </div>
          <span className="cta-monto">
            <span>{m.divisa}</span>
            <input
              id={`${uid}-s`}
              inputMode="decimal"
              autoComplete="off"
              placeholder="0"
              value={correccion.texto}
              aria-describedby={`${uid}-n`}
              aria-invalid={plan === "malo"}
              onChange={(e) => {
                // Un «-» escrito a mano es el signo: en el teléfono no hay tecla para él.
                const menos = /^\s*[-−]/.test(e.target.value);
                poner({ texto: e.target.value.replace(/^\s*[-−]/, ""), ...(menos ? { positivo: false } : {}) });
              }}
            />
          </span>
        </div>
        {plan === null || plan === "malo" ? null : plan.corrige ? (
          <div className="fm-campo fm-col cta-dif" aria-live="polite">
            <span className="cta-dif-l">
              <span>{x.diferencia}</span>
              <b className={`amt-s ${plan.diferencia < 0 ? "neg" : "pos"}`}>{money(plan.diferencia, m.divisa, { sign: true })}</b>
            </span>
            <small>{plan.diferencia < 0 ? x.menos : x.mas}</small>
          </div>
        ) : (
          <p className="fm-campo cta-cuadra">{x.cuadra}</p>
        )}
      </Campos>
      {corrige ? (
        <section className="fm-grupo">
          <h3 className="fm-h" id={`${uid}-c`}>
            {x.como}
          </h3>
          <div className="cta-formas" role="radiogroup" aria-labelledby={`${uid}-c`}>
            {forma("ajuste", x.ajuste, x.ajusteNota, PlusCircle)}
            {correccion.modo === "ajuste" ? (
              <div className="fm-campo cta-forma-d">
                <label htmlFor={`${uid}-f`}>{x.fecha}</label>
                <input id={`${uid}-f`} type="date" value={correccion.fecha} max={hoy} onChange={(e) => poner({ fecha: e.target.value || hoy })} />
              </div>
            ) : null}
            {forma("partida", x.partida, x.partidaNota, Flag)}
            {correccion.modo === "partida" ? <p className="fm-campo cta-forma-d amt-s">{x.partidaCambio(money(m.partida, m.divisa), money(plan.partida, m.divisa))}</p> : null}
          </div>
          <p className="cta-queda amt-s">{x.queda(named(nombre), money(plan.objetivo, m.divisa))}</p>
        </section>
      ) : null}
    </>
  );
}
