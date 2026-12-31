/**
 * El menú de un registro: el de mantener pulsada una fila en la app (`RecordRowContextMenu`). En la web, con el clic derecho o con
 * «⋯» al final de la fila, que se ve siempre (así lo hace la lista de Bonsai en Mobbin).
 *
 * Patrón `menu` de ARIA: las flechas se mueven, Intro elige, Esc y Tab cierran, y al cerrar el foco vuelve a la fila. Se pinta en
 * la página y no en la lista, para que ningún borde lo corte, y se queda dentro de la ventana.
 */
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { Copy, CreditCard, Pencil, Repeat, Tag, Trash2 } from "lucide-react";
import { tCuotasCompras as tc } from "../../i18n/areas/cuotas-compras";
import { tAcciones as ta } from "../../i18n/areas/registros-acciones";
import { tRegistrosDetalle as td } from "../../i18n/areas/registros-detalle";
import type { Movimiento } from "../api";
import { tituloDe } from "../registro";
import { useDetalle } from "../Registros";
import { accionesDe } from "./acciones";
import "./acciones.css";

export type Accion = "editar" | "duplicar" | "recurrente" | "categoria" | "cuotas" | "eliminar";
/** Dónde sale: en el punto del clic, o bajo el botón de la fila. */
export interface AperturaDeMenu {
  m: Movimiento;
  x: number;
  y: number;
  /** Quien lo abrió: a él vuelve el foco. */
  desde: HTMLElement | null;
}

const MARGEN = 8;

export function MenuDeFila({ apertura, refresco, onElegir, onCerrar }: { apertura: AperturaDeMenu; refresco: number; onElegir: (a: Accion, m: Movimiento) => void; onCerrar: () => void }) {
  const { m, x, y, desde } = apertura;
  const { extra, fallo } = useDetalle(m.id, refresco);
  const a = accionesDe(m, extra);
  const caja = useRef<HTMLDivElement>(null);
  const [sitio, setSitio] = useState({ left: x, top: y });

  useLayoutEffect(() => {
    const r = caja.current!.getBoundingClientRect();
    setSitio({ left: Math.max(MARGEN, Math.min(x, window.innerWidth - r.width - MARGEN)), top: Math.max(MARGEN, y + r.height > window.innerHeight - MARGEN ? Math.min(y - r.height, window.innerHeight - r.height - MARGEN) : y) });
  }, [x, y, a === null, a?.cuotas]);

  const cerrar = useRef(onCerrar);
  cerrar.current = onCerrar;
  useEffect(() => {
    (caja.current?.querySelector<HTMLElement>('[role="menuitem"]') ?? caja.current)?.focus();
    const fuera = (e: Event) => {
      if (e.target instanceof Node && caja.current?.contains(e.target)) return;
      cerrar.current();
    };
    const irse = () => cerrar.current();
    // Al moverse la lista, el menú se quedaría lejos de su fila. Un aviso de desplazamiento de antes de abrirlo no cuenta.
    const alto = () => desde?.getBoundingClientRect().top ?? 0;
    const alAbrir = alto();
    const seMovio = (e: Event) => {
      if (Math.abs(alto() - alAbrir) > 4) fuera(e);
    };
    document.addEventListener("pointerdown", fuera);
    window.addEventListener("scroll", seMovio, true);
    window.addEventListener("resize", irse);
    window.addEventListener("blur", irse);
    return () => {
      document.removeEventListener("pointerdown", fuera);
      window.removeEventListener("scroll", seMovio, true);
      window.removeEventListener("resize", irse);
      window.removeEventListener("blur", irse);
    };
  }, []);
  // Lo de un grupo espera a su detalle: el foco entra cuando ya hay qué elegir.
  useEffect(() => {
    if (a && document.activeElement === caja.current) caja.current?.querySelector<HTMLElement>('[role="menuitem"]')?.focus();
  }, [a === null]);

  const salir = () => {
    onCerrar();
    desde?.focus({ preventScroll: true });
  };
  const alTeclear = (e: React.KeyboardEvent) => {
    const items = [...caja.current!.querySelectorAll<HTMLElement>('[role="menuitem"]')];
    const i = items.indexOf(document.activeElement as HTMLElement);
    const ir = (n: number) => items[(n + items.length) % items.length]?.focus();
    if (e.key === "ArrowDown") ir(i + 1);
    else if (e.key === "ArrowUp") ir(i <= 0 ? items.length - 1 : i - 1);
    else if (e.key === "Home") ir(0);
    else if (e.key === "End") ir(items.length - 1);
    else if (e.key === "Escape" || e.key === "Tab") salir();
    else return;
    e.preventDefault();
    e.stopPropagation();
  };
  const elegir = (que: Accion) => {
    salir();
    onElegir(que, m);
  };
  const item = (que: Accion, texto: string, icono: ReactNode, o: { nota?: string; peligro?: boolean; apagado?: boolean } = {}) => (
    <button key={que} type="button" role="menuitem" tabIndex={-1} className={`fila-op${o.peligro ? " peligro" : ""}`} aria-disabled={o.apagado} onClick={() => !o.apagado && elegir(que)}>
      {icono}
      <span>
        {texto}
        {o.nota ? <small>{o.nota}</small> : null}
      </span>
    </button>
  );
  const ic = { size: 18, "aria-hidden": true, focusable: false } as const;
  return createPortal(
    <div ref={caja} className="fila-opciones" role="menu" aria-label={ta.opciones(tituloDe(m))} aria-busy={!a && !fallo} tabIndex={-1} style={sitio} onKeyDown={alTeclear} onContextMenu={(e) => e.preventDefault()}>
      {a ? (
        <>
          {a.editar ? item("editar", td.editar, <Pencil {...ic} />) : null}
          {a.duplicar ? item("duplicar", ta.duplicar, <Copy {...ic} />) : null}
          {/* Mientras no se sabe si ya es de un recurrente, sale apagado para que el menú no cambie de tamaño. */}
          {a.recurrente || (!extra && !fallo) ? item("recurrente", ta.hacerRecurrente, <Repeat {...ic} />, { apagado: !a.recurrente }) : null}
          {a.categoria ? item("categoria", ta.cambiarCategoria, <Tag {...ic} />) : null}
          {a.cuotas ? item("cuotas", a.cuotas === "saldo" ? tc.saldoPasar : tc.pasar, <CreditCard {...ic} />) : null}
          {a.editar || a.duplicar || a.categoria || a.cuotas ? <hr /> : null}
          {item("eliminar", td.borrar, <Trash2 {...ic} />, a.eliminar === "grupo" ? { nota: ta.seBorraDesdeElGrupo, apagado: true, peligro: true } : { peligro: true })}
        </>
      ) : fallo ? (
        item("editar", td.editar, <Pencil {...ic} />)
      ) : (
        <>
          <div className="skel" />
          <div className="skel" style={{ width: "70%" }} />
          <div className="skel" style={{ width: "85%" }} />
        </>
      )}
    </div>,
    document.body,
  );
}
