/** El reparto de un pago que se comparte con un grupo, sin pantalla: lo escrito, lo guardado y lo que se manda (PAGO-24). */
import { enOrden } from "../../../../../shared-core/src/logic/groupSplit";
import { memberRefResolver } from "../../../../../shared-core/src/logic/groupMemberRef";
import { partesDeReparto, type TipoDeReparto } from "../../../worker/repartoDePago";
import type { DatosPago, GrupoDetalle, PagoEditable } from "../api";
import { numeroDe } from "../formulario";

/** Lo que se escribe en el formulario; las personas, por su clave en el grupo. */
export interface CompartidoEscrito {
  grupo: string;
  divisa: string;
  tipo: TipoDeReparto;
  participantes: string[];
  valores: Record<string, string>;
}

type Miembros = Pick<GrupoDetalle, "id" | "miembros" | "ordenReparto">;

export const divisaDelGrupo = (g: Pick<GrupoDetalle, "unaSolaMoneda" | "divisa" | "divisas">): string => g.unaSolaMoneda ?? g.divisa ?? g.divisas[0] ?? "USD";

/** Al elegir un grupo: entre todos y a partes iguales, como la app. */
export const compartidoNuevo = (g: Miembros & Pick<GrupoDetalle, "unaSolaMoneda" | "divisa" | "divisas">): CompartidoEscrito => ({
  grupo: g.id,
  divisa: divisaDelGrupo(g),
  tipo: "equal",
  participantes: g.miembros.map((m) => m.clave),
  valores: {},
});

/** El reparto guardado. Quien ya no está en el grupo no entra: hay que volver a decidir entre quiénes se divide. */
export async function compartidoGuardado(c: NonNullable<PagoEditable["compartido"]>, divisa: string, g: Miembros): Promise<CompartidoEscrito> {
  const claves = g.miembros.map((m) => m.clave);
  const clave = await memberRefResolver(g.id, claves);
  const vivas = new Set(claves);
  return {
    grupo: g.id,
    divisa,
    tipo: c.tipo,
    participantes: c.participantes.map(clave).filter((x) => vivas.has(x)),
    valores: Object.fromEntries(Object.entries(c.valores).flatMap(([ref, v]) => (vivas.has(clave(ref)) ? [[clave(ref), String(v)]] : []))),
  };
}

const deNumeros = (c: CompartidoEscrito) => (c.tipo === "equal" ? {} : Object.fromEntries(c.participantes.map((p) => [p, numeroDe(c.valores[p] ?? "") ?? 0])));

/** Quienes participan: en los modos con valor, quien no tiene nada escrito no entra (`purgeEmptyParticipants`). */
const queParticipan = (c: CompartidoEscrito) => (c.tipo === "equal" ? c.participantes : c.participantes.filter((p) => (numeroDe(c.valores[p] ?? "") ?? 0) > 0));

/** Lo que le toca a cada uno, en céntimos, o `null` si lo escrito aún no reparte el total. */
export function partesEscritas(c: CompartidoEscrito, total: number | null, orden: readonly string[] = c.participantes): Map<string, number> | null {
  if (total === null) return null;
  const participantes = enOrden(queParticipan(c), orden);
  const partes = partesDeReparto(total, { tipo: c.tipo, participantes, valores: deNumeros(c) });
  return partes ? new Map(partes.map((p) => [p.persona, p.centimos])) : null;
}

export function datosDeCompartido(c: CompartidoEscrito): NonNullable<DatosPago["compartido"]> {
  const participantes = queParticipan(c);
  const valores = deNumeros(c);
  return { grupo: c.grupo, divisa: c.divisa, tipo: c.tipo, participantes, valores: Object.fromEntries(participantes.flatMap((p) => (valores[p] === undefined ? [] : [[p, valores[p]!]]))) };
}
