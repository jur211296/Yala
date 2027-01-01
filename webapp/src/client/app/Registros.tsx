/**
 * Registros: lista por días, primero lo último que se apuntó en cada uno, con los períodos, los filtros y la búsqueda de la app, y el detalle de cada uno.
 * El detalle trae «Editar» (abre la hoja de Nuevo registro con sus datos, la monta el Shell: `onEditar`) y «Eliminar», que pide
 * confirmación ahí mismo. Lo de un grupo se clasifica aquí y lo demás se cambia en el grupo. Tras guardar o borrar, `onCambio`
 * hace que el Shell vuelva a pedir lo que se ve (saldos, Panel y esta lista).
 *
 * Elegir varios (YAL-849, piezas en `registros/`): «Seleccionar» marca registros sueltos, un día o todo el período, y los borra o
 * los cambia de una vez; «Identificar duplicados» junta los posibles repetidos. Todo borrado, de uno o de muchos, espera unos
 * segundos con «Deshacer» (`borradoAplazado.ts`): mientras, no sale en la lista ni suma arriba.
 *
 * Arriba, lo que entró, lo que salió y lo que te queda en el período CON los filtros puestos, y en cada día lo
 * gastado: las dos cifras las da el servidor (`/api/registros/resumen`) con los mismos filtros que la lista. La hoja «Filtros», los chips y las flechas del período
 * están en `RegistrosFiltros.tsx`.
 *
 * Cada día es una tarjeta con sus registros en columnas (rediseño del 28-dic-2026, pieza 5). En escritorio ancho el detalle
 * se abre al costado al elegir un registro, sin tapar la lista, y se cierra con su ✕; más angosto, en una hoja. El detalle completo
 * (hora, transferencia, tipo de cambio, tu parte, cuotas, pago y metas) llega aparte (`useDetalle`).
 *
 * Lote 15: junto a los filtros, Lista o Calendario (`RegistrosCalendario.tsx`): tocar un día pide la lista de ese día y el
 * resumen sigue siendo el del período. «Exportar» abre su hoja (`registros/HojaExportar.tsx`): período, formato (Excel o CSV) y columnas,
 * y cuántos registros salen, como la app (YAL-865).
 *
 * Al volver a la pestaña (`refresco`) se piden otra vez tantos registros como había en pantalla, sin vaciarla. Si falla la
 * carga o el tramo siguiente, se ofrece «Reintentar» y lo ya cargado se queda.
 *
 * Los siguientes tramos de 50 se piden solos al acercarse al final. Si la lista cruza meses, cada uno lleva su cabecera con lo
 * gastado, que se queda arriba y lleva a otro mes (YAL-866).
 *
 * El período, las cuentas, las categorías y el registro abierto salen de la dirección (`dir`, ver `navegacion.ts`); el texto
 * buscado, su campo y los demás filtros, no: van en el historial (`desempaquetar`, en `api.ts`). Un enlace a un registro que no está en la lista lo busca aparte (`useRegistro`).
 */
import { Fragment, useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { CalendarDays, ChevronDown, Copy, CopyCheck, CreditCard, Download, List, ListChecks, Repeat, Scissors, Upload, Pencil, Search, SlidersHorizontal, Tag, Trash2, X } from "lucide-react";
import { locale, texts } from "../i18n";
import {
  anotarReciente,
  ApiError,
  deshacerVarios,
  desempaquetar,
  empaquetar,
  getJson,
  sinMontoSuelto,
  valores,
  VARIOS_MAX,
  type ConDevoluciones, type Cuenta,
  type Filtros,
  type GrupoDetalle,
  type GruposLista,
  type Movimiento,
  type OpcionesRegistros,
  type PaginaRegistros,
  type ResumenRegistros,
} from "./api";
import { buildCsv, cabeceras, celdas, leerParaExportar } from "./csv";
import { buildXlsx, nombreDelArchivo } from "./xlsx";
import { RegistrosCalendario, rotuloMes } from "./RegistrosCalendario";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import type { CampoDeBusqueda, DetalleRegistro as Extra, Elegible } from "../../worker/lecturas/registros";
import { money, todayKey } from "./format";
import { CuotasDesdeRegistro } from "./Cuotas";
import { DetalleRegistro, DiaRegistros, FilaRegistro } from "./FilaRegistro";
import { RotuloDeCifra, useCifraDelPeriodo, type CifraDelPeriodo } from "./CifraGrande";
import { gastadoDelDia, mesesConDatos, mesesDeLaLista, MINIMO, resumenDelDia, tipoALaVista, tituloDe, type MesDeLista } from "./registro";
import type { ParaPartir } from "../../worker/recetaDeTuParte";
import { tLista as tl } from "../i18n/areas/registros-lista";
import { tExportar } from "../i18n/areas/exportar";
import { tApuntar } from "../i18n/areas/apuntar";
import { tAcciones as ta } from "../i18n/areas/registros-acciones";
import { tVarios as tv } from "../i18n/areas/registros-varios";
import { PLAZO_PARA_DESHACER_MS } from "./borradoAplazado";
import { consultaDeTexto } from "./buscarEnCampo";
import { compartir } from "./filtrosCompartidos";
import { BarraDeEleccion, PreguntaDeBorrado } from "./registros/Elegir";
import { CambiarCategoria } from "./registros/CambiarCategoria";
import { EditarVarios } from "./registros/EditarVarios";
import { csvDeMisGrupos } from "./registros/exportar";
import { HojaExportar, type LoQueSale } from "./registros/HojaExportar";
import { csvDelGrupo } from "./GrupoEstadisticas";
import { HacerRecurrente } from "./registros/HacerRecurrente";
import { avisoDeBorrado, CuerpoDeBorrado, ListaDeDevoluciones, TarjetaDelGasto, TarjetaMiParte, useSueltas } from "./registros/MiParteGasto";
import { MenuDeFila, type Accion, type AperturaDeMenu } from "./registros/MenuDeFila";
import { PartirTuParte, usePartir } from "./registros/PartirTuParte";
import { accionesDe } from "./registros/acciones";
import { ChipsDeCampo } from "./registros/CampoDeBusqueda";
import { useBorrado } from "./registros/useBorrado";
import { Repetidos } from "./registros/Repetidos";
import { alternar, mensajeDeBorrado, porDia, queSeBorra, textoDeFalloEnLote } from "./registros/seleccion";
import { Hoja } from "./Hoja";
import { HojaImportar } from "./Importar";
import { tImportar as ti } from "../i18n/areas/importar";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion } from "./navegacion";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tCuotasCompras } from "../i18n/areas/cuotas-compras";
import { tNavegacion } from "../i18n/areas/navegacion";
import { tRegistros as tr } from "../i18n/areas/registros";
import { Monto } from "./Monto";
import { Vacio } from "./mascota/Vacio";
import { ChipsFiltros, HojaFiltros, nombrePeriodo, nombresDeFiltros, SelectorPeriodo, SelectorTipo, type SeccionFiltros } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Periodo } from "../../worker/lecturas/periodos";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { calendarioDePrefs, periodoInicial, prefs } from "./preferencias";

const t = texts();
const tc = deArea(TEXTOS);

/**
 * El filtro con el que abre Registros la búsqueda ⌘K: identificadores, no nombres (`categoria` puede ser una subcategoría).
 * Un texto busca en todo el tiempo; una cuenta o una categoría, en el mes.
 */
export interface FiltroInicial {
  cuenta?: string;
  categoria?: string;
  texto?: string;
  /** En qué campo se buscó el texto. */
  campo?: CampoDeBusqueda;
}

/** La dirección de Registros. El período con que abre (el de la app; si no, este mes) es lo de siempre y no se escribe. */
export function urlRegistros(q: { periodo?: string; cuenta?: string; categoria?: string }, id?: string): string {
  const { periodo, cuenta, categoria } = q;
  return escribirDireccion({ sec: "registros", id, q: { periodo: periodo === periodoInicial().tipo ? undefined : periodo, cuenta, categoria } }, "panel");
}

/** Los registros que ya se abrieron en esta visita: al volver a uno no hay que buscarlo. */
const vistos = new Map<string, Movimiento>();
export function recordar(m: Movimiento): void {
  vistos.set(m.id, m);
}

/** El registro de un enlace: él, todavía buscándolo, o por qué no sale. */
export type Hallado = Movimiento | "buscando" | "no" | "fallo";

async function buscarRegistro(id: string): Promise<Movimiento | "no"> {
  try {
    return (await getJson<PaginaRegistros>(`/api/registros?${new URLSearchParams({ id })}`)).movimientos[0] ?? "no";
  } catch (e) {
    // Un identificador que no lo es tampoco está.
    if (e instanceof ApiError && e.status === 400) return "no";
    throw e;
  }
}

/** El registro que dice la dirección. `lista`: los que ya están en pantalla (`null`: aún no llegaron). */
export function useRegistro(id: string | null, lista: readonly Movimiento[] | null, refresco = 0): { hallado: Hallado | null; reintentar: () => void } {
  const [otro, setOtro] = useState<{ id: string; r: Movimiento | "no" | "fallo" } | null>(null);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const aMano = id === null ? undefined : (lista?.find((m) => m.id === id) ?? vistos.get(id));
  const falta = id !== null && !aMano && lista !== null;
  useEffect(() => {
    if (!falta) return;
    setOtro(null);
    return pedir(buscarRegistro(id), (r) => setOtro({ id, r }), () => setOtro({ id, r: "fallo" }));
  }, [falta, id, intento, pedir]);
  // Uno que no está en la lista (abierto por su enlace) no se entera de que cambió: se busca otra vez, con el de antes a la vista.
  const primero = useRef(refresco);
  const deFuera = id !== null && lista !== null && !lista.some((m) => m.id === id);
  useEffect(() => {
    if (primero.current === refresco) return;
    primero.current = refresco;
    if (!deFuera || id === null) return;
    return pedir(
      buscarRegistro(id),
      (r) => {
        if (r === "no") vistos.delete(id);
        else vistos.set(id, r);
        setOtro({ id, r });
      },
      () => undefined,
    );
  }, [refresco, deFuera, id, pedir]);
  return { hallado: id === null ? null : (aMano ?? (otro?.id === id ? otro.r : "buscando")), reintentar: () => setIntento((n) => n + 1) };
}

/** Lo que el detalle de la app enseña y la fila no trae, por registro, y con qué refresco se pidió. */
const detalles = new Map<string, { v: Extra; refresco: number }>();

/**
 * El detalle completo de un registro. `extra` en `null`: aún no llegó, y se ven los datos de la fila. Al volver a la pestaña o al
 * guardar algo (`refresco`) se pide otra vez, con el de antes a la vista. `fallo`: no llegó el último.
 */
export function useDetalle(id: string, refresco: number): { extra: Extra | null; fallo: boolean; reintentar: () => void } {
  const [, setVersion] = useState(0);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  useEffect(() => {
    setFallo(false);
    if (detalles.get(id)?.refresco === refresco) return;
    return pedir(
      getJson<PaginaRegistros>(`/api/registros?${new URLSearchParams({ id, detalle: "1" })}`),
      (p) => {
        if (p.detalle) detalles.set(id, { v: p.detalle, refresco });
        // Sin fila, el registro ya no está: lo dirá la lista.
        else setFallo(p.movimientos.length > 0);
        setVersion((n) => n + 1);
      },
      () => setFallo(true),
    );
  }, [id, refresco, intento, pedir]);
  return { extra: detalles.get(id)?.v ?? null, fallo, reintentar: () => setIntento((n) => n + 1) };
}

/** Los nombres de los grupos ya leídos en esta visita. */
const nombresDeGrupo = new Map<string, string>();

/** El nombre de un grupo, o `null` si aún no llega o no te llega a la web. */
function useNombreDeGrupo(id: string | null): string | null {
  const [, setVersion] = useState(0);
  const [pedir] = useState(ultimoPedido);
  useEffect(() => {
    if (id === null || nombresDeGrupo.has(id)) return;
    return pedir(
      getJson<{ nombre: string }>(`/api/grupos/detalle?${new URLSearchParams({ id })}`),
      (g) => {
        nombresDeGrupo.set(id, g.nombre);
        setVersion((n) => n + 1);
      },
      // Sin el nombre se dice «gasto de grupo», como antes.
      () => undefined,
    );
  }, [id, pedir]);
  return id === null ? null : (nombresDeGrupo.get(id) ?? null);
}

/** Los nombres de los grupos de estas filas. Los que faltan se piden todos de una vez; sin ellos, la fila va sin su grupo. */
function useNombresDeGrupo(filas: readonly Movimiento[] | null): ReadonlyMap<string, string> {
  const [, setVersion] = useState(0);
  const pedidos = useRef(new Set<string>());
  const [pedir] = useState(ultimoPedido);
  const faltan = [...new Set((filas ?? []).flatMap((m) => (m.grupo_id && !nombresDeGrupo.has(m.grupo_id) && !pedidos.current.has(m.grupo_id) ? [m.grupo_id] : [])))].sort().join(",");
  useEffect(() => {
    if (!faltan) return;
    for (const id of faltan.split(",")) pedidos.current.add(id);
    void pedir(
      getJson<GruposLista>("/api/grupos"),
      (l) => {
        for (const g of l.grupos) if (g.nombre) nombresDeGrupo.set(g.id, g.nombre);
        setVersion((n) => n + 1);
      },
      () => undefined,
    );
  }, [faltan, pedir]);
  return nombresDeGrupo;
}

/** Cuántos caben en `sin=…` sin pasarse de lo que admite una dirección. */
const SIN_MAX = 200;

/** La vista de Registros (Lista o Calendario) vive en la pestaña, no en la dirección. */
const CLAVE_VISTA = "yala.registros.vista";
function vistaGuardada(): "lista" | "calendario" {
  try {
    return sessionStorage.getItem(CLAVE_VISTA) === "calendario" ? "calendario" : "lista";
  } catch {
    return "lista";
  }
}

/** Descarga un archivo armado aquí, sin pasar por el servidor. */
function download(name: string, content: string | Uint8Array, tipo = "text/csv;charset=utf-8"): void {
  const url = URL.createObjectURL(new Blob([content as BlobPart], { type: tipo }));
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  window.setTimeout(() => URL.revokeObjectURL(url), 1_000);
}

/** Los registros de unos filtros: la primera página, o las que hagan falta para volver a tener `cuantos`. */
async function leerRegistros(query: string, cuantos: number): Promise<PaginaRegistros> {
  const movimientos: Movimiento[] = [];
  let cursor: string | null = null;
  for (;;) {
    const q = new URLSearchParams(query);
    if (cuantos > 50) q.set("limite", "200");
    if (cursor) q.set("cursor", cursor);
    const p: PaginaRegistros = await getJson<PaginaRegistros>(`/api/registros?${q}`);
    movimientos.push(...p.movimientos);
    cursor = p.siguiente_cursor;
    if (!cursor || movimientos.length >= cuantos) return { ...p, movimientos };
  }
}

/** Desde qué ancho de ventana el detalle va al costado de la lista: donde la barra lateral ya va completa. */
const ANCHO_DETALLE = "(min-width: 1121px)";

/** ¿La ventana es lo bastante ancha para lista y detalle lado a lado? Sigue a la ventana si cambia de tamaño. */
export function useAncho(query: string): boolean {
  const [ok, setOk] = useState(() => typeof window.matchMedia === "function" && window.matchMedia(query).matches);
  useEffect(() => {
    if (typeof window.matchMedia !== "function") return;
    const mq = window.matchMedia(query);
    const on = () => setOk(mq.matches);
    on();
    mq.addEventListener("change", on);
    return () => mq.removeEventListener("change", on);
  }, [query]);
  return ok;
}

export function Registros({
  dir,
  texto: buscar,
  cuentas,
  onToast,
  refresco,
  onEditar,
  onDuplicar,
  onCambio,
}: {
  /** Los filtros y el registro abierto. */
  dir: Direccion;
  /** El texto buscado. */
  texto: string;
  cuentas: Cuenta[];
  onToast?: (s: string) => void;
  /** Sube al volver a la pestaña: hay que volver a pedir lo que se ve. */
  refresco: number;
  /** «Editar» del detalle: el Shell abre la hoja con el registro. Sin ella, el detalle solo se mira. */
  onEditar?: (m: Movimiento) => void;
  /** «Duplicar»: el Shell abre la hoja de uno nuevo con lo de este. */
  onDuplicar?: (m: Movimiento) => void;
  /** Se guardó o se borró algo: hay que volver a pedir lo que se ve. */
  onCambio?: () => void;
}) {
  const guardado = useMemo(() => desempaquetar(buscar, dir.q), [buscar, dir.q.cuenta, dir.q.categoria]);
  const estado = { ...guardado, periodo: leerPeriodo(dir.q.periodo) ?? periodoInicial() };
  /** «Solo gastos» de la app: la lista y el resumen, solo con gastos. El archivo de «Exportar» los lleva todos, como el de la app. */
  const { soloGastos } = prefs();
  const { filtros, periodo } = estado;
  const urlDe = (e: typeof estado, id?: string) => urlRegistros({ ...e.filtros, periodo: escribirPeriodo(e.periodo) }, id);
  /** Otro filtro: la lista es otra, así que el registro abierto se suelta. Lo elegido vale también al entrar en el Panel y en Estadísticas. */
  const filtrar = (cambio: Partial<typeof estado>) => {
    const e = { ...estado, ...cambio };
    if (opciones) e.filtros = sinMontoSuelto(e.filtros, opciones.divisas);
    compartir("registros", e.periodo, cambio.filtros && e.filtros);
    nav().ir(urlDe(e), { reemplazar: true, texto: empaquetar(e) });
  };
  const hojaFiltros = capaDe(usePaso(), "filtros");
  const [cal, setCal] = useState<Calendario>(() => calendarioDePrefs(todayKey()));
  const [opciones, setOpciones] = useState<OpcionesRegistros | null>(null);
  const [opcionesFallo, setOpcionesFallo] = useState(false);
  const [texto, setTexto] = useState(guardado.texto);
  const [exportando, setExportando] = useState<number | null>(null);
  const [items, setItems] = useState<Movimiento[] | null>(null);
  const [cursor, setCursor] = useState<string | null>(null);
  const [error, setError] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [masError, setMasError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [divisaDia, setDivisaDia] = useState<string | null>(null);
  const [resumen, setResumen] = useState<ResumenRegistros | null>(null);
  const [resumenFallo, setResumenFallo] = useState(false);
  const ancho = useAncho(ANCHO_DETALLE);
  const seq = useRef(0);
  /** Los filtros de los registros que están en pantalla (`null`: ninguno). */
  const enPantalla = useRef<string | null>(null);
  const [pedirResumen] = useState(ultimoPedido);
  const resumenDe = useRef<string | null>(null);
  const [vista, setVista] = useState<"lista" | "calendario">(vistaGuardada);
  const [dia, setDia] = useState<string | null>(null);
  const [mesCal, setMesCal] = useState<string | null>(null);
  /** Eligiendo varios: los marcados. `null`: no se está eligiendo. */
  const [marcados, setMarcados] = useState<ReadonlySet<string> | null>(null);
  /** Todos los del período con los filtros puestos; `null` hasta que llegan. */
  const [elegibles, setElegibles] = useState<{ registros: Elegible[]; divisa: string } | null>(null);
  const [verRepetidos, setVerRepetidos] = useState(false);
  /** El menú de una fila (YAL-850), y lo que se abre desde él o desde el detalle. */
  const [menu, setMenu] = useState<AperturaDeMenu | null>(null);
  const [accion, setAccion] = useState<{ que: "categoria" | "recurrente" | "eliminar" | "cuotas"; m: Movimiento } | { que: "partir"; p: ParaPartir } | null>(null);
  const [hojaVarios, setHojaVarios] = useState<"borrar" | "editar" | null>(null);
  /** «Cambiaste 3 registros · Deshacer», mientras dura. */
  const [avisoVarios, setAvisoVarios] = useState<{ texto: string; deshacer: () => void } | null>(null);
  const hojaExportar = capaDe(usePaso(), "exportar");
  const hojaImportar = capaDe(usePaso(), "importar");

  const cargarOpciones = () => {
    setOpcionesFallo(false);
    getJson<OpcionesRegistros>("/api/registros/filtros").then(setOpciones, () => setOpcionesFallo(true));
  };
  useEffect(cargarOpciones, []);

  // El texto se busca al dejar de escribir, con los filtros que haya en ese momento.
  const anotado = useRef(guardado.texto);
  const filtrosAhora = useRef(filtros);
  filtrosAhora.current = filtros;
  const campoAhora = useRef(guardado.campo);
  campoAhora.current = guardado.campo;
  useEffect(() => {
    if (texto.trim() === anotado.current) return;
    const id = window.setTimeout(() => {
      anotado.current = texto.trim();
      nav().anotarTexto(empaquetar({ texto: anotado.current, filtros: filtrosAhora.current, campo: campoAhora.current }));
    }, 350);
    return () => window.clearTimeout(id);
  }, [texto]);
  // Y si cambia por otro lado (Atrás, la búsqueda ⌘K, «Limpiar»), el campo lo enseña.
  useEffect(() => {
    if (guardado.texto === anotado.current) return;
    anotado.current = guardado.texto;
    setTexto(guardado.texto);
  }, [guardado.texto]);

  const { ocultos, esperando, pedir: pedirElBorrado, deshacer: deshacerBorrado } = useBorrado({ onToast, onCambio });
  /** Esconde estos registros, avisa con «Deshacer» y los borra al terminar el plazo. */
  const pedirBorrado = (ids: string[], texto: string, con?: ConDevoluciones) => {
    if (ids.length === 0) return;
    setAvisoVarios(null);
    pedirElBorrado(ids, texto, con);
    for (const id of [...ids, ...(con?.ids ?? [])]) olvidar(id);
  };
  useEffect(() => {
    if (!avisoVarios) return;
    const reloj = window.setTimeout(() => setAvisoVarios(null), PLAZO_PARA_DESHACER_MS);
    return () => window.clearTimeout(reloj);
  }, [avisoVarios]);

  const enDireccion = escribirPeriodo(periodo);
  const query = useMemo(
    () => new URLSearchParams({ periodo: enDireccion, ...filtros, ...(soloGastos ? { tipo: "gasto" } : {}), ...consultaDeTexto(guardado.texto, guardado.campo) }).toString(),
    [enDireccion, filtros, guardado.texto, guardado.campo, soloGastos],
  );
  /** Lo que «Exportar» puede aplicar: sin el recorte de «Solo gastos», que la app tampoco lleva al archivo (REG-06). */
  const filtrosDelArchivo = useMemo((): Record<string, string> => ({ ...filtros, ...consultaDeTexto(guardado.texto, guardado.campo) }), [filtros, guardado.texto, guardado.campo]);
  // Otro período u otros filtros: el día elegido en el calendario se suelta y el mes vuelve al del período.
  useEffect(() => {
    setDia(null);
    setMesCal(null);
  }, [query]);
  // Lo que espera su borrado tampoco suma arriba. Con más de los que caben en una dirección, las cifras esperan al borrado.
  const sinSumar = esperando && esperando.ids.length <= SIN_MAX ? `&sin=${esperando.ids.join(",")}` : "";
  const cambiarVista = (v: "lista" | "calendario") => {
    setVista(v);
    if (v === "lista") setDia(null);
    try {
      sessionStorage.setItem(CLAVE_VISTA, v);
    } catch {
      // Sin almacenamiento de la pestaña, la vista dura lo que la pantalla.
    }
  };
  /** La lista: la del período o, con un día elegido en el calendario, la de ese día con los mismos filtros. */
  const queryLista = useMemo(() => {
    if (!dia || vista !== "calendario") return query;
    const q = new URLSearchParams(query);
    q.set("periodo", `${dia}_${dia}`);
    return q.toString();
  }, [query, dia, vista]);

  useEffect(() => {
    // Los mismos filtros que ya se ven: se recargan por detrás. Con «Cargar más» a medias, se deja para la próxima.
    const porDetras = enPantalla.current === queryLista;
    if (porDetras && loadingMore) return;
    const mine = ++seq.current;
    if (!porDetras) {
      enPantalla.current = null;
      setItems(null);
      setCursor(null);
    }
    setError(false);
    setMasError(false);
    leerRegistros(queryLista, porDetras ? (items?.length ?? 0) : 0).then(
      (p) => {
        if (mine !== seq.current) return;
        enPantalla.current = queryLista;
        setItems(p.movimientos);
        setCursor(p.siguiente_cursor);
        setDivisaDia(p.divisa_preferida ?? null);
        if (p.calendario) setCal(p.calendario);
      },
      () => mine === seq.current && setError(true),
    );
    // `items` y `loadingMore` se leen como están al recargar: que cambien no vuelve a pedir nada.
  }, [queryLista, intento, refresco]);

  // «Te queda» y lo gastado de cada día, con los mismos filtros que la lista.
  useEffect(() => {
    if (resumenDe.current !== query) {
      resumenDe.current = null;
      setResumen(null);
    }
    setResumenFallo(false);
    return pedirResumen(
      getJson<ResumenRegistros>(`/api/registros/resumen?${query}${sinSumar}`),
      (r) => {
        resumenDe.current = query;
        setResumen(r);
      },
      () => setResumenFallo(true),
    );
  }, [query, sinSumar, intento, refresco, pedirResumen]);

  // Eligiendo varios hace falta saber qué hay en todo el período, no solo lo que ya se cargó.
  const eligiendo = marcados !== null;
  const [pedirElegibles] = useState(ultimoPedido);
  useEffect(() => {
    if (!eligiendo) return;
    return pedirElegibles(
      getJson<{ registros: Elegible[]; divisa: string }>(`/api/registros/seleccion?${queryLista}`),
      setElegibles,
      () => onToast?.(t.app.noCargo),
    );
    // `onToast` no vuelve a pedir nada.
  }, [eligiendo, queryLista, refresco, pedirElegibles]);
  // Otros filtros u otro día: es otra lista, y lo marcado ya no se ve.
  useEffect(() => {
    setElegibles(null);
    setMarcados((m) => (m ? new Set() : m));
  }, [queryLista]);

  const more = () => {
    if (!cursor || loadingMore) return;
    // Pedido nuevo: si había una recarga por detrás, se descarta (su página acabaría en otro sitio que este cursor).
    const mine = ++seq.current;
    setLoadingMore(true);
    setMasError(false);
    const q = new URLSearchParams(queryLista);
    q.set("cursor", cursor);
    getJson<PaginaRegistros>(`/api/registros?${q}`)
      .then((p) => {
        if (mine !== seq.current) return;
        setItems((prev) => [...(prev ?? []), ...p.movimientos]);
        setCursor(p.siguiente_cursor);
      }, () => mine === seq.current && setMasError(true))
      .finally(() => setLoadingMore(false));
  };

  // Al acercarse al final, el tramo siguiente se pide solo (REG-34). Tras un fallo no insiste: queda «Reintentar».
  const fin = useRef<HTMLDivElement>(null);
  const masAhora = useRef(more);
  masAhora.current = more;
  const solo = cursor !== null && !masError && typeof IntersectionObserver === "function";
  useEffect(() => {
    if (!solo || loadingMore || !fin.current) return;
    const o = new IntersectionObserver((e) => e.some((x) => x.isIntersecting) && masAhora.current(), { rootMargin: "800px 0px" });
    o.observe(fin.current);
    return () => o.disconnect();
  }, [solo, loadingMore, cursor]);

  // «Ir a otro mes»: si aún no está en pantalla, se trae todo hasta él, y entonces se baja hasta su cabecera.
  const [mesBuscado, setMesBuscado] = useState<string | null>(null);
  const irAlMes = async (mes: string) => {
    const yaEsta = (l: readonly Movimiento[]) => l.some((m) => (m.fecha ?? "").slice(0, 7) <= mes);
    let lista = items ?? [];
    let c = cursor;
    if (c && !yaEsta(lista)) {
      const mine = ++seq.current;
      setLoadingMore(true);
      setMasError(false);
      try {
        while (c && !yaEsta(lista)) {
          const q = new URLSearchParams(queryLista);
          q.set("limite", "200");
          q.set("cursor", c);
          const p: PaginaRegistros = await getJson<PaginaRegistros>(`/api/registros?${q}`);
          if (mine !== seq.current) return;
          lista = [...lista, ...p.movimientos];
          c = p.siguiente_cursor;
        }
        setItems(lista);
        setCursor(c);
      } catch {
        if (mine === seq.current) setMasError(true);
        return;
      } finally {
        setLoadingMore(false);
      }
    }
    setMesBuscado(mes);
  };
  useEffect(() => {
    if (!mesBuscado) return;
    setMesBuscado(null);
    document.getElementById(`mes-${mesBuscado}`)?.scrollIntoView({ block: "start" });
  }, [mesBuscado, items]);

  // Exportar: lo que se eligió en su hoja, de 200 en 200 y sin tope, con las columnas que solo sabe el servidor. El archivo se
  // arma aquí.
  const exportar = async ({ formato, columnas, consulta, grupos }: LoQueSale) => {
    if (exportando !== null) return;
    setExportando(0);
    // `hojaExportar` es la de este clic: si se cierra a mitad, el archivo se descarga igual y no se sale de Registros.
    try {
      const filas = await leerParaExportar<Movimiento>(
        (cursorDelArchivo) => {
          const q = new URLSearchParams(consulta);
          q.set("limite", "200");
          if (cursorDelArchivo) q.set("cursor", cursorDelArchivo);
          return getJson<PaginaRegistros>(`/api/registros?${q}`);
        },
        {
          alAvanzar: setExportando,
          // El límite de peticiones se espera; un corte de la nube o de la red, unos segundos.
          esperar: (err) => (err instanceof ApiError && err.status !== 429 && err.status !== 503 ? null : err instanceof ApiError && err.status === 429 ? 20_000 : 3_000),
        },
      );
      if (filas.length === 0) {
        onToast?.(t.csv.vacio);
        return;
      }
      if (formato === "xlsx") {
        download(
          nombreDelArchivo(td.archivo, cal.hoy, locale(), "xlsx"),
          buildXlsx(cabeceras(columnas), celdas(filas, columnas), td.archivo),
          "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        );
      } else {
        download(nombreDelArchivo(td.archivo, cal.hoy, locale(), "csv"), buildCsv(filas, columnas));
      }
      // Los grupos, en un archivo aparte. Si falla, el de los registros ya bajó.
      let aviso = t.csv.listo(filas.length);
      if (grupos) {
        try {
          const lista = await getJson<GruposLista>("/api/grupos");
          const detalles: GrupoDetalle[] = [];
          for (const g of lista.grupos) if (!g.archivado) detalles.push(await getJson<GrupoDetalle>(`/api/grupos/detalle?${new URLSearchParams({ id: g.id })}`));
          const csv = csvDeMisGrupos(detalles, csvDelGrupo);
          if (csv) download(nombreDelArchivo(t.app.grupos, cal.hoy, locale(), "csv"), csv);
        } catch {
          aviso = tExportar.gruposFallo;
        }
      }
      onToast?.(aviso);
      nav().cerrarSuya(hojaExportar);
    } catch {
      onToast?.(t.csv.error);
    } finally {
      setExportando(null);
    }
  };

  const groups = useMemo(() => {
    const out: { day: string | null; rows: Movimiento[] }[] = [];
    for (const m of items ?? []) {
      if (ocultos.has(m.id)) continue;
      const last = out[out.length - 1];
      if (last && last.day === m.fecha) last.rows.push(m);
      else out.push({ day: m.fecha, rows: [m] });
    }
    return out;
  }, [items, ocultos]);

  const aElegir = useMemo(() => (elegibles?.registros ?? []).filter((r) => !ocultos.has(r.id)), [elegibles, ocultos]);
  const losDelDia = useMemo(() => porDia(aElegir), [aElegir]);
  const elegidos = useMemo(() => aElegir.filter((r) => marcados?.has(r.id)), [aElegir, marcados]);
  const paraBorrar = useMemo(() => queSeBorra(elegidos, aElegir, elegibles?.divisa ?? ""), [elegidos, aElegir, elegibles]);
  /** Las devoluciones que se quedarían sin su gasto al eliminar lo elegido, o el registro del menú. */
  const sueltas = useSueltas(hojaVarios === "borrar" && paraBorrar.ids.length > 0 ? paraBorrar.ids : accion?.que === "eliminar" && accion.m.mi_parte ? [accion.m.id] : null);
  const idsElegidos = useMemo(() => elegidos.map((r) => r.id), [elegidos]);
  const alternarUno = (id: string) => setMarcados((m) => alternar(m ?? new Set(), [id]));
  const dejarDeElegir = () => {
    setMarcados(null);
    setHojaVarios(null);
  };
  const empezarAElegir = () => {
    setVerRepetidos(false);
    if (dir.id !== null) nav().ir(urlDe(estado), { reemplazar: true, texto: buscar });
    setMarcados(new Set());
  };

  /** Lo gastado en un día. Si el resumen no llegó, lo que suman las filas; el último día de la página puede seguir en la otra. */
  const gastado = (g: (typeof groups)[number], ultimo: boolean): number | null => {
    if (resumen) {
      const v = resumen.dias[g.day ?? ""] ?? 0;
      return v >= 0.005 ? v : null;
    }
    return resumenFallo && !(cursor && ultimo) ? gastadoDelDia(g.rows) : null;
  };
  // La cifra que eligió la persona para toda la app (PANEL-14). En «Solo gastos» no hay ninguna que elegir.
  const grande = useCifraDelPeriodo({ periodo, cal, filtros, neto: resumen && { importe: resumen.neto, aproximado: resumen.aproximado.neto }, refresco, pide: !soloGastos });
  const abrirFiltros = (seccion?: SeccionFiltros) => nav().abrir(seccion ? { tipo: "filtros", seccion } : { tipo: "filtros" });
  const idsDelDia = (g: (typeof groups)[number]) => losDelDia.get(g.day ?? "") ?? g.rows.map((m) => m.id);
  const cuantos = (clave: "cuenta" | "categoria") => valores(filtros, clave).length + valores(filtros, `no_${clave}`).length;
  // Gastos o Ingresos ya se ve en su selector: el número de «Filtros» cuenta lo demás.
  const tipoAparte = !soloGastos && tipoALaVista(filtros) !== null;
  const total = Object.keys(filtros).filter((k) => !(tipoAparte && k === "tipo")).length;
  const { hallado, reintentar: buscarOtraVez } = useRegistro(dir.id, items ?? (error ? [] : null), refresco);
  const abierto = ancho ? hallado : null;
  const abiertoId = typeof abierto === "object" ? abierto?.id : undefined;
  const abrir = (m: Movimiento) => {
    recordar(m);
    // Con uno ya abierto al lado, el siguiente ocupa su paso: Atrás vuelve a la lista, no por todos los que se miraron.
    nav().ir(urlDe(estado, m.id), { reemplazar: dir.id !== null, texto: buscar });
  };
  /** El gasto de una devolución, o una de sus devoluciones: ocupa su paso, y Atrás vuelve al que se miraba. */
  const abrirDeLaUnion = (id: string) => nav().ir(urlDe(estado, id), { texto: buscar });
  /** Cierra el detalle del costado; el foco vuelve a su fila, que la ✕ desaparece. */
  const cerrarDetalle = () => {
    document.querySelector<HTMLElement>('.reg-lista .fila-btn[aria-current="true"]')?.focus({ preventScroll: true });
    nav().cerrar(urlDe(estado));
  };
  const limpiar = () => filtrar({ filtros: {}, texto: "" });
  const reintentar = () => setIntento((n) => n + 1);

  const lim = limites(periodo, cal);
  const cuantosPorDia = resumen?.cuantos ?? {};
  const meses = mesesConDatos(lim.desde, lim.hasta, cal.hoy, cuantosPorDia);
  const mesVisto = mesCal && meses.includes(mesCal) ? mesCal : (meses.find((m) => m === (cal.hoy < lim.hasta ? cal.hoy : lim.hasta).slice(0, 7)) ?? meses[meses.length - 1]!);
  const calendario =
    vista !== "calendario" ? null : resumen ? (
      <>
        <RegistrosCalendario
          mes={mesVisto}
          meses={meses}
          onMes={(m) => {
            setMesCal(m);
            setDia(null);
          }}
          desde={lim.desde}
          hasta={lim.hasta}
          hoy={cal.hoy}
          fw={cal.primerDia}
          gastos={resumen.dias}
          entradas={resumen.entradas ?? {}}
          divisa={resumen.divisa}
          elegido={dia}
          onDia={setDia}
        />
        {dia ? (
          <p className="rcal-dia" role="status">
            {resumenDelDia(resumen.dias[dia] ?? 0, resumen.entradas?.[dia] ?? 0, resumen.divisa) || t.app.sinRegistros}
          </p>
        ) : null}
      </>
    ) : resumenFallo ? (
      <NoCargo onRetry={reintentar} />
    ) : (
      <div className="rcal" aria-busy="true">
        <div className="skel" style={{ width: "40%" }} />
        <div className="skel" style={{ height: 180 }} />
      </div>
    );

  /** La cabecera de cada mes, si la lista cruza meses. Sin el resumen, los que ya se cargaron y sin sus cifras. */
  const enUnDia = vista === "calendario" && dia !== null;
  const deLaLista: MesDeLista[] = enUnDia ? [] : mesesDeLaLista(cuantosPorDia, resumen?.dias ?? {});
  const cargados = [...new Set(groups.map((g) => (g.day ?? "").slice(0, 7)))].filter(Boolean);
  const cruzaMeses = !enUnDia && (resumen ? deLaLista.length : cargados.length) >= 2;
  const cabeceraDeMes = (mes: string) => (
    <CabeceraDeMes key={`mes-${mes}`} mes={mes} meses={resumen ? deLaLista : cargados.map((m) => ({ mes: m, registros: 0, gastado: 0 }))} divisa={resumen?.divisa ?? null} onIr={(m) => void irAlMes(m)} />
  );
  const nombresDeGrupos = useNombresDeGrupo(items);

  const lista = (
    <section className="reg-lista" aria-busy={items === null && !error} aria-label={t.app.registros}>
      {calendario}
      {error && items === null ? <NoCargo onRetry={reintentar} /> : null}
      {items === null && !error ? (
        <div className="cd">
          <div className="skel" style={{ width: "40%" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : null}
      {items && groups.length === 0 && !cursor && !(calendario && dia) ? (
        <div className="cd">
          <Vacio
            estado="ayuda"
            titulo={t.app.sinRegistros.replace(/[.。]$/, "")}
            texto={guardado.texto ? t.bus.sinResultados(guardado.texto) : null}
            accion={
              guardado.texto || Object.keys(filtros).length > 0 ? (
                <button className="btn-s" type="button" onClick={limpiar}>
                  {tr.limpiar}
                </button>
              ) : undefined
            }
          />
        </div>
      ) : null}
      {groups.map((g, i) => {
        const mes = (g.day ?? "").slice(0, 7);
        return (
          <Fragment key={`${g.day}-${i}`}>
            {cruzaMeses && mes && mes !== (groups[i - 1]?.day ?? "").slice(0, 7) ? cabeceraDeMes(mes) : null}
            <div className="reg-dia">
              <DiaRegistros
                dia={g.day}
                hoy={cal.hoy}
                gastado={gastado(g, i === groups.length - 1)}
                divisa={resumen?.divisa ?? divisaDia}
                eleccion={
                  marcados
                    ? {
                        marcado: idsDelDia(g).every((id) => marcados.has(id)),
                        alternar: () => setMarcados(alternar(marcados, idsDelDia(g))),
                      }
                    : undefined
                }
              />
              <div className="reg-t">
                {g.rows.map((m) => (
                  <FilaRegistro
                    key={m.id}
                    m={m}
                    ancha
                    grupo={m.grupo_id ? (nombresDeGrupos.get(m.grupo_id) ?? null) : null}
                    onOpen={abrir}
                    abierta={abiertoId === m.id}
                    onMenu={onCambio && !marcados ? (d) => setMenu({ m, ...d }) : undefined}
                    eleccion={marcados ? { marcada: marcados.has(m.id), alternar: alternarUno } : undefined}
                  />
                ))}
              </div>
            </div>
          </Fragment>
        );
      })}
      {masError ? (
        <p className="empty" role="alert">
          {t.app.noCargo}
        </p>
      ) : null}
      {solo ? (
        <div ref={fin} className="reg-mas" aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "70%" }} />
        </div>
      ) : null}
      {cursor && !solo ? (
        <button className="more" type="button" onClick={more} disabled={loadingMore}>
          {masError ? t.app.reintentar : t.app.cargarMas}
        </button>
      ) : null}
      {resumen && (resumen.incompleto || resumen.sin_convertir) ? <p className="note-y">{resumen.incompleto ? t.est.incompleto : tc.otroAviso}</p> : null}
      {items && items.length > 0 ? <p className="note-y">{onEditar ? td.notaLista : t.app.registrosNota}</p> : null}
    </section>
  );

  /** Borra el registro, con «Deshacer», y suelta su detalle si es el abierto. */
  const borrarUno = (m: Movimiento, extra: Extra | null, con?: ConDevoluciones) => {
    const par = extra?.edicion.transferencia;
    pedirBorrado([...new Set([m.id, ...(par ? [par.sale.id, par.entra.id] : [])])], tv.borraste(tituloDe(m) || td.esteRegistro), con);
    if (dir.id !== m.id) return;
    if (!ancho) nav().cerrar(urlDe(estado));
    else nav().ir(urlDe(estado), { reemplazar: true, texto: buscar });
  };
  const elegirDelMenu = (que: Accion, m: Movimiento) => {
    if (que === "editar") {
      // Lo que manda el grupo entero no tiene hoja: su detalle dice dónde se cambia.
      if (onEditar) onEditar(m);
    } else if (que === "duplicar") onDuplicar?.(m);
    else setAccion({ que, m });
  };

  const aCuotas = onCambio && ((m: Movimiento) => setAccion({ que: "cuotas", m }));

  /** Editar, Duplicar, Hacer recurrente, Partir tu parte y Eliminar bajo el detalle de un registro ya cargado. */
  const pieDe = (extra: Extra | null, m: Movimiento) =>
    onCambio ? (
      <AccionesRegistro
        m={m}
        edicion={extra?.edicion ?? null}
        onEditar={
          onEditar && (() => onEditar(m))
        }
        extra={extra}
        refresco={refresco}
        onDuplicar={onDuplicar && (() => onDuplicar(m))}
        onRecurrente={() => setAccion({ que: "recurrente", m })}
        onPartir={(p) => setAccion({ que: "partir", p })}
        onBorrar={(con) => borrarUno(m, extra, con)}
      />
    ) : undefined;

  /** «Editar» de lo elegido: uno solo va a su hoja de siempre, como en la app. */
  const editarElegidos = async () => {
    if (idsElegidos.length > VARIOS_MAX) return onToast?.(tv.maximo(VARIOS_MAX));
    if (idsElegidos.length > 1) return setHojaVarios("editar");
    const id = idsElegidos[0]!;
    const deGrupo = elegidos[0]!.de_grupo;
    const m = items?.find((x) => x.id === id) ?? (await buscarRegistro(id).catch(() => "no" as const));
    if (m === "no") return onToast?.(t.app.noCargo);
    dejarDeElegir();
    if (deGrupo || !onEditar) abrir(m);
    else onEditar(m);
  };

  const trasEditarVarios = (r: { cambiados: number; deshacer: Parameters<typeof deshacerVarios>[0]; categoria: string | null }) => {
    dejarDeElegir();
    if (r.cambiados === 0) return onToast?.(tv.yaEstabanAsi);
    onCambio?.();
    setAvisoVarios({
      texto: r.categoria ? tv.ahoraSon(r.cambiados, r.categoria) : tv.editados(r.cambiados),
      deshacer: () => {
        setAvisoVarios(null);
        deshacerVarios(r.deshacer).then(
          (d) => {
            if (d.saltados > 0) onToast?.(tv.algunosNo);
            onCambio?.();
          },
          (err: unknown) => onToast?.(textoDeFalloEnLote(err)),
        );
      },
    });
  };

  const aviso = esperando ? !esperando.enviado && { texto: esperando.texto, deshacer: deshacerBorrado } : avisoVarios;
  const contenido = verRepetidos ? (
    <Repetidos
      query={query}
      refresco={refresco}
      ocultos={ocultos}
      abiertoId={abiertoId}
      onAbrir={abrir}
      onQuitar={(ids) => pedirBorrado(ids, ids.length === 1 ? td.borrado : tv.borrasteN(ids.length))}
      onFallo={() => onToast?.(t.app.noCargo)}
      onSalir={() => setVerRepetidos(false)}
    />
  ) : (
    lista
  );

  return (
    <>
      {(error && items) || (resumenFallo && resumen) ? <Desactualizado onRetry={reintentar} /> : null}
      <div className="reg-cab">
        {resumen && soloGastos ? (
          <section className="reg-res" aria-label={tp.gastosDelPeriodo}>
            <CifraResumen nombre={tp.gastosDelPeriodo} importe={resumen.gastos} divisa={resumen.divisa} aprox={resumen.aproximado.gastos} />
            <span className="reg-n">{t.est.movimientos(resumen.registros)}</span>
          </section>
        ) : resumen ? (
          <section className="reg-res" aria-label={grande.rotulo}>
            <CifraResumen nombre={t.app.entradas} importe={resumen.ingresos} divisa={resumen.divisa} entra />
            <CifraResumen nombre={t.app.salidas} importe={resumen.gastos} divisa={resumen.divisa} />
            <CifraElegida c={grande} periodo={periodo} divisa={resumen.divisa} />
            <span className="reg-n">{t.est.movimientos(resumen.registros)}</span>
          </section>
        ) : !resumenFallo ? (
          // Mientras llegan las cifras, su hueco: si no, la lista salta hacia abajo al llegar (medido en el iPhone: 1,4 s).
          <div className="reg-res" aria-busy="true">
            <div className="skel" style={{ width: 240, height: 46, margin: 0 }} />
          </div>
        ) : null}
        <div className="reg-cab-d">
          <SelectorPeriodo periodo={periodo} cal={cal} onChange={(p) => filtrar({ periodo: p })} />
          <span className="reg-cab-i">
            {onCambio ? (
              <>
                <button className={`cap-btn reg-ico${eligiendo ? " on" : ""}`} type="button" aria-label={tv.seleccionar} title={tv.seleccionar} aria-pressed={eligiendo} onClick={() => (eligiendo ? dejarDeElegir() : empezarAElegir())}>
                  <ListChecks aria-hidden={true} focusable={false} />
                </button>
                <button
                  className={`cap-btn reg-ico${verRepetidos ? " on" : ""}`}
                  type="button"
                  aria-label={tv.identificar}
                  title={tv.identificar}
                  aria-pressed={verRepetidos}
                  onClick={() => {
                    dejarDeElegir();
                    setVerRepetidos((v) => !v);
                  }}
                >
                  <CopyCheck aria-hidden={true} focusable={false} />
                </button>
              </>
            ) : null}
            <button className="cap-btn reg-ico" type="button" aria-label={ti.boton} title={ti.boton} onClick={() => nav().abrir({ tipo: "importar" })}>
              <Upload aria-hidden={true} focusable={false} />
            </button>
            <button
              className="cap-btn reg-ico"
              type="button"
              aria-label={exportando === null ? td.exportar : t.csv.exportando(exportando)}
              title={td.exportar}
              onClick={() => nav().abrir({ tipo: "exportar" })}
              disabled={exportando !== null}
            >
              <Download aria-hidden={true} focusable={false} />
              {exportando === null ? null : <span aria-live="polite">{t.csv.exportando(exportando)}</span>}
            </button>
          </span>
        </div>
      </div>

      <div className="reg-herr" role="group" aria-label={t.app.registros}>
        <label className="cap-buscar">
          <Search aria-hidden={true} focusable={false} />
          <input
            type="search"
            aria-label={tr.buscar}
            placeholder={tr.buscar}
            value={texto}
            onChange={(e) => setTexto(e.target.value)}
            onBlur={() => anotarReciente(texto)}
            maxLength={60}
          />
        </label>
        <div className="reg-herr-f">
          {soloGastos ? null : <SelectorTipo filtros={filtros} onChange={(f) => filtrar({ filtros: f })} />}
          <button className={`cap-btn reg-atajo${cuantos("cuenta") ? " on" : ""}`} type="button" title={tr.cuentas} onClick={() => abrirFiltros("cuenta")}>
            <CreditCard aria-hidden={true} focusable={false} />
            <span>{tr.cuentas}</span>
          </button>
          <button className={`cap-btn reg-atajo${cuantos("categoria") ? " on" : ""}`} type="button" title={tr.categorias} onClick={() => abrirFiltros("categoria")}>
            <Tag aria-hidden={true} focusable={false} />
            <span>{tr.categorias}</span>
          </button>
          <button className={`cap-btn${total ? " on" : ""}`} type="button" onClick={() => abrirFiltros()}>
            <SlidersHorizontal aria-hidden={true} focusable={false} />
            {tr.filtros}
            {total ? <span className="fil-n">{total}</span> : null}
          </button>
        </div>
        <div className="vista" role="group" aria-label={`${td.vistaLista} / ${td.vistaCalendario}`}>
          <button type="button" aria-pressed={vista === "lista"} aria-label={td.vistaLista} title={td.vistaLista} onClick={() => cambiarVista("lista")}>
            <List aria-hidden={true} focusable={false} />
          </button>
          <button type="button" aria-pressed={vista === "calendario"} aria-label={td.vistaCalendario} title={td.vistaCalendario} onClick={() => cambiarVista("calendario")}>
            <CalendarDays aria-hidden={true} focusable={false} />
          </button>
        </div>
      </div>
      {guardado.texto ? <ChipsDeCampo campo={guardado.campo} onChange={(campo) => nav().anotarTexto(empaquetar({ texto: guardado.texto, filtros, campo }))} /> : null}
      <ChipsFiltros filtros={filtros} opciones={opciones} cuentas={cuentas} sinTipo={tipoAparte} onChange={(f: Filtros) => filtrar({ filtros: f })} onLimpiar={limpiar} />

      {ancho ? (
        <div className={`reg-par${abierto ? " con" : ""}`}>
          {contenido}
          {abierto ? (
            <aside className="reg-det" aria-label={t.app.detalle}>
              <Ficha
                r={abierto}
                onRetry={buscarOtraVez}
                pie={pieDe}
                onCuotas={aCuotas}
                onAbrir={abrirDeLaUnion}
                onQuitada={onCambio}
                refresco={refresco}
                acciones={
                  <button className="ib cerrar" type="button" onClick={cerrarDetalle} aria-label={t.app.cerrar}>
                    <X aria-hidden={true} focusable={false} />
                  </button>
                }
              />
            </aside>
          ) : null}
        </div>
      ) : (
        contenido
      )}

      {!ancho && hallado ? <Detalle r={hallado} onRetry={buscarOtraVez} onClose={() => nav().cerrar(urlDe(estado))} pie={pieDe} onCuotas={aCuotas} onAbrir={abrirDeLaUnion} onQuitada={onCambio} refresco={refresco} /> : null}
      {marcados ? (
        <BarraDeEleccion
          n={marcados.size}
          todos={{ total: aElegir.length, marcados: aElegir.length > 0 && aElegir.every((r) => marcados.has(r.id)) }}
          listo={elegibles !== null}
          onTodos={() => setMarcados(alternar(marcados, aElegir.map((r) => r.id)))}
          onEditar={() => void editarElegidos()}
          onBorrar={() => setHojaVarios("borrar")}
          onSalir={dejarDeElegir}
        />
      ) : null}
      {hojaVarios === "borrar" ? (
        <PreguntaDeBorrado
          titulo={paraBorrar.borrables > 0 ? tv.borrarN(paraBorrar.borrables) : tv.soloDeGrupo}
          cifra={mensajeDeBorrado(paraBorrar).cifra}
          mensaje={mensajeDeBorrado(paraBorrar).resto}
          accion={td.borrar}
          sueltas={sueltas}
          enLote={paraBorrar.borrables > 1}
          onBorrar={
            paraBorrar.borrables > 0
              ? (con) => {
                  dejarDeElegir();
                  pedirBorrado(paraBorrar.ids, paraBorrar.borrables === 1 ? td.borrado : tv.borrasteN(paraBorrar.borrables), con);
                }
              : undefined
          }
          onCerrar={() => setHojaVarios(null)}
        />
      ) : null}
      {menu ? <MenuDeFila apertura={menu} refresco={refresco} onElegir={elegirDelMenu} onCerrar={() => setMenu(null)} /> : null}
      {accion?.que === "categoria" ? (
        <CambiarCategoria
          m={accion.m}
          opciones={opciones}
          fallo={opcionesFallo}
          onReintentar={cargarOpciones}
          onClose={() => setAccion(null)}
          onHecho={(r) => {
            setAccion(null);
            trasEditarVarios(r);
          }}
        />
      ) : null}
      {accion?.que === "recurrente" ? (
        <HacerRecurrente
          m={accion.m}
          onClose={() => setAccion(null)}
          onHecho={(aviso) => {
            setAccion(null);
            onToast?.(aviso);
            onCambio?.();
          }}
        />
      ) : null}
      {accion?.que === "cuotas" ? (
        <PasarACuotas
          m={accion.m}
          refresco={refresco}
          onCerrar={() => setAccion(null)}
          onHecho={(aviso) => {
            setAccion(null);
            onToast?.(aviso);
            onCambio?.();
          }}
        />
      ) : null}
      {accion?.que === "partir" ? (
        <PartirTuParte
          p={accion.p}
          opciones={opciones}
          onClose={() => setAccion(null)}
          onHecho={() => {
            setAccion(null);
            onToast?.(tApuntar.guardado);
            onCambio?.();
          }}
        />
      ) : null}
      {accion?.que === "eliminar" ? (
        <PreguntaDeBorrado
          titulo={preguntaDeBorrar(accion.m)}
          mensaje={avisoDeBorrado(accion.m)}
          accion={td.borrar}
          sueltas={sueltas}
          onBorrar={(con) => {
            setAccion(null);
            borrarUno(accion.m, detalles.get(accion.m.id)?.v ?? null, con);
          }}
          onCerrar={() => setAccion(null)}
        />
      ) : null}
      {hojaVarios === "editar" ? <EditarVarios ids={idsElegidos} cuentas={cuentas} opciones={opciones} onClose={() => setHojaVarios(null)} onHecho={trasEditarVarios} /> : null}
      {aviso ? (
        <div className="toast eleg-aviso" role="status">
          {aviso.texto}
          <button className="btn-s" type="button" data-atajo="deshacer" onClick={aviso.deshacer}>
            {tv.deshacer}
          </button>
        </div>
      ) : null}
      {hojaImportar ? (
        <HojaImportar
          cuentas={cuentas}
          onClose={() => nav().cerrar()}
          onHecho={() => {
            nav().cerrarSuya(hojaImportar);
            // Lo importado ya está en la nube: la lista, el resumen y los saldos se vuelven a pedir.
            if (onCambio) onCambio();
            else setIntento((n) => n + 1);
          }}
        />
      ) : null}
      {hojaExportar ? (
        <HojaExportar
          ocupado={exportando}
          // Con un día elegido en el calendario, lo que se ve es ese día.
          vista={
            dia && vista === "calendario"
              ? { periodo: `${dia}_${dia}`, nombre: nombrePeriodo({ tipo: "rango", desde: dia, hasta: dia }, cal) }
              : { periodo: enDireccion, nombre: nombrePeriodo(periodo, cal) }
          }
          filtros={filtrosDelArchivo}
          nombresDeFiltros={[...nombresDeFiltros(filtros, opciones, cuentas), ...(guardado.texto ? [`“${guardado.texto}”`] : [])]}
          sin={esperando && esperando.ids.length <= SIN_MAX ? esperando.ids.join(",") : ""}
          soloGastos={soloGastos}
          onExportar={(x) => void exportar(x)}
          onClose={() => nav().cerrar()}
        />
      ) : null}
      {hojaFiltros ? (
        <HojaFiltros
          filtros={filtros}
          opciones={opciones}
          fallo={opcionesFallo}
          seccion={hojaFiltros.seccion as SeccionFiltros | undefined}
          onRetry={cargarOpciones}
          // La hoja ocupa su paso con los filtros puestos: Atrás vuelve a lo que se veía antes de abrirla.
          onAplicar={(f) => filtrar({ filtros: f })}
          onClose={() => nav().cerrar()}
        />
      ) : null}
    </>
  );
}

/**
 * «¿Eliminar «Uber · S/ 26.00»?» (`RecordDeleteConfirmationText.title`): el importe sin signo, con los decimales que eligió la persona.
 * Va en su propia caja para que el ojo lo tape.
 */
export function preguntaDeBorrar(m: Movimiento): ReactNode {
  const marca = "\u0001";
  const [antes, despues] = td.borrarTitulo(marca).split(marca);
  const nombre = tituloDe(m) || td.esteRegistro;
  return (
    <>
      {antes}
      {nombre}
      {m.importe === null ? null : (
        <>
          {" · "}
          <span className="amt-s">{money(Math.abs(m.importe), m.divisa)}</span>
        </>
      )}
      {despues}
    </>
  );
}

/** «Octubre de 2026 · 182 registros · S/ -6,420.00», con el menú que lleva a otro mes (`RecordsMonthSeparator`). */
export function CabeceraDeMes({ mes, meses, divisa, onIr }: { mes: string; meses: readonly MesDeLista[]; divisa: string | null; onIr: (mes: string) => void }) {
  const este = meses.find((m) => m.mes === mes);
  return (
    <div className="reg-mes" id={`mes-${mes}`}>
      <h3>{rotuloMes(mes)}</h3>
      <span className="reg-mes-r">
        {este && este.registros > 0 ? tl.registros(este.registros) : null}
        {este && divisa && este.gastado >= MINIMO ? (
          <>
            {" · "}
            <Monto importe={-este.gastado} divisa={divisa} className="amt" />
          </>
        ) : null}
      </span>
      <ChevronDown aria-hidden={true} focusable={false} />
      {/* Sin importes en las opciones: el menú lo pinta el sistema y el ojo no podría taparlos. */}
      <select aria-label={tl.otroMes} value={mes} onChange={(e) => onIr(e.target.value)}>
        {meses.map((m) => (
          <option key={m.mes} value={m.mes}>
            {m.registros > 0 ? `${rotuloMes(m.mes)} · ${tl.registros(m.registros)}` : rotuloMes(m.mes)}
          </option>
        ))}
      </select>
    </div>
  );
}

/** Una de las tres cifras de arriba: lo que entró, lo que salió o lo que te queda. */
function CifraResumen({ nombre, importe, divisa, aprox, entra }: { nombre: string; importe: number; divisa: string; aprox?: boolean; entra?: boolean }) {
  return (
    <div>
      <span className="reg-res-n">{nombre}</span>
      <span className={`reg-res-c amt${entra ? " in" : ""}`}>
        {aprox ? "≈ " : ""}
        <Monto importe={importe} divisa={divisa} tam="media" />
      </span>
    </div>
  );
}

/** La tercera: la que eligió la persona para toda la app (PANEL-14). Su nombre abre el menú para cambiarla. */
function CifraElegida({ c, periodo, divisa }: { c: CifraDelPeriodo; periodo: Periodo; divisa: string }) {
  return (
    <div>
      <span className="reg-res-n">
        <RotuloDeCifra texto={c.rotulo} periodo={periodo} cerrado={c.cerrado} />
      </span>
      {c.figura ? (
        <span className="reg-res-c amt">
          {c.figura.aproximado ? "≈ " : ""}
          <Monto importe={c.figura.importe} divisa={c.divisa ?? divisa} tam="media" />
        </span>
      ) : (
        <span className="reg-res-c" aria-busy={!c.fallo}>{c.fallo ? "—" : <span className="skel" style={{ width: 110, height: 24, margin: 0 }} />}</span>
      )}
    </div>
  );
}

/** Lo que se recuerda de un registro que se borra: si vuelve con «Deshacer», se pide de nuevo. */
export function olvidar(id: string): void {
  vistos.delete(id);
  detalles.delete(id);
}

/**
 * Lo que se puede hacer con el registro, bajo su detalle (`accionesDe`). Eliminar pide confirmación ahí mismo, con los textos de la app (`records.l8`): el
 * nombre del registro, que una transferencia se va entera y que habrá unos segundos para deshacerlo. Lo de un grupo se borra desde
 * el grupo, y se edita aquí solo si se puede clasificar. Las mismas en Registros y al abrir un resultado de la búsqueda ⌘K.
 */
export function AccionesRegistro({ m, extra, edicion, refresco, onEditar, onDuplicar, onRecurrente, onPartir, onBorrar }: {
  m: Movimiento;
  extra: Extra | null;
  edicion: Extra["edicion"] | null;
  refresco: number;
  onEditar?: () => void;
  onDuplicar?: () => void;
  onRecurrente: () => void;
  onPartir: (p: ParaPartir) => void;
  onBorrar: (con?: ConDevoluciones) => void;
}) {
  const puede = accionesDe(m, extra);
  const partir = usePartir(m.id, m.gasto_de_grupo, refresco);
  const [confirmar, setConfirmar] = useState(false);
  const sueltas = useSueltas(confirmar && m.mi_parte ? [m.id] : null);
  useEffect(() => setConfirmar(false), [m.id]);
  const clase = edicion?.clase ?? (m.gasto_de_grupo ? null : "todo");
  // Un gasto de grupo del que aún no se sabe qué se puede cambiar: nada que ofrecer todavía.
  if (clase === null) return null;
  const botonPartir = partir ? (
    <button className="btn-s" type="button" onClick={() => onPartir(partir)}>
      <Scissors aria-hidden={true} focusable={false} />
      {ta.partirTuParte}
    </button>
  ) : null;
  if (clase === "nada") {
    return (
      <>
        <p className="note-y">{m.gasto_de_grupo ? tv.grupoNada : tv.grupoPago}</p>
        {botonPartir ? <div className="reg-acc">{botonPartir}</div> : null}
      </>
    );
  }
  const deGrupo = clase === "pagado" || clase === "parte";
  if (confirmar) {
    return (
      <div className="reg-borrar" role="group" aria-labelledby="reg-borrar-t">
        <p className="reg-borrar-t" id="reg-borrar-t">
          {preguntaDeBorrar(m)}
        </p>
        <CuerpoDeBorrado mensaje={avisoDeBorrado(m)} sueltas={sueltas} enLote={false} enfocar onBorrar={onBorrar} onCerrar={() => setConfirmar(false)} />
      </div>
    );
  }
  return (
    <>
      {deGrupo ? <p className="note-y">{clase === "pagado" ? tv.grupoPagado : tv.grupoParte}</p> : null}
      <div className="reg-acc">
        {onEditar ? (
          <button className="btn-s" type="button" data-atajo="editar" aria-keyshortcuts="E" title={`${td.editar} (E)`} onClick={onEditar}>
            <Pencil aria-hidden={true} focusable={false} />
            {td.editar}
          </button>
        ) : null}
        {botonPartir}
        {onDuplicar && puede?.duplicar ? (
          <button className="btn-s" type="button" onClick={onDuplicar}>
            <Copy aria-hidden={true} focusable={false} />
            {ta.duplicar}
          </button>
        ) : null}
        {puede?.recurrente ? (
          <button className="btn-s" type="button" onClick={onRecurrente}>
            <Repeat aria-hidden={true} focusable={false} />
            {ta.hacerRecurrente}
          </button>
        ) : null}
        {deGrupo ? null : (
          <button className="btn-s reg-peligro" type="button" onClick={() => setConfirmar(true)}>
            <Trash2 aria-hidden={true} focusable={false} />
            {td.borrar}
          </button>
        )}
      </div>
    </>
  );
}

/** El pie del detalle, que depende de lo que se sabe del registro. */
export type Pie = (extra: Extra | null, m: Movimiento) => ReactNode;
/** «Pasar a cuotas» desde la fila «Cuotas» del detalle. */
type PedirCuotas = (m: Movimiento) => void;
/** Lo de un gasto con devoluciones: abrir otro registro de su unión, y qué hacer al quitar una. Sin `onQuitada` solo se mira. */
interface DeLaUnion {
  onAbrir?: (id: string) => void;
  onQuitada?: () => void;
}

/** La hoja de «Pasar a cuotas» de un gasto, o de una parte del saldo inicial (YAL-916). */
export function PasarACuotas({ m, refresco, onCerrar, onHecho }: { m: Movimiento; refresco: number; onCerrar: () => void; onHecho: (aviso: string) => void }) {
  const { extra } = useDetalle(m.id, refresco);
  const que = extra?.a_cuotas;
  return que ? <CuotasDesdeRegistro de={{ ...que, id: m.id, titulo: tituloDe(m), fecha: m.fecha ?? todayKey() }} onCerrar={onCerrar} onGuardado={onHecho} /> : null;
}

/** Un registro, o lo que se sabe de él mientras no está. */
function Ficha({ r, onRetry, acciones, pie, onCuotas, onAbrir, onQuitada, refresco }: { r: Hallado; onRetry: () => void; acciones?: ReactNode; pie?: Pie; onCuotas?: PedirCuotas; refresco: number } & DeLaUnion) {
  if (typeof r === "object") return <DetalleCompleto key={r.id} m={r} acciones={acciones} pie={pie} onCuotas={onCuotas} onAbrir={onAbrir} onQuitada={onQuitada} refresco={refresco} />;
  return (
    <>
      <div className="det-h">
        <h2>{t.app.detalle}</h2>
        {acciones}
      </div>
      {r === "fallo" ? (
        <NoCargo onRetry={onRetry} />
      ) : r === "no" ? (
        <p className="empty" role="status">
          {tNavegacion.registroNoEsta}
        </p>
      ) : (
        <div aria-busy="true">
          <div className="skel" style={{ width: "40%" }} />
          <div className="skel" />
          <div className="skel" style={{ width: "70%" }} />
        </div>
      )}
    </>
  );
}

function DetalleCompleto({ m, acciones, pie, onCuotas, onAbrir, onQuitada, refresco }: { m: Movimiento; acciones?: ReactNode; pie?: Pie; onCuotas?: PedirCuotas; refresco: number } & DeLaUnion) {
  const [viendo, setViendo] = useState(false);
  const { extra, fallo, reintentar } = useDetalle(m.id, refresco);
  const grupo = extra?.edicion.grupo ?? null;
  const nombre = useNombreDeGrupo(grupo);
  const enlace = grupo && nombre ? escribirDireccion({ sec: "grupos", id: grupo, q: {} }, "panel") : null;
  const mia = extra?.mi_parte;
  if (viendo && mia && onAbrir) return <ListaDeDevoluciones nombre={tituloDe(m)} divisa={m.divisa} u={mia} acciones={acciones} onAbrir={onAbrir} onVolver={() => setViendo(false)} />;
  return (
    <DetalleRegistro
      m={m}
      acciones={acciones}
      extra={extra}
      union={m.devolucion ? <TarjetaDelGasto m={m} fecha={extra?.gasto?.fecha ?? null} onAbrir={onAbrir} onQuitada={onQuitada} /> : mia ? <TarjetaMiParte m={m} u={mia} onVer={() => setViendo(true)} /> : null}
      aCuotas={
        onCuotas && extra?.a_cuotas ? (
          <button className="det-a-cuotas" type="button" onClick={() => onCuotas(m)}>
            {extra.a_cuotas.que === "saldo" ? tCuotasCompras.saldoPasar : tCuotasCompras.pasar}
          </button>
        ) : null
      }
      grupo={
        enlace ? (
          <a
            className="det-grupo"
            href={enlace}
            aria-label={`${nombre} · ${tv.abrirGrupo}`}
            onClick={(e) => {
              // Con ⌘ o Ctrl se abre en otra pestaña, como cualquier enlace.
              if (e.metaKey || e.ctrlKey || e.shiftKey) return;
              e.preventDefault();
              nav().ir(enlace);
            }}
          >
            {nombre}
          </a>
        ) : null
      }
      pie={
        fallo || pie ? (
          <>
            {fallo ? (
              <p className="note-y" role="alert">
                {t.app.noCargo}{" "}
                <button className="btn-s" type="button" onClick={reintentar}>
                  {t.app.reintentar}
                </button>
              </p>
            ) : null}
            {pie?.(extra, m)}
          </>
        ) : undefined
      }
    />
  );
}

/** El detalle en una hoja: en el celular, en una ventana estrecha y desde la búsqueda ⌘K. */
export function Detalle({ r, onRetry, onClose, pie, onCuotas, onAbrir, onQuitada, refresco = 0 }: { r: Hallado; onRetry: () => void; onClose: () => void; pie?: Pie; onCuotas?: PedirCuotas; refresco?: number } & DeLaUnion) {
  return (
    <Hoja className="det-sheet" etiqueta={t.app.detalle} onClose={onClose}>
      <Ficha
        r={r}
        onRetry={onRetry}
        pie={pie}
        onCuotas={onCuotas}
        onAbrir={onAbrir}
        onQuitada={onQuitada}
        refresco={refresco}
        acciones={
          <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        }
      />
    </Hoja>
  );
}
