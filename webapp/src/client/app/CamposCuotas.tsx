/**
 * Las cuotas de una compra con tarjeta: cuántas, con o sin intereses y cuándo toca la primera; debajo, lo que se paga cada mes
 * y en total. Los usan la hoja de una compra (la de Cuotas, la de «Nuevo registro» y la de un gasto ya guardado) y la de un
 * pendiente de la Bandeja. Las reglas y los textos, los de `CompraEnCuotasEditorView` (iPhone).
 */
import { useId, type RefObject } from "react";
import { localeNumeros } from "../i18n";
import { tCuotas as tq, tCuotasEdicion as te } from "../i18n/areas/cuotas";
import { tCuotasCompras as tc } from "../i18n/areas/cuotas-compras";
import { cuotasQueYaCorrieron, diaValido, fraseDeLaPrimera, GRACIA_MAX, plan, type BaseDeLaPrimeraCuota } from "../../worker/lecturas/cuotasCalculo";
import { desdeLaCuota, importeDe, teaElegida } from "./api";
import { Datos, dia, diaCorto } from "./cuotasPiezas";
import { baseElegida, conTea, diaDeLaPrimera, preguntaLaBase, textoDeLaPrimera, type CompraDeCuotas, type ValorCuotas } from "./cuotasPrimera";
import { moneyCompleto } from "./format";
import { Campo, Campos, Interruptor, Segmentos } from "./formulario";
import { alNavegar } from "./CuentaDetalle";
import { escribirDireccion } from "./navegacion";

const enPorcentaje = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 2 }).format(v);

/** La frase bajo la cuota del banco: la TEA que sale, o por qué no sale. Sin nada escrito, nada. */
function FraseDeLaCuota({ b, monto }: { b: ValorCuotas; monto: number }) {
  if (importeDe(b.cuotaBanco ?? "") <= 0) return null;
  const d = desdeLaCuota(b, monto);
  if (d.tipo === "tea" || d.tipo === "sin_intereses") return <p className="fm-nota">{d.tipo === "tea" ? tc.equivale(enPorcentaje(d.tea)) : tc.sinIntereses}</p>;
  return <p className="fm-error">{d.tipo === "no_alcanza" ? tc.noAlcanza(b.cuotas) : d.tipo === "muy_alta" ? tc.muyAlta(b.cuotas) : tc.sinMonto}</p>;
}

export function CamposCuotas({ valor: b, onCambio, compra, monto, divisa, inicial }: {
  valor: ValorCuotas;
  onCambio: (cambio: Partial<ValorCuotas>) => void;
  compra: CompraDeCuotas;
  /** La compra entera. Con 0 no se enseña lo que se paga. */
  monto: number;
  divisa: string;
  /** Donde empieza el foco de la hoja. */
  inicial?: RefObject<HTMLInputElement | null>;
}) {
  const uid = useId();
  const tea = teaElegida(b, monto);
  const p = monto > 0 && b.cuotas >= 2 ? plan(monto, typeof tea === "number" ? tea : 0, b.cuotas) : null;
  const ultima = p?.filas.at(-1)?.cuota ?? 0;
  const pregunta = preguntaLaBase(compra);
  const base = baseElegida(compra, b);
  const maxGracia = Math.max(GRACIA_MAX, compra.guardada?.gracia ?? 0);
  const pago = diaDeLaPrimera(compra, base, b.gracia);
  const frase = fraseDeLaPrimera(compra.fecha, compra.dias, b.gracia, compra.yaExiste ? { hoy: compra.hoy, base } : undefined);
  const cuenta = compra.tarjeta ? escribirDireccion({ sec: "cuentas", id: compra.tarjeta }, "panel") : null;
  /** Al cambiar de un dato al otro, el que ya estaba pasa al otro campo si está vacío. */
  const calcularCon = (desde: "tea" | "cuota") => {
    const cambio: Partial<ValorCuotas> = { desde };
    if (desde === "cuota" && !b.cuotaBanco?.trim() && p && p.interes > 0) cambio.cuotaBanco = p.cuota.toFixed(2);
    if (desde === "tea" && !b.tea.trim() && typeof tea === "number") Object.assign(cambio, conTea(tea));
    onCambio(cambio);
  };
  const filaDeBase = (v: BaseDeLaPrimeraCuota, texto: string) => {
    const primera = diaDeLaPrimera(compra, v, b.gracia);
    const va = v === "ya_iba" ? cuotasQueYaCorrieron(primera, b.cuotas, compra.hoy) : 0;
    return (
      <label className="fm-campo cuo-base">
        <span>
          {texto}
          <small>{va > 0 ? tc.primeraYVa(dia(primera), va, b.cuotas) : tc.primera(dia(primera))}</small>
        </span>
        <input type="radio" name={`${uid}-b`} checked={base === v} onChange={() => onCambio({ base: v })} />
      </label>
    );
  };
  return (
    <>
      {pregunta ? (
        <fieldset className="cuo-bases">
          <legend className="fm-h">{diaValido(compra.dias.corte) !== null ? tc.deUnCorteCerrado : tc.deUnPagoPasado}</legend>
          <div className="fm-campos">
            {filaDeBase("ya_iba", tc.yaIba)}
            {filaDeBase("la_paso_ahora", tc.laPaso)}
          </div>
        </fieldset>
      ) : null}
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
          <Segmentos
            etiqueta={tc.desde}
            opciones={[
              { v: "tea", texto: tc.desdeTea },
              { v: "cuota", texto: tc.desdeCuota },
            ]}
            valor={b.desde ?? "tea"}
            onChange={calcularCon}
          />
        ) : null}
        {!b.conIntereses ? null : b.desde === "cuota" ? (
          <Campo etiqueta={tc.cuotaBanco} htmlFor={`${uid}-cb`}>
            <input id={`${uid}-cb`} inputMode="decimal" value={b.cuotaBanco ?? ""} placeholder="0.00" autoComplete="off" aria-describedby={`${uid}-tean`} onChange={(e) => onCambio({ cuotaBanco: e.target.value })} />
          </Campo>
        ) : (
          <Campo etiqueta={te.tea} htmlFor={`${uid}-tea`}>
            <input id={`${uid}-tea`} inputMode="decimal" value={b.tea} placeholder="0" autoComplete="off" aria-describedby={`${uid}-tean`} onChange={(e) => onCambio({ tea: e.target.value })} />
          </Campo>
        )}
      </Campos>
      {b.conIntereses ? (
        <div id={`${uid}-tean`} className="cuo-notas" aria-live="polite">
          <p className="fm-nota">{b.desde === "cuota" ? tc.cuotaBancoNota : te.teaNota}</p>
          {b.desde === "cuota" ? <FraseDeLaCuota b={b} monto={monto} /> : null}
        </div>
      ) : null}
      <Campos>
        <Campo etiqueta={te.primeraCuota} htmlFor={`${uid}-g`}>
          <select id={`${uid}-g`} value={b.gracia} aria-describedby={`${uid}-f`} onChange={(e) => onCambio({ gracia: Number(e.target.value) })}>
            {Array.from({ length: maxGracia + 1 }, (_, g) => (
              <option key={g} value={g}>
                {g > 0 ? `${dia(diaDeLaPrimera(compra, base, g))} · ${te.gracia(g)}` : dia(diaDeLaPrimera(compra, base, g))}
              </option>
            ))}
          </select>
        </Campo>
      </Campos>
      {/* Una primera cuota guardada en otro día (con otras fechas de la tarjeta) no sale de este cálculo: no se explica. */}
      {frase.pago === pago && (frase.tipo !== "sin_fechas" || cuenta) ? (
        <p className="fm-nota" id={`${uid}-f`} aria-live="polite">
          {textoDeLaPrimera(frase, diaCorto)}
          {frase.tipo === "sin_fechas" && cuenta ? (
            <>
              {" "}
              <a className="cuo-enlace" href={cuenta} onClick={alNavegar(cuenta)}>
                {tc.ponerFechas}
              </a>
            </>
          ) : null}
        </p>
      ) : null}
      {p ? (
        <>
          <Datos
            filas={[
              [tq.cuota, moneyCompleto(p.cuota, divisa), true],
              p.interes > 0 ? [tq.interesTotal, moneyCompleto(p.interes, divisa), true] : null,
              [tq.pagasEnTotal, moneyCompleto(p.total, divisa), true],
            ]}
          />
          {ultima !== p.cuota || p.interes > 0 ? (
            <div className="cuo-notas">
              {ultima !== p.cuota ? <p className="fm-nota amt-s">{tc.ultima(moneyCompleto(ultima, divisa))}</p> : null}
              {p.interes > 0 ? <p className="fm-nota">{tc.seApunta}</p> : null}
            </div>
          ) : null}
        </>
      ) : null}
    </>
  );
}
