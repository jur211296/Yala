/**
 * Las cuotas de un pendiente: en un gasto con tarjeta de crédito se eligen, se cambian o se quitan antes de guardarlo, como el
 * chip de cuotas de la app (`CuotasChip`). La fila dice «1 cuota» o «12 cuotas» y abre la hoja con los campos de siempre
 * (`CamposCuotas.tsx`). Lo elegido vive con lo demás corregido y se escribe al guardar.
 */
import { useEffect, useId, useState } from "react";
import { X } from "lucide-react";
import { texts } from "../i18n";
import { deArea } from "../i18n/areas/comun";
import { TEXTOS } from "../i18n/areas/bandeja";
import { tCuotasEdicion as te } from "../i18n/areas/cuotas";
import { GRACIA_MAX, primeraCuota, type DiasTarjeta } from "../../worker/lecturas/cuotasCalculo";
import type { TarjetaDeCuotas } from "../../worker/lecturas/cuotas";
import { getJson, teaDeTexto } from "./api";
import type { CuotasElegidas } from "./bandejaMotor";
import { CamposCuotas, teaComoTexto, type ValorCuotas } from "./CamposCuotas";
import { Hoja } from "./Hoja";

const t = texts();
const tb = deArea(TEXTOS);

/** Lo escrito en la hoja, o qué está mal. */
export function cuotasEscritas(v: ValorCuotas): CuotasElegidas | "cuotas" | "tea" {
  if (!Number.isInteger(v.cuotas) || v.cuotas < 2 || v.cuotas > 60) return "cuotas";
  if (!v.conIntereses) return { cuotas: v.cuotas, tea: 0, gracia: v.gracia };
  const tea = teaDeTexto(v.tea);
  return tea === null || tea <= 0 ? "tea" : { cuotas: v.cuotas, tea, gracia: v.gracia };
}

export const textoCuotas = (n: number | null): string => (n && n > 1 ? tb.nCuotas(n) : tb.unaCuota);

export function HojaCuotas({ elegidas, traidas, tarjeta, fecha, monto, divisa, onElegir, onCerrar }: {
  elegidas: CuotasElegidas | null;
  /** Cuántas trajo el estado de cuenta, si no se tocaron. */
  traidas: number | null;
  /** El id de la cuenta. */
  tarjeta: string;
  fecha: string;
  monto: number;
  divisa: string;
  /** `null`: de una vez. */
  onElegir: (c: CuotasElegidas | null) => void;
  onCerrar: () => void;
}) {
  const uid = useId();
  const [v, setV] = useState<ValorCuotas>({
    cuotas: elegidas?.cuotas ?? traidas ?? 6,
    conIntereses: (elegidas?.tea ?? 0) > 0,
    tea: teaComoTexto(elegidas?.tea ?? 0),
    gracia: elegidas?.gracia ?? 0,
  });
  const [error, setError] = useState<string | null>(null);
  /** El corte y el pago de la tarjeta. Sin ellos la primera cuota es un mes después: el Worker la calcula otra vez al guardar. */
  const [dias, setDias] = useState<DiasTarjeta>({ corte: null, pago: null });
  useEffect(() => {
    let vigente = true;
    getJson<{ tarjetas?: TarjetaDeCuotas[] | null }>("/api/cuotas").then(
      (d) => {
        const x = d.tarjetas?.find((y) => y.id.toLowerCase() === tarjeta);
        if (vigente && x) setDias({ corte: x.corte, pago: x.pago });
      },
      () => undefined,
    );
    return () => {
      vigente = false;
    };
  }, [tarjeta]);
  const guardar = () => {
    const c = cuotasEscritas(v);
    if (typeof c === "string") setError(c === "tea" ? te.errorTea : te.errorCuotas);
    else onElegir(c);
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={guardar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tb.cuotas}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        <CamposCuotas
          valor={v}
          onCambio={(x) => {
            setError(null);
            setV((y) => ({ ...y, ...x }));
          }}
          fechaDeGracia={(g) => primeraCuota(fecha, dias, g)}
          maxGracia={GRACIA_MAX}
          monto={monto}
          divisa={divisa}
        />
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={() => onElegir(null)}>
            {tb.unaCuota}
          </button>
          <button className="btn-p" type="submit">
            {te.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
