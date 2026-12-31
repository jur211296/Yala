/**
 * Paridad de Yala web con iOS, parte 6 de 9: crear, editar y quitar las cuotas de una compra con tarjeta de crédito,
 * directo en la nube personal. Port de `CompraEnCuotasService` (`Yala/App/Logic/Cuotas24`).
 *
 * Una compra en cuotas es UN gasto de la tarjeta, entero, en la fecha de la compra, que además dice en cuántas cuotas se
 * paga (`installment_count`), su TEA (`installment_annual_rate`, en fracción; `null` sin intereses) y el día de pago de la
 * tarjeta con la primera cuota (`installment_first_due_date`, el inicio de ese día en tu zona). Las cuotas no crean otros
 * registros ni pagos planificados: solo cambian cómo la tarjeta factura la compra.
 *
 * El interés de cada corte ya cerrado sí es un gasto aparte. Las cuatro escrituras lo dejan al día (`ponerIntereses`, port de
 * `InteresCuotasService.reconciliar`) con la marca del iPhone, así que ninguno repite lo del otro. La compra se guarda antes: si
 * un interés falla, la respuesta lleva `intereses_pendientes` y volver a guardar, o abrir el iPhone, pone los que falten.
 *
 * - `POST /api/cuotas/guardar` sin `id` crea la compra (`CompraEnCuotasService.crear`): descripción, monto, tarjeta,
 *   fecha, subcategoría, cuotas, TEA y meses de gracia. Con `id` cambia sus cuotas, su TEA y su gracia («Editar cuotas»):
 *   la base de la primera cuota se lee de lo guardado (`baseGuardada`) o llega en `base` («Ya iba en cuotas en el banco» o «La
 *   paso ahora»); si ni la base ni la gracia cambian, la primera cuota se queda donde estaba. Un gasto de la tarjeta sin
 *   cuotas las recibe («Pasar a cuotas»), por defecto como «La paso ahora».
 * - `POST /api/cuotas/cerrar` quita las cuotas («Quitar las cuotas», `CompraEnCuotasService.quitar`): la compra vuelve
 *   a ser un gasto normal de la tarjeta y se factura entera en su corte. Las tres columnas, a `null`, y el adelanto
 *   también si lo tenía.
 * - `POST /api/cuotas/adelantar` adelanta `cuotas` de las que faltan («Adelantar cuotas», `CompraEnCuotasService.adelantar`,
 *   YAL-606): paga ya las ÚLTIMAS y el plan termina antes. Se cuentan desde el pago abierto de la tarjeta, como el
 *   iPhone, y se escribe por `web_adelantar_cuotas` (web8_02) el TOTAL adelantado: reintentar no adelanta dos veces.
 *
 * Fuera, como en la app: una parte del saldo inicial de la tarjeta (lleva `balance_adjustment_type`), que va por
 * `escrituraSaldoEnCuotas.ts`; un gasto de grupo y una transferencia.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { addDays, dayInZone, zonedDayStartUtc, type Day } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { loadLookup, loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { empaquetar } from "./escrituraPersonal";
import { claveDe, contexto, grupoMoney, instanteDe, KNOWN_CURRENCIES } from "./escrituraMovimientos";
import { IMPORTE_MAX, NOTA_MAX } from "./topes";
import { diasDeTarjetas, pagosAbiertos } from "./lecturas/cuotas";
import { adelanto, baseGuardada, CUOTAS_MAX_ALTA, CUOTAS_MIN_ALTA, GRACIA_MAX, primeraCuota, terminos, type BaseDeLaPrimeraCuota, type DiasTarjeta } from "./lecturas/cuotasCalculo";
import { apuntesDeInteres, leerMarcaDeInteres, marcaDeInteres, marcasDeLaCompra, reconciliarIntereses, type Apunte } from "./lecturas/cuotasIntereses";
import { conAdelantadas } from "./lecturas/registros";
import { notasDe } from "./notasDeCuotas";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;
/** Una TEA de más de 1000 % no es de una tarjeta: es un error al escribirla. */
export const TEA_MAX = 10;
/** El tipo de una tarjeta de crédito, como lo guarda la app (`AccountType.creditCard`). */
export const TARJETA = "Tarjeta de crédito";

type Fallo = { ok: false; error: "invalid" | "not_found" | "not_allowed"; campo?: string };
const entrada = (campo: string): Fallo => ({ ok: false, error: "invalid", campo });
const uuid = (v: unknown): string | null => (typeof v === "string" && UUID_RE.test(v) ? v.toLowerCase() : null);

/** Lo que se elige de las cuotas, al crear y al editar. */
export interface Elegidas {
  cuotas: number;
  /** En fracción; 0 sin intereses. */
  tea: number;
  gracia: number;
}

/** Cuotas, TEA y gracia. `graciaMax`: al editar, también la que ya traía lo guardado. */
export function leerElegidas(b: Record<string, unknown>, graciaMax = GRACIA_MAX): { ok: true; value: Elegidas } | Fallo {
  const cuotas = b.cuotas;
  if (typeof cuotas !== "number" || !Number.isInteger(cuotas) || cuotas < CUOTAS_MIN_ALTA || cuotas > CUOTAS_MAX_ALTA) return entrada("cuotas");
  const tea = b.tea === undefined || b.tea === null ? 0 : b.tea;
  if (typeof tea !== "number" || !Number.isFinite(tea) || tea < 0 || tea > TEA_MAX) return entrada("tea");
  const gracia = b.gracia === undefined || b.gracia === null ? 0 : b.gracia;
  if (typeof gracia !== "number" || !Number.isInteger(gracia) || gracia < 0 || gracia > graciaMax) return entrada("gracia");
  // La TEA se guarda con 8 decimales: 45,5 % es 0,455.
  return { ok: true, value: { cuotas, tea: Math.round(tea * 1e8) / 1e8, gracia } };
}

/** Las tres columnas de las cuotas. Sin intereses, la TEA va vacía, como la app. */
export function columnasDeCuotas(e: Elegidas, primerPago: Day, tz: string): Record<string, unknown> {
  return {
    installment_count: e.cuotas,
    installment_annual_rate: e.tea > 0 ? e.tea : null,
    installment_first_due_date: zonedDayStartUtc(primerPago, tz).toISOString(),
  };
}

export interface TarjetaFila {
  sync_id: string;
  currency_code: string | null;
  type: string | null;
  is_archived: boolean | null;
  is_system_account: boolean | null;
  credit_card_statement_day: number | null;
  credit_card_payment_day: number | null;
}

export async function leerTarjeta(ctx: ToolContext, id: string): Promise<TarjetaFila | null> {
  const [fila] = await ctx.reader.one<TarjetaFila>(
    "accounts",
    [["select", "sync_id,currency_code,type,is_archived,is_system_account,credit_card_statement_day,credit_card_payment_day"], NOT_DELETED, ["sync_id", `eq.${id}`]],
    1,
  );
  return fila ?? null;
}

export const diasDe = (t: TarjetaFila): DiasTarjeta => ({ corte: t.credit_card_statement_day ?? null, pago: t.credit_card_payment_day ?? null });

// ─── Crear ─────────────────────────────────────────────────────────────────────────────────────────────────────

async function crear(p: PeticionDeEscritura, b: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const nota = typeof b.nota === "string" ? b.nota.replace(UNSAFE_CHARS, "").replace(/\s+/g, " ").trim() : b.nota === undefined || b.nota === null ? "" : null;
  if (nota === null || nota.length > NOTA_MAX) return entrada("nota");
  const monto = typeof b.monto === "number" && Number.isFinite(b.monto) ? Math.round(b.monto * 100) / 100 : Number.NaN;
  if (!(monto > 0 && monto <= IMPORTE_MAX)) return entrada("monto");
  const tarjetaId = uuid(b.tarjeta);
  if (!tarjetaId) return entrada("tarjeta");
  const subcategoria = uuid(b.subcategoria);
  if (!subcategoria) return entrada("subcategoria");
  const fecha = typeof b.fecha === "string" && DAY_RE.test(b.fecha) ? (b.fecha as Day) : null;
  const t = fecha ? new Date(`${fecha}T00:00:00Z`) : null;
  if (!fecha || !t || Number.isNaN(t.getTime()) || t.toISOString().slice(0, 10) !== fecha) return entrada("fecha");
  const elegidas = leerElegidas(b);
  if (!elegidas.ok) return elegidas;

  const ctx = p.lector;
  const tarjeta = await leerTarjeta(ctx, tarjetaId);
  // Como `CompraEnCuotasService.tarjetas`: solo de crédito, sin archivadas ni cuentas de sistema.
  if (!tarjeta || tarjeta.type !== TARJETA || tarjeta.is_archived === true || tarjeta.is_system_account === true) return entrada("tarjeta");
  const divisa = (tarjeta.currency_code ?? "").toUpperCase();
  if (!KNOWN_CURRENCIES.has(divisa)) return entrada("divisa");
  const c = await contexto(ctx, p.nowMs, [divisa]);
  // El selector de la app no deja una fecha futura; tampoco una de hace más de 10 años.
  if (fecha > c.hoy || fecha < addDays(c.hoy, -3650)) return entrada("fecha");
  const [sub] = await ctx.reader.one<{ sync_id: string; category_ref: string | null }>(
    "subcategories",
    [["select", "sync_id,category_ref"], NOT_DELETED, ["sync_id", `eq.${subcategoria}`]],
    1,
  );
  const [cat] = sub?.category_ref
    ? await ctx.reader.one<{ sync_id: string; is_income: boolean | null }>("categories", [["select", "sync_id,is_income"], NOT_DELETED, ["sync_id", `eq.${sub.category_ref}`]], 1)
    : [];
  if (!sub?.category_ref || !cat || cat.is_income === true) return entrada("subcategoria");

  const instante = instanteDe(fecha, c, p.nowMs);
  const book = await loadRates(ctx, claveDe(instante));
  const primerPago = primeraCuota(fecha, diasDe(tarjeta), elegidas.value.gracia);
  const paquete = empaquetar("tx_items", {
    date: instante,
    local_day: fecha,
    ...grupoMoney(-monto, divisa, c.preferida, instante, book),
    currency_code: divisa,
    note: nota || null,
    category_ref: sub.category_ref.toLowerCase(),
    subcategory_ref: subcategoria,
    account_ref: tarjetaId,
    ...columnasDeCuotas(elegidas.value, primerPago, c.tz),
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  const id = crypto.randomUUID();
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 201, body: { id, creada: true, primer_pago: primerPago, ...(await ponerIntereses(p, id, b.idioma)) } };
}

// ─── Los intereses ─────────────────────────────────────────────────────────────────────────────────────────────

/** Cuántas escrituras de intereses van a la vez. */
const INTERESES_A_LA_VEZ = 6;

interface InteresFila {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  currency_code: string | null;
  account_ref: string | null;
  created_at: string | null;
  meta_ref: string | null;
}

/** Un id que sale de la compra y la cuota: dos peticiones a la vez escriben la misma fila, no dos. */
async function idDeInteres(compra: string, cuota: number): Promise<string> {
  const h = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`yala-web|cuotaInteres|${compra}|${cuota}`)));
  h[6] = (h[6]! & 0x0f) | 0x40;
  h[8] = (h[8]! & 0x3f) | 0x80;
  const x = [...h.slice(0, 16)].map((b) => b.toString(16).padStart(2, "0")).join("");
  return `${x.slice(0, 8)}-${x.slice(8, 12)}-${x.slice(12, 16)}-${x.slice(16, 20)}-${x.slice(20)}`;
}

/**
 * Deja al día los intereses de la compra `id`, ya guardada: apunta los de cortes que ya cerraron, corrige los que cambiaron y
 * borra los que el plan ya no tiene. Se puede repetir. Como el iPhone, no toca nada si no se sabe de qué compra son (otra con
 * cuotas creada en el mismo instante) ni con una tarjeta que no está.
 */
async function ponerIntereses(p: PeticionDeEscritura, id: string, idioma: unknown): Promise<{ intereses_pendientes?: true }> {
  try {
    const ctx = p.lector;
    const [compra] = await conAdelantadas((extra) =>
      ctx.reader.one<CompraFila & Record<"note" | "currency_code" | "category_ref" | "subcategory_ref" | "created_at", string | null>>(
        "tx_items",
        [["select", `${COLS_COMPRA},note,currency_code,category_ref,subcategory_ref,created_at${extra}`], NOT_DELETED, ["sync_id", `eq.${id}`]],
        1,
      ),
    );
    const ms = Math.floor(Date.parse(compra?.created_at ?? ""));
    if (!compra?.account_ref || !Number.isFinite(ms)) return {};
    const cuenta = compra.account_ref.toLowerCase();
    const divisa = (compra.currency_code ?? "").toUpperCase();
    const [c, lookup, { rows: suyos }, deEseInstante] = await Promise.all([
      contexto(ctx, p.nowMs, [divisa]),
      loadLookup(ctx),
      ctx.reader.all<InteresFila>("tx_items", [
        ["select", "sync_id,date,local_day,amount,currency_code,account_ref,created_at,meta_ref"],
        NOT_DELETED,
        ["meta_ref", `imatch.${marcasDeLaCompra(ms)}`],
        ["order", "sync_id.asc"],
      ]),
      ctx.reader.one<{ sync_id: string; meta_ref?: string | null }>(
        "tx_items",
        [
          ["select", "sync_id,meta_ref"],
          NOT_DELETED,
          ["installment_count", "not.is.null"],
          ["created_at", `gte.${new Date(ms - 1).toISOString()}`],
          ["created_at", `lt.${new Date(ms + 2).toISOString()}`],
          ["sync_id", `not.eq.${id}`],
        ],
        5,
      ),
    ]);
    if (deEseInstante.some((x) => !leerMarcaDeInteres(x.meta_ref))) return {};
    const conCuotas = compra.installment_count !== null && compra.installment_count !== undefined;
    if (conCuotas && !compra.installment_first_due_date) return {};
    const t = conCuotas
      ? terminos(num(compra.amount), compra.installment_count, num(compra.installment_annual_rate), dayInZone(compra.installment_first_due_date!, c.tz), compra.installment_prepaid_count ?? null)
      : null;
    const apuntes = t && t.tea > 0 ? apuntesDeInteres(t, (await diasDeTarjetas({ reader: ctx.reader, lookup }))(cuenta)) : [];
    const creado = (f: InteresFila) => Date.parse(f.created_at ?? "") || 0;
    const plan = reconciliarIntereses(
      apuntes,
      c.hoy,
      suyos.map((f) => ({
        id: f.sync_id,
        cuota: leerMarcaDeInteres(f.meta_ref)!.cuota,
        fecha: (f.local_day?.slice(0, 10) ?? (f.date ? dayInZone(f.date, c.tz) : null)) as Day | null,
        monto: Math.abs(num(f.amount) ?? 0),
        creado: creado(f),
      })),
    );
    // La compra cambió de tarjeta o de moneda: sus intereses se van con ella.
    const seMueve = new Set(suyos.filter((f) => f.account_ref?.toLowerCase() !== cuenta || (f.currency_code ?? "").toUpperCase() !== divisa).map((f) => f.sync_id));
    const corregir = new Map(plan.corregir.map((x) => [x.id, x.apunte]));
    for (const f of suyos) {
      if (!seMueve.has(f.sync_id) || corregir.has(f.sync_id) || plan.borrar.includes(f.sync_id)) continue;
      const apunte = apuntes.find((a) => a.cuota === leerMarcaDeInteres(f.meta_ref)!.cuota);
      if (apunte) corregir.set(f.sync_id, apunte);
    }
    const escritos = [...plan.crear, ...corregir.values()];
    if (escritos.length + plan.borrar.length === 0) return {};

    const fechas = escritos.map((a) => claveDe(zonedDayStartUtc(a.fecha, c.tz).toISOString())).sort();
    const book = fechas.length > 0 ? await loadRates(ctx, fechas[0]!, fechas[fechas.length - 1]!) : null;
    const plano = (a: Apunte): Record<string, unknown> => {
      const date = zonedDayStartUtc(a.fecha, c.tz).toISOString();
      return { date, local_day: a.fecha, ...grupoMoney(-a.monto, divisa, c.preferida, date, book!) };
    };
    const escribir = async (x: string, campos: Record<string, unknown>) => {
      const e = empaquetar("tx_items", campos);
      return e.ok ? p.rpc("web_upsert_tx_item", { p_sync_id: x, p_fields: e.campos, p_row_hlc: p.reloj.siguiente() }) : ({ ok: false, error: "invalid" } as const);
    };
    const notas = notasDe(idioma);
    const titulo =
      compra.note?.trim() ||
      (compra.subcategory_ref && lookup.subcategories.get(compra.subcategory_ref)?.name) ||
      (compra.category_ref && lookup.categories.get(compra.category_ref)?.name) ||
      notas.compra;
    const tareas = [
      ...plan.crear.map((a) => async () => {
        const campos = {
          ...plano(a),
          currency_code: divisa,
          note: notas.interes(titulo, a.cuota, t!.cuotas),
          account_ref: cuenta,
          category_ref: compra.category_ref,
          subcategory_ref: compra.subcategory_ref,
          meta_ref: marcaDeInteres(ms, a.cuota),
          created_at: new Date(p.nowMs).toISOString(),
        };
        const r = await escribir(await idDeInteres(id, a.cuota), campos);
        // Ese id ya se usó y se borró (se quitaron las cuotas y se vuelven a poner): va con uno nuevo.
        return !r.ok && r.error === "not_found" ? escribir(crypto.randomUUID(), campos) : r;
      }),
      ...[...corregir].map(([x, a]) => () => escribir(x, { ...plano(a), ...(seMueve.has(x) ? { account_ref: cuenta, currency_code: divisa } : {}) })),
      ...plan.borrar.map((x) => async () => {
        const r = await p.rpc("web_delete_tx_item", { p_sync_id: x, p_row_hlc: p.reloj.siguiente() });
        return !r.ok && r.error === "not_found" ? ({ ok: true, value: {} } as const) : r;
      }),
    ];
    let faltan = false;
    for (let i = 0; i < tareas.length; i += INTERESES_A_LA_VEZ) {
      const hechas = await Promise.all(tareas.slice(i, i + INTERESES_A_LA_VEZ).map((f) => f()));
      faltan ||= hechas.some((r) => !r.ok);
    }
    if (faltan) console.error(JSON.stringify({ evento: "web_cuotas_intereses", error: "escritura" }));
    return faltan ? { intereses_pendientes: true } : {};
  } catch (e) {
    console.error(JSON.stringify({ evento: "web_cuotas_intereses", error: String(e).slice(0, 120) }));
    return { intereses_pendientes: true };
  }
}

// ─── Editar y quitar ───────────────────────────────────────────────────────────────────────────────────────────

interface CompraFila {
  sync_id: string;
  date: string | null;
  local_day: string | null;
  amount: number | string | null;
  account_ref: string | null;
  installment_count: number | null;
  installment_annual_rate: number | string | null;
  installment_first_due_date: string | null;
  balance_adjustment_type: string | null;
  transfer_pair_id: string | null;
  split_expense_id: string | null;
  split_settlement_id: string | null;
  split_group_zone_id: string | null;
  /** web8_02: falta mientras la nube no tenga la columna. */
  installment_prepaid_count?: number | null;
}

const enCuotas = (f: CompraFila): boolean => f.installment_count !== null && f.installment_count !== undefined && !!f.installment_first_due_date;

const COLS_COMPRA =
  "sync_id,date,local_day,amount,account_ref,installment_count,installment_annual_rate,installment_first_due_date,balance_adjustment_type,transfer_pair_id,split_expense_id,split_settlement_id,split_group_zone_id";

/** La compra que se va a tocar, con su tarjeta; o por qué no se puede. `sinCuotas`: también un gasto que aún no las tiene. */
async function compraEditable(ctx: ToolContext, id: string, sinCuotas = false): Promise<{ ok: true; fila: CompraFila; tarjeta: TarjetaFila } | Fallo> {
  const leer = (extra: string) => ctx.reader.one<CompraFila>("tx_items", [["select", COLS_COMPRA + extra], NOT_DELETED, ["sync_id", `eq.${id}`]], 1);
  // Sin la columna del adelanto (web8_02 sin aplicar) se lee sin ella: editar y quitar siguen como antes. Un corte sale
  // como error: seguir con 0 adelantadas guardaría un total menor que el real.
  const [fila] = await conAdelantadas(leer);
  if (!fila) return { ok: false, error: "not_found" };
  if (fila.split_expense_id || fila.split_settlement_id || fila.split_group_zone_id || fila.transfer_pair_id || fila.balance_adjustment_type) {
    return { ok: false, error: "not_allowed" };
  }
  if (!sinCuotas && !enCuotas(fila)) return { ok: false, error: "not_allowed" };
  const tarjeta = fila.account_ref ? await leerTarjeta(ctx, fila.account_ref.toLowerCase()) : null;
  if (!tarjeta || tarjeta.type !== TARJETA || (num(fila.amount) ?? 0) >= 0) return { ok: false, error: "not_allowed" };
  return { ok: true, fila, tarjeta };
}

async function editar(p: PeticionDeEscritura, id: string, b: Record<string, unknown>): Promise<RespuestaDeEscritura> {
  const ctx = p.lector;
  if (b.base !== undefined && b.base !== null && b.base !== "ya_iba" && b.base !== "la_paso_ahora") return entrada("base");
  const pedida = (b.base ?? null) as BaseDeLaPrimeraCuota | null;
  const leida = await compraEditable(ctx, id, true);
  if (!leida.ok) return leida;
  const { fila, tarjeta } = leida;
  const c = await contexto(ctx, p.nowMs, [tarjeta.currency_code]);
  const compra = (fila.local_day?.slice(0, 10) ?? (fila.date ? dayInZone(fila.date, c.tz) : c.hoy)) as Day;
  const dias = diasDe(tarjeta);
  const guardado = enCuotas(fila) ? dayInZone(fila.installment_first_due_date!, c.tz) : null;
  const base = guardado ? baseGuardada(guardado, compra, c.hoy, dias) : { base: "la_paso_ahora" as const, gracia: -1 };
  const elegidas = leerElegidas(b, Math.max(GRACIA_MAX, base.gracia));
  if (!elegidas.ok) return elegidas;
  const e = elegidas.value;
  // Con la misma base y la misma gracia, la primera cuota se queda donde estaba: guardar sin tocarla no la mueve (card YAL-389).
  const elegida = pedida ?? base.base;
  const primerPago = guardado && e.gracia === base.gracia && elegida === base.base ? guardado : primeraCuota(compra, dias, e.gracia, { hoy: c.hoy, base: elegida });
  const plano: Record<string, unknown> = {};
  if (fila.installment_count !== e.cuotas) plano.installment_count = e.cuotas;
  const teaAntes = Math.max(0, num(fila.installment_annual_rate) ?? 0);
  if (Math.abs(teaAntes - e.tea) > 1e-9) plano.installment_annual_rate = e.tea > 0 ? e.tea : null;
  if (primerPago !== guardado) plano.installment_first_due_date = zonedDayStartUtc(primerPago, c.tz).toISOString();
  // Sin nada que cambiar, los intereses que faltaran sí se ponen.
  if (Object.keys(plano).length === 0) return { ok: true, status: 200, body: { id, sin_cambios: true, primer_pago: guardado, ...(await ponerIntereses(p, id, b.idioma)) } };
  const paquete = empaquetar("tx_items", plano);
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, primer_pago: primerPago, ...(await ponerIntereses(p, id, b.idioma)) } };
}

async function guardar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  if (!p.cuerpo || typeof p.cuerpo !== "object" || Array.isArray(p.cuerpo)) return entrada("cuerpo");
  const b = p.cuerpo as Record<string, unknown>;
  if (b.id === undefined || b.id === null) return crear(p, b);
  const id = uuid(b.id);
  if (!id) return entrada("id");
  return editar(p, id, b);
}

async function cerrar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as { id?: unknown; idioma?: unknown } | null;
  const id = uuid(b?.id);
  if (!id) return entrada("id");
  const leida = await compraEditable(p.lector, id);
  if (!leida.ok) return leida;
  // Como `CompraEnCuotasService.quitar`, el adelanto se va con las cuotas. Solo viaja si lo tenía: sin él, la escritura
  // es la de siempre aunque la nube aún no tenga la columna.
  const conAdelanto = (leida.fila.installment_prepaid_count ?? 0) !== 0;
  const paquete = empaquetar("tx_items", {
    installment_count: null,
    installment_annual_rate: null,
    installment_first_due_date: null,
    ...(conAdelanto ? { installment_prepaid_count: null } : {}),
  });
  if (!paquete.ok) return entrada(paquete.campo);
  const r = await p.rpc("web_upsert_tx_item", { p_sync_id: id, p_fields: paquete.campos, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, quitada: true, ...(await ponerIntereses(p, id, b?.idioma)) } };
}

// ─── Adelantar ─────────────────────────────────────────────────────────────────────────────────────────────────

async function adelantar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const b = p.cuerpo as { id?: unknown; cuotas?: unknown; idioma?: unknown } | null;
  const id = uuid(b?.id);
  if (!id) return entrada("id");
  const n = b?.cuotas;
  if (typeof n !== "number" || !Number.isInteger(n) || n < 1) return entrada("cuotas");
  const ctx = p.lector;
  const leida = await compraEditable(ctx, id);
  if (!leida.ok) return leida;
  const { fila, tarjeta } = leida;
  const [c, lookup] = await Promise.all([contexto(ctx, p.nowMs, [tarjeta.currency_code]), loadLookup(ctx)]);
  const t = terminos(
    num(fila.amount),
    fila.installment_count,
    num(fila.installment_annual_rate),
    dayInZone(fila.installment_first_due_date!, c.tz),
    fila.installment_prepaid_count ?? null,
  );
  if (!t) return { ok: false, error: "not_allowed" };
  // Las que se pueden adelantar se cuentan desde el pago abierto de la tarjeta, como en la lectura y en el iPhone.
  const abierto = await pagosAbiertos({ reader: ctx.reader, lookup, hoy: c.hoy });
  const simulado = adelanto(t, n, abierto(tarjeta.sync_id) ?? c.hoy);
  if (!simulado) return entrada("cuotas");
  const total = (t.adelantadas ?? 0) + n;
  const r = await p.rpc("web_adelantar_cuotas", { p_sync_id: id, p_prepaid_count: total, p_row_hlc: p.reloj.siguiente() });
  if (!r.ok) return r;
  return { ok: true, status: 200, body: { id, adelantadas: total, pagas_ahora: simulado.pagas_ahora, quedan: simulado.quedan, ...(await ponerIntereses(p, id, b?.idioma)) } };
}

export const GUARDAR_CUOTAS: RutaDeEscritura = { escribir: guardar };
export const CERRAR_CUOTAS: RutaDeEscritura = { escribir: cerrar };
export const ADELANTAR_CUOTAS: RutaDeEscritura = { escribir: adelantar };
