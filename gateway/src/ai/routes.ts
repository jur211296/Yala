import { BUDGETS_SUGGEST_SCHEMA, CHAT_REWRITE_SCHEMA, INBOX_ENRICH_SCHEMA, RECEIPT_SPLIT_SCHEMA, STATEMENT_MATCH_SCHEMA, TEXT_PARSE_SCHEMA, withInstallments } from "./schemas";
import type { TaskId } from "./tasks";

/**
 * TABLA ÚNICA tarea → { proveedor, modelo, parámetros }.
 *
 * Cambiar el modelo de una tarea = editar su fila + `npm test` + deploy del Worker. Ninguna release.
 * La elección de cada fila sale del banco de calidad (`gateway/bench/`, informe en
 * `docs/ai-model-bench-2026-10.md`): primero calidad medida, después precio.
 *
 * Dos modos:
 * - `passthrough`: el cuerpo de la app sale BYTE A BYTE a OpenAI, como antes de la tabla. Solo se
 *   acepta el modelo de `allowedModels` (el que la app escribe hoy). Desde la sesión 2 solo lo usan lo que
 *   mandan versiones viejas sin huella reconocible (`insights.hero`, `legacy.passthrough`).
 * - `managed`: el gateway decide proveedor, modelo y parámetros; de la app solo usa los mensajes.
 *
 * Proveedor sin cabecera de tarea = solo OpenAI (Paso 0, D6): las versiones instaladas dicen al usuario
 * que la foto «se envía a OpenAI». `routeFor()` lo hace cumplir y un test lo fija.
 */

export type ProviderId = "openai" | "gemini" | "anthropic" | "workersai" | "xai";

export type ReasoningEffort = "none" | "minimal" | "low" | "medium" | "high";

export type ImageDetail = "low" | "high" | "auto";

export interface ImageParams {
  /** `detail` que se manda al proveedor (OpenAI: `image_url.detail`; Gemini: media resolution). */
  readonly detail: ImageDetail;
  /**
   * Lado mayor, en px, que el modelo elegido aprovecha. El gateway NO reescala (Paso 0, D7): es el
   * contrato para que la app reduzca la foto antes de subirla (sesión 2). `null` = sin límite propio.
   */
  readonly maxEdge: number | null;
}

export interface ChatParams {
  /** `undefined` = no se manda (default del proveedor). Los modelos de razonamiento la rechazan. */
  readonly temperature?: number;
  /** `undefined` = no se manda. Solo modelos de razonamiento. */
  readonly reasoningEffort?: ReasoningEffort;
  /** Tope de salida (`max_completion_tokens` / `maxOutputTokens` / `max_tokens`). */
  readonly maxOutputTokens?: number;
  readonly responseFormat: "json_object" | "text";
  /**
   * Esquema de la respuesta, para proveedores sin modo JSON libre (Anthropic) o si se quiere estricto.
   * Con OpenAI solo se usa si `strictSchema` es true; si no, `json_object` como hoy.
   */
  readonly jsonSchema?: { readonly name: string; readonly schema: Record<string, unknown> };
  readonly strictSchema?: boolean;
  readonly image?: ImageParams;
}

export interface ManagedRoute {
  readonly mode: "managed";
  readonly provider: ProviderId;
  readonly model: string;
  readonly params: ChatParams;
  /** Reintentos ante red/429/5xx. 0 en casi todas: con 8-20 s de presupuesto, reintentar es timeout. */
  readonly retries: number;
}

export interface PassthroughRoute {
  readonly mode: "passthrough";
  readonly allowedModels: readonly string[];
}

/** Parámetros de una transcripción gestionada (`voice.transcribe`, sesión 2). */
export interface TranscriptionParams {
  /** Cómo se pasa el idioma que elige la app: `languages[]` (gpt-transcribe) o `language` (whisper-1). */
  readonly languageField: "languages" | "language";
  /**
   * Cuántos términos del usuario (comercios y subcategorías que la app manda en `prompt`, uno por línea) se pasan como
   * `keywords[]`. 0 = ninguno (el modelo no los admite o el banco no los justifica).
   */
  readonly maxKeywords: number;
  /** Contexto fijo para el modelo (no lo manda la app). */
  readonly prompt?: string;
}

export interface TranscriptionRoute {
  readonly mode: "transcription";
  readonly provider: ProviderId;
  readonly model: string;
  readonly params: TranscriptionParams;
}

export type Route = ManagedRoute | PassthroughRoute | TranscriptionRoute;

/**
 * Tope de salida de las filas passthrough (2026-11-04). El cuerpo sigue saliendo byte a byte; si la app no fijó tope
 * (`max_tokens` / `max_completion_tokens`), el gateway antepone este campo y nada más (`withPassthroughCap`, handler).
 * Holgado a propósito: no hay banco de estas peticiones (versiones anteriores al 2026-10-03), y el máximo medido de
 * `gpt-4.1-mini` en la tarea más larga, la foto, fue 1431 tokens.
 */
export const PASSTHROUGH_MAX_OUTPUT_TOKENS = 4096;

const PASS_MINI: PassthroughRoute = { mode: "passthrough", allowedModels: ["gpt-4.1-mini"] };

/** Fila managed que reproduce la llamada de hoy con `gpt-4.1-mini`: se usa hasta que el banco de la tarea decida. */
function miniToday(params: ChatParams): ManagedRoute {
  return { mode: "managed", provider: "openai", model: "gpt-4.1-mini", params, retries: 0 };
}

/** Los tipos de comercio de la foto, en el orden del `enum VisionMerchantKind` de la app. */
export const PHOTO_MERCHANT_KINDS = [
  "supermarket", "restaurant", "delivery", "bar", "nightlife", "pharmacy", "health", "beauty", "personal_care",
  "clothing", "electronics", "home", "gifts", "fuel", "parking", "vehicle_service", "rideshare", "public_transport",
  "travel", "streaming", "software", "phone_internet", "utilities", "fitness", "sports", "education", "entertainment",
  "hobbies", "pet_store", "vet", "insurance", "bank_fee", "taxes", "rent",
] as const;

// Esquemas de las tres tareas = lo que parsea la app (ver bench/tasks/*.ts, que replica los parsers).
const PHOTO_SCHEMA = {
  name: "photo_read",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["imageType", "transactions", "confidence"],
    properties: {
      imageType: { type: "string", enum: ["single", "list", "receipt", "unknown"] },
      transactions: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: ["amount", "date", "merchant", "note", "currency", "payment", "account", "merchantKind"],
          properties: {
            amount: { type: ["number", "null"] },
            date: { type: ["string", "null"] },
            merchant: { type: ["string", "null"] },
            note: { type: ["string", "null"] },
            currency: { type: ["string", "null"] },
            // La cuenta sola al leer (2026-11-20): el medio de pago tal como sale en la imagen, y la cuenta que la IA
            // cree, copiada de la lista que manda la app (solo con la cuenta en la nube). La app decide primero con su
            // escalera y descarta un nombre que no exista. Una app que no los pide recibe null.
            payment: { type: ["string", "null"] },
            account: { type: ["string", "null"] },
            // Captura por foto (decisión 75, 2026-11-22): a qué se dedica el comercio según lo que la IA sabe de él. La
            // lista es el `enum VisionMerchantKind` de la app (lo fija `test/ai.photo-comercio.test.ts`); el teléfono la
            // traduce a una subcategoría del usuario. Ninguna categoría del usuario viaja en la petición.
            merchantKind: { type: ["string", "null"], enum: [...PHOTO_MERCHANT_KINDS, null] },
          },
        },
      },
      confidence: {
        type: "object",
        additionalProperties: false,
        required: ["overall", "imageType"],
        properties: { overall: { type: "number" }, imageType: { type: "number" } },
      },
    },
  },
} as const;

/** Una página de un estado de cuenta: lo de la foto más la tabla de compras en cuotas (YAL-715). */
export const STATEMENT_SCHEMA = withInstallments(PHOTO_SCHEMA, PHOTO_SCHEMA.schema.properties.transactions.items.properties.merchantKind);

const INTENT_SCHEMA = {
  name: "chat_intent",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["intent", "confidence"],
    properties: {
      intent: { type: "string", enum: ["ask", "register", "ambiguous"] },
      confidence: { type: "number" },
    },
  },
} as const;

const SUGGESTIONS_SCHEMA = {
  name: "chat_suggestions",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["suggestions"],
    properties: {
      suggestions: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: ["text", "icon"],
          properties: { text: { type: "string" }, icon: { type: "string" } },
        },
      },
    },
  },
} as const;

export const TASK_SCHEMAS = {
  "photo.read": PHOTO_SCHEMA,
  "chat.intent": INTENT_SCHEMA,
  "chat.suggestions": SUGGESTIONS_SCHEMA,
} as const;

/**
 * Las filas. Las tres primeras las decide el banco del 2026-10 (ver el informe para el porqué de cada
 * una); el resto sale como hoy.
 */
export const ROUTES: Readonly<Record<TaskId, Route>> = {
  // Banco del 2026-10-07 (docs/ai-model-bench-2026-10.md): 96 % estricto / 100 % en importe, fecha y número
  // de movimientos (dos pasadas, 26 fotos), frente al 42 % de gpt-4.1-nano. Lo que falla es la divisa de ¥ y zł,
  // que el prompt de la app no enseña. 0,53 USD por 1 000 fotos a resolución original; p95 6,7 s.
  // `maxEdge` 1536: la calidad es plana de 768 px al original; 1536 deja margen para papel gastado con un 38 %
  // menos de tokens. Hoy la app manda la original (el gateway no reescala); la sesión 2 la reduce.
  "photo.read": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: {
      reasoningEffort: "low",
      responseFormat: "json_object",
      jsonSchema: PHOTO_SCHEMA,
      image: { detail: "high", maxEdge: 1536 },
      // Tope (2026-11-04): el máximo medido con razonamiento son 2564 tokens (extractos de varias páginas,
      // results/2026-10-08-multipagina; p99 de las fotos sueltas 1121-2118). ×2 y redondeado: una lista larga no se corta.
      maxOutputTokens: 6000,
    },
    retries: 0,
  },
  // Una página de un estado de cuenta (2.4, YAL-707), por su texto digital o por su imagen. El modelo, el esfuerzo y el
  // esquema de `photo.read`, a propósito: cambiar de modelo es cosa del banco. Lo distinto: el tope de salida, porque una
  // página de 70-90 filas no cabe en 6000 tokens y el JSON salía cortado, y un reintento, porque la app espera 90 s por
  // estas páginas (20 s por una foto suelta). `gpt-6-luna` sin medir todavía con texto en vez de imagen.
  "statement.read": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: {
      reasoningEffort: "low",
      responseFormat: "json_object",
      jsonSchema: STATEMENT_SCHEMA,
      image: { detail: "high", maxEdge: 1536 },
      maxOutputTokens: 12000,
    },
    retries: 1,
  },
  // 100 % en 115 frases de 12 locales (y 100 % en la repetición); p95 2,0 s contra el corte de 8 s de la app;
  // 0,073 USD por 1 000, lo mismo que nano. Modelo de razonamiento: sin temperatura (no la admite).
  "chat.intent": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    // Tope (2026-11-04): p99 59 y máximo 86 tokens en 259 respuestas del banco; 200 da margen y acota el peor caso.
    params: { reasoningEffort: "none", responseFormat: "json_object", jsonSchema: INTENT_SCHEMA, maxOutputTokens: 200 },
    retries: 0,
  },
  // 100 % en 16 contextos de 12 idiomas, dos pasadas (nano: 96,9 %); p95 4,2 s contra el corte de 8 s;
  // 0,19 USD por 1 000.
  "chat.suggestions": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    // Tope (2026-11-04): p99 415 y máximo 415 tokens en 48 respuestas (validador: p99 359); ×2 y redondeado.
    params: { reasoningEffort: "none", responseFormat: "json_object", jsonSchema: SUGGESTIONS_SCHEMA, maxOutputTokens: 1000 },
    retries: 0,
  },

  // --- Sesión 2: el gateway decide también las de gpt-4.1-mini. Hasta que su banco elija, cada fila reproduce
  // EXACTAMENTE lo que la app manda hoy (modelo, temperatura y formato), así que pasar de passthrough a managed no
  // cambia la respuesta; lo único nuevo es el tope de salida, holgado. ---
  // Banco del 2026-10-07 (sesión 2; informe en gateway/bench/results/2026-10-07/REPORT-chat-y-nota.md): 100 % en 33
  // preguntas × 2 de 14 locales (criterio determinista de cifras e idioma + juez con 96–100 % de acuerdo con una muestra
  // puntuada a mano), frente al 98,5 % de gpt-4.1-mini; p95 2,1 s contra el corte de 20 s; 0,20 USD por 1 000 (mini:
  // 1,46). Tope: p99 de salida 67 tokens; 512 deja sitio a respuestas largas que el banco no tiene.
  "chat.answer": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "none", responseFormat: "text", maxOutputTokens: 512 },
    retries: 0,
  },
  // Yala IA en modo nube con el camino ampliado: MISMO modelo y parámetros que `chat.answer` (la sesión no cambia de
  // modelo; eso lo decide Jürgen). Lo distinto lo pone `ai/explore/`: las herramientas y el bucle. Con el flag
  // `AI_CLOUD_EXPLORE_ROLLOUT_PERCENT` a 0 sale exactamente como `chat.answer`.
  "chat.explore": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "none", responseFormat: "text", maxOutputTokens: 512 },
    retries: 0,
  },
  // 100 % en 14 reescrituras × 2 (igual que mini), p95 2,1 s contra el corte de 8 s, 0,056 USD por 1 000 (mini: 0,198).
  "chat.rewrite": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "none", responseFormat: "json_object", jsonSchema: CHAT_REWRITE_SCHEMA, maxOutputTokens: 300 },
    retries: 0,
  },
  // 97,7 % en 44 frases × 2 de 14 locales (mini: 90,9 %); sin razonar se queda en 85,7 %, por eso esfuerzo `low`. p95
  // 3,7 s; 0,146 USD por 1 000 (mini: 0,589). El tope cuenta el razonamiento: p99 373 tokens; 1500 cubre notas de 5
  // movimientos, que el banco no tiene. Lo que falla: jerga («18 lucas») y divisas que el prompt no enseña.
  // 2026-10-09: JSON estricto con el esquema de la app (antes, texto libre: una respuesta mal formada tumbaba el
  // registro) y prompt con las divisas del usuario; mismo modelo y esfuerzo. Alcanza también a las versiones instaladas.
  // 100 % en 51 frases × 2 (bench/results/2026-10-09/REPORT-text-parse.md), p95 7,2 s en serie, 0,22 USD por 1 000.
  "text.parse": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", jsonSchema: TEXT_PARSE_SCHEMA, strictSchema: true, maxOutputTokens: 1500 },
    retries: 0,
  },
  // Repartir un recibo en un grupo (2.3). Sin banco propio todavía: el modelo y el esfuerzo de `photo.read` (leer un
  // recibo es su caso «receipt», 96 % estricto) y JSON estricto como `text.parse`, porque la app decodifica el reparto
  // entero o nada. Tope: un recibo de 30 líneas son ~1 200 tokens de salida más el razonamiento `low`; ×2 y redondeado.
  "receipt.photo": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: {
      reasoningEffort: "low",
      responseFormat: "json_object",
      jsonSchema: RECEIPT_SPLIT_SCHEMA,
      strictSchema: true,
      image: { detail: "high", maxEdge: 1536 },
      maxOutputTokens: 6000,
    },
    retries: 0,
  },
  "receipt.voice": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", jsonSchema: RECEIPT_SPLIT_SCHEMA, strictSchema: true, maxOutputTokens: 4000 },
    retries: 0,
  },
  // Capa de IA liviana de la Bandeja (2.3.1): el modelo y el esfuerzo de la lectura del correo del banco
  // (`MAIL_READ_ROUTE`), que ya lee estos mismos cargos, y JSON estricto. Sin proveedor nuevo: OpenAI, como la política
  // nombra. Tope: el JSON cabe en ~120 tokens; con el razonamiento `low`, 600 como la lectura del correo. Banco del
  // 2026-12-02 (`bench/results/2026-12-02-bandeja-ia/`): 40/40 en 20 casos × 2 (nombre limpio 15 % → 100 %, pareja con su
  // planificado 77 % → 100 %), p50 1,8 s, 0,126 USD por 1 000. Detrás del interruptor `BANDEJA_IA` (handler.ts).
  "inbox.enrich": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", jsonSchema: INBOX_ENRICH_SCHEMA, strictSchema: true, maxOutputTokens: 600 },
    retries: 0,
  },
  // Banco de voz del 2026-10-07 (docs/ai-voice-bench-2026-10.md): de 15 variantes medidas, la que menos se equivoca.
  // Error por palabra 2,7 % con los términos del usuario (whisper-1: 9,0 %), comercio bien escrito en el 96,9 % de las
  // notas (75 %), mejor que whisper-1 en las 14 variantes de idioma; p95 1,2 s en serie; 0,27 USD por hora (0,36).
  // El prompt fijo pide cifras: sin él deja importes en letra («cincuenta y seis veinte») que la lectura de la nota no
  // entiende. Las versiones instaladas también ganan sin mandar términos (3,7 % frente a 6,7 % en limpio), y whisper-1
  // se apaga el 2027-02-26. OpenAI: sin segundo proveedor ni cambio en los textos de permisos.
  "voice.transcribe": {
    mode: "transcription",
    provider: "openai",
    model: "gpt-transcribe",
    params: {
      languageField: "languages",
      maxKeywords: 100,
      prompt: "Personal finance voice note. Write every amount with digits, for example 12.50, 56.20 or 1,250.",
    },
  },
  // La nota de un recibo de grupo: la misma transcripción que `voice.transcribe` (mismo banco); solo cambia el cubo.
  "receipt.transcribe": {
    mode: "transcription",
    provider: "openai",
    model: "gpt-transcribe",
    params: {
      languageField: "languages",
      maxKeywords: 100,
      prompt: "Personal finance voice note. Write every amount with digits, for example 12.50, 56.20 or 1,250.",
    },
  },
  // Banco del 2026-10-07 (gateway/bench/results/2026-10-07/REPORT-insights-y-tendencias.md). Ningún juez llegó al acuerdo
  // mínimo con la muestra a mano, así que deciden el criterio determinista (cero cifras inventadas, idioma, pantalla) y la
  // lectura a mano de las respuestas.
  // 90,6 % en 16 casos × 2 de 14 locales (mini: 56,3 %), cero cifras inventadas y una contradicción en 16 leídas; p95
  // 9,4 s contra el corte de 20 s; 0,48 USD por 1 000 (mini: 1,37). Tope: p99 1009 tokens con razonamiento, ×2.
  "insights.cards": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", maxOutputTokens: 2020 },
    retries: 0,
  },
  // Flujo de caja y desviaciones: todos los candidatos aciertan el 100 % sin contar el idioma; con él, gpt-6-luna iguala o
  // supera a mini (25 % y 21,4 %) por 3-4 veces menos (0,052 y 0,048 USD por 1 000). El idioma falla con todos porque el
  // prompt de la app no lo pide: ticket insights-cashflow-and-deviation-prompts-do-not-ask-for-the-language. Tope: p99 51-56
  // tokens; 256 da margen.
  "insights.cashflow": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "none", responseFormat: "json_object", maxOutputTokens: 256 },
    retries: 0,
  },
  "insights.deviation": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "none", responseFormat: "json_object", maxOutputTokens: 256 },
    retries: 0,
  },
  // Tendencias: solo Gemini 3.8 Flash y gpt-6.1-sol sacan el 100 % (mini: 68,8 %; gpt-6-luna: 68,8 %). Gana Gemini, que no
  // se puede encender todavía (ver PREPARED_ROUTES), así que sirve la mejor de OpenAI: primero calidad, aunque cueste más
  // (4,49 USD por 1 000 frente a 0,60; la app guarda el resumen 24 h). p95 9,8 s. Tope: p99 510 tokens con razonamiento,
  // ×2. gpt-6.1-sol no admite esfuerzo `none`.
  "trends.summary": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6.1-sol",
    params: { reasoningEffort: "low", responseFormat: "json_object", maxOutputTokens: 1020 },
    retries: 0,
  },
  // Gastos hormiga Pro (2.3, ticket insights-ant-expenses-ai-version-for-pro): SIN banco todavía. Misma fila que
  // insights.cards (mismo modelo y esfuerzo) porque la tarea es de la misma familia: leer agregados y escribir una frase,
  // más juntar ids. Tope: 40 grupos como mucho en `merges` + una frase ≈ 250 tokens de salida; con el razonamiento, 800.
  // Pasarla por el banco antes de cambiarla.
  "insights.ants": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", maxOutputTokens: 800 },
    retries: 0,
  },
  // 97,9 % en 32 casos inventados × 3 (23-dic-2026), 0 pares inventados y 2 perdidos; p95 2,8 s contra los 12 s que espera la
  // app; 0,11 USD por 1 000. Sin reintento.
  "statement.match": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", jsonSchema: STATEMENT_MATCH_SCHEMA, strictSchema: true, maxOutputTokens: 2500 },
    retries: 0,
  },
  // Presupuestos y avisos con IA (2.4, lote 3): SIN banco todavía. Misma familia que insights.ants (leer agregados, elegir
  // entre ids que manda la app y escribir una frase por cada uno), así que la misma fila, con JSON estricto: la app solo
  // acepta ids que mandó. Tope: como mucho 8 candidatas × ~40 tokens + el consejo ≈ 400; con el razonamiento, 900.
  // Pasarla por el banco antes de cambiarla.
  "budgets.suggest": {
    mode: "managed",
    provider: "openai",
    model: "gpt-6-luna",
    params: { reasoningEffort: "low", responseFormat: "json_object", jsonSchema: BUDGETS_SUGGEST_SCHEMA, strictSchema: true, maxOutputTokens: 900 },
    retries: 0,
  },
  // Solo las mandan versiones anteriores al 2026-10-03 o peticiones sin huella: salen byte a byte como siempre.
  // `gpt-4.1-mini` no tiene apagado anunciado (developers.openai.com/api/docs/deprecations, 2026-10-07).
  "insights.hero": PASS_MINI,
  "legacy.passthrough": PASS_MINI,
};

/**
 * Filas que el banco eligió y todavía NO se pueden encender: son de otro proveedor y falta lo que pide el paso 7 de
 * `ai-every-call-sends-its-task-and-passes-the-bench` (textos de permisos y consentimiento en los 16 idiomas, la
 * política de privacidad web publicada, DPA y nivel de pago, la clave como secret del Worker y su `LEGACY_OVERRIDES` de
 * OpenAI). No las lee ningún código: encender una = moverla a `ROUTES` y poner en `LEGACY_OVERRIDES` la fila de OpenAI
 * que hoy está en `ROUTES`.
 *
 * **Primero la política**: `test/ai.policy-providers.test.ts` se pone rojo si una fila activa usa un proveedor que la
 * lista de proveedores de la política web (`Web/src/i18n/translations.ts`, seis idiomas) no nombra. Se actualiza y se
 * publica la política (rama 1.0) ANTES de encender; nunca se relaja el test para encender.
 */
export const PREPARED_ROUTES: Readonly<Partial<Record<TaskId, ManagedRoute>>> = {
  // Tendencias, banco del 2026-10-07: 100 % como gpt-6.1-sol, a un tercio del precio (1,47 USD por 1 000; ~2,95 desde el
  // 2027-01-01) y la mitad de latencia (p95 4,2 s). Hubo 429 y 503 en el banco. Apagado anunciado: sin comprobar.
  "trends.summary": {
    mode: "managed",
    provider: "gemini",
    model: "gemini-3.8-flash",
    params: { temperature: 0.4, reasoningEffort: "low", responseFormat: "json_object", maxOutputTokens: 460 },
    retries: 0,
  },
};

/**
 * Filas que sustituyen a las de `ROUTES` cuando la petición llega SIN cabecera de tarea (versiones
 * instaladas). Vacío mientras todas las filas managed sean de OpenAI. Si la sesión 2 pone otro proveedor
 * en una tarea, aquí va el mejor de OpenAI para esa tarea: esas versiones prometen OpenAI en su texto.
 */
export const LEGACY_OVERRIDES: Readonly<Partial<Record<TaskId, ManagedRoute>>> = {};

export function routeFor(task: TaskId, viaHeader: boolean, table: Readonly<Record<TaskId, Route>> = ROUTES,
  legacy: Readonly<Partial<Record<TaskId, ManagedRoute>>> = LEGACY_OVERRIDES): Route {
  const route = viaHeader ? table[task] : (legacy[task] ?? table[task]);
  if (!viaHeader && route.mode !== "passthrough" && route.provider !== "openai") {
    // Defensa en profundidad: la tabla está mal y una versión que promete OpenAI saldría a otro sitio.
    throw new Error(`routeFor: ${task} sin cabecera resuelve a ${route.provider}; falta su LEGACY_OVERRIDE de OpenAI`);
  }
  return route;
}
