/**
 * «La Gota te dice»: la Gota a la izquierda y su mensaje en un globo, con sus botones debajo del texto y, si hace falta,
 * algo a la derecha (`lateral`, como el anillo de la nota de salud). Dentro de una tarjeta el globo va en gris y sin cola.
 * Con la Gota oculta queda el mensaje, sin cola: sigue siendo útil.
 */
import type { ReactNode } from "react";
import { tMascota } from "../../i18n/areas/mascota";
import { Gota, useGotaVisible } from "./Gota";
import type { Estado, Movimiento, Sitio } from "./mascota";

export function GotaDice({ estado = "reposo", mov = "saluda", sitio, acciones, lateral, children }: {
  estado?: Estado;
  mov?: Movimiento;
  sitio?: Sitio;
  /** Uno o dos botones. */
  acciones?: ReactNode;
  lateral?: ReactNode;
  /** El mensaje: la idea en `<b>` y el resto en una frase. */
  children: ReactNode;
}) {
  const conGota = useGotaVisible(sitio);
  return (
    <div className={conGota ? "gota-dice" : "gota-dice sola"} role="note" aria-label={tMascota.dice}>
      <Gota estado={estado} mov={mov} sitio={sitio} />
      <div className="gota-globo">
        <div className="gota-texto">
          {children}
          {acciones ? <div className="gota-acciones">{acciones}</div> : null}
        </div>
        {lateral}
      </div>
    </div>
  );
}
