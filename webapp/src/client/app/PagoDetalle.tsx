/**
 * El detalle de un pago planificado (lote 8 de la auditoría del 16-dic-2026), en una hoja encima de Pagos: monto, cuenta,
 * categoría, frecuencia, próxima fecha, las 3 siguientes, el historial con el registro que pagó cada fecha, las fechas
 * saltadas, el aviso, la nota y los registros enlazados de los últimos 4 meses. Las reglas, en `worker/lecturas/pagos.ts`.
 *
 * Se abre en `/pagos/<id>`: Atrás la cierra. En lectura: marcar, saltar o pausar sigue en el iPhone.
 */
import { useCallback, useEffect, useState } from "react";
import { X } from "lucide-react";
import { locale, texts } from "../i18n";
import { tPagos as tp } from "../i18n/areas/pagos";
import type { DetalleDePago, FechaDelDetalle } from "../../worker/lecturas/pagos";
import { getJson } from "./api";
import { money, named } from "./format";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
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
        {h.pagado_con ? <span className="amt-s">{money(h.pagado_con.importe, h.pagado_con.divisa)}</span> : null}
        <span className={`pest e-${h.estado}`}>{textoEstado({ estado: h.estado, movimiento: d.movimiento })}</span>
      </span>
    </div>
  );
}

export function PagoDetalle({ id, onClose }: { id: string; onClose: () => void }) {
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
  const cerrar = (
    <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
      <X aria-hidden={true} focusable={false} />
    </button>
  );
  const ingreso = d?.movimiento === "ingreso";

  return (
    <Hoja className="det-sheet pdet" etiqueta={d ? named(d.nombre) : tp.historial} onClose={onClose}>
      <div className="det-h">
        <h2>{d ? named(d.nombre) : "\u00a0"}</h2>
        {cerrar}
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
      {d ? (
        <>
          <div className="det-top">
            <Monto importe={ingreso ? d.importe : -d.importe} divisa={d.divisa} signo={ingreso} className={`amt det-amt${ingreso ? " in" : ""}`} />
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
                    <span className="pdet-v amt-s">{money(d.importe, d.divisa)}</span>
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
                    <span className="pdet-v amt-s">{money(r.importe, r.divisa)}</span>
                  </div>
                ))}
              </div>
            )}
          </section>
          {data?.incompleto ? <p className="note-y">{t.est.incompleto}</p> : null}
          <p className="fade small">{tp.nota4}</p>
        </>
      ) : null}
    </Hoja>
  );
}
