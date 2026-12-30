/**
 * «Eliminar» en Categorías y Etiquetas (YAL-848), como en la app: vacía, se confirma y ya; con registros, una categoría se
 * oculta o se mueve entera a otra (`CategoryCannotDeleteAlert`, `CategoryMoveRecordsSheet`), y de una subcategoría se mueven o
 * se borran sus registros (`SubcategoryTransferSheet`). Una etiqueta dice cuántos registros la llevan (`TagFormView`).
 *
 * Referencias de Mobbin: Peec AI (la pregunta, encima de la hoja de edición, con lo que se pierde) y Rocket Money.
 */
import { useEffect, useId, useState, type ReactNode } from "react";
import { Check, Info, Trash2, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tAjustes as ta } from "../../i18n/areas/ajustes";
import { tCuentas as tc } from "../../i18n/areas/cuentas";
import { tRegistrosDetalle } from "../../i18n/areas/registros-detalle";
import {
  eliminarCategoria,
  eliminarEtiqueta,
  guardarCategoria,
  motivoDeEscritura,
  verEliminacionDeCategoria,
  verEliminacionDeEtiqueta,
  type EliminacionDeCategoria,
  type QueSeElimina,
} from "../api";
import { textoDeFallo } from "../formulario";
import { named } from "../format";
import { Hoja } from "../Hoja";
import "../cuentas.css";

const t = texts();
const x = ta.eliminar;
const I = { "aria-hidden": true, focusable: false } as const;

/** El botón rojo del pie de una hoja de edición. */
export function BotonEliminar({ texto, onClick }: { texto: string; onClick: () => void }) {
  return (
    <button className="btn-s danger fm-borrar" type="button" onClick={onClick}>
      <Trash2 {...I} />
      {texto}
    </button>
  );
}

/** Lo que cuelga de una categoría o subcategoría; `null` mientras carga, si es de sistema o si la nube aún no sabe eliminarla. */
export function useEliminable(q: QueSeElimina | null): EliminacionDeCategoria | null {
  const [d, setD] = useState<EliminacionDeCategoria | null>(null);
  const { tipo, id } = q ?? {};
  useEffect(() => {
    if (!tipo || !id) return;
    let vivo = true;
    verEliminacionDeCategoria({ tipo, id }, lang()).then((r) => vivo && setD(r.protegida ? null : r), () => undefined);
    return () => {
      vivo = false;
    };
  }, [tipo, id]);
  return d;
}

/** Cuántos registros llevan la etiqueta; `null` mientras carga o si la nube aún no sabe eliminarla. */
export function useEtiquetaEliminable(id: string | null): number | null {
  const [n, setN] = useState<number | null>(null);
  useEffect(() => {
    if (!id) return;
    let vivo = true;
    verEliminacionDeEtiqueta(id).then((r) => vivo && setN(r.registros), () => undefined);
    return () => {
      vivo = false;
    };
  }, [id]);
  return n;
}

/** El marco de las dos hojas: título, lo que hay que decidir, el error y los dos botones. */
function Marco({ titulo, ocupado, error, onCerrar, children, acciones }: { titulo: string; ocupado: boolean; error: string | null; onCerrar: () => void; children: ReactNode; acciones: ReactNode }) {
  const uid = useId();
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={ocupado ? () => undefined : onCerrar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} disabled={ocupado} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      {children}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">{acciones}</div>
    </Hoja>
  );
}

type Opcion = "ocultar" | "mover" | "sin_asignar" | "borrar";

/** `oculta`: la categoría ya no aparece al registrar, así que ocultarla no es una salida. */
export function HojaEliminarCategoria({ que, inicial, oculta, onCerrar, onHecho }: { que: QueSeElimina; inicial: EliminacionDeCategoria; oculta: boolean; onCerrar: () => void; onHecho: (mensaje: string) => void }) {
  const [d, setD] = useState(inicial);
  const [destino, setDestino] = useState(inicial.destinos[0]?.subcategorias[0]?.id ?? "");
  const [opcion, setOpcion] = useState<Opcion | null>(inicial.destinos.length > 0 ? "mover" : null);
  const [seguro, setSeguro] = useState(false);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const uid = useId();
  const esCategoria = que.tipo === "categoria";
  const textos = esCategoria ? x.categoria : x.subcategoria;
  const vacia = d.registros === 0;
  const elegida = d.destinos.flatMap((c) => c.subcategorias.map((s) => ({ ...s, nombre: `${c.nombre} › ${s.nombre}` }))).find((s) => s.id === destino);

  const correr = async (hacer: () => Promise<unknown>, mensaje: string) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await hacer();
      onHecho(mensaje);
    } catch (err) {
      const motivo = motivoDeEscritura(err);
      setError(motivo === "conflicto" ? x.cambio : textoDeFallo(err, {}));
      // Lo que se enseñaba ya no vale: se vuelve a leer antes de otro intento.
      if (motivo === "conflicto" || motivo === "no_permitido" || motivo === "no_existe") {
        setSeguro(false);
        await verEliminacionDeCategoria(que, lang()).then((r) => {
          setD(r);
          const sigue = r.destinos.some((c) => c.subcategorias.some((s) => s.id === destino));
          if (!sigue) setDestino(r.destinos[0]?.subcategorias[0]?.id ?? "");
        }, () => undefined);
      }
    } finally {
      setOcupado(false);
    }
  };
  const confirmar = () => {
    if (vacia) return correr(() => eliminarCategoria(que, { modo: "vacia" }), x.hecho);
    if (opcion === "ocultar") return correr(() => guardarCategoria(que.id, { oculta: true }), ta.edicion.guardado);
    if (opcion === "borrar") return seguro ? correr(() => eliminarCategoria(que, { modo: "borrar", huella: d.huella }), x.hecho) : setSeguro(true);
    if (opcion === "sin_asignar") return correr(() => eliminarCategoria(que, { modo: "mover", a: "sin_asignar", idioma: lang() }), x.hecho);
    if (opcion === "mover" && elegida) return correr(() => eliminarCategoria(que, { modo: "mover", a: elegida.id, idioma: lang() }), x.hecho);
  };

  // Al mover una categoría viaja todo; en lo demás, lo que no es un registro se queda sin subcategoría.
  const sigue = esCategoria && !vacia;
  const notas = [!sigue && d.pagos + d.favoritos + d.pendientes > 0 ? x.sinSubcategoria : null, !sigue && d.presupuestos_solo > 0 ? x.presupuestosSolo : null].filter((n) => n !== null);
  const cuentas = ([
    [tc.eliminar.pagos, d.pagos],
    [tc.eliminar.favoritos, d.favoritos],
    [tc.eliminar.pendientes, d.pendientes],
    [tc.eliminar.presupuestos, d.presupuestos],
  ] as const).filter(([, n]) => n > 0);
  const tarjeta = (cual: Opcion, etiqueta: string, nota: string, puede = true) => (
    <button className={`cta-forma${cual === "borrar" ? " mal" : ""}`} type="button" role="radio" aria-checked={opcion === cual} disabled={!puede} onClick={() => setOpcion(cual)}>
      <span>
        <b>{etiqueta}</b>
        <small>{nota}</small>
      </span>
      {opcion === cual ? <Check {...I} /> : null}
    </button>
  );
  const accion = vacia ? textos.titulo : opcion === "ocultar" ? x.ocultarla : opcion === "borrar" ? x.borrar : x.moverAccion;
  const listo = vacia || (opcion !== null && (opcion !== "mover" || !!elegida));
  const roja = vacia || opcion === "borrar";

  return (
    <Marco
      titulo={textos.titulo}
      ocupado={ocupado}
      error={error}
      onCerrar={onCerrar}
      acciones={
        <>
          <button className="btn-s" type="button" disabled={ocupado} onClick={seguro ? () => setSeguro(false) : onCerrar}>
            {seguro ? tc.eliminar.atras : ta.edicion.cancelar}
          </button>
          <button className={roja ? "btn-s danger fm-borrar" : "btn-p"} type="button" disabled={ocupado || !listo} aria-busy={ocupado} onClick={() => void confirmar()}>
            {roja ? <Trash2 {...I} /> : null}
            {ocupado ? tRegistrosDetalle.borrando : accion}
          </button>
        </>
      }
    >
      <div className="fm-form">
        {vacia ? (
          <>
            <h3 className="cta-el-t">{textos.pregunta}</h3>
            <p className="cta-el-p">
              <b>{named(d.nombre)}</b> · {textos.aviso}
            </p>
          </>
        ) : seguro ? (
          <>
            <h3 className="cta-el-t">{x.borrarSeguro}</h3>
            <p className="cta-el-p">{x.borrarCuantos(d.registros)}</p>
          </>
        ) : (
          <>
            <div className="cta-el-c">
              <b>{named(d.nombre)}</b>
              <span>{tc.eliminar.registros(d.registros)}</span>
              {cuentas.length > 0 ? <small>{cuentas.map(([n, c]) => `${n}: ${c}`).join(" · ")}</small> : null}
            </div>
            <h3 className="cta-el-t" id={`${uid}-q`}>
              {tc.eliminar.pregunta}
            </h3>
            <div className="cta-formas" role="radiogroup" aria-labelledby={`${uid}-q`}>
              {tarjeta("mover", esCategoria ? x.mover : x.otra, d.destinos.length > 0 ? x.otraNota : x.sinDestinos, d.destinos.length > 0)}
              {opcion === "mover" && d.destinos.length > 0 ? (
                <div className="cta-forma-d cta-destino">
                  <div className="fm-campo">
                    <label htmlFor={`${uid}-d`}>{tc.eliminar.moverA}</label>
                    <select id={`${uid}-d`} value={destino} onChange={(e) => setDestino(e.target.value)}>
                      {d.destinos.map((c) => (
                        <optgroup key={c.id} label={c.nombre}>
                          {c.subcategorias.map((s) => (
                            <option key={s.id} value={s.id}>
                              {s.nombre}
                            </option>
                          ))}
                        </optgroup>
                      ))}
                    </select>
                  </div>
                  {esCategoria && elegida ? <p className="cta-el-p">{x.moverTodo(d.nombre, elegida.nombre, tc.eliminar.registros(d.registros))}</p> : null}
                </div>
              ) : null}
              {d.sin_asignar ? tarjeta("sin_asignar", x.sinAsignar, x.sinAsignarNota) : null}
              {esCategoria ? (oculta ? null : tarjeta("ocultar", x.ocultarla, ta.edicion.ocultarNota)) : tarjeta("borrar", x.borrar, d.solo_mover ? x.soloMover : x.borrarNota, !d.solo_mover)}
            </div>
          </>
        )}
        {notas.length > 0 ? (
          <ul className="cta-notas">
            {notas.map((n) => (
              <li key={n}>
                <Info {...I} />
                {n}
              </li>
            ))}
          </ul>
        ) : null}
      </div>
    </Marco>
  );
}

export function HojaEliminarEtiqueta({ id, nombre, registros, onCerrar, onHecho }: { id: string; nombre: string; registros: number; onCerrar: () => void; onHecho: (mensaje: string) => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const eliminar = async () => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await eliminarEtiqueta(id);
      onHecho(x.hecho);
    } catch (err) {
      setError(motivoDeEscritura(err) === "conflicto" ? x.cambio : textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  return (
    <Marco
      titulo={x.etiqueta.titulo}
      ocupado={ocupado}
      error={error}
      onCerrar={onCerrar}
      acciones={
        <>
          <button className="btn-s" type="button" disabled={ocupado} onClick={onCerrar}>
            {ta.edicion.cancelar}
          </button>
          <button className="btn-s danger fm-borrar" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void eliminar()}>
            <Trash2 {...I} />
            {ocupado ? tRegistrosDetalle.borrando : x.etiqueta.titulo}
          </button>
        </>
      }
    >
      <div className="fm-form">
        <h3 className="cta-el-t">{x.etiqueta.pregunta}</h3>
        <p className="cta-el-p">
          <b>{named(nombre)}</b> · {registros > 0 ? x.quitarla(registros) : x.etiqueta.aviso}
        </p>
      </div>
    </Marco>
  );
}
