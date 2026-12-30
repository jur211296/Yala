/**
 * ‹ Este mes › de Presupuestos (YAL-870): lo usan la lista y el detalle. Tocar el nombre abre la hoja para saltar a otra semana, otro
 * mes u otro año (`BudgetPeriodSelectorSheet` de la app), y «Ir a hoy» vuelve.
 */
import { useId, useState } from "react";
import { ChevronDown, ChevronLeft, ChevronRight, X } from "lucide-react";
import { addDays, addMonths, daysInclusive, monthStart } from "../../../../../shared-core/src/logic/dates";
import type { TipoDePeriodo } from "../../../worker/lecturas/presupuestos";
import { locale, texts } from "../../i18n";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tMiMes } from "../../i18n/areas/mi-mes";
import { tPresupuestos as tb } from "../../i18n/areas/presupuestos";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { Hoja } from "../Hoja";
import { nombreDelCiclo, nombreDelPeriodo, rango } from "../PresupuestoDetalle";

const t = texts();

type Fechas = { desde: string; hasta: string };

/** Hasta dónde se mueve cada tipo: los topes de `DESPLAZAMIENTOS` del servidor (una prueba lo vigila). */
export const TOPES: Record<TipoDePeriodo, readonly [number, number]> = { semanal: [-520, 52], mensual: [-120, 12], anual: [-20, 5], unico: [0, 0] };

const mesesEntre = (a: string, b: string) => (Number(b.slice(0, 4)) - Number(a.slice(0, 4))) * 12 + Number(b.slice(5, 7)) - Number(a.slice(5, 7));

/** Cuántos períodos hay de `n` al que empieza en ese mes (un ciclo de «Mi mes» se elige por el mes en que empieza). */
export const desplazamientoDelMes = (mes: string, n: number, fechas: Fechas): number => n + mesesEntre(fechas.desde, mes);

/** Las semanas que empiezan en ese mes, con su desplazamiento. */
export function semanasDelMes(mes: string, n: number, fechas: Fechas): { n: number; desde: string; hasta: string }[] {
  const base = addDays(fechas.desde, -7 * n);
  const dias = mes >= base ? daysInclusive(base, mes) - 1 : -(daysInclusive(mes, base) - 1);
  const fin = addMonths(mes, 1);
  const out: { n: number; desde: string; hasta: string }[] = [];
  for (let k = Math.ceil(dias / 7); ; k++) {
    const desde = addDays(base, 7 * k);
    if (desde >= fin) return out;
    out.push({ n: k, desde, hasta: addDays(desde, 6) });
  }
}

const dia = (d: string, o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), { ...o, timeZone: "UTC" }).format(new Date(`${d}T00:00:00Z`));

export function SelectorDePeriodo({ tipo, fechas, n, hoy, porCobro, onElegir }: { tipo: Exclude<TipoDePeriodo, "unico">; fechas: Fechas; n: number; hoy: string; porCobro: boolean; onElegir: (n: number) => void }) {
  const [abierta, setAbierta] = useState(false);
  const [min, max] = TOPES[tipo];
  const ciclo = porCobro && tipo === "mensual";
  const nombre = ciclo ? nombreDelCiclo(fechas, n, hoy) : nombreDelPeriodo(tipo, fechas, n, hoy);
  const debajo = ciclo ? (n === 0 ? tMiMes.nombre : n === -1 ? tMiMes.pasado : null) : tipo === "semanal" && Math.abs(n) > 1 ? null : rango(fechas, hoy);
  return (
    <div className="bdet-sel" role="group" aria-label={tb.periodo}>
      <button className="ib" type="button" onClick={() => onElegir(n - 1)} disabled={n <= min} aria-label={tb.periodoAnterior}>
        <ChevronLeft aria-hidden={true} focusable={false} />
      </button>
      <button className="bdet-sel-t" type="button" aria-haspopup="dialog" title={tPres.elige[tipo]} onClick={() => setAbierta(true)}>
        <span aria-live="polite">
          {nombre}
          <ChevronDown aria-hidden={true} focusable={false} />
        </span>
        {debajo ? <small>{debajo}</small> : null}
      </button>
      <button className="ib" type="button" onClick={() => onElegir(n + 1)} disabled={n >= max} aria-label={tb.periodoSiguiente}>
        <ChevronRight aria-hidden={true} focusable={false} />
      </button>
      {abierta ? (
        <HojaDePeriodo
          tipo={tipo}
          fechas={fechas}
          n={n}
          hoy={hoy}
          onClose={() => setAbierta(false)}
          onElegir={(x) => {
            setAbierta(false);
            if (x !== n) onElegir(x);
          }}
        />
      ) : null}
    </div>
  );
}

function HojaDePeriodo({ tipo, fechas, n, hoy, onClose, onElegir }: { tipo: Exclude<TipoDePeriodo, "unico">; fechas: Fechas; n: number; hoy: string; onClose: () => void; onElegir: (n: number) => void }) {
  const uid = useId();
  const [min, max] = TOPES[tipo];
  const [mes, setMes] = useState(() => monthStart(fechas.desde));
  const anio = Number(mes.slice(0, 4));
  const cabe = (x: number) => x >= min && x <= max;
  /** ¿Hay algo que elegir en ese mes? */
  const mesVale = (m: string) => (tipo === "semanal" ? semanasDelMes(m, n, fechas).some((s) => cabe(s.n)) : cabe(desplazamientoDelMes(m, n, fechas)));
  const meses = (a: number) => Array.from({ length: 12 }, (_, i) => `${a}-${String(i + 1).padStart(2, "0")}-01`);
  const elegido = monthStart(fechas.desde);
  return (
    <Hoja className="det-sheet pre-per" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tPres.elige[tipo]}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {tipo === "anual" ? (
        <div className="pre-per-g">
          {Array.from({ length: max - min + 1 }, (_, i) => max - i).map((x) => (
            <button key={x} type="button" aria-pressed={x === n} onClick={() => onElegir(x)}>
              {Number(fechas.desde.slice(0, 4)) - n + x}
            </button>
          ))}
        </div>
      ) : (
        <>
          <div className="bdet-sel" role="group" aria-label={String(anio)}>
            <button className="ib" type="button" disabled={!meses(anio - 1).some(mesVale)} onClick={() => setMes(`${anio - 1}${mes.slice(4)}`)} aria-label={String(anio - 1)}>
              <ChevronLeft aria-hidden={true} focusable={false} />
            </button>
            <p className="bdet-sel-t" aria-live="polite">
              {anio}
            </p>
            <button className="ib" type="button" disabled={!meses(anio + 1).some(mesVale)} onClick={() => setMes(`${anio + 1}${mes.slice(4)}`)} aria-label={String(anio + 1)}>
              <ChevronRight aria-hidden={true} focusable={false} />
            </button>
          </div>
          <div className="pre-per-g">
            {meses(anio).map((m) => (
              <button
                key={m}
                type="button"
                aria-pressed={m === (tipo === "semanal" ? mes : elegido)}
                aria-label={dia(m, { month: "long", year: "numeric" })}
                disabled={!mesVale(m)}
                onClick={() => (tipo === "semanal" ? setMes(m) : onElegir(desplazamientoDelMes(m, n, fechas)))}
              >
                {dia(m, { month: "short" })}
              </button>
            ))}
          </div>
          {tipo === "semanal" ? (
            <div className="pre-per-s">
              {semanasDelMes(mes, n, fechas).map((s) => (
                <button key={s.n} type="button" aria-pressed={s.n === n} disabled={!cabe(s.n)} aria-label={conTexto(tPres.semanaDel, dia(s.desde, { day: "numeric", month: "long", year: "numeric" }))} onClick={() => onElegir(s.n)}>
                  {rango(s, hoy)}
                </button>
              ))}
            </div>
          ) : null}
        </>
      )}
      {n !== 0 ? (
        <button className="btn-s" type="button" onClick={() => onElegir(0)}>
          {tPres.irAHoy}
        </button>
      ) : null}
    </Hoja>
  );
}
