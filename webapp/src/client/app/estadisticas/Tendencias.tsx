/**
 * Estadísticas › Tendencias, con el período y los filtros de la pantalla:
 *
 * 1. El saldo (o lo que entró, o lo que salió, acumulado) contra el período anterior entero, como «Gastos de diciembre».
 * 2. «Entradas y salidas» de los últimos seis meses (en un período largo, sus propios meses o años), por cuenta y por moneda.
 * 3. «Día a día», el calendario de gasto; donde el servidor agrupa por meses o años, su lista.
 * 4. El gasto por día de la semana, con la espera de cuatro semanas y el día más caro de la app.
 * 5. Las necesidades de los últimos seis meses.
 *
 * Las cifras las calcula el servidor (`worker/lecturas/tendencias.ts` y, los seis meses, `estadisticas.ts`); aquí se pintan.
 */
import { useCallback, useEffect, useState, type ReactNode } from "react";
import { locale, texts } from "../../i18n";
import { deArea, TEXTOS } from "../../i18n/areas/comun";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tEstVistas as tv } from "../../i18n/areas/estadisticas-vistas";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import type { Agrupacion, SerieDe, Tendencias as Data, Tramo } from "../../../worker/lecturas/tendencias";
import { escribirPeriodo, type Periodo } from "../../../worker/lecturas/periodos";
import { getJson, type Filtros } from "../api";
import { COLOR_NECESIDAD } from "../FilaRegistro";
import { money } from "../format";
import { Monto } from "../Monto";
import { Comparacion, tramosDe } from "../panel/GraficaGasto";
import { acumulado, anteriorEntero, esUnMes } from "../panel/gasto";
import { ResumenTendenciasIA } from "../panel/InsightsIA";
import { mesEnFrase, prefs } from "../preferencias";
import { cifraCorta } from "../registro";
import { Desactualizado, NoCargo, ultimoPedido } from "../Shell";
import { calendarioDeGasto } from "./calculos";
import { Cambio } from "./Distribucion";
import { Apiladas, Barras, type Serie } from "./Grafica";
import { LineaContra } from "./LineaContra";
import { Chips, Tarjeta } from "./Piezas";
import type { Estadisticas } from "./tipos";
import "./tendencias.css";

const t = texts();
const tc = deArea(TEXTOS);

type Metrica = "saldo" | "ingresos" | "gastos";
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
const manana = (dia: string) => new Date(Date.UTC(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)) + 1)).toISOString().slice(0, 10);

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
    const entero = d && anteriorEntero(resto.periodo, d.calendario);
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
      <Vista d={d} antes={antes?.de === query && antes.d.agrupacion === d.agrupacion ? antes.d : null} {...resto} />
      {/* Parte 9 de la IA web: el resumen de Yala IA de estas gráficas, bajo demanda. */}
      <ResumenTendenciasIA consulta={query} />
    </>
  );
}

function Vista({ d, antes, periodo, filtros, seis, onDia }: Entrada & { d: Data; antes: Data | null }) {
  const { soloGastos } = prefs();
  const [vista, setVista] = useState<Vista>("total");
  const conAnio = d.limites.desde.slice(0, 4) !== d.limites.hasta.slice(0, 4);
  const n = d.total.tramos.map((x) => nombres(x, d.agrupacion, conAnio));
  const vacio = sinMovimientos(d.total);
  const porDia = d.agrupacion === "dia";
  const titulo = soloGastos ? t.est.salidas : tt.entradasYSalidas;

  return (
    <div className="est-t">
      <Grande d={d} antes={antes} periodo={periodo} filtros={filtros} />

      <div className="est-par">
        <Tarjeta titulo={titulo} lado={<Chips<Vista> valor={vista} etiqueta={titulo} onChange={setVista} opciones={[["total", tt.total], ["cuenta", tt.porCuenta], ["divisa", tt.porMoneda]]} />}>
          {vista !== "total" ? (
            vacio ? (
              <p className="empty">{te.vacio}</p>
            ) : (
              <div className="tnd-grupos">
                {(vista === "cuenta" ? d.por_cuenta : d.por_divisa).map((s) => (
                  <div className="tnd-grupo" key={s.id}>
                    <h3>{s.nombre}</h3>
                    <Flujo s={s} nombres={n} alto={110} />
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
          <Tarjeta titulo={tv.diaADia}>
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
        <Tarjeta titulo={tv.necesidadesMes}>
          <Necesidades meses={seis?.necesidades_mes ?? null} divisa={d.divisa} hoy={d.calendario.hoy} />
        </Tarjeta>
      </div>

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

function Grande({ d, antes, periodo, filtros }: { d: Data; antes: Data | null; periodo: Periodo; filtros: Filtros }) {
  const { soloGastos, variaciones } = prefs();
  const [metrica, setMetrica] = useState<Metrica>("saldo");
  const m: Metrica = soloGastos ? "gastos" : metrica;
  const titulo: Record<Metrica, string> = { saldo: tv.tuSaldo, ingresos: tv.loQueEntro, gastos: tv.loQueSalio };
  const tramosAntes = antes?.total.tramos ?? d.total_anterior?.tramos ?? [];
  const ahora = m === "saldo" ? d.saldo.valores : acumulado(d.total.tramos, m);
  const previa: readonly (number | null)[] = m === "saldo" ? (antes?.saldo ?? d.saldo_anterior)?.valores ?? [] : acumulado(tramosAntes, m);
  const conPrevia = previa.some((v) => v !== null && v !== 0);
  const vacia = m === "saldo" ? ahora.every((v) => v === null) : !conPrevia && ahora.every((v) => v === 0);
  const n = Math.max(ahora.length, conPrevia ? previa.length : 0, 1);
  const final = m === "saldo" ? d.saldo.final : d.total[m];
  const finalAntes = m === "saldo" ? d.saldo_anterior?.final : d.total_anterior?.[m];

  // Con qué se empezó: lo que había al cerrar el anterior, si termina justo antes de este.
  const cierre = antes ? { dia: antes.limites.hasta, saldo: antes.saldo } : d.anterior && d.saldo_anterior ? { dia: d.anterior.hasta, saldo: d.saldo_anterior } : null;
  const inicio = m === "saldo" && cierre && manana(cierre.dia) === d.limites.desde && cierre.saldo.valores.some((v) => v !== null) ? money(cierre.saldo.final, d.divisa) : null;
  const frase = inicio === null ? null : esUnMes(periodo, d.limites) ? tv.empezasteMes(mesEnFrase(fecha(d.limites.desde)), inicio) : tv.empezaste(inicio);

  return (
    <Tarjeta
      titulo={titulo[m]}
      lado={soloGastos ? null : <Chips<Metrica> valor={m} etiqueta={titulo[m]} onChange={setMetrica} opciones={[["saldo", tt.saldo], ["ingresos", t.est.entradas], ["gastos", t.est.salidas]]} />}
    >
      <div className="gg-cifra">
        <span className="amt gg-total">
          {(m === "saldo" ? d.saldo.aproximado : d.total.aproximado) ? "≈ " : ""}
          <Monto importe={final} divisa={d.divisa} tam="grande" />
        </span>
        {variaciones && !vacia && finalAntes != null ? <Cambio valor={variacion(final, finalAntes)} subir={m === "gastos" ? "peor" : "mejor"} /> : null}
        {m === "saldo" ? frase && <p className="gg-contra amt-s">{frase}</p> : variaciones ? <Comparacion d={d} periodo={periodo} entero={antes ? (previa as number[]) : null} de={m} /> : null}
      </div>
      {vacia ? (
        <p className="empty">{te.vacio}</p>
      ) : n === 1 ? null : (
        <LineaContra
          titulo={titulo[m]}
          columna={tt.periodo}
          {...tramosDe(d, antes, periodo, n)}
          ahora={ahora}
          previa={conPrevia ? previa : null}
          formato={(v) => money(v, d.divisa)}
          alto={260}
          clase={m === "saldo" ? "saldo" : m === "ingresos" ? "in" : "out"}
          leyenda
        />
      )}
      {m === "saldo" && saldoIgnora(filtros) ? <p className="est-nota">{tt.saldoNoCambia}</p> : null}
    </Tarjeta>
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
  const actual = tramos.findIndex((x) => x.desde <= d.calendario.hoy && d.calendario.hoy <= x.hasta);
  return (
    <>
      {soloGastos ? null : <Leyenda de={series} />}
      <Barras titulo={tt.entradasYSalidas} columna={tt.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, d.divisa)} alto={282} fuerte={actual >= 0 ? actual : null} limpia />
    </>
  );
}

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
  const actual = meses.findIndex((x) => x.mes === hoy.slice(0, 7));
  return (
    <>
      <Apiladas titulo={tv.necesidadesMes} columna={tt.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, divisa)} alto={210} fuerte={actual >= 0 ? actual : null} />
      <Leyenda de={series} />
    </>
  );
}

/** Entradas y salidas de una serie (el total, una cuenta, una moneda): sus cifras y sus barras por tramo. */
function Flujo({ s, nombres: n, alto }: { s: SerieDe; nombres: { largo: string; corto: string }[]; alto: number }) {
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
      <Barras titulo={`${tt.entradasYSalidas} · ${s.nombre}`} columna={tt.periodo} etiquetas={n.map((x) => x.largo)} ejes={n.map((x) => x.corto)} series={series} formato={(v) => money(v, s.divisa)} alto={alto} />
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
    <Tarjeta titulo={tt.semanaTitulo}>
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
