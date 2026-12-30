/**
 * El diseño de la tarjeta de una cuenta (CTA-35), como en la app: lo que la persona eligió (`CardDesign`) y lo que se pinta con
 * ello (`CardLook`): fondo, texto que siempre se lee, patrón, acabado, ícono, chip y últimos 4. Port de
 * `Yala/App/Logic/DisenoTarjeta/`; los casos de sus tests, en `test/paridad3-cuentas/diseno.test.ts`.
 *
 * Lo usan el Worker (leer y validar) y la página (pintar y editar): no importa nada.
 */

export const PATRONES = ["none", "grid", "waves", "lines", "dots", "topographic", "diamonds"] as const;
export type Patron = (typeof PATRONES)[number];
export type Acabado = "flat" | "metallic" | "glow";
export const GRUPOS_DE_PLANTILLA = ["gradients", "metallic", "minimal", "dark", "pastel", "patterned"] as const;
export type GrupoDePlantilla = (typeof GRUPOS_DE_PLANTILLA)[number];

/** Con los nombres de la preferencia de la app: `null` deja mandar a la plantilla o a la cuenta. */
export interface Diseno {
  plantilla: string;
  color: string | null;
  patron: Patron | null;
  icono: string | null;
  chip: boolean;
  ultimos4: string | null;
}

// ─── El catálogo (`CardTemplateCatalog`) ──────────────────────────────────────────────────────────────────────

type Receta = "vivid" | "metallic" | "pastel" | "deep" | "flat";
export interface Plantilla {
  id: string;
  grupo: GrupoDePlantilla;
  colores: readonly string[];
  receta: Receta;
  patron: Patron;
  acabado: Acabado;
  chipPlata: boolean;
}

const p = (id: string, grupo: GrupoDePlantilla, colores: readonly string[], receta: Receta, patron: Patron, acabado: Acabado = "flat", chipPlata = false): Plantilla => ({ id, grupo, colores, receta, patron, acabado, chipPlata });

/** «Tu color»: la de siempre, con el color de la cuenta y el patrón de su tipo. */
export const TU_COLOR = "account";
export const PLANTILLAS_DE_TARJETA: readonly Plantilla[] = [
  p(TU_COLOR, "gradients", ["#6366F1", "#3730A3"], "vivid", "grid", "glow"),
  p("aurora", "gradients", ["#3B1F8F", "#5B2BC4", "#8B5CF6"], "vivid", "grid", "glow"),
  p("forest", "gradients", ["#1E3A2B", "#2F6B47", "#4E9A6A"], "vivid", "waves"),
  p("ocean", "gradients", ["#0C3B66", "#0369A1", "#0891B2"], "vivid", "waves", "glow"),
  p("sunset", "gradients", ["#9A3412", "#C2410C", "#BE185D"], "vivid", "lines"),
  p("raspberry", "gradients", ["#6B0F3A", "#A3134F", "#D6255E"], "vivid", "dots"),
  p("gold", "metallic", ["#E9C770", "#B8862B", "#F2D78A", "#A8781F"], "metallic", "none", "metallic"),
  p("silver", "metallic", ["#EEF0F3", "#A9AFB8", "#DCE0E5", "#8E959F"], "metallic", "none", "metallic", true),
  p("graphite", "metallic", ["#4B5563", "#1F2937", "#374151", "#111827"], "metallic", "none", "metallic", true),
  p("roseGold", "metallic", ["#F2C4C0", "#C98A86", "#EBB5B0", "#B87470"], "metallic", "none", "metallic"),
  p("bronze", "metallic", ["#9C6A3A", "#5E3714", "#8A5A2B", "#4A2A0F"], "metallic", "none", "metallic"),
  p("snow", "minimal", ["#FFFFFF", "#EEF1F6"], "flat", "none", "flat", true),
  p("sand", "minimal", ["#EFE6D5", "#E2D5BE"], "flat", "none"),
  p("mist", "minimal", ["#DADFE6", "#C9CFD8"], "flat", "none", "flat", true),
  p("ink", "minimal", ["#151517", "#0A0A0B"], "flat", "none"),
  p("midnight", "dark", ["#1E2A5A", "#0B1026"], "deep", "dots", "glow"),
  p("obsidian", "dark", ["#23232E", "#0A0A0F"], "deep", "topographic"),
  p("charcoal", "dark", ["#2C2C2E", "#161618"], "deep", "lines", "flat", true),
  p("borealis", "dark", ["#0B3D3A", "#04211F", "#1B4F5E"], "deep", "waves", "glow"),
  p("lavender", "pastel", ["#EDE4FF", "#CDBDFB"], "pastel", "dots"),
  p("mint", "pastel", ["#D5FAEE", "#A7EBD6"], "pastel", "waves"),
  p("peach", "pastel", ["#FFE6D8", "#FBC3A6"], "pastel", "lines"),
  p("sky", "pastel", ["#E0EDFF", "#B9D4FB"], "pastel", "grid"),
  p("neon", "patterned", ["#1A0B33", "#2E0A45", "#0B1E3D"], "deep", "grid", "glow"),
  p("terrain", "patterned", ["#4A4334", "#2F2A20"], "deep", "topographic"),
  p("mosaic", "patterned", ["#1E3A8A", "#312E81"], "vivid", "diamonds"),
  p("polkadot", "patterned", ["#FDE68A", "#FBBF24"], "pastel", "dots"),
];
/** Una desconocida (de otra versión) da «Tu color». */
export const plantillaDe = (id: string): Plantilla => PLANTILLAS_DE_TARJETA.find((x) => x.id === id) ?? PLANTILLAS_DE_TARJETA[0]!;

/** Los colores del editor. Los siete primeros son los del formulario de cuenta. */
export const COLORES_DE_TARJETA = ["#FF0080", "#D62246", "#FF7F11", "#4CB963", "#6366F1", "#1B065E", "#0F172A", "#0EA5E9", "#10B981", "#F59E0B", "#8B5CF6", "#EC4899", "#64748B", "#B45309"] as const;
export const ICONOS_DE_TARJETA = [
  "creditcard.fill", "building.columns.fill", "banknote.fill", "wallet.bifold.fill", "dollarsign.circle.fill", "airplane", "cart.fill", "house.fill",
  "car.fill", "gift.fill", "heart.fill", "star.fill", "briefcase.fill", "graduationcap.fill", "bag.fill", "fork.knife",
  "gamecontroller.fill", "leaf.fill", "pawprint.fill", "globe.americas.fill", "bolt.fill", "sparkles", "cup.and.saucer.fill", "lock.fill",
] as const;

// ─── Lo guardado (`CardDesignLogic`) ──────────────────────────────────────────────────────────────────────────

const PATRON_DEL_TIPO: Readonly<Record<string, Patron>> = { "Tarjeta de crédito": "grid", "Cuenta corriente": "lines", "Cuenta de ahorros": "waves", Efectivo: "dots", General: "topographic" };
const patronDelTipo = (tipo: string | null): Patron => PATRON_DEL_TIPO[tipo ?? ""] ?? "topographic";

export const disenoOriginal = (tipo: string | null): Diseno => ({ plantilla: TU_COLOR, color: null, patron: null, icono: null, chip: tipo !== "Cuenta de ahorros" && tipo !== "Efectivo", ultimos4: null });
/** Exactamente 4 cifras, o nada: ni tres, ni el número entero pegado. */
export const ultimos4Limpios = (v: unknown): string | null => (typeof v === "string" && /^[0-9]{4}$/.test(v.trim()) ? v.trim() : null);
/** Lo que el campo deja escribir: solo cifras, y como mucho 4. */
export const ultimos4Escritos = (v: string): string => v.replace(/[^0-9]/g, "").slice(0, 4);
const color6 = (v: unknown): string | null => {
  const m = typeof v === "string" ? /^#?([0-9a-f]{6})$/i.exec(v.trim()) : null;
  return m ? `#${m[1]!.toUpperCase()}` : null;
};
const esPatron = (v: unknown): v is Patron => (PATRONES as readonly unknown[]).includes(v);
const ICONO = /^[a-z0-9]+(\.[a-z0-9]+)*$/;

/** La preferencia, por id de cuenta en minúsculas. Lo que no se entiende se ignora y esa cuenta va con su diseño original. */
export function leerDisenos(guardado: string | null | undefined): Map<string, Diseno> {
  const out = new Map<string, Diseno>();
  let leido: unknown;
  try {
    leido = JSON.parse(guardado || "{}");
  } catch {
    return out;
  }
  if (!leido || typeof leido !== "object" || Array.isArray(leido)) return out;
  for (const [id, v] of Object.entries(leido)) {
    if (!/^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(id) || !v || typeof v !== "object") continue;
    const o = v as Record<string, unknown>;
    if (typeof o.t !== "string") continue;
    out.set(id.toLowerCase(), {
      plantilla: o.t, color: color6(o.c), patron: esPatron(o.p) ? o.p : null, icono: typeof o.i === "string" && o.i ? o.i : null,
      chip: o.ch === true, ultimos4: ultimos4Limpios(o.d),
    });
  }
  return out;
}

export const mismoDiseno = (a: Diseno, b: Diseno): boolean =>
  a.plantilla === b.plantilla && a.color === b.color && a.patron === b.patron && a.icono === b.icono && a.chip === b.chip && a.ultimos4 === b.ultimos4;

/** Lo que se guarda, con las claves cortas de la app; `null` si es el original, que no se escribe. `"malo"`: no es un diseño. */
export function disenoParaGuardar(v: unknown, tipo: string | null): Record<string, unknown> | null | "malo" {
  if (v === null) return null;
  if (typeof v !== "object" || Array.isArray(v)) return "malo";
  const d = v as Record<string, unknown>;
  if (typeof d.plantilla !== "string" || !PLANTILLAS_DE_TARJETA.some((x) => x.id === d.plantilla) || typeof d.chip !== "boolean") return "malo";
  if (d.color != null && !color6(d.color)) return "malo";
  if (d.patron != null && !esPatron(d.patron)) return "malo";
  if (d.icono != null && !(typeof d.icono === "string" && d.icono.length <= 60 && ICONO.test(d.icono))) return "malo";
  if (d.ultimos4 != null && !ultimos4Limpios(d.ultimos4)) return "malo";
  const limpio: Diseno = { plantilla: d.plantilla, color: color6(d.color), patron: esPatron(d.patron) ? d.patron : null, icono: (d.icono as string | null | undefined) ?? null, chip: d.chip, ultimos4: ultimos4Limpios(d.ultimos4) };
  if (mismoDiseno(limpio, disenoOriginal(tipo))) return null;
  return {
    t: limpio.plantilla, ch: limpio.chip,
    ...(limpio.color ? { c: limpio.color } : {}), ...(limpio.patron ? { p: limpio.patron } : {}), ...(limpio.icono ? { i: limpio.icono } : {}), ...(limpio.ultimos4 ? { d: limpio.ultimos4 } : {}),
  };
}

// ─── Lo que se pinta (`CardLookLogic`) ────────────────────────────────────────────────────────────────────────

type RGB = readonly [number, number, number];
const BLANCO: RGB = [1, 1, 1];
const NEGRO: RGB = [0, 0, 0];
const TINTA: RGB = [0.07, 0.08, 0.1];
/** Opacidades del texto secundario, de los decimales del importe y del patrón. */
export const OPACIDAD = { secundario: 0.85, decimales: 0.6, patron: 0.11, brillo: { flat: 0, metallic: 0.22, glow: 0.18 } } as const;

const deHex = (h: string): RGB => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16) / 255) as unknown as RGB;
const aHex = (c: RGB): string => `#${c.map((v) => Math.round(v * 255).toString(16).padStart(2, "0")).join("").toUpperCase()}`;
const mezcla = (a: RGB, b: RGB, t: number): RGB => a.map((v, i) => v + (b[i]! - v) * t) as unknown as RGB;
const luz = (c: RGB): number => {
  const [r, g, b] = c.map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)) as [number, number, number];
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const contraste = (a: RGB, b: RGB): number => {
  const [x, y] = [luz(a), luz(b)];
  return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
};

function tenir(receta: Receta, c: RGB): RGB[] {
  const claro = (v: number) => mezcla(c, BLANCO, v);
  const hondo = (v: number) => mezcla(c, NEGRO, v);
  if (receta === "vivid") return [claro(0.18), c, hondo(0.35)];
  if (receta === "metallic") return [claro(0.3), hondo(0.1), claro(0.15), hondo(0.25)];
  if (receta === "pastel") return [claro(0.75), claro(0.6)];
  return receta === "deep" ? [hondo(0.55), hondo(0.78)] : [c, hondo(0.06)];
}

/** El peor contraste del texto, del secundario y de los decimales sobre ese punto, con el patrón y el brillo encima. 1 o más: se lee. */
function puntaje(punto: RGB, texto: RGB, acabado: Acabado, patron: Patron): number {
  const fondos = [punto];
  if (patron !== "none") fondos.push(mezcla(punto, texto, OPACIDAD.patron));
  const brillo = OPACIDAD.brillo[acabado];
  if (brillo > 0) {
    const con = mezcla(punto, BLANCO, brillo);
    fondos.push(con);
    if (patron !== "none") fondos.push(mezcla(con, texto, OPACIDAD.patron));
  }
  return Math.min(...fondos.map((f) => Math.min(contraste(texto, f) / 4.5, contraste(mezcla(f, texto, OPACIDAD.secundario), f) / 4.5, contraste(mezcla(f, texto, OPACIDAD.decimales), f) / 3)));
}

export interface Aspecto {
  /** De arriba a la izquierda a abajo a la derecha. */
  fondo: string[];
  texto: string;
  patron: Patron;
  acabado: Acabado;
  icono: string;
  chip: "oro" | "plata" | null;
  ultimos4: string | null;
}

/** El texto que mejor se lee y, donde un punto no llega, ese punto más oscuro (texto claro) o más claro (texto oscuro). */
function legible(puntos: RGB[], acabado: Acabado, patron: Patron): { fondo: string[]; texto: string } {
  const peor = (texto: RGB) => Math.min(...puntos.map((x) => puntaje(x, texto, acabado, patron)));
  const texto = peor(BLANCO) >= peor(TINTA) ? BLANCO : TINTA;
  const fondo = puntos.map((x) => {
    let c = x;
    for (let i = 0; i < 40 && puntaje(c, texto, acabado, patron) < 1; i++) c = mezcla(c, texto === BLANCO ? NEGRO : BLANCO, 0.05);
    return aHex(c);
  });
  return { fondo, texto: aHex(texto) };
}

export function aspectoDe(c: { tipo: string | null; color: string | null; icono: string; sistema: boolean; diseno: Diseno | null }): Aspecto {
  // Las de Grupos no se diseñan: grafito, sin chip ni dígitos.
  if (c.sistema) {
    const g = plantillaDe("graphite");
    return { ...legible(g.colores.map(deHex), g.acabado, "none"), patron: "none", acabado: g.acabado, icono: c.icono, chip: null, ultimos4: null };
  }
  const d = c.diseno ?? disenoOriginal(c.tipo);
  const pl = plantillaDe(d.plantilla);
  const suya = pl.id === TU_COLOR;
  const base = d.color ?? (suya ? (color6(c.color) ?? "#6366F1") : null);
  const patron = d.patron ?? (suya ? patronDelTipo(c.tipo) : pl.patron);
  const puntos = base ? tenir(pl.receta, deHex(base)) : pl.colores.map(deHex);
  return { ...legible(puntos, pl.acabado, patron), patron, acabado: pl.acabado, icono: d.icono || c.icono, chip: d.chip ? (pl.chipPlata ? "plata" : "oro") : null, ultimos4: d.ultimos4 };
}
