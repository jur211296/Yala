import { INBOX_ENRICH_SCHEMA } from "../../src/ai/schemas";
import { gradeInboxEnrich, inboxEnrichBody, type InboxEnrichCase } from "../lib/bandejaIA";
import type { BenchTask } from "./types";

/**
 * `inbox.enrich` — capa de IA liviana de la Bandeja (2.3.1). Parámetros de la fila: JSON estricto con
 * `INBOX_ENRICH_SCHEMA`, como `ROUTES["inbox.enrich"]`. Cada caso guarda además lo que daba la regla sin IA
 * (`reglas`), para el antes y el después.
 */
export const inboxEnrichTask: BenchTask<InboxEnrichCase> = {
  name: "inbox.enrich",
  baseParams: { temperature: 0, responseFormat: "json_object", jsonSchema: INBOX_ENRICH_SCHEMA, strictSchema: true },
  body: (c) => inboxEnrichBody(c),
  grade: (content, c) => gradeInboxEnrich(content, c),
};
