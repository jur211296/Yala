/**
 * Qué sección abre cada dirección y qué entrada de la navegación se marca (lote 3 de «Yala web como la app»).
 *
 * Planificación reúne Presupuestos, Pagos planificados, Cuotas y Metas, como la pestaña de la app. Cada uno tiene su
 * dirección (`/presupuestos`, `/pagos`, `/cuotas`, `/metas`), y `/planificacion` abre Presupuestos.
 *
 * La dirección manda (lote 2 de la auditoría del 16-dic-2026): sección, detalle abierto (`/grupos/<id>`), filtros y pestaña
 * (`?pestana=gastos`) salen de ella, así que Atrás, Adelante, recargar y compartir el enlace funcionan solos. Para añadir
 * un dato a la dirección de una sección, va en `EN_LA_DIRECCION`; lo que no esté ahí no se escribe ni se lee. NUNCA un
 * importe ni un texto buscado.
 *
 * Lo que se abre encima (una hoja, la búsqueda) es una `Capa`: un paso más del historial con la misma dirección, guardada
 * en `history.state`. Una hoja nueva se abre con `nav().abrir({ tipo: "…" })`, se pinta si `capaDe(paso, "…")` y se cierra con
 * `nav().cerrar()`. Los importes tampoco van en la capa. Si se cierra cuando acaba algo que tarda (enviar, exportar), va
 * `nav().cerrarSuya(capa)` con la capa de antes de esperar: la persona pudo cerrarla ya, y `cerrar()` la sacaría de donde está.
 *
 * Sin textos ni JSX, para poder probarlo sin navegador (`test/navegacion.test.ts`).
 */
import { useSyncExternalStore } from "react";


export type Sec =
  | "panel"
  | "bandeja"
  | "registros"
  | "cuentas"
  | "planificacion"
  | "presupuestos"
  | "pagos"
  | "cuotas"
  | "metas"
  | "estadisticas"
  | "reportes"
  | "ia"
  | "grupos"
  | "personas"
  | "configurar"
  | "mas";

export const SECTIONS: readonly Sec[] = [
  "panel",
  "bandeja",
  "registros",
  "cuentas",
  "planificacion",
  "presupuestos",
  "pagos",
  "cuotas",
  "metas",
  "estadisticas",
  "reportes",
  "ia",
  "grupos",
  "personas",
  "configurar",
  "mas",
];

/** Lo que vive en la nube completa: una cuenta «solo Grupos» no tiene nada que ver ahí. */
export const FULL_CLOUD: readonly Sec[] = ["mas", "panel", "bandeja", "registros", "cuentas", "planificacion", "presupuestos", "pagos", "cuotas", "metas", "estadisticas", "reportes", "ia"];

/** La barra lateral, en el orden de la maqueta aprobada (28-dic-2026). Debajo van las cuentas y, al pie, Yala IA y Ajustes. */
export const SIDE: readonly Sec[] = ["panel", "bandeja", "registros", "planificacion", "grupos", "estadisticas", "reportes"];
/** Las que se pueden poner en la barra del celular (PANEL-39). Panel va siempre primero y «Más», al final. */
export const ELEGIBLES: readonly Sec[] = ["registros", "planificacion", "grupos", "estadisticas", "reportes"];
export const ELEGIBLES_MAX = 3;
/** Las de fábrica. */
export const PESTANAS: readonly Sec[] = ["registros", "planificacion", "grupos"];
/** La barra del celular con las que eligió la persona (`disposicion.ts`); junto a ella, el «+». */
export const barraCon = (elegidas: readonly Sec[]): readonly Sec[] => ["panel", ...elegidas, "mas"];
export const TABS: readonly Sec[] = barraCon(PESTANAS);
/** Las de una cuenta «solo Grupos»; junto a ellas, la búsqueda. */
export const TABS_SOLO: readonly Sec[] = ["grupos", "configurar"];

/** Las direcciones que abren Planificación. */
const PLAN: readonly Sec[] = ["planificacion", "presupuestos", "pagos", "cuotas", "metas"];

export type Segmento = "presupuestos" | "pagos" | "cuotas" | "metas";

/** Las secciones que abren un detalle: `/registros/<id>`. El de Presupuestos y el de Pagos llegan con sus lotes. */
const CON_DETALLE: readonly Sec[] = ["registros", "cuentas", "grupos", "personas", "presupuestos", "pagos", "cuotas", "metas"];
const ID = /^[\w.-]{1,80}$/;

/** Los filtros que llevan en la dirección Estadísticas y la Comparativa. El importe y la nota van solo en el historial. */
const FILTROS = ["cuenta", "no_cuenta", "categoria", "no_categoria", "etiqueta", "no_etiqueta", "necesidad", "no_necesidad", "divisa", "no_divisa", "tipo"] as const;
/** Un filtro es una lista de identificadores: caben unos cuarenta. Cortarlo enseñaría otras cifras al abrir el enlace. */
const LARGO_DE_FILTRO = 1500;

/** Los datos que cada sección lleva en su dirección, detrás de «?». */
const EN_LA_DIRECCION: Partial<Record<Sec, readonly string[]>> = {
  registros: ["periodo", "cuenta", "categoria"],
  grupos: ["pestana"],
  // `grupo`: qué parte de lo compartido con la persona se mira. Su id en la dirección es un resumen, no su cuenta.
  personas: ["pestana", "grupo"],
  cuotas: ["pestana"],
  // `mensual`: el mes de la cifra que trajo hasta aquí (`calendario` o `cobro`), si no es el elegido en Presupuestos.
  presupuestos: ["mensual"],
  // `linea`: la divisa que se mira de una tarjeta con varias, por el identificador de su cuenta.
  cuentas: ["periodo", "linea"],
  // La pestaña, el período, con qué se compara (`anio`), en Distribución qué lado se reparte y cómo, y los filtros.
  estadisticas: ["pestana", "periodo", "contra", "lado", "dim", ...FILTROS],
  // La Comparativa: el período, con qué se compara (`anio`), los niveles en su orden y las tarjetas por línea (`linea`).
  // El Flujo de caja (`vista=flujo`): el mes que se mira.
  reportes: ["vista", "mes", "periodo", "contra", "niveles", "tarjetas", ...FILTROS],
};

export interface Direccion {
  sec: Sec;
  /** El detalle abierto. */
  id: string | null;
  /** Filtros y pestaña. */
  q: Readonly<Record<string, string>>;
}

/** Lo que dice una dirección (`/registros/<id>?periodo=todo`); una que no existe abre la sección de inicio. */
export function leerDireccion(url: string, home: Sec): Direccion {
  const [path = "", search = ""] = url.split("#")[0]!.split("?", 2);
  const [p = "", id, ...resto] = path.replace(/^\/+|\/+$/g, "").split("/");
  const existe = (SECTIONS as readonly string[]).includes(p) && resto.length === 0;
  const s = p as Sec;
  if (p && (!existe || (id !== undefined && !(CON_DETALLE.includes(s) && ID.test(id))))) return { sec: home, id: null, q: {} };
  const sec = p ? s : home;
  return { sec, id: id ?? null, q: permitidos(sec, Object.fromEntries(new URLSearchParams(search))) };
}

function permitidos(sec: Sec, q: Readonly<Record<string, string | undefined>>): Record<string, string> {
  const out: Record<string, string> = {};
  for (const k of EN_LA_DIRECCION[sec] ?? []) {
    const v = q[k];
    if (v && v.length <= ((FILTROS as readonly string[]).includes(k) ? LARGO_DE_FILTRO : 200)) out[k] = v;
  }
  return out;
}

/** La dirección de una sección con su detalle, sus filtros y su pestaña. */
export function escribirDireccion(d: { sec: Sec; id?: string | null; q?: Readonly<Record<string, string | undefined>> }, home: Sec): string {
  const q = new URLSearchParams(permitidos(d.sec, d.q ?? {})).toString();
  return `${d.id ? `/${d.sec}/${d.id}` : pathOf(d.sec, home)}${q ? `?${q}` : ""}`;
}

/** La sección de una dirección; una que no existe abre la de inicio. */
export function secFromPath(pathname: string, home: Sec): Sec {
  return leerDireccion(pathname, home).sec;
}

/** La dirección de una sección: la de inicio es `/`. */
export function pathOf(s: Sec, home: Sec): string {
  return s === home ? "/" : `/${s}`;
}

export function isPlan(s: Sec): boolean {
  return PLAN.includes(s);
}

/** El segmento de Planificación que abre una dirección: el suyo o, con `/planificacion`, Presupuestos. */
export function segmentOf(s: Sec): Segmento {
  return s === "pagos" || s === "cuotas" || s === "metas" ? s : "presupuestos";
}

/** La entrada de la barra lateral que se marca: Presupuestos, Pagos, Cuotas y Metas marcan Planificación; Cuentas, el Panel; Personas, Grupos. */
export function sideOf(s: Sec): Sec {
  return isPlan(s) ? "planificacion" : s === "cuentas" ? "panel" : s === "personas" ? "grupos" : s;
}

/**
 * La pestaña del celular que se marca. Las de `tabs` son la suya; Cuentas cuelga del Panel y Personas, de Grupos; la Bandeja
 * tiene su botón arriba y no marca ninguna; el resto vive en «Más». Una cuenta «solo Grupos» tiene dos pestañas: Grupos y
 * Ajustes.
 */
export function tabOf(s: Sec, solo: boolean, tabs: readonly Sec[] = TABS): Sec | null {
  if (s === "bandeja") return null;
  const de = sideOf(s);
  if (solo) return TABS_SOLO.includes(de) ? de : null;
  return tabs.includes(de) ? de : "mas";
}

/** El atajo de la búsqueda como lo escribe cada sistema: ⌘K en Apple, Ctrl K en el resto. */
export function shortcutLabel(platform: string): string {
  return /mac|iphone|ipad|ipod/i.test(platform) ? "⌘K" : "Ctrl K";
}

// ─── El historial del navegador ────────────────────────────────────────────────────────────────────────────────

/** Algo abierto encima de la sección: una hoja o la búsqueda. `id` y los demás datos son identificadores, nunca importes. */
export interface Capa {
  readonly tipo: string;
  /** Distingue esta apertura de otra de la misma hoja. La pone `abrir`. */
  readonly clave?: string;
  readonly [dato: string]: string | undefined;
}

/** Un paso del historial: la dirección y lo que no se ve en ella. */
export interface Paso {
  url: string;
  /** Lo abierto encima, de abajo arriba. */
  capas: readonly Capa[];
  /** La dirección de la sección que se ve debajo, cuando esta se abre encima (la Bandeja, un registro desde la búsqueda). */
  debajo: string | null;
  /** Lo escrito en el buscador de la sección. Aquí y no en la dirección. */
  texto: string;
  /** La dirección del paso anterior, si lo puso la web: entonces cerrar es volver atrás. `null`: se entró por aquí. */
  desde: string | null;
}

/** Lo que se usa de `window`. A mano, porque las pruebas se compilan sin los tipos del navegador. */
export interface Ventana {
  location: { pathname: string; search: string };
  history: {
    readonly state: unknown;
    pushState(estado: unknown, _: string, url: string): void;
    replaceState(estado: unknown, _: string, url: string): void;
    back(): void;
  };
  addEventListener(tipo: "popstate", f: () => void): void;
}

const misma = (a: Capa, b: Capa) => a.tipo === b.tipo && a.clave === b.clave;

function leerPaso(w: Ventana, acabadas: readonly Capa[] = []): Paso {
  const s = (w.history.state ?? {}) as Partial<Record<keyof Paso, unknown>>;
  const texto = (v: unknown) => (typeof v === "string" ? v : null);
  return {
    url: w.location.pathname + w.location.search,
    capas: Array.isArray(s.capas) ? (s.capas as Capa[]).filter((c) => typeof c?.tipo === "string" && !acabadas.some((x) => misma(x, c))) : [],
    debajo: texto(s.debajo),
    texto: texto(s.texto) ?? "",
    desde: texto(s.desde),
  };
}

/** Cuánto se espera a que el navegador vuelva atrás antes de aceptar otro cierre. */
const ESPERA_MS = 500;

export function crearNavegacion(w: Ventana) {
  let paso = leerPaso(w);
  let aperturas = 0;
  /** Las hojas que acabaron con otra encima: los pasos del historial que aún las llevan se saltan. */
  const acabadas: Capa[] = [];
  /** Ya se pidió volver atrás y el navegador aún no contestó: un segundo Esc o clic no retrocede dos pasos. */
  let volviendo = 0;
  const oyentes = new Set<() => void>();
  const avisar = () => oyentes.forEach((f) => f());
  w.addEventListener("popstate", () => {
    volviendo = 0;
    paso = leerPaso(w, acabadas);
    avisar();
    // Un paso que solo abría una hoja ya acabada no enseña nada: se sigue hasta el de antes.
    const arriba = leerPaso(w).capas.at(-1);
    if (arriba && acabadas.some((x) => misma(x, arriba))) {
      volviendo = Date.now();
      w.history.back();
    }
  });
  const poner = (nuevo: Paso, reemplazar: boolean) => {
    paso = nuevo;
    const { url, ...estado } = nuevo;
    if (reemplazar) w.history.replaceState(estado, "", url);
    else w.history.pushState(estado, "", url);
    avisar();
  };

  /** Quita lo de arriba sin volver atrás: lo que había que enseñar ya no existe. */
  const quitar = () => poner({ ...paso, capas: paso.capas.slice(0, -1) }, true);

  /**
   * Cierra lo de arriba: una hoja, la búsqueda o un detalle (`padre`: la dirección de su lista). Si se abrió desde la web,
   * es volver atrás, y Adelante lo abre otra vez. Si se entró por su enlace, deja la dirección de lo que hay debajo.
   */
  const cerrar = (padre = "/") => {
    const encima = paso.capas.length > 0 || paso.debajo !== null;
    if (paso.desde !== null && (encima || ruta(paso.desde) === ruta(padre))) {
      if (Date.now() - volviendo < ESPERA_MS) return;
      volviendo = Date.now();
      w.history.back();
    } else if (paso.capas.length > 0) quitar();
    else poner({ ...paso, url: paso.debajo ?? padre, debajo: null }, true);
  };

  return {
    paso: () => paso,
    suscribir(f: () => void) {
      oyentes.add(f);
      return () => void oyentes.delete(f);
    },
    /** Va a una dirección. `reemplazar`: sin paso nuevo (un filtro, una pestaña, lo elegido en la búsqueda). */
    ir(url: string, o: { reemplazar?: boolean; debajo?: string | null; texto?: string; capas?: readonly Capa[] } = {}) {
      const reemplazar = o.reemplazar === true;
      poner({ url, capas: o.capas ?? [], debajo: o.debajo ?? null, texto: o.texto ?? "", desde: reemplazar ? paso.desde : paso.url }, reemplazar);
    },
    /** Abre una hoja encima de lo que se ve. */
    abrir(capa: Capa) {
      const clave = `${Date.now().toString(36)}-${++aperturas}`;
      poner({ ...paso, capas: [...paso.capas, { ...capa, clave }], desde: paso.url }, false);
    },
    /** Guarda lo escrito en el buscador de la sección, sin paso nuevo. */
    anotarTexto(texto: string) {
      if (texto !== paso.texto) poner({ ...paso, texto }, true);
    },
    quitar,
    cerrar,
    /**
     * Cierra ESA hoja cuando acaba algo que tardó (enviar, exportar). `capa`: la de antes de empezar. Si la persona ya la
     * cerró —o la cerró y abrió otra igual—, no toca nada. Si tiene otra cosa encima (la búsqueda), lo de encima se queda
     * y, al cerrarlo, la hoja acabada ya no está.
     */
    cerrarSuya(capa: Capa | undefined) {
      if (!capa || !paso.capas.some((c) => misma(c, capa))) return;
      if (misma(paso.capas[paso.capas.length - 1]!, capa)) return cerrar();
      acabadas.push(capa);
      poner({ ...paso, capas: paso.capas.filter((c) => !misma(c, capa)) }, true);
    },
  };
}

const ruta = (url: string) => url.split("?")[0];

let unica: ReturnType<typeof crearNavegacion> | undefined;
/** La navegación de la página. Se crea al usarla: después de que `App.tsx` limpie el aviso de la dirección. */
export function nav() {
  return (unica ??= crearNavegacion(globalThis as unknown as Ventana));
}

/** El paso en el que se está; la pantalla se vuelve a pintar cuando cambia. */
export function usePaso(): Paso {
  return useSyncExternalStore(nav().suscribir, nav().paso);
}

/** La hoja abierta de ese tipo, si la hay. */
export function capaDe(paso: Paso, tipo: string): Capa | undefined {
  return paso.capas.find((c) => c.tipo === tipo);
}
