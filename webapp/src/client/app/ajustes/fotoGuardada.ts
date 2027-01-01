/** Dónde se guarda la foto del perfil (YAL-883), sin el navegador: las pruebas ponen su almacén. Lo demás, en `foto.ts`. */

/** Lo que se usa de `localStorage` y `sessionStorage`. */
export interface AlmacenDeFotos {
  getItem(k: string): string | null;
  setItem(k: string, v: string): void;
  removeItem(k: string): void;
  key(i: number): string | null;
  readonly length: number;
}

const PREFIJO = "yala.foto.";
const FORMA = /^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/;
/** Si el navegador no deja guardar, vale mientras la página siga abierta. */
let deLaVisita: string | null = null;

export function fotoDelPerfil(a: AlmacenDeFotos | null, persona: string): string | null {
  if (deLaVisita) return deLaVisita;
  try {
    const v = persona ? a?.getItem(PREFIJO + persona) : null;
    return v && FORMA.test(v) ? v : null;
  } catch {
    return null;
  }
}

export function guardarFoto(url: string | null, a: AlmacenDeFotos | null, persona: string): void {
  deLaVisita = null;
  try {
    if (!a || !persona) throw new Error("sin almacén");
    if (url) a.setItem(PREFIJO + persona, url);
    else a.removeItem(PREFIJO + persona);
  } catch {
    deLaVisita = url;
  }
}

export function borrarFotos(a: AlmacenDeFotos): void {
  deLaVisita = null;
  const claves = Array.from({ length: a.length }, (_, i) => a.key(i)).filter((k): k is string => !!k?.startsWith(PREFIJO));
  for (const k of claves) a.removeItem(k);
}
