/**
 * Las filas de «Tu IA» y la memoria de «Vuelve a conectar» (`IntegracionesIAVistas` y `IntegracionChipLogic` de la app): las IA que este
 * navegador vio conectadas, por persona. Una que ya no está sin que la quitaran desde aquí perdió el acceso. Sin componentes.
 */
import type { IAConectada } from "../../../worker/lecturas/iaConectadas";
import type { Almacen } from "../yala-ia/permisos";

export const NOMBRES_DE_IA = { claude: "Claude", chatgpt: "ChatGPT", grok: "Grok" } as const;
export type CualIA = keyof typeof NOMBRES_DE_IA;
const CUALES = Object.keys(NOMBRES_DE_IA) as CualIA[];
/** Solo los tres nombres exactos, como la app. */
const cualDe = (c: IAConectada): CualIA | null => CUALES.find((k) => NOMBRES_DE_IA[k] === c.ia?.trim()) ?? null;

export interface FilaDeIA {
  clave: string;
  cual: CualIA | null;
  /** `null`: el conector no la reconoce y se dice «Tu IA». */
  nombre: string | null;
  estado: "conectada" | "perdida" | "sin";
  /** La más antigua, en segundos. */
  desde: number | null;
  dominio: string | null;
  local: boolean;
  conexiones: IAConectada[];
}

/** Las tres siempre, y después cualquier otra que tenga acceso. `null`: aún no se sabe, y no se dice «Sin conectar» de lo que se vio. */
export function filasDeIA(conexiones: readonly IAConectada[] | null, vistas: readonly CualIA[]): FilaDeIA[] {
  const suyas = CUALES.map((cual): FilaDeIA => {
    const cs = (conexiones ?? []).filter((c) => cualDe(c) === cual);
    return {
      clave: cual,
      cual,
      nombre: NOMBRES_DE_IA[cual],
      estado: cs.length > 0 ? "conectada" : conexiones && vistas.includes(cual) ? "perdida" : "sin",
      desde: cs.length > 0 ? Math.min(...cs.map((c) => c.conectadaEl)) : null,
      dominio: cs[0]?.vuelta ?? null,
      local: cs.length > 0 && cs.every((c) => c.local),
      conexiones: cs,
    };
  });
  const otras = (conexiones ?? [])
    .filter((c) => cualDe(c) === null)
    .map((c): FilaDeIA => ({ clave: c.id, cual: null, nombre: c.ia, estado: "conectada", desde: c.conectadaEl, dominio: c.vuelta, local: c.local, conexiones: [c] }));
  return [...suyas, ...otras];
}

const clave = (persona: string) => `yala.ia.vistas.${persona}`;

export function leerVistas(a: Almacen | null, persona: string): CualIA[] {
  if (!persona) return [];
  try {
    const l: unknown = JSON.parse(a?.getItem(clave(persona)) ?? "[]");
    return Array.isArray(l) ? CUALES.filter((k) => l.includes(k)) : [];
  } catch {
    return [];
  }
}

function guardar(a: Almacen | null, persona: string, l: readonly CualIA[]): void {
  if (!persona) return;
  try {
    a?.setItem(clave(persona), JSON.stringify(l));
  } catch {
    // Sin almacén no hay «Vuelve a conectar»: sale «Sin conectar».
  }
}

export function apuntarVistas(a: Almacen | null, persona: string, conexiones: readonly IAConectada[]): void {
  const ahora = conexiones.map(cualDe).filter((k): k is CualIA => k !== null);
  if (ahora.length > 0) guardar(a, persona, CUALES.filter((k) => ahora.includes(k) || leerVistas(a, persona).includes(k)));
}

/** La quitó la persona desde aquí: ya no se le pide que vuelva a conectarla. */
export function olvidarVista(a: Almacen | null, persona: string, cual: CualIA): void {
  guardar(a, persona, leerVistas(a, persona).filter((k) => k !== cual));
}
