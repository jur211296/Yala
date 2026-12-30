/**
 * Conciliar una cuenta con el estado de cuenta del banco (paridad web 2/9), directo en la nube personal. Cuentas bancarias
 * y tarjetas de crédito, con sus dos monedas en una sola subida y las cuotas que ya están registradas.
 *
 * El PDF NO viaja: el Worker no acepta cuerpos de más de 4 KB y un estado de cuenta trae cientos de filas. La página lo lee
 * (`client/app/estadoDeCuentaPdf.ts`) y lo compara con el motor puro (`client/app/conciliadorMotor.ts`, el port de
 * `ConciliadorMotor` de la app). Aquí, dos rutas:
 *
 *  - `POST /api/conciliador/analizar` `{cuenta, periodo?}`: el período (el ciclo de la tarjeta si tiene día de corte; si
 *    no, el mes), los 13 que se pueden elegir y la fecha de pago del ciclo; y por cada línea de la cuenta (la principal y
 *    su línea en otra divisa) sus registros del período, el saldo con el que empezó y sus compras en cuotas de antes. Es
 *    lo que el motor necesita, como `ConciliadorModelo.registrosDeYala`. `periodo` es un día cualquiera del período que se
 *    quiere; sin él, el último cerrado. No escribe nada.
 *  - `POST /api/conciliador/aplicar` `{linea, periodo?, crear?, corregir?}`: lo que la persona decidió, en lotes de hasta 25.
 *    `crear` son los faltantes marcados (`[id, día, monto, nota]`): se guardan con la misma validación y el mismo
 *    empaquetado que Importar (`importar.ts`: `web_upsert_tx_item` y el grupo `money`), el id lo pone la página y un lote
 *    reintentado no duplica. `corregir` son los «Usar el del banco» (`[id, monto]`): el monto nuevo con el grupo `money`
 *    entero, en el registro de esa línea; una transferencia, un gasto de grupo, un ajuste o un cambio de signo no se tocan.
 *
 * Emparejar no escribe: `tx_items` no tiene un campo de «conciliado», tampoco en la app. Fuera de esta parte (la app sí lo
 * hace): mandar a la Bandeja, mover «solo en Yala» a otra cuenta, la segunda pasada con IA y cerrar con un ajuste de saldo.
 *
 * Desde YAL-822, `analizar` da además los registros de los 5 días de antes del período (`previos`), los comercios que la persona
 * ya registró (`comercios`, para sugerir la categoría en la página) y, con web9_03 en la nube, lo que Yala recuerda de cómo
 * escribe el banco (`memoria`); y `aplicar` acepta la subcategoría de lo que se crea (`subs`), los nombres que se aprenden
 * (`aprender`, `web_learn_merchants`) y el ajuste del cierre anterior que se deshace (`deshacer`, como `AjusteDelCierre`).
 *
 * La gratis del mes (YAL-602, Jürgen 18-dic: «uno gratis al mes, lo demás Pro»). Sin Yala Pro, una conciliación por mes
 * calendario de tu zona; con Pro, sin límite. Una conciliación es una cuenta (la principal) y un período: volver a la
 * misma con otro PDF no gasta otra. Se gasta cuando la página va a enseñar la comparación (`POST /api/conciliador/usar`
 * `{cuenta, periodo}`): un PDF que no se pudo leer no cuenta. `analizar` dice cómo está el cupo (`cupo`) y, si la gratis ya
 * se gastó en otra, responde 403 `requiere_pro` sin datos; `aplicar` hace lo mismo y, si nadie llamó a `usar`, la gasta.
 * El conteo vive en la D1 (`conciliador_web_uso`, migración 0011 del gateway). Sin esa tabla, o con la D1 caída, no se
 * puede contar y se deja conciliar como antes.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, txDay, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { num, type AccountRow } from "../../../shared-core/src/logic/types";
import { loadLookup, loadPrefs, loadRates, zoneOf } from "../../../shared-core/src/toolCore";
import { canonico, DIAS_LIQUIDACION, esAjuste, pagoDelPeriodo, periodoPorDefecto, periodoQue, periodosElegibles, type Analisis, type LineaAnalizada, type RegistroYala } from "../client/app/conciliadorMotor";
import { LOTE_MAX_FILAS, NOTA_IMPORTADA_MAX } from "../client/app/importarArchivo";
import { claveDe, contexto, grupoMoney, KNOWN_CURRENCIES } from "./escrituraMovimientos";
import { empaquetar, respuestaDeError, type EscrituraError } from "./escrituraPersonal";
import { CONFIRMAR_IMPORTACION } from "./importar";
import type { CupoConciliador } from "../client/app/api";
import { agrupar } from "./lecturas/cuentas";
import { plan } from "./lecturas/plan";
import { terminos } from "./lecturas/cuotasCalculo";
import { conAdelantadas } from "./lecturas/registros";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const TARJETA = "Tarjeta de crédito";
const POR_ID: [string, string] = ["order", "sync_id.asc"];
const entrada = (campo: string) => ({ ok: false as const, error: "invalid" as const, campo });
const esDia = (v: unknown): v is Day => typeof v === "string" && DAY_RE.test(v) && Number.isFinite(Date.parse(`${v}T00:00:00Z`)) && new Date(`${v}T00:00:00Z`).toISOString().slice(0, 10) === v;

// ─── La gratis del mes ─────────────────────────────────────────────────────────────────────────────────────────

export type { CupoConciliador };

/** Lo que se usa de la D1. A mano y no `D1Database`: las pruebas la cambian por una en memoria. */
interface D1Cupo {
  prepare(sql: string): { bind(...valores: unknown[]): { first<T>(): Promise<T | null>; run(): Promise<unknown> } };
}

interface FilaCupo {
  month_key: string;
  used_key: string;
}

/** `<cuenta principal>|<primer día del período>`. */
export const claveDeConciliacion = (cuenta: string, desde: string) => `${cuenta.toLowerCase()}|${desde}`;
/** El 1 del mes siguiente a un día `YYYY-MM-DD`. */
export function vuelveLaGratis(hoy: Day): Day {
  const y = Number(hoy.slice(0, 4));
  const m = Number(hoy.slice(5, 7));
  return (m === 12 ? `${y + 1}-01-01` : `${y}-${String(m + 1).padStart(2, "0")}-01`) as Day;
}

const AGOTADA = (vuelve: Day): RespuestaDeEscritura => ({ ok: true, status: 403, body: { error: "requiere_pro", motivo: "conciliador_mes", vuelve } });

function anotar(motivo: string, err: unknown): void {
  console.log(JSON.stringify({ evento: "web_conciliador_cupo", motivo, error: err instanceof Error ? err.message.slice(0, 120) : "desconocido" }));
}

/**
 * El cupo de `clave` hoy. Con `gastar`, si la gratis del mes está libre la gasta en esta (en una sola sentencia: dos
 * pestañas a la vez no gastan dos); devuelve `null` si la gratis ya es de otra conciliación.
 */
async function cupoDe(p: PeticionDeEscritura, hoy: Day, clave: string | ((fila: FilaCupo) => boolean), gastar: string | null): Promise<CupoConciliador | null> {
  const vuelve = vuelveLaGratis(hoy);
  const db = p.env.DRAFTS_DB as unknown as D1Cupo;
  try {
    if ((await plan(p.env.DRAFTS_DB, p.sub, p.nowMs)).pro) return { acceso: "pro", vuelve };
  } catch (err) {
    anotar("plan", err);
    return { acceso: "sin_conteo", vuelve };
  }
  const mes = hoy.slice(0, 7);
  const usuario = p.sub.toLowerCase();
  const esEsta = (f: FilaCupo) => (typeof clave === "string" ? f.used_key === clave : clave(f));
  try {
    if (gastar !== null) {
      await db
        .prepare(
          "INSERT INTO conciliador_web_uso (user_id, month_key, used_key, used_at) VALUES (?, ?, ?, ?) " +
            "ON CONFLICT(user_id) DO UPDATE SET month_key = excluded.month_key, used_key = excluded.used_key, used_at = excluded.used_at " +
            "WHERE conciliador_web_uso.month_key <> excluded.month_key",
        )
        .bind(usuario, mes, gastar, p.nowMs)
        .run();
    }
    const fila = await db.prepare("SELECT month_key, used_key FROM conciliador_web_uso WHERE user_id = ?").bind(usuario).first<FilaCupo>();
    if (!fila || fila.month_key !== mes) return { acceso: "gratis", vuelve };
    return esEsta(fila) ? { acceso: "esta", vuelve } : null;
  } catch (err) {
    // Sin la migración 0011 (o con la D1 caída) no se cuenta: se deja conciliar como antes.
    anotar("d1", err);
    return { acceso: "sin_conteo", vuelve };
  }
}

async function usar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as Record<string, unknown> | null;
  if (!b || typeof b !== "object" || Array.isArray(b)) return entrada("cuerpo");
  if (typeof b.cuenta !== "string" || !UUID_RE.test(b.cuenta)) return entrada("cuenta");
  if (!esDia(b.periodo)) return entrada("periodo");
  const ctx = p.lector;
  const [{ tz }, lookup] = await Promise.all([zoneOf(ctx, {}, loadPrefs(ctx)), loadLookup(ctx)]);
  const g = grupoDe([...lookup.accounts.values()], b.cuenta.toLowerCase());
  if ("error" in g) return { ok: false, error: g.error };
  const clave = claveDeConciliacion(g.lineas[0]!.sync_id, b.periodo);
  const cupo = await cupoDe(p, dayInZone(new Date(p.nowMs), tz), clave, clave);
  if (!cupo) return AGOTADA(vuelveLaGratis(dayInZone(new Date(p.nowMs), tz)));
  return { ok: true, status: 200, body: { cupo } };
}

// ─── Analizar ──────────────────────────────────────────────────────────────────────────────────────────────────

interface TxFila {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  note: string | null;
  subcategory_ref: string | null;
  account_ref: string | null;
  balance_adjustment_type: string | null;
  transfer_pair_id: string | null;
  split_expense_id: string | null;
  split_settlement_id: string | null;
  split_group_zone_id: string | null;
  created_at: string | null;
}

interface CuotasFila {
  sync_id: string;
  installment_count: number | null;
  installment_annual_rate: number | string | null;
  installment_first_due_date: string | null;
  /** web8_02: cuántas de las últimas se adelantaron. Falta mientras la nube no tenga la columna. */
  installment_prepaid_count?: number | null;
}

// ─── El ajuste con el que se cerró el período anterior (`AjusteDelCierre`) ─────────────────────────────────────

const CONCILIADO = "conciliado:";
/** Los `created_at` (ms) de los registros que un ajuste ya dejó de compensar. */
export const deshechosDe = (metaRef: string | null | undefined): number[] =>
  metaRef?.startsWith(CONCILIADO) ? metaRef.slice(CONCILIADO.length).split(",").map(Number).filter(Number.isFinite) : [];
const marcaDe = (createdAt: string | null) => Math.floor(Date.parse(createdAt ?? ""));
const yaDeshecho = (metaRef: string | null | undefined, marca: number) => deshechosDe(metaRef).some((x) => Math.abs(x - marca) <= 1);
/** El instante en que «Ajustar» pone el ajuste al cerrar el período anterior a `desde`: su último día, a mediodía. */
const cierreAnterior = (desde: Day, tz: string) => zonedDayStartUtc(addDays(desde, -1), tz).getTime() + 12 * 3_600_000;

interface AjusteFila {
  sync_id: string;
  account_ref: string | null;
  amount: number | string | null;
  currency_code: string | null;
  date: string | null;
  created_at: string | null;
  meta_ref: string | null;
}

/** Los ajustes del cierre anterior a `desde` en estas cuentas. Si la nube no deja leer `meta_ref`, ninguno: no se deshace a ciegas. */
function leerAjustesDelCierre(ctx: PeticionDeEscritura["lector"], cuentas: readonly string[], desde: Day, tz: string): Promise<AjusteFila[]> {
  const t = cierreAnterior(desde, tz);
  return ctx.reader
    .one<AjusteFila>(
      "tx_items",
      [
        ["select", "sync_id,account_ref,amount,currency_code,date,created_at,meta_ref"],
        NOT_DELETED,
        ["account_ref", `in.(${cuentas.join(",")})`],
        ["balance_adjustment_type", "eq.adjustment"],
        ["date", `gt.${new Date(t - 1000).toISOString()}`],
        ["date", `lt.${new Date(t + 1000).toISOString()}`],
      ],
      100,
    )
    .catch(() => []);
}

/** El ajuste que compensó a un registro: el primero hecho después de apuntarlo y al que no se le ha deshecho ya. */
export function ajusteQueCompenso<T extends Pick<AjusteFila, "created_at" | "meta_ref">>(creado: string | null, ajustes: readonly T[]): T | undefined {
  const marca = marcaDe(creado);
  if (!Number.isFinite(marca)) return undefined;
  return ajustes.filter((a) => marcaDe(a.created_at) >= marca && !yaDeshecho(a.meta_ref, marca)).sort((a, b) => marcaDe(a.created_at) - marcaDe(b.created_at))[0];
}

// ─── Los comercios que la persona ya registró ──────────────────────────────────────────────────────────────────

/** Cuántos registros recientes se miran y cuántos comercios distintos se mandan. */
const COMERCIOS_LEIDOS = 1_000;
const COMERCIOS_MAX = 400;

/** «Uber» → Taxi: la nota y la subcategoría de los registros recientes, cada nota una vez, la más reciente primero. */
async function leerComercios(ctx: PeticionDeEscritura["lector"]): Promise<[string, string][]> {
  const filas = await ctx.reader.one<{ note: string | null; subcategory_ref: string | null }>(
    "tx_items",
    [["select", "note,subcategory_ref"], NOT_DELETED, ["note", "not.is.null"], ["subcategory_ref", "not.is.null"], ["balance_adjustment_type", "is.null"], ["order", "date.desc,sync_id.desc"]],
    COMERCIOS_LEIDOS,
  );
  const vistos = new Map<string, [string, string]>();
  for (const f of filas) {
    const nota = f.note?.trim().slice(0, 60) ?? "";
    const clave = canonico(nota);
    if (!clave || !f.subcategory_ref || vistos.has(clave)) continue;
    vistos.set(clave, [nota, f.subcategory_ref.toLowerCase()]);
    if (vistos.size >= COMERCIOS_MAX) break;
  }
  return [...vistos.values()];
}

/** Lo que Yala recuerda de cómo escribe el banco; `null` si la nube aún no lo deja leer (sin web9_03). */
async function leerMemoria(p: PeticionDeEscritura): Promise<[string, string][] | null> {
  const r = await p.rpc("web_merchant_memory", {});
  if (!r.ok || !Array.isArray(r.value)) return null;
  return (r.value as { nombre?: unknown; subcategoria?: unknown }[])
    .filter((m): m is { nombre: string; subcategoria: string } => typeof m.nombre === "string" && typeof m.subcategoria === "string")
    .map((m) => [m.nombre, m.subcategoria.toLowerCase()]);
}

const redondear = (v: number) => Math.round(v * 10_000) / 10_000;

/** El grupo de líneas de la cuenta (la principal primero), o por qué no se concilia. */
function grupoDe(cuentas: readonly AccountRow[], id: string): { lineas: AccountRow[] } | { error: EscrituraError } {
  const grupo = agrupar(cuentas).find((g) => [g.cuenta, ...g.lineas].some((a) => a.sync_id.toLowerCase() === id));
  if (!grupo) return { error: "not_found" };
  // Como `ConciliadorLogica.ofreceConciliar`: ni las de sistema (Grupos) ni las archivadas.
  if (grupo.cuenta.is_system_account === true || grupo.cuenta.is_archived === true) return { error: "not_allowed" };
  return { lineas: [grupo.cuenta, ...grupo.lineas] };
}

async function analizar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as Record<string, unknown> | null;
  if (!b || typeof b !== "object" || Array.isArray(b)) return entrada("cuerpo");
  if (typeof b.cuenta !== "string" || !UUID_RE.test(b.cuenta)) return entrada("cuenta");
  if (b.periodo !== undefined && !esDia(b.periodo)) return entrada("periodo");
  const id = b.cuenta.toLowerCase();
  const ctx = p.lector;
  const { reader } = ctx;
  const prefs = loadPrefs(ctx);
  const [{ tz }, lookup] = await Promise.all([zoneOf(ctx, {}, prefs), loadLookup(ctx)]);
  const g = grupoDe([...lookup.accounts.values()], id);
  if ("error" in g) return { ok: false, error: g.error };
  const principal = g.lineas[0]!;
  const tarjeta = principal.type === TARJETA;
  const ids = g.lineas.map((a) => a.sync_id);
  const enLista = `in.(${ids.join(",")})`;
  const leerCuotas = (extra: string) =>
    reader.all<CuotasFila>("tx_items", [
      ["select", `sync_id,installment_count,installment_annual_rate,installment_first_due_date${extra}`],
      NOT_DELETED,
      ["account_ref", enLista],
      ["installment_count", "not.is.null"],
      POR_ID,
    ]);
  // Cada una de estas columnas llegó en su migración: si falta una, se concilia por mes y sin cuotas.
  const [dias, txs, cuotas] = await Promise.all([
    tarjeta
      ? reader
          .one<{ credit_card_statement_day: number | null; credit_card_payment_day: number | null }>(
            "accounts",
            [["select", "credit_card_statement_day,credit_card_payment_day"], NOT_DELETED, ["sync_id", `eq.${principal.sync_id}`]],
            1,
          )
          .then((r) => r[0] ?? null, () => null)
      : null,
    reader.all<TxFila>("tx_items", [["select", "sync_id,date,local_day,amount,note,subcategory_ref,account_ref,balance_adjustment_type,transfer_pair_id,split_expense_id,split_settlement_id,split_group_zone_id,created_at"], NOT_DELETED, ["account_ref", enLista], POR_ID]),
    tarjeta
      ? conAdelantadas(leerCuotas).then((r) => r.rows, () => [] as CuotasFila[])
      : ([] as CuotasFila[]),
  ]);
  const corte = dias?.credit_card_statement_day ?? null;
  const hoy = dayInZone(new Date(p.nowMs), tz);
  const periodo = esDia(b.periodo) ? periodoQue(b.periodo, corte) : periodoPorDefecto(hoy, corte);
  // Antes de dar los registros: si la gratis del mes ya se gastó en otra conciliación, el candado de Pro.
  const cupo = await cupoDe(p, hoy, claveDeConciliacion(principal.sync_id, periodo.desde), null);
  if (!cupo) return AGOTADA(vuelveLaGratis(hoy));
  // Sin ninguno de los tres se concilia igual: sin sugerencias, sin memoria o sin deshacer el ajuste.
  const [ajustes, comercios, memoria] = await Promise.all([leerAjustesDelCierre(ctx, ids, periodo.desde, tz), leerComercios(ctx).catch(() => []), leerMemoria(p)]);
  const desdePrevios = addDays(periodo.desde, -DIAS_LIQUIDACION);
  const deCuotas = new Map(cuotas.map((c) => [c.sync_id, c]));
  const diaDe = (t: TxFila): Day | null => (t.date && Number.isFinite(Date.parse(t.date)) ? dayInZone(t.date, tz) : txDay(t, tz));
  const nombreDe = (t: TxFila) => t.note?.trim() || (t.subcategory_ref ? lookup.subcategories.get(t.subcategory_ref)?.name?.trim() : "") || "";

  const lineas: LineaAnalizada[] = g.lineas.map((a) => {
    let inicial = 0;
    const registros: RegistroYala[] = [];
    const anteriores: RegistroYala[] = [];
    const previos: RegistroYala[] = [];
    const suyos = ajustes.filter((x) => x.account_ref?.toLowerCase() === a.sync_id.toLowerCase());
    for (const t of txs.rows) {
      if (t.account_ref?.toLowerCase() !== a.sync_id.toLowerCase()) continue;
      const monto = num(t.amount);
      if (monto === null) continue;
      const dia = diaDe(t);
      const c = deCuotas.get(t.sync_id);
      const enCuotas = c && dia ? terminos(monto, c.installment_count, num(c.installment_annual_rate), c.installment_first_due_date ? dayInZone(c.installment_first_due_date, tz) : null, c.installment_prepaid_count ?? null) : null;
      const r: RegistroYala = { id: t.sync_id, dia: dia ?? periodo.desde, monto, nombre: nombreDe(t) };
      if (esAjuste(t.balance_adjustment_type)) r.ajuste = true;
      if (enCuotas) r.cuotas = enCuotas;
      if (t.subcategory_ref) r.subcategoria = t.subcategory_ref.toLowerCase();
      if (t.transfer_pair_id || t.balance_adjustment_type || t.split_expense_id || t.split_settlement_id || t.split_group_zone_id) r.fijo = true;
      if (!dia || dia < periodo.desde) {
        inicial += monto;
        if (enCuotas && dia) anteriores.push(r);
        else if (dia && dia >= desdePrevios && !r.ajuste) {
          const ajuste = ajusteQueCompenso(t.created_at, suyos);
          previos.push(ajuste ? { ...r, ajuste_cierre: ajuste.sync_id } : r);
        }
      } else if (dia <= periodo.hasta) registros.push(r);
    }
    return { id: a.sync_id, nombre: a.name?.trim() ?? "", divisa: (a.currency_code ?? "USD").toUpperCase(), saldo_inicial: redondear(inicial), registros, anteriores, previos };
  });
  const body: Analisis & { cupo: CupoConciliador } = {
    cuenta: { id: principal.sync_id, nombre: principal.name?.trim() ?? "", tarjeta },
    periodo,
    periodos: periodosElegibles(hoy, corte),
    ciclo: corte !== null && Number.isInteger(corte) && corte >= 1 && corte <= 28,
    pago: tarjeta ? pagoDelPeriodo(periodo, corte, dias?.credit_card_payment_day ?? null) : null,
    lineas,
    truncado: txs.truncated,
    comercios,
    memoria: memoria ?? [],
    aprende: memoria !== null,
    cupo,
  };
  return { ok: true, status: 200, body };
}

// ─── Aplicar ───────────────────────────────────────────────────────────────────────────────────────────────────

/** Lo que para el lote entero: es de la cuenta o de la nube, no de la fila. */
const PARA_EL_LOTE: ReadonlySet<EscrituraError> = new Set(["reverting", "disabled", "role", "token", "rate", "upstream"]);

type Resultado = { id: string; estado: "creado" | "ya_estaba" | "corregido" | "deshecho" | "error"; campo?: string };

interface TxCorregible {
  sync_id: string;
  date: string | null;
  amount: number | string | null;
  currency_code: string | null;
  account_ref: string | null;
  transfer_pair_id: string | null;
  balance_adjustment_type: string | null;
  split_expense_id: string | null;
  split_settlement_id: string | null;
  split_group_zone_id: string | null;
}

const MONTO_MAX = 1_000_000_000;

async function aplicar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as Record<string, unknown> | null;
  if (!b || typeof b !== "object" || Array.isArray(b)) return entrada("cuerpo");
  if (typeof b.linea !== "string" || !UUID_RE.test(b.linea)) return entrada("linea");
  const linea = b.linea.toLowerCase();
  const crear = b.crear ?? [];
  const corregir = b.corregir ?? [];
  const aprender = b.aprender ?? [];
  const deshacer = b.deshacer ?? [];
  const subs = b.subs ?? [];
  const listas = [crear, corregir, aprender, deshacer];
  if (!listas.every((x) => Array.isArray(x) && x.length <= LOTE_MAX_FILAS) || listas.every((x) => (x as unknown[]).length === 0)) return entrada("filas");
  if (!Array.isArray(crear) || !Array.isArray(corregir) || !Array.isArray(aprender) || !Array.isArray(deshacer)) return entrada("filas");
  if (!Array.isArray(subs) || subs.length > LOTE_MAX_FILAS || !subs.every((x) => typeof x === "string" && UUID_RE.test(x))) return entrada("subs");
  for (const f of aprender) {
    if (!Array.isArray(f) || f.length !== 3) return entrada("aprender");
    const [id, crudo, sub] = f as unknown[];
    if (typeof id !== "string" || !UUID_RE.test(id) || typeof sub !== "string" || !UUID_RE.test(sub) || typeof crudo !== "string" || crudo.length > 200) return entrada("aprender");
  }
  for (const f of deshacer) if (!Array.isArray(f) || f.length !== 2 || !f.every((x) => typeof x === "string" && UUID_RE.test(x))) return entrada("deshacer");
  for (const f of crear) {
    // Sin quinto dato (una página de antes de YAL-822), entra sin categoría.
    if (!Array.isArray(f) || (f.length !== 4 && f.length !== 5)) return entrada("crear");
    const [id, dia, monto, nota, si = -1] = f as unknown[];
    if (!Number.isInteger(si) || (si as number) < -1 || (si as number) >= subs.length) return entrada("crear");
    if (typeof id !== "string" || !UUID_RE.test(id) || !esDia(dia) || typeof monto !== "number" || !Number.isFinite(monto) || monto === 0 || Math.abs(monto) > MONTO_MAX) return entrada("crear");
    if (typeof nota !== "string" || [...nota].length > NOTA_IMPORTADA_MAX) return entrada("crear");
  }
  const vistos = new Set<string>();
  for (const f of corregir) {
    if (!Array.isArray(f) || f.length !== 2) return entrada("corregir");
    const [id, monto] = f as unknown[];
    if (typeof id !== "string" || !UUID_RE.test(id) || vistos.has(id.toLowerCase()) || typeof monto !== "number" || !Number.isFinite(monto) || monto === 0 || Math.abs(monto) > MONTO_MAX) return entrada("corregir");
    vistos.add(id.toLowerCase());
  }

  const ctx = p.lector;
  const lookup = await loadLookup(ctx);
  const g = grupoDe([...lookup.accounts.values()], linea);
  if ("error" in g) return { ok: false, error: g.error };
  const cuenta = g.lineas.find((a) => a.sync_id.toLowerCase() === linea)!;
  // Guardar también pasa por el cupo: con la gratis gastada en otra conciliación, no se guarda. Si la página no llamó a
  // `usar` (o el mes cambió entre comparar y guardar), esta la gasta.
  {
    const { tz } = await zoneOf(ctx, {}, loadPrefs(ctx));
    const hoy = dayInZone(new Date(p.nowMs), tz);
    const principal = g.lineas[0]!.sync_id.toLowerCase();
    const periodo = esDia(b.periodo) ? b.periodo : hoy;
    const cupo = await cupoDe(p, hoy, (f) => f.used_key.startsWith(`${principal}|`), claveDeConciliacion(principal, periodo));
    if (!cupo) return AGOTADA(vuelveLaGratis(hoy));
  }

  const resultados: Resultado[] = [];
  let detenido: string | undefined;
  if (crear.length > 0) {
    // Los faltantes entran como una importación: con la categoría que eligió la persona, en la divisa de la línea y con la nota del banco.
    const r = await CONFIRMAR_IMPORTACION.escribir({
      ...p,
      cuerpo: { cuentas: [cuenta.sync_id], subs, filas: (crear as [string, string, number, string, number?][]).map(([id, dia, monto, nota, si]) => [id, dia, monto, 0, si ?? -1, nota, ""]) },
    });
    if (!r.ok) return r;
    const body = r.body as { resultados: Resultado[]; detenido?: string };
    resultados.push(...body.resultados);
    detenido = body.detenido;
  }

  if (corregir.length > 0 && !detenido) {
    const ids = (corregir as [string, number][]).map(([id]) => id.toLowerCase());
    const filas = await ctx.reader.one<TxCorregible>(
      "tx_items",
      [
        ["select", "sync_id,date,amount,currency_code,account_ref,transfer_pair_id,balance_adjustment_type,split_expense_id,split_settlement_id,split_group_zone_id"],
        NOT_DELETED,
        ["sync_id", `in.(${ids.join(",")})`],
      ],
      ids.length,
    );
    const porId = new Map(filas.map((f) => [f.sync_id.toLowerCase(), f]));
    const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
    for (const [idCrudo, monto] of corregir as [string, number][]) {
      const id = idCrudo.toLowerCase();
      const tx = porId.get(id);
      const antes = num(tx?.amount ?? null);
      const fallo = (campo: string) => resultados.push({ id, estado: "error", campo });
      if (!tx || tx.account_ref?.toLowerCase() !== linea) {
        fallo("cuenta");
        continue;
      }
      if (tx.transfer_pair_id || tx.balance_adjustment_type || tx.split_expense_id || tx.split_settlement_id || tx.split_group_zone_id || !tx.date) {
        fallo("tipo");
        continue;
      }
      if (antes === null || antes < 0 !== monto < 0) {
        fallo("monto");
        continue;
      }
      const divisa = (tx.currency_code ?? cuenta.currency_code ?? c.preferida).toUpperCase();
      if (!KNOWN_CURRENCIES.has(divisa)) {
        fallo("divisa");
        continue;
      }
      const paquete = empaquetar("tx_items", grupoMoney(monto, divisa, c.preferida, tx.date, await loadRates(ctx, claveDe(tx.date))));
      if (!paquete.ok) {
        fallo(paquete.campo);
        continue;
      }
      const r = await p.rpc("web_upsert_tx_item", { p_sync_id: tx.sync_id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
      if (r.ok) {
        resultados.push({ id, estado: "corregido" });
        continue;
      }
      if (PARA_EL_LOTE.has(r.error)) {
        if (!resultados.some((x) => x.estado !== "error")) return r;
        detenido = respuestaDeError(r).body.error as string;
        break;
      }
      fallo(r.error === "invalid" ? "fila" : r.error);
    }
  }

  if (deshacer.length > 0 && !detenido) {
    const r = await deshacerAjustes(p, linea, cuenta.currency_code, deshacer as [string, string][], resultados);
    if (r && "error" in r) {
      if (!resultados.some((x) => x.estado !== "error")) return r;
      detenido = respuestaDeError(r).body.error as string;
    }
  }

  // Aprender es un extra: si la nube no puede (sin web9_03) o falla, lo guardado sigue bien y no se cuenta como error.
  let aprendidos = 0;
  if (aprender.length > 0 && !detenido) {
    const items = (aprender as [string, string, string][]).map(([id, crudo, subcategoria]) => ({ id: id.toLowerCase(), nombre: canonico(crudo).slice(0, 200), crudo: crudo.trim(), subcategoria: subcategoria.toLowerCase() })).filter((x) => x.nombre && x.crudo);
    if (items.length > 0) {
      const r = await p.rpc("web_learn_merchants", { p_items: items, p_row_hlc: p.reloj.siguiente() });
      if (r.ok) aprendidos = num(r.value.aprendidos as number) ?? 0;
      else console.log(JSON.stringify({ evento: "web_conciliador_sin_aprender", motivo: r.error }));
    }
  }

  const cuantos = (e: Resultado["estado"]) => resultados.filter((r) => r.estado === e).length;
  return {
    ok: true,
    status: 200,
    body: { resultados, creados: cuantos("creado"), ya_estaban: cuantos("ya_estaba"), corregidos: cuantos("corregido"), ...(aprender.length > 0 ? { aprendidos } : {}), errores: cuantos("error"), ...(detenido ? { detenido } : {}) },
  };
}

/**
 * Lo que el ajuste del período anterior sacó del saldo por no estar aún en el banco, y ya está (`deshacerAjustes` de la app). Un
 * ajuste que se queda en cero se borra. Los demás del mismo cierre también lo apuntan: si no, la próxima vez se le descontaría a
 * otro. La marca en `meta_ref` hace que reintentar no lo deshaga dos veces. Devuelve el error que para el lote, si lo hay.
 */
async function deshacerAjustes(
  p: PeticionDeEscritura,
  linea: string,
  divisaDeLaCuenta: string | null,
  pares: readonly [string, string][],
  resultados: Resultado[],
): Promise<{ ok: false; error: EscrituraError } | null> {
  const ctx = p.lector;
  const ids = [...new Set(pares.flat().map((x) => x.toLowerCase()))];
  const filas = await ctx.reader.one<AjusteFila & { balance_adjustment_type: string | null }>(
    "tx_items",
    [["select", "sync_id,account_ref,amount,currency_code,date,created_at,meta_ref,balance_adjustment_type"], NOT_DELETED, ["sync_id", `in.(${ids.join(",")})`]],
    ids.length,
  );
  const porId = new Map(filas.filter((f) => f.account_ref?.toLowerCase() === linea).map((f) => [f.sync_id.toLowerCase(), f]));
  const c = await contexto(ctx, p.nowMs, [divisaDeLaCuenta]);
  const elegido = pares.map(([a]) => porId.get(a.toLowerCase())).find((a) => a?.date);
  // El mismo cierre: todos los ajustes de ese instante en la cuenta.
  const cierre = elegido?.date ? await leerAjustesDelCierre(ctx, [linea], addDays(dayInZone(elegido.date, c.tz), 1), c.tz) : [];
  const ajustes = new Map(cierre.map((a) => [a.sync_id.toLowerCase(), { ...a, monto: num(a.amount) ?? 0, marcas: deshechosDe(a.meta_ref), tocado: false, cambia: false }]));
  for (const [ajusteId, registroId] of pares) {
    const ajuste = ajustes.get(ajusteId.toLowerCase());
    const registro = porId.get(registroId.toLowerCase());
    const marca = marcaDe(registro?.created_at ?? null);
    const monto = num(registro?.amount ?? null);
    if (!registro || monto === null || !Number.isFinite(marca) || !ajuste) {
      resultados.push({ id: registroId.toLowerCase(), estado: "error", campo: "ajuste" });
      continue;
    }
    if (!yaDeshecho(ajuste.meta_ref, marca)) {
      ajuste.monto = redondear(ajuste.monto + monto);
      ajuste.cambia = true;
      for (const a of ajustes.values()) {
        if (a.marcas.some((x) => Math.abs(x - marca) <= 1)) continue;
        a.marcas.push(marca);
        a.tocado = true;
      }
    }
    resultados.push({ id: registroId.toLowerCase(), estado: "deshecho" });
  }
  for (const a of ajustes.values()) {
    if (!a.tocado || !a.date) continue;
    let r;
    if (a.cambia && Math.abs(a.monto) < 0.005) r = await p.rpc("web_delete_tx_item", { p_sync_id: a.sync_id, p_row_hlc: p.reloj.siguiente() });
    else {
      const divisa = (a.currency_code ?? divisaDeLaCuenta ?? c.preferida).toUpperCase();
      const paquete = empaquetar("tx_items", {
        meta_ref: CONCILIADO + a.marcas.join(","),
        ...(a.cambia ? grupoMoney(a.monto, divisa, c.preferida, a.date, await loadRates(ctx, claveDe(a.date))) : {}),
      });
      if (!paquete.ok) return { ok: false, error: "invalid" };
      r = await p.rpc("web_upsert_tx_item", { p_sync_id: a.sync_id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
    }
    if (r.ok) continue;
    if (PARA_EL_LOTE.has(r.error)) return { ok: false, error: r.error };
    // Los registros de ese ajuste no quedaron deshechos.
    if (a.cambia) for (const [x, y] of pares) if (x.toLowerCase() === a.sync_id.toLowerCase()) {
      const res = resultados.find((z) => z.id === y.toLowerCase() && z.estado === "deshecho");
      if (res) Object.assign(res, { estado: "error", campo: "ajuste" });
    }
  }
  return null;
}

export const ANALIZAR_CONCILIACION: RutaDeEscritura = { escribir: analizar };
export const APLICAR_CONCILIACION: RutaDeEscritura = { escribir: aplicar };
export const USAR_CONCILIACION: RutaDeEscritura = { escribir: usar };
