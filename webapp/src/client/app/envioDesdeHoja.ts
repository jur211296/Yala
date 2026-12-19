/**
 * Un envío que falla con la hoja ya cerrada (YAL-564). Un gasto, un pago o un cambio de grupo tarda en guardarse, y la
 * hoja se puede cerrar mientras tanto. Si entonces falla, el error se quedaba en la hoja cerrada y la persona creía que se
 * había guardado. Ahora sale un aviso general encima de cualquier pantalla (`AvisoDeEnvio` en `Grupos.tsx`, que pinta
 * `Shell.tsx`), hasta que se cierra, con «Reintentar» cuando reenviar lo mismo es seguro (mismo id: el gateway no duplica).
 *
 * Aquí va la lógica, sin JSX, para poder probarla sin cargar la interfaz.
 */
import { useEffect, useRef } from "react";

export interface EnvioFallido {
  /** Qué hoja era: «Nuevo gasto», «Saldar»… */
  titulo: string;
  /** Lo que se mandaba, para reconocerlo: «Cena · S/ 86.40». */
  detalle: string;
  /** Por qué falló, en el idioma de la página. */
  error: string;
  /** Reenviar lo mismo; `null` si podría duplicarse. */
  reintentar: (() => Promise<void>) | null;
  reintentando: boolean;
  /** Tras reintentar bien: lo que dice la hoja al guardar. */
  hecho: string | null;
}

let actual: EnvioFallido | null = null;
const oyentes = new Set<() => void>();

function publicar(e: EnvioFallido | null): void {
  actual = e;
  for (const f of oyentes) f();
}

/** Para `useSyncExternalStore`. */
export function seguirEnvio(f: () => void): () => void {
  oyentes.add(f);
  return () => {
    oyentes.delete(f);
  };
}
export const envioFallidoActual = (): EnvioFallido | null => actual;
export const cerrarAvisoDeEnvio = (): void => publicar(null);

/** Si la hoja sigue abierta: un `ref` que pasa a `false` al cerrarla. */
export function useHojaViva(): { current: boolean } {
  const viva = useRef(true);
  useEffect(() => {
    viva.current = true;
    return () => {
      viva.current = false;
    };
  }, []);
  return viva;
}

/**
 * Envía lo de una hoja. Si falla con la hoja abierta, `alFallar` (el error de siempre, en la hoja); si ya se cerró, el aviso
 * general. `enviar` hace todo lo de guardar, también el «hecho» (`onDone`), para que reintentar sea exactamente lo mismo.
 */
export async function enviarDesdeHoja(o: {
  viva: { current: boolean };
  titulo: string;
  detalle?: string;
  enviar: () => Promise<void>;
  alFallar: (err: unknown) => void;
  textoDe: (err: unknown) => string;
  /** `false` si reenviar podría duplicarlo (sin id propio). */
  reintentable?: boolean;
  /** Lo que dice la hoja al guardar, para enseñarlo si el reintento sale bien. */
  hecho?: string;
}): Promise<void> {
  try {
    await o.enviar();
  } catch (err) {
    if (o.viva.current) return o.alFallar(err);
    const aviso: EnvioFallido = { titulo: o.titulo, detalle: o.detalle ?? "", error: o.textoDe(err), reintentar: null, reintentando: false, hecho: null };
    if (o.reintentable !== false) {
      aviso.reintentar = async () => {
        publicar({ ...aviso, reintentando: true });
        try {
          await o.enviar();
          publicar(o.hecho ? { ...aviso, hecho: o.hecho } : null);
        } catch (e) {
          publicar({ ...aviso, error: o.textoDe(e) });
        }
      };
    }
    publicar(aviso);
  }
}
