import { STATEMENT_MATCH_SCHEMA } from "../../src/ai/schemas";
import { gradeMatch, matchBody, type MatchCase } from "../lib/conciliadorIA";
import type { BenchTask } from "./types";

/** `statement.match` — conciliador con IA (2.4, YAL-712). Parámetros de la fila: JSON estricto con su esquema. */
export const statementMatchTask: BenchTask<MatchCase> = {
  name: "statement.match",
  baseParams: { temperature: 0, responseFormat: "json_object", jsonSchema: STATEMENT_MATCH_SCHEMA, strictSchema: true },
  body: (c) => matchBody(c),
  grade: (content, c) => gradeMatch(content, c),
};
