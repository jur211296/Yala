/**
 * Qué herramientas ofrece el conector en `tools/list`, sacado del código y no escrito a mano (2026-12-03, lote D de
 * hallazgos de 2.3.1). Las pruebas contaban «seis» y luego «ocho» a pelo: la de OAuth contra staging siguió esperando
 * seis cuando staging ya ofrecía las de la Bandeja, y se puso en rojo sin que nada estuviera mal.
 *
 * La regla es la de `buildServer` (`src/server.ts`): siempre las de lectura de `TOOLS`; y, si la conexión se aprobó
 * con permiso de Bandeja y la cola está enlazada, además `ver_bandeja` y `apuntar_movimiento`, las dos juntas o
 * ninguna. Añadir una herramienta al núcleo la añade aquí sola.
 */
import { INBOX_TOOL_NAME } from "../src/inboxTool";
import { TOOLS } from "../src/tools";
import { WRITE_TOOL_NAME } from "../src/writeTool";

/** Las de solo lectura, ordenadas. */
export const READ_TOOL_NAMES: readonly string[] = TOOLS.map((t) => t.name).sort();

/** Las que llegan con el permiso de Bandeja, ordenadas. */
export const DRAFT_TOOL_NAMES: readonly string[] = [INBOX_TOOL_NAME, WRITE_TOOL_NAME].sort();

/** Lo que `tools/list` tiene que devolver, ordenado, según la conexión pueda dejar borradores o no. */
export function expectedToolNames(canDraft: boolean): string[] {
  return [...READ_TOOL_NAMES, ...(canDraft ? DRAFT_TOOL_NAMES : [])].sort();
}

/**
 * Para staging, donde la prueba no sabe de antemano si la conexión quedó con permiso de Bandeja: los nombres tienen
 * que ser una de las dos listas válidas. Devuelve cuál (`"lectura"` o `"bandeja"`), o `null` si no casa con ninguna.
 */
export function toolSetKind(names: readonly string[]): "lectura" | "bandeja" | null {
  const got = [...names].sort().join(",");
  if (got === expectedToolNames(false).join(",")) return "lectura";
  if (got === expectedToolNames(true).join(",")) return "bandeja";
  return null;
}
