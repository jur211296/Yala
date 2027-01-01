/**
 * «Tu IA» en Ajustes (YAL-884, BAN-51): qué asistentes tienen acceso a los datos, desde cuándo, y desconectar uno sin tocar el iPhone.
 * Los nombres, los estados y los textos son los de Integraciones › Asistentes de la app (`IntegracionDetalleView`).
 *
 * - Lo conectado lo dice el conector (`/api/ia-conectadas`). Si no contesta, se dice, y los pasos para conectar siguen.
 * - Una IA que no es de las tres (Cursor, o una que el conector no reconoce) también sale, con su dominio: hay que poder cortarla.
 * - «Vuelve a conectar»: se vio conectada en este navegador y ya no está, sin que nadie la quitara desde aquí.
 *
 * Referencias de Mobbin: Amplitude (cada app con lo que hace y su botón a la derecha) y Fabric («¿Desconectar Dropbox?» con lo que pasa).
 */
import { useCallback, useEffect, useId, useRef, useState } from "react";
import { ExternalLink, X } from "lucide-react";
import { lang, locale, texts } from "../../i18n";
import { GUIAS } from "../../i18n/areas/ajustes";
import { tIntegraciones as ti } from "../../i18n/areas/integraciones";
import { iasConectadas, quitarIA } from "../api";
import { PasosDeIA, type CualIA } from "../ConectaIA";
import { Hoja } from "../Hoja";
import { almacen, quienEs } from "../yala-ia/permisos";
import type { IAConectada } from "../../../worker/lecturas/iaConectadas";
import { filasDeIA, leerVistas, olvidarVista, apuntarVistas, type FilaDeIA } from "./iaVistas";
import "../bandeja.css";
import "./integraciones.css";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;
type Lectura = { fase: "cargando" } | { fase: "sin" } | { fase: "fallo" } | { fase: "listo"; conexiones: IAConectada[] };

const fecha = (segundos: number) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long" }).format(new Date(segundos * 1000));

/** La guía de la web y su PDF, con el aviso de que están en español para quien lee en otro idioma. */
export function GuiaPublica({ guia }: { guia: "conecta-tu-ia" | "correos" }) {
  return (
    <section className="co-bloque" aria-labelledby={`guia-${guia}`}>
      <h3 className="aj-h" id={`guia-${guia}`}>
        {ti.problemas}
      </h3>
      <div className="aj-grupo">
        <div className="aj-fila in-guia">
          <span className="aj-t co-nota">
            {ti.problemasTexto}
            {lang().startsWith("es") ? null : ` ${ti.guiaEnEspanol}`}
          </span>
          <a className="btn-s" href={`${GUIAS}${guia}/`} target="_blank" rel="noreferrer">
            <ExternalLink {...I} />
            {ti.guiaWeb}
          </a>
          <a className="btn-s" href={`${GUIAS}${guia}-es.pdf`} target="_blank" rel="noreferrer">
            <ExternalLink {...I} />
            {ti.guiaPdf}
          </a>
        </div>
      </div>
    </section>
  );
}

function PreguntaDesconectar({ nombre, ocupado, fallo, onSi, onNo }: { nombre: string; ocupado: boolean; fallo: boolean; onSi: () => void; onNo: () => void }) {
  const uid = useId();
  const no = useRef<HTMLButtonElement | null>(null);
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onNo} inicial={no}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ti.desconectarTitulo(nombre)}</h2>
      </div>
      <p className="aj-pregunta">{ti.desconectarTexto(nombre)}</p>
      {fallo ? (
        <p className="fm-error" role="alert">
          {ti.noSeDesconecto}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" ref={no} onClick={onNo}>
          {t.app.cancelar}
        </button>
        <button className="btn-p in-quitar" type="button" disabled={ocupado} aria-busy={ocupado} onClick={onSi}>
          {ti.desconectar}
        </button>
      </div>
    </Hoja>
  );
}

export function HojaTuIA({ onClose }: { onClose: () => void }) {
  const uid = useId();
  const [lectura, setLectura] = useState<Lectura>({ fase: "cargando" });
  /** Lo quitado aquí no vuelve a salir aunque el conector, que va hasta un minuto atrasado, lo siga listando. */
  const [quitadas, setQuitadas] = useState<ReadonlySet<string>>(new Set());
  const [quitando, setQuitando] = useState<FilaDeIA | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [fallo, setFallo] = useState(false);
  const [pasos, setPasos] = useState<CualIA | null>(null);

  const cargar = useCallback(() => {
    setLectura((l) => (l.fase === "listo" ? l : { fase: "cargando" }));
    iasConectadas().then(
      ({ conexiones }) => {
        if (conexiones) apuntarVistas(almacen(), quienEs().persona, conexiones);
        setLectura(conexiones ? { fase: "listo", conexiones } : { fase: "sin" });
      },
      () => setLectura((l) => (l.fase === "listo" ? l : { fase: "fallo" })),
    );
  }, []);
  useEffect(cargar, [cargar]);
  // Se conecta en otra pestaña: al volver, la lista se mira otra vez.
  useEffect(() => {
    const alVolver = () => document.visibilityState === "visible" && cargar();
    document.addEventListener("visibilitychange", alVolver);
    return () => document.removeEventListener("visibilitychange", alVolver);
  }, [cargar]);

  const desconectar = async (f: FilaDeIA) => {
    if (ocupado) return;
    setOcupado(true);
    setFallo(false);
    try {
      for (const c of f.conexiones) await quitarIA(c.id);
      setQuitadas((q) => new Set([...q, ...f.conexiones.map((c) => c.id)]));
      if (f.cual) olvidarVista(almacen(), quienEs().persona, f.cual);
      setQuitando(null);
    } catch {
      setFallo(true);
      cargar();
    } finally {
      setOcupado(false);
    }
  };

  const conexiones = lectura.fase === "listo" ? lectura.conexiones.filter((c) => !quitadas.has(c.id)) : null;
  const filas = filasDeIA(conexiones, leerVistas(almacen(), quienEs().persona));
  return (
    <Hoja className="cat-sheet co-sheet" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ti.tuIA}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <p className="aj-pie cat-nota">{ti.descripcion}</p>
      <section className="co-bloque" aria-labelledby={`${uid}-a`}>
        <h3 className="aj-h" id={`${uid}-a`}>
          {ti.asistentes}
        </h3>
        {lectura.fase === "fallo" || lectura.fase === "sin" ? (
          <div className="aj-grupo in-aviso">
            <div className="aj-fila" role="alert">
              <span className="aj-t co-nota">{lectura.fase === "sin" ? ti.noDisponible : t.app.noCargo}</span>
              <button className="btn-s" type="button" onClick={cargar}>
                {t.app.reintentar}
              </button>
            </div>
          </div>
        ) : null}
        <ul className="aj-grupo cat-lista" aria-busy={lectura.fase === "cargando"}>
          {filas.map((f) => (
            <li key={f.clave} className="aj-fila in-fila">
              <span className="aj-t">
                <b>{f.nombre ?? ti.tuIA}</b>
                {f.estado === "conectada" ? (
                  <span>
                    {f.desde ? ti.desde(fecha(f.desde)) : ti.conectado}
                    {f.local ? ` · ${ti.enTuComputadora}` : f.cual === null && f.dominio ? ` · ${f.dominio}` : ""}
                  </span>
                ) : f.estado === "perdida" ? (
                  <span>{ti.perdio(f.nombre ?? ti.tuIA)}</span>
                ) : lectura.fase === "cargando" ? (
                  <span role="status">{ti.buscando}</span>
                ) : lectura.fase === "listo" ? (
                  <span>{ti.sinConectar}</span>
                ) : null}
              </span>
              {f.estado === "conectada" ? (
                <button
                  className="btn-s in-corta"
                  type="button"
                  aria-haspopup="dialog"
                  aria-label={ti.desconectarTitulo(f.nombre ?? ti.tuIA)}
                  onClick={() => {
                    setFallo(false);
                    setQuitando(f);
                  }}
                >
                  {ti.desconectar}
                </button>
              ) : (
                <button className="btn-s" type="button" disabled={lectura.fase === "cargando"} aria-expanded={pasos === f.cual} aria-label={`${f.estado === "perdida" ? ti.otraVez : ti.conectar}: ${f.nombre}`} onClick={() => setPasos((p) => (p === f.cual ? null : f.cual))}>
                  {f.estado === "perdida" ? ti.otraVez : ti.conectar}
                </button>
              )}
              {pasos !== null && pasos === f.cual && f.estado !== "conectada" ? (
                <div className="in-pasos">
                  <PasosDeIA ia={pasos} />
                </div>
              ) : null}
            </li>
          ))}
        </ul>
        <p className="aj-pie">{ti.tarda}</p>
      </section>
      <section className="co-bloque" aria-labelledby={`${uid}-p`}>
        <h3 className="aj-h" id={`${uid}-p`}>
          {ti.puede}
        </h3>
        <div className="aj-grupo co-guia">
          <ul className="in-puede">
            <li>{ti.puedeLeer}</li>
            <li>{ti.puedeApuntar}</li>
            <li>{ti.nunca}</li>
          </ul>
        </div>
      </section>
      <GuiaPublica guia="conecta-tu-ia" />
      {quitando ? <PreguntaDesconectar nombre={quitando.nombre ?? ti.tuIA} ocupado={ocupado} fallo={fallo} onNo={() => setQuitando(null)} onSi={() => void desconectar(quitando)} /> : null}
    </Hoja>
  );
}
