/**
 * Al terminar Yala Pro (YAL-860): qué 4 cuentas y qué 3 presupuestos se conservan, como `DowngradeResolutionSheet` de la app.
 * Llega elegido lo mismo que allí (las cuentas por nombre, los presupuestos más nuevos), tocar una de más dice cuál quitar, y lo
 * que no se elige se archiva o queda inactivo: nada se borra.
 *
 * A diferencia de la app se puede dejar para después: la web sabe del plan por un aviso de Apple, que puede tardar, y no puede
 * obligar a archivar a quien sí renovó. Mientras tanto no se crean más.
 */
import { useId, useState } from "react";
import { Archive, Circle, CircleCheck, Hourglass, Info, X } from "lucide-react";
import { texts } from "../../i18n";
import { tPlan as tp } from "../../i18n/areas/plan-gratis";
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { conservarDelPlan } from "../api";
import { IconoCuenta } from "../CuentaDetalle";
import { named } from "../format";
import { textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { Monto } from "../Monto";
import { alternar, LIMITE_CUENTAS, LIMITE_PRESUPUESTOS, porElegir, type LimitesDelPlan } from "../planGratis";
import "./plan-gratis.css";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

function useEleccion(ids: string[], limite: number, aviso: (nombre: string) => string) {
  const [elegidos, setElegidos] = useState<string[]>(() => ids.slice(0, limite));
  const [lleno, setLleno] = useState<string | null>(null);
  const tocar = (id: string, nombre: string) => {
    const r = alternar(elegidos, id, limite);
    if (r === "lleno") return setLleno(aviso(nombre));
    setElegidos(r);
    setLleno(null);
  };
  return { elegidos, lleno, tocar };
}

export function ElegirQueConservar({ limites, onCerrar, onHecho }: { limites: LimitesDelPlan; onCerrar: () => void; onHecho: () => void }) {
  const uid = useId();
  const falta = porElegir(limites) ?? { cuentas: false, presupuestos: false };
  const c = useEleccion(limites.cuentas.map((x) => x.id), LIMITE_CUENTAS, tp.quitaUna);
  const p = useEleccion(limites.presupuestos.map((x) => x.id), LIMITE_PRESUPUESTOS, tp.quitaUno);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [pro, setPro] = useState(false);

  const ambos = falta.cuentas && falta.presupuestos;
  const completo = (!falta.cuentas || c.elegidos.length === LIMITE_CUENTAS) && (!falta.presupuestos || p.elegidos.length === LIMITE_PRESUPUESTOS);
  const guardar = async () => {
    if (ocupado || !completo) return;
    setOcupado(true);
    setError(null);
    try {
      await conservarDelPlan({ ...(falta.cuentas ? { cuentas: c.elegidos } : {}), ...(falta.presupuestos ? { presupuestos: p.elegidos } : {}) });
      onHecho();
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };

  const fila = (id: string, nombre: string, dentro: React.ReactNode, icono: React.ReactNode, e: ReturnType<typeof useEleccion>) => {
    const si = e.elegidos.includes(id);
    return (
      <li key={id}>
        <button type="button" className="fin-fila" aria-pressed={si} onClick={() => e.tocar(id, nombre)}>
          {icono}
          <span className="fin-t">
            <b>{nombre}</b>
            <span>{dentro}</span>
          </span>
          {si ? <CircleCheck className="fin-m" {...I} /> : <Circle className="fin-m" {...I} />}
        </button>
      </li>
    );
  };
  const seccion = (titulo: string, cuantos: string, lleno: string | null, filas: React.ReactNode) => (
    <section className="fin-s" aria-label={titulo}>
      <div className="fin-h">
        <h3>{titulo}</h3>
        <span className="fin-n">{cuantos}</span>
      </div>
      <p className="fin-lleno" role="status">
        {lleno ? (
          <>
            <Info {...I} />
            {lleno}
          </>
        ) : null}
      </p>
      <ul>{filas}</ul>
    </section>
  );

  return (
    <Hoja className="det-sheet fin-pro" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>
          <Hourglass {...I} />
          {tp.termino}
        </h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <p className="fin-p">{ambos ? tp.eligeAmbos(LIMITE_CUENTAS, LIMITE_PRESUPUESTOS) : falta.cuentas ? tp.eligeCuentas(LIMITE_CUENTAS) : tp.eligePresupuestos(LIMITE_PRESUPUESTOS)}</p>
      <p className="fin-nota">
        <Archive {...I} />
        {ambos ? tp.notaAmbos : falta.cuentas ? tp.notaCuentas : tp.notaPresupuestos}
      </p>
      {falta.cuentas
        ? seccion(
            tp.cuentas,
            tp.elegidas(c.elegidos.length, LIMITE_CUENTAS),
            c.lleno,
            limites.cuentas.map((x) => fila(x.id, named(x.nombre), x.divisas.join(" · "), <IconoCuenta c={{ icono: x.icono ?? "", color: x.color }} tam={18} />, c)),
          )
        : null}
      {falta.presupuestos
        ? seccion(
            tp.presupuestos,
            tp.elegidos(p.elegidos.length, LIMITE_PRESUPUESTOS),
            p.lleno,
            limites.presupuestos.map((x) => fila(x.id, named(x.nombre), <Monto importe={x.limite} divisa={x.divisa} />, null, p)),
          )
        : null}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fin-pie">
        <button type="button" className="btn-p" disabled={!completo || ocupado} aria-busy={ocupado} onClick={() => void guardar()}>
          {ambos ? tp.conservarAmbos : falta.cuentas ? tp.conservarCuentas(LIMITE_CUENTAS) : tp.conservarPresupuestos(LIMITE_PRESUPUESTOS)}
        </button>
        <div className="fin-otras">
          <button type="button" className="btn-s" onClick={onCerrar}>
            {tp.masTarde}
          </button>
          <button type="button" className="btn-s" aria-expanded={pro} onClick={() => setPro((v) => !v)}>
            {tp.reactivar}
          </button>
        </div>
        {pro ? <CandadoProIPhone compacto /> : null}
      </div>
    </Hoja>
  );
}
