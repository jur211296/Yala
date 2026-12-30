/**
 * Elegir varios registros (YAL-849), sin pantalla: qué se marca, qué dice la pregunta antes de borrar y qué se puede cambiar de
 * una vez. Port de `RecordsViewModel` (selección), `RecordBulkActionLogic.deleteDialog` y `BulkEditLogic` de la app.
 */
import type { Criterio, Elegible } from "../../../worker/lecturas/registros";
import { locale } from "../../i18n";
import { tApuntar } from "../../i18n/areas/apuntar";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { motivoDeEscritura, type CambiosDeVarios, type LoElegido, type MotivoDeBloqueo, type Movimiento } from "../api";
import { money } from "../format";

/** Marca `ids`; si ya estaban todos, los quita («Seleccionar día», «Seleccionar los N»). */
export function alternar(marcados: ReadonlySet<string>, ids: readonly string[]): Set<string> {
  const n = new Set(marcados);
  const todos = ids.length > 0 && ids.every((id) => n.has(id));
  for (const id of ids) {
    if (todos) n.delete(id);
    else n.add(id);
  }
  return n;
}

export interface Borrado {
  /** Los que se borran, con la otra pata de cada transferencia. */
  ids: string[];
  /** Cuántos de los elegidos se borran y cuántos se quedan por venir de un grupo. */
  borrables: number;
  de_grupo: number;
  /** De qué día a qué día y por cuánto, sin signo. `null` con uno solo: la pregunta ya lo nombra. */
  resumen: { desde: string; hasta: string; total: number; divisa: string; aprox: boolean } | null;
}

/** Qué se va a borrar de lo elegido. Una transferencia es un movimiento con dos patas: en la cifra cuenta una vez. */
export function queSeBorra(elegidos: readonly Elegible[], todos: readonly Elegible[], preferida: string): Borrado {
  const borrables = elegidos.filter((r) => !r.de_grupo);
  const pares = new Set(borrables.map((r) => r.par).filter((p) => p !== null));
  const ids = new Set([...borrables, ...todos.filter((r) => r.par !== null && pares.has(r.par))].map((r) => r.id));
  const vistos = new Set<string>();
  const unaVez = borrables.filter((r) => r.par === null || (!vistos.has(r.par) && vistos.add(r.par)));
  const dias = borrables.map((r) => r.dia).filter((d): d is string => d !== null).sort();
  const divisas = new Set(borrables.map((r) => r.divisa));
  const una = divisas.size === 1;
  return {
    ids: [...ids],
    borrables: borrables.length,
    de_grupo: elegidos.length - borrables.length,
    resumen:
      borrables.length > 1 && dias.length > 0
        ? {
            desde: dias[0]!,
            hasta: dias[dias.length - 1]!,
            total: unaVez.reduce((s, r) => s + Math.abs(una ? r.importe : (r.en_preferida ?? 0)), 0),
            divisa: una ? borrables[0]!.divisa : preferida,
            aprox: !una,
          }
        : null,
  };
}

/** La moneda en que se escribe el monto de todos: la de la cuenta nueva o la que comparten. `null`: no se ofrece. */
export function monedaDelMonto(e: LoElegido, divisaNueva: string | null): string | null {
  return divisaNueva ?? (e.divisas.length === 1 ? e.divisas[0]! : null);
}

/** Por qué no se puede aplicar lo pendiente, o `null`: en el orden de la app (`bulkEditBlocker`). */
export function porQueNo(e: LoElegido, c: CambiosDeVarios, divisaNueva: string | null): MotivoDeBloqueo | null {
  if (c.subcategoria && e.bloqueos.subcategoria) return e.bloqueos.subcategoria;
  if (c.cuenta) {
    if (e.bloqueos.cuenta) return e.bloqueos.cuenta;
    if (e.divisas_de_grupo.some((d) => d !== divisaNueva)) return "grupo";
  }
  if ((c.poner?.length || c.quitar?.length) && e.bloqueos.etiquetas) return e.bloqueos.etiquetas;
  if (c.nota !== undefined && e.bloqueos.nota) return e.bloqueos.nota;
  return c.monto !== undefined ? e.bloqueos.monto : null;
}

/** Los cambios que de verdad hay: sin listas vacías. */
export function pendientes(c: CambiosDeVarios): CambiosDeVarios | null {
  const o: CambiosDeVarios = {
    ...(c.cuenta ? { cuenta: c.cuenta } : {}),
    ...(c.subcategoria ? { subcategoria: c.subcategoria } : {}),
    ...(c.poner?.length ? { poner: c.poner } : {}),
    ...(c.quitar?.length ? { quitar: c.quitar } : {}),
    ...(c.nota !== undefined ? { nota: c.nota } : {}),
    ...(c.monto !== undefined ? { monto: c.monto } : {}),
  };
  return Object.keys(o).length > 0 ? o : null;
}

const dia = (d: string) => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }).format(new Date(`${d}T00:00:00Z`));

/** «Del 8 nov 2024 al 7 nov 2026 · S/ 477,091 en total. Tendrás unos segundos para deshacerlo.» */
export function mensajeDeBorrado(b: Borrado): { cifra: string | null; resto: string } {
  if (b.borrables === 0) return { cifra: null, resto: tv.borrarEnElGrupo };
  const r = b.resumen;
  return {
    // Aparte, para que el ojo la tape.
    cifra: r ? `${r.desde === r.hasta ? tv.elDia(dia(r.desde)) : tv.delAl(dia(r.desde), dia(r.hasta))} · ${tv.enTotal(`${r.aprox ? "≈ " : ""}${money(r.total, r.divisa)}`)}.` : null,
    resto: [b.de_grupo > 0 ? tv.deUnGrupo(b.de_grupo) : null, tv.tendrasUnosSegundos].filter(Boolean).join(" "),
  };
}

/** Una por día en el orden de la lista: los ids que marca «Seleccionar día», también los que aún no se cargaron. */
export function porDia(registros: readonly Elegible[]): Map<string, string[]> {
  const out = new Map<string, string[]>();
  for (const r of registros) out.set(r.dia ?? "", [...(out.get(r.dia ?? "") ?? []), r.id]);
  return out;
}

/** El texto de por qué no se guardó: un bloqueo de los elegidos o un fallo de la nube. */
export function textoDeFalloEnLote(err: unknown): string {
  const motivo = motivoDeEscritura(err).replace(/^campo:/, "");
  if (motivo === "tasa") return tv.faltanTasas;
  return (tv.bloqueos as Record<string, string>)[motivo] ?? (tApuntar.noGuardado as Record<string, string>)[motivo] ?? tApuntar.noGuardado.otro;
}

// ─── Los repetidos ─────────────────────────────────────────────────────────────────────────────────────────────

export const rutaDeRepetidos = (query: string, por: readonly Criterio[]): string => {
  const q = new URLSearchParams(query);
  q.set("por", por.join(","));
  return `/api/registros/repetidos?${q}`;
};

/** La fecha de cada fila solo si el grupo junta días distintos: sin ella no se sabe si de verdad son el mismo. */
export function fechaEnLaFila(g: readonly Movimiento[], por: readonly Criterio[]): boolean {
  return !por.includes("fecha") && new Set(g.map((m) => m.fecha)).size > 1;
}
