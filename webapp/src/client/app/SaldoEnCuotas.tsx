/**
 * Una parte del saldo inicial de una tarjeta, en cuotas (PAGO-65): pasarla, cambiarla y devolverla. Las reglas y los textos, los de
 * `SaldoInicialEnCuotasView` (iPhone); lo que se puede y cómo queda, en `worker/lecturas/saldoEnCuotas.ts`, que el Worker repite.
 */
import { useId, useRef, useState, type ReactNode } from "react";
import { X } from "lucide-react";
import { lang, texts } from "../i18n";
import { tCuotas as tq, tCuotasEdicion as te } from "../i18n/areas/cuotas";
import { tCuotasCompras as tc } from "../i18n/areas/cuotas-compras";
import { fechaDeCuota, type Compra } from "../../worker/lecturas/cuotasCalculo";
import type { TarjetaDeCuotas } from "../../worker/lecturas/cuotas";
import { cuotaDe, CUOTAS_QUE_QUEDAN_MAX, disponible, montoDeCuota, problema, proximasCuotas, reparto } from "../../worker/lecturas/saldoEnCuotas";
import { devolverSaldoEnCuotas, guardarSaldoEnCuotas, importeDe } from "./api";
import { Datos, dia } from "./cuotasPiezas";
import { moneyCompleto, named } from "./format";
import { Campo, Campos, textoDeFallo } from "./formulario";
import { Hoja } from "./Hoja";
import { MontoCompleto } from "./Monto";

const t = texts();

function Cabecera({ id, titulo, onCerrar }: { id: string; titulo: string; onCerrar: () => void }) {
  return (
    <div className="det-h">
      <h2 id={id}>{titulo}</h2>
      <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
        <X aria-hidden={true} focusable={false} />
      </button>
    </div>
  );
}

const Error = ({ children }: { children: ReactNode }) => (
  <p className="fm-error" role="alert">
    {children}
  </p>
);

const texto = (v: number) => (v > 0 ? v.toFixed(2) : "");

export function HojaSaldoEnCuotas({ parte, tarjeta, hoy, onCerrar, onGuardado }: {
  /** La que se cambia, o `null` para pasar una nueva. */
  parte: Compra | null;
  tarjeta: TarjetaDeCuotas;
  hoy: string;
  onCerrar: () => void;
  onGuardado: (mensaje: string) => void;
}) {
  const uid = useId();
  const inicial = useRef<HTMLInputElement | null>(null);
  const suya = parte?.monto ?? 0;
  const saldo = tarjeta.saldo ?? { importe: 0, en_cuotas: suya };
  const dias = { corte: tarjeta.corte, pago: tarjeta.pago };
  const fechas = proximasCuotas(dias, hoy);
  // La guardada se ofrece aunque ya pasó: guardar sin tocarla no la mueve.
  const opciones = parte && fechas.length > 0 ? [...new Set([...fechas, parte.primer_pago])].sort() : fechas;
  const [monto, setMonto] = useState(texto(suya));
  const [cuotas, setCuotas] = useState(parte?.cuotas ?? 6);
  const [cuota, setCuota] = useState(texto(cuotaDe(suya, parte?.cuotas ?? 6)));
  const [proxima, setProxima] = useState(parte?.primer_pago ?? fechas[0] ?? hoy);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);

  const dinero = (v: number) => moneyCompleto(v, tarjeta.divisa);
  const puede = disponible(saldo.importe, -suya);
  const importe = importeDe(monto);
  const mal = problema(importe, cuotas, puede);
  const queda = reparto(saldo.importe, -suya, mal === "monto" || mal === "pasa" ? 0 : importe);
  const enCuotas = saldo.en_cuotas - suya + Math.abs(queda.parte);
  const textos = { monto: tc.saldoSinMonto, pasa: tc.saldoPasa(dinero(puede)), cuotas: tc.saldoNumero, proxima: tc.saldoFecha };

  const guardar = async () => {
    if (ocupado) return;
    if (mal) return setError(textos[mal]);
    if (!proxima || (proxima < hoy && proxima !== parte?.primer_pago)) return setError(tc.saldoFecha);
    setOcupado(true);
    setError(null);
    try {
      await guardarSaldoEnCuotas({ monto: importe, cuotas, proxima, ...(parte ? { id: parte.id } : { tarjeta: tarjeta.id }) }, lang());
      onGuardado(te.guardada);
    } catch (err) {
      setError(textoDeFallo(err, textos));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void guardar()} inicial={inicial}>
      <Cabecera id={`${uid}-t`} titulo={parte ? tc.saldoEditar : tc.saldoPasar} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="det-top">
          <b>{named(tarjeta.nombre)}</b>
        </div>
        {parte ? null : <p className="fm-nota amt-s">{tc.saldoIntro(dinero(Math.abs(saldo.importe)))}</p>}
        <Campos titulo={tc.saldoCuanto}>
          <Campo etiqueta={tc.saldoMonto} htmlFor={`${uid}-m`}>
            <input
              id={`${uid}-m`}
              ref={inicial}
              inputMode="decimal"
              value={monto}
              placeholder="0.00"
              autoComplete="off"
              aria-invalid={mal === "pasa"}
              aria-describedby={`${uid}-mn`}
              onChange={(e) => {
                setMonto(e.target.value);
                setCuota(texto(cuotaDe(importeDe(e.target.value), cuotas)));
              }}
            />
          </Campo>
        </Campos>
        <p className={mal === "pasa" ? "fm-error amt-s" : "fm-nota amt-s"} id={`${uid}-mn`} aria-live="polite">
          {mal === "pasa" ? textos.pasa : tc.saldoMontoNota(dinero(puede))}
        </p>
        <Campos>
          <Campo etiqueta={tc.saldoQuedan} htmlFor={`${uid}-n`}>
            <input
              id={`${uid}-n`}
              type="number"
              min={1}
              max={CUOTAS_QUE_QUEDAN_MAX}
              value={cuotas || ""}
              onChange={(e) => {
                const n = Math.max(0, Math.min(CUOTAS_QUE_QUEDAN_MAX, Math.trunc(Number(e.target.value) || 0)));
                setCuotas(n);
                if (n > 0) setCuota(texto(cuotaDe(importe, n)));
              }}
            />
          </Campo>
          <Campo etiqueta={tc.saldoCuota} htmlFor={`${uid}-c`}>
            <input
              id={`${uid}-c`}
              inputMode="decimal"
              value={cuota}
              placeholder="0.00"
              autoComplete="off"
              aria-describedby={`${uid}-cn`}
              onChange={(e) => {
                setCuota(e.target.value);
                setMonto(texto(montoDeCuota(importeDe(e.target.value), cuotas)));
              }}
            />
          </Campo>
          <Campo etiqueta={tc.saldoProxima} htmlFor={`${uid}-p`}>
            {opciones.length > 0 ? (
              <select id={`${uid}-p`} value={proxima} onChange={(e) => setProxima(e.target.value)}>
                {opciones.map((d) => (
                  <option key={d} value={d}>
                    {dia(d)}
                  </option>
                ))}
              </select>
            ) : (
              <input id={`${uid}-p`} type="date" value={proxima} min={parte && parte.primer_pago < hoy ? parte.primer_pago : hoy} onChange={(e) => setProxima(e.target.value)} />
            )}
          </Campo>
        </Campos>
        <div className="cuo-notas" id={`${uid}-cn`}>
          <p className="fm-nota">{tc.saldoCuotaNota}</p>
          {proxima && cuotas > 0 ? <p className="fm-nota">{tc.saldoProximaNota(dia(proxima), dia(fechaDeCuota(cuotas, proxima)))}</p> : null}
          {opciones.length === 0 ? <p className="fm-nota">{tc.saldoSinFechas}</p> : null}
        </div>
        <section className="fm-grupo">
          <h3 className="fm-h">{tc.saldoAsiQueda}</h3>
          <Datos
            filas={[
              [tc.saldoInicial, dinero(-queda.saldoInicial || 0), true],
              [tc.saldoEnCuotas, dinero(enCuotas), true],
              [tc.saldoDebes, <b key="d">{dinero(-queda.saldoInicial + enCuotas)}</b>, true],
            ]}
          />
          <p className="fm-nota">{tc.saldoAsiQuedaNota}</p>
        </section>
        {error ? <Error>{error}</Error> : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? te.guardando : te.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/** «¿Devolver al saldo inicial?»: se quitan las cuotas y lo que debes no cambia. */
export function HojaDevolverSaldo({ parte: c, onCerrar, onDevuelta }: { parte: Compra; onCerrar: () => void; onDevuelta: (mensaje: string) => void }) {
  const uid = useId();
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const devolver = async () => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await devolverSaldoEnCuotas(c.id, lang());
      onDevuelta(tc.saldoDevuelto);
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <Cabecera id={`${uid}-t`} titulo={tc.saldoDevolverTitulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="det-top">
          <b>{c.titulo ?? tq.compra}</b>
          <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
          <span className="fade">{named(c.tarjeta)}</span>
        </div>
        <p className="fm-nota">{tc.saldoDevolverNota}</p>
        {error ? <Error>{error}</Error> : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void devolver()}>
            {tc.saldoDevolver}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
