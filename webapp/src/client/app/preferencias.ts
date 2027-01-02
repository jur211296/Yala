/**
 * Cómo tiene configurada la persona su app, en la web (lote 11 de la auditoría del 16-dic-2026). `Shell` pide
 * `/api/preferencias` antes de pintar el contenido y lo deja aquí con `fijarPreferencias`; `format.ts`, el Panel,
 * Registros, Estadísticas y Ajustes lo leen con `prefs()`. Sin respuesta, los valores de fábrica: la web de siempre.
 *
 * Solo funciones puras y un almacén de módulo: las pruebas lo usan sin navegador.
 */
import { useSyncExternalStore } from "react";
import {
  CICLO_DE_LA_APP,
  PANEL_DE_FABRICA,
  PERFIL_DE_FABRICA,
  PERIODO_DE_LA_APP,
  PREFERENCIAS_DE_FABRICA,
  SECCIONES_ORDENABLES,
  TARJETAS_PLANIFICACION,
  TARJETAS_TENDENCIAS,
  CIFRAS,
  IDIOMAS_DE_VOZ,
  NOMBRE_MAX,
  WIDGETS_DISTRIBUCION,
  type AjustesDeAvisos,
  type IdiomaDeVoz,
  type LoQueEnsenaElResumen,
  type Perfil,
  type Preferencias,
  type SitiosDeLaGota,
  type WidgetDistribucion,
  type WidgetPlanificacion,
  type WidgetTendencias,
} from "../../worker/lecturas/preferencias";
import { PAY_CYCLE_KEYS } from "../../../../shared-core/src/logic/payCycle";
import type { Calendario, Periodo, TipoPeriodo } from "../../worker/lecturas/periodos";
import { lang, locale } from "../i18n";
import { letras, recortar } from "./letras";
import { ApiError, getJson, guardarPreferencias } from "./api";
import { ORDEN_DE_LA_WEB } from "./panel/columnas";

export { IDIOMAS_DE_VOZ, NOMBRE_MAX };
export type { AjustesDeAvisos, LoQueEnsenaElResumen, IdiomaDeVoz, Perfil, Preferencias, SitiosDeLaGota, WidgetPlanificacion, WidgetTendencias };

let actuales: Preferencias = PREFERENCIAS_DE_FABRICA;

export function prefs(): Preferencias {
  return actuales;
}

/** Lo que contestó el servidor; algo que no tenga su forma deja los valores de fábrica. */
export function fijarPreferencias(p: Partial<Preferencias> | null | undefined): void {
  if (!p || typeof p !== "object") {
    actuales = PREFERENCIAS_DE_FABRICA;
    return;
  }
  actuales = {
    ...PREFERENCIAS_DE_FABRICA,
    ...p,
    decimales: p.decimales === 0 || p.decimales === 1 || p.decimales === 2 ? p.decimales : 2,
    formato: p.formato === "codigo" ? "codigo" : "simbolo",
    cifra: p.cifra && CIFRAS.includes(p.cifra) ? p.cifra : "saldo",
    perfil: { ...PERFIL_DE_FABRICA, ...(p.perfil ?? {}) },
    resumen: { ...PREFERENCIAS_DE_FABRICA.resumen, ...(p.resumen ?? {}) },
    gota: { ...PREFERENCIAS_DE_FABRICA.gota, ...(p.gota ?? {}) },
    avisos: { ...PREFERENCIAS_DE_FABRICA.avisos, ...(p.avisos ?? {}) },
    divisasSecundarias: Array.isArray(p.divisasSecundarias) ? p.divisasSecundarias : [],
  };
  for (const f of oyentes) f();
}

const oyentes = new Set<() => void>();

/** Avisa cada vez que cambian las preferencias (al leerlas o tras guardar desde la web). */
export function suscribirPreferencias(f: () => void): () => void {
  oyentes.add(f);
  return () => {
    oyentes.delete(f);
  };
}

/** Cambia una preferencia que ya se guardó por su propia ruta, sin volver a pedirlas todas. */
export function anotarPreferencia(cambio: Partial<Preferencias>): void {
  fijarPreferencias({ ...actuales, ...cambio });
}

/** Las preferencias de ahora, y la vista se vuelve a pintar cuando cambian. */
export function usePreferencias(): Preferencias {
  return useSyncExternalStore(suscribirPreferencias, prefs, prefs);
}

// ─── El Panel ──────────────────────────────────────────────────────────────────────────────────────────────────────

/** Las secciones del Panel que tiene la web, con su nombre en la app (`PanelSectionKind`). */
export type SeccionWeb = "tendencias" | "latestRecords" | "distribucion" | "planificacion" | "tools";

export interface SeccionesDelPanel {
  /** «Tus finanzas» (las cuentas). */
  cuentas: boolean;
  /** Las secciones visibles, en el orden de la app. */
  orden: SeccionWeb[];
  /** Las tarjetas de Tendencias visibles, en su orden. */
  tendencias: WidgetTendencias[];
  /** Las tarjetas de Planificación visibles, en su orden. */
  planificacion: WidgetPlanificacion[];
  /** Hay preferencias del Panel: la web sigue el orden de la app y no el suyo de siempre. */
  ordenada: boolean;
}

/** El orden guardado y, detrás, lo que falte en el orden de `todos` (`buildOrderedRawWidgets` de la app). */
function completar<T extends string>(guardado: string[], todos: readonly T[]): T[] {
  const vistos = guardado.filter((k, i): k is T => (todos as readonly string[]).includes(k) && guardado.indexOf(k) === i);
  return [...vistos, ...todos.filter((k) => !vistos.includes(k))];
}

const visibles = <T extends string>(l: { orden: readonly string[]; ocultos: readonly string[] }, todos: readonly T[]): T[] =>
  completar([...l.orden], todos).filter((w) => !l.ocultos.includes(w));

/**
 * Qué se ve y en qué orden. Sin nada guardado del Panel (una cuenta que solo usa la web), Tendencias y Herramientas son las de
 * fábrica de la app, y el orden, el de la maqueta de la web (`ORDEN_DE_LA_WEB`). Una sección sin tarjetas visibles no sale.
 */
export function seccionesDelPanel(p: Preferencias = actuales): SeccionesDelPanel {
  const tendencias = visibles(p.panel?.tendencias ?? PANEL_DE_FABRICA.tendencias, TARJETAS_TENDENCIAS);
  const planificacion = visibles(p.panel?.planificacion ?? PANEL_DE_FABRICA.planificacion, TARJETAS_PLANIFICACION);
  if (!p.panel) return { cuentas: true, orden: ORDEN_DE_LA_WEB.filter((s) => s !== "tools"), tendencias, planificacion, ordenada: false };
  const ocultas = new Set(p.panel.ocultas);
  const orden = completar(p.panel.orden, SECCIONES_ORDENABLES).filter(
    (s) => !ocultas.has(s) && (s !== "planificacion" || planificacion.length > 0) && (s !== "tendencias" || tendencias.length > 0),
  );
  return { cuentas: !ocultas.has("accounts"), orden, tendencias, planificacion, ordenada: true };
}

// ─── Las tarjetas de Distribución ──────────────────────────────────────────────────────────────────────────────────

export type TarjetaDistribucion = "categorias" | "subcategorias" | "necesidades" | "gasto" | "etiquetas";

/** Los widgets de la app que enseña cada tarjeta de la web: la torta y la lista de una misma cosa son aquí una sola. */
export const WIDGETS_DE_TARJETA: Readonly<Record<TarjetaDistribucion, readonly WidgetDistribucion[]>> = {
  categorias: ["categorias_torta", "categorias_principales"],
  subcategorias: ["subcategorias_torta", "subcategorias_principales"],
  necesidades: ["gastos_por_naturaleza"],
  gasto: ["gasto_del_mes"],
  etiquetas: ["distribucion_por_etiquetas"],
};
const TARJETAS_DISTRIBUCION = Object.keys(WIDGETS_DE_TARJETA) as TarjetaDistribucion[];
const tarjetaDe = (w: string) => TARJETAS_DISTRIBUCION.find((x) => (WIDGETS_DE_TARJETA[x] as readonly string[]).includes(w));

type ListaGuardada = { orden: readonly string[]; ocultos: readonly string[] };

/**
 * Las cinco y si se ven: con la torta o con la lista basta. Van en el orden de la app, cada una donde está lo suyo que se ve. Sin
 * preferencias guardadas, todas.
 */
export function distribucionDe(lista: ListaGuardada | null): Visible<TarjetaDistribucion>[] {
  if (!lista) return TARJETAS_DISTRIBUCION.map((id) => ({ id, visible: true }));
  const orden = completar([...lista.orden], WIDGETS_DISTRIBUCION);
  const cuales = TARJETAS_DISTRIBUCION.map((id) => {
    const suyos = orden.filter((w) => tarjetaDe(w) === id);
    const visto = suyos.find((w) => !lista.ocultos.includes(w));
    return { id, visible: visto !== undefined, lugar: orden.indexOf(visto ?? suyos[0]!) };
  });
  return cuales.sort((a, b) => a.lugar - b.lugar).map(({ id, visible }) => ({ id, visible }));
}

/** Las visibles, en su orden. */
export const tarjetasDeDistribucion = (lista: ListaGuardada | null): TarjetaDistribucion[] => distribucionDe(lista).flatMap((x) => (x.visible ? [x.id] : []));

/**
 * Lo mismo con los nombres del iPhone. Una tarjeta que se deja como estaba conserva lo suyo (la torta puesta y la lista quitada); una que
 * se apaga quita las dos, y una que se enciende las pone. Si no se movió ninguna, el orden del iPhone no cambia.
 */
export function distribucionDelIPhone(e: readonly Visible<TarjetaDistribucion>[], antes: ListaGuardada | null): { orden: string[]; ocultos: string[] } {
  const partida = distribucionDe(antes);
  const orden = completar([...(antes?.orden ?? [])], WIDGETS_DISTRIBUCION);
  const seMovio = e.some((x, i) => partida[i]?.id !== x.id);
  const ocultos = new Set(
    e.flatMap((x) => {
      const suyos = WIDGETS_DE_TARJETA[x.id];
      if (!x.visible) return suyos;
      return partida.find((y) => y.id === x.id)!.visible ? suyos.filter((w) => antes?.ocultos.includes(w)) : [];
    }),
  );
  const nuevo = seMovio ? e.flatMap((x) => orden.filter((w) => tarjetaDe(w) === x.id)) : orden;
  return { orden: nuevo, ocultos: nuevo.filter((w) => ocultos.has(w)) };
}

/** El período con que abren Registros y Estadísticas cuando la dirección no trae otro. */
export function periodoInicial(p: Preferencias = actuales): Periodo {
  return { tipo: p.periodo ?? "mes" };
}

/** El calendario de la página hasta que llega el del servidor: hoy, y el primer día de la semana y el de cobro guardados. */
export function calendarioDePrefs(hoy: string, p: Preferencias = actuales): Calendario {
  return { hoy, primerDia: p.primerDia, diaDeCobro: p.diaDeCobro };
}

/**
 * La dirección de Presupuestos en el mes de la cifra que lleva a ella. Los mensuales van por calendario en la tarjeta del Panel
 * y en la nota de salud, y por «Mi mes» en los avisos de Estadísticas con ese período. Si no es lo elegido en Presupuestos, va
 * en la dirección y vale para esa visita (`SceneNavigation.navigateToBudgets(byPayCycle:)`).
 */
export function urlDePresupuestos({ id, porCobro = false }: { id?: string; porCobro?: boolean } = {}, p: Preferencias = actuales): string {
  const visita = p.diaDeCobro !== null && porCobro !== p.presupuestosPorCobro ? `?mensual=${porCobro ? "cobro" : "calendario"}` : "";
  return `/presupuestos${id ? `/${encodeURIComponent(id)}` : ""}${visita}`;
}


/**
 * El nombre del mes como va en medio de una frase («Gastos de diciembre»). `Intl` da la forma independiente, que en español
 * sale con mayúscula: en los idiomas que escriben los meses en minúscula se baja; en alemán, inglés, japonés o chino se
 * queda como viene (`PanelHeroFigureLogic.monthName` de la app).
 */
export function mesEnFrase(d: Date, forma: Intl.DateTimeFormatOptions = { month: "long" }): string {
  const mes = new Intl.DateTimeFormat(locale(), forma).format(d);
  return /^(es|pt|fr|it|nl|pl)/.test(locale()) ? mes.toLocaleLowerCase(locale()) : mes;
}

// ─── El perfil ─────────────────────────────────────────────────────────────────────────────────────────────────────

/** Los nombres de serie: con ellos no hay iniciales (`ProfileStyleLogic.initials`). */
const NOMBRES_DE_SERIE = new Set(["usuario", "user", "usuário", "utilisateur", "benutzer", "utente", "gebruiker", "użytkownik", "utilizador", "ユーザー", "用户"]);

const esDeSerie = (nombre: string | null): boolean => !!nombre && NOMBRES_DE_SERIE.has(nombre.trim().toLocaleLowerCase());

/** Hasta dos iniciales: la primera letra de la primera palabra y la de la última. Con el nombre de serie, ninguna. */
export function iniciales(nombre: string | null | undefined): string {
  const t = (nombre ?? "").trim();
  if (!t || NOMBRES_DE_SERIE.has(t.toLocaleLowerCase())) return "";
  const letras = t
    .split(/[\s-]+/)
    .map((w) => [...w].find((c) => /\p{L}/u.test(c)))
    .filter((c): c is string => !!c);
  if (letras.length === 0) return "";
  return (letras.length > 1 ? letras[0]! + letras[letras.length - 1]! : letras[0]!).toLocaleUpperCase();
}

export type ContenidoAvatar = { tipo: "simbolo"; simbolo: string } | { tipo: "emoji"; emoji: string } | { tipo: "iniciales"; letras: string };

/** Lo que lleva el avatar, con las caídas de la app: emoji sin emoji y nombre sin iniciales vuelven al símbolo. */
export function contenidoAvatar(perfil: Perfil, nombreDeLaSesion: string | null | undefined): ContenidoAvatar {
  if (perfil.tipo === "emoji" && perfil.emoji) return { tipo: "emoji", emoji: perfil.emoji };
  if (perfil.tipo === "iniciales") {
    const letras = iniciales(perfil.nombre ?? nombreDeLaSesion);
    if (letras) return { tipo: "iniciales", letras };
  }
  return { tipo: "simbolo", simbolo: perfil.simbolo || PERFIL_DE_FABRICA.simbolo };
}

const rgb = (hex: string): [number, number, number] => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16)) as [number, number, number];

function luminancia(hex: string): number {
  const [r, g, b] = rgb(hex).map((c) => {
    const s = c / 255;
    return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r! + 0.7152 * g! + 0.0722 * b!;
}

const contraste = (a: string, b: string) => {
  const [x, y] = [luminancia(a), luminancia(b)].sort((m, n) => n - m);
  return (x! + 0.05) / (y! + 0.05);
};

/** La tinta de la app (`CardRGB.ink`). */
const TINTA = "#1C1C1E";

/** Blanco o tinta encima de un relleno: el que más contraste dé (`ProfileStyleLogic.foreground`). */
export function textoSobre(hex: string): string {
  return contraste(hex, "#FFFFFF") >= contraste(hex, TINTA) ? "#FFFFFF" : TINTA;
}

/** Los colores de cada plantilla de `CardTemplateCatalog`. Los patrones y acabados de la app no se dibujan. */
export const PLANTILLAS: Record<string, string[]> = {
  aurora: ["#3B1F8F", "#5B2BC4", "#8B5CF6"],
  forest: ["#1E3A2B", "#2F6B47", "#4E9A6A"],
  ocean: ["#0C3B66", "#0369A1", "#0891B2"],
  sunset: ["#9A3412", "#C2410C", "#BE185D"],
  raspberry: ["#6B0F3A", "#A3134F", "#D6255E"],
  gold: ["#E9C770", "#B8862B", "#F2D78A", "#A8781F"],
  silver: ["#EEF0F3", "#A9AFB8", "#DCE0E5", "#8E959F"],
  graphite: ["#4B5563", "#1F2937", "#374151", "#111827"],
  roseGold: ["#F2C4C0", "#C98A86", "#EBB5B0", "#B87470"],
  bronze: ["#9C6A3A", "#5E3714", "#8A5A2B", "#4A2A0F"],
  snow: ["#FFFFFF", "#EEF1F6"],
  sand: ["#EFE6D5", "#E2D5BE"],
  mist: ["#DADFE6", "#C9CFD8"],
  ink: ["#151517", "#0A0A0B"],
  midnight: ["#1E2A5A", "#0B1026"],
  obsidian: ["#23232E", "#0A0A0F"],
  charcoal: ["#2C2C2E", "#161618"],
  borealis: ["#0B3D3A", "#04211F", "#1B4F5E"],
  lavender: ["#EDE4FF", "#CDBDFB"],
  mint: ["#D5FAEE", "#A7EBD6"],
  peach: ["#FFE6D8", "#FBC3A6"],
  sky: ["#E0EDFF", "#B9D4FB"],
  neon: ["#1A0B33", "#2E0A45", "#0B1E3D"],
  terrain: ["#4A4334", "#2F2A20"],
  mosaic: ["#1E3A8A", "#312E81"],
  polkadot: ["#FDE68A", "#FBBF24"],
};

/** El índigo de Yala: «Tu color» sin color de avatar. */
export const COLOR_DE_FABRICA = "#6366F1";

export interface AspectoTarjeta {
  fondo: string;
  texto: string;
}

/** El fondo de la tarjeta de perfil y el color del texto encima (`ProfileStyleLogic.cardLook`). */
export function aspectoTarjeta(perfil: Perfil): AspectoTarjeta {
  const colores = (perfil.tarjeta && PLANTILLAS[perfil.tarjeta]) || [perfil.color ?? COLOR_DE_FABRICA];
  // Plano, como toda la web: el color medio de la plantilla, y el texto se mide contra ese mismo color.
  const medio = colores[Math.floor((colores.length - 1) / 2)]!;
  return { fondo: medio, texto: textoSobre(medio) };
}

/**
 * Las reglas de estilo que cambian con las preferencias y no tienen sitio en un componente del lote: el selector de lado
 * de Distribución en «Solo gastos», las variaciones apagadas y el orden del Panel en el celular. `Shell` las pinta.
 */
export function estiloDePreferencias(p: Preferencias = actuales): string {
  const reglas: string[] = [];
  if (p.soloGastos) reglas.push(".est-lados{display:none}");
  if (!p.variaciones) reglas.push(".var{display:none}");
  // «Iconos coloridos» apagado: los cuadritos de Ajustes y los de «Más», sin color.
  if (!p.iconosDeColor) reglas.push(".aj-sq,.tic{background:var(--suave)!important;color:var(--ink)}");
  return reglas.join("\n");
}

// ─── Guardar desde la web (paridad 7/9) ────────────────────────────────────────────────────────────────────────────

/** Las secciones del Panel que se pueden mover: las mismas que en la app. */
export type SeccionMovible = SeccionWeb;

export interface Visible<T extends string> {
  id: T;
  visible: boolean;
}

/** Lo que edita la hoja «Personalizar Panel». */
export interface EdicionPanel {
  /** «Tus finanzas»: va siempre arriba; solo se oculta. */
  cuentas: boolean;
  /** La nota de salud: debajo de «Tus finanzas»; solo se oculta. */
  salud: boolean;
  /** Las secciones que se mueven, en su orden. */
  secciones: Visible<SeccionMovible>[];
  /** Las tarjetas de Tendencias, en su orden. */
  tendencias: Visible<WidgetTendencias>[];
  /** Las tarjetas de Distribución, en su orden. */
  distribucion: Visible<TarjetaDistribucion>[];
  /** Las tarjetas de Planificación, en su orden. */
  planificacion: Visible<WidgetPlanificacion>[];
  /** Qué se ve en grande. No es del Panel: vale también en Estadísticas y Registros. */
  cifra: Preferencias["cifra"];
}

/**
 * La edición de partida: el orden del iPhone (sin preferencias, el de fábrica de la app, que es el que ve en el teléfono)
 * y lo oculto, que es siempre lo mismo que el Panel de la web no enseña.
 */
export function edicionDelPanel(p: Preferencias = actuales): EdicionPanel {
  const ocultas = new Set(p.panel?.ocultas ?? ["tools"]);
  const tarjetas = <T extends string>(l: { orden: readonly string[]; ocultos: readonly string[] }, todos: readonly T[]) =>
    completar([...l.orden], todos).map((id) => ({ id, visible: !l.ocultos.includes(id) }));
  return {
    cuentas: !ocultas.has("accounts"),
    salud: !ocultas.has("health"),
    secciones: completar(p.panel?.orden ?? [], SECCIONES_ORDENABLES).map((id) => ({ id, visible: !ocultas.has(id) })),
    tendencias: tarjetas(p.panel?.tendencias ?? PANEL_DE_FABRICA.tendencias, TARJETAS_TENDENCIAS),
    distribucion: distribucionDe(p.panel?.distribucion ?? null),
    planificacion: tarjetas(p.panel?.planificacion ?? PANEL_DE_FABRICA.planificacion, TARJETAS_PLANIFICACION),
    cifra: p.cifra,
  };
}

/** «Restablecer el orden original»: todo vuelve a su orden de fábrica y lo encendido o apagado se queda como está, como en la app. */
export function restablecerOrden(e: EdicionPanel): EdicionPanel {
  const fabrica = edicionDelPanel({ ...PREFERENCIAS_DE_FABRICA, panel: null });
  const como = <T extends string>(orden: Visible<T>[], antes: Visible<T>[]) => orden.map((x) => ({ ...x, visible: antes.find((y) => y.id === x.id)?.visible ?? x.visible }));
  return { ...e, secciones: como(fabrica.secciones, e.secciones), tendencias: como(fabrica.tendencias, e.tendencias), distribucion: como(fabrica.distribucion, e.distribucion), planificacion: como(fabrica.planificacion, e.planificacion) };
}

/** Mueve el elemento `i` un puesto arriba (-1) o abajo (+1). Fuera de la lista, la misma lista. */
export function mover<T>(lista: readonly T[], i: number, paso: -1 | 1): T[] {
  const j = i + paso;
  if (i < 0 || i >= lista.length || j < 0 || j >= lista.length) return [...lista];
  const out = [...lista];
  [out[i], out[j]] = [out[j]!, out[i]!];
  return out;
}

/** Las preferencias del Panel con el texto de la app: listas separadas por coma, con los nombres del iPhone. */
export function textosDelPanel(e: EdicionPanel): Record<string, string> {
  const orden = (l: Visible<string>[]) => l.map((x) => x.id).join(",");
  const ocultas = (l: Visible<string>[]) => l.filter((x) => !x.visible).map((x) => x.id);
  return {
    panelSectionsOrder: orden(e.secciones),
    panelSectionsHidden: [...(e.cuentas ? [] : ["accounts"]), ...(e.salud ? [] : ["health"]), ...ocultas(e.secciones)].join(","),
    panelTendenciasOrder: orden(e.tendencias),
    panelTendenciasHidden: ocultas(e.tendencias).join(","),
    panelPlanificacionOrder: orden(e.planificacion),
    panelPlanificacionHidden: ocultas(e.planificacion).join(","),
  };
}

/**
 * Lo que hay que guardar: solo lo que cambió, para no pisar lo que el iPhone haya tocado mientras en otra lista. Dos
 * excepciones: sin nada guardado del Panel va todo (con una lista a medias, el iPhone enseñaría las tarjetas que aquí están
 * apagadas), y Planificación con los nombres viejos se corrige.
 */
export function cambiosDelPanel(e: EdicionPanel, p: Preferencias = actuales): Record<string, string> {
  const [secciones, distribucion] = [cambiosDeSecciones(e, p), cambiosDeDistribucion(e, p)];
  // Sin nada guardado del Panel, con las tarjetas de Distribución van también las secciones: a medias, el iPhone las enseñaría todas.
  const deTodo = !p.panel && Object.keys(distribucion).length > 0 ? textosDelPanel(e) : secciones;
  return { ...deTodo, ...distribucion, ...(e.cifra === p.cifra ? {} : { "cifraGrande.elegida": e.cifra }) };
}

/** Solo lo que cambió en Distribución. Sin nada guardado de ella, las dos listas: con una a medias el iPhone enseñaría otra cosa. */
function cambiosDeDistribucion(e: EdicionPanel, p: Preferencias): Record<string, string> {
  const guardada = p.panel && (p.panel.distribucion.orden.length > 0 || p.panel.distribucion.ocultos.length > 0) ? p.panel.distribucion : null;
  const partida = distribucionDe(p.panel?.distribucion ?? null);
  const igual = e.distribucion.every((x, i) => partida[i]?.id === x.id && partida[i]?.visible === x.visible);
  if (igual) return {};
  const ahora = distribucionDelIPhone(e.distribucion, guardada);
  const antes = guardada && distribucionDelIPhone(partida, guardada);
  return {
    ...(antes && antes.orden.join() === ahora.orden.join() ? {} : { panelDistribucionOrder: ahora.orden.join(",") }),
    ...(antes && antes.ocultos.join() === ahora.ocultos.join() ? {} : { panelDistribucionHidden: ahora.ocultos.join(",") }),
  };
}

function cambiosDeSecciones(e: EdicionPanel, p: Preferencias): Record<string, string> {
  const [antes, ahora] = [textosDelPanel(edicionDelPanel(p)), textosDelPanel(e)];
  const cambiadas = Object.keys(ahora).filter((k) => ahora[k] !== antes[k]);
  if (!p.panel) return cambiadas.length > 0 ? ahora : {};
  const viejas = p.panel.nombresViejos ? ["panelPlanificacionOrder", "panelPlanificacionHidden"] : [];
  return Object.fromEntries(Object.entries(ahora).filter(([k]) => cambiadas.includes(k) || viejas.includes(k)));
}

const PERIODO_A_LA_APP: Partial<Record<TipoPeriodo, string>> = Object.fromEntries(Object.entries(PERIODO_DE_LA_APP).map(([app, web]) => [web, app]));

/** «Mi mes» y «Mi mes pasado» → su nombre en la app y el período de calendario que lee una versión que no los conoce. */
const CICLO_A_LA_APP: Partial<Record<TipoPeriodo, { ciclo: string; parecido: string }>> = Object.fromEntries(
  Object.entries(CICLO_DE_LA_APP).map(([ciclo, { web, parecido }]) => [web, { ciclo, parecido }]),
);

/** Los períodos que se pueden elegir por defecto: los de la app, en su orden (sin «Personalizado»). «Mi mes pasado», con día elegido. */
export function periodosPorDefecto(p: Preferencias = actuales): TipoPeriodo[] {
  const calendario = Object.values(PERIODO_DE_LA_APP);
  const i = calendario.indexOf("anio");
  return [...calendario.slice(0, i), "cobro", ...(p.diaDeCobro === null ? [] : (["cobro_pasado"] as const)), ...calendario.slice(i)];
}

/** Un ajuste de «Personalización» → la clave de la app y su texto. `null`: no es un valor que la app sepa leer. */
export function textoDePreferencia(
  campo: "decimales" | "formato" | "variaciones" | "periodo" | "primerDia" | "soloGastos" | "iconosDeColor" | "divisa" | "gruposEnSaldo" | "gruposEnEstadisticas" | "gruposEnRegistros" | "diaDeCobro" | "presupuestosPorCobro" | "promedio" | "idiomaDeVoz" | "ayudas",
  valor: unknown,
): Record<string, string> | null {
  switch (campo) {
    case "decimales":
      return valor === 0 || valor === 1 || valor === 2 ? { decimalPlaces: String(valor) } : null;
    case "formato":
      return valor === "codigo" ? { currencyDisplayFormat: "code" } : valor === "simbolo" ? { currencyDisplayFormat: "symbol" } : null;
    case "variaciones":
      return typeof valor === "boolean" ? { showVariations: String(valor) } : null;
    case "soloGastos":
      return typeof valor === "boolean" ? { expensesOnlyMode: String(valor) } : null;
    case "iconosDeColor":
      return typeof valor === "boolean" ? { colorfulIcons: String(valor) } : null;
    case "gruposEnSaldo":
      return typeof valor === "boolean" ? { includeGroupsInPanelTotal: String(valor) } : null;
    case "gruposEnEstadisticas":
      return typeof valor === "boolean" ? { includeGroupTransactionsInStats: String(valor) } : null;
    case "gruposEnRegistros":
      return typeof valor === "boolean" ? { includeGroupTransactionsInFeed: String(valor) } : null;
    case "primerDia":
      return valor === 1 || valor === 2 ? { firstWeekday: String(valor) } : null;
    case "diaDeCobro":
      return typeof valor === "number" && Number.isInteger(valor) && valor >= 1 && valor <= 31 ? { [PAY_CYCLE_KEYS.day]: String(valor) } : null;
    case "presupuestosPorCobro":
      return typeof valor === "boolean" ? { [PAY_CYCLE_KEYS.budgets]: String(valor) } : null;
    case "periodo": {
      const ciclo = CICLO_A_LA_APP[valor as TipoPeriodo];
      if (ciclo) return { [PAY_CYCLE_KEYS.defaultPeriod]: ciclo.ciclo, defaultPeriod: ciclo.parecido };
      const app = PERIODO_A_LA_APP[valor as TipoPeriodo];
      // El ciclo guardado se quita: con «Este mes» puesto en su clave, volvería a valer.
      return app ? { defaultPeriod: app, ...(actuales.cicloGuardado ? { [PAY_CYCLE_KEYS.defaultPeriod]: "" } : {}) } : null;
    }
    case "promedio":
      return valor === 0 || valor === 1 || valor === 2 ? { averageLineMode: String(valor) } : null;
    case "idiomaDeVoz":
      return (IDIOMAS_DE_VOZ as readonly unknown[]).includes(valor) ? { voiceLanguage: valor as IdiomaDeVoz } : null;
    case "ayudas":
      return typeof valor === "boolean" ? { showWidgetHints: String(valor) } : null;
    case "divisa":
      return typeof valor === "string" && /^[A-Z]{3}$/.test(valor) ? { defaultCurrencyCode: valor } : null;
  }
}

/** El interruptor de la Gota → la clave de la app: el general y los de cada sitio. */
export function textoDeLaGota(sitio: keyof SitiosDeLaGota, valor: boolean): Record<string, string> {
  const clave = { visible: "mascotaVisible", vacios: "mascotaEnVacios", presupuestos: "mascotaEnPresupuestos", grupos: "mascotaEnGrupos" }[sitio];
  return { [clave]: String(valor) };
}

/** Un ajuste de avisos con el texto que lee la app (`AvisosEnLaCuenta`). Las horas van juntas, en minutos del día. */
export function textoDelAviso(cambio: { silencio: Partial<AjustesDeAvisos["silencio"]> } | Partial<Omit<AjustesDeAvisos, "silencio">>, antes = actuales.avisos): Record<string, string> {
  if ("silencio" in cambio) {
    const { encendido, ...horas } = cambio.silencio;
    const { desde, hasta } = { ...antes.silencio, ...horas };
    return {
      ...(encendido === undefined ? {} : { "avisos24.silencio.encendido": String(encendido) }),
      ...(Object.keys(horas).length > 0 ? { "avisos24.silencio.horas": `${desde}-${hasta}` } : {}),
    };
  }
  const CLAVE = { general: "avisos24.general", gastosPorRevisar: "avisos24.gastosPorRevisar", tarjeta: "avisos24.tarjeta", deudas: "groupSettlementRemindersEnabled", prestamos: "avisos24.prestamos", inteligentes: "avisos24.presupuestoInteligente" } as const;
  return Object.fromEntries(Object.entries(cambio).map(([k, v]) => [CLAVE[k as keyof typeof CLAVE], String(v)]));
}

/** Una parte del Resumen de Estadísticas, con la clave de la app (`insightsShow…`). */
export function textoDelResumen(parte: keyof LoQueEnsenaElResumen, ver: boolean): Record<string, string> {
  const clave = { cifras: "insightsShowQuickStats", pagos: "insightsShowPendingPayments", suscripciones: "insightsShowSubscriptions", presupuestos: "insightsShowBudgetsAtRisk", necesidad: "insightsShowNature", observaciones: "insightsShowTexts" }[parte];
  return { [clave]: String(ver) };
}

/** En qué idioma se manda la voz: el elegido en Ajustes o, con «Idioma de la app», el de la página. */
export function idiomaDeVoz(p: Preferencias = actuales): string {
  return p.idiomaDeVoz === "system" ? lang() : p.idiomaDeVoz;
}

/** Lo que edita la hoja «Editar perfil». */
export interface EdicionPerfil {
  nombre: string;
  tipo: Perfil["tipo"];
  simbolo: string;
  emoji: string | null;
  color: string | null;
  tarjeta: string | null;
}

/** El estilo como lo escribe la app (`ProfileStyleLogic.encode`): claves en orden y el de siempre como "". */
export function estiloDeLaApp(e: Pick<EdicionPerfil, "tipo" | "emoji" | "color" | "tarjeta">): string {
  const k = e.tipo === "emoji" ? "emoji" : e.tipo === "iniciales" ? "initials" : "symbol";
  if (k === "symbol" && !e.emoji && !e.color && !e.tarjeta) return "";
  const o: Record<string, string> = {};
  if (e.color) o.a = e.color.toUpperCase();
  if (e.emoji) o.e = e.emoji;
  o.k = k;
  if (e.tarjeta) o.t = e.tarjeta;
  return JSON.stringify(o);
}

/** Lo escrito en el nombre, hasta el máximo de la app: las letras de más no entran. */
export const nombreHasta30 = (s: string): string => (letras(s) > NOMBRE_MAX ? recortar(s, NOMBRE_MAX) : s);

/** Las preferencias del perfil que se guardan. Un nombre vacío queda como en la app: el de serie, «Usuario» (`deSerie`). */
export function textosDelPerfil(e: EdicionPerfil, deSerie: string): Record<string, string> {
  const nombre = e.nombre.replace(/\p{Cc}/gu, " ").replace(/\s+/g, " ").trim();
  return {
    userName: nombreHasta30(nombre).trim() || deSerie,
    userProfileIcon: e.simbolo || PERFIL_DE_FABRICA.simbolo,
    userProfileStyle: estiloDeLaApp(e),
  };
}

// ─── Lo que ofrece «Editar perfil» (`ProfileStyleLogic` de la app) ─────────────────────────────────────────────────

/** Los 36 símbolos del selector de la app, en su orden (`ProfileStyleLogic.symbols`; los compara la prueba). */
export const PERFIL_SIMBOLOS = [
  "person.fill", "face.smiling.fill", "star.fill", "heart.fill", "bolt.fill", "crown.fill", "leaf.fill", "flame.fill",
  "moon.fill", "sun.max.fill", "cloud.fill", "drop.fill", "pawprint.fill", "cat.fill", "dog.fill", "bird.fill",
  "fish.fill", "tortoise.fill", "airplane", "car.fill", "bicycle", "figure.run", "dumbbell.fill",
  "gamecontroller.fill", "music.note", "paintpalette.fill", "camera.fill", "book.fill", "graduationcap.fill",
  "briefcase.fill", "cup.and.saucer.fill", "fork.knife", "mountain.2.fill", "globe.americas.fill", "sparkles",
  "gift.fill",
] as const;

/** Los emojis del selector de la app, en su orden. */
export const PERFIL_EMOJIS = [
  "😀", "😎", "🤓", "🥳", "😇", "🤠", "🐶", "🐱", "🦊", "🐼", "🐨", "🦁", "🐸", "🐙", "🦄", "🐝", "🌵", "🌻",
  "🍀", "🌈", "🔥", "⚡️", "🌙", "⭐️", "🍕", "🥑", "☕️", "🎧", "🎮", "⚽️", "🚀", "💎", "🏝️", "🎨", "📚", "💰",
] as const;

/** Los colores del avatar (`CardTemplateCatalog.swatches`). */
export const PERFIL_COLORES = [
  "#FF0080", "#D62246", "#FF7F11", "#4CB963", "#6366F1", "#1B065E", "#0F172A",
  "#0EA5E9", "#10B981", "#F59E0B", "#8B5CF6", "#EC4899", "#64748B", "#B45309",
] as const;

/** La edición de partida del perfil, con el nombre de la app o, si no hay, el de la sesión. */
export function edicionDelPerfil(perfil: Perfil, nombreDeLaSesion: string | null | undefined): EdicionPerfil {
  return {
    // El de serie («Usuario») no se escribe en el campo, como en la app: sale vacío.
    nombre: nombreHasta30(esDeSerie(perfil.nombre) ? "" : (perfil.nombre ?? nombreDeLaSesion ?? "")),
    tipo: perfil.tipo,
    simbolo: perfil.simbolo || PERFIL_DE_FABRICA.simbolo,
    emoji: perfil.emoji,
    color: perfil.color,
    tarjeta: perfil.tarjeta,
  };
}

/** La edición como un `Perfil`, para pintar la vista previa con las mismas funciones que la tarjeta y el avatar. */
export function perfilDeEdicion(e: EdicionPerfil): Perfil {
  const nombre = e.nombre.trim();
  return { simbolo: e.simbolo, tipo: e.tipo, emoji: e.emoji, color: e.color, tarjeta: e.tarjeta, nombre: nombre || null };
}

/**
 * Guarda en la nube y vuelve a leer `/api/preferencias`: la web cambia al momento con lo que de verdad quedó (si el
 * iPhone escribió algo más nuevo en medio, gana el suyo, como en la app). Lanza el error de la escritura. Sin cambios, nada.
 */
export async function guardarYRecargar(cambios: Record<string, string>): Promise<void> {
  if (Object.keys(cambios).length === 0) return;
  const { sin_guardar } = await guardarPreferencias(cambios);
  try {
    fijarPreferencias(await getJson<Preferencias>("/api/preferencias"));
  } catch {
    // Se guardó; la lectura vuelve con el siguiente refresco.
  }
  // Una base sin web9_02, web9_06 o web9_15 aún no admite esas claves: lo demás quedó guardado y la hoja lo dice.
  if (sin_guardar?.length) throw new ApiError(409, { error: "escritura_apagada" });
}
