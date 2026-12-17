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
 * Desde el lote 11 sigue cómo está configurado el Panel en la app (`preferencias.ts`): las secciones ocultas no salen y
 * las otras van en su orden (en escritorio, «Últimos registros» a la izquierda y lo demás a la derecha, en ese orden). Y en
 * «Solo gastos» abre con lo gastado del mes, sin el saldo, «Tu dinero hoy» ni las entradas, y sin ingresos en la lista.
 */
import { useEffect, useState, type CSSProperties, type ReactNode } from "react";
import { ChevronRight, CircleHelp, CircleSlash2 } from "lucide-react";
import { locale, texts } from "../i18n";
import { tCuentas } from "../i18n/areas/cuentas";
import type { Cuentas, GrupoDeCuentas } from "../../worker/lecturas/cuentas";
import { getJson, type Pagos, type Panel as PanelData, type Presupuesto, type Presupuestos } from "./api";
import { alNavegar, urlCuenta } from "./CuentaDetalle";
import { money, named } from "./format";
import { CirculoTrozo, colorTrozo, nombreTrozo } from "./estadisticas/Distribucion";
import type { DistribucionPanel } from "./estadisticas/tipos";
import { FilaRegistro } from "./FilaRegistro";
import { Monto } from "./Monto";
import { nav } from "./navegacion";
import { mesEnFrase, prefs, seccionesDelPanel, type SeccionWeb } from "./preferencias";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";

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

/** Una llamada que, si falla, deja su bloque fuera (`null`) en vez de tumbar el Panel. */
function useOpcional<T>(path: string): T | null {
  const [data, setData] = useState<T | null>(null);
  useEffect(() => {
    let vivo = true;
    getJson<T>(path).then(
      (d) => vivo && setData(d),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, [path]);
  return data;
}

/** El color de una barra de presupuesto, como `BudgetProgressBar`: el de la categoría; ámbar en riesgo, rosa al pasarse. */
function colorPresupuesto(p: Presupuesto): string {
  if (p.estado === "excedido") return "var(--owe)";
  if (p.estado === "en_riesgo") return "var(--risk-fill)";
  return "var(--fill)";
}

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
  const pagos = useOpcional<Pagos>("/api/pagos");
  const presupuestos = useOpcional<Presupuestos>("/api/presupuestos");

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
  const top = data.distribucion;
  const max = Math.max(1, ...(top ?? []).map((x) => Math.abs(x.importe)));
  const activos = (presupuestos?.presupuestos ?? [])
    .filter((p) => p.activo && p.porcentaje !== null)
    .sort((a, b) => (b.porcentaje ?? 0) - (a.porcentaje ?? 0))
    .slice(0, 2);
  const ultimos = soloGastos ? data.ultimos.movimientos.filter((m) => m.tipo !== "ingreso") : data.ultimos.movimientos;
  const verPagos = !!pagos && secciones.planificacion.includes("scheduledPayments");
  const verPresupuestos = activos.length > 0 && secciones.planificacion.includes("budgets");
  const presupuestosPrimero = secciones.planificacion[0] === "budgets";
  /** En el celular, cada sección en su puesto del orden de la app (en escritorio no cambia nada). */
  const orden = (k: SeccionWeb) => (secciones.ordenada ? ({ "--orden": secciones.orden.indexOf(k) } as CSSProperties) : undefined);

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

      {(() => {
        const bloques: Record<SeccionWeb, ReactNode> = {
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
          distribucion: (
            <section key="distribucion" aria-label={t.est.distribucion} style={orden("distribucion")}>
              <Seccion titulo={t.est.distribucion} href="/estadisticas" onGo={() => onGo("estadisticas")} />
              <div className="cd dist-p">
                {!top ? <p className="empty">{t.app.noCargo}</p> : top.length === 0 ? <p className="empty">{t.app.sinGastos}</p> : null}
                {top?.map((c) => {
                  const color = colorTrozo(c);
                  return (
                    <div key={c.id} className="dist-f">
                      <div className="dist-h">
                        <span className="dist-n">
                          <CirculoTrozo s={c} color={color} className="dist-ic" tam={14} />
                          {nombreTrozo(c)}
                        </span>
                        <span className="amt">{money(c.importe, mes.divisa)}</span>
                      </div>
                      <div className="bar">
                        <i style={{ width: c.importe > 0 ? `${Math.max(3, (c.importe / max) * 100)}%` : 0, background: color }} />
                      </div>
                    </div>
                  );
                })}
              </div>
            </section>
          ),
          planificacion:
            verPagos || verPresupuestos ? (
              <section key="planificacion" aria-label={t.app.planificacion} style={orden("planificacion")}>
                <Seccion titulo={t.app.planificacion} href="/planificacion" onGo={() => onGo("presupuestos")} />
                <div className="plan-p">
                  {verPagos ? (
                    <a
                      className="cd plan-c"
                      href="/pagos"
                      style={presupuestosPrimero ? { order: 1 } : undefined}
                      onClick={(e) => {
                        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
                        e.preventDefault();
                        onGo("pagos");
                      }}
                    >
                      <span className="cap">{t.app.pagos}</span>
                      <Monto importe={pagos.total_gastos} divisa={pagos.divisa} className="amt plan-amt" />
                      <span className="sub">{t.pag.porPagar}</span>
                    </a>
                  ) : null}
                  {verPresupuestos ? (
                    <a
                      className="cd plan-c"
                      href="/presupuestos"
                      onClick={(e) => {
                        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
                        e.preventDefault();
                        onGo("presupuestos");
                      }}
                    >
                      <span className="cap">{t.app.presupuestos}</span>
                      {activos.map((p) => (
                        <span key={p.id} className="plan-b">
                          <span className="plan-bn">
                            <b>{named(p.nombre)}</b>
                            <span className="amt-s">{t.pre.gastado(`${new Intl.NumberFormat(locale(), { maximumFractionDigits: 0 }).format(p.porcentaje ?? 0)} %`)}</span>
                          </span>
                          <span className="bar">
                            <i style={{ width: `${Math.min(100, Math.max(3, p.porcentaje ?? 0))}%`, background: colorPresupuesto(p) }} />
                          </span>
                        </span>
                      ))}
                    </a>
                  ) : null}
                </div>
              </section>
            ) : null,
        };
        const izquierda = secciones.orden.includes("latestRecords") ? bloques.latestRecords : null;
        const lado = secciones.orden.filter((k) => k !== "latestRecords").map((k) => bloques[k]).filter(Boolean);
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
    </div>
  );
}
