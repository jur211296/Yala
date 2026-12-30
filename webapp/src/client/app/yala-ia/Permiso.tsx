/**
 * Pedir permiso antes de usar la IA (YAL-861), con los textos de la app (`aiConsent.*`): qué hace, qué se envía y a quién.
 * Se pregunta la primera vez que se va a usar, y la respuesta vale para la cuenta: la web y el iPhone.
 *
 * - En una hoja, delante de lo que la persona acaba de pulsar (`usePermiso`): al aceptar, sigue con ello.
 * - En la pantalla del chat, en su sitio (`TarjetaDePermiso`): entrar en «Yala IA» no abre ventanas.
 *
 * Referencias: `~/Claude/referencias-ui/` (threads-2026-10-09) y el permiso de la app (`AIConsentView`).
 */
import { useId, useRef, useState } from "react";
import { ExternalLink } from "lucide-react";
import { lang } from "../../i18n";
import { enlacesDeAyuda } from "../../i18n/areas/ajustes";
import { tYalaIa as ty } from "../../i18n/areas/yala-ia";
import { faltaElPermiso } from "../api";
import { Hoja } from "../Hoja";
import { Gota } from "../mascota/Gota";
import { cambiarPermisos, leerPermisos, permisoRetirado, quienEs, type PermisoDeIA } from "./permisos";
import "./yala-ia.css";

const TITULO: Record<PermisoDeIA, string> = { captura: ty.capturaTitulo, chat: ty.chatTitulo, estadisticas: ty.estadisticasTitulo };
const TEXTO: Record<PermisoDeIA, string> = { captura: ty.capturaTexto, chat: ty.chatTexto, estadisticas: ty.estadisticasTexto };

function useAceptar(cual: PermisoDeIA, onAceptado: () => void) {
  const [ocupado, setOcupado] = useState(false);
  const [fallo, setFallo] = useState(false);
  const aceptar = async () => {
    if (ocupado) return;
    setOcupado(true);
    setFallo(false);
    try {
      const p = await cambiarPermisos({ permiso: cual, dado: true });
      if (!p[cual]) throw new Error("no_quedo");
      onAceptado();
    } catch {
      setFallo(true);
    } finally {
      setOcupado(false);
    }
  };
  return { ocupado, fallo, aceptar };
}

function Contenido({ cual, fallo }: { cual: PermisoDeIA; fallo: boolean }) {
  return (
    <>
      <p>{TEXTO[cual]}</p>
      <p className="yp-vale">{quienEs().soloGrupos ? ty.permisoAqui : ty.permisoVale}</p>
      <a className="yp-politica" href={enlacesDeAyuda(lang()).privacidad} target="_blank" rel="noreferrer">
        {ty.politica}
        <ExternalLink aria-hidden={true} focusable={false} />
      </a>
      {fallo ? (
        <p className="fm-error" role="alert">
          {ty.permisoNoGuardado}
        </p>
      ) : null}
    </>
  );
}

export function HojaPermiso({ cual, onAceptado, onNo }: { cual: PermisoDeIA; onAceptado: () => void; onNo: () => void }) {
  const uid = useId();
  const si = useRef<HTMLButtonElement | null>(null);
  const { ocupado, fallo, aceptar } = useAceptar(cual, onAceptado);
  return (
    <Hoja className="det-sheet fm-hoja yp" etiquetadaPor={`${uid}-t`} onClose={onNo} inicial={si}>
      <Gota lado={56} mov="saluda" />
      <div className="det-h">
        <h2 id={`${uid}-t`}>{TITULO[cual]}</h2>
      </div>
      <Contenido cual={cual} fallo={fallo} />
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onNo}>
          {ty.ahoraNo}
        </button>
        <button className="btn-p" type="button" ref={si} disabled={ocupado} aria-busy={ocupado} onClick={() => void aceptar()}>
          {ty.aceptar}
        </button>
      </div>
    </Hoja>
  );
}

/** El permiso del chat, en su pantalla. */
export function TarjetaDePermiso({ cual }: { cual: PermisoDeIA }) {
  const { ocupado, fallo, aceptar } = useAceptar(cual, () => undefined);
  return (
    <section className="yp yp-tarjeta" aria-label={TITULO[cual]}>
      <Gota lado={96} mov="saluda" amplia />
      <h2>{TITULO[cual]}</h2>
      <Contenido cual={cual} fallo={fallo} />
      <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void aceptar()}>
        {ty.aceptar}
      </button>
    </section>
  );
}

/**
 * `con(accion)`: hace la acción si el permiso está dado; si no, lo pide y, al aceptar, la hace. `falta(err, accion)`: el Worker la
 * rechazó porque el permiso se quitó desde el iPhone; lo vuelve a pedir y contesta `true`. `hoja`: se pinta donde se use.
 */
export function usePermiso(cual: PermisoDeIA) {
  const [pendiente, setPendiente] = useState<(() => void) | null>(null);
  const pedir = (accion: () => void) => setPendiente(() => accion);
  const con = async (accion: () => void) => {
    let dado = false;
    try {
      dado = (await leerPermisos())[cual];
    } catch {
      // Sin poder leerlo se intenta: el Worker no llama a la IA sin permiso, y su respuesta dice qué pasó.
      return accion();
    }
    if (dado) accion();
    else pedir(accion);
  };
  const falta = (err: unknown, accion: () => void): boolean => {
    if (!faltaElPermiso(err)) return false;
    permisoRetirado(cual);
    pedir(accion);
    return true;
  };
  const hoja = pendiente ? (
    <HojaPermiso
      cual={cual}
      onNo={() => setPendiente(null)}
      onAceptado={() => {
        setPendiente(null);
        pendiente();
      }}
    />
  ) : null;
  return { con, falta, hoja };
}
