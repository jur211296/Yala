/**
 * Registros: lista por días, de 50 en 50, con buscar (en la nota), filtrar por mes, cuenta y categoría, y el detalle de
 * cada uno. En la beta solo se mira: editar llega cuando la web sea un aparato más.
 *
 * Lote 2b: «Exportar CSV» baja lo que se está viendo (mismos filtros) con el formato del iPhone (`csv.ts`), y la búsqueda
 * ⌘K abre Registros ya filtrado.
 *
 * Lote 4 de «Yala web como la app»: arriba, lo que te queda en el período («Te queda», con entradas y salidas), las mismas
 * cifras que Estadísticas (decisión D3: solo sin filtro de cuenta, categoría ni texto). Los filtros son cápsulas de
 * cristal; cada registro, una tarjeta (`FilaRegistro`); cada día, su cabecera con lo gastado. En escritorio ancho el
 * detalle se abre a la derecha, sin tapar la lista; en el celular, en una hoja.
 *
 * Al volver a la pestaña (`refresco`) se piden otra vez tantos registros como había en pantalla, sin vaciarla. Si falla la
 * carga o «Cargar más», se ofrece «Reintentar» y lo ya cargado se queda.
 *
 * El período, la cuenta, la categoría y el registro abierto salen de la dirección (`dir`, ver `navegacion.ts`); el texto
 * buscado, no: va en el historial. Un enlace a un registro que no está en la lista lo busca aparte (`useRegistro`).
 */
import { useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { Calendar, ChevronDown, CreditCard, Download, Search, Tag, X } from "lucide-react";
import { texts } from "../i18n";
import { getJson, type Categoria, type Cuenta, type Estadisticas, type Movimiento, type PaginaRegistros } from "./api";
import { buildCsv, CSV_MAX_ROWS } from "./csv";
import { money, todayKey } from "./format";
import { DetalleRegistro, DiaRegistros, FilaRegistro } from "./FilaRegistro";
import { gastadoDelDia } from "./registro";
import { Hoja } from "./Hoja";
import { escribirDireccion, nav, type Direccion } from "./navegacion";
import { tNavegacion } from "../i18n/areas/navegacion";
import { Monto } from "./Monto";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";

const t = texts();
type Periodo = "mes" | "pasado" | "todo";

function range(p: Periodo): { desde?: string; hasta?: string } {
  if (p === "todo") return {};
  const [y, m] = todayKey().split("-").map(Number);
  const year = p === "mes" ? y! : m === 1 ? y! - 1 : y!;
  const month = p === "mes" ? m! : m === 1 ? 12 : m! - 1;
  const last = new Date(year, month, 0).getDate();
  const mm = String(month).padStart(2, "0");
  return { desde: `${year}-${mm}-01`, hasta: `${year}-${mm}-${String(last).padStart(2, "0")}` };
}

/** El filtro con el que abre Registros la búsqueda ⌘K. Un texto busca en todo el tiempo; una cuenta o una categoría, en el mes. */
export interface FiltroInicial {
  cuenta?: string;
  categoria?: string;
  texto?: string;
}

/** La dirección de Registros. Este mes es lo de siempre y no se escribe. */
export function urlRegistros(q: { periodo?: string; cuenta?: string; categoria?: string }, id?: string): string {
  return escribirDireccion({ sec: "registros", id, q: { ...q, periodo: q.periodo === "mes" ? undefined : q.periodo } }, "panel");
}

/** Los registros que ya se abrieron en esta visita: al volver a uno no hay que buscarlo. */
const vistos = new Map<string, Movimiento>();
export function recordar(m: Movimiento): void {
  vistos.set(m.id, m);
}

/** El registro de un enlace: él, todavía buscándolo, o por qué no sale. */
export type Hallado = Movimiento | "buscando" | "no" | "fallo";

/** Hasta cuántas páginas de 200 se busca el registro de un enlace, del más reciente al más antiguo. */
const PAGINAS = 10;
async function buscarRegistro(id: string): Promise<Movimiento | "no"> {
  let cursor: string | null = null;
  for (let i = 0; i < PAGINAS; i++) {
    const q = new URLSearchParams({ limite: "200" });
    if (cursor) q.set("cursor", cursor);
    const p: PaginaRegistros = await getJson<PaginaRegistros>(`/api/registros?${q}`);
    const m = p.movimientos.find((x) => x.id === id);
    if (m) return m;
    cursor = p.siguiente_cursor;
    if (!cursor) break;
  }
  return "no";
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

/** Descarga un texto como archivo, sin pasar por el servidor. */
function download(name: string, content: string): void {
  const url = URL.createObjectURL(new Blob([content], { type: "text/csv;charset=utf-8" }));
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

/** Desde qué ancho de ventana el detalle va a la derecha de la lista (decisión D5). */
const ANCHO_DETALLE = "(min-width: 1100px)";

/** ¿La ventana es lo bastante ancha para lista y detalle lado a lado? Sigue a la ventana si cambia de tamaño. */
function useAncho(query: string): boolean {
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
  accion,
  refresco,
}: {
  /** Los filtros y el registro abierto. */
  dir: Direccion;
  /** El texto buscado. */
  texto: string;
  cuentas: Cuenta[];
  onToast?: (s: string) => void;
  /** «+ Nuevo registro» del celular: va debajo del resumen, como en la app. */
  accion?: ReactNode;
  /** Sube al volver a la pestaña: hay que volver a pedir lo que se ve. */
  refresco: number;
}) {
  const periodo: Periodo = dir.q.periodo === "pasado" || dir.q.periodo === "todo" ? dir.q.periodo : "mes";
  const cuenta = dir.q.cuenta ?? "";
  const categoria = dir.q.categoria ?? "";
  const filtros = { periodo, cuenta, categoria };
  /** Otro filtro: la lista es otra, así que el registro abierto se suelta. */
  const filtrar = (cambio: Partial<typeof filtros>) => nav().ir(urlRegistros({ ...filtros, ...cambio }), { reemplazar: true, texto: buscar });
  const [texto, setTexto] = useState(buscar);
  const [exportando, setExportando] = useState<number | null>(null);
  const [cats, setCats] = useState<Categoria[]>([]);
  const [items, setItems] = useState<Movimiento[] | null>(null);
  const [cursor, setCursor] = useState<string | null>(null);
  const [error, setError] = useState(false);
  const [loadingMore, setLoadingMore] = useState(false);
  const [masError, setMasError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [divisaDia, setDivisaDia] = useState<string | null>(null);
  const [resumen, setResumen] = useState<Estadisticas["resumen"] | null>(null);
  const [resumenFallo, setResumenFallo] = useState(false);
  const ancho = useAncho(ANCHO_DETALLE);
  const seq = useRef(0);
  /** Los filtros de los registros que están en pantalla (`null`: ninguno). */
  const enPantalla = useRef<string | null>(null);
  const [pedirResumen] = useState(ultimoPedido);
  const resumenDe = useRef<Periodo | null>(null);

  useEffect(() => {
    getJson<{ categorias: Categoria[] }>("/api/categorias").then((r) => setCats(r.categorias), () => undefined);
  }, []);

  // El texto se busca al dejar de escribir.
  const anotado = useRef(buscar);
  useEffect(() => {
    if (texto.trim() === anotado.current) return;
    const id = window.setTimeout(() => {
      anotado.current = texto.trim();
      nav().anotarTexto(anotado.current);
    }, 350);
    return () => window.clearTimeout(id);
  }, [texto]);
  // Y si cambia por otro lado (Atrás, la búsqueda ⌘K), el campo lo enseña.
  useEffect(() => {
    if (buscar === anotado.current) return;
    anotado.current = buscar;
    setTexto(buscar);
  }, [buscar]);

  const query = useMemo(() => {
    const q = new URLSearchParams();
    const r = range(periodo);
    if (r.desde) q.set("desde", r.desde);
    if (r.hasta) q.set("hasta", r.hasta);
    if (cuenta) q.set("cuenta", cuenta);
    if (categoria) q.set("categoria", categoria);
    if (buscar) q.set("texto", buscar);
    return q.toString();
    // `refresco`: si cambió el mes con la pestaña abierta, «Este mes» es otro.
  }, [periodo, cuenta, categoria, buscar, refresco]);

  useEffect(() => {
    // Los mismos filtros que ya se ven: se recargan por detrás. Con «Cargar más» a medias, se deja para la próxima.
    const porDetras = enPantalla.current === query;
    if (porDetras && loadingMore) return;
    const mine = ++seq.current;
    if (!porDetras) {
      enPantalla.current = null;
      setItems(null);
      setCursor(null);
    }
    setError(false);
    setMasError(false);
    leerRegistros(query, porDetras ? (items?.length ?? 0) : 0).then(
      (p) => {
        if (mine !== seq.current) return;
        enPantalla.current = query;
        setItems(p.movimientos);
        setCursor(p.siguiente_cursor);
        setDivisaDia(p.divisa_preferida ?? null);
      },
      () => mine === seq.current && setError(true),
    );
    // `items` y `loadingMore` se leen como están al recargar: que cambien no vuelve a pedir nada.
  }, [query, intento, refresco]);

  // El resumen del período: el de Estadísticas, que cuenta como la app. Solo sin filtros que la cifra no recogería.
  const conResumen = periodo !== "todo" && !cuenta && !categoria && !buscar;
  useEffect(() => {
    const de = conResumen ? periodo : null;
    if (resumenDe.current !== de) {
      resumenDe.current = null;
      setResumen(null);
    }
    setResumenFallo(false);
    if (!de) return;
    return pedirResumen(
      getJson<Estadisticas>(`/api/estadisticas?periodo=${de === "mes" ? "mes_actual" : "mes_pasado"}`),
      (e) => {
        resumenDe.current = de;
        setResumen(e.resumen);
      },
      () => setResumenFallo(true),
    );
  }, [conResumen, periodo, intento, refresco, pedirResumen]);

  const more = () => {
    if (!cursor) return;
    // Pedido nuevo: si había una recarga por detrás, se descarta (su página acabaría en otro sitio que este cursor).
    const mine = ++seq.current;
    setLoadingMore(true);
    setMasError(false);
    const q = new URLSearchParams(query);
    q.set("cursor", cursor);
    getJson<PaginaRegistros>(`/api/registros?${q}`)
      .then((p) => {
        if (mine !== seq.current) return;
        setItems((prev) => [...(prev ?? []), ...p.movimientos]);
        setCursor(p.siguiente_cursor);
      }, () => mine === seq.current && setMasError(true))
      .finally(() => setLoadingMore(false));
  };

  // Exportar: de 200 en 200 con los filtros que se ven, hasta el tope. El archivo se arma aquí.
  const exportCsv = async () => {
    if (exportando !== null) return;
    setExportando(0);
    const rows: Movimiento[] = [];
    let next: string | null = null;
    let cut = false;
    try {
      do {
        const q = new URLSearchParams(query);
        q.set("limite", "200");
        if (next) q.set("cursor", next);
        const p: PaginaRegistros = await getJson<PaginaRegistros>(`/api/registros?${q}`);
        rows.push(...p.movimientos);
        next = p.siguiente_cursor;
        setExportando(rows.length);
        if (next && rows.length >= CSV_MAX_ROWS) cut = true;
      } while (next && !cut);
      if (rows.length === 0) {
        onToast?.(t.csv.vacio);
        return;
      }
      download(`${t.csv.archivo}-${todayKey()}.csv`, buildCsv(rows.slice(0, CSV_MAX_ROWS)));
      onToast?.(cut ? t.csv.cortado(Math.min(rows.length, CSV_MAX_ROWS)) : t.csv.listo(rows.length));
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

  const accountNames = [...new Set(cuentas.filter((c) => !c.archivada).map((c) => c.nombre))];
  const { hallado, reintentar: buscarOtraVez } = useRegistro(dir.id, items ?? (error ? [] : null));
  // En escritorio ancho siempre hay un registro abierto a la derecha: el elegido o, si no, el primero.
  const abierto = ancho ? (hallado ?? items?.[0] ?? null) : null;
  const abiertoId = typeof abierto === "object" ? abierto?.id : undefined;
  const abrir = (m: Movimiento) => {
    recordar(m);
    // Con uno ya abierto al lado, el siguiente ocupa su paso: Atrás vuelve a la lista, no por todos los que se miraron.
    nav().ir(urlRegistros(filtros, m.id), { reemplazar: dir.id !== null, texto: buscar });
  };
  const reintentar = () => setIntento((n) => n + 1);

  const lista = (
    <section className="reg-lista" aria-busy={items === null && !error} aria-label={t.app.registros}>
      {error && items === null ? <NoCargo onRetry={reintentar} /> : null}
      {items === null && !error ? (
        <div className="cd">
          <div className="skel" style={{ width: "40%" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : null}
      {items && items.length === 0 ? <p className="empty">{t.app.sinRegistros}</p> : null}
      {groups.map((g, i) => (
        <div key={`${g.day}-${i}`} className="reg-dia">
          {/* El último día de la página puede seguir en la siguiente: su total, cuando ya esté entero. */}
          <DiaRegistros dia={g.day} gastado={cursor && i === groups.length - 1 ? null : gastadoDelDia(g.rows)} divisa={divisaDia} />
          <div className="filas">
            {g.rows.map((m) => (
              <FilaRegistro key={m.id} m={m} onOpen={abrir} abierta={abiertoId === m.id} />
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
      <p className="note-y">{t.app.registrosNota}</p>
    </section>
  );

  return (
    <>
      {(error && items) || (resumenFallo && resumen) ? <Desactualizado onRetry={reintentar} /> : null}
      {resumen ? (
        <section className="resumen" aria-label={periodo === "mes" ? t.app.teQueda : t.app.teQuedo}>
          <span className="cap">{periodo === "mes" ? t.app.teQueda : t.app.teQuedo}</span>
          <span className="big">
            {resumen.aproximado.neto ? "≈ " : ""}
            <Monto importe={resumen.neto} divisa={resumen.divisa} tam="hero" />
          </span>
          <span className="inout">
            <span>
              ↗ {t.app.entradas} <b className="amt in">{money(resumen.ingresos, resumen.divisa)}</b>
            </span>
            <span>
              ↘ {t.app.salidas} <b>{money(resumen.gastos, resumen.divisa)}</b>
            </span>
            <span>{t.est.movimientos(resumen.movimientos)}</span>
          </span>
        </section>
      ) : conResumen && !resumenFallo ? (
        // Mientras llega la cifra, su hueco: si no, la lista salta hacia abajo al llegar (medido en el iPhone: 1,4 s).
        <div className="resumen" aria-busy="true">
          <div className="skel" style={{ width: 90 }} />
          <div className="skel" style={{ width: 200, height: 44 }} />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      ) : null}
      {accion}

      <div className="filtros" role="group" aria-label={t.app.registros}>
        <label className="cap-sel on">
          <Calendar aria-hidden={true} focusable={false} />
          <select aria-label={t.app.fecha} value={periodo} onChange={(e) => filtrar({ periodo: e.target.value as Periodo })}>
            <option value="mes">{t.app.esteMes}</option>
            <option value="pasado">{t.app.mesPasado}</option>
            <option value="todo">{t.app.todo}</option>
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
        <label className={`cap-sel${cuenta ? " on" : ""}`}>
          <CreditCard aria-hidden={true} focusable={false} />
          <select aria-label={t.app.cuenta} value={cuenta} onChange={(e) => filtrar({ cuenta: e.target.value })}>
            <option value="">{t.app.todasLasCuentas}</option>
            {cuenta && !accountNames.includes(cuenta) ? <option value={cuenta}>{cuenta}</option> : null}
            {accountNames.map((n) => (
              <option key={n} value={n}>
                {n}
              </option>
            ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
        <label className={`cap-sel${categoria ? " on" : ""}`}>
          <Tag aria-hidden={true} focusable={false} />
          <select aria-label={t.app.categoria} value={categoria} onChange={(e) => filtrar({ categoria: e.target.value })}>
            <option value="">{t.app.todasLasCategorias}</option>
            {/* La búsqueda también filtra por subcategoría, que no está en esta lista. */}
            {categoria && !cats.some((c) => !c.oculta && c.nombre === categoria) ? <option value={categoria}>{categoria}</option> : null}
            {cats
              .filter((c) => !c.oculta)
              .map((c) => (
                <option key={c.id} value={c.nombre}>
                  {c.nombre}
                </option>
              ))}
          </select>
          <ChevronDown aria-hidden={true} focusable={false} />
        </label>
        <label className="cap-buscar">
          <Search aria-hidden={true} focusable={false} />
          <input type="search" aria-label={t.app.buscar} placeholder={t.app.buscar} value={texto} onChange={(e) => setTexto(e.target.value)} maxLength={60} />
        </label>
        <button className="cap-btn exp" type="button" onClick={() => void exportCsv()} disabled={exportando !== null} aria-live="polite">
          <Download aria-hidden={true} focusable={false} />
          {exportando === null ? t.csv.exportar : t.csv.exportando(exportando)}
        </button>
      </div>

      {ancho ? (
        <div className="reg-split">
          {lista}
          {abierto ? (
            <aside className="reg-det" aria-label={t.app.detalle}>
              <Ficha r={abierto} onRetry={buscarOtraVez} />
            </aside>
          ) : null}
        </div>
      ) : (
        lista
      )}

      {!ancho && hallado ? <Detalle r={hallado} onRetry={buscarOtraVez} onClose={() => nav().cerrar(urlRegistros(filtros))} /> : null}
    </>
  );
}

/** Un registro, o lo que se sabe de él mientras no está. */
function Ficha({ r, onRetry, acciones }: { r: Hallado; onRetry: () => void; acciones?: ReactNode }) {
  if (typeof r === "object") return <DetalleRegistro m={r} acciones={acciones} />;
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

/** El detalle en una hoja: en el celular, en una ventana estrecha y desde la búsqueda ⌘K. */
export function Detalle({ r, onRetry, onClose }: { r: Hallado; onRetry: () => void; onClose: () => void }) {
  return (
    <Hoja className="det-sheet" etiqueta={t.app.detalle} onClose={onClose}>
      <Ficha
        r={r}
        onRetry={onRetry}
        acciones={
          <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        }
      />
    </Hoja>
  );
}
