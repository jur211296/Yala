/**
 * La nota de salud financiera (lote 21 de la auditoría del 16-dic-2026): la tarjeta con su anillo, en el Panel y en
 * Estadísticas › Resumen, y la hoja con el detalle de cada parte. Como en la app (`FinancialScoreCompactCard`,
 * `ResumenSaludFranja`, `SaludFinancieraDetalle`): el porqué, qué mirar y la racha, solo por reglas. La IA no sale en
 * la web: sin Pro se enseña la línea de Pro y el camino al iPhone (QR o botón, `CandadoProIPhone`); con Pro, el camino a
 * «Observaciones» de Estadísticas, donde se pide.
 *
 * Cada cosa de la hoja se toca (YAL-893), como en `SaludFinancieraDetalleView`: las cápsulas bajan a su parte, las filas abren su
 * presupuesto, su pago o su cuenta, y cada parte propone cómo subirla. Lo que mira meses atrás se pide al abrir la hoja
 * (`worker/lecturas/saludMejoras.ts`). Referencias de Mobbin: Contra (cada factor de la nota abre lo suyo), Wealthsimple (lo que sube
 * tu puesto, en filas de acción) y Expensify (lo pendiente con su botón al lado).
 *
 * Las cifras salen de `/api/salud-financiera` (`worker/lecturas/saludFinanciera.ts`), con el período de quien la monta.
 * Sin datos suficientes no se enseña ningún número: el anillo dice «—» y la línea de abajo, lo que falta.
 */
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { useEffect, useId, useRef, useState, type ReactNode } from "react";
import { CalendarClock, CalendarDays, ChartPie, ChevronRight, Flame, Lightbulb, List, Plus, Repeat, Scissors, Sparkles, UnfoldVertical, type LucideIcon } from "lucide-react";
import { locale, texts } from "../i18n";
import { tSalud as ts } from "../i18n/areas/salud-financiera";
import { escribirPeriodo, type Periodo } from "../../worker/lecturas/periodos";
import type { Parte } from "../../worker/lecturas/saludCalculo";
import type { PagoDeLaHoja, PresupuestoDeLaHoja, SaludFinanciera as Salud } from "../../worker/lecturas/saludFinanciera";
import type { Mejoras } from "../../worker/lecturas/saludMejorasTipos";
import { empaquetar, getJson } from "./api";
import { alNavegar, urlCuenta } from "./CuentaDetalle";
import { haciaEstadisticas } from "./filtrosCompartidos";
import { money, shortDate } from "./format";
import { Hoja } from "./Hoja";
import { capaDe, nav, usePaso } from "./navegacion";
import { mesEnFrase, urlDePresupuestos } from "./preferencias";
import { HojaFormPresupuesto } from "./PresupuestoDetalle";
import { urlRegistros } from "./Registros";
import "./salud-financiera.css";

const t = texts();

export function useLectura<T>(path: string | null): { d: T | null; error: boolean; retry: () => void } {
  const [leido, setLeido] = useState<{ path: string; d: T } | null>(null);
  const [fallo, setFallo] = useState<string | null>(null);
  const [vez, setVez] = useState(0);
  useEffect(() => {
    if (!path) return;
    let vivo = true;
    setFallo(null);
    getJson<T>(path).then(
      (d) => vivo && setLeido({ path, d }),
      () => vivo && setFallo(path),
    );
    return () => {
      vivo = false;
    };
  }, [path, vez]);
  const d = leido && leido.path === path ? leido.d : null;
  return { d, error: !d && fallo !== null && fallo === path, retry: () => setVez((v) => v + 1) };
}

const NOMBRE: Record<Parte, () => string> = { budget: () => ts.parteBudget, activity: () => ts.parteActivity, bills: () => ts.parteBills, savings: () => ts.tqNombre };

/**
 * De índigo a rosa según baja la nota, como en la app (`FinancialScoreTint`): índigo con 100, rosa con 50 o menos y su mezcla en medio.
 * Los dos extremos, en `styles.css`.
 */
export const tinteDe = (nota: number): string => {
  const rosa = (100 - Math.max(50, Math.min(100, nota))) * 2;
  return `color-mix(in oklab, var(--nota-alta), var(--nota-baja) ${rosa}%)`;
};

function Anillo({ nota, tam = 46, etiqueta }: { nota: number | null; tam?: number; etiqueta?: string }) {
  const r = 18;
  const c = 2 * Math.PI * r;
  const progreso = nota === null ? 0 : nota / 100;
  return (
    <span className="sf-anillo" style={{ width: tam, height: tam }} role="img" aria-label={etiqueta ?? (nota === null ? ts.sinDatosVoz : ts.deCien(nota))}>
      <svg viewBox="0 0 44 44" width={tam} height={tam} aria-hidden="true" focusable="false">
        <circle cx="22" cy="22" r={r} className="sf-carril" />
        {nota === null ? null : (
          <circle cx="22" cy="22" r={r} className="sf-arco" style={{ stroke: tinteDe(nota) }} strokeDasharray={`${c * progreso} ${c}`} transform="rotate(-90 22 22)" />
        )}
      </svg>
      <b className={nota === null ? "sf-vacia" : undefined} aria-hidden="true">
        {nota ?? "—"}
      </b>
    </span>
  );
}

/** El mensaje corto de la tarjeta (`FinancialScoreCopy.cardMessage`). */
function mensaje(s: Salud): string {
  switch (s.mensaje) {
    case "startActivity":
      return ts.startActivity;
    case "startBudget":
      return ts.startBudget;
    case "startBills":
      return ts.startBills;
    case "stepActivity":
      return ts.stepActivity;
    case "stepBudget":
      return ts.stepBudget;
    case "stepBills":
      return ts.stepBills;
    case "stepSavings":
      return ts.tqStep;
    case "highWithAlerts":
      return ts.titHighWithAlerts;
    case "stepGood":
      return ts.stepGood;
  }
}

/** Sin nota: qué falta para tenerla (`missingLine`). */
function lineaFaltan(s: Salud): string | null {
  if (s.faltan === null) return null;
  if (s.faltan === "todas") return ts.faltanTodas;
  const [a, b] = s.faltan.cuales;
  return ts.faltanDos(NOMBRE[a](), NOMBRE[b]());
}

/** Lo que va mal y la nota no ve, una vez cada cosa (`unseenLine`). */
function lineaNoVe(s: Salud): string | null {
  const items = [...new Set(s.no_ve.map((n) => ts.enNegativo(n)))];
  return items.length ? ts.noVe(items.join(" · ")) : null;
}

function partesVisibles(s: Salud): Parte[] {
  return s.solo_gastos ? ["budget", "activity", "bills"] : ["budget", "activity", "bills", "savings"];
}

export type LecturaSalud = ReturnType<typeof useLectura<Salud>>;

/** La nota con el período de quien la pide. */
export function useSalud(periodo: Periodo): LecturaSalud {
  return useLectura<Salud>(`/api/salud-financiera?${new URLSearchParams({ periodo: escribirPeriodo(periodo) })}`);
}

/** La tarjeta mientras la nota no está: el hueco o el aviso con «Reintentar». */
function SinNota({ error, retry }: LecturaSalud) {
  return error ? (
    <section className="cd sf-tarjeta" aria-label={ts.titulo}>
      <p className="empty">{t.app.noCargo}</p>
      <button className="btn-s" type="button" onClick={retry}>
        {t.app.reintentar}
      </button>
    </section>
  ) : (
    <section className="cd sf-tarjeta" aria-busy="true" aria-label={`${ts.titulo}, ${ts.cargando}`}>
      <div className="sf-fila">
        <span className="skel sf-skel-anillo" />
        <span className="sf-textos">
          <span className="skel" style={{ width: "45%" }} />
          <span className="skel" style={{ width: "70%" }} />
        </span>
      </div>
    </section>
  );
}

/** Lo que va debajo de la nota: qué falta para tenerla, lo que no ve y, abierta, su hoja. */
function PieSalud({ d, periodo, retry, alCambiar }: { d: Salud; periodo: Periodo; retry: () => void; alCambiar?: () => void }) {
  const abierta = capaDe(usePaso(), "salud");
  const faltan = lineaFaltan(d);
  const noVe = lineaNoVe(d);
  return (
    <>
      {faltan ? <p className="sf-linea fade">{faltan}</p> : null}
      {noVe ? <p className="sf-linea">{noVe}</p> : null}
      {abierta ? <HojaSalud s={d} periodo={periodo} retry={retry} alCambiar={alCambiar} onClose={() => nav().cerrar()} /> : null}
    </>
  );
}

const abrirHoja = () => nav().abrir({ tipo: "salud" });

/** La del Panel: la fila baja de «Tus finanzas», con el anillo, el título y el mensaje. */
export function TarjetaSalud({ periodo, alCambiar }: { periodo: Periodo; /** Se cambió un límite desde la hoja: el Panel se vuelve a pedir al cerrarla. */ alCambiar?: () => void }) {
  const l = useSalud(periodo);
  if (!l.d) return <SinNota {...l} />;
  return (
    <section className="cd sf-tarjeta sf-panel" aria-label={ts.titulo}>
      <button type="button" className="sf-fila sf-abrir" aria-haspopup="dialog" onClick={abrirHoja}>
        <Anillo nota={l.d.total} />
        <span className="sf-textos">
          <b>{ts.titulo}</b>
          <span className="sf-msg">{mensaje(l.d)}</span>
        </span>
        <ChevronRight className="sf-chev" aria-hidden={true} focusable={false} />
      </button>
      <PieSalud d={l.d} periodo={periodo} retry={l.retry} alCambiar={alCambiar} />
    </section>
  );
}

/** La de Estadísticas › Resumen: la nota con su mensaje y cada parte en su barra. La lectura la comparte con «Para decidir hoy». */
export function SaludResumen({ l, periodo }: { l: LecturaSalud; periodo: Periodo }) {
  if (!l.d) return <SinNota {...l} />;
  const d = l.d;
  return (
    <section className="cd sf-tarjeta sf-resumen" aria-label={ts.titulo}>
      <button type="button" className="sf-abrir" aria-haspopup="dialog" onClick={abrirHoja}>
        <span className="sf-tit">
          <b>{ts.titulo}</b>
          <ChevronRight className="sf-chev" aria-hidden={true} focusable={false} />
        </span>
        <span className="sf-fila">
          <Anillo nota={d.total} tam={60} />
          <span className="sf-msg">{mensaje(d)}</span>
        </span>
      </button>
      <ul className="sf-barras">
        {partesVisibles(d).map((p) => (
          <li key={p}>
            <span className="sf-barra-t">
              <span>{NOMBRE[p]()}</span>
              <b>{d.partes[p] ?? "—"}</b>
            </span>
            <span className="sf-barra" aria-hidden="true">
              {d.partes[p] === null ? null : <span style={{ width: `${d.partes[p]}%`, background: tinteDe(d.partes[p]!) }} />}
            </span>
          </li>
        ))}
      </ul>
      <PieSalud d={d} periodo={periodo} retry={l.retry} />
    </section>
  );
}

function titular(s: Salud): string {
  switch (s.titular) {
    case "high":
      return ts.titHigh;
    case "highWithAlerts":
      return ts.titHighWithAlerts;
    case "mid":
      return ts.titMid;
    case "low":
      return ts.titLow;
    case "notYet":
      return ts.titNotYet;
    case "empty":
      return ts.titEmpty;
  }
}

const NOMBRE_SECCION = { budgets: () => ts.secBudgets, commitments: () => ts.secCommitments, rhythm: () => ts.secRhythm, teQueda: () => ts.tqNombre } as const;
const PARTE_DE = { budgets: "budget", commitments: "bills", rhythm: "activity", teQueda: "savings" } as const;

function capsula(m: Salud["hoja"]["secciones"][number]["motivo"]): string {
  switch (m) {
    case "createOne":
      return ts.capCreateOne;
    case "addPayments":
      return ts.capAddPayments;
    case "recordToday":
      return ts.capRecordToday;
    case "teQuedaEmpty":
      return ts.tqCapsula;
    case "noData":
      return ts.capNoData;
  }
}

/** «22 dic», sin el punto de la abreviatura: varias frases acaban en la fecha y ponen el suyo. */
export const dia = (d: string) => shortDate(`${d}T12:00:00`).replace(/\.$/, "");

function consejo(s: Salud): string {
  const c = s.hoja.consejo;
  switch (c.tipo) {
    case "noAlcanza":
      return ts.adviceNotEnough(dia(s.hoja.compromisos.fin_de_mes));
    case "presupuestoPasado":
      return ts.adviceOverBudget(c.nombre);
    case "variosPasados":
      return ts.adviceOverMany(c.n);
    case "pagoVencido":
      return ts.adviceOverdue(c.nombre);
    case "creaPresupuesto":
      return ts.adviceCreateBudget;
    case "agregaPagos":
      return ts.adviceAddPayments;
    case "registraMasSeguido":
      return ts.adviceRhythm;
    case "todoBien":
      return ts.adviceAllGood;
  }
}

// ─── La hoja ─────────────────────────────────────────────────────────────────────────────────────────────────────

/** Cuántos se enseñan antes de «Ver todos» (`maximoPresupuestos`, `maximoPagos`) y cuántos cobros se nombran. */
const PRESUPUESTOS = 4;
const PAGOS = 5;
const COBROS = 3;
const I = { "aria-hidden": true, focusable: false } as const;

const enLista = (l: readonly string[]) => new Intl.ListFormat(locale(), { type: "conjunction" }).format(l);

/** Una frase con sus importes tapados por el ojo, como los demás montos. */
export function ConMontos({ texto, montos }: { texto: string; montos: readonly string[] }) {
  const partes: ReactNode[] = [];
  let resto = texto;
  while (resto) {
    const donde = montos.map((m) => ({ m, i: m ? resto.indexOf(m) : -1 })).filter((x) => x.i >= 0).sort((a, b) => a.i - b.i || b.m.length - a.m.length)[0];
    if (!donde) break;
    partes.push(resto.slice(0, donde.i), <span key={partes.length} className="amt-s">{donde.m}</span>);
    resto = resto.slice(donde.i + donde.m.length);
  }
  return <>{[...partes, resto]}</>;
}

/** A dónde lleva una fila. Un enlace de verdad: con ⌘-clic abre otra pestaña. */
interface Destino {
  url: string;
  /** Lo que va en el historial y no en la dirección: los filtros. */
  texto?: string;
}
const deEnlace = ({ url, texto }: Destino) => ({ href: url, onClick: alNavegar(url, () => nav().ir(url, texto === undefined ? {} : { texto })) });

const urlPago = (id: string) => `/pagos/${encodeURIComponent(id)}`;

/** Una fila de acción, con su flecha. */
function FilaEnlace({ Icono, a, children }: { Icono: LucideIcon; a: Destino; children: string }) {
  return (
    <a className="sf-enlace" {...deEnlace(a)}>
      <Icono {...I} />
      <span>{children}</span>
      <ChevronRight className="sf-chev" {...I} />
    </a>
  );
}

/** Un consejo: qué es, el porqué con su cifra y lo que se puede hacer. Toda la fila se toca. */
function FilaConsejo({ Icono, etiqueta, enlace, a, alTocar, children }: { Icono: LucideIcon; etiqueta: string; enlace: string; children: ReactNode } & ({ a: Destino; alTocar?: undefined } | { a?: undefined; alTocar: () => void })) {
  const dentro = (
    <>
      <span className="sf-ic" aria-hidden="true">
        <Icono {...I} />
      </span>
      <span className="sf-consejo-t">
        <small>{etiqueta}</small>
        <span>{children}</span>
        <b>{enlace}</b>
      </span>
      <ChevronRight className="sf-chev" {...I} />
    </>
  );
  return a ? (
    <a className="sf-consejo-f" {...deEnlace(a)}>
      {dentro}
    </a>
  ) : (
    <button type="button" className="sf-consejo-f" aria-haspopup="dialog" onClick={alTocar}>
      {dentro}
    </button>
  );
}

/** Los que se pasaron, por lo que se pasaron, van primero: el servidor ya los manda así. */
export const aMejorar = (l: readonly PresupuestoDeLaHoja[]): PresupuestoDeLaHoja | null => l.find((p) => p.limite > 0 && p.gastado > p.limite) ?? null;

/** Lo que hay que pedir para las sugerencias de esta nota, o `null` si ninguna aplica. */
export function consultaDeMejoras(s: Pick<Salud, "hoja">): string | null {
  const peor = aMejorar(s.hoja.presupuestos);
  const q = new URLSearchParams({
    ...(peor ? { presupuesto: peor.id } : {}),
    ...(s.hoja.presupuestos.length === 0 ? { empezar: "1" } : {}),
    ...(s.hoja.compromisos.hay_pagos ? {} : { repetidos: "1" }),
  }).toString();
  return q ? `/api/salud-financiera/mejoras?${q}` : null;
}

/** El período de un presupuesto como lo elige Registros: el de siempre si es el mes, la semana o el año; si no, sus fechas. */
export function periodoDelPresupuesto(p: { desde: string; hasta: string }, hoy: string): Periodo {
  const dias = Math.round((Date.parse(p.hasta) - Date.parse(p.desde)) / 86_400_000) + 1;
  if (p.desde <= hoy && hoy <= p.hasta) {
    if (p.desde.endsWith("-01") && dias >= 28 && dias <= 31) return { tipo: "mes" };
    if (p.desde.endsWith("-01-01") && dias >= 365) return { tipo: "anio" };
  }
  return { tipo: "rango", desde: p.desde, hasta: p.hasta };
}

function HojaSalud({ s, periodo, retry, alCambiar, onClose }: { s: Salud; periodo: Periodo; retry: () => void; alCambiar?: () => void; onClose: () => void }) {
  const titulo = useId();
  const plan = useLectura<{ pro: boolean }>("/api/ajustes/plan");
  const mejoras = useLectura<Mejoras>(consultaDeMejoras(s));
  const [ajustando, setAjustando] = useState<{ id: string; divisa: string; limite: number } | null>(null);
  const [aviso, setAviso] = useState<string | null>(null);
  // Lo de detrás se vuelve a pedir al cerrar: hacerlo antes cerraría y abriría esta hoja.
  const cambio = useRef(false);
  const avisar = useRef(alCambiar);
  avisar.current = alCambiar;
  useEffect(
    () => () => {
      if (cambio.current) avisar.current?.();
    },
    [],
  );
  const bajarA = (seccion: string) => {
    const el = document.getElementById(`${titulo}-${seccion}`);
    const quieto = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    el?.closest("section")?.scrollIntoView({ behavior: quieto ? "auto" : "smooth", block: "start" });
    el?.focus({ preventScroll: true });
  };
  return (
    <Hoja etiquetadaPor={titulo} onClose={onClose} className="sf-hoja">
      <header className="sf-cab">
        <h2 id={titulo}>{ts.titulo}</h2>
        <button type="button" className="btn-s" onClick={onClose}>
          {t.app.cerrar}
        </button>
      </header>
      <div className="sf-hero">
        <Anillo nota={s.total} tam={96} />
        <div>
          <p className="sf-titular">{titular(s)}</p>
          <p className="fade small">{ts.escala}</p>
        </div>
      </div>
      {lineaFaltan(s) ? <p className="sf-linea fade">{lineaFaltan(s)}</p> : null}
      {lineaNoVe(s) ? <p className="sf-linea">{lineaNoVe(s)}</p> : null}
      <p className="sf-consejo">{consejo(s)}</p>
      <div className="sf-capsulas">
        {s.hoja.secciones.map(({ seccion, motivo }) => {
          const nota = s.partes[PARTE_DE[seccion]];
          return (
            <button key={seccion} type="button" className="sf-capsula" title={ts.capPista} onClick={() => bajarA(seccion)}>
              {NOMBRE_SECCION[seccion]()} <b>{nota ?? capsula(motivo)}</b>
            </button>
          );
        })}
      </div>
      {aviso ? (
        <p className="pl-aviso" role="status">
          {aviso}
        </p>
      ) : null}

      {/* Tabla para lectores de pantalla: cada parte con su nota y su peso. */}
      <table className="sf-oculto">
        <caption>{ts.titulo}</caption>
        <tbody>
          {partesVisibles(s).map((p) => (
            <tr key={p}>
              <th scope="row">{NOMBRE[p]()}</th>
              <td>{s.partes[p] === null ? ts.sinDatosVoz : ts.deCien(s.partes[p]!)}</td>
              <td>{ts.pesa(s.pesos[p])}</td>
            </tr>
          ))}
        </tbody>
      </table>

      {s.hoja.secciones.map(({ seccion, estado, motivo }) => {
        const parte = PARTE_DE[seccion];
        const nota = s.partes[parte];
        return (
          <section key={seccion} className="sf-sec" aria-labelledby={`${titulo}-${seccion}`}>
            <div className="sf-sec-cab">
              <Anillo nota={nota} tam={40} />
              <div>
                <h3 id={`${titulo}-${seccion}`} tabIndex={-1}>
                  {NOMBRE_SECCION[seccion]()}
                </h3>
                <span className="fade small">{ts.pesa(s.pesos[parte])}</span>
              </div>
              <span className={`sf-estado sf-${estado}`}>{nota === null ? capsula(motivo) : estado === "good" ? ts.good : ts.review}</span>
            </div>
            <Detalle s={s} seccion={seccion} periodo={periodo} mejoras={mejoras} pro={plan.d?.pro ?? false} onAjustar={setAjustando} />
          </section>
        );
      })}

      {s.aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
      {s.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}

      <details className="sf-como">
        <summary>{ts.secComo}</summary>
        <p>{ts.explicaTotal}</p>
        <p>
          <b>{ts.parteBudget}</b> · {ts.explicaBudget}
        </p>
        <p>
          <b>{ts.parteActivity}</b> · {ts.explicaActivity}
        </p>
        <p>
          <b>{ts.parteBills}</b> · {s.solo_gastos ? ts.explicaBillsSoloGastos : ts.explicaBills}
        </p>
        {s.solo_gastos ? null : (
          <p>
            <b>{ts.tqNombre}</b> · {ts.tqExplica}
          </p>
        )}
      </details>

      {plan.d && !plan.d.pro ? (
        <>
          <p className="sf-pro">
            <span>{ts.pro}</span>
          </p>
          <CandadoProIPhone compacto />
        </>
      ) : null}
      {ajustando ? (
        <HojaFormPresupuesto
          id={ajustando.id}
          divisa={ajustando.divisa}
          limitePropuesto={ajustando.limite}
          onCerrar={() => setAjustando(null)}
          onGuardado={(_, mensaje) => {
            setAjustando(null);
            setAviso(mensaje);
            cambio.current = true;
            retry();
            mejoras.retry();
          }}
        />
      ) : null}
    </Hoja>
  );
}

type LecturaMejoras = { d: Mejoras | null; error: boolean; retry: () => void };

function Detalle({ s, seccion, periodo, mejoras, pro, onAjustar }: { s: Salud; seccion: Salud["hoja"]["secciones"][number]["seccion"]; periodo: Periodo; mejoras: LecturaMejoras; pro: boolean; onAjustar: (x: { id: string; divisa: string; limite: number }) => void }) {
  const h = s.hoja;
  switch (seccion) {
    case "budgets":
      return h.presupuestos.length === 0 ? <SinPresupuestos s={s} mejoras={mejoras} /> : <Presupuestos s={s} mejoras={mejoras} pro={pro} onAjustar={onAjustar} />;
    case "commitments":
      return h.compromisos.hay_pagos ? <Compromisos s={s} /> : <SinPagos s={s} mejoras={mejoras} />;
    case "rhythm": {
      const r = h.ritmo;
      return (
        <>
          {r.racha > 0 ? <p className="sf-racha">{r.racha === 1 ? ts.rachaUno(r.racha) : ts.rachaVarios(r.racha)}</p> : null}
          <p className="sf-texto">{r.hoy ? ts.rachaHoy : r.racha > 0 ? ts.rachaSigue : ts.rachaEmpieza}</p>
          <ol className="sf-tira" aria-label={ts.rachaPie(r.tira.length)}>
            {r.tira.map((x) => (
              <li key={x.dia} className={x.registro ? "si" : undefined}>
                <span className="sf-oculto">
                  {dia(x.dia)}: {x.registro ? "✓" : "—"}
                </span>
              </li>
            ))}
          </ol>
          <p className="fade small" aria-hidden="true">
            {ts.rachaPie(r.tira.length)}
          </p>
          {r.hoy ? (
            <FilaEnlace Icono={List} a={{ url: urlRegistros({}) }}>
              {ts.activityCtaView}
            </FilaEnlace>
          ) : (
            <button type="button" className="btn-s sf-accion" onClick={registrar}>
              <Flame {...I} />
              {ts.rachaBoton}
            </button>
          )}
        </>
      );
    }
    case "teQueda": {
      const q = h.te_queda;
      if (!q || q.ingresos <= 0) return <p className="sf-texto">{ts.tqLeadEmpty}</p>;
      const queda = q.ingresos - q.gastos;
      const [entro, salio, resta] = [money(q.ingresos, s.divisa), money(q.gastos, s.divisa), money(Math.abs(queda), s.divisa)];
      return (
        <>
          <p className="sf-texto">
            <ConMontos texto={queda >= 0 ? ts.tqLeft(entro, salio, resta, Math.round((queda / q.ingresos) * 100)) : ts.tqOver(entro, salio, resta)} montos={[entro, salio, resta]} />
          </p>
          <FilaEnlace Icono={ChartPie} a={haciaEstadisticas({ tab: "distribucion", lado: "gasto", dim: "categorias", periodo, filtros: {} })}>
            {ts.tqBoton}
          </FilaEnlace>
        </>
      );
    }
  }
}

/** «Nuevo registro» en lugar de la hoja: al cerrarlo se vuelve a ella. */
function registrar(): void {
  const { url, debajo, texto } = nav().paso();
  nav().ir(url, { debajo, texto, capas: [{ tipo: "nuevo" }] });
}

/** Mientras llegan las sugerencias, su hueco; si fallan, se dice y se vuelven a pedir. */
function Esperando({ l }: { l: LecturaMejoras }) {
  return l.error ? (
    <p className="sf-linea">
      {t.app.noCargo}{" "}
      <button type="button" className="mes-ir" onClick={l.retry}>
        {t.app.reintentar}
      </button>
    </p>
  ) : (
    <span className="skel" style={{ width: "70%" }} aria-busy="true" />
  );
}

// ─── Presupuestos ────────────────────────────────────────────────────────────────────────────────────────────────

function fraseDePresupuestos(l: readonly PresupuestoDeLaHoja[]): { texto: string; montos: string[] } {
  const pasados = l.filter((p) => p.gastado > p.limite);
  const p = pasados[0];
  if (!p) return { texto: l.length === 1 ? ts.bOneWithin(l[0]!.nombre) : ts.bAllWithin(l.length), montos: [] };
  if (pasados.length > 1) return { texto: ts.bManyOver(pasados.length), montos: [] };
  const otros = l.length - 1;
  const de = money(p.gastado - p.limite, p.divisa);
  return { texto: otros === 0 ? ts.bOnlyOver(p.nombre, de) : otros === 1 ? ts.bOverOneOther(p.nombre, de) : ts.bOverOthers(p.nombre, de, otros), montos: [de] };
}

function Presupuestos({ s, mejoras, pro, onAjustar }: { s: Salud; mejoras: LecturaMejoras; pro: boolean; onAjustar: (x: { id: string; divisa: string; limite: number }) => void }) {
  const lista = s.hoja.presupuestos;
  const peor = aMejorar(lista);
  return (
    <>
      <p className="sf-texto">
        <ConMontos {...fraseDePresupuestos(lista)} />
      </p>
      <ul className="sf-presupuestos">
        {lista.slice(0, PRESUPUESTOS).map((p) => {
          const pasado = p.gastado > p.limite;
          const ratio = p.limite > 0 ? Math.max(0, Math.min(1, p.gastado / p.limite)) : 1;
          return (
            <li key={p.id}>
              <a className="sf-presupuesto" {...deEnlace({ url: urlDePresupuestos({ id: p.id }) })}>
                <span className="sf-barra-t">
                  <span>{p.nombre}</span>
                  <span className="small">
                    {pasado ? ts.bOver : ts.bLeft} <b className="amt">{money(Math.abs(p.limite - p.gastado), p.divisa)}</b>
                  </span>
                  <ChevronRight className="sf-chev" {...I} />
                </span>
                <span className="sf-barra" aria-hidden="true">
                  <span className={pasado ? "sf-pasado" : undefined} style={{ width: `${Math.round(ratio * 100)}%` }} />
                </span>
              </a>
            </li>
          );
        })}
      </ul>
      {lista.length > PRESUPUESTOS ? (
        <FilaEnlace Icono={List} a={{ url: urlDePresupuestos() }}>
          {ts.bVerTodos(lista.length)}
        </FilaEnlace>
      ) : null}
      {peor ? (
        <div className="sf-mejorar">
          <h4>{ts.mejorar}</h4>
          {mejoras.d ? <MejorasDePresupuesto m={mejoras.d.presupuesto} hoy={s.hoy} onAjustar={onAjustar} /> : <Esperando l={mejoras} />}
          {pro ? (
            <FilaConsejo Icono={Sparkles} etiqueta={ts.iaSinTitulo} enlace={ts.iaBoton} a={haciaEstadisticas({ tab: "resumen", lado: "gasto", dim: "categorias", periodo: { tipo: "mes" }, filtros: {} })}>
              {ts.iaSinDetalle}
            </FilaConsejo>
          ) : null}
        </div>
      ) : (
        <p className="fade small">{ts.nadaQueAjustar}</p>
      )}
    </>
  );
}

export function MejorasDePresupuesto({ m, hoy, onAjustar }: { m: Mejoras["presupuesto"]; hoy: string; onAjustar: (x: { id: string; divisa: string; limite: number }) => void }) {
  if (!m) return null;
  const x = m.propuesta;
  const [promedio, limite] = x ? [money(x.promedio, m.divisa), money(x.limite, m.divisa)] : ["", ""];
  const pesan = m.recortes.map((r) => ({ nombre: r.nombre ?? t.app.sinCategoria, monto: money(r.importe, m.divisa) }));
  // Los de Registros con solo lo que más pesa; sin categoría no se puede filtrar.
  const filtro = m.recortes[0]?.id ?? undefined;
  return (
    <>
      {x ? (
        <FilaConsejo Icono={UnfoldVertical} etiqueta={ts.ajustarTitulo} enlace={ts.ajustarBoton} alTocar={() => onAjustar({ id: m.id, divisa: m.divisa, limite: x.limite })}>
          <ConMontos texto={ts.ajustarDetalle(m.nombre, x.veces, x.periodos, promedio, limite)} montos={[promedio, limite]} />
        </FilaConsejo>
      ) : null}
      {pesan.length > 0 ? (
        <FilaConsejo
          Icono={Scissors}
          etiqueta={x ? ts.recortarTitulo : ts.recortarSolo}
          enlace={ts.recortarBoton}
          a={{ url: urlRegistros({ periodo: escribirPeriodo(periodoDelPresupuesto(m, hoy)), categoria: filtro }), texto: empaquetar({ texto: "", filtros: filtro ? { categoria: filtro } : {} }) }}
        >
          <ConMontos texto={ts.recortarDetalle(m.nombre, enLista(pesan.map((p) => `${p.nombre} ${p.monto}`)))} montos={pesan.map((p) => p.monto)} />
        </FilaConsejo>
      ) : null}
    </>
  );
}

function SinPresupuestos({ s, mejoras }: { s: Salud; mejoras: LecturaMejoras }) {
  const e = mejoras.d?.empezar;
  const alMes = e ? money(e.al_mes, e.divisa) : "";
  return (
    <>
      <p className="sf-texto">{ts.bEmptyLead(s.pesos.budget)}</p>
      {!mejoras.d ? (
        <Esperando l={mejoras} />
      ) : e ? (
        <p className="sf-idea">
          <span className="sf-ic" aria-hidden="true">
            <Lightbulb {...I} />
          </span>
          <span className="sf-consejo-t">
            <small>{ts.porDondeEmpezar}</small>
            <span>
              <ConMontos texto={ts.sugerencia(e.nombre, alMes)} montos={[alMes]} />
            </span>
          </span>
        </p>
      ) : null}
      <a className="btn-p sf-accion" {...deEnlace({ url: urlDePresupuestos() })}>
        <Plus {...I} />
        {ts.crearPresupuesto}
      </a>
    </>
  );
}

// ─── Compromisos ─────────────────────────────────────────────────────────────────────────────────────────────────

const diasHasta = (hoy: string, d: string) => Math.round((Date.parse(d) - Date.parse(hoy)) / 86_400_000);

export function cuandoToca(hoy: string, d: string): string {
  const n = diasHasta(hoy, d);
  return n < 0 ? ts.pVencio : n === 0 ? ts.pHoy : n === 1 ? ts.pManana : ts.pEnDias(n);
}

const vencio = (hoy: string, v: PagoDeLaHoja) => (diasHasta(hoy, v.dia) === -1 ? ts.cVencioAyer(v.nombre) : ts.cOverdueDate(v.nombre, dia(v.dia)));

export function Compromisos({ s }: { s: Salud }) {
  const c = s.hoja.compromisos;
  // Lo apuntado con fecha futura también cuenta para saber si alcanza (`Comparacion.diferencia`).
  const falta = c.pendiente - (c.saldo + c.diferencia_futura);
  const noAlcanza = c.pendiente > 0 && falta > 0 && !s.solo_gastos;
  const [pendiente, saldo, resta, futuro] = [c.pendiente, c.saldo, Math.abs(falta), Math.abs(c.diferencia_futura)].map((x) => money(x, s.divisa)) as [string, string, string, string];
  const ingreso = c.ingresos[0];
  const cobro = ingreso ? money(ingreso.importe, ingreso.divisa) : "";
  const mas = c.ingresos.length - 1;
  return (
    <>
      {c.vencidos.map((v) => (
        <a key={`${v.id}-${v.dia}`} className="sf-enlace sf-vencido" {...deEnlace({ url: urlPago(v.id) })}>
          <CalendarClock {...I} />
          <span>{vencio(s.hoy, v)}</span>
          <ChevronRight className="sf-chev" {...I} />
        </a>
      ))}
      {c.pendiente > 0 ? (
        <>
          <p className="sf-texto">
            <ConMontos texto={s.solo_gastos ? ts.cLeadSoloGastos(pendiente) : ts.cLead(pendiente, saldo)} montos={[pendiente, saldo]} />{" "}
            {s.solo_gastos ? null : noAlcanza ? ts.cMover(mesDe(s.hoy, 1)) : <ConMontos texto={ts.cEnough(resta)} montos={[resta]} />}
          </p>
          {noAlcanza ? (
            <p className="sf-texto sf-falta">
              <ConMontos texto={ts.cShort(resta)} montos={[resta]} />
            </p>
          ) : null}
        </>
      ) : (
        <>
          <p className="sf-texto">{ts.cAllPaid(mesDe(s.hoy))}</p>
          {c.despues ? <p className="fade small">{ts.cNext(c.despues.nombre, dia(c.despues.dia))}</p> : null}
        </>
      )}
      {!s.solo_gastos && c.diferencia_futura !== 0 ? (
        <p className="fade small">
          <ConMontos texto={c.diferencia_futura < 0 ? ts.cFutureOut(futuro) : ts.cFutureIn(futuro)} montos={[futuro]} />
        </p>
      ) : null}
      {c.en_negativo.map((x) => (
        <a key={x.id} className="sf-enlace sf-suelta" {...deEnlace({ url: urlCuenta(x.id) })}>
          <span>{ts.cEnNegativo(x.nombre)}</span>
          <ChevronRight className="sf-chev" {...I} />
        </a>
      ))}
      {ingreso && !s.solo_gastos && c.pagos.length > 0 ? (
        <p className="fade small">
          <ConMontos texto={mas === 0 ? ts.cIngreso(cobro, ingreso.nombre, dia(ingreso.dia)) : mas === 1 ? ts.cIngresoYUno(cobro, ingreso.nombre, dia(ingreso.dia)) : ts.cIngresoYMas(cobro, ingreso.nombre, dia(ingreso.dia), mas)} montos={[cobro]} />
        </p>
      ) : null}
      {c.pagos.length > 0 ? (
        <>
          <p className="fade small sf-rotulo">{c.fechas_pendientes === 1 ? ts.cPendingOne(dia(c.fin_de_mes)) : ts.cPendingOther(c.fechas_pendientes, dia(c.fin_de_mes))}</p>
          <ul className="sf-pagos">
            {c.pagos.slice(0, PAGOS).map((p) => (
              <li key={`${p.id}-${p.dia}`}>
                <a {...deEnlace({ url: urlPago(p.id) })}>
                  <span className="sf-dia" aria-hidden="true">
                    {dia(p.dia)}
                  </span>
                  <span className="sf-pago-n">
                    <b>{p.nombre}</b>
                    <small>{cuandoToca(s.hoy, p.dia)}</small>
                  </span>
                  <b className="amt">{money(p.importe, p.divisa)}</b>
                  <ChevronRight className="sf-chev" {...I} />
                </a>
              </li>
            ))}
          </ul>
        </>
      ) : null}
      <FilaEnlace Icono={CalendarDays} a={{ url: "/pagos" }}>
        {noAlcanza ? ts.cRevisar : ts.cSeeAll}
      </FilaEnlace>
    </>
  );
}

function SinPagos({ s, mejoras }: { s: Salud; mejoras: LecturaMejoras }) {
  const saldo = money(s.hoja.compromisos.saldo, s.divisa);
  const cobros = mejoras.d?.repetidos ?? [];
  return (
    <>
      <p className="sf-texto">
        <ConMontos texto={s.solo_gastos ? ts.cEmptyLeadSinDinero : ts.cEmptyLead(saldo)} montos={[saldo]} />
      </p>
      {!mejoras.d ? (
        <Esperando l={mejoras} />
      ) : cobros.length > 0 ? (
        <FilaConsejo Icono={Repeat} etiqueta={ts.cobrosTitulo} enlace={ts.cobrosBoton} a={{ url: "/pagos" }}>
          {(cobros.length === 1 ? ts.cobrosUno : ts.cobrosVarios)(enLista(cobros.slice(0, COBROS)))}
        </FilaConsejo>
      ) : null}
      <a className="btn-p sf-accion" {...deEnlace({ url: "/pagos" })}>
        <Plus {...I} />
        {ts.agregarPago}
      </a>
    </>
  );
}

/** «diciembre», el mes de ese día, para «Ya pagaste todo lo planificado de diciembre»; `mas`, tantos meses después. */
function mesDe(d: string, mas = 0): string {
  const [a, m] = d.split("-").map(Number);
  return mesEnFrase(new Date(a!, m! - 1 + mas, 1));
}
