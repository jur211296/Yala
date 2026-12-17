/**
 * Estadísticas: Resumen, Tendencias y Distribución, con los nueve períodos de la app y filtros por cuenta, etiqueta,
 * necesidad y categoría. Las cifras las calcula el servidor (`worker/lecturas/estadisticas.ts`) con las reglas del iPhone.
 *
 * Aquí viven la barra (pestañas, período, filtros), el Resumen y Tendencias. Distribución y el detalle de una categoría
 * están en `estadisticas/`, con los tipos y el estado de la pantalla, que va en el historial (`tipos.ts`).
 *
 * «Te queda» (o «Te quedó») es la cifra principal sobre el fondo, con el «?» y las entradas y salidas debajo. Las flechas del
 * período y los chips son los de Registros (`RegistrosFiltros.tsx`).
 *
 * Cada respuesta se guarda con su consulta: la de una que ya no es la elegida no se pinta (`ultimoPedido`, en `Shell.tsx`).
 */
import { useCallback, useEffect, useId, useMemo, useState, type ReactNode } from "react";
import { ChartLine, ChartPie, SlidersHorizontal, Sparkles, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tEstadisticas as te } from "../i18n/areas/estadisticas";
import { tRegistros as tr } from "../i18n/areas/registros";
import { escribirPeriodo, limites, type Calendario, type Periodo } from "../../worker/lecturas/periodos";
import { empaquetar, getJson, marcar, poner, valores, type Filtros, type Movimiento, type OpcionesRegistros } from "./api";
import { dayLabel, money, todayKey } from "./format";
import { CifraPrincipal } from "./Cifra";
import { periodoInicial, prefs } from "./preferencias";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { DetalleCategoria, filtrosDe } from "./estadisticas/DetalleCategoria";
import { Distribucion, Trozos, Variacion } from "./estadisticas/Distribucion";
import { cuantosFiltros, dimensionDe, guardarEstado, leerEstado, TABS, type Estadisticas as Data, type EstadoEst, type Hormiga, type Tab } from "./estadisticas/tipos";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
import { capaDe, nav, usePaso } from "./navegacion";
import { recordar, urlRegistros } from "./Registros";
import { ChipsFiltros, SelectorPeriodo } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import "./registros-filtros.css";
import "./estadisticas/estadisticas.css";

const t = texts();
const tc = deArea(TEXTOS);
const TAB_ICON: Record<Tab, ReactNode> = {
  resumen: <Sparkles aria-hidden={true} focusable={false} />,
  tendencias: <ChartLine aria-hidden={true} focusable={false} />,
  distribucion: <ChartPie aria-hidden={true} focusable={false} />,
};

const fecha = (day: string) => new Date(Number(day.slice(0, 4)), Number(day.slice(5, 7)) - 1, Number(day.slice(8, 10)));

/** «frente a 1–15 nov»: con qué días se compara. El año, solo si no es el de hoy. */
function contraDe({ anterior }: Data["resumen"], hoy: string): string | null {
  if (!anterior) return null;
  const conAnio = anterior.desde.slice(0, 4) !== hoy.slice(0, 4);
  const f = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) });
  return te.frente(f.formatRange(fecha(anterior.desde), fecha(anterior.hasta)));
}

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "30%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" style={{ width: "70%" }} />
    </div>
  );
}

/** Cuántos gastos hormiga se enseñan; del resto se dice cuántos son. */
const HORMIGAS = 5;

function GastosHormiga({ h, divisa }: { h: Hormiga; divisa: string }) {
  return (
    <section aria-label={te.hormiga}>
      <h2 className="sec">{te.hormiga}</h2>
      <div className="cd est-hor">
        <b>{te.hormigaSuma(`${h.aproximado ? "≈ " : ""}${money(h.total, divisa)}`, h.compras)}</b>
        {h.al_mes !== null ? <span className="sub">{te.hormigaMes(money(h.al_mes, divisa))}</span> : null}
        {h.grupos.slice(0, HORMIGAS).map((g) => (
          <div className="row" key={g.nombre}>
            <div className="t">
              <b>{g.nombre}</b>
              <span>{te.hormigaVeces(g.veces)}</span>
            </div>
            <span className="amt">
              {g.aproximado ? "≈ " : ""}
              {money(g.total, divisa)}
            </span>
          </div>
        ))}
        {h.grupos.length > HORMIGAS ? <span className="sub">{te.yMas(h.grupos.length - HORMIGAS)}</span> : null}
        <p className="fade small">{te.hormigaRegla(money(h.tope, divisa), 3)}</p>
      </div>
    </section>
  );
}

function Resumen({ d, enCurso, contra, onAbrir }: { d: Data; enCurso: boolean; contra: string | null; onAbrir: (categoria: string) => void }) {
  const r = d.resumen;
  const approx = r.aproximado.ingresos || r.aproximado.gastos || r.aproximado.neto;
  const sinVariacion = r.variacion.ingresos === null && r.variacion.gastos === null;
  const { soloGastos, variaciones } = prefs();
  /** Cuántos movimientos y, si la app compara con el período anterior, con cuál. */
  const pie = [r.movimientos === 0 ? te.vacio : t.est.movimientos(r.movimientos), ...(variaciones ? [sinVariacion || !contra ? t.est.sinVariacion : contra] : [])].join(" · ");
  return (
    <>
      <div className="est-top">
        {soloGastos ? (
          // «Solo gastos» de la app: la cifra es lo gastado y no hay entradas ni «Te queda».
          <CifraPrincipal
            rotulo={tp.gastosDelPeriodo}
            explica={r.aproximado.gastos ? [t.est.aproximado] : undefined}
            debajo={
              <>
                <div className="inout">
                  <span>
                    <Variacion valor={r.variacion.gastos} subir="peor" />
                  </span>
                </div>
                <p className="fade small">{pie}</p>
              </>
            }
          >
            {r.aproximado.gastos ? "≈ " : ""}
            <Monto importe={r.gastos} divisa={r.divisa} tam="hero" />
          </CifraPrincipal>
        ) : (
          <CifraPrincipal
            rotulo={enCurso ? t.app.teQueda : t.app.teQuedo}
            explica={[t.est.netoExplica, ...(approx ? [t.est.aproximado] : [])]}
            debajo={
              <>
                <div className="inout">
                  <span>
                    ↗ {t.est.entradas} <b className="amt in">{money(r.ingresos, r.divisa)}</b> <Variacion valor={r.variacion.ingresos} subir="mejor" />
                  </span>
                  <span>
                    ↘ {t.est.salidas} <b>{money(r.gastos, r.divisa)}</b> <Variacion valor={r.variacion.gastos} subir="peor" />
                  </span>
                </div>
                <p className="fade small">{pie}</p>
              </>
            }
          >
            {r.aproximado.neto ? "≈ " : ""}
            <Monto importe={r.neto} divisa={r.divisa} tam="hero" />
          </CifraPrincipal>
        )}
        <section className="cd kpi-c" aria-label={t.est.gastoMedio}>
          <span className="cap">{t.est.gastoMedio}</span>
          <Monto importe={r.gasto_medio_diario} divisa={r.divisa} className="amt kpi" />
          <span className="sub">
            {t.est.dias(r.dias)} <Variacion valor={r.variacion.gasto_medio_diario} subir="peor" />
          </span>
        </section>
        <section className="cd kpi-c" aria-label={t.est.gastoMasAlto}>
          <span className="cap">{t.est.gastoMasAlto}</span>
          {r.gasto_mas_alto ? (
            <>
              <Monto importe={r.gasto_mas_alto.importe} divisa={r.divisa} className="amt kpi" />
              <span className="sub">{[r.gasto_mas_alto.nota ?? r.gasto_mas_alto.categoria ?? t.app.sinCategoria, dayLabel(r.gasto_mas_alto.dia)].join(" · ")}</span>
            </>
          ) : (
            <span className="sub">{t.est.sinGastosPeriodo}</span>
          )}
        </section>
      </div>
      <div className="est-dos">
        <section aria-label={t.est.topCategorias}>
          <h2 className="sec">{t.est.topCategorias}</h2>
          <div className="cd">
            {r.top_categorias.length === 0 ? <p className="empty">{t.est.sinGastosPeriodo}</p> : <Trozos lista={r.top_categorias} divisa={r.divisa} subir="peor" onAbrir={onAbrir} />}
          </div>
        </section>
        {r.hormiga ? <GastosHormiga h={r.hormiga} divisa={r.divisa} /> : null}
      </div>
      {r.sin_categoria > 0 ? <p className="note-y">{t.est.sinCategoriaAviso(r.sin_categoria)}</p> : null}
    </>
  );
}

function monthName(ym: string): string {
  const [y, m] = ym.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { month: "short" }).format(new Date(y!, (m ?? 1) - 1, 1)).replace(".", "");
}

function Tendencias({ d }: { d: Data }) {
  const months = d.tendencias;
  const divisa = d.resumen.divisa;
  /** «Solo gastos»: sin la barra de entradas ni lo que queda de cada mes. */
  const { soloGastos } = prefs();
  const max = Math.max(1, ...months.flatMap((m) => (soloGastos ? [Math.abs(m.gastos)] : [Math.abs(m.ingresos), Math.abs(m.gastos)])));
  return (
    <>
      <section className="cd">
        <h2>{t.est.ultimosSeisMeses}</h2>
        <div className="trend" role="img" aria-label={t.est.ultimosSeisMeses}>
          {months.map((m) => (
            <div className="tcol" key={m.mes}>
              <div className="tbars">
                {soloGastos ? null : <i className="in" style={{ height: `${Math.max(1, (Math.max(0, m.ingresos) / max) * 100)}%` }} />}
                <i className="out" style={{ height: `${Math.max(1, (Math.max(0, m.gastos) / max) * 100)}%` }} />
              </div>
              <span>{monthName(m.mes)}</span>
            </div>
          ))}
        </div>
        <div className="legend">
          {soloGastos ? null : (
            <span>
              <i className="in" /> {t.est.entradas}
            </span>
          )}
          <span>
            <i className="out" /> {t.est.salidas}
          </span>
        </div>
      </section>
      <section className="cd">
        {[...months].reverse().map((m, i) => (
          <div className="row" key={m.mes}>
            <div className="t">
              <b>
                {new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric" }).format(new Date(Number(m.mes.slice(0, 4)), Number(m.mes.slice(5, 7)) - 1, 1))}
              </b>
              <span>
                {soloGastos ? `${t.est.salidas} ${money(m.gastos, divisa)}` : `${t.est.entradas} ${money(m.ingresos, divisa)} · ${t.est.salidas} ${money(m.gastos, divisa)}`}
                {i === 0 ? ` · ${t.est.mesEnCurso}` : ""}
              </span>
            </div>
            {soloGastos ? (
              <span className="amt">{money(m.gastos, divisa)}</span>
            ) : (
              <span className={`amt${m.neto > 0 ? " in" : ""}`}>{money(m.neto, divisa, { sign: true })}</span>
            )}
          </div>
        ))}
      </section>
    </>
  );
}

/** Los filtros de esta pantalla: cuentas, etiquetas y necesidad, para ver solo eso o para ocultarlo. Se eligen en borrador. */
function HojaFiltros({ filtros, opciones, fallo, onRetry, onAplicar, onClose }: { filtros: Filtros; opciones: OpcionesRegistros | null; fallo: boolean; onRetry: () => void; onAplicar: (f: Filtros) => void; onClose: () => void }) {
  const [f, setF] = useState(filtros);
  const [ocultar, setOcultar] = useState(false);
  const titulo = useId();

  const seccion = (clave: "cuenta" | "etiqueta" | "necesidad", nombre: string, lista: readonly { id: string; nombre: string }[]) => {
    const puestas = valores(f, ocultar ? `no_${clave}` : clave);
    const enElOtro = valores(f, ocultar ? clave : `no_${clave}`);
    return lista.length === 0 ? null : (
      <section className="fil-s" role="group" aria-label={nombre}>
        <h3>{nombre}</h3>
        <div className="fil-ops">
          {lista.map((x) => {
            const marcada = puestas.includes(x.id);
            const otro = enElOtro.includes(x.id);
            return (
              <button key={x.id} type="button" className={`fil-op${otro ? " otro" : ""}`} aria-pressed={marcada} onClick={() => setF(marcar(f, clave, ocultar, [x.id], !marcada))}>
                <span>{!otro ? x.nombre : ocultar ? tr.solo(x.nombre) : tr.sin(x.nombre)}</span>
              </button>
            );
          })}
        </div>
      </section>
    );
  };
  // Dos cuentas con el mismo nombre se distinguen por su divisa.
  const nombreCuenta = (c: OpcionesRegistros["cuentas"][number], todas: OpcionesRegistros["cuentas"]) =>
    [c.nombre, ...(c.divisa && todas.filter((x) => x.nombre === c.nombre).length > 1 ? [c.divisa] : []), ...(c.archivada ? [tr.archivada] : [])].join(" · ");

  return (
    <Hoja className="fil" etiquetadaPor={titulo} onClose={onClose} onSubmit={() => onAplicar(f)}>
      <div className="det-h">
        <h2 id={titulo}>{tr.filtros}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="seg" role="group" aria-label={tr.filtros}>
        <button type="button" aria-pressed={!ocultar} onClick={() => setOcultar(false)}>
          {tr.mostrarSolo}
        </button>
        <button type="button" aria-pressed={ocultar} onClick={() => setOcultar(true)}>
          {tr.ocultar}
        </button>
      </div>
      <p className="fil-nota" aria-live="polite">
        {ocultar ? tr.ocultarExplica : tr.soloExplica} {tr.combinan}
      </p>
      {opciones ? (
        <div className="fil-cuerpo">
          {seccion("cuenta", tr.cuentas, opciones.cuentas.map((c) => ({ id: c.id, nombre: nombreCuenta(c, opciones.cuentas) })))}
          {seccion("etiqueta", tr.etiquetas, opciones.etiquetas)}
          {seccion("necesidad", tr.necesidad, Object.entries(t.app.necesidades).map(([id, nombre]) => ({ id, nombre })))}
        </div>
      ) : fallo ? (
        <NoCargo onRetry={onRetry} />
      ) : (
        <div aria-busy="true">
          <div className="skel" style={{ width: "40%" }} />
          <div className="skel" />
        </div>
      )}
      <div className="fil-pie">
        {/* Las categorías que se ven solas o se ocultan se quitan en sus chips: aquí no están. */}
        <button className="btn-s" type="button" onClick={() => setF(poner(poner({}, "categoria", filtros.categoria ?? ""), "no_categoria", filtros.no_categoria ?? ""))}>
          {tr.limpiar}
        </button>
        <button className="btn-p" type="submit" disabled={!opciones}>
          {tr.aplicar}
        </button>
      </div>
    </Hoja>
  );
}

/** ¿El estado guardado en el historial trae un período? Si no, se entra con el de la app. */
function periodoElegido(texto: string): boolean {
  try {
    const g: unknown = JSON.parse(texto);
    return typeof g === "object" && g !== null && typeof (g as { periodo?: unknown }).periodo === "string";
  } catch {
    return false;
  }
}

export function Estadisticas({ refresco }: { refresco: number }) {
  const paso = usePaso();
  const estado = useMemo(() => {
    const e = leerEstado(paso.texto);
    // Sin período elegido, el que la app usa por defecto; en «Solo gastos», Distribución reparte solo gastos.
    const conPeriodo = periodoElegido(paso.texto) ? e : { ...e, periodo: periodoInicial() };
    return prefs().soloGastos ? { ...conPeriodo, lado: "gasto" as const, dim: dimensionDe("gasto", conPeriodo.dim) } : conPeriodo;
  }, [paso.texto]);
  const { periodo, tab, lado, dim, filtros } = estado;
  const [leido, setLeido] = useState<{ query: string; d: Data } | null>(null);
  const [cal, setCal] = useState<Calendario>({ hoy: todayKey(), primerDia: 2 });
  const [error, setError] = useState(false);
  const [opciones, setOpciones] = useState<OpcionesRegistros | null>(null);
  const [opcionesFallo, setOpcionesFallo] = useState(false);
  const [pedir] = useState(ultimoPedido);

  const query = new URLSearchParams({ periodo: escribirPeriodo(periodo), ...filtros }).toString();
  const load = useCallback(() => {
    setError(false);
    return pedir(
      getJson<Data>(`/api/estadisticas?${query}`),
      (d) => {
        setLeido({ query, d });
        setCal(d.calendario);
      },
      () => setError(true),
    );
  }, [pedir, query]);
  useEffect(() => load(), [refresco, load]);

  // Los nombres de las cuentas y las etiquetas: para la hoja y para los chips.
  const cargarOpciones = () => {
    setOpcionesFallo(false);
    getJson<OpcionesRegistros>("/api/registros/filtros").then(setOpciones, () => setOpcionesFallo(true));
  };
  useEffect(cargarOpciones, []);

  const data = leido?.query === query ? leido.d : null;
  const contra = data && contraDe(data.resumen, cal.hoy);

  const cambiar = (c: Partial<EstadoEst>) => nav().anotarTexto(guardarEstado({ ...estado, ...c }));
  /** Desde una hoja: la pantalla ocupa su paso con el filtro puesto, y Atrás vuelve a lo que se veía antes de abrirla. */
  const filtrar = (f: Filtros, c: Partial<EstadoEst> = {}) => nav().ir(paso.url, { reemplazar: true, texto: guardarEstado({ ...estado, ...c, filtros: f }) });

  const capa = capaDe(paso, "est-categoria");
  const deCategoria = (id: string) => data && [...data.distribucion.categorias, ...data.distribucion_ingreso.categorias].find((c) => c.id === id);
  const abierta = capa?.id ? deCategoria(capa.id) : null;
  const abrir = (id: string) => nav().abrir({ tipo: "est-categoria", id });
  // Al volver a ella, la categoría puede no tener ya nada en el período.
  const sobra = capa !== undefined && data !== null && !abierta;
  useEffect(() => {
    if (sobra) nav().quitar();
  }, [sobra]);

  return (
    <>
      <div className="est-bar">
        <div className="psegs" role="tablist" aria-label={t.app.estadisticas}>
          {TABS.map((x) => (
            <button key={x} type="button" role="tab" aria-selected={tab === x} aria-label={t.est[x]} className="pseg" onClick={() => cambiar({ tab: x })}>
              {TAB_ICON[x]}
              <span className="pseg-l">{t.est[x]}</span>
            </button>
          ))}
        </div>
      </div>
      <div className="filtros est-filtros" role="group" aria-label={tr.filtros}>
        {/* Tendencias son siempre los últimos seis meses. */}
        {tab !== "tendencias" ? <SelectorPeriodo periodo={periodo} cal={cal} onChange={(p: Periodo) => cambiar({ periodo: p })} /> : null}
        <button className={`cap-btn${cuantosFiltros(filtros) ? " on" : ""}`} type="button" onClick={() => nav().abrir({ tipo: "est-filtros" })}>
          <SlidersHorizontal aria-hidden={true} focusable={false} />
          {tr.filtros}
          {cuantosFiltros(filtros) ? <span className="fil-n">{cuantosFiltros(filtros)}</span> : null}
        </button>
      </div>
      <ChipsFiltros filtros={filtros} opciones={opciones} cuentas={[]} onChange={(f) => cambiar({ filtros: f })} onLimpiar={() => cambiar({ filtros: {} })} />

      {error && data ? <Desactualizado onRetry={load} /> : null}
      {error && !data ? (
        <NoCargo onRetry={load} />
      ) : !data ? (
        <Skeleton />
      ) : tab === "resumen" ? (
        <Resumen d={data} enCurso={limites(periodo, cal).hasta >= cal.hoy} contra={contra} onAbrir={abrir} />
      ) : tab === "distribucion" ? (
        <Distribucion d={data} lado={lado} dim={dim} contra={contra} onLado={(l) => cambiar({ lado: l, dim: dimensionDe(l, dim) })} onDim={(x) => cambiar({ dim: x })} onAbrir={abrir} />
      ) : (
        <Tendencias d={data} />
      )}
      {data && tab === "tendencias" && data.tendencias_aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data && tab === "distribucion" && (data.resumen.aproximado.gastos || data.resumen.aproximado.ingresos) ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data && data.sin_convertir > 0 && tab !== "tendencias" ? <p className="note-y">{tc.movSinConvertir(data.sin_convertir)}</p> : null}
      {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      <p className="fade small">{te.nota}</p>

      {data && abierta?.id ? (
        <DetalleCategoria
          key={abierta.id}
          c={abierta}
          d={data}
          contra={contra}
          filtros={filtros}
          refresco={refresco}
          onRegistro={(m: Movimiento) => {
            recordar(m);
            irARegistros(data.periodo, filtrosDe(abierta, filtros), m.id);
          }}
          onRegistros={() => irARegistros(data.periodo, filtrosDe(abierta, filtros))}
          // Con una sola categoría, lo que interesa es qué hay dentro.
          onSolo={() => filtrar(poner(marcar(filtros, "categoria", false, [abierta.id!], true), "categoria", abierta.id!), { dim: dim === "categorias" ? "subcategorias" : dim })}
          onOcultar={() => filtrar(marcar(filtros, "categoria", true, [abierta.id!], true))}
          onClose={() => nav().cerrar()}
        />
      ) : null}
      {capaDe(paso, "est-filtros") ? (
        <HojaFiltros filtros={filtros} opciones={opciones} fallo={opcionesFallo} onRetry={cargarOpciones} onAplicar={(f) => filtrar(f)} onClose={() => nav().cerrar()} />
      ) : null}
    </>
  );
}

/** Registros con el mismo período y los mismos filtros; con `id`, ese registro abierto. Atrás vuelve a la categoría. */
function irARegistros(periodo: string, filtros: Filtros, id?: string): void {
  nav().ir(urlRegistros({ ...filtros, periodo }, id), { texto: empaquetar({ texto: "", filtros }) });
}
