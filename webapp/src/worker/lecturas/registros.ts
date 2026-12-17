/**
 * Registros con los períodos, los filtros y la búsqueda de la app (lote 3 de la auditoría del 16-dic-2026).
 *
 * Tres lecturas: la lista paginada (`registros`), «Te queda» y lo gastado de cada día con esos mismos filtros
 * (`resumenRegistros`), y lo que se puede elegir en la hoja (`opcionesRegistros`).
 *
 * Los filtros se escriben UNA vez, como condiciones de PostgREST (`condiciones`), y la lista y el resumen usan las mismas:
 * así la cifra es la suma de lo que se ve. Todo va por identificador: dos cuentas que se llamen igual no se mezclan.
 *
 * Reglas portadas de la app, con los casos de sus tests en `test/registros-filtros.test.ts`:
 * - Incluir y excluir: `EntityFilter`. Lo que no tiene cuenta (o categoría…) no pasa un «solo» y sí un «sin».
 * - Importe: `AmountFilterCondition`, sin signo y en la moneda del registro.
 * - Búsqueda: `RecordsListSearchLogic` (nota, categoría, subcategoría, cuenta, etiquetas e importe, sin tildes).
 * - Una tarjeta con varias divisas se elige entera, con sus líneas (`AccountLineLogic`).
 * - Una cuenta excluida de las estadísticas y sin archivar no enseña sus registros (`Account.keepsHistory`).
 */
import { COLUMNS, NOT_DELETED, type YalaReader } from "../../../../shared-core/src/data";
import { linesByHead } from "../../../../shared-core/src/logic/accountLines";
import { addDays, dayInZone, InvalidInputError, zonedDayStartUtc } from "../../../../shared-core/src/logic/dates";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { eligibleForStats, isIncomeOf, preferredAmount, storedConversionMissing, summarize } from "../../../../shared-core/src/logic/summary";
import { buildRateBook, utcDateKey } from "../../../../shared-core/src/logic/fx";
import { onScreen } from "../../../../shared-core/src/logic/stats";
import { round2, type TxRow } from "../../../../shared-core/src/logic/types";
import {
  firstWeekday,
  hexColor,
  loadGroupAdjustment,
  loadLookup,
  loadPrefs,
  loadRates,
  resolvePreferredCurrency,
  TOOL_CORES,
  zoneOf,
  type ToolContext,
} from "../../../../shared-core/src/toolCore";
import { leerPeriodo, limites, type Calendario, type Limites } from "./periodos";

// ─── El calendario de la persona ───────────────────────────────────────────────────────────────────────────────

/** Hoy y el primer día de la semana, con la zona y la preferencia que guardó la app. */
export async function calendarioDe(ctx: ToolContext): Promise<Calendario & { tz: string; prefs: Map<string, string> }> {
  const prefsP = loadPrefs(ctx);
  prefsP.catch(() => undefined);
  const { tz } = await zoneOf(ctx, {}, prefsP);
  const prefs = await prefsP;
  return { hoy: dayInZone(ctx.now, tz), primerDia: firstWeekday(prefs, {}), tz, prefs };
}

// ─── Leer la consulta ──────────────────────────────────────────────────────────────────────────────────────────

const UUID = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/;
/** Medido contra staging: con 600 identificadores PostgREST aún responde. */
const MAX_IDS = 400;

/** Un filtro de varias opciones: «solo estas» y «todas menos estas», a la vez. */
interface Lados {
  si: string[];
  no: string[];
}

function lados(q: URLSearchParams, clave: string, vale: (v: string) => boolean): Lados {
  const leer = (k: string) => {
    const out = [...new Set((q.get(k) ?? "").split(",").filter(Boolean))];
    if (out.length > MAX_IDS || !out.every(vale)) throw new InvalidInputError(`${k} no es válido`);
    return out;
  };
  return { si: leer(clave), no: leer(`no_${clave}`) };
}

const TIPOS = ["gasto", "ingreso", "transferencia"];
const NECESIDADES = ["esencial", "prioritaria", "opcional", "sin_clasificacion"];

/** «mayor:100», «menor:50» o «entre:10:20», como condición de PostgREST sobre el importe sin signo. */
function condicionMonto(raw: string): string {
  const m = /^(?:(mayor|menor):(\d{1,12}(?:\.\d{1,4})?)|entre:(\d{1,12}(?:\.\d{1,4})?):(\d{1,12}(?:\.\d{1,4})?))$/.exec(raw);
  if (!m) throw new InvalidInputError("monto no es válido");
  if (m[1] === "mayor") return `or(amount.gt.${m[2]},amount.lt.-${m[2]})`;
  if (m[1] === "menor") return `and(amount.gt.-${m[2]},amount.lt.${m[2]})`;
  return entreImportes(m[3]!, m[4]!, "lte");
}

/** Importe sin signo de `min` (incluido) a `max`. */
function entreImportes(min: string | number, max: string | number, tope: "lt" | "lte"): string {
  return `or(and(amount.gte.${min},amount.${tope}.${max}),and(amount.lte.-${min},amount.${tope === "lte" ? "gte" : "gt"}.-${max}))`;
}

// ─── La búsqueda ───────────────────────────────────────────────────────────────────────────────────────────────

export interface ImporteBuscado {
  centimos: number;
  conDecimales: boolean;
}

/**
 * Un importe escrito a mano, o `null` si no lo parece. Port de `RecordsListSearchLogic.amount(from:)`: el último separador
 * seguido de 1 o 2 cifras es el decimal; los demás, de miles. Admite un símbolo o un código de moneda; «Bus 12» no lo es.
 */
export function importeBuscado(texto: string): ImporteBuscado | null {
  const cifras = texto.replace(/[^\d.,]/g, "");
  const letras = texto.match(/\p{L}/gu)?.join("") ?? "";
  if (/[^\d.,\p{L}$€£¥₩₹₱/+\-−\s]/u.test(texto) || !/\d/.test(cifras)) return null;
  if (letras.length > 3 || (letras !== letras.toUpperCase() && letras !== "s")) return null;
  const decimal = /^(.*)[.,](\d{1,2})$/.exec(cifras);
  const entero = (decimal ? decimal[1]! : cifras).replace(/\D/g, "");
  if (entero.length > 12) return null;
  return { centimos: Number(entero || "0") * 100 + (decimal ? Number(decimal[2]!.padEnd(2, "0")) : 0), conDecimales: decimal !== null };
}

/** Con decimales casa al céntimo; sin ellos, toda la parte entera: «45» encuentra 45.90. */
function condicionImporte({ centimos, conDecimales }: ImporteBuscado): string {
  const desde = (centimos - 0.5) / 100;
  const hasta = (centimos + (conDecimales ? 0.5 : 99.5)) / 100;
  return entreImportes(Math.max(0, desde), hasta, "lt");
}

const sinTildes = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();

/** Las letras con tilde que se escriben en los idiomas de Yala, por su letra sin tilde. */
const CON_TILDE: Record<string, string> = {
  a: "áàâãäåą", c: "çć", e: "éèêëę", i: "íìîï", l: "ł", n: "ñń", o: "óòôõöø", s: "ś", u: "úùûü", y: "ÿ", z: "źż",
};

/**
 * El texto como expresión para `imatch` (`~*`): «cafe» encuentra «Café». PostgREST no sabe quitar tildes. Los signos van
 * entre corchetes, que es como se leen literales; los cuatro que ahí dentro o entre comillas significan algo (`"`, `\`, `^`,
 * `]`) pasan a «.», un carácter cualquiera.
 */
function expresion(texto: string): string {
  return [...texto.normalize("NFC")]
    .map((c) => {
      const base = sinTildes(c);
      if (CON_TILDE[base]) return `[${base}${CON_TILDE[base]}]`;
      if (/["\\^\]]/.test(c)) return ".";
      return /[!-/:-@[-`{-~]/.test(c) ? `[${c}]` : c;
    })
    .join("");
}

const enNota = (texto: string) => `note.imatch."${expresion(texto)}"`;

const limpio = (v: string | null) => (v ?? "").trim().slice(0, 60);

// ─── De los filtros a PostgREST ────────────────────────────────────────────────────────────────────────────────

const dentro = (col: string, ids: string[]) => `${col}.in.(${ids.join(",")})`;
const fuera = (col: string, ids: string[]) => `or(${col}.is.null,${col}.not.in.(${ids.join(",")}))`;
/** Ninguna fila: un filtro que no deja pasar nada (una necesidad sin subcategorías). */
const NADA = "sync_id.is.null";

function oDe(partes: (string | null)[]): string {
  const p = partes.filter((x): x is string => x !== null);
  return p.length === 0 ? NADA : p.length === 1 ? p[0]! : `or(${p.join(",")})`;
}
const siHay = (ids: string[], f: (ids: string[]) => string) => (ids.length > 0 ? f(ids) : null);

/** Todo lo que se pide, como condiciones que se cumplen a la vez. La lista y el resumen usan estas mismas. */
function condiciones(q: URLSearchParams, lookup: Lookup, lim: Limites | null, tz: string): string[] {
  const out: string[] = [];
  const cuentas = [...lookup.accounts.values()];
  const categorias = [...lookup.categories.values()];
  const subcategorias = [...lookup.subcategories.values()];

  // El día que se filtra es el que se enseña (`txDay`): el que vio el teléfono o, si falta, `date` en la zona guardada.
  if (lim) {
    const inicio = zonedDayStartUtc(lim.desde, tz).toISOString();
    const fin = zonedDayStartUtc(addDays(lim.hasta, 1), tz).toISOString();
    out.push(`or(local_day.gte.${lim.desde},and(local_day.is.null,date.gte."${inicio}"))`);
    out.push(`or(local_day.lte.${lim.hasta},and(local_day.is.null,date.lt."${fin}"))`);
  }

  const ocultas = cuentas.filter(ocultaSusRegistros).map((a) => a.sync_id);
  if (ocultas.length > 0) out.push(fuera("account_ref", ocultas));

  const esId = (v: string) => UUID.test(v);
  const cuenta = lados(q, "cuenta", esId);
  const lineas = linesByHead(cuentas);
  const conLineas = (ids: string[]) => [...new Set(ids.flatMap((id) => [id, ...(lineas.get(id) ?? [])]))];
  if (cuenta.si.length > 0) out.push(dentro("account_ref", conLineas(cuenta.si)));
  if (cuenta.no.length > 0) out.push(fuera("account_ref", conLineas(cuenta.no)));

  // Categorías y subcategorías van en la misma lista: con «Comida» y «Taxi» elegidas sale lo de cualquiera de las dos.
  const categoria = lados(q, "categoria", esId);
  const deCategoria = (ids: string[]) => ids.filter((id) => !lookup.subcategories.has(id));
  const deSubcategoria = (ids: string[]) => ids.filter((id) => lookup.subcategories.has(id));
  if (categoria.si.length > 0) {
    out.push(
      oDe([
        siHay(deCategoria(categoria.si), (x) => dentro("category_ref", x)),
        siHay(deSubcategoria(categoria.si), (x) => dentro("subcategory_ref", x)),
      ]),
    );
  }
  if (deCategoria(categoria.no).length > 0) out.push(fuera("category_ref", deCategoria(categoria.no)));
  if (deSubcategoria(categoria.no).length > 0) out.push(fuera("subcategory_ref", deSubcategoria(categoria.no)));

  const etiqueta = lados(q, "etiqueta", esId);
  if (etiqueta.si.length > 0) out.push(`tag_refs.ov.{${etiqueta.si.join(",")}}`);
  if (etiqueta.no.length > 0) out.push(`or(tag_refs.is.null,tag_refs.not.ov.{${etiqueta.no.join(",")}})`);

  // La necesidad es la de la subcategoría, como en el filtro de la app (`FilterService`): sin ella, «sin clasificación».
  const necesidad = lados(q, "necesidad", (v) => NECESIDADES.includes(v));
  const deNecesidad = (elegidas: string[]) => {
    const clase = (n: string | null) => (n && NECESIDADES.includes(n) ? n : "sin_clasificacion");
    const ids = subcategorias.filter((s) => elegidas.includes(clase(s.nature_raw_value))).map((s) => s.sync_id);
    const sinSub = elegidas.includes("sin_clasificacion") ? oDe(["subcategory_ref.is.null", siHay(subcategorias.map((s) => s.sync_id), (x) => `subcategory_ref.not.in.(${x.join(",")})`)]) : null;
    return oDe([siHay(ids, (x) => dentro("subcategory_ref", x)), sinSub]);
  };
  if (necesidad.si.length > 0) out.push(deNecesidad(necesidad.si));
  if (necesidad.no.length > 0) out.push(deNecesidad(NECESIDADES.filter((n) => !necesidad.no.includes(n))));

  const divisa = lados(q, "divisa", (v) => /^[A-Z]{3}$/.test(v));
  if (divisa.si.length > 0) out.push(dentro("currency_code", divisa.si));
  if (divisa.no.length > 0) out.push(fuera("currency_code", divisa.no));

  // El tipo que dice cada registro (`txKindOf`): la categoría manda y, sin ella, el signo.
  const tipo = lados(q, "tipo", (v) => TIPOS.includes(v)).si;
  if (tipo.length > 0) {
    const transferencia = 'or(balance_adjustment_type.eq.transfer,transfer_pair_id.not.is.null)';
    const deSuTipo = (ingreso: boolean) => {
      const suyas = categorias.filter((c) => (c.is_income === true) === ingreso).map((c) => c.sync_id);
      const sinCategoria = oDe(["category_ref.is.null", siHay(categorias.map((c) => c.sync_id), (x) => `category_ref.not.in.(${x.join(",")})`)]);
      const signo = ingreso ? "or(amount.gte.0,amount.is.null)" : "amount.lt.0";
      return `and(balance_adjustment_type.is.null,transfer_pair_id.is.null,${oDe([siHay(suyas, (x) => dentro("category_ref", x)), `and(${sinCategoria},${signo})`])})`;
    };
    out.push(oDe([tipo.includes("gasto") ? deSuTipo(false) : null, tipo.includes("ingreso") ? deSuTipo(true) : null, tipo.includes("transferencia") ? transferencia : null]));
  }

  const monto = q.get("monto");
  if (monto) out.push(condicionMonto(monto));

  const nota = limpio(q.get("nota"));
  if (nota) out.push(enNota(nota));

  const texto = limpio(q.get("texto"));
  if (texto) {
    const buscado = sinTildes(texto);
    const queCasan = (filas: Iterable<{ sync_id: string; name: string | null }>) => [...filas].filter((f) => sinTildes(f.name ?? "").includes(buscado)).map((f) => f.sync_id);
    const importe = importeBuscado(texto);
    out.push(
      oDe([
        enNota(texto),
        siHay(queCasan(categorias), (x) => dentro("category_ref", x)),
        siHay(queCasan(subcategorias), (x) => dentro("subcategory_ref", x)),
        siHay(queCasan(cuentas), (x) => dentro("account_ref", x)),
        siHay(queCasan(lookup.tags.values()), (x) => `tag_refs.ov.{${x.join(",")}}`),
        importe ? condicionImporte(importe) : null,
      ]),
    );
  }
  return out;
}

/** `!Account.keepsHistory`: excluida de las estadísticas y sin archivar. */
function ocultaSusRegistros(a: { exclude_from_statistics: boolean | null; is_archived: boolean | null }): boolean {
  return a.exclude_from_statistics === true && a.is_archived !== true;
}

function limitesDe(q: URLSearchParams, cal: Calendario): Limites | null {
  const raw = q.get("periodo");
  if (!raw) return null;
  const p = leerPeriodo(raw);
  if (!p) throw new InvalidInputError("periodo no es válido");
  return limites(p, cal);
}

// ─── La lista ──────────────────────────────────────────────────────────────────────────────────────────────────

const buscarMovimientos = TOOL_CORES.find((t) => t.name === "buscar_movimientos")!;

/**
 * El lector con las condiciones puestas en cada lectura de movimientos. Así la fila que ve la web la sigue armando
 * `buscar_movimientos`, con su paginación, y los filtros se añaden sin tocar el núcleo. Las otras tablas se leen una vez
 * aunque las pidan dos.
 */
function conCondiciones(ctx: ToolContext, extra: () => string[]): ToolContext {
  const leidas = new Map<string, Promise<unknown>>();
  const reader = Object.create(ctx.reader) as YalaReader;
  reader.all = ((tabla: string, params: [string, string][], max?: number) => {
    const clave = JSON.stringify([tabla, params, max]);
    const p = leidas.get(clave) ?? ctx.reader.all(tabla, params, max);
    leidas.set(clave, p);
    return p;
  }) as YalaReader["all"];
  reader.one = ((tabla: string, params: [string, string][], limit: number) =>
    ctx.reader.one(tabla, tabla === "tx_items" ? conY(params, extra()) : params, limit)) as YalaReader["one"];
  return { ...ctx, reader };
}

/** Los parámetros con más condiciones dentro de su `and=(…)`. */
function conY(params: [string, string][], extra: string[]): [string, string][] {
  if (extra.length === 0) return params;
  const ya = params.find(([k]) => k === "and")?.[1].slice(1, -1);
  return [...params.filter(([k]) => k !== "and"), ["and", `(${[...extra, ...(ya ? [ya] : [])].join(",")})`]];
}

/**
 * Registros, del más reciente al más antiguo, de 50 en 50 (o de 200 en 200 con `limite=200`, para exportar). Con `id`, ese
 * registro y nada más: lo pide el enlace a uno que no está en la lista.
 */
export async function registros(ctx: ToolContext, q: URLSearchParams) {
  let extra: string[] = [];
  const lector = conCondiciones(ctx, () => extra);
  const [cal, lookup] = await Promise.all([calendarioDe(lector), loadLookup(lector)]);
  const id = q.get("id")?.toLowerCase();
  if (id && !UUID.test(id)) throw new InvalidInputError("id no es válido");
  const lim = limitesDe(q, cal);
  extra = id ? [`sync_id.eq.${id}`] : condiciones(q, lookup, lim, cal.tz);
  const args: Record<string, unknown> = { limite: q.get("limite") === "200" ? 200 : 50 };
  for (const k of ["desde", "hasta", "cursor"]) if (q.get(k)) args[k] = q.get(k);
  const r = (await buscarMovimientos.run(lector, args)) as Record<string, unknown>;
  return { ...r, calendario: { hoy: cal.hoy, primerDia: cal.primerDia } };
}

// ─── «Te queda» y lo gastado de cada día ───────────────────────────────────────────────────────────────────────

export async function resumenRegistros(ctx: ToolContext, q: URLSearchParams) {
  const [cal, lookup] = await Promise.all([calendarioDe(ctx), loadLookup(ctx)]);
  const { tz, prefs } = cal;
  const lim = limitesDe(q, cal) ?? limites({ tipo: "todo" }, cal);
  const txs = await ctx.reader.all<TxRow>(
    "tx_items",
    conY([["select", COLUMNS.tx], NOT_DELETED, ["date", "not.is.null"], ["order", "date.desc,sync_id.desc"]], condiciones(q, lookup, lim, tz)),
  );
  const { code } = resolvePreferredCurrency(prefs, txs.rows.map((t) => t.preferred_currency_code));
  // Las tasas pesan (una fila por día y aparato) y casi todo viene ya convertido: solo las de los días que hacen falta.
  const dias = txs.rows
    .filter((t) => t.split_expense_id !== null || storedConversionMissing(t) || (t.preferred_currency_code ?? "PEN").toUpperCase() !== code)
    .map((t) => utcDateKey(t.date!) ?? cal.hoy)
    .sort();
  const rates = dias.length > 0 ? await loadRates(ctx, addDays(dias[0]!, -2), addDays(dias[dias.length - 1]!, 2)) : buildRateBook([]);
  const groups = await loadGroupAdjustment(ctx, txs.rows, lookup, rates);
  // Un rango propio que pasa de hoy también suma lo fechado después, porque se ve en la lista (como la app).
  const today = lim.hasta > cal.hoy ? lim.hasta : cal.hoy;
  // Lo que no tiene cuenta se ve, pero no suma: la regla de la app y la de Estadísticas (`stats.ts`).
  const suman = onScreen(txs.rows, lookup);
  const s = summarize(suman, lookup, { ...lim, etiqueta: "" }, { today, tz, preferredCurrency: code, rates, groups, top: 0 });

  // Lo gastado de cada día: la misma regla, por días (`DailySpendingCalculator.dayTotals`).
  const gastado: Record<string, number> = {};
  for (const tx of suman) {
    const dia = eligibleForStats(tx, lookup, today, tz);
    if (!dia || groups.isSuppressed(tx) || isIncomeOf(categoryOf(lookup, tx), tx)) continue;
    const v = preferredAmount(tx, code, rates, groups);
    if (v) gastado[dia] = (gastado[dia] ?? 0) - v.value;
  }
  for (const d of Object.keys(gastado)) gastado[d] = round2(gastado[d]!);

  return {
    divisa: s.divisa,
    ingresos: s.ingresos,
    gastos: s.gastos,
    neto: s.neto,
    aproximado: s.aproximado_detalle,
    /** Los que se ven en la lista, también los que no suman (transferencias, ajustes y lo que no tiene cuenta). */
    registros: txs.rows.length,
    dias: gastado,
    /** Los de una divisa que la app no reconoce no están sumados. */
    sin_convertir: s.avisos.some((a) => a.includes("no están sumados")),
    incompleto: txs.truncated,
  };
}

// ─── Lo que se puede elegir ────────────────────────────────────────────────────────────────────────────────────

export async function opcionesRegistros(ctx: ToolContext) {
  const { reader } = ctx;
  const lector = conCondiciones(ctx, () => []);
  const [lookup, cats] = await Promise.all([
    loadLookup(lector),
    TOOL_CORES.find((t) => t.name === "listar_categorias")!.run(lector, { incluir_ocultas: true }) as Promise<{ categorias: unknown[] }>,
  ]);
  const cuentas = [...lookup.accounts.values()];
  const lineas = new Set([...linesByHead(cuentas).values()].flatMap((s) => [...s]));
  const deCuentas = [...new Set(cuentas.map((a) => a.currency_code?.toUpperCase()).filter((c): c is string => !!c && /^[A-Z]{3}$/.test(c)))].sort();
  // Las divisas con registros (`CurrenciesWithRecords`): las de las cuentas y, si hay, las de registros en otra.
  const otras = await reader
    .one<{ currency_code: string | null }>(
      "tx_items",
      [["select", "currency_code"], NOT_DELETED, ["currency_code", deCuentas.length > 0 ? `not.in.(${deCuentas.join(",")})` : "not.is.null"]],
      1000,
    )
    .then((r) => r.map((x) => x.currency_code ?? "").filter((c) => /^[A-Z]{3}$/.test(c)), () => []);
  const porNombre = (a: { nombre: string }, b: { nombre: string }) => a.nombre.localeCompare(b.nombre);
  return {
    cuentas: cuentas
      .filter((a) => !ocultaSusRegistros(a) && !lineas.has(a.sync_id))
      .map((a) => ({ id: a.sync_id, nombre: a.name ?? "", divisa: a.currency_code, archivada: a.is_archived === true, color: hexColor((a as { color_hex?: unknown }).color_hex) }))
      .sort((a, b) => Number(a.archivada) - Number(b.archivada) || porNombre(a, b)),
    categorias: cats.categorias,
    etiquetas: [...lookup.tags.values()].map((t) => ({ id: t.sync_id, nombre: t.name ?? "" })).sort(porNombre),
    divisas: [...new Set([...deCuentas, ...otras])].sort(),
  };
}
