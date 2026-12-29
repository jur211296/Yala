/**
 * La Bandeja: lo que espera en la Bandeja de tus aparatos (de cualquier origen) se revisa, se corrige y se guarda aquí;
 * arriba, lo apuntado en la web que el iPhone aún no recogió (antes de la escritura directa), que se edita o se descarta.
 *
 * Desde el rediseño del 28-dic-2026 (pieza 6) es una pantalla propia, con su dirección y su sitio en la barra lateral. Una
 * tarjeta con los borradores, cada uno con la categoría que trae o lo que le falta, y al costado (más de 1.120 px) el
 * elegido, o el primero. Hasta 1.120 px el detalle se abre en una hoja. El detalle es un paso del historial (la capa
 * `pendiente`): Atrás vuelve a la lista.
 *
 * Los filtros son los de la app: Pendientes, De tu IA y Archivados, que se piden solo al elegirlos.
 *
 * «Guardar los completos» guarda de uno en uno los que tienen todo (`bandejaMotor.completos`), tras confirmarlo. Lo
 * corregido en el detalle vive aquí (`ediciones`): pasar a otro borrador no lo pierde, la fila lo enseña y el lote guarda
 * lo que se ve. Descartar pide un segundo toque, sin diálogos del navegador.
 */
import { useCallback, useEffect, useMemo, useRef, useState, type CSSProperties } from "react";
import { AudioLines, Camera, Check, Clock, CreditCard, Mail, Mic, X, type LucideIcon } from "lucide-react";
import { texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { TEXTOS as TEXTOS_BANDEJA } from "../i18n/areas/bandeja";
import type { Archivados, Borrador } from "../../worker/lecturas/bandeja";
import { ApiError, aprobarBorrador, getJson, motivoDeEscritura, postJson, type Categoria, type Cuenta, type Enviado } from "./api";
import { ago, dayLabel, shortDate, todayKey } from "./format";
import { completos, faltaAhora, type Edicion } from "./bandejaMotor";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
import { Gota } from "./mascota/Gota";
import { capaDe, nav, usePaso } from "./navegacion";
import { simboloPorNombre, useCategorias, type Simbolo } from "./categorias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide, SIMBOLO_POR_DEFECTO } from "./simbolos";
import { useAncho } from "./Registros";
import { Desactualizado, NoCargo } from "./Shell";
import {
  BandejaDetalle,
  categoriaDe,
  Circulo,
  importeDe,
  nombreDeOrigen,
  olvidarPropuestas,
  simboloDe,
  textoDeFallo,
  textoFalta,
  textoUnido,
  textoYaRegistrado,
} from "./BandejaDetalle";
import "./bandeja.css";

const t = texts();
const tc = deArea(TEXTOS);
const tb = deArea(TEXTOS_BANDEJA);

/** Desde qué ancho el detalle va al costado: el mismo corte que el Panel en dos columnas. */
const AL_COSTADO = "(min-width: 1121px)";
/** Los fallos de un borrador suelto: el lote sigue con el siguiente. Con cualquier otro (sin permiso, límite, red) para. */
const DE_UNO = /^(conflicto|no_existe|no_permitido|campo:)/;

/** De dónde llega lo que espera aquí, con los colores de la maqueta. Decorativo. */
const ORBITA: readonly [LucideIcon, string][] = [
  [Mic, "#6063f1"],
  [Camera, "#0e7490"],
  [Mail, "#c2410c"],
  [CreditCard, "#3f3f46"],
  [AudioLines, "#6d28d9"],
  [Clock, "#be185d"],
];

/**
 * La respuesta de `/api/bandeja`. `hayMas`: hay más pendientes de los que manda (200, los más recientes). Cada pendiente
 * trae lo del lote 14 (`Borrador`): la página y el Worker se despliegan juntos.
 */
export interface BandejaConTope {
  pendientes: Borrador[];
  enviados: Enviado[];
  hayMas?: boolean;
}

type Filtro = "pendientes" | "ia" | "archivados";

/** El ícono de un borrador de la web: guarda el id de la subcategoría, no su nombre. */
function simboloDeSubcategoria(cats: readonly Categoria[] | null, id: string | null): Simbolo {
  for (const c of cats ?? []) {
    const s = c.subcategorias.find((x) => x.id === id);
    if (s) {
      const sf = s.icono ?? c.icono ?? SIMBOLO_POR_DEFECTO;
      return { sf, Icono: iconoLucide(sf), color: colorSeguro(s.color ?? c.color, COLOR_POR_DEFECTO) };
    }
  }
  return simboloPorNombre(null, null);
}

export function Bandeja({
  data,
  error,
  reload,
  onEdit,
  onToast,
  cuentas = null,
  onCambio,
}: {
  data: BandejaConTope | null;
  /** La última vez que se pidió no llegó. */
  error: boolean;
  reload: () => void;
  onEdit: (d: Enviado) => void;
  onToast: (msg: string) => void;
  /** Las cuentas para elegir al completar un pendiente; `null`: aún no llegaron. */
  cuentas?: readonly Cuenta[] | null;
  /** Se guardó, se corrigió o se descartó algo: la Bandeja, los saldos y los contadores se vuelven a pedir. */
  onCambio: () => void;
}) {
  const capa = capaDe(usePaso(), "pendiente");
  const enArchivo = capa?.lista === "archivados";
  const [filtro, setFiltro] = useState<Filtro>(enArchivo ? "archivados" : "pendientes");
  const alCostado = useAncho(AL_COSTADO);
  /** El que se abrió, como estaba: si el iPhone lo resuelve a mitad, se sigue leyendo. */
  const [abierto, setAbierto] = useState<Borrador | null>(null);
  const [archivo, setArchivo] = useState<Archivados | null>(null);
  const [archivoError, setArchivoError] = useState(false);
  /** Lo corregido y sin guardar, por borrador. */
  const [ediciones, setEdiciones] = useState<Readonly<Record<string, Edicion>>>({});
  /** Los guardados o descartados que la lista aún trae: salen al momento, sin esperar a que se recargue. */
  const [resueltos, setResueltos] = useState<ReadonlySet<string>>(new Set());
  /** Ya se resolvió algo en esta visita: el vacío dice «Todo revisado». */
  const [hecho, setHecho] = useState(false);
  const [preguntando, setPreguntando] = useState(false);
  const [lote, setLote] = useState<{ n: number; total: number } | null>(null);
  const cats = useCategorias();
  const hoy = todayKey();

  useEffect(() => {
    reload();
  }, [reload]);

  /** Los corregidos con «Dejar para después»: su corrección se suelta cuando la lista ya la trae. */
  const guardados = useRef(new Set<string>());
  useEffect(() => {
    if (!data) return;
    const vivos = new Set(data.pendientes.map((b) => b.sync_id));
    setResueltos((r) => ([...r].every((id) => vivos.has(id)) ? r : new Set([...r].filter((id) => vivos.has(id)))));
    if (!guardados.current.size) return;
    const listos = guardados.current;
    guardados.current = new Set();
    setEdiciones((e) => Object.fromEntries(Object.entries(e).filter(([id]) => !listos.has(id))));
  }, [data]);

  const cargarArchivados = useCallback(() => {
    setArchivoError(false);
    getJson<Archivados>("/api/bandeja/archivados").then(setArchivo, () => setArchivoError(true));
  }, []);
  useEffect(() => {
    if ((filtro === "archivados" || enArchivo) && !archivo) cargarArchivados();
  }, [filtro, enArchivo, archivo, cargarArchivados]);

  const pendientes = useMemo(() => (data?.pendientes ?? []).filter((b) => !resueltos.has(b.sync_id)), [data, resueltos]);
  const deIA = pendientes.filter((p) => p.origen.tipo === "ia");
  const lista = filtro === "archivados" ? (archivo?.archivados ?? []) : filtro === "ia" ? deIA : pendientes;

  const deLaCapa = enArchivo ? archivo?.archivados : data ? pendientes : undefined;
  const visto = capa ? (deLaCapa?.find((b) => b.sync_id === capa.id) ?? (abierto && abierto.sync_id === capa.id && !resueltos.has(abierto.sync_id) ? abierto : null)) : null;
  // Tras recargar la página sale de la lista; si ya no está en ella, no hay nada que enseñar.
  const yaNoEsta = capa !== undefined && deLaCapa !== undefined && !visto;
  useEffect(() => {
    if (yaNoEsta) nav().cerrarSuya(capa);
  }, [yaNoEsta, capa]);
  /** Al costado siempre hay uno: el elegido o el primero de la lista. */
  const enDetalle = visto ?? (alCostado ? (lista[0] ?? null) : null);

  const aperturas = useRef(0);
  const abrir = (b: Borrador) => {
    setAbierto(b);
    // Con uno ya abierto al costado, el nuevo ocupa su paso: Atrás no los recorre uno a uno.
    if (capa) nav().ir(nav().paso().url, { reemplazar: true, capas: [{ tipo: "pendiente", id: b.sync_id, lista: filtro === "archivados" ? "archivados" : "pendientes", clave: `band-${++aperturas.current}-${b.sync_id}` }] });
    else nav().abrir({ tipo: "pendiente", id: b.sync_id, lista: filtro === "archivados" ? "archivados" : "pendientes" });
  };
  const filtrar = (f: Filtro) => {
    setFiltro(f);
    setPreguntando(false);
    nav().cerrarSuya(capa);
  };

  /** Se escribió: lo resuelto sale ya, y todo se vuelve a pedir. */
  const trasEscribir = (ids: readonly string[], resuelto: boolean) => {
    if (resuelto) {
      setResueltos((r) => new Set([...r, ...ids]));
      setEdiciones((e) => Object.fromEntries(Object.entries(e).filter(([id]) => !ids.includes(id))));
      setHecho(true);
      setArchivo(null);
    } else for (const id of ids) guardados.current.add(id);
    olvidarPropuestas();
    onCambio();
  };

  const porGuardar = filtro === "archivados" ? [] : completos(lista, ediciones, cats, cuentas, hoy);
  const guardarCompletos = async () => {
    const total = porGuardar.length;
    setPreguntando(false);
    const idos: string[] = [];
    let n = 0;
    let fallo: string | null = null;
    for (const [i, { b, datos }] of porGuardar.entries()) {
      setLote({ n: i + 1, total });
      try {
        await aprobarBorrador(b.sync_id, datos);
        idos.push(b.sync_id);
        n++;
      } catch (err) {
        const m = motivoDeEscritura(err);
        if (m === "conflicto" || m === "no_existe") idos.push(b.sync_id);
        if (!DE_UNO.test(m)) {
          fallo = textoDeFallo(err);
          break;
        }
      }
    }
    setLote(null);
    onToast(n === total ? tb.guardados(n) : n === 0 && fallo ? fallo : tb.guardadosAlgunos(n, total));
    if (idos.length) trasEscribir(idos, true);
    else onCambio();
  };

  const vacia = data !== null && !data.hayMas && pendientes.length === 0 && data.enviados.length === 0;
  const cuenta = (n: number) => `${n}${data?.hayMas ? "+" : ""}`;
  const filtros: { id: Filtro; texto: string }[] = [
    { id: "pendientes", texto: `${tb.pendientes}${data ? ` · ${cuenta(pendientes.length)}` : ""}` },
    // «De tu IA», como en la app: solo si una IA apuntó algo (o si ya estaba elegido).
    ...(deIA.length || filtro === "ia" ? [{ id: "ia" as const, texto: `${tb.deTuIA} · ${deIA.length}` }] : []),
    { id: "archivados", texto: tb.archivados },
  ];

  const detalle = enDetalle ? (
    <BandejaDetalle
      b={enDetalle}
      cats={cats}
      cuentas={cuentas}
      edicion={ediciones[enDetalle.sync_id]}
      onEdicion={(cambio) => {
        guardados.current.delete(enDetalle.sync_id);
        setEdiciones((e) => ({ ...e, [enDetalle.sync_id]: { ...e[enDetalle.sync_id], ...cambio } }));
      }}
      onHecho={(mensaje, resuelto) => {
        onToast(mensaje);
        trasEscribir([enDetalle.sync_id], resuelto);
        // La de antes de escribir: la persona pudo pasar ya a otro borrador.
        nav().cerrarSuya(capa);
      }}
      cerrar={
        alCostado ? undefined : (
          <button className="ib cerrar" type="button" aria-label={t.app.cerrar} title={t.app.cerrar} onClick={() => nav().cerrar()}>
            <X aria-hidden={true} focusable={false} />
          </button>
        )
      }
    />
  ) : null;

  return (
    <div className="bandeja">
      <header className="band-cab">
        <h1>{t.app.bandeja}</h1>
        {porGuardar.length && !preguntando && !lote ? (
          <button className="btn-s" type="button" onClick={() => setPreguntando(true)}>
            <Check aria-hidden={true} focusable={false} />
            {tb.guardarCompletos}
          </button>
        ) : null}
      </header>
      {pendientes.length > 0 ? (
        <p className="band-sub">
          {tb.quedan(pendientes.length, data?.hayMas === true)} {tb.vistoBueno}
        </p>
      ) : null}

      {lote ? (
        <p className="cd band-lote" role="status">
          {tb.guardando(lote.n, lote.total)}
        </p>
      ) : preguntando && porGuardar.length ? (
        <div className="cd band-lote" role="group" aria-label={tb.completosPregunta(porGuardar.length)}>
          <p>
            <b>{tb.completosPregunta(porGuardar.length)}</b> {tb.completosNota}
          </p>
          <span className="band-lote-b">
            <button className="btn-s" type="button" autoFocus onClick={() => setPreguntando(false)}>
              {t.app.cancelar}
            </button>
            <button className="btn-p" type="button" onClick={() => void guardarCompletos()}>
              {tb.aprobar}
            </button>
          </span>
        </div>
      ) : null}

      <div className="chips" role="group" aria-label={tb.filtrar}>
        {filtros.map((f) => (
          <button key={f.id} type="button" className={`chip${filtro === f.id ? " on" : ""}`} aria-pressed={filtro === f.id} disabled={!!lote} onClick={() => filtrar(f.id)}>
            {f.texto}
          </button>
        ))}
      </div>

      {filtro === "archivados" ? (
        !archivo && archivoError ? (
          <NoCargo onRetry={cargarArchivados} />
        ) : !archivo ? (
          <Cargando />
        ) : (
          <>
            {archivoError ? <Desactualizado onRetry={cargarArchivados} /> : null}
            {archivo.hayMas ? <p className="empty">{tb.soloRecientes(archivo.archivados.length)}</p> : null}
          </>
        )
      ) : !data ? (
        error ? <NoCargo onRetry={reload} /> : <Cargando />
      ) : (
        <>
          {error ? <Desactualizado onRetry={reload} /> : null}
          {data.hayMas ? <p className="empty">{tc.soloRecientes(data.pendientes.length)}</p> : null}
          {filtro === "pendientes" && data.enviados.length > 0 ? <Enviados lista={data.enviados} cats={cats} onEdit={onEdit} onToast={onToast} reload={reload} /> : null}
        </>
      )}

      {lista.length > 0 ? (
        <div className="band-par" inert={lote !== null}>
          <ul className="cd band-lista">
            {lista.map((b) => (
              <li key={b.sync_id}>
                <FilaBorrador b={b} cats={cats} edicion={ediciones[b.sync_id]} hoy={hoy} actual={enDetalle?.sync_id === b.sync_id} onOpen={() => abrir(b)} />
              </li>
            ))}
          </ul>
          {alCostado && detalle ? <aside className="cd band-det">{detalle}</aside> : null}
        </div>
      ) : filtro === "archivados" ? (
        archivo ? <Nada titulo={tb.sinArchivados} texto={tb.sinArchivadosNota} /> : null
      ) : filtro === "ia" ? (
        data ? <Nada titulo={tb.sinPendientes} /> : null
      ) : vacia ? (
        <div className="cd band-vacio">
          <div className="orbita" aria-hidden="true">
            {ORBITA.map(([Icono, color], n) => (
              <span key={color} style={{ "--n": n, background: color } as CSSProperties}>
                <Icono size={20} strokeWidth={2} />
              </span>
            ))}
            <Gota estado={hecho ? "loHizo" : "reposo"} lado={112} mov="gesto" amplia />
          </div>
          <h2>{hecho ? t.app.todoRevisado : tb.sinPendientes}</h2>
          <p>{tb.vacioTexto}</p>
        </div>
      ) : null}

      {!alCostado && visto ? (
        <Hoja className="band-hoja" etiquetadaPor="bd-titulo" onClose={() => nav().cerrar()}>
          {detalle}
        </Hoja>
      ) : null}
    </div>
  );
}

function Cargando() {
  return (
    <div className="cd" aria-busy="true">
      <div className="skel" style={{ width: "40%" }} />
      <div className="skel" />
      <div className="skel" />
    </div>
  );
}

function Nada({ titulo, texto }: { titulo: string; texto?: string }) {
  return (
    <div className="cd band-vacio">
      <h2>{titulo}</h2>
      {texto ? <p>{texto}</p> : null}
    </div>
  );
}

/** Lo apuntado en la web que espera al iPhone: se edita o se descarta aquí; si ya lo recogió, se dice y la lista se recarga. */
function Enviados({ lista, cats, onEdit, onToast, reload }: { lista: readonly Enviado[]; cats: readonly Categoria[] | null; onEdit: (d: Enviado) => void; onToast: (msg: string) => void; reload: () => void }) {
  const [confirming, setConfirming] = useState<string | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const discard = async (id: string) => {
    setBusy(id);
    try {
      await postJson("/api/borradores/descartar", { id });
      onToast(t.app.descartadoToast);
    } catch (err) {
      onToast(err instanceof ApiError && err.status === 409 ? t.app.recogidoToast : tc.noSeDescarto);
    } finally {
      setBusy(null);
      setConfirming(null);
      reload();
    }
  };
  return (
    <section className="cd band-env" aria-labelledby="band-env-h">
      <h2 id="band-env-h">{t.app.esperando}</h2>
      <p>{t.app.esperandoNota}</p>
      <ul>
        {lista.map((d) => {
          const ingreso = d.tipo === "ingreso";
          return (
            <li key={d.id} className="band-f">
              <Circulo sim={simboloDeSubcategoria(cats, d.subcategoria)} />
              <span className="fila-t">
                <b>{d.descripcion || (ingreso ? t.app.ingreso : t.app.gasto)}</b>
                <span>{t.app.enviado(ago(d.enviado / 1000))}</span>
              </span>
              <Monto importe={ingreso ? d.importe : -d.importe} divisa={d.divisa} signo={ingreso} className={`amt${ingreso ? " in" : ""}`} />
              <span className="row-acts">
                {confirming === d.id ? (
                  <>
                    <span className="confirm-q">{t.app.descartarPregunta}</span>
                    <button className="btn-s" type="button" onClick={() => setConfirming(null)}>
                      {t.app.cancelar}
                    </button>
                    <button className="btn-s danger" type="button" disabled={busy === d.id} onClick={() => void discard(d.id)}>
                      {t.app.descartarSeguro}
                    </button>
                  </>
                ) : (
                  <>
                    <button className="btn-s" type="button" onClick={() => onEdit(d)}>
                      {t.app.editar}
                    </button>
                    <button className="btn-s" type="button" onClick={() => setConfirming(d.id)}>
                      {t.app.descartar}
                    </button>
                  </>
                )}
              </span>
            </li>
          );
        })}
      </ul>
    </section>
  );
}

/** «Hoy», «Ayer» o «13 ene»: en la fila no cabe el día entero. */
function diaCorto(dia: string, hoy: string): string {
  const dias = Math.round((Date.parse(hoy) - Date.parse(dia)) / 86_400_000);
  // Mediodía local: el día de calendario tal cual, sin que la zona lo corra al anterior.
  return dias === 0 || dias === 1 ? dayLabel(dia) : shortDate(`${dia}T12:00:00`);
}

/** Un borrador: de dónde y cuándo llegó, la categoría que trae (o la elegida aquí) o lo que le falta, y el monto. */
function FilaBorrador({
  b,
  cats,
  edicion,
  hoy,
  actual,
  onOpen,
}: {
  b: Borrador;
  cats: readonly Categoria[] | null;
  edicion: Edicion | undefined;
  hoy: string;
  actual: boolean;
  onOpen: () => void;
}) {
  const n = importeDe(b.amount);
  const falta = b.estado ? null : textoFalta(faltaAhora(b, edicion, cats, hoy));
  const categoria = categoriaDe(b, cats, edicion);
  const unido = textoUnido(b);
  const ya = textoYaRegistrado(b);
  const extra = [b.cuotas ? tb.enCuotas(b.cuotas) : null, unido].filter(Boolean).join(" · ");
  const estado = falta ? <span className="band-falta">{falta}</span> : categoria ? <span className="band-cat">{categoria}</span> : null;
  return (
    <button type="button" className="band-b" aria-current={actual ? "true" : undefined} onClick={onOpen}>
      <Circulo sim={simboloDe(b, cats, edicion)} />
      <span className="fila-t">
        <b>{b.note?.trim() || b.categoria || tb.sinDescripcion}</b>
        <span>
          {[nombreDeOrigen(b.origen), b.dia ? diaCorto(b.dia, hoy) : null].filter(Boolean).join(" · ")}
          {b.estado ? ` · ${b.estado === "guardado" ? tb.guardado : tb.descartado}` : ""}
        </span>
        {extra ? <span className="band-extra">{extra}</span> : null}
        {ya ? (
          <span className="band-ya" aria-label={ya.largo}>
            {ya.corto}
          </span>
        ) : null}
      </span>
      {estado}
      {n == null ? <span className="band-sinmonto">{tb.sinMonto}</span> : <Monto importe={n} divisa={b.divisa} signo className={`amt${n > 0 ? " in" : ""}`} />}
    </button>
  );
}
