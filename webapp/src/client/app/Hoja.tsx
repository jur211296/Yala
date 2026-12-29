/**
 * La hoja: lo que se abre encima de la pantalla (Nuevo registro, un detalle, la búsqueda, un pago de grupo).
 * Todas usan esta, y una nueva también, así que esto vale para todas:
 *
 * - El foco entra en la hoja (en `inicial`, o en su primer control), no sale de ella con el tabulador y al cerrarla vuelve
 *   al botón que la abrió.
 * - Esc cierra solo la de arriba. Tocar fuera la cierra.
 * - Lo de detrás no se desplaza.
 * - Se pinta en `<body>`, no dentro de quien la abre: un detalle pegado al costado (`position: sticky`) la dejaba debajo de
 *   la barra del título. El ojo que tapa los montos vive en `.app`, así que se copia al fondo de la hoja.
 * - Con el teclado del teléfono abierto ocupa lo que queda a la vista (`visualViewport`), no lo que hay detrás del teclado.
 *
 * Abrirla y cerrarla es cosa del historial (`nav()` en `navegacion.ts`): así Atrás la cierra.
 */
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode, type RefObject } from "react";
import { createPortal } from "react-dom";

interface Abierta {
  el: HTMLElement;
  cerrar: () => void;
}

/** Las hojas abiertas, de abajo arriba. */
const pila: Abierta[] = [];
const arriba = () => pila[pila.length - 1];

const ENFOCABLE = 'a[href], button, input, select, textarea, [tabindex]:not([tabindex="-1"])';

function enfocables(el: HTMLElement): HTMLElement[] {
  return [...el.querySelectorAll<HTMLElement>(ENFOCABLE)].filter((x) => !(x as HTMLButtonElement).disabled && x.tabIndex >= 0 && x.getClientRects().length > 0);
}

/**
 * El botón que se acaba de pulsar. Safari no le da el foco al hacer clic, así que al abrir la hoja no hay otra forma de saber
 * a cuál volver.
 */
let pulsado: { el: HTMLElement; ms: number } | null = null;
if (typeof document !== "undefined") {
  document.addEventListener(
    "click",
    (e) => {
      const el = e.target instanceof Element ? e.target.closest<HTMLElement>(ENFOCABLE) : null;
      pulsado = el && { el, ms: Date.now() };
    },
    true,
  );
}

/** Quién abrió la hoja: el control con el foco o, si no lo tiene ninguno, el que se acaba de pulsar. */
function quienAbre(): HTMLElement | null {
  const activo = document.activeElement;
  if (activo instanceof HTMLElement && activo.matches(ENFOCABLE)) return activo;
  return pulsado && Date.now() - pulsado.ms < 1_000 ? pulsado.el : null;
}

/**
 * A dónde lleva el tabulador: al siguiente de los `total` controles, y en los extremos da la vuelta. `actual`: la posición del
 * foco, o -1 si está en la propia hoja o fuera.
 */
export function siguienteFoco(total: number, actual: number, haciaAtras: boolean): number {
  if (actual === -1) return haciaAtras ? total - 1 : 0;
  return (actual + (haciaAtras ? -1 : 1) + total) % total;
}

/**
 * El tabulador se lleva a mano, y no solo en los extremos: Safari, como viene de fábrica, se salta los botones y sale de la
 * página tras el último campo.
 */
function tabular(hoja: Abierta, e: KeyboardEvent): void {
  const lista = enfocables(hoja.el);
  const activo = document.activeElement as HTMLElement | null;
  const siguiente = lista[siguienteFoco(lista.length, lista.indexOf(activo!), e.shiftKey)] ?? hoja.el;
  if (activo instanceof HTMLInputElement && activo.type === "date") {
    // Una fecha tiene tres casillas dentro y el tabulador las recorre. Solo se corrige si al acabar se sale de la hoja.
    window.setTimeout(() => {
      if (arriba() === hoja && !hoja.el.contains(document.activeElement)) siguiente.focus();
    }, 0);
    return;
  }
  e.preventDefault();
  siguiente.focus();
}

function alTeclear(e: KeyboardEvent): void {
  const hoja = arriba();
  if (!hoja) return;
  if (e.key === "Escape") {
    // `isComposing`: en japonés y chino, Esc cancela la palabra a medias. `repeat`: dejarla pulsada no cierra todas.
    if (e.isComposing || e.repeat) return;
    e.preventDefault();
    hoja.cerrar();
  } else if (e.key === "Tab" && !e.metaKey && !e.ctrlKey) tabular(hoja, e);
}

/** El foco que sale por otro camino (el rotor de VoiceOver, un clic detrás) vuelve a la hoja. */
function alEnfocar(e: FocusEvent): void {
  const hoja = arriba();
  if (hoja && e.target instanceof Node && !hoja.el.contains(e.target)) hoja.el.focus();
}

function apilar(h: Abierta): void {
  if (pila.push(h) > 1) return;
  document.addEventListener("keydown", alTeclear);
  document.addEventListener("focusin", alEnfocar);
  const raiz = document.documentElement;
  const barra = window.innerWidth - raiz.clientWidth;
  raiz.style.overflow = "hidden";
  // El ancho de la barra de desplazamiento que desaparece: sin él, la página de detrás da un salto.
  if (barra > 0) raiz.style.paddingRight = `${barra}px`;
}

function desapilar(h: Abierta): void {
  pila.splice(pila.indexOf(h), 1);
  if (pila.length > 0) return;
  document.removeEventListener("keydown", alTeclear);
  document.removeEventListener("focusin", alEnfocar);
  document.documentElement.style.overflow = "";
  document.documentElement.style.paddingRight = "";
}

/** El fondo ocupa solo lo que se ve: con el teclado abierto, Safari deja la hoja a medias detrás de él. */
function ajustarAlTeclado(fondo: HTMLElement): () => void {
  const vv = window.visualViewport;
  if (!vv) return () => undefined;
  const medir = () => {
    // Ampliada con dos dedos no se toca: lo visible ya no es «lo que deja el teclado».
    const tapado = vv.scale === 1 && window.innerHeight - vv.height > 1;
    fondo.style.top = tapado ? `${vv.offsetTop}px` : "";
    fondo.style.bottom = tapado ? "auto" : "";
    fondo.style.height = tapado ? `${vv.height}px` : "";
  };
  medir();
  vv.addEventListener("resize", medir);
  vv.addEventListener("scroll", medir);
  return () => {
    vv.removeEventListener("resize", medir);
    vv.removeEventListener("scroll", medir);
  };
}

export function Hoja({ etiqueta, etiquetadaPor, onClose, onSubmit, className, fondo, inicial, children }: {
  /** El nombre de la hoja para los lectores de pantalla, o `etiquetadaPor`: el id de su título. */
  etiqueta?: string;
  etiquetadaPor?: string;
  onClose: () => void;
  /** Con él, la hoja es un formulario: Intro lo envía. */
  onSubmit?: () => void;
  /** Clases de la hoja, además de `sheet`. */
  className?: string;
  /** Clases del fondo, además de `modal`. */
  fondo?: string;
  /** Dónde entra el foco. Sin él, en el primer control. */
  inicial?: RefObject<HTMLElement | null>;
  children: ReactNode;
}) {
  const caja = useRef<HTMLElement | null>(null);
  const cerrar = useRef(onClose);
  cerrar.current = onClose;
  // Al pintarse por primera vez el foco sigue donde estaba.
  const [abridor] = useState(quienAbre);
  const [tapada, setTapada] = useState(false);
  useLayoutEffect(() => setTapada(document.querySelector(".app.hideamt") !== null), []);

  useEffect(() => {
    const el = caja.current!;
    const esta: Abierta = { el, cerrar: () => cerrar.current() };
    apilar(esta);
    const soltar = ajustarAlTeclado(el.parentElement!);
    // Un campo con `autoFocus` ya tiene el foco: no se le quita.
    if (inicial?.current || !el.contains(document.activeElement)) (inicial?.current ?? enfocables(el)[0] ?? el).focus();
    return () => {
      soltar();
      desapilar(esta);
      const debajo = arriba();
      if (abridor?.isConnected && (!debajo || debajo.el.contains(abridor))) abridor.focus({ preventScroll: true });
      else debajo?.el.focus();
    };
  }, [abridor, inicial]);

  const comun = {
    className: className ? `sheet ${className}` : "sheet",
    role: "dialog",
    "aria-modal": true,
    "aria-label": etiqueta,
    "aria-labelledby": etiquetadaPor,
    tabIndex: -1,
  } as const;
  const hoja = (
    <div className={`modal${fondo ? ` ${fondo}` : ""}${tapada ? " hideamt" : ""}`} onClick={(e) => e.target === e.currentTarget && onClose()}>
      {onSubmit ? (
        <form
          {...comun}
          ref={(el) => void (caja.current = el)}
          onSubmit={(e) => {
            e.preventDefault();
            onSubmit();
          }}
        >
          {children}
        </form>
      ) : (
        <section {...comun} ref={(el) => void (caja.current = el)}>
          {children}
        </section>
      )}
    </div>
  );
  // Sin página (las pruebas que pintan a texto) no hay adónde llevarla.
  const pagina = typeof document === "undefined" ? null : document.body;
  return pagina ? createPortal(hoja, pagina) : hoja;
}
