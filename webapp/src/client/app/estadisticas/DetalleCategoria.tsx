/**
 * El detalle de una categoría (`StatisticsCategoryDetailView` de la app): lo gastado y su variación, sus subcategorías y sus
 * últimos registros, con los filtros y el período de la pantalla. «Ver en Registros» los abre todos; «Ver solo» y «Ocultar»
 * ponen el filtro en Estadísticas.
 */
import { useEffect, useId, useState } from "react";
import { ChevronRight, Eye, EyeOff, X } from "lucide-react";
import { texts } from "../../i18n";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tRegistros as tr } from "../../i18n/areas/registros";
import { getJson, poner, valores, type Filtros, type Movimiento, type PaginaRegistros } from "../api";
import { FilaRegistro } from "../FilaRegistro";
import { Hoja } from "../Hoja";
import { Monto } from "../Monto";
import { NoCargo, ultimoPedido } from "../Shell";
import { Cambio, CirculoTrozo, nombreTrozo, pct, Trozos } from "./Distribucion";
import type { Estadisticas, TrozoCategoria } from "./tipos";

const t = texts();
/** Los que enseña la app. */
const ULTIMOS = 5;

/** Los filtros de los registros de una categoría: los de la pantalla y ella. */
export function filtrosDe(c: TrozoCategoria, filtros: Filtros): Filtros {
  return poner(poner(poner(filtros, "categoria", c.id ?? ""), "no_categoria", ""), "tipo", c.ingreso ? "ingreso" : "gasto");
}

export function DetalleCategoria({
  c,
  d,
  contra,
  filtros,
  refresco,
  onRegistro,
  onRegistros,
  onSolo,
  onOcultar,
  onClose,
}: {
  c: TrozoCategoria;
  d: Estadisticas;
  contra: string | null;
  filtros: Filtros;
  refresco: number;
  onRegistro: (m: Movimiento) => void;
  onRegistros: () => void;
  onSolo: () => void;
  onOcultar: () => void;
  onClose: () => void;
}) {
  const [pagina, setPagina] = useState<Movimiento[] | null>(null);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const titulo = useId();
  const divisa = d.distribucion.divisa;
  const subir = c.ingreso ? "mejor" : "peor";
  const query = new URLSearchParams({ periodo: d.periodo, de: "estadisticas", ...filtrosDe(c, filtros) }).toString();

  useEffect(() => {
    setFallo(false);
    return pedir(getJson<PaginaRegistros>(`/api/registros?${query}`), (p) => setPagina(p.movimientos), () => setFallo(true));
  }, [query, refresco, intento, pedir]);

  // Los que suman en la cifra: ni lo que no tiene cuenta ni las patas de préstamo de Grupos.
  const noSuman = new Set(d.no_suman);
  const ultimos = pagina?.filter((m) => m.cuenta !== null && !noSuman.has(m.id)).slice(0, ULTIMOS);
  const yaSolo = filtros.categoria !== undefined && valores(filtros, "categoria").every((x) => x === c.id);

  return (
    <Hoja className="est-det" etiquetadaPor={titulo} onClose={onClose}>
      <div className="det-h">
        <h2 id={titulo}>
          <span className="est-det-n">
            <CirculoTrozo s={c} className="circ chico" />
            {nombreTrozo(c)}
          </span>
        </h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="est-det-c">
        <span className="cap">{c.ingreso ? tr.ingresos : te.gastado}</span>
        <span className="big">
          {c.aproximado ? "≈ " : ""}
          <Monto importe={c.importe} divisa={divisa} tam="grande" />
        </span>
        <p className="fade small">
          <Cambio valor={c.variacion} subir={subir} />
          <span>{[...(c.variacion !== null && contra ? [contra] : []), ...(c.importe < 0 ? [te.devoluciones] : c.ingreso ? [] : [`${pct(c.porcentaje)} ${te.delGasto}`]), t.est.movimientos(c.movimientos)].join(" · ")}</span>
        </p>
      </div>
      <div className="est-det-b">
        {yaSolo ? null : (
          <button type="button" className="cap-btn" onClick={onSolo}>
            <Eye aria-hidden={true} focusable={false} />
            <span>{te.verSolo(nombreTrozo(c))}</span>
          </button>
        )}
        <button type="button" className="cap-btn" onClick={onOcultar}>
          <EyeOff aria-hidden={true} focusable={false} />
          <span>{te.ocultar(nombreTrozo(c))}</span>
        </button>
      </div>
      <section>
        <h3>{tr.subcategorias}</h3>
        <Trozos lista={c.subcategorias} divisa={divisa} dim="subcategorias" subir={subir} />
      </section>
      <section>
        <div className="est-det-r">
          <h3>{te.ultimos}</h3>
          <button type="button" className="fil-limpiar" onClick={onRegistros}>
            {te.verEnRegistros}
            <ChevronRight size={16} aria-hidden={true} focusable={false} />
          </button>
        </div>
        {fallo && !ultimos ? (
          <NoCargo onRetry={() => setIntento((n) => n + 1)} />
        ) : !ultimos ? (
          <div aria-busy="true">
            <div className="skel" />
            <div className="skel" style={{ width: "70%" }} />
          </div>
        ) : (
          <div className="filas">
            {ultimos.map((m) => (
              <FilaRegistro key={m.id} m={m} onOpen={onRegistro} />
            ))}
          </div>
        )}
      </section>
    </Hoja>
  );
}
