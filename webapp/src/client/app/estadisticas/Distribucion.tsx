/**
 * La pestaña Distribución: «A dónde va tu dinero» (`Sankey.tsx`) y, debajo, los gastos, los ingresos o los dos juntos: por
 * categoría, subcategoría, comercio o cuenta; por necesidad, y por etiqueta.
 *
 * `Trozos` y `CirculoTrozo` son también las subcategorías del detalle, las de una cuenta y las filas del Panel; `Filas`, las
 * de Resumen y Distribución.
 */
import { useEffect, useState, type ReactNode } from "react";
import { ArrowDownRight, ArrowUpRight } from "lucide-react";
import { localeNumeros, texts } from "../../i18n";
import { TEXTOS as TEXTOS_BANDEJA } from "../../i18n/areas/bandeja";
import { deArea } from "../../i18n/areas/comun";
import { tEstadisticas as te } from "../../i18n/areas/estadisticas";
import { tFrases as tf } from "../../i18n/areas/estadisticas-frases";
import { tAyudas as ta } from "../../i18n/areas/estadisticas-ayudas";
import { tEstVistas as tv } from "../../i18n/areas/estadisticas-vistas";
import { tRegistros as tr } from "../../i18n/areas/registros";
import { tReportes } from "../../i18n/areas/reportes";
import { tSankey } from "../../i18n/areas/sankey";
import { tTendencias as tt } from "../../i18n/areas/tendencias";
import { money } from "../format";
import { GotaDice } from "../mascota/GotaDice";
import { COLOR_NECESIDAD } from "../FilaRegistro";
import { Monto } from "../Monto";
import { prefs } from "../preferencias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "../simbolos";
import { VistazoIA } from "../panel/InsightsIA";
import { magnitudDelCambio, textoDelCambio } from "./cambio";
import { MINIMO_DE_MOVIMIENTOS, unVistazo, type Vistazo } from "./hallazgos";
import { Chips, Tarjeta, type Explica } from "./Piezas";
import { Recorrido } from "./Sankey";
import { DE_LA_LISTA, LADOS, repartoDe, type DeLaLista, type Dimension, type Estadisticas, type Lado, type Reparto, type Trozo } from "./tipos";

const t = texts();
const tBandeja = deArea(TEXTOS_BANDEJA);

/** El gris con que la app pinta «Sin categoría» (`AppConstants.uncategorizedColorHex`). */
const GRIS_SIN_CATEGORIA = "#9CA3AF";
/** La nube no dice el color de una etiqueta: se reparten estos, por orden. */
const DE_ETIQUETAS = ["#6366F1", "#F59E0B", "#14B8A6", "#EC4899", "#0EA5E9", "#8B5CF6", "#F97316", "#22C55E"];

const niveles = tReportes.niveles;
const AGRUPAR: Record<DeLaLista, string> = { categorias: niveles.categoria, subcategorias: niveles.subcategoria, comercios: tBandeja.comercio, cuentas: niveles.cuenta };
const NOMBRE_LADO: Record<Lado, string> = { gasto: tr.gastos, ingreso: tr.ingresos, ambos: te.todo };
const ROTULO: Record<Lado, string> = { gasto: te.gastado, ingreso: tr.ingresos, ambos: te.total };

export function pct(v: number): string {
  return `${new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 1 }).format(v)} %`;
}

/** El de una parte del reparto: con un decimal, como la app («12.4 %»), y «<0.1 %» en vez de «0 %». */
export function pctDe(v: number): string {
  return v > 0 && v < 0.05 ? `<${pct(0.1)}` : pct(v);
}

/** Qué quiere decir que una cifra suba: en un gasto es peor; en un ingreso, mejor; con los dos juntos, ni una cosa ni la otra. */
export type Subir = "peor" | "mejor" | "igual";
export const SUBIR: Record<Lado, Subir> = { gasto: "peor", ingreso: "mejor", ambos: "igual" };

export function nombreTrozo(s: Trozo, dim: Dimension = "categorias"): string {
  if (dim === "necesidades") return t.app.necesidades[s.id ?? ""] ?? t.app.sinCategoria;
  if (dim === "comercios") return s.nombre ?? tBandeja.sinDescripcion;
  if (dim === "cuentas") return s.nombre ?? tReportes.sinCuenta;
  return s.nombre ?? (s.categoria_id ? te.sinSubcategoria : t.app.sinCategoria);
}

export function colorTrozo(s: Trozo, dim: Dimension = "categorias", i = 0): string {
  if (dim === "necesidades") return COLOR_NECESIDAD[s.id ?? ""] ?? COLOR_NECESIDAD.sin_clasificacion!;
  if (dim === "etiquetas") return DE_ETIQUETAS[i % DE_ETIQUETAS.length]!;
  return s.id === null && s.categoria_id === null ? GRIS_SIN_CATEGORIA : colorSeguro(s.color, COLOR_POR_DEFECTO);
}

/** El círculo de un trozo: el ícono y el color que manda la nube; «?» en lo que no tiene categoría. */
export function CirculoTrozo({ s, color, className, tam = 16, respaldo }: { s: Trozo; color?: string; className: string; tam?: number; /** El ícono de lo que no trae uno, en vez del «?». */ respaldo?: string }) {
  const Icono = s.icono || s.categoria_id || respaldo ? iconoLucide(s.icono, respaldo) : null;
  return (
    <span className={className} style={{ background: color ?? colorTrozo(s) }} aria-hidden="true">
      {Icono ? <Icono size={tam} strokeWidth={2.4} aria-hidden={true} focusable={false} /> : "?"}
    </span>
  );
}

/** La variación de Reportes, con un decimal, hasta que le toque su rediseño. En Estadísticas, `Cambio`. */
export function Variacion({ valor, subir }: { valor: number | null; subir: Subir }) {
  if (valor === null) return null;
  // Lo que se va a leer como «0 %» no sube ni baja.
  const v = Math.abs(valor) < 0.05 ? 0 : valor;
  const tono = v === 0 || subir === "igual" ? "" : v > 0 === (subir === "peor") ? " bad" : " good";
  return (
    <span className={`var${tono}`}>
      {v > 0 ? "▲" : v < 0 ? "▼" : "="} {pct(Math.abs(v))}
    </span>
  );
}

/** Cuánto cambió: con su flecha, en ámbar lo que empeora y en turquesa lo que mejora. */
export function Cambio({ valor, subir }: { valor: number | null; subir: Subir }) {
  if (valor === null) return null;
  const magnitud = magnitudDelCambio(valor);
  if (magnitud === "igual") return <span className="var est-cambio">{tReportes.igual}</span>;
  const tono = subir === "igual" || magnitud === "menor" ? "" : valor > 0 === (subir === "peor") ? " bad" : " good";
  const Flecha = valor > 0 ? ArrowUpRight : ArrowDownRight;
  return (
    <span className={`var est-cambio${tono}`}>
      <Flecha size={15} strokeWidth={2.4} aria-hidden={true} focusable={false} />
      <span className="solo-lectores">{valor > 0 ? "+" : "−"}</span>
      {textoDelCambio(valor)}
    </span>
  );
}

/** La lista de un reparto. Con `onAbrir`, lo que pertenece a una categoría abre su detalle. */
export function Trozos({
  lista,
  divisa,
  subir,
  dim = "categorias",
  onAbrir,
}: {
  lista: readonly Trozo[];
  divisa: string;
  subir: Subir;
  dim?: Dimension;
  onAbrir?: (categoria: string) => void;
}) {
  const max = Math.max(1, ...lista.map((x) => Math.abs(x.importe)));
  return (
    <>
      {lista.map((s, i) => {
        const color = colorTrozo(s, dim, i);
        const abrir = onAbrir && s.categoria_id;
        const dentro = (
          <>
            {dim === "necesidades" ? null : <CirculoTrozo s={s} color={color} className="circ chico" />}
            <span className="t">
              <span className="slice-h">
                <b>{nombreTrozo(s, dim)}</b>
                <span className="amt">
                  {s.aproximado ? "≈ " : ""}
                  <Monto importe={s.importe} divisa={divisa} />
                </span>
              </span>
              <span className="bar" aria-hidden="true">
                <i style={{ width: s.importe > 0 ? `${Math.max(2, (s.importe / max) * 100)}%` : 0, background: color }} />
              </span>
              <span className="sub">
                {[...(onAbrir && dim === "subcategorias" && s.categoria && s.categoria !== s.nombre ? [s.categoria] : []), s.importe < 0 ? te.devoluciones : pct(s.porcentaje), t.est.movimientos(s.movimientos)].join(" · ")}{" "}
                <Cambio valor={s.variacion} subir={subir} />
              </span>
            </span>
          </>
        );
        const key = `${s.categoria_id}-${s.id}`;
        return abrir ? (
          <button type="button" className="slice est-abre" key={key} onClick={() => onAbrir(abrir)}>
            {dentro}
          </button>
        ) : (
          <div className="slice" key={key}>
            {dentro}
          </div>
        );
      })}
    </>
  );
}

/** Una fila por trozo: el ícono, el nombre, lo que se quiera decir de él, su importe y su barra. `onAbrir` devuelve `null` si no abre nada. */
export function Filas({ lista, divisa, dim, tope, aLaDerecha, onAbrir }: { lista: readonly Trozo[]; divisa: string; dim: Dimension; /** El importe que llena la barra. */ tope: number; aLaDerecha: (s: Trozo) => ReactNode; onAbrir: (s: Trozo) => (() => void) | null }) {
  return (
    <div className="est-filas">
      {lista.map((s, i) => {
        const color = colorTrozo(s, dim, i);
        const abrir = onAbrir(s);
        const dentro = (
          <>
            <CirculoTrozo s={s} color={color} className="circ" tam={20} respaldo={dim === "cuentas" && s.id ? "building.columns.fill" : undefined} />
            <span className="est-fn">{nombreTrozo(s, dim)}</span>
            <span className="est-fd">{s.importe < 0 ? te.devoluciones : aLaDerecha(s)}</span>
            <span className="amt">
              {s.aproximado ? "≈ " : ""}
              <Monto importe={s.importe} divisa={divisa} />
            </span>
            <span className="bar" aria-hidden="true">
              <i style={{ width: s.importe > 0 ? `${Math.min(100, Math.max(1.5, (s.importe / tope) * 100))}%` : 0, background: color }} />
            </span>
          </>
        );
        const key = `${s.categoria_id}-${s.id}`;
        return abrir ? (
          <button type="button" className="est-fila" key={key} onClick={abrir}>
            {dentro}
          </button>
        ) : (
          <div className="est-fila" key={key}>
            {dentro}
          </div>
        );
      })}
    </div>
  );
}

/** Cuántas filas se ven antes de «Y N más». */
const FILAS = 10;

function Lista({ r, dim, divisa, subir, onAbrir }: { r: Reparto; dim: DeLaLista; divisa: string; subir: Subir; onAbrir: (s: Trozo) => (() => void) | null }) {
  const [todas, setTodas] = useState(false);
  const { variaciones } = prefs();
  const lista = r[dim];
  if (lista.length === 0) return <p className="empty">{te.vacio}</p>;
  const resto = lista.slice(FILAS);
  // Una sola escondida ocupa lo mismo que su aviso.
  const corta = !todas && resto.length > 1;
  return (
    <>
      <Filas lista={corta ? lista.slice(0, FILAS) : lista} divisa={divisa} dim={dim} tope={Math.max(1, ...lista.map((x) => x.importe))} aLaDerecha={(s) => <>{pctDe(s.porcentaje)}{variaciones ? <Cambio valor={s.variacion} subir={subir} /> : null}</>} onAbrir={onAbrir} />
      {resto.length > 1 ? (
        <button type="button" className="est-mas" aria-expanded={todas} onClick={() => setTodas(!todas)}>
          <span className="amt-s">{todas ? tSankey.verMenos : tv.yMasPor(resto.length, money(resto.reduce((n, x) => n + x.importe, 0), divisa))}</span>
        </button>
      ) : null}
    </>
  );
}

/** Lo que suman las partes con algo gastado: lo devuelto de más no es parte de nada. */
const sumaDe = (lista: readonly Trozo[]) => lista.reduce((n, x) => n + Math.max(0, x.importe), 0);

/** La barra partida de las necesidades: el porcentaje se escribe donde cabe. */
function BarraDeNecesidad({ lista }: { lista: readonly Trozo[] }) {
  const total = sumaDe(lista);
  return (
    <div className="est-apil" aria-hidden="true">
      {lista
        .filter((x) => x.importe > 0)
        .map((x) => (
          <span key={x.id} style={{ flexGrow: x.importe, background: colorTrozo(x, "necesidades") }}>
            {x.importe / total > 0.16 ? pctDe((x.importe / total) * 100) : null}
          </span>
        ))}
    </div>
  );
}

/**
 * Las tres necesidades del Resumen (EST-32): lo que no tiene clasificación va con Opcional, como en la app (`calculateNeedDistribution`,
 * decisión de Jürgen del 23-oct-2026). En Distribución sale aparte.
 */
export function necesidadesDelResumen(lista: readonly Trozo[]): Trozo[] {
  const de = (id: string) => lista.find((x) => x.id === id);
  const sin = Math.max(0, de("sin_clasificacion")?.importe ?? 0);
  const opcional = de("opcional") ?? { ...(de("sin_clasificacion") ?? lista[0]!), id: "opcional", importe: 0 };
  return [de("esencial"), de("prioritaria"), { ...opcional, importe: Math.max(0, opcional.importe) + sin }].filter((x): x is Trozo => x !== undefined && x.importe > 0);
}

/** La barra con la parte de cada una, sin importes: la del Resumen. */
export function NecesidadEnResumen({ lista }: { lista: readonly Trozo[] }) {
  const tres = necesidadesDelResumen(lista);
  const total = sumaDe(tres);
  return (
    <>
      <BarraDeNecesidad lista={tres} />
      <ul className="est-necs">
        {tres.map((x) => (
          <li key={x.id}>
            <span>
              <i style={{ background: colorTrozo(x, "necesidades") }} aria-hidden="true" />
              {nombreTrozo(x, "necesidades")} <span className="est-pct">{pctDe((x.importe / total) * 100)}</span>
            </span>
          </li>
        ))}
      </ul>
    </>
  );
}

/** Lo gastado por necesidad, con lo del período anterior (EST-31). */
function PorNecesidad({ lista, divisa }: { lista: readonly Trozo[]; divisa: string }) {
  const { variaciones } = prefs();
  const con = lista.filter((x) => x.importe > 0);
  const total = sumaDe(lista);
  if (total <= 0) return <p className="empty">{t.est.sinGastosPeriodo}</p>;
  return (
    <>
      <BarraDeNecesidad lista={lista} />
      <ul className="est-necs">
        {con.map((x) => (
          <li key={x.id}>
            <span>
              <i style={{ background: colorTrozo(x, "necesidades") }} aria-hidden="true" />
              {nombreTrozo(x, "necesidades")}
              <span className="solo-lectores"> {pctDe((x.importe / total) * 100)}</span>
            </span>
            <span className="amt">
              {x.aproximado ? "≈ " : ""}
              <Monto importe={x.importe} divisa={divisa} />
            </span>
            {variaciones && x.anterior !== null ? (
              <small>
                <span className="amt-s">{tReportes.antes.replace("%@", money(x.anterior, divisa))}</span>
                <Cambio valor={x.variacion} subir="peor" />
              </small>
            ) : null}
          </li>
        ))}
      </ul>
    </>
  );
}

/** Cuántas etiquetas se nombran antes de «Y N más», que abre las demás (EST-30). */
const ETIQUETAS = 8;

function PorEtiqueta({ lista, divisa, hayMovimientos }: { lista: readonly Trozo[]; divisa: string; hayMovimientos: boolean }) {
  const [todas, setTodas] = useState(false);
  if (lista.length === 0) return <p className="empty">{hayMovimientos ? te.vacioEtiquetas : te.vacio}</p>;
  return (
    <>
      <div className="est-lin">
        {(todas ? lista : lista.slice(0, ETIQUETAS)).map((x) => (
          <div key={x.id}>
            <span>
              {nombreTrozo(x, "etiquetas")}
              <small>{t.est.movimientos(x.movimientos)}</small>
            </span>
            <span className="amt">
              {x.aproximado ? "≈ " : ""}
              <Monto importe={x.importe} divisa={divisa} />
            </span>
          </div>
        ))}
      </div>
      {lista.length > ETIQUETAS ? (
        <button type="button" className="est-mas" aria-expanded={todas} onClick={() => setTodas(!todas)}>
          {todas ? tSankey.verMenos : te.yMas(lista.length - ETIQUETAS)}
        </button>
      ) : null}
      <p className="est-nota">{te.variasEtiquetas}</p>
    </>
  );
}

/** Desde qué parte del gasto una sola cosa merece que la Gota la nombre. */
const PESA = 25;

/** Lo que dice la Gota de «Tu mes de un vistazo» (`CategoriesTabView.findingText`). */
function fraseDelVistazo(v: Vistazo, anterior: string): string {
  switch (v.tipo) {
    case "sin_movimientos":
      return tf.sinMovimientos;
    case "nueva":
      return tf.categoriaNueva(v.nombre);
    case "sube":
      return tf.categoriaSube(v.porcentaje, v.nombre, anterior);
    case "baja":
      return tf.categoriaBaja(v.porcentaje, v.nombre, anterior);
    case "concentrado":
      return tf.concentrado(v.porcentaje, v.nombre);
    case "partida":
      return tf.mayorPartida(v.porcentaje, v.nombre, v.de);
    case "repartido":
      return tf.repartido(v.porcentaje);
  }
}

/** «Alquiler es el 45 % de tu gasto. Sin contarlo, lo que más pesa es Supermercado, con el 48 %.» */
function LoQueMasPesa({ r }: { r: Reparto }) {
  const lista = r.subcategorias.filter((x) => x.id !== null && x.importe > 0);
  const total = r.subcategorias.reduce((n, x) => n + Math.max(0, x.importe), 0);
  const [a, b] = lista;
  if (!a || !b || (a.importe / total) * 100 < PESA) return null;
  return (
    <GotaDice sitio="presupuestos" estado="reposo">
      <b>{tv.pesa(nombreTrozo(a), pctDe((a.importe / total) * 100))}</b> {tv.sinContarlo(nombreTrozo(b), pctDe((b.importe / (total - a.importe)) * 100))}
    </GotaDice>
  );
}

const TITULO: Record<Lado, string> = { gasto: tv.enQue, ingreso: tv.deDonde, ambos: tt.entradasYSalidas };

/** El «?» de la lista: qué suma la cifra de arriba y qué no (`HeroInfoSheet` de la app). */
const EXPLICA: Record<Lado, Explica> = {
  gasto: [ta.gastos, [ta.noCuentaP, ta.noCuentaR], ta.conFiltros],
  ingreso: [ta.ingresos, [ta.noCuentaP, ta.noCuentaR], ta.conFiltros],
  ambos: [ta.juntos, [ta.noCuentaP, ta.noCuentaR], ta.conFiltros],
};

export function Distribucion({
  d,
  lado,
  dim,
  contra,
  vistazo,
  enCurso,
  soloGastos,
  unLado,
  query,
  onLado,
  onDim,
  onAbrir,
  onRegistros,
}: {
  d: Estadisticas;
  lado: Lado;
  dim: Dimension;
  /** «frente a 1–16 nov», o `null` sin comparación. */
  contra: string | null;
  /** «Tu mes de un vistazo» y cómo se llama el período con el que se compara. */
  vistazo: { titulo: string; anterior: string | null };
  enCurso: boolean;
  soloGastos: boolean;
  /** Solo hay un lado que ver, por el modo o por el filtro de tipo: no se elige. */
  unLado: boolean;
  query: string;
  onLado: (l: Lado) => void;
  onDim: (d: Dimension) => void;
  onAbrir: (categoria: string) => void;
  /** Los registros de un comercio o de una cuenta. */
  onRegistros: (de: { comercio?: string; cuenta?: string }) => void;
}) {
  const r = repartoDe(d, lado);
  const divisa = d.distribucion.divisa;
  const enLista = (DE_LA_LISTA as readonly Dimension[]).includes(dim) ? (dim as DeLaLista) : "categorias";
  // Desde el Panel se llega a «Etiquetas» o «Necesidades», que tienen su tarjeta más abajo.
  useEffect(() => {
    if (dim === "etiquetas" || dim === "necesidades") document.getElementById(`est-${dim}`)?.scrollIntoView({ block: "center" });
  }, []);

  const abrir = (s: Trozo): (() => void) | null => {
    if (enLista === "comercios") return s.nombre ? () => onRegistros({ comercio: s.nombre! }) : null;
    if (enLista === "cuentas") return s.id ? () => onRegistros({ cuenta: s.id! }) : null;
    return s.categoria_id ? () => onAbrir(s.categoria_id!) : null;
  };

  return (
    <>
      <Recorrido d={d} enCurso={enCurso} soloGastos={soloGastos} query={query} onAbrir={onAbrir} />
      <div className="est-suma">
        {unLado ? null : (
          <div className="reg-tipo est-lados" role="group" aria-label={tr.tipo}>
            {LADOS.map((l) => (
              <button key={l} type="button" aria-pressed={lado === l} onClick={() => onLado(l)}>
                {NOMBRE_LADO[l]}
              </button>
            ))}
          </div>
        )}
        <p className="est-total">
          <span>{ROTULO[lado]}</span>
          <span className="amt">
            {r.aproximado ? "≈ " : ""}
            <Monto importe={r.total} divisa={divisa} tam="media" />
          </span>
          {contra ? (
            <>
              <Cambio valor={r.variacion} subir={SUBIR[lado]} />
              {r.variacion !== null ? <small>{contra}</small> : null}
            </>
          ) : null}
        </p>
      </div>
      <div className="est-par ancha">
        <Tarjeta titulo={TITULO[lado]} explica={EXPLICA[lado]} lado={<Chips<DeLaLista> valor={enLista} etiqueta={te.agrupar} onChange={onDim} opciones={DE_LA_LISTA.map((x) => [x, AGRUPAR[x]] as const)} />}>
          <Lista key={`${lado}-${enLista}`} r={r} dim={enLista} divisa={divisa} subir={SUBIR[lado]} onAbrir={abrir} />
        </Tarjeta>
        <div className="est-col">
          {lado === "ingreso" ? null : (
            <Tarjeta titulo={tv.porNecesidad} id="est-necesidades" explica={[ta.necesidad]}>
              <PorNecesidad lista={r.necesidades} divisa={divisa} />
            </Tarjeta>
          )}
          <Tarjeta titulo={tv.porEtiqueta} id="est-etiquetas" explica={lado === "gasto" ? [ta.etiquetas] : undefined}>
            <PorEtiqueta lista={r.etiquetas} divisa={divisa} hayMovimientos={r.categorias.length > 0} />
          </Tarjeta>
          {lado !== "gasto" ? null : d.resumen.movimientos >= MINIMO_DE_MOVIMIENTOS ? (
            <VistazoIA
              consulta={query}
              solo={{ pagina: "resumen", foto: { registros: d.resumen.movimientos, totales: [d.resumen.gastos, d.resumen.ingresos] }, registros: d.resumen.movimientos }}
              titulo={vistazo.titulo}
              reglas={
                <GotaDice sitio="presupuestos" estado="reposo">
                  <span className="amt-s">{fraseDelVistazo(unVistazo(r, vistazo.anterior !== null), vistazo.anterior ?? "")}</span>
                </GotaDice>
              }
            />
          ) : (
            <LoQueMasPesa r={r} />
          )}
        </div>
      </div>
    </>
  );
}
