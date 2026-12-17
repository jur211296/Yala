/**
 * El «Flujo de dinero» de Distribución (lote 22 de la auditoría del 16-dic-2026): de dónde viene y a dónde va el dinero del
 * período, ingresos → flujo → categorías → subcategorías, como la tarjeta del modo Gráficas de la app.
 *
 * Pide su lectura con el período al que respondió Distribución y los filtros del paso, y la
 * repite cada vez que Distribución recibe datos nuevos (otro período, otros filtros o «Recargar»).
 *
 * - Donde no caben las cuatro columnas (el celular), ingresos → flujo → categorías sin desplazar, y «Ver subcategorías»
 *   añade la cuarta desplazando a lo ancho, con las 8 mayores y la cola en «Otros».
 * - Tocar una categoría o una subcategoría de gasto, su nombre o la banda que llega a ella, abre su categoría.
 * - El dibujo no se lee: una tabla, solo para lectores de pantalla, dice cada banda con su origen, su destino y su monto.
 *
 * Las cifras, qué columnas caben y dónde va cada nodo y cada banda salen de `worker/lecturas/sankey.ts` (el cálculo y el
 * dibujo de la app portados); aquí solo se pinta.
 */
import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { texts } from "../../i18n";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tSankey as ts } from "../../i18n/areas/sankey";
import { abre, ANCHO_NODO, columnas, desplegar, dibujar, haySubcategorias, muestraBoton, trazo, type Flujo, type Nodo, type TipoNodo } from "../../../worker/lecturas/sankey";
import { getJson } from "../api";
import { money } from "../format";
import { usePaso } from "../navegacion";
import { prefs } from "../preferencias";
import { Desactualizado, ultimoPedido } from "../Shell";
import { COLOR_POR_DEFECTO, colorSeguro } from "../simbolos";
import { leerEstado, type Estadisticas } from "./tipos";
import "./sankey.css";

const t = texts();


/** Entre el nodo y su etiqueta. */
const AIRE = 6;

const NOMBRE: Partial<Record<TipoNodo, string>> = {
  sin_categoria: t.app.sinCategoria,
  otros: ts.otros,
  otros_fondos: ts.otrosFondos,
  gastos: ts.gastos,
  recurrentes: ts.recurrentes,
  suscripciones: ts.suscripciones,
  diferencia: ts.diferencia,
};

const nombreDe = (n: Nodo): string => n.nombre ?? NOMBRE[n.tipo] ?? "";
const colorDe = (n: Nodo): string => colorSeguro(n.color, COLOR_POR_DEFECTO);

/** El ancho de la caja, medido: con él se decide cuántas columnas caben. */
function useAncho(): [React.RefObject<HTMLDivElement | null>, number] {
  const ref = useRef<HTMLDivElement | null>(null);
  const [ancho, setAncho] = useState(0);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    setAncho(el.clientWidth);
    if (typeof ResizeObserver === "undefined") return;
    const ro = new ResizeObserver(([e]) => setAncho(Math.round(e!.contentRect.width)));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);
  return [ref, ancho];
}

export function FlujoDeDinero({ d, onAbrir }: { d: Estadisticas; onAbrir: (categoria: string) => void }) {
  const paso = usePaso();
  const filtros = leerEstado(paso.texto).filtros;
  const q: Record<string, string> = { periodo: d.periodo, ...filtros };
  if (prefs().soloGastos) q.solo_gastos = "1";
  const query = new URLSearchParams(q).toString();

  const [leido, setLeido] = useState<{ query: string; f: Flujo } | null>(null);
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const [ref, ancho] = useAncho();
  const load = useCallback(() => {
    setError(false);
    return pedir(
      getJson<Flujo>(`/api/estadisticas/flujo?${query}`),
      (f) => setLeido({ query, f }),
      () => setError(true),
    );
  }, [pedir, query]);
  // `d` cambia con otro período, otros filtros o «Recargar»: el flujo se pide de nuevo con él.
  useEffect(() => load(), [d, load]);

  const f = leido?.query === query ? leido.f : null;
  return (
    <section className="cd snk" aria-label={ts.titulo} ref={ref}>
      <header className="snk-cab">
        <div>
          <h2>{ts.titulo}</h2>
          <p className="fade small">{ts.subtitulo}</p>
        </div>
        {f && f.nodos.length > 0 ? (
          <b className="amt snk-total">
            {f.gastos_aproximado ? "≈ " : ""}
            {money(f.gastos, f.divisa)}
          </b>
        ) : null}
      </header>
      {error && !f ? (
        // Lo de `NoCargo`, sin su tarjeta: ya está dentro de esta.
        <div role="alert">
          <p className="empty">{t.app.noCargo}</p>
          <button className="btn-s" type="button" onClick={load}>
            {t.app.reintentar}
          </button>
        </div>
      ) : !f ? (
        <div aria-busy="true">
          <div className="skel" style={{ height: 220 }} />
        </div>
      ) : f.nodos.length === 0 ? (
        <p className="empty">{te.vacio}</p>
      ) : (
        <>
          {error ? <Desactualizado onRetry={load} /> : null}
          <Diagrama f={f} ancho={ancho} onAbrir={onAbrir} />
        </>
      )}
    </section>
  );
}

function Diagrama({ f, ancho, onAbrir }: { f: Flujo; ancho: number; onAbrir: (categoria: string) => void }) {
  const [desplegado, setDesplegado] = useState(false);
  const marco = useRef<HTMLDivElement | null>(null);
  const conIngresos = f.nodos.some((n) => n.columna === 0);
  const caben4 = columnas(ancho, false, conIngresos).visibles.includes(3);
  const boton = muestraBoton(caben4, false, haySubcategorias(f));
  const abierto = desplegado && boton;
  const datos = abierto ? desplegar(f) : f;
  const cols = columnas(ancho, abierto, conIngresos);
  const dib = dibujar(datos, cols);
  const porId = new Map(datos.nodos.map((n) => [n.id, n]));

  // Al desplegar, la columna nueva entra a la vista; al plegar, vuelve al principio.
  useLayoutEffect(() => {
    const el = marco.current;
    if (!el || typeof el.scrollTo !== "function") return;
    el.scrollTo({ left: abierto ? el.scrollWidth : 0, behavior: "smooth" });
  }, [abierto]);

  return (
    <>
      <div className="snk-marco" ref={marco} tabIndex={cols.total > ancho + 1 ? 0 : undefined} aria-label={cols.total > ancho + 1 ? ts.titulo : undefined}>
        <div className="snk-lienzo" style={{ width: cols.total, height: dib.alto }}>
          <svg width={cols.total} height={dib.alto} aria-hidden={true} focusable={false}>
            {dib.bandas.map((b) => {
              const de = porId.get(b.e.de)!;
              const a = porId.get(b.e.a)!;
              const cat = abre(a);
              return (
                <path key={`${b.e.de}>${b.e.a}`} className={`snk-banda${cat ? " toca" : ""}`} d={trazo(b)} fill={colorDe(de)} onClick={cat ? () => onAbrir(cat) : undefined}>
                  <title>{`${nombreDe(de)} → ${nombreDe(a)}: ${money(b.e.importe, f.divisa)}`}</title>
                </path>
              );
            })}
            {dib.nodos.map((p) => (
              <rect key={p.n.id} x={p.x} y={p.y} width={ANCHO_NODO} height={p.alto} rx={ANCHO_NODO / 2} fill={colorDe(p.n)} />
            ))}
          </svg>
          {dib.nodos.map((p) => {
            const ancho = Math.max((cols.ancho[p.n.columna] ?? 0) - ANCHO_NODO - AIRE, 0);
            const cat = abre(p.n);
            const contenido = (
              <>
                <span className="snk-nombre">{nombreDe(p.n)}</span>
                <span className="snk-cifra">{money(p.n.importe, f.divisa)}</span>
              </>
            );
            const style = { left: p.x + ANCHO_NODO + AIRE, top: p.y + p.alto / 2, width: ancho };
            const clase = `snk-et${cols.apila ? " apila" : ""}`;
            return cat ? (
              <button key={p.n.id} type="button" className={`${clase} toca`} style={style} onClick={() => onAbrir(cat)}>
                {contenido}
              </button>
            ) : (
              <span key={p.n.id} className={clase} style={style} aria-hidden={true}>
                {contenido}
              </span>
            );
          })}
        </div>
      </div>
      {boton ? (
        <button type="button" className="fil-op snk-ver" aria-expanded={abierto} title={abierto ? ts.verMenosAyuda : ts.verAyuda} onClick={() => setDesplegado(!abierto)}>
          {abierto ? `${ts.verMenos} −` : `${ts.ver} +`}
        </button>
      ) : null}
      {f.aviso_planificados ? <p className="fade small">{ts.aviso}</p> : null}
      <Tabla f={f} />
    </>
  );
}

/** El flujo entero, banda a banda, para lectores de pantalla: el dibujo no se lee. */
function Tabla({ f }: { f: Flujo }) {
  const porId = new Map(f.nodos.map((n) => [n.id, n]));
  return (
    <table className="solo-lectores">
      <caption>{`${ts.titulo}: ${ts.gastos} ${f.gastos_aproximado ? "≈ " : ""}${money(f.gastos, f.divisa)}`}</caption>
      <thead>
        <tr>
          <th scope="col">{ts.origen}</th>
          <th scope="col">{ts.destino}</th>
          <th scope="col">{ts.monto}</th>
        </tr>
      </thead>
      <tbody>
        {f.enlaces.map((e) => (
          <tr key={`${e.de}>${e.a}`}>
            <td>{nombreDe(porId.get(e.de)!)}</td>
            <td>{nombreDe(porId.get(e.a)!)}</td>
            <td>{money(e.importe, f.divisa)}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
