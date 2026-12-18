/**
 * Las reglas de captura de una cuenta (`AccountCaptureRule` de la app, paridad 8/9) sin nada del servidor: leerlas del
 * JSON guardado, compararlas y escribirlas como la app. Lo usan el Worker (`correoBanco.ts`) y la página
 * (`ajustes/CorreoYAlertas.tsx`), por eso no importa nada.
 */

export const TIPOS_DE_REGLA = ["applePay", "text", "merchant"] as const;
export type TipoDeRegla = (typeof TIPOS_DE_REGLA)[number];
export const MODOS_DE_REGLA = ["allWords", "together"] as const;
export type ModoDeRegla = (typeof MODOS_DE_REGLA)[number];
/** Los topes de la app (`AccountCaptureRule.maxPerAccount` y `maxValueLength`). */
export const REGLAS_MAX = 30;
export const VALOR_MAX = 60;

export interface Regla {
  id: string;
  tipo: TipoDeRegla;
  valor: string;
  modo: ModoDeRegla;
  /** ISO-8601 sin fracción de segundo. */
  creada: string;
}

export interface CuentaConReglas {
  id: string;
  nombre: string;
  archivada: boolean;
  reglas: Regla[];
}

export const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ISO_SWIFT = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/;
const UNSAFE_CHARS = /[\p{Cc}\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;

/** El valor sin espacios de sobra ni controles: lo que se guarda (`AccountCaptureRule.cleaned`). */
export function valorLimpio(v: string): string {
  return v.replace(UNSAFE_CHARS, " ").split(/\s+/).filter(Boolean).join(" ");
}

/** Sin tildes ni mayúsculas, como `PaymentMethodAccountLogic.fold`. */
export function plegar(v: string): string {
  return valorLimpio(v).normalize("NFD").replace(/\p{M}/gu, "").toLocaleLowerCase("es");
}

/** ¿Miran lo mismo con el mismo valor? El modo cuenta solo en las de texto (`isSameCondition`). */
export function mismaCondicion(a: Pick<Regla, "tipo" | "valor" | "modo">, b: Pick<Regla, "tipo" | "valor" | "modo">): boolean {
  if (a.tipo !== b.tipo) return false;
  if (a.tipo === "text" && a.modo !== b.modo) return false;
  return plegar(a.valor) === plegar(b.valor);
}

/** Una fecha de la app o de ahora, en el formato que lee el `.iso8601` de Swift (sin milisegundos). */
export function isoSwift(ms: number): string {
  return new Date(Math.floor(ms / 1000) * 1000).toISOString().replace(/\.\d{3}Z$/, "Z");
}

/** Una entrada del JSON → regla, o `null` si esta versión no la entiende (se conserva tal cual). */
function reglaDeEntrada(e: unknown): Regla | null {
  if (!e || typeof e !== "object" || Array.isArray(e)) return null;
  const o = e as Record<string, unknown>;
  if (typeof o.id !== "string" || !UUID_RE.test(o.id)) return null;
  if (typeof o.kind !== "string" || !(TIPOS_DE_REGLA as readonly string[]).includes(o.kind)) return null;
  if (typeof o.mode !== "string" || !(MODOS_DE_REGLA as readonly string[]).includes(o.mode)) return null;
  if (typeof o.value !== "string" || typeof o.createdAt !== "string" || !ISO_SWIFT.test(o.createdAt)) return null;
  return { id: o.id.toUpperCase(), tipo: o.kind as TipoDeRegla, valor: o.value, modo: o.mode as ModoDeRegla, creada: o.createdAt };
}

/** Lo guardado → las reglas que se entienden (con valor) y las entradas que no. Tolerante: nunca lanza. */
export function leerReglas(raw: unknown): { reglas: Regla[]; desconocidas: unknown[] } {
  if (typeof raw !== "string" || !raw) return { reglas: [], desconocidas: [] };
  let items: unknown;
  try {
    items = JSON.parse(raw);
  } catch {
    return { reglas: [], desconocidas: [] };
  }
  if (!Array.isArray(items)) return { reglas: [], desconocidas: [] };
  const reglas: Regla[] = [];
  const desconocidas: unknown[] = [];
  for (const e of items) {
    const r = reglaDeEntrada(e);
    if (r) {
      if (valorLimpio(r.valor)) reglas.push(r);
    } else desconocidas.push(e);
  }
  return { reglas, desconocidas };
}

/** JSON con las claves ordenadas, como `JSONEncoder` con `.sortedKeys` (también dentro de las desconocidas). */
function ordenado(v: unknown): unknown {
  if (Array.isArray(v)) return v.map(ordenado);
  if (v && typeof v === "object") {
    return Object.fromEntries(
      Object.keys(v as Record<string, unknown>)
        .sort()
        .map((k) => [k, ordenado((v as Record<string, unknown>)[k])]),
    );
  }
  return v;
}

/** Las reglas → lo que se guarda. `null` sin reglas ni desconocidas (el campo nace `null` en la app). */
export function escribirReglas(reglas: Regla[], desconocidas: unknown[] = []): string | null {
  const conocidas = reglas
    .filter((r) => valorLimpio(r.valor))
    .slice(0, REGLAS_MAX)
    .map((r) => ({ createdAt: r.creada, id: r.id, kind: r.tipo, mode: r.modo, value: valorLimpio(r.valor) }));
  const todas = [...conocidas, ...desconocidas];
  return todas.length ? JSON.stringify(ordenado(todas)) : null;
}

