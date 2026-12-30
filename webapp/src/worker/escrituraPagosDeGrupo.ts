/**
 * «Apuntar en el grupo» (PAGO-24): cuando vence un pago que compartes, su gasto entero va al grupo con el reparto guardado, y el pago
 * pasa a la fecha siguiente. En el iPhone es el pendiente «gasto de grupo» de la Bandeja
 * (`ScheduledPaymentDraftService.handleGroupScheduledExpenseApproved`).
 *
 * Primero se comprueba que el pago sigue como se leyó (la función de web9_23, sin cambiar nada); después se escribe el gasto, con un id
 * que sale del pago y de su fecha para que repetirlo no lo duplique; y al final se mueve la fecha. Si el iPhone movió el pago en medio,
 * el gasto ya está y se contesta «hecho».
 */
import { NOT_DELETED } from "../../../shared-core/src/data";
import { dayInZone, zonedDayStartUtc } from "../../../shared-core/src/logic/dates";
import { num } from "../../../shared-core/src/logic/types";
import { avanzar, puntero, saltada, type CambioDePago } from "./bandejaPagos";
import { calendario, entrada, movimientoDePago, pagoPorId, uuid } from "./escrituraBandeja";
import { instanteDe } from "./escrituraMovimientos";
import { idDeParte, type WebWriteResult } from "./groupsWrite";
import { apuntadoEnElGrupo } from "./lecturas/pagos";
import { leerParticipantes, leerValores, partesDeReparto, TIPOS_DE_REPARTO, type TipoDeReparto } from "./repartoDePago";
import type { PeticionDeEscritura, RespuestaDeEscritura, RutaDeEscritura } from "./rutasEscritura";

const DIA = /^\d{4}-\d{2}-\d{2}$/;
const DESCRIPCION_MAX = 120;

interface Reparto {
  sync_id: string;
  split_type: string | null;
  split_total_amount: number | string | null;
  split_participant_ids_raw: string | null;
  split_values_raw: string | null;
}

/** El error del gateway, como lo dice esta ruta. */
function errorDelGrupo(r: WebWriteResult & { ok: false }): RespuestaDeEscritura {
  switch (r.error) {
    case "invalid":
      return entrada("reparto");
    case "groups_off":
    case "no_key":
      return { ok: false, error: "disabled" };
    default:
      return { ok: false, error: r.error };
  }
}

async function apuntar(p: PeticionDeEscritura): Promise<RespuestaDeEscritura> {
  const o = (p.cuerpo && typeof p.cuerpo === "object" ? p.cuerpo : {}) as Record<string, unknown>;
  const id = uuid(o.id);
  if (!id) return entrada("id");
  const dia = typeof o.dia === "string" && DIA.test(o.dia) && !Number.isNaN(Date.parse(o.dia)) ? o.dia : null;
  if (!dia) return entrada("dia");
  if (!p.grupo || !p.gastoDeGrupo) return { ok: false, error: "disabled" };
  const [pago, cal, reparto] = await Promise.all([
    pagoPorId(p.lector, id),
    calendario(p.lector),
    p.lector.reader.one<Reparto>("scheduled_payments", [["select", "sync_id,split_type,split_total_amount,split_participant_ids_raw,split_values_raw"], NOT_DELETED, ["sync_id", `eq.${id}`]], 1).then((r) => r[0]),
  ]);
  if (!pago || !reparto) return { ok: false, error: "not_found" };
  if (!pago.group_zone_id || pago.sale_person_zone_id) return { ok: false, error: "not_allowed" };
  const hecho = (estado: "hecho" | "ya_estaba"): RespuestaDeEscritura => ({ ok: true, body: { id, dia, grupo: pago.group_zone_id, estado } });
  if (puntero(pago, cal.tz) !== dia || saltada(pago, dia, cal.tz)) return apuntadoEnElGrupo(pago, dia, cal.tz) ? hecho("ya_estaba") : { ok: false, error: "conflict" };
  if (pago.is_active === false) return apuntadoEnElGrupo(pago, dia, cal.tz) ? hecho("ya_estaba") : { ok: false, error: "not_allowed" };

  const g = await p.grupo(pago.group_zone_id);
  if (!g?.refs) return entrada("grupo");
  const guardado = num(reparto.split_total_amount) ?? num(pago.amount) ?? 0;
  const total = o.total === undefined ? guardado : typeof o.total === "number" && Number.isFinite(o.total) && o.total > 0 && o.total < 1e12 ? Math.round(o.total * 100) / 100 : null;
  if (total === null) return entrada("total");
  const tipo: TipoDeReparto = (TIPOS_DE_REPARTO as readonly unknown[]).includes(reparto.split_type) ? (reparto.split_type as TipoDeReparto) : "equal";
  const vivos = new Map(g.members.filter((m) => m.status === "active" || m.status === "pendingApproval").map((m) => [g.refs!.get(String(m.member_key))?.toUpperCase() ?? "", String(m.member_key)] as const));
  const refs = leerParticipantes(reparto.split_participant_ids_raw).map((x) => x.toUpperCase());
  // Alguien del reparto ya no está en el grupo: primero hay que decidir entre quiénes se divide.
  if (refs.length === 0 || refs.some((r) => !vivos.has(r))) return entrada("personas");
  const claves = refs.map((r) => vivos.get(r)!);
  const valores = leerValores(reparto.split_values_raw);
  const partes = partesDeReparto(total, { tipo, participantes: claves, valores: Object.fromEntries(refs.map((r, i) => [claves[i]!, valores.get(r) ?? 0])) });
  if (!partes) return entrada("reparto");

  const borradores = await p.lector.reader
    .one<{ sync_id: string; date: string | null; status_raw: string | null }>(
      "inbox_drafts",
      [["select", "sync_id,date,status_raw"], NOT_DELETED, ["source_scheduled_payment_ref", `eq.${id}`], ["source_type_raw", "eq.groupScheduledExpense"], ["order", "date.asc,sync_id.asc"]],
      50,
    )
    .then(
      (r) => r.filter((b) => (b.status_raw ?? "pending") === "pending" && b.date && dayInZone(b.date, cal.tz) === dia).slice(0, 20).map((b) => b.sync_id),
      () => [] as string[],
    );
  const mover = (set: CambioDePago, quitar: string[]) => p.rpc("web_note_shared_payment", { p_payment: movimientoDePago(pago, set), p_drafts: quitar, p_row_hlc: p.reloj.siguiente() });
  // Sin cambiar nada: que la función esté y que el pago siga como se leyó, antes de escribir en el grupo.
  const libre = await mover({}, []);
  if (!libre.ok) return libre;

  const hoy = dayInZone(new Date(p.nowMs), cal.tz);
  const r = await p.gastoDeGrupo({
    groupId: g.group_id,
    id: await idDeParte(`${id}|${dia}`, 1),
    description: [...(pago.name ?? "").trim()].slice(0, DESCRIPCION_MAX).join("").trim() || "—",
    totalCents: partes.reduce((s, x) => s + x.centimos, 0),
    currency: (pago.currency_code ?? "USD").toUpperCase(),
    paidBy: g.me,
    // La fecha del pago; uno por adelantado, hoy.
    date: instanteDe(dia > hoy ? hoy : dia, { hoy, tz: cal.tz }, p.nowMs),
    shares: partes.filter((x) => x.centimos > 0).map((x) => ({ member: x.persona, cents: x.centimos })),
  });
  if (!r.ok) return errorDelGrupo(r);
  const inicio = zonedDayStartUtc(dia, cal.tz).toISOString();
  const pagado = pago.last_paid_date && Date.parse(pago.last_paid_date) > Date.parse(inicio) ? pago.last_paid_date : inicio;
  const movido = await mover({ last_paid_date: pagado, ...avanzar(pago, cal) }, borradores);
  // El iPhone lo movió entre medias: el gasto ya está en el grupo, y es uno solo.
  if (!movido.ok && movido.error !== "conflict") return movido;
  return hecho(r.status === "already" ? "ya_estaba" : "hecho");
}

/** `POST /api/pagos/apuntar-en-grupo {id, dia, total?}`. `total`: lo que costó esta vez, en un pago que cambia cada vez. */
export const APUNTAR_EN_GRUPO: RutaDeEscritura = { escribir: apuntar };
