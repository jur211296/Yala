/**
 * Cómo tiene configurada la persona su app, en la web (lote 11 de la auditoría del 16-dic-2026). `Shell` pide
 * `/api/preferencias` antes de pintar el contenido y lo deja aquí con `fijarPreferencias`; `format.ts`, el Panel,
 * Registros, Estadísticas y Ajustes lo leen con `prefs()`. Sin respuesta, los valores de fábrica: la web de siempre.
 *
 * Solo funciones puras y un almacén de módulo: las pruebas lo usan sin navegador.
 */
import {
  PERFIL_DE_FABRICA,
  PREFERENCIAS_DE_FABRICA,
  SECCIONES_ORDENABLES,
  type Perfil,
  type Preferencias,
} from "../../worker/lecturas/preferencias";
import type { Periodo } from "../../worker/lecturas/periodos";
import { locale } from "../i18n";

export type { Perfil, Preferencias };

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
    perfil: { ...PERFIL_DE_FABRICA, ...(p.perfil ?? {}) },
    divisasSecundarias: Array.isArray(p.divisasSecundarias) ? p.divisasSecundarias : [],
  };
}

// ─── El Panel ──────────────────────────────────────────────────────────────────────────────────────────────────────

/** Las secciones del Panel que tiene la web, con su nombre en la app (`PanelSectionKind`). */
export type SeccionWeb = "latestRecords" | "distribucion" | "planificacion";
export type WidgetPlanificacion = "scheduledPayments" | "budgets";

export interface SeccionesDelPanel {
  /** «Tus finanzas» (las cuentas). */
  cuentas: boolean;
  /** Las secciones visibles, en el orden de la app. */
  orden: SeccionWeb[];
  /** Las tarjetas de Planificación visibles, en su orden. */
  planificacion: WidgetPlanificacion[];
  /** Hay preferencias del Panel: la web sigue el orden de la app y no el suyo de siempre. */
  ordenada: boolean;
}

const WEB: readonly string[] = ["latestRecords", "distribucion", "planificacion"];
const PLANIFICACION: readonly WidgetPlanificacion[] = ["scheduledPayments", "budgets"];

/** El orden guardado y, detrás, lo que falte en el orden de fábrica (`PanelSectionsOrderLogic` de la app). */
function completar<T extends string>(guardado: string[], todos: readonly T[]): T[] {
  const vistos = guardado.filter((k, i): k is T => (todos as readonly string[]).includes(k) && guardado.indexOf(k) === i);
  return [...vistos, ...todos.filter((k) => !vistos.includes(k))];
}

export function seccionesDelPanel(p: Preferencias = actuales): SeccionesDelPanel {
  if (!p.panel) return { cuentas: true, orden: ["latestRecords", "distribucion", "planificacion"], planificacion: [...PLANIFICACION], ordenada: false };
  const ocultas = new Set(p.panel.ocultas);
  const tarjetas = completar(p.panel.planificacion.orden, PLANIFICACION).filter((w) => !p.panel!.planificacion.ocultos.includes(w));
  const orden = completar(p.panel.orden, SECCIONES_ORDENABLES).filter(
    (s): s is SeccionWeb => WEB.includes(s) && !ocultas.has(s) && (s !== "planificacion" || tarjetas.length > 0),
  );
  return { cuentas: !ocultas.has("accounts"), orden, planificacion: tarjetas, ordenada: true };
}

/** El período con que abren Registros y Estadísticas cuando la dirección no trae otro. */
export function periodoInicial(p: Preferencias = actuales): Periodo {
  return { tipo: p.periodo ?? "mes" };
}


/**
 * El nombre del mes como va en medio de una frase («Gastos de diciembre»). `Intl` da la forma independiente, que en español
 * sale con mayúscula: en los idiomas que escriben los meses en minúscula se baja; en alemán, inglés, japonés o chino se
 * queda como viene (`PanelHeroFigureLogic.monthName` de la app).
 */
export function mesEnFrase(d: Date): string {
  const mes = new Intl.DateTimeFormat(locale(), { month: "long" }).format(d);
  return /^(es|pt|fr|it|nl|pl)/.test(locale()) ? mes.toLocaleLowerCase(locale()) : mes;
}

// ─── El perfil ─────────────────────────────────────────────────────────────────────────────────────────────────────

/** Los nombres de serie: con ellos no hay iniciales (`ProfileStyleLogic.initials`). */
const NOMBRES_DE_SERIE = new Set(["usuario", "user", "usuário", "utilisateur", "benutzer", "utente", "gebruiker", "użytkownik", "ユーザー", "用户"]);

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

/** Un tono más oscuro del mismo color: el segundo del degradado de «Tu color» (#6366F1 → #3730A3 en la app). */
function oscurecer(hex: string, f = 0.56): string {
  return `#${rgb(hex)
    .map((c) => Math.round(c * f).toString(16).padStart(2, "0"))
    .join("")
    .toUpperCase()}`;
}

/** Los colores de cada plantilla de `CardTemplateCatalog`. Los patrones y acabados de la app no se dibujan. */
const PLANTILLAS: Record<string, string[]> = {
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
  const colores = (perfil.tarjeta && PLANTILLAS[perfil.tarjeta]) || [perfil.color ?? COLOR_DE_FABRICA, oscurecer(perfil.color ?? COLOR_DE_FABRICA)];
  // El texto se mide contra el color medio del degradado, que es lo que queda detrás del nombre.
  const medio = colores[Math.floor((colores.length - 1) / 2)]!;
  return { fondo: `linear-gradient(135deg, ${colores.join(", ")})`, texto: textoSobre(medio) };
}

/**
 * Las reglas de estilo que cambian con las preferencias y no tienen sitio en un componente del lote: el selector de lado
 * de Distribución en «Solo gastos», las variaciones apagadas y el orden del Panel en el celular. `Shell` las pinta.
 */
export function estiloDePreferencias(p: Preferencias = actuales): string {
  const reglas: string[] = [];
  if (p.soloGastos) reglas.push(".est-lados{display:none}");
  if (!p.variaciones) reglas.push(".var{display:none}");
  // En una sola columna, «Distribución» y «Planificación» salen de su columna para ordenarse con «Últimos registros».
  // `--orden` lo pone el Panel en cada sección; en escritorio no se usa y las columnas quedan como siempre.
  reglas.push("@media (max-width:960px){.panel-grid.ordenada>.panel-lado{display:contents}.panel-grid.ordenada section{order:var(--orden)}}");
  return reglas.join("\n");
}
