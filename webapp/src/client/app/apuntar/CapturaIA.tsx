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
import { useEffect, useMemo, useRef, useState } from "react";
import { Camera, Check, ChevronDown, CreditCard, FileAudio, Mic, PenLine, RotateCcw, Sparkles, Square, Trash2 } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tCaptura } from "../../i18n/areas/ia";
import { STATIC_RATES_PER_USD } from "../../../../../shared-core/src/logic/fx-static";
import {
  capturaDeFoto,
  capturaDeTexto,
  capturaDeVoz,
  crearMovimiento,
  estadoDeCaptura,
  motivoDeEscritura,
  type Categoria,
  type Cuenta,
  type EstadoCaptura,
  type Propuesta,
  type RespuestaDeCaptura,
} from "../api";
import { todayKey } from "../format";
import { usePreferencias } from "../preferencias";
import { propuestaALaVista } from "../soloGastos";
import { importeDeLaCuenta } from "../importe";
import { recordarCuenta } from "./cuentas";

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
function reloj(s: number): string {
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

/** Una propuesta mientras se revisa: los campos como los edita la persona, y su estado de guardado. */
export interface Borrador {
  clave: number;
  tipo: "gasto" | "ingreso";
  importe: string;
  divisa: string | null;
  fecha: string;
  descripcion: string;
  cuenta: string;
  subcategoria: string;
  etiquetas: string[];
  estado: "editando" | "guardando" | "guardado";
  error: string | null;
}

/** De la propuesta de la IA a la tarjeta: sin cuenta propuesta, la primera visible, como en la hoja a mano. */
export function borradorDe(p: Propuesta, clave: number, cuentaPorDefecto: string, subVisibles: ReadonlySet<string>, hoy = todayKey()): Borrador {
  return {
    clave,
    tipo: p.tipo,
    importe: p.importe === null ? "" : p.importe.toFixed(2),
    divisa: p.divisa,
    fecha: p.fecha > hoy ? hoy : p.fecha,
    descripcion: p.descripcion,
    cuenta: p.cuenta ?? cuentaPorDefecto,
    subcategoria: p.subcategoria && subVisibles.has(p.subcategoria) ? p.subcategoria : "",
    etiquetas: p.etiquetas,
    estado: "editando",
    error: null,
  };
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
  const [respuesta, setRespuesta] = useState<RespuestaDeCaptura | null>(null);
  const [borradores, setBorradores] = useState<Borrador[]>([]);
  const grabadora = useRef<MediaRecorder | null>(null);
  const trozos = useRef<Blob[]>([]);
  const temporizador = useRef<number | null>(null);
  const entradaFoto = useRef<HTMLInputElement>(null);
  const entradaAudio = useRef<HTMLInputElement>(null);
  const puedeGrabar = typeof MediaRecorder !== "undefined" && !!navigator.mediaDevices?.getUserMedia;

  const cuentaPorDefecto = cuentas[0]?.id ?? "";
  const grupos = useMemo(() => (categorias ?? []).filter((c) => !c.oculta && c.subcategorias.some((s) => !s.oculta)), [categorias]);
  const subVisibles = useMemo(() => new Set(grupos.flatMap((c) => c.subcategorias.filter((s) => !s.oculta).map((s) => s.id))), [grupos]);

  // Al salir de la hoja, se suelta el micrófono.
  useEffect(() => () => parar(true), []);

  const reiniciar = () => {
    setRespuesta(null);
    setBorradores([]);
    setAviso(null);
    setAvisoPro(false);
  };

  const cambiarModo = (m: ModoCaptura) => {
    if (grabando) parar(true);
    reiniciar();
    onModo(m);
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
      setBorradores(r.propuestas.map((p, i) => borradorDe(propuestaALaVista(p, soloGastos), i, cuentaPorDefecto, subVisibles)));
    } catch (err) {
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
    const divisa = b.divisa ?? cuentas.find((c) => c.id === b.cuenta)?.divisa ?? divisaPreferida;
    poner(b.clave, { estado: "guardando", error: null });
    try {
      await crearMovimiento({
        tipo: b.tipo,
        importe: n,
        divisa,
        cuenta: b.cuenta,
        subcategoria: b.subcategoria,
        nota: b.descripcion.trim(),
        fecha: b.fecha,
        ...(b.etiquetas.length ? { etiquetas: b.etiquetas } : {}),
      });
      recordarCuenta(b.cuenta);
      poner(b.clave, { estado: "guardado" });
      return true;
    } catch (err) {
      poner(b.clave, { estado: "editando", error: textoDeError(err) });
      return false;
    }
  };

  const pendientes = borradores.filter((b) => b.estado !== "guardado");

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
    if (quedan.length > 0 && quedan.every((b) => b.estado === "guardado")) onTerminado();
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
      <div className="nr-dias ia-modos" role="group" aria-label={tCaptura.conIA}>
        {modos.map(({ m, nombre, Icono }) => (
          <button key={m} type="button" className="nr-dia-b" aria-pressed={modo === m} onClick={() => cambiarModo(m)} disabled={leyendo}>
            <Icono aria-hidden={true} focusable={false} />
            {nombre}
          </button>
        ))}
      </div>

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
                    void leer();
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
          <button type="button" className="btn-p ia-leer" onClick={() => void leer()} disabled={!listo || leyendo}>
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
          {borradores.length === 0 ? (
            <p className="ia-pista">{tCaptura.nada}</p>
          ) : (
            <>
              <div className="ia-cabecera">
                <h3>{tCaptura.encontrados(borradores.length)}</h3>
                {pendientes.length > 1 ? (
                  <button type="button" className="btn-p" onClick={() => void guardarTodos()} disabled={pendientes.some((b) => b.estado === "guardando")}>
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
                    nombresDeEtiquetas={respuesta.etiquetas}
                    onCambio={(c) => cambiar(b.clave, c)}
                    onGuardar={() => void guardar(b)}
                    onDescartar={() => descartar(b.clave)}
                  />
                ))}
              </ul>
            </>
          )}
          <button type="button" className="btn-s ia-otra" onClick={reiniciar}>
            <RotateCcw aria-hidden={true} focusable={false} />
            {tCaptura.otraVez}
          </button>
        </div>
      )}

      {aviso ? (
        <p className="err" role="alert">
          {aviso}
        </p>
      ) : null}
      {aviso && avisoPro ? <CandadoProIPhone /> : null}

      <button type="button" className="ia-amano" onClick={onAMano}>
        {tCaptura.aMano}
      </button>
    </div>
  );
}

function TarjetaPropuesta({
  b,
  soloGastos,
  cuentas,
  grupos,
  divisaPreferida,
  nombresDeEtiquetas,
  onCambio,
  onGuardar,
  onDescartar,
}: {
  b: Borrador;
  soloGastos: boolean;
  cuentas: Cuenta[];
  grupos: Categoria[];
  divisaPreferida: string;
  nombresDeEtiquetas: Record<string, string>;
  onCambio: (c: Partial<Borrador>) => void;
  onGuardar: () => void;
  onDescartar: () => void;
}) {
  const guardado = b.estado === "guardado";
  const bloqueado = guardado || b.estado === "guardando";
  const divisa = b.divisa ?? cuentas.find((c) => c.id === b.cuenta)?.divisa ?? divisaPreferida;
  const divisas = DIVISAS.includes(divisa) ? DIVISAS : [divisa, ...DIVISAS];
  const delTipo = grupos.filter((c) => c.es_ingreso === (b.tipo === "ingreso"));
  const etiquetas = b.etiquetas.map((id) => nombresDeEtiquetas[id]).filter((n): n is string => !!n);
  return (
    <li className={`ia-tarjeta${guardado ? " guardada" : ""}${b.tipo === "ingreso" ? " in" : ""}`}>
      <div className="ia-fila">
        {soloGastos ? (
          <span />
        ) : (
          <div className="nr-tipo ia-tipo" role="group" aria-label={t.app.tipo}>
            {(["gasto", "ingreso"] as const).map((x) => (
              <button key={x} type="button" aria-pressed={b.tipo === x} disabled={bloqueado} onClick={() => onCambio({ tipo: x, subcategoria: x === b.tipo ? b.subcategoria : "" })}>
                {x === "gasto" ? t.app.gasto : t.app.ingreso}
              </button>
            ))}
          </div>
        )}
        {guardado ? (
          <span className="ia-ok">
            <Check aria-hidden={true} focusable={false} />
            {tCaptura.guardado}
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
        <label className={`cap-sel${b.cuenta ? " on" : ""}`}>
          <CreditCard aria-hidden={true} focusable={false} />
          <select aria-label={t.app.cuenta} value={b.cuenta} disabled={bloqueado} onChange={(e) => onCambio({ cuenta: e.target.value, divisa: null })}>
            <option value="">{t.app.cuenta}</option>
            {cuentas.map((c) => (
              <option key={c.id} value={c.id}>
                {c.nombre} · {c.divisa}
              </option>
            ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
        <label className={`cap-sel${b.subcategoria ? " on" : ""}`}>
          <select aria-label={t.app.categoria} value={b.subcategoria} disabled={bloqueado} onChange={(e) => onCambio({ subcategoria: e.target.value })}>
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

      {etiquetas.length ? (
        <p className="ia-etiquetas">
          {etiquetas.map((n) => (
            <span key={n} className="nr-chip nr-chip-txt">
              #{n}
            </span>
          ))}
        </p>
      ) : null}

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
