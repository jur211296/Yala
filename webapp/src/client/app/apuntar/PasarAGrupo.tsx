/**
 * «Compartido» al editar un gasto (YAL-850): pasa un registro tuyo a un gasto de un grupo, como la app
 * (`GroupExpenseFormView` con `PersonalToGroupConversionRequest`). Primero con quién; después el gasto, relleno. El monto, la
 * moneda, la fecha y quién pagó son los del registro y no se tocan; el nombre y entre quiénes, sí.
 *
 * El registro no se borra ni se copia: pasa a ser tu parte de ese gasto, en la misma cuenta. Lo guarda el gateway en una sola
 * operación (`/api/grupos/registro`), y reenviarlo no lo duplica: el id del gasto nace con la hoja.
 */
import { useEffect, useMemo, useRef, useState } from "react";
import { ChevronRight, X } from "lucide-react";
import { enOrden, equalSplit } from "../../../../../shared-core/src/logic/groupSplit";
import { texts } from "../../i18n";
import { tApariencia } from "../../i18n/areas/apariencia";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tAcciones as ta } from "../../i18n/areas/registros-acciones";
import { getJson, motivoDeEscritura, postJson, type GrupoDetalle, type GruposLista, type GrupoTarjeta, type Movimiento } from "../api";
import { dayLabel, moneyCompleto } from "../format";
import { Hoja } from "../Hoja";
import { MontoCompleto } from "../Monto";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";
import "../registros/acciones.css";

const t = texts();

/** El nombre del gasto: la nota y, sin ella, la subcategoría (`PersonalToGroupConversionLogic.expenseDescription`). */
export const nombreDelGasto = (m: Pick<Movimiento, "nota" | "subcategoria">): string => ((m.nota ?? "").replace(/\s+/g, " ").trim() || (m.subcategoria ?? "")).slice(0, 120);

function textoDeFallo(err: unknown): string {
  const motivo = motivoDeEscritura(err);
  if (motivo === "no_permitido" || motivo === "campo:registro") return ta.noSePuedePasar;
  return (tApuntar.noGuardado as Record<string, string>)[motivo] ?? t.grp.errores[motivo.replace(/^campo:/, "")] ?? tApuntar.noGuardado.otro;
}

export function PasarAGrupo({ m, onClose, onHecho }: { m: Movimiento; onClose: () => void; onHecho: (grupo: string) => void }) {
  const [lista, setLista] = useState<(GruposLista & { puedeEscribir?: boolean }) | null>(null);
  const [elegido, setElegido] = useState<GrupoTarjeta | null>(null);
  const [grupo, setGrupo] = useState<GrupoDetalle | null>(null);
  const [falloAlLeer, setFalloAlLeer] = useState(false);
  const [intento, setIntento] = useState(0);
  const [descripcion, setDescripcion] = useState(() => nombreDelGasto(m));
  const [entre, setEntre] = useState<string[]>([]);
  const [guardando, setGuardando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const id = useRef(crypto.randomUUID());
  const importe = Math.abs(m.importe ?? 0);
  const divisa = m.divisa ?? "PEN";

  useEffect(() => {
    let vigente = true;
    setFalloAlLeer(false);
    const leer = elegido
      ? getJson<GrupoDetalle>(`/api/grupos/detalle?${new URLSearchParams({ id: elegido.id })}`).then((g) => {
          if (!vigente) return;
          setGrupo(g);
          setEntre(g.miembros.map((x) => x.clave));
        })
      : getJson<GruposLista & { puedeEscribir?: boolean }>("/api/grupos").then((l) => vigente && setLista(l));
    leer.catch(() => vigente && setFalloAlLeer(true));
    return () => {
      vigente = false;
    };
  }, [elegido, intento]);

  const ordenados = grupo ? enOrden(entre, grupo.ordenReparto) : [];
  const partes = useMemo(() => new Map((equalSplit(importe, ordenados) ?? []).map((p) => [p.member, p.amount])), [importe, ordenados.join("|")]);
  const guardar = async () => {
    if (!grupo || guardando) return;
    if (!descripcion.trim()) return setError(t.grp.errores.descripcion!);
    if (ordenados.length === 0) return setError(t.grp.errores.participantes!);
    setGuardando(true);
    setError(null);
    try {
      await postJson("/api/grupos/registro", { registro: m.id, grupo: grupo.id, id: id.current, descripcion: descripcion.trim(), participantes: ordenados });
      onHecho(grupo.nombre);
    } catch (err) {
      setError(textoDeFallo(err));
      setGuardando(false);
    }
  };

  const cabecera = (
    <div className="det-h">
      <h2 id="pasar-t">{elegido ? elegido.nombre : ta.conQuien}</h2>
      <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );
  const espera = falloAlLeer ? (
    <p className="err" role="alert">
      {t.app.noCargo}{" "}
      <button className="btn-s" type="button" onClick={() => setIntento((n) => n + 1)}>
        {t.app.reintentar}
      </button>
    </p>
  ) : (
    <div aria-busy="true">
      <div className="skel" />
      <div className="skel" style={{ width: "70%" }} />
    </div>
  );

  if (!elegido) {
    const abiertos = (lista?.grupos ?? []).filter((g) => !g.archivado);
    return (
      <Hoja key="con-quien" className="acc-hoja" etiquetadaPor="pasar-t" onClose={onClose}>
        {cabecera}
        {!lista ? (
          espera
        ) : lista.puedeEscribir === false ? (
          <p className="acc-texto">{tApuntar.noGuardado.apagada}</p>
        ) : abiertos.length === 0 ? (
          <p className="acc-texto">{ta.sinGrupos}</p>
        ) : (
          <div className="acc-grupos">
            {abiertos.map((g) => {
              const Icono = iconoLucide(g.icono, "person.2.fill");
              return (
                <button key={g.id} type="button" className="acc-grupo" onClick={() => setElegido(g)}>
                  <span className="circ" style={{ background: colorSeguro(g.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
                    <Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
                  </span>
                  <b>{g.nombre}</b>
                  <ChevronRight size={18} aria-hidden={true} focusable={false} />
                </button>
              );
            })}
          </div>
        )}
      </Hoja>
    );
  }
  return (
    <Hoja key="gasto" className="acc-hoja" etiquetadaPor="pasar-t" onClose={onClose} onSubmit={() => void guardar()}>
      {cabecera}
      <div className="det-top">
        <MontoCompleto importe={importe} divisa={divisa} className="amt det-amt" />
        <span className="acc-texto">
          {dayLabel(m.fecha)} · {t.grp.pagadoPorCampo}: {t.grp.tu}
        </span>
      </div>
      {grupo ? (
        <>
          <label className="fld">
            <span>{t.app.descripcion}</span>
            <input value={descripcion} onChange={(e) => setDescripcion(e.target.value)} maxLength={120} required />
          </label>
          <fieldset className="fld who-list">
            <legend>{t.grp.entre}</legend>
            {grupo.miembros.map((x) => {
              const si = entre.includes(x.clave);
              const parte = partes.get(x.clave);
              return (
                <label className="who" key={x.clave}>
                  <input type="checkbox" checked={si} onChange={() => setEntre((xs) => (si ? xs.filter((y) => y !== x.clave) : [...xs, x.clave]))} />
                  <span className="t">{x.esTu ? t.grp.tu : x.nombre || t.grp.sinNombre}</span>
                  <span className="amt">{si && parte !== undefined ? moneyCompleto(parte, divisa) : ""}</span>
                </label>
              );
            })}
          </fieldset>
          <p className="note-y">
            {ta.seQueda(m.cuenta ?? "")} {tApariencia.repartoIgual}
          </p>
        </>
      ) : (
        espera
      )}
      {error ? (
        <p className="err" role="alert">
          {error}
        </p>
      ) : null}
      <button className="btn-p" type="submit" disabled={!grupo || guardando} aria-busy={guardando}>
        {guardando ? tApuntar.guardando : tApuntar.guardar}
      </button>
    </Hoja>
  );
}
