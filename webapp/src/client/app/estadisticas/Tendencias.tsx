/**
 * Estadísticas › Tendencias (lote 12 de la auditoría del 16-dic-2026), con el período y los filtros de la pantalla:
 *
 * 1. El saldo de las cuentas en el tiempo, hasta «Tu saldo hoy» (o lo que entró, o lo que salió, acumulado en el período),
 *    con el anterior superpuesto en punteado.
 * 2. Entradas y salidas de cada día, semana, mes o año: en total, por cuenta y por moneda.
 * 3. Los mismos tramos en lista, el más reciente arriba; en el celular cada cifra se parte en su línea, no se corta.
 * 4. El gasto por día de la semana, con la espera de cuatro semanas y el día más caro de la app.
 *
 * Las cifras las calcula el servidor (`worker/lecturas/tendencias.ts`); aquí solo se pintan. Las gráficas, en `Grafica.tsx`.
 */
import { useCallback, useEffect, useState } from "react";
import { locale, texts } from "../../i18n";
import { deArea, TEXTOS } from "../../i18n/areas/comun";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import type { Agrupacion, Saldo, Serie as SerieTotal, SerieDe, Tendencias as Data, Tramo } from "../../../worker/lecturas/tendencias";
import type { TipoPeriodo } from "../../../worker/lecturas/periodos";
import { getJson } from "../api";
import { money } from "../format";
import { prefs } from "../preferencias";
import { Desactualizado, NoCargo, ultimoPedido } from "../Shell";
import { Variacion } from "./Distribucion";
import { Barras, Lineas, type Serie } from "./Grafica";
import "./tendencias.css";
import { ResumenTendenciasIA } from "../panel/InsightsIA";

const t = texts();
const tc = deArea(TEXTOS);

type Metrica = "saldo" | "ingresos" | "gastos";
type Vista = "total" | "cuenta" | "divisa";

/** `variationPct` del núcleo: sin anterior, no hay variación. */
const variacion = (actual: number, antes: number): number | null => (antes === 0 ? null : Math.round(((actual - antes) / Math.abs(antes)) * 10_000) / 100);

const fecha = (dia: string) => new Date(Number(dia.slice(0, 4)), Number(dia.slice(5, 7)) - 1, Number(dia.slice(8, 10)));
const fmt = (o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat(locale(), o);

/** Cómo se llama un tramo: entero (la cifra al tocar, la lista) y corto (el eje). */
function nombres(tr: Tramo, a: Agrupacion, conAnio: boolean): { largo: string; corto: string } {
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

/** «1–15 ene»: los días de un período, para la leyenda del anterior. */
function rango({ desde, hasta }: { desde: string; hasta: string }, hoy: string): string {
  const conAnio = desde.slice(0, 4) !== hoy.slice(0, 4) || hasta.slice(0, 4) !== desde.slice(0, 4);
  return fmt({ day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) }).formatRange(fecha(desde), fecha(hasta));
}

/** El nombre de un día de la semana (1 = domingo): el 1-mar-2026 fue domingo. */
const diaSemana = (n: number, estilo: "long" | "short") => fmt({ weekday: estilo }).format(new Date(2026, 2, n));

/** El botón del anterior dice qué se superpone, como la app (`stats.l11d.trends.showPrevious.*`). */
function verAnterior(tipo: TipoPeriodo): string {
  switch (tipo) {
    case "semana":
      return tt.verAnterior.semana;
    case "7dias":
      return tt.verAnterior.dias7;
    case "30dias":
      return tt.verAnterior.dias30;
    case "mes":
    case "pasado":
      return tt.verAnterior.mes;
    default:
      return tt.verAnterior.periodo;
  }
}

/** Lo acumulado de una métrica hasta el final de cada tramo. */
function acumulado(tramos: readonly Tramo[], m: "ingresos" | "gastos"): number[] {
  let s = 0;
  return tramos.map((x) => (s = Math.round((s + x[m]) * 100) / 100));
}

/** La línea de una métrica, su cifra y si va con «≈». El saldo es lo que hay en las cuentas; lo demás, lo del período. */
function curva(s: SerieTotal, saldo: Saldo, m: Metrica): { valores: (number | null)[]; final: number; aprox: boolean; vacio: boolean } {
  return m === "saldo"
    ? { valores: saldo.valores, final: saldo.final, aprox: saldo.aproximado, vacio: saldo.valores.every((v) => v === null) }
    : { valores: acumulado(s.tramos, m), final: s[m], aprox: s.aproximado, vacio: sinMovimientos(s) };
}

const sinMovimientos = (s: SerieTotal) => s.ingresos === 0 && s.gastos === 0 && s.tramos.every((x) => x.ingresos === 0 && x.gastos === 0);

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "35%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" style={{ height: 150 }} />
    </div>
  );
}

function Seg<T extends string>({ valor, opciones, etiqueta, onChange }: { valor: T; opciones: readonly [T, string][]; etiqueta: string; onChange: (v: T) => void }) {
  return (
    <div className="seg tnd-seg" role="group" aria-label={etiqueta} style={{ gridTemplateColumns: `repeat(${opciones.length}, 1fr)` }}>
      {opciones.map(([v, nombre]) => (
        <button key={v} type="button" aria-pressed={valor === v} onClick={() => onChange(v)}>
          {nombre}
        </button>
      ))}
    </div>
  );
}

export function Tendencias({ query, tipo, refresco }: { query: string; tipo: TipoPeriodo; refresco: number }) {
  const [leido, setLeido] = useState<{ query: string; d: Data } | null>(null);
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
  if (error && !d) return <NoCargo onRetry={load} />;
  if (!d) return <Skeleton />;
  return (
    <>
      {error ? <Desactualizado onRetry={load} /> : null}
      <Vista d={d} tipo={tipo} />
      {/* Parte 9 de la IA web: el resumen de Yala IA de estas gráficas, bajo demanda. */}
      <ResumenTendenciasIA consulta={query} />
    </>
  );
}

function Vista({ d, tipo }: { d: Data; tipo: TipoPeriodo }) {
  const { soloGastos, variaciones } = prefs();
  const [metrica, setMetrica] = useState<Metrica>(soloGastos ? "gastos" : "saldo");
  const [conAnterior, setConAnterior] = useState(false);
  const [vista, setVista] = useState<Vista>("total");
  const m: Metrica = soloGastos ? "gastos" : metrica;
  const hoy = d.calendario.hoy;
  const conAnio = d.limites.desde.slice(0, 4) !== d.limites.hasta.slice(0, 4);
  const tramos = d.total.tramos;
  const n = tramos.map((x) => nombres(x, d.agrupacion, conAnio));
  const vacio = sinMovimientos(d.total);

  const nombreMetrica: Record<Metrica, string> = { saldo: tt.saldo, ingresos: t.est.entradas, gastos: t.est.salidas };
  const ahora = curva(d.total, d.saldo, m);
  const { final } = ahora;
  const antes = d.total_anterior;
  const previa = antes && d.saldo_anterior && curva(antes, d.saldo_anterior, m);
  const comparable = previa && !previa.vacio ? previa : null;
  const series: Serie[] = [{ nombre: d.anterior && conAnterior ? rango(d.limites, hoy) : nombreMetrica[m], valores: ahora.valores, clase: m === "saldo" ? "saldo" : m === "ingresos" ? "in" : "out" }];
  if (previa && d.anterior && conAnterior) {
    const previo = previa.valores;
    const largo = Math.max(tramos.length, previo.length);
    series[0] = { ...series[0]!, valores: [...series[0]!.valores, ...Array<null>(largo - tramos.length).fill(null)] };
    series.push({ nombre: rango(d.anterior, hoy), valores: Array.from({ length: largo }, (_, i) => previo[i] ?? null), clase: "antes", punteada: true });
  }
  const etiquetasLinea = series[0]!.valores.map((_, i) => n[i]?.largo ?? (antes ? nombres(antes.tramos[i]!, d.agrupacion, true).largo : ""));
  const ejesLinea = series[0]!.valores.map((_, i) => n[i]?.corto ?? "");
  const aprox = ahora.aprox || d.total.aproximado;
  const sinConvertir = m === "saldo" ? Math.max(d.sin_convertir, d.saldo.sin_convertir) : d.sin_convertir;

  return (
    <>
      <section className="cd tnd" aria-label={nombreMetrica[m]}>
        {soloGastos ? (
          <h2>{t.est.salidas}</h2>
        ) : (
          <Seg<Metrica> valor={m} etiqueta={tt.saldo} onChange={setMetrica} opciones={[["saldo", tt.saldo], ["ingresos", t.est.entradas], ["gastos", t.est.salidas]]} />
        )}
        <div className="tnd-cifra">
          <b className={`amt${m === "ingresos" ? " in" : ""}`}>
            {ahora.aprox ? "≈ " : ""}
            {money(final, d.divisa)}
          </b>
          {variaciones && comparable && !ahora.vacio ? <Variacion valor={variacion(final, comparable.final)} subir={m === "gastos" ? "peor" : "mejor"} /> : null}
        </div>
        {ahora.vacio ? (
          <p className="empty">{te.vacio}</p>
        ) : (
          <Lineas titulo={nombreMetrica[m]} columna={tt.periodo} etiquetas={etiquetasLinea} ejes={ejesLinea} series={series} formato={(v) => money(v, d.divisa)} ajustada={m === "saldo"} />
        )}
        {d.anterior && antes ? (
          <div className="tnd-pie">
            {conAnterior ? (
              <div className="tg-leyenda">
                <span>
                  <i className={`tg-p ${series[0]!.clase}`} aria-hidden={true} /> {rango(d.limites, hoy)}
                </span>
                <span>
                  <i className="tg-p antes punteada" aria-hidden={true} /> {rango(d.anterior, hoy)}
                </span>
              </div>
            ) : null}
            <button className="btn-s tnd-antes" type="button" aria-pressed={conAnterior} onClick={() => setConAnterior(!conAnterior)}>
              {verAnterior(tipo)}
            </button>
          </div>
        ) : null}
      </section>

      <section className="cd tnd" aria-label={soloGastos ? t.est.salidas : tt.entradasYSalidas}>
        <h2>{soloGastos ? t.est.salidas : tt.entradasYSalidas}</h2>
        <Seg<Vista> valor={vista} etiqueta={tt.entradasYSalidas} onChange={setVista} opciones={[["total", tt.total], ["cuenta", tt.porCuenta], ["divisa", tt.porMoneda]]} />
        {vacio ? (
          <p className="empty">{te.vacio}</p>
        ) : vista === "total" ? (
          <Flujo s={{ ...d.total, id: "total", nombre: tt.total, divisa: d.divisa, anterior: antes && { ingresos: antes.ingresos, gastos: antes.gastos, neto: antes.neto } }} nombres={n} alto={170} />
        ) : (
          <div className="tnd-grupos">
            {(vista === "cuenta" ? d.por_cuenta : d.por_divisa).map((s) => (
              <div className="tnd-grupo" key={s.id}>
                <h3>{s.nombre}</h3>
                <Flujo s={s} nombres={n} alto={110} />
              </div>
            ))}
          </div>
        )}
      </section>

      {vacio ? null : <Lista d={d} nombres={n} />}

      <Semana d={d} />

      {aprox || d.semana.cifra_aproximada ? <p className="note-y">{t.est.aproximado}</p> : null}
      {sinConvertir > 0 ? <p className="note-y">{tc.movSinConvertir(sinConvertir)}</p> : null}
      {d.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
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
            {variaciones && a ? <Variacion valor={variacion(s.ingresos, a.ingresos)} subir="mejor" /> : null}
          </span>
        )}
        <span>
          ↘ {t.est.salidas}{" "}
          <b className="amt">
            {s.aproximado ? "≈ " : ""}
            {money(s.gastos, s.divisa)}
          </b>{" "}
          {variaciones && a ? <Variacion valor={variacion(s.gastos, a.gastos)} subir="peor" /> : null}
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
    <section className="cd tnd-lista" aria-label={tt.entradasYSalidas}>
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
    </section>
  );
}

/** El gasto por día de la semana, como la tarjeta de la app (`WeekdaySpendingCard`, `WeekdayDataSufficiency`). */
function Semana({ d }: { d: Data }) {
  const s = d.semana;
  if (s.espera) {
    return (
      <section className="cd tnd" aria-label={tt.semanaTitulo}>
        <h2>{tt.semanaTitulo}</h2>
        <p className="tnd-espera">
          <b>{tt.esperaTitulo(fmt({ day: "numeric", month: "long" }).format(fecha(s.espera.listo)))}</b>
          <span>{tt.esperaCuerpo(s.espera.semanas)}</span>
        </p>
      </section>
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
    <section className="cd tnd" aria-label={tt.semanaTitulo}>
      <h2>{tt.semanaTitulo}</h2>
      {sinGasto ? (
        <p className="empty">{t.est.sinGastosPeriodo}</p>
      ) : (
        <>
          <div className="tnd-cifra">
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
            alto={140}
          />
          {frase ? <p className="tnd-frase">{frase}</p> : null}
        </>
      )}
    </section>
  );
}
