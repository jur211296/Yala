/**
 * Los préstamos del banco (YAL-856): la hoja para anotar uno o editarlo, «Terminar el préstamo», «Eliminar préstamo» y lo que se
 * hace con la cuota que toca. Como el iPhone (`PrestamoBancoEditorView`, `PrestamoPantallaView`); las cuentas, las del servidor
 * (`worker/lecturas/cuotasCalculo.ts`).
 */
import { useEffect, useId, useRef, useState, type ReactNode } from "react";
import {
  centimos, conDiaDePago, MAX_CUOTAS, pagadasAGuardar, pagadasPorFecha, plan, fechaDeCuota, tcea, TEA_MAX_PRESTAMO, type Prestamo,
} from "../../worker/lecturas/cuotasCalculo";
import type { DetalleDePago } from "../../worker/lecturas/pagos";
import { localeNumeros, texts } from "../i18n";
import { tCuotas as tq, tCuotasEdicion as te, tPrestar as tr, tVender as tv } from "../i18n/areas/cuotas";
import { tFechas as tx } from "../i18n/areas/pagos-fechas";
import { borrarPrestamo, getJson, guardarPago, guardarPrestamo, saltarFecha, teaDeTexto, terminarPrestamo, type DatosPrestamo } from "./api";
import { mes, nota } from "./cuotasPiezas";
import { Campo, Campos, Interruptor, useOpciones } from "./formulario";
import { moneyCompleto, named } from "./format";
import { Hoja } from "./Hoja";
import { importeValido } from "./importe";
import { MontoCompleto } from "./Monto";
import { AccionesDeArriba, diaYMes, HojaPagado, type Hecho } from "./PagoFechas";
import { ultimoPedido } from "./Shell";
import { Cabeza, Fallo, useEnvio } from "./Ventas";

const t = texts();

const tasa = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 2 }).format(v);

// ─── Lo que se va escribiendo (`PrestamoBorrador`) ─────────────────────────────────────────────────────────────

export interface BorradorPrestamo {
  nombre: string;
  monto: string;
  sinIntereses: boolean;
  /** La TEA en %, tal cual se escribe. */
  tea: string;
  cuotas: string;
  dia: number;
  primera: string;
  pagadas: number;
  /** La persona tocó «Ya llevo pagadas»: deja de seguir a la fecha. */
  pagadasTocadas: boolean;
  cuotaBanco: string;
  cuenta: string;
  subcategoria: string;
  desembolso: boolean;
  fechaDesembolso: string;
}

/** Uno nuevo: 24 cuotas y la primera dentro de un mes. Uno guardado: lo suyo; lo pagado sale de su próxima fecha. */
export function borradorDePrestamo(p: Prestamo | null, hoy: string, subcategoria: string | null = null): BorradorPrestamo {
  const primera = p?.primera ?? fechaDeCuota(2, hoy);
  return {
    nombre: p?.nombre ?? "",
    monto: p ? p.monto.toFixed(2) : "",
    sinIntereses: p ? p.tea === 0 : false,
    tea: p && p.tea > 0 ? String(Math.round(p.tea * 1e6) / 1e4) : "",
    cuotas: String(p?.cuotas ?? 24),
    dia: p?.dia_de_pago ?? Number(primera.slice(8)),
    primera,
    pagadas: p ? Math.min(p.cuotas - 1, p.pagadas) : 0,
    pagadasTocadas: p !== null,
    cuotaBanco: p && p.otros_cargos !== 0 ? p.cuota.toFixed(2) : "",
    cuenta: p?.cuenta_id ?? "",
    subcategoria: p ? (p.subcategoria ?? "") : (subcategoria ?? ""),
    desembolso: false,
    fechaDesembolso: hoy,
  };
}

const numCuotas = (b: Pick<BorradorPrestamo, "cuotas">) => {
  const n = Number(b.cuotas);
  return Number.isInteger(n) && n >= 1 && n <= MAX_CUOTAS ? n : null;
};
const proponer = (b: BorradorPrestamo, hoy: string): BorradorPrestamo => {
  const n = numCuotas(b);
  if (!n) return b;
  return { ...b, pagadas: b.pagadasTocadas ? Math.min(b.pagadas, n - 1) : b.primera ? pagadasPorFecha(b.primera, n, hoy) : 0 };
};

/** Otro día de pago: la primera cuota se queda en su mes y pasa a ese día. */
export const conDia = (b: BorradorPrestamo, dia: number, hoy: string) => proponer({ ...b, dia, primera: b.primera ? conDiaDePago(dia, b.primera) : b.primera }, hoy);
/** Otra primera cuota: su día es el de pago, salvo que sea el mismo recortado a un mes corto. */
export const conPrimera = (b: BorradorPrestamo, primera: string, hoy: string) =>
  proponer({ ...b, primera, dia: !primera || conDiaDePago(b.dia, primera) === primera ? b.dia : Number(primera.slice(8)) }, hoy);
export const conCuotas = (b: BorradorPrestamo, cuotas: string, hoy: string) => proponer({ ...b, cuotas }, hoy);

/** Lo escrito, en números; `null` lo que falta o no vale. */
export function cuentasDe(b: BorradorPrestamo) {
  const monto = importeValido(b.monto);
  const escrita = b.sinIntereses ? 0 : teaDeTexto(b.tea);
  const tea = b.sinIntereses ? 0 : escrita && escrita <= TEA_MAX_PRESTAMO ? escrita : null;
  const cuotas = numCuotas(b);
  const p = monto && tea !== null && cuotas ? plan(monto, tea, cuotas) : null;
  const banco = b.cuotaBanco.trim() ? importeValido(b.cuotaBanco) : null;
  return { monto, tea, cuotas, calculada: p?.cuota ?? null, interes: p?.interes ?? null, banco, bancoMal: b.cuotaBanco.trim() !== "" && !banco };
}

/** Del formulario a lo que se manda, o por qué no se puede. */
export function datosDelPrestamo(b: BorradorPrestamo, p: Prestamo | null, hoy: string): DatosPrestamo | "faltan" | "tea" | "cuotas" {
  const c = cuentasDe(b);
  if (!c.cuotas) return "cuotas";
  if (!b.nombre.trim() || !c.monto || !b.cuenta || !b.primera || c.bancoMal) return "faltan";
  if (c.tea === null) return "tea";
  if (!c.calculada) return "faltan";
  return {
    nombre: b.nombre.trim(),
    monto: c.monto,
    tea: c.tea,
    cuotas: c.cuotas,
    dia: b.dia,
    primera: b.primera,
    pagadas: pagadasAGuardar(b.pagadas, b.primera, c.cuotas, hoy),
    cuota: c.banco && centimos(c.banco) !== centimos(c.calculada) ? c.banco : null,
    cuenta: b.cuenta,
    subcategoria: b.subcategoria || null,
    ...(p ? { visto: p.guardada } : b.desembolso ? { desembolso: { fecha: b.fechaDesembolso, nota: tr.desembolsoRegistro(b.nombre.trim()) } } : {}),
  };
}

// ─── El formulario ─────────────────────────────────────────────────────────────────────────────────────────────

/** «Tu cuota cada mes», con el interés total, cuándo terminas y, si la cuota es la del banco, la TCEA. */
function ResumenVivo({ b, divisa, hoy }: { b: BorradorPrestamo; divisa: string; hoy: string }) {
  const c = cuentasDe(b);
  const cuota = c.banco ?? c.calculada;
  const suTcea = c.monto && c.cuotas && c.banco && c.banco !== c.calculada ? tcea(c.monto, c.banco, c.cuotas) : null;
  const pagadas = c.cuotas && b.primera ? pagadasAGuardar(b.pagadas, b.primera, c.cuotas, hoy) : 0;
  return (
    <section className="cuo-resumen" aria-live="polite">
      <span className="fade">{tr.cadaMes}</span>
      {c.calculada && cuota && c.cuotas ? (
        <>
          <MontoCompleto importe={cuota} divisa={divisa} className="amt det-amt" />
          <span className="fade small amt-s">
            {nota(`${tr.interesTotal}: ${moneyCompleto(c.interes ?? 0, divisa)}`, suTcea !== null ? tr.tcea(tasa(suTcea)) : null, pagadas > 0 ? tq.pagadasDe(pagadas, c.cuotas) : null)}
          </span>
          {b.primera ? <span className="fade small">{tr.termina(mes(fechaDeCuota(c.cuotas, b.primera)))}</span> : null}
        </>
      ) : (
        <span className="fade small">{tr.vacio}</span>
      )}
    </section>
  );
}

export function HojaFormPrestamo({ p, hoy, subcategoria, selector, onCerrar, onGuardado }: {
  /** El que se edita, o `null` para uno nuevo. */
  p: Prestamo | null;
  hoy: string;
  /** La que se propone en uno nuevo, si está a la vista. */
  subcategoria?: string | null;
  /** «Compré | Vendí | Préstamo», solo al anotar. */
  selector?: ReactNode;
  onCerrar: () => void;
  onGuardado: (id: string, mensaje: string) => void;
}) {
  const uid = useId();
  const inicial = useRef<HTMLInputElement | null>(null);
  const leidas = useOpciones();
  const opciones = leidas && leidas !== "error" ? leidas : null;
  const [b, setB] = useState(() => borradorDePrestamo(p, hoy, subcategoria));
  const poner = <K extends keyof BorradorPrestamo>(k: K, v: BorradorPrestamo[K]) => setB((x) => ({ ...x, [k]: v }));
  const { error, setError, ocupado, enviar } = useEnvio({ nombre: tr.faltan, monto: tr.faltan, cuota: tr.faltan, cuenta: tr.faltan, tea: te.errorTea, cuotas: tr.errorCuotas });

  const cuentas = (opciones?.cuentas ?? []).filter((c) => c.divisa && (!c.archivada || c.id === p?.cuenta_id));
  const cuenta = cuentas.find((c) => c.id === b.cuenta);
  const divisa = cuenta?.divisa ?? p?.divisa ?? cuentas[0]?.divisa ?? "PEN";
  const grupos = (opciones?.categorias ?? []).filter((x) => !x.es_ingreso && !x.oculta);
  const alaVista = grupos.some((g) => g.subcategorias.some((s) => s.id === b.subcategoria && !s.oculta));
  // La guardada no se pierde aunque esté oculta; la propuesta, si no está a la vista, no se propone.
  const subSuelta = b.subcategoria !== "" && opciones !== null && !alaVista;
  const sub = subSuelta && !p ? "" : b.subcategoria;
  const c = cuentasDe(b);
  const n = c.cuotas ?? 1;
  const primeraPasada = b.primera !== "" && b.primera < hoy;

  const guardar = () => {
    const datos = datosDelPrestamo({ ...b, subcategoria: sub }, p, hoy);
    if (typeof datos === "string") return setError({ faltan: tr.faltan, tea: te.errorTea, cuotas: tr.errorCuotas }[datos]);
    void enviar(async () => onGuardado((await guardarPrestamo(p?.id ?? null, datos)).id, tr.guardado));
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={guardar} inicial={inicial}>
      <Cabeza id={`${uid}-t`} titulo={p ? tr.editar : tr.nuevo} onCerrar={onCerrar} />
      <div className="fm-form">
        {selector}
        <Campos>
          <Campo etiqueta={tr.nombre} htmlFor={`${uid}-q`}>
            <input id={`${uid}-q`} ref={inicial} value={b.nombre} maxLength={120} placeholder={tr.nombreEj} autoComplete="off" onChange={(e) => poner("nombre", e.target.value)} />
          </Campo>
          <Campo etiqueta={`${tr.monto} (${divisa})`} htmlFor={`${uid}-m`}>
            <input id={`${uid}-m`} inputMode="decimal" value={b.monto} placeholder="0.00" autoComplete="off" onChange={(e) => poner("monto", e.target.value)} />
          </Campo>
          <Interruptor etiqueta={tr.sinIntereses} valor={b.sinIntereses} onChange={(v) => poner("sinIntereses", v)} />
          {b.sinIntereses ? null : (
            <Campo etiqueta={tr.tea} htmlFor={`${uid}-i`}>
              <input id={`${uid}-i`} inputMode="decimal" value={b.tea} placeholder="0.0" autoComplete="off" onChange={(e) => poner("tea", e.target.value)} />
            </Campo>
          )}
          <Campo etiqueta={tr.cuotas} htmlFor={`${uid}-n`}>
            <input id={`${uid}-n`} type="number" min={1} max={MAX_CUOTAS} value={b.cuotas} onChange={(e) => setB((x) => conCuotas(x, e.target.value, hoy))} />
          </Campo>
        </Campos>
        <ResumenVivo b={b} divisa={divisa} hoy={hoy} />
        <Campos>
          <Campo etiqueta={tr.dia} htmlFor={`${uid}-d`}>
            <select id={`${uid}-d`} value={b.dia} onChange={(e) => setB((x) => conDia(x, Number(e.target.value), hoy))}>
              {Array.from({ length: 31 }, (_, i) => (
                <option key={i} value={i + 1}>
                  {i + 1}
                </option>
              ))}
            </select>
          </Campo>
          <Campo etiqueta={tr.primera} htmlFor={`${uid}-f`}>
            <input id={`${uid}-f`} type="date" required value={b.primera} onChange={(e) => setB((x) => conPrimera(x, e.target.value, hoy))} />
          </Campo>
          {primeraPasada ? (
            <Campo etiqueta={tr.llevas} htmlFor={`${uid}-l`}>
              <input
                id={`${uid}-l`}
                type="number"
                min={0}
                max={n - 1}
                value={b.pagadas}
                aria-describedby={`${uid}-ln`}
                onChange={(e) => setB((x) => ({ ...x, pagadasTocadas: true, pagadas: Math.max(0, Math.min(n - 1, Math.round(Number(e.target.value) || 0))) }))}
              />
            </Campo>
          ) : null}
        </Campos>
        {primeraPasada ? (
          <p className="fm-nota" id={`${uid}-ln`}>
            {tr.llevasNota}
          </p>
        ) : null}
        <Campos>
          <Campo etiqueta={tr.cuotaBanco} htmlFor={`${uid}-b`}>
            <input id={`${uid}-b`} inputMode="decimal" value={b.cuotaBanco} placeholder={c.calculada?.toFixed(2) ?? "0.00"} autoComplete="off" aria-invalid={c.bancoMal} aria-describedby={`${uid}-bn`} onChange={(e) => poner("cuotaBanco", e.target.value)} />
          </Campo>
        </Campos>
        <p className="fm-nota" id={`${uid}-bn`}>
          {tr.cuotaBancoNota}
        </p>
        <Campos>
          <Campo etiqueta={tr.cuenta} htmlFor={`${uid}-c`}>
            <select id={`${uid}-c`} value={cuenta?.id ?? ""} disabled={cuentas.length === 0} onChange={(e) => poner("cuenta", e.target.value)}>
              {cuenta ? null : <option value="">{leidas === null ? t.cargando : te.elegir}</option>}
              {cuentas.map((x) => (
                <option key={x.id} value={x.id}>
                  {nota(named(x.nombre), x.divisa)}
                </option>
              ))}
            </select>
          </Campo>
          <Campo etiqueta={tv.categoria} htmlFor={`${uid}-s`}>
            <select id={`${uid}-s`} value={sub} onChange={(e) => poner("subcategoria", e.target.value)}>
              <option value="">{tv.sinCategoria}</option>
              {sub !== "" && !alaVista ? <option value={sub}>{leidas === null ? t.cargando : "—"}</option> : null}
              {grupos.map((g) => (
                <optgroup key={g.id} label={named(g.nombre)}>
                  {g.subcategorias
                    .filter((x) => !x.oculta)
                    .map((x) => (
                      <option key={x.id} value={x.id}>
                        {named(x.nombre)}
                      </option>
                    ))}
                </optgroup>
              ))}
            </select>
          </Campo>
          {p ? null : (
            <>
              <Interruptor etiqueta={tr.desembolso} nota={cuenta ? tr.desembolsoNota(named(cuenta.nombre)) : undefined} valor={b.desembolso && cuenta !== undefined} disabled={!cuenta} onChange={(v) => poner("desembolso", v)} />
              {b.desembolso && cuenta ? (
                <Campo etiqueta={tr.desembolsoFecha} htmlFor={`${uid}-df`}>
                  <input id={`${uid}-df`} type="date" required max={hoy} value={b.fechaDesembolso} onChange={(e) => poner("fechaDesembolso", e.target.value)} />
                </Campo>
              ) : null}
            </>
          )}
        </Campos>
        {p ? null : <p className="fm-nota">{tr.creaPago}</p>}
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? te.guardando : tr.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── Terminar y eliminar ───────────────────────────────────────────────────────────────────────────────────────

/** «¿Terminar el préstamo?», con lo que se apunta hoy y el interés que se ahorra. Sin cuenta o sin categoría no hay cómo apuntarlo. */
export function HojaTerminarPrestamo({ p, onCerrar, onEditar, onTerminado }: { p: Prestamo; onCerrar: () => void; onEditar: () => void; onTerminado: (mensaje: string) => void }) {
  const uid = useId();
  const falta = !p.cuenta_id ? tr.sinCuenta : !p.subcategoria ? tr.sinCategoria : null;
  const { error, ocupado, enviar } = useEnvio({ cuenta: tr.sinCuenta, subcategoria: tr.sinCategoria });
  const debes = moneyCompleto(p.debes, p.divisa);
  const terminar = () =>
    void enviar(async () => {
      await terminarPrestamo({ id: p.id, visto: p.guardada, nota: tr.pagoFinal(named(p.nombre)) });
      onTerminado(tr.listo);
    });
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <Cabeza id={`${uid}-t`} titulo={tr.terminarTitulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="det-top">
          <b>{named(p.nombre)}</b>
          <MontoCompleto importe={p.debes} divisa={p.divisa} className="amt det-amt" />
        </div>
        <p className="fm-nota amt-s">{centimos(p.interes_que_falta) > 0 ? tr.terminarMensaje(debes, moneyCompleto(p.interes_que_falta, p.divisa)) : tr.terminarSinInteres(debes)}</p>
        <Fallo texto={error ?? falta} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          {falta ? (
            <button className="btn-p" type="button" onClick={onEditar}>
              {tr.editar}
            </button>
          ) : (
            <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={terminar}>
              {tr.terminarSi}
            </button>
          )}
        </div>
      </div>
    </Hoja>
  );
}

export function HojaBorrarPrestamo({ p, onCerrar, onBorrado }: { p: Prestamo; onCerrar: () => void; onBorrado: (mensaje: string) => void }) {
  const uid = useId();
  const { error, ocupado, enviar } = useEnvio({});
  const borrar = () =>
    void enviar(async () => {
      await borrarPrestamo(p.id);
      onBorrado(tr.eliminado);
    });
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <Cabeza id={`${uid}-t`} titulo={tr.eliminarTitulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="det-top">
          <b>{named(p.nombre)}</b>
          <span className="fade">{tq.pagadasDe(p.pagadas, p.cuotas)}</span>
        </div>
        <p className="fm-nota">{tr.eliminarMensaje}</p>
        <Fallo texto={error} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={borrar}>
            {tr.eliminar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── La cuota que toca ─────────────────────────────────────────────────────────────────────────────────────────

/**
 * «Ya lo pagué», «Saltar» y, en pausa, «Reanudar», las mismas de cualquier pago planificado (`PagoFechas.tsx`). Si no se pueden
 * leer, el préstamo sale igual.
 */
export function AccionesDeCuota({ p, onHecho }: { p: Prestamo; onHecho: (h: Hecho) => void }) {
  const [d, setD] = useState<DetalleDePago | null>(null);
  const [pagando, setPagando] = useState<string | null>(null);
  const { error, ocupado, enviar } = useEnvio({});
  const [pedir] = useState(ultimoPedido);
  // Pagada o saltada una cuota, el préstamo llega con otra próxima.
  const version = `${p.guardada} ${p.proxima?.fecha ?? ""} ${p.estado}`;
  useEffect(() => pedir(getJson<{ pago: DetalleDePago | null }>(`/api/pagos/detalle?${new URLSearchParams({ id: p.id })}`), (r) => setD(r.pago), () => undefined), [pedir, p.id, version]);
  if (!d) return null;
  const saltar = (dia: string) =>
    void enviar(async () => {
      await saltarFecha(p.id, dia, true);
      onHecho({ texto: tx.saltaste(diaYMes(dia)), deshacer: () => saltarFecha(p.id, dia, false) });
    });
  const reanudar = () =>
    void enviar(async () => {
      await guardarPago(p.id, { activo: true });
      onHecho({ texto: tr.guardado });
    });
  return (
    <>
      <AccionesDeArriba d={d} ocupado={ocupado} onPagar={setPagando} onSaltar={saltar} onReanudar={reanudar} />
      <Fallo texto={error} />
      {pagando ? (
        <HojaPagado
          d={d}
          dia={pagando}
          ahora={false}
          onCerrar={() => setPagando(null)}
          onHecho={(h) => {
            setPagando(null);
            onHecho(h);
          }}
        />
      ) : null}
    </>
  );
}
