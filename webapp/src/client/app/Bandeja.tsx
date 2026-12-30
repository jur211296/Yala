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
 *
 * En Pendientes, dos que pueden ser el mismo gasto, o un cargo que puede ser un pago planificado, van juntos en una tarjeta
 * con su pregunta (`bandejaPreguntas.ts`). Archivados se puede seleccionar para devolver o eliminar varios (YAL-821).
 */
import { useCallback, useEffect, useId, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react";
import { AudioLines, CalendarCheck, Camera, Check, Circle, CircleCheck, Clock, Copy, CreditCard, Mail, Mic, X, type LucideIcon } from "lucide-react";
import { texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { TEXTOS as TEXTOS_BANDEJA } from "../i18n/areas/bandeja";
import type { Archivados, Borrador } from "../../worker/lecturas/bandeja";
import { ApiError, aprobarBorrador, devolverBorrador, eliminarBorrador, esEsePago, getJson, motivoDeEscritura, postJson, unirBorradores, type Categoria, type Cuenta, type Enviado } from "./api";
import type { Preguntas } from "../../worker/lecturas/bandejaLazos";
import { ago, dayLabel, moneyCompleto, shortDate, todayKey } from "./format";
import { completos, faltaAhora, type Edicion } from "./bandejaMotor";
import { apuntarDistintos, clavesAlSeparar, clavesDelNo, conPreguntas, leerDistintos, preguntasAhora, type Pregunta } from "./bandejaPreguntas";
import { Hoja } from "./Hoja";
import { MontoCompleto } from "./Monto";
import { Gota } from "./mascota/Gota";
import { capaDe, nav, usePaso } from "./navegacion";
import { usePreferencias } from "./preferencias";
import { importeALaVista } from "./soloGastos";
import { simboloPorNombre, useCategorias, type Simbolo } from "./categorias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide, SIMBOLO_POR_DEFECTO } from "./simbolos";
import { urlRegistros, useAncho } from "./Registros";
import { Desactualizado, NoCargo } from "./Shell";
import {
  BandejaDetalle,
  categoriaDe,
  Circulo,
  importeDe,
  nombreDeOrigen,
  olvidarPropuestas,
  simboloDe,
  textoAntes,
  textoDeFallo,
  textoFalta,
  textoUnido,
  textoYaRegistrado,
} from "./BandejaDetalle";
import { gruposQueFaltan, puedeFaltarSuGrupo, quitarDeAqui } from "./bandejaDeGrupos";
import { tCompartido as tco } from "../i18n/areas/compartido";
import type { Repetidos } from "../../worker/lecturas/bandejaRepetidos";
import "./bandeja.css";

const t = texts();
const tc = deArea(TEXTOS);
const tb = deArea(TEXTOS_BANDEJA);

/** Desde qué ancho el detalle va al costado: el mismo corte que el Panel en dos columnas. */
const AL_COSTADO = "(min-width: 1121px)";
/** Los fallos de un borrador suelto: el lote sigue con el siguiente. Con cualquier otro (sin permiso, límite, red) para. */
const DE_UNO = /^(conflicto|no_existe|no_permitido|duplicado|campo:)/;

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
  preguntas?: Preguntas;
  /** La nube ya tiene `web9_11`. */
  conGrupos?: boolean;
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
  /** Lo contestado con «Son distintos» o «No es ese pago». */
  const [distintos, setDistintos] = useState(leerDistintos);
  /** La pregunta que se está contestando. */
  const [uniendo, setUniendo] = useState<string | null>(null);
  /** Los marcados en Archivados; `null`: no se está seleccionando. */
  const [marcados, setMarcados] = useState<ReadonlySet<string> | null>(null);
  const [borrando, setBorrando] = useState(false);
  /** Los grupos que no te llegan a la web: a sus gastos se les ofrece «Quitar de aquí». */
  const [faltan, setFaltan] = useState<ReadonlySet<string>>(new Set());
  const [repetidos, setRepetidos] = useState<Repetidos | null>(null);
  const cats = useCategorias();
  const hoy = todayKey();

  useEffect(() => {
    if (!data) return;
    let vivo = true;
    void gruposQueFaltan(data.pendientes.filter(puedeFaltarSuGrupo).map((b) => b.split_group_zone_id!)).then((f) => vivo && setFaltan(f));
    // Es un aviso: si no se puede leer, no sale.
    getJson<Repetidos>("/api/bandeja/repetidos").then((r) => vivo && setRepetidos(r), () => undefined);
    return () => {
      vivo = false;
    };
  }, [data]);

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
    setMarcados(null);
    setBorrando(false);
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

  /** Uno de Archivados volvió o se fue: sale ya, y los pendientes se vuelven a pedir. */
  const trasArchivo = (ids: readonly string[]) => {
    setArchivo((a) => a && { ...a, archivados: a.archivados.filter((b) => !ids.includes(b.sync_id)) });
    // Si se resolvió en esta visita, ya no lo está.
    setResueltos((r) => new Set([...r].filter((id) => !ids.includes(id))));
    cargarArchivados();
    onCambio();
  };

  const decirNo = (claves: readonly string[]) => setDistintos((d) => apuntarDistintos(d, claves));
  const contestar = async (id: string, p: Pregunta, si: boolean) => {
    if (!si) return decirNo(clavesDelNo(p));
    setUniendo(id);
    try {
      if (p.tipo === "mismo") await unirBorradores(p.sostiene.sync_id, p.llega.sync_id);
      else await esEsePago(p.llega.sync_id, p.pago.id);
      onToast(tb.unidos);
      setResueltos((r) => new Set([...r, p.llega.sync_id]));
    } catch (err) {
      onToast(textoDeFallo(err));
    } finally {
      setUniendo(null);
      // También si falló: uno de los dos pudo cambiar en otro aparato.
      onCambio();
    }
  };

  const elegidos = lista.filter((b) => marcados?.has(b.sync_id));
  const aDevolver = elegidos.filter((b) => b.archivo?.devolver);
  const aEliminar = elegidos.filter((b) => b.archivo?.eliminar);
  const enBloque = async (cuales: readonly Borrador[], fn: (id: string) => Promise<unknown>, mensaje: (n: number) => string) => {
    setBorrando(false);
    const idos: string[] = [];
    let fallo: string | null = null;
    for (const [i, b] of cuales.entries()) {
      setLote({ n: i + 1, total: cuales.length });
      try {
        await fn(b.sync_id);
        idos.push(b.sync_id);
      } catch (err) {
        fallo ??= textoDeFallo(err);
        if (!DE_UNO.test(motivoDeEscritura(err))) break;
      }
    }
    setLote(null);
    setMarcados(null);
    const faltan = cuales.length - idos.length;
    onToast(!faltan ? mensaje(idos.length) : idos.length ? `${mensaje(idos.length)}. ${tb.noSePudo(faltan)}` : fallo!);
    trasArchivo(idos);
  };

  const porGuardar = filtro === "archivados" ? [] : completos(lista, ediciones, cats, cuentas, hoy);
  const guardarCompletos = async () => {
    const total = porGuardar.length;
    setPreguntando(false);
    const idos: string[] = [];
    let n = 0;
    let fallo: string | null = null;
    // Los que ya se veían parecidos no entran; el Worker mira otra vez con lo corregido y con lo que se acaba de guardar.
    let parecidos = completos(lista.filter((b) => b.yaRegistrado).map((b) => ({ ...b, yaRegistrado: null })), ediciones, cats, cuentas, hoy).length;
    for (const [i, { b, datos }] of porGuardar.entries()) {
      setLote({ n: i + 1, total });
      try {
        await aprobarBorrador(b.sync_id, datos);
        idos.push(b.sync_id);
        n++;
      } catch (err) {
        const m = motivoDeEscritura(err);
        if (m === "duplicado") parecidos++;
        if (m === "conflicto" || m === "no_existe") idos.push(b.sync_id);
        if (!DE_UNO.test(m)) {
          fallo = textoDeFallo(err);
          break;
        }
      }
    }
    setLote(null);
    const resumen = n === total ? tb.guardados(n) : n === 0 && fallo ? fallo : tb.guardadosAlgunos(n, total);
    onToast(parecidos && !fallo ? `${resumen.replace(/[.。]$/, "")}. ${tb.parecidosFuera(parecidos)}` : resumen);
    if (idos.length) trasEscribir(idos, true);
    else onCambio();
  };

  const elementos = conPreguntas(lista, filtro === "pendientes" ? preguntasAhora(lista, data?.preguntas, distintos) : []);
  const seleccionable = filtro === "archivados" && lista.some((b) => b.archivo?.devolver || b.archivo?.eliminar);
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
      conGrupos={data?.conGrupos === true}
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
      onSeparado={(separados) => {
        decirNo(clavesAlSeparar(separados, enDetalle.pago?.id ?? null));
        onToast(tb.separados);
        setEdiciones((e) => Object.fromEntries(Object.entries(e).filter(([id]) => id !== enDetalle.sync_id)));
        onCambio();
        nav().cerrarSuya(capa);
      }}
      onArchivo={(mensaje) => {
        onToast(mensaje);
        trasArchivo([enDetalle.sync_id]);
        nav().cerrarSuya(capa);
      }}
      onVerRegistro={(id) => nav().ir(urlRegistros({}, id))}
      onQuitar={
        puedeFaltarSuGrupo(enDetalle) && faltan.has(enDetalle.split_group_zone_id!)
          ? () => {
              quitarDeAqui(enDetalle);
              onToast(tco.quitado);
              trasEscribir([enDetalle.sync_id], true);
              nav().cerrarSuya(capa);
            }
          : undefined
      }
      cerrar={
        alCostado ? undefined : (
          <button className="ib cerrar" type="button" aria-label={t.app.cerrar} title={t.app.cerrar} onClick={() => nav().cerrar()}>
            <X aria-hidden={true} focusable={false} />
          </button>
        )
      }
    />
  ) : null;

  const fila = (b: Borrador) => (
    <FilaBorrador
      b={b}
      cats={cats}
      edicion={ediciones[b.sync_id]}
      hoy={hoy}
      actual={!marcados && enDetalle?.sync_id === b.sync_id}
      marcado={marcados ? marcados.has(b.sync_id) : undefined}
      onOpen={() =>
        marcados ? setMarcados((m) => new Set(m?.has(b.sync_id) ? [...m].filter((id) => id !== b.sync_id) : [...(m ?? []), b.sync_id])) : abrir(b)
      }
    />
  );

  return (
    <div className="bandeja">
      <header className="band-cab">
        <h1>{t.app.bandeja}</h1>
        {porGuardar.length && !preguntando && !lote ? (
          <button className="btn-s" type="button" onClick={() => setPreguntando(true)}>
            <Check aria-hidden={true} focusable={false} />
            {tb.guardarCompletos}
          </button>
        ) : seleccionable && !marcados && !lote ? (
          <button
            className="btn-s"
            type="button"
            onClick={() => {
              nav().cerrarSuya(capa);
              setMarcados(new Set());
            }}
          >
            {tb.seleccionar}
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
          {filtro === "archivados" ? `${lote.n} / ${lote.total}` : tb.guardando(lote.n, lote.total)}
        </p>
      ) : marcados ? (
        <div className="cd band-lote" role="group" aria-label={tb.seleccionados(elegidos.length)}>
          <p role="status">
            <b>{tb.seleccionados(elegidos.length)}</b> {borrando ? tb.sinVuelta : null}
          </p>
          <span className="band-lote-b">
            <button className="btn-s" type="button" onClick={() => (borrando ? setBorrando(false) : setMarcados(null))}>
              {t.app.cancelar}
            </button>
            {borrando ? (
              <button className="btn-s danger" type="button" onClick={() => void enBloque(aEliminar, eliminarBorrador, tb.eliminados)}>
                {tb.eliminarSiempre} · {aEliminar.length}
              </button>
            ) : (
              <>
                <button className="btn-s" type="button" disabled={!aDevolver.length} onClick={() => void enBloque(aDevolver, devolverBorrador, tb.devueltos)}>
                  {tb.volverAPendientes}
                  {aDevolver.length ? ` · ${aDevolver.length}` : ""}
                </button>
                <button className="btn-s danger" type="button" disabled={!aEliminar.length} onClick={() => setBorrando(true)}>
                  {tb.eliminarSiempre}
                  {aEliminar.length ? ` · ${aEliminar.length}` : ""}
                </button>
              </>
            )}
          </span>
        </div>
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

      {filtro === "pendientes" && repetidos && repetidos.borradores + repetidos.prestamos > 0 ? (
        <section className="cd band-rep" aria-labelledby="band-rep-h">
          <Copy aria-hidden={true} focusable={false} />
          <div>
            <h2 id="band-rep-h">{tco.repetidos}</h2>
            <p>{tco.repetidosTexto}</p>
            <ul>
              {repetidos.borradores > 0 ? <li>{tco.borradores(repetidos.borradores)}</li> : null}
              {repetidos.prestamos > 0 ? <li>{tco.prestamos(repetidos.prestamos)}</li> : null}
            </ul>
            <p>{tco.repetidosDonde}</p>
          </div>
        </section>
      ) : null}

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
            {elementos.map((e) =>
              e.tipo === "fila" ? (
                <li key={e.b.sync_id}>{fila(e.b)}</li>
              ) : (
                <li key={e.id} className="band-preg">
                  <TarjetaPregunta p={e.p} ocupado={uniendo !== null} onContestar={(si) => void contestar(e.id, e.p, si)} fila={fila} />
                </li>
              ),
            )}
          </ul>
          {alCostado && detalle && !marcados ? <aside className="cd band-det">{detalle}</aside> : null}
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
  const { soloGastos } = usePreferencias();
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
              <MontoCompleto {...importeALaVista(ingreso ? d.importe : -d.importe, soloGastos)} divisa={d.divisa} className={`amt${ingreso ? " in" : ""}`} />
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

/** «¿Es el mismo gasto?» o «¿Es tu pago «Netflix»?», con sus pendientes dentro. Cada fila sigue abriendo el suyo. */
function TarjetaPregunta({ p, ocupado, onContestar, fila }: { p: Pregunta; ocupado: boolean; onContestar: (si: boolean) => void; fila: (b: Borrador) => ReactNode }) {
  const id = useId();
  const mismo = p.tipo === "mismo";
  const Icono = mismo ? Copy : CalendarCheck;
  const importe = p.tipo === "pago" ? moneyCompleto(Math.abs(p.pago.importe), p.pago.divisa) : "";
  return (
    <section className="preg" aria-labelledby={id}>
      <h3 id={id}>
        <Icono aria-hidden={true} focusable={false} />
        {mismo ? tb.mismoTitulo : tb.esTuPago(p.pago.nombre)}
      </h3>
      {mismo ? fila(p.sostiene) : p.suyo ? fila(p.suyo) : null}
      {fila(p.llega)}
      {!mismo && !p.suyo ? (
        <p>{tb.planificadoDetalle(p.pago.estimado ? tb.estimado(importe) : importe, shortDate(`${p.pago.vence}T12:00:00`))}</p>
      ) : null}
      <div className="preg-b">
        <button className="btn-p" type="button" disabled={ocupado} onClick={() => onContestar(true)}>
          {mismo ? tb.esElMismo : tb.siEsEsePago}
        </button>
        <button className="btn-s" type="button" disabled={ocupado} onClick={() => onContestar(false)}>
          {mismo ? tb.sonDistintos : tb.noEsEsePago}
        </button>
      </div>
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
  marcado,
  onOpen,
}: {
  b: Borrador;
  cats: readonly Categoria[] | null;
  edicion: Edicion | undefined;
  hoy: string;
  actual: boolean;
  /** En modo selección, si está marcado. */
  marcado?: boolean;
  onOpen: () => void;
}) {
  const { soloGastos } = usePreferencias();
  const n = importeDe(b.amount);
  const falta = b.estado ? null : textoFalta(faltaAhora(b, edicion, cats, hoy));
  const categoria = categoriaDe(b, cats, edicion);
  const unido = textoUnido(b);
  const ya = textoYaRegistrado(b);
  const extra = [b.cuotas ? tb.enCuotas(b.cuotas) : null, textoAntes(b), unido].filter(Boolean).join(" · ");
  const estado = falta ? <span className="band-falta">{falta}</span> : categoria ? <span className="band-cat">{categoria}</span> : null;
  return (
    <button type="button" className="band-b" aria-current={actual ? "true" : undefined} aria-pressed={marcado} onClick={onOpen}>
      {marcado === undefined ? null : marcado ? <CircleCheck className="band-marca on" aria-hidden={true} focusable={false} /> : <Circle className="band-marca" aria-hidden={true} focusable={false} />}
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
      {n == null ? <span className="band-sinmonto">{tb.sinMonto}</span> : <MontoCompleto {...importeALaVista(n, soloGastos)} divisa={b.divisa} className={`amt${n > 0 ? " in" : ""}`} />}
    </button>
  );
}
