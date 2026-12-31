/**
 * El alta desde la web (paridad 9/9): una persona que nunca activó la nube en el iPhone crea su cuenta aquí.
 *
 *   POST /api/onboarding/activar    activa la cuenta en la nube (`web_activate_cloud_account` de web7_05 → `claim_account`)
 *   POST /api/onboarding/completar  {divisa, cuentas: [{nombre, tipo, saldo}], categorias, idioma, zona, nombre?, solo_gastos?}
 *                                   siembra las categorías de iOS, crea las cuentas con su saldo inicial
 *                                   (`web_onboarding_seed`, una transacción) y guarda la divisa principal, el nombre y
 *                                   «Solo gastos» (`web_apply_pref`)
 *
 * Las dos solo con la marca de alta en la sesión (`Session.alta`), que pone la entrada cuando la cuenta no tiene nube o
 * la activó la web y aún está vacía (`estadoDelAlta`). Al completar, `app.ts` quita la marca y la persona entra al Panel.
 *
 * Lo que se escribe es lo que escribe el iPhone en su primer arranque:
 * - la semilla de categorías de `CategorySeed.swift` (`semillaCategorias.ts`), en el idioma de la página, con
 *   `is_default_seed`. Sin «las categorías de siempre», solo «Otros» con «Ajuste de saldo» y «Transferencia»: lo mínimo
 *   para poner un saldo inicial y transferir (`InitialBalanceService.ensureBalanceAdjustmentSubcategoryExists`);
 * - cada cuenta, en la divisa principal, con el color y el ícono que la web pone al crear una (`escrituraCatalogos.ts`);
 * - su saldo inicial, si no es cero: el registro de ajuste `initial_balance` fechado el día 1 del mes a medianoche de tu
 *   zona, en «Ajuste de saldo», con la nota de la app (`InitialBalanceService.setInitialBalance`).
 * Como en la app (YAL-882): una tarjeta de crédito nace sin días de corte ni de pago, con lo que se debe en negativo, y «Solo
 * anotar mis gastos» crea una sola cuenta, sin saldo inicial.
 */
import { dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { LIMITE_CUENTAS } from "../client/app/planGratis";
import { nombreLimpio, NOMBRE_MAX, TIPOS_DE_CUENTA, TARJETA } from "./escrituraCatalogos";
import { empaquetar, type EscrituraResult } from "./escrituraPersonal";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";
import { NOMBRES_SEMILLA, SEMILLA } from "./semillaCategorias";

const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));
/** Las del plan gratis, como en el iPhone: la cuenta acaba de nacer y no tiene Pro. */
export const MAX_CUENTAS_ALTA = LIMITE_CUENTAS;
const SALDO_MAX = 1_000_000_000_000;
/** Los tipos que el alta ofrece: los de la web. */
export const TIPOS_DEL_ALTA = TIPOS_DE_CUENTA;
/** El nombre que guarda `web_apply_pref` (web7_03): de 1 a 60, en una línea. */
const NOMBRE_DE_PERSONA_MAX = 60;
const CLAVE_OTROS = "category.other";
const CLAVE_AJUSTE = "subcategory.balanceAdjustment";

type Fallo = { ok: false; error: "invalid" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });

// ─── Activar ───────────────────────────────────────────────────────────────────────────────────────────────────

async function activar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  if (!p.alta) return { ok: false, error: "not_allowed" };
  const r = await p.rpc("web_activate_cloud_account", { p_device_id: p.alta.dispositivo, p_provider: p.alta.proveedor });
  if (!r.ok) return r;
  // `existing_stable` con otra cosa que `complete` no debería pasar (la base rechaza antes lo congelado): no entra.
  if (r.value.kind !== "complete") return { ok: false, error: "not_allowed" };
  return { ok: true, status: 200, body: { activada: true } };
}

// ─── Completar ─────────────────────────────────────────────────────────────────────────────────────────────────

export interface CuentaDelAlta {
  nombre: string;
  tipo: string;
  saldo: number;
}

export interface DatosDelAlta {
  divisa: string;
  cuentas: CuentaDelAlta[];
  categorias: boolean;
  idioma: string;
  zona: string;
  /** Cómo quiere que la llamen; sin él, no se guarda nada y queda el de la cuenta con la que entró. */
  nombre?: string;
  /** «Solo anotar mis gastos». Sin decirlo (una página anterior), no se toca. */
  soloGastos?: boolean;
}

function zonaValida(v: unknown): string | null {
  if (typeof v !== "string" || v.length > 64) return null;
  try {
    new Intl.DateTimeFormat("en-US", { timeZone: v });
    return v;
  } catch {
    return null;
  }
}

/** Valida el cuerpo de `/api/onboarding/completar`. Un campo malo es 400 `entrada` con su `campo`. */
export function leerAlta(cuerpo: unknown): { ok: true; v: DatosDelAlta } | Fallo {
  const o = cuerpo && typeof cuerpo === "object" && !Array.isArray(cuerpo) ? (cuerpo as Record<string, unknown>) : null;
  if (!o) return entrada("cuerpo");
  const divisa = typeof o.divisa === "string" ? o.divisa.toUpperCase() : "";
  if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
  if (!Array.isArray(o.cuentas) || o.cuentas.length === 0 || o.cuentas.length > MAX_CUENTAS_ALTA) return entrada("cuentas");
  const cuentas: CuentaDelAlta[] = [];
  const vistos = new Set<string>();
  for (const c of o.cuentas) {
    const x = c && typeof c === "object" ? (c as Record<string, unknown>) : {};
    const nombre = nombreLimpio(x.nombre, NOMBRE_MAX.cuenta);
    if (!nombre) return entrada("nombre");
    const clave = nombre.toLocaleLowerCase("es");
    if (vistos.has(clave)) return entrada("nombre_repetido");
    vistos.add(clave);
    const tipo = typeof x.tipo === "string" && (TIPOS_DEL_ALTA as readonly string[]).includes(x.tipo) ? x.tipo : null;
    if (!tipo) return entrada("tipo");
    const saldo = x.saldo === undefined || x.saldo === null ? 0 : x.saldo;
    if (typeof saldo !== "number" || !Number.isFinite(saldo) || Math.abs(saldo) > SALDO_MAX || Math.abs(Math.round(saldo * 100) - saldo * 100) > 1e-6) return entrada("saldo");
    cuentas.push({ nombre, tipo, saldo });
  }
  if (typeof o.categorias !== "boolean") return entrada("categorias");
  const idioma = typeof o.idioma === "string" && Object.hasOwn(NOMBRES_SEMILLA, o.idioma) ? o.idioma : "es";
  const zona = zonaValida(o.zona) ?? "UTC";
  if (o.nombre !== undefined && typeof o.nombre !== "string") return entrada("nombre_persona");
  const escrito = (o.nombre ?? "").trim();
  const nombre = escrito === "" ? undefined : (nombreLimpio(escrito, NOMBRE_DE_PERSONA_MAX) ?? null);
  if (nombre === null) return entrada("nombre_persona");
  if (o.solo_gastos !== undefined && typeof o.solo_gastos !== "boolean") return entrada("solo_gastos");
  const soloGastos = o.solo_gastos;
  // En «Solo gastos» no hay saldo que llevar.
  if (soloGastos) for (const c of cuentas) c.saldo = 0;
  return { ok: true, v: { divisa, cuentas, categorias: o.categorias, idioma, zona, ...(nombre === undefined ? {} : { nombre }), ...(soloGastos === undefined ? {} : { soloGastos }) } };
}

export interface FilaDelPaquete {
  id: string;
  fields: Record<string, Record<string, unknown>>;
}

export interface PaqueteDelAlta {
  categories: FilaDelPaquete[];
  subcategories: FilaDelPaquete[];
  accounts: FilaDelPaquete[];
  opening: FilaDelPaquete[];
}

function fila(entidad: string, id: string, plano: Record<string, unknown>): FilaDelPaquete {
  const e = empaquetar(entidad, plano);
  // Lo arma este fichero con columnas fijas: si no empaqueta, es un error de programación, no de la persona.
  if (!e.ok) throw new Error(`alta: ${entidad}.${e.campo} no empaqueta (${e.motivo})`);
  return { id, fields: e.campos };
}

/** El instante y el día del saldo inicial: el día 1 del mes en curso, a medianoche de tu zona (como la app). */
export function fechaDelSaldo(nowMs: number, zona: string): { date: string; local_day: Day } {
  const hoy = dayInZone(new Date(nowMs), zona);
  const dia = `${hoy.slice(0, 8)}01` as Day;
  return { date: zonedDayStartUtc(dia, zona).toISOString(), local_day: dia };
}

/** Las filas del alta, con ids nuevos. `uuid` se inyecta para poder probarlo. */
export function paqueteDelAlta(d: DatosDelAlta, nowMs: number, uuid: () => string = () => crypto.randomUUID()): PaqueteDelAlta {
  const nombres = NOMBRES_SEMILLA[d.idioma] ?? NOMBRES_SEMILLA.es!;
  const nombre = (clave: string) => nombres[clave] ?? NOMBRES_SEMILLA.es![clave]!;
  const semilla = d.categorias ? SEMILLA : SEMILLA.filter((c) => c.clave === CLAVE_OTROS);
  const categories: FilaDelPaquete[] = [];
  const subcategories: FilaDelPaquete[] = [];
  let ajuste: { categoria: string; sub: string } | null = null;
  // El `sort_order` es el lugar en la semilla de la app, también cuando solo va «Otros».
  for (const c of semilla) {
    const idCat = uuid();
    categories.push(
      fila("categories", idCat, {
        name: nombre(c.clave),
        color_hex: c.color,
        is_income: c.ingreso,
        is_default_seed: true,
        is_visible: true,
        sort_order: SEMILLA.indexOf(c),
        icon_name: c.icono,
      }),
    );
    c.subcategorias.forEach((s, i) => {
      const idSub = uuid();
      subcategories.push(
        fila("subcategories", idSub, {
          name: nombre(s.clave),
          is_default_seed: true,
          is_visible: true,
          sort_order: i,
          nature_raw_value: s.necesidad,
          icon_name: s.icono,
          category_ref: idCat,
        }),
      );
      if (s.clave === CLAVE_AJUSTE) ajuste = { categoria: idCat, sub: idSub };
    });
  }
  const accounts: FilaDelPaquete[] = [];
  const opening: FilaDelPaquete[] = [];
  const creado = new Date(nowMs).toISOString();
  const { date, local_day } = fechaDelSaldo(nowMs, d.zona);
  for (const c of d.cuentas) {
    const idCuenta = uuid();
    accounts.push(
      fila("accounts", idCuenta, {
        name: c.nombre,
        type: c.tipo,
        currency_code: d.divisa,
        color_hex: "#6366F1",
        icon_name: c.tipo === TARJETA ? "creditcard" : "building.columns.fill",
        is_archived: false,
        exclude_from_statistics: false,
        // Lo que la web pone al crear una tarjeta sin sus días (`escrituraCatalogos.ts`).
        ...(c.tipo === TARJETA ? { credit_card_payment_day: 1, credit_card_reminder_days_before: 0, credit_card_payment_reminder: false } : {}),
      }),
    );
    if (c.saldo === 0) continue;
    const a = ajuste as { categoria: string; sub: string } | null;
    opening.push(
      fila("tx_items", uuid(), {
        date,
        local_day,
        amount: c.saldo,
        amount_in_preferred_currency: c.saldo,
        preferred_currency_code: d.divisa,
        exchange_rate: 1,
        is_exchange_rate_provisional: false,
        currency_code: d.divisa,
        note: nombre("account.initialBalanceNote"),
        category_ref: a?.categoria ?? null,
        subcategory_ref: a?.sub ?? null,
        account_ref: idCuenta,
        created_at: creado,
      }),
    );
  }
  return { categories, subcategories, accounts, opening };
}

async function completar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  if (!p.alta) return { ok: false, error: "not_allowed" };
  const leido = leerAlta(p.cuerpo);
  if (!leido.ok) return leido;
  const paquete = paqueteDelAlta(leido.v, p.nowMs);
  // Primero las preferencias y al final la semilla, que va en una transacción y cierra el alta. Si algo falla antes, no hay cuentas ni
  // categorías: la persona puede volver atrás, cambiar sus respuestas y repetir, y vale lo último que eligió (un nombre borrado no se borra: queda el de antes). Al revés, un fallo entre
  // las dos dejaba las cuentas de la primera vez con el modo y la moneda de la segunda (YAL-882).
  const { divisa, nombre, soloGastos } = leido.v;
  const preferencias: [string, string][] = [["defaultCurrencyCode", divisa]];
  if (nombre !== undefined) preferencias.push(["userName", nombre]);
  if (soloGastos !== undefined) preferencias.push(["expensesOnlyMode", String(soloGastos)]);
  for (const [p_key, p_value] of preferencias) {
    const r = await p.rpc("web_apply_pref", { p_key, p_value, p_hlc: p.reloj.siguiente() });
    if (!r.ok) return r;
  }
  const sembrado: EscrituraResult = await p.rpc("web_onboarding_seed", { p_rows: paquete, p_row_hlc: p.reloj.siguiente() });
  if (!sembrado.ok) return sembrado;
  const estado = sembrado.value.state === "creada" ? "creada" : "ya_hecho";
  return { ok: true, status: estado === "creada" ? 201 : 200, body: { estado } };
}

export const ACTIVAR_ALTA: RutaDeEscritura = { escribir: activar };
export const COMPLETAR_ALTA: RutaDeEscritura = { escribir: completar };

// ─── Al entrar ─────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * ¿Hay un alta que hacer o terminar? Lo pregunta la entrada con el token de solo lectura recién canjeado
 * (`web_onboarding_state`). `disponible: false` si web7_05 no está aplicada (o la base no contesta): entonces todo sigue
 * como antes del alta desde la web.
 */
export async function estadoDelAlta(
  llamar: (fn: "web_onboarding_state", args: Record<string, unknown>) => Promise<EscrituraResult>,
): Promise<{ disponible: boolean; pendiente: boolean; completa: boolean }> {
  const r = await llamar("web_onboarding_state", {});
  if (!r.ok) return { disponible: false, pendiente: false, completa: false };
  return { disponible: true, pendiente: r.value.pendiente === true, completa: r.value.kind === "complete" };
}
