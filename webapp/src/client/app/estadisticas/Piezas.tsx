/** Las piezas de las tarjetas de Estadísticas: la tarjeta con su título y su «?», y las píldoras para elegir qué se ve en ella. */
import { useId, useState, type ReactNode } from "react";
import { ChevronRight, CircleHelp } from "lucide-react";
import { tAyudas } from "../../i18n/areas/estadisticas-ayudas";
import { nav } from "../navegacion";
import { prefs } from "../preferencias";

/** Lo que dice un «?»: párrafos, o una pregunta con su respuesta. */
export type Explica = readonly (string | readonly [pregunta: string, respuesta: string])[];

/** El «?» y lo que abre, que van en sitios distintos de la misma tarjeta. `nombre`: cómo lo lee un lector de pantalla. */
export function useAyuda(explica: Explica | undefined, nombre: string): { boton: ReactNode; texto: ReactNode } {
  const [abierta, setAbierta] = useState(false);
  const id = useId();
  // «Textos de ayuda» apagado en Ajustes, aquí o en el iPhone.
  if (!explica || explica.length === 0 || !prefs().ayudas) return { boton: null, texto: null };
  return {
    boton: (
      <button type="button" className="ayuda" aria-expanded={abierta} aria-controls={id} aria-label={nombre} title={nombre} onClick={() => setAbierta(!abierta)}>
        <CircleHelp aria-hidden={true} focusable={false} />
      </button>
    ),
    texto: abierta ? (
      <div className="ayuda-t" id={id} role="note">
        {explica.map((x) =>
          typeof x === "string" ? (
            <p key={x}>{x}</p>
          ) : (
            <p key={x[0]}>
              <b>{x[0]}</b> {x[1]}
            </p>
          ),
        )}
      </div>
    ) : null,
  };
}

/** `lado`: a la derecha del título; si no cabe, baja de línea. `explica`: lo que dice su «?». */
export function Tarjeta({ titulo, lado, className, id, explica, children }: { titulo: string; lado?: ReactNode; className?: string; id?: string; explica?: Explica; children: ReactNode }) {
  const { boton, texto } = useAyuda(explica, `${titulo}. ${tAyudas.queVes}`);
  return (
    <section className={["cd est-c", className].filter(Boolean).join(" ")} aria-label={titulo} id={id}>
      <header className="est-cab">
        <div className="est-tit">
          <h2>{titulo}</h2>
          {boton}
        </div>
        {lado}
      </header>
      {texto}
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
