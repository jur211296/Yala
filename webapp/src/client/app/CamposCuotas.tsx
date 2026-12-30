/**
 * Las cuotas de una compra con tarjeta: cuántas, con o sin intereses y cuándo toca la primera; debajo, lo que se paga cada mes
 * y en total. Los usan la hoja de una compra (la de Cuotas y la de «Nuevo registro») y la de un pendiente de la Bandeja.
 */
import { useId, type RefObject } from "react";
import { tCuotas as tq, tCuotasEdicion as te } from "../i18n/areas/cuotas";
import { plan } from "../../worker/lecturas/cuotasCalculo";
import type { BorradorCuotas } from "./api";
import { Datos, dia } from "./cuotasPiezas";
import { moneyCompleto } from "./format";
import { Campo, Campos, Interruptor } from "./formulario";

export type ValorCuotas = Pick<BorradorCuotas, "cuotas" | "conIntereses" | "tea" | "gracia">;

/** La TEA guardada (fracción) como se escribe en el campo (%), sin ceros de más. */
export const teaComoTexto = (tea: number) => (tea > 0 ? String(Math.round(tea * 1e6) / 1e4) : "");
const teaDe = (b: ValorCuotas) => {
  if (!b.conIntereses) return 0;
  const pct = Number(b.tea.trim().replace(/\s|%/g, "").replace(",", "."));
  return Number.isFinite(pct) && pct > 0 ? pct / 100 : 0;
};

export function CamposCuotas({ valor: b, onCambio, fechaDeGracia, maxGracia, monto, divisa, inicial }: {
  valor: ValorCuotas;
  onCambio: (cambio: Partial<ValorCuotas>) => void;
  /** El día de la primera cuota con esos meses de gracia. */
  fechaDeGracia: (gracia: number) => string;
  maxGracia: number;
  /** La compra entera. Con 0 no se enseña lo que se paga. */
  monto: number;
  divisa: string;
  /** Donde empieza el foco de la hoja. */
  inicial?: RefObject<HTMLInputElement | null>;
}) {
  const uid = useId();
  const p = monto > 0 && b.cuotas >= 2 ? plan(monto, teaDe(b), b.cuotas) : null;
  return (
    <>
      <Campos>
        <Campo etiqueta={te.numCuotas} htmlFor={`${uid}-n`}>
          <input
            id={`${uid}-n`}
            ref={inicial}
            type="number"
            min={2}
            max={60}
            // Se escribe cifra a cifra («1», «12»): el mínimo de 2 lo mira quien guarda, no el campo a medias.
            value={b.cuotas || ""}
            onChange={(e) => onCambio({ cuotas: Math.max(0, Math.min(60, Math.trunc(Number(e.target.value) || 0))) })}
          />
        </Campo>
        <Interruptor etiqueta={te.conIntereses} valor={b.conIntereses} onChange={(v) => onCambio({ conIntereses: v })} />
        {b.conIntereses ? (
          <Campo etiqueta={te.tea} htmlFor={`${uid}-tea`}>
            <input id={`${uid}-tea`} inputMode="decimal" value={b.tea} placeholder="0" autoComplete="off" aria-describedby={`${uid}-tean`} onChange={(e) => onCambio({ tea: e.target.value })} />
          </Campo>
        ) : null}
        <Campo etiqueta={te.primeraCuota} htmlFor={`${uid}-g`}>
          <select id={`${uid}-g`} value={b.gracia} onChange={(e) => onCambio({ gracia: Number(e.target.value) })}>
            {Array.from({ length: maxGracia + 1 }, (_, g) => (
              <option key={g} value={g}>
                {g > 0 ? `${dia(fechaDeGracia(g))} · ${te.gracia(g)}` : dia(fechaDeGracia(g))}
              </option>
            ))}
          </select>
        </Campo>
      </Campos>
      {b.conIntereses ? (
        <p className="fm-nota" id={`${uid}-tean`}>
          {te.teaNota}
        </p>
      ) : null}
      {p ? (
        <Datos
          filas={[
            [tq.cuota, moneyCompleto(p.cuota, divisa), true],
            p.interes > 0 ? [tq.interesTotal, moneyCompleto(p.interes, divisa), true] : null,
            [tq.pagasEnTotal, moneyCompleto(p.total, divisa), true],
          ]}
        />
      ) : null}
    </>
  );
}
