/**
 * El menú de una fecha de un pago (YAL-851): el de tocar una fecha en el detalle de la app (`occurrenceActions`). Se maneja como el
 * de un registro (`registros/MenuDeFila.tsx`): las flechas se mueven, Intro elige, Esc y Tab cierran, y el foco vuelve al botón.
 */
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { Check, CheckCircle2, ChevronsRight, CircleMinus, Eye, Undo2 } from "lucide-react";
import type { FechaDelDetalle } from "../../../worker/lecturas/pagos";
import { tFechas as tx } from "../../i18n/areas/pagos-fechas";
import { fechaLarga } from "../PagosCalendario";
import "../registros/acciones.css";

const I = { "aria-hidden": true, focusable: false } as const;

export type AccionDeFecha = "pagar" | "ahora" | "saltar" | "volver" | "ver" | "soltar";

/** Qué ofrece cada fecha (`occurrenceActions`). `primera`: la primera de las próximas, que también se puede adelantar. */
export function accionesDeFecha(f: Pick<FechaDelDetalle, "estado" | "pagado_con">, o: { recurrente: boolean; primera: boolean }): AccionDeFecha[] {
  if (f.estado === "pagado") return f.pagado_con?.id ? ["ver", "soltar"] : [];
  if (f.estado === "saltado") return ["volver"];
  if (f.estado === "pausado") return [];
  return ["pagar", ...(o.primera ? (["ahora"] as const) : []), ...(o.recurrente ? (["saltar"] as const) : [])];
}

const MARGEN = 8;

export function MenuDeFecha({ f, acciones, ingreso, desde, onElegir, onCerrar }: { f: FechaDelDetalle; acciones: readonly AccionDeFecha[]; ingreso: boolean; desde: HTMLElement; onElegir: (a: AccionDeFecha) => void; onCerrar: () => void }) {
  const caja = useRef<HTMLDivElement>(null);
  const [sitio, setSitio] = useState({ left: 0, top: 0 });
  const cerrar = useRef(onCerrar);
  cerrar.current = onCerrar;
  useLayoutEffect(() => {
    const [r, b] = [caja.current!.getBoundingClientRect(), desde.getBoundingClientRect()];
    const cabe = b.bottom + r.height + MARGEN <= window.innerHeight;
    setSitio({ left: Math.max(MARGEN, Math.min(b.right - r.width, window.innerWidth - r.width - MARGEN)), top: Math.max(MARGEN, cabe ? b.bottom : b.top - r.height) });
    caja.current!.querySelector<HTMLElement>('[role="menuitem"]')?.focus();
  }, [desde]);
  useEffect(() => {
    const fuera = (e: Event) => {
      if (!(e.target instanceof Node && (caja.current?.contains(e.target) || desde.contains(e.target)))) cerrar.current();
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
  }, [desde]);
  const salir = () => {
    onCerrar();
    desde.focus({ preventScroll: true });
  };
  const alTeclear = (e: React.KeyboardEvent) => {
    const items = [...caja.current!.querySelectorAll<HTMLElement>('[role="menuitem"]')];
    const i = items.indexOf(document.activeElement as HTMLElement);
    const ir = (n: number) => items[(n + items.length) % items.length]?.focus();
    if (e.key === "ArrowDown") ir(i + 1);
    else if (e.key === "ArrowUp") ir(i - 1);
    else if (e.key === "Home") ir(0);
    else if (e.key === "End") ir(items.length - 1);
    else if (e.key === "Escape" || e.key === "Tab") salir();
    else return;
    e.preventDefault();
    e.stopPropagation();
  };
  const items: Record<AccionDeFecha, [string, ReactNode]> = {
    pagar: [ingreso ? tx.yaRecibi : tx.yaPague, <Check {...I} />],
    ahora: [tx.pagarAhora, <CheckCircle2 {...I} />],
    saltar: [tx.saltar, <ChevronsRight {...I} />],
    volver: [tx.noSaltar, <Undo2 {...I} />],
    ver: [tx.verRegistro, <Eye {...I} />],
    soltar: [tx.yaNoPagado, <CircleMinus {...I} />],
  };
  return createPortal(
    <div ref={caja} className="fila-opciones" role="menu" aria-label={`${tx.acciones}: ${fechaLarga(f.dia)}`} style={sitio} onKeyDown={alTeclear}>
      {acciones.map((a) => (
        <button
          key={a}
          type="button"
          role="menuitem"
          tabIndex={-1}
          className={`fila-op${a === "soltar" ? " peligro" : ""}`}
          onClick={() => {
            salir();
            onElegir(a);
          }}
        >
          {items[a][1]}
          <span>{items[a][0]}</span>
        </button>
      ))}
    </div>,
    // Dentro de su hoja, si el detalle va en una: fuera, la hoja se quedaría el foco y Esc la cerraría a ella.
    desde.closest(".sheet") ?? document.body,
  );
}
