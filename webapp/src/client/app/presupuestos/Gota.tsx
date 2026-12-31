/**
 * La mascota avisa de un presupuesto cerca del límite (desde el 90 %) o pasado, una vez por período (`MascotaPresupuestoAviso` de la
 * app): «Ajustar» abre el formulario y «Dejar así» la calla hasta el período siguiente, en este navegador. Si iba cerca y luego se
 * pasa, avisa otra vez. En la lista sale una sola: primero los pasados, el que más se pasó.
 */
import { useSyncExternalStore } from "react";
import { localeNumeros } from "../../i18n";
import { tPresupuestos as tb } from "../../i18n/areas/presupuestos";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import type { TipoDePeriodo } from "../../../worker/lecturas/presupuestos";
import { money, named } from "../format";
import { GotaDice } from "../mascota/GotaDice";

/** Desde qué porcentaje está «cerca» (`MascotaPresupuestosLogic`). */
export const CERCA = 90;

export interface ConAviso {
  id: string;
  nombre: string;
  divisa: string;
  limite: number;
  porcentaje: number | null;
  restante: number;
  activo: boolean;
  tipo: TipoDePeriodo;
  periodo: { desde: string; hasta: string };
}
export type Nivel = "pasado" | "cerca";

/** Qué le pasa en su período de hoy, o `null` si va bien. Uno de fechas propias no se renueva: no avisa. */
export function nivelDeAviso(p: ConAviso, hoy: string): Nivel | null {
  if (!p.activo || p.limite <= 0 || p.tipo === "unico" || hoy < p.periodo.desde || hoy > p.periodo.hasta) return null;
  if (p.restante < 0) return "pasado";
  return (p.porcentaje ?? 0) >= CERCA ? "cerca" : null;
}

const CLAVE = "yala-web-presupuesto-asi:";
const enMemoria = new Map<string, string>();
const oyentes = new Set<() => void>();
let vuelta = 0;
const marca = (p: ConAviso, nivel: Nivel) => `${p.periodo.desde}|${nivel}`;

function callado(p: ConAviso, nivel: Nivel): boolean {
  let v = enMemoria.get(p.id) ?? null;
  try {
    v ??= localStorage.getItem(CLAVE + p.id);
  } catch {
    // Sin almacenamiento, se calla solo mientras la página siga abierta.
  }
  return v === marca(p, nivel) || (nivel === "cerca" && v === marca(p, "pasado"));
}

function callar(p: ConAviso, nivel: Nivel): void {
  enMemoria.set(p.id, marca(p, nivel));
  try {
    localStorage.setItem(CLAVE + p.id, marca(p, nivel));
  } catch {
    // Queda en memoria.
  }
  vuelta += 1;
  for (const f of oyentes) f();
}

/** El que toca avisar de la lista, sin los ya callados: los pasados antes, y entre ellos el que más se pasó. */
export function elegirAviso(lista: readonly ConAviso[], hoy: string): { p: ConAviso; nivel: Nivel } | null {
  const con = lista.flatMap((p) => {
    const nivel = nivelDeAviso(p, hoy);
    return nivel && !callado(p, nivel) ? [{ p, nivel }] : [];
  });
  return con.sort((a, b) => (a.nivel === b.nivel ? (b.p.porcentaje ?? 0) - (a.p.porcentaje ?? 0) : a.nivel === "pasado" ? -1 : 1))[0] ?? null;
}

/** `elegirAviso`, y se vuelve a mirar al callar uno en cualquier sitio de la página. */
export function useAviso(lista: readonly ConAviso[], hoy: string): { p: ConAviso; nivel: Nivel } | null {
  useSyncExternalStore(
    (f) => {
      oyentes.add(f);
      return () => void oyentes.delete(f);
    },
    () => vuelta,
    () => vuelta,
  );
  return elegirAviso(lista, hoy);
}

const pct = (v: number) => `${new Intl.NumberFormat(localeNumeros(), { maximumFractionDigits: 0 }).format(v)} %`;

export function GotaDePresupuesto({ p, nivel, onAjustar }: { p: ConAviso; nivel: Nivel; onAjustar: () => void }) {
  const que = nivel === "pasado" ? tb.gota.paso(named(p.nombre), money(-p.restante, p.divisa)) : tb.gota.cerca(named(p.nombre), pct(Math.floor(p.porcentaje ?? 0)));
  return (
    <GotaDice
      sitio="presupuestos"
      estado={nivel === "pasado" ? "presupuestoPasado" : "ayuda"}
      acciones={
        <>
          <button className="btn-p" type="button" onClick={onAjustar}>
            {tb.gota.ajustar}
          </button>
          <button className="btn-s" type="button" onClick={() => callar(p, nivel)}>
            {tb.gota.dejarAsi}
          </button>
        </>
      }
    >
      <b>{que}</b> {p.tipo === "unico" ? null : tPres.mascota.pregunta[p.tipo]}
    </GotaDice>
  );
}
