/**
 * El permiso para que Yala IA use los datos de la persona, y cómo le habla (YAL-861). Es el mismo de la app: vive en
 * `user_preferences`, con las claves de `AppPreferences`, y el iPhone lo recibe al sincronizar.
 *
 * Son tres, como en «Privacidad y datos IA» del iPhone:
 *   · `captura`: leer una frase, un audio o una foto para llenar un registro;
 *   · `chat`: conversar con Yala IA. En la web el chat lee en tu cuenta lo que haga falta para responder, así que el permiso son dos
 *     claves: la del chat y la de «datos completos» (`aiCloudExploreConsent`). Se dan juntas, con una sola pregunta;
 *   · `estadisticas`: los análisis de Panel, Estadísticas y Presupuestos.
 *
 * **Quien manda es el Worker**: `handleIA` lo comprueba antes de cada llamada a la IA y, si no lo puede leer, no llama. La página solo
 * evita el viaje y enseña la pregunta.
 *
 * Puro, sin red: lo usan el Worker, la página y las pruebas.
 */
import type { PreferenceRow } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";

export const PERMISOS_DE_IA = ["captura", "chat", "estadisticas"] as const;
export type PermisoDeIA = (typeof PERMISOS_DE_IA)[number];

export const TONOS_DE_IA = ["normal", "considerate", "sarcastic"] as const;
export const ENFOQUES_DE_IA = ["balanced", "saver", "cautious"] as const;
export type TonoDeIA = (typeof TONOS_DE_IA)[number];
export type EnfoqueDeIA = (typeof ENFOQUES_DE_IA)[number];

/** Las versiones de los textos que se aceptan en la web: las de `AIConsentRevision` en la app (`processing` e `insights`). */
export const VERSION_DE_CAPTURA = "1";
export const VERSION_DE_ESTADISTICAS = "2";

/** Lo que se guarda al dar cada permiso. Al quitarlo, solo su primera clave, en «false»: es la que la app mira. */
const AL_DAR: Record<PermisoDeIA, Readonly<Record<string, string>>> = {
  captura: { aiDataConsentAccepted: "true", aiDataConsentVersion: VERSION_DE_CAPTURA },
  chat: { aiChatConsentAccepted: "true", aiCloudExploreConsent: "accepted" },
  estadisticas: { aiInsightsConsentAccepted: "true", aiInsightsConsentVersion: VERSION_DE_ESTADISTICAS },
};
const AL_QUITAR: Record<PermisoDeIA, Readonly<Record<string, string>>> = {
  captura: { aiDataConsentAccepted: "false" },
  chat: { aiChatConsentAccepted: "false" },
  estadisticas: { aiInsightsConsentAccepted: "false" },
};

export const CLAVES_DE_IA = [
  "aiDataConsentAccepted",
  "aiDataConsentVersion",
  "aiChatConsentAccepted",
  "aiCloudExploreConsent",
  "aiInsightsConsentAccepted",
  "aiInsightsConsentVersion",
  "insightsTone",
  "insightsFocus",
] as const;

export interface PermisosDeIA {
  captura: boolean;
  chat: boolean;
  estadisticas: boolean;
  tono: TonoDeIA;
  enfoque: EnfoqueDeIA;
}

export const SIN_PERMISOS: PermisosDeIA = { captura: false, chat: false, estadisticas: false, tono: "normal", enfoque: "balanced" };

const uno = <T extends string>(v: string | undefined, lista: readonly T[], porDefecto: T): T => (lista as readonly string[]).includes(v ?? "") ? (v as T) : porDefecto;

/** Las filas de `user_preferences` → los permisos. Solo «true» es un sí: ausente o cualquier otra cosa, no. */
export function leerPermisos(filas: readonly Pick<PreferenceRow, "key" | "value">[]): PermisosDeIA {
  const m = new Map<string, string>();
  for (const f of filas) if (typeof f.key === "string" && typeof f.value === "string") m.set(f.key, f.value);
  const si = (k: string) => m.get(k) === "true";
  return {
    captura: si("aiDataConsentAccepted"),
    chat: si("aiChatConsentAccepted") && m.get("aiCloudExploreConsent") === "accepted",
    // Los textos de Estadísticas cambiaron una vez (gastos pequeños): sin su versión, la app vuelve a preguntar.
    estadisticas: si("aiInsightsConsentAccepted") && Number(m.get("aiInsightsConsentVersion") ?? 0) >= Number(VERSION_DE_ESTADISTICAS),
    tono: uno(m.get("insightsTone"), TONOS_DE_IA, "normal"),
    enfoque: uno(m.get("insightsFocus"), ENFOQUES_DE_IA, "balanced"),
  };
}

/** `GET /api/ia/permisos`, y lo que mira el Worker antes de cada llamada. Un fallo al leer se lanza: sin saberlo no se usa la IA. */
export async function permisosDeIA(ctx: ToolContext): Promise<PermisosDeIA> {
  const { rows } = await ctx.reader.all<PreferenceRow>("user_preferences", [
    ["select", "key,value"],
    ["key", `in.(${CLAVES_DE_IA.join(",")})`],
    ["order", "key.asc"],
  ]);
  return leerPermisos(rows);
}

/** Lo que cambia la página: un permiso, o el tono y el enfoque. `null`: no se entiende. */
export function prefsDelCambio(cuerpo: unknown): Record<string, string> | null {
  const o = cuerpo && typeof cuerpo === "object" && !Array.isArray(cuerpo) ? (cuerpo as Record<string, unknown>) : null;
  if (!o) return null;
  if (o.permiso !== undefined) {
    if (!(PERMISOS_DE_IA as readonly unknown[]).includes(o.permiso) || typeof o.dado !== "boolean") return null;
    return { ...(o.dado ? AL_DAR : AL_QUITAR)[o.permiso as PermisoDeIA] };
  }
  const out: Record<string, string> = {};
  if (o.tono !== undefined) {
    if (!(TONOS_DE_IA as readonly unknown[]).includes(o.tono)) return null;
    out.insightsTone = o.tono as string;
  }
  if (o.enfoque !== undefined) {
    if (!(ENFOQUES_DE_IA as readonly unknown[]).includes(o.enfoque)) return null;
    out.insightsFocus = o.enfoque as string;
  }
  return Object.keys(out).length > 0 ? out : null;
}

/**
 * Lo que se añade a las instrucciones de la IA para que hable como la persona eligió (`InsightsTone` e `InsightsFocus` de la app). Vacío
 * con los de fábrica: el prompt queda igual que siempre.
 */
export function instruccionesDeTono({ tono, enfoque }: Pick<PermisosDeIA, "tono" | "enfoque">): string {
  const lineas: string[] = [];
  if (tono === "considerate") lineas.push("- TONO: sé amable y empático. Suaviza los datos negativos con contexto positivo.");
  if (tono === "sarcastic") lineas.push("- TONO: sé directo y con humor sutil, como un amigo cercano que tiene confianza. El humor nunca es a costa del usuario.");
  if (enfoque === "saver") lineas.push("- ENFOQUE: enfatiza las oportunidades de ahorro y señala los gastos potencialmente innecesarios, sin juzgar.");
  if (enfoque === "cautious") lineas.push("- ENFOQUE: prioriza las alertas tempranas de riesgo: presupuestos cerca del límite, gastos inusuales, tendencias al alza.");
  return lineas.length ? `\n\nCÓMO QUIERE EL USUARIO QUE LE HABLES (lo eligió en Ajustes; las reglas de arriba siguen mandando):\n${lineas.join("\n")}` : "";
}

/** Las preguntas al día de Yala Pro: el límite de `chat` del gateway (`gateway/src/policy.ts`), el mismo que cuenta el iPhone. */
export const CUPO_DE_CHAT = 75;
