/**
 * El selector de cuenta de «Nuevo registro» (NUEVO-24), como `AccountSelectorSheet` de la app: cada cuenta con su ícono, su color y
 * su moneda, las líneas de una tarjeta debajo de ella, y «Nueva cuenta» al final. Mismo panel que el de categorías.
 *
 * Teclado: la cápsula lo abre; dentro, flechas, Inicio y Fin para moverse, Intro o espacio eligen y Esc cierra el panel (no la hoja).
 */
import { useEffect, useId, useRef, useState, type KeyboardEvent } from "react";
import { ChevronDown, CreditCard, Plus } from "lucide-react";
import { tCuentas } from "../../i18n/areas/cuentas";
import { tNuevo } from "../../i18n/areas/nuevo-registro";
import type { Cuenta } from "../api";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";

export type CuentaDeSelector = Pick<Cuenta, "id" | "nombre" | "divisa" | "archivada" | "icono" | "color" | "linea_de">;

/** Cada tarjeta con sus líneas justo debajo. Una línea sin su tarjeta en la lista se queda en su sitio. */
export function conSusLineas<T extends Pick<CuentaDeSelector, "id" | "linea_de">>(cuentas: readonly T[]): T[] {
  const cabezas = cuentas.filter((c) => !c.linea_de || !cuentas.some((x) => x.id === c.linea_de));
  return cabezas.flatMap((c) => [c, ...cuentas.filter((x) => x.linea_de === c.id)]);
}

function Icono({ c }: { c: CuentaDeSelector }) {
  const Ic = iconoLucide(c.icono);
  return (
    <span className="nr-chip-ic" style={{ background: colorSeguro(c.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
      <Ic size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
    </span>
  );
}

export function SelectorCuenta({ nombre, cuentas, valor, vacio, puesta, ninguna, deshabilitado = false, falta = false, onCambio, onNueva }: {
  /** «Cuenta», «Cuenta origen»… */
  nombre: string;
  cuentas: readonly CuentaDeSelector[];
  valor: string;
  /** Lo que dice la cápsula sin cuenta. */
  vacio: string;
  /** El nombre de la puesta si no está entre `cuentas` (la de Grupos). */
  puesta?: string;
  /** El texto de la opción «Sin cuenta». Sin él no sale. */
  ninguna?: string;
  deshabilitado?: boolean;
  falta?: boolean;
  onCambio: (id: string) => void;
  /** «Nueva cuenta». Sin él no sale. */
  onNueva?: () => void;
}) {
  const [abierto, setAbierto] = useState(false);
  const [activa, setActiva] = useState(0);
  const boton = useRef<HTMLButtonElement>(null);
  const lista = useRef<HTMLDivElement>(null);
  const id = useId();
  const filas: (CuentaDeSelector | null)[] = [...(ninguna === undefined ? [] : [null]), ...conSusLineas(cuentas)];
  const elegida = cuentas.find((c) => c.id === valor);

  useEffect(() => {
    if (!abierto) return;
    lista.current?.focus({ preventScroll: true });
    lista.current?.parentElement?.scrollIntoView({ block: "nearest" });
  }, [abierto]);
  useEffect(() => {
    lista.current?.querySelector<HTMLElement>(`[data-i="${activa}"]`)?.scrollIntoView({ block: "nearest" });
  }, [activa, abierto]);

  const cerrar = (devolverFoco = true) => {
    setAbierto(false);
    if (devolverFoco) boton.current?.focus();
  };
  const elegir = (i: number) => {
    const f = filas[i];
    if (f === undefined) return;
    onCambio(f?.id ?? "");
    cerrar();
  };
  const alTeclear = (e: KeyboardEvent<HTMLElement>) => {
    const n = filas.length;
    if (e.key === "Escape") {
      e.stopPropagation();
      cerrar();
    } else if (e.key === "Enter" || e.key === " ") elegir(activa);
    else if (n > 0 && e.key === "ArrowDown") setActiva((a) => (a + 1) % n);
    else if (n > 0 && e.key === "ArrowUp") setActiva((a) => (a - 1 + n) % n);
    else if (e.key === "Home") setActiva(0);
    else if (e.key === "End") setActiva(Math.max(0, n - 1));
    else return;
    e.preventDefault();
  };

  const dicho = elegida ? [elegida.nombre, elegida.divisa, elegida.archivada ? tCuentas.archivada : null].filter(Boolean).join(" · ") : valor && puesta ? puesta : null;
  return (
    <>
      <button
        ref={boton}
        type="button"
        className={`cap-sel cap-cat cap-cta${dicho ? " on" : ""}${falta ? " falta" : ""}`}
        aria-haspopup="listbox"
        aria-expanded={abierto}
        aria-controls={abierto ? `${id}-panel` : undefined}
        aria-label={dicho ? `${nombre}: ${dicho}` : nombre}
        title={dicho ?? undefined}
        disabled={deshabilitado}
        onClick={() => {
          if (abierto) return cerrar();
          setActiva(Math.max(0, filas.findIndex((f) => (f?.id ?? "") === valor)));
          setAbierto(true);
        }}
      >
        {elegida ? <Icono c={elegida} /> : <CreditCard aria-hidden={true} focusable={false} />}
        <span className="cap-txt">{dicho ?? vacio}</span>
        <ChevronDown aria-hidden={true} focusable={false} />
      </button>
      {abierto ? (
        <div
          className="nr-cats"
          id={`${id}-panel`}
          onBlur={(e) => {
            if (e.relatedTarget instanceof Node && !e.currentTarget.contains(e.relatedTarget)) cerrar(false);
          }}
        >
          <div
            className="nr-cats-lista"
            role="listbox"
            tabIndex={0}
            ref={lista}
            aria-label={nombre}
            aria-activedescendant={filas.length > 0 ? `${id}-op-${activa}` : undefined}
            onKeyDown={alTeclear}
          >
            {filas.map((c, i) => (
              <div
                key={c?.id ?? "-"}
                id={`${id}-op-${i}`}
                data-i={i}
                role="option"
                aria-selected={(c?.id ?? "") === valor}
                className={`nr-cats-op${i === activa ? " activa" : ""}${c?.linea_de && cuentas.some((x) => x.id === c.linea_de) ? " nr-linea" : ""}`}
                onMouseMove={() => setActiva(i)}
                onClick={() => elegir(i)}
              >
                {c ? (
                  <Icono c={c} />
                ) : (
                  <span className="nr-chip-ic nr-cats-ninguna" aria-hidden="true">
                    <CreditCard size={13} strokeWidth={2.4} aria-hidden={true} focusable={false} />
                  </span>
                )}
                <span className="nr-cats-nombre">{c ? c.nombre : ninguna}</span>
                {c ? <span className="nr-cats-nota">{[c.divisa, c.archivada ? tCuentas.archivada : null].filter(Boolean).join(" · ")}</span> : null}
              </div>
            ))}
          </div>
          {onNueva ? (
            <button
              type="button"
              className="nr-cats-op nr-cats-nueva"
              onClick={() => {
                cerrar();
                onNueva();
              }}
              onKeyDown={(e) => {
                if (e.key !== "Escape") return;
                e.preventDefault();
                e.stopPropagation();
                cerrar();
              }}
            >
              <Plus size={18} aria-hidden={true} focusable={false} />
              {tNuevo.nuevaCuenta}
            </button>
          ) : null}
        </div>
      ) : null}
    </>
  );
}
