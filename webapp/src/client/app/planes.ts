/** Lo que Cuotas y Metas deciden al pintar, sin pantalla: los tramos de cada una y de quién habla la Gota. */
import type { Compra, Compras, Prestamo } from "../../worker/lecturas/cuotasCalculo";
import type { MetaLeida } from "../../worker/lecturas/metas";
import type { Venta } from "../../worker/lecturas/ventasCuotas";

// ─── Un tramo por cuota, de 0 (falta) a 1 (hecha) ──────────────────────────────────────────────────────────────

const hasta = (n: number, k: number) => Array.from({ length: n }, (_, i) => (i < k ? 1 : 0));

/** Hasta la cuota que toca, y las que ya se adelantaron, que son las últimas. */
export function tramosDeCompra(c: Pick<Compra, "estado" | "cuotas" | "calendario">): number[] {
  const van = c.estado.tipo === "terminada" ? c.cuotas : c.estado.tipo === "en_curso" ? c.estado.numero : 0;
  return hasta(c.cuotas, van).map((x, i) => (c.calendario[i]?.estado === "adelantada" ? 1 : x));
}

export const tramosDePrestamo = (p: Pick<Prestamo, "estado" | "cuotas" | "pagadas">): number[] => hasta(p.cuotas, p.estado === "terminado" ? p.cuotas : p.pagadas);

/** Una cuota cobrada a medias llena su parte. */
export const tramosDeVenta = (v: Pick<Venta, "calendario">): number[] => v.calendario.map((c) => (c.estado === "cobrada" ? 1 : c.monto > 0 ? c.cobrado / c.monto : 0));

// ─── De quién habla la Gota ────────────────────────────────────────────────────────────────────────────────────

/** La compra en curso que termina antes: desde el mes siguiente, su cuota queda libre. */
export function laQueTerminaAntes(compras: Pick<Compras, "grupos"> | null): Compra | null {
  const enCurso = (compras?.grupos ?? []).flatMap((g) => g.compras).filter((c) => c.estado.tipo === "en_curso");
  return enCurso.reduce<Compra | null>((a, c) => (!a || c.termina < a.termina ? c : a), null);
}

export const avance = (m: Pick<MetaLeida, "actual" | "objetivo">): number => (m.objetivo > 0 ? m.actual / m.objetivo : 0);

/** Desde aquí la Gota lo celebra. */
const CASI = 0.8;

/** La más adelantada de las que ya casi llegan. */
export function laQueCasiLlega(metas: readonly MetaLeida[]): MetaLeida | null {
  return metas.filter((m) => !m.cumplida && m.actual < m.objetivo && avance(m) >= CASI).reduce<MetaLeida | null>((a, m) => (!a || avance(m) > avance(a) ? m : a), null);
}
