/**
 * Tus divisas y el tipo de cambio (lote 23 de la auditoría del 16-dic-2026). Tres piezas:
 *
 * - **«Moneda y tipo de cambio» en Ajustes** (`SeccionMonedas`): la principal y las secundarias, que se eligen en sus hojas
 *   (`ElegirMoneda.tsx`, YAL-859), y la tabla de tasas en la suya (`ExchangeRatesSheet` de la app), con buscador, la fecha de la última actualización y el porqué de cada «≈».
 * - **La tarjeta «Tipo de cambio» del Panel** (`TarjetaTipoCambio`, `ExchangeRateWidget`): la tasa de hoy de cada divisa
 *   y su gráfica en el período del Panel. Con una sola divisa no sale.
 * - **La ganancia o pérdida por tipo de cambio** (`TarjetaCambiaria`, `FXPnLCard`), debajo del saldo, y su detalle por
 *   divisa en una hoja (`FXPnLDetailSheet`). Solo sale si pasa el umbral de la app; con la «X» se va hasta que la tasa se mueva
 *   un 2 % (`cierreDeCambio.ts`).
 *
 * La gráfica es propia y no la `Lineas` de Estadísticas: aquélla arranca en cero, y unas tasas que se mueven entre 3,70 y
 * 3,80 saldrían planas. Ésta ajusta el eje a lo que hay, como la app (`calculateYDomain`), y lleva su tabla. Al pasar por ella, o con las
 * flechas, dice la tasa de ese día (PANEL-18); las dos monedas se ven siempre.
 */
import { useEffect, useId, useMemo, useState, type ReactNode } from "react";
import { ArrowLeftRight, ChevronRight, Coins, Globe2, X } from "lucide-react";
import { lang, locale, localeNumeros, texts } from "../i18n";
import { tDivisas as td } from "../i18n/areas/divisas";
import { tAyudas } from "../i18n/areas/estadisticas-ayudas";
import { tAyudasPanel as tap } from "../i18n/areas/panel-ayudas";
import type { ResumenCambio } from "../../worker/lecturas/cambio";
import type { Divisas as DatosDivisas, Motivo, SerieDivisas, Tasa } from "../../worker/lecturas/divisas";
import type { Preferencias } from "../../worker/lecturas/preferencias";
import { escribirPeriodo, type Periodo } from "../../worker/lecturas/periodos";
import { getJson } from "./api";
import { alVolver, cerrar, guardarCierre, leerCierre, oculta, type CierreDeCambio } from "./cierreDeCambio";
import { money } from "./format";
import { HojaPrincipal, HojaSecundarias } from "./ElegirMoneda";
import { useActivo } from "./estadisticas/Grafica";
import { useAyuda } from "./estadisticas/Piezas";
import { Hoja } from "./Hoja";
import { capaDe, nav, usePaso } from "./navegacion";
import { fijarPreferencias } from "./preferencias";
import { NoCargo } from "./Shell";
import { almacen, quienEs } from "./yala-ia/permisos";
import "./estadisticas/tendencias.css";
import "./divisas.css";

const t = texts();

// ─── Lecturas ─────────────────────────────────────────────────────────────────────────────────────────────────

interface Lectura<T> {
  d: T | null;
  error: boolean;
  retry: () => void;
}

/** Pide `path` cuando deja de ser `null`; si cambia, lo viejo ya no se enseña. */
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

// ─── Cómo se escriben ─────────────────────────────────────────────────────────────────────────────────────────

/** El nombre de una divisa en el idioma de la web («dólar estadounidense»); sin él, el código. */
export function nombreDivisa(codigo: string): string {
  try {
    return new Intl.DisplayNames([lang()], { type: "currency" }).of(codigo) ?? codigo;
  } catch {
    return codigo;
  }
}

/** Con mayúscula inicial, para una fila («Dólar estadounidense»). */
function tituloDivisa(codigo: string): string {
  const n = nombreDivisa(codigo);
  return n.charAt(0).toLocaleUpperCase(locale()) + n.slice(1);
}

/** En plural, para la frase de la tarjeta («Tus dólares estadounidenses valen hoy…»), como la app. */
function nombrePlural(codigo: string): string {
  try {
    const p = new Intl.NumberFormat(locale(), { style: "currency", currency: codigo, currencyDisplay: "name" }).formatToParts(2);
    return p.find((x) => x.type === "currency")?.value ?? nombreDivisa(codigo);
  } catch {
    return nombreDivisa(codigo);
  }
}

/**
 * Una tasa para leerla: con 2 a 4 decimales, y por debajo de 1 hasta su cuarta cifra significativa
 * (`ExchangeRateDisplayFormatter`): 0,000129 no se redondea a 0,00.
 */
export function cifraTasa(v: number): string {
  const m = Math.abs(v);
  let max = 4;
  if (m > 0 && m < 1) max = Math.min(12, Math.max(2, -Math.floor(Math.log10(m)) + 3));
  return new Intl.NumberFormat(localeNumeros(), { minimumFractionDigits: 2, maximumFractionDigits: max }).format(v);
}

/** «1 USD = 3,75 PEN»; por debajo de 0,01, al revés («1 PEN = 2.117,49 PYG»), como `ExchangeRateRowLogic`. */
export function textoTasa(divisa: string, tasa: number, principal: string): string {
  if (tasa < 0.01) return `1 ${principal} = ${new Intl.NumberFormat(localeNumeros(), { minimumFractionDigits: 2, maximumFractionDigits: 2 }).format(1 / tasa)} ${divisa}`;
  return `1 ${divisa} = ${cifraTasa(tasa)} ${principal}`;
}

/** Un día UTC (`YYYY-MM-DD`) escrito: «16 de diciembre». */
function diaEscrito(dia: string): string {
  const [y, m, d] = dia.split("-").map(Number);
  const fecha = new Date(Date.UTC(y!, (m ?? 1) - 1, d ?? 1));
  const mismoAnio = y === new Date().getFullYear();
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "long", ...(mismoAnio ? {} : { year: "numeric" }), timeZone: "UTC" }).format(fecha);
}

/** La última actualización: con hora si la fila la trae, si no solo el día. */
function cuandoSeActualizo(v: string): string {
  if (/^\d{4}-\d{2}-\d{2}$/.test(v)) return diaEscrito(v);
  const f = new Date(v);
  if (Number.isNaN(f.getTime())) return v;
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }).format(f);
}

/** Por qué una tasa lleva «≈»: una frase por divisa que no tenía la del día. */
export function porQue(motivos: readonly Motivo[]): string[] {
  return motivos.map((m) => (m.desde ? td.aproxDesde(m.divisa, diaEscrito(m.desde)) : td.aproxFija(m.divisa)));
}

const porcentaje = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 1 }).format(Math.abs(v));

// ─── Ajustes › Moneda y tipo de cambio ─────────────────────────────────────────────────────────────────────────

const I = { "aria-hidden": true, focusable: false } as const;

function Cuadro({ color, children }: { color: string; children: ReactNode }) {
  return (
    <span className="aj-sq" style={{ background: color }} aria-hidden="true">
      {children}
    </span>
  );
}

/** La sección de Ajustes. `onCambio`: cambió la principal, y la web vuelve a pedir las cifras. */
export function SeccionMonedas({ onCambio }: { onCambio: () => void }) {
  const l = useLectura<DatosDivisas>("/api/divisas");
  const paso = usePaso();
  const d = l.d;
  /** Lo guardado se vuelve a leer aquí y en las preferencias, que dicen en qué moneda se escribe. */
  const guardado = async () => {
    await getJson<Preferencias>("/api/preferencias").then(fijarPreferencias, () => undefined);
    l.retry();
    onCambio();
  };
  return (
    <section aria-labelledby="aj-monedas">
      <h2 className="aj-h" id="aj-monedas">
        {td.seccion}
      </h2>
      <div className="aj-grupo">
        {l.error ? (
          <div className="aj-fila">
            <span className="aj-t">{t.app.noCargo}</span>
            <button className="btn-s" type="button" onClick={l.retry}>
              {t.app.reintentar}
            </button>
          </div>
        ) : !d ? (
          <div className="aj-fila" aria-busy="true">
            <span className="skel" style={{ width: "60%" }} />
          </div>
        ) : (
          <>
            <button type="button" className="aj-fila dv-abrir" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "moneda" })}>
              <Cuadro color="#34C759">
                <Coins {...I} />
              </Cuadro>
              {d.deducida ? (
                <span className="aj-t">
                  <b>{td.principal}</b>
                  <span>{td.deducida}</span>
                </span>
              ) : (
                <span className="aj-t">{td.principal}</span>
              )}
              <span className="aj-v">
                {tituloDivisa(d.principal)} ({d.principal})
              </span>
              <ChevronRight className="dv-chev" {...I} />
            </button>
            <button type="button" className="aj-fila dv-abrir" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "monedas-secundarias" })}>
              <Cuadro color="#30B0C7">
                <Globe2 {...I} />
              </Cuadro>
              <span className="aj-t">{td.secundarias}</span>
              <span className="aj-v">{d.secundarias.length > 0 ? d.secundarias.join(", ") : td.ninguna}</span>
              <ChevronRight className="dv-chev" {...I} />
            </button>
            <button type="button" className="aj-fila dv-abrir" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "tasas" })}>
              <Cuadro color="#5856D6">
                <ArrowLeftRight {...I} />
              </Cuadro>
              <span className="aj-t">
                <b>{td.titulo}</b>
                {d.actualizada ? (
                  <span>
                    {td.ultimaActualizacion} {cuandoSeActualizo(d.actualizada)}
                  </span>
                ) : null}
              </span>
              <ChevronRight className="dv-chev" {...I} />
            </button>
          </>
        )}
      </div>
      {d && capaDe(paso, "moneda") ? <HojaPrincipal d={d} onClose={() => nav().cerrar()} onListo={guardado} /> : null}
      {d && capaDe(paso, "monedas-secundarias") ? <HojaSecundarias d={d} onClose={() => nav().cerrar()} onListo={guardado} /> : null}
      {d && capaDe(paso, "tasas") ? <HojaTasas d={d} onClose={() => nav().cerrar()} /> : null}
    </section>
  );
}

/** Sin tildes ni mayúsculas, para buscar («guarani» encuentra «guaraní»). */
const plano = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();

function HojaTasas({ d, onClose }: { d: DatosDivisas; onClose: () => void }) {
  const titulo = useId();
  const [q, setQ] = useState("");
  const tuyas = useMemo(() => new Set([...d.secundarias, ...d.deTusCuentas].filter((c) => c !== d.principal)), [d]);
  const filas = useMemo(
    () => d.tasas.map((x) => ({ ...x, nombre: tituloDivisa(x.divisa) })).sort((a, b) => a.nombre.localeCompare(b.nombre, locale())),
    [d],
  );
  const aguja = plano(q.trim());
  const pasa = (x: { divisa: string; nombre: string }) => !aguja || plano(x.divisa).includes(aguja) || plano(x.nombre).includes(aguja);
  const arriba = filas.filter((x) => tuyas.has(x.divisa) && pasa(x));
  const resto = filas.filter((x) => !tuyas.has(x.divisa) && pasa(x));
  const hayAprox = d.tasas.some((x) => x.calidad !== "exact");
  const grupo = (nombre: string, lista: typeof filas) =>
    lista.length === 0 ? null : (
      <section className="dv-grupo" aria-label={nombre}>
        <h3 className="aj-h">{nombre}</h3>
        <ul className="aj-grupo dv-lista">
          {lista.map((x) => (
            <FilaTasa key={x.divisa} x={x} nombre={x.nombre} principal={d.principal} />
          ))}
        </ul>
      </section>
    );
  return (
    <Hoja etiquetadaPor={titulo} onClose={onClose} className="dv-hoja">
      <header className="dv-cab">
        <h2 id={titulo}>{td.titulo}</h2>
        <button type="button" className="btn-s" onClick={onClose}>
          {t.app.cerrar}
        </button>
      </header>
      <input className="dv-buscar" type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={td.buscar} aria-label={td.buscar} />
      {arriba.length + resto.length === 0 ? <p className="empty">{td.sinCoincidencias}</p> : null}
      {grupo(td.tuyas, arriba)}
      {grupo(td.todas, resto)}
      <div className="dv-pie">
        {d.actualizada ? (
          <p>
            {td.ultimaActualizacion} {cuandoSeActualizo(d.actualizada)}
          </p>
        ) : null}
        {hayAprox ? <p>{td.notaAprox}</p> : null}
        <p>{td.impactoSaldo}</p>
      </div>
    </Hoja>
  );
}

function FilaTasa({ x, nombre, principal }: { x: Tasa; nombre: string; principal: string }) {
  const aprox = x.calidad !== "exact";
  return (
    <li className="aj-fila dv-fila">
      <span className="dv-cod" aria-hidden="true">
        {x.divisa}
      </span>
      <span className="aj-t">
        <b>{nombre}</b>
        {aprox && x.motivo ? porQue(x.motivo).map((m) => <span key={m}>{m}</span>) : null}
      </span>
      <span className="aj-v amt">
        {aprox ? "≈ " : ""}
        {textoTasa(x.divisa, x.tasa, principal)}
      </span>
    </li>
  );
}

// ─── Panel › Tipo de cambio ────────────────────────────────────────────────────────────────────────────────────

const CLASES = ["dv-a", "dv-b"] as const;

/** La tarjeta del Panel, en la sección Herramientas, como en la app: viene apagada y se enciende en «Configurar Panel». */
export function TarjetaTipoCambio({ periodo }: { periodo: Periodo }) {
  const ayuda = useAyuda([tap.tasas, [tap.tasasP, tap.tasasR]], `${td.titulo}. ${tAyudas.queVes}`);
  const l = useLectura<SerieDivisas>(`/api/divisas/serie?${new URLSearchParams({ periodo: escribirPeriodo(periodo) })}`);
  if (l.error) return <NoCargo onRetry={l.retry} />;
  const d = l.d;
  if (!d) {
    return (
      <section className="cd dv-tarjeta" aria-busy="true" aria-label={td.titulo}>
        <div className="skel" style={{ width: "40%" }} />
        <div className="skel" style={{ height: 120 }} />
      </section>
    );
  }
  // Con una sola moneda, dónde elegir las otras, como en la app: quien encendió la sección ve por qué está vacía.
  if (d.divisas.length === 0) {
    return (
      <section className="cd dv-tarjeta" aria-label={td.titulo}>
        <div className="pt-tit">
          <h3 className="pt-t">{td.titulo}</h3>
          {ayuda.boton}
        </div>
        {ayuda.texto}
        <p className="dv-nota">
          {td.sinSecundarias} {td.rutaAjustes}
        </p>
      </section>
    );
  }
  const aprox = d.actuales.filter((x) => x.calidad !== "exact");
  return (
    <section className="cd dv-tarjeta" aria-label={td.titulo}>
      <div className="pt-tit">
        <h3 className="pt-t">
          <span>{td.titulo}</span>
          {d.actualizada ? (
            <span className="pt-sub">
              {td.actualizado} {cuandoSeActualizo(d.actualizada)}
            </span>
          ) : null}
        </h3>
        {ayuda.boton}
      </div>
      {ayuda.texto}
      <ul className="dv-pills">
        {d.actuales.map((x) => (
          <li key={x.divisa}>
            <i className={`dv-p ${CLASES[d.divisas.indexOf(x.divisa)] ?? "dv-a"}`} aria-hidden="true" />
            <b className="amt">
              {x.calidad !== "exact" ? "≈ " : ""}
              {textoTasa(x.divisa, x.tasa, d.principal)}
            </b>
          </li>
        ))}
      </ul>
      {d.puntos.length === 0 ? <p className="empty">{td.sinSerie}</p> : <GraficaTasas d={d} />}
      {aprox.length > 0 ? (
        <p className="dv-nota">
          {porQue(aprox.flatMap((x) => x.motivo ?? [])).join(" ")}
        </p>
      ) : null}
      {d.deSecundarias ? null : (
        <p className="dv-nota">
          {td.sinSecundarias} {td.rutaAjustes}
        </p>
      )}
    </section>
  );
}

/** El ancho del contenedor, medido. */
function useAncho(): [(el: HTMLDivElement | null) => void, number] {
  const [el, setEl] = useState<HTMLDivElement | null>(null);
  const [ancho, setAncho] = useState(0);
  useEffect(() => {
    if (!el) return;
    setAncho(el.clientWidth);
    if (typeof ResizeObserver === "undefined") return;
    const ro = new ResizeObserver(([e]) => setAncho(Math.round(e!.contentRect.width)));
    ro.observe(el);
    return () => ro.disconnect();
  }, [el]);
  return [setEl, ancho];
}

const ALTO = 150;
/** Lo que ocupa el globo con la tasa de un día: en una tarjeta estrecha no se sale de ella. */
const ANCHO_DE_LA_TASA = 172;
const M = { arriba: 10, abajo: 22, izq: 4, der: 4 };

/** Las líneas de las tasas, con el eje ajustado a lo que hay (15 % de margen) y su tabla para lectores. */
function GraficaTasas({ d }: { d: SerieDivisas }) {
  const [ref, ancho] = useAncho();
  const etiquetaDe = (dia: string) => {
    const [y, m, dd] = dia.split("-").map(Number);
    const f = new Date(Date.UTC(y!, (m ?? 1) - 1, dd ?? 1));
    return new Intl.DateTimeFormat(locale(), d.agrupacion === "mes" ? { month: "short", year: "2-digit", timeZone: "UTC" } : { day: "numeric", month: "short", timeZone: "UTC" }).format(f);
  };
  const valores = d.puntos.flatMap((p) => d.divisas.map((c) => p.tasas[c]).filter((v): v is number => v !== undefined));
  const lo = Math.min(...valores);
  const hi = Math.max(...valores);
  const pad = Math.max((hi - lo) * 0.15, hi * 0.001, 1e-9);
  const min = lo - pad;
  const max = hi + pad;
  const n = d.puntos.length;
  const w = Math.max(0, ancho - M.izq - M.der);
  const h = ALTO - M.arriba - M.abajo;
  const x = (i: number) => M.izq + (n > 1 ? (i * w) / (n - 1) : w / 2);
  const y = (v: number) => M.arriba + ((max - v) / (max - min)) * h;
  const { activo, manejadores } = useActivo(n, M.izq, n > 1 ? w / (n - 1) : 0);
  const vivo = useId();
  /** La tasa de cada moneda ese día; una sin tasa no sale. */
  const delDia = activo === null ? [] : d.divisas.flatMap((c, k) => (d.puntos[activo]?.tasas[c] === undefined ? [] : [{ c, clase: CLASES[k]!, tasa: d.puntos[activo]!.tasas[c]! }]));
  const marcas = n <= 2 ? d.puntos.map((_, i) => i) : [0, Math.floor((n - 1) / 2), n - 1];
  return (
    <div className="dv-graf">
      <div ref={ref} className="tg-plot dv-plot" tabIndex={0} role="group" aria-label={td.titulo} aria-describedby={vivo} {...manejadores}>
        {ancho > 0 ? (
          <svg width={ancho} height={ALTO} aria-hidden={true} focusable={false}>
            {d.divisas.map((c, k) => {
              const pts = d.puntos.map((p, i) => (p.tasas[c] === undefined ? null : `${x(i).toFixed(1)},${y(p.tasas[c]!).toFixed(1)}`)).filter(Boolean) as string[];
              if (pts.length === 0) return null;
              return pts.length === 1 ? (
                <circle key={c} className={`dv-punto ${CLASES[k]}`} cx={pts[0]!.split(",")[0]} cy={pts[0]!.split(",")[1]} r={3.5} />
              ) : (
                <polyline key={c} className={`dv-linea ${CLASES[k]}`} points={pts.join(" ")} />
              );
            })}
            {activo !== null ? <line className="tg-guia" x1={x(activo)} x2={x(activo)} y1={M.arriba} y2={ALTO - M.abajo} /> : null}
            {delDia.map((z) => (
              <circle key={z.c} className={`dv-punto ${z.clase}`} cx={x(activo!)} cy={y(z.tasa)} r={4} />
            ))}
            {marcas.map((i) => (
              <text key={i} className="dv-x" x={x(i)} y={ALTO - 6} textAnchor={n > 1 && i === 0 ? "start" : n > 1 && i === n - 1 ? "end" : "middle"}>
                {etiquetaDe(d.puntos[i]!.dia)}
              </text>
            ))}
          </svg>
        ) : null}
        {activo !== null && delDia.length > 0 && ancho > 0 ? (
          <div className="tg-cifra" style={x(activo) > ancho / 2 ? { right: Math.min(ancho - x(activo) + 8, Math.max(0, ancho - ANCHO_DE_LA_TASA)) } : { left: Math.min(x(activo) + 8, Math.max(0, ancho - ANCHO_DE_LA_TASA)) }}>
            <b>{etiquetaDe(d.puntos[activo]!.dia)}</b>
            {delDia.map((z) => (
              <span key={z.c}>
                <i className={`dv-p ${z.clase}`} aria-hidden={true} /> <b className="amt">{textoTasa(z.c, z.tasa, d.principal)}</b>
              </span>
            ))}
          </div>
        ) : null}
        <span id={vivo} className="solo-lectores" aria-live="polite">
          {activo === null ? "" : [etiquetaDe(d.puntos[activo]!.dia), ...delDia.map((z) => textoTasa(z.c, z.tasa, d.principal))].join(", ")}
        </span>
      </div>
      <table className="solo-lectores">
        <caption>{td.titulo}</caption>
        <thead>
          <tr>
            <th scope="col">{td.fecha}</th>
            {d.divisas.map((c) => (
              <th scope="col" key={c}>{`${c} → ${d.principal}`}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {d.puntos.map((p) => (
            <tr key={p.dia}>
              <th scope="row">{etiquetaDe(p.dia)}</th>
              {d.divisas.map((c) => (
                <td key={c}>{p.tasas[c] === undefined ? "—" : cifraTasa(p.tasas[c]!)}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

// ─── Panel › Ganancia o pérdida por tipo de cambio ─────────────────────────────────────────────────────────────

/** La frase de la divisa que movió el número (`FXPnLCard.sentence`). */
function frase(r: ResumenCambio): string | null {
  const f = r.filas.find((x) => x.divisa === r.dominante);
  if (!f) return null;
  const nombre = nombrePlural(f.divisa);
  const pct = porcentaje(f.variacion);
  const sube = f.tasa_hoy > f.tasa_entrada;
  if (f.saldo < 0) return sube ? td.deudaSube(nombre, pct) : td.deudaBaja(nombre, pct);
  return sube ? td.tenenciaSube(nombre, pct) : td.tenenciaBaja(nombre, pct);
}

/** Debajo del saldo, y con sus mismas cuentas: `cuentas` es el filtro de cuentas del Panel, ya escrito. Mientras carga, nada: casi nadie la ve, y un esqueleto que se va movería la pantalla. */
export function TarjetaCambiaria({ cuentas }: { cuentas: string }) {
  const l = useLectura<{ resumen: ResumenCambio | null }>(`/api/divisas/cambio${cuentas ? `?${cuentas}` : ""}`);
  const paso = usePaso();
  const [cierre, setCierre] = useState<CierreDeCambio | null>(() => leerCierre(almacen(), quienEs().persona));
  const anotar = (c: CierreDeCambio | null) => {
    setCierre(c);
    guardarCierre(almacen(), quienEs().persona, c);
  };
  const r = l.d?.resumen?.mostrar ? l.d.resumen : null;
  const seVe = r !== null && !oculta(cierre, r);
  // Volvió porque la tasa se movió: su cierre se olvida.
  useEffect(() => {
    if (seVe && cierre?.tasas[r.dominante ?? ""] !== undefined) anotar(alVolver(cierre, r));
  }, [seVe, cierre, r]);
  if (l.error) return <NoCargo onRetry={l.retry} />;
  if (!seVe) return null;
  const gana = r.total > 0;
  return (
    <section className="cd dv-cambio" aria-label={gana ? td.ganancia : td.perdida}>
      <button type="button" className="dv-cambio-b" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "cambio" })}>
        <span className="dv-cambio-t">
          <b>{gana ? td.ganancia : td.perdida}</b>
          <span className={`amt dv-cifra${gana ? " in" : ""}`}>
            {r.aproximado ? "≈ " : ""}
            {money(r.total, r.divisa, { sign: true })}
          </span>
          <span className="dv-frase">{frase(r)}</span>
        </span>
        <ChevronRight className="dv-chev" aria-hidden={true} focusable={false} />
      </button>
      {/* Hermana y no dentro: un botón dentro de otro no existe para un lector de pantalla. */}
      <button type="button" className="ib dv-cerrar" aria-label={`${t.app.cerrar}: ${gana ? td.ganancia : td.perdida}`} title={t.app.cerrar} onClick={() => anotar(cerrar(r, cierre))}>
        <X aria-hidden={true} focusable={false} />
      </button>
      {capaDe(paso, "cambio") ? <HojaCambio r={r} onClose={() => nav().cerrar()} /> : null}
    </section>
  );
}

function HojaCambio({ r, onClose }: { r: ResumenCambio; onClose: () => void }) {
  const titulo = useId();
  return (
    <Hoja etiquetadaPor={titulo} onClose={onClose} className="dv-hoja">
      <header className="dv-cab">
        <h2 id={titulo}>{td.hojaTitulo}</h2>
        <button type="button" className="btn-s" onClick={onClose}>
          {t.app.cerrar}
        </button>
      </header>
      <div className="dv-total">
        <span>{td.enTotal}</span>
        <b className={`amt${r.total > 0 ? " in" : ""}`}>
          {r.aproximado ? "≈ " : ""}
          {money(r.total, r.divisa, { sign: true })}
        </b>
      </div>
      <p className="dv-intro">{td.intro(nombreDivisa(r.divisa))}</p>
      <ul className="aj-grupo dv-lista">
        {r.filas.map((f) => (
          <li key={f.divisa} className="aj-fila dv-fila">
            <span className="dv-cod" aria-hidden="true">
              {f.divisa}
            </span>
            <span className="aj-t">
              <b>{tituloDivisa(f.divisa)}</b>
              <span className="amt">
                {money(f.saldo, f.divisa)} = {money(f.valor_hoy, r.divisa)}
              </span>
              <span className="amt">{td.filaTasas(cifraTasa(f.tasa_entrada), cifraTasa(f.tasa_hoy))}</span>
              {f.motivo?.entrada_provisional ? <span>{td.entradaProvisional}</span> : null}
              {f.motivo
                ? porQue(f.motivo.hoy).map((m) => (
                    <span key={m}>{m}</span>
                  ))
                : null}
            </span>
            <b className={`aj-v amt${f.resultado > 0 ? " in" : ""}`}>
              {f.aproximado ? "≈ " : ""}
              {money(f.resultado, r.divisa, { sign: true })}
            </b>
          </li>
        ))}
      </ul>
      <div className="dv-pie">
        <p>{td.notaFifo}</p>
        {r.alguna_aproximada ? <p>{td.notaEstimada}</p> : null}
      </div>
    </Hoja>
  );
}
