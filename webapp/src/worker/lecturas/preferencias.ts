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
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { PAY_CYCLE_KEYS, payDay } from "../../../../shared-core/src/logic/payCycle";
import type { PreferenceRow } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import { letras } from "../../client/app/letras";
import type { TipoPeriodo } from "./periodos";

/** Las claves que se leen. Las del Panel guardan una lista separada por comas, y «""» también es un valor. */
const CLAVES = [
  "defaultCurrencyCode",
  "decimalPlaces",
  "currencyDisplayFormat",
  "showVariations",
  "defaultPeriod",
  "firstWeekday",
  "expensesOnlyMode",
  "colorfulIcons",
  "panelSectionsHidden",
  "panelSectionsOrder",
  "panelTendenciasOrder",
  "panelTendenciasHidden",
  "panelPlanificacionOrder",
  "panelPlanificacionHidden",
  "panelDistribucionOrder",
  "panelDistribucionHidden",
  "cifraGrande.elegida",
  "secondaryCurrencies",
  "userProfileIcon",
  "userProfileStyle",
  "userName",
  "includeGroupsInPanelTotal",
  "includeGroupTransactionsInStats",
  "includeGroupTransactionsInFeed",
  PAY_CYCLE_KEYS.day,
  PAY_CYCLE_KEYS.defaultPeriod,
  PAY_CYCLE_KEYS.budgets,
  "budgetAlertsEnabled",
  "insightsShowQuickStats",
  "insightsShowPendingPayments",
  "insightsShowSubscriptions",
  "insightsShowBudgetsAtRisk",
  "insightsShowNature",
  "insightsShowTexts",
  "avisos24.general",
  "avisos24.silencio.encendido",
  "avisos24.silencio.horas",
  "avisos24.gastosPorRevisar",
  "avisos24.tarjeta",
  "avisos24.prestamos",
  "avisos24.presupuestoInteligente",
  "groupSettlementRemindersEnabled",
  "averageLineMode",
  "voiceLanguage",
  "showWidgetHints",
  "mascotaVisible",
  "mascotaEnVacios",
  "mascotaEnPresupuestos",
  "mascotaEnGrupos",
  "temaDeLaApp",
] as const;

/** Los temas que se pueden ver en la web (`tema.ts`). «sistema»: claro u oscuro, el del aparato. */
export const TEMAS = ["sistema", "claro", "oscuro", "liquid", "indigo", "rosa", "teal", "minimalista", "traslucido", "traslucido-rosa", "traslucido-teal"] as const;
export type Tema = (typeof TEMAS)[number];

/** El tema elegido en el iPhone, con el nombre que él sube (`TemaEnLaCuenta` en la app). La web lo sigue y no lo cambia. */
export const TEMA_DE_LA_APP: Readonly<Record<string, Tema>> = {
  system: "sistema",
  light: "claro",
  dark: "oscuro",
  liquidGlass: "liquid",
  indigo: "indigo",
  rosa: "rosa",
  teal: "teal",
  minimalist: "minimalista",
  "translucent.indigo": "traslucido",
  "translucent.rosa": "traslucido-rosa",
  "translucent.teal": "traslucido-teal",
};

/** «Idioma de voz» (`VoiceLanguage` en la app). «system» es «Idioma de la app»: aquí, el de la página. */
export const IDIOMAS_DE_VOZ = ["system", "es", "en", "pt", "fr", "de", "it", "nl", "pl", "ja", "zh"] as const;
export type IdiomaDeVoz = (typeof IDIOMAS_DE_VOZ)[number];

/** Dónde aparece la Gota (los cuatro interruptores de «Mascota» en la app). `visible` es la maestra. */
export interface SitiosDeLaGota {
  visible: boolean;
  vacios: boolean;
  presupuestos: boolean;
  grupos: boolean;
}

/** Las secciones del Panel de la app (`PanelSectionKind`): las dos primeras van siempre arriba; el resto se ordena. */
export const SECCIONES_FIJAS = ["accounts", "health"] as const;
export const SECCIONES_ORDENABLES = ["tendencias", "distribucion", "planificacion", "latestRecords", "tools"] as const;

/**
 * Las tarjetas de Tendencias y de Planificación por el nombre con que las guarda el iPhone (el `rawValue` de `WidgetType`), en
 * el orden en que la app añade las que falten de una lista guardada (el de declaración). La app ignora cualquier otro nombre.
 */
export const TARJETAS_TENDENCIAS = ["tendencia_saldo", "flujo_efectivo", "gasto_por_dia"] as const;
export const TARJETAS_PLANIFICACION = ["presupuestos", "pagos_planificados"] as const;
export type WidgetTendencias = (typeof TARJETAS_TENDENCIAS)[number];
export type WidgetPlanificacion = (typeof TARJETAS_PLANIFICACION)[number];

/** Los de Distribución, por su `rawValue`, en el orden de fábrica de la sección (`PanelDefaults.section(.distribucion)`). */
export const WIDGETS_DISTRIBUCION = ["categorias_torta", "subcategorias_torta", "gastos_por_naturaleza", "gasto_del_mes", "categorias_principales", "subcategorias_principales", "distribucion_por_etiquetas"] as const;
export type WidgetDistribucion = (typeof WIDGETS_DISTRIBUCION)[number];
/** El nombre de cada uno en Swift: una lista vieja se pudo guardar así. */
const NOMBRE_EN_SWIFT: Readonly<Record<string, WidgetDistribucion>> = {
  categoriesPie: "categorias_torta",
  topSpending: "categorias_principales",
  subcategoriesPie: "subcategorias_torta",
  topSubcategories: "subcategorias_principales",
  expensesByNeed: "gastos_por_naturaleza",
  gastoDelMes: "gasto_del_mes",
  tagsPie: "distribucion_por_etiquetas",
};

/** Las cifras que se pueden ver en grande, por su `rawValue` en la app (`CifraGrande`). */
export const CIFRAS = ["saldo", "dinero", "queda"] as const;
export type CifraGrande = (typeof CIFRAS)[number];

/** Lo que la web guardó hasta la 2.4 con el nombre del caso de Swift y no con el del iPhone, que no lo reconocía. Solo se lee. */
const NOMBRE_VIEJO: Readonly<Record<string, WidgetPlanificacion>> = { scheduledPayments: "pagos_planificados", budgets: "presupuestos" };

/** El Panel con el que nace la app (`PanelDefaults`): la gráfica de Tendencias sola y «Herramientas» apagada. */
export const PANEL_DE_FABRICA = {
  tendencias: { orden: ["tendencia_saldo", "gasto_por_dia", "flujo_efectivo"], ocultos: ["gasto_por_dia", "flujo_efectivo"] },
  planificacion: { orden: ["pagos_planificados", "presupuestos"], ocultos: [] },
} as const;

export interface ListaDelPanel {
  orden: string[];
  ocultos: string[];
}

export interface PreferenciasDelPanel {
  /** Las secciones ocultas (`PanelSectionKind`). */
  ocultas: string[];
  /** El orden de las ordenables; vacío = el de la app. */
  orden: string[];
  /** Las tarjetas de Tendencias (`TARJETAS_TENDENCIAS`). */
  tendencias: ListaDelPanel;
  /** Las de Planificación (`TARJETAS_PLANIFICACION`), con los nombres viejos de la web ya traducidos. */
  planificacion: ListaDelPanel;
  /** Planificación está guardada con los nombres viejos: el siguiente guardado los corrige aunque no se toque nada suyo. */
  nombresViejos: boolean;
  distribucion: ListaDelPanel;
}

/** Qué enseña el Resumen de Estadísticas (Ajustes › «Personalizar resumen» del iPhone, y desde YAL-884 también aquí). */
export interface LoQueEnsenaElResumen {
  /** Tus cifras, los gastos hormiga y lo que más pesa. «Te queda» se queda: en la app es la cifra de arriba. */
  cifras: boolean;
  /** En «Para decidir hoy»: lo que falta pagar sin contar suscripciones, las suscripciones y los presupuestos. */
  pagos: boolean;
  suscripciones: boolean;
  presupuestos: boolean;
  /** La barra de necesidad. */
  necesidad: boolean;
  observaciones: boolean;
}

/**
 * Los avisos que no son una alerta con su hora (`Ajustes24` de la app, YAL-884). «Presupuesto superado» es `alertasDePresupuesto`; pagos,
 * grupos y «Si hoy no anotaste nada» son alertas (`lecturas/alertas.ts`).
 */
export interface AjustesDeAvisos {
  /** «Avisos de Yala»: apagado, no suena nada. */
  general: boolean;
  silencio: { encendido: boolean; /** Minutos desde medianoche. */ desde: number; hasta: number };
  gastosPorRevisar: boolean;
  tarjeta: boolean;
  deudas: boolean;
  prestamos: boolean;
  inteligentes: boolean;
}

/** «1320-420»: de 22:00 a 7:00 (`AvisosEnLaCuenta.horas`). `null` si no son dos minutos del día. */
export function horasDeSilencio(v: string | undefined): { desde: number; hasta: number } | null {
  const m = /^(\d{1,4})-(\d{1,4})$/.exec(v ?? "");
  const [desde, hasta] = [Number(m?.[1]), Number(m?.[2])];
  return m && desde < 1440 && hasta < 1440 ? { desde, hasta } : null;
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
  /** El día en que te pagan, de 1 a 31 (`CicloDeCobroLogic.savedDay`); `null` si no se ha elegido. */
  diaDeCobro: number | null;
  /** Hay un ciclo guardado como período predeterminado, valga o no: al elegir otro período, hay que quitarlo. */
  cicloGuardado: boolean;
  /** Presupuestos enseña los mensuales por «Mi mes» (`CicloDeCobroStore.budgetsUsePayCycle`). */
  presupuestosPorCobro: boolean;
  /** «Presupuesto superado» en Notificaciones: sin ella, el iPhone no manda ninguna. La escribe `/api/presupuestos/alertas`. */
  alertasDePresupuesto: boolean;
  /** 1 = domingo, 2 = lunes (`FirstWeekday`). */
  primerDia: 1 | 2;
  soloGastos: boolean;
  /** Qué cifra se ve en grande en el Panel, Estadísticas y Registros (`CifraGrandeStore`). De fábrica, el saldo. */
  cifra: CifraGrande;
  iconosDeColor: boolean;
  /**
   * Los tres de «Visibilidad» en los ajustes de Compartido de la app: si las cuentas de grupos suman en tu saldo, si sus
   * registros cuentan en Panel y Estadísticas, y si salen en Registros. Las lecturas los aplican en `compartido.ts`.
   */
  gruposEnSaldo: boolean;
  gruposEnEstadisticas: boolean;
  gruposEnRegistros: boolean;
  resumen: LoQueEnsenaElResumen;
  avisos: AjustesDeAvisos;
  /** «Línea de promedio en las gráficas» (`averageLineMode`): ninguna, una o por tramos. */
  promedio: 0 | 1 | 2;
  idiomaDeVoz: IdiomaDeVoz;
  /** «Textos de ayuda» (`showWidgetHints`): los «?» de las gráficas. */
  ayudas: boolean;
  gota: SitiosDeLaGota;
  /** El tema del iPhone; `null` si no eligió ninguno o su versión todavía no lo sube. */
  temaDeLaApp: Tema | null;
  /** `null`: la app no guardó nada del Panel, y la web lo pinta como siempre. */
  panel: PreferenciasDelPanel | null;
  divisasSecundarias: string[];
  /** La moneda principal de la app (`defaultCurrencyCode`); `null` si no hay o no es de la lista de la app. */
  divisa: string | null;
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

export const PERIODO_DE_LA_APP: Record<string, TipoPeriodo> = {
  thisWeek: "semana",
  last7Days: "7dias",
  last30Days: "30dias",
  thisMonth: "mes",
  lastMonth: "pasado",
  thisYear: "anio",
  lastYear: "anio_pasado",
  allTime: "todo",
};

/**
 * «Mi mes» como período predeterminado, sin romper una versión que no lo conoce (`DefaultPeriodStorage` en la app): en
 * `defaultPeriod` va el período de calendario parecido y el ciclo, en su clave, que solo vale mientras las dos coincidan.
 */
export const CICLO_DE_LA_APP: Record<string, { web: TipoPeriodo; parecido: string }> = {
  payCycle: { web: "cobro", parecido: "thisMonth" },
  lastPayCycle: { web: "cobro_pasado", parecido: "lastMonth" },
};

function periodoGuardado(m: Map<string, string>): TipoPeriodo | null {
  const clave = m.get("defaultPeriod") ?? "";
  const ciclo = CICLO_DE_LA_APP[m.get(PAY_CYCLE_KEYS.defaultPeriod) ?? ""];
  if (ciclo && ciclo.parecido === clave && payDay(m.get(PAY_CYCLE_KEYS.day)) !== null) return ciclo.web;
  return PERIODO_DE_LA_APP[clave] ?? null;
}

export const PERFIL_DE_FABRICA: Perfil = { simbolo: "person.fill", tipo: "simbolo", emoji: null, color: null, tarjeta: null, nombre: null };

export const PREFERENCIAS_DE_FABRICA: Preferencias = {
  decimales: 2,
  formato: "simbolo",
  variaciones: true,
  periodo: null,
  diaDeCobro: null,
  cicloGuardado: false,
  presupuestosPorCobro: false,
  alertasDePresupuesto: false,
  primerDia: 2,
  soloGastos: false,
  cifra: "saldo",
  iconosDeColor: true,
  gruposEnSaldo: true,
  gruposEnEstadisticas: true,
  gruposEnRegistros: true,
  resumen: { cifras: true, pagos: true, suscripciones: true, presupuestos: true, necesidad: true, observaciones: true },
  avisos: { general: true, silencio: { encendido: true, desde: 22 * 60, hasta: 7 * 60 }, gastosPorRevisar: true, tarjeta: true, deudas: false, prestamos: true, inteligentes: false },
  promedio: 1,
  idiomaDeVoz: "system",
  ayudas: true,
  gota: { visible: true, vacios: true, presupuestos: true, grupos: true },
  temaDeLaApp: null,
  panel: null,
  divisasSecundarias: [],
  divisa: null,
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

const divisaConocida = (v: string | undefined): string | null =>
  v && Object.prototype.hasOwnProperty.call(STATIC_RATES_PER_USD, v) ? v : null;

/** Las filas de `user_preferences` → lo que la web respeta. Sin filas, los valores de fábrica. */
export function leerPreferencias(filas: PreferenceRow[]): Preferencias {
  const m = new Map<string, string>();
  for (const f of filas) if (typeof f.key === "string" && typeof f.value === "string") m.set(f.key, f.value);
  if (m.size === 0) return PREFERENCIAS_DE_FABRICA;

  const d = Number(m.get("decimalPlaces"));
  const decimales: 0 | 1 | 2 = d === 0 || d === 1 || d === 2 ? d : 2;
  const p = Number(m.get("firstWeekday"));
  const clavesDelPanel = ["panelSectionsHidden", "panelSectionsOrder", "panelTendenciasOrder", "panelTendenciasHidden", "panelPlanificacionOrder", "panelPlanificacionHidden", "panelDistribucionOrder", "panelDistribucionHidden"];
  const plan = [lista(m.get("panelPlanificacionOrder")), lista(m.get("panelPlanificacionHidden"))] as const;
  const delIPhone = (l: readonly string[]) => [...new Set(l.map((w) => NOMBRE_VIEJO[w] ?? w))];
  const porValor = (l: readonly string[]) => [...new Set(l.map((w) => NOMBRE_EN_SWIFT[w] ?? w))];
  const panel: PreferenciasDelPanel | null = clavesDelPanel.some((k) => m.has(k))
    ? {
        ocultas: lista(m.get("panelSectionsHidden")),
        orden: lista(m.get("panelSectionsOrder")),
        tendencias: { orden: lista(m.get("panelTendenciasOrder")), ocultos: lista(m.get("panelTendenciasHidden")) },
        planificacion: { orden: delIPhone(plan[0]), ocultos: delIPhone(plan[1]) },
        nombresViejos: plan.some((l) => l.some((w) => w in NOMBRE_VIEJO)),
        distribucion: { orden: porValor(lista(m.get("panelDistribucionOrder"))), ocultos: porValor(lista(m.get("panelDistribucionHidden"))) },
      }
    : null;

  return {
    decimales,
    formato: m.get("currencyDisplayFormat") === "code" ? "codigo" : "simbolo",
    variaciones: bool(m.get("showVariations"), true),
    periodo: periodoGuardado(m),
    diaDeCobro: payDay(m.get(PAY_CYCLE_KEYS.day)),
    cicloGuardado: (m.get(PAY_CYCLE_KEYS.defaultPeriod) ?? "") !== "",
    // Sin día elegido no hay ciclo que enseñar.
    alertasDePresupuesto: m.get("budgetAlertsEnabled") === "true",
    presupuestosPorCobro: m.get(PAY_CYCLE_KEYS.budgets) === "true" && payDay(m.get(PAY_CYCLE_KEYS.day)) !== null,
    primerDia: p === 1 ? 1 : 2,
    soloGastos: bool(m.get("expensesOnlyMode"), false),
    // Uno que esta versión no conoce, como en la app: la de fábrica.
    cifra: CIFRAS.find((c) => c === m.get("cifraGrande.elegida")) ?? "saldo",
    iconosDeColor: bool(m.get("colorfulIcons"), true),
    gruposEnSaldo: bool(m.get("includeGroupsInPanelTotal"), true),
    gruposEnEstadisticas: bool(m.get("includeGroupTransactionsInStats"), true),
    gruposEnRegistros: bool(m.get("includeGroupTransactionsInFeed"), true),
    // «Promedio por día de la semana» (`insightsShowWeekday`) no se lee: en la app tampoco cambia ya nada.
    resumen: {
      cifras: bool(m.get("insightsShowQuickStats"), true),
      pagos: bool(m.get("insightsShowPendingPayments"), true),
      suscripciones: bool(m.get("insightsShowSubscriptions"), true),
      presupuestos: bool(m.get("insightsShowBudgetsAtRisk"), true),
      necesidad: bool(m.get("insightsShowNature"), true),
      observaciones: bool(m.get("insightsShowTexts"), true),
    },
    avisos: {
      general: bool(m.get("avisos24.general"), true),
      silencio: { encendido: bool(m.get("avisos24.silencio.encendido"), true), ...(horasDeSilencio(m.get("avisos24.silencio.horas")) ?? { desde: 22 * 60, hasta: 7 * 60 }) },
      gastosPorRevisar: bool(m.get("avisos24.gastosPorRevisar"), true),
      tarjeta: bool(m.get("avisos24.tarjeta"), true),
      deudas: bool(m.get("groupSettlementRemindersEnabled"), false),
      prestamos: bool(m.get("avisos24.prestamos"), true),
      inteligentes: bool(m.get("avisos24.presupuestoInteligente"), false),
    },
    promedio: ({ "0": 0, "2": 2 } as const)[m.get("averageLineMode") ?? ""] ?? 1,
    idiomaDeVoz: IDIOMAS_DE_VOZ.find((v) => v === m.get("voiceLanguage")) ?? "system",
    ayudas: bool(m.get("showWidgetHints"), true),
    gota: {
      visible: bool(m.get("mascotaVisible"), true),
      vacios: bool(m.get("mascotaEnVacios"), true),
      presupuestos: bool(m.get("mascotaEnPresupuestos"), true),
      grupos: bool(m.get("mascotaEnGrupos"), true),
    },
    temaDeLaApp: Object.hasOwn(TEMA_DE_LA_APP, m.get("temaDeLaApp") ?? "") ? TEMA_DE_LA_APP[m.get("temaDeLaApp")!]! : null,
    panel,
    divisasSecundarias: lista(m.get("secondaryCurrencies"))
      .map((c) => c.toUpperCase())
      .filter((c) => /^[A-Z]{3}$/.test(c)),
    divisa: divisaConocida(m.get("defaultCurrencyCode")),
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

// ─── Guardar (paridad 7/9) ─────────────────────────────────────────────────────────────────────────────────────────

/**
 * Las claves que la web puede escribir: la misma lista blanca que `web_pref_keys()` de
 * `webapp/supabase/web9_15_mi_mes.sql` (web7_03, las dos de Tendencias de web9_02, las tres de Compartido de web9_06 y las tres
 * de «Mi mes»). La base la vuelve a comprobar; aquí se rechaza antes de gastar una llamada. Fuera a propósito: el idioma (`appLanguageOverride`), la zona y los permisos y el
 * tono de Yala IA, que tienen su función (`web_set_ai_preferences`, `escrituraPermisoIA.ts`).
 */
export const CLAVES_ESCRIBIBLES = [
  "panelSectionsHidden",
  "panelSectionsOrder",
  "panelTendenciasOrder",
  "panelTendenciasHidden",
  "panelPlanificacionOrder",
  "panelPlanificacionHidden",
  "defaultCurrencyCode",
  "currencyDisplayFormat",
  "decimalPlaces",
  "defaultPeriod",
  "firstWeekday",
  "showVariations",
  "expensesOnlyMode",
  "colorfulIcons",
  "userName",
  "userProfileIcon",
  "userProfileStyle",
  "includeGroupsInPanelTotal",
  "includeGroupTransactionsInStats",
  "includeGroupTransactionsInFeed",
  PAY_CYCLE_KEYS.day,
  PAY_CYCLE_KEYS.defaultPeriod,
  PAY_CYCLE_KEYS.budgets,
] as const;
/** Las que van por su propia función: la cifra grande y Distribución (web9_29, YAL-881) la apariencia (web9_31, YAL-883) y los avisos y el Resumen (web9_32, YAL-884). */
export const CLAVES_POR_SU_FUNCION = {
  "cifraGrande.elegida": "web_set_panel_pref",
  panelDistribucionOrder: "web_set_panel_pref",
  panelDistribucionHidden: "web_set_panel_pref",
  averageLineMode: "web_set_look_pref",
  voiceLanguage: "web_set_look_pref",
  showWidgetHints: "web_set_look_pref",
  mascotaVisible: "web_set_look_pref",
  mascotaEnVacios: "web_set_look_pref",
  mascotaEnPresupuestos: "web_set_look_pref",
  mascotaEnGrupos: "web_set_look_pref",
  "avisos24.general": "web_set_notice_pref",
  "avisos24.silencio.encendido": "web_set_notice_pref",
  "avisos24.silencio.horas": "web_set_notice_pref",
  "avisos24.gastosPorRevisar": "web_set_notice_pref",
  "avisos24.tarjeta": "web_set_notice_pref",
  "avisos24.prestamos": "web_set_notice_pref",
  "avisos24.presupuestoInteligente": "web_set_notice_pref",
  groupSettlementRemindersEnabled: "web_set_notice_pref",
  insightsShowQuickStats: "web_set_notice_pref",
  insightsShowPendingPayments: "web_set_notice_pref",
  insightsShowSubscriptions: "web_set_notice_pref",
  insightsShowBudgetsAtRisk: "web_set_notice_pref",
  insightsShowNature: "web_set_notice_pref",
  insightsShowTexts: "web_set_notice_pref",
} as const;
type ConSuFuncion = keyof typeof CLAVES_POR_SU_FUNCION;
export type ClaveEscribible = (typeof CLAVES_ESCRIBIBLES)[number] | ConSuFuncion;
const porSuFuncion = (clave: string): clave is ConSuFuncion => Object.hasOwn(CLAVES_POR_SU_FUNCION, clave);
/** El nombre más largo que admite la app (`PersonalDetailsView.maxNameLength`). */
export const NOMBRE_MAX = 30;

/**
 * Las que rechaza una base a la que le falta la última migración: sin web9_02, las de Tendencias y los nombres del iPhone en
 * las de Planificación; sin web9_06, las tres de Compartido; sin web9_15, las tres de «Mi mes».
 */
const CLAVES_RECIENTES: readonly string[] = [
  "panelTendenciasOrder",
  "panelTendenciasHidden",
  "panelPlanificacionOrder",
  "panelPlanificacionHidden",
  "includeGroupsInPanelTotal",
  "includeGroupTransactionsInStats",
  "includeGroupTransactionsInFeed",
  PAY_CYCLE_KEYS.day,
  PAY_CYCLE_KEYS.defaultPeriod,
  PAY_CYCLE_KEYS.budgets,
];

const SECCIONES_RE = "(accounts|health|tendencias|distribucion|planificacion|latestRecords|tools)";
const MOVIBLES_RE = "(tendencias|distribucion|planificacion|latestRecords|tools)";
const TENDENCIAS_RE = `(${TARJETAS_TENDENCIAS.join("|")})`;
const PLANIFICACION_RE = `(${TARJETAS_PLANIFICACION.join("|")})`;
const DISTRIBUCION_RE = `(${WIDGETS_DISTRIBUCION.join("|")})`;
const sinRepetir = (v: string) => new Set(v.split(",")).size === v.split(",").length;
const listaDe = (x: string) => new RegExp(`^(${x}(,${x})*)?$`);
const esBool = (v: string) => v === "true" || v === "false";
const VALOR: Record<ClaveEscribible, (v: string) => boolean> = {
  panelSectionsHidden: (v) => listaDe(SECCIONES_RE).test(v),
  panelSectionsOrder: (v) => listaDe(MOVIBLES_RE).test(v),
  panelTendenciasOrder: (v) => listaDe(TENDENCIAS_RE).test(v),
  panelTendenciasHidden: (v) => listaDe(TENDENCIAS_RE).test(v),
  panelPlanificacionOrder: (v) => listaDe(PLANIFICACION_RE).test(v),
  panelPlanificacionHidden: (v) => listaDe(PLANIFICACION_RE).test(v),
  panelDistribucionOrder: (v) => listaDe(DISTRIBUCION_RE).test(v) && sinRepetir(v),
  panelDistribucionHidden: (v) => listaDe(DISTRIBUCION_RE).test(v) && sinRepetir(v),
  "cifraGrande.elegida": (v) => (CIFRAS as readonly string[]).includes(v),
  defaultCurrencyCode: (v) => /^[A-Z]{3}$/.test(v) && divisaConocida(v) !== null,
  currencyDisplayFormat: (v) => v === "symbol" || v === "code",
  decimalPlaces: (v) => v === "0" || v === "1" || v === "2",
  defaultPeriod: (v) => Object.prototype.hasOwnProperty.call(PERIODO_DE_LA_APP, v),
  firstWeekday: (v) => v === "1" || v === "2",
  showVariations: esBool,
  expensesOnlyMode: esBool,
  colorfulIcons: esBool,
  averageLineMode: (v) => v === "0" || v === "1" || v === "2",
  voiceLanguage: (v) => (IDIOMAS_DE_VOZ as readonly string[]).includes(v),
  showWidgetHints: esBool,
  mascotaVisible: esBool,
  mascotaEnVacios: esBool,
  mascotaEnPresupuestos: esBool,
  mascotaEnGrupos: esBool,
  "avisos24.general": esBool,
  "avisos24.silencio.encendido": esBool,
  "avisos24.gastosPorRevisar": esBool,
  "avisos24.tarjeta": esBool,
  "avisos24.prestamos": esBool,
  "avisos24.presupuestoInteligente": esBool,
  groupSettlementRemindersEnabled: esBool,
  insightsShowQuickStats: esBool,
  insightsShowPendingPayments: esBool,
  insightsShowSubscriptions: esBool,
  insightsShowBudgetsAtRisk: esBool,
  insightsShowNature: esBool,
  insightsShowTexts: esBool,
  "avisos24.silencio.horas": (v) => horasDeSilencio(v) !== null,
  userName: (v) => v.trim() !== "" && v.trim() === v && letras(v) <= NOMBRE_MAX && !/\p{Cc}/u.test(v),
  userProfileIcon: (v) => /^[a-z0-9]+(\.[a-z0-9]+){0,4}$/.test(v) && v.length <= 60,
  userProfileStyle: estiloValido,
  includeGroupsInPanelTotal: esBool,
  includeGroupTransactionsInStats: esBool,
  includeGroupTransactionsInFeed: esBool,
  [PAY_CYCLE_KEYS.day]: (v) => payDay(v) !== null,
  // "" también es un valor: el predeterminado deja de ser «Mi mes».
  [PAY_CYCLE_KEYS.defaultPeriod]: (v) => v === "" || Object.prototype.hasOwnProperty.call(CICLO_DE_LA_APP, v),
  [PAY_CYCLE_KEYS.budgets]: esBool,
};

/** El JSON corto de `ProfileStyle` (claves `k`, `e`, `a`, `t`), o "" (el de siempre). */
function estiloValido(v: string): boolean {
  if (v === "") return true;
  let s: unknown;
  try {
    s = JSON.parse(v);
  } catch {
    return false;
  }
  if (!s || typeof s !== "object" || Array.isArray(s)) return false;
  const o = s as Record<string, unknown>;
  if (Object.keys(o).some((k) => !["k", "e", "a", "t"].includes(k))) return false;
  if (o.k !== "symbol" && o.k !== "emoji" && o.k !== "initials") return false;
  if ("e" in o && (typeof o.e !== "string" || o.e.length < 1 || o.e.length > 16)) return false;
  if ("a" in o && (typeof o.a !== "string" || !/^#[0-9A-Fa-f]{6}$/.test(o.a))) return false;
  if ("t" in o && (typeof o.t !== "string" || !/^[A-Za-z0-9]{1,24}$/.test(o.t))) return false;
  return true;
}

/** ¿Es `valor` un texto que la app sabe leer para `clave`? Una clave fuera de la lista blanca, nunca. */
export function preferenciaValida(clave: string, valor: unknown): valor is string {
  if (!(CLAVES_ESCRIBIBLES as readonly string[]).includes(clave) && !porSuFuncion(clave)) return false;
  return typeof valor === "string" && valor.length <= 400 && VALOR[clave as ClaveEscribible](valor);
}

/**
 * `POST /api/preferencias/guardar` `{prefs: {clave: texto, …}}`: una o varias claves de la lista blanca, cada una con
 * el texto de `PrefValueCodec` («true», «2», «latestRecords,tendencias»…). Cada clave lleva su HLC c1 de la sesión, en
 * el orden en que llegan, y va por `web_apply_pref` (web7_03) → `apply_pref`: el mismo LWW que usa el iPhone.
 *
 * Todo se valida antes de llamar: una clave que no vale es 400 `entrada` con su `campo` y no se guarda ninguna. Si la base
 * falla a mitad, lo ya guardado se queda (cada clave es independiente, como en `/prefs/push`) y la respuesta es el error:
 * la página vuelve a leer `/api/preferencias`. Sin web7_03, 409 `escritura_apagada`. Con web7_03 y sin web9_02, web9_06 o
 * web9_15, la base dice que no a las claves de `CLAVES_RECIENTES`; sin web9_29, web9_31 o web9_32, a las de `CLAVES_POR_SU_FUNCION`. Las demás se guardan y esas
 * vuelven en `sin_guardar`, para que la página lo diga.
 */
/**
 * Lo que la ruta usa de `PeticionDeEscritura` (`rutasEscritura.ts`), escrito aquí de forma estructural: este fichero lo
 * importa también la página (`client/app/preferencias.ts`) y no puede arrastrar los tipos del Worker.
 */
export interface PeticionDePreferencias<E extends string> {
  cuerpo: unknown;
  reloj: { siguiente(): string };
  rpc: (fn: "web_apply_pref" | (typeof CLAVES_POR_SU_FUNCION)[ConSuFuncion], args: Record<string, unknown>) => Promise<{ ok: true; value: Record<string, unknown> } | { ok: false; error: E }>;
}

export type RespuestaDePreferencias<E extends string> =
  | { ok: true; body: { guardadas: string[]; aplicadas: string[]; sin_guardar?: string[] } }
  | { ok: false; error: E | "invalid"; campo?: string };

export async function guardarPreferencias<E extends string>(p: PeticionDePreferencias<E>): Promise<RespuestaDePreferencias<E>> {
  const cuerpo = p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Record<string, unknown>) : null;
  const prefs = cuerpo?.prefs && typeof cuerpo.prefs === "object" && !Array.isArray(cuerpo.prefs) ? (cuerpo.prefs as Record<string, unknown>) : null;
  if (!prefs) return { ok: false, error: "invalid", campo: "prefs" };
  const pares = Object.entries(prefs);
  if (pares.length === 0 || pares.length > CLAVES_ESCRIBIBLES.length + Object.keys(CLAVES_POR_SU_FUNCION).length) return { ok: false, error: "invalid", campo: "prefs" };
  for (const [clave, valor] of pares) {
    if (!preferenciaValida(clave, valor)) return { ok: false, error: "invalid", campo: clave };
  }
  const aplicadas: string[] = [];
  const sinGuardar: string[] = [];
  // «Mi mes» viaja en dos claves: si la base no acepta el ciclo, guardar solo su parecido cambiaría el período sin pedirlo.
  const ciclo = prefs[PAY_CYCLE_KEYS.defaultPeriod];
  const enOrden = [...pares].sort(([a], [b]) => Number(a === "defaultPeriod") - Number(b === "defaultPeriod"));
  for (const [clave, valor] of enOrden) {
    if (clave === "defaultPeriod" && ciclo && sinGuardar.includes(PAY_CYCLE_KEYS.defaultPeriod)) {
      sinGuardar.push(clave);
      continue;
    }
    const suya = porSuFuncion(clave);
    const r = await p.rpc(suya ? CLAVES_POR_SU_FUNCION[clave] : "web_apply_pref", { p_key: clave, p_value: valor, p_hlc: p.reloj.siguiente() });
    // El valor ya pasó la misma validación que hace la base: si lo rechaza, es que le falta web9_02, web9_06 o web9_15.
    // Sin web9_29, web9_31 o web9_32 su función no existe: «escritura apagada» solo para esa clave, y lo demás se guarda.
    if (!r.ok && ((r.error === "invalid" && CLAVES_RECIENTES.includes(clave)) || (suya && r.error === ("disabled" as E)))) {
      sinGuardar.push(clave);
      continue;
    }
    if (!r.ok) return { ok: false, error: r.error };
    if (r.value.applied === true) aplicadas.push(clave);
  }
  const guardadas = pares.map(([k]) => k).filter((k) => !sinGuardar.includes(k));
  return { ok: true, body: { guardadas, aplicadas, ...(sinGuardar.length > 0 ? { sin_guardar: sinGuardar } : {}) } };
}
