/** Las piezas de las tarjetas de Estadísticas: la tarjeta con su título y las píldoras para elegir qué se ve en ella. */
import type { ReactNode } from "react";
import { ChevronRight } from "lucide-react";
import { nav } from "../navegacion";

/** `lado`: a la derecha del título; si no cabe, baja de línea. */
export function Tarjeta({ titulo, lado, className, id, children }: { titulo: string; lado?: ReactNode; className?: string; id?: string; children: ReactNode }) {
  return (
    <section className={["cd est-c", className].filter(Boolean).join(" ")} aria-label={titulo} id={id}>
      <header className="est-cab">
        <h2>{titulo}</h2>
        {lado}
      </header>
      {children}
    </section>
  );
}

export function Chips<T extends string>({ valor, opciones, etiqueta, onChange }: { valor: T; opciones: readonly (readonly [T, string])[]; etiqueta: string; onChange: (v: T) => void }) {
  return (
    <div className="est-chips" role="group" aria-label={etiqueta}>
      {opciones.map(([v, nombre]) => (
        <button key={v} type="button" aria-pressed={valor === v} onClick={() => onChange(v)}>
          {nombre}
        </button>
      ))}
    </div>
  );
}

/** Un enlace que navega dentro de la web; con ⌘ o clic central abre otra pestaña. */
export function Ir({ href, children }: { href: string; children: ReactNode }) {
  return (
    <a
      className="est-ir"
      href={href}
      onClick={(e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        nav().ir(href);
      }}
    >
      {children}
      <ChevronRight aria-hidden={true} focusable={false} />
    </a>
  );
}
