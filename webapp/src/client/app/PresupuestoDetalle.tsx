/**
 * El detalle de un presupuesto (lote 9 de la auditoría del 16-dic-2026), como `BudgetDetailView` y `BudgetChartsView` de la
 * app: lo que queda, «Gastado S/ X de S/ Y», la barra, el porcentaje y los días, el cupo del día, el desglose por
 * subcategoría con sus registros, el gasto acumulado, el historial de 6 períodos y qué cuenta en el presupuesto. Los
 * períodos anteriores se eligen con ‹ ›, como en la app.
 *
 * Rediseño del 28-dic-2026 (pieza 7): en escritorio ancho va al costado de la lista (`lado`) y, más angosto, en su hoja. Lo
 * que pasa del límite va en rosa y el ámbar queda para «En el límite» y «Llegaste al límite», como en la app; nunca en rojo. En el período de hoy, la Gota avisa si el presupuesto está cerca del límite o se
 * pasó; «Dejar así» calla ese aviso hasta el período siguiente, en este navegador.
 *
 * El límite puede salir de una regla («Según lo que ganas» / «Según lo que gastas»): el resumen dice cuál y por qué cambió, y
 * el formulario la pone, la cambia o la quita. Con un monto fijo lejos de lo que gastas, `Propuesta` ofrece otro.
 *
 * Se abre en `/presupuestos/<id>`: Atrás lo cierra. El período no va en la dirección. Las reglas, en
 * `worker/lecturas/presupuestos.ts`.
 *
 * Escritura directa, parte 5: «Editar» abre la hoja del presupuesto (`HojaFormPresupuesto`, también la de «Nuevo
 * presupuesto» de la lista) y «Borrar» lo borra con un segundo toque; directo en la nube.
 */
import "./presupuestos.css";
import { Fragment, useEffect, useId, useRef, useState } from "react";
import { ChevronLeft, ChevronRight, Pencil, Star, X } from "lucide-react";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { tCuentas } from "../i18n/areas/cuentas";
import { locale, localeNumeros, texts } from "../i18n";
import { tPresupuestos as tb } from "../i18n/areas/presupuestos";
import { tCompartido as tco } from "../i18n/areas/compartido";
import { tMiMes } from "../i18n/areas/mi-mes";
import { fechasDelCiclo } from "./MiMes";
import { tLimite as tl } from "../i18n/areas/presupuestos-limite";
import type { DetalleDePresupuesto, PeriodoDelHistorial, PresupuestoDeLaLista } from "../../worker/lecturas/presupuestos";
import { borrarPlanificacion, getJson, guardarPresupuesto, leerEditable, olvidarCacheIA, type DatosPresupuesto, type Necesidad, type PresupuestoEditable, type ReglaPresupuesto } from "./api";
import { BotonBorrar, Campo, Campos, Interruptor, numeroDe, Segmentos, SelectorMultiple, textoDeFallo, useOpciones } from "./formulario";
import { simboloPorNombre, useCategorias } from "./categorias";
import { money, moneyCompleto, named } from "./format";
import { Hoja } from "./Hoja";
import { GotaDice } from "./mascota/GotaDice";
import { Monto } from "./Monto";
import { limiteAlGuardar, LimiteDelPlan, useLimite } from "./PlanGratis/LimiteDelPlan";
import { CandadoProIPhone } from "./CandadoProIPhone/CandadoProIPhone";
import { LIMITE_PRESUPUESTOS } from "./planGratis";
import { NoCargo, ultimoPedido } from "./Shell";

const t = texts();

/** Hasta dónde llega ‹ ›: los mismos topes que `DESPLAZAMIENTO_MIN` / `MAX` del servidor (una prueba lo vigila). Se copian
 * para no meter el núcleo en el código del navegador, que solo importa tipos del worker. */
export const DESPLAZAMIENTO_MIN = -60;
export const DESPLAZAMIENTO_MAX = 12;

type Respuesta = { presupuesto: DetalleDePresupuesto | null; incompleto: boolean; avisos: string[] };

const utc = (dia: string) => {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  return new Date(Date.UTC(y, m - 1, d));
};
const fmt = (dia: string, o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), { ...o, timeZone: "UTC" }).format(utc(dia));

function pct(v: number): string {
  return `${new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 0 }).format(v)} %`;
}

/**
 * «Cerrado», «Aún no empieza» o los días que quedan contando hoy («1 día» el último), con el `hoy` que manda el servidor en la zona guardada de la
 * persona: nunca con el reloj del navegador (`BudgetPeriodInterval.summaryDaysRemaining` en la app).
 */
export function etiquetaDias(periodo: { desde: string; hasta: string }, hoy: string, dias: number): string {
  if (periodo.hasta < hoy) return t.pre.cerrado;
  if (periodo.desde > hoy) return tb.aunNoEmpieza;
  return t.pre.dias(dias);
}

/** El nombre de un ciclo de «Mi mes»: sus fechas, con el año si no es de ahora ni vecino (`BudgetPeriodTitleLogic.payCycleTitle`). */
export function nombreDelCiclo(periodo: { desde: string; hasta: string }, n: number, hoy: string): string {
  return n >= -1 && n <= 1 ? fechasDelCiclo(periodo) : rango(periodo, hoy);
}

/** El nombre del período: «Este mes», «Mes pasado»… cerca de hoy; si no, «octubre de 2026», «13 – 19 oct» o «2026». */
export function nombreDelPeriodo(tipo: DetalleDePresupuesto["tipo_periodo"], periodo: { desde: string; hasta: string }, n: number, hoy: string): string {
  const cerca: Record<string, [string, string, string]> = {
    semanal: [tb.semanaPasada, tb.estaSemana, tb.proximaSemana],
    mensual: [tb.mesPasado, tb.esteMes, tb.proximoMes],
    anual: [tb.anioPasado, tb.esteAnio, tb.proximoAnio],
  };
  if (tipo !== "unico" && n >= -1 && n <= 1) return cerca[tipo]![n + 1]!;
  if (tipo === "mensual") return fmt(periodo.desde, { month: "long", year: "numeric" });
  if (tipo === "anual") return periodo.desde.slice(0, 4);
  return rango(periodo, hoy);
}

function rango(periodo: { desde: string; hasta: string }, hoy: string): string {
  const otroAnio = periodo.desde.slice(0, 4) !== hoy.slice(0, 4) || periodo.hasta.slice(0, 4) !== hoy.slice(0, 4);
  const o: Intl.DateTimeFormatOptions = { day: "numeric", month: "short", ...(otroAnio ? { year: "numeric" } : {}) };
  return `${fmt(periodo.desde, o)} – ${fmt(periodo.hasta, o)}`;
}

/** La línea del cupo del día, como `L10n.DailyAllowance.guide`. */
function textoDelCupo(c: NonNullable<DetalleDePresupuesto["cupo"]>, divisa: string): string {
  const m = (v: number) => money(v, divisa);
  const conHoy = c.gastado_hoy > 0;
  const frases = [
    c.dias <= 1
      ? conHoy
        ? tb.cupoUltimoDiaDesdeHoy(m(c.al_empezar_el_dia))
        : tb.cupoUltimoDia(m(c.al_empezar_el_dia))
      : conHoy
        ? tb.cupoPlanDesdeHoy(t.pre.dias(c.dias), m(c.al_empezar_el_dia), m(c.por_dia))
        : tb.cupoPlan(t.pre.dias(c.dias), m(c.al_empezar_el_dia), m(c.por_dia)),
  ];
  if (conHoy) frases.push(c.por_encima > 0 ? tb.hoyLlevasEncima(m(c.gastado_hoy), m(c.por_encima)) : tb.hoyLlevas(m(c.gastado_hoy)));
  return frases.join(" ");
}

/**
 * Lo que queda entre todos los presupuestos, para la cifra de arriba. Solo si se pueden sumar: dos o más activos con límite,
 * de la misma divisa y el mismo período, y ninguno que cuente todos los gastos (contaría dos veces los de los demás).
 */
export function totalDePresupuestos(lista: readonly PresupuestoDeLaLista[]): { gastado: number; limite: number; restante: number; aproximado: boolean; de: PresupuestoDeLaLista } | null {
  const con = lista.filter((p) => p.activo && p.limite > 0);
  const de = con[0];
  if (!de || con.length < 2) return null;
  const suman = con.every((p) => p.divisa === de.divisa && p.periodo.desde === de.periodo.desde && p.periodo.hasta === de.periodo.hasta && p.filtros.subcategorias > 0);
  if (!suman) return null;
  const suma = (f: (p: PresupuestoDeLaLista) => number) => Math.round(con.reduce((a, p) => a + f(p), 0) * 100) / 100;
  const gastado = suma((p) => p.gastado);
  const limite = suma((p) => p.limite);
  return { gastado, limite, restante: Math.round((limite - gastado) * 100) / 100, aproximado: con.some((p) => p.aproximado), de };
}

/** La palabra de un estado que avisa, o `null` si va bien (`BudgetStatusLabel`). */
export function palabraDelEstado(estado: DetalleDePresupuesto["estado"]): string | null {
  if (estado === "en_riesgo") return t.pre.enElLimite;
  if (estado === "al_limite") return tl.llegaste;
  return estado === "excedido" ? t.pre.tePasasteEstado : null;
}

/** El rótulo de la cifra. En un período cerrado lo que no gastaste ya no «queda»: sobró (`BudgetRemainingLogic.figureLabel`). */
export function rotuloDeLaCifra(d: Pick<DetalleDePresupuesto, "restante" | "periodo" | "hoy">): string {
  if (d.restante < 0) return t.pre.tePasastePor;
  return d.periodo.hasta < d.hoy ? tl.teSobro : t.pre.teQuedan;
}

type ConRegla = Pick<DetalleDePresupuesto, "regla" | "limite_regla" | "limite_escrito" | "divisa">;

/** Lo que la fila y el detalle dicen de su regla (`LimiteReglaNota`): cuál es, o por qué aún usa el monto escrito. */
export function lineaDeLaRegla(p: ConRegla): string | null {
  if (!p.regla || !p.limite_regla) return null;
  const nota = p.limite_regla.notas[0]?.tipo;
  if (nota === "sin_ingresos") return tl.ingresosSinDatos(money(p.limite_escrito, p.divisa));
  if (nota === "sin_historia") return tl.gastoSinDatos(money(p.limite_escrito, p.divisa));
  if (p.regla.tipo === "segun_ingresos") return tl.etiquetaIngresos(porcentajeDeRegla(p.regla.porcentaje ?? 0));
  return nota === "provisional" ? tl.etiquetaGastoProvisional : tl.etiquetaGasto;
}

/** «Sueldo no llegó el día 28: el límite bajó S/ 960.00.», o `null`. */
export function avisoDeIngreso(p: ConRegla): string | null {
  for (const n of p.limite_regla?.notas ?? []) {
    if (n.tipo !== "ingreso_no_llego") continue;
    const bajada = money(n.bajada, p.divisa);
    return n.nombre ? tl.noLlego(named(n.nombre), n.dia, bajada) : tl.noLlegoSinNombre(money(n.monto, p.divisa), n.dia, bajada);
  }
  return null;
}

const porcentajeDeRegla = (v: number) => `${new Intl.NumberFormat(locale(), { maximumFractionDigits: 1 }).format(v)} %`;

/** El límite con su «≈» si salió de una tasa aproximada. */
export const limiteEscrito = (p: ConRegla & { limite: number }) => `${p.limite_regla?.aproximado ? "≈ " : ""}${money(p.limite, p.divisa)}`;

/** Los dos tramos de la barra, en % del ancho: lo gastado hasta el límite y, si se pasó, lo de más. */
export function tramosDeBarra(porcentaje: number | null): { hasta: number; extra: number } {
  const p = Math.max(0, porcentaje ?? 0);
  if (p <= 100) return { hasta: p, extra: 0 };
  const hasta = 10_000 / p;
  return { hasta, extra: 100 - hasta };
}

/** La barra: índigo; ámbar desde el 80 % y justo en el límite; pasado, índigo hasta el límite y rosa lo que se fue de más. */
export function BarraPresupuesto({ p }: { p: { nombre: string; porcentaje: number | null; estado: string } }) {
  const { hasta, extra } = tramosDeBarra(p.porcentaje);
  return (
    <span
      className={`pre-barra${p.estado === "en_riesgo" || p.estado === "al_limite" ? " cerca" : ""}`}
      role="meter"
      aria-label={named(p.nombre)}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={Math.min(100, Math.round(p.porcentaje ?? 0))}
      aria-valuetext={t.pre.gastado(pct(p.porcentaje ?? 0))}
    >
      <i style={{ width: `${hasta}%` }} />
      {extra > 0 ? <i className="extra" style={{ width: `${extra}%` }} /> : null}
    </span>
  );
}

/** El color de una línea o una barra según su estado: índigo, ámbar en el límite y rosa si te pasaste. */
export function colorDelEstado(estado: DetalleDePresupuesto["estado"]): string {
  if (estado === "excedido") return "var(--pink)";
  return estado === "en_riesgo" || estado === "al_limite" ? "var(--amb)" : "var(--fill)";
}

const NECESIDADES: Record<string, string> = { esencial: tb.esencial, prioritaria: tb.prioritaria, opcional: tb.opcional, sin_clasificacion: tb.sinClasificacion };

// ─── Las gráficas ─────────────────────────────────────────────────────────────────────────────────────────────

const ANCHO = 600;
const ALTO = 200;

/** El gasto acumulado día a día, con el límite en discontinua (`dailySpendingChartContent`). */
function LineaAcumulada({ d }: { d: DetalleDePresupuesto }) {
  const total = Math.max(1, Math.round((utc(d.periodo.hasta).getTime() - utc(d.periodo.desde).getTime()) / 86_400_000) + 1);
  const max = Math.max(d.limite, ...d.acumulado.map((p) => p.importe), 1) * 1.08;
  const x = (dia: string) => ((utc(dia).getTime() - utc(d.periodo.desde).getTime()) / 86_400_000 / Math.max(1, total - 1)) * ANCHO;
  const y = (v: number) => ALTO - (v / max) * ALTO;
  const puntos = d.acumulado.map((p) => `${x(p.dia).toFixed(1)},${y(p.importe).toFixed(1)}`);
  const linea = puntos.length > 0 ? `M${puntos.join(" L")}` : "";
  const ultimo = d.acumulado[d.acumulado.length - 1];
  const color = colorDelEstado(d.estado);
  return (
    <figure className="bdet-fig">
      <div className="bdet-plot">
        <svg viewBox={`0 0 ${ANCHO} ${ALTO}`} preserveAspectRatio="none" aria-hidden="true" focusable="false">
          {ultimo ? <path className="bdet-area" d={`${linea} L${x(ultimo.dia).toFixed(1)},${ALTO} L0,${ALTO} Z`} style={{ fill: color }} /> : null}
          {d.limite > 0 ? <line className="bdet-lim" x1={0} x2={ANCHO} y1={y(d.limite)} y2={y(d.limite)} /> : null}
          <path className="bdet-linea" d={linea} style={{ stroke: color }} />
        </svg>
        {d.limite > 0 ? (
          <span className="bdet-lim-t" style={{ top: `${(y(d.limite) / ALTO) * 100}%` }} aria-hidden="true">
            {tb.limiteA11y(money(d.limite, d.divisa))}
          </span>
        ) : null}
      </div>
      <p className="bdet-ejes" aria-hidden="true">
        <span>{fmt(d.periodo.desde, { day: "numeric", month: "short" })}</span>
        <span>{fmt(d.periodo.hasta, { day: "numeric", month: "short" })}</span>
      </p>
      <table className="solo-lectores">
        <caption>{tb.gastoDelPeriodo}</caption>
        <thead>
          <tr>
            <th scope="col">{tb.dia}</th>
            <th scope="col">{tb.acumulado}</th>
          </tr>
        </thead>
        <tbody>
          {d.acumulado
            .filter((p, i, a) => i === a.length - 1 || p.importe !== a[i + 1]!.importe)
            .map((p) => (
              <tr key={p.dia}>
                <th scope="row">{fmt(p.dia, { day: "numeric", month: "long", year: "numeric" })}</th>
                <td>{money(p.importe, d.divisa)}</td>
              </tr>
            ))}
        </tbody>
      </table>
    </figure>
  );
}

/** «1.5K», «12K», «850»: la cifra corta de cada barra (`BudgetChartsView.shortK`). */
export function corta(v: number): string {
  const a = Math.abs(v);
  if (a < 1000) return String(Math.round(a));
  const k = a / 1000;
  if (k >= 10) return `${Math.round(k)}K`;
  return `${k.toFixed(1).replace(/\.0$/, "")}K`;
}

function Historial({ d, onElegir }: { d: DetalleDePresupuesto; onElegir: (n: number) => void }) {
  const max = Math.max(d.limite, ...d.historial.flatMap((h) => [h.gastado, h.limite]), 1) * 1.1;
  // Con una regla cada mes tiene su límite: su raya va en su barra. Con un monto fijo, una sola raya de lado a lado.
  const unSoloLimite = d.historial.every((h) => h.limite === d.limite);
  const nombre = (h: PeriodoDelHistorial) => (d.por_cobro ? nombreDelCiclo(h, h.desplazamiento, d.hoy) : nombreDelPeriodo(d.tipo_periodo, h, h.desplazamiento, d.hoy));
  const corto = (h: PeriodoDelHistorial) =>
    d.tipo_periodo === "mensual" && !d.por_cobro ? fmt(h.desde, { month: "short" }) : d.tipo_periodo === "anual" ? h.desde.slice(0, 4) : fmt(h.desde, { day: "numeric", month: "short" });
  return (
    <figure className="bdet-fig">
      <div className="bdet-barras" aria-hidden="true">
        {d.limite > 0 && unSoloLimite ? <i className="bdet-barras-lim" style={{ bottom: `${(d.limite / max) * 100}%` }} /> : null}
        {d.historial.map((h) => {
          const alto = Math.max(1, (h.gastado / max) * 100);
          return (
            <button
              key={h.desplazamiento}
              type="button"
              tabIndex={-1}
              className={`bdet-barra${h.desplazamiento === d.desplazamiento ? " sel" : ""}`}
              onClick={() => onElegir(h.desplazamiento)}
            >
              <i style={{ height: `${alto}%`, background: colorDelEstado(h.estado) }} />
              {h.limite > 0 && !unSoloLimite ? <span className="bdet-barra-lim" style={{ bottom: `${(h.limite / max) * 100}%` }} /> : null}
              <span className="bdet-barra-v" style={{ bottom: `${alto}%` }}>
                {corta(h.gastado)}
              </span>
            </button>
          );
        })}
      </div>
      <div className="bdet-barras-t" aria-hidden="true">
        {d.historial.map((h) => (
          <span key={h.desplazamiento} className={h.desplazamiento === d.desplazamiento ? "sel" : ""}>
            {corto(h)}
          </span>
        ))}
      </div>
      <table className="solo-lectores">
        <caption>{tb.historial}</caption>
        <thead>
          <tr>
            <th scope="col">{tb.periodoCol}</th>
            <th scope="col">{tb.gastado}</th>
            <th scope="col">{tb.limite}</th>
          </tr>
        </thead>
        <tbody>
          {d.historial.map((h) => (
            <tr key={h.desplazamiento}>
              <th scope="row">{nombre(h)}</th>
              <td>{money(h.gastado, d.divisa)}</td>
              <td>{money(h.limite, d.divisa)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </figure>
  );
}

// ─── La hoja ──────────────────────────────────────────────────────────────────────────────────────────────────

function Fila({ k, v }: { k: string; v: React.ReactNode }) {
  return (
    <div className="det-row">
      <span>{k}</span>
      <span>{v}</span>
    </div>
  );
}

export function PresupuestoDetalle({ id, porCobro, lado, refresco, onClose, alCambiar }: {
  id: string;
  /** Los mensuales, por «Mi mes»: el mismo mes que la lista. */
  porCobro?: boolean;
  /** Al costado de la lista, sin hoja ni ✕. */
  lado?: boolean;
  /** Cambia cuando la lista se vuelve a pedir por algo que se guardó fuera de aquí. */
  refresco?: number;
  onClose: () => void;
  alCambiar?: (mensaje: string, borrado?: boolean) => void;
}) {
  /** Abierto el formulario; con un número, ese límite llega escrito. */
  const [editando, setEditando] = useState<boolean | number>(false);
  const [aviso, setAviso] = useState<string | null>(null);
  const [n, setN] = useState(0);
  const [data, setData] = useState<Respuesta | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [sub, setSub] = useState<string | null | undefined>(undefined);
  const [pedir] = useState(ultimoPedido);
  const cats = useCategorias();

  useEffect(() => {
    setError(false);
    return pedir(
      getJson<Respuesta>(`/api/presupuestos/detalle?id=${encodeURIComponent(id)}&desplazamiento=${n}${porCobro ? "&mensual=cobro" : ""}`),
      (r) => {
        setData(r);
        setSub(undefined);
      },
      () => setError(true),
    );
  }, [id, porCobro, n, intento, refresco, pedir]);

  const d = data?.presupuesto ?? null;
  // Mientras llega el período nuevo se queda el anterior, atenuado: así el selector no salta.
  const cargando = !!d && d.desplazamiento !== n && d.movible;
  const titulo = d ? named(d.nombre) : tb.detalles;
  const contenido = (
    <>
      <div className="det-h">
        <h2>
          {d ? named(d.nombre) : "\u00a0"}
          {d?.favorito ? <Star className="bdet-fav" aria-label={tb.favorito} role="img" focusable={false} /> : null}
        </h2>
        <span className="det-ib">
          {d ? (
            <button className="ib cerrar" type="button" onClick={() => setEditando(true)} aria-label={tcf.editar} title={tcf.editar}>
              <Pencil aria-hidden={true} focusable={false} />
            </button>
          ) : null}
          {lado ? null : (
            <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
              <X aria-hidden={true} focusable={false} />
            </button>
          )}
        </span>
      </div>
      {error && !data ? <NoCargo onRetry={() => setIntento((x) => x + 1)} /> : null}
      {!data && !error ? (
        <div aria-busy="true">
          <div className="skel" style={{ width: "40%", height: 30, margin: "18px auto" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : null}
      {data && !d ? <p className="empty">{tb.noEncontrado}</p> : null}
      {aviso ? (
        <p className="pl-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {d ? (
        <Cuerpo
          d={d}
          n={n}
          setN={setN}
          cargando={cargando}
          error={error}
          reintentar={() => setIntento((x) => x + 1)}
          sub={sub}
          setSub={setSub}
          cats={cats}
          incompleto={data!.incompleto}
          onEditar={(limite) => setEditando(limite ?? true)}
          onAjustado={(m) => {
            setAviso(m);
            setIntento((x) => x + 1);
            alCambiar?.(m);
          }}
        />
      ) : null}
      {d ? (
        <BorrarPresupuesto
          id={id}
          onBorrado={(m) => {
            alCambiar?.(m, true);
            onClose();
          }}
        />
      ) : null}
      {editando !== false && d ? (
        <HojaFormPresupuesto
          id={id}
          limitePropuesto={typeof editando === "number" ? editando : undefined}
          divisa={d.divisa}
          onCerrar={() => setEditando(false)}
          onGuardado={(_, m) => {
            setEditando(false);
            setAviso(m);
            setIntento((x) => x + 1);
            alCambiar?.(m);
          }}
        />
      ) : null}
    </>
  );
  return lado ? (
    <aside className="reg-det bdet" aria-label={titulo}>
      {contenido}
    </aside>
  ) : (
    <Hoja className="det-sheet bdet" etiqueta={titulo} onClose={onClose}>
      {contenido}
    </Hoja>
  );
}

/** El período en que la persona eligió «Dejar así», por presupuesto. */
const CLAVE_ASI = "yala-web-presupuesto-asi:";

/** El aviso de la Gota: solo en el período de hoy, cerca del límite o pasado. */
function AvisoDeLaGota({ d, onEditar }: { d: DetalleDePresupuesto; onEditar: () => void }) {
  const clave = CLAVE_ASI + d.id;
  const [callado, setCallado] = useState(() => {
    try {
      return localStorage.getItem(clave);
    } catch {
      return null; // Sin almacenamiento, el aviso sale siempre.
    }
  });
  if (d.desplazamiento !== 0 || !d.activo || d.limite <= 0) return null;
  if (d.estado === "en_riesgo" || d.estado === "al_limite") return <GotaDice estado="ayuda">{tb.gota.cerca(named(d.nombre), pct(d.porcentaje ?? 0))}</GotaDice>;
  if (d.estado !== "excedido" || d.restante >= 0 || callado === d.periodo.desde) return null;
  const dejarAsi = () => {
    setCallado(d.periodo.desde);
    try {
      localStorage.setItem(clave, d.periodo.desde);
    } catch {
      // Sin almacenamiento, se calla solo mientras el detalle siga abierto.
    }
  };
  return (
    <GotaDice
      estado="presupuestoPasado"
      acciones={
        <>
          <button className="btn-p" type="button" onClick={onEditar}>
            {tb.gota.ajustar}
          </button>
          <button className="btn-s" type="button" onClick={dejarAsi}>
            {tb.gota.dejarAsi}
          </button>
        </>
      }
    >
      <b>{tb.gota.paso(named(d.nombre), money(-d.restante, d.divisa))}</b> {tb.gota.pregunta}
    </GotaDice>
  );
}

/** El mes en que la persona eligió «Ahora no» ante una propuesta de límite, por presupuesto: no vuelve hasta el siguiente. */
const CLAVE_AHORA_NO = "yala-web-presupuesto-propuesta:";

/**
 * Un límite más cercano a lo que gastas (`SugerenciaPresupuestoTarjeta`). La cifra la calcula el servidor. Con Pro se usa con
 * un toque; sin Pro, «Ajusta el límite a lo real» abre el formulario con el monto escrito, como en la app. Nada cambia sin
 * el toque de la persona. Referencias de Mobbin: Origin (el gasto medio junto al límite) y Cleo (el límite propuesto por lo
 * que sueles gastar).
 */
function Propuesta({ d, onEditar, onAjustado }: { d: DetalleDePresupuesto; onEditar: (limite: number) => void; onAjustado: (mensaje: string) => void }) {
  const clave = CLAVE_AHORA_NO + d.id;
  const mes = d.hoy.slice(0, 7);
  const [pospuesta, setPospuesta] = useState<"antes" | "ahora" | null>(() => {
    try {
      return localStorage.getItem(clave) === mes ? "antes" : null;
    } catch {
      return null; // Sin almacenamiento, se propone cada vez.
    }
  });
  const [pro, setPro] = useState<boolean | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const p = d.propuesta;
  const hay = p !== null && pospuesta === null;
  useEffect(() => {
    if (!hay) return;
    let vivo = true;
    getJson<{ pro: boolean }>("/api/ajustes/plan").then(
      (r) => vivo && setPro(r.pro),
      () => vivo && setPro(false),
    );
    return () => {
      vivo = false;
    };
  }, [hay]);

  if (!p || pospuesta === "antes") return null;
  if (pospuesta === "ahora") {
    const siguiente = new Date(Date.UTC(Number(mes.slice(0, 4)), Number(mes.slice(5, 7)), 1));
    // El mes como va dentro de una frase («enero», «stycznia»), no como título suelto.
    const nombre = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", timeZone: "UTC" }).formatToParts(siguiente).find((x) => x.type === "month")?.value ?? "";
    return (
      <p className="bdet-regla" role="status">
        {tl.pospuesta(nombre)}
      </p>
    );
  }
  if (pro === null) return null;
  const monto = money(p.monto, d.divisa);
  const cuerpo = tl.realCuerpo(`${p.aproximado ? "≈ " : ""}${money(p.gasto_al_mes, d.divisa)}`, money(d.limite, d.divisa));
  if (!pro) {
    return (
      <section className="bdet-propuesta" aria-label={tl.realTitulo}>
        <b>{tl.realTitulo}</b>
        <p>{cuerpo}</p>
        <button className="btn-s" type="button" onClick={() => onEditar(p.monto)}>
          {tl.ajustarA(monto)}
        </button>
      </section>
    );
  }
  const usar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await guardarPresupuesto(d.id, { limite: p.monto });
      // «Presupuestos para ti» se calculó con el límite de antes.
      olvidarCacheIA("presupuestos-sugeridos");
      onAjustado(tl.usada(monto));
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  const ahoraNo = () => {
    setPospuesta("ahora");
    try {
      localStorage.setItem(clave, mes);
    } catch {
      // Sin almacenamiento, se calla solo mientras el detalle siga abierto.
    }
  };
  return (
    <>
      <GotaDice
        estado="propone"
        acciones={
          <>
            <button className="btn-p" type="button" onClick={() => void usar()} disabled={ocupado} aria-busy={ocupado}>
              {tl.usarMonto(monto)}
            </button>
            <button className="btn-s" type="button" onClick={ahoraNo} disabled={ocupado}>
              {tl.ahoraNo}
            </button>
          </>
        }
      >
        <b>{tl.propongo(monto)}</b>
        <br />
        {cuerpo}
      </GotaDice>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </>
  );
}

/** Cuántos registros se ven antes de «Ver todos». */
const REGISTROS_A_LA_VISTA = 6;

function Cuerpo({
  d,
  n,
  setN,
  cargando,
  error,
  reintentar,
  sub,
  setSub,
  cats,
  incompleto,
  onEditar,
  onAjustado,
}: {
  d: DetalleDePresupuesto;
  n: number;
  setN: (n: number) => void;
  cargando: boolean;
  error: boolean;
  reintentar: () => void;
  sub: string | null | undefined;
  setSub: (s: string | null | undefined) => void;
  cats: ReturnType<typeof useCategorias>;
  incompleto: boolean;
  onEditar: (limite?: number) => void;
  onAjustado: (mensaje: string) => void;
}) {
  const [todos, setTodos] = useState(false);
  const over = d.restante < 0;
  const periodo = d.por_cobro ? nombreDelCiclo(d.periodo, d.desplazamiento, d.hoy) : nombreDelPeriodo(d.tipo_periodo, d.periodo, d.desplazamiento, d.hoy);
  const registros = sub === undefined ? d.registros : d.registros.filter((r) => r.subcategoria_id === sub);
  const aLaVista = sub === undefined && !todos ? registros.slice(0, REGISTROS_A_LA_VISTA) : registros;
  const maxSub = Math.max(1, ...d.desglose.map((g) => g.importe));
  const regla = d.regla ? (d.regla.tipo === "segun_ingresos" ? `${tb.reglaIngresos} · ${porcentajeDeRegla(d.regla.porcentaje ?? 0)}` : tb.reglaGasto) : null;
  const linea = lineaDeLaRegla(d);
  const ingreso = avisoDeIngreso(d);
  const palabra = palabraDelEstado(d.estado);
  const necesidades = d.cuenta.naturalezas.map((x) => NECESIDADES[x] ?? x).join(", ");

  return (
    <div className={`bdet-cuerpo${cargando ? " cargando" : ""}`} aria-busy={cargando || undefined}>
      {d.movible ? (
        <div className="bdet-sel" role="group" aria-label={tb.periodo}>
          <button className="ib" type="button" onClick={() => setN(n - 1)} disabled={n <= DESPLAZAMIENTO_MIN} aria-label={tb.periodoAnterior}>
            <ChevronLeft aria-hidden={true} focusable={false} />
          </button>
          <p className="bdet-sel-t" aria-live="polite">
            {periodo}
            <small>{d.por_cobro ? (d.desplazamiento === 0 ? tMiMes.nombre : d.desplazamiento === -1 ? tMiMes.pasado : null) : rango(d.periodo, d.hoy)}</small>
          </p>
          <button className="ib" type="button" onClick={() => setN(n + 1)} disabled={n >= DESPLAZAMIENTO_MAX} aria-label={tb.periodoSiguiente}>
            <ChevronRight aria-hidden={true} focusable={false} />
          </button>
        </div>
      ) : (
        <p className="bdet-sel-t solo">{rango(d.periodo, d.hoy)}</p>
      )}
      {error ? <NoCargo onRetry={reintentar} /> : null}

      <section className="bdet-res" aria-label={periodo}>
        {d.limite > 0 ? (
          <div className={`bdet-queda${over ? " over" : ""}`}>
            <span>{rotuloDeLaCifra(d)}</span>
            <Monto importe={Math.abs(d.restante)} divisa={d.divisa} tam="grande" className="amt" />
          </div>
        ) : (
          <Monto importe={d.gastado} divisa={d.divisa} tam="grande" className="amt" />
        )}
        <p className="bdet-gastado">
          {d.aproximado ? "≈ " : ""}
          {d.limite > 0 ? tb.gastadoDe(money(d.gastado, d.divisa), limiteEscrito(d)) : money(d.gastado, d.divisa)}
        </p>
        {d.limite > 0 ? <BarraPresupuesto p={d} /> : null}
        <p className="bdet-pd">
          {d.limite > 0 ? (
            <span className={over ? "over" : ""}>
              {t.pre.gastado(pct(d.porcentaje ?? 0))}
              {palabra && !over ? <em> · {palabra}</em> : null}
            </span>
          ) : (
            <span />
          )}
          <span>{d.activo ? etiquetaDias(d.periodo, d.hoy, d.dias_restantes) : t.pre.estados.inactivo}</span>
        </p>
        {d.cupo ? <p className="bdet-cupo">{textoDelCupo(d.cupo, d.divisa)}</p> : null}
        {linea ? (
          <p className="bdet-regla">
            {linea}
            {ingreso ? <span>{ingreso}</span> : null}
          </p>
        ) : null}
      </section>
      <AvisoDeLaGota key={d.periodo.desde} d={d} onEditar={() => onEditar()} />
      <Propuesta key={`${d.id}|${d.limite}`} d={d} onEditar={onEditar} onAjustado={onAjustado} />

      <section className="bdet-sec" aria-label={tb.porSubcategoria}>
        <h3>{tb.porSubcategoria}</h3>
        {d.desglose.length === 0 ? (
          <p className="fade small">{tb.sinRegistros}</p>
        ) : (
          <>
            <p className="fade small">{tb.filtrarAyuda}</p>
            <div className="bdet-subs">
              {d.desglose.map((g) => {
                const s = simboloPorNombre(cats, g.nombre ?? "", { sf: g.icono ?? "tag.fill", color: g.color ?? "var(--fill)" });
                const elegida = sub !== undefined && sub === g.id;
                return (
                  <button key={g.id ?? "-"} type="button" className={`bdet-sub${elegida ? " sel" : ""}`} aria-pressed={elegida} onClick={() => setSub(elegida ? undefined : g.id)}>
                    <span className="circ" style={{ background: s.color }} aria-hidden="true">
                      <s.Icono size={16} strokeWidth={2.2} aria-hidden={true} focusable={false} />
                    </span>
                    <span className="bdet-sub-t">
                      <b>{g.nombre ?? tb.sinSubcategoria}</b>
                      {g.categoria ? <small>{g.categoria}</small> : null}
                      <i className="bdet-sub-bar" style={{ width: `${(g.importe / maxSub) * 100}%`, background: s.color }} aria-hidden="true" />
                    </span>
                    <span className="amt">{moneyCompleto(g.importe, d.divisa)}</span>
                  </button>
                );
              })}
            </div>
          </>
        )}
      </section>

      <section className="bdet-sec" aria-label={tb.registros}>
        <h3>
          {tb.registros}
          {sub !== undefined ? (
            <button type="button" className="btn-s" onClick={() => setSub(undefined)}>
              {tb.verTodos}
            </button>
          ) : null}
        </h3>
        {registros.length === 0 ? (
          <p className="fade small">{tb.sinRegistros}</p>
        ) : (
          <div className="det-list">
            {aLaVista.map((r) => (
              <div className="det-row bdet-reg" key={r.id}>
                <span>
                  <b>{r.nota ?? r.subcategoria ?? tb.sinSubcategoria}</b>
                  <small>{[fmt(r.dia, { day: "numeric", month: "short" }), r.nota ? r.subcategoria : null, r.cuenta ? named(r.cuenta) : null].filter(Boolean).join(" · ")}</small>
                </span>
                <span>
                  <span className="amt">{moneyCompleto(-r.importe, d.divisa)}</span>
                  {r.divisa_original !== d.divisa || Math.abs(Math.abs(r.original) - r.importe) > 0.005 ? <small className="amt">{moneyCompleto(r.original, r.divisa_original)}</small> : null}
                </span>
              </div>
            ))}
          </div>
        )}
        {aLaVista.length < registros.length ? (
          <button type="button" className="btn-s bdet-mas" onClick={() => setTodos(true)}>
            {tb.verTodos} · {registros.length}
          </button>
        ) : null}
        {sub === undefined && aLaVista.length === registros.length && d.registros_de_mas > 0 ? <p className="fade small">{tb.deMas(d.registros_de_mas)}</p> : null}
      </section>

      <section className="bdet-sec" aria-label={tb.gastoDelPeriodo}>
        <h3>{tb.gastoDelPeriodo}</h3>
        <p className="fade small">{tb.gastoDelPeriodoAyuda}</p>
        <div className="bdet-card">{d.acumulado.some((p) => p.importe > 0) ? <LineaAcumulada d={d} /> : <p className="empty">{tb.sinDatos}</p>}</div>
      </section>

      {d.historial.length > 0 ? (
        <section className="bdet-sec" aria-label={tb.historial}>
          <h3>{tb.historial}</h3>
          <div className="bdet-card">
            <Historial d={d} onElegir={setN} />
          </div>
        </section>
      ) : null}

      <section className="bdet-sec" aria-label={tb.queCuenta}>
        <h3>{tb.queCuenta}</h3>
        <div className="det-list">
          <Fila k={tb.periodo} v={d.cuenta.fechas ? rango(d.cuenta.fechas, d.hoy) : t.pre.periodos[d.tipo_periodo]} />
          <Fila k={tb.limite} v={regla ?? tb.reglaFija} />
          <Fila k={tb.cuentas} v={d.cuenta.cuentas.length > 0 ? d.cuenta.cuentas.map(named).join(", ") : tb.todasLasCuentas} />
          <Fila k={tb.categorias} v={d.cuenta.categorias.length > 0 ? d.cuenta.categorias.join(", ") : tb.todasLasCategorias} />
          <Fila k={tb.subcategorias} v={d.cuenta.subcategorias.length > 0 ? d.cuenta.subcategorias.join(", ") : tb.todasLasSubcategorias} />
          {d.cuenta.etiquetas.length > 0 ? <Fila k={tb.etiquetas} v={d.cuenta.etiquetas.join(", ")} /> : null}
          {necesidades ? <Fila k={tb.necesidades} v={necesidades} /> : null}
          <Fila k={tb.cuentaGrupos} v={d.cuenta.incluye_compartidos ? tb.si : tb.no} />
          <Fila k={tb.estado} v={palabra ?? t.pre.estados[d.estado] ?? ""} />
        </div>
      </section>

      {d.aproximado ? <p className="note-y">{t.pre.aproximado}</p> : null}
      {incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      <p className="fade small">{t.pre.nota}</p>
    </div>
  );
}

// ─── Crear, editar y borrar un presupuesto (escritura directa, parte 5) ─────────────────────────────────────────

const MONEDAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD);
const tf = tb.form;
const tcf = tCuentas.form;
const NATURALEZAS: readonly Necesidad[] = ["esencial", "prioritaria", "opcional", "sin_clasificacion"];
type Periodo = NonNullable<DatosPresupuesto["periodo"]>;

/** El porcentaje con que empieza «según lo que ganas» en la app (`BudgetEditorView.limitRulePercentText`). */
const PORCENTAJE_INICIAL = "20";

export interface BorradorP {
  nombre: string;
  limite: string;
  divisa: string;
  periodo: Periodo;
  desde: string;
  hasta: string;
  cuentas: string[];
  subcategorias: string[];
  etiquetas: string[];
  naturalezas: Necesidad[];
  regla: ReglaPresupuesto;
  porcentaje: string;
  activo: boolean;
  conGrupos: boolean;
}

function borradorDeP(p: PresupuestoEditable | null, divisa: string): BorradorP {
  if (!p) return { nombre: "", limite: "", divisa, periodo: "monthly", desde: "", hasta: "", cuentas: [], subcategorias: [], etiquetas: [], naturalezas: [], regla: "fijo", porcentaje: PORCENTAJE_INICIAL, activo: true, conGrupos: true };
  return {
    nombre: p.nombre,
    limite: String(p.limite),
    divisa: p.divisa,
    periodo: (["weekly", "monthly", "yearly", "unique"] as const).includes(p.periodo as Periodo) ? (p.periodo as Periodo) : "monthly",
    desde: p.desde ?? "",
    hasta: p.hasta ?? "",
    cuentas: p.cuentas,
    subcategorias: p.subcategorias,
    etiquetas: p.etiquetas,
    naturalezas: p.naturalezas as Necesidad[],
    regla: p.regla,
    porcentaje: p.porcentaje ? String(p.porcentaje) : PORCENTAJE_INICIAL,
    activo: p.activo,
    conGrupos: p.con_grupos,
  };
}

const mismaLista = (a: readonly string[], b: readonly string[]) => a.length === b.length && [...a].sort().join() === [...b].sort().join();

/** Del formulario a lo que se manda: al crear, todo; al editar, solo lo que cambió. */
export function datosDePresupuesto(b: BorradorP, antes: BorradorP | null): DatosPresupuesto | "limite" | "porcentaje" | "desde" | "hasta" {
  const limite = numeroDe(b.limite);
  if (limite === null || limite <= 0) return "limite";
  // Solo un mensual sigue una regla: con otro período ni se pide ni se manda (el servidor la quita).
  const regla: ReglaPresupuesto = b.periodo === "monthly" ? b.regla : "fijo";
  const porcentaje = regla === "segun_ingresos" ? numeroDe(b.porcentaje) : null;
  if (regla === "segun_ingresos" && (porcentaje === null || porcentaje < 1 || porcentaje > 100)) return "porcentaje";
  if (b.periodo === "unique") {
    if (!b.desde) return "desde";
    if (!b.hasta || b.hasta < b.desde) return "hasta";
  }
  const todo: DatosPresupuesto = {
    nombre: b.nombre.trim(),
    limite,
    divisa: b.divisa,
    periodo: b.periodo,
    ...(b.periodo === "unique" ? { desde: b.desde, hasta: b.hasta } : {}),
    cuentas: b.cuentas,
    subcategorias: b.subcategorias,
    etiquetas: b.etiquetas,
    naturalezas: b.naturalezas,
    ...(regla !== "fijo" ? { regla } : {}),
    ...(porcentaje !== null ? { porcentaje } : {}),
    activo: b.activo,
    con_grupos: b.conGrupos,
  };
  if (!antes) return todo;
  const out: DatosPresupuesto = {};
  if (todo.nombre !== antes.nombre) out.nombre = todo.nombre;
  if (limite !== numeroDe(antes.limite)) out.limite = limite;
  if (b.divisa !== antes.divisa) out.divisa = b.divisa;
  if (b.periodo !== antes.periodo || (b.periodo === "unique" && (b.desde !== antes.desde || b.hasta !== antes.hasta))) {
    out.periodo = b.periodo;
    if (b.periodo === "unique") Object.assign(out, { desde: b.desde, hasta: b.hasta });
  }
  if (!mismaLista(b.cuentas, antes.cuentas)) out.cuentas = b.cuentas;
  if (!mismaLista(b.subcategorias, antes.subcategorias)) out.subcategorias = b.subcategorias;
  if (!mismaLista(b.etiquetas, antes.etiquetas)) out.etiquetas = b.etiquetas;
  if (!mismaLista(b.naturalezas, antes.naturalezas)) out.naturalezas = b.naturalezas;
  if (b.periodo === "monthly" && regla !== antes.regla) out.regla = regla;
  if (porcentaje !== null && (out.regla || porcentaje !== numeroDe(antes.porcentaje))) out.porcentaje = porcentaje;
  if (b.activo !== antes.activo) out.activo = b.activo;
  if (b.conGrupos !== antes.conGrupos) out.con_grupos = b.conGrupos;
  return out;
}

/**
 * La hoja para crear (`id` null) o editar un presupuesto. Al editar, primero lee lo editable. Referencias de Mobbin:
 * «Set Budget» de Bonsai (monto con su moneda, período y fechas opcionales) y los filtros en cápsulas de Contra. Para cómo se
 * fija el límite: «Add Planned Expense» de Quicken (una opción de varias, arriba del monto) y el control de Mercury con su
 * explicación debajo.
 */
export function HojaFormPresupuesto({ id, divisa, inicial, limitePropuesto, onCerrar, onGuardado }: { id: string | null; divisa: string; /** Al crear, lo que llega escrito. */ inicial?: Partial<BorradorP>; /** Al editar, el límite que llega escrito. */ limitePropuesto?: number; onCerrar: () => void; onGuardado: (id: string, mensaje: string) => void }) {
  const [estado, setEstado] = useState<"cargando" | "error" | "listo">(id ? "cargando" : "listo");
  const [b, setB] = useState<BorradorP>(() => ({ ...borradorDeP(null, divisa), ...inicial }));
  const [antes, setAntes] = useState<BorradorP | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const nombreRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const uid = useId();
  /** Al crear: con el plan gratis lleno, el candado ocupa el sitio del formulario. Al editar (activar), va debajo del error. */
  const alCrear = useLimite("presupuestos", id === null);
  const [frenado, setFrenado] = useState(false);
  const limite = frenado && id === null ? LIMITE_PRESUPUESTOS : alCrear;

  useEffect(() => {
    if (!id) return;
    let vivo = true;
    leerEditable<{ presupuesto: PresupuestoEditable | null }>("presupuesto", id).then(
      (r) => {
        if (!vivo) return;
        if (!r.presupuesto) return setEstado("error");
        const x = borradorDeP(r.presupuesto, divisa);
        setB(limitePropuesto === undefined ? x : { ...x, limite: String(limitePropuesto) });
        setAntes(x);
        setEstado("listo");
      },
      () => vivo && setEstado("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id, divisa, limitePropuesto]);

  const poner = <K extends keyof BorradorP>(k: K, v: BorradorP[K]) => setB((x) => ({ ...x, [k]: v }));
  const o = opciones && opciones !== "error" ? opciones : null;
  const cuentas = (o?.cuentas ?? []).filter((c) => !c.archivada || b.cuentas.includes(c.id));
  const gastos = (o?.categorias ?? []).filter((c) => !c.es_ingreso);
  const nombresNat: Record<Necesidad, string> = { esencial: tb.esencial, prioritaria: tb.prioritaria, opcional: tb.opcional, sin_clasificacion: tb.sinClasificacion };

  const enviar = async () => {
    if (ocupado || estado !== "listo") return;
    if (!b.nombre.trim()) {
      setError(tcf.errores.nombre);
      nombreRef.current?.focus();
      return;
    }
    const datos = datosDePresupuesto(b, antes);
    if (typeof datos === "string") return setError(datos === "porcentaje" ? tl.errorPorcentaje : tf.errores[datos]);
    setOcupado(true);
    setError(null);
    setFrenado(false);
    try {
      const r = await guardarPresupuesto(id, datos);
      onGuardado(r.id, r.creada ? tf.creado : tcf.guardada);
    } catch (err) {
      setFrenado(limiteAlGuardar(err) !== null);
      setError(textoDeFallo(err, { nombre: tcf.errores.nombre, limite: tf.errores.limite, porcentaje: tl.errorPorcentaje, divisa: tcf.errores.divisa, desde: tf.errores.desde, hasta: tf.errores.hasta }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={nombreRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{id ? tf.tituloEditar : tf.nuevo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {typeof limite === "number" ? (
        <LimiteDelPlan que="presupuestos" hay={limite} onCerrar={onCerrar} />
      ) : estado === "cargando" || limite === "mirando" ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      ) : estado === "error" ? (
        <p className="empty" role="status">
          {tb.noEncontrado}
        </p>
      ) : (
        <div className="fm-form">
          <Campos>
            <Campo etiqueta={tcf.nombre} htmlFor={`${uid}-n`}>
              <input id={`${uid}-n`} ref={nombreRef} value={b.nombre} maxLength={120} placeholder={tf.nombreEj} autoComplete="off" onChange={(e) => poner("nombre", e.target.value)} />
            </Campo>
            <Campo etiqueta={b.periodo === "monthly" && b.regla !== "fijo" ? tl.montoRespaldo : tb.limite} htmlFor={`${uid}-l`}>
              <input id={`${uid}-l`} inputMode="decimal" value={b.limite} placeholder="0.00" autoComplete="off" onChange={(e) => poner("limite", e.target.value)} />
            </Campo>
            <Campo etiqueta={tcf.moneda} htmlFor={`${uid}-m`}>
              <select id={`${uid}-m`} value={b.divisa} onChange={(e) => poner("divisa", e.target.value)}>
                {MONEDAS.includes(b.divisa) ? null : <option value={b.divisa}>{b.divisa}</option>}
                {MONEDAS.map((x) => (
                  <option key={x} value={x}>
                    {x}
                  </option>
                ))}
              </select>
            </Campo>
          </Campos>
          <Campos>
            <Segmentos
              etiqueta={tb.periodo}
              valor={b.periodo}
              onChange={(v) => poner("periodo", v)}
              opciones={[
                { v: "weekly", texto: tf.semanal },
                { v: "monthly", texto: tf.mensual },
                { v: "yearly", texto: tf.anual },
                { v: "unique", texto: tf.unico },
              ]}
            />
            {b.periodo === "unique" ? (
              <>
                <Campo etiqueta={tf.desde} htmlFor={`${uid}-d`}>
                  <input id={`${uid}-d`} type="date" value={b.desde} onChange={(e) => poner("desde", e.target.value)} />
                </Campo>
                <Campo etiqueta={tf.hasta} htmlFor={`${uid}-h`}>
                  <input id={`${uid}-h`} type="date" value={b.hasta} min={b.desde || undefined} onChange={(e) => poner("hasta", e.target.value)} />
                </Campo>
              </>
            ) : null}
          </Campos>
          {b.periodo === "monthly" ? <SelectorDeRegla b={b} poner={poner} /> : null}
          <Campos titulo={tf.filtros}>
            <SelectorMultiple etiqueta={tb.cuentas} opciones={cuentas} valor={b.cuentas} onChange={(v) => poner("cuentas", v)} vacio={tb.todasLasCuentas} />
            {gastos
              .filter((c) => c.subcategorias.some((s) => !s.oculta || b.subcategorias.includes(s.id)))
              .map((c) => (
                <SelectorMultiple
                  key={c.id}
                  etiqueta={named(c.nombre)}
                  opciones={c.subcategorias.filter((s) => !s.oculta || b.subcategorias.includes(s.id)).map((s) => ({ id: s.id, nombre: named(s.nombre) }))}
                  valor={b.subcategorias.filter((x) => c.subcategorias.some((s) => s.id === x))}
                  onChange={(v) => poner("subcategorias", [...b.subcategorias.filter((x) => !c.subcategorias.some((s) => s.id === x)), ...v])}
                />
              ))}
            <SelectorMultiple etiqueta={tb.etiquetas} opciones={o?.etiquetas ?? []} valor={b.etiquetas} onChange={(v) => poner("etiquetas", v)} />
            <SelectorMultiple
              etiqueta={tb.necesidades}
              opciones={NATURALEZAS.map((n) => ({ id: n, nombre: nombresNat[n] }))}
              valor={b.naturalezas}
              onChange={(v) => poner("naturalezas", v as Necesidad[])}
            />
          </Campos>
          <p className="fm-nota">{opciones === "error" ? t.app.noCargo : tf.filtrosNota}</p>
          <Campos>
            <Interruptor etiqueta={tb.cuentaGrupos} nota={tco.presupuestoNota} valor={b.conGrupos} onChange={(v) => poner("conGrupos", v)} />
            <Interruptor etiqueta={tf.activo} nota={tf.activoNota} valor={b.activo} onChange={(v) => poner("activo", v)} />
          </Campos>
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          {frenado ? <CandadoProIPhone compacto /> : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" onClick={onCerrar}>
              {tcf.cancelar}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
              {ocupado ? tcf.guardando : id ? tcf.guardar : tf.nuevo}
            </button>
          </div>
        </div>
      )}
    </Hoja>
  );
}

/** «¿Cómo se fija el límite?» (`BudgetEditorView.limitRuleSection`): un monto fijo, según lo que ganas o según lo que gastas. */
function SelectorDeRegla({ b, poner }: { b: BorradorP; poner: <K extends keyof BorradorP>(k: K, v: BorradorP[K]) => void }) {
  const uid = useId();
  const monto = money(numeroDe(b.limite) ?? 0, b.divisa);
  const opciones: { v: ReglaPresupuesto; titulo: string; detalle: string }[] = [
    { v: "fijo", titulo: tb.reglaFija, detalle: tl.fijoDetalle(monto) },
    { v: "segun_ingresos", titulo: tb.reglaIngresos, detalle: tl.ingresosDetalle },
    { v: "segun_gasto", titulo: tb.reglaGasto, detalle: tl.gastoDetalle },
  ];
  return (
    <>
      <Campos titulo={tl.comoSeFija}>
        {opciones.map((o) => (
          <Fragment key={o.v}>
            <label className="fm-campo pre-op">
              <input type="radio" name={`${uid}-regla`} value={o.v} checked={b.regla === o.v} onChange={() => poner("regla", o.v)} />
              <span>
                <b>{o.titulo}</b>
                <small>{o.detalle}</small>
              </span>
            </label>
            {o.v === "segun_ingresos" && b.regla === o.v ? (
              <Campo etiqueta={tl.porcentaje} htmlFor={`${uid}-p`}>
                <input id={`${uid}-p`} inputMode="decimal" value={b.porcentaje} autoComplete="off" onChange={(e) => poner("porcentaje", e.target.value)} />
                <span aria-hidden="true">%</span>
              </Campo>
            ) : null}
          </Fragment>
        ))}
      </Campos>
      {b.regla === "fijo" ? null : <p className="fm-nota">{b.regla === "segun_ingresos" ? tl.ingresosPie : `${tl.gastoPie} ${tl.gastoPieProvisional}`}</p>}
    </>
  );
}

/** «Borrar», al final del detalle: pide un segundo toque; hecho, el detalle se cierra. */
function BorrarPresupuesto({ id, onBorrado }: { id: string; onBorrado: (mensaje: string) => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const borrar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await borrarPlanificacion("presupuestos", id);
      onBorrado(tf.borrado);
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  return (
    <>
      <div className="pl-acciones">
        <BotonBorrar texto={tf.borrar} seguro={tf.borrarSeguro} ocupado={ocupado} onBorrar={() => void borrar()} />
      </div>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </>
  );
}
