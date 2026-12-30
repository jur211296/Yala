/**
 * El límite del plan gratis al crear una cuenta o un presupuesto (YAL-860): lo que sale en lugar del formulario, con el camino
 * a Yala Pro. Quien decide es el Worker (`limitesDelPlan.ts`), que lo vuelve a mirar al guardar.
 */
import { useEffect, useState } from "react";
import { Lock } from "lucide-react";
import { tPlan as tp } from "../../i18n/areas/plan-gratis";
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { ApiError, getJson } from "../api";
import { LIMITE_CUENTAS, LIMITE_PRESUPUESTOS, type LimitesDelPlan } from "../planGratis";
import "./plan-gratis.css";

export type QueLimita = "cuentas" | "presupuestos";

/** ¿El guardado se frenó por el límite del plan? */
export function limiteAlGuardar(err: unknown): QueLimita | null {
  if (!(err instanceof ApiError) || err.body.error !== "requiere_pro") return null;
  return err.body.motivo === "limite_cuentas" ? "cuentas" : err.body.motivo === "limite_presupuestos" ? "presupuestos" : null;
}

/** El límite dicho en una línea, para el error de un formulario. */
export const textoDeLimite = (que: QueLimita): string => (que === "cuentas" ? `${tp.limiteCuentas(LIMITE_CUENTAS)}. ${tp.limiteCuentasCuerpo(LIMITE_CUENTAS)}` : `${tp.limitePresupuestos(LIMITE_PRESUPUESTOS)}. ${tp.limitePresupuestosCuerpo(LIMITE_PRESUPUESTOS)}`);

/**
 * Antes del formulario de crear: `mirando`, `cabe` o, en el límite, cuántas hay ya. Si no se puede preguntar, `cabe`: se escribe
 * y decide el guardado. Con `mira` en falso (editar), no pregunta.
 */
export function useLimite(que: QueLimita, mira: boolean): "mirando" | "cabe" | number {
  const [estado, setEstado] = useState<"mirando" | "cabe" | number>(mira ? "mirando" : "cabe");
  useEffect(() => {
    if (!mira) return;
    let vivo = true;
    getJson<LimitesDelPlan>("/api/plan/limites").then(
      (l) => {
        const hay = l[que].length;
        if (vivo) setEstado(!l.pro && hay >= (que === "cuentas" ? LIMITE_CUENTAS : LIMITE_PRESUPUESTOS) ? hay : "cabe");
      },
      () => vivo && setEstado("cabe"),
    );
    return () => {
      vivo = false;
    };
  }, [que, mira]);
  return estado;
}

/** `hay`: cuántas tiene, que al terminar Pro pueden ser más que las que caben. */
export function LimiteDelPlan({ que, hay, onCerrar }: { que: QueLimita; hay: number; onCerrar?: () => void }) {
  const cuentas = que === "cuentas";
  return (
    <div className="limite" role="status" data-limite={que}>
      <span className="limite-i">
        <Lock aria-hidden={true} focusable={false} />
      </span>
      <h3>{cuentas ? tp.limiteCuentas(hay) : tp.limitePresupuestos(hay)}</h3>
      <p>{cuentas ? tp.limiteCuentasCuerpo(LIMITE_CUENTAS) : tp.limitePresupuestosCuerpo(LIMITE_PRESUPUESTOS)}</p>
      <CandadoProIPhone onCerrar={onCerrar} />
    </div>
  );
}
