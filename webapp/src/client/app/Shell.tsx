/**
 * La app con sesión (lotes 1 a 3 y 2b): Panel, Cuentas, Bandeja, Registros, Planificación (Presupuestos, Pagos planificados,
 * Cuotas y Metas), Estadísticas, Grupos y Configurar, con la búsqueda ⌘K (lote 2b), «+ Nuevo registro» y el ojo que oculta los montos.
 * Grupos tiene dos mitades, «Grupos | Personas», como Compartido en la app.
 * Una cuenta «solo Grupos» (lote 3, decisión D3) abre en Grupos, no ve «Nuevo registro», y las secciones de la nube
 * completa le explican por qué no tienen nada.
 *
 * Navegación como la app (lote 3 de «Yala web como la app»): en escritorio, barra lateral de cristal como la app en iPad,
 * con el campo Buscar arriba y el avatar abajo, que abre Configurar. En el celular, la barra flotante de la app (Panel,
 * Registros, Grupos y Más) con la lupa aparte, la Bandeja en su botón arriba a la izquierda y «+ Nuevo registro» en el
 * contenido. Qué dirección abre qué, en `navegacion.ts`. Yala IA sale como «Pronto», sin abrir nada.
 *
 * Lote 5: la Bandeja de Entrada se abre ENCIMA de la sección en la que estabas (panel lateral en escritorio, hoja en el
 * celular), como la hoja de la app. `/bandeja` sigue siendo su dirección; abierta de entrada, debajo va la de inicio. Igual una
 * cuenta que se toca en el Panel (`/cuentas/<id>`); abierta de entrada, debajo va la lista de Cuentas.
 *
 * La página pregunta `/api/me` cada 30 s y al volver a primer plano: si la sesión se cerró desde el iPhone o desde otra
 * pestaña, vuelve a la pantalla de entrar en menos de un minuto (lo que promete la maqueta).
 *
 * Datos al día (lote 1 de la auditoría del 16-dic-2026): al volver a la pestaña del navegador se vuelven a pedir el Panel,
 * la Bandeja y la sección abierta, una vez por minuto como mucho (`refresco`), y el Panel, además, cada vez que se entra
 * en él. Lo que ya estaba en pantalla se queda hasta que llega lo nuevo; si no llega, lo dice `Desactualizado`.
 *
 * Qué se ve lo dice el historial (`navegacion.ts`): la sección y el detalle, la dirección; las hojas y la búsqueda, sus
 * capas. Aquí no hay otro estado que lo repita. El título de la pestaña es el de la sección, sin nombres ni importes.
 */
import { useCallback, useEffect, useRef, useState, type CSSProperties, type ReactNode } from "react";
import { UserRound, WalletCards } from "lucide-react";
import type { Cuentas as CuentasData } from "../../worker/lecturas/cuentas";
import { texts } from "../i18n";
import { avisosAlPie, deArea, TEXTOS } from "../i18n/areas/comun";
import { getJson, type Categoria, type Enviado, type Movimiento, type Panel as PanelData } from "./api";
import { tApuntar } from "../i18n/areas/apuntar";
import { Icons } from "./icons";
import { contenidoAvatar, estiloDePreferencias, fijarPreferencias, prefs, textoSobre, type Preferencias } from "./preferencias";
import { iconoLucide } from "./simbolos";
import { Panel } from "./Panel";
import { Registros } from "./Registros";
import { Bandeja, type BandejaConTope } from "./Bandeja";
import { Configurar } from "./Configurar";
import { tAjustes } from "../i18n/areas/ajustes";
import { HojaCuenta } from "./CuentaDetalle";
import { Cuentas, PorQueEsteMonto } from "./Cuentas";
import { Apuntar } from "./Apuntar";
import { Estadisticas } from "./Estadisticas";
import { Reportes } from "./Reportes";
import { Pagos } from "./Pagos";
import { Cuotas } from "./Cuotas";
import { Metas } from "./Metas";
import { Grupos, SoloGrupos, useListaGrupos } from "./Grupos";
import { Personas } from "./Personas";
import { Presupuestos } from "./Presupuestos";
import { Busqueda, type Destino } from "./Busqueda";
import { urlRegistros, type FiltroInicial } from "./Registros";
import { capaDe, escribirDireccion, FULL_CLOUD, isPlan, leerDireccion, nav, pathOf, segmentOf, shortcutLabel, sideOf, tabOf, usePaso, type Sec } from "./navegacion";
import { tNavegacion } from "../i18n/areas/navegacion";
import { tCuentas } from "../i18n/areas/cuentas";
import { tCuotas } from "../i18n/areas/cuotas";
import { tMetas } from "../i18n/areas/metas";
import { tPersonas } from "../i18n/areas/personas";
import { tReportes } from "../i18n/areas/reportes";

const t = texts();
const tc = deArea(TEXTOS);

// ─── Lo que comparten las pantallas: pedir, reintentar y avisar ────────────────────────────────────────────────

/**
 * Manda el último pedido: si sale otro antes de que llegue la respuesta, la primera se descarta. Sin esto, cambiar rápido
 * de período podía dejar la cifra del anterior con el rótulo del nuevo. Uso: `const [pedir] = useState(ultimoPedido)`.
 * Devuelve cómo cancelarlo, para el `return` de un efecto.
 */
export function ultimoPedido() {
  let n = 0;
  return function pedir<T>(promesa: Promise<T>, llego: (v: T) => void, fallo: (err: unknown) => void): () => void {
    const mio = ++n;
    promesa.then(
      (v) => {
        if (mio === n) llego(v);
      },
      (err: unknown) => {
        if (mio === n) fallo(err);
      },
    );
    return () => {
      if (mio === n) n++;
    };
  };
}

/** Cada cuánto, como mucho, se vuelven a pedir los datos al volver a la pestaña. */
export const REFRESCO_MS = 60_000;
export function tocaRefrescar(ultimo: number, ahora: number): boolean {
  return ahora - ultimo >= REFRESCO_MS;
}

/** No se pudo cargar y no hay nada que enseñar: se dice y se ofrece volver a intentarlo. */
export function NoCargo({ onRetry }: { onRetry: () => void }) {
  return (
    <div className="cd" role="alert">
      <p className="empty">{t.app.noCargo}</p>
      <button className="btn-s" type="button" onClick={onRetry}>
        {t.app.reintentar}
      </button>
    </div>
  );
}

/** Hay datos en pantalla, pero la última vez que se pidieron no llegaron. */
export function Desactualizado({ onRetry }: { onRetry: () => void }) {
  return (
    <p className="note-y" role="status">
      {tc.puedeNoEstarAlDia}{" "}
      <button className="btn-s" type="button" onClick={onRetry}>
        {t.app.reintentar}
      </button>
    </p>
  );
}

/** Los avisos del servidor, en una línea al pie. */
function AlPie({ lineas }: { lineas: string[] }) {
  return lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null;
}

interface ConAvisos {
  avisos?: string[];
  incompleto?: boolean;
}

/**
 * Los avisos de Presupuestos y de Pagos. Piden su ruta aparte porque esas pantallas se quedan con la respuesta: cuando
 * un lote las rehaga, que enseñen ellas `avisosAlPie(data.avisos, data.incompleto)` y esto sobra.
 */
function AvisosDe({ ruta, refresco }: { ruta: string; refresco: number }) {
  const [lineas, setLineas] = useState<string[]>([]);
  const [pedir] = useState(ultimoPedido);
  useEffect(
    () =>
      pedir(
        getJson<ConAvisos>(ruta),
        (r) => setLineas(avisosAlPie(r.avisos ?? [], r.incompleto === true)),
        // Si falla, la pantalla ya lo dice.
        () => setLineas([]),
      ),
    [ruta, refresco, pedir],
  );
  return <AlPie lineas={lineas} />;
}

function avisosDelPanel(p: PanelData): string[] {
  const { cuentas, mes, ultimos } = p as { cuentas: ConAvisos; mes: ConAvisos; ultimos: ConAvisos };
  return avisosAlPie([cuentas, mes, ultimos].flatMap((x) => x.avisos ?? []));
}

export interface Me {
  nombre: string;
  correo: string | null;
  equipoCompartido: boolean;
  soloGrupos?: boolean;
}

/** Las secciones con entrada propia (todas menos «Más»), con su ícono. */
type Nav = Exclude<Sec, "mas">;
/** El nombre de una sección. Los de Cuotas, Metas, Cuentas, Personas y Reportes viven en su área. */
const nombreDe = (s: Sec): string =>
  s === "cuotas" ? tCuotas.chip : s === "metas" ? tMetas.chip : s === "cuentas" ? tCuentas.cuentas : s === "personas" ? tPersonas.personas : s === "reportes" ? tReportes.reportes : t.app[s];
const ICON: Record<Nav, ReactNode> = {
  panel: Icons.panel,
  bandeja: Icons.bandeja,
  registros: Icons.registros,
  cuentas: <WalletCards aria-hidden={true} focusable={false} />,
  estadisticas: Icons.estadisticas,
  reportes: Icons.reportes,
  planificacion: Icons.planificacion,
  presupuestos: Icons.presupuestos,
  pagos: Icons.pagos,
  cuotas: Icons.cuotas,
  metas: Icons.metas,
  grupos: Icons.grupos,
  personas: <UserRound aria-hidden={true} focusable={false} />,
  configurar: Icons.configurar,
};
/** La barra lateral de escritorio, en el orden de la app en iPad; Reportes, detrás de Planificación como en «Más». */
const SIDE: Nav[] = ["panel", "registros", "estadisticas", "planificacion", "reportes", "grupos"];
/** Los colores de las tarjetas de «Más», los de la app. */
const TILE: Partial<Record<Nav, string>> = {
  panel: "#5856d6",
  registros: "#ff9500",
  grupos: "#30b0c7",
  bandeja: "#ff0080",
  estadisticas: "#0a84ff",
  // `.brown` de la Comparativa en «Más» de la app.
  reportes: "#a2845e",
  presupuestos: "#d946ef",
  pagos: "#14b8a6",
  cuotas: "#6366f1",
  metas: "#0e9f8a",
  configurar: "#8e8e93",
};
const HIDE_KEY = "yala-web-ocultar";

export function readHidePref(): boolean {
  try {
    return window.localStorage.getItem(HIDE_KEY) === "1";
  } catch {
    return false;
  }
}

export function writeHidePref(v: boolean): void {
  try {
    if (v) window.localStorage.setItem(HIDE_KEY, "1");
    else window.localStorage.removeItem(HIDE_KEY);
  } catch {
    // Sin almacenamiento: se queda para esta visita.
  }
}

/** Lo de dentro del avatar de la app (`ProfileAvatarView`): su símbolo, su emoji o sus iniciales; `null` si es el de siempre. */
function interiorAvatar(nombre: string, grande: boolean): ReactNode | null {
  const perfil = prefs().perfil;
  const c = contenidoAvatar(perfil, nombre);
  if (c.tipo === "emoji") return <span style={{ fontSize: grande ? 44 : 20, lineHeight: 1 }}>{c.emoji}</span>;
  if (c.tipo === "iniciales") return <span style={{ fontSize: grande ? 32 : 14, fontWeight: 700 }}>{c.letras}</span>;
  if (c.simbolo === "person.fill" && !perfil.color) return null;
  const Icono = iconoLucide(c.simbolo, "person.fill");
  return <Icono size={grande ? 42 : 20} strokeWidth={1.8} aria-hidden="true" />;
}

/** El relleno del avatar en el color elegido en la app, con su texto en blanco o tinta. */
function rellenoAvatar(): CSSProperties | undefined {
  const color = prefs().perfil.color;
  return color ? { background: color, color: textoSobre(color), borderColor: "transparent" } : undefined;
}

/** El avatar de la app, en la barra lateral y en Ajustes (`grande`). Sin nada elegido, el de siempre de la web. */
export function Avatar({ nombre, grande = false }: { nombre: string; grande?: boolean }) {
  const cls = `av${grande ? " grande" : ""}`;
  return (
    <span className={cls} style={rellenoAvatar()} aria-hidden="true">
      {interiorAvatar(nombre, grande) ?? Icons.avatar}
    </span>
  );
}

/** El avatar dentro del botón redondo de la barra de arriba (celular): el botón ya es el círculo. */
function AvatarDeBarra({ nombre }: { nombre: string }) {
  const interior = interiorAvatar(nombre, false);
  const relleno = rellenoAvatar();
  if (!interior && !relleno) return Icons.avatar;
  return (
    <span style={{ ...relleno, width: "100%", height: "100%", borderRadius: "50%", display: "grid", placeItems: "center" }}>{interior ?? Icons.avatar}</span>
  );
}

export function Shell({ me }: { me: Me }) {
  const solo = me.soloGrupos === true;
  const home: Sec = solo ? "grupos" : "panel";
  const full = !solo;
  const paso = usePaso();
  const direccion = leerDireccion(paso.url, home);
  const { sec } = direccion;
  /** La Bandeja abierta encima (solo en la nube completa; una cuenta «solo Grupos» ve su aviso, como antes). */
  const bandejaEncima = full && sec === "bandeja";
  /** Lo que se pinta en el contenido: la dirección, o la de debajo si lo que dice la dirección está abierto encima. */
  const urlVista = full ? (paso.debajo ?? (bandejaEncima ? pathOf(home, home) : paso.url)) : paso.url;
  const dir = leerDireccion(urlVista, home);
  const vista = dir.sec;
  /** La cuenta abierta encima del Panel. */
  const cuentaEncima = full && sec === "cuentas" && paso.debajo !== null && direccion.id !== null ? { ...direccion, id: direccion.id } : null;
  const porQue = full && capaDe(paso, "saldo") !== undefined;
  const buscar = capaDe(paso, "buscar") !== undefined;
  const hojaNuevo = full ? capaDe(paso, "nuevo") : undefined;
  const hojaEditar = full ? capaDe(paso, "editar") : undefined;
  const apuntar = hojaNuevo !== undefined;
  const idEditado = hojaEditar?.id;
  /** «Editar» de un registro de la nube (escritura directa, parte 2): la hoja de Nuevo registro con sus datos. */
  const hojaRegistro = full ? capaDe(paso, "editar-registro") : undefined;
  const [hide, setHide] = useState(readHidePref);
  const [toast, setToast] = useState<string | null>(null);
  const [panel, setPanel] = useState<PanelData | null>(null);
  const [panelError, setPanelError] = useState(false);
  const [cuentas, setCuentas] = useState<CuentasData | null>(null);
  const [cuentasError, setCuentasError] = useState(false);
  const [cats, setCats] = useState<Categoria[] | null>(null);
  const [catsError, setCatsError] = useState(false);
  const [bandeja, setBandeja] = useState<BandejaConTope | null>(null);
  const [bandejaError, setBandejaError] = useState(false);
  /** Sube cada vez que hay que volver a pedir los datos de lo que está en pantalla. */
  const [refresco, setRefresco] = useState(0);
  /**
   * Las preferencias de la app (`/api/preferencias`). El contenido espera a la primera respuesta, o a su fallo, para no
   * pintar dos decimales y cambiarlos un instante después. Una cuenta «solo Grupos» no tiene la nube completa: no las pide.
   */
  const [preferencias, setPreferencias] = useState<Preferencias | null>(() => (solo ? prefs() : null));
  const ultimoRefresco = useRef(Date.now());
  const [pedirPanel] = useState(ultimoPedido);
  const [pedirCuentas] = useState(ultimoPedido);
  const [pedirBandeja] = useState(ultimoPedido);
  const enGrupos = vista === "grupos" || vista === "personas";
  const listaGrupos = useListaGrupos(enGrupos, refresco);
  const contenido = useRef<HTMLElement>(null);
  /** El borrador que se edita, como estaba al abrirlo: si el iPhone lo recoge a mitad, la hoja sigue y lo dice al guardar. */
  const [borrador, setBorrador] = useState<Enviado | null>(null);

  /** Abrir la Bandeja no mueve la pantalla de debajo; lo demás sube al principio. */
  const go = useCallback((s: Sec) => {
    const n = nav();
    if (s === "bandeja") {
      if (!bandejaEncima) n.ir(pathOf(s, home), { debajo: full ? urlVista : null, texto: n.paso().texto });
      return;
    }
    // La sección en la que ya se está: sale del detalle y deja los filtros como estaban.
    if (s !== vista) n.ir(pathOf(s, home));
    else if (dir.id) n.ir(escribirDireccion({ sec: s, q: dir.q }, home), { texto: n.paso().texto });
    window.scrollTo(0, 0);
  }, [home, full, vista, urlVista, bandejaEncima]);
  const cerrar = useCallback(() => nav().cerrar(), []);

  const loadPanel = useCallback(() => {
    setPanelError(false);
    pedirPanel(getJson<PanelData>("/api/panel"), setPanel, () => setPanelError(true));
  }, [pedirPanel]);
  /** Las cuentas agrupadas: las pintan el Panel, Cuentas y «¿Por qué este monto?». */
  const loadCuentas = useCallback(() => {
    setCuentasError(false);
    pedirCuentas(getJson<CuentasData>("/api/cuentas"), setCuentas, () => setCuentasError(true));
  }, [pedirCuentas]);
  const loadBandeja = useCallback(() => {
    setBandejaError(false);
    pedirBandeja(getJson<BandejaConTope>("/api/bandeja"), setBandeja, () => setBandejaError(true));
  }, [pedirBandeja]);

  // Las preferencias, al abrir y en cada refresco. Si fallan, quedan las de fábrica: la web de siempre.
  useEffect(() => {
    if (solo) return;
    let vivo = true;
    getJson<Preferencias>("/api/preferencias").then(
      (p) => {
        fijarPreferencias(p);
        if (vivo) setPreferencias(prefs());
      },
      () => {
        if (vivo) setPreferencias(prefs());
      },
    );
    return () => {
      vivo = false;
    };
  }, [solo, refresco]);

  // Al abrir y en cada refresco.
  useEffect(() => {
    if (solo) return;
    loadPanel();
    loadCuentas();
    loadBandeja();
  }, [loadPanel, loadCuentas, loadBandeja, solo, refresco]);

  // ¿Sigue viva la sesión? Cada 30 s y al volver a la pestaña. `getJson` lleva a la pantalla de entrar con un 401.
  useEffect(() => {
    const check = () => void getJson("/api/me").catch(() => undefined);
    const timer = window.setInterval(check, 30_000);
    let soltar = 0;
    const onVisible = () => {
      if (document.visibilityState !== "visible") return;
      check();
      if (!tocaRefrescar(ultimoRefresco.current, Date.now())) return;
      ultimoRefresco.current = Date.now();
      // Pagos y Presupuestos se vacían un momento mientras recargan: se guarda el alto para no perder el sitio.
      const el = contenido.current;
      if (el) {
        el.style.minHeight = `${el.offsetHeight}px`;
        window.clearTimeout(soltar);
        soltar = window.setTimeout(() => (el.style.minHeight = ""), 8_000);
      }
      setRefresco((n) => n + 1);
    };
    document.addEventListener("visibilitychange", onVisible);
    return () => {
      window.clearInterval(timer);
      window.clearTimeout(soltar);
      document.removeEventListener("visibilitychange", onVisible);
    };
  }, []);

  const openSearch = useCallback(() => nav().abrir({ tipo: "buscar" }), []);

  // ⌘K / Ctrl+K abre y cierra la búsqueda desde cualquier sección (también con el foco en un campo).
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && !e.altKey && !e.shiftKey && e.key.toLowerCase() === "k") {
        e.preventDefault();
        if (e.repeat) return;
        if (buscar) cerrar();
        else openSearch();
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [buscar, openSearch, cerrar]);

  /** La búsqueda llevó a otro sitio: el foco entra en el contenido, porque lo que la abrió ya no es lo que se mira. */
  const alContenido = useRef(false);
  useEffect(() => {
    if (!alContenido.current) return;
    alContenido.current = false;
    contenido.current?.focus({ preventScroll: true });
  }, [paso]);
  /** Lo elegido en la búsqueda ocupa su paso: Atrás vuelve a donde se buscó. Si ya se estaba ahí, solo se cierra. */
  const desdeBusqueda = (url: string, texto = "") => {
    if (!bandejaEncima && paso.capas.length === 1 && url === urlVista && texto === paso.texto) return cerrar();
    alContenido.current = true;
    nav().ir(url, { reemplazar: true, texto });
    window.scrollTo(0, 0);
  };
  const irDesdeBusqueda = (s: Sec) => {
    if (s === "bandeja" && full) {
      if (bandejaEncima) cerrar();
      else nav().ir("/bandeja", { reemplazar: true, debajo: urlVista, texto: paso.texto });
    } else if (s === vista) desdeBusqueda(escribirDireccion({ sec: s, q: dir.q }, home), paso.texto);
    else desdeBusqueda(pathOf(s, home));
  };

  useEffect(() => {
    if (!toast) return;
    const id = window.setTimeout(() => setToast(null), 2800);
    return () => window.clearTimeout(id);
  }, [toast]);

  const loadCats = () => {
    if (cats) return;
    setCatsError(false);
    getJson<{ categorias: Categoria[] }>("/api/categorias").then((r) => setCats(r.categorias), () => setCatsError(true));
  };
  /** Lo que necesita la hoja de un registro: las cuentas (vienen con el Panel) y las categorías. */
  const loadHoja = () => {
    if (!panel && panelError) loadPanel();
    loadCats();
  };
  const hojaAbierta = apuntar || idEditado !== undefined;
  useEffect(() => {
    if (hojaAbierta) loadHoja();
    // Solo al abrirla: si falla, lo vuelve a pedir su botón.
  }, [hojaAbierta]);
  const openApuntar = () => nav().abrir({ tipo: "nuevo" });
  // N abre «Nuevo registro» desde cualquier sección, como la app con el teclado del iPad: sin modificadores, sin otra hoja
  // abierta y sin el foco en un campo (ahí la N se escribe).
  const abrirConN = useRef(openApuntar);
  abrirConN.current = openApuntar;
  useEffect(() => {
    if (!full) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== "n" && e.key !== "N") return;
      if (e.metaKey || e.ctrlKey || e.altKey || e.repeat || e.isComposing) return;
      const el = e.target instanceof HTMLElement ? e.target : null;
      if (el && (el.isContentEditable || el.closest("input, textarea, select, [contenteditable]"))) return;
      // Toda hoja (`Hoja.tsx`) pinta su fondo `.modal`: con una abierta, la N no abre otra encima.
      if (document.querySelector(".modal")) return;
      e.preventDefault();
      abrirConN.current();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [full]);
  const [registroEditado, setRegistroEditado] = useState<Movimiento | null>(null);
  const editarRegistro = (m: Movimiento) => {
    setRegistroEditado(m);
    nav().abrir({ tipo: "editar-registro", id: m.id });
  };
  // Tras recargar la página no hay registro en memoria que editar: la hoja se cierra.
  useEffect(() => {
    if (hojaRegistro && registroEditado?.id !== hojaRegistro.id) nav().cerrarSuya(hojaRegistro);
  }, [hojaRegistro, registroEditado]);
  /** Se guardó o se borró en la nube: saldos, Panel y listas se vuelven a pedir ya. */
  const trasEscribir = () => setRefresco((n) => n + 1);
  const openEdit = (d: Enviado) => {
    setBorrador(d);
    nav().abrir({ tipo: "editar", id: d.id });
  };
  const editando = idEditado === undefined ? undefined : borrador?.id === idEditado ? borrador : bandeja?.enviados.find((d) => d.id === idEditado);
  // Tras recargar la página, el borrador se toma de la Bandeja; si el iPhone ya lo recogió, no hay nada que editar.
  useEffect(() => {
    if (idEditado === undefined || borrador?.id === idEditado || !bandeja) return;
    if (editando) setBorrador(editando);
    else nav().cerrarSuya(hojaEditar);
  }, [idEditado, editando, borrador, bandeja, hojaEditar]);
  const hoja = {
    cuentas: panel?.cuentas.cuentas ?? null,
    divisaPreferida: panel?.cuentas.total.divisa ?? "PEN",
    categorias: cats,
    fallo: (panelError && !panel) || catsError,
    onReintentar: loadHoja,
  };

  // Las secciones a las que lleva la búsqueda: las que esta cuenta puede abrir.
  const destinos: Destino[] = (Object.keys(ICON) as Nav[])
    .filter((k) => !solo || !FULL_CLOUD.includes(k))
    .map((k) => ({ key: k, label: nombreDe(k), icon: ICON[k] }));

  const pendingCount = bandeja ? bandeja.pendientes.length + bandeja.enviados.length : 0;
  const pendingText = `${pendingCount}${bandeja?.hayMas ? "+" : ""}`;
  const badge = pendingCount > 0 ? <span className="badge">{pendingText}</span> : null;
  const title = isPlan(vista) ? t.app.planificacion : enGrupos ? t.app.grupos : nombreDe(vista);
  const side = sideOf(bandejaEncima ? sec : vista);
  const tab = tabOf(vista, solo);
  const kbd = shortcutLabel(navigator.platform || navigator.userAgent);

  // El título de la pestaña del navegador, y el aviso a los lectores de pantalla de que la sección cambió.
  const titulo = nombreDe(sec);
  const [aviso, setAviso] = useState("");
  const tituloAntes = useRef(titulo);
  useEffect(() => {
    document.title = `${titulo} · Yala`;
    if (tituloAntes.current !== titulo) setAviso(titulo);
    tituloAntes.current = titulo;
  }, [titulo]);

  // Al entrar en el Panel desde otra sección, otra vez sus datos (sus bloques de abajo ya se piden al montarse).
  const vistaAntes = useRef(vista);
  useEffect(() => {
    const entra = vista === "panel" && vistaAntes.current !== "panel";
    vistaAntes.current = vista;
    if (!entra || !full) return;
    loadPanel();
    loadCuentas();
  }, [vista, full, loadPanel, loadCuentas]);

  /** Un enlace de verdad (abre en otra pestaña con ⌘-clic), que navega dentro de la página con el clic normal. */
  const link = (s: Sec, className: string, current: boolean, children: ReactNode, label?: string) => (
    <a
      key={s}
      className={className}
      href={pathOf(s, home)}
      aria-current={current ? "page" : undefined}
      aria-label={label}
      onClick={(e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        go(s);
      }}
    >
      {children}
    </a>
  );

  const sideItem = (s: Nav) =>
    link(
      s,
      "nv",
      side === s,
      <>
        {ICON[s]}
        <span className="sp">{nombreDe(s)}</span>
        {s === "bandeja" ? badge : null}
      </>,
    );

  const soon = (
    <div className="nv later" aria-disabled="true">
      {Icons.ia}
      <span className="sp">{t.app.ia}</span>
      <span className="lk">{t.app.pronto}</span>
    </div>
  );

  const newRecord = (className: string) => (
    <button className={className} type="button" onClick={openApuntar} aria-keyshortcuts="N" title={`${t.app.nuevoRegistro} (N)`}>
      {Icons.plus}
      {t.app.nuevoRegistro}
    </button>
  );

  // En el celular «+ Nuevo registro» va dentro del contenido, debajo de la cifra principal, como en la app (lote 4).
  const actsMob = <div className="acts mob">{newRecord("add")}</div>;

  const tile = (s: Nav, wide = false, nombre = nombreDe(s)) =>
    link(
      s,
      `tile${wide ? " wide" : ""}`,
      false,
      <>
        <span className="tic" style={{ background: TILE[s] }}>
          {ICON[s]}
        </span>
        <b>{nombre}</b>
        {s === "bandeja" ? badge : null}
      </>,
    );

  const segment = segmentOf(vista);

  return (
    <div className={`app${hide ? " hideamt" : ""}`}>
      <a
        className="saltar"
        href="#contenido"
        onClick={(e) => {
          e.preventDefault();
          contenido.current?.focus();
        }}
      >
        {tNavegacion.saltar}
      </a>
      <aside className="side" aria-label="Yala">
        <div className="brand">
          <i role="img" aria-label="Yala" />
          <span className="lk">{t.app.beta}</span>
        </div>
        <button className="sfield" type="button" aria-keyshortcuts="Meta+K Control+K" onClick={openSearch}>
          {Icons.search}
          <span>{t.bus.abrir}</span>
          <kbd aria-hidden="true">{kbd}</kbd>
        </button>
        <nav aria-label="Yala">
          {SIDE.map(sideItem)}
          <div className="navh">{t.app.mas}</div>
          {sideItem("bandeja")}
          {soon}
        </nav>
        {link(
          "configurar",
          "sfoot",
          sec === "configurar",
          <>
            <Avatar nombre={me.nombre} />
            <span className="who">
              <b>{me.nombre}</b>
              <span>{t.app.configurar}</span>
            </span>
          </>,
        )}
      </aside>

      <div className="main">
        <header className="topbar">
          {full
            ? link(
                "bandeja",
                "ib mob inbox",
                sec === "bandeja",
                <>
                  {Icons.bandeja}
                  {badge}
                </>,
                pendingCount > 0 ? `${t.app.bandeja}: ${pendingText}` : t.app.bandeja,
              )
            : null}
          <h1>{title}</h1>
          <button
            className="ib eye"
            type="button"
            aria-pressed={hide}
            aria-label={hide ? t.app.mostrarMontos : t.app.ocultarMontos}
            title={hide ? t.app.mostrarMontos : t.app.ocultarMontos}
            onClick={() => setHide((h) => !h)}
          >
            {Icons.eye}
          </button>
          {full ? newRecord("add desk") : null}
          {link("configurar", "ib mob av", sec === "configurar", <AvatarDeBarra nombre={me.nombre} />, `${me.nombre} · ${t.app.configurar}`)}
        </header>

        <main className="content" id="contenido" tabIndex={-1} ref={contenido}>
          {preferencias ? <style>{estiloDePreferencias(preferencias)}</style> : null}
          {preferencias === null ? <p className="fade" role="status" aria-busy="true" /> : (
          <>
          {solo && FULL_CLOUD.includes(vista) ? <SoloGrupos onGroups={() => go("grupos")} /> : null}
          {enGrupos ? (
            <>
              <div className={`psegs gseg${dir.id ? " abierto" : ""}`} role="group" aria-label={t.app.grupos}>
                {link("grupos", "pseg", vista === "grupos", <>{ICON.grupos}{t.app.grupos}</>)}
                {link("personas", "pseg", vista === "personas", <>{ICON.personas}{tPersonas.personas}</>)}
              </div>
              {vista === "grupos" ? <Grupos dir={dir} home={home} refresco={refresco} lista={listaGrupos} /> : <Personas dir={dir} home={home} refresco={refresco} lista={listaGrupos} />}
            </>
          ) : null}
          {full && vista === "panel" ? (
            <>
              {panel && panelError ? <Desactualizado onRetry={loadPanel} /> : null}
              <Panel key={refresco} data={panel} cuentas={cuentas} cuentasFallo={cuentasError} error={panelError && !panel} retry={loadPanel} onGo={go} accion={actsMob} />
              {panel ? <AlPie lineas={avisosDelPanel(panel)} /> : null}
            </>
          ) : null}
          {full && vista === "registros" ? (
            <Registros
              dir={dir}
              texto={paso.texto}
              cuentas={panel?.cuentas.cuentas ?? []}
              onToast={setToast}
              accion={actsMob}
              refresco={refresco}
              onEditar={editarRegistro}
              onCambio={trasEscribir}
            />
          ) : null}
          {full && vista === "cuentas" ? <Cuentas dir={dir} data={cuentas} error={cuentasError} reintentar={loadCuentas} refresco={refresco} /> : null}
          {full && isPlan(vista) ? (
            <>
              <div className="psegs" role="group" aria-label={t.app.planificacion}>
                {link("presupuestos", "pseg", segment === "presupuestos", <>{Icons.presupuestos}{t.app.presupuestos}</>)}
                {link("pagos", "pseg", segment === "pagos", <>{Icons.pagos}{tCuotas.planificados}</>)}
                {link("cuotas", "pseg", segment === "cuotas", <>{Icons.cuotas}{tCuotas.chip}</>)}
                {link("metas", "pseg", segment === "metas", <>{Icons.metas}{tMetas.chip}</>)}
              </div>
              {segment === "cuotas" ? (
                <Cuotas dir={dir} refresco={refresco} />
              ) : segment === "metas" ? (
                <Metas dir={dir} refresco={refresco} />
              ) : (
                <>
                  {segment === "pagos" ? <Pagos key={refresco} /> : <Presupuestos key={refresco} />}
                  <AvisosDe key={segment} ruta={segment === "pagos" ? "/api/pagos" : "/api/presupuestos"} refresco={refresco} />
                </>
              )}
            </>
          ) : null}
          {full && vista === "estadisticas" ? <Estadisticas refresco={refresco} /> : null}
          {full && vista === "reportes" ? <Reportes dir={dir} home={home} refresco={refresco} /> : null}
          {vista === "configurar" ? <Configurar me={me} onToast={setToast} refresco={refresco} /> : null}
          {vista === "mas" ? (
            // El orden de Más en la app 2.4 (`VistaMasArmado`): arriba Panel y Registros en grande; después Estadísticas,
            // Planificación, Reportes y «Más herramientas». En Reportes, la Comparativa; Flujo de caja llega con su lote.
            <div className="tiles">
              <div className="tgrid">
                {tile("panel")}
                {tile("registros")}
              </div>
              <div className="navh">{t.app.estadisticas}</div>
              {tile("estadisticas", true)}
              <div className="navh">{t.app.planificacion}</div>
              <div className="tgrid">
                {tile("presupuestos")}
                {tile("pagos")}
              </div>
              <div className="tgrid">
                {tile("cuotas")}
                {tile("metas")}
              </div>
              <div className="navh">{tReportes.reportes}</div>
              {tile("reportes", true, tReportes.comparativa)}
              <div className="navh">{tAjustes.masHerramientas}</div>
              {full ? tile("bandeja", true) : null}
              {tile("grupos", true)}
              {tile("configurar", true)}
              <div className="tile wide later" aria-disabled="true">
                <span className="tic">{Icons.ia}</span>
                <b>{t.app.ia}</b>
                <span className="lk">{t.app.pronto}</span>
              </div>
            </div>
          ) : null}
          </>
          )}
        </main>
      </div>

      <div className="mbar">
        <nav className="mtabs" aria-label="Yala">
          {(solo ? (["grupos", "configurar"] as const) : (["panel", "registros", "grupos", "mas"] as const)).map((s) =>
            link(
              s,
              "mt",
              tab === s,
              <>
                {s === "mas" ? Icons.mas : ICON[s]}
                {s === "mas" ? t.app.mas : t.app[s]}
              </>,
            ),
          )}
        </nav>
        <button className="msearch" type="button" aria-label={t.bus.abrir} onClick={openSearch}>
          {Icons.search}
        </button>
      </div>

      {bandejaEncima ? (
        <Bandeja data={bandeja} error={bandejaError} reload={loadBandeja} onEdit={openEdit} onToast={setToast} onClose={cerrar} cuentas={hoja.cuentas} onCambio={trasEscribir} />
      ) : null}
      {cuentaEncima ? <HojaCuenta dir={cuentaEncima} refresco={refresco} /> : null}
      {porQue ? <PorQueEsteMonto data={cuentas} error={cuentasError} reintentar={loadCuentas} aproximado={panel?.mes.aproximado === true} /> : null}
      {apuntar ? (
        <Apuntar
          {...hoja}
          recientes={panel?.ultimos.movimientos}
          onClose={cerrar}
          onSent={(otro) => {
            // «Guardar y registrar otro» deja la hoja abierta, vacía, para el siguiente.
            if (!otro) nav().cerrarSuya(hojaNuevo);
            setToast(tApuntar.guardado);
            trasEscribir();
          }}
        />
      ) : null}
      {hojaRegistro && registroEditado?.id === hojaRegistro.id ? (
        <Apuntar
          {...hoja}
          registro={registroEditado ?? undefined}
          onClose={cerrar}
          onSent={() => {
            nav().cerrarSuya(hojaRegistro);
            setToast(tApuntar.guardado);
            trasEscribir();
          }}
        />
      ) : null}
      {editando ? (
        <Apuntar
          {...hoja}
          editar={editando}
          onClose={cerrar}
          onSent={() => {
            nav().cerrarSuya(hojaEditar);
            setToast(t.app.guardadoToast);
            loadBandeja();
          }}
        />
      ) : null}
      {buscar ? (
        <Busqueda
          solo={solo}
          destinos={destinos}
          cuentas={panel?.cuentas.cuentas ?? []}
          detalle={capaDe(paso, "registro")?.id ?? null}
          onClose={cerrar}
          onGo={(k) => irDesdeBusqueda(k as Sec)}
          onRegistros={({ texto, ...q }) => desdeBusqueda(urlRegistros(texto ? { ...q, periodo: "todo" } : q), texto)}
          onDetalle={(id) => nav().ir(urlRegistros({}, id), { debajo: urlVista, texto: paso.texto, capas: [...paso.capas, { tipo: "registro", id }] })}
        />
      ) : null}
      <p className="solo-lectores" role="status">
        {aviso}
      </p>
      {toast ? (
        <div className="toast" role="status">
          {toast}
        </div>
      ) : null}
    </div>
  );
}
