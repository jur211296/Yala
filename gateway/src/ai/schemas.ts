/**
 * Esquemas de respuesta de las tareas de la sesión 2 · chat y nota, con la forma de `TASK_SCHEMAS`
 * (`routes.ts`): `{ name, schema }`. Son lo que parsea la app, ni más ni menos (ver `bench/lib/textParse.ts` y
 * `bench/lib/chatRewrite.ts`, que replican sus parsers).
 *
 * Para qué: un proveedor sin modo «JSON libre» (Anthropic) solo garantiza JSON con un esquema
 * (`output_config.format`); con OpenAI solo se usan si la fila pide `strictSchema`.
 */

/** `LLMMultipleResponse` de `TranscriptionParserService`: `note` e `isExpense` obligatorios, `confidence` con sus cinco números. */
export const TEXT_PARSE_SCHEMA = {
  name: "text_parse",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["transactions"],
    properties: {
      transactions: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: ["amount", "date", "note", "isExpense", "subcategoryHint", "tagHints", "currencyHint", "paymentHint", "account", "confidence"],
          properties: {
            amount: { type: ["number", "null"] },
            date: { type: ["string", "null"] },
            note: { type: "string" },
            isExpense: { type: "boolean" },
            subcategoryHint: { type: ["string", "null"] },
            tagHints: { type: "array", items: { type: "string" } },
            currencyHint: { type: ["string", "null"] },
            // Las palabras del medio de pago que dijo el usuario («yape», «tarjeta»), o null (card v466, 2026-11-04). Las
            // versiones instaladas lo ignoran al decodificar; la app nueva elige la cuenta con él.
            paymentHint: { type: ["string", "null"] },
            // La cuenta que cree la IA, copiada de la lista que manda el chat (parte 2 de la cuenta sola al leer,
            // 2026-11-21), o null. Sin lista (voz, Siri, versiones instaladas) el modelo da null y la app lo ignora.
            account: { type: ["string", "null"] },
            confidence: {
              type: "object",
              additionalProperties: false,
              required: ["amount", "date", "merchant", "subcategory", "tags"],
              properties: {
                amount: { type: "number" },
                date: { type: "number" },
                merchant: { type: "number" },
                subcategory: { type: "number" },
                tags: { type: "number" },
              },
            },
          },
        },
      },
    },
  },
} as const;

/** `SuggestionsRewriterService.parseRewritten`: `{ "suggestions": [String] }`, no vacío. */
export const CHAT_REWRITE_SCHEMA = {
  name: "chat_rewrite",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["suggestions"],
    properties: { suggestions: { type: "array", items: { type: "string" } } },
  },
} as const;

/**
 * `ReceiptSplitResponse` de `ReceiptSplitService` (repartir un recibo en un grupo, 2.3): las líneas del recibo y, por
 * línea, los nombres tal como los escribió la persona en la frase («Ana», `@me` para «yo», `@all` para «todos»). Las
 * mismas claves para foto (`receipt.photo`) y voz (`receipt.voice`).
 *
 * Desde la 2.4 (YAL-908, Jürgen, 30-dic-2026) la app manda también los NOMBRES de las personas de la boleta cuando hay
 * una frase que interpretar, y la IA dice en `assigned` a cuál corresponde cada línea. Solo nombres, para esta llamada:
 * aquí no se guardan ni se registran.
 */
export const RECEIPT_SPLIT_SCHEMA = {
  name: "receipt_split",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["merchant", "currency", "printedTotal", "lines"],
    properties: {
      merchant: { type: ["string", "null"] },
      currency: { type: ["string", "null"] },
      printedTotal: { type: ["number", "null"] },
      lines: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: ["description", "amount", "kind", "people", "chargeSplit", "assigned"],
          properties: {
            description: { type: "string" },
            amount: { type: "number" },
            kind: { type: "string", enum: ["item", "tip", "tax", "service", "discount"] },
            people: { type: "array", items: { type: "string" } },
            // Cómo se reparte una propina, un servicio o un impuesto según la frase (QA guiado de la 2.3 build 13,
            // 30-nov-2026: «propina a partes iguales» acababa en proporción): "equal" o "proportional", y null si la
            // frase no lo dice o la línea es un consumo o un descuento. La app lo lee opcional: sin él (gateway de
            // antes), sigue en proporción.
            chargeSplit: { type: ["string", "null"], enum: ["equal", "proportional", null] },
            // A quién corresponde la línea, elegido de la lista de personas que mandó la app: nombres copiados de esa
            // lista, "@me", "@all" o "?Nombre" si no está en ella o hay duda. null sin lista (la web y las versiones de
            // la app anteriores a la 2.4, que ignoran el campo). La app descarta todo nombre que no esté en su lista.
            assigned: { type: ["array", "null"], items: { type: "string" } },
          },
        },
      },
    },
  },
} as const;

/**
 * `BandejaIARespuesta` de la app (capa de IA liviana de la Bandeja, 2.3.1, `inbox.enrich`). Todos obligatorios y
 * nullables: el nombre limpio del comercio, la subcategoría y la cuenta copiadas de las listas de la persona, y el id
 * de la candidata (un planificado cercano, «p1»…) que es este mismo pago, cada uno con su confianza.
 */
export const INBOX_ENRICH_SCHEMA = {
  name: "inbox_enrich",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["merchant_name", "subcategory", "subcategory_confidence", "account", "account_confidence", "match", "match_confidence"],
    properties: {
      merchant_name: { type: ["string", "null"] },
      subcategory: { type: ["string", "null"] },
      subcategory_confidence: { type: "number" },
      account: { type: ["string", "null"] },
      account_confidence: { type: "number" },
      match: { type: ["string", "null"] },
      match_confidence: { type: "number" },
    },
  },
} as const;

/**
 * `PresupuestosIARespuesta` de la app (Presupuestos y avisos con IA 2.4, lote 3, `budgets.suggest`). La app manda las
 * candidatas ya calculadas (ajustes de límite y presupuestos nuevos, cada una con su `id` y su cifra) y la IA devuelve
 * cuáles propone, en orden, con su porqué; `advice` es la frase de consejero (o null). Sin cifras propias: la app
 * descarta todo `id` que no mandó y usa siempre su propia cifra.
 */
export const BUDGETS_SUGGEST_SCHEMA = {
  name: "budgets_suggest",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["suggestions", "advice"],
    properties: {
      suggestions: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: ["id", "reason"],
          properties: {
            id: { type: "string" },
            reason: { type: "string" },
          },
        },
      },
      advice: { type: ["string", "null"] },
    },
  },
} as const;

/**
 * `ConciliadorIA.Respuesta` de la app (conciliador 2.4, YAL-712, `statement.match`). La app manda solo lo que quedó sin
 * pareja al comparar el estado de cuenta: cobros del banco (`b…`) y registros de Yala (`y…`). La IA devuelve qué pares
 * pueden ser el mismo gasto, con su confianza y un motivo de una lista cerrada: la frase la escribe la app en su idioma. La
 * app descarta los ids que no mandó, los repetidos y los pares que no cumplen sus reglas de fecha y monto.
 */
export const STATEMENT_MATCH_REASONS = ["settlement_delay", "merchant_alias", "tip_or_adjustment", "exchange_rate"] as const;

export const STATEMENT_MATCH_SCHEMA = {
  name: "statement_match",
  schema: {
    type: "object",
    additionalProperties: false,
    required: ["pairs"],
    properties: {
      pairs: {
        type: "array",
        items: {
          type: "object",
          additionalProperties: false,
          required: ["bank_id", "yala_id", "confidence", "reason"],
          properties: {
            bank_id: { type: "string" },
            yala_id: { type: "string" },
            confidence: { type: "number" },
            reason: { type: "string", enum: [...STATEMENT_MATCH_REASONS] },
          },
        },
      },
    },
  },
} as const;

/**
 * `VisionInstallment` de la app (cuotas de la conciliación, 2.4, YAL-715): una fila de la tabla aparte de compras en cuotas
 * que traen algunos estados de cuenta de tarjeta. Van en `installments`, nunca en `transactions`: el importe original no es
 * un gasto del mes. Lo que la tabla no dice es `null`; la app no inventa el interés ni la fecha.
 */
export const STATEMENT_INSTALLMENT_FIELDS = [
  "purchaseDate", "merchant", "originalAmount", "current", "total", "principal", "interest", "monthlyAmount", "currency", "merchantKind",
] as const;

/**
 * El esquema de `statement.read`: el de la foto más `installments`. No es obligatorio: una respuesta sin él se lee como
 * antes, y la foto suelta (`photo.read`) no lo lleva.
 */
export function withInstallments<S extends { readonly schema: { readonly properties: Record<string, unknown> } }>(photo: S, merchantKind: unknown) {
  const text = { type: ["string", "null"] };
  const number = { type: ["number", "null"] };
  const fields: Record<(typeof STATEMENT_INSTALLMENT_FIELDS)[number], unknown> = {
    purchaseDate: text,
    merchant: text,
    originalAmount: number,
    current: { type: ["integer", "null"] },
    total: { type: ["integer", "null"] },
    principal: number,
    interest: number,
    monthlyAmount: number,
    currency: text,
    merchantKind,
  };
  return {
    name: "statement_read",
    schema: {
      ...photo.schema,
      properties: {
        ...photo.schema.properties,
        installments: {
          type: ["array", "null"],
          items: { type: "object", additionalProperties: false, required: [...STATEMENT_INSTALLMENT_FIELDS], properties: fields },
        },
      },
    },
  };
}

export const CHAT_AND_NOTE_SCHEMAS = {
  "text.parse": TEXT_PARSE_SCHEMA,
  "chat.rewrite": CHAT_REWRITE_SCHEMA,
  "receipt.photo": RECEIPT_SPLIT_SCHEMA,
  "receipt.voice": RECEIPT_SPLIT_SCHEMA,
  "inbox.enrich": INBOX_ENRICH_SCHEMA,
  "budgets.suggest": BUDGETS_SUGGEST_SCHEMA,
  "statement.match": STATEMENT_MATCH_SCHEMA,
} as const;
