/**
 * Cuentas (lote 6 de la auditoría del 16-dic-2026): todas, también las archivadas, con lo que suma en «Tu saldo hoy» y en
 * «Tu dinero hoy»; y el detalle de una en un período.
 *
 * Los saldos son los de `computeBalances`, los mismos del Panel. Se porta lo que no está en el núcleo:
 * - Agrupar una tarjeta con sus líneas en otra divisa: `AccountCardLogic.cards`.
 * - Qué cuentas son dinero para usar: `PanelMoneyScopeLogic`.
 * - El detalle: `AccountDetailCalculator` y `AccountSpendingLogic`, con los casos de sus tests en `test/cuentas.test.ts`.
 *
 * Con el Panel filtrado, `cuentas` recibe `cuenta` y `no_cuenta` y el saldo y el dinero son los de esas cuentas
 * (`PanelBalanceScopeLogic`: solo ese filtro mueve la cifra). En «Solo gastos» recibe `gastado=<período>` y cada cuenta trae
 * lo gastado en él, en su divisa (`AccountSpendingLogic.spentByAccount`: lo mueve el período y ningún filtro). El detalle
 * lee la preferencia él mismo: con el modo, la línea es el gasto acumulado (`AccountDetailCalculator.dailySpending`), los
 * últimos registros son solo gastos y no hay estado de cuenta.
 *
 * El día de un movimiento es aquí el de su instante en la zona de la persona, no `local_day`: es el que decide el saldo
 * (`computeBalances`), y con otro el último punto de la línea no sería el saldo de la cuenta.
 *
 * El orden es el que la persona dio en la app (`accountsSortOrderNames`: nombres separados por «|»; las que no están, detrás y por
 * nombre). Cada cuenta trae además si es de sistema (las que Yala crea para tus grupos: solo para ver) y el diseño de su tarjeta
 * (`accountCardDesigns`, `disenoTarjeta.ts`). El detalle trae «Entradas y salidas» y con qué comparar: el período anterior hasta hoy
 * (`AccountAnalysisBuilder`).
 *
 * Dos diferencias a propósito con la app: «En qué se fue» trae todas las categorías y «Sin categoría», para que sumen lo
 * gastado; y en un rango que pasa de hoy nada cuenta lo fechado después, tampoco las listas.
 */
import { COLUMNS, NOT_DELETED, type YalaReader } from "../../../../shared-core/src/data";
import { lineNode, resolveLines } from "../../../../shared-core/src/logic/accountLines";
import { computeBalances, sumsInBalance, type BalanceTx } from "../../../../shared-core/src/logic/balances";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import { addDays, dayInZone, InvalidInputError, minDay, txDay, type Day } from "../../../../shared-core/src/logic/dates";
import { buildRateBook, convertOn, normalizeCode, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import { NO_GROUP_ADJUSTMENT, type GroupAdjustment } from "../../../../shared-core/src/logic/groups";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { isIncomeOf } from "../../../../shared-core/src/logic/summary";
import { num, round2, type AccountRow, type TxRow } from "../../../../shared-core/src/logic/types";
import {
  accountIcon,
  hexColor,
  loadGroupAdjustment,
  loadLookup,
  loadRates,
  loadTxInRange,
  resolvePreferredCurrency,
  sfSymbol,
  todayUtcKey,
  TOOL_CORES,
  type ToolContext,
} from "../../../../shared-core/src/toolCore";
import type { Movimiento } from "../../client/app/api";
import type { Trozo } from "../../client/app/estadisticas/tipos";
import { compartidoDe, sumaEnElSaldo } from "./compartido";
import { anteriorA } from "./estadisticas";
import { resumenDeCompras, terminos, type CompraLeida, type Terminos } from "./cuotasCalculo";
import { leerDisenos, type Diseno } from "./disenoTarjeta";
import { filtroDeCuentas } from "./panel";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Limites } from "./periodos";
import { calendarioDe, calendarioParaLaPagina, conAdelantadas } from "./registros";
import { soloGastosDe } from "./soloGastos";
import { cicloDe, estadoDeCuenta, estadoDelPago, usoDeLinea, type Tarjeta } from "./tarjeta";
import { serie, type Agrupacion, type Tramo } from "./tendencias";
import { conMarcas } from "./uniones";

/** El tipo de una tarjeta de crédito, como lo guarda la app (`AccountType.creditCard`). */
const TARJETA = "Tarjeta de crédito";

// ─── Lo que ve la página ───────────────────────────────────────────────────────────────────────────────────────

export interface CuentaVista {
  id: string;
  nombre: string;
  tipo: string | null;
  divisa: string;
  saldo: number;
  icono: string;
  color: string | null;
  archivada: boolean;
  /** La crea Yala para tus grupos: solo para ver. */
  sistema: boolean;
  /** Por qué no suma en «Tu saldo hoy», o `null` si suma. */
  fuera: "archivada" | "excluida" | null;
  /** Su saldo en la divisa principal, con la cuenta de «Tu saldo hoy». `null`: Yala no reconoce su divisa. */
  en_principal: number | null;
  /** Suma en «Tu dinero hoy». */
  dinero: boolean;
  /** Lo gastado en el período pedido, en su divisa. Solo si se pidió. */
  gastado?: number;
}

/** Una cuenta, o una tarjeta con sus líneas en otra divisa. */
export interface GrupoDeCuentas extends CuentaVista {
  /** El diseño que eligió la persona para su tarjeta; `null`: el original. */
  diseno: Diseno | null;
  lineas: CuentaVista[];
  /** Lo de todas sus divisas en la principal. Solo con líneas. */
  total: number | null;
  /** Lo gastado con todas sus divisas, en la principal. Solo con líneas y si se pidió. */
  total_gastado?: number | null;
}

export interface Cuentas {
  divisa: string;
  /** Las activas en el orden de la persona y, detrás, las archivadas. */
  cuentas: GrupoDeCuentas[];
  /** La cabecera de la lista: cuántas activas tuyas hay (una tarjeta con varias divisas es una) y cuánto suman, sin las excluidas. */
  activas: { cuantas: number; importe: number; aproximado: boolean };
  saldo: { importe: number; aproximado: boolean };
  /** `null`: todo lo que suma es dinero para usar, y la cifra repetiría el saldo. */
  dinero: { importe: number; aproximado: boolean } | null;
  /** Las que entran en `saldo` y `dinero` según el filtro de cuentas; `null` sin filtro. */
  filtradas: string[] | null;
  /** El período de lo gastado (`escribirPeriodo`); `null` si no se pidió. */
  gastado_en: string | null;
  incompleto: boolean;
}

export interface PuntoDeSaldo {
  dia: Day;
  saldo: number;
}

/** «Entradas y salidas»: por día hasta un mes y por mes en adelante (`cashFlowGrouping`). En «Solo gastos», sin entradas. */
export interface FlujoDeCuenta {
  agrupacion: Agrupacion;
  tramos: Pick<Tramo, "desde" | "hasta" | "ingresos" | "gastos">[];
  neto: number;
}

/** Una divisa de la cuenta en el período. Todo en esa divisa. */
export interface MiembroDeCuenta {
  id: string;
  divisa: string;
  saldo: number;
  /** El saldo al cierre de cada día o, en «Solo gastos», lo gastado hasta ese día. Solo los días en que cambia de rumbo: entre dos puntos va en línea recta. */
  serie: PuntoDeSaldo[];
  /** Lo que había al empezar + `entro` − `salio` = lo que hay al terminar. */
  empezo: number;
  entro: number;
  salio: number;
  termino: number;
  gastado: number;
  categorias: Trozo[];
  mayores: Movimiento[];
  ultimos: Movimiento[];
  /** `null`: nada entró ni salió. Una transferencia o un ajuste no cuentan. */
  flujo: FlujoDeCuenta | null;
  /** El período anterior, hasta el día equivalente a hoy. `null` con «Todo el tiempo». */
  antes: { neto: number; gastado: number } | null;
}

export interface DetalleDeCuenta {
  /** `null`: no existe. En «Solo gastos» trae lo gastado en el período. */
  cuenta: GrupoDeCuentas | null;
  /** «Solo gastos» está encendido: no se enseña ningún saldo. */
  solo_gastos: boolean;
  divisa: string;
  calendario: Calendario;
  periodo: string;
  limites: Limites;
  /** La cuenta y, detrás, sus líneas. */
  miembros: MiembroDeCuenta[];
  /** `null`: no es una tarjeta de crédito, o «Solo gastos» está encendido. */
  tarjeta: Tarjeta | null;
  /** Lo que rinde. La tasa, en fracción. */
  ahorro: { trea: number | null; vence: Day | null } | null;
  incompleto: boolean;
}

// ─── Agrupar ───────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * Cada cuenta con sus líneas, en el orden en que vienen; las líneas, por divisa. Una línea solo va dentro de su tarjeta si las
 * dos están activas o las dos archivadas; si no, sale suelta.
 */
export function agrupar<T extends AccountRow>(cuentas: readonly T[]): { cuenta: T; lineas: T[] }[] {
  const roles = resolveLines(cuentas.map(lineNode));
  const clave = (id: string) => id.toLowerCase();
  const porId = new Map(cuentas.map((c) => [clave(c.sync_id), c]));
  const cabeza = (c: T): T => {
    const rol = roles.get(clave(c.sync_id));
    const suya = rol?.kind === "line" ? porId.get(rol.principalId) : undefined;
    return suya && (suya.is_archived === true) === (c.is_archived === true) ? suya : c;
  };
  return cuentas
    .filter((c) => cabeza(c) === c)
    .map((c) => ({
      cuenta: c,
      lineas: cuentas.filter((l) => l !== c && cabeza(l) === c).sort((a, b) => (a.currency_code ?? "").localeCompare(b.currency_code ?? "")),
    }));
}

/** Lo que la persona eligió por cuenta para «Tu dinero hoy»: «id:1,id:0». Lo que no se entiende, no cuenta. */
export function leerElegidas(guardado: string | null): Map<string, boolean> {
  const out = new Map<string, boolean>();
  for (const par of (guardado ?? "").split(",")) {
    const m = /^([0-9a-f-]{36}):([01])$/i.exec(par.trim());
    if (m) out.set(m[1]!.toLowerCase(), m[2] === "1");
  }
  return out;
}

/** Si una cuenta es dinero para usar: lo elegido o, si no, todas menos las tarjetas. Una línea sigue a su tarjeta. */
export function esDinero(cuenta: AccountRow, cuentas: readonly AccountRow[], elegidas: ReadonlyMap<string, boolean>): boolean {
  const de = cuenta.parent_account_id?.toLowerCase();
  const duena = (de && cuentas.find((c) => c.sync_id.toLowerCase() === de && !c.parent_account_id && c.is_archived !== true)) || cuenta;
  return elegidas.get(duena.sync_id.toLowerCase()) ?? duena.type !== TARJETA;
}

// ─── Los saldos ────────────────────────────────────────────────────────────────────────────────────────────────

interface Contexto {
  /** El lugar de cada nombre en el orden de la persona. */
  orden: ReadonlyMap<string, number>;
  disenos: ReadonlyMap<string, Diseno>;
  divisa: string;
  rates: RateBook;
  hoy: Day;
  hoyUtc: string;
  tz: string;
  elegidas: ReadonlyMap<string, boolean>;
}

function saldos(cuentas: AccountRow[], txs: BalanceTx[], c: Contexto) {
  return computeBalances(cuentas, txs, c.divisa, c.rates, { incluirArchivadas: true, todayUtc: c.hoyUtc, today: c.hoy, tz: c.tz });
}

const sumaSiempre = (c: AccountRow): AccountRow => ({ ...c, is_archived: false, exclude_from_statistics: false });

/** Las cuentas agrupadas, en el orden de la persona y con las archivadas detrás. `todas`: con las que se decide de quién es cada línea. */
function vistas(todas: AccountRow[], porCuenta: ReadonlyMap<string, BalanceTx[]>, c: Contexto, cuales: (id: string) => boolean = () => true, gastado: ReadonlyMap<string, number> | null = null): GrupoDeCuentas[] {
  const vista = (a: AccountRow): CuentaVista => {
    const txs = porCuenta.get(a.sync_id) ?? [];
    // Ella sola y contando: así lo que aporta sale de la misma cuenta que el total.
    const r = saldos([sumaSiempre(a)], txs, c);
    const suma = sumsInBalance(a);
    return {
      id: a.sync_id,
      nombre: a.name?.trim() ?? "",
      tipo: a.type,
      divisa: (a.currency_code ?? "USD").toUpperCase(),
      saldo: r.cuentas[0]!.saldo,
      icono: accountIcon(a),
      color: hexColor((a as { color_hex?: unknown }).color_hex),
      archivada: a.is_archived === true,
      sistema: a.is_system_account === true,
      fuera: suma ? null : a.is_archived === true ? "archivada" : "excluida",
      en_principal: r.total.sin_convertir.length > 0 ? null : r.total.importe,
      dinero: suma && esDinero(a, todas, c.elegidas),
      ...(gastado ? { gastado: round2(gastado.get(a.sync_id) ?? 0) } : {}),
    };
  };
  const lugar = (g: { nombre: string }) => c.orden.get(g.nombre) ?? c.orden.size;
  return agrupar(todas)
    .filter((g) => [g.cuenta, ...g.lineas].some((a) => cuales(a.sync_id)))
    .map(({ cuenta, lineas }) => {
      const v = { ...vista(cuenta), diseno: c.disenos.get(cuenta.sync_id.toLowerCase()) ?? null, lineas: lineas.map(vista) };
      const partes = [v, ...v.lineas].map((m) => m.en_principal);
      const sumar = (ps: (number | null)[]) => (lineas.length > 0 && ps.every((p) => p !== null) ? round2(ps.reduce((s: number, p) => s + p!, 0)) : null);
      if (!gastado) return { ...v, total: sumar(partes) };
      const gastos = [v, ...v.lineas].map((m) => convertOn(m.gastado ?? 0, m.divisa, c.divisa, c.hoyUtc, c.rates)?.value ?? null);
      return { ...v, total: sumar(partes), total_gastado: sumar(gastos) };
    })
    .sort((a, b) => Number(a.archivada) - Number(b.archivada) || lugar(a) - lugar(b) || a.nombre.localeCompare(b.nombre, "es") || a.id.localeCompare(b.id));
}

/** «Sueldo|Efectivo|Ahorros» → el lugar de cada nombre. Con uno repetido manda el primero, como en la app. */
export function leerOrden(guardado: string | null): Map<string, number> {
  const out = new Map<string, number>();
  for (const n of (guardado ?? "").split("|").map((x) => x.trim()).filter(Boolean)) if (!out.has(n)) out.set(n, out.size);
  return out;
}

const CLAVES = { dinero: "panelMoneyAccountOverrides", orden: "accountsSortOrderNames", disenos: "accountCardDesigns" } as const;

/** Lo que la persona eligió de sus cuentas en la app. Si no se puede leer, lo de fábrica: por nombre, lo de cada tipo y sin diseño. */
export async function eleccionesDe(reader: YalaReader): Promise<Pick<Contexto, "elegidas" | "orden" | "disenos">> {
  const filas = await reader
    .one<{ key: string; value: string | null }>("user_preferences", [["select", "key,value"], ["key", `in.(${Object.values(CLAVES).join(",")})`]], 3)
    .catch(() => []);
  const de = (k: string) => filas.find((f) => f.key === k)?.value ?? null;
  return { elegidas: leerElegidas(de(CLAVES.dinero)), orden: leerOrden(de(CLAVES.orden)), disenos: leerDisenos(de(CLAVES.disenos)) };
}

function agruparFilas<T extends { account_ref: string | null }>(filas: readonly T[]): Map<string, T[]> {
  const out = new Map<string, T[]>();
  for (const f of filas) {
    if (!f.account_ref) continue;
    const suyas = out.get(f.account_ref);
    if (suyas) suyas.push(f);
    else out.set(f.account_ref, [f]);
  }
  return out;
}

const POR_ID: [string, string] = ["order", "sync_id.asc"];

/**
 * «Mi parte» de los gastos con devoluciones, para las cifras de UNA cuenta: los gastos de grupo siguen enteros aquí
 * (`refundsOnly`). Solo cambia lo gastado; el saldo y lo que entró y salió leen el importe real.
 */
async function devolucionesDe(ctx: ToolContext, txs: TxRow[], lookup: Lookup): Promise<GroupAdjustment> {
  if (!txs.some((t) => t.refund_bag_id)) return NO_GROUP_ADJUSTMENT;
  return (await loadGroupAdjustment(ctx, txs, lookup, buildRateBook([]))).refundsOnly;
}

/** Lo gastado con cada cuenta en esos días, en la divisa de la cuenta. Una devolución resta. `AccountSpendingLogic`. */
async function gastadoPorCuenta(ctx: ToolContext, lim: Limites, tz: string): Promise<{ porCuenta: Map<string, number>; truncado: boolean }> {
  const [lookup, txs] = await Promise.all([loadLookup(ctx), loadTxInRange(ctx, lim.desde, lim.hasta, tz)]);
  const devoluciones = await devolucionesDe(ctx, txs.rows, lookup);
  const porCuenta = new Map<string, number>();
  for (const tx of txs.rows) {
    const dia = txDay(tx, tz);
    const importe = devoluciones.amount(tx);
    if (!tx.account_ref || importe === null || dia === null || dia < lim.desde || dia > lim.hasta) continue;
    if (tx.balance_adjustment_type || isIncomeOf(categoryOf(lookup, tx), tx)) continue;
    porCuenta.set(tx.account_ref, (porCuenta.get(tx.account_ref) ?? 0) - importe);
  }
  return { porCuenta, truncado: txs.truncated };
}

/** `GET /api/cuentas`, con `cuenta` y `no_cuenta` (el filtro del Panel) y `gastado=<período>` («Solo gastos»), si hacen falta. */
export async function cuentas(ctx: ToolContext, q: URLSearchParams = new URLSearchParams()): Promise<Cuentas> {
  const periodo = q.get("gastado") ? leerPeriodo(q.get("gastado")) : null;
  if (q.get("gastado") && !periodo) throw new InvalidInputError("gastado no es válido");
  const calP = calendarioDe(ctx);
  const [cal, gastado, filas, txs, rates, elecciones, compartido] = await Promise.all([
    calP,
    periodo ? calP.then((cal) => gastadoPorCuenta(ctx, limites(periodo, cal), cal.tz)) : null,
    ctx.reader.all<AccountRow>("accounts", [["select", COLUMNS.accountsLook], NOT_DELETED, POR_ID]),
    ctx.reader.all<BalanceTx>("tx_items", [["select", COLUMNS.txBalance], NOT_DELETED, ["account_ref", "not.is.null"], POR_ID]),
    loadRates(ctx, todayUtcKey(ctx)),
    eleccionesDe(ctx.reader),
    compartidoDe(ctx.reader),
  ]);
  const todas = filas.rows;
  const divisa = resolvePreferredCurrency(cal.prefs, todas.map((a) => a.currency_code)).code;
  const c: Contexto = { divisa, rates, hoy: cal.hoy, hoyUtc: todayUtcKey(ctx), tz: cal.tz, ...elecciones };
  const total = ({ total: t }: ReturnType<typeof saldos>) => ({ importe: t.importe, aproximado: t.aproximado });
  const vale = filtroDeCuentas(q, todas);
  const conFiltro = !!q.get("cuenta") || !!q.get("no_cuenta");
  const suma = sumaEnElSaldo(compartido, q);
  const suman = todas.filter((a) => sumsInBalance(a) && suma(a) && vale(a.sync_id));
  const usables = suman.filter((a) => esDinero(a, todas, c.elegidas));
  const agrupadas = vistas(todas, agruparFilas(txs.rows), c, undefined, gastado?.porCuenta ?? null);
  return {
    divisa,
    cuentas: agrupadas,
    activas: {
      cuantas: agrupadas.filter((g) => !g.archivada && !g.sistema).length,
      ...total(saldos(todas.filter((a) => sumsInBalance(a) && a.is_archived !== true && a.is_system_account !== true), txs.rows, c)),
    },
    saldo: total(saldos(suman, txs.rows, c)),
    dinero: usables.length === suman.length ? null : total(saldos(usables, txs.rows, c)),
    filtradas: conFiltro ? todas.filter((a) => vale(a.sync_id)).map((a) => a.sync_id) : null,
    gastado_en: periodo && escribirPeriodo(periodo),
    incompleto: txs.truncated || gastado?.truncado === true,
  };
}

// ─── El detalle de una divisa (`AccountDetailCalculator`) ──────────────────────────────────────────────────────

export interface Apunte {
  id: string;
  /** `null`: sin fecha que leer. Está en el saldo desde siempre. */
  dia: Day | null;
  /** El instante, para ordenar los del mismo día. */
  orden: string;
  /** En la divisa de la cuenta, como lo suma su saldo. */
  importe: number;
  /** Lo que cuenta en lo gastado, si no es su importe: «mi parte» de un gasto con devoluciones, y 0 en una devolución enlazada. */
  parte?: number;
  /** Cuánto de `parte` salió de una tasa dudosa (`approximateNativeMagnitude`). */
  aprox?: number;
  /** Una devolución unida a su gasto: ya restó en él, así que no es otro movimiento de la categoría. */
  enlazada?: boolean;
  ajuste: string | null;
  /** Ingreso o gasto: la categoría manda y, sin ella, el signo. */
  ingreso: boolean;
  categoria: string | null;
}

/** El saldo inicial no es dinero que entre: es el punto de partida. */
const INICIAL = "initial_balance";
const AJUSTES = [INICIAL, "adjustment"];
const MAYORES = 3;
const ULTIMOS = 5;

const suma = (vs: readonly Apunte[]) => vs.reduce((s, a) => s + a.importe, 0);

/**
 * El saldo al cierre de cada día del período, hasta hoy. Empieza el día del primer movimiento si es posterior: antes la cuenta
 * no existía, y con «Todo el tiempo» saldría una línea plana en cero.
 */
export function saldoPorDia(apuntes: readonly Apunte[], { desde, hasta }: Limites, hoy: Day): PuntoDeSaldo[] {
  const conDia = apuntes.filter((a): a is Apunte & { dia: Day } => a.dia !== null).sort((a, b) => (a.dia < b.dia ? -1 : a.dia > b.dia ? 1 : 0));
  const sinDia = apuntes.filter((a) => a.dia === null);
  const primero = sinDia.length > 0 ? undefined : conDia[0]?.dia;
  const ultimo = minDay(hasta, hoy);
  const out: PuntoDeSaldo[] = [];
  let saldo = suma(sinDia);
  let i = 0;
  for (let dia = primero && primero > desde ? primero : desde; dia <= ultimo; dia = addDays(dia, 1)) {
    for (; i < conDia.length && conDia[i]!.dia <= dia; i++) saldo += conDia[i]!.importe;
    out.push({ dia, saldo: round2(saldo) });
  }
  return out;
}

/** Sin los días en que el saldo no cambia ni ayer ni mañana: la línea es la misma y «Todo el tiempo» no manda 3.650 días. */
export function soloCambios(serie: readonly PuntoDeSaldo[]): PuntoDeSaldo[] {
  return serie.filter((p, i) => serie[i - 1]?.saldo !== p.saldo || serie[i + 1]?.saldo !== p.saldo);
}

/** Lo que aporta a lo gastado, o `null` si no es gasto (un ingreso, una transferencia, un ajuste). Una devolución resta. */
const gasto = (a: Apunte): number | null => (a.ajuste === null && !a.ingreso ? 0 - (a.parte ?? a.importe) : null);

/** Lo gastado hasta cada día del período; sin gastos, nada. La línea del detalle en «Solo gastos» (`AccountDetailCalculator.dailySpending`). */
export function gastoPorDia(apuntes: readonly Apunte[], lim: Limites, hoy: Day): PuntoDeSaldo[] {
  const gastos = apuntes.flatMap((a) => {
    const v = gasto(a);
    return v === null || a.dia === null || a.dia < lim.desde || a.dia > minDay(lim.hasta, hoy) ? [] : [{ ...a, importe: v }];
  });
  return gastos.length > 0 ? saldoPorDia(gastos, lim, hoy) : [];
}

const masReciente = (a: Apunte, b: Apunte) => (a.orden < b.orden ? 1 : a.orden > b.orden ? -1 : a.id < b.id ? 1 : -1);

/** `soloGastos`: los últimos registros, sin ingresos, transferencias ni ajustes. */
export function resumenDeApuntes(apuntes: readonly Apunte[], { desde, hasta }: Limites, hoy: Day, soloGastos = false) {
  const fin = minDay(hasta, hoy);
  const dentro = apuntes.filter((a) => a.dia !== null && a.dia >= desde && a.dia <= fin);
  const flujos = dentro.filter((a) => a.ajuste !== INICIAL);
  const empezo = suma(apuntes.filter((a) => a.dia === null || a.dia < desde)) + suma(dentro.filter((a) => a.ajuste === INICIAL));
  const entro = suma(flujos.filter((a) => a.importe > 0));
  const salio = 0 - suma(flujos.filter((a) => a.importe < 0));
  const gastos = dentro.flatMap((a) => {
    const v = gasto(a);
    return v === null ? [] : [{ a, v }];
  });
  const categorias = new Map<string | null, { importe: number; movimientos: number; aprox: number }>();
  for (const { a, v } of gastos) {
    const c = categorias.get(a.categoria) ?? { importe: 0, movimientos: 0, aprox: 0 };
    categorias.set(a.categoria, { importe: c.importe + v, movimientos: c.movimientos + (a.enlazada ? 0 : 1), aprox: c.aprox + (a.aprox ?? 0) });
  }
  return {
    empezo: round2(empezo),
    entro: round2(entro),
    salio: round2(salio),
    termino: round2(empezo + entro - salio),
    gastado: round2(gastos.reduce((s, g) => s + g.v, 0)),
    categorias,
    mayores: gastos
      .filter((g) => g.v > 0)
      .sort((x, y) => y.v - x.v || masReciente(x.a, y.a))
      .slice(0, MAYORES)
      .map((g) => g.a.id),
    ultimos: flujos.filter((a) => !soloGastos || gasto(a) !== null).sort(masReciente).slice(0, ULTIMOS).map((a) => a.id),
  };
}

function trozos(categorias: ReturnType<typeof resumenDeApuntes>["categorias"], lookup: Lookup): Trozo[] {
  const lista = [...categorias].filter(([, c]) => round2(c.importe) !== 0);
  const total = lista.reduce((s, [, c]) => s + Math.max(0, c.importe), 0);
  return lista
    .map(([id, c]): Trozo => {
      const cat = id ? (lookup.categories.get(id) as ({ name: string | null; icon_name?: unknown; color_hex?: unknown } | undefined)) : undefined;
      const nombre = cat ? (cat.name ?? "") : null;
      return {
        id, nombre, categoria: nombre, categoria_id: id, importe: round2(c.importe), porcentaje: total > 0 ? round2((Math.max(0, c.importe) / total) * 100) : 0,
        movimientos: c.movimientos, aproximado: marksApproximate(c.aprox, c.importe), anterior: null, variacion: null, icono: sfSymbol(cat?.icon_name), color: hexColor(cat?.color_hex),
      };
    })
    .sort((a, b) => Math.abs(b.importe) - Math.abs(a.importe) || (a.nombre ?? "").localeCompare(b.nombre ?? "", "es"));
}

/** Lo que entró y salió por día o por mes. `lim` puede llegar más allá de hoy: lo de después no cuenta. */
export function flujoDeApuntes(apuntes: readonly Apunte[], agrupacion: Agrupacion, lim: Limites, hoy: Day, primerDia: 1 | 2, soloGastos = false) {
  const puntos = apuntes.flatMap((a) => (a.ajuste === null && a.dia !== null && a.dia <= hoy && !(soloGastos && a.ingreso) ? [{ dia: a.dia, ingreso: a.ingreso, valor: gasto(a) ?? a.importe, aprox: a.aprox ?? 0 }] : []));
  return serie(puntos, agrupacion, { desde: lim.desde, hasta: minDay(lim.hasta, hoy) }, primerDia);
}

const POR_MES: readonly string[] = ["anio", "anio_pasado", "todo", "rango"];

// ─── La lectura del detalle ────────────────────────────────────────────────────────────────────────────────────

/** El importe en la divisa de la cuenta, con la regla de `computeBalances`. */
function enSuDivisa(tx: BalanceTx, divisa: string | null, rates: RateBook): number {
  const v = num(tx.amount) ?? 0;
  const de = normalizeCode(tx.currency_code ?? "USD");
  const a = normalizeCode(divisa);
  const dia = tx.date ? utcDateKey(tx.date) : null;
  return (de && a && de !== a && dia && convertOn(v, de, a, dia, rates)?.value) || v;
}

const buscarMovimientos = TOOL_CORES.find((t) => t.name === "buscar_movimientos")!;

/** Las filas como las de Registros, hechas por `buscar_movimientos` con las que ya se leyeron. */
async function comoRegistros(ctx: ToolContext, filas: TxRow[], lookup: Lookup): Promise<Map<string, Movimiento>> {
  if (filas.length === 0) return new Map();
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.one = (async () => filas) as YalaReader["one"];
  const r = (await buscarMovimientos.run({ ...ctx, reader }, { limite: filas.length })) as { movimientos: Movimiento[] };
  return new Map((await conMarcas(ctx, r.movimientos, filas, lookup)).map((m) => [m.id, m]));
}

/** El lector, sin pedir dos veces lo mismo: las listas de categorías las usan el detalle y sus filas. */
function sinRepetir(ctx: ToolContext): ToolContext {
  const leidas = new Map<string, Promise<unknown>>();
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.all = ((...args: Parameters<YalaReader["all"]>) => {
    const clave = JSON.stringify(args);
    const p = leidas.get(clave) ?? ctx.reader.all(...args);
    leidas.set(clave, p);
    return p;
  }) as YalaReader["all"];
  return { ...ctx, reader };
}

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
const enLista = (ids: readonly string[]) => `in.(${ids.join(",")})`;

interface CuotasRow {
  sync_id: string;
  installment_count: number | null;
  installment_annual_rate: number | string | null;
  installment_first_due_date: string | null;
  /** web8_02: cuántas de las últimas se adelantaron. Falta mientras la nube no tenga la columna. */
  installment_prepaid_count?: number | null;
}

export async function detalleDeCuenta(original: ToolContext, q: URLSearchParams): Promise<DetalleDeCuenta> {
  const ctx = sinRepetir(original);
  const { reader } = ctx;
  const id = (q.get("id") ?? "").toLowerCase();
  if (!UUID.test(id)) throw new InvalidInputError("id no es válido");
  const periodo = leerPeriodo(q.get("periodo") || "mes");
  if (!periodo) throw new InvalidInputError("periodo no es válido");

  const [cal, lookup, rates, soloGastos, elecciones] = await Promise.all([calendarioDe(ctx), loadLookup(ctx), loadRates(ctx, todayUtcKey(ctx)), soloGastosDe(reader), eleccionesDe(reader)]);
  const { hoy, tz } = cal;
  const lim = limites(periodo, cal);
  const todas = [...lookup.accounts.values()];
  const divisa = resolvePreferredCurrency(cal.prefs, todas.map((a) => a.currency_code)).code;
  const base = { divisa, solo_gastos: soloGastos, calendario: calendarioParaLaPagina(cal), periodo: escribirPeriodo(periodo), limites: lim };
  const grupo = agrupar(todas).find((g) => [g.cuenta, ...g.lineas].some((a) => a.sync_id === id));
  if (!grupo) return { ...base, cuenta: null, miembros: [], tarjeta: null, ahorro: null, incompleto: false };

  const suyas = [grupo.cuenta, ...grupo.lineas];
  const ids = suyas.map((a) => a.sync_id);
  const esTarjeta = !soloGastos && grupo.cuenta.type === TARJETA && grupo.cuenta.is_system_account !== true;
  // Cada una de estas columnas llegó en su migración: si falta una, lo demás sale.
  const suya = <T>(columnas: string) => reader.one<T>("accounts", [["select", columnas], NOT_DELETED, ["sync_id", `eq.${grupo.cuenta.sync_id}`]], 1).then((r) => r[0] ?? null);
  const leerCuotas = (extra: string) =>
    reader.all<CuotasRow>("tx_items", [["select", `sync_id,installment_count,installment_annual_rate,installment_first_due_date${extra}`], NOT_DELETED, ["account_ref", enLista(ids)], ["installment_count", "not.is.null"], POR_ID]);
  const [txs, ahorro, dias, limite, cuotas, ajustes] = await Promise.all([
    reader.all<TxRow>("tx_items", [["select", COLUMNS.tx], NOT_DELETED, ["account_ref", enLista(ids)], ["order", "date.desc,sync_id.desc"]]),
    suya<{ annual_yield_rate: number | string | null; term_deposit_maturity: string | null }>("annual_yield_rate,term_deposit_maturity").catch(() => null),
    esTarjeta ? suya<{ credit_card_statement_day: number | null; credit_card_payment_day: number | null }>("credit_card_statement_day,credit_card_payment_day").catch(() => "fallo" as const) : null,
    esTarjeta ? suya<{ credit_limit: number | string | null }>("credit_limit").then((r) => num(r?.credit_limit), () => null) : null,
    esTarjeta
      ? conAdelantadas(leerCuotas).catch(() => "fallo" as const)
      : null,
    // Cuándo se apuntó el saldo inicial: decide si ya venía en el último corte (`entraEnElCorte`).
    esTarjeta
      ? reader.all<{ sync_id: string; created_at: string | null }>("tx_items", [["select", "sync_id,created_at"], NOT_DELETED, ["account_ref", enLista(ids)], ["balance_adjustment_type", enLista(AJUSTES)], POR_ID]).catch(() => "fallo" as const)
      : null,
  ]);

  const porCuenta = agruparFilas(txs.rows);
  const devoluciones = await devolucionesDe(ctx, txs.rows, lookup);
  const c: Contexto = { divisa, rates, hoy, hoyUtc: todayUtcKey(ctx), tz, ...elecciones };
  const diaDe = (tx: TxRow): Day | null => (tx.date && Number.isFinite(Date.parse(tx.date)) ? dayInZone(tx.date, tz) : txDay(tx, tz));
  const apuntesDe = (a: AccountRow) =>
    (porCuenta.get(a.sync_id) ?? []).map((tx): Apunte => {
      const cat = categoryOf(lookup, tx);
      return {
        id: tx.sync_id, dia: diaDe(tx), orden: tx.date ?? "", importe: enSuDivisa(tx, a.currency_code, rates),
        ...(devoluciones.isAdjusted(tx) ? { parte: enSuDivisa({ ...tx, amount: devoluciones.amount(tx) }, a.currency_code, rates), aprox: enSuDivisa({ ...tx, amount: devoluciones.approximateNativeMagnitude(tx) }, a.currency_code, rates), enlazada: devoluciones.isLinkedRefund(tx) } : {}),
        ajuste: tx.balance_adjustment_type ?? (tx.transfer_pair_id ? "transfer" : null), ingreso: isIncomeOf(cat, tx), categoria: cat?.sync_id ?? null,
      };
    });
  const agrupacion: Agrupacion = POR_MES.includes(periodo.tipo) ? "mes" : "dia";
  const anterior = anteriorA(periodo, cal);
  const resumenes = suyas.map((a) => {
    const apuntes = apuntesDe(a);
    // «Todo el tiempo» empieza en su primer registro, no hace diez años.
    const primero = apuntes.reduce<Day | null>((m, x) => (x.dia !== null && x.dia >= lim.desde && (m === null || x.dia < m) ? x.dia : m), null);
    const f = flujoDeApuntes(apuntes, agrupacion, periodo.tipo === "todo" && primero ? { ...lim, desde: primero } : lim, hoy, cal.primerDia, soloGastos);
    const flujo: FlujoDeCuenta | null = f.ingresos === 0 && f.gastos === 0 ? null : { agrupacion, neto: f.neto, tramos: f.tramos.map((x) => ({ desde: x.desde, hasta: x.hasta, ingresos: x.ingresos, gastos: x.gastos })) };
    const de = anterior && flujoDeApuntes(apuntes, agrupacion, anterior, hoy, cal.primerDia, soloGastos);
    return { apuntes, r: { ...resumenDeApuntes(apuntes, lim, hoy, soloGastos), flujo, antes: de && { neto: de.neto, gastado: de.gastos } } };
  });
  const gastado = soloGastos ? new Map(suyas.map((a, i) => [a.sync_id, resumenes[i]!.r.gastado])) : null;
  const cuenta = vistas(todas, porCuenta, c, (x) => x === grupo.cuenta.sync_id, gastado)[0]!;
  const partes = resumenes.map((x, i) => ({ ...x, vista: i === 0 ? cuenta : cuenta.lineas[i - 1]! }));

  const enListas = new Set(partes.flatMap(({ r }) => [...r.mayores, ...r.ultimos]));
  const filas = await comoRegistros(ctx, txs.rows.filter((t) => enListas.has(t.sync_id)), lookup);
  const enFilas = (xs: string[]) => xs.map((x) => filas.get(x)).filter((m) => m !== undefined);

  const trea = num(ahorro?.annual_yield_rate);
  const vence = ahorro?.term_deposit_maturity ? dayInZone(ahorro.term_deposit_maturity, tz) : null;
  return {
    ...base,
    cuenta,
    miembros: partes.map(({ vista, apuntes, r }) => ({
      ...r, id: vista.id, divisa: vista.divisa, saldo: vista.saldo, serie: soloCambios((soloGastos ? gastoPorDia : saldoPorDia)(apuntes, lim, hoy)),
      categorias: trozos(r.categorias, lookup), mayores: enFilas(r.mayores), ultimos: enFilas(r.ultimos),
    })),
    tarjeta: !esTarjeta ? null : dias === "fallo" || cuotas === "fallo" || !cuotas || ajustes === "fallo" || !ajustes ? { tipo: "fallo" } : tarjeta(),
    ahorro: (trea !== null && trea > 0) || vence ? { trea: trea !== null && trea > 0 ? trea : null, vence } : null,
    incompleto: txs.truncated,
  };

  function tarjeta(): Tarjeta {
    const { credit_card_statement_day: corte, credit_card_payment_day: pago } = (dias || {}) as { credit_card_statement_day?: number | null; credit_card_payment_day?: number | null };
    const ciclo = cicloDe(corte ?? null, pago ?? null, hoy);
    const deCuotas = new Map(
      (cuotas as { rows: CuotasRow[] }).rows.map((r) => [r.sync_id, r]),
    );
    const terminosDe = (a: Apunte): Terminos | null => {
      const r = deCuotas.get(a.id);
      return r ? terminos(a.importe, r.installment_count, num(r.installment_annual_rate), r.installment_first_due_date ? dayInZone(r.installment_first_due_date, tz) : null, r.installment_prepaid_count ?? null) : null;
    };
    // Con la última cotización guardada; la tabla fija de respaldo no es un tipo de cambio de verdad, y entonces no hay línea.
    const convertir = (v: number, de: string) => {
      const r = convertOn(v, de, cuenta.divisa, c.hoyUtc, rates);
      return r && r.quality !== "static" ? r.value : null;
    };
    const uso = usoDeLinea(partes.map(({ vista }) => ({ divisa: vista.divisa, importe: -vista.saldo })), limite, cuenta.divisa, convertir);
    if (!ciclo) return { tipo: "sin_fechas", uso };
    const creados = new Map((ajustes as { rows: { sync_id: string; created_at: string | null }[] }).rows.map((r) => [r.sync_id, r.created_at]));
    const lineas = partes.map(({ vista, apuntes }) => {
      // Lo pasado a cuotas puede apuntarse semanas después que el saldo del que sale: cuenta lo primero que se apuntó.
      const esInicial = (a: Apunte) => a.ajuste === INICIAL || (a.ajuste === "adjustment" && deCuotas.has(a.id));
      const primero = Math.min(...apuntes.filter(esInicial).map((a) => Date.parse(creados.get(a.id) ?? "")).filter(Number.isFinite));
      const apuntada = Number.isFinite(primero) ? dayInZone(new Date(primero).toISOString(), tz) : null;
      return {
        divisa: vista.divisa,
        ...estadoDeCuenta(
          apuntes.map((a) => ({ dia: a.dia, importe: a.importe, ajuste: AJUSTES.includes(a.ajuste ?? ""), cuotas: terminosDe(a), apuntada: esInicial(a) ? apuntada : null })),
          ciclo, hoy,
        ),
      };
    });
    const tx = new Map(txs.rows.map((t) => [t.sync_id, t]));
    const compras = partes.flatMap(({ vista, apuntes }) =>
      apuntes.flatMap((a): CompraLeida[] => {
        const t = terminosDe(a);
        const fila = tx.get(a.id)!;
        const nombre = (r: { name: string | null } | null | undefined) => r?.name?.trim() || null;
        return t
          ? [{
              id: a.id, titulo: fila.note?.trim() || nombre(lookup.subcategories.get(fila.subcategory_ref ?? "")) || nombre(categoryOf(lookup, fila)),
              tarjetaId: vista.id, tarjeta: vista.nombre, divisa: vista.divisa, fecha: a.dia ?? hoy, orden: a.orden, terminos: t, pagoAbierto: ciclo.pago,
            }]
          : [];
      }),
    );
    const enCuotas = resumenDeCompras(compras, hoy);
    return { tipo: "estado", ciclo, pago: estadoDelPago(lineas.map((l) => l.facturado), ciclo, hoy), lineas, uso, cuotas: enCuotas.grupos.flatMap((g) => g.compras), cuotas_corte: enCuotas.este_mes };
  }
}
