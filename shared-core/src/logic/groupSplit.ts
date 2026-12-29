/**
 * Reparto igual de un gasto de grupo, como la app (`GroupSplitCalculator.equalSplit`,
 * `Yala/App/Logic/Calculators/GroupSplitCalculator.swift`). Lo usa Yala web al añadir un gasto (lote 3).
 *
 * La regla, línea a línea: la parte base es `floor(total * 100 / n) / 100`; los céntimos que sobran van de uno en uno a
 * los primeros participantes (en el orden de la lista), así que las partes suman el total exacto. Con un solo
 * participante, el total redondeado. Sin total positivo o sin participantes, `null`.
 *
 * El orden de la lista es el de la app, `ordenDeReparto`, y lo ponen tanto la página como el gateway: con otro («tú
 * primero»), el céntimo caía en otra persona que en el iPhone (GRU-01).
 *
 * Paridad: `mcp/test/groups-parity.test.ts` contra el golden que escribe la app (`WebGroupsParityGoldenTests`).
 */
import { round2 } from "./groupBalances";

/** Lo que hace falta de un miembro para ordenarlo. */
export interface MiembroDeReparto {
  clave: string;
  nombre: string;
  estado: string;
}

/** `GroupService.statusSortOrder`. Un estado que no se conoce va al final. */
const ORDEN_DE_ESTADO: Readonly<Record<string, number>> = { active: 0, pendingApproval: 1, left: 2, removed: 3, rejected: 4 };
/** Como `localizedCaseInsensitiveCompare`: sin mayúsculas, con tildes. El idioma es fijo para que página y gateway coincidan. */
const porNombre = new Intl.Collator("es", { sensitivity: "accent" });

/** Las claves en el orden en que la app reparte (`GroupService.fetchMembers`): quienes siguen, por nombre; luego los demás. */
export function ordenDeReparto(miembros: readonly MiembroDeReparto[]): string[] {
  const estado = (m: MiembroDeReparto) => ORDEN_DE_ESTADO[m.estado] ?? 5;
  return [...miembros]
    .sort((a, b) => estado(a) - estado(b) || porNombre.compare(a.nombre, b.nombre) || (a.clave < b.clave ? -1 : a.clave > b.clave ? 1 : 0))
    .map((m) => m.clave);
}

/** `claves` en el orden de `orden`. Las que no estén en él van al final, como llegaron. */
export function enOrden(claves: readonly string[], orden: readonly string[]): string[] {
  const puesto = new Map(orden.map((k, i) => [k, i] as const));
  return [...claves].sort((a, b) => (puesto.get(a) ?? orden.length) - (puesto.get(b) ?? orden.length));
}

export function equalSplit(total: number, participants: readonly string[]): { member: string; amount: number }[] | null {
  if (!(total > 0) || participants.length === 0) return null;
  if (participants.length === 1) return [{ member: participants[0]!, amount: round2(total) }];
  const count = participants.length;
  const base = Math.floor((total * 100) / count) / 100;
  let remainder = round2(total - base * count);
  return participants.map((member) => {
    let amount = base;
    if (remainder >= 0.005) {
      amount += 0.01;
      remainder -= 0.01;
    }
    return { member, amount: round2(amount) };
  });
}
