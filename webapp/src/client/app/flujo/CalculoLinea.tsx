/**
 * «Cálculo del monto» de una línea del plan (EST-60, `FlujoCalculoMontoSheet` del iPhone): con tus registros, con uno o varios pagos
 * planificados más un extra, o un monto fijo, que puede ir en otra moneda y dice qué meses cambia.
 */
import { useEffect, useId, useState } from "react";
import { conTexto, tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import { texts } from "../../i18n";
import type { Alcance, CalculoDeLinea } from "../../../worker/lecturas/flujoPlanTipos";
import type { Metodo } from "../../../worker/lecturas/flujoCalculo";
import { DIVISAS, nombreDivisa } from "../alta";
import { getJson, postJson } from "../api";
import { Campo, Campos, Interruptor } from "../formulario";
import { Hoja } from "../Hoja";
import { Monto, MontoCompleto } from "../Monto";
import { NoCargo, ultimoPedido } from "../Shell";
import { Cabeza, Fallo, useEnvio } from "../Ventas";
import { Metodos, Opcion, type FormaDeCalcular } from "./Metodos";
import { conHuecos, conMayuscula, Dinero, nombreMes, tasaEnTexto } from "./piezas";
import { editable, montoEscrito, sumaDePagos } from "./plan";
import "./plan.css";

const t = texts();
const k = tp.calculo;

/** El buscador sale desde ocho pagos, como en la app. */
const CON_BUSCADOR = 8;

function Pagos({ d, elegidos, onElegir }: { d: CalculoDeLinea; elegidos: readonly string[]; onElegir: (v: string[]) => void }) {
  const [q, setQ] = useState("");
  const lado = d.ingreso ? "ingreso" : "gasto";
  const otra = (p: CalculoDeLinea["pagos"][number]) => (p.linea && p.linea.id !== d.linea ? p.linea.nombre : null);
  if (!d.pagos.length) return <p className="fm-nota">{k.sinPagos[lado]}</p>;
  const visibles = d.pagos.filter((p) => (p.nombre ?? "").toLocaleLowerCase().includes(q.trim().toLocaleLowerCase()));
  const frecuencia = (p: CalculoDeLinea["pagos"][number]) => {
    const u = t.pag.unidades[p.frecuencia];
    return conMayuscula(p.cada > 1 && u ? t.pag.cada(p.cada, u) : (t.pag.frecuencia[p.frecuencia] ?? p.frecuencia));
  };
  return (
    <fieldset className="flu-ops">
      <legend>{k.elige}</legend>
      {d.pagos.length >= CON_BUSCADOR ? <input className="flu-buscar" type="search" value={q} placeholder={k.buscar} aria-label={k.buscar} onChange={(e) => setQ(e.target.value)} /> : null}
      {visibles.map((p) => {
        const on = elegidos.includes(p.id);
        const de = otra(p);
        const estado = !p.activo ? tl.pago.pausado : !p.suma ? conTexto(tl.pago.noCae, nombreMes(d.mes)) : frecuencia(p);
        return (
          <label key={p.id} className="flu-op">
            <input type="checkbox" checked={on} onChange={() => onElegir(on ? elegidos.filter((x) => x !== p.id) : [...elegidos, p.id])} />
            <span>
              <b>{p.nombre || t.grp.sinNombre}</b>
              <small>
                {estado}
                {de ? ` · ${on ? k.seMueve : conTexto(k.enLinea, de)}` : ""}
              </small>
            </span>
            <MontoCompleto importe={p.importe} divisa={p.divisa} className="amt-s" />
          </label>
        );
      })}
      {d.pagos.some((p) => elegidos.includes(p.id) && otra(p))
        ? d.pagos.filter((p) => elegidos.includes(p.id) && otra(p)).map((p) => (
            <p key={p.id} className="fm-nota" role="status">
              {conTexto(k.deja, p.nombre ?? "", otra(p)!)}
            </p>
          ))
        : null}
      <p className="fm-nota">{k.unaSola}</p>
    </fieldset>
  );
}

function Formulario({ d, onListo, onCerrar }: { d: CalculoDeLinea; onListo: () => void; onCerrar: () => void }) {
  const uid = useId();
  const [metodo, setMetodo] = useState<Metodo>(d.metodo);
  const [texto, setTexto] = useState(editable(d.fijo?.importe ?? d.monto));
  const [moneda, setMoneda] = useState(d.fijo?.divisa ?? d.divisa);
  const [alcance, setAlcance] = useState<Alcance>("desde");
  const [elegidos, setElegidos] = useState<string[]>(d.elegidos);
  const [conExtra, setConExtra] = useState(d.extra !== null);
  const [extraTexto, setExtraTexto] = useState(d.extra === null ? "" : editable(d.extra));
  const { error, ocupado, enviar } = useEnvio({ monto: k.invalido, extra: k.invalido, pagos: k.vacio });

  const lado = d.ingreso ? "ingreso" : "gasto";
  const fijo = montoEscrito(texto);
  const extra = conExtra ? montoEscrito(extraTexto) || null : null;
  const dePagos = sumaDePagos(d.pagos, elegidos, extra);
  // «Pagos planificados» sale si la línea ya va por pagos o hay alguno activo de su lado.
  const ofrecePagos = d.metodo === "scheduled" || d.pagos.some((p) => p.activo);
  const formas: FormaDeCalcular[] = [...(ofrecePagos ? [{ metodo: "scheduled" as const, monto: elegidos.length || extra ? dePagos : null }] : []), ...d.opciones, { metodo: "manual", monto: null }];
  const otraMoneda = metodo === "manual" && moneda !== d.divisa;
  const tasa = d.tasas[moneda];
  const vale = metodo === "manual" ? fijo !== null : metodo === "scheduled" ? elegidos.length > 0 || extra !== null : true;
  const resultado = metodo === "manual" ? (fijo ?? 0) : metodo === "scheduled" ? dePagos : (d.opciones.find((o) => o.metodo === metodo)?.monto ?? d.monto);
  const elegir = (m: Metodo) => {
    // Parte del monto que se veía: se ajusta en vez de escribirlo de cero.
    if (m === "manual" && metodo !== "manual" && !d.fijo) setTexto(editable(resultado));
    setMetodo(m);
  };
  const guardar = () => {
    if (!vale) return;
    void enviar(async () => {
      await postJson("/api/flujo-de-caja/linea/calculo", {
        linea: d.linea,
        mes: d.mes.slice(0, 7),
        metodo,
        ...(metodo === "manual" ? { monto: fijo, ...(otraMoneda ? { moneda } : { alcance }) } : {}),
        ...(metodo === "scheduled" ? { pagos: elegidos, extra } : {}),
      });
      onListo();
    });
  };
  const alcances: [Alcance, string][] = [
    ["mes", conTexto(k.soloMes, nombreMes(d.mes))],
    ["desde", conTexto(k.desdeMes, nombreMes(d.mes))],
    ["todos", k.todos],
  ];
  return (
    <form
      className="fm-form"
      onSubmit={(e) => {
        e.preventDefault();
        guardar();
      }}
    >
      <div className="det-top">
        <b>{d.nombre}</b>
        <small className="fade">{k.resultado[lado]}</small>
        <Monto importe={resultado} divisa={otraMoneda ? moneda : d.divisa} className="amt det-amt" />
        {otraMoneda && fijo !== null && tasa ? (
          <small className="fade">
            {conHuecos(tasa.estado === "estimado" ? k.convertidoEstimado : k.convertido, <Dinero importe={fijo * tasa.factor} divisa={d.divisa} aproximado={tasa.aproximada} />, nombreMes(d.mes), tasaEnTexto(tasa.factor, tasa.aproximada))}
          </small>
        ) : null}
      </div>
      {metodo === "manual" ? (
        <>
          <Campos>
            <Campo etiqueta={k.campo} htmlFor={`${uid}-m`}>
              <input id={`${uid}-m`} inputMode="decimal" autoComplete="off" value={texto} aria-invalid={fijo === null} onChange={(e) => setTexto(e.target.value)} />
            </Campo>
            <Campo etiqueta={k.moneda} htmlFor={`${uid}-d`}>
              <select id={`${uid}-d`} value={moneda} onChange={(e) => setMoneda(e.target.value)}>
                {[d.divisa, ...DIVISAS.filter((x) => x !== d.divisa)].map((x) => (
                  <option key={x} value={x}>
                    {x} · {nombreDivisa(x)}
                  </option>
                ))}
              </select>
            </Campo>
          </Campos>
          <Fallo texto={fijo === null && texto ? k.invalido : null} />
          {otraMoneda ? (
            <p className="fm-nota">{k.todosEnMoneda}</p>
          ) : (
            <fieldset className="flu-ops">
              <legend>{k.alcance}</legend>
              {alcances.map(([a, nombre]) => (
                <Opcion key={a} grupo={`${uid}-a`} elegida={a === alcance} titulo={nombre} onElegir={() => setAlcance(a)} />
              ))}
            </fieldset>
          )}
        </>
      ) : null}
      {metodo === "scheduled" ? (
        <>
          <Pagos d={d} elegidos={elegidos} onElegir={setElegidos} />
          <Campos>
            <Interruptor etiqueta={k.conExtra} valor={conExtra} onChange={setConExtra} />
            {conExtra ? (
              <Campo etiqueta={k.extra} htmlFor={`${uid}-e`}>
                <input id={`${uid}-e`} inputMode="decimal" autoComplete="off" value={extraTexto} placeholder="0" aria-invalid={extraTexto !== "" && montoEscrito(extraTexto) === null} onChange={(e) => setExtraTexto(e.target.value)} />
              </Campo>
            ) : null}
          </Campos>
        </>
      ) : null}
      <Metodos formas={formas} valor={metodo} divisa={d.divisa} onElegir={elegir} />
      <p className="fm-nota">{k.moviles}</p>
      <Fallo texto={error} />
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onCerrar}>
          {tp.cancelar}
        </button>
        <button className="btn-p" type="submit" disabled={!vale || ocupado} aria-busy={ocupado}>
          {k.guardar}
        </button>
      </div>
    </form>
  );
}

export function HojaDeCalculo({ linea, mes, onListo, onCerrar }: { linea: string; mes: string; onListo: () => void; onCerrar: () => void }) {
  const uid = useId();
  const [d, setD] = useState<CalculoDeLinea | null>(null);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  useEffect(() => {
    setFallo(false);
    return pedir(getJson<CalculoDeLinea>(`/api/flujo-de-caja/calculo?${new URLSearchParams({ linea: linea.replace(/^l:/, ""), mes: mes.slice(0, 7) })}`), setD, () => setFallo(true));
  }, [linea, mes, intento, pedir]);
  return (
    <Hoja className="fm-hoja" etiquetadaPor={uid} onClose={onCerrar}>
      <Cabeza id={uid} titulo={k.titulo} onCerrar={onCerrar} />
      {d ? (
        <Formulario d={d} onListo={onListo} onCerrar={onCerrar} />
      ) : fallo ? (
        <NoCargo onRetry={() => setIntento((n) => n + 1)} />
      ) : (
        <div aria-busy="true">
          <div className="skel" />
          <div className="skel" style={{ width: "70%" }} />
        </div>
      )}
    </Hoja>
  );
}
