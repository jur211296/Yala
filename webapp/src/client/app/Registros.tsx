/**
 * Registros: lista por días, de 50 en 50, con los períodos, los filtros y la búsqueda de la app, y el detalle de cada uno.
 * Desde la escritura directa (parte 2, 17-dic-2026) el detalle trae «Editar» (abre la hoja de Nuevo registro con sus
 * datos, la monta el Shell: `onEditar`) y «Eliminar», que pide confirmación en el propio detalle antes de borrar. Un gasto
 * de grupo no se toca (se hace desde el grupo) y un ajuste de saldo solo se elimina. Tras guardar o borrar, `onCambio`
 * hace que el Shell vuelva a pedir lo que se ve (saldos, Panel y esta lista).
 *
 * Arriba, lo que entró, lo que salió y lo que te queda en el período CON los filtros puestos, y en cada día lo
 * gastado: las dos cifras las da el servidor (`/api/registros/resumen`) con los mismos filtros que la lista. «Exportar CSV»
 * baja lo que se está viendo con el formato del iPhone (`csv.ts`). La hoja «Filtros», los chips y las flechas del período
 * están en `RegistrosFiltros.tsx`.
 *
 * Cada día es una tarjeta con sus registros en columnas (rediseño del 28-dic-2026, pieza 5). En escritorio ancho el detalle
 * se abre al costado al elegir un registro, sin tapar la lista, y se cierra con su ✕; más angosto, en una hoja. El detalle completo
 * (hora, transferencia, tipo de cambio, tu parte, cuotas, pago y metas) llega aparte (`useDetalle`).
 *
 * Lote 15: junto a los filtros, Lista o Calendario (`RegistrosCalendario.tsx`): tocar un día pide la lista de ese día y el
 * resumen sigue siendo el del período. «Exportar» abre una hoja con el formato (Excel o CSV) y las columnas de la app.
 *
 * Al volver a la pestaña (`refresco`) se piden otra vez tantos registros como había en pantalla, sin vaciarla. Si falla la
 * carga o «Cargar más», se ofrece «Reintentar» y lo ya cargado se queda.
 *
 * El período, las cuentas, las categorías y el registro abierto salen de la dirección (`dir`, ver `navegacion.ts`); el texto
 * buscado y los demás filtros, no: van en el historial (`desempaquetar`, en `api.ts`). Un enlace a un registro que no está en la lista lo busca aparte (`useRegistro`).
 */
import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { CalendarDays, CreditCard, Download, List, Upload, Pencil, Search, SlidersHorizontal, Tag, Trash2, X } from "lucide-react";
import { locale, texts } from "../i18n";
import {
  anotarReciente,
  ApiError,
  borrarMovimiento,
  motivoDeEscritura,
  desempaquetar,
  empaquetar,
  getJson,
  sinMontoSuelto,
  valores,
  type Cuenta,
  type Filtros,
  type Movimiento,
  type OpcionesRegistros,
  type PaginaRegistros,
  type ResumenRegistros,
} from "./api";
import { buildCsv, cabeceras, celdas, COLUMNAS, CSV_MAX_ROWS, type Columna } from "./csv";
import { buildXlsx, nombreDelArchivo } from "./xlsx";
import { RegistrosCalendario } from "./RegistrosCalendario";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import type { DetalleRegistro as Extra } from "../../worker/lecturas/registros";
import { todayKey } from "./format";
import { DetalleRegistro, DiaRegistros, FilaRegistro } from "./FilaRegistro";
import { gastadoDelDia, mesesDe, resumenDelDia, tipoALaVista, tituloDe } from "./registro";
import { tApuntar } from "../i18n/areas/apuntar";
import { Hoja } from "./Hoja";
import { HojaImportar } from "./Importar";
import { tImportar as ti } from "../i18n/areas/importar";
import { capaDe, escribirDireccion, nav, usePaso, type Direccion } from "./navegacion";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { tNavegacion } from "../i18n/areas/navegacion";
import { tRegistros as tr } from "../i18n/areas/registros";
import { Monto } from "./Monto";
import { Vacio } from "./mascota/Vacio";
import { ChipsFiltros, HojaFiltros, SelectorPeriodo, SelectorTipo, type SeccionFiltros } from "./RegistrosFiltros";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import { escribirPeriodo, leerPeriodo, limites, type Calendario, type Periodo } from "../../worker/lecturas/periodos";
import { tPreferencias as tp } from "../i18n/areas/preferencias";
import { periodoInicial, prefs } from "./preferencias";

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
export function useRegistro(id: string | null, lista: readonly Movimiento[] | null): { hallado: Hallado | null; reintentar: () => void } {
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
  return { hallado: id === null ? null : (aMano ?? (otro?.id === id ? otro.r : "buscando")), reintentar: () => setIntento((n) => n + 1) };
}

/** Lo que el detalle de la app enseña y la fila no trae, por registro: se pide una vez por visita. */
const detalles = new Map<string, Extra | null>();

/** El detalle completo de un registro. `null` mientras llega o si no llega: entonces se ven los datos de la fila. */
export function useDetalle(id: string | null): Extra | null {
  const [, setVersion] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const hay = id !== null && detalles.has(id);
  useEffect(() => {
    if (id === null || hay) return;
    return pedir(
      getJson<PaginaRegistros>(`/api/registros?${new URLSearchParams({ id, detalle: "1" })}`),
      (p) => {
        detalles.set(id, p.detalle ?? null);
        setVersion((n) => n + 1);
      },
      // Sin el detalle completo, los datos de la fila bastan; no se reintenta solo.
      () => undefined,
    );
  }, [id, hay, pedir]);
  return id === null ? null : (detalles.get(id) ?? null);
}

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
  /** Se guardó o se borró algo: hay que volver a pedir lo que se ve. */
  onCambio?: () => void;
}) {
  const guardado = useMemo(() => desempaquetar(buscar, dir.q), [buscar, dir.q.cuenta, dir.q.categoria]);
  const estado = { ...guardado, periodo: leerPeriodo(dir.q.periodo) ?? periodoInicial() };
  /** «Solo gastos» de la app: la lista, el resumen y el CSV, solo con gastos (como Registros en la app). */
  const { soloGastos } = prefs();
  const { filtros, periodo } = estado;
  const urlDe = (e: typeof estado, id?: string) => urlRegistros({ ...e.filtros, periodo: escribirPeriodo(e.periodo) }, id);
  /** Otro filtro: la lista es otra, así que el registro abierto se suelta. */
  const filtrar = (cambio: Partial<typeof estado>) => {
    const e = { ...estado, ...cambio };
    if (opciones) e.filtros = sinMontoSuelto(e.filtros, opciones.divisas);
    nav().ir(urlDe(e), { reemplazar: true, texto: empaquetar(e) });
  };
  const hojaFiltros = capaDe(usePaso(), "filtros");
  const [cal, setCal] = useState<Calendario>({ hoy: todayKey(), primerDia: 2 });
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
  useEffect(() => {
    if (texto.trim() === anotado.current) return;
    const id = window.setTimeout(() => {
      anotado.current = texto.trim();
      nav().anotarTexto(empaquetar({ texto: anotado.current, filtros: filtrosAhora.current }));
    }, 350);
    return () => window.clearTimeout(id);
  }, [texto]);
  // Y si cambia por otro lado (Atrás, la búsqueda ⌘K, «Limpiar»), el campo lo enseña.
  useEffect(() => {
    if (guardado.texto === anotado.current) return;
    anotado.current = guardado.texto;
    setTexto(guardado.texto);
  }, [guardado.texto]);

  const enDireccion = escribirPeriodo(periodo);
  const query = useMemo(
    () => new URLSearchParams({ periodo: enDireccion, ...filtros, ...(soloGastos ? { tipo: "gasto" } : {}), ...(guardado.texto ? { texto: guardado.texto } : {}) }).toString(),
    [enDireccion, filtros, guardado.texto, soloGastos],
  );
  // Otro período u otros filtros: el día elegido en el calendario se suelta y el mes vuelve al del período.
  useEffect(() => {
    setDia(null);
    setMesCal(null);
  }, [query]);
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
      getJson<ResumenRegistros>(`/api/registros/resumen?${query}`),
      (r) => {
        resumenDe.current = query;
        setResumen(r);
      },
      () => setResumenFallo(true),
    );
  }, [query, intento, refresco, pedirResumen]);

  const more = () => {
    if (!cursor) return;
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

  // Exportar: de 200 en 200 con lo que se ve en la lista, hasta el tope, con las columnas que solo sabe el servidor. El
  // archivo se arma aquí.
  const exportar = async (formato: "xlsx" | "csv", cols: readonly Columna[]) => {
    if (exportando !== null) return;
    setExportando(0);
    // `hojaExportar` es la de este clic: si se cierra a mitad, el archivo se descarga igual y no se sale de Registros.
    const rows: Movimiento[] = [];
    const extra: NonNullable<PaginaRegistros["columnas"]> = {};
    let next: string | null = null;
    let cut = false;
    try {
      do {
        const q = new URLSearchParams(queryLista);
        q.set("limite", "200");
        q.set("exportar", "1");
        if (next) q.set("cursor", next);
        const p: PaginaRegistros = await getJson<PaginaRegistros>(`/api/registros?${q}`);
        rows.push(...p.movimientos);
        Object.assign(extra, p.columnas ?? {});
        next = p.siguiente_cursor;
        setExportando(rows.length);
        if (next && rows.length >= CSV_MAX_ROWS) cut = true;
      } while (next && !cut);
      if (rows.length === 0) {
        onToast?.(t.csv.vacio);
        return;
      }
      const filas = rows.slice(0, CSV_MAX_ROWS).map((m) => ({ ...m, columnas: extra[m.id] }));
      if (formato === "xlsx") {
        download(
          nombreDelArchivo(td.archivo, cal.hoy, locale(), "xlsx"),
          buildXlsx(cabeceras(cols), celdas(filas, cols), td.archivo),
          "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        );
      } else {
        download(nombreDelArchivo(td.archivo, cal.hoy, locale(), "csv"), buildCsv(filas, cols));
      }
      onToast?.(cut ? t.csv.cortado(Math.min(rows.length, CSV_MAX_ROWS)) : t.csv.listo(rows.length));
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
      const last = out[out.length - 1];
      if (last && last.day === m.fecha) last.rows.push(m);
      else out.push({ day: m.fecha, rows: [m] });
    }
    return out;
  }, [items]);

  /** Lo gastado en un día. Si el resumen no llegó, lo que suman las filas; el último día de la página puede seguir en la otra. */
  const gastado = (g: (typeof groups)[number], ultimo: boolean): number | null => {
    if (resumen) {
      const v = resumen.dias[g.day ?? ""] ?? 0;
      return v >= 0.005 ? v : null;
    }
    return resumenFallo && !(cursor && ultimo) ? gastadoDelDia(g.rows) : null;
  };
  const enCurso = limites(periodo, cal).hasta >= cal.hoy;
  const abrirFiltros = (seccion?: SeccionFiltros) => nav().abrir(seccion ? { tipo: "filtros", seccion } : { tipo: "filtros" });
  const cuantos = (clave: "cuenta" | "categoria") => valores(filtros, clave).length + valores(filtros, `no_${clave}`).length;
  // Gastos o Ingresos ya se ve en su selector: el número de «Filtros» cuenta lo demás.
  const tipoAparte = !soloGastos && tipoALaVista(filtros) !== null;
  const total = Object.keys(filtros).filter((k) => !(tipoAparte && k === "tipo")).length;
  const { hallado, reintentar: buscarOtraVez } = useRegistro(dir.id, items ?? (error ? [] : null));
  const abierto = ancho ? hallado : null;
  const abiertoId = typeof abierto === "object" ? abierto?.id : undefined;
  const abrir = (m: Movimiento) => {
    recordar(m);
    // Con uno ya abierto al lado, el siguiente ocupa su paso: Atrás vuelve a la lista, no por todos los que se miraron.
    nav().ir(urlDe(estado, m.id), { reemplazar: dir.id !== null, texto: buscar });
  };
  /** Cierra el detalle del costado; el foco vuelve a su fila, que la ✕ desaparece. */
  const cerrarDetalle = () => {
    document.querySelector<HTMLElement>('.reg-lista .fila-btn[aria-current="true"]')?.focus({ preventScroll: true });
    nav().cerrar(urlDe(estado));
  };
  const limpiar = () => filtrar({ filtros: {}, texto: "" });
  const reintentar = () => setIntento((n) => n + 1);

  const lim = limites(periodo, cal);
  const meses = mesesDe(lim.desde, lim.hasta);
  const mesVisto = mesCal && meses.includes(mesCal) ? mesCal : (meses.find((m) => m === (cal.hoy < lim.hasta ? cal.hoy : lim.hasta).slice(0, 7)) ?? meses[meses.length - 1]!);
  const calendario =
    vista !== "calendario" ? null : resumen ? (
      <>
        <RegistrosCalendario
          mes={mesVisto}
          meses={meses}
          onMes={setMesCal}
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
      {items && items.length === 0 && !(calendario && dia) ? (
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
      {groups.map((g, i) => (
        <div key={`${g.day}-${i}`} className="reg-dia">
          <DiaRegistros dia={g.day} gastado={gastado(g, i === groups.length - 1)} divisa={resumen?.divisa ?? divisaDia} />
          <div className="reg-t">
            {g.rows.map((m) => (
              <FilaRegistro key={m.id} m={m} ancha onOpen={abrir} abierta={abiertoId === m.id} />
            ))}
          </div>
        </div>
      ))}
      {masError ? (
        <p className="empty" role="alert">
          {t.app.noCargo}
        </p>
      ) : null}
      {cursor ? (
        <button className="more" type="button" onClick={more} disabled={loadingMore}>
          {masError ? t.app.reintentar : t.app.cargarMas}
        </button>
      ) : null}
      {resumen && (resumen.incompleto || resumen.sin_convertir) ? <p className="note-y">{resumen.incompleto ? t.est.incompleto : tc.otroAviso}</p> : null}
      {items && items.length > 0 ? <p className="note-y">{onEditar ? td.notaLista : t.app.registrosNota}</p> : null}
    </section>
  );

  /** Editar y Eliminar bajo el detalle de un registro ya cargado. */
  const pieDe = (r: Hallado | null) =>
    onCambio && r && typeof r === "object" ? (
      <AccionesRegistro
        m={r}
        onEditar={
          onEditar &&
          ((m) => {
            olvidar(m.id);
            onEditar(m);
          })
        }
        onBorrado={() => {
          olvidar(r.id);
          onToast?.(td.borrado);
          // El registro ya no está: se cierra su detalle y se vuelve a pedir la lista.
          if (!ancho) nav().cerrar(urlDe(estado));
          else if (dir.id !== null) nav().ir(urlDe(estado), { reemplazar: true, texto: buscar });
          onCambio();
        }}
      />
    ) : undefined;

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
          <section className="reg-res" aria-label={enCurso ? t.app.teQueda : t.app.teQuedo}>
            <CifraResumen nombre={t.app.entradas} importe={resumen.ingresos} divisa={resumen.divisa} entra />
            <CifraResumen nombre={t.app.salidas} importe={resumen.gastos} divisa={resumen.divisa} />
            <CifraResumen nombre={enCurso ? t.app.teQueda : t.app.teQuedo} importe={resumen.neto} divisa={resumen.divisa} aprox={resumen.aproximado.neto} />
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
      <ChipsFiltros filtros={filtros} opciones={opciones} cuentas={cuentas} sinTipo={tipoAparte} onChange={(f: Filtros) => filtrar({ filtros: f })} onLimpiar={limpiar} />

      {ancho ? (
        <div className={`reg-par${abierto ? " con" : ""}`}>
          {lista}
          {abierto ? (
            <aside className="reg-det" aria-label={t.app.detalle}>
              <Ficha
                r={abierto}
                onRetry={buscarOtraVez}
                pie={pieDe(abierto)}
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
        lista
      )}

      {!ancho && hallado ? <Detalle r={hallado} onRetry={buscarOtraVez} onClose={() => nav().cerrar(urlDe(estado))} pie={pieDe(hallado)} /> : null}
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
      {hojaExportar ? <HojaExportar ocupado={exportando} onExportar={(f, c) => void exportar(f, c)} onClose={() => nav().cerrar()} /> : null}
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

/** Lo que se recuerda de un registro que se va a editar o se borró: al volver, se pide de nuevo. */
function olvidar(id: string): void {
  vistos.delete(id);
  detalles.delete(id);
}

/**
 * «Editar» y «Eliminar» bajo el detalle. Eliminar pide confirmación ahí mismo, con los textos de la app (`records.l8`):
 * el nombre del registro, que una transferencia se va entera y que no se puede deshacer.
 */
function AccionesRegistro({ m, onEditar, onBorrado }: { m: Movimiento; onEditar?: (m: Movimiento) => void; onBorrado: () => void }) {
  const [confirmar, setConfirmar] = useState(false);
  const [borrando, setBorrando] = useState(false);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => {
    setConfirmar(false);
    setError(null);
  }, [m.id]);
  if (m.gasto_de_grupo) return <p className="note-y">{td.deGrupo}</p>;
  const ajuste = m.tipo === "ajuste_de_saldo";
  const borrar = async () => {
    if (borrando) return;
    setBorrando(true);
    setError(null);
    try {
      await borrarMovimiento(m.id);
      onBorrado();
    } catch (err) {
      const motivo = motivoDeEscritura(err) as keyof typeof tApuntar.noGuardado;
      setError(tApuntar.noGuardado[motivo] ?? tApuntar.noGuardado.otro);
      setBorrando(false);
    }
  };
  if (confirmar) {
    return (
      <div className="reg-borrar" role="group" aria-labelledby="reg-borrar-t">
        <p className="reg-borrar-t" id="reg-borrar-t">
          {td.borrarTitulo(tituloDe(m) || td.esteRegistro)}
        </p>
        <p className="reg-borrar-s">{m.tipo === "transferencia" ? `${td.borrarTransferencia} ${td.borrarNoSeDeshace}` : td.borrarNoSeDeshace}</p>
        {error ? (
          <p className="err" role="alert">
            {error}
          </p>
        ) : null}
        <div className="reg-acc">
          <button className="btn-s" type="button" onClick={() => setConfirmar(false)} disabled={borrando} autoFocus>
            {t.app.cancelar}
          </button>
          <button className="btn-s reg-peligro" type="button" onClick={() => void borrar()} disabled={borrando} aria-live="polite">
            <Trash2 aria-hidden={true} focusable={false} />
            {borrando ? td.borrando : td.borrar}
          </button>
        </div>
      </div>
    );
  }
  return (
    <>
      {ajuste ? <p className="note-y">{td.ajusteSoloBorrar}</p> : null}
      <div className="reg-acc">
        {!ajuste && onEditar ? (
          <button className="btn-s" type="button" onClick={() => onEditar(m)}>
            <Pencil aria-hidden={true} focusable={false} />
            {td.editar}
          </button>
        ) : null}
        <button className="btn-s reg-peligro" type="button" onClick={() => setConfirmar(true)}>
          <Trash2 aria-hidden={true} focusable={false} />
          {td.borrar}
        </button>
      </div>
    </>
  );
}

/** Un registro, o lo que se sabe de él mientras no está. */
function Ficha({ r, onRetry, acciones, pie }: { r: Hallado; onRetry: () => void; acciones?: ReactNode; pie?: ReactNode }) {
  if (typeof r === "object") return <DetalleCompleto m={r} acciones={acciones} pie={pie} />;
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

function DetalleCompleto({ m, acciones, pie }: { m: Movimiento; acciones?: ReactNode; pie?: ReactNode }) {
  const extra = useDetalle(m.id);
  return <DetalleRegistro m={m} acciones={acciones} extra={extra} pie={pie} />;
}

const NOMBRE_COLUMNA: Record<Columna, () => string> = {
  date: () => td.cDate,
  amount: () => td.cAmount,
  currency: () => td.cCurrency,
  account: () => td.cAccount,
  category: () => td.cCategory,
  subcategory: () => td.cSubcategory,
  tags: () => td.cTags,
  note: () => td.cNote,
  split_total: () => td.cSplitTotal,
  split_portion: () => td.cSplitPortion,
  time: () => td.cTime,
  exchange_rate: () => td.cExchangeRate,
  need: () => td.cNeed,
  kind: () => td.cKind,
  transfer_id: () => td.cTransferID,
};

/** «Llévate tus registros», como la hoja de la app (`ExportRecordsSheet`): el formato y las columnas. */
function HojaExportar({ ocupado, onExportar, onClose }: { ocupado: number | null; onExportar: (f: "xlsx" | "csv", c: Columna[]) => void; onClose: () => void }) {
  const [formato, setFormato] = useState<"xlsx" | "csv">("xlsx");
  const [cols, setCols] = useState<ReadonlySet<Columna>>(() => new Set(COLUMNAS));
  const elegidas = COLUMNAS.filter((c) => cols.has(c));
  const alternar = (c: Columna) =>
    setCols((prev) => {
      const n = new Set(prev);
      if (n.has(c)) n.delete(c);
      else n.add(c);
      return n;
    });
  return (
    <Hoja className="exp-sheet" etiquetadaPor="exp-titulo" onClose={onClose} onSubmit={() => elegidas.length > 0 && ocupado === null && onExportar(formato, elegidas)}>
      <div className="det-h">
        <h2 id="exp-titulo">{td.exportTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="exp-sub">{td.exportSub}</p>
      <fieldset className="exp-grupo">
        <legend>{td.formato}</legend>
        <label className="exp-op">
          <input type="radio" name="exp-formato" checked={formato === "xlsx"} onChange={() => setFormato("xlsx")} />
          <span>{td.excel}</span>
          <span className="exp-rec">{td.recomendado}</span>
        </label>
        <label className="exp-op">
          <input type="radio" name="exp-formato" checked={formato === "csv"} onChange={() => setFormato("csv")} />
          <span>
            {td.csv}
            <small>{td.csvHint}</small>
          </span>
        </label>
      </fieldset>
      <fieldset className="exp-grupo">
        <legend>{td.columnas}</legend>
        <div className="exp-cols">
          {COLUMNAS.map((c) => (
            <label className="exp-op" key={c}>
              <input type="checkbox" checked={cols.has(c)} onChange={() => alternar(c)} />
              <span>{NOMBRE_COLUMNA[c]()}</span>
            </label>
          ))}
        </div>
      </fieldset>
      <button className="btn-p" type="submit" disabled={elegidas.length === 0 || ocupado !== null} aria-live="polite">
        <Download aria-hidden={true} focusable={false} />
        {ocupado === null ? td.exportar : t.csv.exportando(ocupado)}
      </button>
    </Hoja>
  );
}

/** El detalle en una hoja: en el celular, en una ventana estrecha y desde la búsqueda ⌘K. */
export function Detalle({ r, onRetry, onClose, pie }: { r: Hallado; onRetry: () => void; onClose: () => void; pie?: ReactNode }) {
  return (
    <Hoja className="det-sheet" etiqueta={t.app.detalle} onClose={onClose}>
      <Ficha
        r={r}
        onRetry={onRetry}
        pie={pie}
        acciones={
          <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        }
      />
    </Hoja>
  );
}
