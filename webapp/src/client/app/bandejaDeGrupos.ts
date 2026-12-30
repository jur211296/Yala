/**
 * «Quitar de aquí» (YAL-832): saca de la Bandeja de este navegador un gasto de grupo cuyo grupo no te llega a la web. Sigue a
 * `InboxGroupDraftHiddenHereLogic` de la app: es una lista local de gastos, no cambia ninguna fila y tus otros aparatos siguen
 * viéndolo. Si el grupo llega, vuelve a salir solo. Si no se puede saber, el grupo cuenta como presente: ni se ofrece ni se oculta.
 *
 * La lista va por el gasto y no por el borrador, porque otro aparato crea borradores nuevos del mismo gasto.
 */
import type { Borrador } from "../../worker/lecturas/bandeja";
import { ApiError, getJson } from "./api";

const CLAVE = "yala.bandeja.quitados";
const MAXIMO = 300;
type Almacen = { getItem(k: string): string | null; setItem(k: string, v: string): void };
const almacen = () => (globalThis as unknown as { localStorage?: Almacen }).localStorage;

export function leerQuitados(): ReadonlySet<string> {
  try {
    const v: unknown = JSON.parse(almacen()?.getItem(CLAVE) ?? "[]");
    return new Set(Array.isArray(v) ? v.filter((x): x is string => typeof x === "string") : []);
  } catch {
    return new Set();
  }
}

/** Apunta el gasto. Si el navegador no deja guardar, vale para esta visita. */
export function quitarDeAqui(b: Pick<Borrador, "gasto">): void {
  if (!b.gasto) return;
  try {
    almacen()?.setItem(CLAVE, JSON.stringify([...new Set([...leerQuitados(), b.gasto])].slice(-MAXIMO)));
  } catch {
    /* lleno o bloqueado */
  }
}

/** Un gasto de grupo pendiente del que se sabe el gasto y el grupo. */
export function puedeFaltarSuGrupo(b: Borrador): boolean {
  return b.source_type_raw === "groupExpense" && !b.estado && !!b.gasto && !!b.split_group_zone_id;
}

/** De esos grupos, los que no te llegan a la web. Primero la lista; de los que no salen, uno a uno: la lista no trae a las personas. */
export async function gruposQueFaltan(ids: Iterable<string>): Promise<ReadonlySet<string>> {
  const pedidos = [...new Set(ids)];
  if (pedidos.length === 0) return new Set();
  try {
    const { grupos } = await getJson<{ grupos: { id: string }[] }>("/api/grupos");
    const estan = new Set(grupos.map((g) => g.id));
    const faltan = await Promise.all(
      pedidos
        .filter((id) => !estan.has(id))
        .map((id) =>
          getJson(`/api/grupos/detalle?id=${encodeURIComponent(id)}`).then(
            () => null,
            (e: unknown) => (e instanceof ApiError && e.status === 404 ? id : null),
          ),
        ),
    );
    return new Set(faltan.filter((id): id is string => id !== null));
  } catch {
    return new Set();
  }
}

/** `/api/bandeja` sin lo quitado de este navegador: la lista, el contador y el Panel cuentan lo mismo. */
export async function leerBandeja<T extends { pendientes: Borrador[]; total?: number }>(limite?: number): Promise<T> {
  const data = await getJson<T>(limite ? `/api/bandeja?limite=${limite}` : "/api/bandeja");
  const quitados = leerQuitados();
  const ocultables = data.pendientes.filter((b) => puedeFaltarSuGrupo(b) && quitados.has(b.gasto!));
  if (ocultables.length === 0) return data;
  const faltan = await gruposQueFaltan(ocultables.map((b) => b.split_group_zone_id!));
  const fuera = new Set(ocultables.filter((b) => faltan.has(b.split_group_zone_id!)).map((b) => b.sync_id));
  return { ...data, pendientes: data.pendientes.filter((b) => !fuera.has(b.sync_id)), ...(data.total === undefined ? {} : { total: data.total - fuera.size }) };
}
