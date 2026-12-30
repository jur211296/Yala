/**
 * «Diseño de tarjeta» (CTA-35), como `CardDesignEditorView` de la app: arriba la tarjeta con lo que se va eligiendo y debajo las
 * plantillas, el color, el patrón, el ícono, el chip y los últimos 4 dígitos. Una plantilla nueva trae sus colores y su patrón. Se guarda
 * en la preferencia que ya sincroniza el iPhone; el número entero de la tarjeta nunca se pide ni se guarda.
 *
 * Referencias de Mobbin: las muestras de color con el propio delante de Givingli y la tarjeta grande sobre su ficha de Contra.
 */
import { useId, useState } from "react";
import { Check, X } from "lucide-react";
import { texts } from "../../i18n";
import { tCuentas } from "../../i18n/areas/cuentas";
import { tTarjetas } from "../../i18n/areas/tarjetas";
import type { GrupoDeCuentas } from "../../../worker/lecturas/cuentas";
import {
  COLORES_DE_TARJETA,
  disenoOriginal,
  GRUPOS_DE_PLANTILLA,
  ICONOS_DE_TARJETA,
  mismoDiseno,
  PATRONES,
  plantillaDe,
  PLANTILLAS_DE_TARJETA,
  TU_COLOR,
  ultimos4Escritos,
  ultimos4Limpios,
  type Diseno,
} from "../../../worker/lecturas/disenoTarjeta";
import { guardarDiseno, motivoDeEscritura } from "../api";
import { useDescartar } from "../Descartar";
import { named } from "../format";
import { Campo, Campos, Interruptor, SelectorColor, SelectorIcono, textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { CaraDeTarjeta } from "./Cara";

const t = texts();
const f = tCuentas.form;
const td = tTarjetas.diseno;

export function HojaDisenar({ c, pie, onCerrar, onGuardado }: { c: GrupoDeCuentas; pie: string; onCerrar: () => void; onGuardado: () => void }) {
  const uid = useId();
  const original = disenoOriginal(c.tipo);
  const alAbrir = c.diseno ?? original;
  const [d, setD] = useState<Diseno>({ ...alAbrir, plantilla: plantillaDe(alAbrir.plantilla).id });
  const [digitos, setDigitos] = useState(alAbrir.ultimos4 ?? "");
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Solo cuentan 4 cifras exactas: a medias no se pintan ni se guardan.
  const visto: Diseno = { ...d, ultimos4: ultimos4Limpios(digitos) };
  const { intentar: cerrar, pregunta } = useDescartar(!mismoDiseno(visto, alAbrir), onCerrar);
  const cara = { ...c, diseno: visto };

  const guardar = async () => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await guardarDiseno(c.id, mismoDiseno(visto, original) ? null : visto);
      onGuardado();
    } catch (err) {
      setError(motivoDeEscritura(err) === "conflicto" ? tCuentas.eliminar.cambio : textoDeFallo(err, {}));
      setOcupado(false);
    }
  };

  return (
    <>
      <Hoja className="det-sheet fm-hoja tj-editor" etiquetadaPor={`${uid}-t`} onClose={cerrar} onSubmit={() => void guardar()}>
        <div className="det-h">
          <h2 id={`${uid}-t`}>{td.titulo}</h2>
          <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        </div>
        <div className="fm-form">
          <div className="tj-vista">
            <CaraDeTarjeta c={cara} nombre={named(c.nombre)} pie={pie} />
          </div>
          {GRUPOS_DE_PLANTILLA.map((g) => (
            <div className="tj-grupo" key={g} role="radiogroup" aria-label={`${td.plantillas}: ${td.grupo[g]}`}>
              <h4>{td.grupo[g]}</h4>
              <div className="tj-galeria">
                {PLANTILLAS_DE_TARJETA.filter((x) => x.grupo === g).map((x) => (
                  <button key={x.id} type="button" role="radio" aria-checked={d.plantilla === x.id} onClick={() => setD({ ...d, plantilla: x.id, color: null, patron: null })}>
                    <CaraDeTarjeta mini c={{ ...c, diseno: { ...original, plantilla: x.id } }} />
                    <span>{td.plantilla[x.id as keyof typeof td.plantilla]}</span>
                  </button>
                ))}
              </div>
            </div>
          ))}
          <Campos>
            <SelectorColor
              etiqueta={td.color}
              valor={d.color ?? ""}
              colores={COLORES_DE_TARJETA}
              deSerie={{ texto: d.plantilla === TU_COLOR ? td.colorCuenta : td.colorPlantilla, onElegir: () => setD({ ...d, color: null }) }}
              onChange={(color) => setD({ ...d, color })}
            />
          </Campos>
          <div className="tj-grupo" role="radiogroup" aria-label={td.patron}>
            <h4>{td.patron}</h4>
            <div className="fm-chips">
              {PATRONES.map((x) => {
                const elegido = d.patron === x;
                return (
                  <button key={x} type="button" role="radio" aria-checked={elegido} onClick={() => setD({ ...d, patron: elegido ? null : x })}>
                    {elegido ? <Check aria-hidden={true} focusable={false} /> : null}
                    {td.patrones[x]}
                  </button>
                );
              })}
            </div>
          </div>
          <Campos>
            <SelectorIcono etiqueta={td.icono} valor={d.icono ?? c.icono} opciones={[c.icono, ...ICONOS_DE_TARJETA.filter((x) => x !== c.icono)]} color={d.color ?? c.color ?? ""} onChange={(icono) => setD({ ...d, icono: icono === c.icono ? null : icono })} />
          </Campos>
          <Campos titulo={td.detalles}>
            <Interruptor etiqueta={td.chip} valor={d.chip} onChange={(chip) => setD({ ...d, chip })} />
            <Campo etiqueta={td.ultimos4} htmlFor={`${uid}-4`}>
              <input id={`${uid}-4`} inputMode="numeric" autoComplete="off" maxLength={8} value={digitos} placeholder={td.ultimos4Ej} onChange={(e) => setDigitos(ultimos4Escritos(e.target.value))} />
            </Campo>
          </Campos>
          <p className="fm-nota">{td.ultimos4Nota}</p>
          {mismoDiseno(visto, original) ? null : (
            <button
              className="btn-s tj-original"
              type="button"
              onClick={() => {
                setD(original);
                setDigitos("");
              }}
            >
              {td.original}
            </button>
          )}
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" onClick={cerrar}>
              {f.cancelar}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
              {ocupado ? f.guardando : f.guardar}
            </button>
          </div>
        </div>
      </Hoja>
      {pregunta}
    </>
  );
}

