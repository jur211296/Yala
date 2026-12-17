/**
 * Las tarjetas del Panel con período (lote 16 de la auditoría del 16-dic-2026), como las secciones del Panel de la app:
 *
 * - **Tendencias**: el saldo del período, sus entradas y salidas, y el gasto por día de la semana.
 * - **Distribución**: categorías, subcategorías, necesidades y etiquetas; y «Tu gasto del mes» por comercio y por cuenta.
 * - **Planificación**: los próximos tres pagos y los presupuestos favoritos.
 *
 * Cada cifra es la de la pantalla a la que lleva su tarjeta, porque se pide a la misma lectura con la misma consulta:
 * Tendencias a `/api/estadisticas/tendencias`, Distribución a `/api/estadisticas` (las dos con el período y los filtros del
 * Panel), «Tu gasto del mes» a `/api/panel/gasto-del-mes` (`worker/lecturas/panel.ts`) y Planificación a `/api/pagos` y
 * `/api/presupuestos`. Cada sección pide lo suyo al acercarse a la pantalla, y si una lectura falla solo sus tarjetas dicen
 * «Reintentar»: las demás salen.
 *
 * El período y los filtros del Panel viven en el historial de la pestaña (`guardarEstadoPanel`), como en Estadísticas: Atrás
 * los devuelve y la dirección no lleva nada buscado.
 */
import { useEffect, useId, useRef, useState, type ReactNode, type RefObject } from "react";
import { ChevronRight, SlidersHorizontal, X } from "lucide-react";
import { locale, texts } from "../../i18n";
import { tPanel as tp } from "../../i18n/areas/panel";
import { tRegistros as tr } from "../../i18n/areas/registros";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import type { GastoDelMes } from "../../../worker/lecturas/panel";
import { escribirPeriodo, leerPeriodo, type Calendario, type Periodo } from "../../../worker/lecturas/periodos";
import type { Agrupacion, Tendencias as DatosTendencias, Tramo } from "../../../worker/lecturas/tendencias";
import { empaquetar, getJson, marcar, poner, valores, type Filtros, type OpcionesRegistros, type Pagos, type Presupuesto, type Presupuestos } from "../api";
import { CirculoTrozo, colorTrozo, nombreTrozo, pct } from "../estadisticas/Distribucion";
import { Barras, Lineas, type Serie } from "../estadisticas/Grafica";
import { guardarEstado, repartoDe, type Dimension, type EstadoEst, type Estadisticas, type Trozo } from "../estadisticas/tipos";
import { money, named } from "../format";
import { Hoja } from "../Hoja";
import { Monto } from "../Monto";
import { escribirDireccion, nav } from "../navegacion";
import { prefs, type WidgetPlanificacion } from "../preferencias";
import { urlRegistros } from "../Registros";
import { NoCargo } from "../Shell";
import { COLOR_POR_DEFECTO, colorSeguro } from "../simbolos";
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

/** Si la sección Tendencias se ve: la app la guarda entre las secciones ocultas como `tendencias`. */
export function seVenTendencias(ocultas: readonly string[] | null): boolean {
  return !(ocultas ?? []).includes("tendencias");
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
function useLectura<T>(path: string | null): Lectura<T> {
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

function Esqueleto() {
  return (
    <div aria-busy="true">
      <div className="skel" style={{ width: "40%" }} />
      <div className="skel" style={{ height: 90 }} />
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

/** Una tarjeta: su título lleva a su pantalla. */
function Tarjeta({ titulo, sub, href, ir, children, ancha }: { titulo: string; sub?: string; href: string; ir: () => void; children: ReactNode; ancha?: boolean }) {
  return (
    <section className={`cd pt-card${ancha ? " ancha" : ""}`} aria-label={titulo}>
      <h3 className="pt-t">
        <Enlace href={href} ir={ir} className="pt-ir">
          <span>{titulo}</span>
          <ChevronRight aria-hidden={true} focusable={false} />
        </Enlace>
        {sub ? <span className="pt-sub">{sub}</span> : null}
      </h3>
      {children}
    </section>
  );
}

/** Lo que pinta una tarjeta según cómo va su lectura. */
function Segun<T>({ l, children }: { l: Lectura<T>; children: (d: T) => ReactNode }) {
  if (l.error) return <NoCargo onRetry={l.retry} />;
  if (!l.d) return <Esqueleto />;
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

/** El nombre de un día de la semana (1 = domingo): el 1-mar-2026 fue domingo. */
const diaSemana = (n: number, estilo: "long" | "short") => fmt({ weekday: estilo }).format(new Date(2026, 2, n));

// ─── Tendencias ────────────────────────────────────────────────────────────────────────────────────────────────

export function SeccionTendencias({ periodo, filtros, filtrosEst, titulo }: { periodo: Periodo; filtros: Filtros; filtrosEst: Filtros | null; titulo: ReactNode }) {
  const [ref, cerca] = useCerca<HTMLElement>();
  const l = useLectura<DatosTendencias>(cerca && filtrosEst ? `/api/estadisticas/tendencias?${consultaDe(periodo, filtrosEst)}` : null);
  const { soloGastos } = prefs();
  const ir = aEstadisticas({ periodo, filtros: filtrosEst ?? filtros, tab: "tendencias" });
  const vacio = (d: DatosTendencias) => d.total.ingresos === 0 && d.total.gastos === 0;
  const ejes = (d: DatosTendencias) => {
    const conAnio = d.limites.desde.slice(0, 4) !== d.limites.hasta.slice(0, 4);
    return d.total.tramos.map((x) => nombres(x, d.agrupacion, conAnio));
  };
  return (
    <section ref={ref} className="pt-sec" aria-label={tp.tendencias}>
      {titulo}
      <div className="pt-cards">
        {soloGastos ? null : (
          <Tarjeta titulo={tt.saldo} {...ir}>
            <Segun l={l}>
              {(d) => (
                <>
                  <b className={`amt pt-cifra${d.total.neto > 0 ? " in" : ""}`}>
                    {d.total.aproximado ? "≈ " : ""}
                    {money(d.total.neto, d.divisa, { sign: true })}
                  </b>
                  {vacio(d) ? (
                    <p className="empty">{tp.sinDatos}</p>
                  ) : (
                    <Lineas titulo={tt.saldo} columna={tt.periodo} etiquetas={ejes(d).map((x) => x.largo)} ejes={ejes(d).map((x) => x.corto)} series={[{ nombre: tt.saldo, valores: d.total.tramos.map((x) => x.saldo), clase: "saldo" }]} formato={(v) => money(v, d.divisa, { sign: true })} alto={120} />
                  )}
                </>
              )}
            </Segun>
          </Tarjeta>
        )}
        <Tarjeta titulo={soloGastos ? t.est.salidas : tt.entradasYSalidas} {...ir}>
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
                        ↗ {t.est.entradas} <b className="amt in">{money(d.total.ingresos, d.divisa)}</b>
                      </span>
                    )}
                    <span>
                      ↘ {t.est.salidas} <b className="amt">{money(d.total.gastos, d.divisa)}</b>
                    </span>
                  </div>
                  {vacio(d) ? <p className="empty">{tp.sinDatos}</p> : <Barras titulo={tt.entradasYSalidas} columna={tt.periodo} etiquetas={ejes(d).map((x) => x.largo)} ejes={ejes(d).map((x) => x.corto)} series={series} formato={(v) => money(v, d.divisa)} alto={120} />}
                </>
              );
            }}
          </Segun>
        </Tarjeta>
        <Tarjeta titulo={tt.semanaTitulo} {...ir}>
          <Segun l={l}>{(d) => <Semana d={d} />}</Segun>
        </Tarjeta>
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
      {frase ? <p className="tnd-frase">{frase}</p> : null}
    </>
  );
}

// ─── Distribución ──────────────────────────────────────────────────────────────────────────────────────────────

const DIMENSION: Record<Exclude<TarjetaDistribucion, "gasto">, Dimension> = { categorias: "categorias", subcategorias: "subcategorias", necesidades: "necesidades", etiquetas: "etiquetas" };
const TITULO: Record<TarjetaDistribucion, () => string> = { categorias: () => tp.categorias, subcategorias: () => tp.subcategorias, necesidades: () => tp.necesidades, etiquetas: () => tp.etiquetas, gasto: () => tp.gasto.titulo };
const EN_LA_TARJETA = 5;

export function SeccionDistribucion({ periodo, filtros, filtrosEst, tarjetas, titulo }: { periodo: Periodo; filtros: Filtros; filtrosEst: Filtros | null; tarjetas: TarjetaDistribucion[]; titulo: ReactNode }) {
  const [ref, cerca] = useCerca<HTMLElement>();
  const conReparto = tarjetas.some((x) => x !== "gasto");
  const l = useLectura<Estadisticas>(cerca && conReparto && filtrosEst ? `/api/estadisticas?${consultaDe(periodo, filtrosEst)}` : null);
  const gasto = useLectura<GastoDelMes>(cerca && tarjetas.includes("gasto") && filtrosEst ? `/api/panel/gasto-del-mes?${consultaDelGasto(filtrosEst)}` : null);
  return (
    <section ref={ref} className="pt-sec" aria-label={tp.distribucion}>
      {titulo}
      <div className="pt-cards">
        {tarjetas.map((x) =>
          x === "gasto" ? (
            <TarjetaGasto key={x} l={gasto} filtros={filtrosEst ?? filtros} />
          ) : (
            <Tarjeta key={x} titulo={TITULO[x]()} {...aEstadisticas({ periodo, filtros: filtrosEst ?? filtros, tab: "distribucion", dim: DIMENSION[x] })}>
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
    <Tarjeta titulo={tp.gasto.titulo} sub={tp.gasto.esteMes} {...aRegistros({ tipo: "mes" }, cuentas)} ancha>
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
                  {otros.length > 0 ? <li className="pt-resto">{tp.gasto.otros(otros.length, money(suma(otros), d.divisa))}</li> : null}
                  {d.compras_sin_comercio > 0 || d.sin_comercio !== 0 ? <li className="pt-resto">{tp.gasto.sinComercio(money(d.sin_comercio, d.divisa))}</li> : null}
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

/** Los presupuestos del Panel: los favoritos en su orden; sin favoritos, los dos más gastados, como hasta ahora. */
export function presupuestosDelPanel(lista: readonly ConFavorito[]): ConFavorito[] {
  const activos = lista.filter((p) => p.activo);
  const favoritos = activos.filter((p) => p.favorito === true).sort((a, b) => (a.orden_favorito ?? 0) - (b.orden_favorito ?? 0));
  if (favoritos.length > 0) return favoritos;
  return activos
    .filter((p) => p.porcentaje !== null)
    .sort((a, b) => (b.porcentaje ?? 0) - (a.porcentaje ?? 0))
    .slice(0, 2);
}

/** Los próximos tres pagos sin pagar, en el orden de la lista de Pagos planificados. */
export function proximosPagos(p: Pagos): Pagos["proximos"] {
  return p.proximos.filter((x) => !x.pagado).slice(0, 3);
}

/** El color de una barra de presupuesto, como `BudgetProgressBar`: el de la categoría; ámbar en riesgo, rosa al pasarse. */
function colorPresupuesto(p: Presupuesto): string {
  if (p.estado === "excedido") return "var(--owe)";
  if (p.estado === "en_riesgo") return "var(--risk-fill)";
  return "var(--fill)";
}

export function SeccionPlanificacion({ widgets, titulo, onGo }: { widgets: WidgetPlanificacion[]; titulo: ReactNode; onGo: (d: "pagos" | "presupuestos") => void }) {
  const [ref, cerca] = useCerca<HTMLElement>();
  const pagos = useLectura<Pagos>(cerca && widgets.includes("scheduledPayments") ? "/api/pagos" : null);
  const presupuestos = useLectura<Presupuestos>(cerca && widgets.includes("budgets") ? "/api/presupuestos" : null);
  const hoy = new Date();
  const tarjetas: Record<WidgetPlanificacion, ReactNode> = {
    scheduledPayments:
      pagos.d && proximosPagos(pagos.d).length === 0 ? null : (
        <Tarjeta key="pagos" titulo={tp.pagos} href="/pagos" ir={() => onGo("pagos")}>
          <Segun l={pagos}>
            {(d) => (
              <>
                <div className="pt-linea">
                  <span className="sub">{t.pag.porPagar}</span>
                  <Monto importe={d.total_gastos} divisa={d.divisa} className="amt" />
                </div>
                <ul className="pt-lista">
                  {proximosPagos(d).map((x) => (
                    <li key={`${x.id}-${x.dia}`}>
                      <span className="pt-nom">
                        <b>{named(x.nombre)}</b>
                        <span className="amt-s">{fmt({ day: "numeric", month: "short", ...(x.dia.slice(0, 4) !== String(hoy.getFullYear()) ? { year: "numeric" } : {}) }).format(fecha(x.dia))}</span>
                      </span>
                      <span className={`amt${x.movimiento === "ingreso" ? " in" : ""}`}>{money(x.movimiento === "ingreso" ? x.importe : -Math.abs(x.importe), x.divisa, { sign: x.movimiento === "ingreso" })}</span>
                    </li>
                  ))}
                </ul>
              </>
            )}
          </Segun>
        </Tarjeta>
      ),
    budgets:
      presupuestos.d && presupuestosDelPanel(presupuestos.d.presupuestos).length === 0 ? null : (
        <Tarjeta key="presupuestos" titulo={tp.presupuestos} href="/presupuestos" ir={() => onGo("presupuestos")}>
          <Segun l={presupuestos}>
            {(d) => (
              <div className="pt-pres">
                {presupuestosDelPanel(d.presupuestos).map((p) => (
                  <span key={p.id} className="plan-b">
                    <span className="plan-bn">
                      <b>{named(p.nombre)}</b>
                      <span className="amt-s">{p.porcentaje === null ? money(p.gastado, p.divisa) : t.pre.gastado(`${new Intl.NumberFormat(locale(), { maximumFractionDigits: 0 }).format(p.porcentaje)} %`)}</span>
                    </span>
                    <span className="bar">
                      <i style={{ width: `${Math.min(100, Math.max(3, p.porcentaje ?? 0))}%`, background: colorPresupuesto(p) }} />
                    </span>
                  </span>
                ))}
              </div>
            )}
          </Segun>
        </Tarjeta>
      ),
  };
  const visibles = widgets.map((w) => tarjetas[w]).filter(Boolean);
  if (visibles.length === 0) return <section ref={ref} aria-hidden="true" />;
  return (
    <section ref={ref} className="pt-sec" aria-label={tp.planificacion}>
      {titulo}
      <div className="pt-cards">{visibles}</div>
    </section>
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

/** El calendario con que se escriben los períodos en el cliente: hoy y el primer día de la semana de la app. */
export function calendarioDelPanel(hoy: string): Calendario {
  return { hoy, primerDia: prefs().primerDia };
}
