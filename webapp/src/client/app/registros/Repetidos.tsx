/**
 * «Identificar duplicados» (`RecordsDuplicateLogic` de la app): dentro de lo que se está viendo, los registros que coinciden en
 * lo elegido, juntos y con el que se queda delante. «Quitar repetidos» vuelve a medir antes de borrar: con la pregunta abierta, otro
 * aparato pudo borrar justo el que se queda.
 */
import { useEffect, useState } from "react";
import { Trash2, X } from "lucide-react";
import type { Criterio } from "../../../worker/lecturas/registros";
import { locale, texts } from "../../i18n";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { getJson, type Movimiento } from "../api";
import { FilaRegistro } from "../FilaRegistro";
import { Vacio } from "../mascota/Vacio";
import { NoCargo, ultimoPedido } from "../Shell";
import { PreguntaDeBorrado } from "./Elegir";
import { fechaEnLaFila, rutaDeRepetidos } from "./seleccion";
import "./elegir.css";

const t = texts();
const CRITERIOS: readonly Criterio[] = ["monto", "nota", "subcategoria", "fecha"];

export interface GruposDeRepetidos {
  grupos: Movimiento[][];
  quitar: string[];
  de_grupo: number;
  incompleto: boolean;
}

/** Lo que sigue repetido de lo que se iba a quitar. */
export async function volverAMedir(query: string, por: readonly Criterio[], previsto: readonly string[]): Promise<string[]> {
  const ahora = new Set((await getJson<GruposDeRepetidos>(rutaDeRepetidos(query, por))).quitar);
  return previsto.filter((id) => ahora.has(id));
}

/** «monto, nota, categoría y fecha», en el idioma de la página. */
const enLista = (por: readonly Criterio[]) => new Intl.ListFormat(locale(), { type: "conjunction" }).format(por.map((x) => tv.campos[x]));

export function Repetidos({
  query,
  refresco,
  ocultos,
  abiertoId,
  onAbrir,
  onQuitar,
  onFallo,
  onSalir,
}: {
  query: string;
  refresco: number;
  /** Los que esperan su borrado. */
  ocultos: ReadonlySet<string>;
  abiertoId?: string;
  onAbrir: (m: Movimiento) => void;
  onQuitar: (ids: string[]) => void;
  onFallo: () => void;
  onSalir: () => void;
}) {
  const [por, setPor] = useState<Criterio[]>([...CRITERIOS]);
  const [data, setData] = useState<{ clave: string; r: GruposDeRepetidos } | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const [preguntar, setPreguntar] = useState(false);
  const [midiendo, setMidiendo] = useState(false);
  const clave = rutaDeRepetidos(query, por);
  useEffect(() => {
    setError(false);
    return pedir(
      getJson<GruposDeRepetidos>(clave),
      (r) => setData({ clave, r }),
      () => setError(true),
    );
  }, [clave, refresco, intento, pedir]);

  const r = data?.clave === clave ? data.r : null;
  const grupos = (r?.grupos ?? []).map((g) => g.filter((m) => !ocultos.has(m.id))).filter((g) => g.length > 1);
  const quitar = (r?.quitar ?? []).filter((id) => !ocultos.has(id));
  const total = grupos.reduce((s, g) => s + g.length, 0);
  const confirmar = async () => {
    setPreguntar(false);
    setMidiendo(true);
    try {
      const siguen = await volverAMedir(query, por, quitar);
      if (siguen.length > 0) onQuitar(siguen);
      else setIntento((n) => n + 1);
    } catch {
      onFallo();
    } finally {
      setMidiendo(false);
    }
  };

  return (
    <section className="reg-lista rep" aria-label={tv.identificar} aria-busy={r === null && !error}>
      <div className="cd rep-cab">
        <div className="rep-cab-t">
          <b>{tv.identificar}</b>
          <button className="ib" type="button" onClick={onSalir} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        </div>
        <div className="rep-por" role="group" aria-label={tv.coincidirPor}>
          <span>{tv.coincidirPor}</span>
          {CRITERIOS.map((x) => (
            <button key={x} type="button" className="nr-chip" aria-pressed={por.includes(x)} onClick={() => setPor(CRITERIOS.filter((y) => (y === x ? !por.includes(x) : por.includes(y))))}>
              {tv.campos[x]}
            </button>
          ))}
        </div>
        {grupos.length > 0 ? (
          <div className="rep-pie">
            <span role="status">{tv.encabezado(tv.posibles(total), tv.enGrupos(grupos.length))}</span>
            <button className="btn-s eleg-borrar" type="button" disabled={quitar.length === 0 || midiendo} onClick={() => setPreguntar(true)}>
              <Trash2 aria-hidden={true} focusable={false} />
              {tv.quitarRepetidos}
            </button>
          </div>
        ) : null}
      </div>
      {error && !r ? <NoCargo onRetry={() => setIntento((n) => n + 1)} /> : null}
      {!r && !error ? (
        <div className="cd">
          <div className="skel" style={{ width: "40%" }} />
          <div className="skel" />
        </div>
      ) : null}
      {r && grupos.length === 0 ? (
        <div className="cd">
          <Vacio estado="ayuda" titulo={tv.sinRepetidos} texto={por.length > 0 ? tv.buscamosEn(enLista(por)) : tv.eligeCriterio} />
        </div>
      ) : null}
      {grupos.map((g) => (
        <div key={g[0]!.id} className="reg-dia">
          <div className="dia">
            <span>{tv.iguales(g.length)}</span>
            <small>{tv.seQuedaElPrimero}</small>
          </div>
          <div className="reg-t">
            {g.map((m) => (
              <FilaRegistro key={m.id} m={m} ancha onOpen={onAbrir} abierta={abiertoId === m.id} conFecha={fechaEnLaFila(g, por)} />
            ))}
          </div>
        </div>
      ))}
      {r?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      {preguntar ? (
        <PreguntaDeBorrado
          titulo={tv.quitarN(quitar.length)}
          mensaje={[tv.seQuedaUno, r && r.de_grupo > 0 ? tv.compartidosFuera(r.de_grupo) : null, tv.tendrasUnosSegundos].filter(Boolean).join(" ")}
          accion={tv.quitar}
          onBorrar={() => void confirmar()}
          onCerrar={() => setPreguntar(false)}
        />
      ) : null}
    </section>
  );
}
