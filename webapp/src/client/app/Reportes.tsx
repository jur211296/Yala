/**
 * Reportes › Comparativa (lote 19 de la auditoría del 16-dic-2026): la tabla de la app (`FinancialReportView`) que pone lo
 * de un período al lado de lo del período con el que se compara, agrupado por los niveles que se elijan. Solo lectura.
 *
 * Las cifras las arma el servidor (`worker/lecturas/comparativa.ts`) con las reglas de Estadísticas: el total de
 * «Ingresos» y «Gastos» es el de Estadísticas en el mismo período. Aquí se elige el período, con qué se compara y los
 * niveles, que van en la dirección (Atrás y recargar los conservan), y se pliega, se pinta y se descarga en CSV.
 *
 * Como en la app, un gasto se lee sin signo debajo de «Gastos» y el cambio es lo que subió o bajó en dinero. En escritorio
 * la cabecera de la tabla se queda fija al bajar; en el celular las filas empiezan plegadas y se esconden las columnas
 * «anterior» y «cambio» (queda el %).
 */
import { useCallback, useEffect, useMemo, useState, type ReactNode } from "react";
import { ArrowDown, ArrowUp, ChevronRight, Download, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tReportes as tr } from "../i18n/areas/reportes";
import type { Comparativa, Contra, Dimension, Nodo } from "../../worker/lecturas/comparativa";
import { round2 } from "../../../../shared-core/src/logic/types";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Limites, type Periodo } from "../../worker/lecturas/periodos";
import { getJson } from "./api";
import { csvEscaped } from "./csv";
import { todayKey } from "./format";
import { Monto } from "./Monto";
import { escribirDireccion, nav, type Direccion, type Sec } from "./navegacion";
import { periodoInicial, prefs } from "./preferencias";
import { SelectorPeriodo } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { iconoLucide } from "./simbolos";
import { Variacion } from "./estadisticas/Distribucion";
import "./registros-filtros.css";
import "./reportes.css";

const t = texts();
const tc = deArea(TEXTOS);
/** El ancho a partir del cual la web se ve como en el celular (`app.css`). */
const CELULAR = "(max-width: 760px)";

// ─── Copias de `comparativa.ts` ────────────────────────────────────────────────────────────────────────────────
// Importar valores de `comparativa.ts` mete en el paquete de la página la lectura de la nube (`toolCore`, unos 50 KB);
// por eso estas cinco funciones van copiadas, y `test/comparativa.test.ts` comprueba que dicen lo mismo que las de allí.

export const DIMENSIONES: readonly Dimension[] = ["tipo", "categoria", "subcategoria", "etiqueta", "cuenta", "divisa", "necesidad"];

/** Como `leerNiveles` del servidor: «Ingresos y gastos» primero; `null` si la lista no vale. */
export function leerNiveles(raw: string | null | undefined): Dimension[] | null {
  if (!raw) return ["tipo", "categoria"];
  const lista = raw.split(",");
  if (lista.length > DIMENSIONES.length || !lista.every((d) => (DIMENSIONES as readonly string[]).includes(d))) return null;
  const elegidos = (lista as Dimension[]).filter((d) => d !== "tipo");
  if (new Set(elegidos).size !== elegidos.length) return null;
  return ["tipo", ...elegidos];
}

/** Lo que cambió una fila en dinero, como se lee: un gasto que sube, en positivo. */
export function cambioMostrado(n: Pick<Nodo, "ingreso" | "importe" | "anterior">): number {
  const visto = (x: number) => (n.ingreso ? x : -x);
  return round2(visto(n.importe) - visto(n.anterior ?? 0));
}

/** Las filas en orden de lectura; con `abiertas`, sin los hijos de las plegadas. */
export function aplanar(nodos: readonly Nodo[], abiertas?: ReadonlySet<string>, nivel = 0): { nodo: Nodo; nivel: number }[] {
  return nodos.flatMap((nodo) => [{ nodo, nivel }, ...(abiertas && !abiertas.has(nodo.id) ? [] : aplanar(nodo.hijos, abiertas, nivel + 1))]);
}

/** Los períodos de año solo se comparan con el año anterior; «Todo el tiempo», con nada. */
export function eligeContra(p: Periodo): boolean {
  return p.tipo !== "anio" && p.tipo !== "anio_pasado" && p.tipo !== "todo";
}

// ─── Lo que se lee de la dirección ─────────────────────────────────────────────────────────────────────────────

interface Estado {
  periodo: Periodo;
  contra: Contra;
  niveles: Dimension[];
}

function estadoDe(q: Readonly<Record<string, string>>): Estado {
  return {
    periodo: leerPeriodo(q.periodo) ?? periodoInicial(),
    contra: q.contra === "anio" ? "anio" : "anterior",
    niveles: leerNiveles(q.niveles) ?? leerNiveles(null)!,
  };
}

// ─── Nombres ───────────────────────────────────────────────────────────────────────────────────────────────────

const fecha = (day: string) => new Date(Number(day.slice(0, 4)), Number(day.slice(5, 7)) - 1, Number(day.slice(8, 10)));
const finDeMes = (day: string) => {
  const d = fecha(day);
  return new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
};

/** Cómo se llama un tramo en la cabecera: «enero de 2027», «2026» o «1–15 ene». */
export function nombreTramo({ desde, hasta }: Limites, hoy: string): string {
  const mismoAnio = desde.slice(0, 4) === hasta.slice(0, 4);
  if (mismoAnio && desde.endsWith("-01-01") && hasta.endsWith("-12-31")) return desde.slice(0, 4);
  if (desde.slice(0, 7) === hasta.slice(0, 7) && desde.endsWith("-01") && Number(hasta.slice(8)) === finDeMes(hasta)) {
    return new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric" }).format(fecha(desde));
  }
  const conAnio = !mismoAnio || desde.slice(0, 4) !== hoy.slice(0, 4);
  const f = new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) });
  return desde === hasta ? f.format(fecha(desde)) : f.formatRange(fecha(desde), fecha(hasta));
}

/** El nombre de una fila en el idioma de la página. */
export function nombreFila(n: Pick<Nodo, "dimension" | "clave" | "nombre">): string {
  if (n.dimension === "tipo") return n.clave === "ingreso" ? tr.ingresos : tr.gastos;
  if (n.dimension === "necesidad") return t.app.necesidades[n.clave ?? "sin_clasificacion"] ?? n.clave ?? "";
  if (n.dimension === "divisa") return n.clave ?? "";
  if (n.clave === null) {
    return n.dimension === "categoria" ? tr.sinCategoria : n.dimension === "subcategoria" ? tr.sinSubcategoria : n.dimension === "etiqueta" ? tr.sinEtiqueta : tr.sinCuenta;
  }
  return n.nombre ?? "";
}

/** El mismo día un año antes; el 29 de febrero cae en el 28 (como `conQueSeCompara`). */
function unAnioAntes(day: string): string {
  const d = `${String(Number(day.slice(0, 4)) - 1).padStart(4, "0")}${day.slice(4)}`;
  return d.slice(5) === "02-29" ? `${d.slice(0, 8)}28` : d;
}

/** Un importe como se lee en su fila: un gasto, sin signo. */
const visto = (n: Pick<Nodo, "ingreso">, x: number) => (n.ingreso ? x : -x);

// ─── El CSV ────────────────────────────────────────────────────────────────────────────────────────────────────

const dos = (v: number | null) => (v === null ? "" : v.toFixed(2) === "-0.00" ? "0.00" : v.toFixed(2));

/** La tabla entera, desplegada, como la ve la persona: un gasto sin signo, el cambio en dinero y el %. */
export function csvComparativa(d: Comparativa, hoy: string): string {
  const actual = nombreTramo(d.actual, hoy);
  const anterior = d.anterior && nombreTramo(d.anterior, hoy);
  const cabecera = [tr.csv.nivel, tr.nombre, tr.csv.divisa, `${tr.csv.actual} (${actual})`, ...(anterior ? [`${tr.csv.anterior} (${anterior})`, tr.cambio, "%"] : [])];
  const filas = aplanar(d.arbol).map(({ nodo, nivel }) => [
    String(nivel + 1),
    nombreFila(nodo),
    nodo.divisa ?? d.divisa,
    dos(visto(nodo, nodo.importe)),
    ...(anterior ? [dos(nodo.anterior === null ? null : visto(nodo, nodo.anterior)), dos(nodo.anterior === null ? null : cambioMostrado(nodo)), nodo.variacion === null ? "" : nodo.variacion.toFixed(2)] : []),
  ]);
  const neto = ["", tr.flujoNeto, d.divisa, dos(d.neto.actual), ...(anterior ? [dos(d.neto.anterior), dos(d.neto.anterior === null ? null : d.neto.actual - d.neto.anterior), d.neto.variacion === null ? "" : d.neto.variacion.toFixed(2)] : [])];
  return "\uFEFF" + [cabecera, ...filas, neto].map((f) => f.map(csvEscaped).join(",")).join("\n") + "\n";
}

function descargar(nombre: string, contenido: string): void {
  const url = URL.createObjectURL(new Blob([contenido], { type: "text/csv;charset=utf-8" }));
  const a = document.createElement("a");
  a.href = url;
  a.download = nombre;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

/** ¿Se ve como en el celular? Cambia al girar o al estrechar la ventana. */
function useCelular(): boolean {
  const [es, setEs] = useState(() => globalThis.matchMedia?.(CELULAR).matches ?? false);
  useEffect(() => {
    const m = globalThis.matchMedia?.(CELULAR);
    if (!m) return;
    const f = () => setEs(m.matches);
    m.addEventListener("change", f);
    return () => m.removeEventListener("change", f);
  }, []);
  return es;
}

function Skeleton() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "30%" }} />
      <div className="skel" style={{ width: "55%", height: 30 }} />
      <div className="skel" />
      <div className="skel" />
    </div>
  );
}

/** Los niveles elegidos, en orden, con «Desglosar» para sumar otro. «Ingresos y gastos» es fijo. */
function Niveles({ niveles, onChange }: { niveles: Dimension[]; onChange: (n: Dimension[]) => void }) {
  const libres = DIMENSIONES.filter((d) => !niveles.includes(d));
  const mover = (i: number, a: number) => {
    const n = [...niveles];
    [n[i], n[a]] = [n[a]!, n[i]!];
    onChange(n);
  };
  return (
    <div className="rep-niveles" role="group" aria-label={tr.desglosar}>
      {niveles.map((d, i) => (
        <span className="rep-nivel" key={d}>
          {i > 0 ? <span className="rep-sep" aria-hidden="true">›</span> : null}
          <span className="rep-chip">
            <span>{tr.niveles[d]}</span>
            {d === "tipo" ? null : (
              <>
                <button type="button" className="rep-mini" disabled={i <= 1} aria-label={`${tr.subir}: ${tr.niveles[d]}`} title={tr.subir} onClick={() => mover(i, i - 1)}>
                  <ArrowUp aria-hidden={true} focusable={false} />
                </button>
                <button type="button" className="rep-mini" disabled={i === niveles.length - 1} aria-label={`${tr.bajar}: ${tr.niveles[d]}`} title={tr.bajar} onClick={() => mover(i, i + 1)}>
                  <ArrowDown aria-hidden={true} focusable={false} />
                </button>
                <button type="button" className="rep-mini" aria-label={`${tr.quitar}: ${tr.niveles[d]}`} title={tr.quitar} onClick={() => onChange(niveles.filter((x) => x !== d))}>
                  <X aria-hidden={true} focusable={false} />
                </button>
              </>
            )}
          </span>
        </span>
      ))}
      {libres.length > 0 ? (
        <select
          className="rep-mas"
          aria-label={tr.desglosar}
          value=""
          onChange={(e) => {
            const d = e.target.value as Dimension;
            if (d) onChange([...niveles, d]);
          }}
        >
          <option value="">+ {tr.desglosar}</option>
          {libres.map((d) => (
            <option key={d} value={d}>
              {tr.niveles[d]}
            </option>
          ))}
        </select>
      ) : null}
    </div>
  );
}

function Cambio({ nodo }: { nodo: Nodo }) {
  if (nodo.anterior === null) return <span className="fade">{tr.nuevo}</span>;
  const c = cambioMostrado(nodo);
  if (c === 0) return <span className="fade">{tr.igual}</span>;
  // Más ingreso es bueno; más gasto, no.
  const tono = c > 0 === nodo.ingreso ? "good" : "bad";
  return <Monto importe={c} divisa={nodo.divisa} signo className={`rep-c ${tono}`} />;
}

function Porcentaje({ nodo }: { nodo: Nodo }) {
  if (nodo.anterior === null) return <span className="fade">{tr.nuevo}</span>;
  if (cambioMostrado(nodo) === 0) return <span className="fade">{tr.igual}</span>;
  return <Variacion valor={nodo.variacion} subir={nodo.ingreso ? "mejor" : "peor"} />;
}

function Tabla({ d, abiertas, onAlternar, hoy }: { d: Comparativa; abiertas: ReadonlySet<string>; onAlternar: (id: string) => void; hoy: string }) {
  const compara = d.anterior !== null;
  const filas = aplanar(d.arbol, abiertas);
  return (
    <table className={`rep-tabla${compara ? "" : " sola"}`}>
      <thead>
        <tr>
          <th scope="col">{tr.nombre}</th>
          <th scope="col" className="num">
            {nombreTramo(d.actual, hoy)}
          </th>
          {compara ? (
            <>
              <th scope="col" className="num rep-ant">
                {nombreTramo(d.anterior!, hoy)}
              </th>
              <th scope="col" className="num rep-cam">
                {tr.cambio}
              </th>
              <th scope="col" className="num">
                %
              </th>
            </>
          ) : null}
        </tr>
      </thead>
      <tbody>
        {filas.map(({ nodo, nivel }) => {
          const nombre = nombreFila(nodo);
          const Icono = nodo.icono ? iconoLucide(nodo.icono) : null;
          const marca: ReactNode = Icono ? <Icono className="rep-ic" size={16} strokeWidth={2} color={nodo.color ?? undefined} aria-hidden={true} /> : nodo.color ? <span className="rep-dot" style={{ background: nodo.color }} aria-hidden="true" /> : null;
          const divisa = nodo.divisa ?? d.divisa;
          return (
            <tr key={nodo.id} className={`n${Math.min(nivel, 3)}${nodo.dimension === "tipo" ? (nodo.ingreso ? " in" : " out") : ""}`}>
              <th scope="row" style={{ paddingInlineStart: 10 + nivel * 18 }}>
                {nodo.hijos.length > 0 ? (
                  <button type="button" className="rep-pl" aria-expanded={abiertas.has(nodo.id)} onClick={() => onAlternar(nodo.id)}>
                    <ChevronRight className="rep-flecha" aria-hidden={true} focusable={false} />
                    {marca}
                    <span>{nombre}</span>
                  </button>
                ) : (
                  <span className="rep-hoja">
                    {marca}
                    <span>{nombre}</span>
                  </span>
                )}
              </th>
              <td className="num">
                {nodo.aproximado ? "≈ " : ""}
                <Monto importe={visto(nodo, nodo.importe)} divisa={divisa} />
              </td>
              {compara ? (
                <>
                  <td className="num rep-ant">
                    {nodo.anterior === null ? (
                      <span className="fade">—</span>
                    ) : (
                      <>
                        {nodo.anteriorAproximado ? "≈ " : ""}
                        <Monto importe={visto(nodo, nodo.anterior)} divisa={divisa} />
                      </>
                    )}
                  </td>
                  <td className="num rep-cam">
                    <Cambio nodo={{ ...nodo, divisa }} />
                  </td>
                  <td className="num">
                    <Porcentaje nodo={nodo} />
                  </td>
                </>
              ) : null}
            </tr>
          );
        })}
      </tbody>
    </table>
  );
}

function Neto({ d, hoy }: { d: Comparativa; hoy: string }) {
  const n = d.neto;
  return (
    <section className="cd rep-neto" aria-label={tr.flujoNeto}>
      <span className="cap">{n.actual >= 0 ? tr.teQuedo : tr.teFalto}</span>
      <span className="rep-neto-v">
        {n.aproximado ? "≈ " : ""}
        <Monto importe={Math.abs(n.actual)} divisa={d.divisa} />
      </span>
      <span className="sub">
        {tr.netoExplica}
        {d.anterior && n.anterior !== null ? (
          <>
            {" "}
            {nombreTramo(d.anterior, hoy)}: {n.anteriorAproximado ? "≈ " : ""}
            <Monto importe={n.anterior} divisa={d.divisa} /> <Variacion valor={n.variacion} subir="mejor" />
          </>
        ) : null}
      </span>
    </section>
  );
}

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

export function Reportes({ dir, home, refresco }: { dir: Direccion; home: Sec; refresco: number }) {
  const estado = useMemo(() => estadoDe(dir.q), [dir.q]);
  const { periodo, contra, niveles } = estado;
  const [leido, setLeido] = useState<{ query: string; d: Comparativa } | null>(null);
  const [cal, setCal] = useState<Calendario>({ hoy: todayKey(), primerDia: 2 });
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const celular = useCelular();
  /** Lo plegado o desplegado a mano, por id de fila: `true` abierta. Lo demás, como toca por el ancho. */
  const [tocadas, setTocadas] = useState<ReadonlyMap<string, boolean>>(new Map());

  const query = new URLSearchParams({
    periodo: escribirPeriodo(periodo),
    contra,
    niveles: niveles.join(","),
    ...(prefs().soloGastos ? { solo_gastos: "1" } : {}),
  }).toString();
  const load = useCallback(() => {
    setError(false);
    return pedir(
      getJson<Comparativa>(`/api/reportes/comparativa?${query}`),
      (d) => {
        setLeido({ query, d });
        setCal(d.calendario);
      },
      () => setError(true),
    );
  }, [pedir, query]);
  useEffect(() => load(), [refresco, load]);

  const data = leido?.query === query ? leido.d : null;
  const cambiar = (c: Partial<Estado>) => {
    const e = { ...estado, ...c };
    const q = { periodo: escribirPeriodo(e.periodo), contra: e.contra === "anio" ? "anio" : undefined, niveles: e.niveles.join(",") };
    nav().ir(escribirDireccion({ sec: "reportes", q }, home), { reemplazar: true });
  };

  // En escritorio todo abierto; en el celular, solo «Ingresos» y «Gastos».
  const abiertas = useMemo(() => {
    const out = new Set<string>();
    for (const { nodo, nivel } of aplanar(data?.arbol ?? [])) {
      const toca = tocadas.get(nodo.id) ?? (!celular || nivel === 0);
      if (toca && nodo.hijos.length > 0) out.add(nodo.id);
    }
    return out;
  }, [data, tocadas, celular]);
  const alternar = (id: string) => setTocadas((m) => new Map(m).set(id, !abiertas.has(id)));

  const lim = limites(periodo, cal);
  const elige = eligeContra(periodo);
  // El chip del año: el mismo tramo un año antes, con su nombre y su año.
  const chipAnio = tr.conAnio(nombreTramo({ desde: unAnioAntes(lim.desde), hasta: unAnioAntes(lim.hasta) }, "0000"));

  const exportar = () => {
    if (!data) return;
    descargar(`yala-${tr.comparativa.toLowerCase()}-${data.actual.desde}_${data.actual.hasta}.csv`, csvComparativa(data, cal.hoy));
  };

  return (
    <>
      <p className="fade rep-sub">{tr.subtitulo}</p>
      <div className="filtros rep-barra" role="group" aria-label={tr.comparativa}>
        <SelectorPeriodo periodo={periodo} cal={cal} onChange={(p: Periodo) => cambiar({ periodo: p })} />
        <button className="cap-btn exp" type="button" onClick={exportar} disabled={!data || data.arbol.length === 0}>
          <Download aria-hidden={true} focusable={false} />
          {tr.exportar}
        </button>
      </div>
      {elige ? (
        <div className="seg rep-contra" role="group" aria-label={tr.cambio}>
          <button type="button" aria-pressed={contra === "anterior"} onClick={() => cambiar({ contra: "anterior" })}>
            {tr.conAnterior}
          </button>
          <button type="button" aria-pressed={contra === "anio"} onClick={() => cambiar({ contra: "anio" })}>
            {chipAnio}
          </button>
        </div>
      ) : null}
      <Niveles niveles={niveles} onChange={(n) => cambiar({ niveles: n })} />

      {error && data ? <Desactualizado onRetry={load} /> : null}
      {error && !data ? (
        <NoCargo onRetry={load} />
      ) : !data ? (
        <Skeleton />
      ) : data.arbol.length === 0 ? (
        <div className="cd rep-vacio">
          <b>{tr.sinDatos}</b>
          <p className="empty">{tr.sinDatosExplica}</p>
        </div>
      ) : (
        <>
          <Neto d={data} hoy={cal.hoy} />
          {data.anterior ? <h2 className="sec">{tr.comparado(nombreTramo(data.actual, cal.hoy), nombreTramo(data.anterior, cal.hoy))}</h2> : <p className="note-y">{tr.todoTitulo}</p>}
          <div className="cd rep-caja">
            <Tabla d={data} abiertas={abiertas} onAlternar={alternar} hoy={cal.hoy} />
          </div>
        </>
      )}
      {data && aplanar(data.arbol).some(({ nodo }) => nodo.aproximado) ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data && data.sin_convertir > 0 ? <p className="note-y">{tc.movSinConvertir(data.sin_convertir)}</p> : null}
      {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
    </>
  );
}
