/**
 * Lo que el Flujo de caja enseña debajo de los gastos del mes sin sumarlo (EST-69): lo que va a tus metas (`MetasEnFlujo`) y el pago
 * de cada tarjeta cuya fecha de pago cae en ese mes (`CreditCardStatementSummary.payments`). Las cifras son las de Metas y las de la
 * página de la tarjeta.
 */
import { NOT_DELETED } from "../../../../shared-core/src/data";
import { marksApproximate } from "../../../../shared-core/src/logic/approx";
import type { Day } from "../../../../shared-core/src/logic/dates";
import { convertOn, utcDateKey } from "../../../../shared-core/src/logic/fx";
import type { Lookup } from "../../../../shared-core/src/logic/lookup";
import { round2 } from "../../../../shared-core/src/logic/types";
import type { ToolContext } from "../../../../shared-core/src/toolCore";
import { agrupar, detalleDeCuenta } from "./cuentas";
import type { Importe, Leido } from "./flujo";
import { metas, type MetaLeida } from "./metas";

export interface MetasDelMes {
  /** Lo que apartan las metas, en la divisa del plan. */
  para: number;
  aproximado: boolean;
  /** Lo que queda del mes menos lo apartado. */
  despues: number;
  despues_aproximado: boolean;
  /** Los nombres de las que se cumplen ese mes. */
  llegan: string[];
}

export interface TarjetaDelMes {
  id: string;
  nombre: string;
  fecha: Day;
  /** Lo que falta pagar del corte, por divisa. */
  importes: Importe[];
}

type MetaDelMes = Pick<MetaLeida, "nombre" | "divisa" | "cumplida" | "llegas" | "aparta">;

/** `null` si no hay metas activas o ese mes no aparta nada ni llega ninguna. Una cumplida deja de apartar. */
export function metasDeUnMes(mes: string, queda: number, lista: readonly MetaDelMes[], divisa: string, convertir: (v: number, de: string) => { valor: number; exacta: boolean }): MetasDelMes | null {
  const activas = lista.filter((m) => !m.cumplida);
  let para = 0;
  let dudoso = 0;
  for (const m of activas) {
    const aparta = m.aparta?.[mes] ?? 0;
    if (aparta <= 0) continue;
    const c = m.divisa === divisa ? { valor: aparta, exacta: true } : convertir(aparta, m.divisa);
    para += c.valor;
    if (!c.exacta) dudoso += Math.abs(c.valor);
  }
  const llegan = activas.filter((m) => m.llegas === mes).map((m) => m.nombre);
  if (para <= 0.004 && !llegan.length) return null;
  const despues = queda - para;
  return { para: round2(para), aproximado: marksApproximate(dudoso, para), despues: round2(despues), despues_aproximado: marksApproximate(dudoso, despues), llegan };
}

export async function metasDelFlujo(ctx: ToolContext, l: Leido, meses: readonly { mes: Day; queda: number }[]): Promise<(MetasDelMes | null)[]> {
  const claves = meses.map((m) => m.mes.slice(0, 7));
  const { metas: lista } = await metas(ctx, claves);
  const hoy = utcDateKey(l.ahora)!;
  const convertir = (v: number, de: string) => {
    const c = convertOn(v, de, l.divisa, hoy, l.rates);
    return { valor: c?.value ?? 0, exacta: c?.quality === "exact" };
  };
  return meses.map((m, i) => metasDeUnMes(claves[i]!, m.queda, lista, l.divisa, convertir));
}

export async function tarjetasDelFlujo(ctx: ToolContext, lookup: Lookup): Promise<TarjetaDelMes[]> {
  const conPago = await ctx.reader.all<{ sync_id: string }>("accounts", [["select", "sync_id"], NOT_DELETED, ["credit_card_payment_day", "not.is.null"], ["order", "sync_id.asc"]]);
  const suyas = new Set(conPago.rows.map((r) => r.sync_id));
  const tarjetas = agrupar([...lookup.accounts.values()]).filter(({ cuenta }) => suyas.has(cuenta.sync_id) && cuenta.is_archived !== true);
  const leidas = await Promise.all(tarjetas.map(({ cuenta }) => detalleDeCuenta(ctx, new URLSearchParams({ id: cuenta.sync_id }))));
  return leidas.flatMap(({ cuenta, tarjeta }): TarjetaDelMes[] => {
    if (!cuenta || tarjeta?.tipo !== "estado") return [];
    const importes = tarjeta.lineas.filter((x) => x.facturado > 0).map((x) => ({ importe: x.facturado, divisa: x.divisa }));
    return importes.length ? [{ id: cuenta.id, nombre: cuenta.nombre, fecha: tarjeta.ciclo.pago, importes }] : [];
  });
}
