/**
 * «Presupuestos en el Panel» (`BudgetsFavoritesSettingsView` de la app): cuáles llevan estrella y en qué orden salen en la tarjeta del
 * Panel y en el widget. Cada cambio se guarda al momento.
 */
import "../ajustes/ajustes.css";
import { useEffect, useId, useState } from "react";
import { ArrowDown, ArrowUp, Star, X } from "lucide-react";
import type { ListaDePresupuestos } from "../../../worker/lecturas/presupuestos";
import { texts } from "../../i18n";
import { tAjustes } from "../../i18n/areas/ajustes";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { getJson, guardarFavoritosDePresupuesto, mover } from "../api";
import { textoDeFallo } from "../formulario";
import { named } from "../format";
import { Hoja } from "../Hoja";
import { NoCargo } from "../Shell";

const t = texts();
const tf = tPres.favoritos;
const ed = tAjustes.edicion;
const IC = { "aria-hidden": true, focusable: false } as const;

export function HojaFavoritos({ onClose, onCambio }: { onClose: () => void; onCambio: () => void }) {
  const uid = useId();
  const [lista, setLista] = useState<ListaDePresupuestos["presupuestos"] | null>(null);
  const [ids, setIds] = useState<string[]>([]);
  const [fallo, setFallo] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [vuelta, setVuelta] = useState(0);
  useEffect(() => {
    let vivo = true;
    setFallo(false);
    getJson<ListaDePresupuestos>("/api/presupuestos").then(
      (r) => {
        if (!vivo) return;
        setLista(r.presupuestos);
        setIds(
          r.presupuestos
            .filter((p) => p.favorito)
            .sort((a, b) => a.orden_favorito - b.orden_favorito)
            .map((p) => p.id),
        );
      },
      () => vivo && setFallo(true),
    );
    return () => {
      vivo = false;
    };
  }, [vuelta]);

  const guardar = async (nuevos: string[]) => {
    const antes = ids;
    setIds(nuevos);
    setOcupado(true);
    setError(null);
    try {
      await guardarFavoritosDePresupuesto(nuevos);
      onCambio();
    } catch (err) {
      setIds(antes);
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  const de = new Map((lista ?? []).map((p) => [p.id, p]));
  const otros = (lista ?? []).filter((p) => !ids.includes(p.id));
  const estrella = (id: string, on: boolean) => (
    <button
      className="ib cat-ed"
      type="button"
      disabled={ocupado}
      aria-pressed={on}
      aria-label={`${on ? tf.quitar : tf.poner}: ${named(de.get(id)!.nombre)}`}
      onClick={() => void guardar(on ? ids.filter((x) => x !== id) : [...ids, id])}
    >
      <Star className={on ? "bud-fav" : undefined} {...IC} />
    </button>
  );
  return (
    <Hoja className="det-sheet pre-favs" etiquetadaPor={`${uid}-t`} onClose={onClose}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tf.titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X {...IC} />
        </button>
      </div>
      <p className="fade small">{tf.info}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      {fallo ? <NoCargo onRetry={() => setVuelta((x) => x + 1)} /> : null}
      {!lista && !fallo ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : null}
      {lista && ids.length === 0 ? <p className="empty">{tf.vacio}</p> : null}
      {ids.length > 0 && lista ? (
        <section>
          <h3 className="fm-h">{tf.orden}</h3>
          <div className="aj-grupo">
            {ids.map((id, i) => (
              <div className="aj-fila pre-fav-f" key={id}>
                {estrella(id, true)}
                <b>{named(de.get(id)!.nombre)}</b>
                <button className="ib cat-ed" type="button" disabled={ocupado || i === 0} onClick={() => void guardar(mover(ids, i, -1))} aria-label={`${ed.subir}: ${named(de.get(id)!.nombre)}`}>
                  <ArrowUp {...IC} />
                </button>
                <button className="ib cat-ed" type="button" disabled={ocupado || i === ids.length - 1} onClick={() => void guardar(mover(ids, i, 1))} aria-label={`${ed.bajar}: ${named(de.get(id)!.nombre)}`}>
                  <ArrowDown {...IC} />
                </button>
              </div>
            ))}
          </div>
        </section>
      ) : null}
      {otros.length > 0 ? (
        <section>
          <h3 className="fm-h">{tf.poner}</h3>
          <div className="aj-grupo">
            {otros.map((p) => (
              <div className="aj-fila pre-fav-f" key={p.id}>
                {estrella(p.id, false)}
                <b>{named(p.nombre)}</b>
              </div>
            ))}
          </div>
        </section>
      ) : null}
    </Hoja>
  );
}
