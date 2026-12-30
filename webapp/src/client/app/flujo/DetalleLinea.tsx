/**
 * El detalle de una línea del Flujo de caja (`CashFlowCellDetailSheet` del iPhone): cuánto lleva contra su límite, cómo cierra, de
 * dónde sale el límite, sus pagos, su moneda, sus últimos seis meses y sus registros del mes. Desde aquí se cambia y se elimina.
 */
import { useEffect, useId, useState, type ReactNode } from "react";
import { ArrowLeftRight, CalendarDays, ChevronDown, ChevronLeft, ChevronRight, Pencil, X } from "lucide-react";
import { texts } from "../../i18n";
import { conTexto, tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import { tReportes as tr } from "../../i18n/areas/reportes";
import type { DetalleDeLinea as Datos, PagoDeLinea, TasaDelMes } from "../../../worker/lecturas/flujoLinea";
import { getJson } from "../api";
import { cifraDeEje, dayLabel } from "../format";
import { Hoja } from "../Hoja";
import { Monto, MontoCompleto } from "../Monto";
import { escribirDireccion, nav } from "../navegacion";
import { periodoInicial } from "../preferencias";
import { NoCargo, ultimoPedido } from "../Shell";
import { BarraDeLinea, Diferencia } from "./Lineas";
import { mesesDentro, periodoDelMes, porDias } from "./logica";
import { conHuecos, conMayuscula, diaCorto, diaYMes, Dinero, Disco, listaDeMeses, nombreDelMes, nombreMes, Original, soloMes, tasaEnTexto } from "./piezas";

const t = texts();
type Lado = "gasto" | "ingreso";

/** Registros con los de esta línea en ese mes; o uno solo, con ese filtro detrás. */
function urlDeRegistros(d: Datos, id?: string): string {
  const periodo = periodoDelMes(d.mes, d.hoy);
  return escribirDireccion({ sec: "registros", id, q: { periodo: periodo === periodoInicial().tipo ? undefined : periodo, categoria: d.filtro ?? undefined } }, "panel");
}

/** De dónde sale el límite del mes (`comoSeCalcula`). */
export function comoSeCalcula(d: Datos): { metodo: string; texto: ReactNode } {
  const { metodo, ajuste, desde, usados, aislados } = d.como;
  const c = tl.como;
  const original = d.conversion?.original;
  const nombre = desde ? tl.metodos.manual : metodo === "manual" && original && !ajuste ? conTexto(tl.fijoEn, original.divisa) : tl.metodos[metodo];
  const fuera = aislados.length ? listaDeMeses(aislados) : null;
  const texto = (): ReactNode => {
    if (ajuste) return tl.ajustado;
    if (desde) return conHuecos(c.fijoDesde, nombreDelMes(desde, d.hoy));
    if (d.pagos.length || d.extra !== null) {
      const n = d.pagos.filter((p) => p.estado !== "no_esta").length;
      const s = tl.sumaPagos;
      const extra = d.extra === null ? null : <Dinero importe={d.extra} divisa={d.divisa} />;
      const suma = n === 0 ? conHuecos(s.soloExtra, extra) : n === 1 ? (extra ? conHuecos(s.unoExtra, extra) : s.uno) : extra ? conHuecos(s.variosExtra, n, extra) : conHuecos(s.varios, n);
      return (
        <>
          {suma} {s.seActualiza}
        </>
      );
    }
    if (metodo === "manual" && original) return conHuecos(c.fijoDivisa, <Original de={original} />, d.divisa);
    if (metodo === "custom" && usados?.length) return listaDeMeses(usados);
    if (usados === null) return metodo === "manual" ? c.fijo : null;
    if (metodo === "trend") return fuera ? conHuecos(c.tendenciaSin, fuera) : c.tendencia;
    if (!usados.length) return c.sinDatos;
    if (metodo === "lastMonth") return fuera ? conHuecos(c.ultimoSin, nombreMes(usados[0]!), fuera) : conHuecos(c.ultimo, nombreMes(usados[0]!));
    const meses = metodo === "average3m" ? 3 : metodo === "average12m" ? 12 : 6;
    return fuera ? conHuecos(c.promedioSin, meses, fuera) : conHuecos(c.promedio, meses);
  };
  return { metodo: nombre, texto: texto() };
}

/** Cuánto lleva contra su límite y cómo va, según el mes ya pasó, corre o viene. */
function Avance({ d, lado }: { d: Datos; lado: Lado }) {
  const dinero = (importe: number) => <Dinero importe={importe} divisa={d.divisa} />;
  const programado = d.programado >= 0.005 && d.tipo !== "real" ? (
    <p className="flu-dl-p">
      <CalendarDays size={15} aria-hidden={true} focusable={false} />
      <span>{conHuecos(tl.programado, dinero(d.programado))}</span>
    </p>
  ) : null;
  if (d.tipo === "estimado") return programado;
  const demas = d.real - d.limite;
  const porCambio = d.exceso !== null && d.por_cambio ? (
    <p className="flu-dl-p">
      <ArrowLeftRight size={15} aria-hidden={true} focusable={false} />
      <span>
        {d.por_cambio.justo
          ? conHuecos(tl.porCambio.justo, <Original de={d.por_cambio.pagado} />, dinero(d.exceso))
          : conHuecos(tl.porCambio.dentro, <Original de={d.por_cambio.pagado} />, <Original de={d.conversion!.original} />, dinero(d.exceso))}
      </span>
    </p>
  ) : null;
  const bien = lado === "ingreso" ? demas >= -0.005 : demas <= 0.005;
  const cierre = d.cierre && "meses" in d.cierre ? ({ tipo: "ritmo", ...d.cierre } as const) : null;
  return (
    <>
      <p>
        {d.tipo === "real" ? (
          conHuecos(tl.cerrado[lado], dinero(d.real), dinero(d.limite))
        ) : (
          <>
            {tl.llevas[lado]} <b>{dinero(d.real)}</b> {conHuecos(tl.deLimite, dinero(d.limite))}
          </>
        )}
      </p>
      <BarraDeLinea real={d.real} falta={d.falta + d.programado} plan={d.limite} cierre={d.tipo === "hoy" ? cierre : null} />
      {porCambio ??
        (d.tipo === "real" ? (
          Math.abs(demas) > 0.005 ? <p className={bien ? undefined : "paso"}>{conHuecos(demas > 0 ? tl.masQueLimite : tl.menosQueLimite, dinero(Math.abs(demas)))}</p> : null
        ) : d.exceso !== null ? (
          <p className="paso">{conHuecos(tl.excedida, dinero(d.exceso))}</p>
        ) : demas < -0.005 ? (
          <p className="flu-dl-g">{conHuecos(tl.quedan[lado], dinero(-demas))}</p>
        ) : null)}
      {programado}
    </>
  );
}

/** «Cierras en ~S/ 640» y de dónde sale (`PrediccionGastoTarjeta`). */
function Cierre({ d }: { d: Datos }) {
  const c = d.cierre;
  if (!c) return null;
  const dinero = (importe: number) => <Dinero importe={importe} divisa={d.divisa} />;
  let titulo: ReactNode;
  let resto: ReactNode;
  if ("pagos" in c) [titulo, resto] = [conHuecos(tl.pagosCierran.titulo, dinero(c.pagos)), <p key="d">{tl.pagosCierran.detalle}</p>];
  else if ("desde" in c) [titulo, resto] = [tl.sinHistoria.titulo, <p key="d">{conHuecos(tl.sinHistoria.detalle, diaYMes(c.desde))}</p>];
  else {
    const uno = c.meses === 1 ? "uno" : "varios";
    titulo = c.poca_certeza ? conHuecos(tl.entre, dinero(c.minimo), dinero(c.maximo)) : conHuecos(tl.cierras, dinero(c.cierre));
    const de = tl.deDonde;
    resto = (
      <>
        <p>{c.poca_certeza ? `${tl.pistaMeses[uno]} ${conTexto(tl.poca[uno], c.meses)}` : conHuecos(tl.rango, dinero(c.minimo), dinero(c.maximo), c.meses)}</p>
        <p>
          <Diferencia cierre={c.cierre} plan={d.limite} divisa={d.divisa} />
        </p>
        <p>
          <b>{de.titulo}</b> {conHuecos(de.base, c.dia_desde, c.dia_hasta)}{" "}
          {c.dias_pesados ? <>{conTexto(de.dias, tl.dias[c.dias_pesados.dias[0] - 1]!, tl.dias[c.dias_pesados.dias[1] - 1]!, c.dias_pesados.porcentaje)} </> : null}
          {c.aislados.length === 1 ? <>{conHuecos(de.aislado, dinero(c.aislados[0]!.importe), diaYMes(c.aislados[0]!.dia))} </> : c.aislados.length > 1 ? <>{conTexto(de.aislados, c.aislados.length)} </> : null}
          {conHuecos(de.recta, dinero(c.linea_recta))}
        </p>
      </>
    );
  }
  return (
    <div className="flu-dl-c">
      <h3>{titulo}</h3>
      {resto}
    </div>
  );
}

function frecuencia(p: PagoDeLinea): string {
  if (p.cada > 1 && t.pag.unidades[p.frecuencia]) return conMayuscula(t.pag.cada(p.cada, t.pag.unidades[p.frecuencia]!));
  return conMayuscula(t.pag.frecuencia[p.frecuencia] ?? p.frecuencia);
}

function estadoDelPago(p: PagoDeLinea, d: Datos): string {
  const s = tl.pago;
  if (p.estado === "pausado") return s.pausado;
  if (p.estado === "terminado") return conTexto(s.terminado, nombreDelMes(p.fin!, d.hoy));
  if (p.estado === "no_cae") return conTexto(s.noCae, nombreDelMes(d.mes, d.hoy));
  if (p.estado === "no_esta") return "";
  const cuando = p.proximo ? conTexto(s.proximo, frecuencia(p), diaCorto(p.proximo)) : frecuencia(p);
  return p.variable ? `${cuando} · ${s.variable}` : cuando;
}

function Pagos({ d }: { d: Datos }) {
  return (
    <section>
      <h3>{tl.pagos}</h3>
      <ul className="flu-dl-l">
        {d.pagos.map((p) => (
          <li key={p.id} className={p.estado === "suma" ? undefined : "no"}>
            <span>
              <b>{p.nombre === null ? tl.pago.noEsta : p.nombre || t.grp.sinNombre}</b>
              <small>{estadoDelPago(p, d)}</small>
            </span>
            {p.estado === "no_esta" ? null : (
              <span>
                {p.divisa === d.divisa ? <MontoCompleto importe={p.importe} divisa={p.divisa} className="amt-s" /> : <Original de={p} />}
                {p.estado === "suma" && p.divisa !== d.divisa ? (
                  <small>
                    <Dinero importe={p.convertido} divisa={d.divisa} aproximado={p.aproximado} />
                  </small>
                ) : null}
              </span>
            )}
          </li>
        ))}
        {d.extra !== null ? (
          <li>
            <span>
              <b>{tl.extra}</b>
            </span>
            <MontoCompleto importe={d.extra} divisa={d.divisa} className="amt-s" />
          </li>
        ) : null}
      </ul>
    </section>
  );
}

/** «500.00 USD · promedio de nov. 3.70», que abre lo que vale en cada mes (`FlujoComoSeConvierteSheet`). */
function Conversion({ d }: { d: Datos }) {
  const [abierta, setAbierta] = useState(false);
  const id = useId();
  const s = tl.conversion;
  const c = d.conversion!;
  const tasa = (x: TasaDelMes) => tasaEnTexto(x.factor, x.aproximada);
  const dia = Number(d.hoy.slice(8, 10));
  const estado = (x: TasaDelMes) => (x.estado === "cerrado" ? s.cerrado : x.estado === "estimado" ? s.estimado : dia === 1 ? s.unDia : conTexto(s.dias, dia));
  return (
    <div>
      <button type="button" className="flu-dl-cv" aria-expanded={abierta} aria-controls={id} onClick={() => setAbierta(!abierta)}>
        <ArrowLeftRight size={15} aria-hidden={true} focusable={false} />
        <span>{c.tasa.estado === "estimado" ? conHuecos(s.estimada, <Original de={c.original} />, tasa(c.tasa)) : conHuecos(s.del, <Original de={c.original} />, soloMes(d.mes), tasa(c.tasa))}</span>
        <ChevronDown className="flu-ch" size={16} aria-hidden={true} focusable={false} />
      </button>
      {abierta ? (
        <div id={id} className="flu-dl-c">
          <h3>{s.titulo}</h3>
          <p>{conTexto(s.explica, d.divisa)}</p>
          <ul className="flu-dl-l">
            {c.meses.map((m) => (
              <li key={m.mes}>
                <span>
                  <b>{conMayuscula(nombreDelMes(m.mes, d.hoy))}</b>
                  <small>{estado(m)}</small>
                </span>
                <span>
                  <Dinero importe={m.convertido} divisa={d.divisa} aproximado={m.aproximada} />
                  <small>{tasa(m)}</small>
                </span>
              </li>
            ))}
          </ul>
          <p>{s.pie}</p>
          {c.meses.some((m) => m.aproximada && m.estado !== "estimado") ? <p>{s.aproximado}</p> : null}
          <p>{s.fuente}</p>
        </div>
      ) : null}
    </div>
  );
}

/** Lo real contra el límite en seis meses. Tocar un mes del plan lleva a su detalle. */
function SeisMeses({ d, lado, meses, onMes }: { d: Datos; lado: Lado; meses: readonly string[]; onMes: (mes: string) => void }) {
  const tope = Math.max(0.01, ...d.historia.flatMap((m) => [m.real, m.limite]));
  const alto = (v: number) => `${(Math.max(0, v) / tope) * 100}%`;
  const { dentro, de } = mesesDentro(d.historia, d.hoy, d.ingreso);
  return (
    <section>
      <h3>{tl.seisMeses}</h3>
      <div className="flu-dl-g6" role="group" aria-label={tl.seisMeses}>
        {d.historia.map((m) => (
          <button key={m.mes} type="button" disabled={!meses.includes(m.mes)} aria-pressed={m.mes === d.mes} onClick={() => onMes(m.mes)}>
            <span className="flu-dl-v amt-s" aria-hidden="true">
              {cifraDeEje(m.real)}
            </span>
            <span className="flu-dl-b" aria-hidden="true">
              <i className={m.aislado ? "ais" : undefined} style={{ height: alto(m.real) }} />
              <s style={{ bottom: alto(m.limite) }} />
            </span>
            <span aria-hidden="true">{soloMes(m.mes)}</span>
            <span className="solo-lectores">
              {conHuecos(tl.mesDe, nombreDelMes(m.mes, d.hoy), <Dinero importe={m.real} divisa={d.divisa} />, <Dinero importe={m.limite} divisa={d.divisa} />)}
              {m.aislado ? ` ${tl.aislado}` : ""}
            </span>
          </button>
        ))}
      </div>
      <p className="flu-ley" aria-hidden="true">
        <span>{tl.serieReal[lado]}</span>
        <span className="l">{tl.serieLimite[lado]}</span>
        {d.historia.some((m) => m.aislado) ? <span className="ais">{tl.aislado}</span> : null}
      </p>
      <p className="flu-dl-g">{conTexto(tl.resumen[lado], dentro, de)}</p>
    </section>
  );
}

function RegistrosDelMes({ d }: { d: Datos }) {
  const mes = nombreDelMes(d.mes, d.hoy);
  return (
    <section>
      <div className="flu-dl-h">
        <h3>{conTexto(tl.registros, mes)}</h3>
        {d.filtro ? (
          <button type="button" className="fil-limpiar" onClick={() => nav().ir(urlDeRegistros(d))}>
            {tl.verEnRegistros}
            <ChevronRight size={16} aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </div>
      {d.registros.length === 0 ? <p className="flu-dl-g">{conTexto(tl.sinRegistros, mes)}</p> : null}
      {porDias(d.registros).map(({ dia, registros }) => (
        <div key={dia}>
          <h4>
            {conMayuscula(dayLabel(dia))}
            {registros.every((r) => r.programado) ? ` · ${tl.diaProgramado}` : ""}
          </h4>
          <ul className="flu-dl-l">
            {registros.map((r) => (
              <li key={r.id}>
                <button type="button" onClick={() => nav().ir(urlDeRegistros(d, r.id))}>
                  <span>
                    <b>{r.nombre ?? tr.sinCategoria}</b>
                    <small>{r.cuenta}</small>
                  </span>
                  <MontoCompleto importe={r.importe} divisa={d.divisa} className="amt-s" />
                </button>
              </li>
            ))}
          </ul>
        </div>
      ))}
    </section>
  );
}

function Contenido({ d, meses, onMes, onCambiar, onQuitar }: { d: Datos; meses: readonly string[]; onMes: (mes: string) => void; onCambiar: () => void; onQuitar: () => void }) {
  const lado: Lado = d.ingreso ? "ingreso" : "gasto";
  const como = comoSeCalcula(d);
  return (
    <>
      <section className="flu-dl-a">
        <p className="cap">{conTexto(tl.limite[lado], nombreDelMes(d.mes, d.hoy))}</p>
        <div className="flu-dl-lim">
          <p className="big">
            {d.limite_aproximado ? "≈ " : ""}
            <Monto importe={d.limite} divisa={d.divisa} tam="grande" />
          </p>
          <button type="button" className="btn-s" onClick={onCambiar}>
            <Pencil aria-hidden={true} focusable={false} />
            {tp.calculo.cambiar}
          </button>
        </div>
        <Avance d={d} lado={lado} />
        {d.en_la_categoria !== null && d.categoria ? <p className="flu-dl-g">{conHuecos(tl.enLaCategoria, <Dinero importe={d.en_la_categoria} divisa={d.divisa} />, d.categoria)}</p> : null}
      </section>
      <Cierre d={d} />
      {d.conversion ? <Conversion d={d} /> : null}
      {d.pagos.length > 0 || d.extra !== null ? <Pagos d={d} /> : null}
      <section>
        <h3>{tl.comoSeCalcula}</h3>
        <p>{como.metodo}</p>
        {como.texto ? <p className="flu-dl-g">{como.texto}</p> : null}
      </section>
      <SeisMeses d={d} lado={lado} meses={meses} onMes={onMes} />
      <RegistrosDelMes d={d} />
      <button type="button" className="btn-s danger" onClick={onQuitar}>
        {tp.quitar.boton}
      </button>
    </>
  );
}

export function DetalleLinea({ linea, mes: alAbrir, meses, refresco, onClose }: { linea: string; mes: string; meses: readonly string[]; refresco: number | string; onClose: () => void }) {
  const [mes, setMes] = useState(alAbrir);
  const [d, setD] = useState<Datos | null>(null);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const titulo = useId();
  useEffect(() => {
    setFallo(false);
    return pedir(getJson<Datos>(`/api/flujo-de-caja/linea?${new URLSearchParams({ linea: linea.replace(/^l:/, ""), mes: mes.slice(0, 7) })}`), setD, () => setFallo(true));
  }, [linea, mes, refresco, intento, pedir]);

  const i = meses.indexOf(mes);
  const [antes, despues] = [meses[i - 1], meses[i + 1]];
  // El de otro mes no se enseña como si fuera el de este.
  const suyo = d?.mes === mes ? d : null;
  return (
    <Hoja className="flu-dl" etiquetadaPor={titulo} onClose={onClose}>
      <div className="det-h">
        <h2 id={titulo}>
          {d ? <Disco de={d} /> : null}
          <span>
            {d?.categoria ? <small>{d.categoria}</small> : null}
            {d ? d.nombre || tr.sinCategoria : ""}
          </span>
        </h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="flu-paso">
        <button type="button" className="ib" disabled={!antes} aria-label={tl.mesAnterior} onClick={() => antes && setMes(antes)}>
          <ChevronLeft aria-hidden={true} focusable={false} />
        </button>
        <b aria-live="polite">{conMayuscula(nombreMes(mes, true))}</b>
        <button type="button" className="ib" disabled={!despues} aria-label={tl.mesSiguiente} onClick={() => despues && setMes(despues)}>
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
      </div>
      {fallo && !suyo ? (
        <NoCargo onRetry={() => setIntento((n) => n + 1)} />
      ) : !suyo ? (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "70%" }} />
          <div className="skel" />
        </div>
      ) : (
        <Contenido d={suyo} meses={meses} onMes={setMes} onCambiar={() => nav().abrir({ tipo: "flujo-calculo", id: linea, mes })} onQuitar={() => nav().abrir({ tipo: "flujo-quitar", id: linea })} />
      )}
    </Hoja>
  );
}
