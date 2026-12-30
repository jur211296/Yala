/**
 * «Yala IA» en Ajustes (YAL-861): el tono y el enfoque con los que habla, «Privacidad y datos IA» y «Comercios en común», con
 * los textos de la app. Lo que se cambia aquí vale también en el iPhone.
 *
 * Quitar un permiso pregunta antes, y darlo enseña lo mismo que la primera vez: qué se envía y a quién. «Comercios en común»
 * solo explica: la web no envía ninguno, y se enciende o se apaga en el teléfono, que es quien los envía.
 */
import { useId, useRef, useState, type ReactNode } from "react";
import { ChevronRight, ExternalLink, MessageCircle, ShieldCheck, Store, Target, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { enlacesDeAyuda } from "../../i18n/areas/ajustes";
import { tIa } from "../../i18n/areas/ia";
import { tYalaIa as ty } from "../../i18n/areas/yala-ia";
import { ENFOQUES_DE_IA, TONOS_DE_IA } from "../../../worker/lecturas/permisosIA";
import { textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { capaDe, nav, usePaso } from "../navegacion";
import { HojaPermiso } from "./Permiso";
import { cambiarPermisos, leerPermisos, usePermisosIA, type EnfoqueDeIA, type PermisoDeIA, type TonoDeIA } from "./permisos";
import "./yala-ia.css";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

const FILAS: { cual: PermisoDeIA; titulo: string; texto: string }[] = [
  { cual: "captura", titulo: ty.filaCaptura, texto: ty.filaCapturaTexto },
  { cual: "chat", titulo: t.app.ia, texto: ty.filaChatTexto },
  { cual: "estadisticas", titulo: ty.filaEstadisticas, texto: ty.filaEstadisticasTexto },
];

function Cabeza({ id, titulo, onClose }: { id: string; titulo: string; onClose: () => void }) {
  return (
    <div className="det-h">
      <h2 id={id}>{titulo}</h2>
      <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
        <X {...I} />
      </button>
    </div>
  );
}

function PreguntaQuitar({ titulo, ocupado, error, onSi, onNo }: { titulo: string; ocupado: boolean; error: string | null; onSi: () => void; onNo: () => void }) {
  const uid = useId();
  const no = useRef<HTMLButtonElement | null>(null);
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onNo} inicial={no}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ty.desactivarTitulo(titulo)}</h2>
      </div>
      <p className="aj-pregunta">{ty.desactivarTexto}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" ref={no} onClick={onNo}>
          {t.app.cancelar}
        </button>
        <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={onSi}>
          {ty.desactivar}
        </button>
      </div>
    </Hoja>
  );
}

function HojaPrivacidad({ soloGrupos, onClose }: { soloGrupos: boolean; onClose: () => void }) {
  const uid = useId();
  const permisos = usePermisosIA();
  const [dando, setDando] = useState<PermisoDeIA | null>(null);
  const [quitando, setQuitando] = useState<PermisoDeIA | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const filas = soloGrupos ? FILAS.slice(0, 1) : FILAS;
  const quitar = async (cual: PermisoDeIA) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await cambiarPermisos({ permiso: cual, dado: false });
      setQuitando(null);
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <Cabeza id={`${uid}-t`} titulo={ty.privacidad} onClose={onClose} />
      {permisos.fase === "fallo" ? (
        <div className="aj-grupo">
          <div className="aj-fila" role="alert">
            <span className="aj-t err">{t.app.noCargo}</span>
            <button className="btn-s" type="button" onClick={() => void leerPermisos().catch(() => undefined)}>
              {tIa.reintentar}
            </button>
          </div>
        </div>
      ) : (
        <div className="aj-grupo yp-filas" aria-busy={permisos.fase === "cargando"}>
          {filas.map(({ cual, titulo, texto }) => (
            <label className="aj-fila" key={cual}>
              <span className="aj-t">
                {titulo}
                <span>{texto}</span>
              </span>
              <input
                className="sw"
                type="checkbox"
                role="switch"
                checked={permisos.fase === "listo" && permisos.p[cual]}
                disabled={permisos.fase !== "listo"}
                onChange={(e) => {
                  setError(null);
                  if (e.target.checked) setDando(cual);
                  else setQuitando(cual);
                }}
              />
            </label>
          ))}
        </div>
      )}
      <p className="aj-pie">{ty.privacidadPie}</p>
      <p className="aj-pie">{soloGrupos ? ty.permisoAqui : ty.permisoVale}</p>
      <a className="yp-politica" href={enlacesDeAyuda(lang()).privacidad} target="_blank" rel="noreferrer">
        {ty.politica}
        <ExternalLink {...I} />
      </a>
      {dando ? <HojaPermiso cual={dando} onAceptado={() => setDando(null)} onNo={() => setDando(null)} /> : null}
      {quitando ? <PreguntaQuitar titulo={FILAS.find((f) => f.cual === quitando)!.titulo} ocupado={ocupado} error={error} onNo={() => setQuitando(null)} onSi={() => void quitar(quitando)} /> : null}
    </Hoja>
  );
}

function HojaComercios({ onClose }: { onClose: () => void }) {
  const uid = useId();
  const lista = (titulo: string, xs: readonly string[]) => (
    <>
      <h3>{titulo}</h3>
      <ul className="yp-lista">
        {xs.map((x) => (
          <li key={x}>{x}</li>
        ))}
      </ul>
    </>
  );
  return (
    <Hoja className="det-sheet fm-hoja yp-comercios" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <Cabeza id={`${uid}-t`} titulo={ty.comercios} onClose={onClose} />
      <p className="yp-aqui">{ty.comerciosWeb}</p>
      <p>{ty.comerciosPie}</p>
      {lista(ty.comerciosEnvia, [ty.comerciosNombre, ty.comerciosTipo, ty.comerciosNunca])}
      {lista(ty.comerciosComo, [ty.comerciosSemana, ty.comerciosVarios, ty.comerciosLocal, ty.comerciosManda])}
    </Hoja>
  );
}

function Cuadro({ color, children }: { color: string; children: ReactNode }) {
  return (
    <span className="aj-sq" style={{ background: color }} aria-hidden="true">
      {children}
    </span>
  );
}

/** La sección de Ajustes. Una cuenta «solo Grupos» no tiene chat ni análisis: solo el permiso de leer boletas. */
export function SeccionIA({ soloGrupos }: { soloGrupos: boolean }) {
  const paso = usePaso();
  const permisos = usePermisosIA();
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const p = permisos.fase === "listo" ? permisos.p : null;
  const cambiar = async (cambio: { tono: TonoDeIA } | { enfoque: EnfoqueDeIA }) => {
    setOcupado(true);
    setError(null);
    try {
      await cambiarPermisos(cambio);
    } catch {
      setError(ty.ajusteNoGuardado);
    } finally {
      setOcupado(false);
    }
  };
  const ir = (tipo: string, color: string, icono: ReactNode, titulo: string) => (
    <button className="aj-fila aj-ir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo })}>
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">{titulo}</span>
      <ChevronRight className="aj-chev" {...I} />
    </button>
  );
  return (
    <section aria-labelledby="aj-ia">
      <h2 className="aj-h" id="aj-ia">
        {t.app.ia}
      </h2>
      <div className="aj-grupo" aria-busy={ocupado}>
        {soloGrupos ? null : (
          <>
            <label className="aj-fila">
              <Cuadro color="#5E5CE6">
                <MessageCircle {...I} />
              </Cuadro>
              <span className="aj-t">
                {ty.tono}
                {p ? <span>{ty.tonosEjemplo[p.tono]}</span> : null}
              </span>
              <select value={p?.tono ?? "normal"} disabled={!p || ocupado} onChange={(e) => void cambiar({ tono: e.target.value as TonoDeIA })}>
                {TONOS_DE_IA.map((x) => (
                  <option key={x} value={x}>
                    {ty.tonos[x]}
                  </option>
                ))}
              </select>
            </label>
            <label className="aj-fila">
              <Cuadro color="#FF9500">
                <Target {...I} />
              </Cuadro>
              <span className="aj-t">
                {ty.enfoque}
                {p ? <span>{ty.enfoquesTexto[p.enfoque]}</span> : null}
              </span>
              <select value={p?.enfoque ?? "balanced"} disabled={!p || ocupado} onChange={(e) => void cambiar({ enfoque: e.target.value as EnfoqueDeIA })}>
                {ENFOQUES_DE_IA.map((x) => (
                  <option key={x} value={x}>
                    {ty.enfoques[x]}
                  </option>
                ))}
              </select>
            </label>
          </>
        )}
        {ir("privacidad-ia", "#34C759", <ShieldCheck {...I} />, ty.privacidad)}
        {soloGrupos ? null : ir("comercios-comun", "#FF2D55", <Store {...I} />, ty.comercios)}
      </div>
      {error ? (
        <p className="fm-error aj-pie" role="alert">
          {error}
        </p>
      ) : null}
      {soloGrupos ? null : <p className="aj-pie">{ty.tonoNota}</p>}
      {capaDe(paso, "privacidad-ia") ? <HojaPrivacidad soloGrupos={soloGrupos} onClose={() => nav().cerrar()} /> : null}
      {capaDe(paso, "comercios-comun") && !soloGrupos ? <HojaComercios onClose={() => nav().cerrar()} /> : null}
    </section>
  );
}
