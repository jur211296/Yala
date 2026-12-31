/**
 * Ajustes (antes «Configurar») en la beta: la cuenta, los navegadores conectados (cerrar las demás), ocultar montos al abrir, los
 * temas de la app (`ajustes/Temas.tsx`, YAL-883), el idioma (los 16 de la app,
 * lote 2b) y salir. Yala Pro se cambia en el iPhone; las cuentas, en Cuentas.
 *
 * Lote 17 de la auditoría del 16-dic-2026 (`ajustes/Listas.tsx`): «Organización» arriba, como en la app (Yala Pro,
 * Categorías y Etiquetas, Exportar datos), y «¿Necesitas ayuda?» y «Legal» antes de salir. Desde la escritura directa
 * (parte 4) las categorías, subcategorías y etiquetas se crean, editan, ocultan y ordenan en su hoja, directo en la nube.
 *
 * Lote 5 de «Yala web como la app» (decisión D8): se llama «Ajustes», como en la app, y su dirección sigue siendo
 * `/configurar`. Arriba el avatar grande con el nombre y el correo; debajo, grupos de filas con el cuadrito de color e
 * ícono de los Ajustes de iOS, en una columna de 700 px (el ancho legible de la app).
 *
 * Paridad 3/9: bajo «Organización», «Favoritos» abre su hoja (`Favoritos.tsx`) para crearlos, editarlos, ordenarlos,
 * borrarlos o registrar uno en un toque, como Ajustes → Favoritos en la app. Es una capa (`favoritos`): Atrás la cierra.
 *
 * YAL-859: elegir la moneda principal y las secundarias (`ElegirMoneda.tsx`), y activar Yala completo, cerrar las demás sesiones con
 * confirmación y eliminar la cuenta (`CuentaYala.tsx`).
 *
 * YAL-884: «Tu IA» (qué asistentes tienen acceso y desconectarlos) y «Qué sale en el resumen» abren su hoja.
 *
 * YAL-883: «Mascota de Yala IA» lleva los cuatro interruptores de la app, que viajan en la cuenta, y cada ajuste dice qué cambia.
 */
import { useCallback, useEffect, useId, useRef, useState, type ReactNode } from "react";
import { ArrowDownRight, Bell, Bot, CalendarDays, CalendarRange, ChartColumn, ChevronRight, CircleHelp, Cloud, Coins, Droplet, EyeOff, Globe, Hash, Languages, LayoutList, List, Check, LogOut, Mail, Mic, Minus, Monitor, Palette, Pencil, Sparkles, Star, Trash2, TrendingUp, UserRound, Wallet, X } from "lucide-react";
import { chosenLang, LANGS, setChosenLang, texts, type Lang } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { anotarPro, aplicarTema, temaDelIPhone, temaElegido, temaPropio } from "../tema";
import { getJson, postJson, type Sesion } from "./api";
import { ago, todayKey } from "./format";
import { SalirDeTodos } from "./SalirDeTodos";
import { Avatar, readHidePref, writeHidePref, type Me } from "./Shell";
import { Ayuda, Organizacion } from "./ajustes/Listas";
import { FOTO_LADO, ponerFoto, useFoto } from "./ajustes/foto";
import { HojaTemas, NOMBRE_DE_TEMA } from "./ajustes/Temas";
import { fotoReducida } from "./apuntar/imagen";
import { letras } from "./letras";
import {
  aspectoTarjeta,
  calendarioDePrefs,
  COLOR_DE_FABRICA,
  contenidoAvatar,
  edicionDelPerfil,
  guardarYRecargar,
  IDIOMAS_DE_VOZ,
  iniciales,
  NOMBRE_MAX,
  nombreHasta30,
  PERFIL_COLORES,
  PERFIL_EMOJIS,
  PERFIL_SIMBOLOS,
  perfilDeEdicion,
  periodosPorDefecto,
  PLANTILLAS,
  textoDeLaGota,
  textoDePreferencia,
  textosDelPerfil,
  textoSobre,
  usePreferencias,
  type EdicionPerfil,
  type Preferencias,
  type SitiosDeLaGota,
} from "./preferencias";
import { Hoja } from "./Hoja";
import { HojaDiaDeCobro } from "./MiMes";
import { nombrePeriodo } from "./RegistrosFiltros";
import { tMiMes } from "../i18n/areas/mi-mes";
import { Campo, Campos, SelectorIcono, Segmentos, textoDeFallo } from "./formulario";
import { iconoLucide } from "./simbolos";
import { tAjustes } from "../i18n/areas/ajustes";
import { tApariencia as tx } from "../i18n/areas/apariencia";
import { SeccionMonedas } from "./Divisas";
import { HojaActivar, HojaEliminar, PreguntaCerrarDemas } from "./CuentaYala";
import { tCuentaYala } from "../i18n/areas/cuenta-yala";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { tRegistros as tr } from "../i18n/areas/registros";
import { tCompartido as tco } from "../i18n/areas/compartido";
import { tMascota } from "../i18n/areas/mascota";
import { Gota, useGotaVisible } from "./mascota/Gota";
import { guardarGotaVisible } from "./mascota/mascota";
import { HojaFavoritos } from "./Favoritos";
import { HojaAlertas, HojaCorreo } from "./ajustes/CorreoYAlertas";
import { HojaResumen } from "./ajustes/Resumen";
import { HojaTuIA } from "./ajustes/TuIA";
import { tAvisos } from "../i18n/areas/avisos";
import { tIntegraciones } from "../i18n/areas/integraciones";
import { tCorreo } from "../i18n/areas/correoAlertas";
import { useCategorias } from "./categorias";
import { SeccionIA } from "./yala-ia/AjustesIA";
import { capaDe, nav, usePaso } from "./navegacion";
import type { TipoPeriodo } from "../../worker/lecturas/periodos";
import { PERFIL_DE_FABRICA } from "../../worker/lecturas/preferencias";

const t = texts();
const tc = deArea(TEXTOS);

/** El cuadrito de color con su ícono, como las filas de Ajustes de la app. */
function Cuadro({ color, children }: { color: string; children: ReactNode }) {
  return (
    <span className="aj-sq" style={{ background: color }} aria-hidden="true">
      {children}
    </span>
  );
}
const I = { "aria-hidden": true, focusable: false } as const;

/** El nombre de un período predeterminado, como en el selector de Registros: «Mi mes» con sus fechas o, sin día elegido, qué es. */
function nombreDelPredeterminado(tipo: TipoPeriodo, p: Preferencias): string {
  const nombre = nombrePeriodo({ tipo }, calendarioDePrefs(todayKey(), p));
  return tipo === "cobro" && p.diaDeCobro === null ? `${nombre} · ${tMiMes.queEs}` : nombre;
}

const ed = tAjustes.edicion;

/** Una fila de «Personalización» con su selector (paridad 7/9: se guarda en la cuenta y llega al iPhone). */
function FilaSelect<T extends string | number>({ color, icono, titulo, nota, valor, opciones, onChange, disabled }: {
  color: string;
  icono: ReactNode;
  titulo: string;
  /** Qué cambia y dónde se ve, debajo del título. */
  nota?: string;
  valor: T;
  opciones: readonly { v: T; texto: string }[];
  onChange: (v: T) => void;
  disabled: boolean;
}) {
  return (
    <label className="aj-fila">
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">
        {titulo}
        {nota ? <span>{nota}</span> : null}
      </span>
      <select value={String(valor)} disabled={disabled} onChange={(e) => onChange(opciones.find((o) => String(o.v) === e.target.value)!.v)}>
        {opciones.map((o) => (
          <option key={String(o.v)} value={String(o.v)}>
            {o.texto}
          </option>
        ))}
      </select>
    </label>
  );
}

/** Una fila de «Personalización» con su interruptor. `nota`: qué hace, debajo del título. */
function FilaSwitch({ color, icono, titulo, nota, valor, onChange, disabled }: { color: string; icono: ReactNode; titulo: string; nota?: string; valor: boolean; onChange: (v: boolean) => void; disabled: boolean }) {
  return (
    <label className="aj-fila">
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">
        {titulo}
        {nota ? <span>{nota}</span> : null}
      </span>
      <input className="sw" type="checkbox" role="switch" checked={valor} disabled={disabled} onChange={(e) => onChange(e.target.checked)} />
    </label>
  );
}

/**
 * «¿Activar modo solo gastos?»: cambia lo que se ve en la web y en el iPhone, así que se pregunta al encender y al apagar, con
 * los textos de la app (`UsageModeSettingsView`). Referencia de Mobbin: folk, «Turn on auto-update on Tags?».
 */
function PreguntaSoloGastos({ encender, onSi, onNo }: { encender: boolean; onSi: () => void; onNo: () => void }) {
  const uid = useId();
  const si = useRef<HTMLButtonElement | null>(null);
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onNo} inicial={si}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{encender ? tp.soloGastosActivar : tp.soloGastosDesactivar}</h2>
      </div>
      <p className="aj-pregunta">{encender ? tp.soloGastosActivarTexto : tp.soloGastosDesactivarTexto}</p>
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onNo}>
          {t.app.cancelar}
        </button>
        <button className="btn-p" type="button" ref={si} onClick={onSi}>
          {encender ? tp.activar : tp.desactivar}
        </button>
      </div>
    </Hoja>
  );
}

/** «Temas»: el que se ve o, si se sigue al del iPhone, eso. */
const temaDeLaFila = (): string => (temaPropio() === null && temaDelIPhone() ? tx.comoEnTuIphone : NOMBRE_DE_TEMA[temaElegido()]);

/** «Español», cada uno en su idioma, como en la app. */
const nombreDeVoz = (v: string): string => {
  if (v === "system") return tx.vozDeLaApp;
  const n = new Intl.DisplayNames([v], { type: "language" }).of(v) ?? v;
  return n.charAt(0).toLocaleUpperCase(v) + n.slice(1);
};

/** Los tres sitios de la Gota con interruptor propio, en el orden de la app. */
const SITIOS: readonly (readonly [Exclude<keyof SitiosDeLaGota, "visible">, string])[] = [["vacios", tx.gotaVacios], ["presupuestos", tx.gotaPresupuestos], ["grupos", tx.gotaGrupos]];

type SeccionDeAviso = "app" | "grupos" | "gota" | "web";

function sessionTitle(s: Sesion): string {
  return t.app.en(s.navegador || t.app.navegador, s.sistema);
}

function sessionLine(s: Sesion): string {
  return [s.ciudad, ago(s.ultimoUso), s.equipoCompartido ? t.app.equipoCompartidoCorto : null].filter(Boolean).join(" · ");
}

/** `onCambio`: cambió algo que mueve las cifras, y la web las vuelve a pedir. */
export function Configurar({ me, onToast, refresco, onCambio }: { me: Me; onToast: (msg: string) => void; refresco: number; onCambio: () => void }) {
  const [sesiones, setSesiones] = useState<Sesion[] | null>(null);
  const [error, setError] = useState<"carga" | "cierre" | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [hideOnOpen, setHideOnOpen] = useState(readHidePref);
  const [idioma, setIdioma] = useState<Lang | "">(chosenLang() ?? "");
  const [tema, setTema] = useState(temaDeLaFila);
  /** Si la cuenta tiene Pro, para el candado de los temas. `null`: aún no se sabe. */
  const [pro, setPro] = useState<boolean | null>(null);
  const conGota = useGotaVisible();
  /** Lo que se pregunta antes de cambiar «Solo gastos»: encenderlo, apagarlo o nada. */
  const [preguntaSoloGastos, setPreguntaSoloGastos] = useState<boolean | null>(null);
  /** «¿Cerrar las demás sesiones web?», con los textos de la app. */
  const [preguntaCerrar, setPreguntaCerrar] = useState(false);
  const paso = usePaso();
  const hojaFavoritos = capaDe(paso, "favoritos");
  const hojaPerfil = capaDe(paso, "editar-perfil");
  const hojaCorreo = capaDe(paso, "correo-banco");
  const hojaAlertas = capaDe(paso, "alertas");
  const hojaTemas = capaDe(paso, "temas");
  /** «¿Qué día te pagan?», al elegir «Mi mes» como predeterminado sin haberlo dicho antes. */
  const [eligiendoDia, setEligiendoDia] = useState(false);
  const [guardando, setGuardando] = useState(false);
  const [aviso, setAviso] = useState<{ texto: string; error: boolean; en: SeccionDeAviso } | null>(null);
  const categorias = useCategorias();

  const load = useCallback(() => {
    setError(null);
    getJson<{ sesiones: Sesion[] }>("/api/sesiones").then((r) => setSesiones(r.sesiones), () => setError("carga"));
  }, []);
  useEffect(load, [load, refresco]);
  useEffect(() => {
    getJson<{ pro: boolean }>("/api/ajustes/plan").then(
      (r) => {
        setPro(r.pro);
        anotarPro(r.pro);
        aplicarTema(temaElegido());
        setTema(temaDeLaFila());
      },
      () => undefined,
    );
  }, [refresco]);

  const close = async (id: string | null) => {
    setBusy(id ?? "todas");
    setError(null);
    try {
      if (id) await postJson("/api/sesiones/cerrar", { id });
      else await postJson("/api/sesiones/cerrar-otras", {});
      onToast(t.app.cerradaToast);
      load();
    } catch {
      setError("cierre");
    } finally {
      setBusy(null);
    }
  };

  const others = (sesiones ?? []).filter((s) => !s.esta);
  const mine = (sesiones ?? []).find((s) => s.esta);
  // Sin nombre de Apple o Google, el servidor manda el correo como nombre: se enseña una sola vez, como correo.
  const nombre = me.nombre && me.nombre !== me.correo ? me.nombre : null;
  /** Lo que la persona configuró en la app; desde la paridad 7/9 también se cambia aquí y llega al iPhone. */
  const p = usePreferencias();
  const tarjeta = aspectoTarjeta(p.perfil);
  /** Con color o fondo elegidos, la tarjeta los lleva; sin elegir nada es una tarjeta más: el índigo relleno es de la acción. */
  const conFondo = p.guardadas && (p.perfil.tarjeta !== null || p.perfil.color !== null);
  const nombreDePerfil = (p.guardadas ? p.perfil.nombre : null) ?? nombre;
  const guardar = async (cambios: Record<string, string> | null, en: SeccionDeAviso = "app") => {
    if (!cambios) return;
    setGuardando(true);
    setAviso(null);
    try {
      await guardarYRecargar(cambios);
      if (en === "grupos") onCambio();
      setAviso({ texto: ed.guardado, error: false, en });
    } catch (err) {
      setAviso({ texto: textoDeFallo(err, {}), error: true, en });
    } finally {
      setGuardando(false);
    }
  };
  /** El general de la Gota: en la cuenta, como en la app. Si todavía no se puede guardar ahí, vale en este navegador. */
  const mostrarGota = async (v: boolean) => {
    // Antes de contestar la cuenta ya se ve: es de este navegador hasta que coincidan.
    guardarGotaVisible(v);
    if (me.soloGrupos) return;
    try {
      await guardarYRecargar(textoDeLaGota("visible", v));
    } catch {
      // Se queda en este navegador, como siempre.
    }
    guardarGotaVisible(v);
  };
  /** Cada aviso, debajo de la sección donde se cambió. */
  const avisoDe = (en: SeccionDeAviso) =>
    aviso?.en === en ? (
      <p className={aviso.error ? "fm-error aj-pie" : "aj-pie"} role={aviso.error ? "alert" : "status"}>
        {aviso.texto}
      </p>
    ) : null;
  /** «Editar perfil»: sobre la tarjeta de color toma su texto, para leerse en cualquier plantilla. */
  const editarPerfil = (sobreTarjeta: boolean) =>
    me.soloGrupos ? null : (
      <button
        className="btn-s"
        type="button"
        aria-haspopup="dialog"
        onClick={() => nav().abrir({ tipo: "editar-perfil" })}
        style={sobreTarjeta ? { background: "color-mix(in srgb, currentColor 16%, transparent)", color: "inherit" } : undefined}
      >
        <Pencil {...I} />
        {tp.editarPerfil}
      </button>
    );

  return (
    <div className="ajustes">
      {/* La tarjeta de perfil de la app: su plantilla (sin los dibujos) o «Tu color», con el texto que se lee encima. */}
      <section className="aj-perfil aj-yo" aria-label={t.app.tuCuenta} style={conFondo ? { background: tarjeta.fondo, color: tarjeta.texto } : undefined}>
        <Avatar nombre={nombreDePerfil ?? me.nombre} grande />
        <div className="aj-quien">
          {nombreDePerfil ? <b>{nombreDePerfil}</b> : null}
          {me.correo ? <span style={conFondo ? { color: "inherit", opacity: 0.8 } : undefined}>{me.correo}</span> : null}
        </div>
        {editarPerfil(conFondo)}
      </section>
      {hojaPerfil && !me.soloGrupos ? <HojaPerfil nombreDeLaSesion={nombre} onClose={() => nav().cerrar()} /> : null}

      <Organizacion soloGrupos={me.soloGrupos === true} refresco={refresco} />
      {me.soloGrupos ? null : (
        <div className="aj-grupo aj-fav">
          <button className="aj-fila aj-ir" type="button" onClick={() => nav().abrir({ tipo: "favoritos" })}>
            <Cuadro color="#FFCC00">
              <Star {...I} />
            </Cuadro>
            <span className="aj-t">{tx.registrosFavoritos}</span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
        </div>
      )}
      {hojaFavoritos && !me.soloGrupos ? <HojaFavoritos desde="ajustes" categorias={categorias} onClose={() => nav().cerrar()} /> : null}
      {/* Paridad 8/9: el correo del banco (con las reglas de captura de cada cuenta) y las notificaciones, como en Ajustes de la app. */}
      {me.soloGrupos ? null : (
        <div className="aj-grupo">
          <button className="aj-fila aj-ir" type="button" onClick={() => nav().abrir({ tipo: "correo-banco" })}>
            <Cuadro color="#0A84FF">
              <Mail {...I} />
            </Cuadro>
            <span className="aj-t">{tCorreo.correo.titulo}</span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
          <button className="aj-fila aj-ir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "tu-ia" })}>
            <Cuadro color="#5E5CE6">
              <Bot {...I} />
            </Cuadro>
            <span className="aj-t">
              {tIntegraciones.tuIA}
              <span>{tIntegraciones.cuales}</span>
            </span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
          <button className="aj-fila aj-ir" type="button" onClick={() => nav().abrir({ tipo: "alertas" })}>
            <Cuadro color="#FF3B30">
              <Bell {...I} />
            </Cuadro>
            <span className="aj-t">{tCorreo.alertas.titulo}</span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
        </div>
      )}
      {hojaCorreo && !me.soloGrupos ? <HojaCorreo onClose={() => nav().cerrar()} /> : null}
      {hojaAlertas && !me.soloGrupos ? <HojaAlertas onClose={() => nav().cerrar()} /> : null}
      {capaDe(paso, "tu-ia") && !me.soloGrupos ? <HojaTuIA onClose={() => nav().cerrar()} /> : null}
      {capaDe(paso, "resumen-ajustes") && !me.soloGrupos ? <HojaResumen onClose={() => nav().cerrar()} /> : null}

      <section aria-labelledby="aj-cuenta">
        <h2 className="aj-h" id="aj-cuenta">
          {t.app.tuCuenta}
        </h2>
        <div className="aj-grupo">
          {nombre ? (
            <div className="aj-fila">
              <Cuadro color="#0A84FF">
                <UserRound {...I} />
              </Cuadro>
              <span className="aj-t">{t.app.nombre}</span>
              <span className="aj-v">{nombre}</span>
            </div>
          ) : null}
          {me.correo ? (
            <div className="aj-fila">
              <Cuadro color="#0A84FF">
                <Mail {...I} />
              </Cuadro>
              <span className="aj-t">{t.app.correo}</span>
              <span className="aj-v">{me.correo}</span>
            </div>
          ) : null}
          <div className="aj-fila">
            <Cuadro color="#32ADE6">
              <Cloud {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.datos}</span>
            <span className="aj-v">{t.app.datosValor}</span>
          </div>
          {me.soloGrupos ? (
            <button className="aj-fila aj-ir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "activar-completo" })}>
              <Cuadro color="#5E5CE6">
                <Sparkles {...I} />
              </Cuadro>
              <span className="aj-t">{tCuentaYala.actTitulo}</span>
              <span className="aj-v">{tCuentaYala.soloGrupos}</span>
              <ChevronRight className="aj-chev" {...I} />
            </button>
          ) : null}
        </div>
        {me.equipoCompartido ? <p className="note-y">{t.equipoCompartido}</p> : null}
      </section>

      <section aria-labelledby="aj-sesiones" aria-busy={sesiones === null}>
        <h2 className="aj-h" id="aj-sesiones">
          {t.app.sesiones}
        </h2>
        <div className="aj-grupo">
          {error === "cierre" ? (
            <p className="err aj-fila" role="alert">
              {tc.noSeCerro}
            </p>
          ) : null}
          {error === "carga" ? (
            <div className="aj-fila" role="alert">
              <span className="aj-t err">{t.app.noCargo}</span>
              <button className="btn-s" type="button" onClick={load}>
                {t.app.reintentar}
              </button>
            </div>
          ) : null}
          {sesiones === null && !error ? (
            <div className="aj-fila">
              <div className="skel" />
            </div>
          ) : null}
          {mine ? (
            <div className="aj-fila">
              <Cuadro color="#30D158">
                <Monitor {...I} />
              </Cuadro>
              <span className="aj-t">
                <b>
                  {t.app.estaSesion} · {sessionTitle(mine)}
                </b>
                <span>{sessionLine(mine)}</span>
              </span>
            </div>
          ) : null}
          {others.map((s) => (
            <div className="aj-fila" key={s.id}>
              <Cuadro color="#8E8E93">
                <Globe {...I} />
              </Cuadro>
              <span className="aj-t">
                <b>{sessionTitle(s)}</b>
                <span>{sessionLine(s)}</span>
              </span>
              <button className="danger" type="button" disabled={busy !== null} onClick={() => void close(s.id)}>
                {t.app.cerrarSesion}
              </button>
            </div>
          ))}
          {sesiones && others.length === 0 ? <p className="aj-fila empty">{t.app.soloEsta}</p> : null}
          {others.length > 1 ? (
            <div className="aj-fila">
              <button className="danger aj-todo" type="button" disabled={busy !== null} onClick={() => setPreguntaCerrar(true)}>
                {t.app.cerrarLasDemas}
              </button>
            </div>
          ) : null}
          {preguntaCerrar ? (
            <PreguntaCerrarDemas
              onNo={() => setPreguntaCerrar(false)}
              onSi={() => {
                setPreguntaCerrar(false);
                void close(null);
              }}
            />
          ) : null}
        </div>
        <p className="aj-pie">{t.app.sesionesNota}</p>
      </section>

      {me.soloGrupos ? null : (
        <section aria-labelledby="aj-app">
          <h2 className="aj-h" id="aj-app">
            {tp.seccion}
          </h2>
          <div className="aj-grupo" aria-busy={guardando}>
            <FilaSelect
              color="#5856D6"
              icono={<Hash {...I} />}
              titulo={tp.decimales}
              nota={tx.decimales}
              valor={p.decimales}
              opciones={[
                { v: 0, texto: tp.sinDecimales },
                { v: 1, texto: tp.unDecimal },
                { v: 2, texto: tp.dosDecimales },
              ]}
              onChange={(v) => void guardar(textoDePreferencia("decimales", v))}
              disabled={guardando}
            />
            <FilaSelect
              color="#34C759"
              icono={<Coins {...I} />}
              titulo={tp.formato}
              nota={tx.formato}
              valor={p.formato}
              opciones={[
                { v: "simbolo", texto: tp.simbolo },
                { v: "codigo", texto: tp.codigo },
              ]}
              onChange={(v) => void guardar(textoDePreferencia("formato", v))}
              disabled={guardando}
            />
            <FilaSwitch color="#FF9500" icono={<TrendingUp {...I} />} titulo={tp.variaciones} nota={tx.variaciones} valor={p.variaciones} onChange={(v) => void guardar(textoDePreferencia("variaciones", v))} disabled={guardando} />
            <FilaSelect
              color="#FF3B30"
              icono={<CalendarDays {...I} />}
              titulo={tp.periodo}
              nota={tx.periodo}
              valor={p.periodo ?? "mes"}
              opciones={periodosPorDefecto(p).map((v) => ({ v, texto: nombreDelPredeterminado(v, p) }))}
              onChange={(v) => (v === "cobro" && p.diaDeCobro === null ? setEligiendoDia(true) : void guardar(textoDePreferencia("periodo", v)))}
              disabled={guardando}
            />
            <FilaSelect
              color="#FF2D55"
              icono={<CalendarRange {...I} />}
              titulo={tp.primerDia}
              nota={tx.primerDia}
              valor={p.primerDia}
              opciones={[
                { v: 1, texto: tp.domingo },
                { v: 2, texto: tp.lunes },
              ]}
              onChange={(v) => void guardar(textoDePreferencia("primerDia", v))}
              disabled={guardando}
            />
            <FilaSwitch color="#AF52DE" icono={<ArrowDownRight {...I} />} titulo={tp.soloGastos} nota={tp.soloGastosNota} valor={p.soloGastos} onChange={setPreguntaSoloGastos} disabled={guardando} />
            {eligiendoDia ? (
              <HojaDiaDeCobro
                hoy={todayKey()}
                onClose={() => setEligiendoDia(false)}
                onGuardado={() => {
                  setEligiendoDia(false);
                  void guardar(textoDePreferencia("periodo", "cobro"));
                }}
              />
            ) : null}
            {preguntaSoloGastos === null ? null : (
              <PreguntaSoloGastos
                encender={preguntaSoloGastos}
                onNo={() => setPreguntaSoloGastos(null)}
                onSi={() => {
                  setPreguntaSoloGastos(null);
                  void guardar(textoDePreferencia("soloGastos", preguntaSoloGastos));
                }}
              />
            )}
            <FilaSwitch color="#FFCC00" icono={<Sparkles {...I} />} titulo={tp.iconos} nota={tx.iconos} valor={p.iconosDeColor} onChange={(v) => void guardar(textoDePreferencia("iconosDeColor", v))} disabled={guardando} />
            <FilaSwitch color="#30B0C7" icono={<CircleHelp {...I} />} titulo={tx.ayudas} nota={tx.ayudasNota} valor={p.ayudas} onChange={(v) => void guardar(textoDePreferencia("ayudas", v))} disabled={guardando} />
            <FilaSelect
              color="#8E8E93"
              icono={<Minus {...I} />}
              titulo={tx.promedio}
              nota={tx.promedioNota}
              valor={p.promedio}
              opciones={[
                { v: 0, texto: tx.sinPromedio },
                { v: 1, texto: tx.unPromedio },
                { v: 2, texto: tx.porTramos },
              ]}
              onChange={(v) => void guardar(textoDePreferencia("promedio", v))}
              disabled={guardando}
            />
            <button className="aj-fila aj-ir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "resumen-ajustes" })}>
            <Cuadro color="#007AFF">
              <LayoutList {...I} />
            </Cuadro>
            <span className="aj-t">
              {tAvisos.resumen}
            </span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
          </div>
          {avisoDe("app")}
          <p className="aj-pie">{tp.notaSincronizada}</p>
        </section>
      )}
      {me.soloGrupos ? null : (
        <section aria-labelledby="aj-grupos">
          <h2 className="aj-h" id="aj-grupos">
            {t.app.grupos}
          </h2>
          <div className="aj-grupo" aria-busy={guardando}>
            <FilaSwitch color="#5856D6" icono={<Wallet {...I} />} titulo={tco.saldo} valor={p.gruposEnSaldo} onChange={(v) => void guardar(textoDePreferencia("gruposEnSaldo", v), "grupos")} disabled={guardando} />
            <FilaSwitch color="#FF9500" icono={<ChartColumn {...I} />} titulo={tco.estadisticas} valor={p.gruposEnEstadisticas} onChange={(v) => void guardar(textoDePreferencia("gruposEnEstadisticas", v), "grupos")} disabled={guardando} />
            <FilaSwitch color="#34C759" icono={<List {...I} />} titulo={tco.registros} valor={p.gruposEnRegistros} onChange={(v) => void guardar(textoDePreferencia("gruposEnRegistros", v), "grupos")} disabled={guardando} />
          </div>
          {avisoDe("grupos")}
          <p className="aj-pie">
            {tco.nota} {tp.notaSincronizada}
          </p>
        </section>
      )}
      {/* El tono, el permiso y los datos de la IA (YAL-861). */}
      <SalirDeTodos refresco={refresco} onCambio={onCambio} />

      <SeccionIA soloGrupos={me.soloGrupos === true} />
      {/* «Moneda y tipo de cambio»: las secundarias pasaron aquí desde Personalización, como en la app. */}
      {me.soloGrupos ? null : <SeccionMonedas onCambio={onCambio} />}

      <section aria-labelledby="aj-web">
        <h2 className="aj-h" id="aj-web">
          {t.app.enEstaWeb}
        </h2>
        <div className="aj-grupo">
          <label className="aj-fila">
            <Cuadro color="#5E5CE6">
              <EyeOff {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.ocultarAlAbrir}</span>
            <input
              className="sw"
              type="checkbox"
              role="switch"
              checked={hideOnOpen}
              onChange={(e) => {
                setHideOnOpen(e.target.checked);
                writeHidePref(e.target.checked);
              }}
            />
          </label>
          <button className="aj-fila aj-ir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "temas" })}>
            <Cuadro color="#BF5AF2">
              <Palette {...I} />
            </Cuadro>
            <span className="aj-t">{tx.temas}</span>
            <span className="aj-v">{tema}</span>
            <ChevronRight className="aj-chev" {...I} />
          </button>
          <label className="aj-fila">
            <Cuadro color="#FF9F0A">
              <Languages {...I} />
            </Cuadro>
            <span className="aj-t">{t.app.idioma}</span>
            <select
              value={idioma}
              onChange={(e) => {
                const v = e.target.value as Lang | "";
                setIdioma(v);
                setChosenLang(v || null);
                window.location.reload();
              }}
            >
              <option value="">{t.app.idiomaAuto}</option>
              {LANGS.map((l) => (
                <option key={l.code} value={l.code} lang={l.code}>
                  {l.name}
                </option>
              ))}
            </select>
          </label>
          {me.soloGrupos ? null : (
            <FilaSelect
              color="#FF2D55"
              icono={<Mic {...I} />}
              titulo={tx.voz}
              nota={tx.vozNota}
              valor={p.idiomaDeVoz}
              opciones={IDIOMAS_DE_VOZ.map((v) => ({ v, texto: nombreDeVoz(v) }))}
              onChange={(v) => void guardar(textoDePreferencia("idiomaDeVoz", v), "web")}
              disabled={guardando}
            />
          )}
        </div>
        {avisoDe("web")}
        <p className="aj-pie">{t.app.configurarNota}</p>
      </section>
      {hojaTemas ? <HojaTemas pro={pro} soloGratis={me.soloGrupos === true} onCambio={() => setTema(temaDeLaFila())} onClose={() => nav().cerrar()} /> : null}

      {/* La Gota, como en Ajustes › Personalización › Mascota de Yala IA del iPhone: el general y, debajo, dónde aparece. */}
      <section aria-labelledby="aj-gota">
        <h2 className="aj-h" id="aj-gota">
          {tx.mascota}
        </h2>
        <div className="aj-grupo" aria-busy={guardando}>
          <label className="aj-fila">
            {conGota ? (
              <Gota lado={30} mov="saluda" />
            ) : (
              <Cuadro color="#8E8E93">
                <Droplet {...I} />
              </Cuadro>
            )}
            <span className="aj-t">
              {tMascota.mostrarGota}
              <span>{tMascota.mostrarGotaDetalle}</span>
            </span>
            <input className="sw" type="checkbox" role="switch" checked={conGota} onChange={(e) => void mostrarGota(e.target.checked)} />
          </label>
          {me.soloGrupos
            ? null
            : SITIOS.map(([sitio, titulo]) => (
                <label className="aj-fila" key={sitio}>
                  <span className="aj-t">{titulo}</span>
                  <input className="sw" type="checkbox" role="switch" checked={p.gota[sitio]} disabled={guardando || !conGota} onChange={(e) => void guardar(textoDeLaGota(sitio, e.target.checked), "gota")} />
                </label>
              ))}
        </div>
        {avisoDe("gota")}
        {me.soloGrupos ? null : <p className="aj-pie">{tx.gotaPie}</p>}
      </section>

      <Ayuda />

      <form method="post" action="/auth/logout" className="aj-grupo">
        <button className="aj-fila aj-salir" type="submit">
          <Cuadro color="#FF453A">
            <LogOut {...I} />
          </Cuadro>
          <span className="aj-t">{t.app.salirDeYala}</span>
        </button>
      </form>
      <div className="aj-grupo">
        <button className="aj-fila aj-salir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "eliminar-cuenta" })}>
          <Cuadro color="#FF453A">
            <Trash2 {...I} />
          </Cuadro>
          <span className="aj-t">{tCuentaYala.eliminar}</span>
        </button>
      </div>
      {capaDe(paso, "activar-completo") && me.soloGrupos ? <HojaActivar onClose={() => nav().cerrar()} /> : null}
      {capaDe(paso, "eliminar-cuenta") ? (
        <HojaEliminar soloGrupos={me.soloGrupos === true} onClose={() => nav().cerrar()} onGrupos={() => nav().ir("/grupos", { reemplazar: true })} />
      ) : null}
    </div>
  );
}

/** El avatar de la vista previa de «Editar perfil»: el mismo contenido que el de la barra y la tarjeta. */
function AvatarVista({ e, foto }: { e: EdicionPerfil; foto: string | null }) {
  if (foto) return <img className="av grande av-foto" src={foto} alt="" />;
  const c = contenidoAvatar(perfilDeEdicion(e), e.nombre);
  const fondo = e.color ?? COLOR_DE_FABRICA;
  const Icono = c.tipo === "simbolo" ? iconoLucide(c.simbolo, PERFIL_DE_FABRICA.simbolo) : null;
  return (
    <span className="av grande" style={{ background: fondo, color: textoSobre(fondo), borderColor: "transparent" }} aria-hidden="true">
      {c.tipo === "emoji" ? <span style={{ fontSize: 44, lineHeight: 1 }}>{c.emoji}</span> : null}
      {c.tipo === "iniciales" ? <span style={{ fontSize: 32, fontWeight: 700 }}>{c.letras}</span> : null}
      {Icono ? <Icono size={42} strokeWidth={1.8} aria-hidden="true" /> : null}
    </span>
  );
}

/**
 * «Editar perfil» (la personalización del perfil de la app, `PerfilPersonalizacion`): el nombre, qué lleva el avatar
 * (símbolo, emoji, iniciales o una foto, que se queda en este navegador), su color y el fondo de la tarjeta. Guarda
 * `userName`, `userProfileIcon` y `userProfileStyle` como los escribe la app, y el iPhone los baja al sincronizar.
 */
function HojaPerfil({ nombreDeLaSesion, onClose }: { nombreDeLaSesion: string | null; onClose: () => void }) {
  const p = usePreferencias();
  const uid = useId();
  const ref = useRef<HTMLInputElement>(null);
  const [e, setE] = useState<EdicionPerfil>(() => edicionDelPerfil(p.perfil, nombreDeLaSesion));
  const guardada = useFoto();
  const [foto, setFoto] = useState(guardada);
  /** Qué se está eligiendo: con foto, su pestaña. */
  const [tipo, setTipo] = useState<EdicionPerfil["tipo"] | "foto">(guardada ? "foto" : e.tipo);
  const archivo = useRef<HTMLInputElement>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const elegirFoto = async (f: File | undefined) => {
    if (!f) return;
    const url = await fotoReducida(f, FOTO_LADO);
    setError(url ? null : tx.fotoFallo);
    if (url) setFoto(url);
  };
  const poner = <K extends keyof EdicionPerfil>(k: K, v: EdicionPerfil[K]) => setE((x) => ({ ...x, [k]: v }));
  const look = aspectoTarjeta(perfilDeEdicion(e));
  /** Sin color ni fondo elegidos, la tarjeta de Ajustes es una más (igual que fuera de la hoja). */
  const neutra = e.tarjeta === null && e.color === null;
  const conFondo = (tarjeta: string | null) => aspectoTarjeta({ ...perfilDeEdicion(e), tarjeta });
  const sinIniciales = tipo === "iniciales" && !iniciales(e.nombre);

  const guardar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await guardarYRecargar(textosDelPerfil(e, tx.nombreDeSerie));
      if (foto !== guardada) ponerFoto(foto);
      onClose();
    } catch (err) {
      setError(textoDeFallo(err, { userName: tp.nombre }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onClose} onSubmit={() => void guardar()} inicial={ref}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tp.editarPerfil}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="fm-form">
        <section className="aj-perfil" aria-label={tp.tarjetaPerfil} style={{ background: neutra ? "var(--suave)" : look.fondo, color: neutra ? "inherit" : look.texto, borderRadius: "var(--radio-tarjeta)", padding: "18px 16px 16px", margin: 0 }}>
          <AvatarVista e={e} foto={foto} />
          {e.nombre.trim() ? <b>{e.nombre.trim()}</b> : null}
        </section>
        <Campos>
          <Campo etiqueta={tp.nombre} htmlFor={`${uid}-n`}>
            <input id={`${uid}-n`} ref={ref} value={e.nombre} onChange={(x) => poner("nombre", nombreHasta30(x.target.value))} autoComplete="name" aria-describedby={`${uid}-c`} />
          </Campo>
        </Campos>
        <p className="fm-nota" id={`${uid}-c`}>
          {letras(e.nombre)}/{NOMBRE_MAX} {tx.caracteres}
        </p>
        <Campos titulo={tp.tuAvatar}>
          <Segmentos
            etiqueta={tp.queLleva}
            opciones={[
              { v: "simbolo", texto: tp.tipoSimbolo },
              { v: "emoji", texto: tp.tipoEmoji },
              { v: "iniciales", texto: tp.tipoIniciales },
              { v: "foto", texto: tx.foto },
            ]}
            valor={tipo}
            onChange={(v) => {
              setTipo(v);
              if (v === "foto") return;
              // Elegir otra cosa quita la foto, que iría por delante.
              setFoto(null);
              setE((x) => ({ ...x, tipo: v, emoji: v === "emoji" ? (x.emoji ?? PERFIL_EMOJIS[0]!) : x.emoji }));
            }}
          />
          {tipo === "foto" ? (
            <div className="fm-campo fm-col">
              <input
                ref={archivo}
                className="solo-lectores"
                type="file"
                accept="image/*"
                aria-label={foto ? tx.cambiarFoto : tx.elegirFoto}
                tabIndex={-1}
                onChange={(x) => {
                  void elegirFoto(x.target.files?.[0]);
                  x.target.value = "";
                }}
              />
              <div className="aj-foto">
                <button className="btn-s" type="button" onClick={() => archivo.current?.click()}>
                  {foto ? tx.cambiarFoto : tx.elegirFoto}
                </button>
                {foto ? (
                  <button className="btn-s" type="button" onClick={() => (setFoto(null), setTipo(e.tipo))}>
                    {tx.quitarFoto}
                  </button>
                ) : null}
              </div>
              <span className="fade small">{tx.fotoNota}</span>
            </div>
          ) : null}
          {tipo === "simbolo" ? <SelectorIcono etiqueta={tp.tipoSimbolo} valor={e.simbolo} opciones={PERFIL_SIMBOLOS} color={e.color ?? COLOR_DE_FABRICA} onChange={(v) => poner("simbolo", v)} /> : null}
          {tipo === "emoji" ? (
            <div className="fm-campo fm-col">
              <span>{tp.tipoEmoji}</span>
              <div className="fm-iconos" role="radiogroup" aria-label={tp.tipoEmoji}>
                {PERFIL_EMOJIS.map((x) => (
                  <button key={x} type="button" role="radio" aria-checked={e.emoji === x} aria-label={x} style={e.emoji === x ? { background: e.color ?? COLOR_DE_FABRICA } : undefined} onClick={() => poner("emoji", x)}>
                    <span style={{ fontSize: 22, lineHeight: 1 }}>{x}</span>
                  </button>
                ))}
              </div>
            </div>
          ) : null}
          {sinIniciales ? <p className="aj-pie">{tp.necesitaNombre}</p> : null}
          <div className="fm-campo fm-col">
            <span>{tp.colorAvatar}</span>
            <div className="fm-colores" role="radiogroup" aria-label={tp.colorAvatar}>
              <button type="button" role="radio" aria-checked={e.color === null} aria-label={tp.delTema} title={tp.delTema} style={{ background: COLOR_DE_FABRICA }} onClick={() => poner("color", null)}>
                {e.color === null ? <Check {...I} /> : null}
              </button>
              {PERFIL_COLORES.map((c) => (
                <button key={c} type="button" role="radio" aria-checked={e.color === c} aria-label={c} style={{ background: c }} onClick={() => poner("color", c)}>
                  {e.color === c ? <Check {...I} /> : null}
                </button>
              ))}
            </div>
          </div>
        </Campos>
        <Campos titulo={tp.fondoTarjeta}>
          <div className="fm-campo fm-col">
            <div className="fm-colores" role="radiogroup" aria-label={tp.fondoTarjeta}>
              <button type="button" role="radio" aria-checked={e.tarjeta === null} aria-label={tp.tuColor} title={tp.tuColor} style={e.color === null ? { background: "var(--suave)", color: "var(--ink)" } : { background: conFondo(null).fondo, color: conFondo(null).texto }} onClick={() => poner("tarjeta", null)}>
                {e.tarjeta === null ? <Check {...I} /> : null}
              </button>
              {Object.keys(PLANTILLAS).map((id, i) => (
                <button key={id} type="button" role="radio" aria-checked={e.tarjeta === id} aria-label={`${tp.fondoTarjeta} ${i + 1}`} style={{ background: conFondo(id).fondo, color: conFondo(id).texto }} onClick={() => poner("tarjeta", id)}>
                  {e.tarjeta === id ? <Check {...I} /> : null}
                </button>
              ))}
            </div>
          </div>
        </Campos>
        <button className="btn-s" type="button" onClick={() => (setFoto(null), setTipo("simbolo"), setE((x) => ({ ...x, tipo: "simbolo", simbolo: PERFIL_DE_FABRICA.simbolo, emoji: null, color: null, tarjeta: null })))}>
          {tp.perfilDeSiempre}
        </button>
        <p className="aj-pie">{tp.notaSincronizada}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onClose}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : ed.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
