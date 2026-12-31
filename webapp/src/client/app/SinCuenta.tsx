/**
 * Los registros que se quedaron sin cuenta (PANEL-34): el aviso del Panel (`OrphanedRecordsBanner`) y su hoja (`OrphanedRecordsSheet`),
 * que dice cuáles son y los pasa a una cuenta. El aviso no se cierra: es dinero que falta en las cifras, y se va cuando no queda ninguno.
 *
 * Lo que se puede y qué pasa con cada uno lo dice el servidor (`worker/escrituraSinCuenta.ts`), que comprueba al confirmar que nada
 * cambió desde que se enseñó.
 *
 * Referencias de Mobbin: Expensify (lo pendiente arriba de todo, con su acción) y Monarch (a qué cuenta pasa lo de la que se elimina).
 */
import "./sin-cuenta.css";
import { useEffect, useId, useRef, useState } from "react";
import { ChevronRight, Info, Inbox, X } from "lucide-react";
import { texts } from "../i18n";
import { tCuentas } from "../i18n/areas/cuentas";
import { tSinCuenta as ts } from "../i18n/areas/sin-cuenta";
import { motivoDeEscritura, moverSinCuenta, verSinCuenta, type RegistrosSinCuenta } from "./api";
import { textoDeFallo } from "./formulario";
import { money, named, shortDate } from "./format";
import { Hoja } from "./Hoja";
import { capaDe, nav, usePaso } from "./navegacion";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

export function Aviso({ n }: { n: number }) {
  return (
    <button type="button" className="cd sc-aviso" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "sin-cuenta" })}>
      <Inbox {...I} />
      <span className="sc-t">
        <b>
          {ts.titulo} <span className="badge">{n}</span>
        </b>
        <span>{ts.aviso}</span>
        <span className="sc-ir">{ts.elegir}</span>
      </span>
      <ChevronRight className="sc-chev" {...I} />
    </button>
  );
}

export function AvisoSinCuenta({ n, alMover }: { n: number; /** Ya tienen cuenta: saldos y Panel se vuelven a pedir. */ alMover: () => void }) {
  const capa = capaDe(usePaso(), "sin-cuenta");
  // Lo de detrás se vuelve a pedir con la hoja ya cerrada: antes, se montaría otra vez y volvería a leer.
  const movidos = useRef(false);
  const abierta = capa !== undefined;
  useEffect(() => {
    if (abierta || !movidos.current) return;
    movidos.current = false;
    alMover();
  }, [abierta, alMover]);
  return (
    <>
      {n > 0 ? <Aviso n={n} /> : null}
      {capa ? (
        <HojaSinCuenta
          onCerrar={() => nav().cerrar()}
          onMovidos={() => {
            movidos.current = true;
            nav().cerrarSuya(capa);
          }}
        />
      ) : null}
    </>
  );
}

/** Lo que conviene saber antes de moverlos a esa cuenta. */
export function notasDe(d: RegistrosSinCuenta["destinos"][number]): string[] {
  return [d.convierte > 0 ? ts.convierte(d.divisa) : null, d.tal_cual > 0 ? ts.talCual : null, d.quitadas > 0 ? ts.quitadas(named(d.nombre)) : null].filter((x) => x !== null);
}

export function HojaSinCuenta({ onCerrar, onMovidos }: { onCerrar: () => void; onMovidos: () => void }) {
  const [d, setD] = useState<RegistrosSinCuenta | null>(null);
  const [destino, setDestino] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [intento, setIntento] = useState(0);
  const uid = useId();

  useEffect(() => {
    let vivo = true;
    verSinCuenta().then(
      (r) => {
        if (!vivo) return;
        setD(r);
        setDestino((antes) => r.destinos.find((x) => x.id === antes)?.id ?? r.destinos.find((x) => !x.faltan_tasas)?.id ?? r.destinos[0]?.id ?? null);
      },
      (err) => vivo && setError(motivoDeEscritura(err) === "otro" ? ts.noSeLeyo : textoDeFallo(err, {})),
    );
    return () => {
      vivo = false;
    };
  }, [intento]);

  const elegido = d?.destinos.find((x) => x.id === destino);
  const mover = async () => {
    if (ocupado || !d || !elegido) return;
    setOcupado(true);
    setError(null);
    try {
      await moverSinCuenta(elegido, d.huella);
      onMovidos();
    } catch (err) {
      const motivo = motivoDeEscritura(err);
      setError(motivo === "conflicto" ? ts.cambio : textoDeFallo(err, { tasas: ts.faltanTasas }));
      // Lo que se enseñaba ya no vale: se vuelve a leer antes de otro intento.
      if (motivo === "conflicto" || motivo === "no_permitido") {
        setD(null);
        setIntento((n) => n + 1);
      }
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={ocupado ? () => undefined : onCerrar} onSubmit={() => void mover()}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ts.titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} disabled={ocupado} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      {!d ? (
        error ? null : (
          <div aria-busy="true">
            <div className="skel" />
            <div className="skel" style={{ width: "60%" }} />
          </div>
        )
      ) : (
        <div className="fm-form">
          <p className="cta-el-p">{ts.intro}</p>
          <h3 className="fm-h">
            {ts.cuales} <span className="badge">{d.n}</span>
          </h3>
          <ul className="sc-lista">
            {d.registros.map((r) => (
              <li key={r.id}>
                <span>
                  <b>{r.nombre ?? ts.sinNombre}</b>
                  {r.dia ? <small>{shortDate(`${r.dia}T12:00:00`)}</small> : null}
                </span>
                <span className={`amt${r.importe > 0 ? " in" : ""}`}>{money(r.importe, r.divisa)}</span>
              </li>
            ))}
          </ul>
          {d.n > d.registros.length ? <p className="fm-nota">{ts.yMas(d.n - d.registros.length)}</p> : null}
          {elegido ? (
            <>
              <div className="fm-campos">
                <div className="fm-campo">
                  <label htmlFor={`${uid}-d`}>{ts.moverA}</label>
                  <select id={`${uid}-d`} value={elegido.id} disabled={ocupado} onChange={(e) => setDestino(e.target.value)}>
                    {d.destinos.map((x) => (
                      <option key={x.id} value={x.id}>
                        {`${named(x.nombre)} · ${x.divisa}`}
                      </option>
                    ))}
                  </select>
                </div>
              </div>
              {elegido.faltan_tasas ? (
                <p className="fm-nota">{ts.faltanTasas}</p>
              ) : notasDe(elegido).length > 0 ? (
                <ul className="cta-notas">
                  {notasDe(elegido).map((n) => (
                    <li key={n}>
                      <Info {...I} />
                      {n}
                    </li>
                  ))}
                </ul>
              ) : null}
            </>
          ) : (
            <p className="fm-nota">{ts.sinDestino}</p>
          )}
        </div>
      )}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" disabled={ocupado} onClick={onCerrar}>
          {tCuentas.form.cancelar}
        </button>
        <button className="btn-p" type="submit" disabled={ocupado || !elegido || elegido.faltan_tasas || d?.n === 0} aria-busy={ocupado}>
          {ocupado ? ts.moviendo : elegido ? ts.mover(named(elegido.nombre)) : ts.moverSolo}
        </button>
      </div>
    </Hoja>
  );
}
