/** Lo que «Exportar» decide sin pintar nada (YAL-865): qué se pide, qué dice la línea de abajo y el archivo de los grupos. */
import type { CuantosSaldran } from "../../../worker/lecturas/registros";
import { locale } from "../../i18n";
import { tExportar as tx } from "../../i18n/areas/exportar";
import type { GrupoDetalle } from "../api";

/** Lo que se pide a la nube para el archivo: `periodo`, y los filtros si se aplican. */
export function consultaDelArchivo(periodo: string, filtros: Record<string, string> | null): URLSearchParams {
  return new URLSearchParams({ periodo, ...(filtros ?? {}), exportar: "1" });
}

const fecha = (dia: string) => new Intl.DateTimeFormat(locale(), { dateStyle: "medium", timeZone: "UTC" }).format(new Date(`${dia}T00:00:00Z`));

/** «Saldrán 21 registros · del 1 dic 2026 a hoy» (`countLineView`). */
export function lineaDeCuantos(c: Pick<CuantosSaldran, "registros" | "desde" | "hasta"> & { hoy: string }): string {
  if (c.registros === 0 || !c.desde || !c.hasta) return tx.ninguno;
  return `${tx.saldran(c.registros)} · ${c.hasta === c.hoy ? tx.aHoy(fecha(c.desde)) : tx.delAl(fecha(c.desde), fecha(c.hasta))}`;
}

/**
 * El archivo aparte de «Incluir mis grupos» (`GroupsExportBuilder`): los grupos sin archivar por nombre, uno detrás de otro bajo
 * una sola cabecera; en cada uno, los gastos y los pagos del más antiguo al más reciente y mi balance. `csvDelGrupo` es el de
 * Estadísticas de un grupo (`GrupoEstadisticas.tsx`). `null` sin grupos.
 */
export function csvDeMisGrupos(grupos: readonly GrupoDetalle[], csvDelGrupo: (g: GrupoDetalle) => string): string | null {
  const vivos = grupos.filter((g) => !g.archivado).sort((a, b) => a.nombre.localeCompare(b.nombre));
  if (vivos.length === 0) return null;
  const partes = vivos.map((g) => csvDelGrupo({ ...g, gastos: [...g.gastos].reverse(), pagos: [...g.pagos].reverse() }));
  const corte = partes[0]!.indexOf("\n");
  const cabecera = corte < 0 ? partes[0]! : partes[0]!.slice(0, corte);
  return `\uFEFF${[cabecera, ...partes.map((p) => p.slice(cabecera.length + 1)).filter(Boolean)].join("\n")}`;
}
