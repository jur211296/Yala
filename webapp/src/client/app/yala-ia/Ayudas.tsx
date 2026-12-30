/**
 * Las dos ayudas del chat (YAL-861, BAN-45): «Cómo pedirle cosas», con los ejemplos de la app en Anotar, Preguntar y Crear
 * (`ComoPedir24Catalogo`), y «Temas de conversación», con los nombres de la persona.
 */
import { useEffect, useId, useState } from "react";
import { ArrowUpRight, Check, PenLine, X } from "lucide-react";
import { texts } from "../../i18n";
import { tYalaIa as ty, type Ejemplo } from "../../i18n/areas/yala-ia";
import { getJson, type Pagos, type Panel, type Presupuestos } from "../api";
import { named } from "../format";
import { Hoja } from "../Hoja";
import type { Camino } from "./conversacion";
import { masRepetidas, temasDe, type LoQueTiene } from "./temas";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

function Cabeza({ id, titulo, onClose }: { id: string; titulo: string; onClose: () => void }) {
  return (
    <div className="det-h">
      <h2 id={id}>{titulo}</h2>
      <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
        <X {...I} />
      </button>
    </div>
  );
}

const EJEMPLOS: Record<Camino, { nombre: string; bien: readonly Ejemplo[]; evita: readonly Ejemplo[] }> = {
  anotar: { nombre: ty.comoAnotar, bien: ty.anotarBien, evita: ty.anotarEvita },
  preguntar: { nombre: ty.comoPreguntar, bien: ty.preguntarBien, evita: ty.preguntarEvita },
  crear: { nombre: ty.comoCrear, bien: ty.crearBien, evita: ty.crearEvita },
};

export function ComoPedirle({ onElegir, onClose }: { onElegir: (texto: string) => void; onClose: () => void }) {
  const uid = useId();
  const [de, setDe] = useState<Camino>("anotar");
  const e = EJEMPLOS[de];
  return (
    <Hoja className="det-sheet fm-hoja ya-ayuda" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <Cabeza id={`${uid}-t`} titulo={ty.comoTitulo} onClose={onClose} />
      <p className="ya-nota">{ty.comoTexto}</p>
      <span className="seg" role="group" aria-label={ty.comoTitulo}>
        {(Object.keys(EJEMPLOS) as Camino[]).map((k) => (
          <button key={k} type="button" aria-pressed={de === k} onClick={() => setDe(k)}>
            {EJEMPLOS[k].nombre}
          </button>
        ))}
      </span>
      <h3 className="ya-bien">
        <Check {...I} />
        {ty.comoBien}
      </h3>
      <ul className="ya-lista">
        {e.bien.map((x) => (
          <li key={x.texto}>
            <button type="button" onClick={() => onElegir(x.texto)}>
              <span>
                <b>{x.texto}</b>
                {x.porque ? <small>{x.porque}</small> : null}
              </span>
              <PenLine {...I} />
            </button>
          </li>
        ))}
      </ul>
      {de === "anotar" ? <p className="ya-nota">{ty.comoPista}</p> : null}
      <h3 className="ya-evita">
        <X {...I} />
        {ty.comoEvita}
      </h3>
      <ul className="ya-lista">
        {e.evita.map((x) => (
          <li key={x.texto} className="ya-no">
            <b>{x.texto}</b>
            <small>{x.porque}</small>
          </li>
        ))}
      </ul>
    </Hoja>
  );
}

const NADA: LoQueTiene = { categorias: [], subcategorias: [], presupuestos: [], pagos: [] };

/** Lo que nombran los temas. Lo que no llegue se queda sin nombres: la hoja nunca sale vacía. */
async function loQueTiene(): Promise<LoQueTiene> {
  const o = async <T, R>(ruta: string, f: (r: T) => R, nada: R): Promise<R> => {
    try {
      return f(await getJson<T>(ruta));
    } catch {
      return nada;
    }
  };
  const [panel, presupuestos, pagos] = await Promise.all([
    o<Panel, Pick<LoQueTiene, "categorias" | "subcategorias">>(
      "/api/panel",
      (p) => ({
        categorias: p.mes.top_categorias_gasto.map((c) => named(c.categoria)),
        subcategorias: masRepetidas(p.ultimos.movimientos.filter((m) => m.tipo === "gasto").map((m) => (m.subcategoria ? named(m.subcategoria) : null))),
      }),
      { categorias: [], subcategorias: [] },
    ),
    o<Presupuestos, string[]>("/api/presupuestos", (r) => r.presupuestos.filter((p) => p.activo).map((p) => p.nombre), []),
    o<Pagos, string[]>("/api/pagos", (r) => r.proximos.map((p) => p.nombre), []),
  ]);
  return { ...panel, presupuestos, pagos };
}

export function Temas({ onEnviar, onEscribir, onClose }: { onEnviar: (texto: string) => void; onEscribir: (texto: string) => void; onClose: () => void }) {
  const uid = useId();
  const [tiene, setTiene] = useState<LoQueTiene | null>(null);
  useEffect(() => {
    let vivo = true;
    void loQueTiene().then((x) => vivo && setTiene(x));
    return () => {
      vivo = false;
    };
  }, []);
  return (
    <Hoja className="det-sheet fm-hoja ya-ayuda" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <Cabeza id={`${uid}-t`} titulo={ty.temasTitulo} onClose={onClose} />
      {tiene === null ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : (
        temasDe(tiene ?? NADA).map((x) => (
          <section key={x.area} aria-label={x.area}>
            <h3>{x.area}</h3>
            <ul className="ya-lista">
              {x.ejemplos.map((e) => (
                <li key={e.texto}>
                  <button type="button" onClick={() => (e.envia ? onEnviar : onEscribir)(e.texto)}>
                    <span>{e.texto}</span>
                    {e.envia ? <ArrowUpRight {...I} /> : <PenLine {...I} />}
                  </button>
                </li>
              ))}
            </ul>
          </section>
        ))
      )}
    </Hoja>
  );
}
