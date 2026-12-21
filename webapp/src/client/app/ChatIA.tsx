/**
 * Yala IA en la web (parte 7 de 9, YAL-579): el chat. Pregunta a `/api/ia/chat` (que va a `chat.explore` en el gateway) y
 * enseña las preguntas sugeridas de `/api/ia/sugerencias`, o las suyas si la IA no propone.
 *
 * Diseño: referencias de Mobbin (Mailchimp Analytics AI para el estado vacío con saludo y preguntas en chips; Pi para las
 * burbujas y la barra de entrada con aviso), con los colores y las piezas de `app.css`.
 *
 * La conversación vive en la memoria de esta pestaña (fuera del componente: sobrevive a ir a otra sección y volver) y se
 * pierde al recargar. «Nueva conversación» la vacía. Nada se guarda en el Worker.
 */
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { useEffect, useRef, useState, type FormEvent, type KeyboardEvent, type ReactNode } from "react";
import { ArrowUp, RotateCcw, SquarePen, Sparkles } from "lucide-react";
import { lang, texts } from "../i18n";
import { tIa } from "../i18n/areas/ia";
import { estadoDeErrorIA, preguntarIA, sugerenciasIA, type EstadoIA, type MensajeIA } from "./api";
import "./chat-ia.css";

const t = texts();
/** El tope por mensaje, el mismo que valida el Worker. */
const MAX_TEXTO = 2000;

// ─── La memoria de la pestaña ─────────────────────────────────────────────────────────────────────────────────

let conversacion: MensajeIA[] = [];
/** Las sugeridas se piden una vez por pestaña: cada petición gasta cupo. */
let sugeridasGuardadas: string[] | null = null;
/** Si la cuenta no es Pro, no se vuelve a preguntar en esta pestaña. */
let estadoGuardado: EstadoIA | null = null;

function zonaDelNavegador(): string | null {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone || null;
  } catch {
    return null;
  }
}

const RESPALDO = (): string[] => [tIa.sugerida1, tIa.sugerida2, tIa.sugerida3, tIa.sugerida4];

// ─── El texto de una respuesta ────────────────────────────────────────────────────────────────────────────────

export type Bloque = { tipo: "p"; texto: string } | { tipo: "ul" | "ol"; items: string[] };

/** Párrafos y listas (`-`, `*`, `•`, `1.`) de una respuesta. Sin HTML: el texto se pinta como texto. */
export function bloquesDeRespuesta(texto: string): Bloque[] {
  const out: Bloque[] = [];
  let parrafo: string[] = [];
  const cerrarParrafo = () => {
    if (parrafo.length) out.push({ tipo: "p", texto: parrafo.join(" ") });
    parrafo = [];
  };
  for (const cruda of texto.replace(/\r\n?/g, "\n").split("\n")) {
    const linea = cruda.trim();
    const ul = /^[-*•]\s+(.+)$/.exec(linea);
    const ol = /^\d{1,2}[.)]\s+(.+)$/.exec(linea);
    if (!linea) {
      cerrarParrafo();
    } else if (ul || ol) {
      cerrarParrafo();
      const tipo = ul ? "ul" : "ol";
      const item = (ul ?? ol)![1]!;
      const ultimo = out[out.length - 1];
      if (ultimo && ultimo.tipo === tipo) ultimo.items.push(item);
      else out.push({ tipo, items: [item] });
    } else {
      parrafo.push(linea.replace(/^#{1,6}\s+/, ""));
    }
  }
  cerrarParrafo();
  return out;
}

/** Las negritas (`**así**`) de una línea, como trozos: los impares van en negrita. */
export function trozosConNegrita(linea: string): string[] {
  return linea.split("**");
}

function Linea({ texto }: { texto: string }) {
  const trozos = trozosConNegrita(texto);
  // Un `**` suelto (sin cierre) se enseña tal cual.
  if (trozos.length % 2 === 0) return <>{texto}</>;
  return <>{trozos.map((s, i) => (i % 2 === 1 ? <strong key={i}>{s}</strong> : s))}</>;
}

function Respuesta({ texto }: { texto: string }) {
  return (
    <>
      {bloquesDeRespuesta(texto).map((b, i) =>
        b.tipo === "p" ? (
          <p key={i}>
            <Linea texto={b.texto} />
          </p>
        ) : b.tipo === "ul" ? (
          <ul key={i}>{b.items.map((x, j) => <li key={j}><Linea texto={x} /></li>)}</ul>
        ) : (
          <ol key={i}>{b.items.map((x, j) => <li key={j}><Linea texto={x} /></li>)}</ol>
        ),
      )}
    </>
  );
}

// ─── La pantalla ──────────────────────────────────────────────────────────────────────────────────────────────

function textoDeEstado(e: EstadoIA): string {
  switch (e) {
    case "pro":
      return tIa.proTexto;
    case "prueba":
      return tIa.pruebaTexto;
    case "dia":
      return tIa.limiteDia;
    case "rafaga":
      return tIa.limiteRafaga;
    case "largo":
      return tIa.muyLargo;
    default:
      return tIa.noDisponible;
  }
}

export function ChatIA() {
  const [mensajes, setMensajes] = useState<MensajeIA[]>(conversacion);
  const [sugeridas, setSugeridas] = useState<string[] | null>(sugeridasGuardadas);
  const [texto, setTexto] = useState("");
  const [pensando, setPensando] = useState(false);
  const [estado, setEstado] = useState<EstadoIA | null>(estadoGuardado);
  const entrada = useRef<HTMLTextAreaElement>(null);
  const final = useRef<HTMLDivElement>(null);
  const plan = estado === "pro" || estado === "prueba";

  const guardar = (m: MensajeIA[]) => {
    conversacion = m;
    setMensajes(m);
  };
  const ponerEstado = (e: EstadoIA | null) => {
    // Solo el plan se recuerda en la pestaña: el cupo y los fallos se reintentan.
    estadoGuardado = e === "pro" || e === "prueba" ? e : null;
    setEstado(e);
  };

  useEffect(() => {
    if (sugeridasGuardadas !== null || estadoGuardado) return;
    let vivo = true;
    sugerenciasIA(lang())
      .then((r) => {
        sugeridasGuardadas = r.sugerencias.length ? r.sugerencias : RESPALDO();
        if (vivo) setSugeridas(sugeridasGuardadas);
      })
      .catch((err: unknown) => {
        const e = estadoDeErrorIA(err);
        if (e === "pro" || e === "prueba") {
          estadoGuardado = e;
          if (vivo) setEstado(e);
          return;
        }
        sugeridasGuardadas = RESPALDO();
        if (vivo) setSugeridas(sugeridasGuardadas);
      });
    return () => {
      vivo = false;
    };
  }, []);

  useEffect(() => {
    final.current?.scrollIntoView({ block: "end", behavior: "smooth" });
  }, [mensajes.length, pensando, estado]);

  const preguntar = async (pregunta: string) => {
    const limpia = pregunta.trim();
    if (!limpia || pensando || plan) return;
    if (limpia.length > MAX_TEXTO) {
      ponerEstado("largo");
      return;
    }
    const antes = conversacion;
    const con = [...antes, { rol: "usuario" as const, texto: limpia }];
    guardar(con);
    setTexto("");
    ponerEstado(null);
    setPensando(true);
    try {
      const r = await preguntarIA(con, lang(), zonaDelNavegador());
      guardar([...con, { rol: "yala", texto: r.respuesta }]);
    } catch (err) {
      // La pregunta vuelve a la caja: reintentar es volver a enviarla, y la conversación no queda con un turno sin respuesta.
      guardar(antes);
      setTexto(limpia);
      ponerEstado(estadoDeErrorIA(err));
    } finally {
      setPensando(false);
      entrada.current?.focus();
    }
  };

  const enviar = (e: FormEvent) => {
    e.preventDefault();
    void preguntar(texto);
  };
  const teclas = (e: KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
      e.preventDefault();
      void preguntar(texto);
    }
  };
  const nueva = () => {
    guardar([]);
    setTexto("");
    if (!plan) ponerEstado(null);
    entrada.current?.focus();
  };

  const vacia = mensajes.length === 0;
  let aviso: ReactNode = null;
  if (estado && plan) {
    aviso = (
      <div className="ia-plan" role="status">
        <Sparkles aria-hidden={true} focusable={false} />
        <b>{tIa.proTitulo}</b>
        <p>{textoDeEstado(estado)}</p>
        <CandadoProIPhone />
      </div>
    );
  } else if (estado) {
    aviso = (
      <div className="ia-error" role="alert">
        <p>{textoDeEstado(estado)}</p>
        {estado === "no_disponible" || estado === "rafaga" ? (
          <button className="btn-s" type="button" onClick={() => void preguntar(texto)} disabled={!texto.trim() || pensando}>
            <RotateCcw aria-hidden={true} focusable={false} />
            {tIa.reintentar}
          </button>
        ) : null}
      </div>
    );
  }

  return (
    <section className="ia" aria-label={t.app.ia}>
      {vacia ? null : (
        <div className="ia-top">
          <button className="btn-s" type="button" onClick={nueva} disabled={pensando}>
            <SquarePen aria-hidden={true} focusable={false} />
            {tIa.nueva}
          </button>
        </div>
      )}

      <div className="ia-log" role="log" aria-live="polite" aria-busy={pensando}>
        {vacia ? (
          <div className="ia-vacia">
            <span className="ia-logo" aria-hidden="true">
              <Sparkles focusable={false} />
            </span>
            <h2>{tIa.saludo}</h2>
            <p>{tIa.intro}</p>
            {!plan ? (
              sugeridas ? (
                <div className="ia-sug" role="group" aria-label={tIa.sugeridas}>
                  <span className="navh">{tIa.sugeridas}</span>
                  {sugeridas.map((s) => (
                    <button key={s} type="button" className="ia-chip" onClick={() => void preguntar(s)} disabled={pensando}>
                      {s}
                    </button>
                  ))}
                </div>
              ) : (
                <div className="ia-sug cargando" aria-hidden="true">
                  <span />
                  <span />
                  <span />
                </div>
              )
            ) : null}
          </div>
        ) : (
          mensajes.map((m, i) =>
            m.rol === "usuario" ? (
              <div key={i} className="ia-msg tuyo">
                <span className="solo-lectores">{tIa.tu}: </span>
                {m.texto}
              </div>
            ) : (
              <div key={i} className="ia-msg yala">
                <span className="ia-av" aria-hidden="true">
                  <Sparkles focusable={false} />
                </span>
                <div className="ia-txt">
                  <span className="solo-lectores">{t.app.ia}: </span>
                  <Respuesta texto={m.texto} />
                </div>
              </div>
            ),
          )
        )}
        {pensando ? (
          <div className="ia-msg yala" role="status">
            <span className="ia-av" aria-hidden="true">
              <Sparkles focusable={false} />
            </span>
            <div className="ia-puntos">
              <i />
              <i />
              <i />
              <span className="solo-lectores">{tIa.pensando}</span>
            </div>
          </div>
        ) : null}
        {aviso}
        <div ref={final} />
      </div>

      {plan ? null : (
        <form className="ia-caja" onSubmit={enviar}>
          <textarea
            ref={entrada}
            value={texto}
            rows={1}
            maxLength={MAX_TEXTO}
            placeholder={tIa.placeholder}
            aria-label={tIa.placeholder}
            onChange={(e) => setTexto(e.target.value)}
            onKeyDown={teclas}
          />
          <button type="submit" className="ia-enviar" disabled={!texto.trim() || pensando} aria-label={tIa.enviar} title={tIa.enviar}>
            <ArrowUp aria-hidden={true} focusable={false} />
          </button>
        </form>
      )}
      <p className="ia-aviso">{tIa.aviso}</p>
    </section>
  );
}
