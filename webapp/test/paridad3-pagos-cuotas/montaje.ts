/** Un pago que se comparte con «Depa» (Ana, Luis y Pía), de punta a punta por `app.ts`, con el gateway de Grupos falso. */
import { appMemberRef } from "../../../shared-core/src/logic/groupMemberRef";
import type { ScheduleRow } from "../../../shared-core/src/logic/schedule";
import { type Fila, montar as base, P, pago } from "../paridad-pagos/montaje";

export const YO = "11111111-0000-4000-8000-000000000001";
export const LUIS = "22222222-0000-4000-8000-000000000002";
export const PIA = "33333333-0000-4000-8000-000000000003";
export const DEPA = "SplitGroup-depa";
export const refs = await Promise.all([YO, LUIS, PIA].map((k) => appMemberRef(DEPA, k)));

export const internet = (o: Partial<ScheduleRow> & Fila = {}): ScheduleRow =>
  pago({ sync_id: P.a, name: "Internet", amount: 40, next_due_date: "2027-01-05T05:00:00.000Z", day_of_month: 5, group_zone_id: DEPA, split_type: "equal", split_total_amount: 120, split_participant_ids_raw: refs.join(",").toUpperCase(), ...o });

export interface Gasto {
  groupId: string;
  id: string;
  description: string;
  amount: number;
  currency: string;
  paidBy: string;
  parts: { member: string; amount: number }[];
}

export async function montar(hoy: string, pagos: ScheduleRow[] = [], o: { sinSQL?: boolean; miembros?: string[]; fotos?: Map<string, BodyInit>; conflicto?: boolean } = {}) {
  const gastos: Gasto[] = [];
  const nombres: Record<string, string> = { [YO]: "Ana", [LUIS]: "Luis", [PIA]: "Pía" };
  const miembros = (o.miembros ?? [YO, LUIS, PIA]).map((k) => ({ member_key: k, user_id: k, display_name: nombres[k], role: "member", status: "active" }));
  const grupo = { group_id: DEPA, me: YO, group: { group_id: DEPA, name: "Depa", currency_code: "PEN" }, members: miembros, expenses: [], shares: [], settlements: [] };
  const n = await base(hoy, pagos, [], [], {
    env: {
      GATEWAY_GROUPS: { snapshot: async (_t: string, id?: string) => ({ ok: true, truncated: false, groups: !id || id === DEPA ? [grupo] : [] }) },
      GATEWAY_GROUPS_WRITER: {
        addExpense: async (_t: string, i: Gasto) => {
          const estaba = gastos.some((g) => g.id === i.id);
          if (!estaba) gastos.push(i);
          return { ok: true, status: estaba ? "already" : "applied" };
        },
      },
    },
    responde: (url, init, fn) => {
      if (o.sinSQL && fn && /^web_(save_payment|delete_shared_payment|note_shared_payment)$/.test(fn)) return Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 });
      if (o.conflicto && fn === "web_note_shared_payment") return Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 });
      if (!url.pathname.startsWith("/storage/v1/object/")) return undefined;
      const k = url.pathname.replace(/^\/storage\/v1\/object\/(authenticated\/)?/, "");
      if (init?.method === "POST") {
        o.fotos?.set(k, init.body as BodyInit);
        return Response.json({ Key: k });
      }
      const f = o.fotos?.get(k);
      return f ? new Response(f) : new Response(null, { status: 404 });
    },
  });
  return { ...n, gastos };
}
