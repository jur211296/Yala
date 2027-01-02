/**
 * Dividir una boleta ítem por ítem (paridad 4/9, YAL-585): el flujo «Dividir una boleta» de la app
 * (`Yala/App/Views/DividirBoleta/`) y el «Desde un recibo» de Grupos, en una sola hoja de tres pasos.
 *
 * 1. **Origen**: una foto de la boleta (con la frase opcional de quién comió qué), una nota de voz, o a mano; en un grupo, también
 *    escribiéndolo («Apuntar con Yala IA», YAL-936). Lo dictado o escrito en un grupo que no deja dudas va directo al paso 3. Y entre
 *    quiénes: en un grupo, sus miembros; desde Personas, «Yo» y los nombres que se escriban (tengan Yala o no).
 * 2. **Revisar**: cada línea con quién la consumió (sin nadie, «entre todos») y los extras (propina, servicio, impuestos,
 *    descuentos) con cómo entran. Las cifras las calcula `repartoDeBoleta` (`worker/groupsWrite.ts`) en céntimos.
 * 3. **Reparto**: cuánto le toca a cada quien y quién pagó. En un grupo se guarda como UN gasto con cuotas exactas,
 *    igual que en el iPhone (`/api/grupos/gasto-exacto`, YAL-597); desde Personas, tu parte abre «Nuevo registro» ya
 *    rellenado, o va a la Bandeja (`/api/borradores`), y lo de los demás no entra en tus registros. El detalle de cada quien
 *    y la imagen para compartir viven en `boleta/`.
 *
 * La IA solo lee líneas y NOMBRES; quién es quién lo decide la página (`personasDeLinea`), como `ReceiptPeopleMatcher`: la
 * lista de personas no sale del navegador.
 */
import "./grupos-detalle.css";
import "./dividir-boleta.css";
import { Camera, Check, ChevronDown, Mic, MessageSquareText, PencilLine, Plus, Share2, Square, Trash2, X } from "lucide-react";
import { useEffect, useMemo, useRef, useState } from "react";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import {
  centimos,
  consumoDeBoleta,
  esExtra,
  faltaEnDivision,
  lineasDeBoleta,
  plegarNombre as plegar,
  repartoDeBoleta,
  sumaLeida,
  totalDeBoleta,
  type Entre,
  type LineaDeBoleta,
  type PersonaDeBoleta,
  type RepartoDeExtra,
  type TipoDeLinea,
} from "../../worker/groupsWrite";
import { lang, locale, texts } from "../i18n";
import { tBoleta as tb } from "../i18n/areas/grupos";
import { tAyuda } from "../i18n/areas/grupos-ayuda";
import { enviarDesdeHoja, useHojaViva } from "./envioDesdeHoja";
import { usePermiso } from "./yala-ia/Permiso";
import { ApiError, boletaDeFoto, boletaDeTexto, boletaDeVoz, estadoDeCaptura, postJson, type GrupoDetalle, type RespuestaDeBoleta } from "./api";
import { idiomaDeVoz } from "./preferencias";
import { nombreDeAudio, textoDeEstadoCaptura, VOZ_MAX_SEGUNDOS, zonaDelNavegador } from "./apuntar/CapturaIA";
import { fotoReducida } from "./apuntar/imagen";
import type { InicialDeRegistro } from "./Apuntar";
import { Avatar } from "./Avatar";
import { CompartirBoleta } from "./boleta/CompartirBoleta";
import { contenidoDeBoleta, renglonesDeBoleta, type ContenidoDeBoleta } from "./boleta/contenido";
import { EditorDeLinea } from "./boleta/EditorDeLinea";
import { contigo, descripcionLeida, quedaClaro } from "./boleta/leido";
import { alDia, GENTE_MAX, NOMBRE_MAX, porcentajeEscrito } from "./boleta/lineas";
import { instantFor, moneyCompleto, todayKey } from "./format";
import { Hoja } from "./Hoja";
import { importeValido } from "./importe";
import { MontoCompleto } from "./Monto";
import { enOrden } from "../../../../shared-core/src/logic/groupSplit";

const t = texts();

export type Destino = { tipo: "grupo"; grupo: GrupoDetalle } | { tipo: "personas"; divisa: string };

/** `texto`: el monto como se escribe; `pct`, el % de una propina o un servicio. */
type Linea = LineaDeBoleta & { id: number; texto: string; pct?: string };
type Fuente = "foto" | "voz" | "texto" | "mano";
type Paso = "origen" | "revisar" | "resultado";

const YO = "yo";
/** `CAPTURA_TEXTO_MAX` del Worker. */
const ESCRITO_MAX = 1000;
const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD).sort();

// ─── La hoja ─────────────────────────────────────────────────────────────────────────────────────────────────

const nombreDeTipo = (tipo: TipoDeLinea): string =>
  ({
    item: "",
    tip: tb.propina,
    tax: tb.impuestos,
    service: tb.servicio,
    discount: tb.descuento,
  })[tipo];
const lineaVacia = (): LineaDeBoleta => ({
  descripcion: "",
  importe: 0,
  tipo: "item",
  personas: [],
  reparto: "fuera",
});
const reloj = (s: number) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;

export function DividirBoleta({
  destino,
  miNombre = "",
  conIA = false,
  onRegistrar,
  onClose,
  onDone,
}: {
  destino: Destino;
  /** Cómo sales en la imagen para compartir. Vacío: se escribe allí. */
  miNombre?: string;
  /** Desde «Apuntar con Yala IA» de un grupo: empieza por escribirlo. */
  conIA?: boolean;
  /** Abre «Nuevo registro» con tu parte puesta; `alGuardar`, cuando se guardó. Sin él (cuenta solo de Grupos), no se registra. */
  onRegistrar?: (inicial: InicialDeRegistro, alGuardar: () => void) => void;
  onClose: () => void;
  onDone: (msg: string) => void;
}) {
  const grupo = destino.tipo === "grupo" ? destino.grupo : null;
  const enGrupo = grupo !== null;
  /** Un id por hoja abierta: si el envío se repite, el gateway no duplica ningún gasto. */
  const id = useRef(crypto.randomUUID()).current;
  const viva = useHojaViva();
  const [paso, setPaso] = useState<Paso>("origen");
  const [fuente, setFuente] = useState<Fuente>(conIA && enGrupo ? "texto" : "foto");
  const [foto, setFoto] = useState<string | null>(null);
  const [frase, setFrase] = useState("");
  const [escrito, setEscrito] = useState("");
  /** Se llegó al reparto sin pasar por la revisión: no había nada que revisar. */
  const [directo, setDirecto] = useState(false);
  const [audio, setAudio] = useState<Blob | null>(null);
  const [grabando, setGrabando] = useState(false);
  const [segundos, setSegundos] = useState(0);
  const [nombre, setNombre] = useState("");
  const [invitados, setInvitados] = useState<{ clave: string; nombre: string }[]>([]);
  const [fuera, setFuera] = useState<string[]>([]);
  const [lineas, ponerLineas] = useState<Linea[]>([]);
  const setLineas = (f: Linea[] | ((ls: Linea[]) => Linea[])) => ponerLineas((ls) => alDia(typeof f === "function" ? f(ls) : f));
  const [compartiendo, setCompartiendo] = useState(false);
  /** Tu parte ya se guardó desde «Nuevo registro»: no se ofrece otra vez. */
  const [registrada, setRegistrada] = useState(false);
  const [comercio, setComercio] = useState<string | null>(null);
  const [impreso, setImpreso] = useState<number | null>(null);
  const [sinCasar, setSinCasar] = useState<string[]>([]);
  const [divisa, setDivisa] = useState(grupo ? (grupo.divisa ?? grupo.divisas[0] ?? "PEN") : destino.tipo === "personas" ? destino.divisa : "PEN");
  const [pagadoPor, setPagadoPor] = useState("");
  const [descripcion, setDescripcion] = useState("");
  const [fecha, setFecha] = useState(todayKey());
  const [ocupado, setOcupado] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);
  const siguiente = useRef(1);
  const grabadora = useRef<MediaRecorder | null>(null);
  const trozos = useRef<Blob[]>([]);
  const temporizador = useRef<number | null>(null);
  const entradaFoto = useRef<HTMLInputElement>(null);
  const puedeGrabar = typeof MediaRecorder !== "undefined" && !!navigator.mediaDevices?.getUserMedia;
  const urlAudio = useMemo(() => (audio ? URL.createObjectURL(audio) : null), [audio]);

  // Al salir de la hoja se suelta el micrófono y la grabación.
  useEffect(() => () => parar(true), []);
  useEffect(() => () => (urlAudio ? URL.revokeObjectURL(urlAudio) : undefined), [urlAudio]);

  // Las personas, en orden: en un grupo, sus miembros (menos los quitados); si no, «Yo» y los nombres escritos.
  // Al escribirlo, quiénes van lo dice la frase: cuentan todos.
  const personas: PersonaDeBoleta[] = useMemo(() => {
    if (grupo)
      return grupo.miembros
        .filter((m) => fuente === "texto" || !fuera.includes(m.clave))
        .map((m) => ({
          clave: m.clave,
          nombre: m.esTu ? t.grp.tu : m.nombre || t.grp.sinNombre,
          esTu: m.esTu,
        }));
    return [{ clave: YO, nombre: tb.yo, esTu: true }, ...invitados.map((x) => ({ ...x, esTu: false }))];
  }, [grupo, fuera.join("|"), invitados, fuente === "texto"]);
  const claves = personas.map((p) => p.clave);
  const yo = personas.find((p) => p.esTu);
  const nombreDe = (clave: string) => personas.find((p) => p.clave === clave)?.nombre ?? "";
  const entre: Entre = enGrupo ? "comensales" : "todos";
  // En un grupo se reparte en el orden de la app, que decide a quién le toca el céntimo que sobra; en pantalla sigues primero.
  const enTurno = grupo ? enOrden(claves, grupo.ordenReparto) : claves;
  const reparto = useMemo(() => repartoDeBoleta(lineas, enTurno, entre), [lineas, enTurno.join("|"), entre]);
  const total = totalDeBoleta(lineas);
  const leida = sumaLeida(lineas, impreso);

  // ─── Origen ────────────────────────────────────────────────────────────────────────────────────────────────

  const anadirPersona = () => {
    const n = nombre.replace(/\s+/g, " ").trim();
    if (!n) return;
    const corto = [...n].slice(0, NOMBRE_MAX).join("").trim();
    if ([tb.yo, ...invitados.map((x) => x.nombre)].some((x) => plegar(x) === plegar(corto))) return setAviso(tb.nombreRepetido);
    // Con clave propia y no por posición: al quitar a alguien, los demás conservan su color y sus líneas.
    setInvitados((xs) => [...xs, { clave: `p${siguiente.current++}`, nombre: corto }]);
    setNombre("");
    setAviso(null);
  };

  const alElegirFoto = async (archivo: File | undefined) => {
    if (!archivo) return;
    setAviso(null);
    const url = await fotoReducida(archivo);
    setFoto(url);
    if (!url) setAviso(tb.noLei);
  };

  function parar(soltar = false) {
    if (temporizador.current !== null) window.clearInterval(temporizador.current);
    temporizador.current = null;
    const g = grabadora.current;
    if (g && g.state !== "inactive") {
      if (soltar) g.onstop = null;
      g.stop();
    }
    g?.stream.getTracks().forEach((p) => p.stop());
    grabadora.current = null;
    setGrabando(false);
  }

  const grabar = async () => {
    setAviso(null);
    setAudio(null);
    let stream: MediaStream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    } catch {
      return setAviso(tb.noLei);
    }
    const g = new MediaRecorder(stream);
    trozos.current = [];
    g.ondataavailable = (e) => {
      if (e.data.size > 0) trozos.current.push(e.data);
    };
    g.onstop = () => {
      if (trozos.current.length) setAudio(new Blob(trozos.current, { type: g.mimeType || "audio/webm" }));
    };
    grabadora.current = g;
    g.start();
    setSegundos(0);
    setGrabando(true);
    const inicio = Date.now();
    temporizador.current = window.setInterval(() => {
      const s = Math.floor((Date.now() - inicio) / 1000);
      setSegundos(s);
      if (s >= VOZ_MAX_SEGUNDOS) parar();
    }, 250);
  };

  const conId = (ls: LineaDeBoleta[]): Linea[] =>
    ls.map((l) => ({
      ...l,
      id: siguiente.current++,
      texto: l.importe ? l.importe.toFixed(2) : "",
    }));

  const empezar = (leida: RespuestaDeBoleta | null) => {
    let listo = false;
    if (leida) {
      const dicho = !enGrupo ? "" : fuente === "texto" ? escrito : fuente === "voz" ? (leida.transcripcion ?? "") : "";
      const r = dicho ? contigo(leida, dicho) : leida;
      const { lineas: ls, sinCasar: sc } = lineasDeBoleta(r.lineas, personas, !enGrupo);
      setLineas(conId(ls));
      setSinCasar(sc);
      setComercio(r.comercio);
      setImpreso(r.totalImpreso);
      // Un gasto de grupo puede ir en cualquier moneda de la app (GRU-09): 60 dólares no son 60 soles.
      if (r.divisa && (DIVISAS.includes(r.divisa) || grupo?.divisas.includes(r.divisa))) setDivisa(r.divisa);
      listo = dicho !== "" && quedaClaro({ lineas: ls, sinCasar: sc, impreso: r.totalImpreso, personas: enTurno, entre });
      setDescripcion(listo ? descripcionLeida(r.comercio, ls) : "");
    } else {
      setLineas(conId([lineaVacia()]));
      setSinCasar([]);
      setComercio(null);
      setImpreso(null);
    }
    setPagadoPor(yo?.clave ?? claves[0] ?? "");
    setRegistrada(false);
    setDirecto(listo);
    setPaso(listo ? "resultado" : "revisar");
  };

  const { hoja: hojaPermiso, ...permiso } = usePermiso("captura");
  const repartir = () => {
    if (ocupado || grabando) return;
    if (personas.length < 2) return setAviso(tb.faltaGente);
    if (!enGrupo && personas.length > GENTE_MAX) return setAviso(tb.maxGente(GENTE_MAX));
    setAviso(null);
    if (fuente === "mano") return empezar(null);
    void permiso.con(() => void leer());
  };

  const leer = async () => {
    const idioma = lang();
    const zona = zonaDelNavegador();
    let pedido: () => Promise<RespuestaDeBoleta>;
    if (fuente === "foto") {
      if (!foto) return;
      pedido = () => boletaDeFoto(foto, frase.trim(), divisa, idioma, zona);
    } else if (fuente === "texto") {
      if (!escrito.trim()) return;
      pedido = () => boletaDeTexto(escrito.trim(), divisa, idioma, zona);
    } else {
      if (!audio) return;
      pedido = () => boletaDeVoz(audio, nombreDeAudio(audio.type), divisa, idiomaDeVoz(), zona);
    }
    setOcupado(true);
    try {
      const r = await pedido();
      if (r.lineas.length === 0) setAviso(`${tb.sinLineasTitulo}. ${fuente === "texto" ? tAyuda.sinLineas : tb.sinLineas}`);
      else empezar(r);
    } catch (err) {
      if (permiso.falta(err, () => void leer())) return;
      setAviso(err instanceof ApiError ? textoDeEstadoCaptura(estadoDeCaptura(err)) : tb.noLei);
    } finally {
      setOcupado(false);
    }
  };

  // ─── Revisar ───────────────────────────────────────────────────────────────────────────────────────────────

  const cambiar = (lid: number, f: (l: Linea) => Linea) => setLineas((ls) => ls.map((l) => (l.id === lid ? f(l) : l)));
  const quitar = (lid: number) => setLineas((ls) => ls.filter((l) => l.id !== lid));
  const alternar = (l: Linea, clave: string) => {
    const tiene = l.personas.includes(clave);
    cambiar(l.id, (x) => {
      const quedan = tiene ? x.personas.filter((p) => p !== clave) : claves.filter((c) => c === clave || x.personas.includes(c));
      // Quien sale de la línea se lleva su porción, su % o su monto; con una sola persona no hay nada que partir.
      const { [clave]: _, ...valores } = x.division?.valores ?? {};
      return { ...x, todos: false, personas: quedan, division: x.division && quedan.length > 1 ? { ...x.division, valores } : undefined };
    });
  };
  const escribirImporte = (lid: number, texto: string) => cambiar(lid, (x) => ({ ...x, texto, importe: importeValido(texto) ?? 0 }));
  const anadirLinea = () => setLineas((ls) => [...ls, ...conId([lineaVacia()])]);
  const anadirRecargo = (tipo: "tip" | "service", pct: number) =>
    setLineas((ls) => [
      ...ls,
      ...conId([
        {
          descripcion: nombreDeTipo(tipo),
          importe: 0,
          tipo,
          porcentaje: pct,
          personas: [],
          // En un grupo se elige cómo entra cada extra; desde Personas, la que añades tú entra según lo consumido.
          reparto: enGrupo ? "fuera" : "proporcional",
        },
      ]),
    ]);
  const escribirPct = (lid: number, texto: string) => cambiar(lid, (x) => ({ ...x, pct: texto, porcentaje: porcentajeEscrito(texto) ?? 0 }));
  /** Un extra pasa de % a monto con la cifra que tenía, y de monto a % con el que le corresponde. */
  const enPorcentaje = (l: Linea, si: boolean) =>
    cambiar(l.id, (x) => {
      if (!si) return { ...x, porcentaje: undefined, pct: undefined };
      const base = consumoDeBoleta(lineas);
      const pct = base > 0 ? Math.min(100, Math.round((centimos(x.importe) / base) * 10_000) / 100) : 0;
      return { ...x, porcentaje: pct, pct: pct ? String(pct) : "" };
    });

  const consumo = lineas.filter((l) => !esExtra(l.tipo));
  const extras = lineas.filter((l) => esExtra(l.tipo));
  const importesBien = lineas.every((l) => (l.porcentaje === undefined ? importeValido(l.texto) !== null : l.porcentaje > 0));
  const partidasBien = lineas.every((l) => faltaEnDivision(l) === 0);
  const verReparto = () => {
    if (!importesBien || !partidasBien || !reparto) return;
    setDescripcion((d) => d || descripcionLeida(comercio, lineas) || tb.boleta);
    setAviso(null);
    setDirecto(false);
    setPaso("resultado");
  };

  // ─── Reparto ───────────────────────────────────────────────────────────────────────────────────────────────

  const parteDe = (clave: string) => (reparto ?? []).find((x) => x.persona === clave)?.centimos ?? 0;
  const miParte = yo ? parteDe(yo.clave) : 0;
  const deudores = personas.filter((p) => !p.esTu && parteDe(p.clave) > 0);

  const dinero = (c: number) => moneyCompleto(c / 100, divisa);
  const tonoDe = (clave: string) => personas.findIndex((p) => p.clave === clave);
  const partida = { lineas, claves: enTurno, entre, dinero, nombreDeTipo, idioma: locale(), tb };
  const renglones = paso === "resultado" ? renglonesDeBoleta(partida) : null;
  const nombreDeLaBoleta = (enGrupo ? descripcion.trim() : comercio) || tb.boleta;
  /** Para la imagen, quien la envía sale con su nombre. */
  const contenido = useMemo(
    () =>
      (mio: string): ContenidoDeBoleta | null =>
        contenidoDeBoleta(partida, {
          personas: personas.map((p, i) => ({ clave: p.clave, nombre: p.esTu ? mio : p.nombre, tono: i })),
          parteDe,
          pagadoPor,
          titulo: nombreDeLaBoleta,
          fecha: new Intl.DateTimeFormat(locale(), { dateStyle: "long" }).format(new Date()),
        }),
    [lineas, reparto, personas, pagadoPor, nombreDeLaBoleta, divisa],
  );
  const suNombre = grupo?.miembros.find((m) => m.esTu)?.nombre || miNombre;

  const errorDeGrupo = (err: unknown) => {
    const b = err instanceof ApiError ? err.body : {};
    return b.error === "limite" ? (t.grp.errores.limite ?? t.grp.errores.otro!) : t.grp.errores.otro!;
  };

  const guardarEnGrupo = async () => {
    if (!grupo || !reparto || ocupado) return;
    setOcupado(true);
    setAviso(null);
    const cuerpo = {
      grupo: grupo.id,
      id,
      descripcion: (descripcion.trim() || tb.boleta).slice(0, 120),
      importe: total / 100,
      divisa,
      pagadoPor,
      fecha: instantFor(fecha),
      cuotas: reparto.map((x) => ({
        persona: x.persona,
        importe: x.centimos / 100,
      })),
    };
    // Si la hoja se cierra mientras se guarda y falla, el aviso general lo dice (YAL-564). Mismo id: reintentar no duplica.
    await enviarDesdeHoja({
      viva,
      titulo: tb.titulo,
      detalle: `${cuerpo.descripcion} · ${moneyCompleto(cuerpo.importe, divisa)}`,
      enviar: async () => {
        await postJson("/api/grupos/gasto-exacto", cuerpo);
        onDone(t.grp.gastoHecho);
      },
      alFallar: (err) => setAviso(errorDeGrupo(err)),
      textoDe: errorDeGrupo,
      hecho: t.grp.gastoHecho,
    });
    setOcupado(false);
  };

  /** «Registrar mi parte» abre «Nuevo registro» ya rellenado, encima de esta hoja (NUEVO-52). */
  const registrarMiParte = () => {
    if (!onRegistrar || !miParte || registrada || ocupado) return;
    onRegistrar({ importe: miParte / 100, divisa, descripcion: nombreDeLaBoleta.slice(0, 120) }, () => setRegistrada(true));
  };

  const mandarMiParte = async () => {
    if (!miParte || registrada || ocupado) return;
    setOcupado(true);
    setAviso(null);
    const cuerpo = { tipo: "gasto", importe: miParte / 100, divisa, descripcion: (comercio || tb.boleta).slice(0, 120), fecha: todayKey(), cuenta: null, subcategoria: null };
    // El borrador no lleva id propio: reenviarlo podría duplicarlo, así que el aviso no ofrece reintentar.
    await enviarDesdeHoja({
      viva,
      titulo: tb.titulo,
      detalle: `${cuerpo.descripcion} · ${moneyCompleto(cuerpo.importe, divisa)}`,
      enviar: async () => {
        await postJson("/api/borradores", cuerpo);
        onDone(tb.enBandeja);
      },
      alFallar: () => setAviso(tb.noGuardada),
      textoDe: () => tb.noGuardada,
      reintentable: false,
    });
    setOcupado(false);
  };

  // ─── Pintar ────────────────────────────────────────────────────────────────────────────────────────────────

  const titulo = paso === "origen" ? (conIA ? tAyuda.apuntar : tb.titulo) : paso === "revisar" ? tb.revisa : tb.reparto;
  const alEnviar =
    paso === "origen" ? () => repartir() : paso === "revisar" ? verReparto : enGrupo ? () => void guardarEnGrupo() : registrarMiParte;
  const error = aviso ? (
    <p className="err" role="alert">
      {aviso}
    </p>
  ) : null;

  const filaDeLinea = (l: Linea) => (
    <div className="bol-fila">
      <input
        className="bol-desc"
        value={l.descripcion}
        onChange={(e) => cambiar(l.id, (x) => ({ ...x, descripcion: e.target.value }))}
        placeholder={esExtra(l.tipo) ? nombreDeTipo(l.tipo) : t.app.descripcion}
        aria-label={t.app.descripcion}
        maxLength={120}
      />
      {l.porcentaje === undefined ? (
        <input
          className="bol-imp"
          inputMode="decimal"
          placeholder="0.00"
          value={l.texto}
          aria-label={t.app.importe}
          aria-invalid={importeValido(l.texto) === null}
          onChange={(e) => escribirImporte(l.id, e.target.value)}
        />
      ) : (
        <span className="bol-pct">
          <input
            className="bol-imp"
            inputMode="decimal"
            placeholder="0"
            maxLength={6}
            value={l.pct ?? String(l.porcentaje)}
            aria-label={tb.porcentaje}
            aria-invalid={l.porcentaje === 0}
            onChange={(e) => escribirPct(l.id, e.target.value)}
          />
          <span aria-hidden="true">%</span>
        </span>
      )}
      <button className="ib" type="button" aria-label={tb.quitar(l.descripcion || nombreDeTipo(l.tipo) || t.app.importe)} onClick={() => quitar(l.id)}>
        <Trash2 aria-hidden={true} focusable={false} />
      </button>
    </div>
  );

  const chipsDePersonas = (l: Linea) =>
    personas.map((p) => (
      <button
        key={p.clave}
        type="button"
        className={`chip${l.personas.includes(p.clave) ? " on" : ""}`}
        aria-pressed={l.personas.includes(p.clave)}
        onClick={() => alternar(l, p.clave)}
      >
        {p.nombre}
      </button>
    ));

  return (
    <>
    <Hoja className="boleta" etiqueta={titulo} onClose={onClose} onSubmit={alEnviar}>
      <h2>
        {titulo}
        <button
          className="btn-s"
          type="button"
          onClick={paso === "origen" ? onClose : () => (setAviso(null), setPaso(paso === "resultado" ? "revisar" : "origen"))}
        >
          {paso === "origen" ? t.app.cancelar : paso === "resultado" && directo ? tAyuda.ajustar : tb.volver}
        </button>
      </h2>

      {paso === "origen" ? (
        <>
          <p className="note-y bol-pista">{fuente === "texto" ? tAyuda.saludo : enGrupo ? tb.pistaGrupo : tb.pista}</p>
          <div className={`psegs bol-fuentes${enGrupo ? " cuatro" : ""}`} role="radiogroup" aria-label={tb.titulo}>
            {(
              [
                ...(enGrupo && conIA ? ([["texto", tAyuda.escribirlo, MessageSquareText]] as const) : []),
                ["foto", tb.foto, Camera],
                ["voz", tb.dictar, Mic],
                ...(enGrupo && !conIA ? ([["texto", tAyuda.escribirlo, MessageSquareText]] as const) : []),
                ["mano", tb.aMano, PencilLine],
              ] as const
            ).map(([f, texto, Icono]) => (
              <button
                key={f}
                type="button"
                role="radio"
                aria-checked={fuente === f}
                className={`pseg bol-fuente${fuente === f ? " prim" : ""}`}
                disabled={grabando}
                onClick={() => {
                  setFuente(f);
                  setAviso(null);
                }}
              >
                <Icono aria-hidden={true} focusable={false} />
                {texto}
              </button>
            ))}
          </div>

          {fuente === "texto" ? (
            <div className="bol-escrito">
              <textarea
                rows={3}
                value={escrito}
                maxLength={ESCRITO_MAX}
                placeholder={tAyuda.escribe}
                aria-label={tAyuda.escribe}
                enterKeyHint="done"
                autoFocus
                onChange={(e) => {
                  setEscrito(e.target.value);
                  setAviso(null);
                }}
                onKeyDown={(e) => {
                  if (e.key !== "Enter" || e.shiftKey || e.nativeEvent.isComposing) return;
                  e.preventDefault();
                  if (escrito.trim()) repartir();
                }}
              />
              <small>«{tAyuda.ejemplo}»</small>
            </div>
          ) : null}

          {fuente === "foto" ? (
            <>
              <div className="bol-foto">
                {foto ? <img src={foto} alt={tb.foto} /> : <span className="note-y">{tb.fotoPendiente}</span>}
                <button className="btn-s" type="button" onClick={() => entradaFoto.current?.click()}>
                  {foto ? tb.otraFoto : tb.foto}
                </button>
                <input ref={entradaFoto} type="file" accept="image/*" capture="environment" hidden onChange={(e) => void alElegirFoto(e.target.files?.[0])} />
              </div>
              <label className="fld">
                <span>{tb.frase}</span>
                <input value={frase} onChange={(e) => setFrase(e.target.value)} placeholder={tb.frasePh} maxLength={500} />
              </label>
              <p className="note-y">{tb.frasePie}</p>
            </>
          ) : null}

          {fuente === "voz" ? (
            <div className="bol-voz">
              <p className="note-y">{tb.dictarPista}</p>
              <p className="note-y">{tb.dictarEjemplo}</p>
              {puedeGrabar ? (
                <button className={`btn-s bol-grabar${grabando ? " on" : ""}`} type="button" onClick={() => (grabando ? parar() : void grabar())}>
                  {grabando ? <Square aria-hidden={true} focusable={false} /> : <Mic aria-hidden={true} focusable={false} />}
                  {grabando ? `${tb.listo} · ${reloj(segundos)}` : tb.dictar}
                </button>
              ) : null}
              {grabando ? (
                <p className="note-y" role="status">
                  {tb.escuchando}
                </p>
              ) : null}
              {urlAudio && !grabando ? <audio controls src={urlAudio} /> : null}
            </div>
          ) : null}

          {fuente === "texto" ? null : (
          <fieldset className="fld who-list">
            <legend>{tb.entreQuienes}</legend>
            {grupo
              ? grupo.miembros.map((m) => {
                  const on = !fuera.includes(m.clave);
                  return (
                    <label className="who" key={m.clave}>
                      <input type="checkbox" checked={on} onChange={() => setFuera((xs) => (on ? [...xs, m.clave] : xs.filter((x) => x !== m.clave)))} />
                      <span className="t">{m.esTu ? t.grp.tu : m.nombre || t.grp.sinNombre}</span>
                    </label>
                  );
                })
              : personas.map((p, i) => (
                  <div className="who bol-persona" key={p.clave}>
                    <Avatar nombre={p.nombre} tono={i} chico />
                    <span className="t">{p.nombre}</span>
                    {p.esTu ? null : (
                      <button
                        className="ib"
                        type="button"
                        aria-label={tb.quitar(p.nombre)}
                        onClick={() => setInvitados((xs) => xs.filter((x) => x.clave !== p.clave))}
                      >
                        <X aria-hidden={true} focusable={false} />
                      </button>
                    )}
                  </div>
                ))}
            {grupo ? null : personas.length >= GENTE_MAX ? (
              <p className="note-y">{tb.maxGente(GENTE_MAX)}</p>
            ) : (
              <div className="bol-nombre">
                <input
                  value={nombre}
                  onChange={(e) => setNombre(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === "Enter") {
                      e.preventDefault();
                      anadirPersona();
                    }
                  }}
                  placeholder={tb.nombrePh}
                  aria-label={tb.nombrePh}
                  maxLength={NOMBRE_MAX}
                />
                <button className="btn-s" type="button" onClick={anadirPersona}>
                  {tb.anadir}
                </button>
              </div>
            )}
          </fieldset>
          )}
          {grupo ? null : (
            <>
              <p className="note-y">{tb.personasPie}</p>
              <label className="fld">
                <span>{t.grp.divisaCampo}</span>
                <select value={divisa} onChange={(e) => setDivisa(e.target.value)}>
                  {DIVISAS.map((d) => (
                    <option key={d} value={d}>
                      {d}
                    </option>
                  ))}
                </select>
              </label>
            </>
          )}
          {error}
          <button className="btn-p" type="submit" disabled={ocupado || grabando || (fuente === "foto" && !foto) || (fuente === "voz" && !audio) || (fuente === "texto" && !escrito.trim())}>
            {ocupado ? tb.leyendo : tb.repartir}
          </button>
        </>
      ) : null}

      {paso === "revisar" ? (
        <>
          {sinCasar.length > 0 ? <p className="gaviso bol-aviso">{(enGrupo ? tb.noEncontre : tb.noEstan)(sinCasar.join(", "))}</p> : null}
          <section className="bol-sec" aria-labelledby="bol-pedido">
            <h3 id="bol-pedido">{tb.loPedido}</h3>
            {consumo.map((l) => (
              <div className="bol-linea" key={l.id}>
                {filaDeLinea(l)}
                <div className="chips" role="group" aria-label={tb.quienComio}>
                  <button
                    type="button"
                    className={`chip${l.personas.length === 0 ? " on" : ""}`}
                    aria-pressed={l.personas.length === 0}
                    onClick={() =>
                      cambiar(l.id, (x) => ({
                        ...x,
                        personas: [],
                        todos: true,
                        division: undefined,
                      }))
                    }
                  >
                    {enGrupo && !l.todos ? tb.entreParticipan : tb.entreTodos}
                  </button>
                  {chipsDePersonas(l)}
                </div>
                {l.personas.length === 1 || centimos(l.importe) === 0 ? null : (
                  <EditorDeLinea linea={l} personas={personas} tono={tonoDe} dinero={dinero} onCambio={(c) => cambiar(l.id, (x) => ({ ...x, ...c }))} />
                )}
              </div>
            ))}
            <button className="btn-s bol-mas" type="button" onClick={anadirLinea}>
              <Plus aria-hidden={true} focusable={false} />
              {tb.anadirLinea}
            </button>
            <p className="note-y">{tb.loPedidoPie}</p>
          </section>

          <section className="bol-sec" aria-labelledby="bol-extras">
            <h3 id="bol-extras">{tb.extras}</h3>
            {extras.map((l) => (
              <div className="bol-linea" key={l.id}>
                {filaDeLinea(l)}
                {l.tipo === "discount" ? null : (
                  <div className="bol-fila bol-unidad">
                    <div className="bol-modos" role="group" aria-label={nombreDeTipo(l.tipo)}>
                      <button type="button" className="bol-modo" aria-pressed={l.porcentaje !== undefined} aria-label={tb.porcentaje} onClick={() => enPorcentaje(l, true)}>
                        %
                      </button>
                      <button type="button" className="bol-modo" aria-pressed={l.porcentaje === undefined} onClick={() => enPorcentaje(l, false)}>
                        {tb.montoFijo}
                      </button>
                    </div>
                    {l.porcentaje !== undefined ? <span className="bol-nota">{tb.equivale(dinero(centimos(l.importe)))}</span> : null}
                  </div>
                )}
                <div className="bol-fila">
                  <span className="bol-tipo">{nombreDeTipo(l.tipo)}</span>
                  <select
                    value={l.reparto}
                    aria-label={`${nombreDeTipo(l.tipo)}: ${l.descripcion}`}
                    onChange={(e) =>
                      cambiar(l.id, (x) => ({
                        ...x,
                        reparto: e.target.value as RepartoDeExtra,
                      }))
                    }
                  >
                    <option value="fuera">{tb.fuera}</option>
                    {l.tipo === "discount" ? null : <option value="proporcional">{tb.proporcional}</option>}
                    <option value="igual">{tb.igual}</option>
                    <option value="personas">{tb.soloPara}</option>
                  </select>
                </div>
                {l.reparto === "personas" ? (
                  <div className="chips" role="group" aria-label={tb.soloPara}>
                    {chipsDePersonas(l)}
                  </div>
                ) : null}
              </div>
            ))}
            <div className="chips">
              <button className="chip" type="button" onClick={() => anadirRecargo("tip", 10)}>
                + {tb.propinaPct(10)}
              </button>
              <button className="chip" type="button" onClick={() => anadirRecargo("service", 10)}>
                + {tb.servicioPct(10)}
              </button>
            </div>
            <p className="note-y">{tb.extrasPie}</p>
          </section>

          <div className="bol-total">
            <span>{tb.total}</span>
            <MontoCompleto importe={total / 100} divisa={divisa} className="amt" />
          </div>
          {impreso !== null && leida !== centimos(impreso) ? (
            <p className="gaviso bol-aviso">{tb.noCuadra(moneyCompleto(impreso, divisa), moneyCompleto(leida / 100, divisa))}</p>
          ) : null}
          {consumoDeBoleta(lineas) === 0 || total <= 0 ? (
            <p className="note-y">{tb.nadaQueRepartir}</p>
          ) : !reparto ? (
            <p className="err">{tb.negativo}</p>
          ) : null}
          <button className="btn-p" type="submit" disabled={!reparto || !importesBien || !partidasBien}>
            {tb.verCuanto}
          </button>
        </>
      ) : null}

      {paso === "resultado" && reparto ? (
        <>
          {directo ? <p className="note-y bol-pista">{tAyuda.asi}</p> : null}
          <section className="gg-card bol-reparto" aria-label={tb.aCadaUno}>
            {personas.map((p, i) => {
              const suyos = renglones?.get(p.clave) ?? [];
              const fila = (
                <>
                  <Avatar nombre={p.nombre} tono={i} chico />
                  <span className="t">
                    <b>{p.nombre}</b>
                    {p.clave === pagadoPor ? <span>{`${tb.pago} ${moneyCompleto(total / 100, divisa)}`}</span> : null}
                  </span>
                  <MontoCompleto importe={parteDe(p.clave) / 100} divisa={divisa} className="amt" />
                </>
              );
              return suyos.length === 0 ? (
                <div className="row" key={p.clave}>
                  {fila}
                  <span className="bol-flecha" />
                </div>
              ) : (
                <details className="bol-persona-det" key={p.clave}>
                  <summary className="row">
                    {fila}
                    <ChevronDown className="bol-flecha" aria-hidden={true} focusable={false} />
                  </summary>
                  <ul>
                    {suyos.map((x, j) => (
                      <li key={j}>
                        <span>{x.texto}</span>
                        <span className="amt">{x.importe}</span>
                      </li>
                    ))}
                  </ul>
                </details>
              );
            })}
            <div className="row bol-suma">
              <span className="t">
                <b>{tb.total}</b>
              </span>
              <MontoCompleto importe={total / 100} divisa={divisa} className="amt" />
              <span className="bol-flecha" />
            </div>
          </section>
          <button className="btn-s bol-mas" type="button" onClick={() => setCompartiendo(true)}>
            <Share2 aria-hidden={true} focusable={false} />
            {tb.compartirImagen}
          </button>

          <label className="fld">
            <span>{tb.quienPago}</span>
            <select value={pagadoPor} onChange={(e) => setPagadoPor(e.target.value)}>
              {personas.map((p) => (
                <option key={p.clave} value={p.clave}>
                  {p.nombre}
                </option>
              ))}
            </select>
          </label>

          {enGrupo ? (
            <>
              <label className="fld">
                <span>{t.app.descripcion}</span>
                <input value={descripcion} onChange={(e) => setDescripcion(e.target.value)} maxLength={120} required />
              </label>
              <label className="fld">
                <span>{t.app.fecha}</span>
                <input type="date" value={fecha} max={todayKey()} onChange={(e) => setFecha(e.target.value)} required />
              </label>
            </>
          ) : (
            <>
              <section className="gg-card" aria-label={tb.tuParte}>
                {pagadoPor === yo?.clave ? (
                  <>
                    <h3>{deudores.length ? tb.teDeben : tb.nadieDebe}</h3>
                    {deudores.map((p) => (
                      <div className="row" key={p.clave}>
                        <span className="t">
                          <b>{p.nombre}</b>
                        </span>
                        <MontoCompleto importe={parteDe(p.clave) / 100} divisa={divisa} className="amt owed" />
                      </div>
                    ))}
                  </>
                ) : (
                  <div className="row">
                    <span className="t">
                      <b>{tb.leDebes(nombreDe(pagadoPor))}</b>
                    </span>
                    <MontoCompleto importe={miParte / 100} divisa={divisa} className="amt owe" />
                  </div>
                )}
              </section>
              <p className="note-y">{!onRegistrar ? tb.pieSoloGrupos : pagadoPor === yo?.clave ? tb.piePagasteTu : tb.piePagoOtro(nombreDe(pagadoPor))}</p>
            </>
          )}

          {error}
          {enGrupo ? (
            <button className="btn-p" type="submit" disabled={ocupado}>
              {ocupado ? t.grp.guardando : tb.usar}
            </button>
          ) : registrada ? (
            <>
              <p className="ok-line bol-hecha" role="status">
                <Check aria-hidden={true} focusable={false} />
                {tb.registrada}
              </p>
              <button className="btn-p" type="button" onClick={onClose}>
                {tb.listo}
              </button>
            </>
          ) : miParte > 0 && onRegistrar ? (
            <>
              <button className="btn-p" type="submit" disabled={ocupado}>
                {tb.registrar(moneyCompleto(miParte / 100, divisa))}
              </button>
              <button className="bol-segunda" type="button" onClick={() => void mandarMiParte()} disabled={ocupado}>
                {ocupado ? t.grp.guardando : tb.aLaBandeja}
              </button>
            </>
          ) : (
            <button className="btn-p" type="button" onClick={onClose}>
              {tb.listo}
            </button>
          )}
        </>
      ) : null}
    </Hoja>
    {hojaPermiso}
    {compartiendo ? <CompartirBoleta contenido={contenido} miNombre={suNombre} onClose={() => setCompartiendo(false)} /> : null}
    </>
  );
}
