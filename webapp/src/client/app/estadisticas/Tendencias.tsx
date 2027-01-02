/**
 * Estadísticas › Tendencias, con el período y los filtros de la pantalla:
 *
 * 1. El saldo (o lo que entró, o lo que salió, acumulado) contra el período anterior entero, como «Gastos de diciembre», o con lo que
 *    se espera hasta que cierre («Ver proyectado», `worker/lecturas/proyeccion.ts`).
 * 2. «Entradas y salidas» de los últimos seis meses (en un período largo, sus propios meses o años), por cuenta y por moneda.
 * 3. «Día a día», el calendario de gasto; donde el servidor agrupa por meses o años, su lista.
 * 4. El gasto por día de la semana, con la espera de cuatro semanas y el día más caro de la app.
 * 5. Las necesidades de los últimos seis meses.
 * 6. «Tu mes en pocas palabras»: una frase por gráfica (`hallazgos.ts`) y, si se pide, el resumen de Yala IA.
 *
 * Las cifras las calcula el servidor (`worker/lecturas/tendencias.ts` y, los seis meses, `estadisticas.ts`); aquí se pintan.
 */
import { useCallback, useEffect, useState, type ReactNode } from "react";
import { locale, texts } from "../../i18n";
import { deArea, TEXTOS } from "../../i18n/areas/comun";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tFlujo } from "../../i18n/areas/flujo";
import { tFrases as tf } from "../../i18n/areas/estadisticas-frases";
import { tAyudas as ta } from "../../i18n/areas/estadisticas-ayudas";
import { tEstVistas as tv } from "../../i18n/areas/estadisticas-vistas";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import type { Agrupacion, SerieDe, Tendencias as Data, Tramo } from "../../../worker/lecturas/tendencias";
import type { HistoriaDeTendencias } from "../../../worker/lecturas/historiaDeTendencias";
import { escribirPeriodo, type Periodo } from "../../../worker/lecturas/periodos";
import type { FuenteDeLaProyeccion, Proyeccion } from "../../../worker/lecturas/proyeccion";
import { finDeLaProyeccion } from "../../../worker/lecturas/proyeccionDias";
import { getJson, type Filtros } from "../api";
import { COLOR_NECESIDAD } from "../FilaRegistro";
import { nombreDivisa } from "../alta";
import { money } from "../format";
import { Monto } from "../Monto";
import { Comparacion, tramosDe } from "../panel/GraficaGasto";
import { acumulado, anteriorEntero, comoCurva, esUnMes } from "../panel/gasto";
import { Punto, ResumenTendenciasIA } from "../panel/InsightsIA";
import { mesEnFrase, prefs } from "../preferencias";
import { cifraCorta } from "../registro";
import { Desactualizado, NoCargo, ultimoPedido } from "../Shell";
import { calendarioDeGasto, prolongar } from "./calculos";
import { enPocasPalabras, nombreDelAnterior, verElAnterior, type Contra } from "./contra";
import { Cambio } from "./Distribucion";
import { Apiladas, Barras, type Serie } from "./Grafica";
import { MINIMO_DE_MOVIMIENTOS, pocasPalabras, type FraseDeTendencias, type Metrica } from "./hallazgos";
import { LineaContra } from "./LineaContra";
import { promedioDeBarras, promedioDelSaldo } from "./promedio";
import { Chips, Ir, Tarjeta, type Explica } from "./Piezas";
import type { Estadisticas } from "./tipos";
import "./tendencias.css";

const t = texts();
const tc = deArea(TEXTOS);

type Vista = "total" | "cuenta" | "divisa";
/** Lo que Tendencias toma de la lectura de Estadísticas: los últimos seis meses. */
export type SeisMeses = Pick<Estadisticas, "tendencias" | "necesidades_mes" | "tendencias_aproximado">;

/** `variationPct` del núcleo: sin anterior, no hay variación. */
const variacion = (actual: number, antes: number): number | null => (antes === 0 ? null : ((actual - antes) / Math.abs(antes)) * 100);

const fecha = (dia: string) => new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)));
const fmt = (o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), o);

/** Cómo se llama un tramo: entero (la cifra al tocar, la lista) y corto (el eje). */
export function nombres(tr: Pick<Tramo, "desde" | "hasta">, a: Agrupacion, conAnio: boolean): { largo: string; corto: string } {
  const d = fecha(tr.desde);
  switch (a) {
    case "dia":
      return { largo: fmt({ weekday: "short", day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) }).format(d), corto: String(d.getDate()) };
    case "semana":
      return { largo: fmt({ day: "numeric", month: "short" }).formatRange(d, fecha(tr.hasta)), corto: fmt({ day: "numeric", month: "short" }).format(d) };
    case "mes":
      return { largo: fmt({ month: "long", year: "numeric" }).format(d), corto: fmt({ month: "short", ...(conAnio ? { year: "2-digit" } : {}) }).format(d).replace(".", "") };
    case "anio":
      return { largo: String(d.getFullYear()), corto: String(d.getFullYear()) };
  }
}

/** El nombre de un día de la semana (1 = domingo): el 1-mar-2026 fue domingo. */
const diaSemana = (n: number, estilo: "long" | "short") => fmt({ weekday: estilo }).format(new Date(2026, 2, n));

const sinMovimientos = (s: { tramos: readonly Tramo[] }) => s.tramos.every((x) => x.ingresos === 0 && x.gastos === 0);

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "35%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" style={{ height: 220 }} />
    </div>
  );
}

interface Entrada {
  periodo: Periodo;
  filtros: Filtros;
  /** Con qué se compara. */
  contra: Contra;
  /** `null` mientras llega. */
  seis: SeisMeses | null;
  /** Los registros de un día. */
  onDia: (dia: string) => void;
}

export function Tendencias({ query, refresco, ...resto }: Entrada & { query: string; refresco: number }) {
  const [leido, setLeido] = useState<{ query: string; d: Data } | null>(null);
  const [antes, setAntes] = useState<{ de: string; d: Data } | null>(null);
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const load = useCallback(() => {
    setError(false);
    return pedir(
      getJson<Data>(`/api/estadisticas/tendencias?${query}`),
      (d) => setLeido({ query, d }),
      () => setError(true),
    );
  }, [pedir, query]);
  useEffect(() => load(), [refresco, load]);

  const d = leido?.query === query ? leido.d : null;
  // La línea del anterior sigue más allá de hoy: es la misma lectura para ese período. Si no llega, queda la que ya trae.
  useEffect(() => {
    const entero = d && anteriorEntero(resto.periodo, d.calendario, resto.contra);
    if (!entero) return;
    let vivo = true;
    getJson<Data>(`/api/estadisticas/tendencias?${new URLSearchParams({ periodo: escribirPeriodo(entero), ...resto.filtros })}`).then(
      (x) => vivo && setAntes({ de: query, d: x }),
      () => {},
    );
    return () => {
      vivo = false;
    };
    // `d` cambia con el período, los filtros y «Recargar».
  }, [d, query]);

  if (error && !d) return <NoCargo onRetry={load} />;
  if (!d) return <Skeleton />;
  return (
    <>
      {error ? <Desactualizado onRetry={load} /> : null}
      <Vista d={d} antes={antes?.de === query && antes.d.curva.agrupacion === d.curva.agrupacion ? antes.d : null} query={query} refresco={refresco} {...resto} />
    </>
  );
}

function Vista({ d, antes, periodo, filtros, contra, seis, onDia, query, refresco }: Entrada & { d: Data; antes: Data | null; query: string; refresco: number }) {
  const { soloGastos } = prefs();
  const [elegida, setMetrica] = useState<Metrica>("saldo");
  const metrica: Metrica = soloGastos ? "gastos" : elegida;
  const [vista, setVista] = useState<Vista>("total");
  const [porLinea, setPorLinea] = useState(false);
  const conAnio = d.limites.desde.slice(0, 4) !== d.limites.hasta.slice(0, 4);
  const n = d.total.tramos.map((x) => nombres(x, d.agrupacion, conAnio));
  const vacio = sinMovimientos(d.total);
  const porDia = d.agrupacion === "dia";
  const titulo = soloGastos ? t.est.salidas : tt.entradasYSalidas;

  return (
    <div className="est-t">
      <Grande d={comoCurva(d)} antes={antes && comoCurva(antes)} periodo={periodo} filtros={filtros} contra={contra} query={query} refresco={refresco} metrica={metrica} onMetrica={setMetrica} />

      <div className="est-par">
        <Tarjeta titulo={titulo} explica={[vista === "total" && porDia ? ta.seisEntradas : ta.entradas, [ta.flujoP, ta.flujoR]]} lado={<Chips<Vista> valor={vista} etiqueta={titulo} onChange={setVista} opciones={[["total", tt.total], ["cuenta", tt.porCuenta], ["divisa", tt.porMoneda]]} />}>
          {vista !== "total" ? (
            vacio ? (
              <p className="empty">{te.vacio}</p>
            ) : (
              <div className="tnd-grupos">
                {vista === "cuenta" && d.por_linea ? (
                  <Chips<"tarjeta" | "linea"> valor={porLinea ? "linea" : "tarjeta"} etiqueta={ta.tarjetas} onChange={(x) => setPorLinea(x === "linea")} opciones={[["tarjeta", ta.porTarjeta], ["linea", ta.porLinea]]} />
                ) : null}
                {(vista === "divisa" ? d.por_divisa : porLinea && d.por_linea ? d.por_linea : d.por_cuenta).map((s) => (
                  <div className="tnd-grupo" key={s.id}>
                    <h3>{vista === "divisa" ? nombreDivisa(s.id) : s.nombre}</h3>
                    <Flujo s={s} agrupacion={d.agrupacion} nombres={n} alto={110} />
                  </div>
                ))}
              </div>
            )
          ) : porDia ? (
            <EntradasYSalidas tramos={seis?.tendencias ?? null} agrupacion="mes" d={d} />
          ) : (
            <EntradasYSalidas tramos={d.total.tramos} agrupacion={d.agrupacion} d={d} />
          )}
        </Tarjeta>
        {porDia ? (
          <Tarjeta titulo={tv.diaADia} explica={[ta.cadaDia]}>
            <Calendario d={d} mesEntero={periodo.tipo === "mes"} onDia={onDia} />
          </Tarjeta>
        ) : (
          <Tarjeta titulo={d.agrupacion === "anio" ? tv.anioAAnio : tv.mesAMes} className="tnd-lista">
            {vacio ? <p className="empty">{te.vacio}</p> : <Lista d={d} nombres={n} />}
          </Tarjeta>
        )}
      </div>

      <div className="est-par">
        <Semana d={d} />
        <Tarjeta titulo={tv.necesidadesMes} explica={[ta.seisNecesidades]}>
          <Necesidades meses={seis?.necesidades_mes ?? null} divisa={d.divisa} hoy={d.calendario.hoy} />
        </Tarjeta>
      </div>

      <PocasPalabras d={d} periodo={periodo} metrica={metrica} query={query} refresco={refresco} />

      {d.saldo.aproximado || d.total.aproximado || d.semana.cifra_aproximada || seis?.tendencias_aproximado ? <p className="note-y">{t.est.aproximado}</p> : null}
      {Math.max(d.sin_convertir, soloGastos ? 0 : d.saldo.sin_convertir) > 0 ? <p className="note-y">{tc.movSinConvertir(Math.max(d.sin_convertir, soloGastos ? 0 : d.saldo.sin_convertir))}</p> : null}
      {d.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
    </div>
  );
}

/** El saldo, lo que entró o lo que salió, contra el período anterior. */
/** El saldo es el de tus cuentas: solo lo cambia ese filtro (decisión del 29-dic-2026, YAL-829). */
const DE_CUENTA: readonly string[] = ["cuenta", "no_cuenta"];
const saldoIgnora = (f: Filtros) => Object.keys(f).some((k) => !DE_CUENTA.includes(k));

const FUENTE: Record<FuenteDeLaProyeccion, string> = { plan: tf.fuentePlan, ritmo: tf.fuenteRitmo, pagos: tf.fuentePagos, fijos: tf.fuenteFijos, ritmo_y_fijos: tf.fuenteRitmoYFijos };
const AL_CIERRE: Record<Metrica, (dia: string) => string> = { saldo: tf.alCierre, ingresos: tf.ingresosAl, gastos: tf.gastosAl };

/** Lo que se espera hasta que cierre el período: se pide al encender «Ver proyectado», que lee todos los registros. */
function useProyeccion(query: string, refresco: number, pide: boolean) {
  const clave = `${query}|${refresco}`;
  const [leido, setLeido] = useState<{ clave: string; p: Proyeccion | null } | null>(null);
  const [fallo, setFallo] = useState<string | null>(null);
  const falta = pide && leido?.clave !== clave && fallo !== clave;
  useEffect(() => {
    if (!falta) return;
    let vivo = true;
    getJson<Proyeccion | null>(`/api/estadisticas/proyeccion?${query}`).then(
      (p) => vivo && setLeido({ clave, p }),
      () => vivo && setFallo(clave),
    );
    return () => {
      vivo = false;
    };
  }, [falta, query, clave]);
  const p = leido?.clave === clave ? leido.p : null;
  return { p, cargando: falta, fallo: pide && !p && !falta, retry: () => (setFallo(null), setLeido(null)) };
}

export const EXPLICA: Record<Metrica, Explica> = {
  saldo: [ta.tendencia, [ta.saldoP, ta.saldoR]],
  ingresos: [ta.ingresos, [ta.noCuentaP, ta.noCuentaR], ta.conFiltros],
  gastos: [ta.gastos, [ta.noCuentaP, ta.noCuentaR], ta.conFiltros],
};

interface EntradaDeCurva {
  /** Con los tramos de la curva (`comoCurva`). */
  d: Data;
  antes: Data | null;
  periodo: Periodo;
  filtros: Filtros;
  contra: Contra;
  query: string;
  refresco: number;
  metrica: Metrica;
  /** Los días 1 y 2 del mes no se dice cuánto cambió (`inicioDeMes.ts`). */
  sinComparar?: boolean;
  alto?: number;
}

/** La línea del período anterior viene encendida, como en la maqueta de la web; en el iPhone se enciende a mano (EST-35). */
const ANTERIOR_ENCENDIDO = true;

const TITULO: Record<Metrica, string> = { saldo: tv.tuSaldo, ingresos: tv.loQueEntro, gastos: tv.loQueSalio };

function Grande({ onMetrica, ...e }: EntradaDeCurva & { onMetrica: (m: Metrica) => void }) {
  const m = e.metrica;
  return (
    <Tarjeta
      titulo={TITULO[m]}
      explica={EXPLICA[m]}
      lado={prefs().soloGastos ? null : <Chips<Metrica> valor={m} etiqueta={TITULO[m]} onChange={onMetrica} opciones={[["saldo", tt.saldo], ["ingresos", t.est.entradas], ["gastos", t.est.salidas]]} />}
    >
      <Curva {...e} />
    </Tarjeta>
  );
}

/**
 * La cifra del período con su variación, de dónde partió, y la línea contra el anterior o con «Ver proyectado». La pintan Tendencias y la
 * tarjeta de Tendencias del Panel (PANEL-16), que así dicen lo mismo.
 */
export function Curva({ d, antes, periodo, filtros, contra, query, refresco, metrica: m, sinComparar = false, alto = 260 }: EntradaDeCurva) {
  const { soloGastos, variaciones: conVariaciones } = prefs();
  const variaciones = conVariaciones && !sinComparar;
  const [verAntes, setVerAntes] = useState(ANTERIOR_ENCENDIDO);
  const [proyectado, setProyectado] = useState(false);
  const { hoy } = d.calendario;
  const proyecta = proyectado && finDeLaProyeccion(periodo, d.calendario) !== null;
  const { p, cargando, fallo, retry } = useProyeccion(query, refresco, proyecta);

  const titulo = TITULO;
  const tramosAntes = antes?.total.tramos ?? d.total_anterior?.tramos ?? [];
  const ahora = m === "saldo" ? d.saldo.valores : acumulado(d.total.tramos, m);
  const previa: readonly (number | null)[] = m === "saldo" ? (antes?.saldo ?? d.saldo_anterior)?.valores ?? [] : acumulado(tramosAntes, m);
  const hayPrevia = previa.some((v) => v !== null && v !== 0);
  const vacia = m === "saldo" ? ahora.every((v) => v === null) : !hayPrevia && ahora.every((v) => v === 0);
  const final = m === "saldo" ? d.saldo.final : d.total[m];
  const finalAntes = m === "saldo" ? d.saldo_anterior?.final : d.total_anterior?.[m];

  // Las dos líneas de más no salen a la vez, como en la app: la proyección tapa la del anterior mientras se ve.
  const conPrevia = hayPrevia && verAntes && !proyecta;
  const larga = p && proyecta ? prolongar({ agrupacion: d.curva.agrupacion, tramos: d.total.tramos }, ahora, m === "saldo" ? d.saldo.final : null, p.dias, p[m].mas, hoy) : null;
  const n = Math.max(larga?.puntos.length ?? ahora.length, conPrevia ? previa.length : 0, 1);
  const conTramos = larga ? { ...d, total: { ...d.total, tramos: larga.tramos.map((x) => ({ ...x, ingresos: 0, gastos: 0, neto: 0, neto_acumulado: 0 })) } } : d;

  // Con qué se empezó: lo que había al cerrar el día de antes, y cuánto cambió desde entonces (EST-36).
  const inicio = m === "saldo" ? d.saldo.inicio : null;
  const frase = inicio === null ? null : esUnMes(periodo, d.limites) ? tv.empezasteMes(mesEnFrase(fecha(d.limites.desde)), money(inicio, d.divisa)) : tv.empezaste(money(inicio, d.divisa));
  const ultimo = p?.dias.at(-1);

  return (
    <>
      <div className="gg-cifra">
        <span className="amt gg-total">
          {(m === "saldo" ? d.saldo.aproximado : d.total.aproximado) ? "≈ " : ""}
          <Monto importe={final} divisa={d.divisa} tam="grande" />
        </span>
        {variaciones && !vacia && finalAntes != null ? <Cambio valor={variacion(final, finalAntes)} subir={m === "gastos" ? "peor" : "mejor"} /> : null}
        {m === "saldo" ? (
          frase && (
            <p className="gg-contra">
              <span className="amt-s">{frase}</span> {inicio === null ? null : sinComparar ? null : <Cambio valor={variacion(final, inicio)} subir="mejor" />}
            </p>
          )
        ) : variaciones ? (
          <Comparacion d={d} periodo={periodo} entero={antes ? (previa as number[]) : null} de={m} />
        ) : null}
      </div>
      {vacia ? null : (
        <div className="est-chips tnd-ver" role="group" aria-label={titulo[m]}>
          {hayPrevia ? (
            <button type="button" aria-pressed={conPrevia} onClick={() => (setVerAntes(!conPrevia), setProyectado(false))}>
              {verElAnterior(periodo, contra, d.calendario)}
            </button>
          ) : null}
          {finDeLaProyeccion(periodo, d.calendario) ? (
            <button type="button" aria-pressed={proyecta} aria-busy={cargando} onClick={() => setProyectado(!proyectado)}>
              {tf.verProyectado}
            </button>
          ) : null}
        </div>
      )}
      {vacia ? (
        <p className="empty">{te.vacio}</p>
      ) : n === 1 ? null : (
        <LineaContra
          titulo={titulo[m]}
          columna={tt.periodo}
          {...tramosDe(conTramos, conPrevia ? antes : null, periodo, n)}
          ahora={larga?.ahora ?? ahora}
          previa={conPrevia ? previa : null}
          proyectada={larga && { nombre: tFlujo.estimado, valores: larga.puntos }}
          formato={(v) => money(v, d.divisa)}
          alto={alto}
          clase={m === "saldo" ? "saldo" : m === "ingresos" ? "in" : "out"}
          promedio={m === "saldo" ? promedioDelSaldo(ahora, prefs().promedio) : null}
          leyenda
        />
      )}
      {larga && p && ultimo ? (
        <div className="tnd-cierre" role="status">
          <p>
            {AL_CIERRE[m](fmt({ day: "numeric", month: "long", ...(ultimo.slice(0, 4) !== hoy.slice(0, 4) ? { year: "numeric" } : {}) }).format(fecha(ultimo)))}{" "}
            <b className="amt">
              {p[m].aproximado ? "≈ " : ""}
              {money(larga.cierre, d.divisa)}
            </b>
          </p>
          <p className="est-nota">{FUENTE[p[m].fuente]}</p>
          {soloGastos ? null : <Ir href="/reportes?vista=flujo">{p.hay_plan ? tf.verPlan : tf.afinar}</Ir>}
        </div>
      ) : null}
      {fallo && !vacia ? <NoCargo onRetry={retry} /> : null}
      {m === "saldo" && saldoIgnora(filtros) ? <p className="est-nota">{tt.saldoNoCambia}</p> : null}
    </>
  );
}

const SUFIJO = { gastos: "Gastos", ingresos: "Ingresos", saldo: "Saldo" } as const;

/** Cada hallazgo con las frases de la app (`TrendsTabView.findingText`). */
function textoDe(f: FraseDeTendencias, m: Metrica, anterior: string, divisa: string): string {
  const de = SUFIJO[m];
  switch (f.de) {
    case "racha":
      return (f.sube ? tf[`rachaSube${de}`] : tf[`rachaBaja${de}`])(tf[f.unidad](f.periodos));
    case "comparacion":
      if (f.tipo === "sin_anterior") return tf.sinAnterior;
      if (f.tipo === "sube") return tf[`sube${de}`](f.porcentaje, anterior);
      if (f.tipo === "baja") return tf[`baja${de}`](f.porcentaje, anterior);
      return tf[`estable${de}`];
    case "flujo":
      if (f.tipo === "sin_ingresos") return tf.sinIngresos;
      return (f.tipo === "cubre" ? (f.enCurso ? tf.vaCubriendo : tf.cubre) : f.enCurso ? tf.noVaCubriendo : tf.noCubre)(f.porcentaje);
    case "dia": {
      const dia = diaSemana(f.dia, "long");
      const importe = money(f.importe, divisa);
      return f.tipo === "una" ? tt.masCaroUna(dia, importe) : f.tipo === "pocas" ? tt.masCaroPocas(dia, importe, f.veces) : tf.diaMasCaro(dia, importe);
    }
  }
}

/** «Tu mes en pocas palabras» (EST-13): por reglas para todos; con Pro, Yala IA lo redacta y sale solo (YAL-884). */
function PocasPalabras({ d, periodo, metrica, query, refresco }: { d: Data; periodo: Periodo; metrica: Metrica; query: string; refresco: number }) {
  const { soloGastos } = prefs();
  const clave = `${query}|${refresco}`;
  // Las rachas miran doce períodos atrás: llegan aparte y, si fallan, salen las demás frases.
  const [leida, setLeida] = useState<{ clave: string; h: HistoriaDeTendencias | null } | null>(null);
  useEffect(() => {
    let vivo = true;
    getJson<HistoriaDeTendencias>(`/api/estadisticas/tendencias/historia?${query}`).then(
      (h) => vivo && setLeida({ clave, h }),
      () => vivo && setLeida({ clave, h: null }),
    );
    return () => {
      vivo = false;
    };
  }, [query, clave]);
  if (d.movimientos < MINIMO_DE_MOVIMIENTOS) return <ResumenTendenciasIA consulta={query} />;
  if (leida?.clave !== clave) return <Skeleton />;

  const { hoy } = d.calendario;
  const top = d.semana.espera ? null : d.semana.mas_caro;
  const suyo = top && d.semana.dias.find((x) => x.dia === top.dia);
  const saldoAntes = d.saldo_anterior && d.saldo_anterior.valores.some((v) => v !== null) ? d.saldo_anterior.final : null;
  const frases = pocasPalabras({
    metrica,
    ahora: metrica === "saldo" ? d.saldo.final : d.total[metrica],
    antes: metrica === "saldo" ? saldoAntes : (d.total_anterior?.[metrica] ?? null),
    seCompara: d.anterior !== null,
    historia: leida.h,
    total: d.total,
    enCurso: d.limites.desde <= hoy && hoy <= d.limites.hasta,
    soloGastos,
    dia: top && suyo ? { dia: top.dia, tipo: top.tipo, importe: top.tipo === "una" ? top.importe : suyo.promedio, veces: suyo.veces } : null,
  });
  const solo = { pagina: "tendencias" as const, foto: { registros: d.movimientos, totales: [d.total.gastos, d.total.ingresos] }, registros: d.movimientos };
  if (frases.length === 0) return <ResumenTendenciasIA consulta={query} solo={solo} />;
  const anterior = d.anterior ? nombreDelAnterior(periodo, d.anterior, d.calendario) : "";
  return (
    <ResumenTendenciasIA
      consulta={query}
      solo={solo}
      titulo={enPocasPalabras(periodo)}
      reglas={
        <ul className="iai-lista">
          {frases.map((f) => (
            <Punto key={f.de} tono="neutral">
              <span className={f.de === "dia" ? "amt-s" : undefined}>{textoDe(f, metrica, anterior, d.divisa)}</span>
            </Punto>
          ))}
        </ul>
      }
    />
  );
}

function Leyenda({ de }: { de: readonly Serie[] }) {
  return (
    <div className="est-ley">
      {de.map((x) => (
        <span key={x.clase}>
          <i className={x.clase} style={x.color ? { background: x.color } : undefined} aria-hidden={true} /> {x.nombre}
        </span>
      ))}
    </div>
  );
}

function EntradasYSalidas({ tramos, agrupacion, d }: { tramos: readonly Pick<Tramo, "desde" | "hasta" | "ingresos" | "gastos">[] | null; agrupacion: Agrupacion; d: Data }) {
  const { soloGastos } = prefs();
  if (!tramos) return <Esperando alto={282} />;
  if (tramos.every((x) => x.ingresos === 0 && x.gastos === 0)) return <p className="empty">{te.vacio}</p>;
  // Seis meses cruzan de año casi siempre: el año solo se escribe si hay más de doce.
  const n = tramos.map((x) => nombres(x, agrupacion, tramos.length > 12));
  const series: Serie[] = [...(soloGastos ? [] : [{ nombre: t.est.entradas, valores: tramos.map((x) => x.ingresos), clase: "in" }]), { nombre: t.est.salidas, valores: tramos.map((x) => x.gastos), clase: "out" }];
  const promedios = soloGastos ? promedioDeBarras(series[0]!.valores.map((v) => v ?? 0), opcionesDePromedio(tramos, agrupacion)) : [];
  const actual = tramos.findIndex((x) => x.desde <= d.calendario.hoy && d.calendario.hoy <= x.hasta);
  return (
    <>
      {soloGastos ? null : <Leyenda de={series} />}
      <Barras titulo={tt.entradasYSalidas} columna={tt.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, d.divisa)} alto={282} fuerte={actual >= 0 ? actual : null} promedios={promedios} limpia />
    </>
  );
}

/** Lo que hace falta para la línea de promedio de unas barras: solo sale con un lado, el de «Solo gastos», como en la app. */
export const opcionesDePromedio = (tramos: readonly { desde: string }[], agrupacion: Agrupacion) => ({ modo: prefs().promedio, agrupacion, dias: tramos.map((x) => x.desde), primerDia: prefs().primerDia });

const Esperando = ({ alto }: { alto: number }): ReactNode => (
  <div aria-busy="true">
    <div className="skel" style={{ height: alto - 20 }} />
  </div>
);

/** «Día a día»: cuánto se gastó cada día, más fuerte cuanto más. Tocar uno abre sus registros. */
function Calendario({ d, mesEntero, onDia }: { d: Data; mesEntero: boolean; onDia: (dia: string) => void }) {
  const { huecos, celdas } = calendarioDeGasto(d.total.tramos, d.calendario, mesEntero);
  const largo = fmt({ weekday: "long", day: "numeric", month: "long" });
  return (
    <>
      <div className="est-calor">
        {Array.from({ length: 7 }, (_, i) => (
          <span key={i} className="est-ds" aria-hidden={true}>
            {fmt({ weekday: "narrow" }).format(new Date(2026, 2, d.calendario.primerDia + i))}
          </span>
        ))}
        {Array.from({ length: huecos }, (_, i) => (
          <span key={`h${i}`} aria-hidden={true} />
        ))}
        {celdas.map((c) => {
          const dentro = (
            <>
              <b>{Number(c.dia.slice(8, 10))}</b>
              {c.gasto > 0 ? <small className="est-m">{cifraCorta(c.gasto)}</small> : null}
            </>
          );
          const clase = `est-dia k${c.nivel}${c.dia === d.calendario.hoy ? " hoy" : ""}${c.futuro ? " futuro" : ""}`;
          return c.gasto > 0 ? (
            <button key={c.dia} type="button" className={clase} aria-label={`${largo.format(fecha(c.dia))}: ${money(c.gasto, d.divisa)}`} title={largo.format(fecha(c.dia))} onClick={() => onDia(c.dia)}>
              {dentro}
            </button>
          ) : (
            <span key={c.dia} className={clase}>
              {dentro}
            </span>
          );
        })}
      </div>
      <p className="est-escala" aria-hidden={true}>
        {tv.menos} <i className="k1" />
        <i className="k2" />
        <i className="k3" />
        <i className="k4" /> {tv.mas}
      </p>
    </>
  );
}

const NECESIDADES = ["esencial", "prioritaria", "opcional", "sin_clasificacion"] as const;

function Necesidades({ meses, divisa, hoy }: { meses: Estadisticas["necesidades_mes"] | null; divisa: string; hoy: string }) {
  if (!meses) return <Esperando alto={210} />;
  // «Sin clasificación», solo si hay algo así.
  const series: Serie[] = NECESIDADES.map((k) => ({ nombre: t.app.necesidades[k]!, valores: meses.map((x) => x[k]), clase: k, color: COLOR_NECESIDAD[k] })).filter((s, i) => i < 3 || s.valores.some((v) => (v ?? 0) > 0));
  if (series.every((s) => s.valores.every((v) => (v ?? 0) <= 0))) return <p className="empty">{te.vacio}</p>;
  const n = meses.map((x) => ({ largo: fmt({ month: "long", year: "numeric" }).format(fecha(`${x.mes}-01`)), corto: fmt({ month: "short" }).format(fecha(`${x.mes}-01`)).replace(".", "") }));
  const deCadaMes = meses.map((_, i) => series.reduce((s, x) => s + Math.max(0, x.valores[i] ?? 0), 0));
  const promedios = promedioDeBarras(deCadaMes, opcionesDePromedio(meses.map((x) => ({ desde: `${x.mes}-01` })), "mes"));
  const actual = meses.findIndex((x) => x.mes === hoy.slice(0, 7));
  return (
    <>
      <Apiladas titulo={tv.necesidadesMes} columna={tt.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, divisa)} alto={210} fuerte={actual >= 0 ? actual : null} promedios={promedios} />
      <Leyenda de={series} />
    </>
  );
}

/** Entradas y salidas de una serie (el total, una cuenta, una moneda): sus cifras y sus barras por tramo. */
function Flujo({ s, nombres: n, alto, agrupacion }: { s: SerieDe; agrupacion: Agrupacion; nombres: { largo: string; corto: string }[]; alto: number }) {
  const { soloGastos, variaciones } = prefs();
  const series: Serie[] = [
    ...(soloGastos ? [] : [{ nombre: t.est.entradas, valores: s.tramos.map((x) => x.ingresos), clase: "in" }]),
    { nombre: t.est.salidas, valores: s.tramos.map((x) => x.gastos), clase: "out" },
  ];
  const a = s.anterior;
  return (
    <>
      <div className="tnd-totales">
        {soloGastos ? null : (
          <span>
            ↗ {t.est.entradas}{" "}
            <b className="amt in">
              {s.aproximado ? "≈ " : ""}
              {money(s.ingresos, s.divisa)}
            </b>{" "}
            {variaciones && a ? <Cambio valor={variacion(s.ingresos, a.ingresos)} subir="mejor" /> : null}
          </span>
        )}
        <span>
          ↘ {t.est.salidas}{" "}
          <b className="amt">
            {s.aproximado ? "≈ " : ""}
            {money(s.gastos, s.divisa)}
          </b>{" "}
          {variaciones && a ? <Cambio valor={variacion(s.gastos, a.gastos)} subir="peor" /> : null}
        </span>
      </div>
      <Barras titulo={`${tt.entradasYSalidas} · ${s.nombre}`} columna={tt.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, s.divisa)} alto={alto} promedios={soloGastos ? promedioDeBarras(s.tramos.map((x) => x.gastos), opcionesDePromedio(s.tramos, agrupacion)) : []} />
      {soloGastos ? null : (
        <div className="tg-leyenda">
          <span>
            <i className="tg-p in" aria-hidden={true} /> {t.est.entradas}
          </span>
          <span>
            <i className="tg-p out" aria-hidden={true} /> {t.est.salidas}
          </span>
        </div>
      )}
    </>
  );
}

/** Los tramos con movimiento, el más reciente arriba. Cada cifra va entera: en el celular se parte en su línea. */
function Lista({ d, nombres: n }: { d: Data; nombres: { largo: string; corto: string }[] }) {
  const { soloGastos } = prefs();
  const filas = d.total.tramos.map((x, i) => ({ x, nombre: n[i]!.largo })).filter(({ x }) => x.ingresos !== 0 || x.gastos !== 0).reverse();
  const enCurso = (x: Tramo) => x.desde <= d.calendario.hoy && d.calendario.hoy <= x.hasta && d.agrupacion === "mes";
  return (
    <div>
      {filas.map(({ x, nombre }) => (
        <div className="row" key={x.desde}>
          <div className="t">
            <b>{nombre}</b>
            <span className="tnd-cifras">
              {soloGastos ? null : (
                <span>
                  {t.est.entradas} <span className="amt">{money(x.ingresos, d.divisa)}</span>
                </span>
              )}
              <span>
                {t.est.salidas} <span className="amt">{money(x.gastos, d.divisa)}</span>
              </span>
              {enCurso(x) ? <span>{t.est.mesEnCurso}</span> : null}
            </span>
          </div>
          {soloGastos ? <span className="amt">{money(x.gastos, d.divisa)}</span> : <span className={`amt${x.neto > 0 ? " in" : ""}`}>{money(x.neto, d.divisa, { sign: true })}</span>}
        </div>
      ))}
    </div>
  );
}

/** El gasto por día de la semana, como la tarjeta de la app (`WeekdaySpendingCard`, `WeekdayDataSufficiency`). */
function Semana({ d }: { d: Data }) {
  const s = d.semana;
  if (s.espera) {
    return (
      <Tarjeta titulo={tt.semanaTitulo}>
        <p className="tnd-espera">
          <b>{tt.esperaTitulo(fmt({ day: "numeric", month: "long" }).format(fecha(s.espera.listo)))}</b>
          <span>{tt.esperaCuerpo(s.espera.semanas)}</span>
        </p>
      </Tarjeta>
    );
  }
  const sinGasto = s.dias.every((x) => x.total === 0);
  const top = s.mas_caro;
  const frase =
    top === null
      ? null
      : top.tipo === "habitual"
        ? tt.masCaro[top.dia - 1]
        : top.tipo === "una"
          ? tt.masCaroUna(diaSemana(top.dia, "long"), money(top.importe, d.divisa))
          : tt.masCaroPocas(diaSemana(top.dia, "long"), money(top.promedio, d.divisa), top.veces);
  const destacado = top ? s.dias.findIndex((x) => x.dia === top.dia) : null;
  return (
    <Tarjeta titulo={tt.semanaTitulo} explica={[ta.semana]}>
      {sinGasto ? (
        <p className="empty">{t.est.sinGastosPeriodo}</p>
      ) : (
        <>
          <div className="est-sem">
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
            destacado={destacado !== null && destacado >= 0 ? destacado : null}
            alto={210}
            limpia
          />
          {frase ? <p className={`tnd-frase${top?.tipo === "habitual" ? "" : " amt-s"}`}>{frase}</p> : null}
        </>
      )}
    </Tarjeta>
  );
}
