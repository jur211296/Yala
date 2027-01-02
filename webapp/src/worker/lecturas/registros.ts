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
 * - Búsqueda: `RecordsListSearchLogic` (nota, categoría, subcategoría, cuenta, necesidad, etiquetas e importe, sin tildes) o,
 *   con `campo`, solo uno de ellos, como los chips de Buscar de la app (`SearchFilter`). La necesidad se busca por su nombre, y
 *   el nombre depende del idioma: la página dice en `necesidades` cuáles casan con lo escrito.
 * - Una tarjeta con varias divisas se elige entera, con sus líneas (`AccountLineLogic`).
 * - Una cuenta excluida de las estadísticas y sin archivar no enseña sus registros (`Account.keepsHistory`).
 *
 * Con esos mismos filtros, «Seleccionar los N» (`seleccionables`) y los posibles repetidos (`repetidos`), YAL-849.
 */
import { COLUMNS, NOT_DELETED, UpstreamError, type YalaReader } from "../../../../shared-core/src/data";
import { lineNode, linesByHead, resolveLines } from "../../../../shared-core/src/logic/accountLines";
import { addDays, dayInZone, InvalidInputError, txDay, zonedDayStartUtc } from "../../../../shared-core/src/logic/dates";
import { categoryOf, type Lookup } from "../../../../shared-core/src/logic/lookup";
import { eligibleForStats, isIncomeOf, preferredAmount, storedConversionMissing, summarize } from "../../../../shared-core/src/logic/summary";
import { importeBuscado, type ImporteBuscado } from "./importe";
export { importeBuscado, type ImporteBuscado };
import { buildRateBook, convertOn, normalizeCode, utcDateKey, type RateBook } from "../../../../shared-core/src/logic/fx";
import { isCollectedLeg, LOAN_TO_GROUPS_NAMES } from "../../../../shared-core/src/logic/groups";
import { onScreen } from "../../../../shared-core/src/logic/stats";
import { num, round2, type TxRow } from "../../../../shared-core/src/logic/types";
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
import { ocultoEnRegistros, paraEstadisticas } from "./compartido";
import { gastoDeLaDevolucion, paraElegirGasto } from "./elegirGasto";
import { PAY_CYCLE_KEYS, payDay } from "../../../../shared-core/src/logic/payCycle";
import { parteGuardada, type Parte } from "../miParte";
import { estadoDeCompra, terminos, type EstadoCompra } from "./cuotasCalculo";
import { cuentasDe } from "./metas";
import { metaDeUso } from "./metasCalculo";
import { leerPeriodo, limites, type Calendario, type Limites } from "./periodos";
import { conMarcas, unionDelDetalle, type MiParteDelGasto } from "./uniones";

// ─── El calendario de la persona ───────────────────────────────────────────────────────────────────────────────

/** Hoy, el primer día de la semana y el día de cobro, con la zona y las preferencias que guardó la app. */
export async function calendarioDe(ctx: ToolContext): Promise<Calendario & { tz: string; prefs: Map<string, string> }> {
  const prefsP = loadPrefs(ctx, [PAY_CYCLE_KEYS.day]);
  prefsP.catch(() => undefined);
  const { tz } = await zoneOf(ctx, {}, prefsP);
  const prefs = await prefsP;
  return { hoy: dayInZone(ctx.now, tz), primerDia: firstWeekday(prefs, {}), diaDeCobro: payDay(prefs.get(PAY_CYCLE_KEYS.day)), tz, prefs };
}

/** Lo que la página necesita del calendario para nombrar los períodos y mover las flechas. */
export const calendarioParaLaPagina = ({ hoy, primerDia, diaDeCobro }: Calendario): Calendario => ({ hoy, primerDia, diaDeCobro: diaDeCobro ?? null });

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

/** Los comercios de «Gastos hormiga» que manda la web (`filtroHormiga`), o `null` si no están bien escritos. */
function leerHormiga(raw: string): { sub: string | null; notas: string[] }[] | null {
  let j: unknown;
  try {
    j = JSON.parse(raw);
  } catch {
    return null;
  }
  const texto = (x: unknown): x is string => typeof x === "string";
  const vale = (g: unknown): g is { sub: string | null; notas: string[] } => {
    const { sub, notas } = (g ?? {}) as Record<string, unknown>;
    return (sub === null || texto(sub)) && Array.isArray(notas) && notas.every(texto);
  };
  return Array.isArray(j) && j.length > 0 && j.every(vale) && j.reduce((s, g) => s + g.notas.length + 1, 0) <= MAX_IDS * 2 ? j : null;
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

/** ¿La nota contiene lo escrito? La misma regla de `enNota`, para quien ya tiene los movimientos leídos (Estadísticas). */
export function notaContiene(texto: string): (nota: string | null | undefined) => boolean {
  const re = new RegExp(expresion(limpio(texto)), "i");
  return (nota) => re.test((nota ?? "").normalize("NFC"));
}

const enNota = (texto: string) => `note.imatch."${expresion(texto)}"`;

/** En qué se busca. Sin `campo`, en todos y también en el importe. */
export const CAMPOS_DE_BUSQUEDA = ["nota", "categoria", "subcategoria", "cuenta", "necesidad", "etiqueta"] as const;
export type CampoDeBusqueda = (typeof CAMPOS_DE_BUSQUEDA)[number];

function campoDe(q: URLSearchParams): CampoDeBusqueda | null {
  const campo = q.get("campo");
  if (!campo) return null;
  if (!(CAMPOS_DE_BUSQUEDA as readonly string[]).includes(campo)) throw new InvalidInputError("campo no es válido");
  return campo as CampoDeBusqueda;
}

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

/** Un texto suelto dentro de `in.(…)`: entre comillas, con las suyas y las barras escapadas, como lo lee PostgREST. */
const entreComillas = (s: string) => `"${s.replace(/["\\]/g, "\\$&")}"`;

/**
 * «Ver compras» de los gastos hormiga: las compras de los comercios de la tarjeta (`hormiga.ts`), por las notas con que se
 * escribieron; las que se agruparon por subcategoría, por ella y sin nota que las nombre. Como en la tarjeta, sin
 * devoluciones ni pagos planificados. El tope viaja aparte, en `monto`.
 */
function condicionHormiga(raw: string, subcategorias: readonly { sync_id: string; name: string | null }[]): string[] {
  const grupos = leerHormiga(raw);
  if (!grupos) throw new InvalidInputError("hormiga no es válido");
  const conNota = (notas: string[]) => siHay(notas, (x) => `note.in.(${x.map(entreComillas).join(",")})`);
  const porSub = grupos.filter((g) => g.sub !== null).map((g) => {
    const ids = subcategorias.filter((s) => s.name?.toUpperCase() === g.sub!.toUpperCase()).map((s) => s.sync_id);
    return ids.length > 0 ? `and(${dentro("subcategory_ref", ids)},${oDe(["note.is.null", conNota(g.notas)])})` : null;
  });
  return [oDe([conNota(grupos.filter((g) => g.sub === null).flatMap((g) => g.notas)), ...porSub]), "amount.lt.0", "scheduled_payment_ref.is.null"];
}

/**
 * Todo lo que se pide, como condiciones que se cumplen a la vez. La lista y el resumen usan estas mismas. `todasLasCuentas`: el
 * archivo de «Exportar» lleva también las excluidas de estadísticas, como el de la app (REG-07).
 */
function condiciones(q: URLSearchParams, lookup: Lookup, lim: Limites | null, tz: string, todasLasCuentas = false): string[] {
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

  // Lo que espera su borrado con «Deshacer»: ni se ve ni suma.
  const sin = lados(q, "sin", (v) => UUID.test(v)).si;
  if (sin.length > 0) out.push(`sync_id.not.in.(${sin.join(",")})`);

  const ocultas = todasLasCuentas ? [] : cuentas.filter(ocultaSusRegistros).map((a) => a.sync_id);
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

  // La necesidad es la del filtro de la app (`FilterService`, `effectiveNeed`): la puesta a mano manda (YAL-567); sin
  // ella, la de la subcategoría, y sin subcategoría, «sin clasificación».
  const necesidad = lados(q, "necesidad", (v) => NECESIDADES.includes(v));
  const deNecesidad = (elegidas: string[]) => {
    const clase = (n: string | null) => (n && NECESIDADES.includes(n) ? n : "sin_clasificacion");
    const ids = subcategorias.filter((s) => elegidas.includes(clase(s.nature_raw_value))).map((s) => s.sync_id);
    const sinSub = elegidas.includes("sin_clasificacion") ? oDe(["subcategory_ref.is.null", siHay(subcategorias.map((s) => s.sync_id), (x) => `subcategory_ref.not.in.(${x.join(",")})`)]) : null;
    const porSubcategoria = ids.length > 0 || sinSub !== null ? `and(need_override.is.null,${oDe([siHay(ids, (x) => dentro("subcategory_ref", x)), sinSub])})` : null;
    // Una puesta a mano que no es ninguna de las tres cuenta como «sin clasificación», como en la app.
    const conocidas = NECESIDADES.filter((n) => n !== "sin_clasificacion");
    const aMano = siHay(elegidas.filter((n) => conocidas.includes(n)), (x) => dentro("need_override", x));
    const aManoSin = elegidas.includes("sin_clasificacion") ? `need_override.not.in.(${conocidas.join(",")})` : null;
    return oDe([aMano, aManoSin, porSubcategoria]);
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

  const hormiga = q.get("hormiga");
  if (hormiga) out.push(...condicionHormiga(hormiga, subcategorias));

  const texto = limpio(q.get("texto"));
  if (texto) {
    const buscado = sinTildes(texto);
    const queCasan = (filas: Iterable<{ sync_id: string; name: string | null }>) => [...filas].filter((f) => sinTildes(f.name ?? "").includes(buscado)).map((f) => f.sync_id);
    const importe = importeBuscado(texto);
    const campo = campoDe(q);
    const nombres = lados(q, "necesidades", (v) => NECESIDADES.includes(v)).si;
    const en: Record<CampoDeBusqueda, () => string | null> = {
      nota: () => enNota(texto),
      categoria: () => siHay(queCasan(categorias), (x) => dentro("category_ref", x)),
      subcategoria: () => siHay(queCasan(subcategorias), (x) => dentro("subcategory_ref", x)),
      cuenta: () => siHay(queCasan(cuentas), (x) => dentro("account_ref", x)),
      // Sin subcategoría y sin una puesta a mano no hay necesidad que buscar, como en la app.
      necesidad: () => siHay(nombres, (x) => `and(or(need_override.not.is.null,subcategory_ref.not.is.null),${deNecesidad(x)})`),
      etiqueta: () => siHay(queCasan(lookup.tags.values()), (x) => `tag_refs.ov.{${x.join(",")}}`),
    };
    out.push(campo ? (en[campo]() ?? NADA) : oDe([...CAMPOS_DE_BUSQUEDA.map((c) => en[c]()), importe ? condicionImporte(importe) : null]));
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

/** Los del archivo: «Todo» va desde el primer registro, y no desde hace diez años (`allTimeDateInterval` de la app). */
function limitesDelArchivo(q: URLSearchParams, cal: Calendario): Limites {
  const lim = limitesDe(q, cal) ?? limites({ tipo: "todo" }, cal);
  return (q.get("periodo") ?? "todo") === "todo" ? { ...lim, desde: "1900-01-01" } : lim;
}

// ─── La lista ──────────────────────────────────────────────────────────────────────────────────────────────────

const buscarMovimientos = TOOL_CORES.find((t) => t.name === "buscar_movimientos")!;

/**
 * El lector con las condiciones puestas en cada lectura de movimientos. Así la fila que ve la web la sigue armando
 * `buscar_movimientos`, con su paginación, y los filtros se añaden sin tocar el núcleo. Las otras tablas se leen una vez
 * aunque las pidan dos.
 */
function conCondiciones(ctx: ToolContext, extra: () => string[], captura?: Map<string, FilaDelArchivo>, columnas = COLUMNAS_DEL_ARCHIVO): ToolContext {
  const leidas = new Map<string, Promise<unknown>>();
  const reader = Object.create(ctx.reader) as YalaReader;
  /** Las mismas filas con las columnas que la fila de la web no trae. Sin ellas en la nube, sin ellas. */
  const capturando = async <R>(con: [string, string][], leer: (p: [string, string][]) => Promise<R>, filas: (r: R) => FilaDelArchivo[]): Promise<R> => {
    if (!captura) return leer(con);
    let r: R;
    try {
      r = await leer(con.map(([k, v]) => (k === "select" ? [k, `${v},${columnas}`] : [k, v])));
    } catch {
      r = await leer(con);
    }
    for (const f of filas(r)) captura.set(f.sync_id, f);
    return r;
  };
  reader.all = ((tabla: string, params: [string, string][], max?: number) => {
    // Los movimientos que `buscar_movimientos` lee enteros (los que no traen su día): con las mismas condiciones que la página.
    if (tabla === "tx_items") return capturando(conY(params, extra()), (p) => ctx.reader.all<FilaDelArchivo>(tabla, p, max), (r) => r.rows);
    const clave = JSON.stringify([tabla, params, max]);
    const p = leidas.get(clave) ?? ctx.reader.all(tabla, params, max);
    leidas.set(clave, p);
    return p;
  }) as YalaReader["all"];
  reader.one = (async (tabla: string, params: [string, string][], limit: number) => {
    if (tabla !== "tx_items") return ctx.reader.one(tabla, params, limit);
    return capturando(conY(params, extra()), (p) => ctx.reader.one<FilaDelArchivo>(tabla, p, limit), (r) => r);
  }) as YalaReader["one"];
  return { ...ctx, reader };
}

/** Los parámetros con más condiciones dentro de su `and=(…)`. */
function conY(params: [string, string][], extra: string[]): [string, string][] {
  if (extra.length === 0) return params;
  const ya = params.find(([k]) => k === "and")?.[1].slice(1, -1);
  return [...params.filter(([k]) => k !== "and"), ["and", `(${[...extra, ...(ya ? [ya] : [])].join(",")})`]];
}

/** De qué grupo viene cada registro (`RecordRowView.groupName`). */
const COLUMNAS_DE_GRUPO = "split_settlement_id,split_group_zone_id";

/**
 * El grupo de cada fila de la página: el de su gasto o su pago y, en la entrada de una recarga de tu parte, que no lo dice, el de su
 * salida (`GroupSplitLineEntryGroupLogic`). Si la salida no se puede leer, la fila va sin grupo.
 */
async function gruposDeLasFilas(ctx: ToolContext, filas: readonly FilaDelArchivo[]): Promise<Map<string, string>> {
  const out = new Map<string, string>();
  const entradas: FilaDelArchivo[] = [];
  for (const f of filas) {
    if (f.split_expense_id || f.split_settlement_id) {
      if (f.split_group_zone_id) out.set(f.sync_id, f.split_group_zone_id);
    } else if (f.transfer_pair_id && (num(f.amount) ?? 0) > 0) entradas.push(f);
  }
  if (entradas.length === 0) return out;
  const parejas = [...new Set(entradas.map((f) => f.transfer_pair_id!))].filter((x) => UUID.test(x.toLowerCase()));
  if (parejas.length === 0) return out;
  const salidas = await ctx.reader
    .one<{ transfer_pair_id: string; split_group_zone_id: string | null }>(
      "tx_items",
      [["select", "transfer_pair_id,split_group_zone_id"], NOT_DELETED, ["split_expense_id", "not.is.null"], ["transfer_pair_id", `in.(${parejas.join(",")})`]],
      parejas.length * 2,
    )
    .catch(() => []);
  const zonas = new Map(salidas.filter((x) => x.split_group_zone_id).map((x) => [x.transfer_pair_id, x.split_group_zone_id!]));
  for (const f of entradas) {
    const zona = zonas.get(f.transfer_pair_id!);
    if (zona) out.set(f.sync_id, zona);
  }
  return out;
}

/**
 * Registros, del día más reciente al más antiguo y, dentro de cada día, primero lo último que se apuntó, de 50 en 50 (o de 200 en 200 con `limite=200`, para exportar). Con `id`, ese
 * registro y nada más: lo pide el enlace a uno que no está en la lista.
 */
export async function registros(ctx: ToolContext, q: URLSearchParams) {
  // «Devolución de un gasto registrado» (YAL-930): los gastos que se pueden elegir, con sus propias condiciones.
  if (q.get("para") === "devolucion") return paraElegirGasto(ctx, q, await calendarioDe(ctx));
  let extra: string[] = [];
  const exporta = q.get("exportar") === "1";
  if (exporta && q.get("contar") === "1") return cuantosSaldran(ctx, q);
  const captura = new Map<string, FilaDelArchivo>();
  // El detalle de una categoría va con el interruptor de Estadísticas: su lista tiene que sumar lo que dice su cifra.
  const deEstadisticas = q.get("de") === "estadisticas";
  const lector = conCondiciones(deEstadisticas ? paraEstadisticas(ctx) : ctx, () => extra, captura, exporta ? COLUMNAS_DEL_ARCHIVO : COLUMNAS_DE_GRUPO);
  // Un registro por su id se abre siempre, también uno que la lista no enseña. Y `nota` son las sugerencias al escribir, que en
  // la app salen de todo lo guardado.
  const [cal, lookup, ocultos] = await Promise.all([calendarioDe(lector), loadLookup(lector), q.get("id") || q.get("nota") || deEstadisticas || exporta ? [] : ocultoEnRegistros(ctx)]);
  const id = q.get("id")?.toLowerCase();
  if (id && !UUID.test(id)) throw new InvalidInputError("id no es válido");
  const lim = exporta ? limitesDelArchivo(q, cal) : limitesDe(q, cal);
  extra = id ? [`sync_id.eq.${id}`] : [...condiciones(q, lookup, lim, cal.tz, exporta), ...ocultos];
  const args: Record<string, unknown> = { limite: q.get("limite") === "200" ? 200 : 50 };
  for (const k of ["desde", "hasta", "cursor"]) if (q.get(k)) args[k] = q.get(k);
  // El archivo y la lista de una categoría siguen por fecha y hora.
  const porDiaYCreacion = !exporta && !deEstadisticas && !id;
  const r = (await buscarMovimientos.run({ ...lector, porDiaYCreacion }, args)) as Record<string, unknown> & { movimientos: { id: string }[] };
  const out: Record<string, unknown> = { ...r, calendario: calendarioParaLaPagina(cal) };
  if (!exporta) {
    const filas = r.movimientos.flatMap((m) => captura.get(m.id) ?? []);
    const [grupos, movimientos] = await Promise.all([gruposDeLasFilas(ctx, filas), conMarcas(ctx, r.movimientos, filas, lookup)]);
    out.movimientos = movimientos.map((m) => ({ ...m, grupo_id: grupos.get(m.id) ?? null }));
  } else {
    const columnas: Record<string, ColumnasDelArchivo> = {};
    const tarjetas = nombresDeTarjeta(lookup);
    for (const m of r.movimientos) {
      const f = captura.get(m.id);
      if (f) columnas[m.id] = columnasDelArchivo(f, lookup, cal.tz, tarjetas);
    }
    out.columnas = columnas;
  }
  if (id && q.get("detalle") === "1" && r.movimientos.length > 0) {
    out.detalle = await detalleDe(ctx, id, lookup, cal);
  }
  return out;
}

/** Cuántos saldrán en el archivo, desde qué día hasta cuál, y si hay una tarjeta con varias monedas (la columna «Tarjeta»). */
export interface CuantosSaldran {
  registros: number;
  /** Del más antiguo al último día que se pide; `null` sin registros. */
  desde: string | null;
  hasta: string | null;
  tarjetas: boolean;
  /** Hay más de los que se cuentan: salen todos, y la hoja lo dice con «+». */
  incompleto: boolean;
  calendario: Calendario;
}

/** Filas que se cuentan: 1,000 por página, y un Worker tiene 50 llamadas por petición. */
const CUENTA_MAX = 40_000;

/** `GET /api/registros?exportar=1&contar=1&<filtros>`: la línea «Saldrán N registros · del X a hoy» de la hoja de exportar. */
async function cuantosSaldran(ctx: ToolContext, q: URLSearchParams): Promise<CuantosSaldran> {
  const [cal, lookup] = await Promise.all([calendarioDe(ctx), loadLookup(ctx)]);
  const lim = limitesDelArchivo(q, cal);
  const { rows, truncated } = await ctx.reader.all<{ sync_id: string; date: string | null; local_day: string | null }>(
    "tx_items",
    conY([["select", "sync_id,date,local_day"], NOT_DELETED, ["date", "not.is.null"], ["order", "date.asc,sync_id.asc"]], condiciones(q, lookup, lim, cal.tz, true)),
    CUENTA_MAX,
  );
  const primera = rows[0];
  return {
    registros: rows.length,
    desde: primera ? (primera.local_day ?? dayInZone(new Date(primera.date!), cal.tz)) : null,
    hasta: primera ? lim.hasta : null,
    tarjetas: nombresDeTarjeta(lookup).size > 0,
    incompleto: truncated,
    calendario: calendarioParaLaPagina(cal),
  };
}

// ─── Elegir varios ─────────────────────────────────────────────────────────────────────────────────────────────

/** Un registro que se puede elegir, con lo que hace falta para contar y para decir qué se borra. */
export interface Elegible {
  id: string;
  dia: string | null;
  importe: number;
  divisa: string;
  /** El importe en tu divisa principal; `null` si no se guardó. */
  en_preferida: number | null;
  /** La pareja de una transferencia: las dos patas son un solo movimiento. */
  par: string | null;
  /** Viene de un grupo: se borra desde el grupo. */
  de_grupo: boolean;
}

const COLS_ELEGIBLE =
  "sync_id,date,local_day,amount,currency_code,amount_in_preferred_currency,preferred_currency_code,balance_adjustment_type,transfer_pair_id,split_expense_id,split_settlement_id,split_lines_raw";
type FilaElegible = Pick<TxRow, "sync_id" | "date" | "local_day" | "amount" | "currency_code" | "amount_in_preferred_currency" | "preferred_currency_code" | "balance_adjustment_type" | "transfer_pair_id" | "split_expense_id" | "split_lines_raw"> & {
  split_settlement_id: string | null;
};

/** Una pata que escribe el puente de Grupos: lleva `of` y no `l` (`isDerivedMarker` y las patas de una venta). */
function escritaPorElPuente(raw: string | null | undefined): boolean {
  if (!raw) return false;
  try {
    const o = JSON.parse(raw) as { of?: unknown; l?: unknown } | null;
    return typeof o?.of === "string" && !Array.isArray(o.l);
  } catch {
    return false;
  }
}
const vieneDeGrupo = (t: Pick<FilaElegible, "split_expense_id" | "split_settlement_id" | "split_lines_raw">) =>
  t.split_expense_id !== null || (t.split_settlement_id ?? null) !== null || escritaPorElPuente(t.split_lines_raw);

/** Las filas del período con los filtros puestos, como las de la lista. */
async function filasDe<T extends { sync_id: string }>(ctx: ToolContext, q: URLSearchParams, columnas: string, extra: string[] = []) {
  const [cal, lookup, ocultos] = await Promise.all([calendarioDe(ctx), loadLookup(ctx), ocultoEnRegistros(ctx)]);
  const lim = limitesDe(q, cal) ?? limites({ tipo: "todo" }, cal);
  const r = await ctx.reader.all<T>(
    "tx_items",
    conY([["select", columnas], NOT_DELETED, ["date", "not.is.null"], ["order", "date.desc,sync_id.desc"]], [...condiciones(q, lookup, lim, cal.tz), ...ocultos, ...extra]),
  );
  return { ...r, cal, lookup };
}

/** `GET /api/registros/seleccion?<filtros>`: todos los registros del período, para «Seleccionar los N» y «Seleccionar día». */
export async function seleccionables(ctx: ToolContext, q: URLSearchParams) {
  const { rows, truncated, cal } = await filasDe<FilaElegible>(ctx, q, COLS_ELEGIBLE);
  const { code } = resolvePreferredCurrency(cal.prefs, rows.map((t) => t.preferred_currency_code));
  const registros: Elegible[] = rows.map((t) => ({
    id: t.sync_id,
    dia: t.local_day ?? (t.date ? dayInZone(new Date(t.date), cal.tz) : null),
    importe: num(t.amount) ?? 0,
    divisa: normalizeCode(t.currency_code ?? "USD") ?? "USD",
    en_preferida: (t.preferred_currency_code ?? "").toUpperCase() === code ? num(t.amount_in_preferred_currency) : null,
    par: t.balance_adjustment_type === "transfer" ? (t.transfer_pair_id?.trim().toUpperCase() ?? null) : null,
    de_grupo: vieneDeGrupo(t),
  }));
  return { registros, divisa: code, incompleto: truncated };
}

// ─── Posibles repetidos (`RecordsDuplicateLogic`) ──────────────────────────────────────────────────────────────

export const CRITERIOS = ["monto", "nota", "subcategoria", "fecha"] as const;
export type Criterio = (typeof CRITERIOS)[number];

/** Lo mínimo de un registro para saber si está repetido y cuál se queda. */
export interface Candidato {
  id: string;
  importe: number;
  divisa: string;
  nota: string | null;
  subcategoria: string | null;
  /** El día en tu zona. */
  dia: string;
  /** El instante, para elegir cuál se queda. */
  fecha: string;
  creado: string | null;
  /** `false`: viene de un grupo y no se borra aquí. */
  borrable: boolean;
  cuenta: string | null;
}

/**
 * La firma con los criterios puestos. La cuenta entra SIEMPRE: el mismo almuerzo pagado una vez en efectivo y otra con
 * tarjeta no es una copia, y borrar uno cambiaría el saldo de otra cuenta.
 */
function firma(x: Candidato, por: readonly Criterio[]): string {
  return JSON.stringify([
    x.cuenta ?? "",
    por.includes("monto") ? `${x.importe.toFixed(2)}:${x.divisa}` : null,
    por.includes("nota") ? (x.nota ?? "").trim().toLowerCase() : null,
    por.includes("subcategoria") ? (x.subcategoria ?? "") : null,
    por.includes("fecha") ? x.dia : null,
  ]);
}

const instante = (s: string | null) => (s ? Date.parse(s) || 0 : 0);

/** Los grupos de dos o más, el que se queda delante (`keepsBefore`), del grupo más reciente al más antiguo. */
export function gruposDeRepetidos(candidatos: readonly Candidato[], por: readonly Criterio[]): Candidato[][] {
  if (por.length === 0) return [];
  const grupos = new Map<string, Candidato[]>();
  for (const x of candidatos) {
    const k = firma(x, por);
    grupos.set(k, [...(grupos.get(k) ?? []), x]);
  }
  const antes = (a: Candidato, b: Candidato) =>
    Number(a.borrable) - Number(b.borrable) || instante(a.creado) - instante(b.creado) || instante(a.fecha) - instante(b.fecha) || (a.id < b.id ? -1 : 1);
  const ultima = (g: Candidato[]) => Math.max(...g.map((x) => instante(x.fecha)));
  return [...grupos.values()]
    .filter((g) => g.length > 1)
    .map((g) => g.sort(antes))
    .sort((a, b) => ultima(b) - ultima(a) || (a[0]!.id < b[0]!.id ? -1 : 1));
}

/** Se queda el primero de cada grupo; lo que viene de un grupo de Compartido no se borra y se cuenta. */
export function planDeQuitar(grupos: readonly Candidato[][]): { quitar: string[]; de_grupo: number } {
  const sobran = grupos.flatMap((g) => g.slice(1));
  return { quitar: sobran.filter((x) => x.borrable).map((x) => x.id), de_grupo: sobran.filter((x) => !x.borrable).length };
}

/**
 * `GET /api/registros/repetidos?por=monto,nota,subcategoria,fecha&<filtros>`: los posibles repetidos dentro de lo que se está
 * viendo, sin transferencias ni ajustes (su pareja es legítima), y cuáles quitaría «Quitar repetidos».
 */
export async function repetidos(ctx: ToolContext, q: URLSearchParams) {
  const por = lados(q, "por", (v) => (CRITERIOS as readonly string[]).includes(v)).si as Criterio[];
  const { rows, truncated, cal } = await filasDe<TxRow & { created_at: string | null; split_settlement_id: string | null }>(
    ctx,
    q,
    `${COLS_ELEGIBLE},note,subcategory_ref,account_ref,created_at`,
    ["balance_adjustment_type.is.null"],
  );
  const grupos = gruposDeRepetidos(
    rows.map((t) => ({
      id: t.sync_id,
      importe: num(t.amount) ?? 0,
      divisa: normalizeCode(t.currency_code ?? "USD") ?? "USD",
      nota: t.note,
      subcategoria: t.subcategory_ref,
      dia: t.local_day ?? dayInZone(new Date(t.date!), cal.tz),
      fecha: t.date!,
      creado: t.created_at,
      borrable: !vieneDeGrupo(t),
      cuenta: t.account_ref,
    })),
    por,
  );
  // Las filas, como las de la lista: las arma `buscar_movimientos`.
  const idsDeGrupos = grupos.flatMap((g) => g.map((x) => x.id));
  let pedidos: string[] = [];
  const captura = new Map<string, FilaDelArchivo>();
  const lector = conCondiciones(ctx, () => [dentro("sync_id", pedidos)], captura, COLUMNAS_DE_GRUPO);
  const lookup = idsDeGrupos.length > 0 ? await loadLookup(lector) : null;
  const filas = new Map<string, unknown>();
  for (let i = 0; i < idsDeGrupos.length; i += 200) {
    pedidos = idsDeGrupos.slice(i, i + 200);
    const r = (await buscarMovimientos.run(lector, { limite: 200 })) as { movimientos: { id: string }[] };
    for (const m of await conMarcas(ctx, r.movimientos, r.movimientos.flatMap((m) => captura.get(m.id) ?? []), lookup!)) filas.set(m.id, m);
  }
  return {
    grupos: grupos.map((g) => g.map((x) => filas.get(x.id)).filter((m) => m !== undefined)).filter((g) => g.length > 1),
    ...planDeQuitar(grupos),
    incompleto: truncated,
  };
}

// ─── «Últimos registros» del Panel ─────────────────────────────────────────────────────────────────────────────

const ULTIMOS = 5;
const POR_REGISTRO: [string, string] = ["order", "created_at.desc.nullslast,sync_id.desc"];

/**
 * `GET /api/panel/ultimos?periodo=…&<filtros>`: los cinco que se registraron más recientemente, dentro del período y con los
 * filtros del Panel. Port de `PanelViewModel.calculateLatestRecordsWidget`: manda cuándo se apuntó, no la fecha del gasto, y
 * no entran los traspasos, los ajustes de saldo ni lo que no tiene cuenta. Lo de tus grupos, como en Estadísticas. En «Solo gastos», el Panel pide `tipo=gasto`.
 */
export async function ultimosRegistros(ctx: ToolContext, q: URLSearchParams) {
  let extra: string[] = [];
  const captura = new Map<string, FilaDelArchivo>();
  const lector = conCondiciones(paraEstadisticas(ctx), () => extra, captura, COLUMNAS_DE_GRUPO);
  // La fila la arma `buscar_movimientos`, que ordena por la fecha del gasto: aquí solo cambia el orden.
  const leer = lector.reader.one.bind(lector.reader);
  lector.reader.one = ((tabla: string, params: [string, string][], limite: number) =>
    leer(tabla, tabla === "tx_items" ? params.map((p) => (p[0] === "order" ? POR_REGISTRO : p)) : params, limite)) as YalaReader["one"];
  const [cal, lookup] = await Promise.all([calendarioDe(lector), loadLookup(lector)]);
  const lim = limitesDe(q, cal) ?? limites({ tipo: "mes" }, cal);
  extra = [...condiciones(q, lookup, lim, cal.tz), "balance_adjustment_type.is.null", "account_ref.not.is.null"];
  const { movimientos } = (await buscarMovimientos.run(lector, { limite: ULTIMOS })) as { movimientos: { id: string }[] };
  return { movimientos: await conMarcas(ctx, movimientos, movimientos.flatMap((m) => captura.get(m.id) ?? []), lookup) };
}

// ─── «Te queda» y lo gastado de cada día ───────────────────────────────────────────────────────────────────────

export async function resumenRegistros(ctx: ToolContext, q: URLSearchParams) {
  const [cal, lookup, ocultos] = await Promise.all([calendarioDe(ctx), loadLookup(ctx), ocultoEnRegistros(ctx)]);
  const { tz, prefs } = cal;
  const lim = limitesDe(q, cal) ?? limites({ tipo: "todo" }, cal);
  const txs = await ctx.reader.all<TxRow>(
    "tx_items",
    conY([["select", COLUMNS.tx], NOT_DELETED, ["date", "not.is.null"], ["order", "date.desc,sync_id.desc"]], [...condiciones(q, lookup, lim, tz), ...ocultos]),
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

  // Lo gastado y lo que entró cada día: la misma regla, por días (`DailySpendingCalculator.dayTotals`), con tu parte de
  // un gasto de grupo y la acumulación con signo (una devolución resta). El calendario pinta las dos.
  const gastado: Record<string, number> = {};
  const entro: Record<string, number> = {};
  /** Cuántos se ven cada día, sumen o no: el recuento de la cabecera de mes y hasta dónde llega el calendario. */
  const cuantos: Record<string, number> = {};
  for (const tx of txs.rows) {
    const dia = txDay(tx, tz);
    if (dia) cuantos[dia] = (cuantos[dia] ?? 0) + 1;
  }
  for (const tx of suman) {
    const dia = eligibleForStats(tx, lookup, today, tz);
    if (!dia || groups.isSuppressed(tx)) continue;
    const v = preferredAmount(tx, code, rates, groups);
    if (!v) continue;
    if (isIncomeOf(categoryOf(lookup, tx), tx)) entro[dia] = (entro[dia] ?? 0) + v.value;
    else gastado[dia] = (gastado[dia] ?? 0) - v.value;
  }
  for (const d of Object.keys(gastado)) gastado[d] = round2(gastado[d]!);
  for (const d of Object.keys(entro)) entro[d] = round2(entro[d]!);

  return {
    divisa: s.divisa,
    ingresos: s.ingresos,
    gastos: s.gastos,
    neto: s.neto,
    aproximado: s.aproximado_detalle,
    /** Los que se ven en la lista, también los que no suman (transferencias, ajustes y lo que no tiene cuenta). */
    registros: txs.rows.length,
    dias: gastado,
    /** Lo que entró cada día, con la misma regla (los puntos del calendario). */
    entradas: entro,
    cuantos,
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
      .map((a) => ({ id: a.sync_id, nombre: a.name ?? "", divisa: a.currency_code, archivada: a.is_archived === true, color: hexColor((a as { color_hex?: unknown }).color_hex), ...(a.is_system_account === true ? { sistema: true } : {}) }))
      .sort((a, b) => Number(a.archivada) - Number(b.archivada) || porNombre(a, b)),
    categorias: cats.categorias,
    etiquetas: [...lookup.tags.values()].map((t) => ({ id: t.sync_id, nombre: t.name ?? "" })).sort(porNombre),
    divisas: [...new Set([...deCuentas, ...otras])].sort(),
  };
}

// ─── Las columnas del archivo (`exportar=1`) ───────────────────────────────────────────────────────────────────

/** Lo que el archivo de la app escribe y la fila de la web no trae (`TransactionsExportService.makeCSVData`). */
const COLUMNAS_DEL_ARCHIVO = "exchange_rate,split_total_amount,split_type,split_my_value,split_divisor";

type FilaDelArchivo = TxRow & {
  exchange_rate?: number | string | null;
  split_total_amount?: number | string | null;
  split_type?: string | null;
  split_my_value?: number | string | null;
  split_divisor?: number | string | null;
  split_settlement_id?: string | null;
  split_group_zone_id?: string | null;
};

/** El nombre de la tarjeta de cada cuenta que es parte de una con varias monedas (`AccountCardIndex.cardNamesByMember`). */
export function nombresDeTarjeta(lookup: Lookup): Map<string, string> {
  const cuentas = [...lookup.accounts.values()];
  const nombres = new Map(cuentas.map((a) => [a.sync_id.toLowerCase(), a.name?.trim() ?? ""]));
  const out = new Map<string, string>();
  for (const [id, rol] of resolveLines(cuentas.map(lineNode))) {
    if (rol.kind === "principal") for (const x of [id, ...rol.lineIds]) out.set(x, nombres.get(id) ?? "");
  }
  return out;
}

/** Las celdas de una fila que la página no puede armar sola. Vacías como en la app cuando no aplican. */
export interface ColumnasDelArchivo {
  /** La tarjeta con varias monedas de su cuenta (REG-53). */
  card: string;
  time: string;
  exchange_rate: string;
  rate_currency: string;
  split_total: string;
  split_portion: string;
  need: string;
  kind: string;
  transfer_id: string;
  /** La unión de un gasto con sus devoluciones: la misma en todos ellos. */
  refund_id: string;
}

const RELOJ = new Map<string, Intl.DateTimeFormat>();
/** «HH:mm:ss» del instante en la zona de la persona; vacío sin fecha. */
export function horaEn(iso: string | null, tz: string): string {
  if (!iso) return "";
  const ms = Date.parse(iso);
  if (!Number.isFinite(ms)) return "";
  const f = RELOJ.get(tz) ?? new Intl.DateTimeFormat("en-GB", { timeZone: tz, hour: "2-digit", minute: "2-digit", second: "2-digit", hourCycle: "h23" });
  RELOJ.set(tz, f);
  return f.format(new Date(ms));
}

/** Hasta 15 cifras significativas, sin separador de miles ni notación científica (`exchangeRateCells`). */
export function numeroSinExponente(v: number): string {
  const f = new Intl.NumberFormat("en-US", { useGrouping: false, maximumSignificantDigits: 15 });
  return f.format(v);
}

const NECESIDAD_DEL_ARCHIVO: Record<string, string> = { esencial: "essential", prioritaria: "priority", opcional: "optional", sin_clasificacion: "unclassified" };
const CLASE_DEL_ARCHIVO: Record<string, string> = { initial_balance: "initial_balance", adjustment: "adjustment", transfer: "transfer", receivable: "receivable" };

/** `splitPortionDescription`: «50%», «1/3», «2/5» o «12.50». */
export function porcionDelReparto(tipo: string | null | undefined, mia: number | null, divisor: number | null): string {
  if (!tipo || mia === null) return "";
  if (tipo === "percentage") return `${mia === Math.round(mia) ? String(Math.trunc(mia)) : mia.toFixed(1)}%`;
  if (tipo === "equal") return `1/${Math.trunc(mia)}`;
  if (tipo === "shares") return divisor === null ? "" : `${Math.trunc(mia)}/${Math.trunc(divisor)}`;
  if (tipo === "exact") return mia.toFixed(2);
  return "";
}

export function columnasDelArchivo(f: FilaDelArchivo, lookup: Lookup, tz: string, tarjetas: ReadonlyMap<string, string> = nombresDeTarjeta(lookup)): ColumnasDelArchivo {
  const moneda = normalizeCode(f.currency_code ?? "USD") ?? "";
  const destino = normalizeCode(f.preferred_currency_code ?? "PEN") ?? "";
  const tasa = Math.abs(num(f.exchange_rate) ?? 0);
  const conTasa = moneda !== destino && f.is_exchange_rate_provisional !== true && Number.isFinite(tasa) && tasa > 0;
  const total = num(f.split_total_amount);
  const ajuste = f.balance_adjustment_type;
  const clase = ajuste && CLASE_DEL_ARCHIVO[ajuste] ? CLASE_DEL_ARCHIVO[ajuste]! : isIncomeOf(categoryOf(lookup, f), f) ? "income" : "expense";
  return {
    card: tarjetas.get(f.account_ref?.toLowerCase() ?? "") ?? "",
    time: horaEn(f.date, tz),
    exchange_rate: conTasa ? numeroSinExponente(tasa) : "",
    rate_currency: conTasa ? destino : "",
    split_total: total === null ? "" : total.toFixed(2),
    split_portion: porcionDelReparto(f.split_type, num(f.split_my_value), num(f.split_divisor)),
    // Solo si la persona cambió la necesidad de ESE registro (`exportNeedCode`).
    need: f.need_override ? (NECESIDAD_DEL_ARCHIVO[f.need_override] ?? "unclassified") : "",
    kind: clase,
    transfer_id: ajuste === "transfer" ? (f.transfer_pair_id ?? "") : "",
    refund_id: ajuste ? "" : (f.refund_bag_id ?? ""),
  };
}

// ─── El detalle de un registro (`id=…&detalle=1`) ──────────────────────────────────────────────────────────────

/**
 * Lo que el detalle de la app (`TransactionDetailSheet`) enseña y la fila no trae. Cada parte se lee aparte: si a la nube
 * le falta una columna de 2.4 o un permiso, esa parte sale `null` y el resto llega.
 */
export interface DetalleRegistro {
  /** «HH:mm:ss» en tu zona; `null` sin fecha o a medianoche exacta (un registro de solo fecha). */
  hora: string | null;
  /** Origen y destino de una transferencia. Una pareja que no está o no se distingue: solo el lado propio. */
  transferencia: { origen: string | null; destino: string | null } | null;
  /** «Tipo de cambio»: el importe en tu divisa y la tasa, o que no hay tasa de ese día. */
  conversion: { importe: number; divisa: string; tasa: number; provisional?: true } | { sin_tasa: true; divisa: string } | null;
  /** «Pagaste · Tu parte · Te deben», en la divisa del registro (`GroupExpenseBreakdownLogic`). */
  reparto: { pagaste: number | null; tu_parte: number; te_deben: number | null } | null;
  /** «Monto total» de un reparto sin las patas a la vista. */
  monto_total: number | null;
  cuotas: { cuotas: number; estado: EstadoCompra } | null;
  /**
   * Lo que se puede pasar a cuotas desde aquí (`TransactionDetailSheet.offersInstallments`): un gasto suelto de una tarjeta de
   * crédito, o una parte de lo que debe su saldo inicial.
   */
  a_cuotas: { que: "compra" | "saldo"; tarjeta: string; monto: number } | null;
  pago_planificado: string | null;
  metas: string[];
  /** Lo que la hoja de editar necesita y la fila no trae (YAL-849). */
  edicion: EdicionDeRegistro;
  /** Solo en una devolución guardada: el id del gasto al que está unida (YAL-930). */
  devolucion_de?: string;
  /** El gasto de una devolución, con su día: el que nombra su detalle (YAL-931). */
  gasto?: { id: string; fecha: string | null };
  /** «Mi parte» de un gasto con devoluciones, y cuáles son. */
  mi_parte?: MiParteDelGasto;
}

/** Una pata de una transferencia, para editar las dos a la vez. */
export interface PataEditable {
  id: string;
  cuenta: string | null;
  importe: number;
  divisa: string | null;
  nota: string | null;
}

export interface EdicionDeRegistro {
  /**
   * `todo`, un gasto o un ingreso tuyo; `transferencia`; `ajuste`; `pagado`, un gasto de grupo que pagaste tú (cuenta,
   * categoría y etiquetas); `parte`, tu parte de uno que pagó otro (categoría y etiquetas); `nada`, se cambia en el grupo.
   */
  clase: "todo" | "transferencia" | "ajuste" | "pagado" | "parte" | "nada";
  /** Tu parte va partida en líneas: la categoría sale de ellas y no se cambia suelta. */
  receta: boolean;
  /** El monto de este ajuste se cambia desde su cuenta. */
  monto_en_su_cuenta: boolean;
  etiquetas: string[];
  /** La necesidad puesta a mano; `null`: la de su categoría. */
  necesidad: string | null;
  parte: Parte | null;
  transferencia: { sale: PataEditable; entra: PataEditable } | null;
  /** El grupo del que viene. */
  grupo: string | null;
}

type FilaDelDetalle = TxRow & {
  exchange_rate?: number | string | null;
  split_total_amount?: number | string | null;
  installment_count?: number | null;
  installment_annual_rate?: number | string | null;
  installment_first_due_date?: string | null;
  /** web8_02: cuántas de las últimas se adelantaron. Falta mientras la nube no tenga la columna. */
  installment_prepaid_count?: number | null;
  meta_ref?: string | null;
  split_type?: string | null;
  split_my_value?: number | string | null;
  split_divisor?: number | string | null;
  split_settlement_id?: string | null;
  split_group_zone_id?: string | null;
};

// `meta_ref` ya viene en `COLUMNS.tx` (y el lector la quita si la nube no la tiene).
const NUEVAS = "installment_count,installment_annual_rate,installment_first_due_date";
const DE_SIEMPRE = ",exchange_rate,split_total_amount,split_type,split_my_value,split_divisor,split_settlement_id,split_group_zone_id";

/**
 * Lee compras en cuotas con cuántas se adelantaron (`leer` recibe lo que se suma al `select`). Solo si la nube aún no tiene
 * esa columna (42703) o no la deja leer (42501) relee sin ella; otro fallo sale como fallo: releer daría por no adelantado
 * lo que sí se adelantó.
 */
export function conAdelantadas<T>(leer: (extra: string) => Promise<T>): Promise<T> {
  return leer(",installment_prepaid_count").catch((e: unknown) => {
    if (faltaColumna(e)) return leer("");
    throw e;
  });
}

/** La nube aún no tiene la columna (42703) o no la deja leer (42501). Cualquier otro fallo no quiere decir que no haya datos. */
export const faltaColumna = (e: unknown): boolean => e instanceof UpstreamError && /42703|42501/.test(e.message);

async function filaDelDetalle(ctx: ToolContext, id: string): Promise<FilaDelDetalle | null> {
  const leer = async (select: string) =>
    (await ctx.reader.one<FilaDelDetalle>("tx_items", [["select", select], NOT_DELETED, ["sync_id", `eq.${id}`]], 1))[0] ?? null;
  for (const extra of [`${DE_SIEMPRE},${NUEVAS}`, DE_SIEMPRE, ""]) {
    try {
      const select = `${COLUMNS.tx}${extra}`;
      return await (extra.endsWith(NUEVAS) ? conAdelantadas((mas) => leer(select + mas)) : leer(select));
    } catch (e) {
      if (extra === "") throw e;
    }
  }
  return null;
}

/** Una marca de línea de tu parte (`GroupSplitLinesBridgeLogic.isDerivedMarker`): `{"v":1,"of":"<id>"}` sin `k` ni `l`. */
export function esLineaDeTuParte(raw: string | null | undefined): boolean {
  if (!raw) return false;
  try {
    const o = JSON.parse(raw) as { v?: unknown; of?: unknown; k?: unknown; l?: unknown };
    if (typeof o.v !== "number" || o.v < 1 || typeof o.of !== "string" || o.l !== undefined) return false;
    return o.v > 1 || o.k === undefined;
  } catch {
    return false;
  }
}

/** Una pata de un gasto de grupo: su importe y si vive en una cuenta de sistema. */
export interface Pata {
  importe: number;
  sistema: boolean;
  linea: boolean;
}

/** `GroupExpenseBreakdownLogic.breakdown`, sin cambios de regla. `null` si las patas no explican nada sin inventar. */
export function repartoDe(patas: readonly Pata[]): DetalleRegistro["reparto"] {
  const real = patas.filter((p) => !p.sistema && !p.linea);
  const prestamos = patas.filter((p) => p.sistema && p.importe > 0);
  const costo = patas.filter((p) => p.sistema && p.importe <= 0 && !p.linea);
  const lineas = patas.filter((p) => p.linea && p.sistema).reduce((s, p) => s + p.importe, 0);
  const r2 = (v: number) => round2(v);
  if (real[0]) {
    const debe = prestamos.reduce((s, p) => s + p.importe, 0) + lineas;
    return { pagaste: r2(Math.abs(real[0].importe)), tu_parte: r2(Math.abs(real[0].importe + debe)), te_deben: debe > 0 ? r2(debe) : null };
  }
  if (costo[0]) return { pagaste: null, tu_parte: r2(Math.abs(costo[0].importe + lineas)), te_deben: null };
  return null;
}

/** «Tipo de cambio» (`TransactionDetailSheetLogic.conversionDisplay`). `null` si el registro ya está en tu divisa. */
export function conversionDe(tx: FilaDelDetalle, rates: RateBook): DetalleRegistro["conversion"] {
  const moneda = normalizeCode(tx.currency_code ?? "USD");
  const destino = normalizeCode(tx.preferred_currency_code ?? "PEN");
  if (!moneda || !destino || moneda === destino) return null;
  if (!storedConversionMissing(tx)) {
    // `provisional`: no era la tasa de su día. Al editarlo, la web enseña (y guarda) la del día.
    const provisional = tx.is_exchange_rate_provisional === true ? { provisional: true as const } : {};
    return { importe: round2(num(tx.amount_in_preferred_currency) ?? 0), divisa: destino, tasa: Math.abs(num(tx.exchange_rate) ?? 0), ...provisional };
  }
  // Sin la conversión escrita, solo vale la tasa EXACTA del día del registro: otra cualquiera no es «la de ese día».
  const nativo = num(tx.amount) ?? 0;
  const dia = (tx.date ? utcDateKey(tx.date) : null) ?? tx.local_day;
  const out = dia ? convertOn(Math.abs(nativo), moneda, destino, dia, rates) : null;
  if (!out || out.quality !== "exact" || out.value === 0 || !Number.isFinite(out.value)) return { sin_tasa: true, divisa: destino };
  const valor = nativo < 0 ? -out.value : out.value;
  return { importe: round2(valor), divisa: destino, tasa: Math.abs(out.value / nativo) };
}

/** `Account.type` de una tarjeta de crédito, como lo guarda la app. */
const TARJETA = "Tarjeta de crédito";

/** ¿El monto de este ajuste solo se cambia desde su cuenta? */
export async function montoDesdeSuCuenta(ctx: ToolContext, tx: { sync_id: string; balance_adjustment_type: string | null; account_ref: string | null }): Promise<boolean> {
  if (tx.balance_adjustment_type === "adjustment") {
    const [f] = await ctx.reader.one<{ installment_count: number | null }>("tx_items", [["select", "installment_count"], NOT_DELETED, ["sync_id", `eq.${tx.sync_id}`]], 1);
    return (f?.installment_count ?? null) !== null;
  }
  if (tx.balance_adjustment_type !== "initial_balance" || !tx.account_ref) return false;
  const [a] = await ctx.reader.one<{ type: string | null }>("accounts", [["select", "type"], NOT_DELETED, ["sync_id", `eq.${tx.account_ref}`]], 1);
  return a?.type === TARJETA;
}

function aCuotas(tx: FilaDelDetalle, lookup: Lookup, { clase, receta }: EdicionDeRegistro): DetalleRegistro["a_cuotas"] {
  const cuenta = tx.account_ref ? lookup.accounts.get(tx.account_ref) : undefined;
  const monto = num(tx.amount) ?? 0;
  if (cuenta?.type !== TARJETA || cuenta.is_archived === true || cuenta.is_system_account === true || monto >= 0 || (tx.installment_count ?? null) !== null) return null;
  const que = clase === "todo" && !receta ? "compra" : clase === "ajuste" && tx.balance_adjustment_type === "initial_balance" ? "saldo" : null;
  return que ? { que, tarjeta: cuenta.sync_id.toLowerCase(), monto: Math.abs(monto) } : null;
}

type Pata2 = Pick<TxRow, "sync_id" | "account_ref" | "amount" | "currency_code" | "note">;

/** Qué deja cambiar este registro: `BridgedEditPolicy` de la app. La base lo vuelve a comprobar (`web_record_class`). */
export function edicionDe(tx: FilaDelDetalle, lookup: Lookup, otras: readonly Pata2[], montoEnSuCuenta: boolean): EdicionDeRegistro {
  const cuenta = tx.account_ref ? lookup.accounts.get(tx.account_ref) : undefined;
  const sub = tx.subcategory_ref ? lookup.subcategories.get(tx.subcategory_ref) : undefined;
  const receta = (() => {
    try {
      const l = (JSON.parse(tx.split_lines_raw ?? "null") as { l?: unknown } | null)?.l;
      return Array.isArray(l) && l.length > 0;
    } catch {
      return false;
    }
  })();
  const clase = ((): EdicionDeRegistro["clase"] => {
    if (escritaPorElPuente(tx.split_lines_raw) || tx.split_settlement_id) return "nada";
    if (tx.split_expense_id) {
      if (tx.balance_adjustment_type || !cuenta) return "nada";
      if (cuenta.is_system_account !== true) return "pagado";
      const deSistema = sub?.is_system === true || LOAN_TO_GROUPS_NAMES.includes((sub?.name ?? "").toLowerCase());
      return deSistema ? "nada" : "parte";
    }
    if (tx.split_group_zone_id) return "nada";
    if (tx.transfer_pair_id || tx.balance_adjustment_type === "transfer") return "transferencia";
    if (!tx.balance_adjustment_type) return "todo";
    return tx.balance_adjustment_type === "adjustment" || tx.balance_adjustment_type === "initial_balance" ? "ajuste" : "nada";
  })();
  let transferencia: EdicionDeRegistro["transferencia"] = null;
  if (clase === "transferencia" && otras.length === 1) {
    const pata = (t: Pata2): PataEditable => ({ id: t.sync_id, cuenta: t.account_ref, importe: Math.abs(num(t.amount) ?? 0), divisa: t.currency_code, nota: t.note });
    const [a, b] = [tx as Pata2, otras[0]!];
    const signo = (t: Pata2) => Math.sign(num(t.amount) ?? 0);
    if (signo(a) * signo(b) < 0) transferencia = signo(a) < 0 ? { sale: pata(a), entra: pata(b) } : { sale: pata(b), entra: pata(a) };
  }
  return {
    clase,
    receta,
    monto_en_su_cuenta: montoEnSuCuenta,
    etiquetas: tx.tag_refs ?? [],
    necesidad: tx.need_override,
    parte: clase === "todo" ? parteGuardada(tx.split_type, num(tx.split_total_amount), num(tx.split_my_value), num(tx.split_divisor)) : null,
    transferencia,
    grupo: tx.split_group_zone_id ?? null,
  };
}

async function detalleDe(ctx: ToolContext, id: string, lookup: Lookup, cal: { hoy: string; tz: string }): Promise<DetalleRegistro | null> {
  const tx = await filaDelDetalle(ctx, id);
  if (!tx) return null;
  const { tz } = cal;
  const cuenta = (ref: string | null | undefined) => (ref ? (lookup.accounts.get(ref)?.name ?? null) : null);
  const callar = <T>(p: Promise<T>, si: T): Promise<T> => p.catch(() => si);

  // La hora: medianoche exacta es la de un registro de solo fecha (`DatePicker` de solo fecha), no una hora.
  const reloj = horaEn(tx.date, tz);
  const hora = reloj && reloj !== "00:00:00" ? reloj : null;

  const pareja = tx.transfer_pair_id
    ? callar(
        ctx.reader
          .one<Pata2>("tx_items", [["select", "sync_id,account_ref,amount,currency_code,note"], NOT_DELETED, ["transfer_pair_id", `eq.${tx.transfer_pair_id}`]], 5)
          .then((rows) => rows.filter((r) => r.sync_id !== tx.sync_id)),
        [],
      )
    : Promise.resolve([] as Pata2[]);
  const patas = tx.split_expense_id
    ? callar(
        ctx.reader
          .one<Pick<TxRow, "sync_id" | "amount" | "account_ref" | "balance_adjustment_type" | "split_lines_raw">>(
            "tx_items",
            [["select", "sync_id,amount,account_ref,balance_adjustment_type,split_lines_raw"], NOT_DELETED, ["split_expense_id", `eq.${tx.split_expense_id}`]],
            50,
          )
          .then((r) => r as typeof r | null),
        null,
      )
    : Promise.resolve(null);
  const pago = tx.scheduled_payment_ref
    ? callar(
        ctx.reader
          .one<{ name: string | null }>("scheduled_payments", [["select", "name"], NOT_DELETED, ["sync_id", `eq.${tx.scheduled_payment_ref}`]], 1)
          .then((r) => r[0]?.name?.trim() || null),
        null,
      )
    : Promise.resolve(null);
  const metas = callar(
    ctx.reader
      .one<{ sync_id: string; name: string | null; account_ids_raw: string | null; is_archived: boolean | null }>(
        "savings_goals",
        [["select", "sync_id,name,account_ids_raw,is_archived"], NOT_DELETED],
        200,
      )
      .then((rows) => {
        const uso = metaDeUso(tx.meta_ref);
        const deUso = uso ? rows.filter((m) => m.sync_id.toLowerCase() === uso.toLowerCase()) : [];
        const elegidas = deUso.length > 0 ? deUso : rows.filter((m) => m.is_archived !== true && !!tx.account_ref && cuentasDe(m.account_ids_raw).includes(tx.account_ref.toLowerCase()));
        return elegidas.map((m) => m.name?.trim() ?? "").filter(Boolean);
      }),
    [] as string[],
  );
  const dia = (tx.date ? utcDateKey(tx.date) : null) ?? tx.local_day ?? cal.hoy;
  const tasas = storedConversionMissing(tx) ? callar(loadRates(ctx, addDays(dia, -2), addDays(dia, 2)), buildRateBook([])) : Promise.resolve(buildRateBook([]));

  // Si no se sabe, el monto se cambia desde su cuenta: es lo que no rompe nada.
  const enSuCuenta = tx.balance_adjustment_type && tx.balance_adjustment_type !== "transfer" ? callar(montoDesdeSuCuenta(ctx, tx), true) : Promise.resolve(false);

  // Un fallo aquí no se calla: la hoja de editar trataría la devolución como un gasto.
  const deGasto = gastoDeLaDevolucion(ctx, tx);
  // Este sí: sin él, el detalle enseña lo de siempre.
  const deUnion = callar(unionDelDetalle(ctx, tx, lookup, tz), null);

  const [otras, legs, nombreDelPago, deMetas, rates, montoEnSuCuenta, devolucionDe, union] = await Promise.all([pareja, patas, pago, metas, tasas, enSuCuenta, deGasto, deUnion]);

  let transferencia: DetalleRegistro["transferencia"] = null;
  if (tx.transfer_pair_id || tx.balance_adjustment_type === "transfer") {
    const otra = otras.length === 1 ? cuenta(otras[0]!.account_ref) : null;
    const propia = cuenta(tx.account_ref);
    transferencia = (num(tx.amount) ?? 0) < 0 ? { origen: propia, destino: otra } : { origen: otra, destino: propia };
  }

  let reparto: DetalleRegistro["reparto"] = null;
  if (legs && legs.length > 0) {
    reparto = repartoDe(
      legs
        // La recarga de una línea (una transferencia) y lo cobrado de una venta no son patas del gasto.
        // Una recarga de tu parte partida en líneas va como transferencia y sigue siendo tu parte, como en la app.
        .filter((l) => (!l.balance_adjustment_type || l.balance_adjustment_type === "transfer") && !isCollectedLeg(l.split_lines_raw))
        .map((l) => ({
          importe: num(l.amount) ?? 0,
          sistema: (l.account_ref ? lookup.accounts.get(l.account_ref)?.is_system_account : false) === true,
          linea: esLineaDeTuParte(l.split_lines_raw),
        })),
    );
  }
  const total = num(tx.split_total_amount);
  const edicion = edicionDe(tx, lookup, otras, montoEnSuCuenta);

  const t = terminos(num(tx.amount), tx.installment_count ?? null, num(tx.installment_annual_rate), tx.installment_first_due_date ? dayInZone(tx.installment_first_due_date, tz) : null, tx.installment_prepaid_count ?? null);

  return {
    hora,
    transferencia,
    conversion: conversionDe(tx, rates),
    reparto,
    monto_total: reparto === null && total !== null ? round2(total) : null,
    cuotas: t ? { cuotas: t.cuotas, estado: estadoDeCompra(t, cal.hoy) } : null,
    a_cuotas: aCuotas(tx, lookup, edicion),
    pago_planificado: nombreDelPago,
    metas: deMetas,
    edicion,
    ...(devolucionDe ? { devolucion_de: devolucionDe } : {}),
    ...union,
  };
}
