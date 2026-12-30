/**
 * La nube de prueba de YAL-856: la de YAL-855 (`../paridad2-cuotas/nube.ts`) con cuatro préstamos del banco y las dos funciones de
 * web9_17, que aquí hacen lo justo para ver qué queda (las de verdad: `sql/correr.sh`). Hoy es el 15 de enero de 2027.
 */
import type { Env } from "../../src/worker/env";
import type { FakeSupabase, TestUser } from "../fakes";
import { plano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { abrir as abrirBase, lima, SUB, WISE, type Fila, type Nube } from "../paridad2-cuotas/nube";
import { borrador, pago, registro } from "../paridad2-pagos-metas/nube";

export { AHORROS, BCP, CAT, lima, SUB, VENTA, WISE, type Fila, type Nube } from "../paridad2-cuotas/nube";

const id = (p: string, n: number) => `${p.repeat(8)}-0000-4000-8000-${String(200 + n).padStart(12, "0")}`;
export const PRESTAMO = { bcp: id("9", 1), laptop: id("9", 2), viejo: id("9", 3), dolares: id("9", 4) };
export const CUOTA_PAGADA = id("d", 1);
/** El de enero sigue esperando en la Bandeja; el de febrero, de una cuota que ya no se pagará si se termina. */
export const PENDIENTE = { enero: id("7", 1), febrero: id("7", 2) };

export const prestamo = (sync_id: string, name: string, monto: number, tea: number | null, cuotas: number, cuota: number, primera: string, proxima: string, fin: string, over: object = {}): Fila =>
  pago(sync_id, name, cuota, proxima, {
    subcategory_ref: SUB.servicios, day_of_month: Number(primera.slice(8)), end_date: lima(fin), notify_days_before: 3,
    loan_principal: monto, loan_annual_rate: tea, loan_installment_count: cuotas, loan_first_due_date: lima(primera), ...over,
  });

/**
 * El del BCP: S/ 9,300 sin intereses en 24, con 8 pagadas: toca la 9 y debes S/ 6,200, como el ejemplo de PAGO-68. El de la
 * laptop tiene intereses y la cuota del banco. «Viejo» ya se terminó. El de dólares no se ha empezado a pagar.
 */
function sembrarPrestamos(sb: FakeSupabase, ana: TestUser): void {
  sb.seed("scheduled_payments", ana, [
    prestamo(PRESTAMO.bcp, "Préstamo BCP", 9300, null, 24, 387.5, "2026-05-20", "2027-01-20", "2028-04-20", { last_paid_date: lima("2026-12-20") }),
    prestamo(PRESTAMO.laptop, "Laptop", 5000, 0.35, 12, 500, "2026-11-10", "2027-01-10", "2027-10-10", { last_paid_date: lima("2026-12-10") }),
    prestamo(PRESTAMO.viejo, "Préstamo viejo", 1000, null, 5, 200, "2026-08-05", "2027-01-05", "2026-12-05", { is_active: false, last_paid_date: lima("2026-12-05") }),
    prestamo(PRESTAMO.dolares, "Maestría", 1200, 0.1, 6, 205.62, "2027-02-01", "2027-02-01", "2027-07-01", { currency_code: "USD", account_ref: WISE }),
  ]);
  sb.seed("tx_items", ana, [registro(CUOTA_PAGADA, "2026-12-20", -387.5, "Préstamo BCP", { subcategory_ref: SUB.servicios, scheduled_payment_ref: PRESTAMO.bcp })]);
  sb.seed("inbox_drafts", ana, [
    borrador(PENDIENTE.enero, PRESTAMO.laptop, "2027-01-10", "Laptop", -500),
    borrador(PENDIENTE.febrero, PRESTAMO.bcp, "2027-01-20", "Préstamo BCP", -387.5),
  ]);
}

const error = (message: string) => Response.json({ code: "P0001", message }, { status: 400 });

export async function abrir(o: { sin9_17?: boolean; sinPrestamos?: boolean; env?: Partial<Env>; sembrarMas?: (sb: FakeSupabase, ana: TestUser) => void } = {}): Promise<Nube> {
  const n = await abrirBase({
    env: o.env,
    sembrarMas: (sb, ana) => {
      if (!o.sinPrestamos) sembrarPrestamos(sb, ana);
      o.sembrarMas?.(sb, ana);
    },
  });
  const user_id = n.ana.id;
  const poner = (t: string, x: string, campos: Fila) => {
    let r = n.fila(t, x);
    if (!r) n.tabla(t).push((r = { sync_id: x, user_id, deleted: false }));
    for (const [k, v] of Object.entries(campos)) r[k] = typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v;
  };
  const ok = (x: object = {}) => Response.json({ op: "upsert", noop: false, ...x });
  const falta = () => Response.json({ code: "PGRST202" }, { status: 404 });
  const con = (f: (a: Fila) => Response) => (o.sin9_17 ? falta : f);
  /** ¿La próxima fecha es la que leyó la web? */
  const movido = (p: Fila | undefined, visto: string | null) => (p ? Date.parse(p.next_due_date) : null) !== (visto ? Date.parse(visto) : null);
  n.forzar("web_save_loan", con((a) => {
    const previo = n.fila("scheduled_payments", a.p_sync_id);
    if (movido(previo, a.p_next_due)) return error("yala_conflict");
    poner("scheduled_payments", a.p_sync_id, plano(a.p_fields));
    if (a.p_tx_id) poner("tx_items", a.p_tx_id, plano(a.p_tx_fields));
    return ok({ created: !previo });
  }));
  n.forzar("web_finish_loan", con((a) => {
    if (movido(n.fila("scheduled_payments", a.p_sync_id), a.p_next_due)) return error("yala_conflict");
    poner("tx_items", a.p_tx_id, plano(a.p_tx_fields));
    poner("scheduled_payments", a.p_sync_id, plano(a.p_fields));
    for (const d of a.p_drafts) n.fila("inbox_drafts", d).deleted = true;
    return ok();
  }));
  n.forzar("web_delete_scheduled_payment", (a) => {
    n.fila("scheduled_payments", a.p_sync_id).deleted = true;
    return Response.json({ op: "tombstone", noop: false });
  });
  n.forzar("web_delete_draft", (a) => {
    n.fila("inbox_drafts", a.p_sync_id).deleted = true;
    return Response.json({ op: "tombstone", noop: false });
  });
  return n;
}
