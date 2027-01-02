/**
 * La nube de prueba de YAL-929: la de YAL-851 (`../paridad2-pagos-metas/nube.ts`) con una cena de S/ 100, su devolución de 30 y un ingreso
 * de 25 en la Bandeja. `web_refund_contents` mira la unión; las demás funciones de web9_35 solo contestan que sí: lo que hacen de verdad está
 * en `sql/correr.sh`, que corre contra un Postgres lo que este mismo Worker manda.
 */
import { abrir as abrirBase, borrador, CAT, registro, SUB, type Fila, type Nube } from "../paridad2-pagos-metas/nube";
import { nube as nubeDeRegistros } from "../paridad2-registros/nube";

export { CAT, SUB, type Fila, type Nube } from "../paridad2-pagos-metas/nube";

const id = (n: number) => `dddddddd-0000-4000-8929-${String(n).padStart(12, "0")}`;
export const CENA = id(1);
export const DE_ANA = id(2);
export const HOTEL = id(3);
export const HUERFANA = id(4);
export const INGRESO = id(5);
export const DE_GRUPO = id(6);
export const TRASPASO = id(7);
export const NO_ESTA = id(99);
export const YAPE = "77777777-0000-4000-8929-000000000001";
export const SUB_REEMBOLSOS = "cccccccc-0000-4000-8929-000000000001";
export const BOLSA = "0F0F0F0F-0000-4000-8929-00000000000A";
export const HOY = "2027-01-15";

const casa = { category_ref: CAT.casa, subcategory_ref: SUB.servicios };
const FUNCIONES = ["web_link_refund", "web_unlink_refund", "web_approve_refund_draft", "web_delete_with_refunds", "web_refund_contents"];

export async function abrir(o: { sin9_35?: boolean; sinColumna?: boolean } = {}): Promise<Nube> {
  const union = (bolsa: string) => (o.sinColumna ? {} : { refund_bag_id: bolsa });
  const n = await abrirBase({
    sembrarMas: (sb, ana) => {
      sb.seed("subcategories", ana, [{ sync_id: SUB_REEMBOLSOS, name: "Reembolsos", category_ref: CAT.ingresos, nature_raw_value: "sin_clasificacion", is_visible: true, sort_order: 2, is_system: false, is_default_seed: true, icon_name: null }]);
      sb.seed("tx_items", ana, [
        registro(CENA, "2027-01-10", -100, "Cena con amigos", { ...casa, ...union(BOLSA) }),
        registro(DE_ANA, "2027-01-11", 30, "Ana", { ...casa, ...union(BOLSA) }),
        registro(HOTEL, "2027-01-08", -200, null, { category_ref: CAT.casa, subcategory_ref: SUB.viajes }),
        registro(HUERFANA, "2027-01-11", 15, "Luis", { ...casa, ...union("SIN-GASTO") }),
        registro(INGRESO, "2027-01-12", 25, "Beto", { category_ref: CAT.ingresos, subcategory_ref: SUB.sueldo }),
        registro(DE_GRUPO, "2027-01-12", -60, "Del grupo", { ...casa, split_expense_id: "G-9", split_group_zone_id: "SplitGroup-x" }),
        registro(TRASPASO, "2027-01-12", -50, "Traspaso", { balance_adjustment_type: "transfer", transfer_pair_id: "P-9" }),
      ]);
      sb.seed("inbox_drafts", ana, [borrador(YAPE, "", "2027-01-14", "YAPE Beto", 25, { source_type_raw: "emailAlert", source_scheduled_payment_ref: null, subcategory_ref: null })]);
    },
  });
  const registros = nubeDeRegistros(n.supabase);
  for (const fn of ["web_records_contents", "web_edit_records", "web_delete_records"]) n.forzar(fn, (args) => registros({ fn, args }));
  n.forzar("web_refund_contents", (a) => {
    const ids = a.p_ids as string[];
    const vivas = n.vivas("tx_items");
    const gastoDe = (t: Fila) => vivas.find((g) => g.refund_bag_id && g.refund_bag_id === t.refund_bag_id && g.amount < 0);
    const suyas = vivas.filter((t) => t.amount > 0 && gastoDe(t));
    return Response.json({
      loose: suyas.filter((t) => !ids.includes(t.sync_id) && ids.includes(gastoDe(t)!.sync_id)).length,
      follows: suyas.filter((t) => ids.includes(t.sync_id) && !ids.includes(gastoDe(t)!.sync_id)).map((t) => t.sync_id),
      home: "Reembolsos",
    });
  });
  n.forzar("web_delete_with_refunds", (a) => {
    const grupo = (a.p_ids as string[]).filter((x) => n.fila("tx_items", x)?.split_expense_id).length;
    const mias = (a.p_ids as string[]).filter((x) => n.fila("tx_items", x) && !n.fila("tx_items", x).split_expense_id).length;
    return Response.json({ op: "tombstone", noop: mias === 0, deleted: mias + (a.p_refunds && mias ? 1 : 0), group: grupo, refunds: a.p_refunds && mias ? 1 : 0 });
  });
  if (o.sin9_35) for (const fn of FUNCIONES) n.forzar(fn, () => Response.json({ code: "PGRST202", message: "no existe" }, { status: 404 }));
  return n;
}
