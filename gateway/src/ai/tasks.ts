import type { Category } from "../policy";

/**
 * Catálogo de TAREAS de IA de Yala: el nombre con el que la app dirá qué pide.
 *
 * Contrato con la app (sesión 2 de `ai-model-choice-lives-in-the-app-binary`):
 *   cabecera `X-Yala-Task: <tarea>`, valor = una clave de `TASKS` (minúsculas, `area.accion`).
 * Con cabecera, el gateway elige proveedor, modelo y parámetros según `ROUTES` (routes.ts).
 * Sin cabecera (todas las versiones instaladas hasta la sesión 2), la tarea se DEDUCE (resolve.ts).
 *
 * `category` es el cubo de cuota de la tarea. Con la cabecera, el cubo SALE DE LA TAREA (sesión 2): la app ya
 * no lo elige. Si además llega un `X-Yala-Category` que no casa, se rechaza (un cliente mal cableado se ve en
 * vez de contar contra otro cubo).
 *
 * `legacyModel` es el modelo que la app escribe hoy en el cuerpo para esa tarea: sirve para deducir
 * sin cabecera y, en las rutas `passthrough`, es el único modelo aceptado.
 */
export const TASK_HEADER = "X-Yala-Task";

export type Endpoint = "chat" | "transcription";

export interface TaskInfo {
  readonly category: Category | null; // null = cualquiera (solo `legacy.passthrough`)
  readonly endpoint: Endpoint;
  readonly legacyModel: string;
  /** Dónde vive la llamada en la app (para quien lea un log o la tabla). */
  readonly source: string;
  /**
   * Tope del cuerpo de la petición, en bytes (sesión 2, `gateway-proxies-any-model-and-any-length`). Medido con
   * margen sobre lo que manda la app: el texto cabe en decenas de KB; la foto, reducida a 1536 px, en ~1 MB de
   * base64. Las versiones instaladas mandan la foto ORIGINAL: una de 48 MP pasa a JPEG de ~15 MB y a ~20 MB en base64,
   * así que el tope de la foto va holgado (32 MB) para no romperles lo que hoy funciona.
   */
  readonly maxBodyBytes: number;
  /** La petición tiene que traer una imagen (si no, es otra cosa colándose en el cubo de visión). */
  readonly requiresImage?: boolean;
  /**
   * La tarea admite una página SIN imagen: su texto digital. Entonces el prompt de sistema tiene que ser el extractor de
   * la foto (`FINGERPRINTS["photo.read"]`) y el cuerpo cabe en este tope, en bytes: el cubo de visión no sirve para chatear.
   */
  readonly textOnlyMaxBytes?: number;
  /** Sin Pro, el cubo en el que cuenta si no es el de `category`. No cambia lo que declara el cliente (`resolve.ts`). */
  readonly freeQuota?: Category;
  /**
   * Solo la deduce el gateway: ninguna app la manda en `X-Yala-Task` (son nombres de versiones viejas o de
   * peticiones sin huella). Con cabecera, se tratan como tarea desconocida.
   */
  readonly deducedOnly?: boolean;
  /** Qué hace con el cupo de una nota de voz (D7): transcribir abre la nota; leerla la cierra sin gastar otro uso. */
  readonly notePairing?: "grant" | "consume";
}

const KB = 1024;
const MB = 1024 * KB;

export const TASKS = {
  // --- Las tres de gpt-4.1-nano (apagado el 2026-10-23): las enruta la tabla desde la sesión 1 ---
  "photo.read": { category: "vision", endpoint: "chat", legacyModel: "gpt-4.1-nano", source: "ImageVisionService.analyze", maxBodyBytes: 32 * MB, requiresImage: true },
  // Una página de un estado de cuenta (2.4, YAL-707): su texto digital si el PDF lo trae, o su imagen si está escaneado.
  // Mismas reglas y misma respuesta que `photo.read`, y con Pro mismo cubo (sin Pro, `freeQuota`); lo distinto (más salida y un reintento) vive en su fila.
  // Siempre llega con cabecera: las versiones instaladas siguen mandando la imagen a `photo.read`.
  // La respuesta añade `installments`, la tabla aparte de compras en cuotas (YAL-715), que la foto no lleva.
  "statement.read": { category: "vision", endpoint: "chat", legacyModel: "gpt-4.1-nano", source: "ImageVisionService.analyzeStatementPage", maxBodyBytes: 32 * MB, textOnlyMaxBytes: 256 * KB, freeQuota: "statement" },
  "chat.intent": { category: "suggestions", endpoint: "chat", legacyModel: "gpt-4.1-nano", source: "ChatIntentClassifierService.classifyWithLLM", maxBodyBytes: 32 * KB },
  "chat.suggestions": { category: "suggestions", endpoint: "chat", legacyModel: "gpt-4.1-nano", source: "ChatSuggestionsLLMService.generate", maxBodyBytes: 128 * KB },

  // --- Las de gpt-4.1-mini y whisper-1: el gateway decide desde la sesión 2 ---
  "chat.answer": { category: "chat", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "ChatAssistantService.runAskFlow", maxBodyBytes: 512 * KB },
  // Yala IA en modo nube con el camino ampliado (`docs/ai-cloud-vs-private-2026-10.md`): la misma pregunta que
  // `chat.answer`, y el gateway le da al modelo herramientas que leen las tablas del usuario (`ai/explore/`). Solo la
  // pide una app con el flag encendido; nunca se deduce. Mismo cubo que `chat.answer`: una pregunta es un uso.
  "chat.explore": { category: "chat", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "ChatAssistantService.runAskFlow (modo nube, camino ampliado)", maxBodyBytes: 512 * KB },
  "chat.rewrite": { category: "suggestions", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "SuggestionsRewriterService", maxBodyBytes: 128 * KB },
  "text.parse": { category: "voice", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "TranscriptionParserService.parseMultiple", maxBodyBytes: 128 * KB, notePairing: "consume" },
  "voice.transcribe": { category: "voice", endpoint: "transcription", legacyModel: "whisper-1", source: "VoiceTranscriptionService", maxBodyBytes: 26 * MB, notePairing: "grant" },
  // Repartir un recibo en un grupo (2.3): líneas del recibo + frase de quién comió qué. La foto gasta foto y la nota gasta
  // nota (la de voz se transcribe antes con `voice.transcribe`, que abre la nota). `legacyModel` no se usa: ninguna
  // versión instalada la manda, siempre llega con cabecera.
  "receipt.photo": { category: "receipt", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "ReceiptSplitService.readPhoto", maxBodyBytes: 32 * MB, requiresImage: true },
  "receipt.voice": { category: "receipt", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "ReceiptSplitService.readNote", maxBodyBytes: 128 * KB, notePairing: "consume" },
  // La nota de un recibo se transcribe con su propia tarea para contar en `receipt` y no en la prueba de voz de personal.
  "receipt.transcribe": { category: "receipt", endpoint: "transcription", legacyModel: "whisper-1", source: "VoiceTranscriptionService (repartir un recibo)", maxBodyBytes: 26 * MB, notePairing: "grant" },
  // Capa de IA liviana de la Bandeja (2.3.1): un cargo de Apple Pay, del aviso o del correo del banco, con las listas de
  // la persona y los planificados cercanos; devuelve el nombre limpio, la categoría, la cuenta y con qué planificado se
  // junta. Siempre llega con cabecera: ninguna versión instalada la manda. Detrás del interruptor `BANDEJA_IA`.
  "inbox.enrich": { category: "inbox", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "BandejaIAServicio.ordenar", maxBodyBytes: 64 * KB },
  // Conciliador (2.4, YAL-712): qué cobros del banco sin pareja son un registro de Yala con otra fecha, otro nombre o casi
  // el mismo monto. Solo viaja lo que sobró de la comparación, nunca lo que ya cuadró. En el cubo `inbox` (casar cargos,
  // gratis con cupo diario): en `vision` gastaría una de las 5 fotos de prueba de quien usa su conciliación de regalo. Sin
  // el interruptor `BANDEJA_IA`, que es solo de `inbox.enrich`. Siempre llega con cabecera.
  "statement.match": { category: "inbox", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "ConciliadorIAServicio.pedir", maxBodyBytes: 64 * KB },
  "insights.cards": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "InsightsLLMService.generateInsights", maxBodyBytes: 256 * KB },
  "insights.cashflow": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "InsightsLLMService.generateCashFlowInsight", maxBodyBytes: 128 * KB },
  "insights.deviation": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "InsightsLLMService.generateDeviationInsight", maxBodyBytes: 128 * KB },
  "trends.summary": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "TrendsAIService.generate", maxBodyBytes: 256 * KB },
  // Gastos hormiga Pro (2.3): qué compras pequeñas son la misma tienda escrita de otra forma, y un consejo corto.
  // Siempre llega con cabecera: ninguna versión instalada la manda.
  "insights.ants": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "AntExpensesAIService.generate", maxBodyBytes: 128 * KB },
  // Presupuestos y avisos con IA (2.4, lote 3): qué ajustes de límite y qué presupuestos nuevos proponer, con su porqué.
  // Las cifras las calcula la app; la IA elige entre las candidatas que recibe y escribe la razón. Pro (cubo `insights`).
  // Siempre llega con cabecera: ninguna versión instalada la manda.
  "budgets.suggest": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "InsightsLLMService.generateBudgetSuggestions", maxBodyBytes: 128 * KB },
  // Retirada de la app el 2026-10-03 (5c12ffcd3); las versiones instaladas anteriores aún la mandan.
  "insights.hero": { category: "insights", endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "InsightsLLMService.generateHeroMessage (versiones anteriores al 2026-10-03)", maxBodyBytes: 256 * KB, deducedOnly: true },
  // Cualquier petición con gpt-4.1-mini que ninguna huella reconoce: sale exactamente como hoy.
  "legacy.passthrough": { category: null, endpoint: "chat", legacyModel: "gpt-4.1-mini", source: "petición con gpt-4.1-mini sin huella conocida", maxBodyBytes: 512 * KB, deducedOnly: true },
} as const satisfies Record<string, TaskInfo>;

export type TaskId = keyof typeof TASKS;

export function isTaskId(value: string): value is TaskId {
  return Object.prototype.hasOwnProperty.call(TASKS, value);
}

/** Las tareas que una app puede nombrar en `X-Yala-Task` (las de `TASKS` menos las que solo se deducen). */
export function isHeaderTask(value: string): value is TaskId {
  return isTaskId(value) && !(TASKS[value] as TaskInfo).deducedOnly;
}

/** Formato del valor de la cabecera: `area.accion` en minúscula. Validar antes de mirar el catálogo. */
export const TASK_HEADER_PATTERN = /^[a-z]+(\.[a-z]+)+$/;
