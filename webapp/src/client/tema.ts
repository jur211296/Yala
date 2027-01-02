/**
 * El tema de Yala web, los mismos que en la app (YAL-883). Gratis: «Como el sistema» (claro u oscuro), «Claro», «Oscuro» y «Liquid
 * Glass». Con Pro: Indigo, Rosa, Teal, Minimalista y Traslúcido con sus tres colores. Los colores de cada uno viven en `styles.css`.
 *
 * Mientras en este navegador no se elija otro, la web sigue el del iPhone (`temaDeLaApp`), y sin iPhone que lo diga, el sistema. Lo
 * elegido aquí se guarda en este navegador, como el idioma, y no cambia el teléfono.
 *
 * `aplicarTema` se llama al arrancar, antes de pintar (`main.tsx`): la CSP no deja scripts en línea en `index.html`. Por eso el del
 * iPhone, que llega con las preferencias, se recuerda hasta la visita siguiente.
 */
import { TEMAS, type Tema } from "../worker/lecturas/preferencias";

export { TEMAS, type Tema };

/** Los de Yala Pro, como en la app (`AppTheme.isPro`). */
const DE_PRO: readonly Tema[] = ["indigo", "rosa", "teal", "minimalista", "traslucido", "traslucido-rosa", "traslucido-teal"];
export const esDePro = (t: Tema): boolean => DE_PRO.includes(t);

const KEY = "yala-web-tema";
const KEY_APP = "yala-web-tema-app";
/** «1»: la cuenta no tiene Pro, y un tema Pro se ve como Liquid Glass, el mismo al que vuelve la app. */
const KEY_SIN_PRO = "yala-web-sin-pro";

/** El fondo de cada tema: el color de la barra del navegador en el celular y el de su miniatura en Ajustes. */
export const FONDO: Record<Exclude<Tema, "sistema">, string> = {
  claro: "#f4f4f6",
  oscuro: "#070714",
  liquid: "#26275f",
  indigo: "#0f172a",
  rosa: "#1f0a18",
  teal: "#0a1a1a",
  minimalista: "#000000",
  traslucido: "#30317a",
  "traslucido-rosa": "#70103f",
  "traslucido-teal": "#00565b",
};

/** El almacén del navegador, si lo hay (también compila con los tipos del Worker, donde lo leen las pruebas). */
function storage(): { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void } | undefined {
  return (globalThis as { localStorage?: ReturnType<typeof storage> }).localStorage;
}

/** Lo que no se pudo guardar vale para esta visita. */
const deLaVisita = new Map<string, string | null>();

function leer(k: string): string | null {
  if (deLaVisita.has(k)) return deLaVisita.get(k)!;
  try {
    return storage()?.getItem(k) ?? null;
  } catch {
    return null;
  }
}

function anotar(k: string, v: string | null): void {
  deLaVisita.delete(k);
  try {
    if (v === null) storage()?.removeItem(k);
    else storage()?.setItem(k, v);
  } catch {
    deLaVisita.set(k, v);
  }
}

const comoTema = (v: string | null): Tema | null => (v && (TEMAS as readonly string[]).includes(v) ? (v as Tema) : null);

/** Lo elegido en este navegador; `null` si nada: se sigue el del iPhone. */
export const temaPropio = (): Tema | null => comoTema(leer(KEY));
/** El del iPhone, el último que llegó; `null` si no hay. */
export const temaDelIPhone = (): Tema | null => comoTema(leer(KEY_APP));

/** El tema que toca ver: el de aquí, el del iPhone o el del sistema. */
export function temaElegido(): Tema {
  const t = temaPropio() ?? temaDelIPhone() ?? "sistema";
  return esDePro(t) && leer(KEY_SIN_PRO) === "1" ? "liquid" : t;
}

/** Si la página se ve en oscuro: el tema forzado o, con «Como el sistema», lo que diga el sistema. */
export function temaEsOscuro(t: Tema = temaElegido()): boolean {
  if (t !== "sistema") return t !== "claro";
  const mm = (globalThis as { matchMedia?: (q: string) => { matches: boolean } }).matchMedia;
  return mm?.("(prefers-color-scheme: dark)").matches === true;
}

/** `null`: volver al del iPhone. */
export function guardarTema(t: Tema | null): void {
  anotar(KEY, t);
}

/** El del iPhone, cuando llegan las preferencias. */
export function anotarTemaDelIPhone(t: Tema | null): void {
  anotar(KEY_APP, t);
}

/** Si la cuenta tiene Pro, en cuanto se sabe. */
export function anotarPro(pro: boolean): void {
  anotar(KEY_SIN_PRO, pro ? null : "1");
}

/** Al salir: lo que vino de la cuenta se va; lo elegido en este navegador se queda, como el idioma. */
export function olvidarTemaDeLaCuenta(): void {
  anotar(KEY_APP, null);
  anotar(KEY_SIN_PRO, null);
  aplicarTema(temaElegido());
}

/** Lo que `aplicarTema` usa del documento (sin los tipos del DOM: las pruebas compilan con los del Worker). */
interface Doc {
  documentElement: { dataset: Record<string, string | undefined> };
  querySelectorAll(sel: string): ArrayLike<{ content: string; dataset: Record<string, string | undefined> }>;
}

/** Pone el tema en la página: `data-tema` en `<html>` (nada con «Como el sistema») y el color de la barra del navegador. */
export function aplicarTema(t: Tema, doc: Doc | undefined = (globalThis as { document?: Doc }).document): void {
  if (!doc) return;
  const ds = doc.documentElement.dataset;
  if (t === "sistema") delete ds.tema;
  else ds.tema = t;
  for (const meta of Array.from(doc.querySelectorAll('meta[name="theme-color"]'))) {
    const porSistema = meta.dataset.sistema ?? meta.content;
    meta.dataset.sistema = porSistema;
    meta.content = t === "sistema" ? porSistema : FONDO[t];
  }
}
