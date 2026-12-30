/** Las piezas de elegir cómo se calcula una línea: una opción con su círculo y la lista de formas, con lo que daría cada una. */
import { useId, type ReactNode } from "react";
import { tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import type { Metodo } from "../../../worker/lecturas/flujoCalculo";
import { Monto } from "../Monto";
import { conHuecos, listaDeMeses } from "./piezas";

/** Una opción de un grupo: el círculo, lo que es, su detalle y, a la derecha, su cifra. */
export function Opcion({ grupo, elegida, titulo, detalle, derecha, onElegir }: { grupo: string; elegida: boolean; titulo: ReactNode; detalle?: ReactNode; derecha?: ReactNode; onElegir: () => void }) {
  return (
    <label className="flu-op">
      <input type="radio" name={grupo} checked={elegida} onChange={onElegir} />
      <span>
        <b>{titulo}</b>
        {detalle ? <small>{detalle}</small> : null}
      </span>
      {derecha}
    </label>
  );
}

export interface FormaDeCalcular {
  metodo: Metodo;
  /** `null`: aún no se sabe. */
  monto: number | null;
  aislados?: readonly string[];
  usados?: readonly string[];
}

export function Metodos({ formas, valor, divisa, onElegir }: { formas: readonly FormaDeCalcular[]; valor: Metodo; divisa: string; onElegir: (m: Metodo) => void }) {
  const grupo = useId();
  const detalle = (f: FormaDeCalcular) => {
    if (f.aislados?.length) return conHuecos(tp.calculo.sinAislados, listaDeMeses(f.aislados));
    if (f.usados?.length === 0 && f.monto === 0) return tp.calculo.sinDatos;
    return tp.calculo.detalle[f.metodo];
  };
  return (
    <fieldset className="flu-ops">
      <legend>{tp.calculo.como}</legend>
      {formas.map((f) => (
        <Opcion
          key={f.metodo}
          grupo={grupo}
          elegida={f.metodo === valor}
          titulo={tl.metodos[f.metodo]}
          detalle={detalle(f)}
          derecha={f.metodo === "manual" || f.monto === null ? null : <Monto importe={f.monto} divisa={divisa} className="amt-s" />}
          onElegir={() => onElegir(f.metodo)}
        />
      ))}
    </fieldset>
  );
}
