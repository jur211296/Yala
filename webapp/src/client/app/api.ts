import type { Linea, ParaPartir } from "../../worker/recetaDeTuParte";
import type { OpcionesDeGrupo, YaRegistrado } from "../../worker/lecturas/bandeja";
import type { Calendario } from "../../worker/lecturas/periodos";
import type { PresupuestoDeGrupo, ResumenDeGrupo } from "../../worker/lecturas/grupoEstadisticas";
import type { CampoDeBusqueda, ColumnasDelArchivo, DetalleRegistro } from "../../worker/lecturas/registros";
import { casaImporte, importeBuscado } from "../../worker/lecturas/importe";
import type { IAConectada } from "../../worker/lecturas/iaConectadas";
import type { Alerta, DatoDeReporte, DiaDeReporte } from "../../worker/lecturas/alertas";
import type { CuentaConReglas, ModoDeRegla, Regla, TipoDeRegla } from "../../worker/lecturas/reglasCaptura";
import type { TipoDeReparto } from "../../worker/repartoDePago";
import type { Parte } from "../../worker/miParte";
import type { CuotaTabla, MovimientoLeido } from "./conciliadorCuotas";
import type { PorQueCuenta } from "../../worker/lecturas/cuentaSola";
import type { Diseno } from "../../worker/lecturas/disenoTarjeta";
import { teaDesdeCuota, type BaseDeLaPrimeraCuota, type DesdeCuota } from "../../worker/lecturas/cuotasCalculo";
import type { NoSeVincula } from "../../worker/lecturas/lineasDeTarjeta";
import type { EnfoqueDeIA, PermisoDeIA, PermisosDeIA, TonoDeIA } from "../../worker/lecturas/permisosIA";

/**
 * Lo que la página le pide al Worker. Todo va con la cookie (que la página no puede leer) y sin caché. Un 401 en
 * cualquier llamada significa que la sesión se cerró (desde el iPhone, desde otra pestaña o porque caducó): la página
 * vuelve a la pantalla de entrar con el aviso de sesión cerrada.
 */
export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly body: Record<string, unknown>,
  ) {
    super(`api ${status}`);
  }
}

/** Lo que se usa de `window`. A mano, porque las pruebas se compilan sin los tipos del navegador. */
const w = globalThis as unknown as {
  location: { replace(url: string): void };
  localStorage: { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void };
};

const alSalir = new Set<() => void>();
/** Lo que guarda en el navegador algo de la persona se borra al salir y cuando la sesión se cierra desde otro lado. */
export function alCerrarSesion(f: () => void): void {
  alSalir.add(f);
}
export function olvidarLoDeLaPersona(): void {
  for (const f of alSalir) {
    try {
      f();
    } catch {
      // Sin almacén no hay nada que borrar, y salir no se frena.
    }
  }
}

function signedOut(): never {
  olvidarLoDeLaPersona();
  w.location.replace("/?aviso=cerrada");
  throw new ApiError(401, {});
}

export async function getJson<T>(path: string): Promise<T> {
  const res = await fetch(path, { credentials: "same-origin", cache: "no-store" });
  if (res.status === 401) signedOut();
  if (!res.ok) throw new ApiError(res.status, ((await res.json().catch(() => ({}))) as Record<string, unknown>) ?? {});
  return (await res.json()) as T;
}

export async function postJson<T>(path: string, body: unknown): Promise<T> {
  const res = await fetch(path, {
    method: "POST",
    credentials: "same-origin",
    cache: "no-store",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  if (res.status === 401) signedOut();
  const data = ((await res.json().catch(() => ({}))) as Record<string, unknown>) ?? {};
  if (!res.ok) throw new ApiError(res.status, data);
  return data as T;
}

// ─── Escribir registros directo en la nube (escritura directa, parte 2) ───────────────────────────────────────

/**
 * Lo que la hoja manda para crear o editar un registro. El importe va SIEMPRE en positivo: el signo lo pone el Worker.
 * En una transferencia, `cuenta` es la de origen; `importe_destino`, lo que llegó si las divisas difieren (vacío: se
 * convierte); `nota_salida` y `nota_entrada`, las notas por defecto de cada pata en el idioma de la página.
 */
export interface DatosRegistro {
  tipo: "gasto" | "ingreso" | "transferencia";
  importe: number;
  divisa?: string | null;
  cuenta: string;
  cuenta_destino?: string | null;
  importe_destino?: number | null;
  /** Unidades de tu divisa por una de la del importe, si la persona la escribió. Sin ella, la del día. */
  tasa?: number;
  subcategoria?: string | null;
  /** Al editar, sin `nota` la nota no se toca. */
  nota?: string;
  nota_salida?: string;
  nota_entrada?: string;
  /** «AAAA-MM-DD». */
  fecha: string;
  /** Ids de etiquetas. Al editar, sin ellas no se tocan. */
  etiquetas?: string[];
  /** La necesidad puesta a mano; `null`, la de su categoría. Al editar, sin ella no se toca. */
  necesidad?: string | null;
  /** «Mi parte»; `null` la quita. Al editar, sin ella no se toca. */
  parte?: Parte | null;
  /** El gasto al que devuelve un ingreso, que le pone su categoría. Al editar, `null` lo quita y sin él no se toca. */
  devolucion_de?: string | null;
}

/** Lo que cambia en un gasto de grupo: el monto, la fecha y la nota se cambian en el grupo. */
export interface ClasificarDeGrupo {
  tipo: "grupo";
  cuenta?: string;
  subcategoria?: string;
  etiquetas?: string[];
}

/** Lo que cambia en un ajuste de saldo, que conserva su signo. */
export interface EditarAjuste {
  tipo: "ajuste";
  importe?: number;
  nota?: string;
  fecha: string;
}

/** `ids`: las filas creadas (las dos patas de una transferencia). */
export function crearMovimiento(datos: DatosRegistro): Promise<{ id: string; ids?: string[] }> {
  return postJson("/api/movimientos/crear", datos);
}

export function editarMovimiento(id: string, datos: DatosRegistro | ClasificarDeGrupo | EditarAjuste): Promise<{ id: string; sin_cambios?: boolean }> {
  return postJson("/api/movimientos/editar", { id, ...datos });
}

/** Borra el registro (y la otra pata, si es una transferencia). */
export function borrarMovimiento(id: string, devoluciones?: QueHacerConEllas): Promise<{ id: string; borrados: number }> {
  return postJson("/api/movimientos/borrar", { id, devoluciones });
}

/** Al eliminar un gasto: sus devoluciones también, o quedan como ingreso en «Reembolsos». */
export type QueHacerConEllas = "eliminar" | "soltar";
/** Lo que se eligió, y cuáles son. */
export interface ConDevoluciones {
  que: QueHacerConEllas;
  ids: string[];
}

/**
 * Lo que pasa con las devoluciones al eliminar estos registros o cambiarles la categoría: `sueltas`, las que se quedarían sin su
 * gasto; `siguen`, las elegidas cuyo gasto no lo está; `reembolsos`, dónde caerían (`null`: la persona borró esa subcategoría).
 */
export async function verDevoluciones(ids: readonly string[]): Promise<{ sueltas: string[]; siguen: string[]; reembolsos: string | null }> {
  const elegidos = new Set(ids);
  const r = { sueltas: [] as string[], siguen: [] as string[], reembolsos: null as string | null };
  for (let i = 0; i < ids.length; i += VARIOS_MAX) {
    const x = await postJson<typeof r>("/api/movimientos/devoluciones/ver", { ids: ids.slice(i, i + VARIOS_MAX) });
    // De más de mil elegidos, una devolución puede ir en otra tanda que su gasto.
    r.sueltas.push(...x.sueltas.filter((id) => !elegidos.has(id)));
    r.siguen.push(...x.siguen);
    r.reembolsos = x.reembolsos;
  }
  return r;
}

// ─── Partir tu parte y hacer recurrente un registro (YAL-850) ──────────────────────────────────────────────────

/** Con qué se parte tu parte de un gasto de grupo; `null`: de este no se puede. */
export const verPartir = (id: string): Promise<ParaPartir | null> => postJson<{ partir: ParaPartir | null }>("/api/movimientos/partir/ver", { id }).then((r) => r.partir);
export const partirTuParte = (id: string, lineas: readonly Linea[]): Promise<{ id: string }> => postJson("/api/movimientos/partir", { id, lineas });

/** Con qué abre el formulario de un pago planificado que nace de un registro. */
export interface PagoDesdeRegistro {
  nombre: string;
  monto: number;
  divisa: string;
  tipo: "expense" | "income";
  /** `null`: archivada; hay que elegir otra. */
  cuenta: string | null;
  subcategoria: string | null;
  nota: string;
  /** El día del registro. */
  fecha: string;
}
export interface PagoParecido {
  id: string;
  nombre: string;
  monto: number;
  divisa: string;
  proxima: string | null;
}

export interface ParaRecurrente {
  registro: PagoDesdeRegistro;
  /** Un pago planificado que ya cubre este registro. */
  parecido: PagoParecido | null;
}
export const verRecurrente = (registro: string): Promise<ParaRecurrente> => postJson("/api/movimientos/recurrente/ver", { registro });
/** Crea el pago con el registro como su primer pago. */
export const guardarRecurrente = (registro: string, datos: DatosPago): Promise<Guardado> => postJson("/api/movimientos/recurrente", { registro, ...datos });
export const vincularAPago = (registro: string, pago: string): Promise<{ id: string; nombre: string }> => postJson("/api/movimientos/vincular", { registro, pago });

// ─── Varios registros a la vez (YAL-849, web9_09) ───────────────────────────────────────────────────────────────

/** Por qué los elegidos no admiten un cambio. */
export type MotivoDeBloqueo = "transferencia_cuenta" | "transferencia_categoria" | "transferencia_monto" | "grupo" | "receta";

/** Qué tienen hoy los registros elegidos y qué se les puede cambiar. */
export interface LoElegido {
  n: number;
  /** Los valores distintos: con uno solo, lo comparten todos. `null`: sin cuenta o sin categoría. */
  cuentas: (string | null)[];
  subcategorias: (string | null)[];
  nota: { igual: true; valor: string | null } | { igual: false };
  /** El monto que comparten, sin signo; `null` si difieren o van en monedas distintas. */
  monto: number | null;
  divisas: string[];
  /** Las monedas de los gastos de grupo que pagaste tú: solo se mueven a una cuenta en esa moneda. */
  divisas_de_grupo: string[];
  lado: "gasto" | "ingreso" | null;
  etiquetas: { todas: string[]; algunas: string[] };
  bloqueos: Record<"cuenta" | "subcategoria" | "etiquetas" | "nota" | "monto", MotivoDeBloqueo | null>;
}

export interface CambiosDeVarios {
  cuenta?: string;
  subcategoria?: string;
  poner?: string[];
  quitar?: string[];
  /** «» borra la nota de todos. */
  nota?: string;
  monto?: number;
}

/** Lo que devuelve la edición para poder deshacerla. */
export type ParaDeshacer = { id: string; seq: number; campos: Record<string, unknown> }[];

/** Cuántos caben en una petición. */
export const VARIOS_MAX = 1000;

export const verVarios = (ids: readonly string[]): Promise<LoElegido> => postJson("/api/movimientos/varios/ver", { ids });
export const editarVarios = (ids: readonly string[], cambios: CambiosDeVarios): Promise<{ cambiados: number; deshacer: ParaDeshacer }> =>
  postJson("/api/movimientos/varios/editar", { ids, cambios });
export const deshacerVarios = (registros: ParaDeshacer): Promise<{ devueltos: number; saltados: number }> => postJson("/api/movimientos/varios/deshacer", { registros });

/** Borra los que haya, de mil en mil. Uno solo va por la función de siempre. */
export async function borrarRegistros(ids: readonly string[], devoluciones?: QueHacerConEllas): Promise<void> {
  if (ids.length === 1) {
    await borrarMovimiento(ids[0]!, devoluciones).catch((err: unknown) => {
      // Se borró en otro aparato mientras esperaba: ya está hecho.
      if (!(err instanceof ApiError && err.status === 404)) throw err;
    });
    return;
  }
  for (let i = 0; i < ids.length; i += VARIOS_MAX) await postJson("/api/movimientos/varios/borrar", { ids: ids.slice(i, i + VARIOS_MAX), devoluciones });
}

// ─── Favoritos (paridad 3/9, web7_01) ─────────────────────────────────────────────────────────────────────────

/** Un favorito: la plantilla de un gasto, ingreso o transferencia de siempre (`FavoritePayment` de la app). */
export interface Favorito {
  id: string;
  nombre: string;
  tipo: "gasto" | "ingreso" | "transferencia";
  /** `null`: sin monto (se escribe al usarlo). */
  importe: number | null;
  nota: string | null;
  cuenta: string | null;
  /** Solo en transferencias: la cuenta de destino. */
  destino: string | null;
  subcategoria: string | null;
  etiquetas: string[];
  /** La naturaleza elegida a mano (`esencial`, `prioritaria`, `opcional`, `sin_clasificacion`); `null`: la de la categoría. */
  naturaleza: string | null;
  divisa: string | null;
  orden: number;
}

/** Lo que se cambia de un favorito. Sin `id`, uno nuevo (nombre y tipo obligatorios). `null` quita el valor. */
export interface DatosFavorito {
  id?: string;
  nombre?: string;
  tipo?: Favorito["tipo"];
  importe?: number | null;
  nota?: string | null;
  cuenta?: string | null;
  destino?: string | null;
  subcategoria?: string | null;
  etiquetas?: string[];
  naturaleza?: string | null;
  divisa?: string | null;
  orden?: number;
}

/** Los favoritos, en el orden de la app. */
export function listarFavoritos(): Promise<{ favoritos: Favorito[] }> {
  return postJson("/api/favoritos/listar", {});
}

export function guardarFavorito(datos: DatosFavorito): Promise<{ id: string; creado?: boolean; sin_cambios?: boolean }> {
  return postJson("/api/favoritos/guardar", datos);
}

export function borrarFavorito(id: string): Promise<{ id: string; borrado: boolean }> {
  return postJson("/api/favoritos/borrar", { id });
}

/**
 * Lo que cambia entre dos órdenes: `{id, orden}` de cada favorito que queda en otra posición. Los de la app pueden traer
 * órdenes repetidos o con huecos: aquí se renumeran 0, 1, 2… y solo viajan los que cambian.
 */
export function cambiosDeOrden(antes: readonly Favorito[], despues: readonly Favorito[]): { id: string; orden: number }[] {
  const previo = new Map(antes.map((f) => [f.id, f.orden]));
  return despues.flatMap((f, i) => (previo.get(f.id) === i ? [] : [{ id: f.id, orden: i }]));
}

/** Mueve el favorito `id` una posición arriba (-1) o abajo (+1). Fuera de los bordes, la misma lista. */
export function moverFavorito(lista: readonly Favorito[], id: string, paso: -1 | 1): Favorito[] {
  const i = lista.findIndex((f) => f.id === id);
  const j = i + paso;
  if (i < 0 || j < 0 || j >= lista.length) return [...lista];
  const out = [...lista];
  [out[i], out[j]] = [out[j]!, out[i]!];
  return out;
}

/** Lleva el favorito `id` a la posición `a` (arrastrarlo). Fuera de la lista, al borde. */
export function llevarFavorito(lista: readonly Favorito[], id: string, a: number): Favorito[] {
  const suyo = lista.find((f) => f.id === id);
  if (!suyo) return [...lista];
  const out = lista.filter((f) => f.id !== id);
  out.splice(Math.max(0, Math.min(out.length, a)), 0, suyo);
  return out;
}

/** Los favoritos que ofrece la fila de Nuevo registro: solo los del tipo elegido (decisión 69 de la revisión 2.3). */
export function favoritosDelTipo(lista: readonly Favorito[], tipo: Favorito["tipo"]): Favorito[] {
  return lista.filter((f) => f.tipo === tipo);
}

/**
 * Un favorito se registra en un toque si trae monto, una cuenta viva (no archivada) y su categoría; una transferencia, en vez de
 * la categoría, un destino vivo y distinto. Si no, solo rellena el formulario.
 */
export function listoParaRegistrar(f: Favorito, cuentas: readonly { id: string; archivada: boolean }[]): boolean {
  const viva = (id: string | null) => !!id && cuentas.some((c) => c.id === id && !c.archivada);
  if (f.importe === null || f.importe <= 0 || !viva(f.cuenta)) return false;
  if (f.tipo === "transferencia") return viva(f.destino) && f.destino !== f.cuenta;
  return !!f.subcategoria;
}

/**
 * El registro de hoy que crea «Registrar ahora». La nota es la del favorito o, sin ella, su nombre: un registro hecho en
 * un toque se reconoce en la lista. La divisa, la del favorito o la de la cuenta. Las etiquetas del favorito viajan.
 * `null` si no está listo (`listoParaRegistrar`).
 */
export function registroDeFavorito(
  f: Favorito,
  cuentas: readonly { id: string; nombre: string; archivada: boolean; divisa: string | null }[],
  hoy: string,
  textos: { transferenciaA: (x: string) => string; transferenciaDe: (x: string) => string },
): DatosRegistro | null {
  if (!listoParaRegistrar(f, cuentas)) return null;
  const cuenta = cuentas.find((c) => c.id === f.cuenta)!;
  const nota = (f.nota ?? "").trim() || f.nombre.trim();
  if (f.tipo === "transferencia") {
    const destino = cuentas.find((c) => c.id === f.destino)!;
    return {
      tipo: "transferencia",
      importe: f.importe!,
      cuenta: cuenta.id,
      cuenta_destino: destino.id,
      importe_destino: null,
      nota,
      nota_salida: textos.transferenciaA(destino.nombre),
      nota_entrada: textos.transferenciaDe(cuenta.nombre),
      fecha: hoy,
    };
  }
  return {
    tipo: f.tipo,
    importe: f.importe!,
    divisa: f.divisa ?? cuenta.divisa,
    cuenta: cuenta.id,
    subcategoria: f.subcategoria,
    nota,
    fecha: hoy,
    ...(f.etiquetas.length > 0 ? { etiquetas: f.etiquetas } : {}),
    ...(f.tipo === "gasto" && f.naturaleza ? { necesidad: f.naturaleza } : {}),
  };
}

/**
 * Lo que cambió entre el favorito guardado y el formulario: solo eso viaja, para no pisar con el mismo valor lo que el
 * iPhone haya cambiado a la vez en otra columna. Sin `antes`, todo (uno nuevo).
 */
export function cambiosDeFavorito(antes: Favorito | null, ahora: Omit<DatosFavorito, "id">): DatosFavorito {
  if (!antes) return { ...ahora };
  const out: DatosFavorito = { id: antes.id };
  for (const k of Object.keys(ahora) as (keyof typeof ahora)[]) {
    const a = antes[k as keyof Favorito];
    const b = ahora[k];
    const igual = Array.isArray(a) && Array.isArray(b) ? a.length === b.length && a.every((x, i) => x === b[i]) : (a ?? null) === (b ?? null);
    if (!igual) (out as Record<string, unknown>)[k] = b;
  }
  return out;
}

// ─── La Bandeja directo en la nube (escritura directa, parte 3) ───────────────────────────────────────────────

/** Lo que la Bandeja manda para aprobar un borrador: lo que el registro tendrá. Sin `nota`, la del borrador. */
export interface AprobacionBorrador {
  tipo: "gasto" | "ingreso";
  /** Siempre en positivo: el signo lo pone el Worker. */
  importe: number;
  cuenta: string;
  /** Falta solo en una devolución: la pone su gasto. */
  subcategoria?: string;
  /** El gasto al que devuelve este ingreso, y el idioma en el que se nombra. */
  devolucion_de?: string;
  idioma?: string;
  /** «AAAA-MM-DD». */
  fecha: string;
  nota?: string;
  /** Sus ids. Sin ellas, las del borrador. */
  etiquetas?: string[];
  /** La puesta a mano; sin ella, la de su categoría. */
  necesidad?: string;
  /** Las elegidas aquí; `null`: de una vez. Sin ellas, las que trajo el borrador. */
  cuotas?: { cuotas: number; tea: number; gracia: number } | null;
}

/** Los 4 últimos dígitos del aviso del banco, en esa cuenta. */
export function guardarDigitos(id: string, cuenta: string): Promise<{ cuenta: string }> {
  return postJson("/api/bandeja/digitos", { id, cuenta });
}

/** Crea el registro y saca el borrador de pendientes, en un solo paso. */
export function aprobarBorrador(id: string, datos: AprobacionBorrador, aunqueSeParezca = false): Promise<{ id: string; registro: string }> {
  return postJson("/api/bandeja/aprobar", { id, ...datos, ...(aunqueSeParezca ? { aunqueSeParezca } : {}) });
}

/** El registro parecido por el que no se guardó (409 `duplicado`), o `null` si falló por otra cosa. */
export function parecidoDe(err: unknown): YaRegistrado | null {
  return err instanceof ApiError && err.body.error === "duplicado" ? (err.body.registro as YaRegistrado) : null;
}

/** Solo lo que cambió. `null` en cuenta o subcategoría: sin ella. */
export interface CambiosBorrador {
  tipo?: "gasto" | "ingreso";
  importe?: number;
  cuenta?: string | null;
  subcategoria?: string | null;
  fecha?: string;
  nota?: string;
  etiquetas?: string[];
}

export function editarBorrador(id: string, cambios: CambiosBorrador): Promise<{ id: string; sin_cambios?: boolean }> {
  return postJson("/api/bandeja/editar", { id, ...cambios });
}

// ─── Un pendiente de grupo, una transferencia y llevar uno a un grupo (YAL-852) ───────────────────────────────

/** Lo que hace falta para completar un pendiente de grupo. */
export function opcionesDeGrupo(id: string): Promise<OpcionesDeGrupo> {
  return postJson("/api/bandeja/grupo", { id });
}

/** `ya`: ese gasto o ese pago ya estaba en tus cuentas, y solo se quitó el pendiente. */
type HechoDeGrupo = Promise<{ id: string; ya?: boolean }>;

export function completarDeGrupo(id: string, datos: { cuenta?: string; subcategoria?: string; visto?: number }): HechoDeGrupo {
  return postJson("/api/bandeja/grupo/completar", { id, ...datos });
}

/** «¿Ya lo apuntaste?»: `registro` pasa a ser el de ese gasto. */
export function enlazarDeGrupo(id: string, registro: string, visto: number): HechoDeGrupo {
  return postJson("/api/bandeja/grupo/enlazar", { id, registro, visto });
}

/** Ajustar el registro al monto nuevo, o dejarlo como está. */
export function montoDeGrupo(id: string, ajustar: boolean, visto: number): HechoDeGrupo {
  return postJson("/api/bandeja/grupo/monto", { id, ajustar, visto });
}

/** Antes de crear el gasto: ¿el pendiente sigue ahí? Da el id del gasto, siempre el mismo para ese pendiente. */
export function prepararParaGrupo(id: string, grupo: string): Promise<{ gasto: string }> {
  return postJson("/api/bandeja/a-grupo", { id, grupo });
}

/** El gasto ya está creado en el grupo: el pendiente se va. */
export function llevarAGrupo(id: string, grupo: string, gasto: string): Promise<{ id: string }> {
  return postJson("/api/bandeja/a-grupo", { id, grupo, gasto });
}

/** `cuenta`: de donde sale. `importe`: el del borrador, en la moneda de su cuenta. */
export interface TransferenciaDeBorrador {
  importe: number;
  cuenta: string;
  cuenta_destino: string;
  fecha: string;
  nota?: string;
  etiquetas?: string[];
}

/** `pareja`: el pendiente que es la otra parte, o «distinta» si se contestó que no. */
export function transferirBorrador(id: string, datos: TransferenciaDeBorrador & { nota_salida: string; nota_entrada: string }, pareja?: string, aunqueSeParezca = false): Promise<{ id: string; pareja?: string }> {
  return postJson("/api/bandeja/transferir", { id, ...datos, ...(pareja ? { pareja } : {}), ...(aunqueSeParezca ? { aunqueSeParezca } : {}) });
}

export interface OtraParte {
  id: string;
  importe: number;
  divisa: string;
  cuenta: string;
}

/** La otra parte de la transferencia, si también está en la Bandeja (409 `otra_parte`). */
export function otraParteDe(err: unknown): OtraParte | null {
  return err instanceof ApiError && err.body.error === "otra_parte" ? (err.body.pareja as OtraParte) : null;
}

/** Lo deja descartado (pasa a Archivados, como en el iPhone). */
export function descartarBorrador(id: string): Promise<{ id: string }> {
  return postJson("/api/bandeja/descartar", { id });
}

/** «Volver a pendientes», desde Archivados. */
export function devolverBorrador(id: string): Promise<{ id: string }> {
  return postJson("/api/bandeja/devolver", { id });
}

/** «Eliminar para siempre», desde Archivados. */
export function eliminarBorrador(id: string): Promise<{ id: string }> {
  return postJson("/api/bandeja/eliminar", { id });
}

/** «Es el mismo»: `llega` pasa a ser parte de `sostiene`. */
export function unirBorradores(sostiene: string, llega: string): Promise<{ id: string; unido: string }> {
  return postJson("/api/bandeja/unir", { sostiene, llega });
}

/** «Sí, es ese pago». */
export function esEsePago(id: string, pago: string): Promise<{ id: string; unido: string }> {
  return postJson("/api/bandeja/es-pago", { id, pago });
}

/** Cada fuente vuelve como un pendiente aparte. */
export function separarBorrador(id: string): Promise<{ id: string; separados: { id: string; importe: number | null }[] }> {
  return postJson("/api/bandeja/separar", { id });
}

// ─── Cuentas, categorías, subcategorías y etiquetas directo en la nube (escritura directa, parte 4) ────────────

/** Los días y el límite de una tarjeta de crédito. `corte: null`: sin día de corte; `limite: null`: sin límite. */
export interface DatosTarjeta {
  corte?: number | null;
  pago?: number;
  aviso?: boolean;
  dias_antes?: 0 | 1 | 3 | 5;
  limite?: number | null;
}

/** Al crear: nombre y divisa obligatorios. Al editar, solo lo que cambia (la divisa ya no se cambia). */
export interface DatosCuenta {
  nombre?: string;
  tipo?: string;
  divisa?: string;
  color?: string;
  icono?: string;
  excluida?: boolean;
  /** El número de la cuenta; «» lo quita. */
  numero?: string;
  tarjeta?: DatosTarjeta;
  /** Solo al crear (YAL-596): el saldo inicial, con su signo. 0 o sin él, no se escribe. */
  saldo?: number;
  /** El idioma de la página, para la nota del saldo inicial («Saldo inicial»). */
  idioma?: string;
}

/** `/api/cuentas/editable`: lo que el formulario de la página necesita para editar una cuenta. */
export interface CuentaEditable {
  id: string;
  nombre: string;
  tipo: string;
  divisa: string;
  color: string | null;
  icono: string | null;
  excluida: boolean;
  archivada: boolean;
  /** Una línea en otra divisa de una tarjeta: no lleva límite ni días propios. */
  es_linea: boolean;
  /** No se edita ni se archiva (la crea el puente de Grupos). */
  de_sistema: boolean;
  tarjeta: { corte: number | null; pago: number | null; aviso: boolean; dias_antes: number; limite: number | null };
  /** Sus últimos 4 dígitos eligen la cuenta al leer capturas y avisos. */
  numero: string | null;
  /** Las reglas de captura: qué pagos leídos van a esta cuenta. */
  reglas: Regla[];
  /** «Otras divisas» de una tarjeta. */
  divisas: {
    /** La tarjeta de la que es línea. */
    linea_de: { id: string; nombre: string } | null;
    /** Dice ser línea de una tarjeta que no puede agruparla: se ve suelta, y lo primero es desvincularla. */
    rota: boolean;
    /** Se le puede añadir o vincular otra divisa. */
    puede: boolean;
    lineas: { id: string; nombre: string; divisa: string }[];
    ocupadas: string[];
    /** Las que se podrían vincular y, detrás, las que no, con su motivo. */
    candidatas: { id: string; nombre: string; divisa: string; motivo: NoSeVincula | null }[];
  };
}

export interface Guardado {
  id: string;
  creada?: boolean;
  sin_cambios?: boolean;
  /** Al crear con saldo inicial: si se guardó. La cuenta se crea igual. */
  saldo?: "guardado" | "no_guardado";
}

export function guardarCuenta(id: string | null, datos: DatosCuenta): Promise<Guardado> {
  return postJson("/api/cuentas/guardar", id ? { id, ...datos } : datos);
}

// ─── Corregir el saldo, eliminar y cambiar la moneda (YAL-847, `worker/escrituraCuentas.ts`) ──────────────────────

/** `/api/cuentas/contenido`: el saldo de hoy de la cuenta y de cada una de sus líneas, y si su moneda se puede cambiar. */
export interface ContenidoDeCuenta {
  hoy: string;
  /**
   * La cuenta y, detrás, sus líneas en otra moneda. `partida`: con cuánto empezó; `con_partida`, si tiene ese registro; `vacia`,
   * si no tiene ninguno.
   */
  miembros: { id: string; nombre: string; divisa: string; saldo: number; partida: number; con_partida: boolean; vacia: boolean }[];
  moneda: {
    /** Es una línea de una tarjeta: su moneda no cambia. */
    linea: boolean;
    /** Lo que no se puede convertir. Vacío: se puede cambiar. */
    bloqueos: ("transfer" | "group" | "settlement")[];
    /** Las monedas de sus líneas: la tarjeta no puede pasar a ellas. */
    ocupadas: string[];
  };
}

export type DestinoDeCuenta = { id: string; nombre: string; divisa: string } & (
  /** `saldo` es `null` si la cuenta tiene más registros de los que se leen: no se enseña una cifra a medias. */
  | { puede: true; saldo: { antes: number; despues: number } | null; convierte: boolean; quitadas: number }
  | { puede: false; motivo: "moneda" | "tasas" }
);

/** `/api/cuentas/eliminar/ver`: lo que hay dentro y qué se puede hacer con ello. */
export interface EliminacionDeCuenta {
  /** Lo que la persona vio: si cambia antes de confirmar, no se toca nada. */
  huella: string;
  nombre: string;
  divisa: string;
  saldo: number;
  vacia: boolean;
  registros: number;
  pagos: number;
  favoritos: number;
  pendientes: number;
  presupuestos: number;
  presupuestos_solo_esta: number;
  /** `false`: tiene registros de Grupos, que solo se mueven. */
  puede_borrar: boolean;
  con_transferencias: boolean;
  destinos: DestinoDeCuenta[];
}

/** `/api/cuentas/moneda/ver`: cómo quedaría la cuenta en la moneda `a`. */
export interface CambioDeMoneda {
  huella: string;
  de: string;
  a: string;
  /** Días sin tipo de cambio: con alguno no se puede convertir. */
  faltan: number;
  registros: number;
  pendientes: number;
  planes: { nombre: string; de: number; divisa: string; a: number }[];
  planes_aproximados: boolean;
  /** `null`: sin registros que convertir. */
  saldo: { antes: number; despues: number } | null;
  con_partida: boolean;
}

export const contenidoDeCuenta = (id: string): Promise<ContenidoDeCuenta> => postJson("/api/cuentas/contenido", { id });

/** Corrige el saldo a `objetivo`. `vi`: el que se enseñó; si ya no es ese, 409 `conflicto`. */
export function corregirSaldo(d: { id: string; modo: "ajuste" | "partida"; objetivo: number; vi: number; fecha?: string; nota?: string; idioma: string }): Promise<{ id: string; saldo?: number; sin_cambios?: boolean }> {
  return postJson("/api/cuentas/saldo", d);
}

/** Los registros que se quedaron sin cuenta (web9_30) y qué pasa al moverlos a cada una. */
export interface RegistrosSinCuenta {
  huella: string;
  n: number;
  /** Los más recientes. `nombre`: `null` sin nota ni categoría. */
  registros: { id: string; nombre: string | null; dia: string | null; importe: number; divisa: string }[];
  destinos: { id: string; nombre: string; divisa: string; quedan: number; /** Los que cambian de moneda. */ convierte: number; /** Transferencias en otra moneda: pasan sin convertir. */ tal_cual: number; /** Transferencias que quedarían dentro de la cuenta. */ quitadas: number; faltan_tasas: boolean }[];
}
export const verSinCuenta = (): Promise<RegistrosSinCuenta> => postJson("/api/movimientos/sin-cuenta/ver", {});
export const moverSinCuenta = (a: { id: string; divisa: string }, huella: string): Promise<{ movidos: number }> => postJson("/api/movimientos/sin-cuenta/mover", { a: a.id, divisa: a.divisa, huella });

export const verEliminacion = (id: string): Promise<EliminacionDeCuenta> => postJson("/api/cuentas/eliminar/ver", { id });
/** Con `a`, mueve todo a esa cuenta, en la moneda que se enseñó; con `null`, borra sus registros. */
export const eliminarCuenta = (id: string, a: { id: string; divisa: string } | null, huella: string): Promise<{ id: string }> =>
  postJson("/api/cuentas/eliminar", { id, a: a?.id ?? null, ...(a ? { divisa: a.divisa } : {}), huella });
export const verCambioDeMoneda = (id: string, divisa: string): Promise<CambioDeMoneda> => postJson("/api/cuentas/moneda/ver", { id, divisa });
export const cambiarMoneda = (id: string, divisa: string, huella: string): Promise<{ id: string; divisa: string }> => postJson("/api/cuentas/moneda", { id, divisa, huella });

/** Archiva (o saca del archivo) una o varias cuentas. No se borran: sus registros siguen ahí. Sacarlas: caben todas o no sale ninguna. */
export function archivarCuentas(ids: readonly string[], archivada: boolean): Promise<{ archivada: boolean }> {
  return postJson("/api/cuentas/archivar", { ids, archivada });
}

// ─── El orden, «Tu dinero hoy», el diseño y las otras divisas (YAL-869, `worker/escrituraTarjetas.ts`) ─────────────

export const ordenarCuentas = (orden: readonly string[]): Promise<{ ordenadas: number }> => postJson("/api/cuentas/orden", { orden });
/** Si una cuenta es dinero para usar («Tu dinero hoy»). */
export const sumarEnTuDinero = (id: string, suma: boolean): Promise<{ id: string; suma: boolean }> => postJson("/api/cuentas/dinero", { id, suma });
/** `null`: su diseño original. */
export const guardarDiseno = (id: string, diseno: Diseno | null): Promise<{ id: string }> => postJson("/api/cuentas/diseno", { id, diseno });
export const anadirLinea = (tarjeta: string, divisa: string, saldo: number, idioma: string): Promise<Guardado> => postJson("/api/cuentas/linea", { tarjeta, divisa, saldo, idioma });
export const vincularLinea = (tarjeta: string, cuenta: string): Promise<{ id: string }> => postJson("/api/cuentas/vincular", { tarjeta, cuenta });
export const separarLinea = (cuenta: string): Promise<{ id: string }> => postJson("/api/cuentas/separar", { cuenta });

export interface DatosCategoria {
  nombre?: string;
  color?: string;
  icono?: string;
  /** Solo al crear. */
  ingreso?: boolean;
  /** Solo al crear, y obligatoria: una categoría nace con su primera subcategoría. */
  subcategoria?: { nombre: string };
  oculta?: boolean;
}

export function guardarCategoria(id: string | null, datos: DatosCategoria): Promise<Guardado> {
  return postJson("/api/categorias/guardar", id ? { id, ...datos } : datos);
}

/** Las categorías en el orden nuevo (todas las de la lista que se ordena). */
export function ordenarCategorias(orden: string[]): Promise<{ ordenadas: number }> {
  return postJson("/api/categorias/guardar", { orden });
}

export interface DatosSubcategoria {
  nombre?: string;
  /** Solo al crear. */
  categoria?: string;
  necesidad?: Necesidad;
  icono?: string;
  oculta?: boolean;
}

export function guardarSubcategoria(id: string | null, datos: DatosSubcategoria): Promise<Guardado> {
  return postJson("/api/subcategorias/guardar", id ? { id, ...datos } : datos);
}

export function ordenarSubcategorias(categoria: string, orden: string[]): Promise<{ ordenadas: number }> {
  return postJson("/api/subcategorias/guardar", { categoria, orden });
}

export interface DatosEtiqueta {
  nombre?: string;
  color?: string;
  icono?: string;
  activa?: boolean;
}

export function guardarEtiqueta(id: string | null, datos: DatosEtiqueta): Promise<Guardado> {
  return postJson("/api/etiquetas/guardar", id ? { id, ...datos } : datos);
}

/** Las etiquetas activas en su orden nuevo. */
export function ordenarEtiquetas(orden: string[]): Promise<{ ordenadas: number }> {
  return postJson("/api/etiquetas/guardar", { orden });
}

// ─── Eliminar categorías y etiquetas (YAL-848, `worker/escrituraEliminarCatalogos.ts`) ────────────────────────────

export interface DestinoDeCategoria {
  id: string;
  nombre: string;
  subcategorias: { id: string; nombre: string }[];
}

/** `/api/categorias/eliminar/ver`: lo que cuelga de una categoría o subcategoría y a dónde se puede mover. */
export interface EliminacionDeCategoria {
  nombre: string;
  /** De sistema, o guarda los ajustes de saldo o las transferencias: no se elimina. */
  protegida: boolean;
  registros: number;
  /** Tiene registros de Grupos o transferencias: no se borran desde aquí. */
  solo_mover: boolean;
  pagos: number;
  favoritos: number;
  pendientes: number;
  presupuestos: number;
  /** Presupuestos que solo contaban esto. */
  presupuestos_solo: number;
  /** Los registros que la persona vio: si cambian antes de borrarlos, no se toca nada. */
  huella: string;
  /** Solo una subcategoría: se puede mover a «Sin asignar», que se crea si no existe. */
  sin_asignar: boolean;
  destinos: DestinoDeCategoria[];
}

export type QueSeElimina = { tipo: "categoria" | "subcategoria"; id: string };
export const verEliminacionDeCategoria = (q: QueSeElimina, idioma: string): Promise<EliminacionDeCategoria> => postJson("/api/categorias/eliminar/ver", { ...q, idioma });
/** `a`: el id de una subcategoría o `sin_asignar`. */
export const eliminarCategoria = (q: QueSeElimina, como: { modo: "vacia" } | { modo: "mover"; a: string; idioma: string } | { modo: "borrar"; huella: string }): Promise<{ id: string }> =>
  postJson("/api/categorias/eliminar", { ...q, ...como });
export const verEliminacionDeEtiqueta = (id: string): Promise<{ registros: number }> => postJson("/api/etiquetas/eliminar/ver", { id });
export const eliminarEtiqueta = (id: string): Promise<{ id: string }> => postJson("/api/etiquetas/eliminar", { id });

/** Mueve el elemento `i` una posición arriba (`-1`) o abajo (`1`). Fuera de la lista, la misma. */
export function mover<T>(lista: readonly T[], i: number, paso: -1 | 1): T[] {
  const j = i + paso;
  if (i < 0 || i >= lista.length || j < 0 || j >= lista.length) return [...lista];
  const out = [...lista];
  [out[i], out[j]] = [out[j]!, out[i]!];
  return out;
}

// ─── Presupuestos, metas de ahorro y pagos planificados directo en la nube (escritura directa, parte 5) ─────────

/** `/api/planificacion/editable?tipo=…`: lo que los formularios necesitan para editar, con ids y días (AAAA-MM-DD) tal cual. */
/** Cómo se fija el límite de un presupuesto mensual. */
export type ReglaPresupuesto = "fijo" | "segun_ingresos" | "segun_gasto";

export interface PresupuestoEditable {
  id: string;
  nombre: string;
  limite: number;
  divisa: string;
  periodo: string;
  desde: string | null;
  hasta: string | null;
  cuentas: string[];
  subcategorias: string[];
  etiquetas: string[];
  naturalezas: string[];
  regla: ReglaPresupuesto;
  /** El porcentaje de «según lo que ganas»; `null` en las otras. */
  porcentaje: number | null;
  activo: boolean;
  /** «Contar mi parte de los gastos de grupo» (`include_shared_expenses`). */
  con_grupos: boolean;
  /** Los porcentajes en los que avisa, en orden; vacío: sin alertas. */
  alertas: number[];
}

export interface MetaEditable {
  id: string;
  nombre: string;
  objetivo: number;
  mensual: number;
  fecha: string | null;
  color: string | null;
  divisa: string;
  cuentas: string[];
  /** La historia de movimientos no se lee: «Agregar» y «Retirar» se hacen en el iPhone. */
  movimientos_ilegibles: boolean;
}

export interface PagoEditable {
  id: string;
  nombre: string;
  monto: number;
  divisa: string;
  tipo: "expense" | "income";
  cuenta: string | null;
  subcategoria: string | null;
  nota: string;
  recurrente: boolean;
  frecuencia: string;
  cada: number;
  fecha: string | null;
  hasta: string | null;
  /** En qué días se repite: el del mes, los de la semana (1 = domingo … 7 = sábado) y la fecha anual. */
  dia_del_mes: number | null;
  dias_semana: number[];
  mes_anual: number | null;
  dia_anual: number | null;
  activo: boolean;
  suscripcion: boolean;
  /** Cambia cada vez: el monto es una estimación. */
  variable: boolean;
  aviso_el_dia: boolean;
  /** 0, ninguno. */
  aviso_dias_antes: number;
  etiquetas: string[];
  /** El logo elegido (`none`, ninguno); `null`, el automático. */
  logo: string | null;
  foto: string | null;
  /** El reparto con el grupo. A cada persona la nombra el id que usa la app (`memberRefResolver` lo pasa a su clave). */
  compartido: { grupo: string; total: number; tipo: TipoDeReparto; participantes: string[]; valores: Record<string, number> } | null;
  /** Préstamo o venta en cuotas: se cambia en Cuotas. */
  bloqueado: boolean;
}


/** Al crear: nombre, límite y divisa. Al editar, solo lo que cambia. `desde` y `hasta` solo en un período único. */
export interface DatosPresupuesto {
  nombre?: string;
  limite?: number;
  divisa?: string;
  periodo?: "weekly" | "monthly" | "yearly" | "unique";
  desde?: string;
  hasta?: string;
  cuentas?: string[];
  subcategorias?: string[];
  etiquetas?: string[];
  naturalezas?: Necesidad[];
  regla?: ReglaPresupuesto;
  /** De 1 a 100; solo con «según lo que ganas». */
  porcentaje?: number;
  activo?: boolean;
  con_grupos?: boolean;
  /** De 1 a 100; vacío, sin alertas. Al crear sin decirlo, 75 y 100. */
  alertas?: number[];
}

/** `avisos_encendidos`, al crear uno con alertas: si el interruptor general quedó encendido, sin el que el iPhone no avisa. */
export function guardarPresupuesto(id: string | null, datos: DatosPresupuesto): Promise<Guardado & { avisos_encendidos?: boolean }> {
  return postJson("/api/presupuestos/guardar", id ? { id, ...datos } : datos);
}

/** Enciende o apaga «Alertas de presupuesto». Devuelve cómo quedó: puede ganar un cambio posterior del iPhone. */
export function guardarAlertasDePresupuesto(encendidas: boolean): Promise<{ encendidas: boolean }> {
  return postJson("/api/presupuestos/alertas", { encendidas });
}

/** Pone o quita la estrella de uno: entra al final del orden. */
export function marcarFavoritoDePresupuesto(id: string, favorito: boolean): Promise<{ ids: string[] }> {
  return postJson("/api/presupuestos/favoritos", { id, favorito });
}

/** Los presupuestos con estrella, en su orden: los del Panel y el widget. */
export function guardarFavoritosDePresupuesto(ids: readonly string[]): Promise<{ ids: string[] }> {
  return postJson("/api/presupuestos/favoritos", { ids });
}

/** Al crear: nombre, objetivo y cuentas (la divisa es la de la primera). `fecha: null` quita la fecha. */
export interface DatosMeta {
  nombre?: string;
  objetivo?: number;
  mensual?: number;
  fecha?: string | null;
  color?: string;
  cuentas?: string[];
  /** Solo al crear: lo que aparta de lo que ya hay en cada cuenta, en la divisa de la cuenta. */
  inicial?: Record<string, number>;
}

export function guardarMeta(id: string | null, datos: DatosMeta): Promise<Guardado> {
  return postJson("/api/metas/guardar", id ? { id, ...datos } : datos);
}

/** «Agregar» o «Retirar» dinero de una meta en una de sus cuentas, en la divisa de la cuenta. */
export function moverEnMeta(id: string, tipo: "agregar" | "retirar", cuenta: string, monto: number): Promise<{ id: string; movida: true }> {
  return postJson("/api/metas/guardar", { id, mover: { tipo, cuenta, monto } });
}

/** Al crear: nombre, monto, divisa, cuenta y fecha. `subcategoria: null` y `hasta: null` las quitan. */
export interface DatosPago {
  nombre?: string;
  monto?: number;
  divisa?: string;
  tipo?: "expense" | "income";
  /** `null` la quita: solo en uno que se comparte con un grupo. */
  cuenta?: string | null;
  subcategoria?: string | null;
  nota?: string;
  recurrente?: boolean;
  frecuencia?: "daily" | "weekly" | "monthly" | "yearly";
  cada?: number;
  fecha?: string;
  hasta?: string | null;
  dia_del_mes?: number;
  dias_semana?: number[];
  mes_anual?: number;
  dia_anual?: number;
  activo?: boolean;
  suscripcion?: boolean;
  variable?: boolean;
  aviso_el_dia?: boolean;
  aviso_dias_antes?: number;
  etiquetas?: string[];
  logo?: string | null;
  foto?: string | null;
  /** Con las claves de los miembros; `monto` es el total. `null` deja de compartirlo. */
  compartido?: { grupo: string; divisa: string; tipo: TipoDeReparto; participantes: string[]; valores: Record<string, number> } | null;
}

/** Sube la foto propia de un pago (JPEG en base64) y devuelve con qué nombre se guarda. */
export function subirFotoDePago(foto: string): Promise<{ foto: string }> {
  return postJson("/api/pagos/foto", { foto });
}

/** Lleva al grupo el gasto de una fecha de un pago que se comparte. `total`: lo que costó esta vez. */
export function apuntarEnGrupo(id: string, dia: string, total?: number): Promise<{ id: string; dia: string; grupo: string; estado: "hecho" | "ya_estaba" }> {
  return postJson("/api/pagos/apuntar-en-grupo", { id, dia, ...(total === undefined ? {} : { total }) });
}

export function guardarPago(id: string | null, datos: DatosPago): Promise<Guardado> {
  return postJson("/api/pagos/guardar", id ? { id, ...datos } : datos);
}

/** Lo que contesta «Apuntarlo ahora», tal como lo pide deshacerlo. */
export interface PagoApuntado {
  id: string;
  registro: string;
  deshacer: { antes: object; despues: object; borrador: string | null };
}

/** «Apuntarlo ahora»: el registro de esa fecha. La cuenta y la subcategoría, solo si al pago le faltan. */
export const pagarFecha = (id: string, dia: string, monto: number, falta: { cuenta?: string; subcategoria?: string }): Promise<PagoApuntado> => postJson("/api/pagos/pagar", { id, dia, monto, ...falta });
export const deshacerPago = (p: PagoApuntado): Promise<{ id: string }> => postJson("/api/pagos/pagar/deshacer", { id: p.id, registro: p.registro, ...p.deshacer });
/** «Ya lo apunté»: ese registro pagó esa fecha. */
export const asociarAPago = (id: string, dia: string, registro: string): Promise<{ id: string }> => postJson("/api/pagos/asociar", { id, dia, registro });
/** «Ya no está pagado»: los registros de ese día se borran o se quedan sin el pago. */
export const soltarPago = (id: string, registro: string, borrar: boolean): Promise<{ id: string }> => postJson("/api/pagos/soltar", { id, registro, borrar });
export const saltarFecha = (id: string, dia: string, saltar: boolean): Promise<{ id: string }> => postJson("/api/pagos/saltar", { id, dia, saltar });

/** Cuánto se puede apartar de cada cuenta al crear una meta, en su divisa. */
export interface DisponibleEnCuenta {
  id: string;
  divisa: string;
  disponible: number;
  /** Cuántos dólares vale una unidad de su moneda, con la última tasa; `null` si no se sabe. */
  en_usd: number | null;
}
/** «Usar»: un gasto pagado con la meta. */
export const usarMeta = (id: string, datos: { cuenta: string; importe: number; fecha: string; nota?: string; subcategoria?: string }): Promise<{ id: string }> => postJson("/api/metas/usar", { id, ...datos });
/** De esta meta salió lo que la cuenta bajó de más. */
export const salioDeMeta = (id: string, cuenta: string): Promise<{ id: string; descontado: number }> => postJson("/api/metas/salio", { id, cuenta });
/** La TREA como fracción (0.045 es 4.5 %) y el día en que vence el plazo; `null` los quita. */
export const guardarTasa = (cuenta: string, trea: number | null, vence: string | null): Promise<{ id: string }> => postJson("/api/metas/tasa", { cuenta, trea, vence });
export const registrarInteres = (cuenta: string, importe: number, nota: string): Promise<{ id: string }> => postJson("/api/metas/interes", { cuenta, importe, nota });

/** Borra un presupuesto, una meta o un pago planificado (en la nube queda como borrado y el iPhone lo quita). */
export function borrarPlanificacion(que: "presupuestos" | "metas" | "pagos", id: string): Promise<{ id: string; borrada: true }> {
  return postJson(`/api/${que}/borrar`, { id });
}

/** Lo que el formulario necesita para editar (`/api/planificacion/editable`). */
export function leerEditable<T>(tipo: "presupuesto" | "meta" | "pago", id: string): Promise<T> {
  return getJson<T>(`/api/planificacion/editable?${new URLSearchParams({ tipo, id })}`);
}

// ─── Preferencias sincronizadas con el iPhone (paridad 7/9) ──────────────────────────────────────────────────

/**
 * Guarda una o varias preferencias de la lista blanca (`CLAVES_ESCRIBIBLES`), cada una con el texto que la app sabe leer.
 * El iPhone las baja en su siguiente sincronización. Los errores, con `motivoDeEscritura`.
 */
export function guardarPreferencias(prefs: Record<string, string>): Promise<{ guardadas: string[]; aplicadas: string[]; sin_guardar?: string[] }> {
  return postJson("/api/preferencias/guardar", { prefs });
}

/**
 * Por qué no se guardó, en una palabra que la página traduce (`tApuntar.noGuardado`):
 * - `campo:<nombre>`: un dato no vale (400 `entrada`);
 * - `reversa`: la cuenta está volviendo a iCloud y no admite cambios (409 `cuenta_en_reversa`);
 * - `apagada`: la escritura desde la web aún no está encendida (409 `escritura_apagada`);
 * - `solo_grupos`: una cuenta solo de Grupos (409);
 * - `no_existe`: ya no está (lo borró otro aparato);
 * - `no_permitido`: la nube no deja ese cambio (un gasto de grupo, el importe de una transferencia);
 * - `permiso`: la sesión no tiene permiso de escritura (403 `sin_permiso_de_escritura`): volver a entrar;
 * - `conflicto`, `limite`, `otro`.
 */
export function motivoDeEscritura(err: unknown): string {
  if (!(err instanceof ApiError)) return "otro";
  const e = err.body.error;
  if (e === "entrada" && typeof err.body.campo === "string") return `campo:${err.body.campo}`;
  const mapa: Record<string, string> = {
    cuenta_en_reversa: "reversa",
    escritura_apagada: "apagada",
    solo_grupos: "solo_grupos",
    no_existe: "no_existe",
    no_permitido: "no_permitido",
    sin_permiso_de_escritura: "permiso",
    conflicto: "conflicto",
    cambio: "cambio",
    duplicado: "duplicado",
    limite: "limite",
  };
  return (typeof e === "string" && mapa[e]) || "otro";
}

// ─── Formas de las respuestas (las del núcleo compartido, `shared-core/src/toolCore.ts`) ──────────────────────

export interface Cuenta {
  id: string;
  nombre: string;
  tipo: string | null;
  divisa: string | null;
  saldo: number;
  archivada: boolean;
  excluida_de_estadisticas: boolean;
  /** SF Symbol de la cuenta, ya con la regla de la app (`displayIconName`): nunca vacío. Se pinta con `simbolos.ts`. */
  icono: string;
  /** «#RRGGBB» o `null` (la app usa su índigo). */
  color: string | null;
  /** Una línea de una tarjeta con varias divisas: el id de su tarjeta. Solo en `/api/panel`. */
  linea_de?: string;
}

/** Necesidad de un registro, con los valores de la app (`SubcategoryNeed`). */
export type Necesidad = "esencial" | "prioritaria" | "opcional" | "sin_clasificacion";

export interface Movimiento {
  id: string;
  fecha: string | null;
  importe: number | null;
  divisa: string | null;
  importe_en_divisa_preferida: number | null;
  nota: string | null;
  tipo: "gasto" | "ingreso" | "transferencia" | "ajuste_de_saldo";
  categoria: string | null;
  subcategoria: string | null;
  cuenta: string | null;
  etiquetas: string[];
  gasto_de_grupo: boolean;
  categoria_id: string | null;
  subcategoria_id: string | null;
  cuenta_id: string | null;
  /** SF Symbol del círculo de la fila (el de la subcategoría o el de la categoría); `null`: el respaldo de la app. */
  icono: string | null;
  /** Color de la categoría, «#RRGGBB»; `null`: el índigo de la app. */
  color: string | null;
  /** `effectiveNeed` de la app. La fila de la app solo enseña la píldora si el registro tiene subcategoría. */
  necesidad: Necesidad;
  /** El color de cada una de `etiquetas`, en su orden; `null`: el índigo de siempre. */
  colores_de_etiquetas?: (string | null)[];
  /** La venta de un grupo que aún no te pagan, o ya pagada. */
  cobro?: "por_cobrar" | "cobrado" | null;
  /** La cuenta es la de Grupos: la fila nombra el grupo. */
  cuenta_de_sistema?: boolean;
  /** El grupo del que viene, en la lista de Registros. */
  grupo_id?: string | null;
  /** Un gasto con devoluciones: lo que te queda, en su divisa (YAL-931). */
  mi_parte?: { importe: number; aprox: boolean };
  /** Una devolución: de qué gasto es. */
  devolucion?: { gasto: string; nombre: string | null };
}

export interface Panel {
  cuentas: { cuentas: Cuenta[]; total: { divisa: string; importe: number; aproximado: boolean } };
  mes: {
    divisa: string;
    ingresos: number;
    gastos: number;
    aproximado: boolean;
    top_categorias_gasto: { categoria: string; importe: number; movimientos: number }[];
  };
  ultimos: { movimientos: Movimiento[] };
  /** Cuántos registros se quedaron sin cuenta al eliminar una. */
  sin_cuenta?: number;
}

export interface PaginaRegistros {
  movimientos: Movimiento[];
  siguiente_cursor: string | null;
  avisos: string[];
  /** La divisa de `importe_en_divisa_preferida` (lote 4: el total de cada día). */
  divisa_preferida?: string;
  /** Hoy y el primer día de la semana de la persona: con ellos se calculan los períodos (`periodos.ts`). */
  calendario?: Calendario;
  /** Con `exportar=1`: las celdas del archivo que la fila no trae (hora, tasa, reparto…), por registro. */
  columnas?: Record<string, ColumnasDelArchivo>;
  /** Con `id` y `detalle=1`: lo que el detalle de la app enseña y la fila no trae. */
  detalle?: DetalleRegistro | null;
}

/** «Te queda» con los filtros puestos, y lo gastado de cada día (`/api/registros/resumen`). */
export interface ResumenRegistros {
  divisa: string;
  ingresos: number;
  gastos: number;
  neto: number;
  aproximado: { ingresos: boolean; gastos: boolean; neto: boolean };
  registros: number;
  dias: Record<string, number>;
  /** Lo que entró cada día, con la misma regla. Falta en un Worker de antes de este lote. */
  entradas?: Record<string, number>;
  /** Cuántos registros se ven cada día. */
  cuantos?: Record<string, number>;
  sin_convertir: boolean;
  incompleto: boolean;
}

/** Lo que se puede elegir en los filtros (`/api/registros/filtros`): también lo archivado y lo oculto. */
export interface OpcionesRegistros {
  /** `sistema`: la de «Grupos», que no es tuya para mover dinero. */
  cuentas: { id: string; nombre: string; divisa: string | null; archivada: boolean; color: string | null; sistema?: boolean }[];
  categorias: Categoria[];
  etiquetas: { id: string; nombre: string }[];
  divisas: string[];
}

export interface Categoria {
  id: string;
  nombre: string;
  es_ingreso: boolean;
  oculta: boolean;
  /** SF Symbol y color guardados, crudos (`null` si no hay): cada pantalla de la app elige su respaldo. */
  icono: string | null;
  color: string | null;
  /** `naturaleza`: la necesidad que trae la subcategoría. */
  subcategorias: { id: string; nombre: string; oculta: boolean; icono: string | null; color: string | null; naturaleza?: string | null }[];
}

export interface Pendiente {
  sync_id: string;
  note: string | null;
  amount: number | string | null;
  date: string | null;
  cached_currency_code: string | null;
  cached_account_name: string | null;
  cached_subcategory_name: string | null;
  source_type_raw: string | null;
  evidence: string | null;
  created_at: string | null;
  needs_user_input: string[] | null;
}

export interface Enviado {
  id: string;
  enviado: number;
  tipo: "gasto" | "ingreso";
  importe: number;
  divisa: string;
  descripcion: string | null;
  fecha: string | null;
  cuenta: string | null;
  subcategoria: string | null;
}

export interface Bandeja {
  pendientes: Pendiente[];
  enviados: Enviado[];
}

export interface Sesion {
  id: string;
  navegador: string;
  sistema: string;
  ciudad: string | null;
  creada: number;
  ultimoUso: number;
  equipoCompartido: boolean;
  esta: boolean;
}

// ─── Lote 2: Estadísticas y Pagos planificados ─────────────────────────────────────────────────────────────────

export type PeriodoEst = "mes_actual" | "mes_pasado" | "anio_actual";

export interface Trozo {
  id: string | null;
  categoria: string | null;
  importe: number;
  porcentaje: number;
  movimientos: number;
}

export interface Estadisticas {
  periodo: PeriodoEst;
  resumen: {
    divisa: string;
    periodo: { desde: string; hasta: string };
    ingresos: number;
    gastos: number;
    neto: number;
    movimientos: number;
    variacion: { ingresos: number | null; gastos: number | null; neto: number | null; gasto_medio_diario: number | null };
    gasto_medio_diario: number;
    dias: number;
    top_categorias: Trozo[];
    gasto_mas_alto: { importe: number; nota: string | null; categoria: string | null; dia: string } | null;
    aproximado: { ingresos: boolean; gastos: boolean; neto: boolean };
    sin_categoria: number;
  };
  distribucion: { divisa: string; total: number; categorias: Trozo[] };
  tendencias: { mes: string; desde: string; hasta: string; ingresos: number; gastos: number; neto: number }[];
  incompleto: boolean;
}

export interface Cobro {
  id: string;
  nombre: string;
  dia: string;
  en_dias: number;
  importe: number;
  divisa: string;
  importe_en_divisa_preferida: number | null;
  movimiento: "gasto" | "ingreso";
  tipo: "suscripcion" | "recurrente" | "unico";
  frecuencia: string;
  cada: number;
  categoria: string | null;
  /** Lote 2b: ya pagado, con la regla de la lista del iPhone (`webapp/src/worker/paid.ts`). */
  pagado: boolean;
}

export interface Suscripcion {
  id: string;
  nombre: string;
  importe: number;
  divisa: string;
  frecuencia: string;
  cada: number;
  proximo_cobro: string | null;
  equivalente_mensual_en_divisa_preferida: number | null;
  categoria: string | null;
}

export interface Pagos {
  divisa: string;
  proximos: Cobro[];
  /** Lo que queda por pagar: los gastos de la lista que no están pagados. */
  total_gastos: number;
  pagados: number;
  suscripciones: Suscripcion[];
  suscripciones_mensual: number;
  aproximado: boolean;
  incompleto: boolean;
}

// ─── Grupos (lote 3, lectura): `webapp/src/worker/groups.ts` ────────────────────────────────────────────────────

export interface Dinero {
  divisa: string;
  importe: number;
}

export interface Banda {
  estado: "theyOweMe" | "iOwe" | "mixed" | "settled";
  teDeben: Dinero[];
  debes: Dinero[];
}

export interface GrupoTarjeta {
  id: string;
  nombre: string;
  icono: string | null;
  color: string | null;
  divisa: string | null;
  archivado: boolean;
  miembros: number;
  /** Solicitudes de entrada sin aprobar. */
  pendientes?: number;
  gastos: number;
  banda: Banda;
  personas: { nombre: string; sentido: "debes" | "teDebe"; importe: number; divisa: string }[];
  /** YAL-878: qué pasa con este en «Salir de todos mis grupos», y a quién se le deja si lo creaste tú. */
  salida?: "deuda" | "salir" | "eliminar" | "ceder" | "decidir";
  heredero?: { clave: string; nombre: string } | null;
}

/** Un grupo al que pediste entrar y aún no te dejan, o que dijo que no. */
export interface GrupoEnEspera {
  id: string;
  nombre: string;
  icono: string | null;
  color: string | null;
  estado: "espera" | "rechazada";
}

export interface GruposLista {
  resumen: {
    teDeben: Dinero[];
    debes: Dinero[];
    pagosPorConfirmar: number;
    /** Todo junto en tu moneda principal; `null` en una cuenta solo de Grupos, sin deudas o sin tasa. */
    neto?: { sentido: "teDeben" | "debes" | "aMano"; importe: number; divisa: string; estimado: boolean } | null;
    /** Lo pendiente en grupos archivados, que no entra en lo de arriba. */
    archivados?: { teDeben: Dinero[]; debes: Dinero[] };
  };
  grupos: GrupoTarjeta[];
  enEspera?: GrupoEnEspera[];
  incompleto: boolean;
  /** Paridad 5/9: el nombre con que te ven en tus grupos, para proponerlo al crear uno. */
  miNombre?: string | null;
  /** YAL-878: tu moneda principal, la que propone un grupo nuevo. `null` en una cuenta solo Grupos. */
  divisaPrincipal?: string | null;
}

export interface GrupoDetalle {
  id: string;
  nombre: string;
  divisa: string | null;
  archivado: boolean;
  incompleto: boolean;
  menosPagos: boolean;
  unaSolaMoneda: string | null;
  /** YAL-902: con «una sola moneda», lo que vale hoy 1 de cada divisa en la del grupo, para saldar en otra. */
  cambio?: Record<string, number> | null;
  /** El modo en que abre un gasto nuevo. */
  repartoPorDefecto?: string;
  /** `dueno`: quien creó el grupo, o a quien se lo dejaron. */
  miembros: { clave: string; nombre: string; rol: string; esTu: boolean; dueno?: boolean }[];
  /** Las claves de los miembros en el orden en que la app reparte: a los primeros les toca el céntimo que sobra. */
  ordenReparto: string[];
  /** Quienes ya no siguen: un gasto en el que participaron o que pagaron los conserva al editarlo. */
  salieron: { clave: string; nombre: string }[];
  /** Paridad 5/9 (opcionales: una respuesta anterior no los trae): solicitudes pendientes, ícono y color, y qué se gestiona. */
  pendientes?: { clave: string; nombre: string }[];
  icono?: string | null;
  color?: string | null;
  puedeGestionar?: boolean;
  soyAdmin?: boolean;
  /** YAL-878: lo creaste tú o te lo pasaron. */
  soyDueno?: boolean;
  banda: Banda;
  /** Lote 3, opción A: si la web deja añadir, saldar e invitar aquí, y con qué divisas. */
  puedeEscribir: boolean;
  /** Corregir y borrar lo que ya está, también con el grupo archivado. */
  puedeCorregir: boolean;
  puedeInvitar: boolean;
  divisas: string[];
  deudas: { de: string; a: string; deClave: string; aClave: string; deTi: boolean; aTi: boolean; importe: number; divisa: string }[];
  /** YAL-878: con «Menos pagos», las deudas de cada par sin juntar; sin él son las mismas y no van. */
  deudasPares?: GrupoDetalle["deudas"] | null;
  /** Alguien le debe algo a alguien, en cualquier moneda: así no se puede eliminar. */
  hayDeudas?: boolean;
  /** A quién se le puede dejar el grupo; primero, a quien se lo daría la app. */
  herederos?: { clave: string; nombre: string }[];
  saldos: { nombre: string; esTu: boolean; divisa: string; pago: number; leToca: number; neto: number }[];
  gastos: {
    id: string;
    descripcion: string;
    nota: string | null;
    importe: number;
    divisa: string;
    fecha: string | null;
    pagadoPor: string;
    pagasteTu: boolean;
    tuParte: number | null;
    categoria: string | null;
    /** El tipo de reparto guardado (`equal`, `percentage`, `exact`, `shares`): el ícono de un gasto sin categoría. */
    tipoGuardado?: string | null;
    saldoInicial: boolean;
    saldado: boolean;
    /** Lote 10: cuánto le toca a cada persona (primero quien pagó) y el tipo del reparto, como el detalle de la app. */
    partes: { clave?: string; nombre: string; esTu: boolean; importe: number; pago: boolean }[];
    reparto: { tipo: "equal" | "allForMe" | "allFor" | "exact" | "percentage" | "shares" | "custom"; nombre: string | null; esTu: boolean };
    /** Lote 20: la clave de quien pagó y la suma de todas mis partes (`null` sin ninguna). Opcionales: una respuesta
     *  anterior al lote no los trae, y la pestaña se arregla sin ellos. */
    pagadoPorClave?: string;
    miParte?: number | null;
  }[];
  /** `prestamo` (lote 10): un préstamo entre personas, no un pago de deuda. */
  pagos: { id: string; de: string; a: string; deTi: boolean; aTi: boolean; importe: number; divisa: string; fecha: string | null; confirmado: boolean; nota: string | null; prestamo: boolean }[];
  /** Lote 20 de la auditoría del 16-dic-2026 (`worker/lecturas/grupoEstadisticas.ts`): Estadísticas, presupuesto y resumen. */
  yo: string;
  /** Lo que vale 1 de cada divisa en la del grupo, con la tasa de hoy. */
  tasas: Record<string, number>;
  /** YAL-878: tu moneda principal, a la que van las categorías con todas las monedas (como en la app). */
  divisaPrincipal?: string | null;
  presupuesto: PresupuestoDeGrupo | null;
  resumen: ResumenDeGrupo;
  miBalance: { divisa: string; neto: number }[];
}

// ─── Lote 2b: Presupuestos (`estado_presupuestos` del núcleo) ──────────────────────────────────────────────────

export interface Presupuesto {
  id: string;
  nombre: string;
  divisa: string;
  limite: number;
  gastado: number;
  porcentaje: number | null;
  restante: number;
  periodo: { tipo: "semanal" | "mensual" | "anual" | "unico"; desde: string; hasta: string };
  dias_restantes: number;
  estado: "sin_limite" | "excedido" | "al_limite" | "en_riesgo" | "en_camino" | "inactivo";
  activo: boolean;
  movimientos: number;
  aproximado: boolean;
}

export interface Presupuestos {
  presupuestos: Presupuesto[];
  avisos: string[];
}

// ─── Los filtros de Registros ──────────────────────────────────────────────────────────────────────────────────

/** Los filtros que se incluyen («Solo …») o se excluyen («Sin …»). La categoría mezcla categorías y subcategorías. */
export const CON_LADOS = ["cuenta", "categoria", "etiqueta", "necesidad", "divisa"] as const;
export type ConLados = (typeof CON_LADOS)[number];
export type ClaveFiltro = ConLados | `no_${ConLados}` | "tipo" | "monto" | "nota" | "hormiga";

/**
 * Los filtros puestos, tal como van en la consulta: cada clave con sus valores separados por comas (identificadores, nunca
 * nombres). Una clave sin valores no está. `monto`: «mayor:100», «menor:50» o «entre:10:20».
 */
export type Filtros = Readonly<Partial<Record<ClaveFiltro, string>>>;

/** ¿Filtran lo mismo? El orden en que se marcaron no cuenta. */
export function mismosFiltros(a: Filtros, b: Filtros): boolean {
  const claves = [...new Set([...Object.keys(a), ...Object.keys(b)])] as ClaveFiltro[];
  const orden = (f: Filtros, k: ClaveFiltro) => (k === "nota" || k === "hormiga" ? (f[k] ?? "") : valores(f, k).sort().join(","));
  return claves.every((k) => orden(a, k) === orden(b, k));
}

/** Un comercio de «Gastos hormiga», como lo pide Registros (`condicionHormiga`); el nombre es para su chip. */
export interface ComercioHormiga {
  nombre: string;
  sub: string | null;
  notas: string[];
}

/** El filtro «hormiga»: los comercios de la tarjeta, o uno solo. */
export const filtroHormiga = (grupos: readonly ComercioHormiga[]): string => JSON.stringify(grupos.map(({ nombre, sub, notas }) => ({ nombre, sub, notas })));

/** El nombre de su único comercio; con varios, `null`. */
export function unicoHormiga(raw: string): string | null {
  const g = JSON.parse(raw) as ComercioHormiga[];
  return g.length === 1 ? g[0]!.nombre : null;
}

export function valores(f: Filtros, clave: ClaveFiltro): string[] {
  return (f[clave] ?? "").split(",").filter(Boolean);
}

/** El filtro con esos valores en esa clave; sin ninguno, sin la clave. */
export function poner(f: Filtros, clave: ClaveFiltro, v: readonly string[] | string): Filtros {
  const { [clave]: _, ...resto } = f;
  const texto = typeof v === "string" ? v : v.join(",");
  return texto ? { ...resto, [clave]: texto } : resto;
}

/** Pone o quita valores en un lado. Uno no puede estar en los dos: gana el último (`SessionState` de la app). */
export function marcar(f: Filtros, clave: ConLados, ocultar: boolean, ids: readonly string[], puesto: boolean): Filtros {
  const aqui: ClaveFiltro = ocultar ? `no_${clave}` : clave;
  const alli: ClaveFiltro = ocultar ? clave : `no_${clave}`;
  const resto = valores(f, aqui).filter((x) => !ids.includes(x));
  const con = poner(f, aqui, puesto ? [...resto, ...ids] : resto);
  return poner(con, alli, valores(con, alli).filter((x) => !ids.includes(x)));
}

/**
 * Marca o desmarca una subcategoría. Con todas las de su categoría marcadas queda la categoría entera, y al quitar una de una
 * entera quedan las demás: así la dirección no crece y el chip dice «Solo Comida».
 */
export function marcarSubcategoria(f: Filtros, ocultar: boolean, categoria: string, hermanas: readonly string[], sub: string): Filtros {
  const puestas = valores(f, ocultar ? "no_categoria" : "categoria");
  const entera = puestas.includes(categoria);
  const antes = entera ? hermanas : hermanas.filter((h) => puestas.includes(h));
  const ahora = antes.includes(sub) ? antes.filter((h) => h !== sub) : [...antes, sub];
  const limpio = marcar(f, "categoria", ocultar, [categoria, ...hermanas], false);
  return marcar(limpio, "categoria", ocultar, ahora.length === hermanas.length ? [categoria] : ahora, true);
}

/**
 * La moneda del filtro de importe: la única que queda a la vista. Con varias no hay: 100 soles y 100 dólares no se comparan.
 * Port de `RecordsAmountFilterCurrencyLogic`.
 */
export function monedaDelMonto(f: Filtros, disponibles: readonly string[]): string | null {
  const si = valores(f, "divisa");
  const no = valores(f, "no_divisa");
  const visibles = (si.length > 0 ? si : disponibles).filter((c) => !no.includes(c));
  return visibles.length === 1 ? visibles[0]! : null;
}

/** Con varias monedas a la vista, el filtro de importe se quita solo, como en la app. */
export function sinMontoSuelto(f: Filtros, disponibles: readonly string[]): Filtros {
  return f.monto && monedaDelMonto(f, disponibles) === null ? poner(f, "monto", "") : f;
}

/** De lo escrito a «entre:10:20», o `null` si falta un número. Admite coma o punto decimal. */
export function montoDe(op: string, a: string, b: string): string | null {
  const n = (s: string) => (/^\d{1,12}([.,]\d{1,2})?$/.test(s.trim()) ? s.trim().replace(",", ".") : null);
  const [x, y] = [n(a), n(b)];
  if (op !== "entre") return x && `${op}:${x}`;
  if (!x || !y) return null;
  return Number(x) <= Number(y) ? `entre:${x}:${y}` : `entre:${y}:${x}`;
}

/** Hasta `tope` incluido, sin perder el filtro de importe que ya hubiera: «Ver las compras» de los gastos hormiga. */
export function montoHasta(filtro: string | undefined, tope: number): string {
  const [op, a, b] = (filtro ?? "").split(":");
  const techo = tope + 0.01;
  if (op === "menor") return `menor:${Math.min(Number(a), techo).toFixed(2)}`;
  if (op === "mayor") return `entre:${(Number(a) + 0.01).toFixed(2)}:${tope.toFixed(2)}`;
  if (op === "entre") return `entre:${a}:${Math.min(Number(b), tope).toFixed(2)}`;
  return `menor:${techo.toFixed(2)}`;
}

/**
 * La dirección solo lleva el período, las cuentas y las categorías (`navegacion.ts`), y hasta 200 letras. Lo escrito, los
 * importes y el resto de filtros van en el historial, en el mismo hueco que el texto buscado: así Atrás los devuelve.
 */
export interface Estado {
  texto: string;
  filtros: Filtros;
  /** En qué campo se busca el texto; sin él, en todos. */
  campo?: CampoDeBusqueda;
}

/** Cómo es un valor de cada filtro que cabe en la dirección. El importe y la nota no están: ahí no se escriben nunca. */
const EN_DIRECCION: Readonly<Record<ConLados | "tipo", RegExp>> = {
  cuenta: /^[0-9a-f-]{36}$/i,
  categoria: /^[0-9a-f-]{36}$/i,
  etiqueta: /^[0-9a-f-]{36}$/i,
  necesidad: /^(esencial|prioritaria|opcional|sin_clasificacion)$/,
  divisa: /^[A-Z]{3}$/,
  tipo: /^(gasto|ingreso|transferencia)$/,
};

/** Los filtros de un enlace. Un valor que no vale se quita: el servidor rechazaría la consulta entera. */
export function filtrosDeDireccion(q: Readonly<Record<string, string>>): Filtros {
  let f: Filtros = {};
  for (const [clave, forma] of Object.entries(EN_DIRECCION) as [ConLados | "tipo", RegExp][]) {
    for (const k of clave === "tipo" ? ([clave] as const) : ([clave, `no_${clave}`] as const)) f = poner(f, k, (q[k] ?? "").split(",").filter((x) => forma.test(x)));
  }
  return f;
}

const EMPAQUETADO = '{"filtros":';

export function empaquetar({ texto, filtros, campo }: Estado): string {
  // Sin texto no hay dónde buscarlo.
  const suCampo = texto && campo ? { campo } : {};
  return Object.keys(filtros).length > 0 || texto && campo ? JSON.stringify({ filtros, texto, ...suCampo }) : texto;
}

/** Lo guardado en el historial; sin nada guardado (un enlace, la búsqueda ⌘K), lo que diga la dirección. */
export function desempaquetar(guardado: string, dir: Readonly<Record<string, string>>): Estado {
  if (guardado.startsWith(EMPAQUETADO)) {
    try {
      return JSON.parse(guardado) as Estado;
    } catch {
      // Alguien buscó justo ese texto.
    }
  }
  const ids = (v = "") => v.split(",").filter((x) => /^[\w.-]{1,80}$/.test(x));
  return { texto: guardado, filtros: poner(poner({}, "cuenta", ids(dir.cuenta)), "categoria", ids(dir.categoria)) };
}

// ─── Búsquedas recientes ───────────────────────────────────────────────────────────────────────────────────────

const RECIENTES = "yala-web-busquedas";
const MAX_RECIENTES = 6;

/** La última primero, sin repetir. */
export function conReciente(lista: readonly string[], texto: string): string[] {
  const t = texto.trim();
  if (t.length < 2) return [...lista];
  return [t, ...lista.filter((x) => x.toLowerCase() !== t.toLowerCase())].slice(0, MAX_RECIENTES);
}

export function borrarRecientes(): void {
  try {
    w.localStorage.removeItem(RECIENTES);
  } catch {
    // Sin almacenamiento no hay nada guardado.
  }
}

/** De quién es algo guardado en este navegador, sin dejar el correo escrito. */
export function huellaDe(correo: string | null): number {
  return [...(correo ?? "")].reduce((h, c) => (h * 31 + c.codePointAt(0)!) >>> 0, 7);
}

/**
 * Las búsquedas recientes, guardadas solo en este navegador y solo de esta cuenta: con otra, se borran. En un equipo
 * compartido no se guardan.
 */
export async function recientes(): Promise<{ lista: string[]; guardar: (lista: string[]) => void }> {
  const yo = await getJson<{ correo: string | null; equipoCompartido: boolean }>("/api/me");
  const de = huellaDe(yo.correo);
  if (yo.equipoCompartido) {
    borrarRecientes();
    return { lista: [], guardar: () => undefined };
  }
  let lista: string[] = [];
  try {
    const g = JSON.parse(w.localStorage.getItem(RECIENTES) ?? "{}") as { de?: number; lista?: unknown };
    if (g.de === de && Array.isArray(g.lista)) lista = g.lista.filter((x): x is string => typeof x === "string");
    else borrarRecientes();
  } catch {
    // Sin almacenamiento (ventana privada), no hay recientes.
  }
  return {
    lista,
    guardar: (l) => {
      try {
        if (l.length > 0) w.localStorage.setItem(RECIENTES, JSON.stringify({ de, lista: l }));
        else borrarRecientes();
      } catch {
        // Ídem.
      }
    },
  };
}

/** Guarda una búsqueda que se usó. Si algo falla, no pasa nada: es una comodidad. */
export function anotarReciente(texto: string): void {
  if (texto.trim().length < 2) return;
  recientes().then(({ lista, guardar }) => guardar(conReciente(lista, texto)), () => undefined);
}

// ─── Grupos: buscar dentro del grupo, los gastos por día y «Tu parte» (lote 10 de la auditoría del 16-dic-2026) ───

type GastoDeGrupo = GrupoDetalle["gastos"][number];
type PagoDeGrupo = GrupoDetalle["pagos"][number];

/** Un texto en minúsculas y sin tildes, para que «hotel» encuentre «Hotel» u «hôtel». */
export function plano(s: string): string {
  return s.normalize("NFD").replace(/\p{M}/gu, "").toLocaleLowerCase();
}

/**
 * Lo que casa con lo buscado, como en la app (`BuscarEnGrupoLogic`): por importe, o con cada palabra en la descripción, la nota, la
 * categoría o las personas. Vacío: todo.
 */
function buscador<T>(q: string, texto: (x: T) => string, importe: (x: T) => number): (x: T) => boolean {
  const palabras = plano(q).split(/\s+/).filter(Boolean);
  if (palabras.length === 0) return () => true;
  const buscado = importeBuscado(q);
  return (x) => {
    if (buscado && casaImporte(importe(x), buscado)) return true;
    const t = plano(texto(x));
    return palabras.every((p) => t.includes(p));
  };
}

export function buscarGastos<T extends Pick<GastoDeGrupo, "descripcion" | "nota" | "categoria" | "pagadoPor" | "importe">>(gastos: readonly T[], q: string): T[] {
  return gastos.filter(buscador<T>(q, (g) => [g.descripcion, g.nota ?? "", g.categoria ?? "", g.pagadoPor].join(" "), (g) => g.importe));
}

/** Los pagos que casan: quién pagó y a quién, la nota, el importe y cómo se llama en la lista («Pago» o «Préstamo»). */
export function buscarPagos<T extends Pick<PagoDeGrupo, "de" | "a" | "nota" | "importe" | "prestamo">>(pagos: readonly T[], q: string, titulo: (p: T) => string): T[] {
  return pagos.filter(buscador<T>(q, (p) => [titulo(p), p.de, p.a, p.nota ?? ""].join(" "), (p) => p.importe));
}

/** Los gastos y los pagos confirmados en una sola lista, del más reciente al más viejo (`GroupFeedItem` de la app). */
export type MovimientoDeGrupo = { tipo: "gasto"; fecha: string | null; gasto: GastoDeGrupo } | { tipo: "pago"; fecha: string | null; pago: PagoDeGrupo };
export function movimientosDe(gastos: readonly GastoDeGrupo[], pagos: readonly PagoDeGrupo[]): MovimientoDeGrupo[] {
  return [
    ...gastos.map((gasto) => ({ tipo: "gasto" as const, fecha: gasto.fecha, gasto })),
    ...pagos.filter((p) => p.confirmado).map((pago) => ({ tipo: "pago" as const, fecha: pago.fecha, pago })),
  ].sort((a, b) => (b.fecha ?? "").localeCompare(a.fecha ?? ""));
}

/** El día local (`YYYY-MM-DD`) de un instante; `null` sin fecha. */
export function diaDe(fecha: string | null): string | null {
  if (!fecha) return null;
  const d = new Date(fecha);
  if (Number.isNaN(d.getTime())) return null;
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
}

/** Los gastos, que llegan del más reciente al más viejo, agrupados por día y en el mismo orden. */
export function porDia<T extends { fecha: string | null }>(gastos: readonly T[]): { dia: string | null; gastos: T[] }[] {
  const out: { dia: string | null; gastos: T[] }[] = [];
  for (const g of gastos) {
    const dia = diaDe(g.fecha);
    const ultimo = out[out.length - 1];
    if (ultimo && ultimo.dia === dia) ultimo.gastos.push(g);
    else out.push({ dia, gastos: [g] });
  }
  return out;
}

/** «Tu parte» de un gasto: el caso, a quién nombra y el importe. La frase la pone la hoja. */
export type TuParte =
  | { caso: "teDebe"; quien: string; importe: number }
  | { caso: "teDeben"; importe: number }
  | { caso: "leDebes"; quien: string; importe: number }
  | { caso: "noParticipaste"; importe: null };

/** Como `GroupExpenseAmountResolver`: si pagaste, te deben el total menos tu parte (con un solo deudor, se le nombra);
 *  si pagó otra persona, le debes tu parte; sin parte, no participaste. */
export function tuParteDe(g: Pick<GastoDeGrupo, "importe" | "tuParte" | "pagasteTu" | "pagadoPor" | "partes">): TuParte {
  if (g.pagasteTu) {
    const importe = g.importe - (g.tuParte ?? 0);
    const deudores = g.partes.filter((p) => !p.esTu && p.importe > 0.004);
    return deudores.length === 1 ? { caso: "teDebe", quien: deudores[0]!.nombre, importe } : { caso: "teDeben", importe };
  }
  if (g.tuParte === null) return { caso: "noParticipaste", importe: null };
  return { caso: "leDebes", quien: g.pagadoPor, importe: g.tuParte };
}

// ─── Yala IA (parte 7 de 9, YAL-579) ──────────────────────────────────────────────────────────────────────────

/** Un turno de la conversación. La conversación vive en la página; el Worker no guarda nada. */
export interface MensajeIA {
  rol: "usuario" | "yala";
  texto: string;
}

/** Espejos de `ModoDeChat`, `CosaQueCrear` y `RespuestaDeChat` de `worker/ia.ts` (`test/paridad2-yala-ia/cliente.test.ts` comprueba que casan). */
export type ModoDeChat = "auto" | "registrar" | "preguntar";
export type CosaQueCrear = "cuenta" | "categoria" | "presupuesto" | "pago" | "favorito" | "grupo" | "gasto_de_grupo" | "deuda_de_antes";
export type RespuestaDeChat = { respuesta: string } | { tipo: "propuestas"; captura: RespuestaDeCaptura } | { tipo: "ambiguo" } | { tipo: "crear"; que: CosaQueCrear };

/** Manda a Yala IA la conversación entera (la última, la frase nueva). `modo`: lo que la persona quiere hacer con ella. */
export function preguntarIA(mensajes: readonly MensajeIA[], idioma: string, zona: string | null, modo: ModoDeChat = "auto"): Promise<RespuestaDeChat> {
  return postJson("/api/ia/chat", { mensajes, idioma, zona, modo });
}

/** Lo dictado en el chat, escrito. */
export async function dictadoIA(audio: Blob, nombre: string, idioma: string): Promise<string> {
  const form = new FormData();
  form.append("audio", audio, nombre);
  form.append("idioma", idioma);
  const res = await fetch("/api/ia/dictado", { method: "POST", credentials: "same-origin", cache: "no-store", body: form });
  if (res.status === 401) signedOut();
  const data = ((await res.json().catch(() => ({}))) as Record<string, unknown>) ?? {};
  if (!res.ok) throw new ApiError(res.status, data);
  return typeof data.texto === "string" ? data.texto.trim() : "";
}

/** Los permisos de IA de la cuenta, con el tono y el enfoque. */
export const permisosIA = (): Promise<PermisosDeIA> => getJson("/api/ia/permisos");
/** Da o quita un permiso, o cambia el tono o el enfoque. Contesta lo que quedó guardado. */
export const guardarPermisoIA = (cambio: { permiso: PermisoDeIA; dado: boolean } | { tono?: TonoDeIA; enfoque?: EnfoqueDeIA }): Promise<PermisosDeIA> => postJson("/api/ia/permisos/guardar", cambio);

/** Las preguntas sugeridas. Con `origen: "local"` y la lista vacía, la página pone las suyas. */
export function sugerenciasIA(idioma: string): Promise<{ sugerencias: string[]; origen: "ia" | "local" }> {
  return postJson("/api/ia/sugerencias", { idioma });
}

/** Lo que enseña la pantalla cuando Yala IA no contesta. */
export type EstadoIA = "permiso" | "pro" | "prueba" | "dia" | "rafaga" | "largo" | "no_disponible";

/** El Worker no usó la IA porque la persona no dio ese permiso, o lo quitó desde otro aparato (YAL-861). */
export function faltaElPermiso(err: unknown): boolean {
  return err instanceof ApiError && err.status === 403 && err.body.error === "permiso";
}

/** Del error de una llamada de IA a lo que se enseña: plan (403), cupo (429), largo (413/400) o no disponible. */
export function estadoDeErrorIA(err: unknown): EstadoIA {
  if (!(err instanceof ApiError)) return "no_disponible";
  if (faltaElPermiso(err)) return "permiso";
  if (err.status === 403 && err.body.error === "requiere_pro") return err.body.motivo === "prueba_agotada" ? "prueba" : "pro";
  if (err.status === 429) return err.body.motivo === "rafaga" ? "rafaga" : "dia";
  if (err.status === 413 || err.status === 400) return "largo";
  return "no_disponible";
}

// ─── Apuntar con IA (parte 8 de 9, YAL-580) ─────────────────────────────────────────────────────────────────────

/**
 * Espejo de `Propuesta` y `RespuestaDeCaptura` de `worker/ia.ts` (la página no puede importar ese módulo: arrastra los
 * tipos del Worker). `test/ia/captura.test.ts` comprueba en compilación que los dos casan.
 */
export interface Propuesta {
  tipo: "gasto" | "ingreso";
  /** En positivo, o `null` si la IA no lo leyó. */
  importe: number | null;
  /** `null`: la de la cuenta. */
  divisa: string | null;
  fecha: string;
  descripcion: string;
  /** `null`: no se sabe cuál es y la persona la elige. */
  cuenta: string | null;
  cuentaPor: { motivo: PorQueCuenta; detalle: string | null } | null;
  /** Las palabras del medio de pago, sin dígitos. */
  pago: string | null;
  subcategoria: string | null;
  etiquetas: string[];
  /** Dichas y que la persona no tiene: se crean al guardar. */
  etiquetasNuevas: string[];
}

export interface RespuestaDeCaptura {
  origen: "texto" | "foto" | "voz";
  propuestas: Propuesta[];
  repetidos: { lectura: number; bandeja: number };
  transcripcion?: string;
  etiquetas: Record<string, string>;
}

/** Lee una frase y devuelve los movimientos que propone la IA. Nada se guarda hasta `crearMovimiento`. */
export function capturaDeTexto(texto: string, idioma: string, zona: string | null): Promise<RespuestaDeCaptura> {
  return postJson("/api/ia/captura/texto", { texto, idioma, zona });
}

/** Lee una foto o boleta ya reducida en el navegador (`data:image/jpeg;base64,…`). */
export function capturaDeFoto(imagen: string, idioma: string, zona: string | null): Promise<RespuestaDeCaptura> {
  return postJson("/api/ia/captura/foto", { imagen, idioma, zona });
}

/** Lee una foto o una página escaneada de un estado de cuenta, ya reducida. No guarda nada: `lecturaConIA.ts` junta las páginas. */
export function paginaDeEstado(imagen: string, zona: string | null): Promise<{ movimientos: MovimientoLeido[]; cuotas: CuotaTabla[] }> {
  return postJson("/api/ia/estado-de-cuenta", { imagen, zona });
}

/** Transcribe y lee una nota de voz. Va en `multipart/form-data`: el navegador pone el `Content-Type` con su frontera. */
export async function capturaDeVoz(audio: Blob, nombre: string, idioma: string, zona: string | null): Promise<RespuestaDeCaptura> {
  const form = new FormData();
  form.append("audio", audio, nombre);
  form.append("idioma", idioma);
  if (zona) form.append("zona", zona);
  const res = await fetch("/api/ia/captura/voz", { method: "POST", credentials: "same-origin", cache: "no-store", body: form });
  if (res.status === 401) signedOut();
  const data = ((await res.json().catch(() => ({}))) as Record<string, unknown>) ?? {};
  if (!res.ok) throw new ApiError(res.status, data);
  return data as unknown as RespuestaDeCaptura;
}

// ─── Dividir una boleta (paridad 4/9, YAL-585) ───────────────────────────────────────────────────────────────

/** Espejo de `RespuestaDeBoleta` de `worker/ia.ts` (`test/paridad/dividir-boleta.test.ts` comprueba que casan). */
export interface LineaLeida {
  descripcion: string;
  importe: number;
  tipo: "item" | "tip" | "tax" | "service" | "discount";
  personas: string[];
  reparto: "igual" | "proporcional" | null;
}

export interface RespuestaDeBoleta {
  origen: "foto" | "voz" | "texto";
  comercio: string | null;
  divisa: string | null;
  totalImpreso: number | null;
  lineas: LineaLeida[];
  transcripcion?: string;
}

/** Lee una boleta para dividirla: la foto reducida y, si la hay, la frase de quién comió qué. */
export function boletaDeFoto(imagen: string, frase: string, divisa: string | null, idioma: string, zona: string | null): Promise<RespuestaDeBoleta> {
  return postJson("/api/ia/boleta/foto", {
    imagen,
    frase,
    divisa,
    idioma,
    zona,
  });
}

/** Lee lo escrito («Pagué 60 del taxi con Ana y Bruno») como una nota ya transcrita (YAL-936). */
export function boletaDeTexto(texto: string, divisa: string | null, idioma: string, zona: string | null): Promise<RespuestaDeBoleta> {
  return postJson("/api/ia/boleta/texto", { texto, divisa, idioma, zona });
}

/** Transcribe una nota de lo que se pidió y quién comió qué, y la lee como boleta. */
export async function boletaDeVoz(audio: Blob, nombre: string, divisa: string | null, idioma: string, zona: string | null): Promise<RespuestaDeBoleta> {
  const form = new FormData();
  form.append("audio", audio, nombre);
  form.append("idioma", idioma);
  if (divisa) form.append("divisa", divisa);
  if (zona) form.append("zona", zona);
  const res = await fetch("/api/ia/boleta/voz", {
    method: "POST",
    credentials: "same-origin",
    cache: "no-store",
    body: form,
  });
  if (res.status === 401) signedOut();
  const data = ((await res.json().catch(() => ({}))) as Record<string, unknown>) ?? {};
  if (!res.ok) throw new ApiError(res.status, data);
  return data as unknown as RespuestaDeBoleta;
}

/** Lo que enseña la captura cuando la IA no lee: plan (403), cupo (429), archivo grande (413), formato (400) u otro. */
export type EstadoCaptura = "permiso" | "pro" | "prueba" | "dia" | "rafaga" | "grande" | "formato" | "no_disponible";

export function estadoDeCaptura(err: unknown): EstadoCaptura {
  if (!(err instanceof ApiError)) return "no_disponible";
  if (faltaElPermiso(err)) return "permiso";
  if (err.status === 403 && err.body.error === "requiere_pro") return err.body.motivo === "prueba_agotada" ? "prueba" : "pro";
  if (err.status === 429) return err.body.motivo === "rafaga" ? "rafaga" : "dia";
  if (err.status === 413) return "grande";
  if (err.status === 400) return "formato";
  return "no_disponible";
}

// ─── Insights, tendencias, gastos hormiga y presupuestos sugeridos (parte 9 de 9, YAL-581) ─────────────────────

/**
 * Espejo de las respuestas de `worker/ia.ts` (la página no puede importar ese módulo). `test/ia/insights.test.ts` comprueba
 * en compilación que los dos casan.
 */
export interface TarjetaDeInsight {
  icono: string;
  texto: string;
  tono: "positivo" | "neutral" | "atencion";
  consejo: string | null;
}

export interface RespuestaDeInsights {
  divisa: string;
  periodo: { desde: string; hasta: string };
  tarjetas: { titular: string; tarjetas: TarjetaDeInsight[]; dato_curioso: string | null } | null;
  flujo: { comentario: string } | null;
  desviaciones: { comentario: string | null; items: { nombre: string; limite: number; gastado: number; exceso: number }[] } | null;
}

export interface RespuestaDeTendencias {
  puntos: { grafica: "tendencia" | "comparacion" | "flujo" | "semana" | null; texto: string }[];
}

export interface RespuestaDeHormiga {
  consejo: string | null;
  uniones: { nombres: string[]; veces: number; total: number }[];
}

export interface SugerenciaDePresupuesto {
  id: string;
  clase: "ajuste" | "nuevo";
  nombre: string;
  monto: number;
  limite_actual: number | null;
  divisa: string;
  totales: number[];
  presupuesto: string | null;
  subcategoria: string | null;
  porque: string;
}

export interface RespuestaDePresupuestosSugeridos {
  sugerencias: SugerenciaDePresupuesto[];
  consejo: string | null;
  vacio: "poca_historia" | "nada" | null;
}

export type RutaDeInsights = "insights" | "tendencias" | "hormiga" | "presupuestos-sugeridos";

/**
 * La caché de la pestaña: una respuesta por ruta, consulta (período y filtros) e idioma. Cada petición gasta cupo de IA, así
 * que ir y volver entre pestañas no vuelve a preguntar; «Volver a analizar» sí. Vive en `sessionStorage` (sobrevive a
 * recargar, muere al cerrar la pestaña) y, si el navegador no lo deja, en memoria.
 */
const CACHE_IA = new Map<string, unknown>();
const PREFIJO_CACHE_IA = "yala.ia.";

export function claveDeCacheIA(ruta: RutaDeInsights, consulta: string, idioma: string): string {
  return `${PREFIJO_CACHE_IA}${ruta}|${consulta}|${idioma}`;
}

function almacen(): { getItem(k: string): string | null; setItem(k: string, v: string): void; removeItem(k: string): void; key(i: number): string | null; length: number } | null {
  try {
    return (globalThis as unknown as { sessionStorage?: ReturnType<typeof almacen> }).sessionStorage ?? null;
  } catch {
    return null;
  }
}

export function leerCacheIA<T>(clave: string): T | null {
  if (CACHE_IA.has(clave)) return CACHE_IA.get(clave) as T;
  try {
    const raw = almacen()?.getItem(clave);
    if (!raw) return null;
    const v = JSON.parse(raw) as T;
    CACHE_IA.set(clave, v);
    return v;
  } catch {
    return null;
  }
}

function guardarCacheIA(clave: string, v: unknown): void {
  CACHE_IA.set(clave, v);
  try {
    almacen()?.setItem(clave, JSON.stringify(v));
  } catch {
    // Sin sitio o sin permiso: queda en memoria.
  }
}

/** Olvida lo guardado de una ruta (tras aplicar un presupuesto, las sugerencias ya no valen). */
export function olvidarCacheIA(ruta: RutaDeInsights): void {
  for (const k of [...CACHE_IA.keys()]) if (k.startsWith(`${PREFIJO_CACHE_IA}${ruta}|`)) CACHE_IA.delete(k);
  const s = almacen();
  if (!s) return;
  try {
    const borrar: string[] = [];
    for (let i = 0; i < s.length; i++) {
      const k = s.key(i);
      if (k?.startsWith(`${PREFIJO_CACHE_IA}${ruta}|`)) borrar.push(k);
    }
    borrar.forEach((k) => s.removeItem(k));
  } catch {
    // Nada que borrar.
  }
}

/** Pide una ruta de insights y guarda la respuesta en la caché de la pestaña. Solo lo que contestó bien se guarda. */
/** `guardar: false`: la respuesta la guarda quien la pide (`panel/insightsAuto.ts`), con las cifras con que se escribió. */
export async function pedirInsightsIA<T>(ruta: RutaDeInsights, consulta: string, idioma: string, extra: Record<string, unknown> = {}, guardar = true): Promise<T> {
  const r = await postJson<T>(`/api/ia/${ruta}`, { consulta, idioma, ...extra });
  if (guardar) guardarCacheIA(claveDeCacheIA(ruta, consulta, idioma), r);
  return r;
}

/** Qué texto enseña un error de los análisis (`tInsights`). `pro` y `prueba` no se reintentan: hace falta Yala Pro. */
export function claveDeErrorInsights(e: EstadoIA): "proTexto" | "limiteDia" | "limiteRafaga" | "noDisponible" {
  if (e === "pro" || e === "prueba") return "proTexto";
  if (e === "dia") return "limiteDia";
  if (e === "rafaga") return "limiteRafaga";
  return "noDisponible";
}

/** `/api/presupuestos/para-ti`: la cifra sin la IA. Sin Yala Pro, ninguna. */
export interface PropuestasDePresupuesto {
  pro: boolean;
  propuestas: Omit<SugerenciaDePresupuesto, "porque">[];
}

/** `/api/presupuestos/gastado`: lo gastado en un período, para el asistente. */
export interface GastadoDelPeriodo {
  periodo: { desde: string; hasta: string };
  divisa: string;
  total: number;
  /** Por id de subcategoría. Lo que no tiene solo está en `total`. */
  por_subcategoria: Record<string, number>;
  aproximado: boolean;
  incompleto: boolean;
}

/** Lo que guarda «Crear» o «Ajustar» un presupuesto sugerido: la cifra calculada por el Worker, nunca una de la IA. */
export function datosDeSugerencia(s: Omit<SugerenciaDePresupuesto, "porque">): { id: string | null; datos: DatosPresupuesto } | null {
  if (s.clase === "ajuste") return s.presupuesto ? { id: s.presupuesto, datos: { limite: s.monto } } : null;
  if (!s.subcategoria) return null;
  return { id: null, datos: { nombre: s.nombre, limite: s.monto, divisa: s.divisa, periodo: "monthly", subcategorias: [s.subcategoria] } };
}

// ─── Importar un archivo CSV o Excel (paridad web 1/9) ────────────────────────────────────────────────────────

/** Lo que devuelve `/api/importar/previsualizar`: la columna de cada dato y, con rango, las huellas de lo que ya hay. */
export interface Previsualizacion {
  sugerencia: import("./importarArchivo").Mapeo;
  huellas?: string[];
  truncado?: boolean;
  /** Con rango: el saldo inicial que ya tiene cada cuenta. */
  saldos?: Record<string, number>;
  /** Con `capacidades`: las tarjetas con sus líneas en otras divisas, y si la nube ya admite ajustes y transferencias sueltas. */
  tarjetas?: string[][];
  especiales?: boolean;
  /** Con `capacidades`: las archivadas y la de Grupos, a las que no se importa. */
  cerradas?: { id: string; nombre: string; divisa: string | null }[];
}

/** Sugiere columnas con las cabeceras y la muestra; con `desde` y `hasta`, trae también las huellas de ese rango. */
export function previsualizarImportacion(datos: { cabeceras: string[]; muestra: string[][]; desde?: string; hasta?: string; capacidades?: true }): Promise<Previsualizacion> {
  return postJson("/api/importar/previsualizar", datos);
}

export interface ResultadoDeLote {
  resultados: { id: string; estado: "creado" | "ya_estaba" | "error"; campo?: string }[];
  creados: number;
  ya_estaban: number;
  errores: number;
  /** El lote se cortó a la mitad por algo de la cuenta o de la nube (`cuenta_en_reversa`, `limite`…). */
  detenido?: string;
}

/** Guarda un lote de `armarLotes`. Reintentarlo no duplica: lo ya guardado sale como `ya_estaba`. */
export function confirmarLoteDeImportacion(lote: import("./importarArchivo").Lote): Promise<ResultadoDeLote> {
  return postJson("/api/importar/confirmar", lote);
}

// ─── Conciliar con el estado de cuenta (paridad web 2/9) ──────────────────────────────────────────────────────

/** Con el cupo de la gratis del mes (`cupo`, YAL-602). */
export type AnalisisDeConciliacion = import("./conciliadorMotor").Analisis & { cupo?: CupoConciliador };
/**
 * Cómo está la gratis del mes para una conciliación: `pro` sin límite; `gratis`, la del mes aún no se usó; `esta`, esta
 * conciliación ES la gratis del mes; `sin_conteo`, el Worker no pudo contar y deja pasar. `vuelve`: el 1 del mes siguiente.
 */
export interface CupoConciliador {
  acceso: "pro" | "gratis" | "esta" | "sin_conteo";
  vuelve: string;
}

/** Si un error es el candado de la gratis del mes: el día en que vuelve (`YYYY-MM-DD`), o `null` si es otro error. */
export function candadoDelConciliador(err: unknown): string | null {
  if (!(err instanceof ApiError) || err.status !== 403 || err.body.error !== "requiere_pro") return null;
  return typeof err.body.vuelve === "string" ? err.body.vuelve : "";
}

/** Al terminar Pro, las cuentas y los presupuestos que se quedan; lo demás se archiva o queda inactivo (YAL-860). */
export function conservarDelPlan(elegidos: { cuentas?: string[]; presupuestos?: string[] }): Promise<{ archivadas: number; inactivos: number }> {
  return postJson("/api/plan/conservar", elegidos);
}

/** Gasta la conciliación gratis del mes en esta (cuenta y primer día del período). Repetirla no gasta otra. */
export function usarConciliacion(cuenta: string, periodo: string): Promise<{ cupo: CupoConciliador }> {
  return postJson("/api/conciliador/usar", { cuenta, periodo });
}

/** Los registros de la cuenta en el período (un día cualquiera de él; sin él, el último cerrado), por línea. */
export function analizarConciliacion(cuenta: string, periodo?: string): Promise<AnalisisDeConciliacion> {
  return postJson("/api/conciliador/analizar", periodo ? { cuenta, periodo } : { cuenta });
}

export interface ResultadoDeConciliacion {
  resultados: { id: string; estado: "creado" | "ya_estaba" | "corregido" | "deshecho" | "convertido" | "movido" | "en_bandeja" | "ajustado" | "error"; campo?: string }[];
  creados: number;
  ya_estaban: number;
  corregidos: number;
  convertidos?: number;
  movidos?: number;
  en_bandeja?: number;
  ajustado?: boolean;
  /** Los nombres del banco que Yala recordará. */
  aprendidos?: number;
  errores: number;
  /** El lote se cortó a la mitad por algo de la cuenta o de la nube (`cuenta_en_reversa`, `limite`…). */
  detenido?: string;
}

/** Guarda un lote de `lotesDeAplicar`. Reintentarlo no duplica: lo ya creado sale como `ya_estaba`. */
export function aplicarConciliacion(lote: import("./conciliadorMotor").LoteDeAplicar, periodo?: string): Promise<ResultadoDeConciliacion> {
  return postJson("/api/conciliador/aplicar", periodo ? { ...lote, periodo } : lote);
}

// ─── Compras en cuotas (paridad 6/9) ──────────────────────────────────────────────────────────────────────────

/**
 * Lo que la hoja manda para crear (`id` vacío) o editar una compra en cuotas. Al crear van la compra y sus cuotas; al
 * editar, solo las cuotas, la TEA y la gracia («Editar cuotas» de la app). La TEA, en fracción (0,455 = 45,5 %); 0 sin
 * intereses.
 */
export interface DatosCuotas {
  nota?: string;
  monto?: number;
  tarjeta?: string;
  /** «AAAA-MM-DD». */
  fecha?: string;
  subcategoria?: string;
  cuotas: number;
  tea: number;
  gracia: number;
  /** De qué corte sale la primera, cuando se pregunta: si ya iba en cuotas en el banco o se pasa ahora. */
  base?: BaseDeLaPrimeraCuota;
}

export interface CuotasGuardadas {
  id: string;
  /** Falta apuntar algún interés: guardar otra vez, o abrir el iPhone, lo pone. */
  intereses_pendientes?: true;
  creada?: boolean;
  sin_cambios?: boolean;
  /** El día de pago de la tarjeta con la primera cuota, como quedó. */
  primer_pago: string;
}

/** `idioma`: el de la página, para la nota de los intereses que se apunten. */
export function guardarCuotas(id: string | null, datos: DatosCuotas, idioma: string): Promise<CuotasGuardadas> {
  const { cuotas, tea, gracia, base } = datos;
  return postJson("/api/cuotas/guardar", { ...(id ? { id, cuotas, tea, gracia, ...(base ? { base } : {}) } : datos), idioma });
}

/** «Quitar las cuotas»: la compra vuelve a ser un gasto normal de la tarjeta. */
export function quitarCuotas(id: string): Promise<{ id: string; quitada: true; intereses_pendientes?: true }> {
  return postJson("/api/cuotas/cerrar", { id });
}

/** Pasa a cuotas una parte del saldo inicial de `tarjeta`, o cambia la parte `id` (YAL-916). `proxima`: «AAAA-MM-DD». */
export function guardarSaldoEnCuotas(datos: { monto: number; cuotas: number; proxima: string } & ({ tarjeta: string } | { id: string }), idioma: string): Promise<{ id: string; creada: boolean }> {
  return postJson("/api/cuotas/saldo/guardar", { ...datos, idioma });
}

/** «Devolver al saldo inicial»: la parte `id` deja de ir en cuotas. */
export function devolverSaldoEnCuotas(id: string, idioma: string): Promise<{ id: string; devuelta: true }> {
  return postJson("/api/cuotas/saldo/devolver", { id, idioma });
}

/** Lo que contesta «Adelantar cuotas»: cuántas van adelantadas en total, lo que se pagó y las que quedan en su mes. */
export interface CuotasAdelantadas {
  id: string;
  adelantadas: number;
  pagas_ahora: number;
  quedan: number;
}

/**
 * «Adelantar cuotas» (YAL-606): paga ya las últimas `cuotas` de las que faltan. El servidor vuelve a contar las que se
 * pueden adelantar; fuera de 1…pendientes contesta 400 `cuotas`.
 */
export function adelantarCuotas(id: string, cuotas: number, idioma: string): Promise<CuotasAdelantadas> {
  return postJson("/api/cuotas/adelantar", { id, cuotas, idioma });
}

// ─── Ventas en cuotas (YAL-855) ────────────────────────────────────────────────────────────────────────────────

/** A quién le puedes vender: tu grupo de dos con esa persona, su nombre y cómo te ve ella. */
export interface Comprador {
  grupo: string;
  nombre: string;
  miNombre: string;
}

export interface DatosVenta {
  titulo: string;
  total: number;
  cuotas: number;
  /** «AAAA-MM-DD». */
  primera: string;
  cuenta: string;
  subcategoria: string | null;
  modo: "ingreso" | "devolucion";
  persona: string | null;
  /** Al editar: lo cobrado que se veía. Si entró otro cobro mientras tanto, `conflicto`. */
  cobrado?: number;
}

export function guardarVenta(id: string | null, datos: DatosVenta): Promise<{ id: string; creada?: boolean; sin_cambios?: boolean }> {
  return postJson("/api/ventas/guardar", id ? { id, ...datos } : datos);
}

// ─── Préstamos con personas (YAL-857) ──────────────────────────────────────────────────────────────────────────────

/** Un pago entre tú y una persona, en el grupo de ustedes dos. `id` lo pone la hoja: reintentar no lo duplica. */
export interface PagoAPersona {
  grupo: string;
  id: string;
  de: string;
  a: string;
  importe: number;
  divisa: string;
  fecha: string;
  nota?: string;
}

/** Apunta el pago (con `prestamo`, el préstamo y su fecha) y lo deja en `cuenta`. `false`: quedó apuntado, pero no en la cuenta. */
export async function pagarAPersona(pago: PagoAPersona, prestamo: { para: string | null } | null, cuenta: string | null): Promise<boolean> {
  await postJson(prestamo ? "/api/grupos/prestamo" : "/api/grupos/pago", { ...pago, ...prestamo });
  if (!cuenta) return false;
  return postJson("/api/personas/cuenta", { grupo: pago.grupo, pago: pago.id, cuenta }).then(
    () => true,
    () => false,
  );
}

export const moverFechaDePrestamo = (grupo: string, id: string, para: string | null): Promise<unknown> => postJson("/api/grupos/prestamo-fecha", { grupo, id, para });

/** Apunta lo que te pagaron: entra en la cuenta de la venta y llena sus cuotas en orden. */
export function cobrarVenta(cobro: { id: string; monto: number; fecha: string; cobrado: number }): Promise<{ id: string; registro: string; terminada: boolean }> {
  return postJson("/api/ventas/cobrar", cobro);
}

/** Borra la venta. Sin `conCobros`, los registros de lo que ya cobraste se quedan. */
export function borrarVenta(id: string, conCobros: boolean): Promise<{ id: string; borrada: true; cobros: number }> {
  return postJson("/api/ventas/borrar", { id, con_cobros: conCobros });
}

// ─── Préstamos del banco (YAL-856) ─────────────────────────────────────────────────────────────────────────────

export interface DatosPrestamo {
  nombre: string;
  monto: number;
  /** Fracción; 0 = sin intereses. */
  tea: number;
  cuotas: number;
  /** El día del mes en que se paga, 1 a 31. */
  dia: number;
  /** «AAAA-MM-DD». */
  primera: string;
  pagadas: number;
  /** La del banco; `null` si es la calculada. */
  cuota: number | null;
  cuenta: string;
  subcategoria: string | null;
  /** Solo al crear: el dinero recibido, como ingreso. */
  desembolso?: { fecha: string; nota: string };
  /** Al editar: la próxima fecha que se veía (`Prestamo.guardada`). Si se pagó una cuota mientras tanto, `conflicto`. */
  visto?: string;
}

export function guardarPrestamo(id: string | null, datos: DatosPrestamo): Promise<{ id: string; creado?: boolean; sin_cambios?: boolean }> {
  return postJson("/api/prestamos/guardar", id ? { id, ...datos } : datos);
}

/** Apunta hoy un gasto por lo que debes y da el préstamo por terminado. */
export function terminarPrestamo(p: { id: string; visto: string; nota: string }): Promise<{ id: string; registro: string; terminado: true }> {
  return postJson("/api/prestamos/terminar", p);
}

/** Elimina el préstamo. Los registros de sus cuotas se quedan. */
export function borrarPrestamo(id: string): Promise<unknown> {
  return postJson("/api/prestamos/borrar", { id });
}

/** La TEA escrita en % («45,5») a fracción (0,455). `null` si no es un número entre 0 y 1000. */
export function teaDeTexto(texto: string): number | null {
  const limpio = texto.trim().replace(/\s|%/g, "").replace(",", ".");
  if (!/^\d+(\.\d{0,4})?$/.test(limpio)) return null;
  const pct = Number(limpio);
  return Number.isFinite(pct) && pct >= 0 && pct <= 1000 ? Math.round(pct * 1e6) / 1e8 : null;
}

/** Lo que se escribe en la hoja de una compra en cuotas, tal cual. */
export interface BorradorCuotas {
  nota: string;
  monto: string;
  tarjeta: string;
  fecha: string;
  subcategoria: string;
  cuotas: number;
  conIntereses: boolean;
  /** En %, como se escribe («45,5»). */
  tea: string;
  gracia: number;
  /** Con qué dato se calcula el interés: la TEA o la cuota que cobra el banco (PAGO-58). */
  desde?: "tea" | "cuota";
  /** La cuota del banco, como se escribe. */
  cuotaBanco?: string;
  /** La TEA de verdad de lo que dice `tea`, que va redondeado: sin tocar el campo, se guarda esta. */
  exacta?: { texto: string; tea: number };
  /** Lo elegido en «Esta compra es de un corte que ya cerró». */
  base?: BaseDeLaPrimeraCuota;
}

/** Un importe escrito; 0 si no lo es. */
export function importeDe(texto: string): number {
  const limpio = texto.trim().replace(/\s/g, "").replace(",", ".");
  return /^\d+(\.\d{0,2})?$/.test(limpio) ? Number(limpio) : 0;
}

/** Lo que da la cuota del banco escrita: la TEA, «sin intereses» o por qué no sirve. */
export const desdeLaCuota = (b: Pick<BorradorCuotas, "cuotaBanco" | "cuotas">, monto: number): DesdeCuota => teaDesdeCuota(monto, importeDe(b.cuotaBanco ?? ""), b.cuotas);

/** La TEA elegida, en fracción; o el campo que falta o no sirve. Sin intereses, 0. */
export function teaElegida(b: Pick<BorradorCuotas, "conIntereses" | "tea" | "desde" | "cuotaBanco" | "exacta" | "cuotas">, monto: number): number | "tea" | "cuota_banco" {
  if (!b.conIntereses) return 0;
  if (b.desde === "cuota") {
    const d = desdeLaCuota(b, monto);
    return d.tipo === "tea" ? d.tea : d.tipo === "sin_intereses" ? 0 : "cuota_banco";
  }
  const tea = b.exacta?.texto === b.tea ? b.exacta.tea : teaDeTexto(b.tea);
  return tea === null || tea <= 0 ? "tea" : tea;
}

/**
 * Lo que la hoja manda, o qué falta: `faltan` (monto, tarjeta o categoría al crear), `cuotas`, `tea`, `cuota_banco` o `fecha` (una
 * fecha futura). `hoy`: el día de hoy de la cuenta («AAAA-MM-DD»).
 */
export function datosDeCuotas(b: BorradorCuotas, nueva: boolean, hoy: string): DatosCuotas | "faltan" | "cuotas" | "tea" | "cuota_banco" | "fecha" {
  if (!Number.isInteger(b.cuotas) || b.cuotas < 2 || b.cuotas > 60) return "cuotas";
  const monto = importeDe(b.monto);
  const tea = teaElegida(b, monto);
  if (typeof tea === "string") return tea;
  const elegidas = { cuotas: b.cuotas, tea, gracia: Math.max(0, Math.trunc(b.gracia)) };
  if (!nueva) return b.base ? { ...elegidas, base: b.base } : elegidas;
  if (!(monto > 0) || !b.tarjeta || !b.subcategoria) return "faltan";
  if (!/^\d{4}-\d{2}-\d{2}$/.test(b.fecha) || b.fecha > hoy) return "fecha";
  return { ...elegidas, nota: b.nota.trim(), monto, tarjeta: b.tarjeta, fecha: b.fecha, subcategoria: b.subcategoria };
}

// ─── Correo del banco, reglas de captura y alertas (paridad 8/9) ─────────────────────────────────────────────────

export type { Alerta, TipoDeAlerta, DatoDeReporte, DiaDeReporte } from "../../worker/lecturas/alertas";
export type { CuentaConReglas, Regla, TipoDeRegla, ModoDeRegla } from "../../worker/lecturas/reglasCaptura";

/** La dirección del correo del banco y la confirmación de Gmail (`WebMailSettings` del gateway). */
export interface EstadoCorreo {
  direccion: string | null;
  ultimaRecepcionMs: number | null;
  gmailCodigo: { codigo: string; recibidoMs: number } | null;
  gmailEnlace: { url: string; recibidoMs: number } | null;
}

/** `correo: null` con `motivo`: el gateway no lo dio (apagado o caído); las reglas de las cuentas siguen. */
export interface PantallaCorreo {
  correo: EstadoCorreo | null;
  motivo?: "apagado" | "no_disponible";
  cuentas: CuentaConReglas[];
}

export function estadoCorreo(): Promise<PantallaCorreo> {
  return postJson("/api/correo/estado", {});
}

export function activarCorreo(): Promise<{ correo: EstadoCorreo | null }> {
  return postJson("/api/correo/activar", {});
}

/** Las IA con acceso a los datos (`/api/ia-conectadas`). `null`: el conector todavía no contesta a la web. */
export function iasConectadas(): Promise<{ conexiones: IAConectada[] | null }> {
  return postJson("/api/ia-conectadas/listar", {});
}

export function quitarIA(id: string): Promise<{ quitada: boolean }> {
  return postJson("/api/ia-conectadas/quitar", { id });
}

/** Lo que la hoja manda por regla: las que ya existían, con su `id` (conservan su fecha). */
export interface DatosRegla {
  id?: string;
  tipo: TipoDeRegla;
  valor: string;
  modo: ModoDeRegla;
}

export function guardarReglas(cuenta: string, reglas: readonly DatosRegla[]): Promise<{ cuenta: string; reglas: Regla[]; sin_cambios?: boolean }> {
  return postJson("/api/correo/reglas", { cuenta, reglas });
}

export function listarAlertas(): Promise<{ alertas: Alerta[] }> {
  return postJson("/api/alertas/listar", {});
}

/** Solo lo que cambia. Sin `id`, un recordatorio propio nuevo. */
export interface DatosAlerta {
  id?: string;
  nombre?: string;
  texto?: string;
  hora?: number;
  minuto?: number;
  activa?: boolean;
  icono?: string;
  color?: string;
  /** `null` = todos los días; si no, 1 = domingo … 7 = sábado. */
  dias?: number[] | null;
  reporte?: { dato: DatoDeReporte; dia: DiaDeReporte };
  orden?: number;
}

export function guardarAlerta(datos: DatosAlerta): Promise<{ id: string; creada?: boolean; sin_cambios?: boolean }> {
  return postJson("/api/alertas/guardar", datos);
}

export function borrarAlerta(id: string): Promise<{ id: string; borrada: boolean }> {
  return postJson("/api/alertas/borrar", { id });
}

// ─── El alta desde la web (paridad 9/9) ──────────────────────────────────────────────────────────────────────────

/** Activa la cuenta en la nube (`/api/onboarding/activar`). Idempotente: repetirla no cambia nada. */
export function activarAlta(): Promise<{ activada: boolean }> {
  return postJson("/api/onboarding/activar", {});
}

export interface CuentaDelAlta {
  nombre: string;
  /** El valor que guarda la app (`AccountType`): «General», «Efectivo», «Cuenta corriente», «Cuenta de ahorros» o «Tarjeta de crédito». */
  tipo: string;
  saldo: number;
}

/**
 * Termina el alta (`/api/onboarding/completar`): el nombre, «Solo gastos», la divisa principal, las cuentas con su saldo inicial
 * y, si se piden, las categorías de siempre, en el idioma de la página. `ya_hecho` si ya estaba terminada (un reintento).
 */
export function completarAlta(datos: { divisa: string; cuentas: CuentaDelAlta[]; categorias: boolean; idioma: string; zona: string; nombre: string; solo_gastos: boolean }): Promise<{ estado: "creada" | "ya_hecho" }> {
  return postJson("/api/onboarding/completar", datos);
}
