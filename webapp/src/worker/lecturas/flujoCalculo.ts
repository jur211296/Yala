/**
 * El motor del Flujo de caja (rediseño de la web, pieza 12): cuánto entra, cuánto sale y con cuánto cierra cada mes, con el
 * plan de la persona. Port de la app, sin cambios de regla; `mcp/test/golden/flujo-parity.json` guarda lo que calcula la app
 * y `test/flujo.test.ts` exige lo mismo aquí.
 *
 * - `FlujoMotorMes`: de quién es cada movimiento (una línea del plan, «sin subcategoría» o «Otros»), lo que falta de cada
 *   línea y lo que falta de lo que no está en el plan.
 * - `FlujoProyeccionInteligente` y `FlujoFijosAFuturo`: los ingresos y gastos que se repiten, lo aislado y el gasto típico.
 * - `CashFlowProjectionCalculator`: el límite de cada línea en cada mes, el cierre y lo que movió el saldo sin ser ingreso
 *   ni gasto.
 *
 * Días civiles en la zona de la persona. Un mes es su día 1. Las cuentas van sin redondear: redondea quien responde.
 */
import { addMonths, type Day } from "../../../../shared-core/src/logic/dates";
import { canonicalMerchant } from "../../../../shared-core/src/logic/merchant";

// ─── Lo que entra ──────────────────────────────────────────────────────────────────────────────────────────────

export interface Movimiento {
  mes: Day;
  /** El día del mes, de 1 a 31. */
  dia: number;
  /** Con el signo de su lado: un gasto es positivo y su devolución, negativa. */
  importe: number;
  esIngreso: boolean;
  categoria: string | null;
  subcategoria: string | null;
  /** El pago planificado del que salió, o `null`. */
  pago: string | null;
  /** Fechado después de hoy: ya está anotado, pero no ha pasado. */
  fechado: boolean;
  nota: string | null;
}

export type Metodo = "average3m" | "average6m" | "average12m" | "lastMonth" | "manual" | "trend" | "custom" | "scheduled";
const METODOS: readonly string[] = ["average3m", "average6m", "average12m", "lastMonth", "manual", "trend", "custom", "scheduled"];
/** Uno que no se conoce es el de fábrica (`CashFlowLine.method`). */
export const metodoDe = (raw: string | null): Metodo => (raw !== null && METODOS.includes(raw) ? (raw as Metodo) : "average6m");

/** Una línea encendida del plan. */
export interface Linea {
  id: string;
  nombre: string;
  esIngreso: boolean;
  /** La suya o la de su subcategoría. */
  categoria: string | null;
  subcategoria: string | null;
  /** Los pagos planificados de una línea «por pagos»; vacío en las demás. */
  pagos: string[];
}

/** Un pago planificado que falta, en el mes en que se dibuja. */
export interface Pendiente {
  mes: Day;
  pago: string;
  categoria: string | null;
  subcategoria: string | null;
  esIngreso: boolean;
  importe: number;
}

export interface Entrada {
  meses: Day[];
  mesEnCurso: Day;
  /** Falso el último día del mes: ya no queda nada por estimar. */
  quedanDias: boolean;
  lineas: Linea[];
  limite: (linea: string, mes: Day) => number;
  /** Los de las cuentas que suman en el saldo. */
  movimientos: Movimiento[];
  /** Todos, de cualquier cuenta: de ahí salen los promedios y los gastos que se repiten. */
  historia: Movimiento[];
  pendientes: Pendiente[];
  /** Lo que la persona apagó en «Considerar a futuro» (claves estables). */
  excluidos: ReadonlySet<string>;
  /** Sin plan, los meses que vienen estiman también lo que varía («Ver proyectado», `soloFijosEnMesesFuturos` apagado). */
  sinPlan?: boolean;
}

// ─── Lo que sale ───────────────────────────────────────────────────────────────────────────────────────────────

export interface LineaMes {
  limite: number;
  real: number;
  fechado: number;
  pendiente: number;
  falta: number;
}
export const esperado = (l: Omit<LineaMes, "limite">) => l.real + l.fechado + l.pendiente + l.falta;

export interface GrupoMes {
  categoria: string;
  lineas: string[];
  /** Lo de la categoría que no dice de qué subcategoría es, cuando el plan la lleva por subcategorías. */
  sinSub: Suma;
}

/** `s:<subcategoría>`, `c:<categoría>` o `n` (sin categoría). */
export type Base = string;

export interface PartidaOtros {
  base: Base;
  categoria: string | null;
  real: number;
  programado: number;
  proyectado: number;
  /** De lo que lleva, lo que se dejó fuera de lo que se estima por aislado. */
  aislado: number;
  /** Los que se repiten. En un mes que viene, también los apagados en «Considerar a futuro». */
  fijos: { fijo: Fijo; considerado: boolean }[];
}

export interface Lado {
  lineas: Map<string, LineaMes>;
  grupos: GrupoMes[];
  /** `porDia`: de lo que falta, lo que llega una vez al mes, por su día típico. */
  otros: { real: number; fechado: number; pendiente: number; falta: number; faltaVariable: number; porDia: ReadonlyMap<number, number>; partidas: PartidaOtros[]; detecta: boolean; historia: number };
  /** Lo que ya pasó. */
  real: number;
  /** Lo que ya pasó y lo que falta. */
  total: number;
}

export interface MesCalculado {
  mes: Day;
  ingresos: Lado;
  gastos: Lado;
}

interface Suma {
  real: number;
  fechado: number;
  pendiente: number;
}
const cero = (): Suma => ({ real: 0, fechado: 0, pendiente: 0 });

// ─── De quién es cada movimiento ───────────────────────────────────────────────────────────────────────────────

export function mediana(valores: readonly number[]): number {
  if (!valores.length) return 0;
  const v = [...valores].sort((a, b) => a - b);
  const m = Math.floor(v.length / 2);
  return v.length % 2 === 0 ? (v[m - 1]! + v[m]!) / 2 : v[m]!;
}

type Dueno = `l:${string}` | `x:${string}` | "otros";
type ConDueno = Pick<Movimiento, "esIngreso" | "categoria" | "subcategoria" | "pago">;

/** Primero el pago, luego la subcategoría, luego la categoría. Dos líneas de lo mismo: manda la primera, la otra no estima. */
class Duenos {
  private porPago = new Map<string, string>();
  private porSub = new Map<string, string>();
  private porCategoria = new Map<string, string>();
  private conSubs = new Set<string>();
  readonly repetidas = new Set<string>();
  readonly porSubcategoria = new Set<string>();
  readonly conPagos = new Set<string>();
  private libres = new Map<boolean, string[]>();
  private grupos = new Map<boolean, Map<string, string[]>>();

  constructor(lineas: readonly Linea[]) {
    const lado = (l: { esIngreso: boolean }, id: string) => `${l.esIngreso ? "i" : "g"}${id}`;
    for (const l of lineas) {
      if (l.pagos.length) {
        for (const p of l.pagos) {
          if (this.porPago.has(lado(l, p))) continue;
          this.porPago.set(lado(l, p), l.id);
          this.conPagos.add(l.id);
        }
        if (!this.conPagos.has(l.id)) this.repetidas.add(l.id);
        continue;
      }
      if (l.subcategoria) {
        this.porSubcategoria.add(l.id);
        if (this.porSub.has(lado(l, l.subcategoria))) this.repetidas.add(l.id);
        else this.porSub.set(lado(l, l.subcategoria), l.id);
        if (l.categoria) this.conSubs.add(lado(l, l.categoria));
      } else if (l.categoria) {
        if (this.porCategoria.has(lado(l, l.categoria))) this.repetidas.add(l.id);
        else this.porCategoria.set(lado(l, l.categoria), l.id);
      } else this.libres.set(l.esIngreso, [...(this.libres.get(l.esIngreso) ?? []), l.id]);
    }
    for (const l of lineas) {
      if (!l.categoria) continue;
      const g = this.grupos.get(l.esIngreso) ?? new Map<string, string[]>();
      g.set(l.categoria, [...(g.get(l.categoria) ?? []), l.id]);
      this.grupos.set(l.esIngreso, g);
    }
  }

  de(m: ConDueno): Dueno {
    const s = m.esIngreso ? "i" : "g";
    const l = (m.pago && this.porPago.get(s + m.pago)) || (m.subcategoria && this.porSub.get(s + m.subcategoria));
    if (l) return `l:${l}`;
    if (!m.categoria) return "otros";
    const c = this.porCategoria.get(s + m.categoria);
    if (c) return `l:${c}`;
    return m.subcategoria === null && this.conSubs.has(s + m.categoria) ? `x:${m.categoria}` : "otros";
  }

  /** Las líneas sin categoría ni pago. */
  sinDueno = (esIngreso: boolean) => this.libres.get(esIngreso) ?? [];
  categorias = (esIngreso: boolean) => this.grupos.get(esIngreso) ?? new Map<string, string[]>();
}

/** Los movimientos de cada línea, en su orden. */
export function repartir(movs: readonly Movimiento[], lineas: readonly Linea[]): Map<string, Movimiento[]> {
  const d = new Duenos(lineas);
  const out = new Map<string, Movimiento[]>();
  for (const m of movs) {
    const dueno = d.de(m);
    if (!dueno.startsWith("l:")) continue;
    const suyos = out.get(dueno.slice(2));
    if (suyos) suyos.push(m);
    else out.set(dueno.slice(2), [m]);
  }
  return out;
}

/** Lo real de cada línea en cada mes (también lo fechado): de ahí salen sus promedios. */
export function importesPorLinea(movs: readonly Movimiento[], lineas: readonly Linea[]): Map<string, Map<Day, number>> {
  const out = new Map<string, Map<Day, number>>();
  for (const [linea, suyos] of repartir(movs, lineas)) {
    const meses = new Map<Day, number>();
    for (const m of suyos) meses.set(m.mes, (meses.get(m.mes) ?? 0) + m.importe);
    out.set(linea, meses);
  }
  return out;
}

// ─── Lo que se repite, lo aislado y lo de siempre ──────────────────────────────────────────────────────────────

const VENTANA = 6;
const MINIMO = 3;
const PRESENCIA = 2 / 3;
const TOLERANCIA = 0.25;
const TEMPRANO = 5;
const TARDIO = 24;
const FACTOR_AISLADO = 3;
const REPETICION = 0.5;
const TOLERANCIA_DIA = 5;

export interface Fijo {
  base: Base;
  comercio: string | null;
  esIngreso: boolean;
  monto: number;
  dia: number;
  unaVezAlMes: boolean;
  categoria: string | null;
  /** En cuántos meses se vio con un monto parecido, y cuántos se miraron. */
  vistos: number;
  ventana: number;
  /** El comercio como lo escribe la persona, si el fijo es de uno. */
  visible: string | null;
}

export const baseDe = (m: Pick<Movimiento, "categoria" | "subcategoria">): Base => (m.subcategoria ? `s:${m.subcategoria}` : m.categoria ? `c:${m.categoria}` : "n");
export const comercioDe = (m: Movimiento) => canonicalMerchant(m.nota);
const esLaClave = (f: Fijo, base: Base, comercio: string | null) => f.base === base && f.comercio === comercio;
const parecido = (importe: number, monto: number) => monto > 0 && Math.abs(importe - monto) <= TOLERANCIA * monto;
const suma = (movs: readonly { importe: number }[]) => movs.reduce((a, m) => a + m.importe, 0);

function agrupar<T>(lista: readonly T[], clave: (x: T) => string): [string, T[]][] {
  const g = new Map<string, T[]>();
  for (const x of lista) {
    const k = clave(x);
    const suyos = g.get(k);
    if (suyos) suyos.push(x);
    else g.set(k, [x]);
  }
  return [...g].sort(([a], [b]) => (a < b ? -1 : 1));
}

/** Las claves con las que la app guarda «Considerar a futuro»: los identificadores van en mayúsculas. */
function claveDelGrupo(f: Fijo): string {
  const [tipo, id] = [f.base.slice(0, 1), f.base.slice(2)];
  return `${f.esIngreso ? "in" : "out"}|${tipo === "n" ? "n" : `${tipo}:${id.toUpperCase()}`}`;
}
/** Con la que se apaga y se enciende (`Fijo.claveEstable`). */
export const claveEstable = (f: Fijo) => (f.comercio === null ? claveDelGrupo(f) : `${claveDelGrupo(f)}|${f.comercio}`);
export function estaApagado(f: Fijo, excluidos: ReadonlySet<string>): boolean {
  if (!excluidos.size) return false;
  const grupo = claveDelGrupo(f);
  if (f.comercio !== null) return excluidos.has(`${grupo}|${f.comercio}`) || excluidos.has(grupo);
  return excluidos.has(grupo) || [...excluidos].some((c) => c.startsWith(`${grupo}|`));
}

class Deteccion {
  detecta = false;
  /** Cuántos meses completos miró. */
  historia = 0;
  fijos: Fijo[] = [];
  fijosAFuturo: Fijo[] = [];
  variable = 0;
  mesTipico = 0;
  /** Los que se salieron de lo normal en la ventana: no entran en lo de siempre. */
  aislados: Movimiento[] = [];
  /** Las devoluciones que salieron con un aislado: quien quite los aislados las quita también. */
  devolucionesDeAislados: Movimiento[] = [];
  mayorPorGrupo = new Map<Base, number>();
  constructor(readonly esIngreso: boolean) {}

  private exacto(fijos: readonly Fijo[], m: Movimiento): Fijo | null {
    if (m.esIngreso !== this.esIngreso) return null;
    const base = baseDe(m);
    const comercio = comercioDe(m);
    return (comercio && fijos.find((f) => esLaClave(f, base, comercio))) || fijos.find((f) => esLaClave(f, base, null)) || null;
  }
  fijo = (m: Movimiento) => this.exacto(this.fijos, m);
  /** También un ingreso parecido de otra subcategoría: el sueldo que un mes se anotó en otro sitio. */
  reconoce(m: Movimiento): Fijo | null {
    const e = this.fijo(m);
    if (e || m.esIngreso !== this.esIngreso || m.importe <= 0) return e;
    return this.fijos.find((f) => (f.categoria === null || m.categoria === null || f.categoria === m.categoria) && parecido(m.importe, f.monto)) ?? null;
  }
  aFuturo = (m: Movimiento) => (this.esIngreso ? this.reconoce(m) : this.exacto(this.fijosAFuturo, m));
  esAislado(m: Movimiento): boolean {
    if (!this.detecta || this.mesTipico <= 0 || m.importe <= 0 || m.esIngreso !== this.esIngreso || this.fijo(m)) return false;
    return m.importe >= FACTOR_AISLADO * this.mesTipico && (this.mayorPorGrupo.get(baseDe(m)) ?? 0) < REPETICION * m.importe;
  }
}

function totalesPorMes(movs: readonly Movimiento[], ventana: readonly Day[]): Map<Day, number> {
  const out = new Map<Day, number>(ventana.map((v) => [v, 0]));
  for (const m of movs) if (out.has(m.mes)) out.set(m.mes, out.get(m.mes)! + m.importe);
  return out;
}
const mesTipicoDe = (totales: ReadonlyMap<Day, number>) => Math.max(mediana([...totales.values()].filter((v) => v > 0)), 0);

/** Lo que se repite casi todos los meses por un monto parecido y sigue vivo, o `null`. */
function fijoDe(base: Base, comercio: string | null, movs: readonly Movimiento[], ventana: readonly Day[], enCurso: readonly Movimiento[]): Fijo | null {
  const requeridos = Math.max(MINIMO, Math.ceil(PRESENCIA * ventana.length));
  if (new Set(movs.filter((m) => m.importe > 0).map((m) => m.mes)).size < requeridos) return null;
  const porMes = totalesPorMes(movs, ventana);
  const de = (mes: Day) => porMes.get(mes) ?? 0;
  const presentes = ventana.filter((v) => de(v) > 0);
  const tipico = mediana(presentes.map(de));
  if (tipico <= 0) return null;
  const parecidos = presentes.filter((v) => Math.abs(de(v) - tipico) <= TOLERANCIA * tipico);
  if (parecidos.length < requeridos) return null;
  const minimo = ((1 - TOLERANCIA) * tipico) / 2;
  const ultimo = de(ventana[0]!);
  const esteMes = suma(enCurso.filter((m) => baseDe(m) === base && (comercio === null || comercioDe(m) === comercio)));
  if (esteMes < minimo && !parecidos.includes(ventana[0]!) && ultimo < minimo) return null;
  const montoTipico = mediana(parecidos.map(de));
  const suyos = movs.filter((m) => m.importe > 0 && parecidos.includes(m.mes));
  const muestra = suyos[0] ?? movs[0]!;
  return {
    base,
    comercio,
    esIngreso: muestra.esIngreso,
    // Bajó de golpe el último mes: manda lo último.
    monto: ultimo > 0 && ultimo < montoTipico && !parecido(ultimo, montoTipico) ? ultimo : montoTipico,
    dia: Math.min(Math.max(1, Math.round(mediana(suyos.map((m) => m.dia)))), 31),
    unaVezAlMes: mediana(parecidos.map((mes) => suyos.filter((m) => m.mes === mes).length)) <= 1,
    categoria: muestra.categoria,
    vistos: parecidos.length,
    ventana: ventana.length,
    visible: comercio === null ? null : (muestra.nota?.trim() ?? comercio),
  };
}

const porComercio = (movs: readonly Movimiento[]) => agrupar(movs.filter((m) => comercioDe(m) !== null), (m) => comercioDe(m)!);

/** Los gastos que se consideran a futuro: una vez al mes y siempre por los mismos días. */
function gastosFijos(movs: readonly Movimiento[], ventana: readonly Day[], enCurso: readonly Movimiento[]): Fijo[] {
  const deVerdad = (f: Fijo | null, suyos: readonly Movimiento[]): f is Fijo => f !== null && f.unaVezAlMes && suyos.every((m) => Math.abs(m.dia - f.dia) <= TOLERANCIA_DIA);
  return agrupar(movs, baseDe).flatMap(([base, grupo]) => {
    const entero = fijoDe(base, null, grupo, ventana, enCurso);
    if (deVerdad(entero, grupo)) return [entero];
    return porComercio(grupo).flatMap(([comercio, suyos]) => {
      const f = fijoDe(base, comercio, suyos, ventana, enCurso);
      return deVerdad(f, suyos) ? [f] : [];
    });
  });
}

const porMonto = (a: Fijo, b: Fijo) => b.monto - a.monto;

export function detectar(esIngreso: boolean, historia: readonly Movimiento[], primerMes: Day | null, mesEnCurso: Day): Deteccion {
  const out = new Deteccion(esIngreso);
  const ventana = primerMes === null ? [] : Array.from({ length: VENTANA }, (_, i) => addMonths(mesEnCurso, -1 - i)).filter((v) => v >= primerMes);
  if (!ventana.length) return out;
  out.historia = ventana.length;
  const cuentan = historia.filter((m) => m.esIngreso === esIngreso && m.pago === null && !m.fechado);
  const movs = cuentan.filter((m) => ventana.includes(m.mes));
  const enCurso = cuentan.filter((m) => m.mes === mesEnCurso && m.importe > 0);
  const mayorPorMes = new Map<Base, Map<Day, number>>();
  for (const m of movs) {
    if (m.importe <= 0) continue;
    const g = baseDe(m);
    out.mayorPorGrupo.set(g, Math.max(out.mayorPorGrupo.get(g) ?? 0, m.importe));
    const meses = mayorPorMes.get(g) ?? new Map<Day, number>();
    meses.set(m.mes, Math.max(meses.get(m.mes) ?? 0, m.importe));
    mayorPorMes.set(g, meses);
  }
  const variableDe = (lista: readonly Movimiento[]) => (esIngreso ? 0 : Math.max(mediana([...totalesPorMes(lista, ventana).values()]), 0));
  if (ventana.length < MINIMO) {
    out.variable = variableDe(movs);
    return out;
  }
  out.detecta = true;

  let restantes: Movimiento[] = [];
  if (!esIngreso) restantes = agrupar(movs, baseDe).flatMap(([, g]) => g);
  else {
    for (const [base, grupo] of agrupar(movs, baseDe)) {
      const entero = fijoDe(base, null, grupo, ventana, enCurso);
      if (entero) {
        out.fijos.push(entero);
        continue;
      }
      const conFijo = new Set<string>();
      for (const [comercio, suyos] of porComercio(grupo)) {
        const f = fijoDe(base, comercio, suyos, ventana, enCurso);
        if (!f) continue;
        out.fijos.push(f);
        conFijo.add(comercio);
      }
      restantes.push(...grupo.filter((m) => !conFijo.has(comercioDe(m) ?? "")));
    }
  }

  // Lo aislado, del más grande al más chico: cada uno se compara con el mes típico sin él.
  const orden = new Map(movs.map((m, i) => [m, i]));
  const fuera = new Set<Movimiento>();
  let totales = totalesPorMes(movs, ventana);
  for (const m of restantes.filter((x) => x.importe > 0).sort((a, b) => b.importe - a.importe || orden.get(a)! - orden.get(b)!)) {
    const sinEl = new Map<Day, number>(totales).set(m.mes, (totales.get(m.mes) ?? 0) - m.importe);
    const tipico = mesTipicoDe(sinEl);
    if (tipico <= 0 || m.importe < FACTOR_AISLADO * tipico) continue;
    if ([...(mayorPorMes.get(baseDe(m)) ?? [])].some(([mes, mayor]) => mes !== m.mes && mayor >= REPETICION * m.importe)) continue;
    fuera.add(m);
    totales = sinEl;
  }
  // La devolución de algo aislado se va con él.
  const porDevolver = new Map<Base, number>();
  for (const m of fuera) porDevolver.set(baseDe(m), (porDevolver.get(baseDe(m)) ?? 0) + m.importe);
  for (const m of restantes) {
    const resta = porDevolver.get(baseDe(m));
    if (m.importe >= 0 || resta === undefined || -m.importe > resta + 0.005) continue;
    porDevolver.set(baseDe(m), resta + m.importe);
    fuera.add(m);
  }

  out.aislados = [...fuera].filter((m) => m.importe > 0);
  out.devolucionesDeAislados = [...fuera].filter((m) => m.importe < 0);
  const variables = restantes.filter((m) => !fuera.has(m));
  out.fijos.sort(porMonto);
  out.fijosAFuturo = esIngreso ? out.fijos : gastosFijos(variables.filter((m) => m.importe > 0), ventana, enCurso).sort(porMonto);
  out.variable = variableDe(variables);
  out.mesTipico = mesTipicoDe(totalesPorMes(movs.filter((m) => !fuera.has(m)), ventana));
  return out;
}

/** Los meses que se salen de lo normal: no entran en los promedios de una línea. */
export function mesesAislados(totales: ReadonlyMap<Day, number>): Set<Day> {
  const conAlgo = [...totales].filter(([, v]) => v > 0);
  const tipico = conAlgo.length >= MINIMO ? mediana(conAlgo.map(([, v]) => v)) : 0;
  return new Set(tipico > 0 ? conAlgo.filter(([, v]) => v >= FACTOR_AISLADO * tipico).map(([m]) => m) : []);
}

/** ¿Este pago planificado es este ingreso que se repite? Entonces no se cuenta dos veces. */
function cubre(p: Pendiente, f: Fijo): boolean {
  const cerca = Math.abs(p.importe - f.monto) <= TOLERANCIA * f.monto;
  const id = f.base.slice(2);
  let grupo = false;
  let categoria = true;
  if (f.base.startsWith("s:")) {
    grupo = p.subcategoria === id;
    categoria = grupo || (p.categoria !== null && p.categoria === f.categoria);
  } else if (f.base.startsWith("c:")) {
    grupo = p.subcategoria === null && p.categoria === id;
    categoria = p.categoria === id;
  }
  return f.comercio !== null ? categoria && cerca : grupo || (categoria && cerca);
}

// ─── Un mes ────────────────────────────────────────────────────────────────────────────────────────────────────

export function calcular(e: Entrada): MesCalculado[] {
  const duenos = new Duenos(e.lineas);
  const primerMes = e.historia.reduce<Day | null>((a, m) => (a === null || m.mes < a ? m.mes : a), null);
  const deOtros = (m: Movimiento) => duenos.de({ ...m, pago: null }) === "otros";
  const ingresos = detectar(true, e.movimientos.filter(deOtros), primerMes, e.mesEnCurso);
  const gastos = detectar(false, e.historia.filter(deOtros), primerMes, e.mesEnCurso);
  return e.meses.map((mes) => {
    const proyecta = mes > e.mesEnCurso || (mes === e.mesEnCurso && e.quedanDias);
    const anterior = addMonths(mes, -1);
    const movs = e.movimientos.filter((m) => m.mes === mes);
    const pend = proyecta ? e.pendientes.filter((p) => p.mes === mes) : [];
    const antes = proyecta ? e.movimientos.filter((m) => m.mes === anterior && m.esIngreso) : [];
    return { mes, ingresos: ladoDe(true, mes, proyecta, movs, pend, antes, e, duenos, ingresos), gastos: ladoDe(false, mes, proyecta, movs, pend, [], e, duenos, gastos) };
  });
}

function ladoDe(
  esIngreso: boolean,
  mes: Day,
  proyecta: boolean,
  movimientos: readonly Movimiento[],
  pendientes: readonly Pendiente[],
  mesAnterior: readonly Movimiento[],
  e: Entrada,
  duenos: Duenos,
  det: Deteccion,
): Lado {
  // En los meses que vienen, de lo que no está en el plan solo se estima lo que se repite.
  const futuro = mes > e.mesEnCurso && !e.sinPlan;
  const reconoce = (m: Movimiento) => (futuro ? det.aFuturo(m) : det.reconoce(m));
  const sumas = new Map<Dueno, Suma>();
  const sumaDe = (d: Dueno) => {
    const s = sumas.get(d) ?? cero();
    sumas.set(d, s);
    return s;
  };
  const partidas = new Map<Base, PartidaOtros>();
  const partida = (base: Base, categoria: string | null) => {
    const p = partidas.get(base) ?? { base, categoria, real: 0, programado: 0, proyectado: 0, aislado: 0, fijos: [] };
    partidas.set(base, p);
    return p;
  };
  const llevadoPorFijo = new Map<Fijo, number>();
  const aislado = new Map<Base, number>();
  const devuelto = new Map<Base, number>();
  let otrosVariable = 0;

  for (const m of movimientos) {
    if (m.esIngreso !== esIngreso) continue;
    const dueno = duenos.de(m);
    sumaDe(dueno)[m.fechado ? "fechado" : "real"] += m.importe;
    const fijo = reconoce(m);
    if (fijo) llevadoPorFijo.set(fijo, (llevadoPorFijo.get(fijo) ?? 0) + m.importe);
    if (dueno !== "otros") continue;
    const base = baseDe(m);
    partida(base, m.categoria)[m.fechado ? "programado" : "real"] += m.importe;
    if (m.pago !== null || det.fijo(m)) continue;
    if (proyecta && det.esAislado(m)) {
      aislado.set(base, (aislado.get(base) ?? 0) + m.importe);
      partida(base, m.categoria).aislado += m.importe;
    } else {
      otrosVariable += m.importe;
      if (m.importe < 0) devuelto.set(base, (devuelto.get(base) ?? 0) - m.importe);
    }
  }
  const suyos = pendientes.filter((p) => p.esIngreso === esIngreso);
  for (const p of suyos) {
    const dueno = duenos.de(p);
    sumaDe(dueno).pendiente += p.importe;
    if (dueno === "otros") partida(baseDe(p), p.categoria).programado += p.importe;
  }

  const lineas = new Map<string, LineaMes>();
  for (const l of e.lineas) {
    if (l.esIngreso !== esIngreso) continue;
    const s = sumas.get(`l:${l.id}`) ?? cero();
    const limite = e.limite(l.id, mes);
    const falta = proyecta && !duenos.repetidas.has(l.id) ? Math.max(limite - (s.real + s.fechado) - s.pendiente, 0) : 0;
    lineas.set(l.id, { limite, ...s, falta });
  }

  const grupos: GrupoMes[] = [];
  for (const [categoria, ids] of duenos.categorias(esIngreso)) {
    const sinSub = sumas.get(`x:${categoria}`) ?? cero();
    const absorbe = sinSub.real + sinSub.fechado;
    const conSub = ids.filter((id) => duenos.porSubcategoria.has(id) && !duenos.conPagos.has(id));
    const falta = conSub.reduce((a, id) => a + lineas.get(id)!.falta, 0);
    if (absorbe > 0 && falta > 0) {
      const factor = Math.max(falta - absorbe, 0) / falta;
      for (const id of conSub) lineas.get(id)!.falta *= factor;
    }
    grupos.push({ categoria, lineas: ids, sinSub });
  }

  const otros = sumas.get("otros") ?? cero();
  const faltaLibres = duenos.sinDueno(esIngreso).reduce((a, id) => a + (lineas.get(id)?.falta ?? 0), 0);
  for (const [base, v] of devuelto) otrosVariable += Math.min(v, aislado.get(base) ?? 0);
  const variable = proyecta && !futuro ? Math.max(det.variable - otrosVariable, 0) : 0;
  const faltaVariable = Math.max(variable - faltaLibres, 0);

  const brutos = (proyecta ? (futuro ? det.fijosAFuturo : det.fijos) : []).map((f) => {
    const pendiente = suma(suyos.filter((p) => (esIngreso ? cubre(p, f) : duenos.de(p) === "otros" && baseDe(p) === f.base)));
    // Un sueldo que llegó a fin del mes anterior ya es el de este.
    const tardios = f.unaVezAlMes && f.dia <= TEMPRANO ? suma(mesAnterior.filter((m) => m.dia >= TARDIO && det.reconoce(m) === f)) : 0;
    const llevado = (llevadoPorFijo.get(f) ?? 0) + (tardios > 0 ? Math.min(tardios, f.monto) : 0);
    const apagado = futuro && estaApagado(f, e.excluidos);
    const listo = llevado >= (1 - TOLERANCIA) * f.monto || apagado;
    return { fijo: f, apagado, falta: listo ? 0 : Math.max(f.monto - llevado - pendiente, 0) };
  });
  const bruta = brutos.reduce((a, b) => a + b.falta, 0);
  const absorbido = esIngreso ? Math.max(faltaLibres - variable, 0) : 0;
  const factor = bruta > 0 ? Math.max(bruta - absorbido, 0) / bruta : 0;
  let faltaFijos = 0;
  const porDia = new Map<number, number>();
  for (const b of brutos) {
    faltaFijos += b.falta * factor;
    if (b.fijo.unaVezAlMes && b.falta * factor > 0) porDia.set(b.fijo.dia, (porDia.get(b.fijo.dia) ?? 0) + b.falta * factor);
    const suya = partida(b.fijo.base, b.fijo.categoria);
    suya.proyectado += b.falta * factor;
    suya.fijos.push({ fijo: b.fijo, considerado: !b.apagado });
  }

  const real = [...lineas.values()].reduce((a, l) => a + l.real, 0) + grupos.reduce((a, g) => a + g.sinSub.real, 0) + otros.real;
  const falta = faltaVariable + faltaFijos;
  const total =
    [...lineas.values()].reduce((a, l) => a + esperado(l), 0) + grupos.reduce((a, g) => a + esperado({ ...g.sinSub, falta: 0 }), 0) + esperado({ ...otros, falta });
  return {
    lineas,
    grupos,
    otros: { ...otros, falta, faltaVariable, porDia, partidas: [...partidas.values()].filter((p) => p.fijos.length > 0 || Math.abs(p.real + p.programado + p.proyectado) > 0.0005), detecta: det.detecta, historia: det.historia },
    real,
    total,
  };
}

// ─── El límite de una línea ────────────────────────────────────────────────────────────────────────────────────

/** Cómo sale una estimación: el monto, los meses que cuentan y los que se dejaron fuera por aislados. */
export interface Estimacion {
  monto: number;
  usados: Day[];
  aislados: Day[];
}

/**
 * Lo que se espera de una línea según su historia, visto desde `mes` (`explainEstimate`): los promedios cuentan solo los
 * meses con algo y sin los aislados; el último mes, el último que no lo es; la tendencia, la recta de los últimos seis.
 */
export function explicar(metodo: Metodo, mes: Day, totalDe: (mes: Day) => number): Estimacion {
  const atras = Array.from({ length: metodo === "average12m" ? 12 : 6 }, (_, i) => addMonths(mes, -1 - i));
  const totales = new Map(atras.map((m) => [m, totalDe(m)]));
  const aislados = mesesAislados(totales);
  switch (metodo) {
    case "average3m":
    case "average6m":
    case "average12m": {
      const ventana = atras.slice(0, metodo === "average3m" ? 3 : undefined);
      const usados = ventana.filter((m) => !aislados.has(m) && totales.get(m)! > 0);
      return { monto: usados.length ? usados.reduce((a, m) => a + totales.get(m)!, 0) / usados.length : 0, usados, aislados: ventana.filter((m) => aislados.has(m)) };
    }
    case "lastMonth": {
      const elegido = atras.find((m) => !aislados.has(m)) ?? atras[0]!;
      return { monto: totales.get(elegido)!, usados: [elegido], aislados: atras.slice(0, atras.indexOf(elegido)) };
    }
    case "trend": {
      const p = atras.map((m, i) => ({ m, x: 5 - i, y: totales.get(m)! })).filter(({ m }) => !aislados.has(m));
      const de = { usados: p.map((q) => q.m), aislados: atras.filter((m) => aislados.has(m)) };
      if (p.length < 2) return { monto: 0, ...de };
      const s = (f: (q: { x: number; y: number }) => number) => p.reduce((a, q) => a + f(q), 0);
      const [n, sx, sy, sxy, sxx] = [p.length, s((q) => q.x), s((q) => q.y), s((q) => q.x * q.y), s((q) => q.x * q.x)];
      const pendiente = (n * sxy - sx * sy) / (n * sxx - sx * sx);
      return { monto: Math.max(0, pendiente * 6 + (sy - pendiente * sx) / n), ...de };
    }
    default:
      return { monto: 0, usados: [], aislados: [] };
  }
}
export const estimar = (metodo: Metodo, mes: Day, totalDe: (mes: Day) => number): number => explicar(metodo, mes, totalDe).monto;

/** Los cambios «desde un mes», para guardarlos (`CashFlowAmountChangeLogic.encode`). `null`: ninguno. */
export const escribirCambios = (cambios: readonly { mes: string; monto: number }[]): string | null => (cambios.length ? cambios.map((c) => `${c.mes}=${c.monto}`).join(",") : null);

/** «2026-01=500,2026-04=650» → en qué mes cambió el monto y a cuánto (`CashFlowAmountChangeLogic.parse`). */
export function cambiosDe(raw: string | null | undefined): { mes: string; monto: number }[] {
  const out = new Map<string, number>();
  for (const parte of (raw ?? "").split(",")) {
    const [mes = "", monto = "", ...mas] = parte.split("=").map((x) => x.trim());
    const n = Number(monto);
    if (mas.length || monto === "" || !/^\d{4}-(0[1-9]|1[0-2])$/.test(mes) || mes.startsWith("0000") || !Number.isFinite(n) || n < 0) continue;
    out.set(mes, n);
  }
  return [...out].map(([mes, monto]) => ({ mes, monto })).sort((a, b) => (a.mes < b.mes ? -1 : 1));
}
