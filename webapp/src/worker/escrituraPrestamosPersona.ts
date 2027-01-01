/**
 * El dinero de un préstamo con una persona, en tu cuenta (YAL-857). El préstamo o el abono ya está en el grupo de ustedes dos: lo
 * escribió el gateway (`/api/grupos/prestamo`, `/api/grupos/pago`). Aquí queda en la cuenta que elegiste, como
 * `registerIncomingLoanMoney` de la app: un registro propio y la marca de que ese pago ya está registrado.
 *
 * `POST /api/personas/cuenta {grupo, pago, cuenta}`. El importe va cifrado y se pide al gateway con el token de la persona: nada
 * de él se toma de la página. Repetirlo no duplica (`ya`). Sin web9_16, `escritura_apagada`: la cuenta la pregunta el iPhone.
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone } from "../../../shared-core/src/logic/dates";
import { SETTLEMENT_RECEIVED_NAMES, SETTLEMENT_SENT_NAMES } from "../../../shared-core/src/logic/groups";
import { utcDateKey } from "../../../shared-core/src/logic/fx";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { columnas, contexto, entrada, leerCuenta, leerSubcategoria, uuid } from "./escrituraBandeja";
import { enDivisa } from "./escrituraBandejaGrupos";
import { grupoMoney, instanteGuardable } from "./escrituraMovimientos";
import { empaquetar } from "./escrituraPersonal";
import { pagoDelGrupo } from "./groups";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

/** «Liquidación enviada» o «recibida», la de sistema, en el idioma en que la creó la app. `null` si aún no está. */
async function subcategoriaDePago(ctx: ToolContext, sale: boolean) {
  const nombres = new Set(sale ? SETTLEMENT_SENT_NAMES : SETTLEMENT_RECEIVED_NAMES);
  const { rows } = await ctx.reader.all<{ sync_id: string; name: string | null; is_system: boolean | null; is_default_seed: boolean | null }>("subcategories", [
    ["select", "sync_id,name,is_system,is_default_seed"],
    NOT_DELETED,
    ["order", "sync_id.asc"],
  ]);
  const suya = rows
    .filter((s) => nombres.has((s.name ?? "").toLowerCase()) && (s.is_system === true || s.is_default_seed === true))
    .sort((a, b) => Number(b.is_system === true) - Number(a.is_system === true))[0];
  return suya ? leerSubcategoria(ctx, suya.sync_id.toLowerCase()) : null;
}

async function dejarEnCuenta(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as { grupo?: unknown; pago?: unknown; cuenta?: unknown };
  const [pagoId, cuentaId] = [uuid(cuerpo.pago), uuid(cuerpo.cuenta)];
  if (typeof cuerpo.grupo !== "string" || !cuerpo.grupo) return entrada("grupo");
  if (!pagoId) return entrada("pago");
  if (!cuentaId) return entrada("cuenta");
  const g = p.grupo ? await p.grupo(cuerpo.grupo) : null;
  if (!g) return { ok: false, error: "not_allowed" };
  const pago = pagoDelGrupo(g, pagoId);
  if (!pago) return { ok: false, error: "not_found" };
  const ms = pago.fecha ? Date.parse(pago.fecha) : Number.NaN;
  if (!pago.confirmado || pago.deTi === pago.aTi || !(pago.importe > 0) || !Number.isFinite(ms)) return { ok: false, error: "not_allowed" };

  const ctx = p.lector;
  const [cuenta, sub] = await Promise.all([leerCuenta(ctx, cuentaId), subcategoriaDePago(ctx, pago.deTi)]);
  if (!enDivisa(cuenta, pago.divisa)) return entrada("cuenta");
  const importe = pago.deTi ? -pago.importe : pago.importe;
  const c = await contexto(ctx, p.nowMs, [cuenta.currency_code]);
  const instante = instanteGuardable(ms, c.tz);
  const book = await loadRates(ctx, utcDateKey(instante) ?? instante.slice(0, 10));
  const comun = { date: instante, account_ref: cuentaId, subcategory_ref: sub?.id ?? null };
  const registro = empaquetar("tx_items", {
    ...comun,
    note: pago.nota,
    ...grupoMoney(importe, pago.divisa, c.preferida, instante, book),
    local_day: dayInZone(new Date(instante), c.tz),
    currency_code: pago.divisa,
    category_ref: sub?.categoria ?? null,
    created_at: new Date(p.nowMs).toISOString(),
  });
  if (!registro.ok) return entrada(registro.campo);
  const marca = columnas({
    ...comun,
    note: pago.nota ?? "",
    amount: importe,
    cached_account_name: cuenta.name,
    cached_currency_code: pago.divisa,
    ...(sub ? { cached_subcategory_name: sub.nombre, cached_subcategory_icon: sub.icono, cached_category_color_hex: sub.color } : {}),
  });
  if (!marca.ok) return entrada(marca.campo);
  const r = await p.rpc("web_person_payment_account", {
    p_group_id: cuerpo.grupo,
    p_settlement_id: pagoId,
    p_tx_id: crypto.randomUUID(),
    p_fields: registro.campos,
    p_mark_id: crypto.randomUUID(),
    p_cols: marca.cols,
    p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? { ok: true, body: { pago: pagoId, ...(r.value.already === true ? { ya: true } : {}) } } : r;
}

export const DINERO_DE_PERSONA: RutaDeEscritura = { escribir: dejarEnCuenta };
