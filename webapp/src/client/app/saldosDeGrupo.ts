/** Lo que un grupo decide al pintar sus saldos, sin pantalla: en qué orden van las deudas, qué dice la Gota y los totales. */
import type { Dinero, GrupoDetalle } from "./api";

export type Deuda = GrupoDetalle["deudas"][number];

/** Las deudas sumadas por divisa. */
export function totales(deudas: readonly Pick<Deuda, "importe" | "divisa">[]): Dinero[] {
  const m = new Map<string, number>();
  for (const d of deudas) m.set(d.divisa, (m.get(d.divisa) ?? 0) + d.importe);
  return [...m].map(([divisa, importe]) => ({ divisa, importe: Math.round(importe * 100) / 100 }));
}

const mayor = (a: Deuda, b: Deuda) => b.importe - a.importe;

/** Primero lo que debes, después lo que te deben (de más a menos) y al final lo de los demás entre ellos. */
export function repartirDeudas(deudas: readonly Deuda[]): { debo: Deuda[]; meDeben: Deuda[]; otros: Deuda[] } {
  return {
    debo: deudas.filter((d) => d.deTi).sort(mayor),
    meDeben: deudas.filter((d) => d.aTi).sort(mayor),
    otros: deudas.filter((d) => !d.deTi && !d.aTi).sort(mayor),
  };
}

/** Cómo quedan dos personas tras pagar `importe` de una deuda (`SettlementSaldar23Logic.amountOutcome`), en céntimos. */
export type TrasElPago = { caso: "aMano" } | { caso: "queda" | "deMas"; importe: number };

export function trasElPago(debe: number, importe: number): TrasElPago {
  const falta = Math.round(debe * 100) - Math.round(importe * 100);
  if (falta === 0) return { caso: "aMano" };
  return { caso: falta > 0 ? "queda" : "deMas", importe: Math.abs(falta) / 100 };
}

/**
 * Si «Saldar» va en una deuda: solo si las dos personas siguen en el grupo, como en la ficha de persona. El servidor no
 * apunta pagos de quien salió (GRU-27).
 */
export function saldable(d: Pick<Deuda, "deClave" | "aClave">, miembros: readonly { clave: string }[]): boolean {
  return [d.deClave, d.aClave].every((k) => miembros.some((m) => m.clave === k));
}

/** De qué habla la Gota. `faltan`: los pagos que te dejan a mano, o los de los demás si ya lo estás. */
export type FraseDeSaldos =
  | { caso: "claras" }
  | { caso: "aMano"; faltan: number }
  | { caso: "teDeben"; quienes: string[]; total: Dinero; faltan: number }
  | { caso: "leDebes"; quien: string; total: Dinero }
  | { caso: "varias"; teDeben: Dinero[]; debes: Dinero[]; faltan: number };

/** Con nombres si caben en una frase: hasta dos personas que te deben, o una a la que le debes, en una sola divisa. */
export function fraseDeSaldos(deudas: readonly Deuda[]): FraseDeSaldos {
  if (deudas.length === 0) return { caso: "claras" };
  const { debo, meDeben } = repartirDeudas(deudas);
  const faltan = debo.length + meDeben.length;
  if (faltan === 0) return { caso: "aMano", faltan: deudas.length };
  const teDeben = totales(meDeben);
  const debes = totales(debo);
  if (debo.length === 0 && teDeben.length === 1 && meDeben.length <= 2) return { caso: "teDeben", quienes: meDeben.map((d) => d.de), total: teDeben[0]!, faltan };
  if (meDeben.length === 0 && debo.length === 1) return { caso: "leDebes", quien: debo[0]!.a, total: debes[0]! };
  return { caso: "varias", teDeben, debes, faltan };
}

/**
 * El tono de un miembro: la suma de los bytes de su cuenta, como el `tono` que manda el servidor en Personas (`tonoDe` de
 * `worker/groups.ts` y la clave de `worker/lecturas/personas.ts`): `ck:` para una clave de iCloud y `u:` para una de Yala.
 */
export function tonoDe(clave: string): number {
  const cuenta = `cuenta:${/^_[0-9a-f]{32}$/.test(clave) ? "ck" : "u"}:${clave}`;
  return new TextEncoder().encode(cuenta).reduce((n, b) => (n + b) & 0xffff, 0);
}
