/**
 * Yala IA en la web (parte 7 de 9, YAL-579): el chat. Pregunta a `/api/ia/chat` (que va a `chat.explore` en el gateway) y
 * enseña las preguntas sugeridas de `/api/ia/sugerencias`, o las suyas si la IA no propone.
 *
 * Diseño: la maqueta aprobada del 28-dic-2026. La Gota saluda en vacío, acompaña cada respuesta y piensa mientras llega la
 * siguiente. Con la Gota oculta queda solo el texto.
 *
 * YAL-861, como en el iPhone:
 * - Sin el permiso de la cuenta no se manda nada: la pantalla lo pide (`yala-ia/Permiso.tsx`).
 * - Tres caminos al empezar: anotar, preguntar y crear. La página lee la frase (`yala-ia/intencion.ts`): lo que se anota vuelve en
 *   tarjetas para revisar, y lo que se crea abre su formulario con lo dicho. Lo que no está claro se pregunta o lo decide la IA.
 * - La conversación se guarda en este navegador hasta que cambia el día y se borra al salir (`yala-ia/conversacion.ts`). «Nueva
 *   conversación» se puede deshacer. Nada se guarda en el Worker.
 */
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { useEffect, useRef, useState, type FormEvent, type KeyboardEvent, type ReactNode } from "react";
import { ArrowUp, CircleHelp, MessageCircleQuestion, MessagesSquare, Mic, PenLine, Plus, RotateCcw, SquarePen, Sparkles, Square } from "lucide-react";
import { lang, texts } from "../i18n";
import { tCaptura, tIa } from "../i18n/areas/ia";
import { tYalaIa as ty } from "../i18n/areas/yala-ia";
import { estadoDeErrorIA, preguntarIA, sugerenciasIA, type Categoria, type CosaQueCrear, type Cuenta, type EstadoIA, type ModoDeChat } from "./api";
import { CapturaIA, reloj, zonaDelNavegador } from "./apuntar/CapturaIA";
import { borradorDe } from "./apuntar/propuestas";
import { named, todayKey } from "./format";
import { useListaGrupos } from "./Grupos";
import { Gota } from "./mascota/Gota";
import { capaDe, escribirDireccion, nav, usePaso } from "./navegacion";
import { usePreferencias } from "./preferencias";
import { propuestaALaVista } from "./soloGastos";
import { ComoPedirle, Temas } from "./yala-ia/Ayudas";
import { anotarPregunta, AVISO_DESDE, guardarLaMia, mensaje, miConversacion, preguntasQueQuedan, turnosPara, type Camino, type Mensaje } from "./yala-ia/conversacion";
import { useDictado } from "./yala-ia/dictado";
import { Formulario } from "./yala-ia/Formulario";
import type { Catalogo, Dicho } from "./yala-ia/intencion";
import { TarjetaDePermiso, usePermiso } from "./yala-ia/Permiso";
import { almacen, leerPermisos, permisoRetirado, quienEs, usePermisosIA } from "./yala-ia/permisos";
import "./chat-ia.css";

const t = texts();
/** El tope por mensaje, el mismo que valida el Worker. */
const MAX_TEXTO = 2000;

/** Las sugeridas se piden una vez por pestaña y persona: cada petición gasta cupo. */
let sugeridasGuardadas: { persona: string; lista: string[] } | null = null;
/** Si la cuenta no es Pro, no se vuelve a preguntar en esta pestaña. */
let estadoGuardado: { persona: string; estado: EstadoIA } | null = null;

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

/** Lo que el chat necesita de la persona: lo lee `Shell.tsx`. */
export interface DatosDelChat {
  /** Las del Panel, archivadas incluidas. `null`: aún no llegaron. */
  cuentas: Cuenta[] | null;
  categorias: Categoria[] | null;
  divisaPreferida: string;
}

const CAMINOS: { camino: Camino; titulo: string; texto: string | null; Icono: typeof PenLine }[] = [
  { camino: "anotar", titulo: ty.anotarTitulo, texto: ty.anotarTexto, Icono: PenLine },
  { camino: "preguntar", titulo: ty.preguntarTitulo, texto: null, Icono: MessageCircleQuestion },
  { camino: "crear", titulo: ty.crearTitulo, texto: null, Icono: Plus },
];
const DICE: Record<Camino, { persona: string; yala: string }> = {
  anotar: { persona: ty.inicioAnotar, yala: ty.inicioAnotarDice },
  preguntar: { persona: ty.inicioPreguntar, yala: ty.inicioPreguntarDice },
  crear: { persona: ty.inicioCrear, yala: ty.queCrear },
};
const COSAS: { que: CosaQueCrear; texto: string }[] = [
  { que: "presupuesto", texto: ty.unPresupuesto },
  { que: "pago", texto: ty.unPago },
  { que: "cuenta", texto: ty.unaCuenta },
  { que: "categoria", texto: ty.unaCategoria },
  { que: "favorito", texto: ty.unFavorito },
  { que: "grupo", texto: ty.unGrupo },
];

/** Entrar en Yala IA: con el permiso dado, el chat; si no, se pide aquí mismo. */
export function ChatIA(p: { datos: DatosDelChat; pedirDatos: () => void; onCambio: () => void; onToast: (m: string) => void }) {
  const permisos = usePermisosIA();
  if (permisos.fase === "cargando") {
    return (
      <section className="ia vacia" aria-label={t.app.ia} aria-busy="true">
        <div className="ia-log">
          <div className="skel" />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      </section>
    );
  }
  if (permisos.fase === "fallo") {
    return (
      <section className="ia vacia" aria-label={t.app.ia}>
        <div className="ia-log">
          <div className="ia-vacia" role="alert">
            <Gota estado="iaNoPudo" lado={96} mov="gesto" />
            <p>{tIa.noDisponible}</p>
            <button className="btn-s" type="button" onClick={() => void leerPermisos().catch(() => undefined)}>
              {tIa.reintentar}
            </button>
          </div>
        </div>
      </section>
    );
  }
  if (!permisos.p.chat) {
    return (
      <section className="ia vacia" aria-label={t.app.ia}>
        <div className="ia-log">
          <TarjetaDePermiso cual="chat" />
        </div>
      </section>
    );
  }
  return <Chat {...p} />;
}

function Chat({ datos, pedirDatos, onCambio, onToast }: { datos: DatosDelChat; pedirDatos: () => void; onCambio: () => void; onToast: (m: string) => void }) {
  const { persona } = quienEs();
  const { soloGastos } = usePreferencias();
  const paso = usePaso();
  const [mensajes, setMensajes] = useState<Mensaje[]>(miConversacion);
  const actuales = useRef(mensajes);
  const [borrada, setBorrada] = useState<Mensaje[] | null>(null);
  const [sugeridas, setSugeridas] = useState<string[] | null>(() => (sugeridasGuardadas?.persona === persona ? sugeridasGuardadas.lista : null));
  const [texto, setTexto] = useState("");
  const [pensando, setPensando] = useState(false);
  const [estado, setEstado] = useState<EstadoIA | null>(() => (estadoGuardado?.persona === persona ? estadoGuardado.estado : null));
  const [aviso, setAviso] = useState<string | null>(null);
  const [quedan, setQuedan] = useState(() => preguntasQueQuedan(almacen(), persona));
  const [ayuda, setAyuda] = useState<"como" | "temas" | null>(null);
  const grupos = useListaGrupos(true, 0);
  const { hoja: hojaPermiso, ...permisoDeVoz } = usePermiso("captura");
  const entrada = useRef<HTMLTextAreaElement>(null);
  const final = useRef<HTMLDivElement>(null);
  /** Las últimas tarjetas para revisar. */
  const tarjetas = useRef<HTMLDivElement>(null);
  const plan = estado === "pro" || estado === "prueba";
  const agotadas = quedan === 0;

  const poner = (f: (m: Mensaje[]) => Mensaje[]) => {
    actuales.current = f(actuales.current);
    guardarLaMia(actuales.current);
    setMensajes(actuales.current);
  };
  const decir = (...m: Mensaje[]) => poner((xs) => [...xs, ...m]);
  const quitarMensaje = (id: string) => poner((xs) => xs.filter((m) => m.id !== id));
  const ponerEstado = (e: EstadoIA | null) => {
    // Solo el plan se recuerda en la pestaña: el cupo y los fallos se reintentan.
    estadoGuardado = e === "pro" || e === "prueba" ? { persona, estado: e } : null;
    setEstado(e);
  };

  useEffect(pedirDatos, []);

  // Al cambiar el día empieza otra conversación y las preguntas se renuevan, aunque la página siga abierta.
  useEffect(() => {
    let dia = todayKey();
    const mirar = () => {
      setQuedan(preguntasQueQuedan(almacen(), persona));
      if (dia === todayKey()) return;
      dia = todayKey();
      setBorrada(null);
      poner(() => []);
    };
    const cada = window.setInterval(mirar, 60_000);
    document.addEventListener("visibilitychange", mirar);
    return () => {
      window.clearInterval(cada);
      document.removeEventListener("visibilitychange", mirar);
    };
  }, []);

  useEffect(() => {
    if (sugeridas !== null || estado) return;
    let vivo = true;
    const listas = (lista: string[]) => {
      sugeridasGuardadas = { persona, lista };
      if (vivo) setSugeridas(lista);
    };
    sugerenciasIA(lang())
      .then((r) => listas(r.sugerencias.length ? r.sugerencias : RESPALDO()))
      .catch((err: unknown) => {
        const e = estadoDeErrorIA(err);
        if (e === "permiso") return permisoRetirado("chat");
        if (e !== "pro" && e !== "prueba") return listas(RESPALDO());
        if (vivo) ponerEstado(e);
      });
    return () => {
      vivo = false;
    };
  }, []);

  useEffect(() => {
    // En vacío no hay adónde bajar.
    const ultimo = mensajes[mensajes.length - 1];
    if (!ultimo) return;
    // Las tarjetas se leen desde arriba: ahí dice cuántas son y se guardan todas.
    if (ultimo.de === "yala" && ultimo.tipo === "tarjetas") tarjetas.current?.scrollIntoView({ block: "start", behavior: "smooth" });
    else final.current?.scrollIntoView({ block: "end", behavior: "smooth" });
  }, [mensajes.length, pensando, estado]);

  const escribir = (x: string) => {
    setTexto(x);
    entrada.current?.focus();
  };

  const abrirFormulario = (id: string) => nav().abrir({ tipo: "ia-crear", mensaje: id });
  const falta = (que: CosaQueCrear, d: Dicho): boolean => (que === "gasto_de_grupo" && !d.grupo) || (que === "categoria" && d.esSubcategoria === true && !d.categoria);
  const crear = (que: CosaQueCrear, dicho: Dicho, frase?: string) => {
    const m = mensaje({ de: "yala", tipo: "crear", que, dicho, hecho: false });
    decir(...(frase ? [mensaje({ de: "tu", texto: frase })] : []), m);
    if (que !== "deuda_de_antes" && !falta(que, dicho)) abrirFormulario(m.id);
  };

  const catalogo = (): Catalogo => {
    const activas = (datos.cuentas ?? []).filter((c) => !c.archivada);
    return {
      idioma: lang(),
      divisa: datos.divisaPreferida,
      divisas: [...new Set(activas.map((c) => c.divisa).filter((d): d is string => !!d))],
      categorias: datos.categorias ?? [],
      grupos: grupos.data?.grupos ?? [],
    };
  };

  /** Manda la frase a la IA. `duda`: el mensaje «¿registrar o preguntar?» que se acaba de contestar; la frase ya está dicha. */
  const mandar = async (frase: string, modo: ModoDeChat, duda: string | null = null) => {
    const antes = actuales.current;
    if (duda) quitarMensaje(duda);
    else decir(mensaje({ de: "tu", texto: frase }));
    setPensando(true);
    try {
      const r = await preguntarIA(turnosPara(antes, frase), lang(), zonaDelNavegador(), modo);
      const tarjetas = "tipo" in r && r.tipo === "propuestas";
      // Leer un gasto no gasta una pregunta: va con el cupo de la voz y los textos.
      if (!(tarjetas && modo === "registrar")) setQuedan(anotarPregunta(almacen(), persona));
      if ("respuesta" in r) decir(mensaje({ de: "yala", tipo: "texto", texto: r.respuesta }));
      else if (r.tipo === "propuestas") {
        const visibles = {
          cuentas: new Set((datos.cuentas ?? []).filter((c) => !c.archivada).map((c) => c.id)),
          subcategorias: new Set((datos.categorias ?? []).filter((c) => !c.oculta).flatMap((c) => c.subcategorias.filter((s) => !s.oculta).map((s) => s.id))),
        };
        const borradores = r.captura.propuestas.map((x, i) => borradorDe(propuestaALaVista(x, soloGastos), i, visibles));
        decir(
          borradores.length || r.captura.repetidos.bandeja > 0
            ? mensaje({ de: "yala", tipo: "tarjetas", borradores, repetidos: r.captura.repetidos })
            : mensaje({ de: "yala", tipo: "texto", texto: tCaptura.nada }),
        );
      } else if (r.tipo === "ambiguo") decir(mensaje({ de: "yala", tipo: "ambiguo", frase }));
      else {
        const { loDicho } = await import("./yala-ia/intencion");
        crear(r.que, loDicho(r.que, frase, catalogo()));
      }
    } catch (err) {
      // La frase vuelve a la caja: reintentar es enviarla otra vez, y la conversación no queda con un turno sin respuesta.
      poner(() => antes);
      const e = estadoDeErrorIA(err);
      if (e === "permiso") return permisoRetirado("chat");
      if (!duda) setTexto(frase);
      // El límite del día es de las preguntas; al registrar es el de lo que se lee con IA, y el chat sigue.
      if (e === "dia" && modo !== "registrar") return setQuedan(anotarPregunta(almacen(), persona, true));
      if (e === "dia") return setAviso(tCaptura.limiteDia);
      ponerEstado(e);
    } finally {
      setPensando(false);
      entrada.current?.focus();
    }
  };

  const enviarFrase = async (frase: string) => {
    const limpia = frase.trim();
    if (!limpia || pensando || plan || agotadas) return;
    if (limpia.length > MAX_TEXTO) return ponerEstado("largo");
    setTexto("");
    setAviso(null);
    setBorrada(null);
    ponerEstado(null);
    let modo: ModoDeChat = "auto";
    try {
      const { intencionDe } = await import("./yala-ia/intencion");
      const i = intencionDe(limpia, catalogo());
      if (i.tipo === "crear") return crear(i.que, i.dicho, limpia);
      if (i.tipo === "ambiguo") return decir(mensaje({ de: "tu", texto: limpia }), mensaje({ de: "yala", tipo: "ambiguo", frase: limpia }));
      if (i.tipo !== "duda") modo = i.tipo;
    } catch {
      // Sin las reglas de la página, decide la IA.
    }
    await mandar(limpia, modo);
  };

  const enviar = (e: FormEvent) => {
    e.preventDefault();
    void enviarFrase(texto);
  };
  const teclas = (e: KeyboardEvent<HTMLTextAreaElement>) => {
    if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
      e.preventDefault();
      void enviarFrase(texto);
    }
  };
  const nueva = () => {
    setBorrada(actuales.current);
    poner(() => []);
    setTexto("");
    setAviso(null);
    if (!plan) ponerEstado(null);
    entrada.current?.focus();
  };
  const deshacer = () => {
    if (borrada) poner(() => borrada);
    setBorrada(null);
  };

  const dictado = useDictado({
    onTexto: (x) => {
      setTexto((antes) => (antes.trim() ? `${antes.trimEnd()} ${x}` : x).slice(0, MAX_TEXTO));
      setAviso(ty.revisaDictado);
      entrada.current?.focus();
    },
    onFalla: (f, err) => {
      if (f === "microfono") return setAviso(ty.sinMicrofono);
      if (f === "nada") return setAviso(ty.noOi);
      if (permisoDeVoz.falta(err, () => void dictado.empezar())) return;
      const e = estadoDeErrorIA(err);
      setAviso(e === "dia" ? tCaptura.limiteDia : e === "rafaga" ? tCaptura.limiteRafaga : ty.noTranscribi);
    },
  });

  // ─── Lo abierto encima ─────────────────────────────────────────────────────────────────────────────────────
  const capa = capaDe(paso, "ia-crear");
  const enFormulario = capa ? mensajes.find((m) => m.id === capa.mensaje) : undefined;
  const elFormulario = enFormulario?.de === "yala" && enFormulario.tipo === "crear" && !enFormulario.hecho ? enFormulario : undefined;
  // La conversación cambió por debajo (otro día, otra pestaña): no queda nada que rellenar.
  useEffect(() => {
    if (capa && !elFormulario) nav().cerrarSuya(capa);
  }, [capa, elFormulario]);
  const cambiarMensaje = (id: string, f: (m: Mensaje) => Mensaje) => poner((xs) => xs.map((m) => (m.id === id ? f(m) : m)));
  const guardado = (id: string, dice: string) => {
    cambiarMensaje(id, (m) => (m.de === "yala" && m.tipo === "crear" ? { ...m, hecho: true } : m));
    nav().cerrarSuya(capa);
    onToast(dice);
    grupos.load();
    onCambio();
  };
  const completar = (id: string, mas: Dicho) => {
    cambiarMensaje(id, (m) => (m.de === "yala" && m.tipo === "crear" ? { ...m, dicho: { ...m.dicho, ...mas } } : m));
    abrirFormulario(id);
  };

  const vacia = mensajes.length === 0;
  const visibles = (datos.cuentas ?? []).filter((c) => !c.archivada);

  const chips = (xs: { clave: string; texto: string; al: () => void }[], etiqueta: string) => (
    <div className="ia-sug" role="group" aria-label={etiqueta}>
      {xs.map((x) => (
        <button key={x.clave} type="button" className="btn-s ia-chip" onClick={x.al} disabled={pensando}>
          {x.texto}
        </button>
      ))}
    </div>
  );

  /** Lo que contesta Yala. `ultimo`: solo el último ofrece botones; los de antes ya se contestaron. */
  const respuesta = (m: Extract<Mensaje, { de: "yala" }>, ultimo: boolean): ReactNode => {
    if (m.tipo === "texto") return <Respuesta texto={m.texto} />;
    if (m.tipo === "ambiguo") {
      return (
        <>
          <p>{ty.ambiguo}</p>
          {ultimo && !agotadas && !plan
            ? chips(
                [
                  { clave: "si", texto: ty.registrar, al: () => void mandar(m.frase, "registrar", m.id) },
                  { clave: "no", texto: ty.soloPreguntar, al: () => void mandar(m.frase, "preguntar", m.id) },
                ],
                ty.ambiguo,
              )
            : null}
        </>
      );
    }
    if (m.tipo === "camino") {
      const opciones =
        m.camino === "crear"
          ? COSAS.map((c) => ({ clave: c.que, texto: c.texto, al: () => crear(c.que, {}, c.texto) }))
          : m.camino === "anotar"
            ? ty.anotarBien.slice(0, 3).map((e) => ({ clave: e.texto, texto: e.texto, al: () => escribir(e.texto) }))
            : (sugeridas ?? RESPALDO()).slice(0, 3).map((s) => ({ clave: s, texto: s, al: () => void enviarFrase(s) }));
      return (
        <>
          <p>{DICE[m.camino].yala}</p>
          {ultimo && !agotadas ? chips(opciones, DICE[m.camino].yala) : null}
        </>
      );
    }
    if (m.tipo === "crear") {
      if (m.hecho) return <p>{ty.listo}</p>;
      if (m.que === "deuda_de_antes") {
        const g = m.dicho.grupo;
        return (
          <>
            <p>{ty.deudaDeAntes}</p>
            {chips([{ clave: "ver", texto: g ? ty.verGrupo : t.app.grupos, al: () => nav().ir(escribirDireccion({ sec: "grupos", id: g }, "panel")) }], ty.verGrupo)}
          </>
        );
      }
      if (m.que === "gasto_de_grupo" && !m.dicho.grupo) {
        const activos = (grupos.data?.grupos ?? []).filter((g) => !g.archivado);
        if (grupos.data && activos.length === 0) return <p>{ty.sinGrupos}</p>;
        return (
          <>
            <p>{grupos.error && !grupos.data ? t.grp.noDisponible : ty.enQueGrupo}</p>
            {chips(activos.map((g) => ({ clave: g.id, texto: g.nombre || t.grp.sinNombre, al: () => completar(m.id, { grupo: g.id }) })), ty.enQueGrupo)}
          </>
        );
      }
      if (m.que === "categoria" && m.dicho.esSubcategoria && !m.dicho.categoria) {
        const suyas = (datos.categorias ?? []).filter((c) => !c.oculta);
        return (
          <>
            <p>{ty.elegirCategoria}</p>
            {chips(suyas.map((c) => ({ clave: c.id, texto: named(c.nombre), al: () => completar(m.id, { categoria: c.id }) })), ty.elegirCategoria)}
          </>
        );
      }
      return (
        <>
          <p>{ty.propioAbro}</p>
          {chips([{ clave: "abrir", texto: ty.abrirOtraVez, al: () => abrirFormulario(m.id) }], ty.abrirOtraVez)}
        </>
      );
    }
    return null;
  };

  let cartel: ReactNode = null;
  if (estado && plan) {
    cartel = (
      <div className="ia-plan" role="status">
        <Sparkles aria-hidden={true} focusable={false} />
        <b>{tIa.proTitulo}</b>
        <p>{textoDeEstado(estado)}</p>
        <CandadoProIPhone />
      </div>
    );
  } else if (estado) {
    cartel = (
      <div className="ia-msg yala" role="alert">
        <Gota estado="iaNoPudo" lado={44} mov="gesto" />
        <div className="ia-txt ia-error">
          <p>{textoDeEstado(estado)}</p>
          {estado === "no_disponible" || estado === "rafaga" ? (
            <button className="btn-s btn-xs" type="button" onClick={() => void enviarFrase(texto)} disabled={!texto.trim() || pensando}>
              <RotateCcw aria-hidden={true} focusable={false} />
              {tIa.reintentar}
            </button>
          ) : null}
        </div>
      </div>
    );
  }

  return (
    <section className={vacia ? "ia vacia" : "ia"} aria-label={t.app.ia}>
      {vacia ? null : (
        <div className="ia-top">
          <button className="btn-s btn-xs" type="button" onClick={nueva} disabled={pensando}>
            <SquarePen aria-hidden={true} focusable={false} />
            {tIa.nueva}
          </button>
        </div>
      )}

      <div className="ia-log" role="log" aria-live="polite" aria-busy={pensando}>
        {vacia ? (
          <div className="ia-vacia">
            <Gota lado={96} mov="saluda" amplia />
            {plan ? null : <h2>{ty.saludo}</h2>}
            {plan ? null : (
              <div className="ia-caminos">
                {CAMINOS.map(({ camino, titulo, texto: detalle, Icono }) => (
                  <button
                    key={camino}
                    type="button"
                    data-camino={camino}
                    onClick={() => {
                      setBorrada(null);
                      decir(mensaje({ de: "tu", texto: DICE[camino].persona }), mensaje({ de: "yala", tipo: "camino", camino }));
                    }}
                  >
                    <Icono aria-hidden={true} focusable={false} />
                    <span>
                      <b>{titulo}</b>
                      <small>{detalle ?? (camino === "preguntar" ? (sugeridas?.[0] ?? tIa.sugerida1) : ty.crearBien[0]!.texto)}</small>
                    </span>
                  </button>
                ))}
              </div>
            )}
          </div>
        ) : (
          mensajes.map((m, i) =>
            m.de === "tu" ? (
              <div key={m.id} className="ia-msg tuyo">
                <span className="solo-lectores">{tIa.tu}: </span>
                {m.texto}
              </div>
            ) : m.tipo === "tarjetas" ? (
              <div key={m.id} className="ia-msg yala ia-tarjetas" ref={i === mensajes.length - 1 ? tarjetas : undefined}>
                <Gota lado={36} mov="quieta" />
                <div className="ia-txt">
                  <CapturaIA
                    modo="texto"
                    onModo={() => undefined}
                    cuentas={visibles}
                    categorias={datos.categorias}
                    divisaPreferida={datos.divisaPreferida}
                    onGuardado={onCambio}
                    onTerminado={onCambio}
                    onAMano={() => undefined}
                    onCerrar={() => undefined}
                    onEnBandeja={() => undefined}
                    chat={{
                      borradores: m.borradores,
                      repetidos: m.repetidos,
                      onBorradores: (bs) =>
                        // Las descartó todas: no queda nada que enseñar.
                        bs.length === 0 && m.repetidos.bandeja === 0 ? quitarMensaje(m.id) : cambiarMensaje(m.id, (x) => (x.de === "yala" && x.tipo === "tarjetas" ? { ...x, borradores: bs } : x)),
                    }}
                  />
                </div>
              </div>
            ) : (
              <div key={m.id} className="ia-msg yala">
                <Gota lado={36} mov="quieta" />
                <div className="ia-txt">
                  <span className="solo-lectores">{t.app.ia}: </span>
                  {respuesta(m, i === mensajes.length - 1 && !pensando)}
                </div>
              </div>
            ),
          )
        )}
        {pensando ? (
          <div className="ia-msg yala" role="status">
            <Gota estado="pensando" lado={44} mov="gesto" />
            <p className="ia-txt ia-pensando">{tIa.pensando}</p>
          </div>
        ) : null}
        {cartel}
      </div>

      <div className="ia-pie">
        {borrada ? (
          <div className="ia-borrada" role="status">
            <span>{ty.borrada}</span>
            <button className="btn-s btn-xs" type="button" onClick={deshacer}>
              {ty.deshacer}
            </button>
          </div>
        ) : null}
        {plan ? null : agotadas ? (
          <p className="ia-agotadas" role="status">
            {ty.agotadas}
          </p>
        ) : (
          <>
            <div className="ia-ayudas">
              <button type="button" className="ia-ayuda" aria-haspopup="dialog" onClick={() => setAyuda("como")}>
                <CircleHelp aria-hidden={true} focusable={false} />
                {ty.comoBoton}
              </button>
              <button type="button" className="ia-ayuda" aria-haspopup="dialog" onClick={() => setAyuda("temas")}>
                <MessagesSquare aria-hidden={true} focusable={false} />
                {ty.temas}
              </button>
            </div>
            <form className="ia-caja" onSubmit={enviar}>
              {dictado.fase === "grabando" ? (
                <p className="ia-oyendo" role="status">
                  <span aria-hidden="true" />
                  {ty.escuchando}
                  <span role="timer" aria-live="off">
                    {reloj(dictado.segundos)}
                  </span>
                </p>
              ) : (
                <textarea
                  ref={entrada}
                  value={texto}
                  rows={1}
                  maxLength={MAX_TEXTO}
                  placeholder={dictado.fase === "escribiendo" ? ty.transcribiendo : tIa.placeholder}
                  aria-label={tIa.placeholder}
                  aria-busy={dictado.fase === "escribiendo"}
                  onChange={(e) => {
                    setTexto(e.target.value);
                    setAviso(null);
                  }}
                  onKeyDown={teclas}
                />
              )}
              {dictado.puede ? (
                <button
                  type="button"
                  className={dictado.fase === "grabando" ? "ia-mic on" : "ia-mic"}
                  disabled={pensando || dictado.fase === "escribiendo"}
                  aria-label={dictado.fase === "grabando" ? tCaptura.detener : ty.dictar}
                  title={dictado.fase === "grabando" ? tCaptura.detener : ty.dictar}
                  onClick={() => {
                    setAviso(null);
                    if (dictado.fase === "grabando") dictado.parar();
                    else void permisoDeVoz.con(() => void dictado.empezar());
                  }}
                >
                  {dictado.fase === "grabando" ? <Square aria-hidden={true} focusable={false} /> : <Mic aria-hidden={true} focusable={false} />}
                </button>
              ) : null}
              <button type="submit" className="ia-enviar" disabled={!texto.trim() || pensando || dictado.fase !== "quieto"} aria-label={tIa.enviar} title={tIa.enviar}>
                <ArrowUp aria-hidden={true} focusable={false} />
              </button>
            </form>
            {aviso ? (
              <p className="ia-nota" role="status">
                {aviso}
              </p>
            ) : null}
            {quedan <= AVISO_DESDE ? (
              <p className="ia-nota ia-quedan" role="status">
                {ty.quedan(quedan)}
              </p>
            ) : null}
          </>
        )}
        <p className="ia-nota">
          {ty.puedeFallar} {ty.seBorra}
        </p>
      </div>
      <div className="ia-fin" ref={final} />

      {hojaPermiso}
      {ayuda === "como" ? (
        <ComoPedirle
          onClose={() => setAyuda(null)}
          onElegir={(x) => {
            setAyuda(null);
            setTexto(x);
          }}
        />
      ) : null}
      {ayuda === "temas" ? (
        <Temas
          onClose={() => setAyuda(null)}
          onEscribir={(x) => {
            setAyuda(null);
            setTexto(x);
          }}
          onEnviar={(x) => {
            setAyuda(null);
            void enviarFrase(x);
          }}
        />
      ) : null}
      {elFormulario ? (
        <Formulario
          key={elFormulario.id}
          que={elFormulario.que}
          dicho={elFormulario.dicho}
          divisa={datos.divisaPreferida}
          cuentas={datos.cuentas}
          categorias={datos.categorias}
          miNombre={grupos.data?.miNombre ?? null}
          onCerrar={() => nav().cerrar()}
          onGuardado={(dice) => guardado(elFormulario.id, dice)}
        />
      ) : null}
    </section>
  );
}
