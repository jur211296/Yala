/**
 * Un menú corto que sale junto al botón que lo abre: qué ver en grande (PANEL-14) y lo que se hace con una cuenta (PANEL-26). Se maneja
 * como el de un registro (`registros/MenuDeFila.tsx`): las flechas se mueven, Intro elige, Esc y Tab cierran, y el foco vuelve a quien lo
 * abrió. Con `elegida`, las opciones son de elegir una y la elegida lleva su marca.
 */
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { Check } from "lucide-react";
import "../registros/acciones.css";
import "./menu-flotante.css";

export interface OpcionDeMenu<T extends string> {
  id: T;
  texto: string;
  nota?: string;
  icono?: ReactNode;
}

const MARGEN = 8;

export function MenuFlotante<T extends string>({ etiqueta, className, opciones, elegida, desde, en, onElegir, onCerrar }: {
  etiqueta: string;
  className?: string;
  opciones: readonly OpcionDeMenu<T>[];
  elegida?: T;
  /** Quien lo abrió: a él vuelve el foco. */
  desde: HTMLElement;
  /** El punto del clic derecho. Sin él, debajo de `desde`. */
  en?: { x: number; y: number };
  onElegir: (id: T) => void;
  onCerrar: () => void;
}) {
  const caja = useRef<HTMLDivElement>(null);
  const [sitio, setSitio] = useState({ left: 0, top: 0 });
  const cerrar = useRef(onCerrar);
  cerrar.current = onCerrar;
  const items = () => [...(caja.current?.querySelectorAll<HTMLElement>("[role^=menuitem]") ?? [])];
  useLayoutEffect(() => {
    const [r, b] = [caja.current!.getBoundingClientRect(), desde.getBoundingClientRect()];
    const [x, abajo, arriba] = en ? [en.x, en.y, en.y] : [b.left, b.bottom + 4, b.top - 4];
    const cabe = abajo + r.height + MARGEN <= window.innerHeight;
    setSitio({ left: Math.max(MARGEN, Math.min(x, window.innerWidth - r.width - MARGEN)), top: Math.max(MARGEN, cabe ? abajo : arriba - r.height) });
    (items().find((i) => i.getAttribute("aria-checked") === "true") ?? items()[0])?.focus({ preventScroll: true });
  }, [desde, en]);
  useEffect(() => {
    const fuera = (e: Event) => {
      if (!(e.target instanceof Node && (caja.current?.contains(e.target) || (!en && desde.contains(e.target))))) cerrar.current();
    };
    const irse = () => cerrar.current();
    document.addEventListener("pointerdown", fuera);
    window.addEventListener("wheel", fuera, { passive: true });
    window.addEventListener("resize", irse);
    return () => {
      document.removeEventListener("pointerdown", fuera);
      window.removeEventListener("wheel", fuera);
      window.removeEventListener("resize", irse);
    };
  }, [desde, en]);
  const salir = () => {
    onCerrar();
    desde.focus({ preventScroll: true });
  };
  const alTeclear = (e: React.KeyboardEvent) => {
    const lista = items();
    const i = lista.indexOf(document.activeElement as HTMLElement);
    const ir = (n: number) => lista[(n + lista.length) % lista.length]?.focus();
    if (e.key === "ArrowDown") ir(i + 1);
    else if (e.key === "ArrowUp") ir(i <= 0 ? lista.length - 1 : i - 1);
    else if (e.key === "Home") ir(0);
    else if (e.key === "End") ir(lista.length - 1);
    else if (e.key === "Escape" || e.key === "Tab") salir();
    else return;
    e.preventDefault();
    e.stopPropagation();
  };
  return createPortal(
    <div ref={caja} className={`fila-opciones${elegida === undefined ? "" : " mf-elige"}${className ? ` ${className}` : ""}`} role="menu" aria-label={etiqueta} style={sitio} onKeyDown={alTeclear} onContextMenu={(e) => e.preventDefault()}>
      {opciones.map((o) => (
        <button
          key={o.id}
          type="button"
          role={elegida === undefined ? "menuitem" : "menuitemradio"}
          aria-checked={elegida === undefined ? undefined : o.id === elegida}
          tabIndex={-1}
          className="fila-op"
          onClick={() => {
            salir();
            onElegir(o.id);
          }}
        >
          {o.icono}
          <span>
            {o.texto}
            {o.nota ? <small>{o.nota}</small> : null}
          </span>
          {elegida === o.id ? <Check className="mf-si" size={18} aria-hidden={true} focusable={false} /> : null}
        </button>
      ))}
    </div>,
    desde.closest(".sheet") ?? document.body,
  );
}
