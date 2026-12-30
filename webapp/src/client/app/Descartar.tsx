/**
 * Preguntar antes de cerrar una hoja con cambios (NUEVO-17, NUEVO-39 y CTA-45), como la app: «Seguir editando» o «Descartar».
 *
 *   const { intentar, pregunta } = useDescartar(hayCambios, onCerrar);
 *   return <><Hoja onClose={intentar} …/>{pregunta}</>;
 *
 * La X, Esc, «Cancelar» y tocar fuera van por `intentar`. Atrás del navegador no se puede parar: el registro nuevo lo cubre con su
 * borrador (`apuntar/borradorLocal.ts`).
 */
import { useId, useRef, useState, type ReactNode } from "react";
import { tNuevo } from "../i18n/areas/nuevo-registro";
import { Hoja } from "./Hoja";
import "./descartar.css";

export function useDescartar(hayCambios: boolean, cerrar: () => void, titulo: string = tNuevo.descartarCambios, nota: string = tNuevo.sePierden): { intentar: () => void; pregunta: ReactNode } {
  const [preguntando, setPreguntando] = useState(false);
  return {
    intentar: () => (hayCambios ? setPreguntando(true) : cerrar()),
    pregunta: preguntando ? <Pregunta titulo={titulo} nota={nota} si={tNuevo.descartar} no={tNuevo.seguir} onNo={() => setPreguntando(false)} onSi={cerrar} /> : null,
  };
}

/** Una pregunta con dos salidas, encima de la hoja. El foco entra en la que no pierde nada, y Esc también es «no». */
export function Pregunta({ titulo, nota, si, no, ocupado = false, onSi, onNo }: { titulo: string; nota: string; si: string; no: string; ocupado?: boolean; onSi: () => void; onNo: () => void }) {
  const uid = useId();
  const segura = useRef<HTMLButtonElement>(null);
  return (
    <Hoja className="desc-hoja" etiquetadaPor={uid} onClose={onNo} inicial={segura}>
      <h2 id={uid}>{titulo}</h2>
      <p>{nota}</p>
      <div className="desc-b">
        <button className="btn-s danger" type="button" disabled={ocupado} aria-busy={ocupado} onClick={onSi}>
          {si}
        </button>
        <button ref={segura} className="btn-p" type="button" disabled={ocupado} onClick={onNo}>
          {no}
        </button>
      </div>
    </Hoja>
  );
}
