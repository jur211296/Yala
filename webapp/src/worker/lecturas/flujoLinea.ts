/**
 * El detalle de una línea del Flujo de caja en un mes (`CashFlowCellDetailSheet` del iPhone), solo para consultar: cuánto
 * lleva, cómo sale su límite, los pagos que suma, su moneda, cómo cierra, sus últimos seis meses y sus registros.
 *
 * `GET /api/flujo-de-caja/linea?linea=<id>&mes=AAAA-MM`. Sale del mismo cálculo que la pantalla (`preparar`), así que la cifra de
 * la fila y la del detalle son la misma. Los registros son los que el motor le da a ESTA línea: la lista suma lo que dice.
 */
import { addMonths, dayInZone, InvalidInputError, monthStart, type Day } from "../../../../shared-core/src/logic/dates";
import { num, round2, type TxRow } from "../../../../shared-core/src/logic/types";
import { NOT_DELETED } from "../../../../shared-core/src/data";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import { caraDeLinea, cierreDe, id, leerFlujo, limites, preparar, type Desglose, type Importe, type Leido, type PagoRow, type Preparado, type Tasa } from "./flujo";
import { metodoDe, type Metodo, type Movimiento } from "./flujoCalculo";
import type { Prediccion, SinHistoria } from "./flujoPrediccion";

export interface MesDeHistoria {
  mes: Day;
  real: number;
  limite: number;
  /** Quedó fuera del límite de este mes por aislado. */
  aislado: boolean;
}

export interface RegistroDeLinea {
  id: string;
  dia: Day;
  /** La nota; sin ella, su subcategoría o su categoría. `null`: no tiene nada. */
  nombre: string | null;
  cuenta: string | null;
  /** Lo que suma a la línea, en la divisa del plan: una devolución resta. */
  importe: number;
  /** Fechado después de hoy: todavía no cuenta como real. */
  programado: boolean;
}

export interface PagoDeLinea {
  id: string;
  /** `null`: el pago ya no está. */
  nombre: string | null;
  /** Lo de cada vez, en su moneda. */
  importe: number;
  divisa: string;
  /** Cuántas veces cae en el mes. */
  veces: number;
  /** Lo que suma este mes, en la divisa del plan. */
  convertido: number;
  aproximado: boolean;
  estado: "suma" | "pausado" | "terminado" | "no_cae" | "no_esta";
  /** El día en que terminó. */
  fin: Day | null;
  proximo: Day | null;
  frecuencia: string;
  cada: number;
  variable: boolean;
}

/** Cuánto valió la moneda del límite en un mes. */
export interface TasaDelMes {
  factor: number;
  aproximada: boolean;
  estado: Tasa["estado"];
}

export interface Conversion {
  /** Lo de este mes, en su moneda. */
  original: Importe;
  tasa: TasaDelMes;
  /** Tres meses cerrados, el de hoy y los dos que vienen. */
  meses: (TasaDelMes & { mes: Day; convertido: number })[];
}

export interface DetalleDeLinea {
  id: string;
  mes: Day;
  tipo: "real" | "hoy" | "estimado";
  divisa: string;
  hoy: Day;
  nombre: string;
  /** La categoría de una línea por subcategoría. */
  categoria: string | null;
  icono: string | null;
  color: string | null;
  ingreso: boolean;
  limite: number;
  limite_aproximado: boolean;
  real: number;
  /** Lo ya programado: lo fechado después de hoy y los pagos que faltan. */
  programado: number;
  falta: number;
  /** Lo que se pasó del límite, en un gasto del mes en curso o en uno cerrado. */
  exceso: number | null;
  /** Se pasó solo por el tipo de cambio: en la moneda del límite, lo pagado no pasa del original. */
  por_cambio: { pagado: Importe; justo: boolean } | null;
  /** Lo anotado en su categoría sin subcategoría: cuenta en el mes, no en esta línea. */
  en_la_categoria: number | null;
  como: {
    metodo: Metodo;
    /** El límite se escribió a mano para este mes. */
    ajuste: boolean;
    /** El límite se cambió desde este mes en adelante. */
    desde: Day | null;
    /** En los métodos que miran la historia: los meses que cuentan y los que se dejaron fuera. */
    usados: Day[] | null;
    aislados: Day[];
  };
  cierre: { pagos: number } | Prediccion | SinHistoria | null;
  pagos: PagoDeLinea[];
  extra: number | null;
  conversion: Conversion | null;
  historia: MesDeHistoria[];
  registros: RegistroDeLinea[];
  /** El filtro de Registros que los enseña: su subcategoría o su categoría. `null`: no tiene. */
  filtro: string | null;
}

const FRECUENCIAS: Record<string, string> = { daily: "diaria", weekly: "semanal", monthly: "mensual", yearly: "anual" };

export async function lineaDelFlujo(ctx: ToolContext, q: URLSearchParams): Promise<DetalleDeLinea> {
  const mes = q.get("mes") ?? "";
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(mes)) throw new InvalidInputError("mes no es válido");
  const r = await leerFlujo(ctx);
  const detalle = "vacio" in r ? null : detalleDeLinea(r.leido, id(q.get("linea")) ?? "", `${mes}-01`);
  if (!detalle) throw new InvalidInputError("la línea o el mes no están en el plan");
  return { ...detalle, pagos: await conVariables(ctx, detalle.pagos) };
}

/** Cuáles cambian de monto cada vez. Es un adorno: si la nube no deja leer esa columna, salen sin la marca. */
async function conVariables(ctx: ToolContext, pagos: PagoDeLinea[]): Promise<PagoDeLinea[]> {
  if (!pagos.length) return pagos;
  const variables = await ctx.reader
    .all<{ sync_id: string }>("scheduled_payments", [["select", "sync_id"], NOT_DELETED, ["is_variable_amount", "is.true"], ["order", "sync_id.asc"]])
    .then(
      (r) => new Set(r.rows.map((x) => x.sync_id.toLowerCase())),
      () => new Set<string>(),
    );
  return pagos.map((p) => ({ ...p, variable: variables.has(p.id) }));
}

const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);

export function detalleDeLinea(l: Leido, linea: string, mes: Day): DetalleDeLinea | null {
  const p = preparar(l);
  const i = p.lineas.findIndex((x) => x.id === linea);
  const calculado = p.calculado.find((m) => m.mes === mes);
  if (i < 0 || !calculado) return null;
  const { hoy, divisa, lookup } = l;
  const mesDeHoy = monthStart(hoy);
  const tipo = mes < mesDeHoy ? "real" : mes === mesDeHoy ? "hoy" : "estimado";
  const [x, fila] = [p.lineas[i]!, p.filas[i]!];
  const lado = x.esIngreso ? calculado.ingresos : calculado.gastos;
  const suya = lado.lineas.get(linea)!;
  const planeado = p.planeado.de(linea, mes);
  const { desglose, estimacion } = planeado;
  const movs = p.porLinea.get(linea) ?? [];
  const delMes = movs.filter((m) => m.mes === mes);

  const llevado = suya.real + suya.fechado;
  const seExcede = tipo === "real" ? suya.real - suya.limite >= 0.005 : tipo === "hoy" && llevado > 0 && llevado - suya.limite >= 0.005;
  const exceso = !x.esIngreso && seExcede ? (tipo === "real" ? suya.real : llevado) - suya.limite : null;
  const grupo = x.subcategoria ? lado.grupos.find((g) => g.lineas.includes(linea)) : undefined;
  const enLaCategoria = grupo ? grupo.sinSub.real + grupo.sinSub.fechado + grupo.sinSub.pendiente : 0;

  return {
    id: `l:${linea}`,
    mes,
    tipo,
    divisa,
    hoy,
    nombre: x.nombre,
    categoria: x.subcategoria && x.categoria ? (lookup.categories.get(x.categoria)?.name?.trim() ?? null) : null,
    ...caraDeLinea(x, lookup),
    ingreso: x.esIngreso,
    limite: round2(suya.limite),
    limite_aproximado: planeado.aproximado,
    real: round2(suya.real),
    programado: round2(suya.fechado + suya.pendiente),
    falta: round2(suya.falta),
    exceso: exceso === null ? null : round2(exceso),
    por_cambio: exceso === null || !desglose?.original ? null : porCambio(desglose.original, delMes, p),
    en_la_categoria: Math.abs(enLaCategoria) >= 0.005 ? round2(enLaCategoria) : null,
    como: { metodo: metodoDe(fila.estimation_method), ajuste: planeado.ajuste, desde: planeado.desde, usados: estimacion && estimacion.usados, aislados: estimacion?.aislados ?? [] },
    cierre: tipo === "hoy" && !x.esIngreso ? redondear(cierreDe(p, fila, suya, hoy)) : null,
    pagos: (desglose?.pagos ?? []).map((d) => pagoDe(d, l.tz)),
    extra: desglose?.extra ?? null,
    conversion: desglose && conversionDe(l, p, i, desglose),
    historia: historiaDe(l, p, i, mes < mesDeHoy ? mes : mesDeHoy, movs, estimacion?.aislados ?? []),
    registros: registrosDe(delMes, l, p),
    filtro: x.subcategoria ?? x.categoria,
  };
}

function redondear(c: { pagos: number } | Prediccion | SinHistoria): { pagos: number } | Prediccion | SinHistoria {
  if ("pagos" in c) return { pagos: round2(c.pagos) };
  if (!("cierre" in c)) return c;
  return { ...c, gastado: round2(c.gastado), cierre: round2(c.cierre), minimo: round2(c.minimo), maximo: round2(c.maximo), linea_recta: round2(c.linea_recta) };
}

/** Lo pagado en la moneda del límite, si todo lo del mes va en ella y no pasa del original (`excesoPorTipoDeCambio`). */
function porCambio(original: Importe, delMes: readonly Movimiento[], p: Preparado): DetalleDeLinea["por_cambio"] {
  const reales = delMes.filter((m) => !m.fechado).map((m) => ({ m, tx: p.registro.get(m)! }));
  if (!reales.length || reales.some(({ tx }) => tx.currency_code !== original.divisa)) return null;
  const pagado = suma(reales.map(({ m, tx }) => Math.sign(m.importe) * Math.abs(num(tx.amount) ?? 0)));
  if (pagado > original.importe + 0.005) return null;
  return { pagado: { importe: round2(pagado), divisa: original.divisa }, justo: Math.abs(pagado - original.importe) < 0.005 };
}

function pagoDe(d: Desglose["pagos"][number], tz: string): PagoDeLinea {
  const p: PagoRow | null = d.pago;
  return {
    id: d.id,
    nombre: p && (p.name?.trim() ?? ""),
    importe: d.importe,
    divisa: d.divisa,
    veces: d.veces,
    convertido: round2(d.convertido),
    aproximado: d.aproximado,
    estado: d.estado,
    fin: d.estado === "terminado" && p?.end_date ? dayInZone(p.end_date, tz) : null,
    proximo: p?.next_due_date ? dayInZone(p.next_due_date, tz) : null,
    frecuencia: p?.is_recurring === false ? "una_vez" : (FRECUENCIAS[p?.recurrence_type ?? "monthly"] ?? "mensual"),
    cada: p?.is_recurring === false ? 1 : Math.max(1, p?.recurrence_interval ?? 1),
    variable: false,
  };
}

/** «Cómo se convierte» (`FlujoComoSeConvierteSheet.datos`): solo con una moneda extranjera en el límite. */
function conversionDe(l: Leido, p: Preparado, i: number, delMes: Desglose): Conversion | null {
  const moneda = delMes.divisas.length === 1 ? delMes.divisas[0]! : null;
  if (!moneda || !delMes.tasa) return null;
  const enMoneda = (d: Desglose) => (d.pagos.length ? suma(d.pagos.filter((x) => x.estado === "suma" && x.divisa === moneda).map((x) => x.importe * x.veces)) : (d.original?.importe ?? 0));
  const meses: Conversion["meses"] = [];
  for (let k = -3; k <= 2; k++) {
    const mes = addMonths(monthStart(l.hoy), k);
    const d = p.planeado.desglose(p.filas[i]!, mes);
    if (!d) continue;
    const tasa = p.planeado.tasa(moneda, mes);
    meses.push({ mes, ...tasa, convertido: round2(enMoneda(d) * tasa.factor) });
  }
  return { original: { importe: enMoneda(delMes), divisa: moneda }, tasa: delMes.tasa, meses };
}

/** Lo real contra el límite en los seis meses que acaban en `ultimo`, aunque el plan enseñe menos. */
function historiaDe(l: Leido, p: Preparado, i: number, ultimo: Day, movs: readonly Movimiento[], aislados: readonly Day[]): MesDeHistoria[] {
  const meses = Array.from({ length: 6 }, (_, k) => addMonths(ultimo, k - 5));
  const linea = p.lineas[i]!.id;
  const { de } = limites(l, [p.filas[i]!], p.lineas, p.historia, meses);
  return meses.map((mes) => ({ mes, real: round2(suma(movs.filter((m) => m.mes === mes && !m.fechado).map((m) => m.importe))), limite: round2(de(linea, mes).monto), aislado: aislados.includes(mes) }));
}

function registrosDe(delMes: readonly Movimiento[], l: Leido, p: Preparado): RegistroDeLinea[] {
  const { lookup } = l;
  const nombre = (tx: TxRow) => tx.note?.trim() || lookup.subcategories.get(tx.subcategory_ref ?? "")?.name?.trim() || lookup.categories.get(tx.category_ref ?? "")?.name?.trim() || null;
  return delMes
    .map((m) => ({ m, tx: p.registro.get(m)! }))
    .sort((a, b) => (b.tx.date ?? "").localeCompare(a.tx.date ?? "") || (a.tx.sync_id < b.tx.sync_id ? -1 : 1))
    .map(({ m, tx }) => ({
      id: tx.sync_id,
      dia: p.diaDe.get(tx)!,
      nombre: nombre(tx),
      cuenta: lookup.accounts.get(tx.account_ref ?? "")?.name?.trim() ?? null,
      importe: round2(m.importe),
      programado: m.fechado,
    }));
}
