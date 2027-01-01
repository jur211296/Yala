/**
 * Reportes › Comparativa (lote 19 de la auditoría del 16-dic-2026; rediseño del 28-dic-2026, pieza 11): lo de un período
 * al lado de lo del período con el que se compara. Arriba, cuatro cifras con su cambio y seis meses de historia; después,
 * «Qué movió tu gasto» y lo que más cambió; al final, la tabla que se abre por categoría, necesidad o cuenta. Solo lectura.
 *
 * Las cifras las arma el servidor (`worker/lecturas/comparativa.ts`) con las reglas de Estadísticas: el total de
 * «Ingresos» y «Gastos» es el de Estadísticas en el mismo período. Aquí se elige el período, con qué se compara y los
 * niveles, que van en la dirección (Atrás y recargar los conservan), y se pliega, se pinta y se descarga en CSV. Los filtros son
 * los de Estadísticas, con su hoja y sus chips (EST-49): van en la dirección, menos el importe y la nota, que van en el historial.
 *
 * Como en la app, un gasto se lee sin signo y el cambio es lo que subió o bajó en dinero. Turquesa: entra o mejora. Ámbar:
 * un gasto que subió. Siempre con su flecha o su signo. En el celular la tabla deja el nombre, el importe y el cambio.
 */
import { Fragment, useCallback, useEffect, useMemo, useState, type ReactNode } from "react";
import { ArrowDown, ArrowDownRight, ArrowLeftRight, ArrowUp, ArrowUpRight, ChevronRight, Download, SlidersHorizontal, Table2, X } from "lucide-react";
import { locale, localeNumeros, texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tAyudas as ta } from "../i18n/areas/estadisticas-ayudas";
import { tFlujo } from "../i18n/areas/flujo";
import { tRegistros } from "../i18n/areas/registros";
import { tReportes as tr } from "../i18n/areas/reportes";
import type { Comparativa, Contra, Dimension, Nodo } from "../../worker/lecturas/comparativa";
import { round2 } from "../../../../shared-core/src/logic/types";
import { escribirPeriodo, formaDelRango, leerPeriodo, limites, type Calendario, type Limites, type Periodo } from "../../worker/lecturas/periodos";
import { desempaquetar, empaquetar, filtrosDeDireccion, getJson, poner, sinMontoSuelto, valores, type Categoria, type Filtros, type OpcionesRegistros } from "./api";
import { csvEscaped } from "./csv";
import { magnitudDelCambio, textoDelCambio } from "./estadisticas/cambio";
import { contraElegida, eligeContra, recordarContra, tramoEnFrase, unAnioAntes } from "./estadisticas/contra";
import { useAyuda, type Explica } from "./estadisticas/Piezas";
import { cuantosFiltros, filtrosDeEst, soloTipo } from "./estadisticas/tipos";
import { COLOR_NECESIDAD } from "./FilaRegistro";
import { compartir } from "./filtrosCompartidos";
import { FlujoDeCaja } from "./FlujoDeCaja";
import { money, moneyParts, todayKey } from "./format";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto } from "./Monto";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion, type Sec } from "./navegacion";
import { calendarioDePrefs, mesEnFrase, periodoInicial, prefs } from "./preferencias";
import { ChipsFiltros, HojaFiltros, SelectorPeriodo } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { colorSeguro, iconoLucide } from "./simbolos";
import "./registros-filtros.css";
import "./reportes.css";

const t = texts();
const tc = deArea(TEXTOS);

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

/** Las filas de debajo que vale la pena abrir: una sola que diga «Sin subcategoría» repite la de arriba. */
export function hijosQueSeAbren(n: Nodo): Nodo[] {
  return n.hijos.length === 1 && n.hijos[0]!.dimension === "subcategoria" && n.hijos[0]!.clave === null ? [] : n.hijos;
}

export { eligeContra };

// ─── Lo que se lee de la dirección ─────────────────────────────────────────────────────────────────────────────

/** Los tres accesos de la tabla. Cualquier otra combinación se arma con «Desglosar». */
const ACCESOS = {
  categoria: ["tipo", "categoria", "subcategoria"],
  necesidad: ["tipo", "necesidad"],
  cuenta: ["tipo", "cuenta"],
} as const satisfies Record<string, readonly Dimension[]>;
type Acceso = keyof typeof ACCESOS;

/** Qué acceso es esta lista de niveles, o `null` si es una combinación propia. Un enlace viejo por categoría también vale. */
export function accesoDe(niveles: readonly Dimension[]): Acceso | null {
  const lista = niveles.join(",");
  if (lista === "tipo,categoria") return "categoria";
  return (Object.keys(ACCESOS) as Acceso[]).find((a) => ACCESOS[a].join(",") === lista) ?? null;
}

interface Estado {
  periodo: Periodo;
  contra: Contra;
  niveles: Dimension[];
  /** Por cuenta, cada línea de una tarjeta con varias divisas por su lado (EST-25). */
  porLinea: boolean;
  filtros: Filtros;
}

/** `guardado`: los filtros del historial, que mandan; sin ellos (un enlace), los de la dirección. */
export function estadoDe(q: Readonly<Record<string, string>>, guardado = ""): Estado {
  const enHistorial = desempaquetar(guardado, {}).filtros;
  return {
    periodo: leerPeriodo(q.periodo) ?? periodoInicial(),
    // Sin nada en la dirección, lo último que se eligió aquí o en Estadísticas.
    contra: q.contra === "anio" || q.contra === "anterior" ? q.contra : contraElegida(),
    niveles: (q.niveles ? leerNiveles(q.niveles) : null) ?? [...ACCESOS.categoria],
    porLinea: q.tarjetas === "linea",
    filtros: filtrosDeEst(Object.keys(enHistorial).length > 0 ? enHistorial : filtrosDeDireccion(q)),
  };
}

// ─── Nombres ───────────────────────────────────────────────────────────────────────────────────────────────────

const fecha = (day: string) => new Date(Number(day.slice(0, 4)), Number(day.slice(5, 7)) - 1, Number(day.slice(8, 10)));
const finDeMes = (day: string) => {
  const d = fecha(day);
  return new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
};

/** Cómo se llama un tramo en la cabecera: «enero de 2027», «2026» o «1–15 ene». */
export function nombreTramo({ desde, hasta }: Limites, hoy: string, mes: "short" | "long" = "short"): string {
  const mismoAnio = desde.slice(0, 4) === hasta.slice(0, 4);
  if (mismoAnio && desde.endsWith("-01-01") && hasta.endsWith("-12-31")) return desde.slice(0, 4);
  if (desde.slice(0, 7) === hasta.slice(0, 7) && desde.endsWith("-01") && Number(hasta.slice(8)) === finDeMes(hasta)) {
    return new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric" }).format(fecha(desde));
  }
  const conAnio = !mismoAnio || desde.slice(0, 4) !== hoy.slice(0, 4);
  const f = new Intl.DateTimeFormat(locale(), { day: "numeric", month: mes, ...(conAnio ? { year: "numeric" } : {}) });
  return desde === hasta ? f.format(fecha(desde)) : f.formatRange(fecha(desde), fecha(hasta));
}

/** ¿El período es un mes, entero o en curso? Entonces se nombra por su mes. */
function esMes(p: Periodo, cal: Calendario): boolean {
  return p.tipo === "mes" || p.tipo === "pasado" || (p.tipo === "rango" && formaDelRango(p, cal) === "mes");
}

/** «noviembre», o «noviembre de 2025» si no es del año en curso. */
function nombreMes(day: string, hoy: string, mes: "short" | "long" = "long"): string {
  return new Intl.DateTimeFormat(locale(), { month: mes, ...(day.slice(0, 4) !== hoy.slice(0, 4) ? { year: "numeric" } : {}) }).format(fecha(day));
}

/** El primer día del mes de antes. */
const mesAntes = (day: string) => {
  const [y, m] = [Number(day.slice(0, 4)), Number(day.slice(5, 7))];
  return `${String(m === 1 ? y - 1 : y).padStart(4, "0")}-${String(m === 1 ? 12 : m - 1).padStart(2, "0")}-01`;
};

const conMayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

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
  // El mismo nombre que en la pantalla, y con su signo: «Te faltó −100» se leería como dos negaciones (EST-55).
  const neto = ["", tr.teQuedo, d.divisa, dos(d.neto.actual), ...(anterior ? [dos(d.neto.anterior), dos(d.neto.anterior === null ? null : d.neto.actual - d.neto.anterior), d.neto.variacion === null ? "" : d.neto.variacion.toFixed(2)] : [])];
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

// ─── Lo que se lee de los datos ────────────────────────────────────────────────────────────────────────────────

/** Una cifra de arriba. `antes`: `null` si no hubo nada con qué comparar. */
interface Cifra {
  ahora: number;
  antes: number | null;
  aproximado: boolean;
}

/** Qué parte de lo que entró se quedó, en %. Si se gastó más, nada: 0. Sin ingresos no hay de qué. */
export function guardado(ingresos: number, neto: number): number | null {
  return ingresos > 0 ? Math.max(0, Math.round((neto / ingresos) * 100)) : null;
}

export function cifrasDe(d: Pick<Comparativa, "arbol" | "neto">): { ingresos: Cifra; gastos: Cifra; neto: Cifra; guardaste: { ahora: number | null; antes: number | null } } {
  // Con algo en el período anterior, un lado que no tuvo nada fue cero.
  const hubo = d.neto.anterior !== null;
  const lado = (ingreso: boolean): Cifra => {
    const n = d.arbol.find((x) => x.dimension === "tipo" && x.ingreso === ingreso);
    return { ahora: n ? visto(n, n.importe) : 0, antes: hubo ? (n && n.anterior !== null ? visto(n, n.anterior) : 0) : null, aproximado: n?.aproximado ?? false };
  };
  const [ingresos, gastos] = [lado(true), lado(false)];
  return {
    ingresos,
    gastos,
    neto: { ahora: d.neto.actual, antes: d.neto.anterior, aproximado: d.neto.aproximado },
    guardaste: { ahora: guardado(ingresos.ahora, d.neto.actual), antes: d.neto.anterior === null ? null : guardado(ingresos.antes ?? 0, d.neto.anterior) },
  };
}

/** Las categorías que más movieron el gasto: hasta ocho, de la que más subió a la que más bajó. */
export function loQueMovio(categorias: readonly Nodo[], tope = 8): { nodo: Nodo; cambio: number }[] {
  return categorias
    .map((nodo) => ({ nodo, cambio: cambioMostrado(nodo) }))
    .filter((x) => x.cambio !== 0)
    .sort((a, b) => Math.abs(b.cambio) - Math.abs(a.cambio))
    .slice(0, tope)
    .sort((a, b) => b.cambio - a.cambio);
}

/** Las tres subcategorías que más cambiaron, para arriba o para abajo. Lo que no tiene subcategoría es de su categoría. */
export function loQueMasCambio(categorias: readonly Nodo[]): { nodo: Nodo; categoria: Nodo; cambio: number }[] {
  return categorias
    .flatMap((categoria) => categoria.hijos.map((nodo) => ({ nodo, categoria, cambio: cambioMostrado(nodo) })))
    .filter((x) => x.cambio !== 0)
    .sort((a, b) => Math.abs(b.cambio) - Math.abs(a.cambio))
    .slice(0, 3);
}

type Paso = Pick<Nodo, "dimension" | "clave"> & Partial<Pick<Nodo, "divisa">>;

/**
 * Los filtros de Registros que dan lo de una fila, o `null` si no se abre: se abre la de una cuenta o una categoría (o subcategoría),
 * sola o combinadas. Parten de los que hay puestos, para que la lista sume lo mismo que la fila. `camino`: la fila y las de encima.
 * `porLinea`: la principal de una tarjeta es solo su divisa, y Registros, que abre la tarjeta entera, lo necesita dicho.
 */
export function filtrosDeFila(camino: readonly Paso[], filtros: Filtros, categorias: readonly Categoria[] = [], porLinea = false): Filtros | null {
  let f = filtros;
  let algo = false;
  for (const { dimension, clave, divisa } of camino) {
    if (dimension === "tipo") continue;
    if (clave === null || (dimension !== "categoria" && dimension !== "subcategoria" && dimension !== "cuenta")) return null;
    algo = true;
    if (dimension === "cuenta") {
      f = poner(f, "cuenta", clave);
      if (porLinea && divisa) f = poner(f, "divisa", divisa);
    } else {
      // Con solo algunas subcategorías filtradas, la fila de su categoría es la suma de esas y no la categoría entera.
      const suyas = categorias.find((c) => c.id === clave)?.subcategorias.map((x) => x.id) ?? [];
      const puestas = valores(f, "categoria");
      const algunas = dimension === "categoria" && !puestas.includes(clave) ? puestas.filter((x) => suyas.includes(x)) : [];
      f = poner(f, "categoria", algunas.length > 0 ? algunas : clave);
    }
  }
  return algo ? f : null;
}

/** La dirección de Registros con esos filtros en ese período; los que no caben en ella van en `texto`. */
export function enRegistros(filtros: Filtros | null, periodo: Periodo, home: Sec): { url: string; texto: string } | null {
  return filtros && { url: escribirDireccion({ sec: "registros", q: { periodo: escribirPeriodo(periodo), cuenta: filtros.cuenta, categoria: filtros.categoria } }, home), texto: empaquetar({ texto: "", filtros }) };
}

/** «Ingresos menos gastos. En noviembre te quedaron S/ 300.» (`NetFlowSummaryView`): un mes o un año enteros van sin artículo. */
export function fraseDelNeto(d: Pick<Comparativa, "anterior" | "neto" | "divisa">, hoy: string): string {
  if (!d.anterior || d.neto.anterior === null) return tr.neto.resta;
  const { desde, hasta } = d.anterior;
  const anio = desde.endsWith("-01-01") && hasta === `${desde.slice(0, 4)}-12-31`;
  const mes = !anio && desde.slice(0, 7) === hasta.slice(0, 7) && desde.endsWith("-01") && Number(hasta.slice(8)) === finDeMes(hasta);
  const cuando = anio ? desde.slice(0, 4) : mes ? mesEnFrase(fecha(desde), { month: "long", ...(desde.slice(0, 4) !== hoy.slice(0, 4) ? { year: "numeric" } : {}) }) : tramoEnFrase(d.anterior, hoy);
  const queda = d.neto.anterior >= 0;
  const frase = anio || mes ? (queda ? tr.neto.quedo : tr.neto.falto) : queda ? tr.neto.quedoDias : tr.neto.faltoDias;
  return frase(cuando, `${d.neto.anteriorAproximado ? "≈ " : ""}${money(Math.abs(d.neto.anterior), d.divisa)}`);
}

// ─── Piezas ────────────────────────────────────────────────────────────────────────────────────────────────────

/** Una plantilla («%1$@», «%2$@» o «%@») con piezas dentro, no solo texto. */
function conHuecos(plantilla: string, ...piezas: ReactNode[]): ReactNode {
  return plantilla.split(/(%\d\$@|%@)/).map((x, i) => <Fragment key={i}>{/^%(\d\$)?@$/.test(x) ? piezas[x === "%@" ? 0 : Number(x[1]) - 1] : x}</Fragment>);
}

const entero = (v: number) => new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 0 }).format(v);
const enPorciento = (v: number) => `${entero(v)}\u00a0%`;

/** Un importe sin decimales, para leer de corrido. Menos de uno va entero: redondeado diría cero. */
function Redondo({ importe, divisa }: { importe: number; divisa: string }) {
  const chico = importe !== 0 && Math.abs(importe) < 1;
  const p = moneyParts(chico ? importe : Math.round(importe), divisa);
  return <span className="amt-s rep-red">{p ? `${p.antes}${p.signo}${p.entero}${chico ? p.decimales : ""}` : "—"}</span>;
}

/** El cambio con su flecha: turquesa si mejora, ámbar si un gasto subió, gris si apenas cambió. `texto`: lo que cambió, si no es un %. */
function Flecha({ sube, bien, menor, children }: { sube: boolean; bien: boolean; menor?: boolean; children: ReactNode }) {
  const Icono = sube ? ArrowUpRight : ArrowDownRight;
  return (
    <span className={menor ? "rep-cam" : `rep-cam ${bien ? "bien" : "ojo"}`}>
      <Icono aria-hidden={true} focusable={false} />
      <span className="solo-lectores">{sube ? "+" : "−"}</span>
      {children}
    </span>
  );
}

function Cambio({ ahora, antes, ingreso }: { ahora: number; antes: number | null; ingreso: boolean }) {
  const c = round2(ahora - (antes ?? 0));
  if (!antes) return <span className="rep-cam">{c === 0 ? "—" : tr.nuevo}</span>;
  const variacion = (c / Math.abs(antes)) * 100;
  const magnitud = magnitudDelCambio(variacion);
  if (magnitud === "igual") return <span className="rep-cam">{tr.igual}</span>;
  return (
    <Flecha sube={c > 0} bien={c > 0 === ingreso} menor={magnitud === "menor"}>
      {textoDelCambio(variacion)}
    </Flecha>
  );
}

/** Seis meses en barras chicas. El del período va en índigo; un mes sin nada (o en contra) deja solo su marca. */
function Seis({ alturas, enCurso }: { alturas: readonly number[]; enCurso: boolean }) {
  const max = Math.max(...alturas, 0);
  return (
    <span className="rep-seis" aria-hidden="true">
      {alturas.map((v, i) => (
        <i key={i} className={enCurso && i === alturas.length - 1 ? "a" : undefined} style={{ height: `${v > 0 ? Math.max(10, (v / max) * 100) : 5}%` }} />
      ))}
    </span>
  );
}

function Disco({ nodo, de }: { nodo: Nodo; de?: Nodo }) {
  if (nodo.dimension === "necesidad") return <span className="rep-punto" style={{ background: COLOR_NECESIDAD[nodo.clave ?? ""] ?? COLOR_NECESIDAD.sin_clasificacion }} aria-hidden="true" />;
  if (nodo.dimension === "tipo" || nodo.dimension === "divisa") return null;
  const Icono = iconoLucide(nodo.icono ?? de?.icono);
  return (
    <span className="circ rep-disco" style={{ background: colorSeguro(nodo.color ?? de?.color, "var(--ant)") }} aria-hidden="true">
      <Icono size={15} strokeWidth={2.2} aria-hidden={true} focusable={false} />
    </span>
  );
}

function Chips<T extends string>({ rotulo, ops, valor, onChange, children }: { rotulo: string; ops: readonly (readonly [T, string])[]; valor: T | null; onChange: (v: T) => void; children?: ReactNode }) {
  return (
    <div className="rep-chips" role="group" aria-label={rotulo}>
      {ops.map(([k, nombre]) => (
        <button key={k} type="button" aria-pressed={k === valor} onClick={() => onChange(k)}>
          {nombre}
        </button>
      ))}
      {children}
    </div>
  );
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

/** Una de las cuatro cifras, con su «?». */
function Kpi({ rotulo, explica, children }: { rotulo: string; explica?: Explica; children: ReactNode }) {
  const { boton, texto } = useAyuda(explica, `${rotulo}. ${ta.queSignifica}`);
  return (
    <section className="cd rep-kpi" aria-label={rotulo}>
      <span className="rep-rot">
        {rotulo}
        {boton}
      </span>
      {children}
      {texto}
    </section>
  );
}

/** Las cuatro cifras. Con un solo lado a la vista («Solo gastos» en Ajustes, o el filtro de tipo), solo la suya. */
function Cifras({ d, enCurso, unLado }: { d: Comparativa; enCurso: boolean; unLado: "gasto" | "ingreso" | null }) {
  const c = cifrasDe(d);
  const una = (rotulo: string, x: Cifra, ingreso: boolean, alturas: number[], explica: string, falta = false) => (
    <Kpi rotulo={rotulo} explica={[explica, [ta.noCuentaP, ta.noCuentaR]]}>
      <div>
        <span className={`rep-kpi-v${Math.abs(x.ahora) >= 1e6 ? " larga" : ""}`}>
          {x.aproximado ? <span className="rep-aprox">≈</span> : null}
          <Monto importe={falta ? Math.abs(x.ahora) : x.ahora} divisa={d.divisa} tam="media" className="amt-s" />
        </span>
        <Seis alturas={alturas} enCurso={enCurso} />
      </div>
      {d.anterior ? (
        <p>
          <Cambio ahora={x.ahora} antes={x.antes} ingreso={ingreso} />
          {x.antes === null ? null : <span>{conHuecos(tr.antes, <Redondo importe={x.antes} divisa={d.divisa} />)}</span>}
        </p>
      ) : null}
    </Kpi>
  );
  const gastos = una(tr.gastos, c.gastos, false, d.meses.map((m) => m.gastos), ta.gastos);
  const ingresos = una(tr.ingresos, c.ingresos, true, d.meses.map((m) => m.ingresos), ta.ingresos);
  if (unLado) return <div className="rep-kpis una">{unLado === "gasto" ? gastos : ingresos}</div>;
  const { ahora, antes } = c.guardaste;
  return (
    <div className="rep-kpis">
      {ingresos}
      {gastos}
      {una(c.neto.ahora >= 0 ? tr.teQuedo : tr.teFalto, c.neto, true, d.meses.map((m) => m.ingresos - m.gastos), ta.queda, c.neto.ahora < 0)}
      <section className="cd rep-kpi" aria-label={tr.guardaste}>
        <span className="rep-rot">{tr.guardaste}</span>
        <div>
          <span className="rep-kpi-v">{ahora === null ? "—" : enPorciento(ahora)}</span>
        </div>
        {ahora !== null && antes !== null ? (
          <p>
            {ahora === antes ? (
              <span className="rep-cam">{tr.igual}</span>
            ) : (
              <Flecha sube={ahora > antes} bien={ahora > antes}>
                {tr.enPuntos(entero(Math.abs(ahora - antes)))}
              </Flecha>
            )}
            <span>{conHuecos(tr.antes, enPorciento(antes))}</span>
          </p>
        ) : null}
      </section>
    </div>
  );
}

/** Una fila que lleva a Registros si se puede (`filtrosDeFila`); si no, solo se lee. */
function Fila({ a, className, children }: { a: { url: string; texto: string } | null; className: string; children: ReactNode }) {
  return a ? (
    <button type="button" className={className} title={tr.verRegistros} onClick={() => nav().ir(a.url, { texto: a.texto })}>
      {children}
    </button>
  ) : (
    <div className={className}>{children}</div>
  );
}

/** «Qué movió tu gasto», lo que dice la Gota y lo que más cambió. */
function Movio({ d, lapso, home, abre }: { d: Comparativa; lapso: string; home: Sec; abre: Abre }) {
  const lista = loQueMovio(d.categorias);
  const { gastos } = cifrasDe(d);
  if (gastos.antes === null || lista.length === 0) return null;
  const max = Math.max(...lista.map((x) => Math.abs(x.cambio)));
  const dif = round2(gastos.ahora - gastos.antes);
  const [sube, baja] = [lista[0]!, lista[lista.length - 1]!];
  const dinero = (v: number) => <Redondo importe={Math.abs(v)} divisa={d.divisa} />;
  return (
    <div className="rep-par">
      <section className="cd rep-cd">
        <h2>{tr.queMovio}</h2>
        <div className="rep-mueve">
          {lista.map(({ nodo, cambio }) => (
            <Fila key={nodo.id} a={abre([nodo])} className="rep-mv">
              <Disco nodo={nodo} />
              <span className="rep-mv-n">{nombreFila(nodo)}</span>
              <span className="rep-dv" aria-hidden="true">
                <i className={cambio > 0 ? "sube" : "baja"} style={{ width: `${Math.max(1, (Math.abs(cambio) / max) * 50)}%` }} />
              </span>
              <Monto importe={cambio} divisa={d.divisa} signo className="amt-s" />
            </Fila>
          ))}
        </div>
        <p className="rep-ley">
          <span className="menos">{tr.gastasteMenos}</span>
          <span className="mas">{tr.gastasteMas}</span>
        </p>
      </section>
      <div className="rep-col">
        <GotaDice
          sitio="presupuestos"
          acciones={
            <button type="button" className="rep-ir" onClick={() => nav().ir(escribirDireccion({ sec: "ia" }, home))}>
              {tr.preguntale}
              <ChevronRight aria-hidden={true} focusable={false} />
            </button>
          }
        >
          <b>{conHuecos(dif === 0 ? tr.fraseIgual : dif > 0 ? tr.fraseMas : tr.fraseMenos, dinero(dif), lapso)}</b>{" "}
          {sube.cambio > 0 ? <>{conHuecos(tr.masSubio, nombreFila(sube.nodo), dinero(sube.cambio))} </> : null}
          {baja.cambio < 0 ? conHuecos(tr.masBajo, nombreFila(baja.nodo), dinero(baja.cambio)) : null}
        </GotaDice>
        <section className="cd rep-cd">
          <h2>{tr.masCambio}</h2>
          <div className="rep-lista">
            {loQueMasCambio(d.categorias).map(({ nodo, categoria, cambio }) => (
              <Fila key={nodo.id} a={abre(nodo.clave === null ? [categoria] : [categoria, nodo])} className="rep-fila">
                <Disco nodo={nodo} de={categoria} />
                <span className="rep-fila-t">
                  <b>{nombreFila(nodo.clave === null ? categoria : nodo)}</b>
                  <small>
                    <Redondo importe={visto(nodo, nodo.anterior ?? 0)} divisa={d.divisa} /> → <Redondo importe={visto(nodo, nodo.importe)} divisa={d.divisa} />
                  </small>
                </span>
                <Monto importe={cambio} divisa={d.divisa} signo className="amt-s" />
              </Fila>
            ))}
          </div>
        </section>
      </div>
    </div>
  );
}

/** Registros con lo de una fila, y con los filtros puestos; `null` si esa fila no se abre. */
type Abre = (camino: readonly Nodo[]) => ReturnType<typeof enRegistros>;

interface Columnas {
  actual: string;
  anterior: string;
}

function Tabla({ d, abiertas, onAlternar, columnas, enCurso, hoy, conNeto, abre: aRegistros }: { d: Comparativa; abiertas: ReadonlySet<string>; onAlternar: (id: string) => void; columnas: Columnas; enCurso: boolean; hoy: string; conNeto: boolean; abre: Abre }) {
  const compara = d.anterior !== null;
  const importe = (v: number, divisa: string, aprox: boolean) => (
    <>
      {aprox ? <span className="rep-aprox">≈</span> : null}
      <Monto importe={v} divisa={divisa} className="amt-s" />
    </>
  );
  const diferencia = (v: number, divisa: string) => (v === 0 ? "0" : <Monto importe={v} divisa={divisa} signo className="amt-s" />);
  const filas = (nodos: readonly Nodo[], camino: readonly Nodo[]): ReactNode[] =>
    nodos.flatMap((nodo) => {
      const nivel = camino.length;
      const ruta = [...camino, nodo];
      const divisa = nodo.divisa ?? d.divisa;
      const hijos = hijosQueSeAbren(nodo);
      const abre = hijos.length > 0;
      const abierta = abiertas.has(nodo.id);
      const nombre = (
        <>
          <span className="rep-flecha">{abre ? <ChevronRight aria-hidden={true} focusable={false} /> : null}</span>
          <Disco nodo={nodo} />
          <span className="rep-nom">{nombreFila(nodo)}</span>
        </>
      );
      const [ahora, antes] = [visto(nodo, nodo.importe), nodo.anterior === null ? null : visto(nodo, nodo.anterior)];
      return [
        <tr key={nodo.id} className={`n${Math.min(nivel, 3)}`}>
          <th scope="row">
            {abre ? (
              <button type="button" aria-expanded={abierta} onClick={() => onAlternar(nodo.id)}>
                {nombre}
              </button>
            ) : (
              <Fila a={aRegistros(ruta)} className="rep-fijo">
                {nombre}
              </Fila>
            )}
          </th>
          <td className="rep-c-s">
            <Seis alturas={nodo.historia.map((v) => visto(nodo, v))} enCurso={enCurso} />
          </td>
          <td>{importe(ahora, divisa, nodo.aproximado)}</td>
          {compara ? (
            <>
              <td className="rep-c-a">{importe(antes ?? 0, divisa, nodo.anteriorAproximado)}</td>
              <td className="rep-c-d">{diferencia(cambioMostrado(nodo), divisa)}</td>
              <td>
                <Cambio ahora={ahora} antes={antes} ingreso={nodo.ingreso} />
              </td>
            </>
          ) : null}
        </tr>,
        ...(abre && abierta ? filas(hijos, ruta) : []),
      ];
    });
  const n = d.neto;
  return (
    <table className="rep-tabla">
      <thead>
        <tr>
          <th scope="col">{tr.nombre}</th>
          <th scope="col" className="rep-c-s">
            {tr.seisMeses}
          </th>
          <th scope="col">{columnas.actual}</th>
          {compara ? (
            <>
              <th scope="col" className="rep-c-a">
                {columnas.anterior}
              </th>
              <th scope="col" className="rep-c-d">
                {tr.diferencia}
              </th>
              <th scope="col">{tr.cambio}</th>
            </>
          ) : null}
        </tr>
      </thead>
      <tbody>{filas(d.arbol, [])}</tbody>
      {conNeto ? (
        <tfoot>
          <tr>
            <th scope="row">
              <div className="rep-fijo">
                <span className="rep-flecha" />
                <span className="rep-nom">
                  {n.actual >= 0 ? tr.teQuedo : tr.teFalto}
                  <small>{fraseDelNeto(d, hoy)}</small>
                </span>
              </div>
            </th>
            <td className="rep-c-s" />
            <td>{importe(Math.abs(n.actual), d.divisa, n.aproximado)}</td>
            {compara ? (
              <>
                <td className="rep-c-a">{importe(n.anterior ?? 0, d.divisa, n.anteriorAproximado)}</td>
                <td className="rep-c-d">{diferencia(round2(n.actual - (n.anterior ?? 0)), d.divisa)}</td>
                <td>
                  <Cambio ahora={n.actual} antes={n.anterior} ingreso={true} />
                </td>
              </>
            ) : null}
          </tr>
        </tfoot>
      ) : null}
    </table>
  );
}

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

/**
 * Las dos vistas de Reportes. La elegida va en la dirección (`vista=flujo`). Con «Solo gastos» no hay Flujo de caja, como en
 * la app: sin ingresos no dice nada.
 */
export function Reportes({ dir, home, refresco }: { dir: Direccion; home: Sec; refresco: number }) {
  if (prefs().soloGastos) return <VistaComparativa dir={dir} home={home} refresco={refresco} />;
  const flujo = dir.q.vista === "flujo";
  // Al ir y volver, la Comparativa sigue con su período, sus niveles y sus filtros.
  const ver = (vista?: "flujo") => nav().ir(escribirDireccion({ sec: "reportes", q: { ...dir.q, vista, mes: undefined } }, home), { reemplazar: true, texto: nav().paso().texto });
  return (
    <>
      <div className="psegs" role="tablist" aria-label={tr.reportes}>
        <button type="button" role="tab" aria-selected={!flujo} className="pseg" onClick={() => ver()}>
          <Table2 aria-hidden={true} focusable={false} />
          <span className="pseg-l">{tr.comparativa}</span>
        </button>
        <button type="button" role="tab" aria-selected={flujo} className="pseg" onClick={() => ver("flujo")}>
          <ArrowLeftRight aria-hidden={true} focusable={false} />
          <span className="pseg-l">{tFlujo.flujo}</span>
        </button>
      </div>
      {flujo ? <FlujoDeCaja dir={dir} home={home} refresco={refresco} /> : <VistaComparativa dir={dir} home={home} refresco={refresco} />}
    </>
  );
}

function VistaComparativa({ dir, home, refresco }: { dir: Direccion; home: Sec; refresco: number }) {
  const paso = usePaso();
  const estado = useMemo(() => estadoDe(dir.q, paso.texto), [dir.q, paso.texto]);
  const { periodo, contra, niveles, porLinea, filtros } = estado;
  const [leido, setLeido] = useState<{ query: string; base: string; d: Comparativa } | null>(null);
  const [cal, setCal] = useState<Calendario>(() => calendarioDePrefs(todayKey()));
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const [opciones, setOpciones] = useState<OpcionesRegistros | null>(null);
  const [opcionesFallo, setOpcionesFallo] = useState(false);
  /** «Desglosar», abierto a mano. */
  const [aMedida, setAMedida] = useState(false);
  /** Lo plegado o desplegado a mano, por id de fila: `true` abierta. Lo demás, solo «Ingresos» y «Gastos». */
  const [tocadas, setTocadas] = useState<ReadonlyMap<string, boolean>>(new Map());

  // Los nombres de las cuentas, las categorías y las etiquetas: para la hoja y para los chips.
  const cargarOpciones = () => {
    setOpcionesFallo(false);
    getJson<OpcionesRegistros>("/api/registros/filtros").then(setOpciones, () => setOpcionesFallo(true));
  };
  useEffect(cargarOpciones, []);

  const { soloGastos } = prefs();
  const unLado = soloGastos ? "gasto" : soloTipo(filtros);
  const base = new URLSearchParams({ periodo: escribirPeriodo(periodo), contra, ...filtros, ...(soloGastos ? { solo_gastos: "1" } : {}) }).toString();
  const query = `${base}&niveles=${niveles.join(",")}${porLinea ? "&tarjetas=linea" : ""}`;
  const load = useCallback(() => {
    setError(false);
    return pedir(
      getJson<Comparativa>(`/api/reportes/comparativa?${query}`),
      (d) => {
        setLeido({ query, base, d });
        setCal(d.calendario);
      },
      () => setError(true),
    );
  }, [pedir, query, base]);
  useEffect(() => load(), [refresco, load]);

  // Al cambiar solo los niveles, lo de arriba no cambia: se queda lo leído hasta que llega la tabla nueva.
  const data = leido?.base === base ? leido.d : null;
  const alDia = leido?.query === query;
  const cambiar = (c: Partial<Estado>) => {
    const e = { ...estado, ...c };
    if (c.filtros && opciones) e.filtros = sinMontoSuelto(e.filtros, opciones.divisas);
    const q = { ...e.filtros, periodo: escribirPeriodo(e.periodo), contra: e.contra === "anio" || contraElegida() === "anio" ? e.contra : undefined, niveles: e.niveles.join(",") === ACCESOS.categoria.join(",") ? undefined : e.niveles.join(","), tarjetas: e.porLinea ? "linea" : undefined };
    recordarContra(e.contra);
    if (c.periodo || c.filtros) compartir("reportes", e.periodo, c.filtros && e.filtros);
    nav().ir(escribirDireccion({ sec: "reportes", q }, home), { reemplazar: true, texto: empaquetar({ texto: "", filtros: e.filtros }) });
  };

  const plegables = useMemo(() => aplanar(data?.arbol ?? []).filter(({ nodo }) => hijosQueSeAbren(nodo).length > 0), [data]);
  const abiertas = useMemo(() => new Set(plegables.filter(({ nodo, nivel }) => tocadas.get(nodo.id) ?? nivel === 0).map(({ nodo }) => nodo.id)), [plegables, tocadas]);
  const alternar = (id: string) => setTocadas((m) => new Map(m).set(id, !abiertas.has(id)));
  const todoAbierto = abiertas.size === plegables.length;
  const alternarTodo = () => setTocadas((m) => new Map([...m, ...plegables.map(({ nodo, nivel }) => [nodo.id, !todoAbierto || nivel === 0] as const)]));

  const lim = limites(periodo, cal);
  const mes = esMes(periodo, cal);
  // «Con noviembre» y «Con diciembre de 2025»; si no es un mes, «Con el período anterior» y el mismo tramo un año antes.
  const chipAnterior = mes ? tr.conAnio(nombreMes(mesAntes(lim.desde), cal.hoy)) : tr.conAnterior;
  const chipAnio = tr.conAnio(mes ? nombreMes(unAnioAntes(lim.desde), "0000") : nombreTramo({ desde: unAnioAntes(lim.desde), hasta: unAnioAntes(lim.hasta) }, "0000"));
  const acceso = accesoDe(niveles);
  const desglosando = aMedida || acceso === null;
  const columna = (l: Limites) => conMayuscula(mes ? nombreMes(l.desde, cal.hoy, l.desde.slice(0, 4) === cal.hoy.slice(0, 4) ? "long" : "short") : nombreTramo(l, cal.hoy));
  // La última barra es el mes del período solo si el período cabe en él.
  const enCurso = data?.meses[data.meses.length - 1]?.mes === data?.actual.desde.slice(0, 7);

  const ayuda = useAyuda([ta.comparar], ta.queVes);
  const abre: Abre = (camino) => enRegistros(filtrosDeFila(camino, filtros, opciones?.categorias, porLinea), periodo, home);
  const puestos = cuantosFiltros(filtros);

  const exportar = () => {
    if (!data || !alDia) return;
    descargar(`yala-${tr.comparativa.toLowerCase()}-${data.actual.desde}_${data.actual.hasta}.csv`, csvComparativa(data, cal.hoy));
  };

  return (
    <>
      <div className="filtros rep-barra" role="group" aria-label={tr.comparativa}>
        <SelectorPeriodo periodo={periodo} cal={cal} onChange={(p: Periodo) => cambiar({ periodo: p })} />
        <button className={`cap-btn${puestos ? " on" : ""}`} type="button" onClick={() => nav().abrir({ tipo: "rep-filtros" })}>
          <SlidersHorizontal aria-hidden={true} focusable={false} />
          {tRegistros.filtros}
          {puestos ? <span className="fil-n">{puestos}</span> : null}
        </button>
        <button className="cap-btn exp" type="button" onClick={exportar} disabled={!data || !alDia || data.arbol.length === 0}>
          <Download aria-hidden={true} focusable={false} />
          {tr.exportar}
        </button>
      </div>
      <ChipsFiltros filtros={filtros} opciones={opciones} cuentas={[]} onChange={(f) => cambiar({ filtros: f })} onLimpiar={() => cambiar({ filtros: {} })} />
      <div className="rep-frase">
        <div className="rep-tit">
          <h2>
            {!data ? tr.comparativa : data.anterior ? conMayuscula(tr.comparado(nombreTramo(data.actual, cal.hoy, "long"), nombreTramo(data.anterior, cal.hoy, "long"))) : tr.todoTitulo}
          </h2>
          {ayuda.boton}
        </div>
        {eligeContra(periodo) ? (
          <Chips
            rotulo={tr.cambio}
            ops={[
              ["anterior", chipAnterior],
              ["anio", chipAnio],
            ]}
            valor={contra}
            onChange={(c: Contra) => cambiar({ contra: c })}
          />
        ) : periodo.tipo === "todo" ? (
          // «Todo el tiempo» no se compara con nada: de un toque, a un mes que sí (EST-53).
          <Chips
            rotulo={tr.todoTitulo}
            ops={[
              ["mes", t.app.esteMes],
              ["pasado", t.app.mesPasado],
            ]}
            valor={null}
            onChange={(tipo: "mes" | "pasado") => cambiar({ periodo: { tipo } })}
          />
        ) : null}
      </div>

      {ayuda.texto}
      {error && data ? <Desactualizado onRetry={load} /> : null}
      {error && !data ? (
        <NoCargo onRetry={load} />
      ) : !data ? (
        <Skeleton />
      ) : data.arbol.length === 0 ? (
        <section className="cd">
          {periodo.tipo === "mes" && puestos === 0 && data.meses.every((m) => m.ingresos === 0 && m.gastos === 0) ? <Vacio de="reportes" /> : <Vacio estado="ayuda" titulo={tr.sinDatos} texto={tr.sinDatosExplica} />}
        </section>
      ) : (
        <>
          <Cifras d={data} enCurso={enCurso} unLado={unLado} />
          {data.anterior ? <Movio d={data} abre={abre} lapso={mes ? tr.enMes(nombreMes(data.anterior.desde, cal.hoy)) : tr.otroPeriodo} home={home} /> : null}
          <section className="cd rep-cd" aria-busy={!alDia}>
            <header className="rep-det">
              <h2>{tr.detalle}</h2>
              <Chips
                rotulo={tr.desglosar}
                ops={(Object.keys(ACCESOS) as Acceso[]).map((a) => [a, tr.niveles[a]] as const)}
                valor={desglosando ? null : acceso}
                onChange={(a) => {
                  setAMedida(false);
                  cambiar({ niveles: [...ACCESOS[a]] });
                }}
              >
                <button type="button" aria-pressed={desglosando} onClick={() => setAMedida((v) => !v)}>
                  {tr.desglosar}
                </button>
              </Chips>
              {plegables.some(({ nivel }) => nivel > 0) ? (
                <button type="button" className="rep-ir" onClick={alternarTodo}>
                  {todoAbierto ? tr.plegarTodo : tr.abrirTodo}
                </button>
              ) : null}
            </header>
            {data.hay_tarjetas && niveles.includes("cuenta") ? (
              <Chips
                rotulo={ta.tarjetas}
                ops={[
                  ["tarjeta", ta.porTarjeta],
                  ["linea", ta.porLinea],
                ]}
                valor={porLinea ? "linea" : "tarjeta"}
                onChange={(x) => cambiar({ porLinea: x === "linea" })}
              />
            ) : null}
            {desglosando ? <Niveles niveles={niveles} onChange={(n) => cambiar({ niveles: n })} /> : null}
            <div className="rep-desl">
              <Tabla
                d={data}
                abiertas={abiertas}
                onAlternar={alternar}
                columnas={{ actual: columna(data.actual), anterior: data.anterior ? columna(data.anterior) : "" }}
                enCurso={enCurso}
                hoy={cal.hoy}
                conNeto={unLado === null}
                abre={abre}
              />
            </div>
          </section>
        </>
      )}
      {data && aplanar(data.arbol).some(({ nodo }) => nodo.aproximado) ? <p className="note-y">{t.est.aproximado}</p> : null}
      {data && data.sin_convertir > 0 ? <p className="note-y">{tc.movSinConvertir(data.sin_convertir)}</p> : null}
      {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
      {capaDe(paso, "rep-filtros") ? (
        <HojaFiltros filtros={filtros} opciones={opciones} fallo={opcionesFallo} sinTransferencias onRetry={cargarOpciones} onAplicar={(f) => cambiar({ filtros: f })} onClose={() => nav().cerrar()} />
      ) : null}
    </>
  );
}
