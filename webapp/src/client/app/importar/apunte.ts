/**
 * La última importación, mientras se pueda deshacer (`ImportUndoRecord`, YAL-865): durante 24 horas, solo los ids de lo que creó.
 *
 * Vive en este navegador y es de esta cuenta, como en la app vive en el teléfono: otra importación la sustituye. Con otra cuenta no
 * se enseña, y una caducada se borra. En un equipo compartido no se guarda y dura lo que la página.
 */
import { getJson } from "../api";

/** Los ids de lo que creó una importación. */
export interface ParaDeshacer {
  registros: string[];
  cuentas: string[];
  categorias: string[];
  subcategorias: string[];
  etiquetas: string[];
}

export interface Apunte extends ParaDeshacer {
  /** Cuándo se importó, en milisegundos. */
  en: number;
}

export const VIDA_MS = 24 * 3_600_000;
export const CLAVE = "yala-web-importacion";

type Almacen = { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void };
const delNavegador = () => (globalThis as unknown as { localStorage?: Almacen }).localStorage;

export const vigente = (a: Pick<Apunte, "en" | "registros">, ahora: number): boolean => a.registros.length > 0 && ahora >= a.en && ahora - a.en < VIDA_MS;

const LISTAS = ["registros", "cuentas", "categorias", "subcategorias", "etiquetas"] as const;

/** Lo guardado, si es de esta cuenta (`de`), tiene su forma y no caducó. */
export function leerApunte(raw: string | null, de: number, ahora: number): Apunte | null {
  try {
    const g = JSON.parse(raw ?? "null") as (Apunte & { de?: number }) | null;
    if (!g || g.de !== de || typeof g.en !== "number" || !LISTAS.every((k) => Array.isArray(g[k]) && g[k].every((x) => typeof x === "string"))) return null;
    return vigente(g, ahora) ? { en: g.en, registros: g.registros, cuentas: g.cuentas, categorias: g.categorias, subcategorias: g.subcategorias, etiquetas: g.etiquetas } : null;
  } catch {
    return null;
  }
}

/** El de esta página: manda sobre lo guardado y es lo único que hay sin almacén. */
let enMemoria: { de: number; apunte: Apunte | null } | null = null;

export interface Apuntes {
  leer(ahora: number): Apunte | null;
  guardar(p: ParaDeshacer, ahora: number): Apunte;
  /** Vuelve a poner el que había: la importación nueva no creó nada. */
  reponer(a: Apunte | null): void;
}

export async function abrirApuntes(almacen: () => Almacen | undefined = delNavegador): Promise<Apuntes> {
  const yo = await getJson<{ nombre?: string; correo: string | null; equipoCompartido: boolean }>("/api/me");
  // De quién es, sin dejar el correo escrito.
  const de = [...(yo.correo ?? yo.nombre ?? "")].reduce((h, c) => (h * 31 + c.codePointAt(0)!) >>> 0, 7);
  const conAlmacen = <T>(f: (a: Almacen) => T): T | null => {
    try {
      const a = almacen();
      return a ? f(a) : null;
    } catch {
      // Sin almacén (ventana privada) o lleno: queda en la página.
      return null;
    }
  };
  const poner = (a: Apunte | null) => {
    enMemoria = { de, apunte: a };
    // Primero fuera el anterior: si el nuevo no cabe, no debe quedar uno que ya no es el último.
    conAlmacen((s) => s.removeItem(CLAVE));
    if (a && !yo.equipoCompartido) conAlmacen((s) => s.setItem(CLAVE, JSON.stringify({ de, ...a })));
  };
  return {
    leer(ahora) {
      if (enMemoria?.de === de) return enMemoria.apunte && vigente(enMemoria.apunte, ahora) ? enMemoria.apunte : null;
      const a = yo.equipoCompartido ? null : conAlmacen((s) => leerApunte(s.getItem(CLAVE), de, ahora));
      if (!a) conAlmacen((s) => s.removeItem(CLAVE));
      return a;
    },
    guardar(p, ahora) {
      const a = { ...p, en: ahora };
      poner(a);
      return a;
    },
    reponer: poner,
  };
}
