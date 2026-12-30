/**
 * Administrar la cuenta desde Ajustes (YAL-859): lo que antes pedía abrir el iPhone, con sus mismas confirmaciones.
 *
 * - `PreguntaCerrarDemas`: cerrar las demás sesiones web pide un segundo toque (`ConnectedBrowsersView`).
 * - `HojaActivar`: una cuenta solo de Grupos pasa al alta que ya existe (`Onboarding.tsx`). Avisa a quien ya lleva sus finanzas en un
 *   iPhone con iCloud: con la cuenta completada aquí, el iPhone ya no deja pasar esos datos a ella.
 * - `HojaEliminar`: «Eliminar mi cuenta», en dos pasos como en el iPhone: qué se borra y, después, «Esto es definitivo».
 */
import { useEffect, useId, useRef, useState } from "react";
import { X } from "lucide-react";
import { texts } from "../i18n";
import { tCuentaYala as ty } from "../i18n/areas/cuenta-yala";
import { getJson, motivoDeEscritura, postJson } from "./api";
import { textoDeFallo } from "./formulario";
import type { ListaGrupos } from "./Grupos";
import { Hoja } from "./Hoja";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

export function PreguntaCerrarDemas({ onSi, onNo }: { onSi: () => void; onNo: () => void }) {
  const uid = useId();
  const no = useRef<HTMLButtonElement | null>(null);
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onNo} inicial={no}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ty.cerrarTitulo}</h2>
      </div>
      <p className="aj-pregunta">{ty.cerrarCuerpo}</p>
      <div className="fm-acciones">
        <button className="btn-s" type="button" ref={no} onClick={onNo}>
          {t.app.cancelar}
        </button>
        <button className="btn-s danger" type="button" onClick={onSi}>
          {ty.cerrarSi}
        </button>
      </div>
    </Hoja>
  );
}

export function HojaActivar({ onClose }: { onClose: () => void }) {
  const uid = useId();
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const activar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await postJson("/api/cuenta/activar-completo", {});
      // `/api/me` ya dice si toca el alta o, si la cuenta se completó en otro aparato, el Panel.
      window.location.replace("/");
    } catch (err) {
      setError(motivoDeEscritura(err) === "apagada" ? ty.actApagado : textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ty.actTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <p className="aj-pregunta">{ty.actCuerpo}</p>
      <p className="note-y">{ty.actICloud}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" disabled={ocupado} onClick={onClose}>
          {ty.ahoraNo}
        </button>
        <button className="btn-p" type="button" disabled={ocupado} onClick={() => void activar()}>
          {ty.actTitulo}
        </button>
      </div>
    </Hoja>
  );
}

/** ¿Queda algo por saldar? Cuenta todo lo que tiene la persona: grupos, archivados incluidos, y lo que lleva con alguien. */
export function haySaldos(g: Pick<ListaGrupos, "grupos" | "personas">): boolean {
  return g.grupos.some((x) => x.banda.estado !== "settled" || x.personas.length > 0) || g.personas.activas.length > 0;
}

type Grupos = "cargando" | "sin-leer" | { hay: boolean; deben: boolean };

/** Por qué no se eliminó, con las palabras de esta hoja. */
export function falloAlEliminar(err: unknown): string {
  const m = motivoDeEscritura(err);
  if (m === "apagada") return ty.eliApagado;
  if (m === "conflicto") return ty.eliOcupado;
  return ty.eliFallo;
}

export function HojaEliminar({ soloGrupos, onClose, onGrupos }: { soloGrupos: boolean; onClose: () => void; onGrupos: () => void }) {
  const uid = useId();
  const [paso, setPaso] = useState<1 | 2>(1);
  const [grupos, setGrupos] = useState<Grupos>("cargando");
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const no = useRef<HTMLButtonElement | null>(null);
  useEffect(() => {
    let vivo = true;
    getJson<ListaGrupos>("/api/grupos").then(
      (g) => vivo && setGrupos({ hay: g.grupos.length + g.personas.activas.length + g.personas.liquidadas.length > 0, deben: haySaldos(g) }),
      () => vivo && setGrupos("sin-leer"),
    );
    return () => {
      vivo = false;
    };
  }, []);
  useEffect(() => no.current?.focus(), [paso]);
  const leidos = typeof grupos === "object" ? grupos : null;

  const eliminar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await postJson("/api/cuenta/eliminar", { confirmado: true });
      window.location.replace("/?aviso=eliminada");
    } catch (err) {
      setError(falloAlEliminar(err));
      setOcupado(false);
    }
  };

  return (
    // Mientras se elimina no se cierra: Escape o tocar fuera dejarían a la persona sin saber qué pasó.
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={() => (ocupado ? undefined : onClose())} inicial={no}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{paso === 1 ? ty.eliTitulo : ty.eliFinalTitulo}</h2>
      </div>
      {paso === 1 ? (
        <>
          <ul className="aj-alcance">
            <li>{soloGrupos ? ty.eliSoloGrupos : ty.eliTodo}</li>
            {leidos && !leidos.hay ? null : <li>{ty.eliGrupos}</li>}
            <li>{ty.eliIphone}</li>
          </ul>
          {leidos?.deben ? (
            <div className="note-y aj-deudas" role="status">
              <span>{ty.eliDeudas}</span>
              <button className="btn-s" type="button" onClick={onGrupos}>
                {ty.verGrupos}
              </button>
            </div>
          ) : null}
          {grupos === "sin-leer" ? <p className="note-y">{ty.eliSinSaldos}</p> : null}
        </>
      ) : (
        <p className="aj-pregunta">{ty.eliFinal}</p>
      )}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" ref={no} disabled={ocupado} onClick={onClose}>
          {t.app.cancelar}
        </button>
        {paso === 1 ? (
          <button className="btn-s danger" type="button" disabled={grupos === "cargando"} onClick={() => setPaso(2)}>
            {ty.eliSeguir}
          </button>
        ) : (
          <button className="btn-s danger" type="button" disabled={ocupado} onClick={() => void eliminar()}>
            {ocupado ? ty.eliminando : ty.eliFinalSi}
          </button>
        )}
      </div>
    </Hoja>
  );
}
