/**
 * «Llévate tus registros», como la hoja de la app (`ExportRecordsView`, YAL-865): el período en fichas («Todo» elegido), el
 * formato, las columnas y los grupos, y abajo cuántos registros salen y de qué fechas antes de tocar el botón.
 *
 * Los filtros puestos en Registros se aplican y se nombran; con el interruptor apagado sale todo. El período que se está viendo
 * es una ficha más si no es una de las cuatro. En «Solo gastos» el archivo lleva también los ingresos, y se dice.
 *
 * Aquí se elige y se cuenta; quien descarga es Registros, para que cerrar la hoja a mitad no corte el archivo.
 */
import { useEffect, useMemo, useState } from "react";
import { Download, X } from "lucide-react";
import { texts } from "../../i18n";
import { tMiParte } from "../../i18n/areas/devoluciones-e-detalle";
import { tExportar as tx } from "../../i18n/areas/exportar";
import { tRegistrosDetalle as td } from "../../i18n/areas/registros-detalle";
import type { CuantosSaldran } from "../../../worker/lecturas/registros";
import { getJson, type GruposLista } from "../api";
import { columnasQueSeOfrecen, type Columna } from "../csv";
import { Hoja } from "../Hoja";
import { consultaDelArchivo, lineaDeCuantos } from "./exportar";
import "../calendario.css";
import "./exportar.css";

const t = texts();

const NOMBRE_COLUMNA: Record<Columna, () => string> = {
  date: () => td.cDate,
  amount: () => td.cAmount,
  currency: () => td.cCurrency,
  account: () => td.cAccount,
  card: () => tx.tarjeta,
  category: () => td.cCategory,
  subcategory: () => td.cSubcategory,
  tags: () => td.cTags,
  note: () => td.cNote,
  split_total: () => td.cSplitTotal,
  split_portion: () => td.cSplitPortion,
  time: () => td.cTime,
  exchange_rate: () => td.cExchangeRate,
  need: () => td.cNeed,
  kind: () => td.cKind,
  transfer_id: () => td.cTransferID,
  refund_id: () => tMiParte.columna,
};

export interface LoQueSale {
  formato: "xlsx" | "csv";
  columnas: Columna[];
  consulta: URLSearchParams;
  grupos: boolean;
}

export function HojaExportar({
  ocupado,
  vista,
  filtros,
  nombresDeFiltros,
  sin,
  soloGastos,
  onExportar,
  onClose,
}: {
  /** Cuántos lleva leídos, o `null` si no se está exportando. */
  ocupado: number | null;
  /** El período que se ve en Registros, como va en la consulta, y su nombre. */
  vista: { periodo: string; nombre: string };
  /** Los filtros y la búsqueda de Registros. Vacío: ninguno. */
  filtros: Record<string, string>;
  nombresDeFiltros: readonly string[];
  /** Los que esperan su borrado con «Deshacer»: no salen. */
  sin: string;
  soloGastos: boolean;
  onExportar: (x: LoQueSale) => void;
  onClose: () => void;
}) {
  const [formato, setFormato] = useState<"xlsx" | "csv">("xlsx");
  const [periodo, setPeriodo] = useState("todo");
  const [rango, setRango] = useState({ desde: "", hasta: "" });
  const [conFiltros, setConFiltros] = useState(true);
  const [cuantos, setCuantos] = useState<CuantosSaldran | "contando" | "fallo">("contando");
  const [quitadas, setQuitadas] = useState<ReadonlySet<Columna>>(new Set());
  const [hayGrupos, setHayGrupos] = useState(false);
  const [grupos, setGrupos] = useState(false);
  /** Se sabe con la primera cuenta: no depende del período. */
  const [tarjetas, setTarjetas] = useState(false);

  const hayFiltros = Object.keys(filtros).length > 0;
  const aMano = periodo === "fechas";
  const rangoVale = rango.desde !== "" && rango.hasta !== "" && rango.desde <= rango.hasta;
  const consulta = useMemo(() => {
    const q = consultaDelArchivo(aMano ? `${rango.desde}_${rango.hasta}` : periodo, conFiltros ? filtros : null);
    if (sin) q.set("sin", sin);
    return q.toString();
  }, [aMano, periodo, rango, conFiltros, filtros, sin]);

  useEffect(() => {
    if (aMano && !rangoVale) return setCuantos("contando");
    let vivo = true;
    setCuantos("contando");
    getJson<CuantosSaldran>(`/api/registros?${consulta}&contar=1`).then(
      (c) => {
        if (!vivo) return;
        setCuantos(c);
        setTarjetas(c.tarjetas);
      },
      () => vivo && setCuantos("fallo"),
    );
    return () => {
      vivo = false;
    };
  }, [consulta, aMano, rangoVale]);

  useEffect(() => {
    let vivo = true;
    getJson<GruposLista>("/api/grupos").then(
      (g) => vivo && setHayGrupos(g.grupos.some((x) => !x.archivado)),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, []);

  const ofrecidas = columnasQueSeOfrecen(tarjetas);
  const elegidas = ofrecidas.filter((c) => !quitadas.has(c));
  const n = typeof cuantos === "object" ? cuantos.registros : null;
  // Si contar falla no se bloquea: el archivo dirá lo que pase (como la app).
  const puede = elegidas.length > 0 && ocupado === null && (cuantos === "fallo" ? !aMano || rangoVale : n !== null && n > 0);
  const fichas: [string, string][] = [
    ["todo", tx.todo],
    ["anio", tx.esteAnio],
    ["mes", tx.esteMes],
    ...(["todo", "anio", "mes"].includes(vista.periodo) ? [] : [[vista.periodo, vista.nombre] as [string, string]]),
    ["fechas", tx.fechas],
  ];

  return (
    <Hoja
      className="exp-sheet"
      etiquetadaPor="exp-titulo"
      onClose={onClose}
      onSubmit={() => puede && onExportar({ formato, columnas: elegidas, consulta: new URLSearchParams(consulta), grupos: hayGrupos && grupos })}
    >
      <div className="det-h">
        <h2 id="exp-titulo">{td.exportTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="exp-sub">{td.exportSub}</p>
      {soloGastos ? <p className="exp-sub">{tx.soloGastos}</p> : null}
      <fieldset className="exp-grupo">
        <legend>{tx.periodo}</legend>
        <div className="exp-fichas">
          {fichas.map(([v, nombre]) => (
            <button key={v} type="button" className="exp-ficha" aria-pressed={periodo === v} onClick={() => setPeriodo(v)}>
              {nombre}
            </button>
          ))}
        </div>
        {aMano ? (
          <div className="exp-rango">
            <label>
              {tx.desde}
              <input type="date" value={rango.desde} max={rango.hasta || undefined} onChange={(e) => setRango({ ...rango, desde: e.target.value })} />
            </label>
            <label>
              {tx.hasta}
              <input type="date" value={rango.hasta} min={rango.desde || undefined} onChange={(e) => setRango({ ...rango, hasta: e.target.value })} />
            </label>
          </div>
        ) : null}
        {hayFiltros ? (
          <label className="exp-op">
            <input type="checkbox" checked={conFiltros} onChange={(e) => setConFiltros(e.target.checked)} />
            <span>
              {tx.conFiltros}
              <small>{nombresDeFiltros.join(" · ")}</small>
            </span>
          </label>
        ) : null}
      </fieldset>
      <fieldset className="exp-grupo">
        <legend>{td.formato}</legend>
        <label className="exp-op">
          <input type="radio" name="exp-formato" checked={formato === "xlsx"} onChange={() => setFormato("xlsx")} />
          <span>{td.excel}</span>
          <span className="exp-rec">{td.recomendado}</span>
        </label>
        <label className="exp-op">
          <input type="radio" name="exp-formato" checked={formato === "csv"} onChange={() => setFormato("csv")} />
          <span>
            {td.csv}
            <small>{td.csvHint}</small>
          </span>
        </label>
      </fieldset>
      <fieldset className="exp-grupo">
        <legend>{td.columnas}</legend>
        <div className="exp-cols">
          {ofrecidas.map((c) => (
            <label className="exp-op" key={c}>
              <input
                type="checkbox"
                checked={!quitadas.has(c)}
                onChange={() =>
                  setQuitadas((prev) => {
                    const s = new Set(prev);
                    if (!s.delete(c)) s.add(c);
                    return s;
                  })
                }
              />
              <span>{NOMBRE_COLUMNA[c]()}</span>
            </label>
          ))}
        </div>
      </fieldset>
      {hayGrupos ? (
        <label className="exp-op">
          <input type="checkbox" checked={grupos} onChange={(e) => setGrupos(e.target.checked)} />
          <span>
            {tx.grupos}
            <small>{tx.gruposSub}</small>
          </span>
        </label>
      ) : null}
      <div className="exp-pie">
        <p className={`exp-cuantos${n === 0 ? " ninguno" : ""}`} role="status">
          {typeof cuantos === "object" ? lineaDeCuantos({ ...cuantos, hoy: cuantos.calendario.hoy }) : cuantos === "contando" && !aMano ? "…" : ""}
        </p>
        <button className="btn-p" type="submit" disabled={!puede} aria-live="polite">
          <Download aria-hidden={true} focusable={false} />
          {ocupado !== null ? t.csv.exportando(ocupado) : n ? tx.exportarN(n) : td.exportar}
        </button>
      </div>
    </Hoja>
  );
}
