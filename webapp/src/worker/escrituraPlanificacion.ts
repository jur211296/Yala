/**
 * Escritura directa, parte 5: crear, editar y borrar presupuestos, metas de ahorro y pagos planificados desde la web,
 * directo en la nube (`web_upsert_budget`, `web_delete_budget`, `web_upsert_savings_goal`, `web_delete_savings_goal`,
 * `web_upsert_scheduled_payment` y `web_delete_scheduled_payment` de web6_01). Borrar deja la fila como tombstone: el
 * iPhone la quita en su siguiente `/sync/pull`.
 *
 * Lo que se escribe sigue al modelo de la app:
 * - presupuesto (`Budget`): nombre (120), período (`weekly`, `monthly`, `yearly` o `unique` con sus dos días) y la unidad
 *   de coherencia `budget` ENTERA cada vez que cambia una de sus seis columnas (límite positivo, divisa, naturalezas,
 *   subcategorías, cuentas y etiquetas): las que no cambian viajan con el valor que ya tenían. Al crear, lo que pone la
 *   app: activo, sin favorito, con alertas al 75 % y al 100 % (o las que lleguen) y contando tu parte de los gastos de grupo,
 *   salvo que se apague. Crear uno con alertas enciende el interruptor general, sin el que el iPhone no avisa (`encenderAlertas`). La regla del límite («según lo que ganas»,
 *   con su porcentaje, o «según lo que gastas») va en sus dos columnas como la guarda la app: solo un mensual sigue una, y
 *   «fijo» viaja NULL. Su lectura va aparte (`leerExtras`): si el rol no ve esas columnas, el resto se edita igual.
 * - meta (`SavingsGoal`): nombre (120), objetivo positivo, fecha opcional, monto al mes, color y sus cuentas. Al crearla puede
 *   empezar con parte de lo que ya hay en ellas (`inicial`, YAL-851), que no cuenta en el ritmo. La divisa
 *   es la de la primera cuenta al crear (`MetasServicio.crear`) y no cambia. «Agregar» y «Retirar» (`mover`) añaden un
 *   movimiento a `movements_raw` como `MetasServicio.mover`: céntimos con signo, en la divisa de la cuenta, con tope en
 *   lo sin asignar de la cuenta (agregar) o en lo que la meta tiene ahí (retirar), leídos con el mismo cálculo que
 *   pinta la pantalla. Un `movements_raw` que no se lee no se reescribe: se perdería su historia.
 * - pago planificado (`ScheduledPayment`): nombre, monto (unidad `split` entera, con las columnas de reparto que ya
 *   tuviera), divisa, gasto o ingreso, cuenta, subcategoría, nota, una vez o cada N días/semanas/meses/años desde una
 *   fecha y hasta otra opcional. El día del mes, los días de la semana y la fecha anual se eligen aparte, como en el editor
 *   de la app; lo que no llega se conserva de lo guardado o sale de la fecha (`diasDelPago`, YAL-823). El primer vencimiento es
 *   la primera fecha de ese calendario desde la elegida (`firstDueDay`). Activar uno pausado lo lleva a su próxima fecha desde
 *   hoy, como «Reanudar» (`resumedDueDay`), y uno nuevo empieza hoy o después. Los pagos de Grupos, los préstamos y las ventas
 *   en cuotas se editan en el iPhone (`no_permitido`): sus cuotas las calcula la app.
 *
 * Aquí vive también la lectura de lo editable (`/api/planificacion/editable`): los formularios necesitan los ids y los
 * días tal cual, que las lecturas de las pantallas no traen así.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, InvalidInputError, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { firstDueDay, maxDayOfMonth, parseWeekdays, repeatDaysFor, resumedDueDay, type RepeatDays, type ScheduleRow } from "../../../shared-core/src/logic/schedule";
import { num } from "../../../shared-core/src/logic/types";
import { firstWeekday, loadPrefs, zoneOf, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar, type WebRpc } from "./escrituraPersonal";
import { frenarPresupuestos } from "./limitesDelPlan";
import { llevarALaBandeja } from "./escrituraPagos";
import { leerLazos } from "./lecturas/bandejaLazos";
import { disponibleParaMetas, metas as leerMetas } from "./lecturas/metas";
import { alertasEncendidas, extrasDe, leerExtras } from "./lecturas/presupuestos";
import type { MetaEditable, PagoEditable, PresupuestoEditable } from "../client/app/api";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DIA_RE = /^\d{4}-\d{2}-\d{2}$/;
const INSTANTE_RE = /^\d{4}-\d{2}-\d{2}T/;
const COLOR_RE = /^#[0-9a-f]{6}$/i;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));

export const PERIODOS = ["weekly", "monthly", "yearly", "unique"] as const;
export const NATURALEZAS = ["esencial", "prioritaria", "opcional", "sin_clasificacion"] as const;
export const FRECUENCIAS = ["daily", "weekly", "monthly", "yearly"] as const;
export const NOMBRE_MAX = 120;
const NOTA_MAX = 500;
const MONTO_MAX = 1_000_000_000;
const LISTA_MAX = 500;
const CADA_MAX = 99;

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
type Leido<T> = { ok: true; v: T } | Fallo;

const objeto = (v: unknown): Record<string, unknown> | null => (v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, unknown>) : null);
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
const dia = (v: unknown): Day | null => (typeof v === "string" && DIA_RE.test(v) && !Number.isNaN(Date.parse(`${v}T00:00:00Z`)) ? (v as Day) : null);

function nombreLimpio(v: unknown, max: number): string | null {
  if (typeof v !== "string") return null;
  const s = v.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim();
  return s.length > 0 && [...s].length <= max ? s : null;
}

/** Un monto positivo (o ≥ 0 con `cero`), con dos decimales como lo redondea la app. */
function monto(v: unknown, cero = false): number | null {
  if (typeof v !== "number" || !Number.isFinite(v) || v > MONTO_MAX) return null;
  if (cero ? v < 0 : v <= 0) return null;
  return Math.round(v * 100) / 100;
}

const divisa = (v: unknown) => (typeof v === "string" && KNOWN_CURRENCIES.has(v.toUpperCase()) ? v.toUpperCase() : null);

/** Una lista de ids distintos, como mucho 500. */
function ids(v: unknown): string[] | null {
  if (!Array.isArray(v) || v.length > LISTA_MAX) return null;
  const out = v.map(uuid);
  if (out.some((x) => x === null)) return null;
  return [...new Set(out as string[])];
}

function opcional<T>(o: Record<string, unknown>, k: string, leer: (v: unknown) => T | null): Leido<T | undefined> {
  if (!(k in o) || o[k] === undefined) return { ok: true, v: undefined };
  const v = leer(o[k]);
  return v === null ? entrada(k) : { ok: true, v };
}

/** Como `opcional`, pero `null` es un valor (quitar la fecha, quitar la subcategoría). */
function anulable<T>(o: Record<string, unknown>, k: string, leer: (v: unknown) => T | null): Leido<T | null | undefined> {
  if (k in o && o[k] === null) return { ok: true, v: null };
  return opcional(o, k, leer);
}

function leerId(o: Record<string, unknown>): Leido<string | null> {
  if (o.id === undefined || o.id === null) return { ok: true, v: null };
  const id = uuid(o.id);
  return id ? { ok: true, v: id } : entrada("id");
}

async function zona(ctx: ToolContext): Promise<string> {
  return (await zoneOf(ctx, {}, loadPrefs(ctx))).tz;
}

/** El inicio del día en tu zona, que es lo que guarda un selector de fecha de la app (medianoche). */
const inicioDelDia = (d: Day, tz: string) => zonedDayStartUtc(d, tz).toISOString();
const diaDe = (instante: string | null | undefined, tz: string): Day | null => (instante ? dayInZone(new Date(instante), tz) : null);

/** ¿Igual a lo guardado? Listas como conjuntos, números por valor e instantes por milisegundo (PostgREST no los escribe como `toISOString`). */
export function igual(a: unknown, b: unknown): boolean {
  if (Array.isArray(a) || Array.isArray(b)) {
    const x = [...((a as unknown[]) ?? [])].map(String).sort();
    const y = [...((b as unknown[]) ?? [])].map(String).sort();
    return x.length === y.length && x.every((v, i) => v === y[i]);
  }
  if (typeof a === "number" || typeof b === "number") return num(a as string | number | null) === num(b as string | number | null);
  if (typeof a === "string" && typeof b === "string" && INSTANTE_RE.test(a) && INSTANTE_RE.test(b)) return Date.parse(a) === Date.parse(b);
  return (a ?? null) === (b ?? null);
}

function soloCambios(fila: Record<string, unknown> | null, deseado: Record<string, unknown>): Record<string, unknown> {
  if (!fila) return deseado;
  const out: Record<string, unknown> = {};
  for (const [k, v] of Object.entries(deseado)) if (!(k in fila) || !igual(fila[k], v)) out[k] = v;
  return out;
}

/**
 * Si cambia una columna de un grupo de coherencia, viaja el grupo ENTERO: las demás con lo que ya tenía la fila (o lo
 * deseado, si también se pidió). `apply_delta` rechaza un grupo a medias.
 */
export function completarGrupo(plano: Record<string, unknown>, grupo: readonly string[], fila: Record<string, unknown> | null, deseado: Record<string, unknown>): void {
  if (!grupo.some((c) => c in plano)) return;
  for (const c of grupo) if (!(c in plano)) plano[c] = c in deseado ? deseado[c] : (fila?.[c] ?? null);
}

async function escribir(p: PeticionDeEscritura, fn: WebRpc, entidad: string, id: string, plano: Record<string, unknown>): Promise<RespuestaDeEscritura | null> {
  const paquete = empaquetar(entidad, plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc(fn, { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? null : r;
}

async function guardar(
  p: PeticionDeEscritura,
  fn: WebRpc,
  entidad: string,
  id: string,
  fila: Record<string, unknown> | null,
  deseado: Record<string, unknown>,
  grupo?: readonly string[],
): Promise<RespuestaDeEscritura> {
  const plano = soloCambios(fila, deseado);
  if (grupo) completarGrupo(plano, grupo, fila, deseado);
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true } };
  const fallo = await escribir(p, fn, entidad, id, plano);
  if (fallo) return fallo;
  return { ok: true, status: fila ? 200 : 201, body: { id, creada: !fila } };
}

/** Borrar: la base comprueba que exista (404) y lo deja como tombstone. */
function borrador(fn: WebRpc): RutaDeEscritura {
  return {
    escribir: async (p) => {
      const id = uuid(objeto(p.cuerpo)?.id);
      if (!id) return entrada("id");
      const r = await p.rpc(fn, { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
      if (!r.ok) return r;
      return { ok: true, status: 200, body: { id, borrada: true } };
    },
  };
}

/**
 * Borrar un pago planificado y quitar sus borradores pendientes de la Bandeja, como `deleteScheduledPayment` de la app. Sus
 * registros se quedan (decisión de Jürgen del 29-dic-2026). El pago primero: si la base no lo deja (Grupos), los borradores
 * no se tocan.
 */
async function borrarPago(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const r = await borrador("web_delete_scheduled_payment").escribir(p);
  const id = uuid(objeto(p.cuerpo)?.id);
  if (r.ok && id) await quitarBorradores(p, id);
  return r;
}

/**
 * Descartar y eliminar cada uno: la base solo elimina lo archivado, y con el pago ya borrado no hay fecha que saltar
 * (`web_inbox_move_payment`). Uno unido a otro aviso se queda: dentro lleva una compra de verdad por revisar. Si algo falla,
 * o la nube no tiene web9_01, el borrador sigue en la Bandeja y el pago está borrado igual.
 */
async function quitarBorradores(p: PeticionDeEscritura, pago: string): Promise<void> {
  try {
    const lazos = await leerLazos(p.lector, [["payment_ref", `eq.${pago}`], ["status_raw", "eq.pending"]]);
    for (const [id, lazo] of lazos ?? []) {
      if (lazo.joined) continue;
      const d = await p.rpc("web_discard_linked_draft", { p_sync_id: id, p_occurrence: null, p_payment: null, p_row_hlc: p.reloj.siguiente() });
      if (d.ok) await p.rpc("web_delete_draft", { p_sync_id: id, p_row_hlc: p.reloj.siguiente() });
    }
  } catch (err) {
    console.error(JSON.stringify({ evento: "web_borradores_de_pago", error: err instanceof Error ? err.name : "desconocido" }));
  }
}

async function unaFila<T>(ctx: ToolContext, tabla: string, cols: string, id: string): Promise<T | null> {
  const [f] = await ctx.reader.one<T>(tabla, [["select", cols], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  return f ?? null;
}

// ─── Presupuestos ──────────────────────────────────────────────────────────────────────────────────────────────

export const GRUPO_BUDGET = ["limit_amount", "currency_code", "natures", "subcategory_ids", "account_ids", "tag_refs"] as const;
const COLS_BUDGET = "sync_id,name,currency_code,limit_amount,period_type,start_date,end_date,natures,subcategory_ids,account_ids,tag_refs,is_active,include_shared_expenses";

interface FilaBudget {
  sync_id: string;
  name: string | null;
  currency_code: string | null;
  limit_amount: number | string | null;
  period_type: string | null;
  start_date: string | null;
  end_date: string | null;
  natures: string[] | null;
  subcategory_ids: string[] | null;
  account_ids: string[] | null;
  tag_refs: string[] | null;
  is_active: boolean | null;
  include_shared_expenses: boolean | null;
}

/** Los porcentajes con los que nace un presupuesto (`PrimerosPasosPlanningLogic`): los que propone el asistente de la app. */
export const ALERTAS_AL_CREAR: readonly number[] = [75, 100];
const ALERTAS_MAX = 20;

/** Porcentajes enteros de 1 a 100, sin repetir y en orden. Vacío: sin alertas. */
export const alertasDe = (v: unknown): number[] | null =>
  Array.isArray(v) && v.length <= ALERTAS_MAX && v.every((x) => typeof x === "number" && Number.isInteger(x) && x >= 1 && x <= 100) ? [...new Set(v as number[])].sort((a, b) => a - b) : null;

/** Las reglas del límite, con el nombre de la web y el valor crudo que guarda la app (`LimiteDelPresupuesto.Regla`). */
const REGLAS = { fijo: null, segun_ingresos: "incomePercent", segun_gasto: "typicalSpending" } as const;
type Regla = keyof typeof REGLAS;

/** El porcentaje de «según lo que ganas», de 1 a 100, como el campo del editor de la app. */
const porcentajeDe = (v: unknown): number | null => (typeof v === "number" && Number.isFinite(v) && v >= 1 && v <= 100 ? Math.round(v * 10_000) / 10_000 : null);

const naturalezasDe = (v: unknown): string[] | null =>
  Array.isArray(v) && v.length <= NATURALEZAS.length && v.every((x) => (NATURALEZAS as readonly unknown[]).includes(x)) ? [...new Set(v as string[])] : null;

async function guardarPresupuesto(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nuevo = idLeido.v === null;

  const nombre = nuevo || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX) : undefined;
  if (nombre === null) return entrada("nombre");
  const limite = opcional(o, "limite", (v) => monto(v));
  if (!limite.ok) return limite;
  const div = opcional(o, "divisa", divisa);
  if (!div.ok) return div;
  const periodo = opcional(o, "periodo", (v) => ((PERIODOS as readonly unknown[]).includes(v) ? (v as string) : null));
  if (!periodo.ok) return periodo;
  const desde = opcional(o, "desde", dia);
  if (!desde.ok) return desde;
  const hasta = opcional(o, "hasta", dia);
  if (!hasta.ok) return hasta;
  const cuentas = opcional(o, "cuentas", ids);
  if (!cuentas.ok) return cuentas;
  const subcategorias = opcional(o, "subcategorias", ids);
  if (!subcategorias.ok) return subcategorias;
  const etiquetas = opcional(o, "etiquetas", ids);
  if (!etiquetas.ok) return etiquetas;
  const naturalezas = opcional(o, "naturalezas", naturalezasDe);
  if (!naturalezas.ok) return naturalezas;
  const activo = opcional(o, "activo", (v) => (typeof v === "boolean" ? v : null));
  if (!activo.ok) return activo;
  const conGrupos = opcional(o, "con_grupos", (v) => (typeof v === "boolean" ? v : null));
  if (!conGrupos.ok) return conGrupos;
  const regla = opcional(o, "regla", (v) => (typeof v === "string" && Object.hasOwn(REGLAS, v) ? (v as Regla) : null));
  if (!regla.ok) return regla;
  const porcentaje = opcional(o, "porcentaje", porcentajeDe);
  if (!porcentaje.ok) return porcentaje;
  const alertas = opcional(o, "alertas", alertasDe);
  if (!alertas.ok) return alertas;
  if (nuevo && limite.v === undefined) return entrada("limite");
  if (nuevo && !div.v) return entrada("divisa");

  const fila = idLeido.v ? await unaFila<FilaBudget>(p.lector, "budgets", COLS_BUDGET, idLeido.v) : null;
  if (!nuevo && !fila) return { ok: false, error: "not_found" };
  const id = idLeido.v ?? crypto.randomUUID();
  const tz = await zona(p.lector);

  const deseado: Record<string, unknown> = {};
  if (nombre !== undefined) deseado.name = nombre;
  if (limite.v !== undefined) deseado.limit_amount = limite.v;
  if (div.v !== undefined) deseado.currency_code = div.v;
  if (cuentas.v !== undefined) deseado.account_ids = cuentas.v;
  if (subcategorias.v !== undefined) deseado.subcategory_ids = subcategorias.v;
  if (etiquetas.v !== undefined) deseado.tag_refs = etiquetas.v;
  if (naturalezas.v !== undefined) deseado.natures = naturalezas.v;
  if (activo.v !== undefined) deseado.is_active = activo.v;
  if (conGrupos.v !== undefined) deseado.include_shared_expenses = conGrupos.v;
  const avisa = alertas.v ?? (nuevo ? [...ALERTAS_AL_CREAR] : undefined);
  // Como el editor de la app: sin porcentajes, apagadas y sin lista.
  if (avisa) Object.assign(deseado, { alert_enabled: avisa.length > 0, alert_thresholds: avisa.length > 0 ? avisa.map(String) : null });

  // El período: un presupuesto único lleva sus dos días (`BudgetEditorView.uniqueRangeIsValid`); los demás, ninguno.
  if (nuevo || periodo.v !== undefined || desde.v !== undefined || hasta.v !== undefined) {
    const periodoFinal = periodo.v ?? fila?.period_type ?? "monthly";
    if (periodoFinal === "unique") {
      const d = desde.v ?? diaDe(fila?.start_date, tz);
      const h = hasta.v ?? diaDe(fila?.end_date, tz);
      if (!d) return entrada("desde");
      if (!h || h < d) return entrada("hasta");
      Object.assign(deseado, { period_type: "unique", start_date: inicioDelDia(d, tz), end_date: inicioDelDia(h, tz) });
    } else {
      Object.assign(deseado, { period_type: periodoFinal, start_date: null, end_date: null });
    }
  }

  // La regla del límite (`BudgetEditorViewModel.saveBudget`): fuera de un mensual, «fijo»; el porcentaje, solo en «según lo que ganas».
  let guardada: Record<string, unknown> | null = fila as unknown as Record<string, unknown> | null;
  const dejaDeSerMensual = deseado.period_type !== undefined && deseado.period_type !== "monthly";
  if (regla.v !== undefined || porcentaje.v !== undefined || dejaDeSerMensual) {
    const antes = fila ? (await leerExtras(p.lector, ["sync_id", `eq.${id}`])).regla.get(id) : undefined;
    if (antes) guardada = { ...guardada, limit_rule: antes.limit_rule, limit_rule_percent: antes.limit_rule_percent };
    const periodoFinal = (deseado.period_type as string | undefined) ?? fila?.period_type ?? "monthly";
    const deAntes = (Object.keys(REGLAS) as Regla[]).find((k) => REGLAS[k] === (antes?.limit_rule ?? null)) ?? "fijo";
    // Un porcentaje sin regla es de «según lo que ganas»: así no la quita una lectura de la regla que falló.
    const final = periodoFinal === "monthly" ? (regla.v ?? (porcentaje.v !== undefined ? "segun_ingresos" : deAntes)) : "fijo";
    const pct = final === "segun_ingresos" ? (porcentaje.v ?? porcentajeDe(num(antes?.limit_rule_percent ?? null))) : null;
    if (final === "segun_ingresos" && pct === null) return entrada("porcentaje");
    if (!nuevo || final !== "fijo") Object.assign(deseado, { limit_rule: REGLAS[final], limit_rule_percent: pct });
  }

  if (nuevo) {
    // Lo que pone la app al crear un presupuesto (`Budget.init`). Sin filtros: todo gasto cuenta.
    Object.assign(deseado, {
      account_ids: deseado.account_ids ?? [],
      subcategory_ids: deseado.subcategory_ids ?? [],
      tag_refs: deseado.tag_refs ?? [],
      natures: deseado.natures ?? [],
      is_active: deseado.is_active ?? true,
      created_at: new Date(p.nowMs).toISOString(),
      is_favorite: false,
      favorite_order: 0,
      include_shared_expenses: deseado.include_shared_expenses ?? true,
    });
  }
  // Crear uno activo, o activar el que estaba inactivo, suma uno.
  if (deseado.is_active === true && (nuevo || guardada?.is_active === false)) {
    const freno = await frenarPresupuestos(p, nuevo ? null : id);
    if (freno) return freno;
  }
  // Lo que ya había de las alertas: solo hace falta para no reescribir lo mismo.
  if (avisa && fila) guardada = { ...guardada, ...(await alertasGuardadas(p.lector, id)) };
  const r = await guardar(p, "web_upsert_budget", "budgets", id, guardada, deseado, GRUPO_BUDGET);
  if (!r.ok || !nuevo || !avisa?.length) return r;
  return { ...r, body: { ...(r.body as object), avisos_encendidos: await encenderAlertas(p) } };
}

async function alertasGuardadas(ctx: ToolContext, id: string): Promise<Record<string, unknown>> {
  const f = (await leerExtras(ctx, ["sync_id", `eq.${id}`])).alertas.get(id);
  return f ? { alert_enabled: f.alert_enabled, alert_thresholds: f.alert_thresholds } : {};
}

/**
 * El interruptor general de «Alertas de presupuesto»: sin él, el iPhone no manda ninguna. Al crear uno con alertas se enciende,
 * como en la app. `false`: sigue apagado (sin web9_22, o ganó un cambio posterior); el presupuesto ya está guardado y la página lo dice.
 */
async function encenderAlertas(p: PeticionDeEscritura): Promise<boolean> {
  if (await alertasEncendidas(p.lector)) return true;
  const r = await p.rpc("web_set_budget_alerts", { p_on: true, p_hlc: p.reloj.siguiente() });
  return r.ok && objeto(r.value)?.applied === true;
}

/** `POST /api/presupuestos/alertas` `{encendidas}`: el interruptor general, desde Ajustes o el formulario. */
async function guardarAlertas(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const encendidas = objeto(p.cuerpo)?.encendidas;
  if (typeof encendidas !== "boolean") return entrada("encendidas");
  const r = await p.rpc("web_set_budget_alerts", { p_on: encendidas, p_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  // Si ganó un cambio posterior del iPhone, manda ese.
  return { ok: true, status: 200, body: { encendidas: objeto(r.value)?.applied === true ? encendidas : await alertasEncendidas(p.lector) } };
}

const FAVORITOS_MAX = 200;

/**
 * `POST /api/presupuestos/favoritos` `{ids}`: los presupuestos con estrella, en su orden (`BudgetsFavoritesSettingsViewModel`). Escribe
 * solo los que cambian: los que entran, los que se mueven y los que salen, que vuelven a 0. Si algo falla a medias, repetirlo termina.
 *
 * `{id, favorito}`: la estrella de uno (`BudgetWidgetFavoriteLogic`): entra al final, o sale y los demás se corren.
 */
async function guardarFavoritos(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  const uno = o && "favorito" in o ? { id: uuid(o.id), favorito: o.favorito } : null;
  if (uno && (!uno.id || typeof uno.favorito !== "boolean")) return entrada(uno.id ? "favorito" : "id");
  const crudos = uno ? [] : o?.ids;
  if (!Array.isArray(crudos) || crudos.length > FAVORITOS_MAX) return entrada("ids");
  let pedidos = crudos.map(uuid);
  if (pedidos.some((x) => x === null) || new Set(pedidos).size !== pedidos.length) return entrada("ids");
  const filas = await p.lector.reader.all<{ sync_id: string; is_favorite: boolean | null; favorite_order: number | null }>("budgets", [
    ["select", "sync_id,is_favorite,favorite_order"],
    NOT_DELETED,
    ["order", "sync_id.asc"],
  ]);
  const de = new Map(filas.rows.map((f) => [f.sync_id.toLowerCase(), f]));
  if (uno) {
    const otros = [...de].filter(([id, f]) => f.is_favorite === true && id !== uno.id).sort(([, a], [, b]) => (a.favorite_order ?? 0) - (b.favorite_order ?? 0));
    pedidos = [...otros.map(([id]) => id), ...(uno.favorito ? [uno.id] : [])];
    if (!de.has(uno.id!)) return { ok: false, error: "not_found" };
  }
  if (pedidos.some((x) => !de.has(x!))) return { ok: false, error: "not_found" };
  for (const [id, f] of de) {
    const lugar = pedidos.indexOf(id);
    const deseado = { is_favorite: lugar >= 0, favorite_order: Math.max(0, lugar) };
    if (!deseado.is_favorite && f.is_favorite !== true) continue;
    const r = await guardar(p, "web_upsert_budget", "budgets", id, { ...f }, deseado);
    if (!r.ok) return r;
  }
  return { ok: true, status: 200, body: { ids: pedidos } };
}

// ─── Metas de ahorro ───────────────────────────────────────────────────────────────────────────────────────────

const COLS_META = "sync_id,name,target_amount,target_date,monthly_amount,currency_code,account_ids_raw,movements_raw,color_hex,sort_order,is_archived";

interface FilaMeta {
  sync_id: string;
  name: string | null;
  target_amount: number | string | null;
  target_date: string | null;
  monthly_amount: number | string | null;
  currency_code: string | null;
  account_ids_raw: string | null;
  movements_raw: string | null;
  color_hex: string | null;
  sort_order: number | null;
  is_archived: boolean | null;
}

/** «A,B» como lo escribe la app (`SavingsGoal.encodeAccountIDs`): `uuidString` en mayúsculas, sin repetir. */
export const cuentasRaw = (lista: readonly string[]) => [...new Set(lista.map((x) => x.toUpperCase()))].join(",");
const cuentasDeRaw = (raw: string | null) =>
  (raw ?? "")
    .split(",")
    .map((x) => x.trim().toLowerCase())
    .filter((x) => UUID_RE.test(x));

/** Un movimiento como lo codifica la app (`SavingsGoal.encode`): claves ordenadas, cuenta en mayúsculas, segundos desde 1970. */
export function movimientoRaw(tipo: "agregar" | "retirar" | "baja" | "interes", cuenta: string, centimos: number, nowMs: number): Record<string, unknown> {
  return { cuenta: cuenta.toUpperCase(), fecha: nowMs / 1000, monto: tipo === "retirar" || tipo === "baja" ? -centimos : centimos, tipo };
}

/** `{"<CUENTA>": céntimos}` como lo escribe la app (`SavingsGoal.initialAllocations`): claves en mayúsculas y ordenadas, sin ceros. */
export function inicialRaw(apartado: ReadonlyMap<string, number>): string {
  const partes = [...apartado].filter(([, c]) => c > 0).map(([id, c]) => [id.toUpperCase(), c] as const);
  return partes.length ? JSON.stringify(Object.fromEntries(partes.sort(([a], [b]) => (a < b ? -1 : 1)))) : "";
}

/** «Para empezar, de lo que ya hay»: `{cuenta: monto}`, solo de sus cuentas y sin pasar de lo que hay sin asignar en cada una. */
async function leerInicial(ctx: ToolContext, v: unknown, cuentas: readonly string[]): Promise<Leido<Map<string, number>>> {
  const out = new Map<string, number>();
  if (v === undefined || v === null) return { ok: true, v: out };
  const o = objeto(v);
  if (!o) return entrada("inicial");
  for (const [k, x] of Object.entries(o)) {
    const [id, cantidad] = [uuid(k), monto(x, true)];
    if (!id || !cuentas.includes(id) || cantidad === null) return entrada("inicial");
    if (cantidad > 0) out.set(id, Math.round(cantidad * 100));
  }
  if (out.size === 0) return { ok: true, v: out };
  const disponible = new Map((await disponibleParaMetas(ctx)).cuentas.map((c) => [c.id, Math.round(c.disponible * 100)]));
  return [...out].some(([id, c]) => c > (disponible.get(id) ?? 0)) ? entrada("inicial_tope") : { ok: true, v: out };
}

/** La lista de movimientos guardada, o `null` si no se lee (y entonces no se reescribe). */
export function movimientosGuardados(raw: string | null): unknown[] | null {
  if (!raw) return [];
  try {
    const v = JSON.parse(raw) as unknown;
    return Array.isArray(v) ? v : null;
  } catch {
    return null;
  }
}

async function moverDinero(p: PeticionDeEscritura, id: string, fila: FilaMeta, m: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const tipo = m.tipo === "agregar" || m.tipo === "retirar" ? m.tipo : null;
  if (!tipo) return entrada("tipo");
  const cuenta = uuid(m.cuenta);
  if (!cuenta || !cuentasDeRaw(fila.account_ids_raw).includes(cuenta)) return entrada("cuenta");
  const cantidad = monto(m.monto);
  if (cantidad === null) return entrada("monto");
  const centimos = Math.round(cantidad * 100);
  const guardados = movimientosGuardados(fila.movements_raw);
  if (!guardados) return { ok: false, error: "not_allowed" };

  // El tope, con el mismo cálculo que pinta la pantalla (`MetaHojas.tope`).
  const foto = await leerMetas(p.lector);
  const tope =
    tipo === "agregar"
      ? (foto.cuentas.find((c) => c.id === cuenta)?.sin_asignar ?? 0)
      : (foto.metas.find((x) => x.id === id)?.por_cuenta.find((c) => c.id === cuenta)?.monto ?? 0);
  if (centimos > Math.round(Math.max(0, tope) * 100)) return entrada("monto_tope");

  const lista = [...guardados, movimientoRaw(tipo, cuenta, centimos, p.nowMs)];
  const fallo = await escribir(p, "web_upsert_savings_goal", "savings_goals", id, { movements_raw: JSON.stringify(lista) });
  if (fallo) return fallo;
  return { ok: true, status: 200, body: { id, movida: true } };
}

async function guardarMeta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nueva = idLeido.v === null;

  if ("mover" in o) {
    const m = objeto(o.mover);
    if (!m || !idLeido.v) return entrada("mover");
    const fila = await unaFila<FilaMeta>(p.lector, "savings_goals", COLS_META, idLeido.v);
    if (!fila) return { ok: false, error: "not_found" };
    return moverDinero(p, idLeido.v, fila, m);
  }

  const nombre = nueva || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX) : undefined;
  if (nombre === null) return entrada("nombre");
  const objetivo = opcional(o, "objetivo", (v) => monto(v));
  if (!objetivo.ok) return objetivo;
  const mensual = opcional(o, "mensual", (v) => monto(v, true));
  if (!mensual.ok) return mensual;
  const color = opcional(o, "color", (v) => (typeof v === "string" && COLOR_RE.test(v) ? v.toUpperCase() : null));
  if (!color.ok) return color;
  const fecha = anulable(o, "fecha", dia);
  if (!fecha.ok) return fecha;
  const cuentas = opcional(o, "cuentas", ids);
  if (!cuentas.ok) return cuentas;
  if (cuentas.v !== undefined && cuentas.v.length === 0) return entrada("cuentas");
  if (nueva && objetivo.v === undefined) return entrada("objetivo");
  if (nueva && !cuentas.v) return entrada("cuentas");

  const fila = idLeido.v ? await unaFila<FilaMeta>(p.lector, "savings_goals", COLS_META, idLeido.v) : null;
  if (!nueva && !fila) return { ok: false, error: "not_found" };
  const id = idLeido.v ?? crypto.randomUUID();
  const tz = await zona(p.lector);

  const deseado: Record<string, unknown> = {};
  if (nombre !== undefined) deseado.name = nombre;
  if (objetivo.v !== undefined) deseado.target_amount = objetivo.v;
  if (mensual.v !== undefined) deseado.monthly_amount = mensual.v;
  if (color.v !== undefined) deseado.color_hex = color.v;
  if (fecha.v !== undefined) deseado.target_date = fecha.v === null ? null : inicioDelDia(fecha.v, tz);

  if (cuentas.v !== undefined) {
    // Sus cuentas tienen que existir: la divisa de una meta nueva sale de la primera.
    const vivas = (
      await p.lector.reader.all<{ sync_id: string; currency_code: string | null; is_system_account: boolean | null }>("accounts", [
        ["select", "sync_id,currency_code,is_system_account"],
        NOT_DELETED,
      ])
    ).rows;
    const porId = new Map(vivas.filter((c) => c.is_system_account !== true).map((c) => [c.sync_id.toLowerCase(), c]));
    if (cuentas.v.some((c) => !porId.has(c))) return entrada("cuentas");
    // Comparadas como conjunto: si no cambian, el orden que eligió la persona en el iPhone se conserva.
    if (!fila || !igual(cuentasDeRaw(fila.account_ids_raw), cuentas.v)) deseado.account_ids_raw = cuentasRaw(cuentas.v);
    if (nueva) deseado.currency_code = (porId.get(cuentas.v[0]!)!.currency_code ?? "PEN").toUpperCase();
  }

  if (nueva) {
    const inicial = await leerInicial(p.lector, o.inicial, cuentas.v!);
    if (!inicial.ok) return inicial;
    // Lo que pone la app al crear una meta (`SavingsGoal.init`, `MetasServicio.crear`): al final de la lista.
    const todas = (await p.lector.reader.all<{ sort_order: number | null }>("savings_goals", [["select", "sort_order"], NOT_DELETED])).rows;
    Object.assign(deseado, {
      monthly_amount: deseado.monthly_amount ?? 0,
      color_hex: deseado.color_hex ?? "#0E9F8A",
      icon_name: "target",
      sort_order: todas.length,
      is_archived: false,
      initial_allocations_raw: inicialRaw(inicial.v),
      movements_raw: "",
      created_at: new Date(p.nowMs).toISOString(),
    });
  }
  const comparable = fila ? ({ ...fila, account_ids_raw: undefined } as Record<string, unknown>) : null;
  if (comparable) delete comparable.account_ids_raw;
  return guardar(p, "web_upsert_savings_goal", "savings_goals", id, comparable, deseado);
}

// ─── Pagos planificados ────────────────────────────────────────────────────────────────────────────────────────

export const GRUPO_SPLIT = ["amount", "split_type", "split_total_amount", "split_participant_ids_raw", "split_values_raw"] as const;
const COLS_PAGO =
  "sync_id,name,note,amount,currency_code,transaction_type,account_ref,subcategory_ref,is_recurring,recurrence_type,recurrence_interval," +
  "next_due_date,end_date,day_of_month,selected_weekdays,yearly_month,yearly_day,is_active,created_at,last_paid_date,skipped_dates_raw," +
  "group_zone_id,split_type,split_total_amount," +
  "split_participant_ids_raw,split_values_raw";

interface FilaPago {
  sync_id: string;
  name: string | null;
  note: string | null;
  amount: number | string | null;
  currency_code: string | null;
  transaction_type: string | null;
  account_ref: string | null;
  subcategory_ref: string | null;
  is_recurring: boolean | null;
  recurrence_type: string | null;
  recurrence_interval: number | null;
  next_due_date: string | null;
  end_date: string | null;
  day_of_month: number | null;
  selected_weekdays: string[] | string | null;
  yearly_month: number | null;
  yearly_day: number | null;
  is_active: boolean | null;
  created_at: string | null;
  last_paid_date: string | null;
  skipped_dates_raw: string[] | string | null;
  group_zone_id: string | null;
  split_type: string | null;
  split_total_amount: number | string | null;
  split_participant_ids_raw: string | null;
  split_values_raw: string | null;
  loan_principal?: number | string | null;
  sale_total?: number | string | null;
  sale_person_zone_id?: string | null;
}

/** El pago con lo que lo hace intocable desde la web, si la nube deja leerlo (esas columnas llegaron después). */
async function leerPago(ctx: ToolContext, id: string): Promise<FilaPago | null> {
  const f = await unaFila<FilaPago>(ctx, "scheduled_payments", COLS_PAGO, id);
  if (!f) return null;
  const extra = await unaFila<Partial<FilaPago>>(ctx, "scheduled_payments", "loan_principal,sale_total,sale_person_zone_id", id).then(
    (r) => r ?? {},
    () => ({}),
  );
  return { ...f, ...extra };
}

/** De Grupos, préstamo o venta en cuotas: los préstamos y las ventas se cambian en Cuotas (`escrituraPrestamos.ts`, `escrituraVentas.ts`). */
export const pagoBloqueado = (f: Pick<FilaPago, "group_zone_id" | "loan_principal" | "sale_total" | "sale_person_zone_id">) =>
  !!f.group_zone_id || !!f.sale_person_zone_id || num(f.loan_principal ?? null) !== null || num(f.sale_total ?? null) !== null;

const entero = (min: number, max: number) => (v: unknown) => (typeof v === "number" && Number.isInteger(v) && v >= min && v <= max ? v : null);

/** Los días de la semana elegidos, 1 = domingo … 7 = sábado como `Calendar.weekday`: al menos uno. */
const diasDeSemana = (v: unknown): number[] | null =>
  Array.isArray(v) && v.length > 0 && v.length <= 7 && v.every((x) => entero(1, 7)(x) !== null) ? [...new Set(v as number[])].sort((a, b) => a - b) : null;

/** Los días de repetición guardados. */
const diasGuardados = (f: Pick<FilaPago, "day_of_month" | "selected_weekdays" | "yearly_month" | "yearly_day">): RepeatDays => ({
  day_of_month: f.day_of_month,
  weekdays: [...parseWeekdays(f.selected_weekdays)].filter((n) => n >= 1 && n <= 7).sort((a, b) => a - b),
  yearly_month: f.yearly_month,
  yearly_day: f.yearly_day,
});

/**
 * Los días de repetición con los que queda el pago: lo que llegó; si no, lo guardado mientras la fecha y la frecuencia no
 * cambien; y si cambian, lo que diga `repeatDaysFor`. Sin esto, poner una fecha de fin a un pago del 31 lo dejaba en el 28.
 */
function diasDelPago(frec: string, inicio: Day, pedido: Partial<RepeatDays>, fila: FilaPago | null, tz: string): RepeatDays {
  const mismaFrecuencia = !!fila && (fila.recurrence_type ?? "monthly") === frec;
  const guardados = mismaFrecuencia ? diasGuardados(fila) : undefined;
  const deLaFecha = repeatDaysFor(frec, inicio, guardados);
  const base = guardados && diaDe(fila!.next_due_date, tz) === inicio ? guardados : deLaFecha;
  return {
    day_of_month: frec === "monthly" ? (pedido.day_of_month ?? base.day_of_month ?? deLaFecha.day_of_month) : null,
    weekdays: frec === "weekly" ? (pedido.weekdays ?? (base.weekdays.length > 0 ? base.weekdays : deLaFecha.weekdays)) : [],
    yearly_month: frec === "yearly" ? (pedido.yearly_month ?? base.yearly_month ?? deLaFecha.yearly_month) : null,
    yearly_day: frec === "yearly" ? (pedido.yearly_day ?? base.yearly_day ?? deLaFecha.yearly_day) : null,
  };
}

/**
 * Lo que cambia al crear un pago desde un registro (`recurrente.ts`): su primera fecha puede ser la del registro, y `completar`
 * pone lo que el formulario no manda y la próxima fecha tras darlo por pagado.
 */
export interface DesdeRegistro {
  completar: (pago: Record<string, unknown>, cal: { tz: string; primerDia: 1 | 2; hoy: Day }) => Record<string, unknown>;
}

export async function guardarPago(p: PeticionDeEscritura, desde?: DesdeRegistro): Promise<RespuestaDeEscritura> {
  const o = objeto(p.cuerpo);
  if (!o) return entrada("cuerpo");
  const idLeido = leerId(o);
  if (!idLeido.ok) return idLeido;
  const nuevo = idLeido.v === null;

  const nombre = nuevo || "nombre" in o ? nombreLimpio(o.nombre, NOMBRE_MAX) : undefined;
  if (nombre === null) return entrada("nombre");
  const importe = opcional(o, "monto", (v) => monto(v));
  if (!importe.ok) return importe;
  const div = opcional(o, "divisa", divisa);
  if (!div.ok) return div;
  const tipo = opcional(o, "tipo", (v) => (v === "expense" || v === "income" ? v : null));
  if (!tipo.ok) return tipo;
  const cuenta = opcional(o, "cuenta", uuid);
  if (!cuenta.ok) return cuenta;
  const sub = anulable(o, "subcategoria", uuid);
  if (!sub.ok) return sub;
  const nota = opcional(o, "nota", (v) => (typeof v === "string" && [...v].length <= NOTA_MAX ? v.replace(UNSAFE_CHARS, "").trim() : null));
  if (!nota.ok) return nota;
  const recurrente = opcional(o, "recurrente", (v) => (typeof v === "boolean" ? v : null));
  if (!recurrente.ok) return recurrente;
  const frecuencia = opcional(o, "frecuencia", (v) => ((FRECUENCIAS as readonly unknown[]).includes(v) ? (v as string) : null));
  if (!frecuencia.ok) return frecuencia;
  const cada = opcional(o, "cada", (v) => (typeof v === "number" && Number.isInteger(v) && v >= 1 && v <= CADA_MAX ? v : null));
  if (!cada.ok) return cada;
  const fecha = opcional(o, "fecha", dia);
  if (!fecha.ok) return fecha;
  const hasta = anulable(o, "hasta", dia);
  if (!hasta.ok) return hasta;
  const diaMes = opcional(o, "dia_del_mes", entero(1, 31));
  if (!diaMes.ok) return diaMes;
  const semana = opcional(o, "dias_semana", diasDeSemana);
  if (!semana.ok) return semana;
  const mesAnual = opcional(o, "mes_anual", entero(1, 12));
  if (!mesAnual.ok) return mesAnual;
  const diaAnual = opcional(o, "dia_anual", entero(1, 31));
  if (!diaAnual.ok) return diaAnual;
  const activo = opcional(o, "activo", (v) => (typeof v === "boolean" ? v : null));
  if (!activo.ok) return activo;
  if (nuevo && importe.v === undefined) return entrada("monto");
  if (nuevo && !div.v) return entrada("divisa");
  if (nuevo && !cuenta.v) return entrada("cuenta");
  if (nuevo && !fecha.v) return entrada("fecha");

  const fila = idLeido.v ? await leerPago(p.lector, idLeido.v) : null;
  if (!nuevo && !fila) return { ok: false, error: "not_found" };
  // De un préstamo en pausa solo se puede «Reanudar», como en su pantalla del iPhone; lo demás se cambia en Cuotas.
  const reanudaPrestamo = fila && !fila.group_zone_id && num(fila.loan_principal ?? null) !== null && activo.v === true && Object.keys(o).every((k) => k === "id" || k === "activo");
  if (fila && pagoBloqueado(fila) && !reanudaPrestamo) return { ok: false, error: "not_allowed" };
  const id = idLeido.v ?? crypto.randomUUID();
  const prefsP = loadPrefs(p.lector);
  const tz = (await zoneOf(p.lector, {}, prefsP)).tz;
  const fw = firstWeekday(await prefsP, {});
  const hoy = dayInZone(new Date(p.nowMs), tz);
  // Como el selector de la app al crear (`ScheduledPaymentEditorView.startDateRow`).
  if (nuevo && !desde && fecha.v! < hoy) return entrada("fecha");

  if (cuenta.v) {
    const c = await unaFila<{ sync_id: string; is_system_account: boolean | null }>(p.lector, "accounts", "sync_id,is_system_account", cuenta.v);
    if (!c || c.is_system_account === true) return entrada("cuenta");
  }
  if (sub.v) {
    const s = await unaFila<{ sync_id: string }>(p.lector, "subcategories", "sync_id", sub.v);
    if (!s) return entrada("subcategoria");
  }

  const deseado: Record<string, unknown> = {};
  if (nombre !== undefined) deseado.name = nombre;
  if (importe.v !== undefined) deseado.amount = importe.v;
  if (div.v !== undefined) deseado.currency_code = div.v;
  if (tipo.v !== undefined) deseado.transaction_type = tipo.v;
  if (cuenta.v !== undefined) deseado.account_ref = cuenta.v;
  if (sub.v !== undefined) deseado.subcategory_ref = sub.v;
  if (nota.v !== undefined) deseado.note = nota.v === "" ? null : nota.v;
  if (activo.v !== undefined) deseado.is_active = activo.v;

  // El calendario: si cambia algo de él, se reescribe entero como `ScheduledPaymentEditorViewModel.save`.
  const pedido: Partial<RepeatDays> = { day_of_month: diaMes.v, weekdays: semana.v, yearly_month: mesAnual.v, yearly_day: diaAnual.v };
  if (nuevo || [recurrente.v, frecuencia.v, cada.v, fecha.v, hasta.v, ...Object.values(pedido)].some((v) => v !== undefined)) {
    const esRecurrente = recurrente.v ?? fila?.is_recurring !== false;
    const frec = frecuencia.v ?? fila?.recurrence_type ?? "monthly";
    if (!(FRECUENCIAS as readonly string[]).includes(frec)) return entrada("frecuencia");
    const inicio = fecha.v ?? diaDe(fila?.next_due_date, tz);
    if (!inicio) return entrada("fecha");
    const fin = hasta.v !== undefined ? hasta.v : diaDe(fila?.end_date, tz);
    if (esRecurrente && fin && fin < inicio) return entrada("hasta");
    const dias = diasDelPago(frec, inicio, pedido, fila, tz);
    if (dias.yearly_month && dias.yearly_day && dias.yearly_day > maxDayOfMonth(dias.yearly_month)) return entrada("dia_anual");
    const regla = {
      is_recurring: esRecurrente,
      recurrence_type: frec,
      recurrence_interval: cada.v ?? fila?.recurrence_interval ?? 1,
      day_of_month: dias.day_of_month,
      selected_weekdays: dias.weekdays.length > 0 ? dias.weekdays.map(String) : null,
      yearly_month: dias.yearly_month,
      yearly_day: dias.yearly_day,
      end_date: esRecurrente && fin ? inicioDelDia(fin, tz) : null,
    };
    const vence = esRecurrente ? firstDueDay({ sync_id: id, ...regla } as ScheduleRow, inicio, tz, fw) : inicio;
    Object.assign(deseado, regla, { next_due_date: inicioDelDia(vence, tz) });
  }

  // Activar uno pausado, como «Reanudar»: su próxima fecha es la primera desde hoy. Una fecha elegida a mano manda.
  if (fila?.is_active === false && activo.v === true && fecha.v === undefined) {
    const vence = resumedDueDay({ ...fila, ...deseado, payment_category: null } as ScheduleRow, hoy, tz, fw);
    if (vence && vence !== diaDe((deseado.next_due_date as string | undefined) ?? fila.next_due_date, tz)) deseado.next_due_date = inicioDelDia(vence, tz);
  }

  if (nuevo) {
    // Lo que pone la app al crear un pago (`ScheduledPayment.init`), sin reparto de grupo.
    Object.assign(deseado, {
      transaction_type: deseado.transaction_type ?? "expense",
      subcategory_ref: deseado.subcategory_ref ?? null,
      is_active: deseado.is_active ?? true,
      is_variable_amount: false,
      payment_category: "recurring",
      notify_on_due_date: true,
      notify_days_before: 0,
      skipped_dates_raw: [],
      created_at: new Date(p.nowMs).toISOString(),
      split_type: null,
      split_total_amount: null,
      split_participant_ids_raw: null,
      split_values_raw: null,
    });
    if (desde) Object.assign(deseado, desde.completar(deseado, { tz, primerDia: fw, hoy }));
  }
  return guardar(p, "web_upsert_scheduled_payment", "scheduled_payments", id, fila as unknown as Record<string, unknown> | null, deseado, GRUPO_SPLIT);
}

// ─── Lo editable ───────────────────────────────────────────────────────────────────────────────────────────────

export type Editable = { presupuesto: PresupuestoEditable | null } | { meta: MetaEditable | null } | { pago: PagoEditable | null };

export async function planificacionEditable(ctx: ToolContext, q: URLSearchParams): Promise<Editable> {
  const id = uuid(q.get("id"));
  if (!id) throw new InvalidInputError("id no es válido");
  const tipo = q.get("tipo");
  if (tipo !== "presupuesto" && tipo !== "meta" && tipo !== "pago") throw new InvalidInputError("tipo no es válido");
  const tz = await zona(ctx);
  if (tipo === "presupuesto") {
    const [f, extras] = await Promise.all([unaFila<FilaBudget>(ctx, "budgets", COLS_BUDGET, id), leerExtras(ctx, ["sync_id", `eq.${id}`])]);
    if (!f) return { presupuesto: null };
    const { regla, alertas } = extrasDe(id, f.period_type, extras);
    return {
      presupuesto: {
        id,
        nombre: f.name ?? "",
        limite: num(f.limit_amount) ?? 0,
        divisa: (f.currency_code ?? "USD").toUpperCase(),
        periodo: f.period_type ?? "monthly",
        desde: diaDe(f.start_date, tz),
        hasta: diaDe(f.end_date, tz),
        cuentas: (f.account_ids ?? []).map((x) => x.toLowerCase()),
        subcategorias: (f.subcategory_ids ?? []).map((x) => x.toLowerCase()),
        etiquetas: (f.tag_refs ?? []).map((x) => x.toLowerCase()),
        naturalezas: (f.natures ?? []).filter((n) => (NATURALEZAS as readonly string[]).includes(n)),
        regla: regla?.tipo ?? "fijo",
        porcentaje: regla?.porcentaje ?? null,
        activo: f.is_active !== false,
        con_grupos: f.include_shared_expenses !== false,
        alertas,
      },
    };
  }
  if (tipo === "meta") {
    const f = await unaFila<FilaMeta>(ctx, "savings_goals", COLS_META, id);
    if (!f) return { meta: null };
    return {
      meta: {
        id,
        nombre: f.name ?? "",
        objetivo: num(f.target_amount) ?? 0,
        mensual: num(f.monthly_amount) ?? 0,
        fecha: diaDe(f.target_date, tz),
        color: f.color_hex ?? null,
        divisa: (f.currency_code ?? "PEN").toUpperCase(),
        cuentas: cuentasDeRaw(f.account_ids_raw),
        movimientos_ilegibles: movimientosGuardados(f.movements_raw) === null,
      },
    };
  }
  const f = await leerPago(ctx, id);
  if (!f) return { pago: null };
  return {
    pago: {
      id,
      nombre: f.name ?? "",
      monto: num(f.amount) ?? 0,
      divisa: (f.currency_code ?? "USD").toUpperCase(),
      tipo: f.transaction_type === "income" ? "income" : "expense",
      cuenta: f.account_ref?.toLowerCase() ?? null,
      subcategoria: f.subcategory_ref?.toLowerCase() ?? null,
      nota: f.note ?? "",
      recurrente: f.is_recurring !== false,
      frecuencia: f.recurrence_type ?? "monthly",
      cada: f.recurrence_interval ?? 1,
      fecha: diaDe(f.next_due_date, tz),
      hasta: diaDe(f.end_date, tz),
      dia_del_mes: f.day_of_month,
      dias_semana: diasGuardados(f).weekdays,
      mes_anual: f.yearly_month,
      dia_anual: f.yearly_day,
      activo: f.is_active !== false,
      bloqueado: pagoBloqueado(f),
    },
  };
}

export const GUARDAR_PRESUPUESTO: RutaDeEscritura = { escribir: guardarPresupuesto };
export const BORRAR_PRESUPUESTO: RutaDeEscritura = borrador("web_delete_budget");
export const GUARDAR_ALERTAS_DE_PRESUPUESTO: RutaDeEscritura = { escribir: guardarAlertas };
export const GUARDAR_FAVORITOS_DE_PRESUPUESTO: RutaDeEscritura = { escribir: guardarFavoritos };
export const GUARDAR_META: RutaDeEscritura = { escribir: guardarMeta };
export const BORRAR_META: RutaDeEscritura = borrador("web_delete_savings_goal");
/** Guardar y, si vence hoy o ya venció, dejar su pendiente en la Bandeja al momento, como la app (PAGO-53). */
export const GUARDAR_PAGO: RutaDeEscritura = {
  escribir: async (p) => {
    const r = await guardarPago(p);
    if (r.ok) await llevarALaBandeja(p, (r.body as { id: string }).id);
    return r;
  },
};
export const BORRAR_PAGO: RutaDeEscritura = { escribir: borrarPago };
