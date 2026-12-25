/**
 * La Bandeja: lo que espera en la Bandeja de tus aparatos (de cualquier origen) se revisa, se corrige y se aprueba aquí;
 * arriba, lo apuntado en la web que el iPhone aún no recogió (antes de la escritura directa).
 *
 * Lote 3: lo apuntado en la web que el iPhone aún no recogió se puede editar o descartar. Descartar pide un segundo toque
 * en la misma fila (sin diálogos del navegador). Si el iPhone ya lo recogió, se dice y la lista se recarga.
 *
 * Lote 5 de «Yala web como la app» (decisión D7): la Bandeja de Entrada se abre ENCIMA de la pantalla en la que estás,
 * como la hoja de la app: panel lateral de cristal en escritorio y hoja que sube desde abajo en el celular. Cada fila es
 * la de Registros, con el ícono de su subcategoría y la píldora del origen. Se cierra con la ✕, con Esc o tocando fuera.
 * El foco, Esc y el fondo son los de `Hoja`.
 *
 * Lote 14 de la auditoría del 16-dic-2026: los filtros de la app (Pendientes, De tu IA y Archivados), secciones por el día
 * del gasto (no por llegada), el origen de verdad (tu IA con su nombre, estado de cuenta, aviso del banco), qué falta
 * exactamente, los unidos, «Ya registrado» y el detalle de cada uno en lectura (`BandejaDetalle`). Archivados se pide
 * solo al elegirlo (`/api/bandeja/archivados`).
 *
 * El detalle es un paso más del historial (la capa `pendiente`): Atrás, Esc y tocar fuera vuelven a la lista. La ✕ cierra la
 * Bandeja entera.
 *
 * Escritura directa, parte 3: ya no hace falta el iPhone para aprobar. Desde el detalle, un pendiente se corrige, se
 * aprueba directo a tus registros (sale de pendientes y los saldos se recargan: `onCambio`) o se descarta. Los de un
 * grupo siguen completándose desde el grupo en el iPhone, y el detalle lo dice.
 */
import { useCallback, useEffect, useRef, useState } from "react";
import { X } from "lucide-react";
import { texts } from "../i18n";
import { deArea, TEXTOS } from "../i18n/areas/comun";
import { TEXTOS as TEXTOS_BANDEJA } from "../i18n/areas/bandeja";
import type { Archivados, Borrador } from "../../worker/lecturas/bandeja";
import { ApiError, getJson, postJson, type Categoria, type Cuenta, type Enviado } from "./api";
import { ago, dayLabel } from "./format";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
import { capaDe, nav, usePaso } from "./navegacion";
import { Pildora } from "./FilaRegistro";
import { simboloPorNombre, useCategorias, type Simbolo } from "./categorias";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide, SIMBOLO_POR_DEFECTO } from "./simbolos";
import { Desactualizado, NoCargo } from "./Shell";
import { BandejaDetalle, Circulo, importeDe, nombreDeOrigen, simboloDe, textoFalta, textoUnido, textoYaRegistrado } from "./BandejaDetalle";
import "./bandeja.css";

const t = texts();
const tc = deArea(TEXTOS);
const tb = deArea(TEXTOS_BANDEJA);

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

/** Por día, en el orden en que llegan (el Worker ya los ordena por fecha del gasto, el más nuevo arriba). */
function porDia(lista: readonly Borrador[]): { dia: string; filas: Borrador[] }[] {
  const out: { dia: string; filas: Borrador[] }[] = [];
  for (const b of lista) {
    const dia = b.dia ?? "";
    const ultimo = out[out.length - 1];
    if (ultimo && ultimo.dia === dia) ultimo.filas.push(b);
    else out.push({ dia, filas: [b] });
  }
  return out;
}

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
  onClose,
  cuentas = null,
  onCambio,
}: {
  data: BandejaConTope | null;
  /** La última vez que se pidió no llegó. */
  error: boolean;
  reload: () => void;
  onEdit: (d: Enviado) => void;
  onToast: (msg: string) => void;
  onClose: () => void;
  /** Las cuentas para elegir al completar un pendiente; `null`: aún no llegaron. */
  cuentas?: readonly Cuenta[] | null;
  /** Se aprobó, se corrigió o se descartó algo: los saldos y los contadores se recargan. */
  onCambio?: () => void;
}) {
  const [confirming, setConfirming] = useState<string | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const capa = capaDe(usePaso(), "pendiente");
  const enArchivo = capa?.lista === "archivados";
  const [filtro, setFiltro] = useState<Filtro>(enArchivo ? "archivados" : "pendientes");
  /** El que se abrió, como estaba: si el iPhone lo resuelve a mitad, se sigue leyendo. */
  const [abierto, setAbierto] = useState<Borrador | null>(null);
  const [archivo, setArchivo] = useState<Archivados | null>(null);
  const [archivoError, setArchivoError] = useState(false);
  const cats = useCategorias();
  useEffect(() => {
    reload();
  }, [reload]);

  const cargarArchivados = useCallback(() => {
    setArchivoError(false);
    getJson<Archivados>("/api/bandeja/archivados").then(setArchivo, () => setArchivoError(true));
  }, []);
  useEffect(() => {
    if ((filtro === "archivados" || enArchivo) && !archivo) cargarArchivados();
  }, [filtro, enArchivo, archivo, cargarArchivados]);

  const abrir = (b: Borrador) => {
    setAbierto(b);
    nav().abrir({ tipo: "pendiente", id: b.sync_id, lista: filtro === "archivados" ? "archivados" : "pendientes" });
  };
  const lista = enArchivo ? archivo?.archivados : data?.pendientes;
  const visto = capa ? (lista?.find((b) => b.sync_id === capa.id) ?? (abierto?.sync_id === capa.id ? abierto : null)) : null;
  // Tras recargar la página sale de la lista; si ya no está en ella, no hay nada que enseñar.
  const yaNoEsta = capa !== undefined && lista !== undefined && !visto;
  useEffect(() => {
    if (yaNoEsta) nav().cerrarSuya(capa);
  }, [yaNoEsta, capa]);

  /** La ✕ con un detalle abierto: primero se vuelve a la lista y, ya en ella, se cierra la Bandeja. */
  const saliendo = useRef(false);
  const salir = () => {
    saliendo.current = capa !== undefined;
    onClose();
  };
  useEffect(() => {
    if (capa || !saliendo.current) return;
    saliendo.current = false;
    onClose();
  }, [capa, onClose]);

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

  const pendientes = data?.pendientes ?? [];
  const deIA = pendientes.filter((p) => p.origen.tipo === "ia");
  const total = data ? data.pendientes.length + data.enviados.length : 0;
  const porRevisar = !data || data.pendientes.length === 0 ? t.app.todoRevisado : data.hayMas ? tc.masDePorRevisar(data.pendientes.length) : t.app.porRevisar(data.pendientes.length);
  const filtros: { id: Filtro; texto: string }[] = [
    { id: "pendientes", texto: `${tb.pendientes}${data ? ` · ${data.pendientes.length}${data.hayMas ? "+" : ""}` : ""}` },
    // «De tu IA», como en la app: solo si una IA apuntó algo (o si ya estaba elegido).
    ...(deIA.length || filtro === "ia" ? [{ id: "ia" as const, texto: `${tb.deTuIA} · ${deIA.length}` }] : []),
    { id: "archivados", texto: tb.archivados },
  ];

  return (
    <Hoja fondo="band-m" className="band" etiquetadaPor="band-titulo" onClose={onClose}>
      <div className="band-h">
        <h2 id="band-titulo">
          {t.app.bandejaTitulo}
          {total > 0 ? <span className="badge">{`${total}${data?.hayMas ? "+" : ""}`}</span> : null}
        </h2>
        <button className="ib cerrar" type="button" aria-label={t.app.cerrar} title={t.app.cerrar} onClick={salir}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="band-nota">{tb.nota}</p>

      {visto ? (
        <BandejaDetalle
          b={visto}
          cats={cats}
          cuentas={cuentas}
          onBack={() => nav().cerrar()}
          onHecho={(mensaje, opciones) => {
            onToast(mensaje);
            reload();
            if (enArchivo) cargarArchivados();
            else setArchivo(null);
            onCambio?.();
            if (opciones?.cerrar !== false) nav().cerrar();
          }}
        />
      ) : (
        <>
          <div className="chips band-filtros" role="group" aria-label={tb.filtrar}>
            {filtros.map((f) => (
              <button key={f.id} type="button" className={`chip${filtro === f.id ? " on" : ""}`} aria-pressed={filtro === f.id} onClick={() => setFiltro(f.id)}>
                {f.texto}
              </button>
            ))}
          </div>

          {filtro === "archivados" ? (
            <ListaArchivados data={archivo} error={archivoError} reload={cargarArchivados} cats={cats} onOpen={abrir} />
          ) : (
            <>
              {data && error ? <Desactualizado onRetry={reload} /> : null}
              {!data && error ? (
                <NoCargo onRetry={reload} />
              ) : !data ? (
                <div aria-busy="true">
                  <div className="skel" style={{ width: "40%" }} />
                  <div className="skel" />
                </div>
              ) : (
                <>
                  {filtro === "pendientes" && data.enviados.length > 0 ? (
                    <section aria-label={t.app.esperando}>
                      <div className="dia">
                        <span>{t.app.esperando}</span>
                        <span>{data.enviados.length}</span>
                      </div>
                      <div className="filas">
                        {data.enviados.map((d) => {
                          const ingreso = d.tipo === "ingreso";
                          return (
                            <div className="fila band-f" key={d.id}>
                              <div className="band-fila">
                                <Circulo sim={simboloDeSubcategoria(cats, d.subcategoria)} />
                                <span className="fila-t">
                                  <b>{d.descripcion || (ingreso ? t.app.ingreso : t.app.gasto)}</b>
                                  <span>{t.app.enviado(ago(d.enviado / 1000))}</span>
                                </span>
                                <span className="fila-a">
                                  <Monto importe={ingreso ? d.importe : -d.importe} divisa={d.divisa} signo={ingreso} className={`amt${ingreso ? " in" : ""}`} />
                                  <Pildora color="var(--acc)">{t.app.origen.web}</Pildora>
                                </span>
                              </div>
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
                            </div>
                          );
                        })}
                      </div>
                      <p className="empty">{t.app.esperandoNota}</p>
                    </section>
                  ) : null}

                  <section aria-label={filtro === "ia" ? tb.deTuIA : porRevisar}>
                    {filtro === "pendientes" ? (
                      <div className="dia">
                        <span>{porRevisar}</span>
                      </div>
                    ) : null}
                    {data.hayMas ? <p className="empty">{tc.soloRecientes(data.pendientes.length)}</p> : null}
                    {(filtro === "ia" ? deIA : pendientes).length === 0 ? (
                      <p className="empty">{filtro === "ia" ? tb.sinPendientes : t.app.nadaPendiente}</p>
                    ) : null}
                    <Secciones lista={filtro === "ia" ? deIA : pendientes} cats={cats} onOpen={abrir} />
                  </section>
                </>
              )}
            </>
          )}
        </>
      )}
    </Hoja>
  );
}

/** Las filas por día, con su cabecera («Hoy», «Ayer», «lunes 10 de noviembre»). */
function Secciones({ lista, cats, onOpen }: { lista: readonly Borrador[]; cats: readonly Categoria[] | null; onOpen: (b: Borrador) => void }) {
  return (
    <>
      {porDia(lista).map((g) => (
        <div key={g.dia || "sin-dia"} className="band-dia">
          {g.dia ? (
            <h3 className="dia">
              <span>{dayLabel(g.dia)}</span>
            </h3>
          ) : null}
          <div className="filas">
            {g.filas.map((b) => (
              <FilaBorrador key={b.sync_id} b={b} cats={cats} onOpen={() => onOpen(b)} />
            ))}
          </div>
        </div>
      ))}
    </>
  );
}

function FilaBorrador({ b, cats, onOpen }: { b: Borrador; cats: readonly Categoria[] | null; onOpen: () => void }) {
  const n = importeDe(b.amount);
  const falta = textoFalta(b.falta);
  const unido = textoUnido(b);
  const ya = textoYaRegistrado(b);
  const titulo = b.note?.trim() || b.categoria || tb.sinDescripcion;
  const linea = [b.categoria, b.cuenta].filter(Boolean).join(" · ");
  return (
    <button type="button" className="fila fila-btn band-b" onClick={onOpen}>
      <Circulo sim={simboloDe(b, cats)} />
      <span className="fila-t">
        <b>{titulo}</b>
        {linea ? <span>{linea}</span> : null}
        {b.cuotas ? <span className="band-cuotas">{tb.enCuotas(b.cuotas)}</span> : null}
        {falta ? <span className="band-falta">{falta}</span> : null}
        {unido ? <span className="band-unido">{unido}</span> : null}
        {ya ? (
          <span className="band-ya" aria-label={ya.largo}>
            {ya.corto}
          </span>
        ) : null}
        {b.estado ? <span className="band-estado">{b.estado === "guardado" ? tb.guardado : tb.descartado}</span> : null}
      </span>
      <span className="fila-a">
        {n == null ? <span className="band-sinmonto">{tb.sinMonto}</span> : <Monto importe={n} divisa={b.divisa} signo className={`amt${n > 0 ? " in" : ""}`} />}
        <Pildora color="var(--acc)">{nombreDeOrigen(b.origen)}</Pildora>
      </span>
    </button>
  );
}

function ListaArchivados({
  data,
  error,
  reload,
  cats,
  onOpen,
}: {
  data: Archivados | null;
  error: boolean;
  reload: () => void;
  cats: readonly Categoria[] | null;
  onOpen: (b: Borrador) => void;
}) {
  if (error && !data) return <NoCargo onRetry={reload} />;
  if (!data)
    return (
      <div aria-busy="true">
        <div className="skel" style={{ width: "40%" }} />
        <div className="skel" />
      </div>
    );
  return (
    <section aria-label={tb.archivados}>
      {error ? <Desactualizado onRetry={reload} /> : null}
      {data.archivados.length === 0 ? (
        <div className="band-vacio">
          <b>{tb.sinArchivados}</b>
          <p className="empty">{tb.sinArchivadosNota}</p>
        </div>
      ) : null}
      {data.hayMas ? <p className="empty">{tb.soloRecientes(data.archivados.length)}</p> : null}
      <Secciones lista={data.archivados} cats={cats} onOpen={onOpen} />
    </section>
  );
}
