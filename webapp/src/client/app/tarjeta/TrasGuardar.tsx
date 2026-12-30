/** Lo que la app ofrece tras guardar una cuenta, una cosa detrás de otra: una línea en otra divisa si es una tarjeta nueva, y ver su moneda en el Panel. */
import { useState } from "react";
import { OfrecerLinea } from "./OtrasDivisas";
import type { Sugerencia } from "./monedas";
import { VerEnTuPanel } from "./SelectorMoneda";

export interface Guardada {
  id: string;
  nombre: string;
  divisa: string;
  linea: boolean;
  secundaria: Sugerencia | null;
}

export function TrasGuardar({ g, onListo }: { g: Guardada; onListo: () => void }) {
  const [linea, setLinea] = useState(g.linea);
  if (linea) return <OfrecerLinea tarjeta={g} onListo={() => (g.secundaria ? setLinea(false) : onListo())} />;
  return g.secundaria ? <VerEnTuPanel s={g.secundaria} onListo={onListo} /> : null;
}
