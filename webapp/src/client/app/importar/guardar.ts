/**
 * Guardar una importación y deshacerla (YAL-865): lo que se pide a la nube y en qué orden, sin pintar nada. Lo usan la hoja de
 * Importar y la guía «Empieza con tu último mes»; las pruebas le pasan una nube de mentira (`Nube`).
 *
 * Importar: primero lo que falta y usan las filas que entran —cuentas, categorías, subcategorías y etiquetas— y después los
 * registros, de lote en lote. Si algo de lo primero falla, no se importa nada y se quita lo que se alcanzó a crear.
 *
 * Deshacer (`ImportUndoService`): los registros por su id y, después, lo que se creó, solo si nada más lo usa. Pedirlo dos veces
 * termina lo que quedó a medias: lo que ya no está se salta.
 */
import {
  ApiError,
  borrarRegistros,
  confirmarLoteDeImportacion,
  eliminarCategoria,
  eliminarCuenta,
  eliminarEtiqueta,
  getJson,
  guardarCategoria,
  guardarCuenta,
  guardarEtiqueta,
  guardarSubcategoria,
  listarFavoritos,
  motivoDeEscritura,
  verEliminacion,
  verEliminacionDeCategoria,
  verEliminacionDeEtiqueta,
  type Categoria,
  type EliminacionDeCategoria,
  type EliminacionDeCuenta,
  type QueSeElimina,
  type ResultadoDeLote,
} from "../api";
import { armarLotes, claveDeEtiqueta, esNueva, registrosDe, type FilaConId, type LoQueFalta, type Lote } from "../importarArchivo";
import { ETIQUETA_MAX, recortar } from "../letras";
import type { ParaDeshacer } from "./apunte";

/** Los colores de una etiqueta nueva, en orden: el primero que no uses (`Tag.nextAvailableColor`). */
const COLORES_DE_ETIQUETA = ["#FF9F0A", "#30D158", "#0A84FF", "#FF375F", "#5E5CE6", "#FFD60A", "#64D2FF", "#BF5AF2", "#32ADE6", "#FF6482", "#AC8E68", "#FF453A", "#66D4CF", "#DA8FFF", "#7EC8E3"];

/**
 * Las categorías y etiquetas de ahora, con las ocultas y las archivadas. `/api/categorias` no trae las ocultas: el archivo
 * propondría crear otra con el mismo nombre.
 */
export const CATALOGOS = "/api/ajustes/catalogos";

export interface EtiquetaGuardada {
  id: string;
  nombre: string;
  color: string | null;
  activa: boolean;
}

/** Lo que se le pide a la nube. */
export interface Nube {
  crearCuenta(c: { nombre: string; divisa: string; tipo?: string }): Promise<string>;
  crearCategoria(c: { nombre: string; esIngreso: boolean; subcategoria: string }): Promise<{ id: string; subcategoria: string }>;
  crearSubcategoria(c: { nombre: string; categoria: string }): Promise<string>;
  etiquetas(): Promise<EtiquetaGuardada[] | null>;
  crearEtiqueta(e: { nombre: string; color: string }): Promise<string>;
  activarEtiqueta(id: string): Promise<void>;
  confirmar(lote: Lote): Promise<ResultadoDeLote>;
  borrar(ids: readonly string[]): Promise<void>;
  categorias(): Promise<Categoria[]>;
  verCuenta(id: string): Promise<Pick<EliminacionDeCuenta, "vacia" | "huella">>;
  quitarCuenta(id: string, huella: string): Promise<unknown>;
  verCategoria(q: QueSeElimina): Promise<Pick<EliminacionDeCategoria, "registros" | "pagos" | "favoritos" | "pendientes" | "presupuestos">>;
  quitarCategoria(q: QueSeElimina): Promise<unknown>;
  etiquetaEnUso(id: string): Promise<boolean>;
  quitarEtiqueta(id: string): Promise<unknown>;
  dormir(ms: number): Promise<void>;
}

export const nubeDeVerdad = (idioma: string): Nube => ({
  crearCuenta: async (c) => (await guardarCuenta(null, { tipo: "General", ...c, idioma })).id,
  crearCategoria: async ({ nombre, esIngreso, subcategoria }) => {
    const r = (await guardarCategoria(null, { nombre, ingreso: esIngreso, subcategoria: { nombre: subcategoria } })) as { id: string; subcategoria: string };
    return { id: r.id, subcategoria: r.subcategoria };
  },
  crearSubcategoria: async (c) => (await guardarSubcategoria(null, c)).id,
  etiquetas: async () => (await getJson<{ etiquetas: EtiquetaGuardada[] | null }>(CATALOGOS)).etiquetas,
  crearEtiqueta: async (e) => (await guardarEtiqueta(null, e)).id,
  activarEtiqueta: async (id) => void (await guardarEtiqueta(id, { activa: true })),
  confirmar: confirmarLoteDeImportacion,
  borrar: borrarRegistros,
  categorias: async () => (await getJson<{ categorias: Categoria[] }>(CATALOGOS)).categorias,
  verCuenta: verEliminacion,
  quitarCuenta: (id, huella) => eliminarCuenta(id, null, huella),
  verCategoria: (q) => verEliminacionDeCategoria(q, idioma),
  quitarCategoria: (q) => eliminarCategoria(q, { modo: "vacia" }),
  etiquetaEnUso: async (id) => (await verEliminacionDeEtiqueta(id)).registros > 0 || (await listarFavoritos()).favoritos.some((f) => f.etiquetas.some((x) => x.toLowerCase() === id.toLowerCase())),
  quitarEtiqueta: eliminarEtiqueta,
  dormir: (ms) => new Promise((r) => setTimeout(r, ms)),
});

/** El límite de peticiones, la nube caída y un corte de red se esperan, hasta tres veces; lo demás se lanza. */
async function insistir<T>(pedir: () => Promise<T>, dormir: Nube["dormir"]): Promise<T> {
  for (let intento = 1; ; intento++) {
    try {
      return await pedir();
    } catch (err) {
      const status = err instanceof ApiError ? err.status : 0;
      if ((status !== 429 && status !== 503 && status !== 0) || intento > 3) throw err;
      await dormir(status === 429 ? 20_000 : 3_000 * intento);
    }
  }
}

/** Por qué se cortó, en una palabra. `requiere_pro`: no cabe otra cuenta en el plan gratis. */
export const motivoDelCorte = (err: unknown): string => (err instanceof ApiError && err.body.error === "requiere_pro" ? "requiere_pro" : motivoDeEscritura(err));

const nada = (): ParaDeshacer => ({ registros: [], cuentas: [], categorias: [], subcategorias: [], etiquetas: [] });

/**
 * Crea lo que falta y usan `filas`, y apunta en `creado` cada cosa en cuanto existe. Devuelve las filas con los ids de verdad y el
 * id de cada etiqueta por su nombre. Las etiquetas archivadas vuelven a estar activas, como en la app.
 */
async function crearLoQueFalta(filas: readonly FilaConId[], faltan: LoQueFalta, nube: Nube, creado: ParaDeshacer) {
  const pedir = <T>(f: () => Promise<T>) => insistir(f, nube.dormir);
  const ids = new Map<string, string>();
  const cuentas = new Set(filas.map((f) => f.cuenta));
  for (const c of faltan.cuentas) {
    if (!cuentas.has(c.id)) continue;
    const id = await pedir(() => nube.crearCuenta({ nombre: c.nombre, divisa: c.divisa, ...(c.tipo ? { tipo: c.tipo } : {}) }));
    creado.cuentas.push(id);
    ids.set(c.id, id);
  }
  const subs = new Set(filas.map((f) => f.subcategoria));
  for (const s of faltan.subcategorias) {
    if (!subs.has(s.id)) continue;
    if (esNueva(s.categoria) && !ids.has(s.categoria)) {
      // Una categoría nace con su primera subcategoría.
      const r = await pedir(() => nube.crearCategoria({ nombre: s.nombreCategoria, esIngreso: s.esIngreso, subcategoria: s.nombre }));
      creado.categorias.push(r.id);
      creado.subcategorias.push(r.subcategoria);
      ids.set(s.categoria, r.id);
      ids.set(s.id, r.subcategoria);
      continue;
    }
    const id = await pedir(() => nube.crearSubcategoria({ nombre: s.nombre, categoria: ids.get(s.categoria) ?? s.categoria }));
    creado.subcategorias.push(id);
    ids.set(s.id, id);
  }

  const etiquetas = new Map<string, string>();
  // «viaje» y «Viaje» son la misma: se queda como la escribió la primera fila.
  const usadas = new Map<string, string>();
  for (const n of filas.flatMap((f) => f.etiquetas ?? [])) if (!usadas.has(claveDeEtiqueta(n))) usadas.set(claveDeEtiqueta(n), n);
  if (usadas.size > 0) {
    const hay = await pedir(() => nube.etiquetas());
    if (!hay) throw new ApiError(503, {});
    const colores = new Set(hay.map((e) => e.color?.toUpperCase()));
    const porNombre = new Map<string, EtiquetaGuardada>();
    for (const e of [...hay].sort((a, b) => Number(b.activa) - Number(a.activa))) if (!porNombre.has(claveDeEtiqueta(e.nombre))) porNombre.set(claveDeEtiqueta(e.nombre), e);
    for (const [clave, nombre] of usadas) {
      // Una etiqueta admite 20 letras: dos nombres largos que empiezan igual son la misma.
      const corto = recortar(nombre, ETIQUETA_MAX).trim();
      let e = porNombre.get(clave) ?? porNombre.get(claveDeEtiqueta(corto));
      if (!e) {
        const color = COLORES_DE_ETIQUETA.find((c) => !colores.has(c)) ?? COLORES_DE_ETIQUETA[0]!;
        colores.add(color);
        e = { id: await pedir(() => nube.crearEtiqueta({ nombre: corto, color })), nombre: corto, color, activa: true };
        creado.etiquetas.push(e.id);
        porNombre.set(claveDeEtiqueta(corto), e);
      } else if (!e.activa) {
        const { id } = e;
        await pedir(() => nube.activarEtiqueta(id));
        e.activa = true;
      }
      etiquetas.set(clave, e.id);
    }
  }
  return {
    filas: filas.map((f) => ({ ...f, cuenta: ids.get(f.cuenta) ?? f.cuenta, subcategoria: f.subcategoria === null ? null : (ids.get(f.subcategoria) ?? f.subcategoria) })),
    etiquetas,
    ids,
  };
}

export interface ResultadoDeImportar {
  creados: number;
  fallidos: number;
  /** Por qué se cortó, o `null` si llegó al final. */
  corte: string | null;
  /** Lo que se creó, para poder deshacerlo. */
  creado: ParaDeshacer;
  /** El id de verdad de lo que faltaba («nueva:…»). */
  ids: ReadonlyMap<string, string>;
}

/**
 * Importa `filas`; `parejas` son posiciones de `filas` (`transferenciasDe`). `alApuntar` recibe, antes del primer lote, todo lo que
 * PUEDE quedar creado: si la pestaña se cierra a mitad, también se puede deshacer.
 */
export async function importar(o: {
  filas: readonly FilaConId[];
  parejas: readonly (readonly [number, number])[];
  faltan: LoQueFalta;
  nube: Nube;
  alAvanzar?: (hechas: number) => void;
  alApuntar?: (p: ParaDeshacer) => void;
}): Promise<ResultadoDeImportar> {
  const creado = nada();
  let listo: Awaited<ReturnType<typeof crearLoQueFalta>>;
  try {
    listo = await crearLoQueFalta(o.filas, o.faltan, o.nube, creado);
  } catch (err) {
    // Nada importado aún: mejor parar que guardar los registros sin su cuenta, su categoría o sus etiquetas.
    await quitarLoCreado(creado, o.nube);
    return { creados: 0, fallidos: 0, corte: motivoDelCorte(err), creado: nada(), ids: new Map() };
  }
  o.alApuntar?.({ ...creado, registros: listo.filas.map((f) => f.id) });
  const lotes = armarLotes(listo.filas, o.parejas, (n) => listo.etiquetas.get(claveDeEtiqueta(n)));
  let fallidos = 0;
  let corte: string | null = null;
  let hechas = 0;
  for (const lote of lotes) {
    try {
      const r = await insistir(() => o.nube.confirmar(lote), o.nube.dormir);
      // `ya_estaba` es de un intento anterior de este mismo lote: los ids nacen aquí y no son de nadie más.
      for (const x of r.resultados) if (x.estado !== "error") creado.registros.push(x.id);
      fallidos += r.errores;
      if (r.detenido) corte = r.detenido;
    } catch (err) {
      corte = motivoDelCorte(err);
    }
    if (corte) break;
    hechas += registrosDe(lote);
    o.alAvanzar?.(hechas);
  }
  if (creado.registros.length === 0) {
    await quitarLoCreado(creado, o.nube);
    return { creados: 0, fallidos, corte, creado: nada(), ids: listo.ids };
  }
  return { creados: creado.registros.length, fallidos, corte, creado, ids: listo.ids };
}

/** Quita lo creado que ya nada usa. Lo que no se puede quitar se queda: es una cuenta o una categoría vacía, no un registro. */
async function quitarLoCreado(c: ParaDeshacer, nube: Nube): Promise<void> {
  const intentar = async (f: () => Promise<unknown>) => {
    try {
      await insistir(f, nube.dormir);
    } catch {
      // Ya no está, algo la usa o la nube no contesta: se queda.
    }
  };
  const sinUso = async (q: QueSeElimina) => {
    const v = await nube.verCategoria(q);
    return v.registros + v.pagos + v.favoritos + v.pendientes + v.presupuestos === 0;
  };
  const quitadas = new Set<string>();
  if (c.categorias.length > 0) {
    let hay: Categoria[] = [];
    await intentar(async () => {
      hay = await nube.categorias();
    });
    const mias = new Set(c.subcategorias.map((x) => x.toLowerCase()));
    for (const id of c.categorias) {
      const cat = hay.find((x) => x.id.toLowerCase() === id.toLowerCase());
      // Con una subcategoría que añadió la persona, la categoría se queda y solo se miran las del archivo.
      if (!cat || !cat.subcategorias.every((s) => mias.has(s.id.toLowerCase()))) continue;
      await intentar(async () => {
        if (!(await sinUso({ tipo: "categoria", id }))) return;
        await nube.quitarCategoria({ tipo: "categoria", id });
        for (const s of cat.subcategorias) quitadas.add(s.id.toLowerCase());
      });
    }
  }
  for (const id of c.subcategorias) {
    if (quitadas.has(id.toLowerCase())) continue;
    await intentar(async () => {
      if (await sinUso({ tipo: "subcategoria", id })) await nube.quitarCategoria({ tipo: "subcategoria", id });
    });
  }
  for (const id of c.etiquetas) {
    await intentar(async () => {
      if (!(await nube.etiquetaEnUso(id))) await nube.quitarEtiqueta(id);
    });
  }
  for (const id of c.cuentas) {
    await intentar(async () => {
      const v = await nube.verCuenta(id);
      if (v.vacia) await nube.quitarCuenta(id, v.huella);
    });
  }
}

/** Cuántos registros se borran por petición: así el avance se mueve. */
const TANDA = 200;

/** Deshace una importación. Lanza si los registros no se pudieron borrar: lo ya borrado se queda, y volver a pedirlo sigue. */
export async function deshacerImportacion(p: ParaDeshacer, nube: Nube, alAvanzar?: (hechas: number) => void): Promise<void> {
  for (let i = 0; i < p.registros.length; i += TANDA) {
    const ids = p.registros.slice(i, i + TANDA);
    await insistir(() => nube.borrar(ids), nube.dormir);
    alAvanzar?.(i + ids.length);
  }
  await quitarLoCreado(p, nube);
}
