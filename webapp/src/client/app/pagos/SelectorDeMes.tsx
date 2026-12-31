/**
 * El rótulo del mes, que abre los doce meses de un año (PAGO-38): de diciembre a junio en dos toques, no en seis. En la app, tocar el
 * mes abre la rueda (`ScheduledPaymentPeriodSelectorSheet`).
 */
import { useEffect, useId, useRef, useState } from "react";
import { ChevronDown, ChevronLeft, ChevronRight } from "lucide-react";
import { locale } from "../../i18n";
import { tRepetidos as tx } from "../../i18n/areas/pagos-repetidos";

const nombre = (mes: number, largo: boolean) => new Intl.DateTimeFormat(locale(), { month: largo ? "long" : "short", timeZone: "UTC" }).format(new Date(Date.UTC(2026, mes - 1, 1))).replace(/\.$/, "");

export function SelectorDeMes({ mes, hoy, rotulo, onElegir }: { mes: string; hoy: string; rotulo: string; onElegir: (mes: string) => void }) {
  const [abierto, setAbierto] = useState(false);
  const [anio, setAnio] = useState(Number(mes.slice(0, 4)));
  const caja = useRef<HTMLDivElement | null>(null);
  const boton = useRef<HTMLButtonElement | null>(null);
  const panel = useRef<HTMLDivElement | null>(null);
  const uid = useId();

  useEffect(() => {
    if (!abierto) return;
    (panel.current?.querySelector<HTMLElement>('.smes-m[aria-pressed="true"]') ?? panel.current?.querySelector<HTMLElement>(".smes-m"))?.focus();
    const fuera = (e: Event) => {
      if (e.target instanceof Node && !caja.current?.contains(e.target)) setAbierto(false);
    };
    document.addEventListener("pointerdown", fuera);
    return () => document.removeEventListener("pointerdown", fuera);
  }, [abierto]);

  const cerrar = () => {
    setAbierto(false);
    boton.current?.focus({ preventScroll: true });
  };
  const alTeclear = (e: React.KeyboardEvent) => {
    if (e.key === "Escape") {
      e.stopPropagation();
      return cerrar();
    }
    const meses = [...(panel.current?.querySelectorAll<HTMLElement>(".smes-m") ?? [])];
    const i = meses.indexOf(document.activeElement as HTMLElement);
    const paso = ({ ArrowRight: 1, ArrowLeft: -1, ArrowDown: 3, ArrowUp: -3 } as Record<string, number>)[e.key];
    if (i < 0 || !paso || !meses[i + paso]) return;
    e.preventDefault();
    meses[i + paso]!.focus();
  };

  return (
    <div className="smes" ref={caja} onBlur={(e) => { if (e.relatedTarget instanceof Node && !caja.current?.contains(e.relatedTarget)) setAbierto(false); }}>
      <h2 className="pmes-t" aria-live="polite">
        <button
          ref={boton}
          type="button"
          className="smes-b"
          aria-expanded={abierto}
          aria-controls={abierto ? uid : undefined}
          title={tx.elegirMes}
          onClick={() => {
            setAnio(Number(mes.slice(0, 4)));
            setAbierto((x) => !x);
          }}
        >
          {rotulo}
          <ChevronDown size={18} aria-hidden={true} focusable={false} />
        </button>
      </h2>
      {abierto ? (
        <div id={uid} ref={panel} className="smes-p" role="group" aria-label={tx.elegirMes} onKeyDown={alTeclear}>
          <div className="smes-a">
            <button type="button" className="ib" onClick={() => setAnio((x) => x - 1)} aria-label={String(anio - 1)}>
              <ChevronLeft aria-hidden={true} focusable={false} />
            </button>
            <b aria-live="polite">{anio}</b>
            <button type="button" className="ib" onClick={() => setAnio((x) => x + 1)} aria-label={String(anio + 1)}>
              <ChevronRight aria-hidden={true} focusable={false} />
            </button>
          </div>
          <div className="smes-g">
            {Array.from({ length: 12 }, (_, i) => {
              const este = `${String(anio).padStart(4, "0")}-${String(i + 1).padStart(2, "0")}`;
              return (
                <button
                  key={i}
                  type="button"
                  className={`smes-m${este === hoy.slice(0, 7) ? " hoy" : ""}`}
                  aria-pressed={este === mes}
                  aria-label={`${nombre(i + 1, true)} ${anio}`}
                  onClick={() => {
                    cerrar();
                    onElegir(este);
                  }}
                >
                  {nombre(i + 1, false)}
                </button>
              );
            })}
          </div>
        </div>
      ) : null}
    </div>
  );
}
