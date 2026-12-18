/**
 * El Panel, como la pestaña Panel de la app (lote 4 de «Yala web como la app»): «Tu saldo hoy» en grande sobre el fondo,
 * con el «?» que abre el desglose de la cifra (`Cuentas.tsx`), «Tu dinero hoy» y las entradas y salidas del mes; «Tus
 * finanzas» con las cuentas (cápsulas de cristal en el celular, tarjetas en escritorio), que abren su detalle encima; «Últimos registros» con la fila de la app; y, como en la app, Distribución y
 * Planificación (decisión «panel-widgets» de la maqueta aprobada).
 *
 * Las cifras vienen calculadas por el núcleo compartido: aquí solo se pintan. Distribución son las primeras de la misma lista
 * que Estadísticas (`distribucion`, con «Sin categoría»); Planificación, lo que muestran Pagos planificados y
 * Presupuestos (`/api/pagos`, `/api/presupuestos`). Si una de esas llamadas falla, su bloque no sale: el Panel no se cae.
 *
 * Desde el lote 16 (auditoría del 16-dic-2026) lleva el período y los filtros de la app (cuenta, necesidad, etiqueta y
 * moneda) y las tarjetas de Tendencias, Distribución y Planificación (`panel/Tarjetas.tsx`), que se piden al acercarse y
 * llevan a su pantalla con el mismo período. El saldo sale primero, con `/api/panel`; las tarjetas, después y cada una por su
 * lado. Una cuenta sin registros ve un Panel corto que explica por qué no hay tarjetas.
 *
 * Desde el lote 11 sigue cómo está configurado el Panel en la app (`preferencias.ts`): las secciones ocultas no salen y
 * las otras van en su orden (en escritorio, «Últimos registros» a la izquierda y lo demás a la derecha, en ese orden). Y en
 * «Solo gastos» abre con lo gastado del mes, sin el saldo, «Tu dinero hoy» ni las entradas, y sin ingresos en la lista.
 */
import { useEffect, useId, useState, type CSSProperties, type ReactNode } from "react";
import { ArrowDown, ArrowUp, ChevronRight, CircleHelp, CircleSlash2, SlidersHorizontal, X } from "lucide-react";
import { texts } from "../i18n";
import { tCuentas } from "../i18n/areas/cuentas";
import type { Cuentas, GrupoDeCuentas } from "../../worker/lecturas/cuentas";
import { getJson, type OpcionesRegistros, type Panel as PanelData } from "./api";
import { alNavegar, urlCuenta } from "./CuentaDetalle";
import { money, named, todayKey } from "./format";
import type { DistribucionPanel } from "./estadisticas/tipos";
import { FilaRegistro } from "./FilaRegistro";
import { TarjetaSalud } from "./SaludFinanciera";
import { TarjetaCambiaria, TarjetaTipoCambio } from "./Divisas";
import { Monto } from "./Monto";
import { capaDe, nav, usePaso } from "./navegacion";
import {
  edicionDelPanel,
  guardarYRecargar,
  mesEnFrase,
  mover,
  periodoInicial,
  prefs,
  seccionesDelPanel,
  textosDelPanel,
  usePreferencias,
  type EdicionPanel,
  type SeccionMovible,
  type SeccionWeb,
  type Visible,
  type WidgetPlanificacion,
} from "./preferencias";
import { Hoja } from "./Hoja";
import { textoDeFallo } from "./formulario";
import { tAjustes } from "../i18n/areas/ajustes";
import { ChipsFiltros, SelectorPeriodo } from "./RegistrosFiltros";
import { tPanel } from "../i18n/areas/panel";
import { SECCIONES_ORDENABLES } from "../../worker/lecturas/preferencias";
import {
  aEstadisticas,
  BotonFiltros,
  consultaDe,
  calendarioDelPanel,
  filtrosParaEstadisticas,
  guardarEstadoPanel,
  HojaFiltrosPanel,
  leerEstadoPanel,
  SeccionDistribucion,
  SeccionPlanificacion,
  SeccionTendencias,
  seVenTendencias,
  tarjetasDeDistribucion,
  type EstadoPanel,
} from "./panel/Tarjetas";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";
import { InsightsIA } from "./panel/InsightsIA";

const t = texts();

/** A dónde llevan los títulos de sección del Panel. */
export type DestinoPanel = "registros" | "cuentas" | "estadisticas" | "presupuestos" | "pagos";

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "30%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" style={{ width: "70%" }} />
    </div>
  );
}

/** Título de sección de la app: grande, con la flecha de cristal que lleva a su pantalla. */
function Seccion({ titulo, href, onGo }: { titulo: string; href?: string; onGo?: () => void }) {
  return (
    <h2 className="sec">
      {titulo}
      {href && onGo ? (
        <a
          className="sec-ir"
          href={href}
          aria-label={titulo}
          onClick={(e) => {
            if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
            e.preventDefault();
            onGo();
          }}
        >
          <ChevronRight aria-hidden={true} focusable={false} />
        </a>
      ) : null}
    </h2>
  );
}

/** Una llamada que, si falla, lo dice; `null` no pide nada. */
function useOpcional<T>(path: string | null): { d: T | null; fallo: boolean; retry: () => void } {
  const [d, setD] = useState<T | null>(null);
  const [fallo, setFallo] = useState(false);
  const [vez, setVez] = useState(0);
  useEffect(() => {
    if (!path) return;
    let vivo = true;
    setFallo(false);
    getJson<T>(path).then(
      (x) => vivo && setD(x),
      () => vivo && setFallo(true),
    );
    return () => {
      vivo = false;
    };
  }, [path, vez]);
  return { d, fallo, retry: () => setVez((v) => v + 1) };
}

/** Las secciones con tarjetas en el orden de la app; `tendencias` va donde la app la tenga. */
type Bloque = SeccionWeb | "tendencias";

/**
 * Una cuenta: abre su detalle encima del Panel. Con líneas en otra divisa, el total en la principal y, debajo, lo de cada una.
 * Una que no suma en «Tu saldo hoy» lleva su marca.
 */
function TarjetaCuenta({ c, divisa, fuera }: { c: Pick<GrupoDeCuentas, "id" | "nombre" | "icono" | "color" | "divisa" | "saldo" | "total"> & { lineas?: GrupoDeCuentas["lineas"] }; divisa: string; fuera: boolean }) {
  // El ícono de la cuenta en las listas de la app (`displayIconName`) y su color, oscurecido en la tarjeta para que el texto
  // blanco se lea con cualquier color guardado.
  const Icono = iconoLucide(c.icono, "building.columns.fill");
  const url = urlCuenta(c.id);
  const { url: aqui, texto } = nav().paso();
  return (
    <div className="cta-li" role="listitem">
      <a className="cuenta" href={url} style={{ ["--c" as string]: colorSeguro(c.color, COLOR_POR_DEFECTO) }} onClick={alNavegar(url, () => nav().ir(url, { debajo: aqui, texto }))}>
        <span className="cuenta-n">
          <span className="cuenta-ic" aria-hidden="true">
            <Icono size={16} strokeWidth={2.2} aria-hidden={true} focusable={false} />
          </span>
          <b>{named(c.nombre)}</b>
          {fuera ? (
            <span className="cta-no" title={tCuentas.excluida}>
              <CircleSlash2 size={15} aria-hidden={true} focusable={false} />
              <span className="solo-lectores">{tCuentas.excluida}</span>
            </span>
          ) : null}
        </span>
        <span>
          {c.total !== null ? (
            <span className="amt cuenta-amt">
              ≈ <Monto importe={c.total} divisa={divisa} />
            </span>
          ) : (
            <Monto importe={c.saldo} divisa={c.divisa} className="amt cuenta-amt" />
          )}
          {c.lineas && c.lineas.length > 0 ? <span className="cta-divisas amt-s">{[c, ...c.lineas].map((l) => money(l.saldo, l.divisa)).join(" · ")}</span> : null}
        </span>
      </a>
    </div>
  );
}

export function Panel({
  data,
  cuentas: agrupadas,
  cuentasFallo,
  error,
  retry,
  onGo,
  accion,
}: {
  /** `distribucion`: `null` si esa cuenta falló; el resto del Panel sale igual. */
  data: (PanelData & { distribucion?: DistribucionPanel | null }) | null;
  /** Las cuentas agrupadas y «Tu dinero hoy». Si fallan, salen las de `data`, sin agrupar. */
  cuentas: Cuentas | null;
  cuentasFallo: boolean;
  error: boolean;
  retry: () => void;
  onGo: (s: DestinoPanel) => void;
  /** «+ Nuevo registro» del celular: va debajo del saldo, como en la app. */
  accion?: ReactNode;
}) {
  const paso = usePaso();
  // Paridad 7/9: al guardar «Configurar Panel» las preferencias cambian y el Panel se vuelve a pintar con ellas.
  usePreferencias();
  const estado = leerEstadoPanel(paso.texto, periodoInicial());
  const sinDatos = !!data && data.ultimos.movimientos.length === 0;
  const opciones = useOpcional<OpcionesRegistros>(data && !sinDatos ? "/api/registros/filtros" : null);

  if (error) {
    return (
      <div className="cd">
        <p className="empty">{t.app.noCargo}</p>
        <button className="btn-s" type="button" onClick={retry}>
          {t.app.reintentar}
        </button>
      </div>
    );
  }
  if (!data) return <Skeleton />;

  const { soloGastos } = prefs();
  const secciones = seccionesDelPanel();
  const { total, cuentas } = data.cuentas;
  const visibles = (agrupadas?.cuentas ?? cuentas.map((c) => ({ ...c, divisa: c.divisa ?? "", total: null, fuera: c.excluida_de_estadisticas ? ("excluida" as const) : null }))).filter((c) => !c.archivada);
  const mes = data.mes;
  const ultimos = soloGastos ? data.ultimos.movimientos.filter((m) => m.tipo !== "ingreso") : data.ultimos.movimientos;
  const p = prefs().panel;
  const verTendencias = seVenTendencias(p?.ocultas ?? null);
  /** Las secciones visibles con su orden: el de la app con preferencias; sin ellas, Tendencias abre el lado derecho. */
  const bloques: Bloque[] = !secciones.ordenada
    ? (["latestRecords", ...(verTendencias ? (["tendencias"] as const) : []), "distribucion", "planificacion"] as Bloque[]).filter((k) => k === "tendencias" || secciones.orden.includes(k))
    : [...new Set([...(p?.orden ?? []), ...SECCIONES_ORDENABLES])].filter((k): k is Bloque => (k === "tendencias" ? verTendencias : (secciones.orden as string[]).includes(k)));
  const cal = calendarioDelPanel(todayKey());
  const filtrosEst = filtrosParaEstadisticas(estado.filtros, opciones.d?.cuentas ?? null);
  const cambiar = (c: Partial<EstadoPanel>) => nav().anotarTexto(guardarEstadoPanel({ ...estado, ...c }));
  /** En el celular, cada sección en su puesto del orden de la app (en escritorio no cambia nada). */
  const orden = (k: Bloque) => (secciones.ordenada ? ({ "--orden": bloques.indexOf(k) } as CSSProperties) : undefined);

  return (
    <div className="panel">
      <section className="saldo" aria-labelledby="saldo-hoy">
        <div className="saldo-l">
          <span className="cap" id="saldo-hoy">
            {soloGastos ? tp.gastosDe(mesEnFrase(new Date())) : t.app.saldoHoy}
          </span>
          {soloGastos ? null : (
            <button type="button" className="ayuda" aria-haspopup="dialog" aria-label={t.app.porQueMonto} title={t.app.porQueMonto} onClick={() => nav().abrir({ tipo: "saldo" })}>
              <CircleHelp aria-hidden={true} focusable={false} />
            </button>
          )}
        </div>
        {soloGastos ? (
          <span className="big">
            {mes.aproximado ? "≈ " : ""}
            <Monto importe={mes.gastos} divisa={mes.divisa} tam="hero" />
          </span>
        ) : (
          <>
            <span className="big">
              {total.aproximado ? "≈ " : ""}
              <Monto importe={total.importe} divisa={total.divisa} tam="hero" />
            </span>
            {agrupadas?.dinero ? (
              <p className="cta-dinero">
                {tCuentas.dineroHoy}{" "}
                <b className="amt">
                  {agrupadas.dinero.aproximado ? "≈ " : ""}
                  {money(agrupadas.dinero.importe, agrupadas.divisa)}
                </b>
              </p>
            ) : null}
            <div className="inout">
              <span>
                ↗ {t.app.entradas} {t.app.delMes} <b className="amt in">{money(mes.ingresos, mes.divisa)}</b>
              </span>
              <span>
                ↘ {t.app.salidas} {t.app.delMes} <b>{money(mes.gastos, mes.divisa)}</b>
              </span>
            </div>
          </>
        )}
      </section>
      {accion}
      {/* Ganancia o pérdida por tipo de cambio: tras el saldo y antes de «Tus finanzas», como en la app. */}
      {soloGastos ? null : <TarjetaCambiaria />}

      {secciones.cuentas ? (
      <section className="finanzas" aria-label={t.app.tusFinanzas}>
        <Seccion titulo={t.app.tusFinanzas} href="/cuentas" onGo={() => onGo("cuentas")} />
        {!agrupadas && !cuentasFallo ? (
          <div className="skel" style={{ width: "60%", height: 30 }} aria-busy="true" />
        ) : visibles.length > 0 ? (
          <div className="cuentas" role="list">
            {visibles.map((c) => (
              <TarjetaCuenta key={c.id} c={c} divisa={agrupadas?.divisa ?? total.divisa} fuera={c.fuera !== null} />
            ))}
          </div>
        ) : (
          <p className="note-y">{t.app.sinCuentas}</p>
        )}
      </section>
      ) : null}
      {/* La nota de salud, debajo de «Tus finanzas» como en la app; se oculta con «health» en Configurar Panel. */}
      {p?.ocultas.includes("health") ? null : <TarjetaSalud periodo={estado.periodo} variante="panel" />}

      {sinDatos ? null : (
        <div className="pt-barra">
          <div className="filtros" role="group" aria-label={tPanel.filtros}>
            <SelectorPeriodo periodo={estado.periodo} cal={cal} onChange={(periodo) => cambiar({ periodo })} />
            <BotonFiltros filtros={estado.filtros} onClick={() => nav().abrir({ tipo: "panel-filtros" })} />
          </div>
          <ChipsFiltros filtros={estado.filtros} opciones={opciones.d} cuentas={[]} onChange={(filtros) => cambiar({ filtros })} onLimpiar={() => cambiar({ filtros: {} })} />
        </div>
      )}
      {/* Parte 9 de la IA web: el análisis de Yala IA del período y los filtros del Panel, bajo demanda. */}
      {sinDatos || !filtrosEst ? null : <InsightsIA consulta={consultaDe(estado.periodo, filtrosEst)} />}
      {capaDe(paso, "panel-filtros") ? (
        <HojaFiltrosPanel
          filtros={estado.filtros}
          opciones={opciones.d}
          fallo={opciones.fallo}
          onRetry={opciones.retry}
          onAplicar={(filtros) => nav().ir(paso.url, { reemplazar: true, texto: guardarEstadoPanel({ ...estado, filtros }) })}
          onClose={() => nav().cerrar()}
        />
      ) : null}

      {(() => {
        const tituloEst = (titulo: string, tab: "tendencias" | "distribucion") => {
          const ir = aEstadisticas({ periodo: estado.periodo, filtros: filtrosEst ?? {}, tab });
          return <Seccion titulo={titulo} href={ir.href} onGo={ir.ir} />;
        };
        const corto = (
          <section key="corto" className="cd pt-corto" aria-label={tPanel.vacioTitulo}>
            <b>{tPanel.vacioTitulo}</b>
            <span>{tPanel.vacioCuerpo}</span>
          </section>
        );
        const porBloque: Record<Bloque, ReactNode> = {
          latestRecords: (
            <section key="latestRecords" className="panel-ult" aria-label={t.app.ultimos} style={orden("latestRecords")}>
              <Seccion titulo={t.app.ultimos} href="/registros" onGo={() => onGo("registros")} />
              {ultimos.length === 0 ? <p className="empty">{t.app.sinRegistros}</p> : null}
              <div className="filas">
                {ultimos.map((m) => (
                  <FilaRegistro key={m.id} m={m} />
                ))}
              </div>
            </section>
          ),
          tendencias: sinDatos ? null : (
            <div key="tendencias" className="pt-orden" style={orden("tendencias")}>
              <SeccionTendencias periodo={estado.periodo} filtros={estado.filtros} filtrosEst={filtrosEst} titulo={tituloEst(tPanel.tendencias, "tendencias")} />
              {/* «Tipo de cambio» es una tarjeta de Tendencias en la app; con una sola divisa no sale. */}
              <TarjetaTipoCambio periodo={estado.periodo} />
            </div>
          ),
          distribucion: sinDatos ? null : (
            <div key="distribucion" className="pt-orden" style={orden("distribucion")}>
              <SeccionDistribucion periodo={estado.periodo} filtros={estado.filtros} filtrosEst={filtrosEst} tarjetas={tarjetasDeDistribucion(p?.distribucion ?? null)} titulo={tituloEst(t.est.distribucion, "distribucion")} />
            </div>
          ),
          planificacion: (
            <div key="planificacion" className="pt-orden" style={orden("planificacion")}>
              <SeccionPlanificacion widgets={secciones.planificacion} titulo={<Seccion titulo={t.app.planificacion} href="/planificacion" onGo={() => onGo("presupuestos")} />} onGo={onGo} />
            </div>
          ),
        };
        const izquierda = bloques.includes("latestRecords") ? porBloque.latestRecords : null;
        const lado = [...(sinDatos ? [corto] : []), ...bloques.filter((k) => k !== "latestRecords").map((k) => porBloque[k])].filter(Boolean);
        if (!izquierda && lado.length === 0) return null;
        if (!izquierda) return <div className="panel-lado">{lado}</div>;
        if (lado.length === 0) return izquierda;
        return (
          <div className={`panel-grid${secciones.ordenada ? " ordenada" : ""}`}>
            {izquierda}
            <div className="panel-lado">{lado}</div>
          </div>
        );
      })()}
      {/* Paridad 7/9: «Configurar Panel», como al final del Panel de la app. Se guarda en la cuenta y llega al iPhone. */}
      <div className="panel-config" style={{ display: "flex", justifyContent: "center", marginTop: 8 }}>
        <button className="btn-s" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "configurar-panel" })} style={{ display: "inline-flex", alignItems: "center", gap: 6 }}>
          <SlidersHorizontal size={16} aria-hidden={true} focusable={false} />
          {tPanel.configurar}
        </button>
      </div>
      {capaDe(paso, "configurar-panel") ? <HojaConfigurarPanel onCerrar={() => nav().cerrar()} /> : null}
    </div>
  );
}

const ed = tAjustes.edicion;
const IC = { "aria-hidden": true, focusable: false } as const;

/** Una fila de «Configurar Panel»: nombre y descripción, el interruptor y, si se mueve, subir y bajar. */
function FilaConfig({ nombre, desc, visible, onVisible, i, total, onMover }: {
  nombre: string;
  desc?: string;
  visible: boolean;
  onVisible: (v: boolean) => void;
  i?: number;
  total?: number;
  onMover?: (paso: -1 | 1) => void;
}) {
  const id = useId();
  return (
    <div className="aj-fila" style={{ alignItems: "center", gap: 10 }}>
      <label htmlFor={id} className="aj-t" style={{ flex: 1, minWidth: 0 }}>
        <b>{nombre}</b>
        {desc ? <span>{desc}</span> : null}
      </label>
      {onMover && i !== undefined && total !== undefined ? (
        <span style={{ display: "inline-flex", gap: 4 }}>
          <button className="ib cat-ed" type="button" disabled={i === 0} onClick={() => onMover(-1)} aria-label={`${ed.subir}: ${nombre}`}>
            <ArrowUp {...IC} />
          </button>
          <button className="ib cat-ed" type="button" disabled={i === total - 1} onClick={() => onMover(1)} aria-label={`${ed.bajar}: ${nombre}`}>
            <ArrowDown {...IC} />
          </button>
        </span>
      ) : null}
      <input id={id} className="sw" type="checkbox" role="switch" checked={visible} onChange={(e) => onVisible(e.target.checked)} />
    </div>
  );
}

const NOMBRE_SECCION: Record<SeccionMovible, () => string> = {
  tendencias: () => tPanel.tendencias,
  distribucion: () => tPanel.distribucion,
  planificacion: () => t.app.planificacion,
  latestRecords: () => t.app.ultimos,
};
const NOMBRE_WIDGET: Record<WidgetPlanificacion, () => string> = {
  scheduledPayments: () => tPanel.pagos,
  budgets: () => tPanel.presupuestos,
};

/**
 * «Configurar Panel» de la app (`PanelSectionsConfigView`), en la web: qué secciones se ven y en qué orden, y las dos
 * tarjetas de Planificación. «Tus finanzas» y la nota de salud van siempre arriba: solo se ocultan. Guarda las cuatro
 * preferencias del Panel en la cuenta (`/api/preferencias/guardar`) y el iPhone las baja en su siguiente sincronización.
 */
function HojaConfigurarPanel({ onCerrar }: { onCerrar: () => void }) {
  const p = usePreferencias();
  const uid = useId();
  const [e, setE] = useState<EdicionPanel>(() => edicionDelPanel(p));
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const cambiar = <K extends keyof EdicionPanel>(k: K, v: EdicionPanel[K]) => setE((x) => ({ ...x, [k]: v }));
  const fila = <T extends string>(lista: Visible<T>[], i: number, visible: boolean) => lista.map((x, j) => (j === i ? { ...x, visible } : x));

  const guardar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await guardarYRecargar(textosDelPanel(e, p));
      onCerrar();
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  const restablecer = () => {
    const fabrica = edicionDelPanel({ ...p, panel: null });
    const visible = new Map<string, boolean>([...e.secciones, ...e.planificacion].map((x) => [x.id, x.visible]));
    setE({
      ...e,
      secciones: fabrica.secciones.map((x) => ({ ...x, visible: visible.get(x.id) ?? true })),
      planificacion: fabrica.planificacion.map((x) => ({ ...x, visible: visible.get(x.id) ?? true })),
    });
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void guardar()}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{tPanel.configurar}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...IC} />
        </button>
      </div>
      <div className="fm-form">
        <div className="aj-grupo">
          <FilaConfig nombre={t.app.tusFinanzas} desc={tPanel.desc.accounts} visible={e.cuentas} onVisible={(v) => cambiar("cuentas", v)} />
          <FilaConfig nombre={tPanel.salud} desc={tPanel.desc.health} visible={e.salud} onVisible={(v) => cambiar("salud", v)} />
        </div>
        <div className="aj-grupo">
          {e.secciones.map((x, i) => (
            <FilaConfig
              key={x.id}
              nombre={NOMBRE_SECCION[x.id]()}
              desc={tPanel.desc[x.id]}
              visible={x.visible}
              onVisible={(v) => cambiar("secciones", fila(e.secciones, i, v))}
              i={i}
              total={e.secciones.length}
              onMover={(paso) => cambiar("secciones", mover(e.secciones, i, paso))}
            />
          ))}
        </div>
        <h3 className="aj-h">{t.app.planificacion}</h3>
        <div className="aj-grupo">
          {e.planificacion.map((x, i) => (
            <FilaConfig
              key={x.id}
              nombre={NOMBRE_WIDGET[x.id]()}
              visible={x.visible}
              onVisible={(v) => cambiar("planificacion", fila(e.planificacion, i, v))}
              i={i}
              total={e.planificacion.length}
              onMover={(paso) => cambiar("planificacion", mover(e.planificacion, i, paso))}
            />
          ))}
        </div>
        <p className="aj-pie">
          {tPanel.configurarPie} {tp.notaSincronizada}
        </p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <span className="fm-izq">
            <button className="btn-s" type="button" onClick={restablecer}>
              {tPanel.restablecerOrden}
            </button>
          </span>
          <button className="btn-s" type="button" onClick={onCerrar}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : ed.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
