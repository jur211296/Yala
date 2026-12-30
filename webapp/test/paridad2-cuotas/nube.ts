/**
 * La nube de prueba de YAL-855: la de YAL-851 (`../paridad2-pagos-metas/nube.ts`) con Diego, tres ventas en cuotas y las tres
 * funciones de web9_14, que aquí hacen lo justo para ver qué queda (las de verdad: `sql/correr.sh`). Hoy es el 15 de enero de 2027.
 */
import type { WebGroupRows } from "../../src/worker/groups";
import type { Env } from "../../src/worker/env";
import type { FakeSupabase, TestUser } from "../fakes";
import { plano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { abrir as abrirBase, AHORROS, BCP, borrador, CAT, lima, pago, registro, SUB, type Fila, type Nube } from "../paridad2-pagos-metas/nube";

export { AHORROS, BCP, CAT, lima, SUB, WISE, type Fila, type Nube } from "../paridad2-pagos-metas/nube";

export const YO = "11111111-0000-4000-8000-000000000001";
const DIEGO = "22222222-0000-4000-8000-000000000002";
export const ZONA = { diego: "SplitGroup-diego", rosa: "SplitGroup-rosa", cusco: "SplitGroup-cusco", viejo: "SplitGroup-viejo" };
const id = (n: number) => `99999999-0000-4000-8000-${String(100 + n).padStart(12, "0")}`;
export const VENTA = { iphone: id(1), bici: id(2), camara: id(3) };
export const COBRO = "dddddddd-0000-4000-8000-000000000101";
export const PENDIENTE = "77777777-0000-4000-8000-000000000101";

export const venta = (sync_id: string, name: string, total: number, cuotas: number, primera: string, over: object = {}): Fila =>
  pago(sync_id, name, total / cuotas, primera, {
    transaction_type: "income", subcategory_ref: SUB.sueldo, notify_on_due_date: false, sale_total: total, sale_installment_count: cuotas,
    sale_first_due_date: lima(primera), sale_counts_as: null, sale_person_zone_id: null, loan_annual_rate: null, loan_installment_count: null, loan_first_due_date: null,
    created_at: "2026-12-15T17:00:00.000Z", ...over,
  });

const miembro = (member_key: string, display_name: string): Fila => ({ member_key, user_id: member_key, display_name, role: "member", status: "active" });
const deDos = (group_id: string, name: string, otro: string, meta: Fila = {}): WebGroupRows => ({
  group_id, me: YO, group: { group_id, name, currency_code: "PEN", is_person: true, ...meta }, members: [miembro(YO, "Ana"), miembro(otro, name)], expenses: [], shares: [], settlements: [],
});

/** Diego te debe S/ 100 de una cena; Rosa, nada todavía; con «Viejo» lo suyo está archivado. */
export function grupos(): WebGroupRows[] {
  const diego = deDos(ZONA.diego, "Diego", DIEGO);
  diego.expenses = [{ sync_id: "cena", amount: "200.0000", currency_code: "PEN", paid_by_member_key: YO, is_settled: false, expense_description: "Cena", date: "2027-01-10T12:00:00Z" }];
  diego.shares = [YO, DIEGO].map((member_key) => ({ expense_id: "cena", member_key, amount: "100.0000" }));
  return [
    diego,
    deDos(ZONA.rosa, "Rosa", "33333333-0000-4000-8000-000000000003"),
    deDos(ZONA.viejo, "Viejo", "44444444-0000-4000-8000-000000000004", { is_archived: true }),
    { ...deDos(ZONA.cusco, "Cusco", DIEGO, { is_person: false }), members: [miembro(YO, "Ana"), miembro(DIEGO, "Diego")] },
  ];
}

/** El iPhone que compró Diego: S/ 1,800 en 6, con la primera cobrada. La bici empieza en marzo. La cámara va atrasada. */
function sembrarVentas(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("scheduled_payments", ana, [
    venta(VENTA.iphone, "iPhone 13", 1800, 6, "2026-12-20", { sale_person_zone_id: ZONA.diego, next_due_date: lima("2027-01-20"), last_paid_date: lima("2026-12-20"), end_date: lima("2027-05-20") }),
    venta(VENTA.bici, "Bicicleta", 1200, 4, "2027-03-01", { sale_counts_as: "repayment", end_date: lima("2027-06-01"), created_at: "2027-01-05T17:00:00.000Z" }),
    venta(VENTA.camara, "Cámara", 400, 4, "2026-12-28", { currency_code: "USD", account_ref: "aaaaaaaa-0000-4000-8000-000000000003", end_date: lima("2027-03-28"), created_at: "2027-01-06T17:00:00.000Z" }),
  ]);
  sb.seed("tx_items", ana, [registro(COBRO, "2026-12-20", 300, "iPhone 13", { category_ref: CAT.ingresos, subcategory_ref: SUB.sueldo, scheduled_payment_ref: VENTA.iphone })]);
  sb.seed("inbox_drafts", ana, [borrador(PENDIENTE, VENTA.iphone, "2027-01-20", "iPhone 13", 300, { subcategory_ref: SUB.sueldo })]);
}

const error = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });

export async function abrir(o: { sin9_14?: boolean; grupos?: WebGroupRows[]; env?: Partial<Env>; sembrarMas?: (sb: FakeSupabase, ana: TestUser) => void } = {}): Promise<Nube & { grupos: WebGroupRows[] }> {
  const filas = o.grupos ?? grupos();
  const lector = { snapshot: async (_t: string, only?: string) => ({ ok: true as const, truncated: false, groups: filas.filter((g) => !only || g.group_id === only) }) };
  const n = await abrirBase({
    env: { GATEWAY_GROUPS: lector as unknown as Env["GATEWAY_GROUPS"], ...o.env },
    sembrarMas: (sb, ana) => {
      sembrarVentas(sb, ana);
      o.sembrarMas?.(sb, ana);
    },
  });
  const user_id = n.ana.id;
  const poner = (t: string, x: string, campos: Fila) => {
    let r = n.fila(t, x);
    if (!r) n.tabla(t).push((r = { sync_id: x, user_id, deleted: false }));
    for (const [k, v] of Object.entries(campos)) r[k] = typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v;
  };
  const cobros = (x: string) => n.vivas("tx_items").filter((t) => t.scheduled_payment_ref === x);
  const cobrado = (x: string) => cobros(x).reduce((s, t) => s + Math.max(0, Number(t.amount)), 0);
  const cambio = (a: Fila) => Math.abs(cobrado(a.p_sync_id) - Number(a.p_collected)) > 0.001;
  const pendientes = (lista: Fila[]) => {
    for (const d of lista) {
      if (d.amount === null) n.fila("inbox_drafts", d.id).deleted = true;
      else n.fila("inbox_drafts", d.id).amount = Number(d.amount);
    }
  };
  const ok = (x: object = {}) => Response.json({ op: "upsert", noop: false, ...x });
  const falta = () => Response.json({ code: "PGRST202" }, { status: 404 });
  const con = (f: (a: Fila) => Response) => (o.sin9_14 ? falta : f);
  n.forzar("web_save_sale", con((a) => {
    if (cambio(a)) return error("yala_conflict");
    const creada = !n.fila("scheduled_payments", a.p_sync_id);
    poner("scheduled_payments", a.p_sync_id, plano(a.p_fields));
    pendientes(a.p_drafts);
    return ok({ created: creada });
  }));
  n.forzar("web_collect_sale", con((a) => {
    if (cambio(a)) return error("yala_conflict");
    poner("tx_items", a.p_tx_id, plano(a.p_tx_fields));
    poner("scheduled_payments", a.p_sync_id, plano(a.p_fields));
    pendientes(a.p_drafts);
    return ok();
  }));
  n.forzar("web_delete_sale", con((a) => {
    const suyos = cobros(a.p_sync_id);
    for (const t of suyos) Object.assign(t, a.p_with_collected ? { deleted: true } : { scheduled_payment_ref: null });
    n.fila("scheduled_payments", a.p_sync_id).deleted = true;
    for (const d of n.vivas("inbox_drafts")) if (d.source_scheduled_payment_ref === a.p_sync_id && d.status_raw === "pending") d.deleted = true;
    return Response.json({ op: "tombstone", noop: false, collected: suyos.length });
  }));
  return { ...n, grupos: filas };
}
