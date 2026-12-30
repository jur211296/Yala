/**
 * La pestaña «Estadísticas» de un grupo, su presupuesto y el CSV (lote 20 de la auditoría del 16-dic-2026). Es la
 * `GroupStatsView` de la app: período, divisa («Todas» con varias), «Total gastado» y «Mi parte» por divisa, «¿Quién puso
 * más?», las categorías en una dona y la tendencia mensual en barras.
 *
 * Las cifras salen de `estadisticasDeGrupo` (`worker/lecturas/grupoEstadisticas.ts`, el port de `GroupStatsViewModel`),
 * que corre aquí porque el período depende del «hoy» de quien mira; las tasas a la divisa del grupo las manda el servidor.
 * La tarjeta del presupuesto va arriba de «Gastos», como en la app (`GroupRecordsView.budgetCard`); su cálculo es del
 * servidor. Las gráficas son SVG propio, con su tabla para lectores de pantalla.
 */
import { useMemo, useState, type ReactNode } from "react";
import { Download, Share2, TriangleAlert } from "lucide-react";
import { locale, localeNumeros, texts } from "../i18n";
import { tGrupoEst as te } from "../i18n/areas/grupo-estadisticas";
import {
  conversorDeTasas,
  antiguosPrimero,
  csvDeGrupos,
  estadisticasDeGrupo,
  PERIODOS_GRUPO,
  type CategoriaDeGrupo,
  type EstadisticasDeGrupo,
  type GastoParaEstadisticas,
  type TextosDelCsv,
  type PeriodoGrupo,
  type PresupuestoDeGrupo,
  type QuienPuso,
  type SeleccionDivisa,
} from "../../worker/lecturas/grupoEstadisticas";
import type { LatestConverter } from "../../../../shared-core/src/logic/groupBalances";
import { diaDe, type GrupoDetalle } from "./api";
import { simboloPorNombre, useCategorias } from "./categorias";
import { money, moneyCompleto, todayKey } from "./format";
import { Barras } from "./estadisticas/Grafica";
import "./estadisticas/tendencias.css";
import "./grupo-estadisticas.css";

const t = texts();

/** «3 meses», «3 months», «3 Monate»…: el número y la unidad, como los escribe el idioma. */
function meses(n: number): string {
  return new Intl.NumberFormat(locale(), { style: "unit", unit: "month", unitDisplay: "long" }).format(n);
}

const NOMBRE_PERIODO: Record<PeriodoGrupo, string> = {
  thisMonth: te.esteMes,
  last3Months: meses(3),
  last6Months: meses(6),
  thisYear: te.esteAno,
  allTime: te.todo,
};

/** La paleta de respaldo de la app para una categoría que no está entre las tuyas (`GroupStatsViewModel.fallbackPalette`). */
const PALETA = ["#6366F1", "#EC4899", "#06B6D4", "#F59E0B", "#10B981", "#8B5CF6", "#EF4444", "#14B8A6"];

function nombreDe(n: string): string {
  if (n === "__deleted_user__") return t.grp.usuarioEliminado;
  return n || te.sinNombre;
}

const aprox = (s: string, si: boolean) => (si ? `≈ ${s}` : s);

// ─── Presupuesto ───────────────────────────────────────────────────────────────────────────────────────────────

/** El presupuesto del grupo en lectura: «gastado de tope», lo que queda o cuánto se pasaron, y la barra. */
export function PresupuestoDelGrupo({ p }: { p: PresupuestoDeGrupo }) {
  const ancho = Math.max(0, Math.min(100, p.porcentaje));
  // El «≈» va solo en el gastado: el tope lo fijó un admin en la divisa del grupo y es exacto.
  const gastado = aprox(money(p.gastado, p.divisa), p.estimado);
  return (
    <section className="cd gest-bud" aria-label={te.presupuesto}>
      <div className="gest-bud-h">
        <span>{te.presupuesto}</span>
        <span className={p.pasado ? "gest-pasado" : undefined}>
          {p.pasado ? <TriangleAlert aria-hidden={true} focusable={false} /> : null}
          {p.pasado ? te.sePasaron(money(p.exceso, p.divisa)) : te.quedan(money(p.queda, p.divisa))}
        </span>
      </div>
      <b className="gest-bud-c">{te.deLimite(gastado, money(p.limite, p.divisa))}</b>
      <div
        className={`bar gest-bar${p.pasado ? " over" : p.porcentaje >= 100 ? " lleno" : ""}`}
        role="meter"
        aria-label={te.presupuesto}
        aria-valuemin={0}
        aria-valuemax={100}
        aria-valuenow={Math.round(ancho)}
        aria-valuetext={te.deLimite(gastado, money(p.limite, p.divisa))}
      >
        <i style={{ width: `${ancho}%` }} />
      </div>
      {p.estimado ? <p className="gest-nota">{te.presupuestoConvertido}</p> : null}
    </section>
  );
}

// ─── CSV ───────────────────────────────────────────────────────────────────────────────────────────────────────

const TEXTOS_CSV: TextosDelCsv = {
  cabeceras: [te.csvGrupo, te.csvTipo, te.csvFecha, te.csvDescripcion, te.csvDe, te.csvPara, te.csvPagoPor, te.csvMonto, te.csvMiParte, te.csvDivisa],
  gasto: te.csvGasto,
  pago: te.csvPago,
  miBalance: te.csvMiBalance,
  nombre: nombreDe,
};

/** El CSV de grupos de la app, con uno o con todos. Se arma aquí, sin pasar por el servidor. */
export function csvDeVarios(grupos: readonly Pick<GrupoDetalle, "nombre" | "yo" | "gastos" | "pagos" | "miBalance">[]): string {
  return csvDeGrupos(
    grupos.map((g) => ({
      grupo: g.nombre,
      gastos: [...g.gastos].sort(antiguosPrimero).map((x) => ({ dia: diaDe(x.fecha), descripcion: x.descripcion, pagadoPor: x.pagadoPor, importe: x.importe, miParte: x.miParte ?? null, divisa: x.divisa })),
      pagos: [...g.pagos].sort(antiguosPrimero).map((p) => ({ dia: diaDe(p.fecha), de: p.de, a: p.a, importe: p.importe, divisa: p.divisa })),
      miBalance: g.miBalance,
      esMiembro: !!g.yo,
    })),
    TEXTOS_CSV,
  );
}

export const csvDelGrupo = (data: GrupoDetalle): string => csvDeVarios([data]);

/** El nombre del archivo: el del grupo sin lo que un sistema de archivos no acepta, y el día. */
export function archivoDelGrupo(nombre: string, extension: string): string {
  const limpio = nombre.replace(/[\\/:*?"<>|\u0000-\u001f]+/g, " ").trim().slice(0, 60) || t.app.grupos;
  return `Yala_${limpio}_${todayKey()}.${extension}`;
}

/** Descarga un archivo armado aquí, sin pasar por el servidor. */
export function descargarArchivo(nombre: string, contenido: BlobPart, tipo: string): void {
  const url = URL.createObjectURL(new Blob([contenido], { type: tipo }));
  const a = document.createElement("a");
  a.href = url;
  a.download = nombre;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1_000);
}

// ─── Gráficas ──────────────────────────────────────────────────────────────────────────────────────────────────

function mesLargo(mes: string): string {
  const [y, m] = mes.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric" }).format(new Date(y ?? 1970, (m ?? 1) - 1, 1));
}
function mesCorto(mes: string): string {
  const [y, m] = mes.split("-").map(Number);
  return new Intl.DateTimeFormat(locale(), { month: "short" }).format(new Date(y ?? 1970, (m ?? 1) - 1, 1));
}

/** «¿Quién puso más?»: una barra por persona, la más alta llena. Es una lista: se lee sin tabla aparte. */
function QuienPusoMas({ lista, divisa, nombre, titulo }: { lista: QuienPuso[]; divisa: string; nombre: (clave: string) => string; titulo: string }) {
  if (lista.length === 0) return null;
  const max = Math.max(...lista.map((q) => q.total), 0.01);
  return (
    <section className="cd gest-quien" aria-label={titulo}>
      <h2>{titulo}</h2>
      <ul>
        {lista.map((q) => (
          <li key={q.clave}>
            <span className="gest-quien-t">
              <b>{nombre(q.clave)}</b>
              <span className="amt">{money(q.total, divisa)}</span>
            </span>
            <span className="bar" aria-hidden="true">
              <i style={{ width: `${Math.max(2, (q.total / max) * 100)}%` }} />
            </span>
          </li>
        ))}
      </ul>
    </section>
  );
}

/** La dona en SVG: un arco por categoría, con una raya de separación. */
function Dona({ trozos }: { trozos: { color: string; porcentaje: number }[] }) {
  const r = 52;
  const c = 2 * Math.PI * r;
  const suma = trozos.reduce((n, x) => n + Math.max(0, x.porcentaje), 0) || 1;
  const raya = trozos.length > 1 ? 1.5 : 0;
  let acc = 0;
  return (
    <svg className="gest-dona" viewBox="0 0 128 128" width={128} height={128} aria-hidden={true} focusable={false}>
      <circle cx={64} cy={64} r={r} className="gest-dona-fondo" />
      {trozos.map((x, i) => {
        const largo = (Math.max(0, x.porcentaje) / suma) * c;
        const el = (
          <circle
            key={i}
            cx={64}
            cy={64}
            r={r}
            stroke={x.color}
            strokeDasharray={`${Math.max(0, largo - raya)} ${c}`}
            strokeDashoffset={-acc}
            transform="rotate(-90 64 64)"
          />
        );
        acc += largo;
        return el;
      })}
    </svg>
  );
}

function Categorias({ lista, divisa, convertido }: { lista: CategoriaDeGrupo[]; divisa: string; convertido: boolean }) {
  const cats = useCategorias();
  if (lista.length === 0) return null;
  const nombre = (c: CategoriaDeGrupo) => c.nombre ?? te.sinCategoria;
  const conColor = lista.map((c, i) => ({ c, color: simboloPorNombre(cats, c.nombre, { primero: "subcategoria", color: PALETA[i % PALETA.length] }).color }));
  // Todo sin categoría: la dona de un trozo no dice nada; la app enseña la pista.
  const sinNinguna = lista.length === 1 && lista[0]!.nombre === null;
  return (
    <section className="cd gest-cat" aria-labelledby="gest-cat-h">
      <h2 id="gest-cat-h">{te.categorias}</h2>
      {sinNinguna ? (
        <p className="empty">{te.asignaCategorias}</p>
      ) : (
        <div className="gest-cat-c">
          <Dona trozos={conColor.map(({ c, color }) => ({ color, porcentaje: c.porcentaje }))} />
          <table className="gest-cat-t">
            <caption className="solo-lectores">{te.categorias}</caption>
            <tbody>
              {conColor.map(({ c, color }) => (
                <tr key={c.nombre ?? ""}>
                  <th scope="row">
                    <i style={{ background: color }} aria-hidden="true" />
                    {nombre(c)}
                  </th>
                  <td className="gest-pct">{new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 0 }).format(c.porcentaje)}%</td>
                  <td className="amt">{aprox(money(c.importe, divisa), convertido)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {convertido ? <p className="gest-nota">{te.convertidoA(divisa)}</p> : null}
    </section>
  );
}

function Tendencia({ meses, divisa, titulo }: { meses: { mes: string; total: number }[]; divisa: string; titulo: string }) {
  if (meses.length === 0) return null;
  return (
    <section className="cd gest-tend" aria-label={titulo}>
      <h2>{titulo}</h2>
      <Barras
        titulo={titulo}
        columna={te.periodo}
        etiquetas={meses.map((m) => mesLargo(m.mes))}
        ejes={meses.map((m) => mesCorto(m.mes))}
        series={[{ nombre: te.totalGastado, valores: meses.map((m) => m.total), clase: "out" }]}
        formato={(v) => money(v, divisa)}
      />
    </section>
  );
}

// ─── La pestaña ────────────────────────────────────────────────────────────────────────────────────────────────

/** Los gastos del detalle, como los lee el cálculo. */
export function gastosParaEstadisticas(data: GrupoDetalle) {
  return data.gastos.map((g) => ({
    id: g.id,
    importe: g.importe,
    divisa: g.divisa,
    dia: diaDe(g.fecha),
    pagadoPor: g.pagadoPorClave ?? g.pagadoPor,
    categoria: g.categoria,
    saldoInicial: g.saldoInicial,
    miParte: g.miParte ?? null,
  }));
}

/** Las estadísticas de un grupo, con sus acciones encima. */
export function EstadisticasDelGrupo({ data, onResumen }: { data: GrupoDetalle; onResumen: () => void }) {
  const [aviso, setAviso] = useState<string | null>(null);
  const divisaGrupo = data.divisa ?? data.gastos[0]?.divisa ?? "";
  const gastos = useMemo(() => gastosParaEstadisticas(data), [data]);
  const convertir = useMemo(() => conversorDeTasas(data.tasas ?? {}, divisaGrupo), [data.tasas, divisaGrupo]);
  // «Tú» para ti, como el resto de Grupos (`GroupStatsViewModel.memberDisplayName`); el nombre para los demás.
  const nombres = useMemo(() => {
    const m = new Map<string, string>();
    for (const g of data.gastos) {
      const k = g.pagadoPorClave ?? g.pagadoPor;
      if (!m.has(k)) m.set(k, g.pagadoPor);
    }
    return m;
  }, [data.gastos]);
  const nombre = (clave: string) => (clave === data.yo ? t.grp.tu : nombreDe(nombres.get(clave) ?? ""));
  const exportar = () => {
    descargarArchivo(archivoDelGrupo(data.nombre, "csv"), `\uFEFF${csvDelGrupo(data)}`, "text/csv;charset=utf-8");
    setAviso(t.csv.listo(data.gastos.length + data.pagos.length));
  };
  return (
    <PanelDeEstadisticas gastos={gastos} divisaGrupo={divisaGrupo} yo={data.yo || null} destino={data.divisaPrincipal ?? undefined} convertir={convertir} nombre={nombre}>
      <div className="gest-acc">
        {!data.resumen.vacio ? (
          <button className="btn-s" type="button" onClick={onResumen}>
            <Share2 aria-hidden={true} focusable={false} />
            {te.compartirResumen}
          </button>
        ) : null}
        {data.gastos.length + data.pagos.length > 0 ? (
          <button className="btn-s" type="button" onClick={exportar}>
            <Download aria-hidden={true} focusable={false} />
            {t.csv.exportar}
          </button>
        ) : null}
        {aviso ? (
          <span className="ok-line" role="status">
            {aviso}
          </span>
        ) : null}
      </div>
    </PanelDeEstadisticas>
  );
}

/** Período, divisa, totales, quién puso más, categorías y tendencia de unos gastos: los de un grupo o los que tienes con una persona. */
export function PanelDeEstadisticas({ gastos, divisaGrupo, yo, destino, convertir, nombre, rotuloTotal = te.totalGastado, extra, children }: {
  gastos: GastoParaEstadisticas[];
  divisaGrupo: string;
  yo: string | null;
  destino?: string;
  convertir: LatestConverter;
  nombre: (clave: string) => string;
  rotuloTotal?: string;
  /** Otra sección, debajo de los totales. */
  extra?: ReactNode;
  /** Las acciones, encima de todo. */
  children?: ReactNode;
}) {
  const [periodo, setPeriodo] = useState<PeriodoGrupo>("allTime");
  const [pedida, setPedida] = useState<SeleccionDivisa | null>(null);
  const est: EstadisticasDeGrupo = useMemo(
    () => estadisticasDeGrupo({ gastos, divisaGrupo, yo, destino }, { periodo, seleccion: pedida, hoy: todayKey(), convertir }),
    [gastos, divisaGrupo, yo, destino, convertir, periodo, pedida],
  );
  const sel = est.seleccion;

  return (
    <div className="gest">
      {children}

      <div className="psegs gest-per" role="group" aria-label={te.periodo}>
        {PERIODOS_GRUPO.map((p) => (
          <button key={p} type="button" className="pseg" aria-pressed={periodo === p} onClick={() => setPeriodo(p)}>
            {NOMBRE_PERIODO[p]}
          </button>
        ))}
      </div>
      {est.divisas.length > 1 ? (
        <div className="psegs gest-div" role="group" aria-label={te.divisa}>
          <button type="button" className="pseg" aria-pressed={sel.todas} onClick={() => setPedida({ todas: true })}>
            {te.todas}
          </button>
          {est.divisas.map((d) => (
            <button key={d} type="button" className="pseg" aria-pressed={!sel.todas && sel.divisa === d} onClick={() => setPedida({ todas: false, divisa: d })}>
              {d}
            </button>
          ))}
        </div>
      ) : null}

      {!est.hayGastos ? (
        <section className="cd">
          <p className="empty">{te.sinGastos}</p>
        </section>
      ) : (
        <>
          <div className="gest-tarjetas">
            <section className="cd gest-kpi" aria-label={rotuloTotal}>
              <span>{rotuloTotal}</span>
              {est.totales.map((x) => (
                <b key={x.divisa} className="amt">
                  {moneyCompleto(x.total, x.divisa)}
                </b>
              ))}
              <small>{NOMBRE_PERIODO[periodo]}</small>
            </section>
            {yo ? (
              <section className="cd gest-kpi" aria-label={te.miParte}>
                <span>{te.miParte}</span>
                {est.misPartes.length === 0 ? <b className="amt">{money(0, sel.todas ? divisaGrupo : sel.divisa)}</b> : null}
                {est.misPartes.map((x) => (
                  <b key={x.divisa} className="amt">
                    {money(x.importe, x.divisa)}
                  </b>
                ))}
                <small>{te.miParteAyuda}</small>
              </section>
            ) : null}
          </div>
          {extra}

          {sel.todas ? (
            <>
              <Categorias lista={est.categorias} divisa={est.destino} convertido={est.convertido} />
              {est.porDivisa.map((p) => (
                <div key={p.divisa} className="gest-pag">
                  <QuienPusoMas lista={p.quienPuso} divisa={p.divisa} nombre={nombre} titulo={`${te.quienPuso} · ${p.divisa}`} />
                  <Tendencia meses={p.porMes} divisa={p.divisa} titulo={`${te.tendencia} · ${p.divisa}`} />
                </div>
              ))}
            </>
          ) : (
            <>
              <QuienPusoMas lista={est.quienPuso} divisa={sel.divisa} nombre={nombre} titulo={te.quienPuso} />
              <Categorias lista={est.categorias} divisa={est.destino} convertido={false} />
              <Tendencia meses={est.porMes} divisa={sel.divisa} titulo={te.tendencia} />
            </>
          )}
        </>
      )}
    </div>
  );
}
