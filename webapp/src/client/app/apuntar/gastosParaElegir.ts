/**
 * Buscar el gasto que te devuelven (YAL-930): período, filtros, texto y sugerencias, con las reglas de `ElegirGastoLogic`,
 * `PeriodoElegirGastoLogic` y `RecordsListSearchLogic` del iPhone. Son propias de esta pantalla: no leen ni escriben los de Registros.
 *
 * Los días van como «AAAA-MM-DD», que se comparan como texto.
 */
import { addDays } from "../../../../../shared-core/src/logic/dates";
import { marksApproximate } from "../../../../../shared-core/src/logic/approx";
import { limpio } from "../../../../../shared-core/src/logic/devoluciones";
import type { GastoParaElegir, NombresParaElegir } from "../../../worker/lecturas/elegirGasto";
import { casaImporte, importeBuscado } from "../../../worker/lecturas/importe";
import { normalizar } from "./sugerencias";

// ─── Período ───────────────────────────────────────────────────────────────────────────────────────────────────

export type Periodo =
  | { tipo: "todo" | "hoy" | "d7" | "d30" | "anio" }
  /** «AAAA-MM». */
  | { tipo: "mes"; mes: string }
  /** Una de las dos puede faltar. Sin ninguna, no filtra. */
  | { tipo: "rango"; desde: string | null; hasta: string | null };

export const periodoActivo = (p: Periodo): boolean => p.tipo !== "todo" && !(p.tipo === "rango" && !p.desde && !p.hasta);

/** El primer y el último día, los dos incluidos. Las dos fechas al revés se leen bien igual. */
export function tramoDe(p: Periodo, hoy: string): { desde: string | null; hasta: string | null } {
  switch (p.tipo) {
    case "todo":
      return { desde: null, hasta: null };
    case "hoy":
      return { desde: hoy, hasta: hoy };
    case "d7":
      return { desde: addDays(hoy, -6), hasta: hoy };
    case "d30":
      return { desde: addDays(hoy, -29), hasta: hoy };
    case "anio":
      return { desde: `${hoy.slice(0, 4)}-01-01`, hasta: `${hoy.slice(0, 4)}-12-31` };
    case "mes":
      return { desde: `${p.mes}-01`, hasta: `${p.mes}-31` };
    case "rango":
      return p.desde && p.hasta && p.desde > p.hasta ? { desde: p.hasta, hasta: p.desde } : { desde: p.desde, hasta: p.hasta };
  }
}

/** El mes actual y los que tienen gastos, del más reciente al más antiguo. */
export function mesesConGastos(gastos: readonly GastoParaElegir[], hoy: string): string[] {
  return [...new Set([hoy.slice(0, 7), ...gastos.flatMap((g) => g.fecha?.slice(0, 7) ?? [])])].sort().reverse();
}
/** Los que salen como ficha; los demás van en «Otro mes». */
export const MESES_A_LA_VISTA = 6;

// ─── Monto ─────────────────────────────────────────────────────────────────────────────────────────────────────

export type TipoDeMonto = "cualquiera" | "cerca" | "mayor" | "menor" | "entre";
export interface Monto {
  tipo: TipoDeMonto;
  a: string;
  b: string;
}

/** Lo escrito, o `null` si está vacío o no se entiende: entonces no filtra. «1,000» con punto decimal son mil; «12,5», doce y medio. */
export function numero(texto: string, separador: string): number | null {
  const miles = separador === "." ? "," : ".";
  let limpia = texto.replace(/\s/g, "");
  const grupos = limpia.split(separador)[0]!.split(miles);
  const sonMiles = grupos.length > 1 && grupos.slice(1).every((g) => g.length === 3);
  limpia = limpia.split(miles).join(sonMiles ? "" : separador);
  if (!/^\d*([.,]\d*)?$/.test(limpia) || !/\d/.test(limpia)) return null;
  const n = Number(limpia.replace(",", "."));
  return Number.isFinite(n) ? n : null;
}

/** Entre qué importes. «Cerca de» es un 10 % arriba o abajo. `null`: no filtra. */
export function topeDe(m: Monto, separador: string): { min: number | null; max: number | null } | null {
  const a = numero(m.a, separador);
  const b = numero(m.b, separador);
  const centimos = (x: number) => Math.round(x * 100) / 100;
  switch (m.tipo) {
    case "cualquiera":
      return null;
    case "cerca":
      return a ? { min: centimos(a * 0.9), max: centimos(a * 1.1) } : null;
    case "mayor":
      return a === null ? null : { min: a + 0.01, max: null };
    case "menor":
      return a ? { min: null, max: a - 0.01 } : null;
    case "entre":
      if (a === null && b === null) return null;
      return a !== null && b !== null && a > b ? { min: b, max: a } : { min: a, max: b };
  }
}

// ─── Filtros ───────────────────────────────────────────────────────────────────────────────────────────────────

export interface Filtros {
  periodo: Periodo;
  /** Principales: la línea de una tarjeta cuenta como su tarjeta. */
  cuentas: readonly string[];
  /** Las subcategorías elegidas de cada categoría; vacío, la categoría entera. */
  categorias: Readonly<Record<string, readonly string[]>>;
  necesidades: readonly string[];
  etiquetas: readonly string[];
  divisa: string | null;
  monto: Monto;
}

export const SIN_FILTROS: Filtros = { periodo: { tipo: "todo" }, cuentas: [], categorias: {}, necesidades: [], etiquetas: [], divisa: null, monto: { tipo: "cualquiera", a: "", b: "" } };

export type TipoDeFiltro = "periodo" | "cuenta" | "categoria" | "necesidad" | "monto" | "moneda" | "etiqueta";

/** Los que filtran de verdad, en el orden en que se enseñan. */
export function activos(f: Filtros, separador: string): TipoDeFiltro[] {
  const puesto: [TipoDeFiltro, boolean][] = [
    ["periodo", periodoActivo(f.periodo)],
    ["cuenta", f.cuentas.length > 0],
    ["categoria", Object.keys(f.categorias).length > 0],
    ["necesidad", f.necesidades.length > 0],
    ["monto", topeDe(f.monto, separador) !== null],
    ["moneda", f.divisa !== null],
    ["etiqueta", f.etiquetas.length > 0],
  ];
  return puesto.flatMap(([t, si]) => (si ? [t] : []));
}

export function quitar(f: Filtros, t: TipoDeFiltro): Filtros {
  switch (t) {
    case "periodo":
      return { ...f, periodo: SIN_FILTROS.periodo };
    case "cuenta":
      return { ...f, cuentas: [] };
    case "categoria":
      return { ...f, categorias: {} };
    case "necesidad":
      return { ...f, necesidades: [] };
    case "monto":
      return { ...f, monto: SIN_FILTROS.monto };
    case "moneda":
      return { ...f, divisa: null };
    case "etiqueta":
      return { ...f, etiquetas: [] };
  }
}

export const alternar = (xs: readonly string[], x: string): string[] => (xs.includes(x) ? xs.filter((y) => y !== x) : [...xs, x]);

export function alternarCategoria(f: Filtros, id: string): Filtros {
  const { [id]: estaba, ...resto } = f.categorias;
  return { ...f, categorias: estaba ? resto : { ...resto, [id]: [] } };
}
/** Tocar una subcategoría deja solo esa; al quitar la última vuelve la categoría entera. */
export function alternarSubcategoria(f: Filtros, id: string, sub: string): Filtros {
  return { ...f, categorias: { ...f.categorias, [id]: alternar(f.categorias[id] ?? [], sub) } };
}

/** Lo que se puede elegir: solo lo que tiene algún gasto. */
export interface Opciones {
  cuentas: { id: string; nombre: string }[];
  categorias: NombresParaElegir["categorias"];
  etiquetas: NombresParaElegir["etiquetas"];
  divisas: string[];
  /** Cuenta → la tarjeta de la que es línea, o ella misma. */
  principal: ReadonlyMap<string, string>;
  /** La moneda en la que se lee el monto si no se elige otra. */
  divisaBase: string;
}

export function opcionesDe(gastos: readonly GastoParaElegir[], nombres: NombresParaElegir, divisas: { ingreso: string | null; preferida: string }): Opciones {
  const principal = new Map(nombres.cuentas.map((c) => [c.id, c.principal ?? c.id]));
  const hay = { cuentas: new Set<string>(), categorias: new Set<string>(), subs: new Set<string>(), etiquetas: new Set<string>(), divisas: new Set<string>() };
  for (const g of gastos) {
    if (g.cuenta_id) hay.cuentas.add(principal.get(g.cuenta_id) ?? g.cuenta_id);
    if (g.categoria_id) hay.categorias.add(g.categoria_id);
    if (g.subcategoria_id) hay.subs.add(g.subcategoria_id);
    for (const e of g.etiquetas_id) hay.etiquetas.add(e);
    hay.divisas.add(g.divisa);
  }
  const porNombre = (a: { nombre: string }, b: { nombre: string }) => a.nombre.localeCompare(b.nombre);
  const monedas = [...hay.divisas].sort();
  const base = [divisas.ingreso, divisas.preferida].find((d) => d && hay.divisas.has(d)) ?? monedas[0] ?? divisas.preferida;
  return {
    cuentas: nombres.cuentas.filter((c) => hay.cuentas.has(c.id)).sort(porNombre),
    categorias: nombres.categorias.filter((c) => hay.categorias.has(c.id)).map((c) => ({ ...c, subcategorias: c.subcategorias.filter((s) => hay.subs.has(s.id)) })),
    etiquetas: nombres.etiquetas.filter((e) => hay.etiquetas.has(e.id)).sort(porNombre),
    divisas: monedas,
    principal,
    divisaBase: base,
  };
}

// ─── Buscar ────────────────────────────────────────────────────────────────────────────────────────────────────

/** Las palabras que cuentan: «S/» suelto no es una. */
function palabras(texto: string): string[] {
  return texto.split(/\s+/).filter((p) => p !== "" && (/\d/.test(p) || p.length > 3 || !/[$/€£¥₩₹₱]/.test(p)));
}

/** Lo que se compara de cada gasto, ya sin tildes ni mayúsculas. */
const LEIDOS = new WeakMap<GastoParaElegir, string[]>();
function camposDe(g: GastoParaElegir, necesidades: Readonly<Record<string, string>>): string[] {
  const ya = LEIDOS.get(g);
  if (ya) return ya;
  // Un gasto sin subcategoría no tiene necesidad que buscar.
  const necesidad = g.subcategoria_id || g.necesidad !== "sin_clasificacion" ? (necesidades[g.necesidad] ?? "") : "";
  const campos = [g.nota, g.categoria, g.subcategoria, g.cuenta, necesidad, ...g.etiquetas].flatMap((x) => (x ? [normalizar(x)] : []));
  LEIDOS.set(g, campos);
  return campos;
}

export interface Criterio {
  texto: string;
  filtros: Filtros;
}

export function buscar(
  gastos: readonly GastoParaElegir[],
  { texto, filtros: f }: Criterio,
  con: { hoy: string; opciones: Opciones; separador: string; necesidades: Readonly<Record<string, string>> },
): GastoParaElegir[] {
  const { desde, hasta } = tramoDe(f.periodo, con.hoy);
  const tope = topeDe(f.monto, con.separador);
  const enDivisa = f.divisa ?? con.opciones.divisaBase;
  const consulta = (q: string) => ({ texto: normalizar(q), importe: importeBuscado(q) });
  const entero = texto.trim() ? consulta(texto.trim()) : null;
  const partes = palabras(texto).map(consulta);
  const casa = (g: GastoParaElegir, q: ReturnType<typeof consulta>) =>
    camposDe(g, con.necesidades).some((c) => c.includes(q.texto)) || (q.importe !== null && casaImporte(g.importe, q.importe));
  return gastos.filter((g) => {
    if ((desde && (!g.fecha || g.fecha < desde)) || (hasta && (!g.fecha || g.fecha > hasta))) return false;
    if (f.cuentas.length > 0 && !(g.cuenta_id && f.cuentas.includes(con.opciones.principal.get(g.cuenta_id) ?? g.cuenta_id))) return false;
    if (Object.keys(f.categorias).length > 0) {
      const subs = g.categoria_id ? f.categorias[g.categoria_id] : undefined;
      if (!subs || (subs.length > 0 && !(g.subcategoria_id && subs.includes(g.subcategoria_id)))) return false;
    }
    if (f.necesidades.length > 0 && !f.necesidades.includes(g.necesidad)) return false;
    if (f.etiquetas.length > 0 && !g.etiquetas_id.some((e) => f.etiquetas.includes(e))) return false;
    if (f.divisa && g.divisa !== f.divisa) return false;
    if (tope) {
      // En la moneda del registro: 100 soles no son 100 dólares.
      const importe = Math.abs(g.importe);
      if (g.divisa !== enDivisa || (tope.min !== null && importe <= tope.min - 0.005) || (tope.max !== null && importe >= tope.max + 0.005)) return false;
    }
    if (!entero) return true;
    return casa(g, entero) || (partes.length > 1 && partes.every((p) => casa(g, p)));
  });
}

/** Del más reciente al más antiguo y, a igual día, lo último que se apuntó. */
export const masRecientePrimero = (a: GastoParaElegir, b: GastoParaElegir): number =>
  (b.fecha ?? "").localeCompare(a.fecha ?? "") || (b.creado ?? "").localeCompare(a.creado ?? "") || b.id.localeCompare(a.id);

/** El ingreso que se está apuntando. */
export interface Referencia {
  importe: number;
  divisa: string;
  /** En la divisa de la persona; `null`: no se sabe. */
  enPreferida: number | null;
}

/** Hasta tres gastos del último mes que alcanzan para ese ingreso. Ninguno sale elegido. */
export function sugerencias(gastos: readonly GastoParaElegir[], para: Referencia | null, hoy: string): GastoParaElegir[] {
  if (!para || !(para.importe > 0)) return [];
  const desde = addDays(hoy, -29);
  const alcanza = (g: GastoParaElegir) => {
    if (g.divisa === para.divisa) return Math.abs(g.importe) >= para.importe - 0.005;
    return g.importe_en_divisa_preferida !== null && para.enPreferida !== null && Math.abs(g.importe_en_divisa_preferida) >= para.enPreferida - 0.005;
  };
  return gastos.filter((g) => g.fecha !== null && g.fecha >= desde && g.fecha <= hoy && alcanza(g)).slice(0, 3);
}

export interface MesDeGastos {
  mes: string;
  /** Cuántos hay en ese mes en todo el resultado, no solo los que ya se ven. */
  total: number;
  dias: { dia: string; gastos: GastoParaElegir[] }[];
}

/** Los `limite` primeros, por mes y día. `gastos` viene ordenado. */
export function porMeses(gastos: readonly GastoParaElegir[], limite: number): MesDeGastos[] {
  const totales = new Map<string, number>();
  for (const g of gastos) totales.set(g.fecha!.slice(0, 7), (totales.get(g.fecha!.slice(0, 7)) ?? 0) + 1);
  const out: MesDeGastos[] = [];
  for (const g of gastos.slice(0, limite)) {
    const mes = g.fecha!.slice(0, 7);
    if (out[out.length - 1]?.mes !== mes) out.push({ mes, total: totales.get(mes)!, dias: [] });
    const { dias } = out[out.length - 1]!;
    if (dias[dias.length - 1]?.dia !== g.fecha) dias.push({ dia: g.fecha!, gastos: [] });
    dias[dias.length - 1]!.gastos.push(g);
  }
  return out;
}

// ─── Cómo queda tu parte ───────────────────────────────────────────────────────────────────────────────────────

export interface Previa {
  antes: number;
  despues: number;
  /** Cuánto más de lo que pagaste; 0 si no se pasa. */
  deMas: number;
  antesAprox: boolean;
  despuesAprox: boolean;
  deMasAprox: boolean;
}

/** Todo en la moneda del gasto. `esta`: lo que llega con este ingreso; `dudaDeEsta`, lo que de ello sale de un cambio del día. */
export function previaDe(miParte: number, dudaDeOtras: number, esta: number, dudaDeEsta = 0): Previa {
  const despues = limpio(miParte - esta);
  // Lo que no llega a medio céntimo es redondeo del cambio.
  const deMas = -despues >= 0.005 ? -despues : 0;
  const duda = dudaDeOtras + dudaDeEsta;
  return {
    antes: miParte,
    despues,
    deMas,
    antesAprox: marksApproximate(dudaDeOtras, miParte),
    despuesAprox: marksApproximate(duda, despues),
    deMasAprox: marksApproximate(duda, deMas),
  };
}
