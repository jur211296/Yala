/**
 * La nube de prueba de YAL-916: la de YAL-851 (`../paridad2-pagos-metas/nube.ts`) con una Visa que cierra el 10 y se paga el 5, y
 * `web_split_initial_balance`, que aquí hace lo justo para ver qué queda (la de verdad: `sql/correr.sh`).
 */
import { plano } from "../lote-web-conciliador-cuentas-grupos/montaje";
import { abrir as abrirBase, registro, type Fila, type Nube } from "../paridad2-pagos-metas/nube";

export { CAT, registro, SUB, type Fila, type Nube } from "../paridad2-pagos-metas/nube";

export const VISA = "aaaaaaaa-0000-4000-8000-000000000011";
export const SIN_FECHAS = "aaaaaaaa-0000-4000-8000-000000000012";
export const ARCHIVADA = "aaaaaaaa-0000-4000-8000-000000000013";
const TARJETA = "Tarjeta de crédito";

/** Un gasto de la Visa creado al mediodía de ese día. */
export const gasto = (sync_id: string, dia: string, monto: number, nota: string, over: object = {}): Fila => registro(sync_id, dia, -monto, nota, { account_ref: VISA, ...over });
export const saldoInicial = (sync_id: string, dia: string, monto: number, over: object = {}): Fila => gasto(sync_id, dia, monto, "Saldo inicial", { balance_adjustment_type: "initial_balance", ...over });

const num = (v: unknown) => Math.round(Number(v) * 100);
export const conflicto = () => Response.json({ code: "P0001", message: "yala_conflict" }, { status: 400 });

const Reloj = Date;
/** La sesión caduca con el reloj del sistema: aquí es siempre `ms`, también en `sql/llamadas.ts`, que corre sin vitest. */
function parar(ms: number): void {
  globalThis.Date = class extends Reloj {
    constructor(...a: unknown[]) {
      super(...((a.length ? a : [ms]) as [number]));
    }
    static override now = () => ms;
  } as DateConstructor;
}

export async function abrir(hoy: string, filas: Fila[] = [], o: { sin9_34?: boolean } = {}): Promise<Nube> {
  const ahoraMs = Date.parse(`${hoy}T17:00:00.000Z`);
  parar(ahoraMs);
  const n = await abrirBase({
    ahoraMs,
    sembrarMas: (sb, ana) => {
      const cuenta = (sync_id: string, name: string, over: object = {}) => ({ sync_id, name, currency_code: "PEN", type: TARJETA, is_archived: false, exclude_from_statistics: false, is_system_account: false, parent_account_id: null, credit_card_statement_day: null, credit_card_payment_day: null, ...over });
      sb.seed("accounts", ana, [cuenta(VISA, "Visa", { credit_card_statement_day: 10, credit_card_payment_day: 5 }), cuenta(SIN_FECHAS, "Amex"), cuenta(ARCHIVADA, "Vieja", { is_archived: true })]);
      sb.seed("tx_items", ana, filas);
    },
  });
  n.forzar("web_split_initial_balance", (a) => {
    if (o.sin9_34) return Response.json({ code: "PGRST202" }, { status: 404 });
    const suyas = () => n.vivas("tx_items").filter((t) => t.account_ref === a.p_account_id && (t.balance_adjustment_type === "initial_balance" || (t.balance_adjustment_type === "adjustment" && t.installment_count !== null)));
    const suma = () => suyas().reduce((s, t) => s + num(t.amount), 0);
    if (suma() !== num(a.p_before)) return conflicto();
    for (const r of a.p_rows as Fila[]) {
      let f = n.fila("tx_items", r.id);
      if (r.op === "delete") {
        f.deleted = true;
        continue;
      }
      if (!f) n.tabla("tx_items").push((f = registro(r.id, "2027-01-01", 0, null, { user_id: n.ana.id, deleted: false, balance_adjustment_type: r.kind === "initial" ? "initial_balance" : "adjustment" })));
      if (r.op === "promote") f.balance_adjustment_type = "initial_balance";
      for (const [k, v] of Object.entries(plano(r.fields))) f[k] = typeof v === "string" && /^-?\d+\.\d+$/.test(v) ? Number(v) : v;
    }
    if (suma() !== num(a.p_after)) return conflicto();
    return Response.json({ op: "upsert", noop: false });
  });
  return n;
}
