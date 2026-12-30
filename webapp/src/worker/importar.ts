/**
 * Importar registros desde un archivo CSV o Excel, directo a la nube personal (paridad web 1/9). Lo importado entra en
 * los saldos al momento y baja al iPhone en su siguiente sincronización, como lo que se crea a mano.
 *
 * El archivo NO viaja: la página lo lee (`client/app/importarArchivo.ts`) y el Worker no acepta cuerpos de más de 4 KB.
 * Dos rutas:
 *
 *  - `POST /api/importar/previsualizar` `{cabeceras, muestra, desde?, hasta?}`: sugiere qué columna es cada dato
 *    (`sugerirColumnas`, la misma de la página) y, con un rango de días, devuelve las huellas de lo que ya hay en él
 *    (`huella`: día, importe, moneda, cuenta y nota, como `ImportDuplicateLogic` de la app). La página marca con ellas
 *    los duplicados, contando. No escribe nada.
 *  - `POST /api/importar/confirmar` `{cuentas, subs, filas}`: un lote de hasta 25 filas (`armarLotes`). Cada fila se
 *    guarda con `web_upsert_tx_item` y el grupo de coherencia `money` entero (`grupoMoney`, la tasa del día UTC), con
 *    la misma fecha, validación y empaquetado que «Nuevo registro» (`escrituraMovimientos.ts`). El id lo pone la página:
 *    si ya existe (un lote reintentado), la fila sale como `ya_estaba` y no se toca.
 *
 * Desde YAL-822 un archivo exportado por Yala entra con el mismo resultado que en el iPhone:
 *
 *  - Cada fila puede llevar un octavo dato con lo que el archivo trae de más (`ExtrasDeFila`): la hora, las etiquetas, la tasa
 *    fija, la necesidad y qué es (saldo inicial, ajuste o transferencia sin pareja).
 *  - El saldo inicial se guarda como tal (`web_set_initial_balance`): uno por cuenta, y otro distinto no se pisa.
 *  - Las transferencias emparejadas van en `transferencias` y se guardan con sus dos patas juntas (`web_create_transfer`).
 *  - Los ajustes de saldo y las transferencias sin pareja necesitan web9_03 en la nube (`web_import_special`). `previsualizar` con
 *    `capacidades` le dice a la página si está; sin ella, las deja fuera y lo explica.
 *  - `capacidades` trae también las cuentas a las que no se importa, archivadas y la de Grupos (`cerradas`, YAL-865): la página no
 *    las tiene y propondría crear otra con el mismo nombre.
 *  - Una devolución (un importe contrario a su categoría) conserva su signo, y se admite cualquier fecha desde 1900: el archivo
 *    puede traer años enteros.
 *
 * Una fila que no vale (cuenta archivada o ajena, subcategoría que no es tuya, fecha futura) sale con su campo y
 * el resto sigue. Lo que afecta a toda la cuenta para: la cuenta volviendo a iCloud (409 `cuenta_en_reversa`), la
 * escritura apagada, sin permiso, el límite o la nube caída. Si ya se guardó algo del lote, 200 con `detenido` y lo
 * hecho, para que la página lo cuente; si no, el error tal cual.
 */
import { COLUMNS, NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, txDay, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import type { RateBook } from "../../../shared-core/src/logic/fx";
import { num, type AccountRow } from "../../../shared-core/src/logic/types";
import { loadPrefs, loadRates, loadTxInRange, resolvePreferredCurrency, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { huella, LOTE_MAX_FILAS, NECESIDADES, NOTA_IMPORTADA_MAX, sugerirColumnas, type ExtrasDeFila } from "../client/app/importarArchivo";
import { subDelAjuste } from "./escrituraCatalogos";
import { empaquetar, respuestaDeError, type EscrituraError } from "./escrituraPersonal";
import { claveDe, contexto, grupoMoney, instanteDe, instanteGuardable, KNOWN_CURRENCIES, leerDatos, subcategoriasDeTransferencia, type Contexto, type DatosMovimiento } from "./escrituraMovimientos";
import { agrupar } from "./lecturas/cuentas";
import { horaEn } from "./lecturas/registros";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
/** Lo más antiguo que se importa, como `ImportDateLogic.parseDay` de la app. */
const FECHA_MINIMA = "1900-01-01";
const HORA_RE = /^([01]\d|2[0-3]):([0-5]\d):([0-5]\d)$/;
const entrada = (campo: string) => ({ ok: false as const, error: "invalid" as const, campo });

// ─── Previsualizar ──────────────────────────────────────────────────────────────────────────────────────────────

const textos = (v: unknown, max: number, largo: number): string[] | null =>
  Array.isArray(v) && v.length <= max && v.every((x) => typeof x === "string" && x.length <= largo) ? (v as string[]) : null;

/** Días entre dos «AAAA-MM-DD». */
const diasEntre = (a: string, b: string) => (Date.parse(`${b}T00:00:00Z`) - Date.parse(`${a}T00:00:00Z`)) / 86_400_000;

async function previsualizar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = (p.cuerpo ?? {}) as Record<string, unknown>;
  if (typeof b !== "object" || Array.isArray(b)) return entrada("cuerpo");
  const cabeceras = textos(b.cabeceras ?? [], 60, 80);
  if (!cabeceras) return entrada("cabeceras");
  const muestra: string[][] = [];
  if (b.muestra !== undefined) {
    if (!Array.isArray(b.muestra) || b.muestra.length > 10) return entrada("muestra");
    for (const f of b.muestra) {
      const fila = textos(f, 60, 80);
      if (!fila) return entrada("muestra");
      muestra.push(fila);
    }
  }
  const body: Record<string, unknown> = { sugerencia: sugerirColumnas(cabeceras, muestra) };
  if (b.desde !== undefined || b.hasta !== undefined) {
    const { desde, hasta } = b;
    if (typeof desde !== "string" || typeof hasta !== "string" || !DAY_RE.test(desde) || !DAY_RE.test(hasta)) return entrada("rango");
    const span = diasEntre(desde, hasta);
    // Un archivo puede traer años enteros, y un año de dos cifras puede ser del siglo pasado.
    if (!Number.isFinite(span) || span < 0 || desde < FECHA_MINIMA) return entrada("rango");
    const prefs = loadPrefs(p.lector);
    const { tz } = await zoneOf(p.lector, {}, prefs);
    const txs = await loadTxInRange(p.lector, desde, hasta, tz);
    const preferida = resolvePreferredCurrency(await prefs, []).code;
    const huellas: string[] = [];
    for (const t of txs.rows) {
      const d = txDay(t, tz);
      const importe = num(t.amount);
      if (!d || d < desde || d > hasta || importe === null || !t.account_ref) continue;
      huellas.push(huella({ dia: d, importe, divisa: t.currency_code ?? preferida, cuenta: t.account_ref, nota: t.note }));
    }
    // El saldo inicial que ya tiene cada cuenta, esté o no en el rango: uno por cuenta, y otro distinto no se pisa.
    const saldos: Record<string, number> = {};
    const iniciales = await p.lector.reader.all<{ account_ref: string | null; amount: number | string | null }>("tx_items", [
      ["select", "account_ref,amount"],
      NOT_DELETED,
      ["balance_adjustment_type", "eq.initial_balance"],
      ["order", "sync_id.asc"],
    ]);
    for (const t of iniciales.rows) {
      const importe = num(t.amount);
      if (t.account_ref && importe !== null) saldos[t.account_ref.toLowerCase()] = importe;
    }
    Object.assign(body, { huellas, truncado: txs.truncated, saldos });
  }
  if (b.capacidades === true) {
    const [cuentas, especiales] = await Promise.all([
      p.lector.reader.all<AccountRow>("accounts", [["select", COLUMNS.accounts], NOT_DELETED, ["order", "sync_id.asc"]]),
      p.rpc("web_import_special_ready", {}),
    ]);
    // Las tarjetas con líneas en otras divisas: una fila en dólares de «Visa» va a su línea en dólares.
    const tarjetas = agrupar(cuentas.rows)
      .filter((g) => g.lineas.length > 0)
      .map((g) => [g.cuenta, ...g.lineas].map((a) => a.sync_id.toLowerCase()));
    // A una archivada o a la de Grupos no se importa, y tampoco se crea otra con su nombre (`ImportAccountResolver.unavailable`).
    const cerradas = cuentas.rows
      .filter((a) => a.is_archived === true || a.is_system_account === true)
      .map((a) => ({ id: a.sync_id, nombre: a.name?.trim() ?? "", divisa: a.currency_code }));
    Object.assign(body, { tarjetas, cerradas, especiales: especiales.ok && especiales.value.ready === true });
  }
  return { ok: true, status: 200, body };
}

// ─── Confirmar un lote ─────────────────────────────────────────────────────────────────────────────────────────

interface FilaLote {
  id: string;
  fecha: string;
  importe: number;
  cuenta: string;
  subcategoria: string | null;
  nota: string;
  divisa: string | null;
  extras: ExtrasDeFila;
  etiquetas: string[];
}
type Pareja = { par: string; salida: FilaLote; entrada: FilaLote };

/** Lo que una fila trae de más, comprobado; `null` si algo no tiene su forma. */
function leerExtras(v: unknown, etiquetas: number): ExtrasDeFila | null {
  if (v === undefined) return {};
  if (!v || typeof v !== "object" || Array.isArray(v)) return null;
  const { k, h, z, e, r, m, n } = v as Record<string, unknown>;
  if (k !== undefined && k !== "saldo" && k !== "ajuste" && k !== "suelta") return null;
  if (h !== undefined && (typeof h !== "string" || !HORA_RE.test(h))) return null;
  if (z !== undefined && (!Number.isInteger(z) || Math.abs(z as number) > 14 * 60 + 59)) return null;
  if (e !== undefined && (!Array.isArray(e) || e.length > 20 || !e.every((x) => Number.isInteger(x) && x >= 0 && x < etiquetas))) return null;
  if (r !== undefined && (typeof r !== "number" || !Number.isFinite(r) || r <= 0 || r > 1e9)) return null;
  if (m !== undefined && (typeof m !== "string" || !/^[A-Z]{3}$/.test(m))) return null;
  if (n !== undefined && !(NECESIDADES as readonly unknown[]).includes(n)) return null;
  return v as ExtrasDeFila;
}

/** El lote, validado en su forma. Las reglas de cada fila las pone después `leerDatos`, como en «Nuevo registro». */
function leerLote(cuerpo: unknown): { ok: true; filas: FilaLote[]; parejas: Pareja[] } | ReturnType<typeof entrada> {
  if (!cuerpo || typeof cuerpo !== "object" || Array.isArray(cuerpo)) return entrada("cuerpo");
  const b = cuerpo as Record<string, unknown>;
  const ids = (v: unknown, campo: string) =>
    Array.isArray(v) && v.length <= LOTE_MAX_FILAS && v.every((x) => typeof x === "string" && UUID_RE.test(x)) ? (v as string[]).map((x) => x.toLowerCase()) : campo;
  const cuentas = ids(b.cuentas, "cuentas");
  if (typeof cuentas === "string") return entrada(cuentas);
  const subs = ids(b.subs ?? [], "subs");
  if (typeof subs === "string") return entrada(subs);
  const etiquetas = Array.isArray(b.etiquetas ?? []) && ((b.etiquetas ?? []) as unknown[]).length <= 100 && ((b.etiquetas ?? []) as unknown[]).every((x) => typeof x === "string" && UUID_RE.test(x)) ? ((b.etiquetas ?? []) as string[]).map((x) => x.toLowerCase()) : null;
  if (!etiquetas) return entrada("etiquetas");
  const sueltas = b.filas ?? [];
  const pares = b.transferencias ?? [];
  if (!Array.isArray(sueltas) || !Array.isArray(pares) || sueltas.length + pares.length === 0 || sueltas.length + 2 * pares.length > LOTE_MAX_FILAS) return entrada("filas");
  const vistos = new Set<string>();
  const leerFila = (f: unknown): FilaLote | ReturnType<typeof entrada> => {
    if (!Array.isArray(f) || (f.length !== 7 && f.length !== 8)) return entrada("filas");
    const [id, fecha, importe, ci, si, nota, divisa, mas] = f as unknown[];
    const extras = leerExtras(mas, etiquetas.length);
    if (!extras) return entrada("filas");
    if (typeof id !== "string" || !UUID_RE.test(id) || vistos.has(id.toLowerCase())) return entrada("filas");
    if (typeof fecha !== "string" || typeof importe !== "number" || typeof nota !== "string" || typeof divisa !== "string") return entrada("filas");
    if (!Number.isInteger(ci) || (ci as number) < 0 || (ci as number) >= cuentas.length) return entrada("filas");
    if (!Number.isInteger(si) || (si as number) < -1 || (si as number) >= subs.length) return entrada("filas");
    if ([...nota].length > NOTA_IMPORTADA_MAX || divisa.length > 3) return entrada("filas");
    vistos.add(id.toLowerCase());
    return {
      id: id.toLowerCase(),
      fecha,
      importe,
      cuenta: cuentas[ci as number]!,
      subcategoria: (si as number) >= 0 ? subs[si as number]! : null,
      nota,
      divisa: divisa || null,
      extras,
      etiquetas: [...new Set((extras.e ?? []).map((i) => etiquetas[i]!))],
    };
  };
  const filas: FilaLote[] = [];
  for (const f of sueltas) {
    const fila = leerFila(f);
    if ("ok" in fila) return fila;
    filas.push(fila);
  }
  const parejas: Pareja[] = [];
  for (const t of pares) {
    if (!Array.isArray(t) || t.length !== 3 || typeof t[0] !== "string" || !UUID_RE.test(t[0])) return entrada("transferencias");
    const salida = leerFila(t[1]);
    if ("ok" in salida) return salida;
    const llegada = leerFila(t[2]);
    if ("ok" in llegada) return llegada;
    if (!(salida.importe < 0 && llegada.importe > 0) || salida.cuenta === llegada.cuenta) return entrada("transferencias");
    parejas.push({ par: t[0].toUpperCase(), salida, entrada: llegada });
  }
  return { ok: true, filas, parejas };
}

interface CuentaFila {
  sync_id: string;
  currency_code: string | null;
  is_archived: boolean | null;
}

/** Las subcategorías del lote con su categoría y si es de ingresos. */
async function leerSubcategorias(ctx: ToolContext, ids: string[]): Promise<Map<string, { categoria: string; esIngreso: boolean }>> {
  const out = new Map<string, { categoria: string; esIngreso: boolean }>();
  if (ids.length === 0) return out;
  const subs = await ctx.reader.one<{ sync_id: string; category_ref: string | null }>(
    "subcategories",
    [["select", "sync_id,category_ref"], NOT_DELETED, ["sync_id", `in.(${ids.join(",")})`]],
    ids.length,
  );
  const catIds = [...new Set(subs.map((s) => s.category_ref?.toLowerCase()).filter((x): x is string => !!x && UUID_RE.test(x)))];
  if (catIds.length === 0) return out;
  const cats = await ctx.reader.one<{ sync_id: string; is_income: boolean | null }>(
    "categories",
    [["select", "sync_id,is_income"], NOT_DELETED, ["sync_id", `in.(${catIds.join(",")})`]],
    catIds.length,
  );
  const ingreso = new Map(cats.map((c) => [c.sync_id.toLowerCase(), c.is_income === true]));
  for (const s of subs) {
    const cat = s.category_ref?.toLowerCase();
    if (cat && ingreso.has(cat)) out.set(s.sync_id.toLowerCase(), { categoria: cat, esIngreso: ingreso.get(cat)! });
  }
  return out;
}

/** Lo que para el lote entero: es de la cuenta o de la nube, no de la fila. */
const PARA_EL_LOTE: ReadonlySet<EscrituraError> = new Set(["reverting", "disabled", "role", "token", "rate", "upstream"]);

type Resultado = { id: string; estado: "creado" | "ya_estaba" | "error"; campo?: string };

/** El instante de una fila: su hora (en la zona que trae el archivo o en la de la persona) o, sin hora, la de siempre. */
export function instanteDeFila(fecha: string, extras: Pick<ExtrasDeFila, "h" | "z">, c: Contexto, nowMs: number): { instante: string; dia: Day } {
  const m = HORA_RE.exec(extras.h ?? "");
  if (!m) return { instante: instanteDe(fecha, c, nowMs), dia: fecha as Day };
  const segundos = Number(m[1]) * 3600 + Number(m[2]) * 60 + Number(m[3]);
  if (extras.z !== undefined) {
    const instante = instanteGuardable(Date.parse(`${fecha}T00:00:00Z`) + segundos * 1000 - extras.z * 60_000, c.tz);
    return { instante, dia: dayInZone(instante, c.tz) };
  }
  // El día puede tener 23 o 25 horas: se corrige con la hora que de verdad marca el reloj de la persona.
  let t = zonedDayStartUtc(fecha as Day, c.tz).getTime() + segundos * 1000;
  const [h = 0, mi = 0, s = 0] = horaEn(new Date(t).toISOString(), c.tz).split(":").map(Number);
  const falta = segundos - (h * 3600 + mi * 60 + s);
  if (Math.abs(falta) <= 3 * 3600) t += falta * 1000;
  return { instante: instanteGuardable(t, c.tz), dia: fecha as Day };
}

/** El grupo `money` con la tasa que la persona fijó en el archivo; sin ella, o si no es a su divisa, con la del día. */
export function dineroDeFila(amount: number, divisa: string, extras: Pick<ExtrasDeFila, "r" | "m">, preferida: string, instante: string, book: RateBook): Record<string, unknown> {
  if (extras.r === undefined || divisa === preferida || (extras.m !== undefined && extras.m !== preferida)) return grupoMoney(amount, divisa, preferida, instante, book);
  const enPreferida = Math.round(amount * extras.r * 10_000) / 10_000;
  return { amount, amount_in_preferred_currency: enPreferida, preferred_currency_code: preferida, exchange_rate: Math.round(extras.r * 1e8) / 1e8, is_exchange_rate_provisional: false };
}

async function confirmar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const lote = leerLote(p.cuerpo);
  if (!lote.ok) return lote;
  const ctx = p.lector;
  const todas = [...lote.filas, ...lote.parejas.flatMap((x) => [x.salida, x.entrada])];
  const ids = todas.map((f) => f.id);
  const cuentaIds = [...new Set(todas.map((f) => f.cuenta))];
  const subIds = [...new Set(todas.map((f) => f.subcategoria).filter((x): x is string => !!x))];
  const conAjuste = lote.filas.some((f) => f.extras.k === "saldo" || f.extras.k === "ajuste");
  const conTransferencia = lote.parejas.length > 0 || lote.filas.some((f) => f.extras.k === "suelta");
  // Sin `NOT_DELETED`: un id borrado tampoco se reescribe (lo resucitaría).
  const [existentes, cuentasL, subs, delAjuste, deTransferencia] = await Promise.all([
    ctx.reader.one<{ sync_id: string }>("tx_items", [["select", "sync_id"], ["sync_id", `in.(${ids.join(",")})`]], ids.length),
    ctx.reader.one<CuentaFila>("accounts", [["select", "sync_id,currency_code,is_archived"], NOT_DELETED, ["sync_id", `in.(${cuentaIds.join(",")})`]], cuentaIds.length),
    leerSubcategorias(ctx, subIds),
    conAjuste ? subDelAjuste(ctx, "es") : null,
    conTransferencia ? subcategoriasDeTransferencia(ctx) : null,
  ]);
  const yaEstan = new Set(existentes.map((e) => e.sync_id.toLowerCase()));
  const cuentas = new Map(cuentasL.map((c) => [c.sync_id.toLowerCase(), c]));
  const c = await contexto(ctx, p.nowMs, cuentasL.map((x) => x.currency_code));
  const cuando = new Map(todas.filter((f) => DAY_RE.test(f.fecha) && Number.isFinite(Date.parse(`${f.fecha}T00:00:00Z`))).map((f) => [f.id, instanteDeFila(f.fecha, f.extras, c, p.nowMs)]));
  // Hasta mañana en tu zona, como «Nuevo registro»; hacia atrás, lo que traiga el archivo.
  const permitida = (dia: string) => dia >= FECHA_MINIMA && dia <= addDays(c.hoy, 1);
  const claves = [...cuando.values()].filter((x) => permitida(x.dia)).map((x) => claveDe(x.instante)).sort();
  const book = claves.length ? await loadRates(ctx, claves[0]!, claves[claves.length - 1]!) : null;
  let armadas = 0;

  const resultados: Resultado[] = [];
  let creados = 0;

  /** Una fila lista para la nube, o el campo que no vale. */
  const armar = (f: FilaLote): { ok: true; campos: Record<string, Record<string, unknown>>; divisa: string } | { ok: false; campo: string } => {
    // Las mismas reglas que «Nuevo registro»: importe, moneda, nota, fecha y ids.
    const leido = leerDatos({
      tipo: f.importe < 0 ? "gasto" : "ingreso",
      importe: Math.abs(f.importe),
      divisa: f.divisa,
      cuenta: f.cuenta,
      subcategoria: f.subcategoria,
      nota: f.nota,
      fecha: f.fecha,
    });
    if (!leido.ok) return { ok: false, campo: leido.campo ?? "fila" };
    const d: DatosMovimiento = leido.value;
    const cuenta = cuentas.get(d.cuenta);
    if (!cuenta || cuenta.is_archived === true) return { ok: false, campo: "cuenta" };
    const x = cuando.get(f.id);
    if (!x || !permitida(x.dia) || !book) return { ok: false, campo: "fecha" };
    const divisa = d.divisa ?? (cuenta.currency_code ?? c.preferida).toUpperCase();
    if (!KNOWN_CURRENCIES.has(divisa)) return { ok: false, campo: "divisa" };
    const especial = f.extras.k === "saldo" || f.extras.k === "ajuste";
    // La base solo admite el saldo inicial en la divisa de su cuenta.
    if (f.extras.k === "saldo" && divisa !== (cuenta.currency_code ?? "").toUpperCase()) return { ok: false, campo: "divisa" };
    let categoria: string | null = null;
    let subcategoria: string | null = null;
    if (especial) {
      categoria = delAjuste?.categoria ?? null;
      subcategoria = delAjuste?.sub ?? null;
    } else if (f.extras.k === "suelta" || lote.parejas.some((t) => t.salida === f || t.entrada === f)) {
      const s = f.importe < 0 ? deTransferencia?.salida : deTransferencia?.entrada;
      categoria = s?.category_ref?.toLowerCase() ?? null;
      subcategoria = s?.sync_id.toLowerCase() ?? null;
    } else if (d.subcategoria) {
      // Del lado contrario al importe es una devolución: +20 en Restaurantes, que resta de los gastos.
      const s = subs.get(d.subcategoria);
      if (!s) return { ok: false, campo: "subcategoria" };
      categoria = s.categoria;
      subcategoria = d.subcategoria;
    }
    const amount = d.tipo === "gasto" ? -d.importe : d.importe;
    const paquete = empaquetar("tx_items", {
      date: x.instante,
      local_day: x.dia,
      ...dineroDeFila(amount, divisa, f.extras, c.preferida, x.instante, book),
      currency_code: divisa,
      note: d.nota || null,
      category_ref: categoria,
      subcategory_ref: subcategoria,
      account_ref: d.cuenta,
      // La función del saldo inicial no admite más columnas que las suyas.
      ...(f.extras.k !== "saldo" && f.etiquetas.length > 0 ? { tag_refs: f.etiquetas } : {}),
      ...(f.extras.k !== "saldo" && f.extras.n ? { need_override: f.extras.n } : {}),
      // Cada una un instante después de la anterior: en Registros, las de un mismo día siguen el orden del archivo (YAL-866).
      created_at: new Date(p.nowMs + armadas++).toISOString(),
    });
    return paquete.ok ? { ok: true, campos: paquete.campos, divisa } : { ok: false, campo: paquete.campo };
  };

  const corta = (r: { ok: false; error: EscrituraError }): RespuestaDeEscritura => {
    // Nada guardado aún: el error tal cual (un 409 limpio). Si ya entró algo, se cuenta lo hecho.
    if (creados === 0 && !resultados.some((x) => x.estado === "ya_estaba")) return r;
    return { ok: true, status: 200, body: resumen(resultados, respuestaDeError(r).body.error as string) };
  };

  for (const f of lote.filas) {
    if (yaEstan.has(f.id)) {
      resultados.push({ id: f.id, estado: "ya_estaba" });
      continue;
    }
    const fallo = (campo: string) => resultados.push({ id: f.id, estado: "error", campo });
    const lista = armar(f);
    if (!lista.ok) {
      fallo(lista.campo);
      continue;
    }
    const hlc = p.reloj.siguiente();
    const { k } = f.extras;
    const r =
      k === "saldo"
        ? await p.rpc("web_set_initial_balance", { p_account_id: f.cuenta, p_tx_id: f.id, p_fields: lista.campos, p_row_hlc: hlc })
        : k === "ajuste" || k === "suelta"
          ? await p.rpc("web_import_special", { p_sync_id: f.id, p_type: k === "ajuste" ? "adjustment" : "transfer", p_fields: lista.campos, p_row_hlc: hlc })
          : await p.rpc("web_upsert_tx_item", { p_sync_id: f.id, p_fields: lista.campos, p_row_hlc: hlc });
    if (r.ok) {
      creados += 1;
      resultados.push({ id: f.id, estado: "creado" });
      continue;
    }
    // Una función especial que la nube aún no tiene deja fuera esa fila, no el resto.
    if (PARA_EL_LOTE.has(r.error) && !(k && r.error === "disabled")) return corta(r);
    fallo(k ? (k === "saldo" ? "saldo" : "tipo") : r.error === "invalid" ? "fila" : r.error);
  }

  for (const t of lote.parejas) {
    const patas = [t.salida, t.entrada];
    if (patas.every((f) => yaEstan.has(f.id))) {
      for (const f of patas) resultados.push({ id: f.id, estado: "ya_estaba" });
      continue;
    }
    const fallo = (campo: string) => patas.forEach((f) => resultados.push({ id: f.id, estado: "error", campo }));
    const salida = armar(t.salida);
    const llegada = armar(t.entrada);
    if (!salida.ok || !llegada.ok) {
      fallo(!salida.ok ? salida.campo : !llegada.ok ? llegada.campo : "fila");
      continue;
    }
    const r = await p.rpc("web_create_transfer", { p_pair_id: t.par, p_out_id: t.salida.id, p_out_fields: salida.campos, p_in_id: t.entrada.id, p_in_fields: llegada.campos, p_row_hlc: p.reloj.siguiente() });
    if (r.ok) {
      creados += 2;
      for (const f of patas) resultados.push({ id: f.id, estado: "creado" });
      continue;
    }
    if (PARA_EL_LOTE.has(r.error)) return corta(r);
    fallo("transferencia");
  }
  return { ok: true, status: 200, body: resumen(resultados) };
}

function resumen(resultados: Resultado[], detenido?: string): Record<string, unknown> {
  const cuenta = (e: Resultado["estado"]) => resultados.filter((r) => r.estado === e).length;
  return { resultados, creados: cuenta("creado"), ya_estaban: cuenta("ya_estaba"), errores: cuenta("error"), ...(detenido ? { detenido } : {}) };
}

export const PREVISUALIZAR_IMPORTACION: RutaDeEscritura = { escribir: previsualizar };
export const CONFIRMAR_IMPORTACION: RutaDeEscritura = { escribir: confirmar };
