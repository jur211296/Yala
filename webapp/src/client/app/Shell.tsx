/**
 * La app con sesión (lotes 1 a 3 y 2b): Panel, Cuentas, Bandeja, Registros, Planificación (Presupuestos, Pagos planificados,
 * Cuotas y Metas), Estadísticas, Grupos y Configurar, con la búsqueda ⌘K (lote 2b), «Registrar» y el ojo que oculta los montos.
 * Grupos tiene dos mitades, «Grupos | Personas», como Compartido en la app.
 * Una cuenta «solo Grupos» (lote 3, decisión D3) abre en Grupos, no ve «Registrar», y las secciones de la nube
 * completa le explican por qué no tienen nada.
 *
 * El marco (rediseño del 28-dic-2026, pieza 3): por encima de 1.120 px, la barra lateral con Registrar, Buscar, las
 * secciones, las cuentas con su saldo, Yala IA con la Gota y el avatar, que abre Ajustes. De 761 a 1.120, la misma barra en
 * íconos. Hasta 760, arriba el logo, la Gota, el ojo y la Bandeja; abajo, cinco pestañas y el «+». Lo que no cabe en las
 * pestañas (Bandeja, Estadísticas, Reportes, Yala IA, Buscar y Ajustes) está en «Más». Qué dirección abre qué, en
 * `navegacion.ts`; los anchos, en `app.css`. Si la persona ocultó la Gota, Yala IA lleva su ícono.
 *
 * Lote 5: la Bandeja se abre ENCIMA de la sección en la que estabas (panel lateral en escritorio, hoja en el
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
import { useCallback, useEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react";
import { UserRound, WalletCards } from "lucide-react";
import type { Cuentas as CuentasData } from "../../worker/lecturas/cuentas";
import { texts } from "../i18n";
import { avisosAlPie, deArea, TEXTOS } from "../i18n/areas/comun";
import { borrarRegistros, empaquetar, getJson, huellaDe, motivoDeEscritura, valores, type Categoria, type Cuenta, type Enviado, type Movimiento, type Panel as PanelData } from "./api";
import { tApuntar } from "../i18n/areas/apuntar";
import { tNuevo } from "../i18n/areas/nuevo-registro";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import { tAcciones } from "../i18n/areas/registros-acciones";
import { named, todayKey } from "./format";
import { Icons } from "./icons";
import { Gota, useGotaVisible } from "./mascota/Gota";
import { Monto } from "./Monto";
import { contenidoAvatar, estiloDePreferencias, fijarPreferencias, periodoInicial, prefs, textoSobre, urlDePresupuestos, usePreferencias, type Preferencias } from "./preferencias";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";
import { Panel } from "./Panel";
import { calendarioDelPanel, consultaDelGasto, leerEstadoPanel } from "./panel/Tarjetas";
import { aspectoDe } from "../../worker/lecturas/disenoTarjeta";
import { fondoDe } from "./tarjeta/Cara";
import { ConMenuDeCuenta } from "./MenuDeCuenta";
import { cifraDeCuenta } from "./panel/cuentas";
import { nombrePeriodo } from "./RegistrosFiltros";
import { tPanel } from "../i18n/areas/panel";
import { escribirPeriodo, leerPeriodo, type Periodo } from "../../worker/lecturas/periodos";
import { Registros } from "./Registros";
import { Bandeja, type BandejaConTope } from "./Bandeja";
import { leerBandeja } from "./bandejaDeGrupos";
import { Configurar } from "./Configurar";
import { alNavegar, HojaCuenta, urlCuenta } from "./CuentaDetalle";
import { Cuentas, PorQueEsteMonto } from "./Cuentas";
import { Apuntar, type InicialDeRegistro, type RecienGuardado } from "./Apuntar";
import { DividirBoleta } from "./DividirBoleta";
import { Estadisticas } from "./Estadisticas";
import { Reportes } from "./Reportes";
import { AlTerminarPro } from "./PlanGratis/AlTerminarPro";
import { Pagos } from "./Pagos";
import { Cuotas } from "./Cuotas";
import { Metas } from "./Metas";
import { ChatIA } from "./ChatIA";
import { fijarQuienEs } from "./yala-ia/permisos";
import { AvisoDeEnvio, Grupos, SoloGrupos, useListaGrupos, type ListaGrupos } from "./Grupos";
import { Personas } from "./Personas";
import { Presupuestos } from "./Presupuestos";
import { atajoDe, teclaDe, type Atajo } from "./atajos";
import { Busqueda, type Destino } from "./Busqueda";
import { abrirCompartidos, destinoCompartido, olvidarCompartidos } from "./filtrosCompartidos";
import { urlRegistros, type FiltroInicial } from "./Registros";
import { capaDe, escribirDireccion, FULL_CLOUD, isPlan, leerDireccion, MAS, nav, pathOf, segmentOf, shortcutLabel, SIDE, sideOf, tabOf, TABS, TABS_SOLO, usePaso, type Sec } from "./navegacion";
import { tNavegacion } from "../i18n/areas/navegacion";
import { tCuentas } from "../i18n/areas/cuentas";
import { tCuotas } from "../i18n/areas/cuotas";
import { tMetas } from "../i18n/areas/metas";
import { tLista } from "../i18n/areas/grupos-lista";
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

if (typeof document !== "undefined") {
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) olvidarCompartidos();
  });
}

export interface Me {
  nombre: string;
  correo: string | null;
  /** La clave de la persona para lo que se guarda en este navegador (YAL-861). */
  persona: string;
  equipoCompartido: boolean;
  soloGrupos?: boolean;
}

/** Las secciones con entrada propia (todas menos «Más»), con su ícono. */
type Nav = Exclude<Sec, "mas">;
/** El nombre de una sección. Los de Cuotas, Metas, Cuentas, Personas y Reportes viven en su área. */
const nombreDe = (s: Sec): string =>
  s === "cuotas" ? tCuotas.chip : s === "metas" ? tMetas.chip : s === "cuentas" ? tCuentas.cuentas : s === "personas" ? tPersonas.personas : s === "grupos" ? tLista.compartido : s === "reportes" ? tReportes.reportes : t.app[s];
const ICON: Record<Nav, ReactNode> = {
  panel: Icons.panel,
  bandeja: Icons.bandeja,
  registros: Icons.registros,
  cuentas: <WalletCards aria-hidden={true} focusable={false} />,
  estadisticas: Icons.estadisticas,
  reportes: Icons.reportes,
  ia: Icons.ia,
  planificacion: Icons.planificacion,
  presupuestos: Icons.presupuestos,
  pagos: Icons.pagos,
  cuotas: Icons.cuotas,
  metas: Icons.metas,
  grupos: Icons.grupos,
  personas: <UserRound aria-hidden={true} focusable={false} />,
  configurar: Icons.configurar,
};
/** Los colores de las tarjetas de «Más», los de la maqueta. Yala IA lleva la Gota. */
const TILE: Partial<Record<Nav, string>> = {
  bandeja: "#6063f1",
  estadisticas: "#0e7490",
  reportes: "#c2410c",
  ia: "#6063f1",
};
const HIDE_KEY = "yala-web-ocultar";
/** Lo que dura el aviso con «Editar» y «Deshacer», si nadie lo toca. */
const RECIEN_MS = 8000;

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

/** El rótulo de las cuentas en «Solo gastos», «Gastado · Este mes», con el período de las cifras que llegaron. */
export function rotuloDeLoGastado(data: CuentasData | null): string | null {
  const p = leerPeriodo(data?.gastado_en);
  return p && tPanel.gastadoEn(nombrePeriodo(p, calendarioDelPanel(todayKey())));
}

/** Las cuentas de la barra lateral, con la cifra que lleva su tarjeta en el Panel: el saldo o, en «Solo gastos», lo gastado. Las archivadas se ven en Cuentas. */
function CuentasDeLaBarra({ data, abierta, reemplazar, periodo, delPanel, alCambiar }: { /** Con el que se abre el Panel al filtrar por una cuenta. */ delPanel: Periodo; /** Se editó o se eliminó una: todo se vuelve a pedir. */ alCambiar: () => void; data: CuentasData | null; abierta: string | null; reemplazar: boolean; /** Desde el Panel, el suyo: la cuenta abre en él, como en la app (CTA-39). */ periodo?: string }) {
  const lista = data?.cuentas.filter((c) => !c.archivada) ?? [];
  if (!data || lista.length === 0) return null;
  const { soloGastos } = prefs();
  const rotulo = soloGastos ? rotuloDeLoGastado(data) : null;
  return (
    <section className="lctas" aria-labelledby="lctas-h">
      <h2 id="lctas-h">
        <a href="/cuentas" onClick={alNavegar("/cuentas", () => { nav().ir("/cuentas"); window.scrollTo(0, 0); })}>
          {tNavegacion.tusCuentas}
        </a>
      </h2>
      {rotulo ? <p className="lctas-r">{rotulo}</p> : null}
      {lista.map((c) => {
        const cifra = cifraDeCuenta(c, soloGastos);
        const url = urlCuenta(c.id, { periodo });
        const ir = () => {
          nav().ir(url, { reemplazar });
          window.scrollTo(0, 0);
        };
        // El color de su diseño si eligió uno, como su tarjeta (PANEL-26).
        const a = c.diseno && !c.sistema ? aspectoDe({ ...c, sistema: false }) : null;
        return (
          <ConMenuDeCuenta key={c.id} c={c} periodo={delPanel} alCambiar={alCambiar}>
          <a className="lcta" href={url} aria-current={[c, ...c.lineas].some((l) => l.id === abierta) ? "page" : undefined} onClick={alNavegar(url, ir)}>
            <span className="lcta-p" style={a ? fondoDe(a) : { background: colorSeguro(c.color, COLOR_POR_DEFECTO) }} aria-hidden="true" />
            <span className="lcta-n" title={named(c.nombre)}>{named(c.nombre)}</span>
            {/* Con líneas en varias divisas, el total en la principal, como en el Panel. */}
            {!cifra ? null : cifra.total ? (
              <span className="amt">
                ≈ <Monto importe={cifra.importe} divisa={data.divisa} />
              </span>
            ) : (
              <Monto importe={cifra.importe} divisa={c.divisa} className="amt" />
            )}
          </a>
          </ConMenuDeCuenta>
        );
      })}
    </section>
  );
}

export function Shell({ me }: { me: Me }) {
  // Antes de pintar nada: lo guardado en este navegador va por persona.
  fijarQuienEs({ persona: me.persona, soloGrupos: me.soloGrupos === true, equipoCompartido: me.equipoCompartido });
  const solo = me.soloGrupos === true;
  const home: Sec = solo ? "grupos" : "panel";
  const full = !solo;
  // Antes de pintar el menú: el filtro que se eligió antes de recargar sigue valiendo.
  useState(() => abrirCompartidos(huellaDe(me.correo)));
  const paso = usePaso();
  const direccion = leerDireccion(paso.url, home);
  const { sec } = direccion;
  /**
   * Lo que se pinta en el contenido: la dirección, o la de debajo si lo que dice la dirección está abierto encima. La Bandeja
   * es una pantalla desde el rediseño: un paso guardado de cuando se abría encima no la esconde.
   */
  const urlVista = full && sec !== "bandeja" ? (paso.debajo ?? paso.url) : paso.url;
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
  /** El aviso de un registro recién creado, con «Editar» y «Deshacer» (NUEVO-18). `editar`: ya no hay una hoja encima. */
  const [recien, setRecien] = useState<(RecienGuardado & { editar: boolean }) | null>(null);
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
  const [pedirFiltradas] = useState(ultimoPedido);
  const [pedirBandeja] = useState(ultimoPedido);
  const enGrupos = vista === "grupos" || vista === "personas";
  const listaGrupos = useListaGrupos(enGrupos, refresco);
  const contenido = useRef<HTMLElement>(null);
  /** El borrador que se edita, como estaba al abrirlo: si el iPhone lo recoge a mitad, la hoja sigue y lo dice al guardar. */
  const [borrador, setBorrador] = useState<Enviado | null>(null);

  const go = useCallback((s: Sec) => {
    const n = nav();
    // La sección en la que ya se está: sale del detalle y deja los filtros como estaban.
    // Otra: con el período y los filtros elegidos en las demás, si los tiene (REG-23).
    if (s !== vista) {
      const { url, texto } = destinoCompartido(s, home);
      n.ir(url, { texto });
    }
    else if (dir.id) n.ir(escribirDireccion({ sec: s, q: dir.q }, home), { texto: n.paso().texto });
    window.scrollTo(0, 0);
  }, [home, vista, urlVista]);
  const cerrar = useCallback(() => nav().cerrar(), []);

  const loadPanel = useCallback(() => {
    setPanelError(false);
    pedirPanel(getJson<PanelData>("/api/panel"), setPanel, () => setPanelError(true));
  }, [pedirPanel]);
  /** El período y los filtros del Panel; en otra sección, el período con el que abre y ningún filtro. */
  const estadoPanel = leerEstadoPanel(vista === "panel" ? paso.texto : "", periodoInicial());
  /** «Solo gastos»: cada cuenta enseña lo gastado en el período del Panel, no su saldo. */
  const gastadoEn = full && prefs().soloGastos ? escribirPeriodo(estadoPanel.periodo) : null;
  /** Las cuentas agrupadas: las pintan el Panel, Cuentas y «¿Por qué este monto?». */
  const loadCuentas = useCallback(() => {
    setCuentasError(false);
    pedirCuentas(getJson<CuentasData>(gastadoEn ? `/api/cuentas?gastado=${gastadoEn}` : "/api/cuentas"), setCuentas, () => setCuentasError(true));
  }, [pedirCuentas, gastadoEn]);
  /** Con cuentas filtradas en el Panel, «Tu saldo hoy» y «Tu dinero hoy» son los de esas cuentas. */
  const filtroDelSaldo = full && vista === "panel" && !prefs().soloGastos ? consultaDelGasto(estadoPanel.filtros) : "";
  const [filtradas, setFiltradas] = useState<{ filtro: string; d: CuentasData | null } | null>(null);
  const loadFiltradas = useCallback(() => {
    if (!filtroDelSaldo) return;
    setFiltradas((f) => (f?.d && f.filtro === filtroDelSaldo ? f : null));
    pedirFiltradas(getJson<CuentasData>(`/api/cuentas?${filtroDelSaldo}`), (d) => setFiltradas({ filtro: filtroDelSaldo, d }), () => setFiltradas({ filtro: filtroDelSaldo, d: null }));
  }, [pedirFiltradas, filtroDelSaldo]);
  const deEsteFiltro = filtradas?.filtro === filtroDelSaldo ? filtradas : null;
  /** De dónde sale el saldo del Panel y lo que explica «¿Por qué este monto?». */
  const saldoDelPanel = filtroDelSaldo
    ? { filtro: filtroDelSaldo, d: deEsteFiltro?.d ?? null, fallo: deEsteFiltro !== null && deEsteFiltro.d === null, reintentar: loadFiltradas }
    : { filtro: "", d: cuentas, fallo: cuentasError, reintentar: loadCuentas };
  /** Cuántos pendientes se piden: sube al llegar al final de la lista. */
  const limiteBandeja = useRef<number | undefined>(undefined);
  const loadBandeja = useCallback(() => {
    setBandejaError(false);
    pedirBandeja(leerBandeja<BandejaConTope>(limiteBandeja.current), setBandeja, () => setBandejaError(true));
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
    loadBandeja();
  }, [loadPanel, loadBandeja, solo, refresco]);
  // Aparte: en «Solo gastos» cambian con el período, y el resto no.
  useEffect(() => {
    if (!solo) loadCuentas();
  }, [loadCuentas, solo, refresco]);
  useEffect(() => loadFiltradas(), [loadFiltradas, refresco]);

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

  /** La búsqueda llevó a otro sitio: el foco entra en el contenido, porque lo que la abrió ya no es lo que se mira. */
  const alContenido = useRef(false);
  useEffect(() => {
    if (!alContenido.current) return;
    alContenido.current = false;
    contenido.current?.focus({ preventScroll: true });
  }, [paso]);
  /** Lo elegido en la búsqueda ocupa su paso: Atrás vuelve a donde se buscó. Si ya se estaba ahí, solo se cierra. */
  const desdeBusqueda = (url: string, texto = "") => {
    if (paso.capas.length === 1 && url === urlVista && texto === paso.texto) return cerrar();
    alContenido.current = true;
    nav().ir(url, { reemplazar: true, texto });
    window.scrollTo(0, 0);
  };
  const irDesdeBusqueda = (s: Sec) => {
    if (s === vista) desdeBusqueda(escribirDireccion({ sec: s, q: dir.q }, home), paso.texto);
    else {
      const { url, texto } = destinoCompartido(s, home);
      desdeBusqueda(url, texto);
    }
  };

  useEffect(() => {
    if (!toast) return;
    const id = window.setTimeout(() => setToast(null), 2800);
    return () => window.clearTimeout(id);
  }, [toast]);
  const [encimaDelAviso, setEncimaDelAviso] = useState(false);
  // Dura más que un aviso normal, y no se va mientras se lee o se está por tocar.
  useEffect(() => {
    if (!recien || encimaDelAviso) return;
    const id = window.setTimeout(() => setRecien(null), RECIEN_MS);
    return () => window.clearTimeout(id);
  }, [recien, encimaDelAviso]);
  // Un aviso nuevo ocupa el sitio del anterior.
  useEffect(() => {
    if (toast) setRecien(null);
  }, [toast]);
  const avisarRecien = (r: RecienGuardado, editar: boolean) => {
    setToast(null);
    setEncimaDelAviso(false);
    setRecien({ ...r, editar });
  };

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
  // «Editar registro» también: sin las categorías, la suya salía vacía.
  const hojaAbierta = apuntar || idEditado !== undefined || hojaRegistro !== undefined || (full && capaDe(paso, "duplicar") !== undefined);
  useEffect(() => {
    if (hojaAbierta) loadHoja();
    // Solo al abrirla: si falla, lo vuelve a pedir su botón.
  }, [hojaAbierta]);
  /** Lo que «Nuevo registro» trae puesto al abrirse desde una boleta dividida, y a quién avisar cuando se guarde. */
  const [parteDeBoleta, setParteDeBoleta] = useState<{ inicial: InicialDeRegistro; alGuardar: () => void } | null>(null);
  const openApuntar = () => {
    setParteDeBoleta(null);
    nav().abrir({ tipo: "nuevo" });
  };
  const registrarParte = (inicial: InicialDeRegistro, alGuardar: () => void) => {
    setParteDeBoleta({ inicial, alGuardar });
    nav().abrir({ tipo: "nuevo" });
  };
  const hojaDividir = full ? capaDe(paso, "dividir") : undefined;
  /** «Dividir una boleta» desde la foto: ocupa el sitio de «Nuevo registro», y al cerrarla se vuelve a la pantalla. */
  const abrirDividir = () => {
    const { url, debajo, texto } = nav().paso();
    nav().ir(url, { reemplazar: true, debajo, texto, capas: [{ tipo: "dividir" }] });
  };
  /** «Nuevo gasto» del grupo abierto o, si solo hay uno, del tuyo. Con varios se va a Grupos, que es donde se elige en cuál. */
  const gastoDeGrupo = async () => {
    if (pulsar("gasto-grupo") || (vista === "grupos" && dir.id)) return;
    const { url } = nav().paso();
    const activos = await getJson<ListaGrupos>("/api/grupos").then((l) => (l.puedeEscribir ? l.grupos.filter((g) => !g.archivado) : []), () => []);
    // Mientras contestaba, la persona pudo irse a otro sitio o abrir algo.
    if (nav().paso().url !== url || nav().paso().capas.length > 0) return;
    if (activos.length !== 1) return go("grupos");
    nav().ir(escribirDireccion({ sec: "grupos", id: activos[0]!.id, q: {} }, home));
    nav().abrir({ tipo: "gasto" });
  };
  /**
   * Pulsa el botón de esa acción si está a la vista: el de la hoja de arriba o, sin ninguna abierta, el de la pantalla. Así el
   * atajo hace justo lo que el botón, y sin botón no hace nada.
   */
  const pulsar = (accion: "editar" | "deshacer" | "gasto-grupo"): boolean => {
    const hojas = document.querySelectorAll(".modal");
    const donde = accion === "editar" && hojas.length > 0 ? hojas[hojas.length - 1]! : document;
    const boton = donde.querySelector<HTMLButtonElement>(`[data-atajo="${accion}"]`);
    boton?.click();
    return boton !== null;
  };
  /** Hace lo del atajo. `false`: no había qué hacer, y la tecla sigue siendo del navegador. */
  const hacer = (a: Atajo): boolean => {
    switch (a.que) {
      case "buscar":
        if (buscar) cerrar();
        else openSearch();
        return true;
      case "deshacer":
      case "editar":
        return pulsar(a.que);
      case "nuevo":
        openApuntar();
        return true;
      case "gasto-grupo":
        void gastoDeGrupo();
        return true;
      case "ia":
        go("ia");
        return true;
      case "ajustes":
        go("configurar");
        return true;
      case "seccion":
        go(a.sec);
        return true;
    }
  };
  const alAtajo = useRef(hacer);
  alAtajo.current = hacer;
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const el = e.target instanceof HTMLElement ? e.target : null;
      const escribiendo = el !== null && (el.isContentEditable || el.closest("input, textarea, select, [contenteditable]") !== null);
      // Toda hoja (`Hoja.tsx`) pinta su fondo `.modal`.
      const a = atajoDe(e, { escribiendo, conHoja: document.querySelector(".modal") !== null, solo });
      if (!a) return;
      if (a.que === "buscar" && e.repeat) return e.preventDefault();
      if (alAtajo.current(a)) e.preventDefault();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [solo]);
  /** «Duplicar» (YAL-850): la hoja de Nuevo registro con lo de otro y la fecha de hoy. */
  const hojaDuplicar = full ? capaDe(paso, "duplicar") : undefined;
  const [registroEditado, setRegistroEditado] = useState<Movimiento | null>(null);
  const editarRegistro = (m: Movimiento) => {
    setRegistroEditado(m);
    nav().abrir({ tipo: "editar-registro", id: m.id });
  };
  const duplicarRegistro = (m: Movimiento) => {
    setRegistroEditado(m);
    nav().abrir({ tipo: "duplicar", id: m.id });
  };
  // Tras recargar la página no hay registro en memoria que editar ni que copiar: la hoja se cierra.
  useEffect(() => {
    for (const h of [hojaRegistro, hojaDuplicar]) if (h && registroEditado?.id !== h.id) nav().cerrarSuya(h);
  }, [hojaRegistro, hojaDuplicar, registroEditado]);
  /** Se guardó o se borró en la nube: saldos, Panel y listas se vuelven a pedir ya. */
  const trasEscribir = () => setRefresco((n) => n + 1);
  const editarRecien = async (id: string) => {
    setRecien(null);
    try {
      const m = (await getJson<{ movimientos: Movimiento[] }>(`/api/registros?${new URLSearchParams({ id })}`)).movimientos[0];
      if (m) editarRegistro(m);
      else setToast(tApuntar.noGuardado.no_existe);
    } catch {
      setToast(tApuntar.noGuardado.otro);
    }
  };
  const deshacerRecien = async (id: string) => {
    setRecien(null);
    try {
      await borrarRegistros([id]);
      setToast(td.borrado);
    } catch (err) {
      setToast((tApuntar.noGuardado as Record<string, string>)[motivoDeEscritura(err)] ?? tApuntar.noGuardado.otro);
    }
    trasEscribir();
  };
  // Otro día de cobro: «Mi mes» es el mismo período con otros días, así que lo que se ve se vuelve a pedir.
  const { diaDeCobro } = usePreferencias();
  const diaVisto = useRef<number | null | undefined>(undefined);
  useEffect(() => {
    if (!preferencias) return;
    if (diaVisto.current !== undefined && diaVisto.current !== diaDeCobro) trasEscribir();
    diaVisto.current = diaDeCobro;
  }, [preferencias, diaDeCobro]);
  /** Pagar una fecha o usar una meta cambia los saldos y la Bandeja; la pantalla abierta se queda como está. */
  const trasMoverDinero = () => {
    loadCuentas();
    loadBandeja();
  };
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
  /** El filtro de cuentas de lo que se ve: el de la sección, o la cuenta abierta. Nuevo registro abre con ella. */
  const cuentaALaVista = cuentaEncima?.id ?? (vista === "cuentas" ? dir.id : null);
  const filtrosALaVista = vista === "panel" ? estadoPanel.filtros : dir.q;
  const filtroDeCuentas = cuentaALaVista ? { solo: [cuentaALaVista], sin: [] } : { solo: valores(filtrosALaVista, "cuenta"), sin: valores(filtrosALaVista, "no_cuenta") };
  const hoja = {
    cuentas: panel?.cuentas.cuentas ?? null,
    divisaPreferida: panel?.cuentas.total.divisa ?? "PEN",
    categorias: cats,
    fallo: (panelError && !panel) || catsError,
    onReintentar: loadHoja,
  };

  // El Panel no trae las archivadas, y la Bandeja tiene que decir que un pendiente apunta a una.
  const cuentasDeBandeja = useMemo(
    () => (panel ? [...panel.cuentas.cuentas, ...(cuentas?.cuentas ?? []).filter((c) => c.archivada).map((c): Cuenta => ({ ...c, excluida_de_estadisticas: true }))] : null),
    [panel, cuentas],
  );

  // Las secciones a las que lleva la búsqueda: las que esta cuenta puede abrir.
  const destinos: Destino[] = (Object.keys(ICON) as Nav[])
    .filter((k) => !solo || !FULL_CLOUD.includes(k))
    .map((k) => ({ key: k, label: nombreDe(k), icon: ICON[k], atajo: teclaDe(k, solo) }));

  // El total de verdad, aunque la lista se lea por tandas.
  const pendingCount = bandeja ? (bandeja.total ?? bandeja.pendientes.length) + bandeja.enviados.length : 0;
  const pendingText = `${pendingCount}${bandeja?.hayMas && bandeja.total === undefined ? "+" : ""}`;
  const badge = pendingCount > 0 ? <span className="badge">{pendingText}</span> : null;
  const title = isPlan(vista) ? t.app.planificacion : enGrupos ? tLista.compartido : nombreDe(vista);
  /** La cuenta que ocupa la pantalla: se marca ella en la barra lateral, y no el Panel. */
  const cuentaAbierta = full && vista === "cuentas" ? dir.id : null;
  const side = cuentaAbierta ? null : sideOf(vista);
  /** La Bandeja pinta su título, con su acción al lado. En una cuenta «solo Grupos» se ve el aviso, con el de siempre. */
  const conSuTitulo = full && vista === "bandeja";
  // El Panel abre con su cifra y Yala IA con la Gota: su título queda para los lectores de pantalla.
  const sinTitulo = vista === "panel" || (full && vista === "ia");
  const conGota = useGotaVisible();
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
  const link = (s: Sec, className: string, current: boolean, children: ReactNode, label?: string, title?: string, tecla?: string | null) => (
    <a
      key={s}
      className={className}
      href={pathOf(s, home)}
      aria-current={current ? "page" : undefined}
      aria-label={label}
      aria-keyshortcuts={tecla ?? undefined}
      title={title && tecla ? `${title} (${tecla})` : title}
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
      undefined,
      // En la barra de íconos el nombre no se ve: lo dice al pasar el mouse, con su tecla.
      nombreDe(s),
      teclaDe(s, solo),
    );

  /** «Más» (celular): lo que no cabe en las pestañas. */
  const enMas = (s: Nav) =>
    link(
      s,
      "tile",
      false,
      <>
        {s === "ia" && conGota ? (
          <Gota lado={40} mov="quieta" />
        ) : (
          <span className="tic" style={{ background: TILE[s] }}>
            {ICON[s]}
          </span>
        )}
        <b>{nombreDe(s)}</b>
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
        </div>
        {full ? (
          <button className="btn-p reg" type="button" onClick={openApuntar} aria-keyshortcuts="N" title={`${t.app.nuevoRegistro} (N)`}>
            {Icons.plus}
            <span>{tNavegacion.registrar}</span>
          </button>
        ) : null}
        <button className="sfield" type="button" aria-keyshortcuts="Meta+K Control+K" title={`${t.bus.abrir} (${kbd})`} onClick={openSearch}>
          {Icons.search}
          <span>{t.bus.abrir}</span>
          <kbd aria-hidden="true">{kbd}</kbd>
        </button>
        <div className="side-m">
          <nav aria-label="Yala">{SIDE.map((s) => sideItem(s as Nav))}</nav>
          {full ? <CuentasDeLaBarra data={cuentas} abierta={cuentaAbierta} reemplazar={cuentaAbierta !== null} periodo={vista === "panel" ? escribirPeriodo(estadoPanel.periodo) : undefined} delPanel={estadoPanel.periodo} alCambiar={trasEscribir} /> : null}
        </div>
        <div className="side-p">
          {link(
            "ia",
            "lia",
            side === "ia",
            <>
              {conGota ? <Gota lado={44} mov="viva" /> : <span className="lia-i">{Icons.ia}</span>}
              <span className="lia-t">
                <b>{t.app.ia}</b>
                <span>{tNavegacion.quePreguntas}</span>
              </span>
            </>,
            undefined,
            t.app.ia,
            teclaDe("ia", solo),
          )}
          {link(
            "configurar",
            "sfoot",
            sec === "configurar",
            <>
              <Avatar nombre={me.nombre} />
              <b>{me.nombre}</b>
              {Icons.configurar}
            </>,
            `${me.nombre} · ${t.app.configurar}`,
            t.app.configurar,
            teclaDe("configurar", solo),
          )}
        </div>
      </aside>

      <div className="main">
        <header className={`topbar${sinTitulo || conSuTitulo ? " sin-h1" : ""}`}>
          <div className="arr">
            <span className="arr-logo mob" aria-hidden="true" />
            {full && conGota && vista !== "ia" ? link("ia", "arr-gota mob", false, <Gota lado={48} mov="viva" />, t.app.ia) : null}
            <button
              className="ib"
              type="button"
              aria-pressed={hide}
              aria-label={hide ? t.app.mostrarMontos : t.app.ocultarMontos}
              title={hide ? t.app.mostrarMontos : t.app.ocultarMontos}
              onClick={() => setHide((h) => !h)}
            >
              {hide ? Icons.eyeOff : Icons.eye}
            </button>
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
          </div>
          {conSuTitulo ? null : <h1 className={sinTitulo ? "solo-lectores" : undefined}>{title}</h1>}
        </header>

        <main className="content" id="contenido" tabIndex={-1} ref={contenido}>
          {preferencias ? <style>{estiloDePreferencias(preferencias)}</style> : null}
          {preferencias === null ? <p className="fade" role="status" aria-busy="true" /> : (
          <>
          {solo && FULL_CLOUD.includes(vista) ? <SoloGrupos onGroups={() => go("grupos")} /> : null}
          {enGrupos ? (
            <>
              <div className={`psegs gseg${dir.id ? " abierto" : ""}`} role="group" aria-label={tLista.compartido}>
                {link("grupos", "pseg", vista === "grupos", <>{ICON.grupos}{t.app.grupos}</>)}
                {link("personas", "pseg", vista === "personas", <>{ICON.personas}{tPersonas.personas}</>)}
              </div>
              {vista === "grupos" ? <Grupos dir={dir} home={home} refresco={refresco} lista={listaGrupos} /> : <Personas dir={dir} home={home} refresco={refresco} lista={listaGrupos} miNombre={me.nombre} onRegistrarParte={full ? registrarParte : undefined} />}
            </>
          ) : null}
          {full && vista === "panel" ? (
            <>
              {panel && panelError ? <Desactualizado onRetry={loadPanel} /> : null}
              <Panel key={refresco} data={panel} cuentas={cuentas} cuentasFallo={cuentasError} saldo={saldoDelPanel} error={panelError && !panel} retry={loadPanel} onGo={go} bandeja={bandeja} bandejaFallo={bandejaError} onBandeja={loadBandeja} alCambiar={trasEscribir} />
              {panel ? <AlPie lineas={avisosDelPanel(panel)} /> : null}
            </>
          ) : null}
          {full && vista === "bandeja" ? (
            <Bandeja
              data={bandeja}
              error={bandejaError}
              reload={loadBandeja}
              onEdit={openEdit}
              onToast={setToast}
              cuentas={cuentasDeBandeja}
              onCambio={trasEscribir}
              onMas={(limite) => {
                limiteBandeja.current = limite;
                loadBandeja();
              }}
            />
          ) : null}
          {full && vista === "registros" ? (
            <Registros
              dir={dir}
              texto={paso.texto}
              cuentas={panel?.cuentas.cuentas ?? []}
              onToast={setToast}
              refresco={refresco}
              onEditar={editarRegistro}
              onDuplicar={duplicarRegistro}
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
                <Cuotas dir={dir} refresco={refresco} onCambio={trasMoverDinero} />
              ) : segment === "metas" ? (
                <Metas dir={dir} refresco={refresco} onCambio={trasMoverDinero} />
              ) : (
                <>
                  {segment === "pagos" ? <Pagos key={refresco} onCambio={trasMoverDinero} /> : <Presupuestos key={refresco} />}
                  <AvisosDe key={segment} ruta={segment === "pagos" ? "/api/pagos" : "/api/presupuestos"} refresco={refresco} />
                </>
              )}
            </>
          ) : null}
          {full && vista === "estadisticas" ? <Estadisticas dir={dir} refresco={refresco} /> : null}
          {full && vista === "reportes" ? <Reportes dir={dir} home={home} refresco={refresco} /> : null}
          {full && vista === "ia" ? <ChatIA datos={hoja} pedirDatos={loadHoja} onCambio={trasEscribir} onToast={setToast} /> : null}
          {vista === "configurar" ? <Configurar me={me} onToast={setToast} refresco={refresco} onCambio={trasEscribir} /> : null}
          {vista === "mas" ? (
            <div className="tiles">
              {MAS.map((s) => enMas(s as Nav))}
              <button className="tile" type="button" onClick={openSearch}>
                <span className="tic">{Icons.search}</span>
                <b>{t.bus.abrir}</b>
              </button>
              {enMas("configurar")}
            </div>
          ) : null}
          </>
          )}
        </main>
      </div>

      <div className="mbar">
        <nav className="mtabs" aria-label="Yala">
          {(solo ? TABS_SOLO : TABS).map((s) =>
            link(
              s,
              "mt",
              tab === s,
              <>
                {s === "mas" ? Icons.mas : ICON[s]}
                <span>{s === "mas" ? t.app.mas : s === "planificacion" ? tNavegacion.planes : nombreDe(s)}</span>
              </>,
            ),
          )}
        </nav>
        {/* Sin la nube completa no hay qué registrar: ahí va la búsqueda, que en las demás está en «Más». */}
        {full ? (
          <button className="fab" type="button" aria-label={tNavegacion.registrar} onClick={openApuntar}>
            {Icons.plus}
          </button>
        ) : (
          <button className="msearch" type="button" aria-label={t.bus.abrir} onClick={openSearch}>
            {Icons.search}
          </button>
        )}
      </div>

      {full ? <AlTerminarPro libre={paso.capas.length === 0 && cuentaEncima === null} onHecho={() => setRefresco((n) => n + 1)} /> : null}
      {cuentaEncima ? <HojaCuenta dir={cuentaEncima} refresco={refresco} /> : null}
      {porQue ? <PorQueEsteMonto data={saldoDelPanel.d} error={saldoDelPanel.fallo} reintentar={saldoDelPanel.reintentar} alCambiar={() => { loadCuentas(); if (saldoDelPanel.filtro) saldoDelPanel.reintentar(); }} aproximado={panel?.mes.aproximado === true} /> : null}
      {hojaDividir ? (
        <DividirBoleta
          destino={{ tipo: "personas", divisa: hoja.divisaPreferida }}
          miNombre={me.nombre}
          onRegistrar={registrarParte}
          onClose={cerrar}
          onDone={(msg) => {
            nav().cerrarSuya(hojaDividir);
            setToast(msg);
            loadBandeja();
          }}
        />
      ) : null}
      {apuntar ? (
        <Apuntar
          {...hoja}
          recientes={panel?.ultimos.movimientos}
          filtro={filtroDeCuentas}
          inicial={parteDeBoleta?.inicial}
          onDividir={parteDeBoleta ? undefined : abrirDividir}
          onClose={cerrar}
          onCuentas={trasEscribir}
          onSent={(otro, aviso, nuevo) => {
            // «Agregar otro» deja la hoja abierta, vacía, para el siguiente.
            if (!otro) nav().cerrarSuya(hojaNuevo);
            if (nuevo) avisarRecien(nuevo, !otro);
            else setToast(aviso ?? tApuntar.guardado);
            if (!aviso) parteDeBoleta?.alGuardar();
            trasEscribir();
          }}
        />
      ) : null}
      {hojaRegistro && registroEditado?.id === hojaRegistro.id ? (
        <Apuntar
          {...hoja}
          registro={registroEditado ?? undefined}
          onClose={cerrar}
          onPasado={(grupo) => {
            nav().cerrarSuya(hojaRegistro);
            setToast(tAcciones.pasado(grupo));
            trasEscribir();
          }}
          onSent={(_, aviso) => {
            nav().cerrarSuya(hojaRegistro);
            setToast(aviso ?? tApuntar.guardado);
            trasEscribir();
          }}
        />
      ) : null}
      {hojaDuplicar && registroEditado?.id === hojaDuplicar.id ? (
        <Apuntar
          {...hoja}
          duplicar={registroEditado ?? undefined}
          recientes={panel?.ultimos.movimientos}
          onClose={cerrar}
          onCuentas={trasEscribir}
          onSent={(_, aviso, nuevo) => {
            nav().cerrarSuya(hojaDuplicar);
            if (nuevo) avisarRecien(nuevo, true);
            else setToast(aviso ?? tApuntar.guardado);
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
          onRegistros={({ texto = "", campo, ...q }) => desdeBusqueda(urlRegistros(texto ? { ...q, periodo: "todo" } : q), texto && empaquetar({ texto, filtros: {}, campo }))}
          onPresupuesto={(id) => desdeBusqueda(urlDePresupuestos({ id }))}
          onEditar={editarRegistro}
          refresco={refresco}
          onCambio={trasEscribir}
          onToast={setToast}
          onDuplicar={duplicarRegistro}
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
      {recien ? (
        <div
          className="toast toast-acc"
          role="status"
          onPointerEnter={() => setEncimaDelAviso(true)}
          onPointerLeave={() => setEncimaDelAviso(false)}
          onFocus={() => setEncimaDelAviso(true)}
          onBlur={() => setEncimaDelAviso(false)}
        >
          <span className="amt-s">{recien.texto}</span>
          {recien.editar ? (
            <button className="btn-s" type="button" onClick={() => void editarRecien(recien.id)}>
              {tNuevo.editar}
            </button>
          ) : null}
          <button className="btn-s" type="button" data-atajo="deshacer" onClick={() => void deshacerRecien(recien.id)}>
            {tNuevo.deshacer}
          </button>
        </div>
      ) : null}
      {/* Un gasto o un pago de grupo que falló con su hoja ya cerrada (YAL-564). */}
      <AvisoDeEnvio />
    </div>
  );
}
