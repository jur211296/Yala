/**
 * La lista que proponen «#», «!» y «@» en la descripción (NUEVO-16), como `MentionPicker` de la app. El foco no sale de la descripción:
 * las teclas llegan por `teclaDeMencion`.
 */
import type { KeyboardEvent } from "react";
import { Hash, Plus } from "lucide-react";
import { tApuntar } from "../../i18n/areas/apuntar";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";

export interface OpcionDeMencion {
  clave: string;
  texto: string;
  icono?: string | null;
  color?: string | null;
  /** «Crear «…»». */
  nueva?: boolean;
  elegir: () => void;
}

export const ID_LISTA = "nr-menciones";
export const idDeOpcion = (i: number): string => `nr-mencion-${i}`;

/** Flechas para moverse, Intro elige y Esc cierra la lista, no la hoja. `true` si la tecla era para la lista. */
export function teclaDeMencion(e: KeyboardEvent, cuantas: number, activa: number, { mover, elegir, cerrar }: { mover: (i: number) => void; elegir: (i: number) => void; cerrar: () => void }): boolean {
  if (cuantas === 0 || e.metaKey || e.ctrlKey || e.nativeEvent.isComposing) return false;
  if (e.key === "ArrowDown" || e.key === "ArrowUp") mover((activa + (e.key === "ArrowDown" ? 1 : -1) + cuantas) % cuantas);
  else if (e.key === "Enter") elegir(activa);
  else if (e.key === "Escape") {
    e.stopPropagation();
    cerrar();
  } else return false;
  e.preventDefault();
  return true;
}

export function ListaMenciones({ opciones, activa, onMover, onElegir }: { opciones: readonly OpcionDeMencion[]; activa: number; onMover: (i: number) => void; onElegir: (i: number) => void }) {
  return (
    <div className="nr-cats nr-menciones">
      <div className="nr-cats-lista" role="listbox" id={ID_LISTA} aria-label={tApuntar.sugerencias}>
        {opciones.map((o, i) => {
          const Icono = o.nueva ? Plus : o.icono === undefined ? Hash : iconoLucide(o.icono);
          return (
            <div
              key={o.clave}
              id={idDeOpcion(i)}
              role="option"
              aria-selected={i === activa}
              className={`nr-cats-op${i === activa ? " activa" : ""}`}
              onMouseDown={(e) => e.preventDefault()}
              onMouseMove={() => onMover(i)}
              onClick={() => onElegir(i)}
            >
              <span className="nr-chip-ic" style={{ background: o.icono === undefined ? "var(--acc)" : colorSeguro(o.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
                <Icono size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
              </span>
              <span className="nr-cats-nombre">{o.texto}</span>
            </div>
          );
        })}
      </div>
    </div>
  );
}
