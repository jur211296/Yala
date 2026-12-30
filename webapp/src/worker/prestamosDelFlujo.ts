/**
 * Los pagos entre tú y cada persona a la que prestaste o que te prestó, para el Flujo de caja (EST-68). Los importes van cifrados:
 * los da el gateway, con el token de la persona. La marca de préstamo va en claro y dice qué grupos hace falta leer.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import type { ToolContext } from "../../../shared-core/src/toolCore";
import { unGrupo, type GroupsReaderBinding, type WebGroupRows } from "./groups";
import type { LectorDePrestamos, PagosConPersona } from "./lecturas/flujoPrestamos";
import { sinPermiso } from "./lecturas/bandeja";

const texto = (v: unknown) => (typeof v === "string" ? v : v == null ? "" : String(v));
const si = (v: unknown) => v === true || v === "true";

/** Sin el binding de Grupos no hay de dónde leerlos. */
export const lectorDePrestamos = (ctx: ToolContext, binding: GroupsReaderBinding | undefined, token: string): LectorDePrestamos | undefined =>
  binding &&
  (async () => {
    const grupos = await Promise.all((await gruposConPrestamos(ctx)).map((id) => unGrupo(binding, token, id)));
    return grupos.flatMap((g) => (g ? [conLaPersona(g)] : []));
  });

/** Una nube sin la columna `is_loan` no tiene ninguno. */
async function gruposConPrestamos(ctx: ToolContext): Promise<string[]> {
  try {
    const { rows } = await ctx.reader.all<{ group_id: string }>("split_settlements", [["select", "group_id"], NOT_DELETED, ["is_loan", "is.true"], ["order", "group_id.asc,sync_id.asc"]]);
    return [...new Set(rows.map((r) => r.group_id))];
  } catch (e) {
    if (sinPermiso(e)) return [];
    throw e;
  }
}

/** El grupo es de dos: lo que no es tuyo es de la misma persona (`PrestamosEnFlujo.filas`). */
function conLaPersona(g: WebGroupRows): PagosConPersona {
  const otra = g.members.find((m) => texto(m.member_key) !== g.me);
  return {
    nombre: texto(otra?.display_name).trim(),
    pagos: g.settlements
      .filter((s) => si(s.is_confirmed) && (texto(s.from_member_key) === g.me) !== (texto(s.to_member_key) === g.me))
      .map((s) => ({
        id: texto(s.sync_id),
        deMi: texto(s.from_member_key) === g.me,
        importe: Number(texto(s.amount)) || 0,
        divisa: texto(s.currency_code).trim().toUpperCase(),
        fecha: texto(s.date),
        esPrestamo: si(s.is_loan),
        fechaAcordada: texto(s.loan_due_date) || null,
        nota: texto(s.note).trim() || null,
      })),
  };
}
