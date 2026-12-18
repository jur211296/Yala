/**
 * Las alertas y recordatorios de la app (`NotificationItem`, paridad 8/9) sin nada del servidor: los tipos, qué deja
 * cambiar cada uno y cómo se lee una fila. Lo usan el Worker (`escrituraAlertas.ts`) y la página (`ajustes/CorreoYAlertas.tsx`),
 * por eso no importa nada: la página no carga el manifest ni el cliente de la base.
 */

/** Los tipos de la app (`NotificationType`). */
export const TIPOS_DE_ALERTA = ["endOfDay", "lunchTime", "dailyReport", "weeklyReport", "monthlyReport", "scheduledPayments", "groups", "custom"] as const;
export type TipoDeAlerta = (typeof TIPOS_DE_ALERTA)[number];
export const DATOS_DE_REPORTE = ["balance", "expenses", "income", "topCategory"] as const;
export type DatoDeReporte = (typeof DATOS_DE_REPORTE)[number];
export const DIAS_DE_REPORTE = ["sunday", "monday", "lastDay", "firstDay"] as const;
export type DiaDeReporte = (typeof DIAS_DE_REPORTE)[number];

/** Los topes de la app (`NotificationItem.maxNameLength` y `maxTextLength`). */
export const NOMBRE_MAX = 30;
export const TEXTO_MAX = 100;
export const ORDEN_MAX = 100_000;

/** Qué deja cambiar cada tipo, como `NotificationType` de la app (y web7_04 en la base). */
export const PUEDE = {
  nombre: (t: TipoDeAlerta) => t === "custom",
  icono: (t: TipoDeAlerta) => t === "custom",
  texto: (t: TipoDeAlerta) => t === "endOfDay" || t === "lunchTime" || t === "custom",
  dias: (t: TipoDeAlerta) => t === "dailyReport" || t === "custom",
  reporte: (t: TipoDeAlerta) => t === "dailyReport" || t === "weeklyReport" || t === "monthlyReport",
  hora: (t: TipoDeAlerta) => t !== "groups",
  borrar: (t: TipoDeAlerta) => t === "custom",
};

/** Los días que tienen sentido para el reporte de cada período. */
export function diasDeReporte(t: TipoDeAlerta): readonly DiaDeReporte[] {
  if (t === "weeklyReport") return ["sunday", "monday"];
  if (t === "monthlyReport") return ["lastDay", "firstDay"];
  return DIAS_DE_REPORTE;
}

export interface Alerta {
  id: string;
  tipo: TipoDeAlerta;
  nombre: string;
  texto: string;
  hora: number;
  minuto: number;
  activa: boolean;
  icono: string;
  color: string;
  orden: number;
  /** `null` = todos los días. */
  dias: number[] | null;
  reporte: { dato: DatoDeReporte; dia: DiaDeReporte } | null;
}

export const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
export const ICONO_RE = /^[a-z0-9]+(\.[a-z0-9]+){0,4}$/;
export const COLOR_RE = /^#[0-9A-Fa-f]{6}$/;

export const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);

/** Un texto limpio (sin controles ni espacios de sobra) de 1 a `max` caracteres, o `null`. */
export function texto(v: unknown, max: number): string | null {
  if (typeof v !== "string") return null;
  const s = v.replace(UNSAFE_CHARS, " ").replace(/\s+/g, " ").trim();
  return s && [...s].length <= max ? s : null;
}

export const entero = (v: unknown, min: number, max: number): number | null =>
  typeof v === "number" && Number.isInteger(v) && v >= min && v <= max ? v : null;

/** Una fila de `web_list_notification_items()` → lo que ve la página. Una fila sin id se salta; un tipo raro es `custom`. */
export function alertaDeFila(f: Record<string, unknown>, i: number): Alerta | null {
  const id = uuid(f.sync_id);
  if (!id) return null;
  const tipo = (TIPOS_DE_ALERTA as readonly string[]).includes(String(f.type_raw)) ? (f.type_raw as TipoDeAlerta) : "custom";
  const dias = Array.isArray(f.weekdays_raw)
    ? [...new Set(f.weekdays_raw.map((d) => Number(d)).filter((d) => Number.isInteger(d) && d >= 1 && d <= 7))].sort((a, b) => a - b)
    : [];
  const dato = (DATOS_DE_REPORTE as readonly string[]).includes(String(f.report_data_type)) ? (f.report_data_type as DatoDeReporte) : null;
  const dia = (DIAS_DE_REPORTE as readonly string[]).includes(String(f.report_day_preference)) ? (f.report_day_preference as DiaDeReporte) : null;
  return {
    id,
    tipo,
    nombre: typeof f.name === "string" ? f.name : "",
    texto: typeof f.text === "string" ? f.text : "",
    hora: entero(f.hour, 0, 23) ?? 12,
    minuto: entero(f.minute, 0, 59) ?? 0,
    activa: f.is_active === true,
    icono: typeof f.icon_name === "string" && ICONO_RE.test(f.icon_name) ? f.icon_name : "bell.fill",
    color: typeof f.color_hex === "string" && COLOR_RE.test(f.color_hex) ? f.color_hex : "#64D2FF",
    orden: entero(f.sort_order, 0, ORDEN_MAX) ?? i,
    // Vacío o los siete: todos los días (`selectedWeekdays` de la app).
    dias: dias.length === 0 || dias.length === 7 ? null : dias,
    reporte: PUEDE.reporte(tipo) ? { dato: dato ?? "expenses", dia: dia ?? "monday" } : null,
  };
}

