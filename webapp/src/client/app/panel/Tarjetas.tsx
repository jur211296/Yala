/**
 * Las tarjetas del Panel con período (lote 16 de la auditoría del 16-dic-2026), como las secciones del Panel de la app:
 *
 * - **Tendencias**: lo gastado contra el período anterior (`GraficaGasto.tsx`) o el saldo, en una tarjeta con selector, como en
 *   la app; las entradas y salidas, y el gasto por día de la semana. Cuáles salen y en qué orden, `preferencias.ts`.
 * - **Distribución**: categorías, subcategorías, necesidades y etiquetas; y «Tu gasto del mes» por comercio y por cuenta.
 * - **Planificación**: lo que falta pagar del mes a la vista, con su avance y los cuatro pagos que siguen, y los presupuestos
 *   favoritos.
 * - **Por revisar**: los tres pendientes más recientes de la Bandeja, los mismos datos que ya cargó `Shell.tsx`.
 *
 * Cada cifra es la de la pantalla a la que lleva su tarjeta, porque se pide a la misma lectura con la misma consulta:
 * Tendencias a `/api/estadisticas/tendencias`, Distribución a `/api/estadisticas` (las dos con el período y los filtros del
 * Panel), «Tu gasto del mes» a `/api/panel/gasto-del-mes` (`worker/lecturas/panel.ts`) y Planificación a `/api/pagos/mes` y
 * `/api/presupuestos`. Cada sección pide lo suyo al acercarse a la pantalla, y si una lectura falla solo sus tarjetas dicen
 * «Reintentar»: las demás salen.
 *
 * El período y los filtros del Panel viven en el historial de la pestaña (`guardarEstadoPanel`), como en Estadísticas: Atrás
 * los devuelve y la dirección no lleva nada buscado.
 */
import { Fragment, useEffect, useId, useRef, useState, type ReactNode, type RefObject } from "react";
import { ChevronRight, SlidersHorizontal, X } from "lucide-react";
import { locale, texts } from "../../i18n";
import { tPanel as tp } from "../../i18n/areas/panel";
import { tRegistros as tr } from "../../i18n/areas/registros";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import { tPagos } from "../../i18n/areas/pagos";
import type { FechaDePago, Filtro as FiltroDePagos, MesDePagos } from "../../../worker/lecturas/pagos";
import type { GastoDelMes } from "../../../worker/lecturas/panel";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Periodo } from "../../../worker/lecturas/periodos";
import type { Agrupacion, Tendencias as DatosTendencias, Tramo } from "../../../worker/lecturas/tendencias";
import type { Borrador } from "../../../worker/lecturas/bandeja";
import { empaquetar, getJson, marcar, poner, valores, type Filtros, type OpcionesRegistros, type Presupuesto, type Presupuestos } from "../api";
import { Circulo, importeDe, nombreDeOrigen, simboloDe, textoFalta } from "../BandejaDetalle";
import { useCategorias } from "../categorias";
import { CirculoTrozo, colorTrozo, nombreTrozo, pct } from "../estadisticas/Distribucion";
import { Barras, Lineas, type Serie } from "../estadisticas/Grafica";
import { guardarEstado, repartoDe, type Dimension, type EstadoEst, type Estadisticas, type Trozo } from "../estadisticas/tipos";
import { money, named } from "../format";
import { Hoja } from "../Hoja";
import { Monto, MontoCompleto } from "../Monto";
import { escribirDireccion, nav } from "../navegacion";
import { Avance, conSigno, cuando, freq, rotuloMes } from "../Pagos";
import { textoEstado } from "../PagosCalendario";
import { calendarioDePrefs, prefs, urlDePresupuestos, type WidgetPlanificacion, type WidgetTendencias } from "../preferencias";
import { urlRegistros } from "../Registros";
import { NoCargo } from "../Shell";
import { COLOR_POR_DEFECTO, colorSeguro } from "../simbolos";
import { anteriorEntero, comoCurva } from "./gasto";
import { inicioDeMes } from "./inicioDeMes";
import { GraficaGasto, tituloDelGasto } from "./GraficaGasto";
import "../estadisticas/tendencias.css";
import "./panel.css";

const t = texts();

// ─── El estado del Panel: período y filtros ───────────────────────────────────────────────────────────────────

/** Los filtros del Panel, como la barra de la app: cuenta, necesidad, etiqueta y moneda («Solo …» y «Sin …»). */
export const FILTROS_PANEL = ["cuenta", "necesidad", "etiqueta", "divisa"] as const;

export interface EstadoPanel {
  periodo: Periodo;
  filtros: Filtros;
}

export function guardarEstadoPanel(e: EstadoPanel): string {
  return JSON.stringify({ panel: 1, periodo: escribirPeriodo(e.periodo), filtros: e.filtros });
}

/** Lo contrario. Lo que no sea un estado del Panel (nada guardado, el texto de otra sección) abre con `inicial`. */
export function leerEstadoPanel(guardado: string, inicial: Periodo): EstadoPanel {
  let g: { panel?: unknown; periodo?: unknown; filtros?: unknown } = {};
  try {
    g = (JSON.parse(guardado) ?? {}) as typeof g;
  } catch {
    // No es un estado.
  }
  if (g.panel !== 1) return { periodo: inicial, filtros: {} };
  const f = (typeof g.filtros === "object" && g.filtros !== null ? g.filtros : {}) as Record<string, unknown>;
  let filtros: Filtros = {};
  for (const c of FILTROS_PANEL) for (const k of [c, `no_${c}`] as const) if (typeof f[k] === "string") filtros = poner(filtros, k, (f[k] as string).split(",").filter(Boolean));
  return { periodo: leerPeriodo(typeof g.periodo === "string" ? g.periodo : null) ?? inicial, filtros };
}

export function cuantosFiltrosPanel(f: Filtros): number {
  return FILTROS_PANEL.reduce((n, c) => n + valores(f, c).length + valores(f, `no_${c}`).length, 0);
}

/** Una cuenta que no existe: «Solo» una moneda que ninguna cuenta lleva no deja pasar nada. */
const NINGUNA = "00000000-0000-0000-0000-000000000000";

/**
 * Los filtros tal como los entiende Estadísticas, que no filtra por moneda: «Solo PEN» pasa a «solo las cuentas en PEN»
 * (junto a las cuentas elegidas, las que estén en las dos listas) y «Sin PEN», a «sin las cuentas en PEN». `null` mientras
 * no se sepa la moneda de cada cuenta. Un movimiento en otra moneda dentro de una cuenta en soles cuenta como de esa cuenta.
 */
export function filtrosParaEstadisticas(f: Filtros, cuentas: readonly { id: string; divisa: string | null }[] | null): Filtros | null {
  const [si, no] = [valores(f, "divisa"), valores(f, "no_divisa")];
  let r = poner(poner(f, "divisa", []), "no_divisa", []);
  if (si.length === 0 && no.length === 0) return r;
  if (!cuentas) return null;
  const en = (lista: string[]) => cuentas.filter((c) => c.divisa !== null && lista.includes(c.divisa.toUpperCase())).map((c) => c.id);
  if (si.length > 0) {
    const elegidas = valores(f, "cuenta");
    const deLaMoneda = en(si.map((d) => d.toUpperCase()));
    const quedan = elegidas.length > 0 ? elegidas.filter((id) => deLaMoneda.includes(id)) : deLaMoneda;
    r = poner(r, "cuenta", quedan.length > 0 ? quedan : [NINGUNA]);
  }
  if (no.length > 0) r = poner(r, "no_cuenta", [...new Set([...valores(f, "no_cuenta"), ...en(no.map((d) => d.toUpperCase()))])]);
  return r;
}

/** La consulta de una lectura de Estadísticas: el período y los filtros, como la arma `Estadisticas.tsx`. */
export function consultaDe(periodo: Periodo, filtros: Filtros): string {
  return new URLSearchParams({ periodo: escribirPeriodo(periodo), ...filtros }).toString();
}

/** «Tu gasto del mes» solo atiende a las cuentas, como en la app. */
export function consultaDelGasto(filtros: Filtros): string {
  return new URLSearchParams(Object.fromEntries(Object.entries(filtros).filter(([k]) => k === "cuenta" || k === "no_cuenta"))).toString();
}

// ─── Qué tarjetas y en qué orden: lo de la app ─────────────────────────────────────────────────────────────────

export type TarjetaDistribucion = "categorias" | "subcategorias" | "necesidades" | "gasto" | "etiquetas";

/**
 * Los widgets de Distribución de la app (`WidgetType`), por su valor guardado, y la tarjeta de la web que los enseña: la torta y la lista de una misma cosa son aquí una sola tarjeta.
 */
const WIDGET_A_TARJETA: Record<string, TarjetaDistribucion> = {
  categorias_torta: "categorias",
  categorias_principales: "categorias",
  subcategorias_torta: "subcategorias",
  subcategorias_principales: "subcategorias",
  gastos_por_naturaleza: "necesidades",
  gasto_del_mes: "gasto",
  distribucion_por_etiquetas: "etiquetas",
};
/** El nombre de cada widget (`WidgetType`) y su valor guardado (`rawValue`). */
const NOMBRE_A_VALOR: Record<string, string> = {
  categoriesPie: "categorias_torta",
  topSpending: "categorias_principales",
  subcategoriesPie: "subcategorias_torta",
  topSubcategories: "subcategorias_principales",
  expensesByNeed: "gastos_por_naturaleza",
  gastoDelMes: "gasto_del_mes",
  tagsPie: "distribucion_por_etiquetas",
};
/** El orden de fábrica de la sección en la app (`PanelDefaults.section(.distribucion)`). */
const DE_FABRICA = ["categorias_torta", "subcategorias_torta", "gastos_por_naturaleza", "gasto_del_mes", "categorias_principales", "subcategorias_principales", "distribucion_por_etiquetas"];

/** Las tarjetas de Distribución visibles, en el orden de la app. Sin preferencias guardadas, todas. */
export function tarjetasDeDistribucion(lista: { orden: string[]; ocultos: string[] } | null): TarjetaDistribucion[] {
  if (!lista) return ["categorias", "subcategorias", "necesidades", "gasto", "etiquetas"];
  // Un widget se puede haber guardado por su valor o por su nombre: se compara siempre por su valor.
  const valor = (w: string) => NOMBRE_A_VALOR[w] ?? w;
  const ocultos = new Set(lista.ocultos.map(valor));
  const orden = [...lista.orden.map(valor), ...DE_FABRICA].filter((w) => WIDGET_A_TARJETA[w] && !ocultos.has(w));
  return [...new Set(orden.map((w) => WIDGET_A_TARJETA[w]!))];
}

/**
 * Las tarjetas de Tendencias que ocupan la fila entera: la principal, siempre, y la que se quedaría sola en su fila de dos.
 * `corte`: detrás de cuántas tarjetas va algo a todo el ancho (con una sola columna, la salud y lo pendiente).
 */
export function anchasDeTendencias(tarjetas: readonly WidgetTendencias[], corte = 0): Set<WidgetTendencias> {
  const anchas = new Set<WidgetTendencias>();
  let suelta: WidgetTendencias | null = null;
  const cerrar = () => {
    if (suelta) anchas.add(suelta);
    suelta = null;
  };
  tarjetas.forEach((x, i) => {
    if (i === corte) cerrar();
    if (x === "tendencia_saldo") {
      cerrar();
      anchas.add(x);
    } else suelta = suelta ? null : x;
  });
  cerrar();
  return anchas;
}

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

/** Cerca de la pantalla: a 300 px de entrar ya se pide. Sin `IntersectionObserver`, enseguida. */
function useCerca<T extends Element>(): [RefObject<T | null>, boolean] {
  const ref = useRef<T | null>(null);
  const [cerca, setCerca] = useState(false);
  useEffect(() => {
    if (cerca) return;
    const el = ref.current;
    // Lo que ya está a la vista al montarse se pide sin esperar al observador, que tarda un cuadro en avisar.
    if (!el || typeof IntersectionObserver === "undefined" || el.getBoundingClientRect().top < window.innerHeight + 300) {
      setCerca(true);
      return;
    }
    const io = new IntersectionObserver((es) => {
      if (es.some((e) => e.isIntersecting)) {
        setCerca(true);
        io.disconnect();
      }
    }, { rootMargin: "300px 0px" });
    io.observe(el);
    return () => io.disconnect();
  }, [cerca]);
  return [ref, cerca];
}

interface Lectura<T> {
  d: T | null;
  error: boolean;
  retry: () => void;
}

/** Una lectura que pide `path` cuando deja de ser `null`; si cambia, la vieja ya no se enseña. */
export function useLectura<T>(path: string | null): Lectura<T> {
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

function Esqueleto({ alto = 90 }: { alto?: number }) {
  return (
    <div aria-busy="true">
      <div className="skel" style={{ width: "40%" }} />
      <div className="skel" style={{ height: alto }} />
    </div>
  );
}

/** Un enlace que navega dentro de la web; con ⌘ o clic central abre la dirección en otra pestaña. */
function Enlace({ href, ir, className, children, etiqueta }: { href: string; ir: () => void; className?: string; children: ReactNode; etiqueta?: string }) {
  return (
    <a
      className={className}
      href={href}
      aria-label={etiqueta}
      onClick={(e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        ir();
      }}
    >
      {children}
    </a>
  );
}

/** Una tarjeta: el título y, a la derecha, el enlace a su pantalla. `ancha`: ocupa la fila entera. */
export function Tarjeta({ titulo, sub, a, href, ir, children, ancha, className }: { titulo: string; sub?: string; a: string; href: string; ir: () => void; children: ReactNode; ancha?: boolean; className?: string }) {
  return (
    <section className={["cd pt-card", ancha && "ancha", className].filter(Boolean).join(" ")} aria-label={titulo}>
      <header className="pt-cab">
        <h2 className="pt-t">
          {titulo}
          {sub ? <span className="pt-sub">{sub}</span> : null}
        </h2>
        <Enlace href={href} ir={ir} className="pt-ir" etiqueta={`${titulo}: ${a}`}>
          {a}
          <ChevronRight aria-hidden={true} focusable={false} />
        </Enlace>
      </header>
      {children}
    </section>
  );
}

/** Lo que pinta una tarjeta según cómo va su lectura. */
export function Segun<T>({ l, alto, children }: { l: Lectura<T>; alto?: number; children: (d: T) => ReactNode }) {
  if (l.error) return <NoCargo onRetry={l.retry} />;
  if (!l.d) return <Esqueleto alto={alto} />;
  return <>{children(l.d)}</>;
}

/** Ir a Estadísticas con el período y los filtros del Panel. */
export function aEstadisticas(e: Partial<EstadoEst> & Pick<EstadoEst, "periodo" | "filtros">): { href: string; ir: () => void } {
  const href = escribirDireccion({ sec: "estadisticas" }, "panel");
  return { href, ir: () => nav().ir(href, { texto: guardarEstado({ tab: "resumen", lado: "gasto", dim: "categorias", ...e }) }) };
}

/** Ir a Registros con un período y los filtros (la moneda incluida: Registros sí filtra por ella). */
function aRegistros(periodo: Periodo, filtros: Filtros): { href: string; ir: () => void } {
  const href = urlRegistros({ periodo: escribirPeriodo(periodo), cuenta: valores(filtros, "cuenta").join(",") || undefined });
  return { href, ir: () => nav().ir(href, { texto: empaquetar({ texto: "", filtros }) }) };
}

const fecha = (dia: string) => new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)));
const fmt = (o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), o);

/** Cómo se llama un tramo: entero (la cifra al tocar, la tabla) y corto (el eje). La regla de `Tendencias.tsx`. */
function nombres(x: Tramo, a: Agrupacion, conAnio: boolean): { largo: string; corto: string } {
  const d = fecha(x.desde);
  switch (a) {
    case "dia":
      return { largo: fmt({ weekday: "short", day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) }).format(d), corto: String(d.getDate()) };
    case "semana":
      return { largo: fmt({ day: "numeric", month: "short" }).formatRange(d, fecha(x.hasta)), corto: fmt({ day: "numeric", month: "short" }).format(d) };
    case "mes":
      return { largo: fmt({ month: "long", year: "numeric" }).format(d), corto: fmt({ month: "short", ...(conAnio ? { year: "2-digit" } : {}) }).format(d).replace(".", "") };
    case "anio":
      return { largo: String(d.getFullYear()), corto: String(d.getFullYear()) };
  }
}

/** «ene», en minúscula donde los meses se escriben así (la regla de `mesEnFrase`). */
function mesCorto(dia: string): string {
  const mes = fmt({ month: "short" }).format(fecha(dia)).replace(".", "");
  return /^(es|pt|fr|it|nl|pl)/.test(locale()) ? mes.toLocaleLowerCase(locale()) : mes;
}

/** El nombre de un día de la semana (1 = domingo): el 1-mar-2026 fue domingo. */
const diaSemana = (n: number, estilo: "long" | "short") => fmt({ weekday: estilo }).format(new Date(2026, 2, n));

// ─── Tendencias ────────────────────────────────────────────────────────────────────────────────────────────────

/** `tarjetas`: las visibles, en su orden. `entre`: lo que va detrás de la primera (con una sola columna, la salud y lo pendiente). */
export function SeccionTendencias({ tarjetas, periodo, filtros, filtrosEst, cal, entre }: { tarjetas: readonly WidgetTendencias[]; periodo: Periodo; filtros: Filtros; filtrosEst: Filtros | null; cal: Calendario; entre?: ReactNode }) {
  const [ref, cerca] = useCerca<HTMLElement>();
  const l = useLectura<DatosTendencias>(cerca && filtrosEst ? `/api/estadisticas/tendencias?${consultaDe(periodo, filtrosEst)}` : null);
  const anterior = anteriorEntero(periodo, cal);
  const antes = useLectura<DatosTendencias>(cerca && filtrosEst && anterior && tarjetas.includes("tendencia_saldo") ? `/api/estadisticas/tendencias?${consultaDe(anterior, filtrosEst)}` : null);
  const { soloGastos } = prefs();
  const [vista, setVista] = useState<"gastos" | "saldo">("gastos");
  const enSaldo = vista === "saldo" && !soloGastos;
  const ir = aEstadisticas({ periodo, filtros: filtrosEst ?? filtros, tab: "tendencias" });
  const anchas = anchasDeTendencias(tarjetas, entre ? 1 : 0);
  const vacio = (d: DatosTendencias) => d.total.ingresos === 0 && d.total.gastos === 0;
  const ejes = (d: DatosTendencias) => {
    const conAnio = d.limites.desde.slice(0, 4) !== d.limites.hasta.slice(0, 4);
    return d.total.tramos.map((x) => nombres(x, d.agrupacion, conAnio));
  };
  const tarjeta: Record<WidgetTendencias, () => ReactNode> = {
    tendencia_saldo: () => (
      <Tarjeta titulo={enSaldo ? tt.saldo : tituloDelGasto(periodo, limites(periodo, cal))} a={t.app.estadisticas} {...ir} ancha>
        {soloGastos ? null : (
          <div className="seg pt-seg" role="group" aria-label={tp.tendencias}>
            <button type="button" aria-pressed={!enSaldo} onClick={() => setVista("gastos")}>
              {tr.gastos}
            </button>
            <button type="button" aria-pressed={enSaldo} onClick={() => setVista("saldo")}>
              {tt.saldo}
            </button>
          </div>
        )}
        <Segun l={l} alto={250}>
          {(d) =>
            !enSaldo ? (
              <GraficaGasto d={d} antes={antes.d} periodo={periodo} sinComparar={inicioDeMes(periodo, cal) !== null} />
            ) : (
              <>
                <b className="amt pt-cifra">
                  {d.saldo.aproximado ? "≈ " : ""}
                  <Monto importe={d.saldo.final} divisa={d.divisa} />
                </b>
                {d.saldo.valores.every((v) => v === null) ? (
                  <p className="empty">{tp.sinDatos}</p>
                ) : (
                  <Lineas titulo={tt.saldo} columna={tt.periodo} etiquetas={ejes(comoCurva(d)).map((x) => x.largo)} ejes={ejes(comoCurva(d)).map((x) => x.corto)} series={[{ nombre: tt.saldo, valores: d.saldo.valores, clase: "saldo" }]} formato={(v) => money(v, d.divisa)} alto={200} ajustada />
                )}
              </>
            )
          }
        </Segun>
      </Tarjeta>
    ),
    flujo_efectivo: () => (
      <Tarjeta titulo={soloGastos ? t.est.salidas : tt.entradasYSalidas} a={tp.tendencias} {...ir} ancha={anchas.has("flujo_efectivo")}>
        <Segun l={l}>
          {(d) => {
            const series: Serie[] = [
              ...(soloGastos ? [] : [{ nombre: t.est.entradas, valores: d.total.tramos.map((x) => x.ingresos), clase: "in" }]),
              { nombre: t.est.salidas, valores: d.total.tramos.map((x) => x.gastos), clase: "out" },
            ];
            return (
              <>
                <div className="tnd-totales">
                  {soloGastos ? null : (
                    <span>
                      <i className="pt-ley in" aria-hidden="true" />
                      {t.est.entradas} <b className="amt in">{money(d.total.ingresos, d.divisa)}</b>
                    </span>
                  )}
                  <span>
                    <i className="pt-ley out" aria-hidden="true" />
                    {t.est.salidas} <b className="amt">{money(d.total.gastos, d.divisa)}</b>
                  </span>
                </div>
                {vacio(d) ? <p className="empty">{tp.sinDatos}</p> : <Barras titulo={tt.entradasYSalidas} columna={tt.periodo} etiquetas={ejes(d).map((x) => x.largo)} ejes={ejes(d).map((x) => x.corto)} series={series} formato={(v) => money(v, d.divisa)} alto={120} />}
              </>
            );
          }}
        </Segun>
      </Tarjeta>
    ),
    gasto_por_dia: () => (
      <Tarjeta titulo={tt.semanaTitulo} a={tp.tendencias} {...ir} ancha={anchas.has("gasto_por_dia")}>
        <Segun l={l}>{(d) => <Semana d={d} />}</Segun>
      </Tarjeta>
    ),
  };
  return (
    <section ref={ref} className="pt-sec" aria-label={tp.tendencias}>
      <div className="pt-cards con-principal">
        {tarjetas.map((x, i) => (
          <Fragment key={x}>
            {tarjeta[x]()}
            {i === 0 ? entre : null}
          </Fragment>
        ))}
      </div>
    </section>
  );
}

/** El gasto por día de la semana, como en Estadísticas › Tendencias (`WeekdaySpendingCard`). */
function Semana({ d }: { d: DatosTendencias }) {
  const s = d.semana;
  if (s.espera) {
    return (
      <p className="tnd-espera">
        <b>{tt.esperaTitulo(fmt({ day: "numeric", month: "long" }).format(fecha(s.espera.listo)))}</b>
        <span>{tt.esperaCuerpo(s.espera.semanas)}</span>
      </p>
    );
  }
  if (s.dias.every((x) => x.total === 0)) return <p className="empty">{tp.sinDatos}</p>;
  const top = s.mas_caro;
  const frase =
    top === null ? null : top.tipo === "habitual" ? tt.masCaro[top.dia - 1] : top.tipo === "una" ? tt.masCaroUna(diaSemana(top.dia, "long"), money(top.importe, d.divisa)) : tt.masCaroPocas(diaSemana(top.dia, "long"), money(top.promedio, d.divisa), top.veces);
  const destacado = top ? s.dias.findIndex((x) => x.dia === top.dia) : -1;
  return (
    <>
      <div className="pt-linea">
        <span className="sub">{s.dias_cortos !== null ? tt.semanaCorta(s.dias_cortos) : tt.semanaCifra}</span>
        <b className="amt">
          {s.cifra_aproximada ? "≈ " : ""}
          {money(s.cifra, d.divisa)}
        </b>
      </div>
      <Barras
        titulo={tt.semanaTitulo}
        columna={tt.periodo}
        etiquetas={s.dias.map((x) => diaSemana(x.dia, "long"))}
        ejes={s.dias.map((x) => diaSemana(x.dia, "short").replace(".", ""))}
        series={[{ nombre: tt.promedio, valores: s.dias.map((x) => x.promedio), clase: "out" }]}
        formato={(v) => money(v, d.divisa)}
        destacado={destacado >= 0 ? destacado : null}
        alto={110}
      />
      {frase ? <p className={`tnd-frase${top?.tipo === "habitual" ? "" : " amt-s"}`}>{frase}</p> : null}
    </>
  );
}

// ─── Distribución ──────────────────────────────────────────────────────────────────────────────────────────────

const DIMENSION: Record<Exclude<TarjetaDistribucion, "gasto">, Dimension> = { categorias: "categorias", subcategorias: "subcategorias", necesidades: "necesidades", etiquetas: "etiquetas" };
const TITULO: Record<TarjetaDistribucion, () => string> = { categorias: () => tp.categorias, subcategorias: () => tp.subcategorias, necesidades: () => tp.necesidades, etiquetas: () => tp.etiquetas, gasto: () => tp.gasto.titulo };
const EN_LA_TARJETA = 5;

export function SeccionDistribucion({ periodo, filtros, filtrosEst, tarjetas }: { periodo: Periodo; filtros: Filtros; filtrosEst: Filtros | null; tarjetas: TarjetaDistribucion[] }) {
  const [ref, cerca] = useCerca<HTMLElement>();
  const conReparto = tarjetas.some((x) => x !== "gasto");
  const l = useLectura<Estadisticas>(cerca && conReparto && filtrosEst ? `/api/estadisticas?${consultaDe(periodo, filtrosEst)}` : null);
  const gasto = useLectura<GastoDelMes>(cerca && tarjetas.includes("gasto") && filtrosEst ? `/api/panel/gasto-del-mes?${consultaDelGasto(filtrosEst)}` : null);
  return (
    <section ref={ref} className="pt-sec" aria-label={tp.distribucion}>
      <div className="pt-cards">
        {tarjetas.map((x) =>
          x === "gasto" ? (
            <TarjetaGasto key={x} l={gasto} filtros={filtrosEst ?? filtros} />
          ) : (
            <Tarjeta key={x} titulo={TITULO[x]()} a={tp.distribucion} {...aEstadisticas({ periodo, filtros: filtrosEst ?? filtros, tab: "distribucion", dim: DIMENSION[x] })}>
              <Segun l={l}>{(d) => <Reparto d={d} dim={DIMENSION[x]} />}</Segun>
            </Tarjeta>
          ),
        )}
      </div>
    </section>
  );
}

/** Los primeros de un reparto del gasto, con su barra: la misma lista que Estadísticas › Distribución. */
function Reparto({ d, dim }: { d: Estadisticas; dim: Dimension }) {
  const r = repartoDe(d, "gasto");
  const lista: Trozo[] = r[dim];
  if (lista.length === 0) return <p className="empty">{tp.sinDatos}</p>;
  const arriba = lista.slice(0, EN_LA_TARJETA);
  const max = Math.max(1, ...arriba.map((x) => Math.abs(x.importe)));
  const divisa = d.resumen.divisa;
  return (
    <div className="dist-p">
      {arriba.map((c, i) => {
        const color = colorTrozo(c, dim, i);
        return (
          <div key={`${c.id ?? "sin"}-${c.categoria_id ?? ""}`} className="dist-f">
            <div className="dist-h">
              <span className="dist-n">
                <CirculoTrozo s={c} color={color} className="dist-ic" tam={14} />
                <span className="pt-nom">{nombreTrozo(c, dim)}</span>
              </span>
              <span className="pt-cif">
                <span className="amt">
                  {c.aproximado ? "≈ " : ""}
                  {money(Math.abs(c.importe), divisa)}
                </span>
                <span className="amt-s">{pct(c.porcentaje)}</span>
              </span>
            </div>
            <div className="bar">
              <i style={{ width: c.importe > 0 ? `${Math.max(3, (c.importe / max) * 100)}%` : 0, background: color }} />
            </div>
          </div>
        );
      })}
    </div>
  );
}

/** «Tu gasto del mes» (`GastoDelMesCard`): dónde gastas y con qué cuenta, siempre del mes en curso. */
function TarjetaGasto({ l, filtros }: { l: Lectura<GastoDelMes>; filtros: Filtros }) {
  const [vista, setVista] = useState<"comercios" | "cuentas">("comercios");
  const cuentas = poner(poner({}, "cuenta", valores(filtros, "cuenta")), "no_cuenta", valores(filtros, "no_cuenta"));
  return (
    <Tarjeta titulo={tp.gasto.titulo} sub={tp.gasto.esteMes} a={t.app.registros} {...aRegistros({ tipo: "mes" }, cuentas)}>
      <Segun l={l}>
        {(d) => {
          if (d.comercios.length === 0 && d.sin_comercio === 0 && d.cuentas.length === 0) {
            return (
              <p className="pt-vacio">
                <b>{tp.gasto.vacioTitulo}</b>
                <span>{vista === "comercios" ? tp.gasto.vacioComercios : tp.gasto.vacioCuentas}</span>
              </p>
            );
          }
          const parte = (monto: number) => pct(d.total > 0 ? Math.round((monto / d.total) * 1000) / 10 : 0);
          const comercios = d.comercios.slice(0, 5);
          const otros = d.comercios.slice(5);
          const cuentasArriba = d.cuentas.slice(0, 4);
          const otrasCuentas = d.cuentas.slice(4);
          const suma = (xs: { monto: number }[]) => xs.reduce((s, x) => s + x.monto, 0);
          return (
            <>
              <b className="amt pt-cifra">
                {d.aproximado ? "≈ " : ""}
                <Monto importe={d.total} divisa={d.divisa} />
              </b>
              <div className="seg pt-seg" role="group" aria-label={tp.gasto.titulo}>
                <button type="button" aria-pressed={vista === "comercios"} onClick={() => setVista("comercios")}>
                  {tp.gasto.dondeGastas}
                </button>
                <button type="button" aria-pressed={vista === "cuentas"} onClick={() => setVista("cuentas")}>
                  {tp.gasto.conQueCuenta}
                </button>
              </div>
              {vista === "comercios" ? (
                <ul className="pt-lista">
                  {comercios.map((c) => (
                    <li key={c.id}>
                      <span className="pt-nom">
                        <b>{named(c.nombre)}</b>
                        <span className="amt-s">{tp.gasto.compras(c.compras, parte(c.monto))}</span>
                      </span>
                      <span className="amt">{money(c.monto, d.divisa)}</span>
                    </li>
                  ))}
                  {otros.length > 0 ? <li className="pt-resto amt-s">{tp.gasto.otros(otros.length, money(suma(otros), d.divisa))}</li> : null}
                  {d.compras_sin_comercio > 0 || d.sin_comercio !== 0 ? <li className="pt-resto amt-s">{tp.gasto.sinComercio(money(d.sin_comercio, d.divisa))}</li> : null}
                </ul>
              ) : (
                <ul className="pt-lista">
                  {cuentasArriba.map((c) => (
                    <li key={c.id}>
                      <span className="pt-nom">
                        <i className="pt-punto" style={{ background: colorSeguro(c.color, COLOR_POR_DEFECTO) }} aria-hidden="true" />
                        <b>{named(c.nombre)}</b>
                      </span>
                      <span className="amt">{money(c.monto, d.divisa)}</span>
                    </li>
                  ))}
                  {otrasCuentas.length > 0 ? (
                    <li>
                      <span className="pt-nom">{tp.gasto.otrasCuentas(otrasCuentas.length)}</span>
                      <span className="amt">{money(suma(otrasCuentas), d.divisa)}</span>
                    </li>
                  ) : null}
                </ul>
              )}
              {d.aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
              {d.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
            </>
          );
        }}
      </Segun>
    </Tarjeta>
  );
}

// ─── Planificación ─────────────────────────────────────────────────────────────────────────────────────────────

/** El presupuesto con su estrella: la lectura los manda (lote 9), aunque el tipo del cliente aún no lo diga. */
type ConFavorito = Presupuesto & { favorito?: boolean; orden_favorito?: number };

/** Como mucho, los favoritos que enseña la tarjeta grande de la app (Jürgen, 29-dic-2026). */
export const FAVORITOS_EN_EL_PANEL = 5;

/** Los presupuestos del Panel: los cinco primeros favoritos, en su orden; sin favoritos, los dos más gastados. */
export function presupuestosDelPanel(lista: readonly ConFavorito[]): ConFavorito[] {
  const activos = lista.filter((p) => p.activo);
  const favoritos = activos.filter((p) => p.favorito === true).sort((a, b) => (a.orden_favorito ?? 0) - (b.orden_favorito ?? 0));
  if (favoritos.length > 0) return favoritos.slice(0, FAVORITOS_EN_EL_PANEL);
  return activos
    .filter((p) => p.porcentaje !== null)
    .sort((a, b) => (b.porcentaje ?? 0) - (a.porcentaje ?? 0))
    .slice(0, 2);
}

/**
 * El mes de los pagos según el período del Panel (`PanelViewModel.scheduledPaymentsDisplayMonth`), «AAAA-MM»; `null` es el de
 * hoy, y lo pone el servidor con la zona de la cuenta. Un rango mira el mes en que empieza.
 */
export function mesDeLosPagos(p: Periodo, hoy: string): string | null {
  const [y, m] = hoy.split("-").map(Number) as [number, number];
  if (p.tipo === "pasado" || p.tipo === "cobro_pasado") return m === 1 ? `${y - 1}-12` : `${y}-${String(m - 1).padStart(2, "0")}`;
  if (p.tipo === "anio_pasado") return `${y - 1}-${hoy.slice(5, 7)}`;
  if (p.tipo === "rango" && p.desde && p.desde.slice(0, 7) !== hoy.slice(0, 7)) return p.desde.slice(0, 7);
  return null;
}

/** Las cuatro primeras fechas sin pagar: las vencidas, lo que falta del mes y, con el mes de hoy, lo siguiente de otros meses. */
export function proximosPagos(p: Pick<MesDePagos, "fechas" | "siguientes">, filtro: FiltroDePagos): FechaDePago[] {
  return [...p.fechas.filter((x) => x.estado === "vencido" || x.estado === "hoy" || x.estado === "proximo"), ...p.siguientes]
    .filter((x) => x.filtros.includes(filtro))
    .sort((a, b) => (a.dia < b.dia ? -1 : a.dia > b.dia ? 1 : a.nombre.localeCompare(b.nombre, "es")))
    .slice(0, 4);
}

/** El filtro elegido en la tarjeta de pagos: sobrevive a que el Panel se vuelva a montar. */
const recordado: { pagos: FiltroDePagos } = { pagos: "todos" };
const FILTROS_DE_PAGOS: readonly { id: FiltroDePagos; texto: string }[] = [
  { id: "todos", texto: tPagos.todos },
  { id: "recurrentes", texto: tPagos.recurrentes },
  { id: "suscripciones", texto: tPagos.suscripciones },
];

/** Lo que falta pagar del mes a la vista: la misma lectura y la misma cifra que la pantalla de Pagos (YAL-823). */
function TarjetaPagos({ l, ir }: { l: Lectura<MesDePagos>; ir: () => void }) {
  const [filtro, setFiltro] = useState<FiltroDePagos>(recordado.pagos);
  const elegir = (f: FiltroDePagos) => {
    recordado.pagos = f;
    setFiltro(f);
  };
  const deHoy = !l.d || l.d.mes === l.d.hoy.slice(0, 7);
  const mes = l.d ? rotuloMes(l.d.mes) : "";
  return (
    <Tarjeta titulo={deHoy ? tp.loQueViene : tp.pagos} sub={deHoy ? undefined : mes} a={t.app.pagos} href="/pagos" ir={ir}>
      <Segun l={l}>
        {(d) => {
          const tot = d.totales[filtro];
          const lista = proximosPagos(d, filtro);
          return (
            <>
              <div className="seg seg3" role="group" aria-label={tp.pagos}>
                {FILTROS_DE_PAGOS.map((f) => (
                  <button key={f.id} type="button" aria-pressed={filtro === f.id} onClick={() => elegir(f.id)}>
                    {f.texto}
                  </button>
                ))}
              </div>
              {tot.total > 0 ? (
                <>
                  <div className="pt-linea">
                    <span className="sub">{tPagos.porPagar}</span>
                    <span className="amt">
                      {tot.aprox.por_pagar ? "≈ " : ""}
                      <Monto importe={tot.por_pagar} divisa={d.divisa} />
                    </span>
                  </div>
                  <Avance tot={tot} divisa={d.divisa} />
                </>
              ) : null}
              {lista.length === 0 ? (
                <p className="pt-vacio">
                  <b>{deHoy ? tPagos.sinProximos : tPagos.nadaEn(mes.charAt(0).toLocaleLowerCase(locale()) + mes.slice(1))}</b>
                  <span>{deHoy ? tPagos.sinProximosNota : tPagos.nadaEnNota}</span>
                </p>
              ) : (
                <ul className="pt-filas">
                  {lista.map((x) => (
                    <li key={`${x.id}-${x.dia}`} className="fila">
                      {/* El día y el mes, sueltos para la vista y juntos para quien lo escucha. */}
                      <span className="pt-fecha" aria-hidden="true">
                        <b>{Number(x.dia.slice(8, 10))}</b>
                        {mesCorto(x.dia)}
                      </span>
                      <span className="fila-t">
                        <b>{named(x.nombre)}</b>
                        <span>
                          <span className="solo-lectores">{fmt({ day: "numeric", month: "long", year: "numeric" }).format(fecha(x.dia))}, </span>
                          {x.estado === "vencido" ? <span className="pt-ojo">{textoEstado(x)}</span> : x.en_dias <= 7 ? cuando(x.en_dias) : null}
                          {x.en_dias <= 7 ? " · " : null}
                          {freq(x.frecuencia, x.cada)}
                        </span>
                      </span>
                      <span className={`amt${x.movimiento === "ingreso" ? " in" : ""}`}>
                        {x.estimado ? "≈ " : ""}
                        <Monto importe={conSigno(x)} divisa={x.divisa} signo={x.movimiento === "ingreso"} />
                      </span>
                    </li>
                  ))}
                </ul>
              )}
            </>
          );
        }}
      </Segun>
    </Tarjeta>
  );
}

/** La barra de un presupuesto: ámbar en el límite. Pasado, se llena: hasta el límite en índigo y lo que se fue de más, en rosa. */
function BarraPresupuesto({ p }: { p: Presupuesto }) {
  if (p.restante < 0 && p.gastado > 0) {
    const dentro = Math.min(97, Math.max(0, (p.limite / p.gastado) * 100));
    return (
      <span className="bar pt-paso">
        <i style={{ width: `${dentro}%` }} />
        <i className="de-mas" />
      </span>
    );
  }
  return (
    <span className="bar">
      <i style={{ width: `${Math.min(100, Math.max(3, p.porcentaje ?? 0))}%`, background: p.estado === "en_riesgo" || p.estado === "al_limite" ? "var(--amb)" : undefined }} />
    </span>
  );
}

export function SeccionPlanificacion({ widgets, periodo, cal, onGo }: { widgets: WidgetPlanificacion[]; periodo: Periodo; cal: Calendario; onGo: (d: "pagos" | "presupuestos") => void }) {
  const [ref, cerca] = useCerca<HTMLElement>();
  const mes = mesDeLosPagos(periodo, cal.hoy);
  const pagos = useLectura<MesDePagos>(cerca && widgets.includes("pagos_planificados") ? `/api/pagos/mes${mes ? `?mes=${mes}` : ""}` : null);
  const presupuestos = useLectura<Presupuestos>(cerca && widgets.includes("presupuestos") ? "/api/presupuestos" : null);
  const tarjetas: Record<WidgetPlanificacion, ReactNode> = {
    pagos_planificados: <TarjetaPagos l={pagos} ir={() => onGo("pagos")} />,
    presupuestos:
      presupuestos.d && presupuestosDelPanel(presupuestos.d.presupuestos).length === 0 ? null : (
        <Tarjeta titulo={tp.presupuestos} a={t.app.verTodos} href={urlDePresupuestos()} ir={() => nav().ir(urlDePresupuestos())}>
          <Segun l={presupuestos}>
            {(d) => (
              <div className="pt-pres">
                {presupuestosDelPanel(d.presupuestos).map((p) => (
                  <span key={p.id} className="plan-b">
                    <span className="plan-bn">
                      <b>{named(p.nombre)}</b>
                      <span className={`amt-s${p.estado === "excedido" ? " pt-pasado" : p.estado === "en_riesgo" || p.estado === "al_limite" ? " pt-ojo" : ""}`}>
                        {p.porcentaje === null ? money(p.gastado, p.divisa) : p.restante < 0 ? t.pre.tePasaste(money(-p.restante, p.divisa)) : t.pre.quedan(money(p.restante, p.divisa))}
                      </span>
                    </span>
                    <BarraPresupuesto p={p} />
                  </span>
                ))}
              </div>
            )}
          </Segun>
        </Tarjeta>
      ),
  };
  const visibles = widgets.filter((w) => tarjetas[w]);
  if (visibles.length === 0) return <section ref={ref} className="pt-nada" aria-hidden="true" />;
  return (
    <section ref={ref} className="pt-sec" aria-label={tp.planificacion}>
      <div className="pt-cards">
        {visibles.map((w) => (
          <Fragment key={w}>{tarjetas[w]}</Fragment>
        ))}
      </div>
    </section>
  );
}

// ─── Por revisar ───────────────────────────────────────────────────────────────────────────────────────────────

/**
 * Los tres pendientes más recientes de la Bandeja. Cada fila abre el suyo en la Bandeja; guardarlo se hace ahí.
 * `pendientes`: `null` mientras no llegan; si fallan, `fallo`, y la tarjeta ofrece reintentar.
 */
export function PorRevisar({ pendientes, fallo, onRetry, onBandeja }: { pendientes: readonly Borrador[] | null; fallo: boolean; onRetry: () => void; onBandeja: () => void }) {
  const cats = useCategorias();
  return (
    <Tarjeta titulo={tp.porRevisar} a={t.app.bandeja} href="/bandeja" ir={onBandeja}>
      <Segun l={{ d: pendientes, error: fallo && !pendientes, retry: onRetry }}>
        {(lista) =>
          lista.length === 0 ? (
            <p className="pt-nota">{t.app.nadaPendiente}</p>
          ) : (
            <div className="pt-filas">
              {lista.slice(0, 3).map((b) => {
                const importe = importeDe(b.amount);
                return (
                  <button
                    key={b.sync_id}
                    type="button"
                    className="fila fila-btn"
                    onClick={() => {
                      onBandeja();
                      nav().abrir({ tipo: "pendiente", id: b.sync_id, lista: "pendientes" });
                    }}
                  >
                    <Circulo sim={simboloDe(b, cats)} />
                    <span className="fila-t">
                      <b>{b.note?.trim() || b.categoria || nombreDeOrigen(b.origen)}</b>
                      <span>{textoFalta(b.falta) ?? nombreDeOrigen(b.origen)}</span>
                    </span>
                    {importe === null ? null : <MontoCompleto importe={importe} divisa={b.divisa} signo className={`amt${importe > 0 ? " in" : ""}`} />}
                    <ChevronRight className="pt-chev" aria-hidden={true} focusable={false} />
                  </button>
                );
              })}
            </div>
          )
        }
      </Segun>
    </Tarjeta>
  );
}

// ─── La barra: período y filtros ───────────────────────────────────────────────────────────────────────────────

export function BotonFiltros({ filtros, onClick }: { filtros: Filtros; onClick: () => void }) {
  const n = cuantosFiltrosPanel(filtros);
  return (
    <button className={`cap-btn${n ? " on" : ""}`} type="button" onClick={onClick}>
      <SlidersHorizontal aria-hidden={true} focusable={false} />
      {tp.filtros}
      {n ? <span className="fil-n">{n}</span> : null}
    </button>
  );
}

function Opcion({ nombre, marcada, otro, color, onClick }: { nombre: string; marcada: boolean; otro?: string | false; color?: string | null; onClick: () => void }) {
  return (
    <button type="button" className={`fil-op${otro ? " otro" : ""}`} aria-pressed={marcada} onClick={onClick}>
      {color !== undefined ? <i style={{ background: colorSeguro(color, COLOR_POR_DEFECTO) }} aria-hidden="true" /> : null}
      <span>{otro || nombre}</span>
    </button>
  );
}

function Grupo({ titulo, children }: { titulo: string; children: ReactNode }) {
  const id = useId();
  return (
    <section className="fil-s" role="group" aria-labelledby={id}>
      <h3 id={id}>{titulo}</h3>
      {children}
    </section>
  );
}

/** La hoja de filtros del Panel: las cuatro de la barra de la app, con el «Mostrar solo / Ocultar» de Registros. */
export function HojaFiltrosPanel({ filtros, opciones, fallo, onRetry, onAplicar, onClose }: { filtros: Filtros; opciones: OpcionesRegistros | null; fallo: boolean; onRetry: () => void; onAplicar: (f: Filtros) => void; onClose: () => void }) {
  const [f, setF] = useState(filtros);
  const [ocultar, setOcultar] = useState(false);
  const titulo = useId();
  const opcionesDe = (clave: (typeof FILTROS_PANEL)[number], lista: { id: string; nombre: string; color?: string | null }[]) => {
    const puestas = valores(f, ocultar ? `no_${clave}` : clave);
    const enElOtro = valores(f, ocultar ? clave : `no_${clave}`);
    return (
      <div className="fil-ops">
        {lista.map((x) => (
          <Opcion key={x.id} nombre={x.nombre} color={x.color} marcada={puestas.includes(x.id)} otro={enElOtro.includes(x.id) && (ocultar ? tr.solo(x.nombre) : tr.sin(x.nombre))} onClick={() => setF(marcar(f, clave, ocultar, [x.id], !puestas.includes(x.id)))} />
        ))}
      </div>
    );
  };
  return (
    <Hoja className="fil" etiquetadaPor={titulo} onClose={onClose} onSubmit={() => opciones && onAplicar(f)}>
      <div className="det-h">
        <h2 id={titulo}>{tp.filtros}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="seg" role="group" aria-label={tp.filtros}>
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
      {!opciones ? (
        fallo ? (
          <NoCargo onRetry={onRetry} />
        ) : (
          <Esqueleto />
        )
      ) : (
        <div className="fil-cuerpo">
          <Grupo titulo={tr.cuentas}>{opcionesDe("cuenta", opciones.cuentas.filter((c) => !c.archivada).map((c) => ({ id: c.id, nombre: named(c.nombre), color: c.color })))}</Grupo>
          <Grupo titulo={tr.necesidad}>{opcionesDe("necesidad", Object.entries(t.app.necesidades).map(([id, nombre]) => ({ id, nombre })))}</Grupo>
          {opciones.etiquetas.length > 0 ? <Grupo titulo={tr.etiquetas}>{opcionesDe("etiqueta", opciones.etiquetas)}</Grupo> : null}
          {opciones.divisas.length > 1 ? (
            <Grupo titulo={tr.moneda}>
              {opcionesDe("divisa", opciones.divisas.map((d) => ({ id: d, nombre: d })))}
              <p className="fil-nota">{tp.divisaNota}</p>
            </Grupo>
          ) : null}
        </div>
      )}
      <div className="fil-pie">
        <button className="btn-s" type="button" onClick={() => setF({})}>
          {tr.limpiar}
        </button>
        <button className="btn-p" type="submit" disabled={!opciones}>
          {tr.aplicar}
        </button>
      </div>
    </Hoja>
  );
}

/** El calendario con que se escriben los períodos en el cliente. */
export function calendarioDelPanel(hoy: string): Calendario {
  return calendarioDePrefs(hoy);
}
