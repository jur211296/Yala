/**
 * Cómo tiene configurada la persona su app (lote 11 de la auditoría del 16-dic-2026): lo que la app ya sube a la nube
 * (`PrefSyncKey`, tabla `user_preferences`, filas `{key, value}` en texto) y la web respeta en solo lectura.
 *
 * El texto de cada valor es el de `PrefValueCodec`: «true»/«false», un entero en texto o el texto tal cual. Lo que no se
 * entiende cae al valor de fábrica de la app (`AppPreferences`), y sin ninguna fila la web se ve como siempre. Si falta la
 * tabla o el permiso, la ruta contesta igual, con los valores de fábrica: nada de la web depende de que esto llegue.
 *
 * `leerPreferencias` es pura: la usan la ruta y las pruebas.
 */
import type { PreferenceRow } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import type { TipoPeriodo } from "./periodos";

/** Las claves que se leen. Las del Panel guardan una lista separada por comas, y «""» también es un valor. */
const CLAVES = [
  "decimalPlaces",
  "currencyDisplayFormat",
  "showVariations",
  "defaultPeriod",
  "firstWeekday",
  "expensesOnlyMode",
  "colorfulIcons",
  "panelSectionsHidden",
  "panelSectionsOrder",
  "panelPlanificacionOrder",
  "panelPlanificacionHidden",
  "panelDistribucionOrder",
  "panelDistribucionHidden",
  "secondaryCurrencies",
  "userProfileIcon",
  "userProfileStyle",
  "userName",
] as const;

/** Las secciones del Panel de la app (`PanelSectionKind`): las dos primeras van siempre arriba; el resto se ordena. */
export const SECCIONES_FIJAS = ["accounts", "health"] as const;
export const SECCIONES_ORDENABLES = ["tendencias", "distribucion", "planificacion", "latestRecords", "tools"] as const;

export interface ListaDelPanel {
  orden: string[];
  ocultos: string[];
}

export interface PreferenciasDelPanel {
  /** Las secciones ocultas (`PanelSectionKind`). */
  ocultas: string[];
  /** El orden de las ordenables; vacío = el de la app. */
  orden: string[];
  /** Los widgets de Planificación (`scheduledPayments`, `budgets`). */
  planificacion: ListaDelPanel;
  distribucion: ListaDelPanel;
}

export type TipoAvatar = "simbolo" | "emoji" | "iniciales";

export interface Perfil {
  /** El SF Symbol elegido; «person.fill» si no hay. */
  simbolo: string;
  tipo: TipoAvatar;
  emoji: string | null;
  /** El color del avatar (#RRGGBB) o `null`: el de siempre. */
  color: string | null;
  /** La plantilla de la tarjeta de perfil; `null` = «Tu color». */
  tarjeta: string | null;
  /** El nombre guardado en la app; `null` si no hay. */
  nombre: string | null;
}

export interface Preferencias {
  decimales: 0 | 1 | 2;
  formato: "simbolo" | "codigo";
  variaciones: boolean;
  /** El período con que abren Registros y Estadísticas; `null` = el mes. */
  periodo: TipoPeriodo | null;
  /** 1 = domingo, 2 = lunes (`FirstWeekday`). */
  primerDia: 1 | 2;
  soloGastos: boolean;
  iconosDeColor: boolean;
  /** `null`: la app no guardó nada del Panel, y la web lo pinta como siempre. */
  panel: PreferenciasDelPanel | null;
  divisasSecundarias: string[];
  perfil: Perfil;
  /** Hay al menos una preferencia guardada. */
  guardadas: boolean;
  /** No se pudo leer: son los valores de fábrica. */
  incompleto: boolean;
}

/** Las plantillas de `CardTemplateCatalog`: una que no esté (de otra versión) se lee como «Tu color». */
export const PLANTILLAS = [
  "aurora", "forest", "ocean", "sunset", "raspberry", "gold", "silver", "graphite", "roseGold", "bronze", "snow", "sand",
  "mist", "ink", "midnight", "obsidian", "charcoal", "borealis", "lavender", "mint", "peach", "sky", "neon", "terrain",
  "mosaic", "polkadot",
] as const;

const PERIODO_DE_LA_APP: Record<string, TipoPeriodo> = {
  thisWeek: "semana",
  last7Days: "7dias",
  last30Days: "30dias",
  thisMonth: "mes",
  lastMonth: "pasado",
  thisYear: "anio",
  lastYear: "anio_pasado",
  allTime: "todo",
};

export const PERFIL_DE_FABRICA: Perfil = { simbolo: "person.fill", tipo: "simbolo", emoji: null, color: null, tarjeta: null, nombre: null };

export const PREFERENCIAS_DE_FABRICA: Preferencias = {
  decimales: 2,
  formato: "simbolo",
  variaciones: true,
  periodo: null,
  primerDia: 2,
  soloGastos: false,
  iconosDeColor: true,
  panel: null,
  divisasSecundarias: [],
  perfil: PERFIL_DE_FABRICA,
  guardadas: false,
  incompleto: false,
};

const lista = (v: string | undefined): string[] =>
  (v ?? "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);

const bool = (v: string | undefined, porDefecto: boolean): boolean => (v === "true" ? true : v === "false" ? false : porDefecto);

const color = (v: unknown): string | null => (typeof v === "string" && /^#[0-9a-fA-F]{6}$/.test(v) ? v.toUpperCase() : null);

/** El primer carácter visible si es un emoji (con sus modificadores); letras, cifras o nada dan `null`. */
export function emojiSeguro(v: unknown): string | null {
  if (typeof v !== "string") return null;
  const t = v.trim();
  if (!t) return null;
  const primero = [...new Intl.Segmenter(undefined, { granularity: "grapheme" }).segment(t)][0]?.segment ?? "";
  return /\p{Extended_Pictographic}|\p{Regional_Indicator}/u.test(primero) ? primero : null;
}

function perfilDe(m: Map<string, string>): Perfil {
  const simbolo = (m.get("userProfileIcon") ?? "").trim() || PERFIL_DE_FABRICA.simbolo;
  const nombre = (m.get("userName") ?? "").trim() || null;
  const base: Perfil = { ...PERFIL_DE_FABRICA, simbolo, nombre };
  const crudo = m.get("userProfileStyle") ?? "";
  if (!crudo) return base;
  let s: Record<string, unknown>;
  try {
    const leido: unknown = JSON.parse(crudo);
    if (!leido || typeof leido !== "object") return base;
    s = leido as Record<string, unknown>;
  } catch {
    return base;
  }
  const tipo: TipoAvatar = s.k === "emoji" ? "emoji" : s.k === "initials" ? "iniciales" : "simbolo";
  const t = typeof s.t === "string" && (PLANTILLAS as readonly string[]).includes(s.t) ? s.t : null;
  return { ...base, tipo, emoji: emojiSeguro(s.e), color: color(s.a), tarjeta: t };
}

/** Las filas de `user_preferences` → lo que la web respeta. Sin filas, los valores de fábrica. */
export function leerPreferencias(filas: PreferenceRow[]): Preferencias {
  const m = new Map<string, string>();
  for (const f of filas) if (typeof f.key === "string" && typeof f.value === "string") m.set(f.key, f.value);
  if (m.size === 0) return PREFERENCIAS_DE_FABRICA;

  const d = Number(m.get("decimalPlaces"));
  const decimales: 0 | 1 | 2 = d === 0 || d === 1 || d === 2 ? d : 2;
  const p = Number(m.get("firstWeekday"));
  const clavesDelPanel = ["panelSectionsHidden", "panelSectionsOrder", "panelPlanificacionOrder", "panelPlanificacionHidden", "panelDistribucionOrder", "panelDistribucionHidden"];
  const panel: PreferenciasDelPanel | null = clavesDelPanel.some((k) => m.has(k))
    ? {
        ocultas: lista(m.get("panelSectionsHidden")),
        orden: lista(m.get("panelSectionsOrder")),
        planificacion: { orden: lista(m.get("panelPlanificacionOrder")), ocultos: lista(m.get("panelPlanificacionHidden")) },
        distribucion: { orden: lista(m.get("panelDistribucionOrder")), ocultos: lista(m.get("panelDistribucionHidden")) },
      }
    : null;

  return {
    decimales,
    formato: m.get("currencyDisplayFormat") === "code" ? "codigo" : "simbolo",
    variaciones: bool(m.get("showVariations"), true),
    periodo: PERIODO_DE_LA_APP[m.get("defaultPeriod") ?? ""] ?? null,
    primerDia: p === 1 ? 1 : 2,
    soloGastos: bool(m.get("expensesOnlyMode"), false),
    iconosDeColor: bool(m.get("colorfulIcons"), true),
    panel,
    divisasSecundarias: lista(m.get("secondaryCurrencies"))
      .map((c) => c.toUpperCase())
      .filter((c) => /^[A-Z]{3}$/.test(c)),
    perfil: perfilDe(m),
    guardadas: true,
    incompleto: false,
  };
}

/** `/api/preferencias`. Si la lectura falla, los valores de fábrica con `incompleto`: el resto de la web carga igual. */
export async function preferencias(ctx: ToolContext): Promise<Preferencias> {
  try {
    const { rows } = await ctx.reader.all<PreferenceRow>("user_preferences", [
      ["select", "key,value"],
      ["key", `in.(${CLAVES.join(",")})`],
      ["order", "key.asc"],
    ]);
    return leerPreferencias(rows);
  } catch {
    return { ...PREFERENCIAS_DE_FABRICA, incompleto: true };
  }
}
