/**
 * «Eliminar cuenta» (YAL-847), como la hoja de la app (`AccountRemovalSheet`): vacía, se confirma y ya; con algo dentro, se
 * elige entre moverlo a otra cuenta —con cómo queda su saldo— o borrar los registros, que pide una segunda confirmación con la
 * cifra. Lo que se puede y cómo queda lo dice el servidor (`worker/escrituraCuentas.ts`), que comprueba al confirmar que nada
 * cambió desde que se enseñó.
 *
 * Referencias de Mobbin: Monarch (qué cambia al eliminar la cuenta, desde su formulario) y Canva (la salida de traspasar antes
 * de borrar).
 */
import { useEffect, useId, useState } from "react";
import { Check, Info, Trash2, X } from "lucide-react";
import { texts } from "../i18n";
import { tCuentas as tc } from "../i18n/areas/cuentas";
import { eliminarCuenta, motivoDeEscritura, verEliminacion, type EliminacionDeCuenta } from "./api";
import { Campo, Campos, textoDeFallo } from "./formulario";
import { money, named } from "./format";
import { Hoja } from "./Hoja";
import { usePreferencias } from "./preferencias";

const t = texts();
const x = tc.eliminar;
const I = { "aria-hidden": true, focusable: false } as const;

/** `linea`: la moneda, si lo que se elimina es una línea de una tarjeta. */
export function HojaEliminarCuenta({ id, linea, onCerrar, onEliminada }: { id: string; linea: string | null; onCerrar: () => void; onEliminada: () => void }) {
  const [d, setD] = useState<EliminacionDeCuenta | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [opcion, setOpcion] = useState<"mover" | "borrar" | null>(null);
  const [destino, setDestino] = useState<string | null>(null);
  const [seguro, setSeguro] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  const [intento, setIntento] = useState(0);
  const { soloGastos } = usePreferencias();
  const uid = useId();

  useEffect(() => {
    let vivo = true;
    verEliminacion(id).then(
      (r) => {
        if (!vivo) return;
        const primero = r.destinos.find((y) => y.puede)?.id ?? null;
        setD(r);
        setDestino(primero);
        setOpcion(primero ? "mover" : r.puede_borrar ? "borrar" : null);
        setSeguro(false);
      },
      (err) => vivo && setError(motivoDeEscritura(err) === "otro" ? x.noSeLeyo : textoDeFallo(err, {})),
    );
    return () => {
      vivo = false;
    };
  }, [id, intento]);

  const eliminar = async (a: { id: string; divisa: string } | null) => {
    if (ocupado || !d) return;
    setOcupado(true);
    setError(null);
    try {
      await eliminarCuenta(id, a, d.huella);
      onEliminada();
    } catch (err) {
      const motivo = motivoDeEscritura(err);
      setError(motivo === "conflicto" ? x.cambio : textoDeFallo(err, { tasas: x.faltanTasas }));
      // Lo que se enseñaba ya no vale: se vuelve a leer antes de otro intento.
      if (motivo === "conflicto" || motivo === "no_permitido") {
        setD(null);
        setIntento((n) => n + 1);
      }
    } finally {
      setOcupado(false);
    }
  };

  const elegido = d?.destinos.find((y) => y.id === destino);
  const puedeMover = d?.destinos.some((y) => y.puede) ?? false;
  const mover = opcion === "mover" && elegido?.puede === true;
  const notas = !d
    ? []
    : mover && elegido.puede
      ? [
          elegido.convierte ? x.convierte(elegido.divisa) : null,
          elegido.quitadas > 0 ? x.quitadas(named(d.nombre), named(elegido.nombre)) : null,
          d.presupuestos > 0 ? x.presupuestosMiran(named(elegido.nombre)) : null,
        ]
      : opcion === "borrar"
        ? [d.con_transferencias ? x.otraPata : null, d.pagos + d.favoritos + d.pendientes > 0 ? x.sinCuenta : null, d.presupuestos_solo_esta > 0 ? x.presupuestosSolo : null]
        : [];
  const lista = notas.filter((n) => n !== null);
  const titulo = linea ? x.linea(linea) : x.titulo;
  const cuentas = d
    ? ([
        [x.pagos, d.pagos],
        [x.favoritos, d.favoritos],
        [x.pendientes, d.pendientes],
        [x.presupuestos, d.presupuestos],
      ] as const).filter(([, n]) => n > 0)
    : [];
  const tarjeta = (cual: "mover" | "borrar", etiqueta: string, nota: string, puede: boolean) => (
    <button className={`cta-forma${cual === "borrar" ? " mal" : ""}`} type="button" role="radio" aria-checked={opcion === cual} disabled={!puede} onClick={() => setOpcion(cual)}>
      <span>
        <b>{etiqueta}</b>
        <small>{nota}</small>
      </span>
      {opcion === cual ? <Check {...I} /> : null}
    </button>
  );
  const detalle = lista.length > 0 ? (
    <ul className="cta-notas">
      {lista.map((n) => (
        <li key={n}>
          <Info {...I} />
          {n}
        </li>
      ))}
    </ul>
  ) : null;

  return (
    <Hoja
      className="det-sheet fm-hoja"
      etiquetadaPor={`${uid}-t`}
      onClose={ocupado ? () => undefined : onCerrar}
    >
      <div className="det-h">
        <h2 id={`${uid}-t`}>{titulo}</h2>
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
      ) : d.vacia ? (
        <div className="fm-form">
          <h3 className="cta-el-t">{x.vaciaTitulo(named(d.nombre))}</h3>
          <p className="cta-el-p">{x.vacia}</p>
        </div>
      ) : seguro ? (
        <div className="fm-form">
          <h3 className="cta-el-t">{x.seguro}</h3>
          <Campos>
            <Campo etiqueta={x.seguroCuantos}>
              <b className="cta-cuantos">{d.registros}</b>
            </Campo>
          </Campos>
          <p className="cta-el-p">{x.seguroNota}</p>
          {detalle}
        </div>
      ) : (
        <div className="fm-form">
          <div className="cta-el-c">
            <b>{named(d.nombre)}</b>
            <span>
              {x.registros(d.registros)}
              {soloGastos ? null : (
                <>
                  {" · "}
                  <span className="amt-s">{money(d.saldo, d.divisa)}</span>
                </>
              )}
            </span>
            {cuentas.length > 0 ? <small>{cuentas.map(([n, c]) => `${n}: ${c}`).join(" · ")}</small> : null}
          </div>
          <h3 className="cta-el-t" id={`${uid}-q`}>
            {x.pregunta}
          </h3>
          <div className="cta-formas" role="radiogroup" aria-labelledby={`${uid}-q`}>
            {tarjeta("mover", x.mover, puedeMover ? x.moverNota : d.destinos.length === 0 ? x.sinDestino : d.destinos.some((y) => !y.puede && y.motivo === "tasas") ? x.faltanTasas : x.sinDestinoPosible, puedeMover)}
            {mover && elegido.puede ? (
              <div className="cta-forma-d cta-destino">
                <div className="fm-campo">
                  <label htmlFor={`${uid}-d`}>{x.moverA}</label>
                  <select id={`${uid}-d`} value={elegido.id} onChange={(e) => setDestino(e.target.value)}>
                    {d.destinos.map((y) => (
                      <option key={y.id} value={y.id} disabled={!y.puede}>
                        {`${named(y.nombre)} · ${y.divisa}`}
                      </option>
                    ))}
                  </select>
                </div>
                {soloGastos || !elegido.saldo ? null : <p className="amt-s">{`${named(elegido.nombre)}: ${money(elegido.saldo.antes, elegido.divisa)} → ${money(elegido.saldo.despues, elegido.divisa)}`}</p>}
              </div>
            ) : null}
            {tarjeta("borrar", x.borrar, d.puede_borrar ? x.borrarNota : x.soloMover, d.puede_borrar)}
          </div>
          {puedeMover && opcion === "mover"
            ? (["moneda", "tasas"] as const).map((motivo) => {
                const cuales = d.destinos.filter((y) => !y.puede && y.motivo === motivo).map((y) => named(y.nombre));
                return cuales.length > 0 ? (
                  <p key={motivo} className="fm-nota">
                    <b>{cuales.join(", ")}</b> · {motivo === "tasas" ? x.faltanTasas : x.otraMoneda}
                  </p>
                ) : null;
              })
            : null}
          {detalle}
        </div>
      )}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" disabled={ocupado} onClick={seguro ? () => setSeguro(false) : onCerrar}>
          {seguro ? x.atras : tc.form.cancelar}
        </button>
        {!d ? null : mover && !d.vacia && elegido ? (
          <button className="btn-p" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void eliminar(elegido)}>
            {ocupado ? x.eliminando : x.moverAccion(named(d.nombre))}
          </button>
        ) : (
          <button
            className="btn-s danger fm-borrar"
            type="button"
            disabled={ocupado || (!d.vacia && opcion === null)}
            aria-busy={ocupado}
            onClick={() => (d.vacia || seguro ? void eliminar(null) : setSeguro(true))}
          >
            <Trash2 {...I} />
            {ocupado ? x.eliminando : d.vacia ? x.titulo : seguro ? x.seguroAccion : x.borrarAccion}
          </button>
        )}
      </div>
    </Hoja>
  );
}
