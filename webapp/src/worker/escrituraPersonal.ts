/**
 * Escribir directo en la nube PERSONAL desde la web (escritura directa, parte 1 de 9; decisión de Jürgen del 17-dic: la web
 * oficial registra y crea sin pasar por la Bandeja del iPhone).
 *
 * Quién escribe de verdad: las 17 funciones cerradas de `webapp/supabase/web6_01_escritura_personal.sql`, por PostgREST,
 * con el token de la sesión (rol `yala_web`). Ellas validan el dominio y escriben por `apply_delta`, la misma función del
 * `/sync/push` del iPhone: el iPhone baja el cambio en su siguiente `/sync/pull`. Aquí vive lo que la web pone de su parte:
 *
 *  - el reloj: un HLC c1 con un nodo propio de la web (`RelojHlc`, `nodoWeb`). Si la fila ya tiene un reloj mayor, la
 *    base lo sube por encima (`web_personal_hlc_lift`);
 *  - el empaquetado por unidad de coherencia (`empaquetar`), alineado con `capability_manifest.json`: un grupo (`money`,
 *    `tx_split`, `budget`, `split`) viaja entero o no viaja; el resto, una columna por unidad;
 *  - la llamada (`llamarRpc`) y la traducción de sus errores a algo que la página entiende (`respuestaDeError`).
 *
 * Un token emitido antes de web3_02 lleva el rol de solo lectura y PostgREST no le deja ejecutar: `role`. La ruta lo
 * renueva UNA vez y repite (`conRenovacion`), como `groupsWrite.ts`.
 *
 * Las rutas que lo usan se registran en `rutasEscritura.ts` (partes 2 a 5).
 */
import manifestJson from "../../../capability_manifest.json";
import type { Fetcher } from "./egress";
import type { Env } from "./env";

// ─── Las funciones ─────────────────────────────────────────────────────────────────────────────────────────────

/** Las 17 funciones de web6_01. La lista cerrada de salida (`egress.ts`) deja llamar a estas y a ninguna más. */
export const WEB_RPCS = [
  "web_upsert_tx_item",
  "web_delete_tx_item",
  "web_create_transfer",
  "web_update_inbox_draft",
  "web_approve_inbox_draft",
  "web_discard_inbox_draft",
  "web_upsert_account",
  "web_archive_account",
  "web_upsert_category",
  "web_upsert_subcategory",
  "web_upsert_tag",
  "web_upsert_budget",
  "web_delete_budget",
  "web_upsert_savings_goal",
  "web_delete_savings_goal",
  "web_upsert_scheduled_payment",
  "web_delete_scheduled_payment",
] as const;

/**
 * Las tres de web7_01 (favoritos, paridad 3/9). Aparte de `WEB_RPCS` porque viven en otro fichero SQL con su propia
 * marcha atrás; la salida cerrada deja pasar las dos listas (`WEB_RPCS_TODAS`).
 */
export const WEB_RPCS_FAVORITOS = ["web_list_favorite_payments", "web_upsert_favorite_payment", "web_delete_favorite_payment"] as const;

/** La de web7_03 (preferencias sincronizadas, paridad 7/9): una clave de su lista blanca por `apply_pref`. */
export const WEB_RPCS_PREFERENCIAS = ["web_apply_pref"] as const;

/** Las tres de web7_04 (alertas y recordatorios, paridad 8/9): listar, crear o editar, y borrar los propios. */
export const WEB_RPCS_ALERTAS = ["web_list_notification_items", "web_upsert_notification_item", "web_delete_notification_item"] as const;

/** Las tres de web7_05 (el alta desde la web, paridad 9/9): activar la cuenta, su estado y la semilla. */
export const WEB_RPCS_ALTA = ["web_activate_cloud_account", "web_onboarding_state", "web_onboarding_seed"] as const;

/**
 * Las cuatro de web9_07 (YAL-847): lo que cuelga de una cuenta, corregir su saldo, eliminarla y cambiar su moneda. Sin ella
 * aplicada, al editar una cuenta no sale nada de eso.
 */
export const WEB_RPCS_CUENTAS = ["web_account_contents", "web_correct_balance", "web_remove_account", "web_change_account_currency"] as const;

/**
 * Las cinco de web9_08 (YAL-848): lo que cuelga de una categoría o etiqueta, eliminarla, y crear una categoría con su primera
 * subcategoría. Sin ella aplicada no sale «Eliminar», y crear una categoría son dos escrituras.
 */
export const WEB_RPCS_CATEGORIAS = ["web_category_contents", "web_remove_category", "web_create_category", "web_tag_contents", "web_remove_tag"] as const;

/** Las cuentas y los catálogos: la de web8_01 (YAL-596), que pone el saldo inicial al crear una cuenta, y las de web9_07 y web9_08. */
export const WEB_RPCS_SALDO = ["web_set_initial_balance", ...WEB_RPCS_CUENTAS, ...WEB_RPCS_CATEGORIAS] as const;

/** La de web8_02 (YAL-598, YAL-606): cuántas de las últimas cuotas de una compra van adelantadas. */
export const WEB_RPCS_CUOTAS = ["web_adelantar_cuotas"] as const;

/**
 * Las siete de web9_01 (YAL-821): los pendientes de un pago planificado o unidos, Archivados, y unir o separar. Sin ella
 * aplicada, la Bandeja enseña esos pendientes solo para leer y no ofrece lo demás.
 */
export const WEB_RPCS_BANDEJA = [
  "web_edit_linked_draft",
  "web_approve_linked_draft",
  "web_discard_linked_draft",
  "web_return_draft",
  "web_delete_draft",
  "web_join_drafts",
  "web_separate_draft",
] as const;

/**
 * Las tres de web9_09 (YAL-849): leer, editar y borrar varios registros. Sin ella aplicada, lo que las necesita contesta
 * `escritura_apagada`; editar y borrar de uno en uno sigue por web6_01.
 */
export const WEB_RPCS_REGISTROS = ["web_records_contents", "web_edit_records", "web_delete_records"] as const;

/** Las cuatro de web9_03 (YAL-822): los ajustes de un archivo importado y la memoria de comercios del conciliador. */
export const WEB_RPCS_IMPORTAR_CONCILIAR = ["web_import_special_ready", "web_import_special", "web_merchant_memory", "web_learn_merchants"] as const;

/**
 * Las dos de web9_10 (YAL-850): leer y guardar tu parte de un gasto de grupo partida en líneas. La tercera, la que pasa un
 * registro a un grupo, la llama el gateway. Sin ella aplicada, «Partir tu parte» no sale.
 */
export const WEB_RPCS_PARTIR = ["web_share_lines", "web_set_share_lines"] as const;

/**
 * Las ocho de web9_11 (YAL-852): completar un pendiente de grupo, guardar uno como transferencia y llevar uno a un grupo. Sin
 * ella aplicada, los de grupo salen solo para leer y lo demás no se ofrece.
 */
export const WEB_RPCS_BANDEJA_GRUPOS = [
  "web_draft_group_options",
  "web_draft_group_account",
  "web_draft_group_link",
  "web_draft_group_classify",
  "web_draft_group_settle",
  "web_draft_group_change",
  "web_draft_to_transfer",
  "web_draft_to_group",
] as const;

/** La de web9_26 (YAL-877): la categoría de un comercio, aprendida o corregida al guardar en la Bandeja. Sin ella, se guarda igual y no aprende. */
export const WEB_RPCS_BANDEJA_APRENDE = ["web_learn_choice"] as const;

/** La de web9_12 (YAL-851): el pendiente de un pago planificado que ya venció. Sin ella aplicada, lo crea el iPhone al abrirse. */
export const WEB_RPCS_PAGOS = ["web_new_payment_draft"] as const;

/** Las tres de web9_14 (YAL-855): guardar, cobrar y borrar una venta en cuotas. Sin ella aplicada, las ventas solo se leen. */
export const WEB_RPCS_VENTAS = ["web_save_sale", "web_collect_sale", "web_delete_sale"] as const;

/** Las dos de web9_17 (YAL-856): guardar y terminar un préstamo del banco. Sin ella aplicada, solo se leen y se eliminan. */
export const WEB_RPCS_PRESTAMOS = ["web_save_loan", "web_finish_loan"] as const;

/** La de web9_18 (YAL-859): las monedas secundarias. Sin ella aplicada, se leen y se eligen en el iPhone. */
export const WEB_RPCS_DIVISAS = ["web_set_secondary_currencies"] as const;

/** La de web9_20 (YAL-861): el permiso de Yala IA, el tono y el enfoque. Sin ella aplicada, se leen y se respetan, pero no se cambian aquí. */
export const WEB_RPCS_PERMISO_IA = ["web_set_ai_preferences"] as const;

/** Las tres de web9_19 (YAL-863): el plan del flujo de caja, reiniciarlo y qué contar a futuro. Sin ella aplicada, solo se lee. */
export const WEB_RPCS_FLUJO = ["web_write_cashflow", "web_reset_cashflow", "web_cashflow_excluded"] as const;

/** La de web9_22 (YAL-870): el interruptor general de «Alertas de presupuesto». Sin ella aplicada, se lee y se enciende en el iPhone. */
export const WEB_RPCS_ALERTAS_DE_PRESUPUESTO = ["web_set_budget_alerts"] as const;

/**
 * Las tres de web9_23 (YAL-872): guardar un pago compartido con un grupo o con un nombre largo, eliminarlo y moverlo cuando su gasto ya
 * está en el grupo. Sin ella aplicada, solo eso contesta `escritura_apagada`.
 */
export const WEB_RPCS_PAGOS_DE_GRUPO = ["web_save_payment", "web_delete_shared_payment", "web_note_shared_payment"] as const;

/** Las tres de web9_24 (YAL-869): el orden de las cuentas, cuáles suman en «Tu dinero hoy» y el diseño de una tarjeta. Sin ella aplicada, solo se leen. */
export const WEB_RPCS_TARJETAS = ["web_set_accounts_order", "web_set_account_money", "web_set_account_design"] as const;

/** La de web9_25 (YAL-871): el orden de las etiquetas. Sin ella aplicada, solo se lee. */
export const WEB_RPCS_ORDEN_DE_ETIQUETAS = ["web_set_tags_order"] as const;

/** La de web9_29 (YAL-881): la cifra grande y las tarjetas de Distribución del Panel. Sin ella aplicada, solo se leen. */
export const WEB_RPCS_PANEL = ["web_set_panel_pref"] as const;

/** Las dos de web9_30 (YAL-893): ver y mover los registros sin cuenta. Sin ella aplicada, el Panel avisa y no se pueden mover. */
export const WEB_RPCS_SIN_CUENTA = ["web_orphan_records", "web_adopt_orphans"] as const;

/** Las dos de web9_21 (YAL-868): dejar en la Bandeja lo que falta del estado de cuenta. Sin ella aplicada, no se ofrece. */
export const WEB_RPCS_CONCILIAR = ["web_statement_draft_ready", "web_new_statement_draft"] as const;

/** La de web9_34 (YAL-916): el saldo inicial de una tarjeta y sus partes en cuotas, juntos. Sin ella aplicada, solo eso contesta `escritura_apagada`. */
export const WEB_RPCS_SALDO_EN_CUOTAS = ["web_split_initial_balance"] as const;

/**
 * Las cinco de web9_35 (YAL-929): unir un ingreso a su gasto, quitarlo, guardarlo así desde la Bandeja, eliminar eligiendo qué pasa con las
 * devoluciones, y cuáles hay. Sin ella aplicada, solo eso contesta `escritura_apagada`.
 */
export const WEB_RPCS_DEVOLUCIONES = ["web_link_refund", "web_unlink_refund", "web_approve_refund_draft", "web_delete_with_refunds", "web_refund_contents"] as const;

/** La de web9_16 (YAL-857): el dinero de un préstamo o de un abono, en tu cuenta. Sin ella, la cuenta la pregunta el iPhone. */
export const WEB_RPCS_PRESTAMOS_PERSONA = ["web_person_payment_account"] as const;

/** La de web9_31 (YAL-883): la Gota, los textos de ayuda, la línea de promedio y el idioma de voz. Sin ella aplicada, solo se leen. */
export const WEB_RPCS_APARIENCIA = ["web_set_look_pref"] as const;

/** La de web9_32 (YAL-884): los avisos, las horas de silencio y qué enseña el Resumen. Sin ella aplicada, solo se leen. */
export const WEB_RPCS_AVISOS = ["web_set_notice_pref"] as const;

/** Todas las funciones a las que la web puede llamar para escribir en la nube personal. */
export const WEB_RPCS_TODAS = [...WEB_RPCS, ...WEB_RPCS_FAVORITOS, ...WEB_RPCS_PREFERENCIAS, ...WEB_RPCS_ALERTAS, ...WEB_RPCS_ALTA, ...WEB_RPCS_SALDO, ...WEB_RPCS_CUOTAS, ...WEB_RPCS_BANDEJA, ...WEB_RPCS_BANDEJA_APRENDE, ...WEB_RPCS_REGISTROS, ...WEB_RPCS_IMPORTAR_CONCILIAR, ...WEB_RPCS_PARTIR, ...WEB_RPCS_BANDEJA_GRUPOS, ...WEB_RPCS_PAGOS, ...WEB_RPCS_VENTAS, ...WEB_RPCS_PRESTAMOS, ...WEB_RPCS_DIVISAS, ...WEB_RPCS_FLUJO, ...WEB_RPCS_PERMISO_IA, ...WEB_RPCS_ALERTAS_DE_PRESUPUESTO, ...WEB_RPCS_PAGOS_DE_GRUPO, ...WEB_RPCS_TARJETAS, ...WEB_RPCS_ORDEN_DE_ETIQUETAS, ...WEB_RPCS_PANEL, ...WEB_RPCS_SIN_CUENTA, ...WEB_RPCS_CONCILIAR, ...WEB_RPCS_SALDO_EN_CUOTAS, ...WEB_RPCS_DEVOLUCIONES, ...WEB_RPCS_PRESTAMOS_PERSONA, ...WEB_RPCS_APARIENCIA, ...WEB_RPCS_AVISOS] as const;
export type WebRpc = (typeof WEB_RPCS_TODAS)[number];

/** Las tablas personales que la web escribe (las mismas que `web_personal_entities()` en la base). */
export const ENTIDADES_ESCRIBIBLES = [
  "tx_items",
  "inbox_drafts",
  "accounts",
  "categories",
  "subcategories",
  "tags",
  "budgets",
  "savings_goals",
  "scheduled_payments",
] as const;
/** Las de `web_personal_entities()` con web7_01 aplicada: las de web6_01 y los favoritos. */
export const ENTIDADES_CON_FAVORITOS = [...ENTIDADES_ESCRIBIBLES, "favorite_payments"] as const;
/** Con web7_04 aplicada: además, las alertas y recordatorios. */
export const ENTIDADES_CON_ALERTAS = [...ENTIDADES_CON_FAVORITOS, "notification_items"] as const;
/** Con web9_19 aplicada: además, el plan del flujo de caja. */
export const ENTIDADES_CON_FLUJO = [...ENTIDADES_CON_ALERTAS, "cashflow_plans", "cashflow_lines", "cashflow_overrides"] as const;
export type EntidadEscribible = (typeof ENTIDADES_CON_FLUJO)[number];

// ─── El reloj ──────────────────────────────────────────────────────────────────────────────────────────────────

const C1 = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z-[0-9a-f]{4}-[0-9a-f]{16}$/;

/** ¿Es un HLC c1? `<instante ISO de 24>-<contador 4 hex>-<nodo 16 hex>`, el que acepta `cap_future_hlc()`. */
export function esC1(hlc: string): boolean {
  return C1.test(hlc);
}

/** Un HLC c1 a partir de sus partes. */
export function formatoC1(ms: number, contador: number, nodo: string): string {
  return `${new Date(ms).toISOString()}-${contador.toString(16).padStart(4, "0")}-${nodo}`;
}

/**
 * El nodo de la web para una sesión: `0eb` («web») y 13 hex de SHA-256 de su id. Estable durante la sesión y distinto
 * entre sesiones, así que dos pestañas no se pisan el contador; y una fila escrita por la web se reconoce por su nodo.
 */
export async function nodoWeb(semilla: string): Promise<string> {
  const hash = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`yala-web|${semilla}`)));
  const hex = [...hash].map((b) => b.toString(16).padStart(2, "0")).join("");
  return `0eb${hex.slice(0, 13)}`;
}

/**
 * Reloj híbrido de la web: el milisegundo de la pared y un contador que sube si el reloj no avanza (dos escrituras en el
 * mismo milisegundo) o retrocede. Nunca devuelve dos veces el mismo HLC ni uno menor que el anterior.
 */
export class RelojHlc {
  private ultimoMs = 0;
  private contador = 0;

  constructor(
    readonly nodo: string,
    private readonly ahoraMs: () => number = () => Date.now(),
  ) {
    if (!/^[0-9a-f]{16}$/.test(nodo)) throw new Error("nodo HLC inválido");
  }

  siguiente(): string {
    const ms = Math.floor(this.ahoraMs());
    if (ms > this.ultimoMs) {
      this.ultimoMs = ms;
      this.contador = 0;
    } else {
      this.contador += 1;
      if (this.contador > 0xffff) {
        this.ultimoMs += 1;
        this.contador = 0;
      }
    }
    return formatoC1(this.ultimoMs, this.contador, this.nodo);
  }
}

// ─── El empaquetado por unidad ─────────────────────────────────────────────────────────────────────────────────

interface ColumnSpec {
  format: string;
  scale?: number;
  group_key?: string;
}
interface Manifest {
  manifest_version: number;
  server_only_columns: string[];
  identity_columns: string[];
  coherence_groups: Record<string, { entity: string; columns: string[] }>;
  entities: Record<string, { columns: Record<string, ColumnSpec> }>;
}

const manifest = manifestJson as unknown as Manifest;

/** Versión del manifest con la que la web empaqueta (la del repo). */
export const MANIFEST_ESCRITURA = manifest.manifest_version;

/** Los grupos de coherencia de una entidad: unidad → columnas. */
export function gruposDe(entidad: EntidadEscribible): Record<string, string[]> {
  const out: Record<string, string[]> = {};
  for (const [g, def] of Object.entries(manifest.coherence_groups)) if (def.entity === entidad) out[g] = [...def.columns];
  return out;
}

export type Empaquetado =
  | { ok: true; campos: Record<string, Record<string, unknown>>; unidades: string[] }
  | { ok: false; campo: string; motivo: "entidad" | "columna" | "grupo_incompleto" | "numero" };

const DECIMAL = /^-?\d{1,13}(\.\d{1,8})?$/;

/**
 * De `{columna: valor}` plano a `{unidad: {columna: valor}}`, la forma que espera la base. Rechaza (sin tocar la red) una
 * columna que no es de la entidad o es del servidor, un grupo de coherencia a medias y un número no finito o con más
 * decimales de los que guarda la columna. Los números de dinero y tasas viajan como texto con la escala del manifest
 * (`0.1 + 0.2` llegaría como `0.30000000000000004`, que la columna no guarda).
 */
export function empaquetar(entidad: string, plano: Record<string, unknown>): Empaquetado {
  if (!(ENTIDADES_CON_FLUJO as readonly string[]).includes(entidad)) return { ok: false, campo: entidad, motivo: "entidad" };
  const columnas = manifest.entities[entidad]?.columns ?? {};
  const prohibidas = new Set([...manifest.server_only_columns, ...manifest.identity_columns]);
  const campos: Record<string, Record<string, unknown>> = {};
  for (const [col, crudo] of Object.entries(plano)) {
    const spec = Object.prototype.hasOwnProperty.call(columnas, col) ? columnas[col] : undefined;
    if (!spec || prohibidas.has(col)) return { ok: false, campo: col, motivo: "columna" };
    let valor = crudo;
    if (spec.format === "decimal_fixed" && valor !== null && valor !== undefined) {
      if (typeof valor === "number") {
        if (!Number.isFinite(valor)) return { ok: false, campo: col, motivo: "numero" };
        valor = valor.toFixed(spec.scale ?? 4);
      }
      if (typeof valor !== "string" || !DECIMAL.test(valor)) return { ok: false, campo: col, motivo: "numero" };
    }
    const unidad = spec.group_key ?? col;
    (campos[unidad] ??= {})[col] = valor === undefined ? null : valor;
  }
  const grupos = gruposDe(entidad as EntidadEscribible);
  for (const [unidad, cols] of Object.entries(grupos)) {
    const tocado = campos[unidad];
    if (!tocado) continue;
    const falta = cols.find((c) => !(c in tocado));
    if (falta) return { ok: false, campo: falta, motivo: "grupo_incompleto" };
  }
  const unidades = Object.keys(campos);
  if (unidades.length === 0) return { ok: false, campo: entidad, motivo: "columna" };
  return { ok: true, campos, unidades };
}

// ─── La llamada ────────────────────────────────────────────────────────────────────────────────────────────────

export type EscrituraError =
  | "role"
  | "token"
  | "disabled"
  | "reverting"
  | "invalid"
  | "not_found"
  | "not_allowed"
  | "conflict"
  | "rate"
  | "upstream";

export type EscrituraResult = { ok: true; value: Record<string, unknown> } | { ok: false; error: EscrituraError; detail?: string };

/** El texto de `raise exception` de web6_01 → el error de la web. */
const MENSAJES: Record<string, EscrituraError> = {
  yala_account_reverting: "reverting",
  yala_bad_request: "invalid",
  yala_not_found: "not_found",
  yala_not_allowed: "not_allowed",
  yala_conflict: "conflict",
  // Cuenta solo Grupos o token que no es de la web: no hay nada que reintentar.
  yala_not_authorized: "not_allowed",
};

/**
 * Traduce la respuesta de PostgREST. Sin `detail` con datos: solo el código.
 *  - 2xx: hecho.
 *  - `42501` (permission denied, 401 o 403): el token no es del rol `yala_web` → `role` (se renueva una vez).
 *  - 401 sin ese código: el JWT no vale → `token`.
 *  - `PGRST202` o 404: la función no existe (web6_01 sin aplicar) → `disabled`.
 *  - 429 → `rate`. 5xx o red → `upstream`.
 *  - 400 `P0001` con un `yala_*` → su error; otro 400 (un uuid mal formado, un desbordamiento) → `invalid`.
 */
export async function leerRespuesta(res: Response): Promise<EscrituraResult> {
  let cuerpo: unknown = null;
  try {
    cuerpo = await res.json();
  } catch {
    cuerpo = null;
  }
  if (res.ok) {
    return { ok: true, value: cuerpo && typeof cuerpo === "object" ? (cuerpo as Record<string, unknown>) : {} };
  }
  const { code, message } = (cuerpo ?? {}) as { code?: unknown; message?: unknown };
  const codigo = typeof code === "string" ? code : "";
  if (codigo === "42501") return { ok: false, error: "role" };
  if (res.status === 401) return { ok: false, error: "token", detail: codigo };
  if (codigo === "PGRST202" || res.status === 404) return { ok: false, error: "disabled" };
  if (res.status === 429) return { ok: false, error: "rate" };
  if (res.status >= 500) return { ok: false, error: "upstream", detail: String(res.status) };
  if (codigo === "P0001" && typeof message === "string" && MENSAJES[message]) return { ok: false, error: MENSAJES[message]!, detail: message };
  if (res.status >= 400 && res.status < 500) return { ok: false, error: "invalid", detail: codigo };
  return { ok: false, error: "upstream", detail: String(res.status) };
}

/** Llama a UNA de las funciones de web6_01 o web7_01 con el token de la sesión. Un fallo de red es `upstream`; nunca lanza. */
export async function llamarRpc(env: Env, fetcher: Fetcher, token: string, fn: WebRpc, args: Record<string, unknown>): Promise<EscrituraResult> {
  if (!(WEB_RPCS_TODAS as readonly string[]).includes(fn)) return { ok: false, error: "invalid", detail: "rpc" };
  try {
    const res = await fetcher(`${env.SUPABASE_URL.replace(/\/+$/, "")}/rest/v1/rpc/${fn}`, {
      method: "POST",
      headers: {
        apikey: env.SUPABASE_ANON_KEY,
        Authorization: `Bearer ${token}`,
        Accept: "application/json",
        "Content-Type": "application/json",
      },
      body: JSON.stringify(args),
    });
    return await leerRespuesta(res);
  } catch {
    return { ok: false, error: "upstream", detail: "red" };
  }
}

/**
 * Corre `llamar` con el token de ahora y, si responde `role`, renueva el token UNA vez (`renovar` devuelve el nuevo, o
 * `null` si no pudo) y repite. Un token de antes de web3_02 trae el rol de solo lectura; el hook ya da `yala_web` al
 * renovar.
 */
export async function conRenovacion(
  tokenActual: string,
  llamar: (token: string) => Promise<EscrituraResult>,
  renovar: () => Promise<string | null>,
): Promise<EscrituraResult> {
  const r = await llamar(tokenActual);
  if (r.ok || r.error !== "role") return r;
  const nuevo = await renovar();
  if (!nuevo) return r;
  return llamar(nuevo);
}

// ─── La respuesta a la página ──────────────────────────────────────────────────────────────────────────────────

/** Del error de escritura a la respuesta de la web: estado HTTP, cuerpo y, si toca, `Retry-After`. */
export function respuestaDeError(e: { error: EscrituraError; campo?: string }): { status: number; body: Record<string, unknown>; retryAfter?: number } {
  switch (e.error) {
    case "invalid":
      return { status: 400, body: { error: "entrada", ...(e.campo ? { campo: e.campo } : {}) } };
    case "not_found":
      return { status: 404, body: { error: "no_existe" } };
    case "not_allowed":
      return { status: 403, body: { error: "no_permitido" } };
    case "role":
      return { status: 403, body: { error: "sin_permiso_de_escritura" } };
    case "reverting":
      // Como el 409 `yala_account_reverting` de `/sync/push`: la cuenta está volviendo a iCloud y la nube no acepta cambios.
      return { status: 409, body: { error: "cuenta_en_reversa" } };
    case "conflict":
      return { status: 409, body: { error: "conflicto" } };
    case "disabled":
      return { status: 409, body: { error: "escritura_apagada" } };
    case "rate":
      return { status: 429, body: { error: "limite" }, retryAfter: 60 };
    case "token":
    case "upstream":
      return { status: 503, body: { error: "no_disponible", motivo: e.error }, retryAfter: 30 };
  }
}
