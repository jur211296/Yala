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
 * - La foto se reduce en el navegador antes de subir: lado mayor 1536 px (el `maxEdge` de `photo.read`) y JPEG. Nunca
 *   se amplía. Lo que el navegador no sabe abrir (un HEIC en Chrome) se dice sin gastar una lectura.
 * - La voz se graba con `MediaRecorder` si el navegador lo permite, hasta 2 minutos; si no, se sube un audio.
 * - 403 dice el plan (o la prueba agotada) y 429 el cupo, con el texto de la captura (`tCaptura`).
 */
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { useEffect, useMemo, useRef, useState, type RefObject } from "react";
import { Bookmark, Camera, Check, ChevronDown, CreditCard, FileAudio, Inbox, Mic, PenLine, ReceiptText, RotateCcw, Sparkles, Square, Trash2, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tCaptura } from "../../i18n/areas/ia";
import { tRegistros } from "../../i18n/areas/registros";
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
import { moneyCompleto, todayKey } from "../format";
import { usePreferencias } from "../preferencias";
import { propuestaALaVista } from "../soloGastos";
import { importeDeLaCuenta } from "../importe";
import { usePermiso } from "../yala-ia/Permiso";
import { recordarCuenta } from "./cuentas";
import { esNecesidad, SelectorEtiquetas, SelectorNecesidad } from "./edicion";
import { alCerrar, borradorDe, cuerpoDeBandeja, recordarEn, sinGuardar, type Borrador } from "./propuestas";

const t = texts();

export type ModoCaptura = "texto" | "foto" | "voz";

/** Lado mayor de la foto que sube (el `maxEdge` de `photo.read`) y su calidad JPEG. */
export const FOTO_LADO_MAX = 1536;
const FOTO_CALIDAD = 0.85;
/** El tope del Worker es de 4 MB decodificados: por encima de esto, se vuelve a comprimir más. */
const FOTO_MAX_DATAURL = 5_000_000;
/** La nota de voz más larga que se graba. */
export const VOZ_MAX_SEGUNDOS = 120;
const TEXTO_MAX = 1000;

const DIVISAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD);

/** Las medidas reducidas para que el lado mayor no pase de `max`. Nunca se amplía. */
export function medidasReducidas(ancho: number, alto: number, max = FOTO_LADO_MAX): { ancho: number; alto: number } {
  const mayor = Math.max(ancho, alto);
  if (mayor <= max || mayor <= 0) return { ancho, alto };
  const k = max / mayor;
  return { ancho: Math.max(1, Math.round(ancho * k)), alto: Math.max(1, Math.round(alto * k)) };
}

/** La foto elegida, reducida y en JPEG (`data:image/jpeg;base64,…`). `null`: el navegador no pudo abrirla. */
export async function fotoReducida(archivo: File): Promise<string | null> {
  let imagen: ImageBitmap;
  try {
    imagen = await createImageBitmap(archivo);
  } catch {
    return null;
  }
  const { ancho, alto } = medidasReducidas(imagen.width, imagen.height);
  const lienzo = document.createElement("canvas");
  lienzo.width = ancho;
  lienzo.height = alto;
  const ctx = lienzo.getContext("2d");
  if (!ctx) return null;
  // Fondo blanco: un PNG con transparencia saldría negro en JPEG.
  ctx.fillStyle = "#fff";
  ctx.fillRect(0, 0, ancho, alto);
  ctx.drawImage(imagen, 0, 0, ancho, alto);
  imagen.close();
  let url = lienzo.toDataURL("image/jpeg", FOTO_CALIDAD);
  if (url.length > FOTO_MAX_DATAURL) url = lienzo.toDataURL("image/jpeg", 0.6);
  return url.startsWith("data:image/jpeg;base64,") ? url : null;
}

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
  const [foto, setFoto] = useState<string | null>(null);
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

  const reiniciar = () => {
    setRespuesta(null);
    setBorradores([]);
    setAviso(null);
    setAvisoPro(false);
  };

  const cambiarModo = (m: ModoCaptura) => {
    if (m === modo) return;
    if (grabando) parar(true);
    ponerASalvo(() => {
      reiniciar();
      onModo(m);
    });
  };

  // ─── Leer ─────────────────────────────────────────────────────────────────────────────────────────────────
  const leer = async () => {
    if (leyendo) return;
    const idioma = lang();
    const zona = zonaDelNavegador();
    let pedido: () => Promise<RespuestaDeCaptura>;
    if (modo === "texto") {
      if (!texto.trim()) return;
      pedido = () => capturaDeTexto(texto.trim(), idioma, zona);
    } else if (modo === "foto") {
      if (!foto) return;
      pedido = () => capturaDeFoto(foto, idioma, zona);
    } else {
      if (!audio) return;
      pedido = () => capturaDeVoz(audio, nombreDeAudio(audio.type), idioma, zona);
    }
    setLeyendo(true);
    reiniciar();
    try {
      const r = await pedido();
      setRespuesta(r);
      setBorradores(r.propuestas.map((p, i) => borradorDe(propuestaALaVista(p, soloGastos), i, { cuentas: cuentasVisibles, subcategorias: subVisibles })));
    } catch (err) {
      if (permiso.falta(err, () => void leer())) return;
      const e = estadoDeCaptura(err);
      setAviso(textoDeEstadoCaptura(e));
      setAvisoPro(e === "pro" || e === "prueba");
    } finally {
      setLeyendo(false);
    }
  };

  // ─── Foto ─────────────────────────────────────────────────────────────────────────────────────────────────
  const alElegirFoto = async (archivo: File | undefined) => {
    if (!archivo) return;
    reiniciar();
    const url = await fotoReducida(archivo);
    if (!url) {
      setFoto(null);
      setAviso(tCaptura.fotoNoLeida);
      return;
    }
    setFoto(url);
  };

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
    reiniciar();
    setAudio(null);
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
      if (s >= VOZ_MAX_SEGUNDOS) parar();
    }, 250);
  };

  const alElegirAudio = (archivo: File | undefined) => {
    if (!archivo) return;
    reiniciar();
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

  const guardarTodos = async () => {
    let todos = true;
    // De uno en uno: el límite de escritura de la nube es por ráfaga, y así cada tarjeta dice lo suyo.
    for (const b of pendientes) if (!(await guardarUno(b))) todos = false;
    if (todos) onTerminado();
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
  const ponerASalvo = (despues: () => void) => {
    if (ocupado) return;
    const { aBandeja, sinMonto } = alCerrar(borradores);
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
  const listo = modo === "texto" ? !!texto.trim() : modo === "foto" ? !!foto : !!audio && !grabando;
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

      {respuesta === null ? (
        <div className="ia-entrada">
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
              {foto ? <img src={foto} alt="" className="ia-miniatura" /> : null}
              <button type="button" className="btn-s" onClick={() => entradaFoto.current?.click()} disabled={leyendo}>
                <Camera aria-hidden={true} focusable={false} />
                {foto ? tCaptura.otraFoto : tCaptura.elegirFoto}
              </button>
              <input
                ref={entradaFoto}
                type="file"
                accept="image/*"
                hidden
                onChange={(e) => {
                  void alElegirFoto(e.target.files?.[0]);
                  e.target.value = "";
                }}
              />
              <small>{tCaptura.fotoPista}</small>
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
              {audio && !grabando ? <p className="ia-listo">✓ {tCaptura.audioListo}</p> : <small>{tCaptura.vozPista}</small>}
            </div>
          )}
          <button type="button" className="btn-p ia-leer" onClick={() => void permiso.con(() => void leer())} disabled={!listo || leyendo}>
            <Sparkles aria-hidden={true} focusable={false} />
            {leyendo ? tCaptura.leyendo : tCaptura.leer}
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
          {borradores.length === 0 ? (
            chat || respuesta.repetidos.bandeja > 0 ? null : <p className="ia-pista">{tCaptura.nada}</p>
          ) : (
            <>
              <div className="ia-cabecera">
                <h3>{tCaptura.encontrados(borradores.length)}</h3>
                {pendientes.length > 1 ? (
                  <button type="button" className="btn-p" onClick={() => void guardarTodos()} disabled={ocupado}>
                    <Check aria-hidden={true} focusable={false} />
                    {tCaptura.guardarTodos(pendientes.length)}
                  </button>
                ) : null}
              </div>
              <p className="ia-aviso">
                <Sparkles aria-hidden={true} focusable={false} />
                {tCaptura.revisa}
              </p>
              <ul className="ia-lista">
                {borradores.map((b) => (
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
                    onGuardar={() => void guardar(b)}
                    onDescartar={() => descartar(b.clave)}
                  />
                ))}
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
            <button type="button" className="btn-s ia-otra" onClick={() => ponerASalvo(reiniciar)} disabled={ocupado}>
              <RotateCcw aria-hidden={true} focusable={false} />
              {tCaptura.otraVez}
            </button>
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
  onGuardar,
  onDescartar,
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
  onGuardar: () => void;
  onDescartar: () => void;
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
    <li className={`ia-tarjeta${guardado ? " guardada" : ""}${b.tipo === "ingreso" ? " in" : ""}`}>
      <div className="ia-fila">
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
        maxLength={120}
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
          {catalogo?.length === 0 && b.etiquetasNuevas.length ? null : <SelectorEtiquetas catalogo={catalogo} elegidas={b.etiquetas} onCambio={(etiquetas) => onCambio({ etiquetas })} />}
        </fieldset>
      )}

      {b.error ? (
        <p className="err" role="alert">
          {b.error}
        </p>
      ) : null}

      {guardado ? null : (
        <button type="button" className="btn-p ia-guardar" onClick={onGuardar} disabled={bloqueado}>
          <Check aria-hidden={true} focusable={false} />
          {b.estado === "guardando" ? tApuntar.guardando : tCaptura.guardar}
        </button>
      )}
    </li>
  );
}
