/**
 * Reportes › Comparativa (lote 19 de la auditoría del 16-dic-2026): la tabla que agrupa los movimientos de un período por
 * niveles (tipo, categoría, subcategoría, etiqueta, cuenta, divisa y necesidad) y los pone al lado de los del período con
 * el que se compara.
 *
 * Port de `PivotTableCalculator` (`Yala/App/Logic/Calculators/PivotTableCalculator.swift`) y de lo que hace
 * `FinancialReportViewModel.calculateReport` antes de llamarlo. Los casos de `PivotTableCalculatorTests` están en
 * `test/comparativa.test.ts` con los mismos números.
 *
 * Qué movimientos entran lo decide `filasDe` de Estadísticas: así el total de «Ingresos» y «Gastos» es el de Estadísticas
 * en el mismo período, con los mismos filtros. El período con el que se compara:
 * - «Con el período anterior»: `anteriorA`, el alineado de Estadísticas (`statsPeriods` en el núcleo): uno en curso se
 *   compara hasta el día equivalente a hoy.
 * - «Con el año pasado»: los mismos días un año antes (`sameIntervalPreviousYear`); el 29 de febrero cae en el 28.
 * - «Todo el tiempo» no se compara.
 *
 * La página enseña además seis meses de historia (`meses` y `Nodo.historia`) y qué categorías movieron el gasto
 * (`categorias`). Nada de eso cambia las cifras de los dos períodos: la historia se lee aparte.
 *
 * Tres diferencias a propósito con la app:
 * - Las filas se agrupan por el identificador, no por el nombre: dos categorías que se llamen igual no se juntan.
 * - Una etiqueta, una divisa o una necesidad debajo de «Ingresos» es de ingresos. En la app esas filas son siempre de
 *   gastos y el ingreso de una etiqueta se pintaba en negativo.
 * - Un movimiento cuya divisa no se puede convertir no entra en ningún nivel, tampoco en «Moneda» (en la app, ahí sí):
 *   así cada nivel suma lo mismo. La pantalla dice cuántos son.
 */
import { linesByHead } from "../../../../shared-core/src/logic/accountLines";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { addDays, addMonths, InvalidInputError, monthEnd, type Day } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import type { GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { onScreen, variationPct, type StatsContext } from "../../../../shared-core/src/logic/stats";
import { eligibleForStats, preferredAmount, storedConversionMissing } from "../../../../shared-core/src/logic/summary";
import { round2, type AccountRow, type CategoryRow, type SubcategoryRow } from "../../../../shared-core/src/logic/types";
import { effectiveNeed, hexColor, loadGroupAdjustment, loadLookup, loadRates, loadTxInRange, resolvePreferredCurrency, sfSymbol, type ToolContext } from "../../../../shared-core/src/toolCore";
import { paraEstadisticas } from "./compartido";
import { anteriorA, filasDe, filtroDe } from "./estadisticas";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Limites, type Periodo } from "./periodos";
import { calendarioDe, calendarioParaLaPagina } from "./registros";

// ─── Los niveles ───────────────────────────────────────────────────────────────────────────────────────────────

/** En el orden de la app (`ReportGroupingDimension`). Son también lo que va en la consulta: no los cambies. */
export const DIMENSIONES = ["tipo", "categoria", "subcategoria", "etiqueta", "cuenta", "divisa", "necesidad"] as const;
export type Dimension = (typeof DIMENSIONES)[number];

/** Con qué abre la Comparativa: ya desglosada por categoría (decisión 32 de 2.3, opción B). */
export const NIVELES_INICIALES: readonly Dimension[] = ["tipo", "categoria"];

/** «Ingresos y gastos» es fijo y va primero; el resto, en el orden elegido y sin repetir. `null`: la lista no vale. */
export function leerNiveles(raw: string | null | undefined): Dimension[] | null {
  if (!raw) return [...NIVELES_INICIALES];
  const lista = raw.split(",");
  if (lista.length > DIMENSIONES.length || !lista.every((d) => (DIMENSIONES as readonly string[]).includes(d))) return null;
  const elegidos = (lista as Dimension[]).filter((d) => d !== "tipo");
  if (new Set(elegidos).size !== elegidos.length) return null;
  return ["tipo", ...elegidos];
}

export type Contra = "anterior" | "anio";

// ─── Lo que se agrupa ──────────────────────────────────────────────────────────────────────────────────────────

/** Algo con nombre, ícono y color: una categoría, una cuenta, una etiqueta. */
export interface Ref {
  id: string;
  nombre: string | null;
  icono: string | null;
  color: string | null;
}

/** Un movimiento listo para agrupar. */
export interface Mov {
  ingreso: boolean;
  /** Con signo (un gasto es negativo), en la divisa principal. */
  importe: number;
  /** Cuánto de `importe` salió de una tasa dudosa: el numerador del «≈». */
  aprox: number;
  /** Con signo, en su divisa. */
  nativo: number;
  divisa: string;
  categoria: Ref | null;
  /** Sin categoría no hay subcategoría, como en Estadísticas. */
  subcategoria: Ref | null;
  cuenta: Ref | null;
  /** La tarjeta con varias divisas de su cuenta (su principal), si la cuenta es parte de una. */
  tarjeta: Ref | null;
  etiquetas: Ref[];
  necesidad: string;
}

/** Una fila de la tabla y las de debajo. */
export interface Nodo {
  /** Estable entre dos lecturas: el camino de claves desde arriba. Para plegar y desplegar. */
  id: string;
  dimension: Dimension;
  /**
   * Qué es: el id de la categoría, cuenta, etiqueta…; la divisa; la necesidad; «ingreso» o «gasto» en tipo. `null` es
   * «Sin categoría», «Sin etiqueta»… La página le pone el nombre en su idioma.
   */
  clave: string | null;
  nombre: string | null;
  icono: string | null;
  color: string | null;
  ingreso: boolean;
  /** Con signo, como `PivotNode.amount`. En «Moneda» y «Cuenta», en la divisa de la fila (`divisa`). */
  importe: number;
  /** `null`: no hubo nada en el período con el que se compara. */
  anterior: number | null;
  /** En %, de las magnitudes; `null` sin nada antes. */
  variacion: number | null;
  /** Solo en «Moneda» y «Cuenta»: en qué divisa están sus cifras. Las demás, en la principal. */
  divisa: string | null;
  aproximado: boolean;
  anteriorAproximado: boolean;
  /**
   * Lo de cada uno de los `MESES` de la historia, del más viejo al más nuevo y con el signo de `importe`. Es para dibujar
   * sus alturas, no para leerlas: una fila que va en su divisa y tuvo otra en algún mes las trae en la principal.
   */
  historia: number[];
  hijos: Nodo[];
}

/** Las dimensiones que separan ingresos de gastos por sí mismas. Debajo de ellas, el lado se hereda. */
const CON_LADO: ReadonlySet<Dimension> = new Set(["tipo", "categoria", "subcategoria", "cuenta"]);

interface Clave {
  clave: string | null;
  ref: Ref | null;
  ingreso: boolean;
  tarjeta: boolean;
}

/** A qué fila (o filas: las etiquetas) va un movimiento. `lado`: el de la fila de arriba, si lo hay. */
function clavesDe(m: Mov, dimension: Dimension, lado: boolean | null): Clave[] {
  const propio = m.ingreso;
  const heredado = lado ?? false;
  switch (dimension) {
    case "tipo":
      return [{ clave: propio ? "ingreso" : "gasto", ref: null, ingreso: propio, tarjeta: false }];
    case "categoria":
      return [{ clave: m.categoria?.id ?? null, ref: m.categoria, ingreso: propio, tarjeta: false }];
    case "subcategoria":
      return [{ clave: m.subcategoria?.id ?? null, ref: m.subcategoria, ingreso: propio, tarjeta: false }];
    case "cuenta": {
      const r = m.tarjeta ?? m.cuenta;
      return [{ clave: r?.id ?? null, ref: r, ingreso: propio, tarjeta: m.tarjeta !== null }];
    }
    case "etiqueta":
      return m.etiquetas.length === 0
        ? [{ clave: null, ref: null, ingreso: heredado, tarjeta: false }]
        : m.etiquetas.map((e) => ({ clave: e.id, ref: e, ingreso: heredado, tarjeta: false }));
    case "divisa":
      return [{ clave: m.divisa, ref: null, ingreso: heredado, tarjeta: false }];
    case "necesidad":
      return [{ clave: m.necesidad, ref: null, ingreso: heredado, tarjeta: false }];
  }
}

interface Grupo {
  k: Clave;
  ahora: Mov[];
  antes: Mov[];
  meses: Mov[][];
}

function agrupar(actual: readonly Mov[], anterior: readonly Mov[], meses: readonly (readonly Mov[])[], dimension: Dimension, lado: boolean | null): Grupo[] {
  const out = new Map<string, Grupo>();
  const idDe = (k: Clave) => `${k.clave ?? ""}|${k.ingreso ? 1 : 0}`;
  const meter = (m: Mov, cual: "ahora" | "antes") => {
    for (const k of clavesDe(m, dimension, lado)) {
      const id = idDe(k);
      const g = out.get(id) ?? { k, ahora: [], antes: [], meses: meses.map(() => []) };
      g[cual].push(m);
      out.set(id, g);
    }
  };
  actual.forEach((m) => meter(m, "ahora"));
  anterior.forEach((m) => meter(m, "antes"));
  // Lo que solo aparece en la historia no abre fila: la tabla es la de los dos períodos.
  meses.forEach((movs, i) => movs.forEach((m) => clavesDe(m, dimension, lado).forEach((k) => out.get(idDe(k))?.meses[i]!.push(m))));
  return [...out.values()];
}

/** Lo que cambió una fila en dinero, como se lee en la tabla: un gasto más alto es un cambio positivo. */
export function cambioMostrado(n: Pick<Nodo, "ingreso" | "importe" | "anterior">): number {
  const visto = (x: number) => (n.ingreso ? x : -x);
  return round2(visto(n.importe) - visto(n.anterior ?? 0));
}

/**
 * El árbol de la tabla. `porCambio`: con un período con el que comparar, dentro de «Ingresos» y «Gastos» las filas van
 * por lo que cambiaron en dinero, de más a menos (decisión 32 de 2.3, opción B). Sin comparación, por importe.
 */
export function construirArbol(
  actual: readonly Mov[],
  anterior: readonly Mov[],
  niveles: readonly Dimension[],
  divisaPrincipal: string,
  opts: { porCambio?: boolean; lado?: boolean | null; camino?: string; /** Los movimientos de cada mes de la historia. */ meses?: readonly (readonly Mov[])[] } = {},
): Nodo[] {
  const [dimension, ...resto] = niveles;
  if (!dimension) return [];
  const principal = divisaPrincipal.toUpperCase();

  const nodos = agrupar(actual, anterior, opts.meses ?? [], dimension, opts.lado ?? null).map(({ k, ahora, antes, meses }): Nodo => {
    const divisas = new Set([...ahora, ...antes].map((m) => m.divisa));
    // Una tarjeta con varias divisas suma en la principal y lleva «≈» si algo se convirtió; con todo en una, como
    // cualquier cuenta.
    const convierteTarjeta = k.tarjeta && divisas.size > 1;
    const nativo = dimension === "divisa" || (dimension === "cuenta" && !convierteTarjeta);
    const sumar = (movs: readonly Mov[]) => {
      let valor = 0;
      let aprox = 0;
      for (const m of movs) {
        valor += nativo ? m.nativo : m.importe;
        aprox += nativo ? 0 : m.aprox;
      }
      const convirtio = convierteTarjeta && movs.some((m) => m.divisa !== principal);
      return { valor, aproximado: convirtio || marksApproximate(aprox, valor) };
    };
    const a = sumar(ahora);
    const b = sumar(antes);
    const previo = antes.length === 0 ? null : b.valor;
    const id = `${opts.camino ?? ""}/${dimension}:${k.clave ?? "-"}:${k.ingreso ? 1 : 0}`;
    const divisa = dimension === "divisa" ? k.clave : dimension !== "cuenta" ? null : convierteTarjeta ? principal : ((ahora[0] ?? antes[0])?.divisa ?? null);
    const enSuDivisa = nativo && meses.every((movs) => movs.every((m) => m.divisa === divisa));
    return {
      id,
      dimension,
      clave: k.clave,
      nombre: k.ref?.nombre ?? null,
      icono: k.ref?.icono ?? null,
      color: k.ref?.color ?? null,
      ingreso: k.ingreso,
      importe: round2(a.valor),
      anterior: previo === null ? null : round2(previo),
      variacion: variationPct(Math.abs(a.valor), Math.abs(previo ?? 0)),
      divisa,
      aproximado: a.aproximado,
      anteriorAproximado: antes.length > 0 && b.aproximado,
      historia: meses.map((movs) => round2(movs.reduce((s, m) => s + (enSuDivisa ? m.nativo : m.importe), 0))),
      hijos: construirArbol(ahora, antes, resto, principal, {
        meses,
        porCambio: opts.porCambio,
        lado: CON_LADO.has(dimension) ? k.ingreso : (opts.lado ?? null),
        camino: id,
      }),
    };
  });

  // Ingresos primero; dentro, por lo que cambió (comparando) o por importe. La fila de tipo no entra en el orden por cambio.
  const porCambio = opts.porCambio === true && dimension !== "tipo";
  return nodos.sort((a, b) => {
    if (a.ingreso !== b.ingreso) return a.ingreso ? -1 : 1;
    if (porCambio) {
      const d = cambioMostrado(b) - cambioMostrado(a);
      if (d !== 0) return d;
    }
    const m = Math.abs(b.importe) - Math.abs(a.importe);
    if (m !== 0) return m;
    return (a.nombre ?? a.clave ?? "").localeCompare(b.nombre ?? b.clave ?? "", "es");
  });
}

/** Las filas en el orden de la tabla, con su nivel (0 arriba). `abiertas`: si se da, solo baja por las que estén. */
export function aplanar(nodos: readonly Nodo[], abiertas?: ReadonlySet<string>, nivel = 0): { nodo: Nodo; nivel: number }[] {
  return nodos.flatMap((nodo) => [{ nodo, nivel }, ...(abiertas && !abiertas.has(nodo.id) ? [] : aplanar(nodo.hijos, abiertas, nivel + 1))]);
}

export interface Neto {
  actual: number;
  /** `null` sin nada con qué comparar. */
  anterior: number | null;
  variacion: number | null;
  aproximado: boolean;
  anteriorAproximado: boolean;
}

/** El neto: ingresos menos gastos, en la divisa principal (`calculateNetFlow`). */
export function netoDe(actual: readonly Mov[], anterior: readonly Mov[] | null): Neto {
  const suma = (movs: readonly Mov[]) => movs.reduce((s, m) => s + m.importe, 0);
  const aprox = (movs: readonly Mov[]) => movs.reduce((s, m) => s + m.aprox, 0);
  const a = suma(actual);
  const b = anterior && anterior.length > 0 ? suma(anterior) : null;
  return {
    actual: round2(a),
    anterior: b === null ? null : round2(b),
    variacion: b === null ? null : variationPct(a, b),
    aproximado: marksApproximate(aprox(actual), a),
    anteriorAproximado: b !== null && marksApproximate(aprox(anterior!), b),
  };
}

// ─── Con qué se compara ────────────────────────────────────────────────────────────────────────────────────────

/** ¿Este período deja elegir con qué se compara? Los de año solo se comparan con el año anterior, como la app. */
export function eligeContra(p: Periodo): boolean {
  return p.tipo !== "anio" && p.tipo !== "anio_pasado" && p.tipo !== "todo";
}

/** Cuántos meses de historia lleva cada fila. */
export const MESES = 6;

/** Los seis meses que terminan en el del período, del más viejo al más nuevo. Enteros, salvo el que va en curso. */
export function mesesDeHistoria({ hasta }: Limites, hoy: Day): Limites[] {
  const tope = hasta > hoy ? hasta : hoy;
  return Array.from({ length: MESES }, (_, i) => {
    const desde = addMonths(hasta, i + 1 - MESES);
    const fin = monthEnd(desde);
    return { desde, hasta: fin < tope ? fin : tope };
  });
}

// ─── Del movimiento guardado a `Mov` ───────────────────────────────────────────────────────────────────────────

type ConLook = { name: string | null; icon_name?: unknown; color_hex?: unknown };
const ref = (id: string, r: ConLook): Ref => ({ id, nombre: r.name ?? "(sin nombre)", icono: sfSymbol(r.icon_name), color: hexColor(r.color_hex) });

/** De cada cuenta que es parte de una tarjeta con varias divisas, su principal (por id en minúsculas). */
export function tarjetasDe(lookup: Lookup): Map<string, AccountRow> {
  const porId = new Map([...lookup.accounts.values()].map((a) => [a.sync_id.toLowerCase(), a]));
  const out = new Map<string, AccountRow>();
  for (const [cabeza, lineas] of linesByHead(lookup.accounts.values())) {
    const principal = porId.get(cabeza);
    if (!principal) continue;
    out.set(cabeza, principal);
    for (const l of lineas) out.set(l, principal);
  }
  return out;
}

type Fila = ReturnType<typeof filasDe>[number];

/** Una fila de `filasDe` con lo que hace falta para agruparla por cualquier nivel. */
export function movDe(f: Fila, lookup: Lookup, groups: GroupAdjustment, tarjetas: ReadonlyMap<string, AccountRow>): Mov {
  const cuenta = f.tx.account_ref ? lookup.accounts.get(f.tx.account_ref) : undefined;
  const tarjeta = f.tx.account_ref ? tarjetas.get(f.tx.account_ref.toLowerCase()) : undefined;
  const cat = f.cat as (CategoryRow & ConLook) | null;
  const sub = cat ? (f.sub as (SubcategoryRow & ConLook) | null) : null;
  const subRef = sub && ref(sub.sync_id, sub);
  return {
    ingreso: f.ingreso,
    importe: f.ingreso ? f.valor : 0 - f.valor,
    aprox: f.aprox,
    nativo: groups.amount(f.tx) ?? 0,
    divisa: (f.tx.currency_code ?? "USD").toUpperCase(),
    categoria: cat && ref(cat.sync_id, cat),
    // Una subcategoría sin ícono o color propio lleva los de su categoría.
    subcategoria: subRef && { ...subRef, icono: subRef.icono ?? sfSymbol(cat?.icon_name), color: subRef.color ?? hexColor(cat?.color_hex) },
    cuenta: cuenta ? ref(cuenta.sync_id, cuenta) : null,
    tarjeta: tarjeta ? ref(tarjeta.sync_id, tarjeta) : null,
    etiquetas: [...new Set(f.tx.tag_refs ?? [])].flatMap((id) => {
      const tag = lookup.tags.get(id);
      return tag ? [{ ...ref(id, tag), icono: "tag.fill" }] : [];
    }),
    // La puesta a mano manda sobre la de la subcategoría (`PivotTableCalculator`, `effectiveNeed`).
    necesidad: effectiveNeed(f.tx.need_override, f.sub ?? undefined),
  };
}

// ─── El período con el que se compara ──────────────────────────────────────────────────────────────────────────

/** El mismo día un año antes; el 29 de febrero cae en el 28. */
function unAnioAntes(day: Day): Day {
  const d = `${String(Number(day.slice(0, 4)) - 1).padStart(4, "0")}${day.slice(4)}`;
  const fin = monthEnd(`${d.slice(0, 7)}-01`);
  return d < fin ? d : fin;
}

/** Con qué días se compara, o `null` en «Todo el tiempo». */
export function conQueSeCompara(p: Periodo, contra: Contra, cal: Calendario): Limites | null {
  if (p.tipo === "todo") return null;
  if (contra === "anterior" || !eligeContra(p)) return anteriorA(p, cal);
  const { desde, hasta } = limites(p, cal);
  return { desde: unAnioAntes(desde), hasta: unAnioAntes(hasta) };
}

// ─── La lectura ────────────────────────────────────────────────────────────────────────────────────────────────

export interface Comparativa {
  periodo: string;
  calendario: Calendario;
  contra: Contra;
  niveles: Dimension[];
  divisa: string;
  actual: Limites;
  anterior: Limites | null;
  neto: Neto;
  arbol: Nodo[];
  /** Los seis meses que terminan en el del período («2027-01»). Los gastos, en positivo. */
  meses: { mes: string; ingresos: number; gastos: number }[];
  /** Los gastos por categoría y subcategoría, por lo que cambiaron, sea cual sea el nivel de la tabla. Vacío sin comparar. */
  categorias: Nodo[];
  /** Movimientos del período que no suman: Yala no reconoce su divisa. */
  sin_convertir: number;
  incompleto: boolean;
}

/**
 * Los movimientos de los dos tramos, sin repetir, con las tasas y los grupos para sumarlos. Copia de `preparar` y
 * `leerTramos` de `estadisticas.ts`, que no se exportan: si cambias una, cambia la otra. `historia` se lee aparte, solo en
 * lo que los tramos no traen: así no les quita filas del tope ni decide la divisa.
 */
async function preparar(ctx: ToolContext, tramos: Limites[], historia: Limites, cal: Awaited<ReturnType<typeof calendarioDe>>) {
  const juntos: Limites[] = [];
  for (const t of [...tramos].sort((a, b) => (a.desde < b.desde ? -1 : 1))) {
    const ultimo = juntos[juntos.length - 1];
    if (ultimo && t.desde <= addDays(ultimo.hasta, 31)) ultimo.hasta = t.hasta > ultimo.hasta ? t.hasta : ultimo.hasta;
    else juntos.push({ ...t });
  }
  let falta: Limites | null = historia;
  for (const t of [...juntos].reverse()) {
    if (falta && t.desde <= falta.hasta && t.hasta >= falta.hasta) falta = t.desde > falta.desde ? { desde: falta.desde, hasta: addDays(t.desde, -1) } : null;
  }
  const leer = (t: Limites) => loadTxInRange(ctx, t.desde, t.hasta, cal.tz);
  const [lookup, leidos, viejos] = await Promise.all([loadLookup(ctx), Promise.all(juntos.map(leer)), falta && leer(falta)]);
  const sinRepetir = (lista: typeof leidos) => [...new Map(lista.flatMap((x) => x.rows).map((t) => [t.sync_id, t])).values()];
  const { code } = resolvePreferredCurrency(cal.prefs, sinRepetir(leidos).map((t) => t.preferred_currency_code));
  if (viejos) leidos.push(viejos);
  const rows = sinRepetir(leidos);
  // Las tasas pesan: solo las de los días que hacen falta.
  const dias = rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== code)
    .map((t) => (t.date ? utcDateKey(t.date) : null) ?? t.local_day ?? cal.hoy)
    .sort();
  const rates = dias.length > 0 ? await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2)) : buildRateBook([]);
  // Con todos los movimientos, también los que un filtro deja fuera: cada gasto de grupo necesita sus dos patas.
  const groups = await loadGroupAdjustment(ctx, rows, lookup, rates);
  return { lookup, rows, truncated: leidos.some((x) => x.truncated), sctx: { today: cal.hoy, tz: cal.tz, preferredCurrency: code, rates, groups } };
}

export async function comparativa(todo: ToolContext, q: URLSearchParams): Promise<Comparativa> {
  const ctx = paraEstadisticas(todo);
  const periodo = leerPeriodo(q.get("periodo") || "mes");
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const contraRaw = q.get("contra") || "anterior";
  if (contraRaw !== "anterior" && contraRaw !== "anio") throw new InvalidInputError("contra no es válido");
  const contra: Contra = eligeContra(periodo) ? contraRaw : "anterior";
  const niveles = leerNiveles(q.get("niveles"));
  if (!niveles) throw new InvalidInputError("niveles no es válido");
  const soloGastos = q.get("solo_gastos") === "1";

  const cal = await calendarioDe(ctx);
  const lim = limites(periodo, cal);
  const anterior = conQueSeCompara(periodo, contra, cal);
  const tramos = mesesDeHistoria(lim, cal.hoy);
  const { lookup, rows, truncated, sctx } = await preparar(ctx, anterior ? [lim, anterior] : [lim], { desde: tramos[0]!.desde, hasta: tramos[MESES - 1]!.hasta }, cal);
  const filtradas = onScreen(rows, lookup).filter(filtroDe(q, lookup));
  // Un rango propio que pasa de hoy suma también lo fechado después, como Estadísticas.
  const pctx: StatsContext = { ...sctx, today: lim.hasta > cal.hoy ? lim.hasta : cal.hoy };
  const tarjetas = tarjetasDe(lookup);
  const movs = (l: Limites) =>
    filasDe(filtradas, lookup, l, pctx)
      .filter((f) => !soloGastos || !f.ingreso)
      .map((f) => movDe(f, lookup, sctx.groups, tarjetas));
  const ahora = movs(lim);
  const antes = anterior ? movs(anterior) : [];
  const historia = tramos.map(movs);
  const suma = (lista: readonly Mov[], ingreso: boolean) => round2(lista.reduce((s, m) => s + (m.ingreso === ingreso ? (ingreso ? m.importe : -m.importe) : 0), 0));
  const deGasto = (lista: readonly Mov[]) => lista.filter((m) => !m.ingreso);

  return {
    periodo: escribirPeriodo(periodo),
    calendario: calendarioParaLaPagina(cal),
    contra,
    niveles,
    divisa: sctx.preferredCurrency,
    actual: lim,
    anterior,
    neto: netoDe(ahora, anterior ? antes : null),
    arbol: construirArbol(ahora, antes, niveles, sctx.preferredCurrency, { porCambio: anterior !== null, meses: historia }),
    meses: tramos.map((t, i) => ({ mes: t.desde.slice(0, 7), ingresos: suma(historia[i]!, true), gastos: suma(historia[i]!, false) })),
    categorias: anterior ? construirArbol(deGasto(ahora), deGasto(antes), ["categoria", "subcategoria"], sctx.preferredCurrency, { porCambio: true }) : [],
    sin_convertir: filtradas.filter((t) => {
      const dia = eligibleForStats(t, lookup, pctx.today, cal.tz);
      return dia !== null && dia >= lim.desde && dia <= lim.hasta && !sctx.groups.isSuppressed(t) && preferredAmount(t, sctx.preferredCurrency, sctx.rates, sctx.groups) === null;
    }).length,
    incompleto: truncated,
  };
}
