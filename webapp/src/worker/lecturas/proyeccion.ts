/**
 * Estadísticas › Tendencias, «Ver proyectado» (EST-12): lo que se espera cada día desde mañana hasta que cierra el período. Port de
 * `ProjectedFlowBuilder` y `ProjectedFlowCalculator`, sobre el motor del mes del Flujo de caja (`flujo.ts`, `flujoCalculo.ts`), así que
 * «Al 31 tendrías» sale de la misma cuenta que «Si sigue así» de Reportes.
 *
 * Cada día suma:
 * 1. Los pagos planificados, en su día; los de hoy y los vencidos sin registrar, mañana. Y las cuotas por cobrar de tus ventas.
 * 2. Los movimientos ya fechados por delante.
 * 3. Lo no planificado: con plan y sin filtros, lo que le falta a cada línea; si no, lo que sueles gastar (la mediana de seis meses)
 *    y lo que se repite. Lo que llega una vez al mes va en su día; lo demás, repartido entre los días que quedan.
 *
 * El saldo suma además lo que vuelve de un préstamo o de una venta «Me están devolviendo», que no es ingreso ni gasto. Y va con otros
 * movimientos: solo las cuentas que suman en él, y solo atiende al filtro de cuentas (YAL-829).
 *
 * La respuesta es lo que se AÑADE cada día, acumulado: la página lo pone a continuación de la línea que ya tiene.
 */
import { sumsInBalance } from "../../../../shared-core/src/logic/balances";
import { addDays, addMonths, daysInclusive, InvalidInputError, monthEnd, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { onScreen } from "../../../../shared-core/src/logic/stats";
import { round2, type TxRow } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import { compartidoDe, sumaEnElSaldo } from "./compartido";
import { filtroDe } from "./estadisticas";
import { devolucionesFechadas, id, leerFlujo, preparar, type Alcance, type Leido, type PagoRow } from "./flujo";
import { detectar, type Lado, type Movimiento } from "./flujoCalculo";
import { prestamosEnFlujo, type LectorDePrestamos } from "./flujoPrestamos";
import { leerPeriodo } from "./periodos";
import { finDeLaProyeccion } from "./proyeccionDias";
import { calendarioDe } from "./registros";
import { soloCuentas } from "./tendencias";

/** De dónde sale lo que no está planificado (`ProjectedFlowCalculator.Source`). */
export type FuenteDeLaProyeccion = "plan" | "ritmo" | "pagos" | "fijos" | "ritmo_y_fijos";

export interface LineaProyectada {
  /** Lo que se añade desde hoy hasta el final de cada día de `dias`. */
  mas: number[];
  aproximado: boolean;
  fuente: FuenteDeLaProyeccion;
}

export interface Proyeccion {
  divisa: string;
  /** De mañana al último día del período. */
  dias: Day[];
  hay_plan: boolean;
  saldo: LineaProyectada;
  ingresos: LineaProyectada;
  gastos: LineaProyectada;
}

interface DelDia {
  entra: number;
  sale: number;
}

/** Lo que falta de un lado sin lo que llega en un día fijo: se reparte (`faltaRepartible`). */
const repartible = (l: Lado) => [...l.lineas.values()].reduce((a, x) => a + x.falta, 0) + l.otros.falta - [...l.otros.porDia.values()].reduce((a, v) => a + v, 0);

/** Lo de cada día, en una de las dos miradas: la de los ingresos y los gastos, o la del saldo. */
function porDia(l: Leido, alcance: Alcance, dias: readonly Day[], cuentasDelSaldo: ReadonlySet<string> | null) {
  const { hoy } = l;
  const manana = addDays(hoy, 1);
  const p = preparar(l, alcance);
  const flujo = new Map<Day, DelDia>(dias.map((d) => [d, { entra: 0, sale: 0 }]));
  // Lo que cae fuera de los días pedidos no se dibuja.
  const sumar = (dia: Day, entra: number, sale: number) => {
    const f = flujo.get(dia);
    if (!f) return;
    f.entra += entra;
    f.sale += sale;
  };
  let aproximado = p.aproximado || p.planeado.aproximado;

  for (const x of p.venir.pendientes) {
    if (!flujo.has(x.dia)) continue;
    sumar(x.dia, x.esIngreso ? x.importe : 0, x.esIngreso ? 0 : x.importe);
    if (x.aproximado) aproximado = true;
  }
  for (const m of p.movimientos) {
    const dia = m.fechado ? p.diaDe.get(p.registro.get(m)!) : undefined;
    if (dia) sumar(dia, m.esIngreso ? m.importe : 0, m.esIngreso ? 0 : m.importe);
  }
  for (const m of p.calculado) {
    const desde = m.mes > manana ? m.mes : manana;
    const fin = monthEnd(m.mes);
    if (desde > fin) continue;
    const n = daysInclusive(desde, fin);
    const [entra, sale] = [repartible(m.ingresos) / n, repartible(m.gastos) / n];
    for (let d = desde; d <= fin; d = addDays(d, 1)) sumar(d, entra, sale);
    const enSuDia = (lado: Lado, poner: (dia: Day, v: number) => void) => {
      for (const [n, v] of lado.otros.porDia) {
        const suyo = addDays(m.mes, Math.min(n, Number(fin.slice(8, 10))) - 1);
        poner(suyo > hoy ? suyo : manana, v);
      }
    };
    enSuDia(m.ingresos, (d, v) => sumar(d, v, 0));
    enSuDia(m.gastos, (d, v) => sumar(d, 0, v));
  }

  // Lo que mueve el saldo sin ser ingreso ni gasto.
  if (cuentasDelSaldo) {
    for (const x of p.venir.devoluciones) sumar(x.dia, x.importe, 0);
    if (p.venir.aproximado) aproximado = true;
    const prestamos = prestamosEnFlujo(l, cuentasDelSaldo, dias.at(-1)!);
    // Un préstamo no dice a qué cuenta volverá: con cuentas elegidas, solo lo ya apuntado en ellas.
    for (const f of alcance.conFiltros ? [] : prestamos.filas) {
      if (f.fecha === null || f.ya_en_el_saldo) continue;
      sumar(f.fecha > hoy ? f.fecha : manana, f.sentido === "lePreste" ? f.importe : 0, f.sentido === "mePresto" ? f.importe : 0);
    }
    for (const f of prestamos.fechados) sumar(f.dia, Math.max(f.importe, 0), Math.max(-f.importe, 0));
    const porLlegar = devolucionesFechadas(l, cuentasDelSaldo, p.diaDe, dias.at(-1)!);
    for (const f of porLlegar.fechados) sumar(f.dia, Math.max(f.importe, 0), Math.max(-f.importe, 0));
    if (prestamos.aproximado || porLlegar.aproximado) aproximado = true;
  }
  return { flujo, aproximado, estima: estimaciones(l, alcance, p.movimientos, p.historia) };
}

/** Qué se estimó de cada lado, para decir de dónde sale. Con plan, los dos salen de él. */
function estimaciones(l: Leido, alcance: Alcance, movimientos: readonly Movimiento[], historia: readonly Movimiento[]): { plan: boolean; ingresos: boolean; gastos: boolean } {
  if (!alcance.conFiltros && l.plan.sync_id !== "") return { plan: true, ingresos: true, gastos: true };
  const primerMes = historia.reduce<Day | null>((a, m) => (a === null || m.mes < a ? m.mes : a), null);
  const mes = monthStart(l.hoy);
  const gastos = detectar(false, historia, primerMes, mes);
  return { plan: false, ingresos: detectar(true, movimientos, primerMes, mes).fijos.length > 0, gastos: gastos.variable > 0 || gastos.fijos.length > 0 };
}

/** Un rango propio puede acabar dentro de cincuenta años: se proyectan dos. */
const TOPE_DE_DIAS = 731;

type Metrica = "saldo" | "ingresos" | "gastos";

function fuenteDe(m: Metrica, e: ReturnType<typeof estimaciones>): FuenteDeLaProyeccion {
  if (e.plan) return "plan";
  const [ritmo, fijos] = [m !== "ingresos" && e.gastos, m !== "gastos" && e.ingresos];
  return ritmo && fijos ? "ritmo_y_fijos" : ritmo ? "ritmo" : fijos ? "fijos" : "pagos";
}

/** El cálculo con los datos ya leídos. `q`: los filtros de la pantalla. */
export function calcularProyeccion(l: Leido, q: URLSearchParams, hasta: Day, conGruposEnEstadisticas = true): Proyeccion {
  const dias: Day[] = [];
  for (let d = addDays(l.hoy, 1); d <= hasta && dias.length < TOPE_DE_DIAS; d = addDays(d, 1)) dias.push(d);
  const meses: Day[] = [];
  for (let m = monthStart(l.hoy); m <= dias.at(-1)!; m = addMonths(m, 1)) meses.push(m);
  const { lookup } = l;

  const deLaCuenta = filtroDe(soloCuentas(q), lookup);
  const suma = sumaEnElSaldo({ saldo: l.conGrupos, estadisticas: true, registros: true }, q);
  const delSaldo = new Set([...lookup.accounts.values()].filter((a) => sumsInBalance(a) && suma(a) && deLaCuenta({ account_ref: a.sync_id } as TxRow)).map((a) => a.sync_id));
  const conCuentas = q.has("cuenta") || q.has("no_cuenta");
  const comoTx = (p: PagoRow) => {
    const sub = lookup.subcategories.get(id(p.subcategory_ref) ?? "");
    return { account_ref: id(p.account_ref), category_ref: sub?.category_ref ?? null, subcategory_ref: sub?.sync_id ?? null, tag_refs: [] as string[] } as unknown as TxRow;
  };
  const saldo = porDia(
    l,
    {
      meses,
      conFiltros: conCuentas,
      cuentan: (tx) => tx.account_ref !== null && delSaldo.has(tx.account_ref),
      // Un pago sin cuenta, o de una que no suma, no mueve este saldo: la regla del Flujo de caja y del Panel del iPhone.
      pago: (p) => delSaldo.has(id(p.account_ref) ?? ""),
    },
    dias,
    delSaldo,
  );

  // Un pago no lleva etiquetas ni necesidad: lo acotan la cuenta y la categoría, como en la app.
  const deUnPago = new URLSearchParams([...q].filter(([k]) => /^(no_)?(cuenta|categoria)$/.test(k)));
  const [pasa, pasaElPago] = [filtroDe(q, lookup), filtroDe(deUnPago, lookup)];
  const visibles = new Set(onScreen(l.txs, lookup).filter((tx) => pasa(tx) && (conGruposEnEstadisticas || !tx.split_expense_id)));
  const flujo = porDia(
    l,
    { meses, conFiltros: [...q.keys()].some((k) => /^((no_)?(cuenta|categoria|etiqueta|necesidad|divisa)|tipo|monto|nota)$/.test(k)), cuentan: (tx) => visibles.has(tx), pago: (p) => pasaElPago(comoTx(p)) },
    dias,
    null,
  );

  const linea = (m: Metrica, de: ReturnType<typeof porDia>, v: (d: DelDia) => number): LineaProyectada => {
    let total = 0;
    return { mas: dias.map((d) => round2((total += v(de.flujo.get(d)!)))), aproximado: de.aproximado, fuente: fuenteDe(m, de.estima) };
  };
  return {
    divisa: l.divisa,
    dias,
    hay_plan: l.plan.sync_id !== "",
    saldo: linea("saldo", saldo, (d) => d.entra - d.sale),
    ingresos: linea("ingresos", flujo, (d) => d.entra),
    gastos: linea("gastos", flujo, (d) => d.sale),
  };
}

/** `null`: el período ya cerró. Si la web no puede leer el plan, proyecta sin él. */
export async function proyeccion(ctx: ToolContext, q: URLSearchParams, prestamos?: LectorDePrestamos): Promise<Proyeccion | null> {
  const periodo = leerPeriodo(q.get("periodo") || "mes");
  if (!periodo) throw new InvalidInputError("periodo no es válido");
  const hasta = finDeLaProyeccion(periodo, await calendarioDe(ctx));
  if (!hasta) return null;
  const [r, compartido] = await Promise.all([leerFlujo(ctx, { sinPlan: true, aunqueNoSeLea: true, prestamos }), compartidoDe(ctx.reader)]);
  return "vacio" in r ? null : calcularProyeccion(r.leido, q, hasta, compartido.estadisticas);
}
