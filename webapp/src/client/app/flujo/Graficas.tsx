/** «Ahorro mensual» y «Gastos por revisar», como en la hoja «Gráficas» del iPhone (`CashFlowChartsSheet`). */
import { ChevronRight } from "lucide-react";
import { tFlujo as tf } from "../../i18n/areas/flujo";
import { conTexto, tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tReportes as tr } from "../../i18n/areas/reportes";
import type { FilaLinea, MesDelFlujo } from "../../../worker/lecturas/flujo";
import { cifraDeEje } from "../format";
import { Monto } from "../Monto";
import { ahorro, ahorroPromedio, mesesPasados, porRevisar } from "./logica";
import { conHuecos, Deslizable, Dinero, Disco, nombreDelMes, soloMes } from "./piezas";

const rango = (meses: readonly string[], hoy: string) => conTexto(tl.deA, nombreDelMes(meses[0]!, hoy), nombreDelMes(meses.at(-1)!, hoy));

/** Lo que se guardó cada mes contra lo que decía el plan; los meses que vienen, solo el plan. */
export function AhorroMensual({ meses, elegido, divisa, hoy, onElegir }: { meses: readonly MesDelFlujo[]; elegido: MesDelFlujo; divisa: string; hoy: string; onElegir: (m: MesDelFlujo) => void }) {
  const puntos = ahorro(meses);
  const promedio = ahorroPromedio(puntos);
  const pasados = mesesPasados(meses);
  const valores = puntos.flatMap((p) => [p.real ?? p.plan, p.plan, 0]);
  const [lo, hi] = [Math.min(...valores), Math.max(...valores)];
  const alto = hi - lo || 1;
  const y = (v: number) => ((hi - v) / alto) * 100;
  return (
    <section className="cd flu-cd flu-graficas">
      <header>
        <h2>{tl.ahorro}</h2>
        <p className="flu-ley" aria-hidden="true">
          <span className="ing">{tf.real}</span>
          <span className="l">{tl.planeado}</span>
        </p>
      </header>
      <p className="flu-sub">{tl.ahorroSub}</p>
      {puntos.length < 2 ? (
        <p className="flu-nada">{tl.faltanMeses}</p>
      ) : (
        <>
          {promedio === null ? null : (
            <p className="flu-kpi">
              <small>{conTexto(tl.promedioDe, pasados.length, rango(pasados, hoy))}</small>
              <Monto importe={promedio} divisa={divisa} tam="media" className="amt-s" />
            </p>
          )}
          <Deslizable mes={elegido.mes}>
            <div className="flu-aho" role="group" aria-label={tl.ahorro} style={{ gridTemplateColumns: `repeat(${puntos.length}, minmax(32px, 1fr))` }}>
              {puntos.map((p, i) => {
                const v = p.real ?? p.plan;
                return (
                  <button key={p.mes} type="button" aria-pressed={meses[i] === elegido} onClick={() => onElegir(meses[i]!)}>
                    <span className="flu-aho-b" aria-hidden="true">
                      <em style={{ top: `${y(0)}%` }} />
                      <i className={p.real === null ? "plan" : v < 0 ? "neg" : undefined} style={{ top: `${y(Math.max(v, 0))}%`, height: `${(Math.abs(v) / alto) * 100}%` }} />
                      {p.real === null ? null : <s style={{ top: `${y(p.plan)}%` }} />}
                      <span className={`amt-s${v < 0 ? " neg" : ""}`} style={{ top: `${y(v < 0 ? v : Math.max(v, p.plan))}%` }}>
                        {cifraDeEje(v)}
                      </span>
                    </span>
                    <span aria-hidden="true">{soloMes(p.mes)}</span>
                    <span className="solo-lectores">
                      {nombreDelMes(p.mes, hoy)}.{" "}
                      {p.real === null ? null : (
                        <>
                          {tf.real}: <Dinero importe={p.real} divisa={divisa} />.{" "}
                        </>
                      )}
                      {tl.planeado}: <Dinero importe={p.plan} divisa={divisa} />
                    </span>
                  </button>
                );
              })}
            </div>
          </Deslizable>
        </>
      )}
    </section>
  );
}

/** Dónde se gasta de más, en promedio, contra lo planeado. */
export function GastosPorRevisar({ meses, divisa, hoy, onAbrir }: { meses: readonly MesDelFlujo[]; divisa: string; hoy: string; onAbrir: (l: FilaLinea) => void }) {
  const pasados = mesesPasados(meses);
  const lista = porRevisar(meses);
  const dinero = (importe: number) => <Dinero importe={importe} divisa={divisa} />;
  const [primero] = lista;
  const nombre = (l: FilaLinea) => l.nombre || tr.sinCategoria;
  const entreTodas = lista.reduce((a, x) => a + x.demas, 0);
  const t = tl.pasaste;
  return (
    <section className="cd flu-cd flu-graficas">
      <header>
        <h2>{tl.porRevisar}</h2>
      </header>
      {pasados.length ? <p className="flu-sub">{conTexto(tl.porRevisarPeriodo, rango(pasados, hoy))}</p> : null}
      {!primero ? (
        <p className="flu-nada">{pasados.length < 2 ? tl.faltanMeses : tl.dentroDelPlan}</p>
      ) : (
        <>
          <ul className="flu-rp">
            {lista.map((x) => (
              <li key={x.linea.id} className="flu-cat">
                <button type="button" className="flu-fila" onClick={() => onAbrir(x.linea)}>
                  <Disco de={x.linea} />
                  <span className="flu-tx">
                    <b>{nombre(x.linea)}</b>
                    <small className="flu-datos">
                      <span>{conHuecos(tl.alMes, dinero(x.gastado), dinero(x.plan))}</span>
                      <span className="paso">{conHuecos(tf.tePasaste, dinero(x.demas))}</span>
                    </small>
                  </span>
                  <span />
                  <ChevronRight className="flu-ch" size={16} aria-hidden={true} focusable={false} />
                </button>
              </li>
            ))}
          </ul>
          <p className="flu-pie">
            {pasados.length > 1
              ? lista.length === 1
                ? conHuecos(t.uno, pasados.length, nombre(primero.linea), dinero(primero.demas))
                : conHuecos(t.varios, pasados.length, nombre(primero.linea), dinero(primero.demas), dinero(entreTodas))
              : lista.length === 1
                ? conHuecos(t.esteMesUno, nombre(primero.linea), dinero(primero.demas))
                : conHuecos(t.esteMesVarios, nombre(primero.linea), dinero(primero.demas), dinero(entreTodas))}
          </p>
        </>
      )}
    </section>
  );
}
