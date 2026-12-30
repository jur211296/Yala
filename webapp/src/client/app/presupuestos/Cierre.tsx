/**
 * «Cierras en ~S/ 1,160 · S/ 260 sobre lo planeado» de un presupuesto mensual (`PrediccionPresupuestoFila` de la app). La cifra la
 * calcula el servidor (`presupuestosCierre.ts`). Ámbar si pasa lo planeado y verde si queda por debajo: es una previsión, nunca en rosa.
 */
import { conTexto, tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import type { DetalleDePresupuesto, PresupuestoDeLaLista } from "../../../worker/lecturas/presupuestos";
import { BarraDeLinea, FraseDeCierre } from "../flujo/Lineas";
import { conHuecos, diaYMes, Dinero } from "../flujo/piezas";
import { money } from "../format";

export function CierreEnLaFila({ p }: { p: PresupuestoDeLaLista }) {
  return p.cierre ? <FraseDeCierre c={{ tipo: "ritmo", ...p.cierre }} plan={p.limite} divisa={p.divisa} /> : null;
}

export function CierreEnElDetalle({ d }: { d: DetalleDePresupuesto }) {
  const c = d.cierre;
  if (!c) return null;
  if (!("cierre" in c)) return <p className="bdet-cupo">{conTexto(tPres.sinHistoria, diaYMes(c.desde))}</p>;
  const dinero = (importe: number) => <Dinero importe={importe} divisa={d.divisa} />;
  const m = (v: number) => money(v, d.divisa);
  return (
    <div className="bdet-cierre">
      <span className="solo-lectores">{conTexto(tPres.barra, m(d.gastado), m(c.cierre), m(d.limite))}</span>
      <BarraDeLinea real={d.gastado} falta={0} plan={d.limite} cierre={{ tipo: "ritmo", ...c }} />
      <FraseDeCierre c={{ tipo: "ritmo", ...c }} plan={d.limite} divisa={d.divisa} />
      {c.poca_certeza ? null : <small>{conHuecos(tl.rango, dinero(c.minimo), dinero(c.maximo), c.meses)}</small>}
      {d.para_llegar !== null ? <small>{conHuecos(tPres.paraLlegar, dinero(d.para_llegar), Number(d.periodo.hasta.slice(8, 10)))}</small> : null}
    </div>
  );
}
