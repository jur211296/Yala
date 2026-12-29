/**
 * El detalle de un pago planificado (lote 8 de la auditoría del 16-dic-2026): monto, cuenta,
 * categoría, frecuencia, próxima fecha, las 3 siguientes, el historial con el registro que pagó cada fecha, las fechas
 * saltadas, el aviso, la nota y los registros enlazados de los últimos 4 meses. Las reglas, en `worker/lecturas/pagos.ts`.
 *
 * Se abre en `/pagos/<id>`: Atrás lo cierra. En escritorio ancho va al costado de la lista, en el sitio del calendario
 * (`lado`); más angosto, en su hoja (rediseño del 28-dic-2026, pieza 7).
 *
 * Escritura directa, parte 5: «Editar» abre la hoja del pago (`HojaFormPago`, también la de «Nuevo pago» de la lista),
 * con pausar incluido, y «Borrar» lo borra con un segundo toque; directo en la nube. Marcar como pagado o saltar una fecha
 * sigue en el iPhone. Los pagos de Grupos, los préstamos y las ventas en cuotas se cambian en el iPhone.
 */
import { useCallback, useEffect, useId, useRef, useState } from "react";
import { Pencil, X } from "lucide-react";
import { STATIC_RATES_PER_USD } from "../../../../shared-core/src/logic/fx-static";
import { tCuentas } from "../i18n/areas/cuentas";
import { locale, texts } from "../i18n";
import { tPagos as tp } from "../i18n/areas/pagos";
import type { DetalleDePago, FechaDelDetalle } from "../../worker/lecturas/pagos";
import { borrarPlanificacion, getJson, guardarPago, leerEditable, type DatosPago, type PagoEditable } from "./api";
import { BotonBorrar, Campo, Campos, Interruptor, numeroDe, Segmentos, textoDeFallo, useOpciones } from "./formulario";
import "./formulario.css";
import { moneyCompleto, named } from "./format";
import { usePreferencias } from "./preferencias";
import { Hoja } from "./Hoja";
import { MontoCompleto } from "./Monto";
import { fechaLarga, textoEstado } from "./PagosCalendario";
import { NoCargo } from "./Shell";

const t = texts();

function fechaCorta(dia: string, hoy: string): string {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  const otroAnio = dia.slice(0, 4) !== hoy.slice(0, 4);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(otroAnio ? { year: "numeric" } : {}), timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, d)));
}

function frecuencia(f: string, cada: number): string {
  if (cada > 1 && t.pag.unidades[f]) return t.pag.cada(cada, t.pag.unidades[f]!);
  const s = t.pag.frecuencia[f] ?? f;
  return s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
}

function diasDeLaSemana(dias: number[]): string {
  const f = new Intl.DateTimeFormat(locale(), { weekday: "long", timeZone: "UTC" });
  // 1 = domingo, como `Calendar.weekday`; el 2 de enero de 2028 es domingo.
  return dias.map((d) => f.format(new Date(Date.UTC(2028, 0, 1 + d)))).join(", ");
}

function Fila({ k, v }: { k: string; v: React.ReactNode }) {
  return (
    <div className="det-row">
      <span>{k}</span>
      <span className="pdet-v">{v}</span>
    </div>
  );
}

function FilaHistorial({ h, d }: { h: FechaDelDetalle; d: DetalleDePago }) {
  return (
    <div className="det-row">
      <span>
        {fechaCorta(h.dia, d.hoy)}
        {h.pagado_con?.dia && h.pagado_con.dia !== h.dia ? <small>{tp.pagadoEl(fechaCorta(h.pagado_con.dia, d.hoy))}</small> : null}
      </span>
      <span className="pdet-v">
        {h.pagado_con ? <span className="amt-s">{moneyCompleto(h.pagado_con.importe, h.pagado_con.divisa)}</span> : null}
        <span className={`pest e-${h.estado}`}>{textoEstado({ estado: h.estado, movimiento: d.movimiento })}</span>
      </span>
    </div>
  );
}

export function PagoDetalle({ id, lado, onClose, alCambiar }: { id: string; lado?: boolean; onClose: () => void; alCambiar?: (mensaje: string, borrado?: boolean) => void }) {
  const [editando, setEditando] = useState(false);
  const [aviso, setAviso] = useState<string | null>(null);
  const [data, setData] = useState<{ pago: DetalleDePago | null; incompleto: boolean } | null>(null);
  const [error, setError] = useState(false);
  const cargar = useCallback(() => {
    let vivo = true;
    setError(false);
    getJson<{ pago: DetalleDePago | null; incompleto: boolean }>(`/api/pagos/detalle?id=${encodeURIComponent(id)}`).then(
      (r) => vivo && setData(r),
      () => vivo && setError(true),
    );
    return () => {
      vivo = false;
    };
  }, [id]);
  useEffect(cargar, [cargar]);

  const d = data?.pago;
  const ingreso = d?.movimiento === "ingreso";

  const titulo = d ? named(d.nombre) : tp.historial;
  const contenido = (
    <>
      <div className="det-h">
        <h2>{d ? named(d.nombre) : "\u00a0"}</h2>
        <span className="det-ib">
          {d ? (
            <button className="ib cerrar" type="button" onClick={() => setEditando(true)} aria-label={tcf.editar} title={tcf.editar}>
              <Pencil aria-hidden={true} focusable={false} />
            </button>
          ) : null}
          <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        </span>
      </div>
      {error && !data ? <NoCargo onRetry={cargar} /> : null}
      {!data && !error ? (
        <div aria-busy="true">
          <div className="skel" style={{ width: "40%", height: 30, margin: "18px auto" }} />
          <div className="skel" />
          <div className="skel" />
        </div>
      ) : null}
      {data && !d ? <p className="empty">{tp.noEncontrado}</p> : null}
      {aviso ? (
        <p className="pl-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {editando && d ? (
        <HojaFormPago
          id={id}
          divisa={d.divisa}
          onCerrar={() => setEditando(false)}
          onGuardado={(_, m) => {
            setEditando(false);
            setAviso(m);
            cargar();
            alCambiar?.(m);
          }}
        />
      ) : null}
      {d ? (
        <>
          <div className="pdet-top">
            <MontoCompleto importe={d.importe} divisa={d.divisa} signo={ingreso} tam="grande" className={`amt${ingreso ? " in" : ""}`} />
            <span className="pdet-chips">
              {d.estimado ? <span className="pest">{tp.estimado}</span> : null}
              {d.estado !== "activo" ? <span className="pest e-saltado">{d.estado === "pausado" ? tp.pausado : tp.terminado}</span> : null}
              {ingreso ? <span className="pest e-pagado">{t.pag.ingreso}</span> : null}
            </span>
          </div>
          <div className="det-list">
            {d.cuenta ? <Fila k={tp.cuenta} v={named(d.cuenta)} /> : null}
            {d.categoria ? <Fila k={tp.categoria} v={d.categoria} /> : null}
            <Fila k={tp.frecuencia} v={frecuencia(d.frecuencia, d.cada)} />
            {d.dias_semana.length > 0 ? <Fila k={tp.dias} v={diasDeLaSemana(d.dias_semana)} /> : null}
            {d.proxima_fecha ? <Fila k={tp.proximaFecha} v={fechaLarga(d.proxima_fecha)} /> : null}
            {d.fecha_fin ? <Fila k={tp.fechaFin} v={fechaCorta(d.fecha_fin, d.hoy)} /> : null}
            {d.aviso ? (
              <Fila k={tp.aviso} v={[d.aviso.el_dia ? tp.avisoElDia : null, d.aviso.dias_antes > 0 ? tp.diasAntes(d.aviso.dias_antes) : null].filter(Boolean).join(" · ")} />
            ) : null}
          </div>
          {d.nota ? (
            <section className="pdet-sec" aria-label={tp.nota}>
              <h3>{tp.nota}</h3>
              <p className="pdet-nota">{d.nota}</p>
            </section>
          ) : null}
          {d.proximas.length > 0 ? (
            <section className="pdet-sec" aria-label={tp.proximos}>
              <h3>{tp.proximos}</h3>
              <div className="det-list">
                {d.proximas.map((p) => (
                  <div className="det-row" key={p}>
                    <span>{fechaLarga(p)}</span>
                    <span className="pdet-v amt-s">{moneyCompleto(d.importe, d.divisa)}</span>
                  </div>
                ))}
              </div>
            </section>
          ) : null}
          <section className="pdet-sec" aria-label={tp.historial}>
            <h3>{tp.historial}</h3>
            {d.historial.length === 0 ? (
              <p className="fade small">{tp.sinHistorial}</p>
            ) : (
              <div className="det-list">
                {d.historial.map((h) => (
                  <FilaHistorial key={h.dia} h={h} d={d} />
                ))}
              </div>
            )}
          </section>
          {d.saltadas.length > 0 ? (
            <section className="pdet-sec" aria-label={tp.saltadas}>
              <h3>{tp.saltadas}</h3>
              <p className="pdet-saltadas">{d.saltadas.map((s) => fechaCorta(s, d.hoy)).join(" · ")}</p>
            </section>
          ) : null}
          <section className="pdet-sec" aria-label={tp.registros}>
            <h3>{tp.registros}</h3>
            {d.registros.length === 0 ? (
              <p className="fade small">{tp.sinRegistros}</p>
            ) : (
              <div className="det-list">
                {d.registros.map((r, i) => (
                  <div className="det-row" key={r.id ?? i}>
                    <span>
                      {fechaCorta(r.dia ?? d.hoy, d.hoy)}
                      {r.nota || r.cuenta ? <small>{[r.nota, r.cuenta ? named(r.cuenta) : null].filter(Boolean).join(" · ")}</small> : null}
                    </span>
                    <span className="pdet-v amt-s">{moneyCompleto(r.importe, r.divisa)}</span>
                  </div>
                ))}
              </div>
            )}
          </section>
          {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
          <p className="fade small">{tp.form.nota}</p>
          <BorrarPago
            id={id}
            onBorrado={(m) => {
              alCambiar?.(m, true);
              onClose();
            }}
          />
        </>
      ) : null}
    </>
  );
  return lado ? (
    <aside className="reg-det pdet" aria-label={titulo}>
      {contenido}
    </aside>
  ) : (
    <Hoja className="det-sheet pdet" etiqueta={titulo} onClose={onClose}>
      {contenido}
    </Hoja>
  );
}

// ─── Crear, editar y borrar un pago planificado (escritura directa, parte 5) ─────────────────────────────────────

const MONEDAS: readonly string[] = Object.keys(STATIC_RATES_PER_USD);
const tf = tp.form;
const tcf = tCuentas.form;
type Frecuencia = NonNullable<DatosPago["frecuencia"]>;
const FRECUENCIAS: readonly Frecuencia[] = ["daily", "weekly", "monthly", "yearly"];

/** «Borrar», al final del detalle: pide un segundo toque; hecho, el detalle se cierra. */
function BorrarPago({ id, onBorrado }: { id: string; onBorrado: (mensaje: string) => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const borrar = async () => {
    setOcupado(true);
    setError(null);
    try {
      await borrarPlanificacion("pagos", id);
      onBorrado(tf.borrado);
    } catch (err) {
      setError(textoDeFallo(err, {}));
      setOcupado(false);
    }
  };
  return (
    <>
      <div className="pl-acciones">
        <BotonBorrar texto={tf.borrar} seguro={tf.borrarSeguro} ocupado={ocupado} onBorrar={() => void borrar()} />
      </div>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </>
  );
}

interface BorradorPago {
  nombre: string;
  monto: string;
  divisa: string;
  tipo: "expense" | "income";
  cuenta: string;
  subcategoria: string;
  nota: string;
  recurrente: boolean;
  frecuencia: Frecuencia;
  cada: number;
  fecha: string;
  hasta: string;
  activo: boolean;
}

function borradorDePago(p: PagoEditable | null, divisa: string, hoy: string): BorradorPago {
  if (!p) return { nombre: "", monto: "", divisa, tipo: "expense", cuenta: "", subcategoria: "", nota: "", recurrente: true, frecuencia: "monthly", cada: 1, fecha: hoy, hasta: "", activo: true };
  return {
    nombre: p.nombre,
    monto: String(p.monto),
    divisa: p.divisa,
    tipo: p.tipo,
    cuenta: p.cuenta ?? "",
    subcategoria: p.subcategoria ?? "",
    nota: p.nota,
    recurrente: p.recurrente,
    frecuencia: FRECUENCIAS.includes(p.frecuencia as Frecuencia) ? (p.frecuencia as Frecuencia) : "monthly",
    cada: p.cada,
    fecha: p.fecha ?? hoy,
    hasta: p.hasta ?? "",
    activo: p.activo,
  };
}

/** Del formulario a lo que se manda: al crear, todo; al editar, solo lo que cambió. */
export function datosDePago(b: BorradorPago, antes: BorradorPago | null): DatosPago | "monto" | "cuenta" | "fecha" | "hasta" {
  const monto = numeroDe(b.monto);
  if (monto === null || monto <= 0) return "monto";
  if (!b.cuenta) return "cuenta";
  if (!b.fecha) return "fecha";
  if (b.recurrente && b.hasta && b.hasta < b.fecha) return "hasta";
  const todo: DatosPago = {
    nombre: b.nombre.trim(),
    monto,
    divisa: b.divisa,
    tipo: b.tipo,
    cuenta: b.cuenta,
    subcategoria: b.subcategoria || null,
    nota: b.nota.trim(),
    recurrente: b.recurrente,
    frecuencia: b.frecuencia,
    cada: b.cada,
    fecha: b.fecha,
    hasta: b.recurrente && b.hasta ? b.hasta : null,
    activo: b.activo,
  };
  if (!antes) return todo;
  const out: DatosPago = {};
  if (todo.nombre !== antes.nombre) out.nombre = todo.nombre;
  if (monto !== numeroDe(antes.monto)) out.monto = monto;
  if (b.divisa !== antes.divisa) out.divisa = b.divisa;
  if (b.tipo !== antes.tipo) out.tipo = b.tipo;
  if (b.cuenta !== antes.cuenta) out.cuenta = b.cuenta;
  if (b.subcategoria !== antes.subcategoria) out.subcategoria = b.subcategoria || null;
  if (todo.nota !== antes.nota.trim()) out.nota = todo.nota;
  if (b.recurrente !== antes.recurrente) out.recurrente = b.recurrente;
  if (b.frecuencia !== antes.frecuencia) out.frecuencia = b.frecuencia;
  if (b.cada !== antes.cada) out.cada = b.cada;
  if (b.fecha !== antes.fecha) out.fecha = b.fecha;
  if ((b.recurrente ? b.hasta : "") !== (antes.recurrente ? antes.hasta : "")) out.hasta = todo.hasta ?? null;
  if (b.activo !== antes.activo) out.activo = b.activo;
  return out;
}

const hoyLocal = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
};

/**
 * La hoja para crear (`id` null) o editar un pago planificado. Referencias de Mobbin: el formulario lateral de Expensify
 * (monto con su moneda arriba, fecha y cuenta debajo) y el «Se repite cada…» de Contra.
 */
export function HojaFormPago({ id, divisa, onCerrar, onGuardado }: { id: string | null; divisa: string; onCerrar: () => void; onGuardado: (id: string, mensaje: string) => void }) {
  const [estado, setEstado] = useState<"cargando" | "error" | "listo">(id ? "cargando" : "listo");
  const [b, setB] = useState<BorradorPago>(() => borradorDePago(null, divisa, hoyLocal()));
  const [antes, setAntes] = useState<BorradorPago | null>(null);
  const [bloqueado, setBloqueado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const nombreRef = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const { soloGastos } = usePreferencias();
  const uid = useId();

  useEffect(() => {
    if (!id) return;
    let vivo = true;
    leerEditable<{ pago: PagoEditable | null }>("pago", id).then(
      (r) => {
        if (!vivo) return;
        if (!r.pago) return setEstado("error");
        const x = borradorDePago(r.pago, divisa, hoyLocal());
        setB(x);
        setAntes(x);
        setBloqueado(r.pago.bloqueado);
        setEstado("listo");
      },
      () => vivo && setEstado("error"),
    );
    return () => {
      vivo = false;
    };
  }, [id, divisa]);

  const poner = <K extends keyof BorradorPago>(k: K, v: BorradorPago[K]) => setB((x) => ({ ...x, [k]: v }));
  const o = opciones && opciones !== "error" ? opciones : null;
  const cuentas = (o?.cuentas ?? []).filter((c) => !c.archivada || c.id === b.cuenta);
  const grupos = (o?.categorias ?? []).filter((c) => c.es_ingreso === (b.tipo === "income"));
  const unidades: Record<Frecuencia, string> = { daily: tf.dias, weekly: tf.semanas, monthly: tf.meses, yearly: tf.anios };

  const enviar = async () => {
    if (ocupado || estado !== "listo" || bloqueado) return;
    if (!b.nombre.trim()) {
      setError(tcf.errores.nombre);
      nombreRef.current?.focus();
      return;
    }
    const datos = datosDePago(b, antes);
    if (typeof datos === "string") return setError(tf.errores[datos]);
    setOcupado(true);
    setError(null);
    try {
      const r = await guardarPago(id, datos);
      onGuardado(r.id, r.creada ? tf.creado : tcf.guardada);
    } catch (err) {
      setError(textoDeFallo(err, { nombre: tcf.errores.nombre, monto: tf.errores.monto, cuenta: tf.errores.cuenta, fecha: tf.errores.fecha, hasta: tf.errores.hasta, divisa: tcf.errores.divisa }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={nombreRef}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{id ? tf.tituloEditar : tf.tituloNuevo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {estado === "cargando" ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "60%" }} />
        </div>
      ) : estado === "error" ? (
        <p className="empty" role="status">
          {tp.noEncontrado}
        </p>
      ) : (
        <div className="fm-form">
          {bloqueado ? <p className="note-y">{tf.bloqueado}</p> : null}
          <fieldset className="fm-form" disabled={bloqueado} style={{ border: 0, padding: 0, margin: 0, minWidth: 0 }}>
            <Campos>
              {/* Con «Solo gastos» no se elige: uno nuevo es un gasto y uno que ya existe conserva su tipo. */}
              {soloGastos ? null : (
                <Segmentos
                  etiqueta={tf.tipo}
                  valor={b.tipo}
                  onChange={(v) => setB((x) => ({ ...x, tipo: v, subcategoria: "" }))}
                  opciones={[
                    { v: "expense", texto: tf.gasto },
                    { v: "income", texto: tf.ingreso },
                  ]}
                />
              )}
              <Campo etiqueta={tcf.nombre} htmlFor={`${uid}-n`}>
                <input id={`${uid}-n`} ref={nombreRef} value={b.nombre} maxLength={120} placeholder={tf.nombreEj} autoComplete="off" onChange={(e) => poner("nombre", e.target.value)} />
              </Campo>
              <Campo etiqueta={tf.monto} htmlFor={`${uid}-a`}>
                <input id={`${uid}-a`} inputMode="decimal" value={b.monto} placeholder="0.00" autoComplete="off" onChange={(e) => poner("monto", e.target.value)} />
              </Campo>
              <Campo etiqueta={tcf.moneda} htmlFor={`${uid}-m`}>
                <select id={`${uid}-m`} value={b.divisa} onChange={(e) => poner("divisa", e.target.value)}>
                  {MONEDAS.includes(b.divisa) ? null : <option value={b.divisa}>{b.divisa}</option>}
                  {MONEDAS.map((x) => (
                    <option key={x} value={x}>
                      {x}
                    </option>
                  ))}
                </select>
              </Campo>
              <Campo etiqueta={tp.cuenta} htmlFor={`${uid}-c`}>
                <select
                  id={`${uid}-c`}
                  value={b.cuenta}
                  onChange={(e) => {
                    const c = cuentas.find((x) => x.id === e.target.value);
                    setB((x) => ({ ...x, cuenta: e.target.value, divisa: !id && c?.divisa ? c.divisa : x.divisa }));
                  }}
                >
                  <option value="">{opciones === null ? t.cargando : "—"}</option>
                  {cuentas.map((c) => (
                    <option key={c.id} value={c.id}>
                      {named(c.nombre)}
                    </option>
                  ))}
                </select>
              </Campo>
              <Campo etiqueta={tf.subcategoria} htmlFor={`${uid}-s`}>
                <select id={`${uid}-s`} value={b.subcategoria} onChange={(e) => poner("subcategoria", e.target.value)}>
                  <option value="">{tf.sinSubcategoria}</option>
                  {grupos.map((g) => (
                    <optgroup key={g.id} label={named(g.nombre)}>
                      {g.subcategorias
                        .filter((x) => !x.oculta || x.id === b.subcategoria)
                        .map((x) => (
                          <option key={x.id} value={x.id}>
                            {named(x.nombre)}
                          </option>
                        ))}
                    </optgroup>
                  ))}
                </select>
              </Campo>
            </Campos>
            <Campos>
              <Interruptor etiqueta={tf.repite} nota={tf.unaVezNota} valor={b.recurrente} onChange={(v) => poner("recurrente", v)} />
              {b.recurrente ? (
                <Campo etiqueta={tf.cada} htmlFor={`${uid}-cada`}>
                  <span className="fm-cada">
                    <input id={`${uid}-cada`} type="number" min={1} max={99} value={b.cada} onChange={(e) => poner("cada", Math.max(1, Math.min(99, Math.round(Number(e.target.value) || 1))))} />
                    <select aria-label={tp.frecuencia} value={b.frecuencia} onChange={(e) => poner("frecuencia", e.target.value as Frecuencia)}>
                      {FRECUENCIAS.map((f) => (
                        <option key={f} value={f}>
                          {unidades[f]}
                        </option>
                      ))}
                    </select>
                  </span>
                </Campo>
              ) : null}
              <Campo etiqueta={b.recurrente ? tf.primeraFecha : tf.fecha} htmlFor={`${uid}-f`}>
                <input id={`${uid}-f`} type="date" value={b.fecha} onChange={(e) => poner("fecha", e.target.value)} />
              </Campo>
              {b.recurrente ? (
                <Campo etiqueta={tf.hasta} htmlFor={`${uid}-h`}>
                  <input id={`${uid}-h`} type="date" value={b.hasta} min={b.fecha || undefined} aria-describedby={`${uid}-hn`} onChange={(e) => poner("hasta", e.target.value)} />
                </Campo>
              ) : null}
            </Campos>
            {b.recurrente && !b.hasta ? (
              <p className="fm-nota" id={`${uid}-hn`}>
                {tf.sinFin}
              </p>
            ) : null}
            <Campos>
              <Campo etiqueta={tp.nota} htmlFor={`${uid}-no`}>
                <input id={`${uid}-no`} value={b.nota} maxLength={500} autoComplete="off" onChange={(e) => poner("nota", e.target.value)} />
              </Campo>
              <Interruptor etiqueta={tf.activo} nota={tf.activoNota} valor={b.activo} onChange={(v) => poner("activo", v)} />
            </Campos>
          </fieldset>
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            <button className="btn-s" type="button" onClick={onCerrar}>
              {tcf.cancelar}
            </button>
            <button className="btn-p" type="submit" disabled={ocupado || bloqueado} aria-busy={ocupado}>
              {ocupado ? tcf.guardando : id ? tcf.guardar : tf.nuevo}
            </button>
          </div>
        </div>
      )}
    </Hoja>
  );
}

