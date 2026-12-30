/**
 * Una nube de mentira con el plan de una persona al 18 de diciembre de 2026: los ejemplos de los tickets (Sueldo 3,000 y
 * Freelance 800; Hogar con Alquiler 1,500 y Luz 120), una línea por pagos planificados, un límite en dólares y doce meses de
 * historia. El plan llega hasta junio de 2027.
 */
import { YalaReader } from "../../../shared-core/src/data";
import type { ToolContext } from "../../../shared-core/src/toolCore";

export type Filas = Record<string, Record<string, unknown>[]>;

const uuid = (grupo: number, n: number) => `00000000-0000-4000-8000-${String(grupo).padStart(6, "0")}${n.toString(16).padStart(6, "0")}`;
export const CUENTA = uuid(1, 1);
const cat = { trabajo: uuid(2, 1), hogar: uuid(2, 2), comida: uuid(2, 3), transporte: uuid(2, 4), suscripciones: uuid(2, 5), salud: uuid(2, 6), ocio: uuid(2, 7) };
const sub = { sueldo: uuid(3, 1), freelance: uuid(3, 2), alquiler: uuid(3, 3), luz: uuid(3, 4), restaurantes: uuid(3, 5), super: uuid(3, 6), taxi: uuid(3, 7), gasolina: uuid(3, 8), video: uuid(3, 9), musica: uuid(3, 10), seguro: uuid(3, 11), cine: uuid(3, 12) };
export const CAT = cat;
export const SUB = sub;
export const LINEA = { sueldo: uuid(11, 1), freelance: uuid(11, 2), alquiler: uuid(11, 3), luz: uuid(11, 4), restaurantes: uuid(11, 5), super: uuid(11, 6), transporte: uuid(11, 7), suscripciones: uuid(11, 8), seguro: uuid(11, 9), regalos: uuid(11, 10) };
export const PAGO = { netflix: uuid(8, 1), spotify: uuid(8, 2), icloud: uuid(8, 3), revista: uuid(8, 4), borrado: uuid(8, 99) };
const PLAN = uuid(10, 1);

export const AHORA = "2026-12-18T17:00:00Z";
/** Los meses con registros completos, del más antiguo al último. */
const MESES = ["2025-12", "2026-01", "2026-02", "2026-03", "2026-04", "2026-05", "2026-06", "2026-07", "2026-08", "2026-09", "2026-10", "2026-11"];

/** `desde`: el primer mes con registros, para probar con poca historia. */
export function filas(desde = "2025-12"): Filas {
  let n = 0;
  const tx: Record<string, unknown>[] = [];
  const registro = (dia: string, importe: number, c: string | null, s: string | null, nota: string, mas: Record<string, unknown> = {}) => {
    n += 1;
    if (dia.slice(0, 7) < desde) return;
    tx.push({
      sync_id: uuid(7, n), date: `${dia}T17:00:00Z`, amount: importe, currency_code: "PEN", note: nota, category_ref: c, subcategory_ref: s, account_ref: CUENTA,
      amount_in_preferred_currency: importe, preferred_currency_code: "PEN", is_exchange_rate_provisional: false, ...mas,
    });
  };
  [...MESES, "2026-12"].forEach((mes, i) => {
    const hoy = mes === "2026-12";
    const vario = 1 + ((i * 7) % 5) / 50;
    registro(`${mes}-01`, 3000, cat.trabajo, sub.sueldo, "Sueldo");
    if (!hoy) registro(`${mes}-20`, i % 2 ? 800 : 700, cat.trabajo, sub.freelance, "Proyecto web");
    registro(`${mes}-03`, -1500, cat.hogar, sub.alquiler, "Alquiler del departamento");
    registro(`${mes}-10`, hoy ? -120 : -Math.round(110 + 12 * vario), cat.hogar, sub.luz, "Luz del Sur");
    for (const d of [2, 6, 9, 13, 16, 20, 23, 27]) if (!hoy || d <= 18) registro(`${mes}-${String(d).padStart(2, "0")}`, -Math.round((d % 7 === 6 ? 74 : 48) * vario), cat.comida, sub.restaurantes, d % 2 ? "Isolina" : "Café Bisetti");
    for (const d of [5, 12, 19, 26]) if (!hoy || d <= 18) registro(`${mes}-${String(d).padStart(2, "0")}`, -Math.round(95 * vario), cat.comida, sub.super, "Wong");
    for (const d of [4, 11, 18, 25]) if (!hoy || d <= 18) registro(`${mes}-${String(d).padStart(2, "0")}`, -Math.round(22 * vario), cat.transporte, d % 2 ? sub.taxi : sub.gasolina, d % 2 ? "Uber" : "Primax");
    registro(`${mes}-08`, -44.9, cat.suscripciones, sub.video, "Netflix", { scheduled_payment_ref: PAGO.netflix });
    if (!hoy) registro(`${mes}-24`, -20.9, cat.suscripciones, sub.musica, "Spotify", { scheduled_payment_ref: PAGO.spotify });
    registro(`${mes}-07`, -90, cat.ocio, sub.cine, "Cineplanet");
  });
  // Lo que se anotó en Comida sin decir en qué: no es de ninguna línea.
  registro("2026-12-14", -45, cat.comida, null, "Bodega");
  // Un seguro en dólares, pagado en dólares: lo de más es solo del tipo de cambio.
  registro("2026-12-09", -40, cat.salud, sub.seguro, "Pacífico", { currency_code: "USD", amount_in_preferred_currency: -152 });
  // Lo que no se repite: no entra en la predicción de Restaurantes.
  registro("2026-10-17", -3000, cat.comida, sub.restaurantes, "Cena de aniversario");
  registro("2025-12-01", 2000, null, null, "Saldo inicial", { balance_adjustment_type: "initial_balance" });

  const c = (id: string, name: string, icon: string, color: string, orden: number, ingreso = false) => ({ sync_id: id, name, is_income: ingreso, is_visible: true, sort_order: orden, is_system: false, icon_name: icon, color_hex: color });
  const s = (id: string, name: string, de: string, icon: string, color: string, orden: number) => ({ sync_id: id, name, category_ref: de, is_visible: true, sort_order: orden, is_system: false, is_default_seed: false, icon_name: icon, color_hex: color });
  const l = (id: string, name: string, orden: number, metodo: string, mas: Record<string, unknown>) => ({ sync_id: id, name, sort_order: orden, estimation_method: metodo, is_enabled: true, is_income: false, plan_ref: PLAN, ...mas });
  const p = (id: string, name: string, importe: number, divisa: string, dia: string, s_: string, mas: Record<string, unknown> = {}) => ({
    sync_id: id, name, amount: importe, currency_code: divisa, transaction_type: "expense", is_recurring: true, recurrence_type: "monthly", recurrence_interval: 1, next_due_date: `${dia}T17:00:00Z`,
    payment_category: "subscription", is_active: true, subcategory_ref: s_, account_ref: CUENTA, created_at: "2025-06-01T12:00:00Z", ...mas,
  });
  const tasas: [string, string][] = [];
  for (let d = Date.UTC(2025, 10, 1); d <= Date.UTC(2026, 11, 18); d += 86_400_000) {
    const dia = new Date(d).toISOString().slice(0, 10);
    tasas.push([dia, (3.7 + ((Number(dia.slice(5, 7)) * 3) % 7) / 100 + Number(dia.slice(8, 10)) / 1000).toFixed(4)]);
  }
  return {
    accounts: [{ sync_id: CUENTA, name: "BCP Soles", currency_code: "PEN", type: "checking", is_archived: false, exclude_from_statistics: false, is_system_account: false, icon_name: "building.columns.fill", color_hex: "#1F4FBF" }],
    categories: [
      c(cat.trabajo, "Trabajo", "briefcase.fill", "#0F7A80", 1, true),
      c(cat.hogar, "Hogar", "house.fill", "#6366F1", 2),
      c(cat.comida, "Comida", "fork.knife", "#D97706", 3),
      c(cat.transporte, "Transporte", "car.fill", "#0891B2", 4),
      c(cat.suscripciones, "Suscripciones", "play.rectangle.fill", "#DB2777", 5),
      c(cat.salud, "Salud", "heart.fill", "#E11D48", 6),
      c(cat.ocio, "Ocio", "film.fill", "#7C3AED", 7),
    ],
    subcategories: [
      s(sub.sueldo, "Sueldo", cat.trabajo, "banknote.fill", "#0F7A80", 1),
      s(sub.freelance, "Freelance", cat.trabajo, "laptopcomputer", "#15803D", 2),
      s(sub.alquiler, "Alquiler", cat.hogar, "key.fill", "#6366F1", 1),
      s(sub.luz, "Luz", cat.hogar, "bolt.fill", "#CA8A04", 2),
      s(sub.restaurantes, "Restaurantes", cat.comida, "fork.knife", "#D97706", 1),
      s(sub.super, "Supermercado", cat.comida, "cart.fill", "#B45309", 2),
      s(sub.taxi, "Taxi", cat.transporte, "car.fill", "#0891B2", 1),
      s(sub.gasolina, "Gasolina", cat.transporte, "fuelpump.fill", "#0E7490", 2),
      s(sub.video, "Video", cat.suscripciones, "tv.fill", "#DB2777", 1),
      s(sub.musica, "Música", cat.suscripciones, "music.note", "#BE185D", 2),
      s(sub.seguro, "Seguro médico", cat.salud, "cross.case.fill", "#E11D48", 1),
      s(sub.cine, "Cine", cat.ocio, "film.fill", "#7C3AED", 1),
    ],
    tags: [],
    exchange_rates: tasas.map(([dia, pen], i) => ({ sync_id: uuid(5, i + 1), base: "USD", date_key: dia, rates: { USD: "1", PEN: pen, EUR: "0.9" }, timestamp: `${dia}T12:00:00Z` })),
    scheduled_payments: [
      p(PAGO.netflix, "Netflix", 44.9, "PEN", "2027-01-08", sub.video, { last_paid_date: "2026-12-08T17:00:00Z" }),
      p(PAGO.spotify, "Spotify", 20.9, "PEN", "2026-12-24", sub.musica, { is_variable_amount: true }),
      p(PAGO.icloud, "iCloud+", 9.99, "USD", "2026-12-28", sub.video),
      p(PAGO.revista, "Revista", 15, "PEN", "2026-12-15", sub.video, { is_active: false }),
    ],
    cashflow_plans: [{ sync_id: PLAN, name: "Mi plan", default_months_ahead: 6, default_months_back: 3, show_other_expenses: true, created_at: "2026-09-02T12:00:00Z" }],
    cashflow_lines: [
      l(LINEA.sueldo, "Sueldo", 0, "manual", { is_income: true, manual_amount: 3000, category_ref: cat.trabajo, subcategory_ref: sub.sueldo }),
      l(LINEA.freelance, "Freelance", 1, "manual", { is_income: true, manual_amount: 800, category_ref: cat.trabajo, subcategory_ref: sub.freelance }),
      l(LINEA.alquiler, "Alquiler", 2, "manual", { manual_amount: 1500, category_ref: cat.hogar, subcategory_ref: sub.alquiler }),
      l(LINEA.luz, "Luz", 3, "average6m", { category_ref: cat.hogar, subcategory_ref: sub.luz }),
      l(LINEA.restaurantes, "Restaurantes", 4, "average6m", { category_ref: cat.comida, subcategory_ref: sub.restaurantes }),
      l(LINEA.super, "Supermercado", 5, "average3m", { category_ref: cat.comida, subcategory_ref: sub.super }),
      l(LINEA.transporte, "Transporte", 6, "average6m", { category_ref: cat.transporte }),
      l(LINEA.suscripciones, "Suscripciones", 7, "scheduled", { category_ref: cat.suscripciones, scheduled_payment_ids_raw: Object.values(PAGO).join(",").toUpperCase(), limit_extra_amount: 30 }),
      l(LINEA.seguro, "Seguro médico", 8, "manual", { manual_amount: 150, limit_currency_code: "USD", limit_foreign_amount: 40, category_ref: cat.salud, subcategory_ref: sub.seguro }),
      l(LINEA.regalos, "Regalos", 9, "manual", { manual_amount: 100 }),
    ],
    cashflow_overrides: [{ sync_id: uuid(12, 1), month_key: "2027-02", amount: 400, line_ref: LINEA.restaurantes }],
    tx_items: tx,
  };
}

const PREFERENCIAS = { defaultCurrencyCode: "PEN", timeZoneIdentifier: "America/Lima", firstWeekday: "2" };

/** PostgREST con los filtros que hacen falta (`eq`, `is`, `gte`, `lte`, `lt`). `niega`: las tablas o columnas que no deja leer. */
export function contexto(rows: Filas, niega: { tabla?: string; columna?: string } = {}): ToolContext {
  const tablas: Filas = { user_preferences: Object.entries(PREFERENCIAS).map(([key, value]) => ({ key, value })), ...rows };
  const cumple = (v: unknown, filtro: string) => {
    const [, op, x] = /^(\w+)\.(.*)$/.exec(filtro) ?? [];
    if (op === "eq") return String(v ?? "") === x;
    if (op === "is" && x === "true") return v === true;
    if (op === "gte") return String(v) >= x!;
    if (op === "lte") return String(v) <= x!;
    if (op === "lt") return String(v) < x!;
    return true;
  };
  const fetcher = async (url: string | URL | Request) => {
    const u = new URL(String(url));
    const tabla = u.pathname.split("/").at(-1)!;
    const q = [...u.searchParams];
    if ((niega.tabla && tabla.startsWith(niega.tabla)) || (niega.columna && q.some(([k, v]) => k === niega.columna || v.split(",").includes(niega.columna!)))) {
      return new Response(JSON.stringify({ code: "42501", message: `permission denied for table ${tabla}` }), { status: 403 });
    }
    const filtros = q.filter(([k]) => !["select", "order", "limit", "offset", "or", "and", "deleted"].includes(k));
    const cols = (u.searchParams.get("select") ?? "").split(",");
    const desde = Number(u.searchParams.get("offset") ?? 0);
    const suyas = (tablas[tabla] ?? []).filter((f) => filtros.every(([k, v]) => cumple(f[k], v)));
    return Response.json(suyas.slice(desde, desde + Number(u.searchParams.get("limit") ?? 1000)).map((f) => Object.fromEntries(cols.map((c) => [c, f[c] ?? null]))));
  };
  const env = { SUPABASE_URL: "https://ejemplo.supabase.co", SUPABASE_ANON_KEY: "anon" };
  return { reader: new YalaReader(env as never, "token", fetcher as never), env: env as never, now: new Date(AHORA), apariencia: true };
}
