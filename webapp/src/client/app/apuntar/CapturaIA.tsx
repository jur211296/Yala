/**
 * Apuntar con IA en la web (parte 8 de 9, YAL-580): por texto, por foto o boleta y por voz, como en el iPhone.
 *
 * Tres pasos: la persona escribe, elige una foto o graba; la IA propone uno o varios movimientos; la persona los revisa y
 * guarda los que quiera. Nada se guarda sin su toque: cada propuesta es una tarjeta editable (tipo, monto y divisa,
 * descripción, día, cuenta y categoría) que va a la nube con `crearMovimiento`, igual que un registro a mano.
 *
 * Referencias de Mobbin (17-dic-2026): Alta (lista de lo detectado, cada tarjeta con «Añadir» y un «Añadir todo» arriba),
 * Structured (tarjeta propuesta por la IA con el aviso de que puede equivocarse) y Lifesum (la cámara y el micrófono junto
 * al campo de texto). Encajado en la hoja «Nuevo registro» con sus mismas piezas (`nr-dia-b`, `cap-sel`, `btn-p`).
 *
 * - Hasta 10 fotos o páginas de PDF por tanda (`fotos.ts`), leídas de una en una. Cada una se reduce en el navegador antes de
 *   subir (`imagen.ts`); un PDF se abre aquí, también con contraseña (`pdf.ts`). Lo que el navegador no sabe abrir (un HEIC en
 *   Chrome) se dice sin gastar una lectura, y de una tanda a medias se reintenta solo lo que faltó.
 * - La voz se graba con `MediaRecorder` si el navegador lo permite, hasta 2 minutos; si no, se sube un audio.
 * - Otra foto, otra grabación u otra frase suman a lo ya leído. Con varios, se marca cuáles guardar, con su total y por días, y lo
 *   desmarcado va a la Bandeja, como en la app.
 * - «Compartido» convierte un gasto leído en el gasto de un grupo.
 * - 403 dice el plan (o la prueba agotada) y 429 el cupo, con el texto de la captura (`tCaptura`).
 */
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { useEffect, useMemo, useRef, useState, type RefObject } from "react";
import { Bookmark, Camera, Check, ChevronDown, CreditCard, FileAudio, Images, Inbox, LoaderCircle, LockKeyhole, Mic, PenLine, Plus, ReceiptText, RotateCcw, Sparkles, Square, Trash2, TriangleAlert, Users, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tCaptura } from "../../i18n/areas/ia";
import { tNuevo } from "../../i18n/areas/nuevo-registro";
import { tRegistros } from "../../i18n/areas/registros";
import { tAcciones as ta } from "../../i18n/areas/registros-acciones";
import { NOTA_MAX } from "../../../worker/topes";
import { reglaParaRecordar } from "../../../worker/lecturas/cuentaSola";
import { STATIC_RATES_PER_USD } from "../../../../../shared-core/src/logic/fx-static";
import {
  capturaDeFoto,
  capturaDeTexto,
  capturaDeVoz,
  crearMovimiento,
  ApiError,
  estadoCorreo,
  estadoDeCaptura,
  getJson,
  guardarEtiqueta,
  guardarReglas,
  motivoDeEscritura,
  postJson,
  type Categoria,
  type Cuenta,
  type EstadoCaptura,
  type OpcionesRegistros,
  type Propuesta,
  type RespuestaDeCaptura,
} from "../api";
import { enviarDesdeHoja } from "../envioDesdeHoja";
import { dayLabel, moneyCompleto, todayKey } from "../format";
import { CompartirNuevo } from "../BandejaCompartir";
import { idiomaDeVoz, usePreferencias } from "../preferencias";
import { propuestaALaVista } from "../soloGastos";
import { importeDeLaCuenta } from "../importe";
import { usePermiso } from "../yala-ia/Permiso";
import { recordarCuenta } from "./cuentas";
import { esNecesidad, SelectorNecesidad } from "./edicion";
import { SelectorEtiquetas } from "./SelectorEtiquetas";
import { avisoDeFaltantes, esHeic, esPdf, FOTOS_MAX, leerTanda, porLeer, type Foto } from "./fotos";
import { fotoReducida } from "./imagen";
import { abrirPdf } from "./pdf";
import { alCerrar, borradorDe, cuerpoDeBandeja, estaCompleta, marcadas, porDia, recordarEn, sinGuardar, sumaDe, sumarLectura, type Borrador } from "./propuestas";

const t = texts();

export type ModoCaptura = "texto" | "foto" | "voz";
/** El modo que dice una capa del historial, si es uno. */
export const modoDeCaptura = (v: string | undefined): ModoCaptura | null => (v === "texto" || v === "foto" || v === "voz" ? v : null);

/** La nota de voz más larga que se graba. */
export const VOZ_MAX_SEGUNDOS = 120;
/** Desde cuándo se avisa de que se acaba. */
const VOZ_AVISO_SEGUNDOS = 15;
const TEXTO_MAX = 1000;

const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD);

export function zonaDelNavegador(): string | null {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone || null;
  } catch {
    return null;
  }
}

/** «1:05» */
export function reloj(s: number): string {
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
}

/** El nombre del audio con la extensión de su formato, para que el proveedor lo reconozca. */
export function nombreDeAudio(tipo: string): string {
  const base = tipo.split(";")[0]!.trim().toLowerCase();
  if (base.includes("webm")) return "nota.webm";
  if (base.includes("ogg")) return "nota.ogg";
  if (base.includes("mp4") || base.includes("m4a") || base.includes("aac")) return "nota.m4a";
  if (base.includes("mpeg") || base.includes("mp3")) return "nota.mp3";
  if (base.includes("wav")) return "nota.wav";
  return "nota.webm";
}

export function textoDeEstadoCaptura(e: EstadoCaptura): string {
  switch (e) {
    case "pro":
      return tCaptura.proTexto;
    case "prueba":
      return tCaptura.pruebaTexto;
    case "dia":
      return tCaptura.limiteDia;
    case "rafaga":
      return tCaptura.limiteRafaga;
    case "grande":
      return tCaptura.grande;
    case "formato":
      return tCaptura.formato;
    default:
      return tCaptura.noDisponible;
  }
}

/** Por qué la hoja puso esa cuenta, en una frase. */
function porqueEsaCuenta({ motivo, detalle }: NonNullable<Borrador["cuentaPor"]>): string {
  if (motivo === "unica") return tCaptura.porqueUnica;
  if (motivo === "ia" || !detalle) return tCaptura.porqueIA;
  if (motivo === "regla") return tCaptura.porqueRegla(detalle);
  if (motivo === "digitos") return tCaptura.porqueDigitos(detalle);
  return motivo === "moneda" ? tCaptura.porqueMoneda(detalle) : tCaptura.porqueLeido(detalle);
}

export function CapturaIA({
  modo,
  onModo,
  cuentas,
  categorias,
  divisaPreferida,
  onGuardado,
  onTerminado,
  onAMano,
  onCerrar,
  onEnBandeja,
  onDividir,
  cierre,
  chat,
}: {
  modo: ModoCaptura;
  onModo: (m: ModoCaptura) => void;
  /** Las cuentas sin archivar. */
  cuentas: Cuenta[];
  categorias: Categoria[] | null;
  divisaPreferida: string;
  /** Se guardó una propuesta y quedan otras: la hoja sigue abierta y el Panel se refresca. */
  onGuardado: () => void;
  /** Ya no queda ninguna por guardar: la hoja se cierra. */
  onTerminado: () => void;
  /** Volver a la hoja de siempre. */
  onAMano: () => void;
  /** Cerrar la hoja, cuando ya no queda nada que perder. */
  onCerrar: () => void;
  /** `n` movimientos sin guardar quedaron en la Bandeja. */
  onEnBandeja: (n: number) => void;
  /** Abrir «Dividir una boleta» en vez de leer la foto como un gasto. */
  onDividir?: () => void;
  /** Lo que la hoja llama para cerrarse (la X, Esc o tocar fuera): antes se pone a salvo lo pendiente. */
  cierre?: RefObject<(() => void) | null>;
  /**
   * Dentro del chat de Yala IA: solo las tarjetas, con lo que ya leyó la IA. Las guarda la conversación, así que irse no manda
   * nada a la Bandeja: al volver siguen ahí.
   */
  chat?: { borradores: readonly Borrador[]; repetidos: RespuestaDeCaptura["repetidos"]; onBorradores: (bs: Borrador[]) => void };
}) {
  const { soloGastos } = usePreferencias();
  const [texto, setTexto] = useState("");
  const [fotos, setFotos] = useState<Foto[]>([]);
  const fotosAhora = useRef(fotos);
  fotosAhora.current = fotos;
  const claveDeFoto = useRef(0);
  /** Por qué se quedaron fotos sin leer en la última tanda. */
  const [falloFotos, setFalloFotos] = useState<EstadoCaptura | null>(null);
  /** «Leyendo 2 de 4». */
  const [progreso, setProgreso] = useState<{ n: number; de: number } | null>(null);
  const [preparando, setPreparando] = useState(false);
  /** Un PDF que pide contraseña, y lo elegido con él que aún no se preparó. */
  const [conClave, setConClave] = useState<{ archivo: File; resto: File[]; mala: boolean } | null>(null);
  /** Lo que no se pudo abrir o no cupo, archivo por archivo. */
  const [deArchivos, setDeArchivos] = useState<string[]>([]);
  /** Se está añadiendo otra lectura a lo ya leído: se ve la entrada, y lo leído espera. */
  const [sumando, setSumando] = useState(false);
  const [topeDeVoz, setTopeDeVoz] = useState(false);
  const [audio, setAudio] = useState<Blob | null>(null);
  const [grabando, setGrabando] = useState(false);
  const [segundos, setSegundos] = useState(0);
  const [leyendo, setLeyendo] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);
  /** El aviso es el de Yala Pro: debajo va el camino al iPhone (QR o botón). */
  const [avisoPro, setAvisoPro] = useState(false);
  const [respuesta, setRespuesta] = useState<Pick<RespuestaDeCaptura, "transcripcion" | "repetidos"> | null>(() => (chat ? { repetidos: chat.repetidos } : null));
  const [borradores, setBorradores] = useState<Borrador[]>(() => [...(chat?.borradores ?? [])]);
  const { hoja: hojaPermiso, ...permiso } = usePermiso("captura");
  const avisarAlChat = useRef(chat?.onBorradores);
  avisarAlChat.current = chat?.onBorradores;
  useEffect(() => avisarAlChat.current?.(borradores), [borradores]);
  const grabadora = useRef<MediaRecorder | null>(null);
  const trozos = useRef<Blob[]>([]);
  const temporizador = useRef<number | null>(null);
  const entradaFoto = useRef<HTMLInputElement>(null);
  const entradaAudio = useRef<HTMLInputElement>(null);
  const puedeGrabar = typeof MediaRecorder !== "undefined" && !!navigator.mediaDevices?.getUserMedia;

  const cuentasVisibles = useMemo(() => new Set(cuentas.map((c) => c.id)), [cuentas]);
  const grupos = useMemo(() => (categorias ?? []).filter((c) => !c.oculta && c.subcategorias.some((s) => !s.oculta)), [categorias]);
  const subVisibles = useMemo(() => new Set(grupos.flatMap((c) => c.subcategorias.filter((s) => !s.oculta).map((s) => s.id))), [grupos]);

  // Al salir de la hoja, se suelta el micrófono.
  useEffect(() => () => parar(true), []);

  /** Las etiquetas de la persona. Solo hacen falta con algo que revisar. */
  const [catalogo, setCatalogo] = useState<OpcionesRegistros["etiquetas"] | null>(null);
  const conPropuestas = borradores.length > 0;
  useEffect(() => {
    if (!conPropuestas || catalogo !== null) return;
    let vigente = true;
    getJson<OpcionesRegistros>("/api/registros/filtros").then(
      (r) => vigente && setCatalogo(r.etiquetas),
      () => vigente && setCatalogo([]),
    );
    return () => {
      vigente = false;
    };
  }, [conPropuestas]);
  /** Las creadas en esta hoja, por nombre: la misma dicha en dos movimientos se crea una vez. */
  const creadas = useRef(new Map<string, Promise<string>>());

  const limpiarAviso = () => {
    setAviso(null);
    setAvisoPro(false);
  };
  const reiniciar = () => {
    setRespuesta(null);
    setBorradores([]);
    setFotos([]);
    setFalloFotos(null);
    setDeArchivos([]);
    setConClave(null);
    setAudio(null);
    setSumando(false);
    limpiarAviso();
  };
  const claveDeBorrador = useRef(Math.max(-1, ...(chat?.borradores ?? []).map((b) => b.clave)) + 1);

  const cambiarModo = (m: ModoCaptura) => {
    if (m === modo) return;
    if (grabando) parar(true);
    limpiarAviso();
    // Añadiendo a lo leído se puede pasar de la voz a la foto: lo leído se queda.
    if (sumando) return onModo(m);
    ponerASalvo(() => {
      reiniciar();
      onModo(m);
    });
  };

  // ─── Leer ─────────────────────────────────────────────────────────────────────────────────────────────────
  /** Una lectura más: sus tarjetas van debajo de las que ya hay, sin repetir. */
  const sumar = (rs: readonly RespuestaDeCaptura[]) => {
    let lista = borradores;
    const repetidos = { ...(respuesta?.repetidos ?? { lectura: 0, bandeja: 0 }) };
    for (const r of rs) {
      const nuevas = r.propuestas.map((p) => borradorDe(propuestaALaVista(p, soloGastos), claveDeBorrador.current++, { cuentas: cuentasVisibles, subcategorias: subVisibles }));
      const suma = sumarLectura(lista, nuevas);
      lista = suma.borradores;
      repetidos.lectura += r.repetidos.lectura + suma.repetidos;
      repetidos.bandeja += r.repetidos.bandeja;
    }
    setBorradores(lista);
    const dicho = [respuesta?.transcripcion, ...rs.map((r) => r.transcripcion)].filter(Boolean).join(" · ");
    setRespuesta({ repetidos, ...(dicho ? { transcripcion: dicho } : {}) });
    setSumando(false);
  };
  const decirFallo = (e: EstadoCaptura) => {
    setAviso(textoDeEstadoCaptura(e));
    setAvisoPro(e === "pro" || e === "prueba");
  };

  const leer = async () => {
    if (leyendo || preparando) return;
    const idioma = lang();
    const zona = zonaDelNavegador();
    if (modo === "texto" ? !texto.trim() : modo === "foto" ? porLeer(fotosAhora.current).length === 0 : !audio) return;
    setLeyendo(true);
    limpiarAviso();
    try {
      if (modo === "foto") {
        await leerFotos(idioma, zona);
        return;
      }
      const r = modo === "texto" ? await capturaDeTexto(texto.trim(), idioma, zona) : await capturaDeVoz(audio!, nombreDeAudio(audio!.type), idiomaDeVoz(), zona);
      sumar([r]);
      // Lo leído ya está en las tarjetas: la siguiente frase o grabación empieza en blanco.
      setTexto("");
      setAudio(null);
      setTopeDeVoz(false);
    } catch (err) {
      if (permiso.falta(err, () => void leer())) return;
      decirFallo(estadoDeCaptura(err));
    } finally {
      setLeyendo(false);
    }
  };

  const leerFotos = async (idioma: string, zona: string | null) => {
    const de = porLeer(fotosAhora.current).length;
    let n = 0;
    const { leidas, fallo } = await leerTanda(
      fotosAhora.current,
      (f) => capturaDeFoto(f.url, idioma, zona),
      (clave, estado) => {
        if (estado === "leyendo") setProgreso({ n: ++n, de });
        setFotos((fs) => fs.map((f) => (f.clave === clave ? { ...f, estado } : f)));
      },
    );
    setProgreso(null);
    setFalloFotos(fallo?.estado ?? null);
    if (leidas.length > 0) sumar(leidas.map((l) => l.r));
    if (!fallo) return;
    if (permiso.falta(fallo.err, () => void leer())) return;
    // De una sola foto se dice por qué falló; de varias, cuántas faltan (`faltantes`), y el plan o el cupo si fue eso.
    if (de === 1 || fallo.estado === "pro" || (leidas.length === 0 && fallo.estado === "prueba")) decirFallo(fallo.estado);
  };

  // ─── Fotos y PDF ──────────────────────────────────────────────────────────────────────────────────────────
  /** Prepara lo elegido, en orden. Un PDF con contraseña la pide y deja el resto esperando. */
  const preparar = async (archivos: readonly File[], clave: string | null = null) => {
    setPreparando(true);
    limpiarAviso();
    const avisos: string[] = [];
    const meter = (url: string, nombre: string) => {
      const foto: Foto = { clave: claveDeFoto.current++, url, nombre, estado: "lista" };
      fotosAhora.current = [...fotosAhora.current, foto];
      setFotos(fotosAhora.current);
    };
    let pide: typeof conClave = null;
    for (const [i, archivo] of archivos.entries()) {
      const hueco = FOTOS_MAX - fotosAhora.current.length;
      if (hueco <= 0) {
        avisos.push(tNuevo.demasiadas(FOTOS_MAX));
        break;
      }
      if (!esPdf(archivo)) {
        const url = await fotoReducida(archivo);
        if (url) meter(url, tNuevo.fotoN(fotosAhora.current.length + 1));
        else avisos.push(esHeic(archivo) ? tNuevo.heic(archivo.name) : tNuevo.noAbre(archivo.name));
        continue;
      }
      let r: Awaited<ReturnType<typeof abrirPdf>>;
      try {
        r = await abrirPdf(archivo, i === 0 ? clave : null, hueco);
      } catch {
        // No bajó el lector de PDF (sin conexión, o la web se actualizó): se dice como un archivo que no abre.
        r = { que: "malo" };
      }
      if (r.que === "clave" || r.que === "claveMala") {
        pide = { archivo, resto: archivos.slice(i + 1), mala: r.que === "claveMala" };
        break;
      }
      if (r.que === "malo") {
        avisos.push(tNuevo.noAbre(archivo.name));
        continue;
      }
      for (const [n, url] of r.paginas.entries()) meter(url, tNuevo.paginaN(n + 1, archivo.name));
      const fuera = r.total - r.paginas.length;
      if (fuera > 0) avisos.push(fuera === 1 ? tNuevo.paginaFuera(FOTOS_MAX) : tNuevo.paginasFuera(fuera, FOTOS_MAX));
    }
    setConClave(pide);
    // Con la contraseña mala o en espera, lo que ya se dijo de otros archivos sigue a la vista.
    setDeArchivos((antes) => [...(clave || conClave ? antes : []), ...avisos]);
    setPreparando(false);
  };
  const alElegirFotos = (lista: FileList | null) => {
    const archivos = [...(lista ?? [])];
    if (archivos.length > 0) void preparar(archivos);
  };
  const faltantes = fotos.length > 1 ? avisoDeFaltantes(fotos, falloFotos, textoDeEstadoCaptura) : null;

  // ─── Voz ──────────────────────────────────────────────────────────────────────────────────────────────────
  function parar(soltar = false) {
    if (temporizador.current !== null) window.clearInterval(temporizador.current);
    temporizador.current = null;
    const g = grabadora.current;
    if (g && g.state !== "inactive") {
      if (soltar) g.onstop = null;
      g.stop();
    }
    g?.stream.getTracks().forEach((pista) => pista.stop());
    grabadora.current = null;
    setGrabando(false);
  }

  const grabar = async () => {
    limpiarAviso();
    setAudio(null);
    setTopeDeVoz(false);
    let stream: MediaStream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    } catch {
      setAviso(tCaptura.microfonoNegado);
      return;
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
      if (s >= VOZ_MAX_SEGUNDOS) {
        setTopeDeVoz(true);
        parar();
      }
    }, 250);
  };

  const alElegirAudio = (archivo: File | undefined) => {
    if (!archivo) return;
    limpiarAviso();
    setTopeDeVoz(false);
    setAudio(archivo);
  };

  // ─── Revisar y guardar ────────────────────────────────────────────────────────────────────────────────────
  const poner = (clave: number, cambios: Partial<Borrador>) => setBorradores((bs) => bs.map((b) => (b.clave === clave ? { ...b, ...cambios } : b)));
  const cambiar = (clave: number, cambios: Partial<Borrador>) => poner(clave, { ...cambios, error: null });

  const textoDeError = (err: unknown): string => {
    const motivo = motivoDeEscritura(err);
    const campo = motivo.startsWith("campo:") ? motivo.slice(6) : null;
    if (campo === "importe") return t.grp.errores.importe!;
    return tApuntar.noGuardado[(campo ?? motivo) as keyof typeof tApuntar.noGuardado] ?? tApuntar.noGuardado.otro;
  };

  const divisaDe = (b: Borrador) => b.divisa ?? cuentas.find((c) => c.id === b.cuenta)?.divisa ?? divisaPreferida;

  /** Las etiquetas dichas que no existían, creadas una sola vez. */
  const crearEtiquetas = (nombres: readonly string[]): Promise<string[]> =>
    Promise.all(
      nombres.map((nombre) => {
        const clave = nombre.toLocaleLowerCase();
        const ya = creadas.current.get(clave);
        if (ya) return ya;
        const nueva = guardarEtiqueta(null, { nombre }).then((g) => {
          setCatalogo((c) => [...(c ?? []), { id: g.id, nombre }]);
          return g.id;
        });
        creadas.current.set(clave, nueva);
        // Si no se pudo, el siguiente intento la vuelve a pedir.
        nueva.catch(() => creadas.current.delete(clave));
        return nueva;
      }),
    );

  /** Guarda una tarjeta. `true` si quedó guardada. */
  const guardarUno = async (b: Borrador): Promise<boolean> => {
    const n = importeDeLaCuenta(b.importe);
    if (n === null) {
      poner(b.clave, { error: t.grp.errores.importe! });
      return false;
    }
    if (!b.cuenta) {
      poner(b.clave, { error: tApuntar.noGuardado.cuenta });
      return false;
    }
    if (!b.subcategoria) {
      poner(b.clave, { error: tApuntar.faltaCategoria });
      return false;
    }
    poner(b.clave, { estado: "guardando", error: null });
    try {
      const nuevas = await crearEtiquetas(b.etiquetasNuevas);
      const etiquetas = [...new Set([...b.etiquetas, ...nuevas])];
      if (nuevas.length) poner(b.clave, { etiquetas, etiquetasNuevas: [] });
      await crearMovimiento({
        tipo: b.tipo,
        importe: n,
        divisa: divisaDe(b),
        cuenta: b.cuenta,
        subcategoria: b.subcategoria,
        nota: b.descripcion.trim(),
        fecha: b.fecha,
        ...(etiquetas.length ? { etiquetas } : {}),
        ...(b.tipo === "gasto" && b.necesidad ? { necesidad: b.necesidad } : {}),
      });
      recordarCuenta(b.cuenta);
      poner(b.clave, { estado: "guardado" });
      return true;
    } catch (err) {
      poner(b.clave, { estado: "editando", error: textoDeError(err) });
      return false;
    }
  };

  const pendientes = borradores.filter(sinGuardar);

  const guardar = async (b: Borrador) => {
    if (!(await guardarUno(b))) return;
    if (pendientes.length <= 1) onTerminado();
    else onGuardado();
  };

  const paraGuardar = marcadas(borradores);
  const incompletas = paraGuardar.some((b) => !estaCompleta(b));
  const suma = sumaDe(paraGuardar, divisaDe);
  /** Guarda las marcadas. Las desmarcadas van a la Bandeja, como en la app; en el chat se quedan en la conversación. */
  const guardarMarcadas = async () => {
    let todas = true;
    // De una en una: el límite de escritura de la nube es por ráfaga, y así cada tarjeta dice lo suyo.
    for (const b of paraGuardar) if (!(await guardarUno(b))) todas = false;
    const fuera = pendientes.filter((b) => b.fuera);
    if (!todas || (chat && fuera.length > 0)) return onGuardado();
    if (fuera.length === 0) return onTerminado();
    onGuardado();
    ponerASalvo(onTerminado, fuera);
  };

  /** «Compartido» de una tarjeta: el gasto se crea en el grupo, y la tarjeta queda guardada. */
  const [compartiendo, setCompartiendo] = useState<Borrador | null>(null);
  const alCompartir = (b: Borrador) => {
    setCompartiendo(null);
    poner(b.clave, { estado: "guardado", error: null });
    if (pendientes.length <= 1) onTerminado();
    else onGuardado();
  };

  const descartar = (clave: number) => {
    const quedan = borradores.filter((b) => b.clave !== clave);
    setBorradores(quedan);
    if (quedan.length > 0 && !quedan.some(sinGuardar)) onTerminado();
  };

  // ─── Cerrar sin perder nada (NUEVO-41) ────────────────────────────────────────────────────────────────────
  const [guardandoTodo, setGuardandoTodo] = useState(false);
  const [avisadoSinMonto, setAvisadoSinMonto] = useState(false);
  const ocupado = guardandoTodo || borradores.some((b) => b.estado === "guardando");

  const mandarABandeja = async (b: Borrador): Promise<void> => {
    const cuerpo = cuerpoDeBandeja(b, divisaDe(b));
    if (cuerpo) await postJson("/api/borradores", cuerpo);
  };
  const porQueNoALaBandeja = (err: unknown): string =>
    err instanceof ApiError && err.body.error === "tope_diario" ? (t.app.errores as Record<string, string>).tope_diario! : tCaptura.bandejaNo;

  /**
   * Manda a la Bandeja lo que queda sin guardar y sigue con `despues`. Lo que no tiene monto no cabe en la Bandeja: la
   * primera vez se marca y la hoja se queda; la segunda, se deja ir. Si la Bandeja no lo acepta, la hoja sigue abierta.
   */
  const ponerASalvo = (despues: () => void, cuales: readonly Borrador[] = borradores) => {
    if (ocupado) return;
    const { aBandeja, sinMonto } = alCerrar(cuales);
    if (aBandeja.length === 0 && (sinMonto.length === 0 || avisadoSinMonto)) return despues();
    setGuardandoTodo(true);
    void (async () => {
      let puestos = 0;
      let fallo: string | null = null;
      for (const b of aBandeja) {
        try {
          await mandarABandeja(b);
          puestos += 1;
          poner(b.clave, { estado: "bandeja", error: null });
        } catch (err) {
          fallo = porQueNoALaBandeja(err);
          break;
        }
      }
      setGuardandoTodo(false);
      if (puestos > 0) onEnBandeja(puestos);
      if (fallo) return setAviso(fallo);
      if (sinMonto.length > 0 && !avisadoSinMonto) {
        setAvisadoSinMonto(true);
        for (const b of sinMonto) poner(b.clave, { error: tCaptura.sinMontoAlCerrar });
        return;
      }
      despues();
    })();
  };
  if (cierre) cierre.current = () => ponerASalvo(onCerrar);

  // Atrás del navegador quita la hoja sin preguntar: lo pendiente se manda igual, y si falla lo dice el aviso general.
  const alIrse = useRef<() => void>(() => {});
  alIrse.current = () => {
    const { aBandeja } = alCerrar(borradores);
    if (chat || guardandoTodo || aBandeja.length === 0) return;
    const faltan = [...aBandeja];
    void enviarDesdeHoja({
      viva: { current: false },
      titulo: tCaptura.conIA,
      detalle: aBandeja.map((b) => [b.descripcion.trim(), moneyCompleto(importeDeLaCuenta(b.importe) ?? 0, divisaDe(b))].filter(Boolean).join(" · ")).join(", "),
      enviar: async () => {
        while (faltan.length) {
          await mandarABandeja(faltan[0]!);
          faltan.shift();
        }
        onEnBandeja(aBandeja.length);
      },
      alFallar: () => {},
      textoDe: porQueNoALaBandeja,
    });
  };
  useEffect(
    () => () => {
      if (cierre) cierre.current = null;
      alIrse.current();
    },
    [],
  );

  // ─── Recordar el medio de pago (NUEVO-47) ─────────────────────────────────────────────────────────────────
  const [recuerdos, setRecuerdos] = useState<Record<number, { estado: "yendo" | "hecho" } | { estado: "otra"; nombre: string } | { estado: "no"; texto: string }>>({});
  const recordar = async (b: Borrador, pasar = false) => {
    const regla = reglaParaRecordar(b.pago);
    const suya = cuentas.find((c) => c.id === b.cuenta);
    if (!regla || !suya) return;
    const marcar = (e: (typeof recuerdos)[number]) => setRecuerdos((r) => ({ ...r, [b.clave]: e }));
    marcar({ estado: "yendo" });
    try {
      const que = recordarEn((await estadoCorreo()).cuentas, suya.linea_de ?? suya.id, regla);
      if (que.que === "llena") return marcar({ estado: "no", texto: tCaptura.reglasLlenas });
      if (que.que === "enOtra" && !pasar) return marcar({ estado: "otra", nombre: que.otra });
      if (que.que !== "ya") for (const g of que.guardar) await guardarReglas(g.cuenta, g.reglas);
      marcar({ estado: "hecho" });
    } catch {
      marcar({ estado: "no", texto: tCaptura.recordarNo });
    }
  };

  // ─── La vista ─────────────────────────────────────────────────────────────────────────────────────────────
  const listo = modo === "texto" ? !!texto.trim() : modo === "foto" ? porLeer(fotos).length > 0 && !preparando && !conClave : !!audio && !grabando;
  const quedanDeVoz = VOZ_MAX_SEGUNDOS - segundos;
  const varios = borradores.length > 1;
  const dias = porDia(borradores);
  const loQueFalta = faltantes ? (
    <div className="ia-faltan" role="status">
      <p>
        <TriangleAlert aria-hidden={true} focusable={false} />
        {faltantes}
      </p>
      {respuesta !== null && !sumando ? (
        <button type="button" className="btn-s" onClick={() => void permiso.con(() => void leer())} disabled={leyendo || ocupado}>
          <RotateCcw aria-hidden={true} focusable={false} />
          {progreso ? tNuevo.leyendoFoto(progreso.n, progreso.de) : tNuevo.reintentarNoLeidas}
        </button>
      ) : null}
    </div>
  ) : null;
  const modos: { m: ModoCaptura; nombre: string; Icono: typeof PenLine }[] = [
    { m: "texto", nombre: tCaptura.modoTexto, Icono: PenLine },
    { m: "foto", nombre: tCaptura.modoFoto, Icono: Camera },
    { m: "voz", nombre: tCaptura.modoVoz, Icono: Mic },
  ];

  return (
    <div className="ia-cap">
      {hojaPermiso}
      {chat ? null : <div className="nr-dias ia-modos" role="group" aria-label={tCaptura.conIA}>
        {modos.map(({ m, nombre, Icono }) => (
          <button key={m} type="button" className="nr-dia-b" aria-pressed={modo === m} onClick={() => cambiarModo(m)} disabled={leyendo}>
            <Icono aria-hidden={true} focusable={false} />
            {nombre}
          </button>
        ))}
      </div>}

      {compartiendo ? (
        <CompartirNuevo
          inicial={{ importe: importeDeLaCuenta(compartiendo.importe)?.toFixed(2) ?? "", divisa: divisaDe(compartiendo), descripcion: compartiendo.descripcion.trim().slice(0, 120), fecha: compartiendo.fecha }}
          onClose={() => setCompartiendo(null)}
          onHecho={() => alCompartir(compartiendo)}
        />
      ) : null}
      {respuesta === null || sumando ? (
        <div className="ia-entrada">
          {sumando ? (
            <button type="button" className="btn-s btn-xs" onClick={() => (grabando ? parar(true) : undefined, setSumando(false))} disabled={leyendo}>
              {tNuevo.volverALoLeido}
            </button>
          ) : null}
          {modo === "texto" ? (
            <label className="ia-texto">
              <span>{tCaptura.textoEtiqueta}</span>
              <textarea
                value={texto}
                onChange={(e) => setTexto(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === "Enter" && !e.shiftKey) {
                    e.preventDefault();
                    void permiso.con(() => void leer());
                  }
                }}
                placeholder={tCaptura.textoPlaceholder}
                maxLength={TEXTO_MAX}
                rows={3}
                autoFocus
              />
            </label>
          ) : modo === "foto" ? (
            <div className="ia-foto">
              {fotos.length > 0 ? (
                <ul className="ia-fotos">
                  {fotos.map((f) => (
                    <li key={f.clave} className={f.estado}>
                      <img src={f.url} alt={f.nombre} />
                      {f.estado === "no" || f.estado === "fuera" ? <span className="ia-foto-e">{tNuevo.noLeida}</span> : null}
                      {f.estado === "leyendo" ? <LoaderCircle className="ia-foto-g" aria-hidden={true} focusable={false} /> : null}
                      {leyendo ? null : (
                        <button type="button" onClick={() => setFotos(fotos.filter((x) => x.clave !== f.clave))} aria-label={tNuevo.quitar(f.nombre)}>
                          <X aria-hidden={true} focusable={false} />
                        </button>
                      )}
                    </li>
                  ))}
                </ul>
              ) : null}
              {conClave ? (
                <ClaveDePdf
                  key={conClave.archivo.name}
                  nombre={conClave.archivo.name}
                  mala={conClave.mala}
                  ocupado={preparando}
                  onAbrir={(clave) => void preparar([conClave.archivo, ...conClave.resto], clave)}
                  onDejar={() => {
                    const { resto } = conClave;
                    setConClave(null);
                    if (resto.length > 0) void preparar(resto);
                  }}
                />
              ) : null}
              {fotos.length < FOTOS_MAX ? (
                <button type="button" className="btn-s" onClick={() => entradaFoto.current?.click()} disabled={leyendo || preparando} aria-busy={preparando}>
                  <Images aria-hidden={true} focusable={false} />
                  {preparando ? tNuevo.preparando : fotos.length > 0 ? tNuevo.agregarFotos : tNuevo.elegirFotos}
                </button>
              ) : null}
              <input
                ref={entradaFoto}
                type="file"
                accept="image/*,.heic,.heif,application/pdf,.pdf"
                multiple
                hidden
                onChange={(e) => {
                  alElegirFotos(e.target.files);
                  e.target.value = "";
                }}
              />
              <small>{tNuevo.fotosPista}</small>
              {deArchivos.map((x, i) => (
                <p key={i} className="ia-pista ia-no-abre" role="alert">
                  {x}
                </p>
              ))}
              {loQueFalta}
              {onDividir ? (
                <button type="button" className="ia-dividir" onClick={onDividir} disabled={leyendo}>
                  <ReceiptText aria-hidden={true} focusable={false} />
                  <span>
                    <b>{tCaptura.dividir}</b>
                    <small>{tCaptura.dividirPista}</small>
                  </span>
                </button>
              ) : null}
            </div>
          ) : (
            <div className="ia-voz">
              {puedeGrabar ? (
                grabando ? (
                  <button type="button" className="btn-p ia-grabar on" onClick={() => parar()}>
                    <Square aria-hidden={true} focusable={false} />
                    {tCaptura.detener}
                    <span className="ia-reloj" role="timer" aria-live="off">
                      {tCaptura.grabando(reloj(segundos))}
                    </span>
                  </button>
                ) : (
                  <button type="button" className="btn-p ia-grabar" onClick={() => void grabar()} disabled={leyendo}>
                    <Mic aria-hidden={true} focusable={false} />
                    {tCaptura.grabar}
                  </button>
                )
              ) : (
                <p className="ia-pista">{tCaptura.sinMicrofono}</p>
              )}
              <button type="button" className="btn-s" onClick={() => entradaAudio.current?.click()} disabled={leyendo || grabando}>
                <FileAudio aria-hidden={true} focusable={false} />
                {tCaptura.subirAudio}
              </button>
              <input
                ref={entradaAudio}
                type="file"
                accept="audio/*"
                hidden
                onChange={(e) => {
                  alElegirAudio(e.target.files?.[0]);
                  e.target.value = "";
                }}
              />
              {grabando ? (
                <small role="status">{quedanDeVoz <= VOZ_AVISO_SEGUNDOS ? tNuevo.vozQuedan(Math.max(0, quedanDeVoz)) : tNuevo.vozHasta}</small>
              ) : audio ? (
                <>
                  <p className="ia-listo">✓ {tCaptura.audioListo}</p>
                  {topeDeVoz ? (
                    <p className="ia-pista" role="status">
                      {tNuevo.vozTope}
                    </p>
                  ) : null}
                </>
              ) : (
                <small>
                  {tCaptura.vozPista} {tNuevo.vozHasta}
                </small>
              )}
            </div>
          )}
          <button type="button" className="btn-p ia-leer" onClick={() => void permiso.con(() => void leer())} disabled={!listo || leyendo}>
            <Sparkles aria-hidden={true} focusable={false} />
            {progreso && progreso.de > 1 ? tNuevo.leyendoFoto(progreso.n, progreso.de) : leyendo ? tCaptura.leyendo : tCaptura.leer}
          </button>
        </div>
      ) : (
        <div className="ia-resultado" aria-live="polite">
          {respuesta.transcripcion ? (
            <p className="ia-transcripcion">
              <strong>{tCaptura.entendi}:</strong> «{respuesta.transcripcion}»
            </p>
          ) : null}
          {respuesta.repetidos.lectura > 0 ? <p className="ia-pista">{tCaptura.repetidos(respuesta.repetidos.lectura)}</p> : null}
          {respuesta.repetidos.bandeja > 0 ? <p className="ia-pista">{tCaptura.repetidosBandeja(respuesta.repetidos.bandeja)}</p> : null}
          {loQueFalta}
          {borradores.length === 0 ? (
            chat || respuesta.repetidos.bandeja > 0 ? null : <p className="ia-pista">{tCaptura.nada}</p>
          ) : (
            <>
              <div className="ia-cabecera">
                <h3>{varios ? tNuevo.leiVarios(borradores.length) : tCaptura.encontrados(borradores.length)}</h3>
                {varios && pendientes.length > 1 ? (
                  <button type="button" className="btn-s btn-xs" disabled={ocupado} onClick={() => setBorradores((bs) => bs.map((b) => (sinGuardar(b) ? { ...b, fuera: paraGuardar.length > 0 } : b)))}>
                    {paraGuardar.length > 0 ? tNuevo.quitarTodos : tNuevo.marcarTodos}
                  </button>
                ) : null}
              </div>
              {varios && pendientes.length > 0 ? (
                <div className="ia-total">
                  <p>
                    <span>
                      {tNuevo.total} · {tNuevo.marcados(paraGuardar.length, pendientes.length)}
                    </span>
                    {suma ? <b className="nr-tapa">{moneyCompleto(suma.total, suma.divisa)}</b> : null}
                  </p>
                  <button type="button" className="btn-p" onClick={() => void guardarMarcadas()} disabled={ocupado || paraGuardar.length === 0 || incompletas}>
                    <Check aria-hidden={true} focusable={false} />
                    {suma && paraGuardar.length > 0 ? <span className="nr-tapa">{tNuevo.guardarMarcados(paraGuardar.length, moneyCompleto(suma.total, suma.divisa))}</span> : tCaptura.guardarTodos(paraGuardar.length)}
                  </button>
                  {incompletas ? <p className="ia-pista">{tNuevo.completa}</p> : null}
                </div>
              ) : null}
              <p className="ia-aviso">
                <Sparkles aria-hidden={true} focusable={false} />
                {tCaptura.revisa}
              </p>
              <ul className="ia-lista">
                {dias.flatMap(({ fecha, suyas }) => [
                  ...(dias.length > 1
                    ? [
                        <li key={fecha} className="ia-dia">
                          <h4>{dayLabel(fecha)}</h4>
                        </li>,
                      ]
                    : []),
                  ...suyas.map((b) => (
                  <TarjetaPropuesta
                    key={b.clave}
                    b={b}
                    soloGastos={soloGastos}
                    cuentas={cuentas}
                    grupos={grupos}
                    divisaPreferida={divisaPreferida}
                    catalogo={catalogo}
                    recuerdo={recuerdos[b.clave]}
                    onRecordar={(pasar) => void recordar(b, pasar)}
                    onCambio={(c) => {
                      cambiar(b.clave, c);
                      if ("cuenta" in c) setRecuerdos(({ [b.clave]: _, ...otros }) => otros);
                    }}
                    onEtiqueta={(e) => setCatalogo((c) => [...(c ?? []), e])}
                    conMarca={varios}
                    onGuardar={() => void guardar(b)}
                    onDescartar={() => descartar(b.clave)}
                    onCompartir={chat ? undefined : () => setCompartiendo(b)}
                  />
                  )),
                ])}
              </ul>
              {pendientes.length > 0 && !chat ? (
                <p className="ia-aviso">
                  <Inbox aria-hidden={true} focusable={false} />
                  {tCaptura.siCierras}
                </p>
              ) : null}
            </>
          )}
          {chat ? null : (
            <div className="ia-otras">
              <button
                type="button"
                className="btn-s"
                onClick={() => {
                  limpiarAviso();
                  setDeArchivos([]);
                  // Las que no se leyeron siguen ahí para otro intento.
                  setFotos(porLeer(fotos));
                  setSumando(true);
                }}
                disabled={ocupado || leyendo}
              >
                <Plus aria-hidden={true} focusable={false} />
                {modo === "voz" ? tNuevo.sumarVoz : modo === "foto" ? tNuevo.sumarFoto : tNuevo.sumarTexto}
              </button>
              <button type="button" className="btn-s" onClick={() => ponerASalvo(reiniciar)} disabled={ocupado || leyendo}>
                <RotateCcw aria-hidden={true} focusable={false} />
                {tCaptura.otraVez}
              </button>
            </div>
          )}
        </div>
      )}

      {aviso ? (
        <p className="err" role="alert">
          {aviso}
        </p>
      ) : null}
      {aviso && avisoPro ? <CandadoProIPhone /> : null}

      {chat ? null : (
        <button type="button" className="ia-amano" onClick={() => ponerASalvo(onAMano)} disabled={ocupado}>
          {tCaptura.aMano}
        </button>
      )}
    </div>
  );
}

/** Un PDF con contraseña: se escribe aquí, abre el archivo en el navegador y no se guarda ni se envía. */
function ClaveDePdf({ nombre, mala, ocupado, onAbrir, onDejar }: { nombre: string; mala: boolean; ocupado: boolean; onAbrir: (clave: string) => void; onDejar: () => void }) {
  const [clave, setClave] = useState("");
  const abrir = () => {
    if (clave && !ocupado) onAbrir(clave);
  };
  return (
    <div className="ia-clave" role="group" aria-label={tNuevo.claveTitulo}>
      <p>
        <LockKeyhole aria-hidden={true} focusable={false} />
        <b>{tNuevo.claveTitulo}</b>
      </p>
      <small>
        {nombre}. {tNuevo.claveNota}
      </small>
      <div>
        <input
          type="password"
          aria-label={tNuevo.claveCampo}
          placeholder={tNuevo.claveCampo}
          aria-invalid={mala}
          autoComplete="off"
          autoFocus
          value={clave}
          onChange={(e) => setClave(e.target.value)}
          onKeyDown={(e) => {
            if (e.key !== "Enter" || e.nativeEvent.isComposing) return;
            // La hoja entera es un formulario: Intro abre el PDF, no guarda.
            e.preventDefault();
            abrir();
          }}
        />
        <button type="button" className="btn-p" onClick={abrir} disabled={!clave || ocupado} aria-busy={ocupado}>
          {tNuevo.claveAbrir}
        </button>
        <button type="button" className="ib" onClick={onDejar} disabled={ocupado} aria-label={tNuevo.quitar(nombre)}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {mala ? (
        <p className="err" role="alert">
          {tNuevo.claveMala}
        </p>
      ) : (
        <small>{tNuevo.clavePista}</small>
      )}
    </div>
  );
}

function TarjetaPropuesta({
  b,
  soloGastos,
  cuentas,
  grupos,
  divisaPreferida,
  catalogo,
  recuerdo,
  onRecordar,
  onCambio,
  onEtiqueta,
  conMarca,
  onGuardar,
  onDescartar,
  onCompartir,
}: {
  b: Borrador;
  soloGastos: boolean;
  cuentas: Cuenta[];
  grupos: Categoria[];
  divisaPreferida: string;
  /** Las etiquetas de la persona; `null`: aún no llegaron. */
  catalogo: { id: string; nombre: string }[] | null;
  /** En qué va «Recordar» de esta tarjeta. */
  recuerdo: { estado: "yendo" | "hecho" } | { estado: "otra"; nombre: string } | { estado: "no"; texto: string } | undefined;
  /** `pasar`: la regla estaba en otra cuenta y la persona dijo que la pase. */
  onRecordar: (pasar?: boolean) => void;
  onCambio: (c: Partial<Borrador>) => void;
  /** Se creó una etiqueta desde la tarjeta. */
  onEtiqueta: (e: { id: string; nombre: string }) => void;
  /** Con varias, cada una se marca o se desmarca. */
  conMarca: boolean;
  onGuardar: () => void;
  onDescartar: () => void;
  /** «Compartido». Sin él no sale (en el chat). */
  onCompartir?: () => void;
}) {
  const guardado = b.estado === "guardado" || b.estado === "bandeja";
  const bloqueado = guardado || b.estado === "guardando";
  const divisa = b.divisa ?? cuentas.find((c) => c.id === b.cuenta)?.divisa ?? divisaPreferida;
  const divisas = DIVISAS.includes(divisa) ? DIVISAS : [divisa, ...DIVISAS];
  const delTipo = grupos.filter((c) => c.es_ingreso === (b.tipo === "ingreso"));
  const naturaleza = delTipo.flatMap((c) => c.subcategorias).find((s) => s.id === b.subcategoria)?.naturaleza;
  const cuenta = cuentas.find((c) => c.id === b.cuenta);
  const porque = b.cuentaPor ? porqueEsaCuenta(b.cuentaPor) : null;
  // Una regla, los 4 dígitos o el nombre entero ya la reconocen siempre: ahí no hay nada que recordar.
  const yaSeReconoce = b.cuentaPor !== null && ["regla", "digitos", "nombre"].includes(b.cuentaPor.motivo);
  const regla = cuenta && !yaSeReconoce && !guardado ? reglaParaRecordar(b.pago) : null;
  return (
    <li className={`ia-tarjeta${guardado ? " guardada" : ""}${b.tipo === "ingreso" ? " in" : ""}${conMarca && b.fuera && !guardado ? " fuera" : ""}${conMarca && !b.fuera && !guardado && !estaCompleta(b) ? " falta" : ""}`}>
      <div className="ia-fila">
        {conMarca && !guardado ? (
          <input
            type="checkbox"
            className="ia-marca"
            checked={!b.fuera}
            disabled={bloqueado}
            aria-label={tNuevo.incluir(b.descripcion.trim() || (b.tipo === "gasto" ? t.app.gasto : t.app.ingreso))}
            onChange={(e) => onCambio({ fuera: !e.target.checked })}
          />
        ) : null}
        {soloGastos ? (
          <span />
        ) : (
          <div className="nr-tipo ia-tipo" role="group" aria-label={t.app.tipo}>
            {(["gasto", "ingreso"] as const).map((x) => (
              <button key={x} type="button" aria-pressed={b.tipo === x} disabled={bloqueado} onClick={() => onCambio({ tipo: x, subcategoria: x === b.tipo ? b.subcategoria : "", necesidad: null })}>
                {x === "gasto" ? t.app.gasto : t.app.ingreso}
              </button>
            ))}
          </div>
        )}
        {guardado ? (
          <span className="ia-ok">
            <Check aria-hidden={true} focusable={false} />
            {b.estado === "bandeja" ? tCaptura.enBandeja : tCaptura.guardado}
          </span>
        ) : (
          <button type="button" className="ib" onClick={onDescartar} aria-label={tCaptura.descartar} title={tCaptura.descartar} disabled={bloqueado}>
            <Trash2 aria-hidden={true} focusable={false} />
          </button>
        )}
      </div>

      <div className="ia-fila ia-monto">
        <label className="cap-sel ia-divisa">
          <select aria-label={`${tApuntar.divisa}: ${divisa}`} value={divisa} disabled={bloqueado} onChange={(e) => onCambio({ divisa: e.target.value })}>
            {divisas.map((d) => (
              <option key={d} value={d}>
                {d}
              </option>
            ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
        <input
          className={`ia-importe${b.importe ? "" : " falta"}`}
          inputMode="decimal"
          autoComplete="off"
          aria-label={t.app.importe}
          placeholder={tCaptura.falta}
          value={b.importe}
          disabled={bloqueado}
          maxLength={40}
          onChange={(e) => onCambio({ importe: e.target.value })}
        />
        <input
          type="date"
          className="ia-fecha"
          aria-label={t.app.fecha}
          value={b.fecha}
          max={todayKey()}
          disabled={bloqueado}
          onChange={(e) => onCambio({ fecha: e.target.value || todayKey() })}
        />
      </div>

      <input
        className="nr-desc ia-desc"
        aria-label={t.app.descripcion}
        value={b.descripcion}
        placeholder={t.app.descripcionEj}
        maxLength={NOTA_MAX}
        disabled={bloqueado}
        onChange={(e) => onCambio({ descripcion: e.target.value })}
      />

      <div className="nr-sel">
        <label className={`cap-sel${b.cuenta ? " on" : " falta"}`}>
          <CreditCard aria-hidden={true} focusable={false} />
          <select aria-label={t.app.cuenta} value={b.cuenta} disabled={bloqueado} onChange={(e) => onCambio({ cuenta: e.target.value, cuentaPor: null })}>
            <option value="">{t.app.cuenta}</option>
            {cuentas.map((c) => (
              <option key={c.id} value={c.id}>
                {c.nombre} · {c.divisa}
              </option>
            ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
        {porque ? <p className="ia-porque">{porque}</p> : !b.cuenta && !guardado ? <p className="ia-porque">{b.pago ? tCaptura.cuentaNoReconocida(b.pago) : tCaptura.cuentaPendiente}</p> : null}
        {regla && cuenta ? (
          <div className="ia-recordar" aria-live="polite">
            {recuerdo?.estado === "hecho" ? (
              <p className="ia-listo">✓ {tCaptura.recordado(regla.valor, cuenta.nombre)}</p>
            ) : recuerdo?.estado === "otra" ? (
              <>
                <p>{tCaptura.recordarEnOtra(regla.valor, recuerdo.nombre)}</p>
                <button type="button" className="nr-chip" onClick={() => onRecordar(true)}>
                  {tCaptura.recordarPasar(cuenta.nombre)}
                </button>
              </>
            ) : (
              <>
                <button type="button" className="nr-chip" disabled={bloqueado || recuerdo?.estado === "yendo"} onClick={() => onRecordar()}>
                  <Bookmark size={14} aria-hidden={true} focusable={false} />
                  {tCaptura.recordar(regla.valor, cuenta.nombre)}
                </button>
                {recuerdo?.estado === "no" ? <p className="err">{recuerdo.texto}</p> : null}
              </>
            )}
          </div>
        ) : null}
        <label className={`cap-sel${b.subcategoria ? " on" : ""}`}>
          <select aria-label={t.app.categoria} value={b.subcategoria} disabled={bloqueado} onChange={(e) => onCambio({ subcategoria: e.target.value, necesidad: null })}>
            <option value="">{t.app.categoria}</option>
            {delTipo.map((c) => (
              <optgroup key={c.id} label={c.nombre}>
                {c.subcategorias
                  .filter((s) => !s.oculta)
                  .map((s) => (
                    <option key={s.id} value={s.id}>
                      {s.nombre}
                    </option>
                  ))}
              </optgroup>
            ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
      </div>

      {guardado ? null : (
        <fieldset className="ia-mas" disabled={bloqueado}>
          {b.tipo === "gasto" && b.subcategoria ? (
            <SelectorNecesidad valor={b.necesidad} deCategoria={esNecesidad(naturaleza) ? naturaleza : "sin_clasificacion"} nombre={tRegistros.necesidad} onCambio={(necesidad) => onCambio({ necesidad })} />
          ) : null}
          {b.etiquetasNuevas.length ? (
            <div className="nr-sug" role="group" aria-label={tCaptura.etiquetaNueva}>
              {b.etiquetasNuevas.map((n) => (
                <button key={n} type="button" className="nr-chip ia-nueva" title={tCaptura.etiquetaNueva} onClick={() => onCambio({ etiquetasNuevas: b.etiquetasNuevas.filter((x) => x !== n) })}>
                  #{n}
                  <small>{tCaptura.etiquetaNueva}</small>
                  <X size={14} aria-hidden={true} focusable={false} />
                </button>
              ))}
            </div>
          ) : null}
          <SelectorEtiquetas catalogo={catalogo} elegidas={b.etiquetas} onCambio={(etiquetas) => onCambio({ etiquetas })} onCrear={onEtiqueta} />
        </fieldset>
      )}

      {b.error ? (
        <p className="err" role="alert">
          {b.error}
        </p>
      ) : null}

      {guardado ? null : (
        <div className="ia-acciones">
          {onCompartir && b.tipo === "gasto" ? (
            <button type="button" className="btn-s" onClick={onCompartir} disabled={bloqueado || importeDeLaCuenta(b.importe) === null}>
              <Users aria-hidden={true} focusable={false} />
              {ta.compartido}
            </button>
          ) : null}
          <button type="button" className={conMarca ? "btn-s" : "btn-p"} onClick={onGuardar} disabled={bloqueado}>
            <Check aria-hidden={true} focusable={false} />
            {b.estado === "guardando" ? tApuntar.guardando : tCaptura.guardar}
          </button>
        </div>
      )}
    </li>
  );
}
