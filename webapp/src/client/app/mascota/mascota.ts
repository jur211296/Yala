/**
 * La Gota (la mascota «Yala IA») en la web: sus estados, si se muestra y cuál se mueve. Sin dibujo: las pruebas lo usan
 * sin navegador. El dibujo está en `Gota.tsx`.
 */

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

const KEY = "yala-web-gota";

/** El almacén del navegador, si lo hay (también compila con los tipos del Worker, donde lo leen las pruebas). */
function storage(): { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void } | undefined {
  return (globalThis as { localStorage?: ReturnType<typeof storage> }).localStorage;
}

/** Lo elegido en esta visita, para cuando el navegador no deja guardar. */
let deLaVisita: boolean | null = null;
const oyentes = new Set<() => void>();

/** Encendida de fábrica. Se guarda en este navegador: en el iPhone tampoco viaja a la cuenta. */
export function gotaVisible(): boolean {
  if (deLaVisita !== null) return deLaVisita;
  try {
    return storage()?.getItem(KEY) !== "0";
  } catch {
    return true;
  }
}

export function guardarGotaVisible(v: boolean): void {
  try {
    if (v) storage()?.removeItem(KEY);
    else storage()?.setItem(KEY, "0");
    deLaVisita = null;
  } catch {
    deLaVisita = v;
  }
  for (const f of oyentes) f();
}

export function suscribirGotaVisible(f: () => void): () => void {
  oyentes.add(f);
  return () => void oyentes.delete(f);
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
