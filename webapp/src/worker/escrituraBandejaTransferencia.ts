/**
 * Guardar un pendiente como transferencia entre dos cuentas tuyas (YAL-852, `web9_11`), como `approveDraftAsTransfer` del
 * iPhone: nacen las dos patas y el pendiente queda guardado con la suya, todo en una transacción.
 *
 * - El lado del pendiente lo da su signo: un cargo sale de su cuenta y un abono entra en ella.
 * - Con la misma moneda, las dos patas valen lo mismo. Con monedas distintas, la otra vale lo que dijo el banco si su mitad
 *   también está en la Bandeja o, si no, la tasa del día.
 * - Si la otra mitad está pendiente, se pregunta (409 `otra_parte`) y con «Sí, es la misma» se guardan las dos juntas.
 * - Si alguna pata se parece a un registro que ya está, se avisa como al guardar un gasto (409 `duplicado`).
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, type Day } from "../../../shared-core/src/logic/dates";
import { utcDateKey } from "../../../shared-core/src/logic/fx";
import { STATIC_RATES_PER_USD } from "../../../shared-core/src/logic/fx-static";
import { num } from "../../../shared-core/src/logic/types";
import { loadRates, type ToolContext } from "../../../shared-core/src/toolCore";
import { alGuardar, type CambioDePago } from "./bandejaPagos";
import {
  algoCambio,
  CAMBIO,
  calendario,
  columnas,
  contexto,
  efectivaMs,
  enlazadas,
  entrada,
  fechaPermitida,
  instanteDe,
  lazoDe,
  leerCuenta,
  leerSubcategoria,
  movimientoDePago,
  pagoPorId,
  pendiente,
  uuid,
  type CuentaFila,
} from "./escrituraBandeja";
import { convertir, grupoMoney, instanteGuardable, leerDatos, subcategoriasDeTransferencia } from "./escrituraMovimientos";
import { empaquetar } from "./escrituraPersonal";
import { duplicadoAlGuardar, esBorradorDeGrupo, type FilaBorrador } from "./lecturas/bandeja";
import { fechaDeOcurrencia, leerLazos } from "./lecturas/bandejaLazos";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const KNOWN_CURRENCIES = new Set(Object.keys(STATIC_RATES_PER_USD));

/** Una mitad de transferencia: su día, su importe con signo y su moneda. */
export interface Pierna {
  id: string;
  dia: string;
  importe: number;
  moneda: string;
}

const diezmilesimas = (n: number) => Math.round(n * 10_000);

/**
 * La otra mitad entre los pendientes de la cuenta de enfrente (`BandejaATransferenciaLogic.otraPierna`): mismo día, signo
 * contrario y única. Con la misma moneda, además, el mismo importe; con monedas distintas, un solo candidato ese día. Con
 * dos posibles no se elige ninguna.
 */
export function otraPierna(propia: Pierna, deEnfrente: readonly Pierna[]): Pierna | null {
  const posibles = deEnfrente.filter((x) => x.id !== propia.id && x.dia === propia.dia && x.importe !== 0 && x.importe < 0 !== propia.importe < 0);
  if (posibles.some((x) => x.moneda === propia.moneda)) {
    const iguales = posibles.filter((x) => x.moneda === propia.moneda && diezmilesimas(x.importe) === -diezmilesimas(propia.importe));
    return iguales.length === 1 ? iguales[0]! : null;
  }
  return posibles.length === 1 ? posibles[0]! : null;
}

/** Los pendientes sueltos de una cuenta: ni de un grupo ni de un pago planificado. */
async function pendientesDe(ctx: ToolContext, cuenta: CuentaFila, tz: string): Promise<Pierna[]> {
  const filas = await ctx.reader.one<FilaBorrador>(
    "inbox_drafts",
    [["select", "sync_id,amount,date,created_at,source_type_raw,split_group_zone_id"], NOT_DELETED, ["status_raw", "eq.pending"], ["account_ref", `eq.${cuenta.sync_id}`], ["order", "created_at.desc,sync_id.asc"]],
    200,
  );
  const lazos = filas.length ? await leerLazos(ctx, [["status_raw", "eq.pending"], ["payment_ref", "not.is.null"]]) : null;
  return filas.flatMap((f) => {
    const [importe, ms] = [num(f.amount), efectivaMs(f)];
    if (importe === null || !Number.isFinite(ms) || esBorradorDeGrupo(f) || lazos?.has(f.sync_id.toLowerCase())) return [];
    return [{ id: f.sync_id.toLowerCase(), dia: dayInZone(new Date(ms), tz), importe, moneda: (cuenta.currency_code ?? "").toUpperCase() }];
  });
}

async function transferir(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const cuerpo = (p.cuerpo ?? {}) as Record<string, unknown>;
  const id = uuid(cuerpo.id);
  if (!id) return entrada("id");
  // `importe` es el del pendiente, el de su cuenta; `cuenta` es de donde sale y `cuenta_destino`, adonde entra.
  const leido = leerDatos({ ...cuerpo, tipo: "transferencia", cuenta_destino: cuerpo.cuenta_destino ?? null }, true);
  if (!leido.ok) return leido;
  const d = leido.value;
  const ctx = p.lector;
  const r0 = await pendiente(ctx, id);
  if (!r0.ok) return r0;
  const b = r0.b;
  const sale = (num(b.amount) ?? -1) < 0;

  const [origen, destino] = await Promise.all([leerCuenta(ctx, d.cuenta), leerCuenta(ctx, d.cuentaDestino!)]);
  // La cuenta «Grupos» la lleva la app: el dinero de una transferencia no entra ni sale de ella.
  const vale = (x: CuentaFila | null): x is CuentaFila => !!x && x.is_archived !== true && x.is_system_account !== true;
  if (!vale(origen)) return entrada("cuenta");
  if (!vale(destino)) return entrada("cuenta_destino");
  const [divOrigen, divDestino] = [origen, destino].map((x) => (x.currency_code ?? "").toUpperCase()) as [string, string];
  if (!KNOWN_CURRENCIES.has(divOrigen) || !KNOWN_CURRENCIES.has(divDestino)) return entrada("divisa");
  const c = await contexto(ctx, p.nowMs, [origen.currency_code, destino.currency_code]);
  if (!fechaPermitida(d.fecha, c)) return entrada("fecha");
  const ef = efectivaMs(b);
  const instante = Number.isFinite(ef) && dayInZone(new Date(ef), c.tz) === d.fecha ? instanteGuardable(ef, c.tz) : instanteDe(d.fecha, c, p.nowMs);

  const [propia, enfrente] = sale ? [origen, destino] : [destino, origen];
  const [divPropia, divEnfrente] = sale ? [divOrigen, divDestino] : [divDestino, divOrigen];
  // La otra mitad: `pareja` es su id si la persona dijo que sí, o «distinta» si dijo que no.
  const respondida = cuerpo.pareja === "distinta";
  const candidata = respondida
    ? null
    : otraPierna({ id, dia: d.fecha, importe: sale ? -d.importe : d.importe, moneda: divPropia }, await pendientesDe(ctx, enfrente, c.tz));
  const pareja = candidata && uuid(cuerpo.pareja) === candidata.id ? candidata : null;
  if (candidata && !pareja) {
    return { ok: true, status: 409, body: { error: "otra_parte", pareja: { id: candidata.id, importe: candidata.importe, divisa: divEnfrente, cuenta: enfrente.name ?? "" } } };
  }
  if (cuerpo.pareja !== undefined && !respondida && !pareja) return CAMBIO;

  const book = await loadRates(ctx, utcDateKey(instante) ?? instante.slice(0, 10));
  const otro = divPropia === divEnfrente ? d.importe : pareja ? Math.abs(pareja.importe) : convertir(d.importe, divPropia, divEnfrente, instante, book);
  const [importeSale, importeEntra] = sale ? [d.importe, otro] : [otro, d.importe];

  if (!pareja && cuerpo.aunqueSeParezca !== true) {
    for (const [cuenta, importe, divisa, origenDelAviso] of [
      [propia, sale ? -d.importe : d.importe, divPropia, b.source_type_raw],
      [enfrente, sale ? otro : -otro, divEnfrente, null],
    ] as const) {
      const parecido = await duplicadoAlGuardar(ctx, { amount: importe, fecha: Date.parse(instante), cuenta: cuenta.sync_id.toLowerCase(), divisaCuenta: divisa, origen: origenDelAviso }, c.tz);
      if (parecido) return { ok: true, status: 409, body: { error: "duplicado", registro: parecido } };
    }
  }

  const lazo = await lazoDe(ctx, id);
  const pago = lazo ? await pagoPorId(ctx, lazo.payment_ref) : null;
  let cambio: CambioDePago = {};
  if (pago) cambio = alGuardar(pago, fechaDeOcurrencia(b, lazo) ?? instante, instante, await enlazadas(ctx, pago), await calendario(ctx));

  const subs = await subcategoriasDeTransferencia(ctx);
  const nota = d.nota !== undefined ? d.nota : (b.note ?? "").trim();
  const etiquetas = d.etiquetas ?? (b.tag_refs ?? []).map(uuid).filter((t): t is string => !!t);
  const pata = (importe: number, divisa: string, cuenta: CuentaFila, sub: { sync_id: string; category_ref: string | null } | null, porDefecto: string, suya: boolean) =>
    empaquetar("tx_items", {
      date: instante,
      local_day: d.fecha as Day,
      ...grupoMoney(importe, divisa, c.preferida, instante, book),
      currency_code: divisa,
      note: nota || porDefecto || null,
      category_ref: sub?.category_ref?.toLowerCase() ?? null,
      subcategory_ref: sub?.sync_id.toLowerCase() ?? null,
      account_ref: cuenta.sync_id.toLowerCase(),
      ...(etiquetas.length ? { tag_refs: etiquetas } : {}),
      ...(suya && pago ? { scheduled_payment_ref: pago.sync_id.toLowerCase() } : {}),
      created_at: new Date(p.nowMs).toISOString(),
    });
  const salida = pata(-importeSale, divOrigen, origen, subs.salida, d.notaSalida, sale);
  const entradaDe = pata(importeEntra, divDestino, destino, subs.entrada, d.notaEntrada, !sale);
  if (!salida.ok) return entrada(salida.campo);
  if (!entradaDe.ok) return entrada(entradaDe.campo);

  // Las copias para pintar cada pendiente en Archivados (`cacheDisplayValues`), con la subcategoría de transferencia.
  const copias = async (cuenta: CuentaFila, divisa: string, sub: { sync_id: string } | null) => {
    const s = sub ? await leerSubcategoria(ctx, sub.sync_id) : null;
    return columnas({
      account_ref: cuenta.sync_id.toLowerCase(),
      subcategory_ref: s?.id ?? null,
      cached_account_name: cuenta.name,
      cached_currency_code: divisa,
      cached_subcategory_name: s?.nombre ?? null,
      cached_subcategory_icon: s?.icono ?? null,
      cached_category_color_hex: s?.color ?? null,
    });
  };
  const [suyas, deLaOtra] = await Promise.all([
    copias(propia, divPropia, sale ? subs.salida : subs.entrada),
    pareja ? copias(enfrente, divEnfrente, sale ? subs.entrada : subs.salida) : null,
  ]);
  if (!suyas.ok) return entrada(suyas.campo);
  if (deLaOtra && !deLaOtra.ok) return entrada(deLaOtra.campo);
  const par = crypto.randomUUID().toUpperCase();
  const [idSale, idEntra] = [crypto.randomUUID(), crypto.randomUUID()];
  const r = await p.rpc("web_draft_to_transfer", {
    p_draft_id: id,
    p_own: sale ? "out" : "in",
    p_pair_id: par,
    p_out_id: idSale,
    p_out_fields: salida.campos,
    p_in_id: idEntra,
    p_in_fields: entradaDe.campos,
    p_cols: suyas.cols,
    p_partner: pareja && deLaOtra ? { id: pareja.id, cols: deLaOtra.cols } : null,
    p_payment: movimientoDePago(pago, cambio),
    p_row_hlc: p.reloj.siguiente(),
  });
  return r.ok ? { ok: true, body: { id, ids: [idSale, idEntra], transferencia: par, ...(pareja ? { pareja: pareja.id } : {}) } } : algoCambio(ctx, id, r);
}

export const TRANSFERIR_BORRADOR: RutaDeEscritura = { escribir: transferir };
