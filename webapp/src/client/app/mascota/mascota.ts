/**
 * La Gota (la mascota «Yala IA») en la web: sus estados, si se muestra y cuál se mueve. Sin dibujo: las pruebas lo usan
 * sin navegador. El dibujo está en `Gota.tsx`.
 */

import type { SitiosDeLaGota } from "../../../worker/lecturas/preferencias";
import { prefs, suscribirPreferencias } from "../preferencias";

/** Los 18 estados de la app (`MascotaEstado.swift`). */
export const ESTADOS = [
  "reposo", "bienvenida", "primerRegistro", "ayuda", "pidePermiso", "presupuestoPasado", "error", "sincronizando", "hito",
  "escucha", "pensando", "propone", "loHizo", "iaNoPudo", "insigniaPro", "invita", "cuentaSinTomarPartido", "cuentasClaras",
] as const;
export type Estado = (typeof ESTADOS)[number];

/**
 * Cómo se mueve: `gesto`, el ciclo de su estado; `saluda`, un saltito al aparecer; `viva`, respira y parpadea (la de la
 * barra lateral); `quieta`, nunca.
 */
export type Movimiento = "gesto" | "saluda" | "viva" | "quieta";

/** El tope en pantallas de uso (`MascotaReglas.topeEnUso`). Vacíos, esperas y la entrada van con `amplia`. */
export const TOPE_EN_USO = 64;

export function ladoVisible(lado: number, amplia = false): number {
  return amplia ? lado : Math.min(lado, TOPE_EN_USO);
}

// ─── ¿Se muestra? ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Los sitios con interruptor propio (`MascotaSitio` en la app). Lo demás (la IA, la bienvenida, la ayuda) solo mira el general. */
export type Sitio = Exclude<keyof SitiosDeLaGota, "visible">;

/** La clave de antes, sin persona: la hereda quien entre primero y se borra. */
const DE_ANTES = "yala-web-gota";
/** Por persona: lo que una apagó aquí no se le esconde a la siguiente que entre en este navegador. */
let KEY = DE_ANTES;

/** El almacén del navegador, si lo hay (también compila con los tipos del Worker, donde lo leen las pruebas). */
function storage(): { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void } | undefined {
  return (globalThis as { localStorage?: ReturnType<typeof storage> }).localStorage;
}

/** Lo elegido en esta visita, para cuando el navegador no deja guardar. */
let deLaVisita: boolean | null = null;
const oyentes = new Set<() => void>();

/** La página ya sabe quién entró. */
export function fijarPersonaDeLaGota(persona: string): void {
  const clave = `${DE_ANTES}.${persona}`;
  if (!persona || KEY === clave) return;
  KEY = clave;
  deLaVisita = null;
  try {
    const v = storage()?.getItem(DE_ANTES);
    if (v && storage()?.getItem(clave) === null) storage()?.setItem(clave, v);
    storage()?.removeItem(DE_ANTES);
  } catch {
    // Sin almacenamiento no hay nada que pasar.
  }
}

/** Lo elegido solo en este navegador, donde no coincide con la cuenta: de antes de que viajara, o porque aún no se pudo guardar en ella. */
function deEsteNavegador(): boolean | null {
  if (deLaVisita !== null) return deLaVisita;
  try {
    const v = storage()?.getItem(KEY);
    return v === "0" ? false : v === "1" ? true : null;
  } catch {
    return null;
  }
}

/** Con el general apagado no sale en ningún sitio; encendido, manda el interruptor del sitio (`MascotaReglas.muestra`). */
export function gotaVisible(sitio?: Sitio): boolean {
  const { gota } = prefs();
  return (deEsteNavegador() ?? gota.visible) && (sitio ? gota[sitio] : true);
}

/** El interruptor general en este navegador. Si ya coincide con la cuenta no guarda nada: manda la cuenta. */
export function guardarGotaVisible(v: boolean): void {
  try {
    if (v === prefs().gota.visible) storage()?.removeItem(KEY);
    else storage()?.setItem(KEY, v ? "1" : "0");
    deLaVisita = null;
  } catch {
    deLaVisita = v;
  }
  for (const f of oyentes) f();
}

export function suscribirGotaVisible(f: () => void): () => void {
  oyentes.add(f);
  const soltar = suscribirPreferencias(f);
  return () => {
    oyentes.delete(f);
    soltar();
  };
}

// ─── ¿Cuál se mueve? ───────────────────────────────────────────────────────────────────────────────────────────────

const PRIORIDAD: Record<Exclude<Movimiento, "quieta">, number> = { gesto: 3, saluda: 2, viva: 1 };

/**
 * El turno: de todas las Gotas de la página se mueve una (`MascotaReglas.animadasALaVez`). Gana la de más prioridad entre
 * las que se ven; en un empate, la que ya se movía. Una fuera de la vista (la barra lateral en el celular) no cuenta.
 */
export function crearTurno() {
  const pedidos = new Map<object, { mov: Exclude<Movimiento, "quieta">; seVe: boolean }>();
  const avisar = new Set<() => void>();
  let dueno: object | null = null;

  const repartir = () => {
    const antes = dueno;
    const actual = dueno ? pedidos.get(dueno) : undefined;
    let mejor = actual?.seVe ? dueno : null;
    let nivel = actual?.seVe ? PRIORIDAD[actual.mov] : 0;
    for (const [id, p] of pedidos) {
      if (p.seVe && PRIORIDAD[p.mov] > nivel) {
        mejor = id;
        nivel = PRIORIDAD[p.mov];
      }
    }
    dueno = mejor;
    if (dueno !== antes) for (const f of avisar) f();
  };

  return {
    pedir(id: object, mov: Exclude<Movimiento, "quieta">, seVe: boolean): void {
      pedidos.set(id, { mov, seVe });
      repartir();
    },
    /** Entró o salió de la vista. Si ya soltó el turno, no lo vuelve a pedir. */
    ver(id: object, seVe: boolean): void {
      const p = pedidos.get(id);
      if (!p || p.seVe === seVe) return;
      p.seVe = seVe;
      repartir();
    },
    soltar(id: object): void {
      if (pedidos.delete(id)) repartir();
    },
    leToca: (id: object): boolean => dueno === id,
    suscribir(f: () => void): () => void {
      avisar.add(f);
      return () => void avisar.delete(f);
    },
  };
}

/** El de la página. */
export const turno = crearTurno();
