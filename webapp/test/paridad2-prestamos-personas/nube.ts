/**
 * La nube de prueba de YAL-857: la de YAL-855 (`../paridad2-cuotas/nube.ts`) sin ventas de por medio, con el gateway de Grupos que
 * escribe en memoria y la función de web9_16, que aquí hace lo justo para ver qué queda (la de verdad: `sql/correr.sh`). Hoy es el
 * 15 de enero de 2027. Diego te debe S/ 100 de una cena; con Rosa no hay nada todavía.
 */
import type { WebGroupRows } from "../../src/worker/groups";
import type { WebLoanInput, WebSettlementInput, WebWriteResult } from "../../src/worker/groupsWrite";
import type { Env } from "../../src/worker/env";
import type { FakeSupabase, TestUser } from "../fakes";
import { plano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { abrir as abrirBase, YO, ZONA, type Fila, type Nube } from "../paridad2-cuotas/nube";
import { registro } from "../paridad2-pagos-metas/nube";

export { AHORROS, BCP, WISE, YO, ZONA, type Fila, type Nube } from "../paridad2-cuotas/nube";
export const DIEGO = "22222222-0000-4000-8000-000000000002";
export const SISTEMA = "aaaaaaaa-0000-4000-8000-000000000009";
export const ENVIADA = "cccccccc-0000-4000-8000-000000000010";
export const RECIBIDA = "cccccccc-0000-4000-8000-000000000011";
const n = (p: string, k: number) => `${p.repeat(8)}-0000-4000-8000-${String(k).padStart(12, "0")}`;
export const PAGO = { uno: n("5", 1), dos: n("5", 2), tres: n("5", 3), cuatro: n("5", 4) };

/** Un pago del grupo de dos, como lo devuelve el gateway. `de`: quién paga. */
export const pagoDe = (sync_id: string, de: string, a: string, importe: number, dia: string, over: Fila = {}): Fila => ({
  sync_id, from_member_key: de, to_member_key: a, amount: importe.toFixed(4), currency_code: "PEN", date: `${dia}T17:00:00.000Z`, is_confirmed: true, note: null, recorded_by_member_key: YO, is_loan: false, loan_due_date: null, ...over,
});

/** Lo que el puente del iPhone deja de un pago: el dinero en tu cuenta y su contraparte en «Grupos» (`bridgeSettlement`). */
export function puente(k: number, pago: string, dia: string, importe: number, cuenta: string): Fila[] {
  const comun = { split_settlement_id: pago.toUpperCase(), split_group_zone_id: ZONA.diego };
  return [registro(n("d", 200 + k), dia, importe, null, { ...comun, account_ref: cuenta }), registro(n("d", 300 + k), dia, -importe, null, { ...comun, account_ref: SISTEMA })];
}

export interface Prestamos extends Nube {
  pagos: () => Fila[];
  /** Lo que contesta el gateway en vez de escribir. */
  rechazar: (r: WebWriteResult | null) => void;
  /** El lector de Grupos no contesta. */
  sinGrupos: (caido: boolean) => void;
}

export async function abrir(o: { sin9_16?: boolean; sinColumnas?: boolean; pagos?: Fila[]; sembrarMas?: (sb: FakeSupabase, ana: TestUser) => void } = {}): Promise<Prestamos> {
  let rechazo: WebWriteResult | null = null;
  let caido = false;
  let grupos: WebGroupRows[] = [];
  let sb!: FakeSupabase;
  let dueno!: TestUser;
  const diego = () => grupos.find((g) => g.group_id === ZONA.diego)!;
  /** `split_settlements` como la lee la web: la marca va en claro. */
  const reflejar = () => {
    sb.tables.set("split_settlements", grupos.flatMap((g) => g.settlements.map((s) => ({ ...s, group_id: g.group_id, user_id: dueno.id, deleted: false }))));
  };
  const escribir = (i: WebSettlementInput, mas: Fila): WebWriteResult => {
    if (rechazo) return rechazo;
    const g = grupos.find((x) => x.group_id === i.groupId);
    if (!g) return { ok: false, error: "not_found" };
    if (g.settlements.some((s) => s.sync_id === i.id)) return { ok: true, status: "already" };
    g.settlements.push({ ...pagoDe(i.id, i.from, i.to, i.amount, "2027-01-01"), date: i.date, currency_code: i.currency, note: i.note ?? null, ...mas });
    reflejar();
    return { ok: true, status: "applied" };
  };
  const escritor = {
    addSettlement: async (_t: string, i: WebSettlementInput) => escribir(i, {}),
    addLoan: async (_t: string, i: WebLoanInput) => escribir(i, { is_loan: true, loan_due_date: i.dueDate ?? null }),
    updateLoanDate: async (_t: string, i: { groupId: string; id: string; dueDate: string | null }) => {
      if (rechazo) return rechazo;
      const s = grupos.find((g) => g.group_id === i.groupId)?.settlements.find((x) => x.sync_id === i.id);
      if (!s) return { ok: false, error: "not_found" };
      s.loan_due_date = i.dueDate;
      return { ok: true, status: "applied" };
    },
  };
  const lector = {
    snapshot: async (_t: string, only?: string) => (caido ? { ok: false as const, error: "upstream" as const } : { ok: true as const, truncated: false, groups: grupos.filter((g) => !only || g.group_id === only) }),
  };
  const nube = await abrirBase({
    env: { GATEWAY_GROUPS: lector as unknown as Env["GATEWAY_GROUPS"], GATEWAY_GROUPS_WRITER: escritor as unknown as Env["GATEWAY_GROUPS_WRITER"] },
    sembrarMas: (s, ana) => {
      sb = s;
      dueno = ana;
      if (!o.sinColumnas) s.readerTables.add("split_settlements");
      s.seed("accounts", ana, [{ sync_id: SISTEMA, name: "Grupos", currency_code: "PEN", type: "General", is_archived: false, exclude_from_statistics: false, is_system_account: true, parent_account_id: null, icon_name: null, color_hex: null }]);
      const sub = (sync_id: string, name: string, category_ref: string) => ({ sync_id, name, category_ref, nature_raw_value: "esencial", is_visible: true, sort_order: 9, is_system: true, is_default_seed: true, icon_name: null });
      s.seed("subcategories", ana, [sub(ENVIADA, "Liquidación enviada", "bbbbbbbb-0000-4000-8000-000000000001"), sub(RECIBIDA, "Liquidación recibida", "bbbbbbbb-0000-4000-8000-000000000002")]);
      if (o.sin9_16) s.deniedColumns.set("inbox_drafts", new Set(["split_settlement_id", "approved_transaction_ref"]));
      o.sembrarMas?.(s, ana);
    },
  });
  grupos = nube.grupos;
  diego().settlements = (o.pagos ?? []).map((p) => ({ ...p }));
  reflejar();
  nube.forzar("web_person_payment_account", (a) => {
    if (o.sin9_16) return Response.json({ code: "PGRST202" }, { status: 404 });
    const marcas = nube.vivas("inbox_drafts").filter((d) => d.status_raw === "approved" && d.split_settlement_id === a.p_settlement_id.toUpperCase());
    if (marcas.length) return Response.json({ op: "upsert", noop: false, already: true });
    const campos = Object.fromEntries(Object.entries(plano(a.p_fields)).map(([k, v]) => [k, typeof v === "string" && /^-?\d+(\.\d+)?$/.test(v) ? Number(v) : v]));
    nube.tabla("tx_items").push({ ...registro(a.p_tx_id, "2027-01-15", 0, null), user_id: dueno.id, deleted: false, ...campos });
    nube.tabla("inbox_drafts").push({ ...a.p_cols, sync_id: a.p_mark_id, user_id: dueno.id, deleted: false, status_raw: "approved", source_type_raw: "groupSettlement", split_settlement_id: a.p_settlement_id.toUpperCase(), approved_transaction_ref: a.p_tx_id });
    return Response.json({ op: "upsert", noop: false, tx_id: a.p_tx_id });
  });
  return { ...nube, pagos: () => diego().settlements, rechazar: (r) => void (rechazo = r), sinGrupos: (x) => void (caido = x) };
}
