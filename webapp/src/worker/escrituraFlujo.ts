/**
 * El plan del Flujo de caja desde la web (EST-59, EST-60, EST-65 y EST-66): crearlo, agregar, cambiar y quitar líneas, cuántos meses
 * ver, qué contar a futuro y reiniciarlo. Port de lo que escriben `CashFlowPlanViewModel`, `FlujoCambiarLimiteLogica` y
 * `FlujoPagosDeLineaLogica`; el cálculo, de `lecturas/flujoPlan.ts`.
 *
 * - `POST …/crear {lineas: [{clave, metodo, monto?}], ingreso?, nombre_ingreso?}`: las líneas elegidas de la propuesta, que aquí se
 *   vuelve a armar. `ingreso`: lo que la persona dijo que recibe si no había ninguno que proponer.
 * - `POST …/linea/agregar {ingreso, nombre?, subcategoria | categoria, metodo}`, `{pago, nombre?}` o `{ingreso, nombre, monto}`.
 * - `POST …/linea/calculo {linea, mes, metodo, …}`: con `manual`, `monto` y `alcance` (`mes`, `desde`, `todos`), o `monto` y `moneda`
 *   si va en otra, que vale para todos los meses; con `scheduled`, `pagos` y `extra`; con otro, vale para todos los meses.
 * - `POST …/linea/borrar {linea}` · `…/meses {adelante, atras}` · `…/considerar {clave, si}` · `…/reiniciar {}`.
 *
 * Todas leen el plan en el momento y escriben por web9_19, enteras o nada. Sin ella, `escritura_apagada`.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, monthStart, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { KNOWN_CURRENCIES } from "./escrituraMovimientos";
import { empaquetar, type EscrituraError } from "./escrituraPersonal";
import { apagados, id as idDe, leerFlujo, pagosDe, preparar, type CambioRow, type Leido, type LineaRow, type Preparado } from "./lecturas/flujo";
import { cambiosDe, escribirCambios, metodoDe, type Metodo } from "./lecturas/flujoCalculo";
import { categoriaDelIngreso, enElPlan, limiteCon, metodoDeHistoria, proponer, saldoDeHoy, subcategoriasDe } from "./lecturas/flujoPlan";
import type { Alcance } from "./lecturas/flujoPlanTipos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

type Plano = Record<string, unknown>;
type Fallo = { ok: false; error: EscrituraError; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
const NO_ESTA: Fallo = { ok: false, error: "not_found" };

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
const MONTO_MAX = 1_000_000_000;
const NOMBRE_MAX = 120;
const LINEAS_MAX = 400;

const cuerpoDe = (p: PeticionDeEscritura): Plano => (p.cuerpo && typeof p.cuerpo === "object" && !Array.isArray(p.cuerpo) ? (p.cuerpo as Plano) : {});
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);
/** Un monto de 0 o más, a céntimos. Cero vale: no esperas nada en esa línea. */
const monto = (v: unknown): number | null => (typeof v === "number" && Number.isFinite(v) && v >= 0 && v <= MONTO_MAX ? Math.round(v * 100) / 100 : null);
const texto = (v: unknown): string => (typeof v === "string" ? v.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim() : "");
const nombreValido = (v: string) => v !== "" && [...v].length <= NOMBRE_MAX;
const claveDeMes = (mes: Day) => mes.slice(0, 7);

// ─── Lo que se manda ───────────────────────────────────────────────────────────────────────────────────────────

interface Escritura {
  plan?: Plano;
  /** `null`: se quita. */
  lineas?: { id: string; campos: Plano | null }[];
  ajustes?: { id: string; campos: Plano | null }[];
}

async function escribir(p: PeticionDeEscritura, plan: string, e: Escritura): Promise<{ ok: true } | Fallo> {
  let malo: string | null = null;
  const paquete = (entidad: string, campos: Plano | null) => {
    if (!campos) return null;
    const r = empaquetar(entidad, campos);
    if (r.ok) return r.campos;
    malo ??= r.campo;
    return null;
  };
  const lista = (entidad: string, xs: Escritura["lineas"]) => (xs?.length ? xs.map((x) => ({ id: x.id, fields: paquete(entidad, x.campos) })) : null);
  const args = {
    p_plan_id: plan,
    p_plan: paquete("cashflow_plans", e.plan ?? null),
    p_lines: lista("cashflow_lines", e.lineas),
    p_months: lista("cashflow_overrides", e.ajustes),
    p_row_hlc: p.reloj.siguiente(),
  };
  if (malo) return entrada(malo);
  const r = await p.rpc("web_write_cashflow", args);
  return r.ok ? { ok: true } : r;
}

/** El plan de ahora, o por qué no se puede tocar. */
async function conPlan(p: PeticionDeEscritura, o: Parameters<typeof leerFlujo>[1] = {}): Promise<{ ok: true; l: Leido; plan: string } | Fallo> {
  const r = await leerFlujo(p.lector, o);
  return "vacio" in r ? NO_ESTA : { ok: true, l: r.leido, plan: r.leido.plan.sync_id };
}

/** Una línea nueva, con todo lo que guarda la app (`CashFlowLine.init`). */
const lineaNueva = (plan: string, orden: number, x: { nombre: string; ingreso: boolean; metodo: Metodo; monto?: number | null; categoria?: string | null; subcategoria?: string | null; pago?: string | null }) => ({
  id: crypto.randomUUID(),
  campos: {
    name: x.nombre,
    is_income: x.ingreso,
    sort_order: orden,
    is_enabled: true,
    estimation_method: x.metodo,
    manual_amount: x.metodo === "manual" ? (x.monto ?? 0) : null,
    custom_months_raw: null,
    amount_changes_raw: null,
    scheduled_payment_ids_raw: null,
    limit_extra_amount: null,
    limit_currency_code: null,
    limit_foreign_amount: null,
    category_ref: x.categoria ?? null,
    subcategory_ref: x.subcategoria ?? null,
    scheduled_payment_ref: x.pago ?? null,
    plan_ref: plan,
  } satisfies Plano,
});

// ─── Crear el plan ─────────────────────────────────────────────────────────────────────────────────────────────

async function crear(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  if (!Array.isArray(b.lineas) || b.lineas.length === 0 || b.lineas.length > LINEAS_MAX) return entrada("lineas");
  const ingreso = b.ingreso === undefined || b.ingreso === null ? null : monto(b.ingreso);
  if (ingreso === null && b.ingreso) return entrada("ingreso");
  const r = await leerFlujo(p.lector, { sinPlan: true });
  if ("vacio" in r) return { ok: false, error: "disabled" };
  const l = r.leido;
  if (l.plan.sync_id) return { ok: false, error: "conflict" };
  const propuestas = new Map(proponer(l).map((x) => [x.clave, x]));

  const elegidas = new Map<string, { metodo: Metodo; monto: number | null }>();
  for (const x of b.lineas as Plano[]) {
    const propuesta = typeof x?.clave === "string" ? propuestas.get(x.clave) : undefined;
    // Lo propuesto cambió mientras se elegía: no se crea a medias.
    if (!propuesta) return { ok: false, error: "conflict" };
    const metodo = x.metodo === "manual" ? "manual" : x.metodo === "scheduled" && propuesta.opciones.scheduled !== undefined ? "scheduled" : metodoDeHistoria(x.metodo);
    const fijo = metodo === "manual" ? monto(x.monto) : null;
    if (!metodo || (metodo === "manual" && fijo === null)) return entrada("metodo");
    elegidas.set(propuesta.clave, { metodo, monto: fijo });
  }
  const plan = crypto.randomUUID();
  const lineas: ReturnType<typeof lineaNueva>[] = [];
  const hayIngresos = [...propuestas.values()].some((x) => x.ingreso);
  if (ingreso !== null && ingreso > 0 && !hayIngresos) {
    // Atado a una categoría, el sueldo real cuenta en esta línea al llegar.
    const c = categoriaDelIngreso(l);
    const nombre = c?.name?.trim() || texto(b.nombre_ingreso);
    if (!nombreValido(nombre)) return entrada("nombre_ingreso");
    lineas.push(lineaNueva(plan, 0, { nombre, ingreso: true, metodo: "manual", monto: ingreso, categoria: c?.sync_id }));
  }
  for (const x of propuestas.values()) {
    const e = elegidas.get(x.clave);
    if (!e) continue;
    const pago = x.clave.startsWith("p:") ? x.clave.slice(2) : null;
    const sub = pago ? idDe(l.pagos.find((q) => q.sync_id.toLowerCase() === pago)?.subcategory_ref) : x.clave.startsWith("s:") ? x.clave.slice(2) : null;
    lineas.push(lineaNueva(plan, lineas.length, { nombre: x.nombre || x.categoria?.nombre || "—", ingreso: x.ingreso, ...e, categoria: x.categoria?.id, subcategoria: sub && l.lookup.subcategories.has(sub) ? sub : null, pago }));
  }
  const ahora = new Date(p.nowMs).toISOString();
  const w = await escribir(p, plan, {
    plan: {
      name: "",
      // El motor parte del saldo real de las cuentas: este campo guarda el de hoy solo como registro.
      starting_balance: saldoDeHoy(l).saldo ?? 0,
      default_months_ahead: 6,
      default_months_back: 3,
      show_other_expenses: true,
      show_accumulated_balance: true,
      created_at: ahora,
      updated_at_domain: ahora,
    },
    lineas,
  });
  return w.ok ? { ok: true, status: 201, body: { id: plan, lineas: lineas.length } } : w;
}

// ─── Agregar una línea ─────────────────────────────────────────────────────────────────────────────────────────

async function agregar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const leido = await conPlan(p);
  if (!leido.ok) return leido;
  const { l, plan } = leido;
  const { lineas } = preparar(l);
  const orden = l.lineas.reduce((a, x) => Math.max(a, x.sort_order ?? 0), 0) + 1;
  const escrito = texto(b.nombre);
  if ([...escrito].length > NOMBRE_MAX) return entrada("nombre");
  let nueva: ReturnType<typeof lineaNueva>;
  if (b.pago !== undefined) {
    const pago = l.pagos.find((x) => x.sync_id.toLowerCase() === uuid(b.pago));
    if (!pago || pago.is_active === false) return entrada("pago");
    const suyo = pago.sync_id.toLowerCase();
    if (lineas.some((x) => x.pagos.includes(suyo))) return { ok: false, error: "conflict" };
    const sub = l.lookup.subcategories.get(idDe(pago.subcategory_ref) ?? "");
    const nombre = escrito || (pago.name?.trim() ?? "");
    if (!nombreValido(nombre)) return entrada("nombre");
    nueva = lineaNueva(plan, orden, { nombre, ingreso: pago.transaction_type === "income", metodo: "scheduled", categoria: sub && l.lookup.categories.has(sub.category_ref ?? "") ? sub.category_ref : null, subcategoria: sub?.sync_id, pago: suyo });
  } else if (b.subcategoria !== undefined || b.categoria !== undefined) {
    const sub = b.subcategoria === undefined || b.subcategoria === null ? null : l.lookup.subcategories.get(uuid(b.subcategoria) ?? "");
    if (sub === undefined) return entrada("subcategoria");
    const categoria = l.lookup.categories.get((sub ? sub.category_ref : uuid(b.categoria)) ?? "");
    if (!categoria) return entrada("categoria");
    // Una categoría con subcategorías no lleva línea propia: perdería el detalle.
    if (!sub && subcategoriasDe(l, categoria.sync_id).length > 0) return entrada("subcategoria");
    const metodo = metodoDeHistoria(b.metodo);
    if (!metodo) return entrada("metodo");
    const ingreso = categoria.is_income === true;
    if (enElPlan(lineas, { ingreso, categoria: categoria.sync_id, subcategoria: sub?.sync_id ?? null })) return { ok: false, error: "conflict" };
    const nombre = escrito || ((sub ?? categoria).name?.trim() ?? "");
    if (!nombreValido(nombre)) return entrada("nombre");
    nueva = lineaNueva(plan, orden, { nombre, ingreso, metodo, categoria: categoria.sync_id, subcategoria: sub?.sync_id });
  } else {
    if (typeof b.ingreso !== "boolean") return entrada("ingreso");
    if (!nombreValido(escrito)) return entrada("nombre");
    const fijo = monto(b.monto);
    if (fijo === null) return entrada("monto");
    nueva = lineaNueva(plan, orden, { nombre: escrito, ingreso: b.ingreso, metodo: "manual", monto: fijo });
  }
  const w = await escribir(p, plan, { lineas: [nueva] });
  return w.ok ? { ok: true, status: 201, body: { id: nueva.id } } : w;
}

// ─── Cambiar cómo se calcula ───────────────────────────────────────────────────────────────────────────────────

/**
 * Qué se escribe al cambiar el monto (`FlujoCambiarLimiteLogica.escritura`). Una línea de pagos planificados conserva su método:
 * a monto fijo, el motor dejaría de darle los cobros de su pago; «todos los meses» es entonces un cambio desde el primer mes del plan.
 */
export function escrituraDelLimite(alcance: Alcance, mes: string, importe: number, actuales: readonly { mes: string; monto: number }[], conserva = false, primero: string = mes) {
  if (alcance === "mes") return { ajuste: mes, retirar: "mes" as const, cambios: [...actuales], fijo: null };
  if (alcance === "desde") return { ajuste: null, retirar: "mes" as const, cambios: [...actuales.filter((c) => c.mes < mes), { mes, monto: importe }], fijo: null };
  if (conserva) return { ajuste: null, retirar: "todos" as const, cambios: [{ mes: primero < mes ? primero : mes, monto: importe }], fijo: null };
  return { ajuste: null, retirar: "todos" as const, cambios: [], fijo: importe };
}

/** Solo lo que cambia de verdad. `null`: nada. */
function cambiado(fila: LineaRow, deseado: Partial<LineaRow>): Plano | null {
  const igual = (a: unknown, b: unknown) => {
    if ((a ?? null) === null || (b ?? null) === null) return (a ?? null) === (b ?? null);
    return typeof b === "number" ? Math.abs(Number(a) - b) < 5e-5 : String(a) === String(b);
  };
  const campos = Object.fromEntries(Object.entries(deseado).filter(([k, v]) => !igual(fila[k as keyof LineaRow], v)));
  return Object.keys(campos).length ? campos : null;
}

/** Los pagos de una línea, como los guarda la app: en orden y en mayúsculas. */
const listaDePagos = (ids: readonly string[]) => (ids.length ? ids.map((x) => x.toUpperCase()).join(",") : null);
const vivo = (l: Leido, ids: readonly string[]) => ids.find((x) => l.pagos.some((q) => q.sync_id.toLowerCase() === x)) ?? null;

/** Quita unos pagos de una línea. Sin pagos ni extra pasa a monto fijo con lo que tenía ese mes (`FlujoPagosDeLineaLogica.quitar`). */
function sinPagos(l: Leido, fila: LineaRow, quitar: ReadonlySet<string>, mes: Day): Plano | null {
  const quedan = pagosDe(fila).filter((x) => !quitar.has(x));
  if (!quedan.length && !((num(fila.limit_extra_amount) ?? 0) > 0)) {
    return cambiado(fila, { estimation_method: "manual", manual_amount: limiteCon(l, fila, mes), scheduled_payment_ids_raw: null, scheduled_payment_ref: null });
  }
  const nueva = { scheduled_payment_ids_raw: listaDePagos(quedan), scheduled_payment_ref: vivo(l, quedan) };
  return cambiado(fila, { ...nueva, manual_amount: limiteCon(l, { ...fila, ...nueva }, mes) });
}

async function cambiar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = cuerpoDe(p);
  const clave = typeof b.mes === "string" && /^\d{4}-(0[1-9]|1[0-2])$/.test(b.mes) ? b.mes : null;
  if (!clave) return entrada("mes");
  const mes: Day = `${clave}-01`;
  const leido = await conPlan(p, { tasasDesde: mes });
  if (!leido.ok) return leido;
  const { l, plan } = leido;
  const linea = uuid(b.linea);
  const fila = l.lineas.find((x) => x.sync_id.toLowerCase() === linea && x.is_enabled !== false);
  if (!fila) return NO_ESTA;
  const suyos = l.cambios.filter((c) => idDe(c.line_ref) === linea);
  const sinMoneda = { limit_currency_code: null, limit_foreign_amount: null };
  const quitarAjustes = (xs: readonly CambioRow[]) => xs.map((c) => ({ id: c.sync_id, campos: null }));
  const delMes = suyos.filter((c) => c.month_key === clave);

  const lineas: Escritura["lineas"] = [];
  let ajustes: NonNullable<Escritura["ajustes"]> = [];
  const poner = (deseado: Partial<LineaRow>) => {
    const campos = cambiado(fila, deseado);
    if (campos) lineas.push({ id: fila.sync_id, campos });
  };

  if (b.metodo === "scheduled") {
    if (!Array.isArray(b.pagos) || b.pagos.length > 200) return entrada("pagos");
    const pedidos = [...new Set(b.pagos.map(uuid))];
    const actuales = new Set(pagosDe(fila));
    const ingreso = fila.is_income === true;
    // Uno que ya no está se conserva si la línea lo tenía; uno nuevo tiene que estar, ser de este lado y no de un grupo.
    const vale = (x: string | null) => x !== null && (actuales.has(x) || l.pagos.some((q) => q.sync_id.toLowerCase() === x && q.group_zone_id === null && (q.transaction_type === "income") === ingreso));
    if (!pedidos.every(vale)) return entrada("pagos");
    const ids = pedidos as string[];
    const extra = b.extra === undefined || b.extra === null ? null : monto(b.extra);
    if (extra === null && b.extra) return entrada("extra");
    if (!ids.length && !extra) return entrada("pagos");
    const quitar = new Set(ids);
    // Un pago cuenta en una sola línea: la que lo tenía lo suelta.
    for (const otra of l.lineas) {
      if (otra.sync_id === fila.sync_id || metodoDe(otra.estimation_method) !== "scheduled" || !pagosDe(otra).some((x) => quitar.has(x))) continue;
      const campos = sinPagos(l, otra, quitar, mes);
      if (campos) lineas.push({ id: otra.sync_id, campos });
    }
    const nueva = { estimation_method: "scheduled", scheduled_payment_ids_raw: listaDePagos(ids), limit_extra_amount: extra || null, scheduled_payment_ref: vivo(l, ids), amount_changes_raw: null, ...sinMoneda };
    // Lo que daría, para una versión de la app que no conozca los pagos.
    poner({ ...nueva, manual_amount: limiteCon(l, { ...fila, ...nueva, manual_amount: null }, mes) });
    ajustes = quitarAjustes(delMes);
  } else if (b.metodo === "manual") {
    const importe = monto(b.monto);
    if (importe === null) return entrada("monto");
    const moneda = typeof b.moneda === "string" ? b.moneda.toUpperCase() : l.divisa;
    if (!KNOWN_CURRENCIES.has(moneda)) return entrada("moneda");
    if (moneda !== l.divisa) {
      const nueva = { estimation_method: "manual", limit_currency_code: moneda, limit_foreign_amount: importe, limit_extra_amount: null, amount_changes_raw: null };
      poner({ ...nueva, manual_amount: limiteCon(l, { ...fila, ...nueva }, mes) });
      ajustes = quitarAjustes(suyos);
    } else {
      if (b.alcance !== "mes" && b.alcance !== "desde" && b.alcance !== "todos") return entrada("alcance");
      const primero = claveDeMes(preparar(l).meses[0]!);
      const e = escrituraDelLimite(b.alcance, clave, importe, cambiosDe(fila.amount_changes_raw), metodoDe(fila.estimation_method) === "scheduled", primero);
      poner({ amount_changes_raw: escribirCambios(e.cambios), ...(e.fijo === null ? {} : { estimation_method: "manual", manual_amount: e.fijo }), ...sinMoneda });
      const igual = e.ajuste !== null && delMes.length === 1 && Math.abs((num(delMes[0]!.amount) ?? -1) - importe) < 5e-5;
      if (!igual) {
        ajustes = quitarAjustes(e.retirar === "todos" ? suyos : delMes);
        if (e.ajuste) ajustes.push({ id: crypto.randomUUID(), campos: { month_key: e.ajuste, amount: importe, note: "", line_ref: fila.sync_id } });
      }
    }
  } else {
    const actual = metodoDe(fila.estimation_method);
    const metodo = metodoDeHistoria(b.metodo) ?? (b.metodo === actual && actual !== "custom" ? actual : null);
    if (!metodo) return entrada("metodo");
    poner({ estimation_method: metodo, manual_amount: null, amount_changes_raw: null, ...sinMoneda });
    ajustes = quitarAjustes(delMes);
  }
  if (!lineas.length && !ajustes.length) return { ok: true, body: { id: linea, sin_cambios: true } };
  const w = await escribir(p, plan, { lineas, ajustes });
  return w.ok ? { ok: true, body: { id: linea } } : w;
}

async function borrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const linea = uuid(cuerpoDe(p).linea);
  if (!linea) return entrada("linea");
  const [fila] = await p.lector.reader.one<{ plan_ref: string | null }>("cashflow_lines", [["select", "plan_ref"], NOT_DELETED, ["sync_id", `eq.${linea}`]], 1);
  if (!fila?.plan_ref) return NO_ESTA;
  const w = await escribir(p, fila.plan_ref, { lineas: [{ id: linea, campos: null }] });
  return w.ok ? { ok: true, body: { id: linea, borrada: true } } : w;
}

// ─── El plan entero ────────────────────────────────────────────────────────────────────────────────────────────

async function meses(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const { adelante, atras } = cuerpoDe(p);
  const entero = (v: unknown, min: number, max: number) => typeof v === "number" && Number.isInteger(v) && v >= min && v <= max;
  if (!entero(adelante, 1, 24)) return entrada("adelante");
  if (!entero(atras, 0, 12)) return entrada("atras");
  const leido = await conPlan(p);
  if (!leido.ok) return leido;
  const w = await escribir(p, leido.plan, { plan: { default_months_ahead: adelante, default_months_back: atras } });
  return w.ok ? { ok: true, body: { adelante, atras } } : w;
}

/**
 * Enciende o apaga un gasto fijo en «Considerar a futuro» (`FlujoFijosAFuturo.considerar`). Encender retira también lo que lo apagaba
 * al otro nivel: su grupo, o los comercios de su grupo.
 */
export function conConsiderado(excluidos: ReadonlySet<string>, clave: string, si: boolean): string[] {
  const grupo = clave.split("|").slice(0, 2).join("|");
  const quedan = si ? [...excluidos].filter((x) => x !== clave && x !== grupo && !x.startsWith(`${grupo}|`)) : [...new Set([...excluidos, clave])];
  return quedan.sort((a, b) => (a < b ? -1 : 1));
}

async function considerar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const { clave, si } = cuerpoDe(p);
  if (typeof clave !== "string" || !/^(in|out)\|(n|[sc]:[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12})(\|[^\n]+)?$/.test(clave)) return entrada("clave");
  if (typeof si !== "boolean") return entrada("si");
  const [pref] = await p.lector.reader.one<{ value: string | null }>("user_preferences", [["select", "value"], ["key", "eq.cashFlowFutureExcludedFixed"]], 1);
  const quedan = conConsiderado(apagados(pref?.value), clave, si);
  const r = await p.rpc("web_cashflow_excluded", { p_value: quedan.length ? JSON.stringify(quedan) : "", p_row_hlc: p.reloj.siguiente() });
  return r.ok ? { ok: true, body: { clave, si } } : r;
}

async function reiniciar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const leido = await conPlan(p);
  if (!leido.ok) return leido;
  const r = await p.rpc("web_reset_cashflow", { p_plan_id: leido.plan, p_row_hlc: p.reloj.siguiente() });
  return r.ok ? { ok: true, body: { reiniciado: true } } : r;
}

export const RUTAS_DEL_FLUJO: readonly [string, RutaDeEscritura][] = [
  ["/api/flujo-de-caja/crear", { escribir: crear }],
  ["/api/flujo-de-caja/linea/agregar", { escribir: agregar }],
  ["/api/flujo-de-caja/linea/calculo", { escribir: cambiar }],
  ["/api/flujo-de-caja/linea/borrar", { escribir: borrar }],
  ["/api/flujo-de-caja/meses", { escribir: meses }],
  ["/api/flujo-de-caja/considerar", { escribir: considerar }],
  ["/api/flujo-de-caja/reiniciar", { escribir: reiniciar }],
];
