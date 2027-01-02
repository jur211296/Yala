/** Crear un grupo con lo respondido en el asistente: las reglas, sin vista (`AsistenteGrupoLogica` de la app, YAL-936). */
import type { ModoDeReparto } from "../../../../../shared-core/src/logic/groupSplitModes";
import { postJson } from "../api";
import type { Traido } from "../importarGrupo";

export interface AjustesDeGrupo {
  reparto: ModoDeReparto;
  menosPagos: boolean;
  unaSolaMoneda: boolean;
}

export interface RespuestasDeGrupo extends AjustesDeGrupo {
  nombre: string;
  /** Tu nombre en el grupo. */
  yo: string;
  icono: string;
  color: string;
  /** La de «Todo en una sola moneda». */
  divisa: string;
  /** Lo que se trae de Splitwise o Tricount (GRU-19). */
  traido?: Traido | null;
}

/** Con lo que nace un grupo en la base (`web_create_group`), que es lo que trae el formulario de la app. */
export const AJUSTES_NUEVOS: AjustesDeGrupo = { reparto: "equal", menosPagos: true, unaSolaMoneda: false };

/** Lo que hay que cambiar después de crearlo; `null` si nace como se respondió. */
export function ajustesQueCambian(a: AjustesDeGrupo): Partial<AjustesDeGrupo> | null {
  const c = Object.fromEntries((Object.keys(AJUSTES_NUEVOS) as (keyof AjustesDeGrupo)[]).filter((k) => a[k] !== AJUSTES_NUEVOS[k]).map((k) => [k, a[k]])) as Partial<AjustesDeGrupo>;
  return Object.keys(c).length ? c : null;
}

export const PASOS = ["nombre", "icono", "reparto", "deudas", "moneda", "resumen"] as const;
export type Paso = (typeof PASOS)[number];

/** Las ideas de nombre, con el icono y el color que propone cada una (`AsistenteGrupoLogica.Idea`). */
export const IDEAS = [
  { id: "viaje", icono: "airplane", color: "#0EA5E9" },
  { id: "casa", icono: "house.fill", color: "#F59E0B" },
  { id: "pareja", icono: "heart.fill", color: "#EC4899" },
  { id: "amigos", icono: "person.3.fill", color: "#6366F1" },
  { id: "trabajo", icono: "briefcase.fill", color: "#475569" },
] as const;

/** Los de la pregunta del icono: el de siempre, los de las ideas y tres de lo que más se comparte. */
export const ICONOS_DEL_ASISTENTE: readonly { icono: string; color: string }[] = [
  { icono: "person.2.fill", color: "#8B5CF6" },
  ...IDEAS.map(({ icono, color }) => ({ icono, color })),
  { icono: "fork.knife", color: "#F97316" },
  { icono: "car.fill", color: "#22C55E" },
  { icono: "gift.fill", color: "#D946EF" },
];

/** Tocar una idea: su nombre y, si el icono no se eligió a mano, el suyo. */
export function conIdea(r: RespuestasDeGrupo, idea: (typeof IDEAS)[number], nombre: string, aMano: boolean): RespuestasDeGrupo {
  return { ...r, nombre, ...(aMano ? {} : { icono: idea.icono, color: idea.color }) };
}

/** La moneda con la que nace: la elegida si todo se ve en una sola; si no, la principal de la persona. */
export const divisaDelGrupo = (r: Pick<RespuestasDeGrupo, "unaSolaMoneda" | "divisa">, principal: string): string => (r.unaSolaMoneda ? r.divisa : principal);

/** El grupo ya existe y lo que falta son sus ajustes. */
export class FaltanAjustes extends Error {
  constructor(readonly grupo: string) {
    super("faltan_ajustes");
  }
}

/** Repetirlo es seguro: el gateway compara con lo guardado. */
export async function aplicarAjustes(grupo: string, ajustes: AjustesDeGrupo): Promise<void> {
  const cambios = ajustesQueCambian(ajustes);
  if (!cambios) return;
  try {
    await postJson("/api/grupos/ajustes", { grupo, ...cambios });
  } catch (err) {
    console.error("grupos: el grupo se creó sin sus ajustes", err);
    throw new FaltanAjustes(grupo);
  }
}
