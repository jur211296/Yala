/**
 * Crear el plan del Flujo de caja (EST-59, `CashFlowSetupView` del iPhone): lo que tienes hoy, tus ingresos y gastos de los últimos
 * seis meses ya elegidos, y cuánto te queda al mes. Lo que se repite sale a la vista; lo que cambia de un mes a otro, plegado.
 *
 * La propuesta la arma el servidor (`worker/lecturas/flujoPlan.ts`), que la vuelve a armar al guardar: de aquí solo viaja lo elegido.
 */
import { useCallback, useEffect, useId, useState } from "react";
import { ChevronDown, CircleHelp, Plus } from "lucide-react";
import { conTexto, tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import { tReportes as tr } from "../../i18n/areas/reportes";
import type { LineaPropuesta, Propuesta } from "../../../worker/lecturas/flujoPlanTipos";
import type { Metodo } from "../../../worker/lecturas/flujoCalculo";
import { getJson, postJson } from "../api";
import { CifraPrincipal } from "../Cifra";
import { Campo, Campos } from "../formulario";
import { Hoja } from "../Hoja";
import { Vacio } from "../mascota/Vacio";
import { Monto } from "../Monto";
import { capaDe, nav, usePaso } from "../navegacion";
import { Cabeza, Fallo, useEnvio } from "../Ventas";
import { NoCargo, ultimoPedido } from "../Shell";
import { Metodos } from "./Metodos";
import { Disco } from "./piezas";
import { agruparPropuesta, editable, eleccionInicial, montoDe, montoEscrito, resumenDelPlan, type Eleccion, type GrupoPropuesto } from "./plan";
import "./plan.css";

const c = tp.crear;
const suma = (v: readonly number[]) => v.reduce((a, b) => a + b, 0);

/** Cómo se calcula una línea de la propuesta, antes de que exista. */
function HojaDeMetodo({ l, e, divisa, onListo, onCerrar }: { l: LineaPropuesta; e: Eleccion; divisa: string; onListo: (e: Eleccion) => void; onCerrar: () => void }) {
  const uid = useId();
  const [metodo, setMetodo] = useState<Metodo>(e.metodo);
  const [texto, setTexto] = useState(editable(montoDe(l, e)));
  const fijo = montoEscrito(texto);
  const orden: Metodo[] = ["scheduled", "average6m", "average3m", "lastMonth"];
  const formas = [...orden.filter((m) => l.opciones[m] !== undefined).map((m) => ({ metodo: m, monto: l.opciones[m]! })), { metodo: "manual" as const, monto: null }];
  const guardar = () => {
    if (metodo === "manual" && fijo === null) return;
    onListo({ si: e.si, metodo, monto: metodo === "manual" ? fijo : null });
  };
  return (
    <Hoja className="fm-hoja" etiquetadaPor={uid} onClose={onCerrar} onSubmit={guardar}>
      <Cabeza id={uid} titulo={tp.calculo.titulo} onCerrar={onCerrar} />
      <div className="fm-form">
        <div className="det-top">
          <b>{l.nombre}</b>
          <Monto importe={metodo === "manual" ? (fijo ?? 0) : (l.opciones[metodo] ?? 0)} divisa={divisa} className="amt det-amt" />
        </div>
        {metodo === "manual" ? (
          <Campos>
            <Campo etiqueta={tp.calculo.campo} htmlFor={`${uid}-m`}>
              <input id={`${uid}-m`} inputMode="decimal" autoComplete="off" value={texto} aria-invalid={fijo === null} onChange={(x) => setTexto(x.target.value)} />
            </Campo>
          </Campos>
        ) : null}
        <Fallo texto={metodo === "manual" && fijo === null && texto ? tp.calculo.invalido : null} />
        <Metodos formas={formas} valor={metodo} divisa={divisa} onElegir={setMetodo} />
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {tp.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={metodo === "manual" && fijo === null}>
            {tp.calculo.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

function Grupo({ g, eleccion, divisa, onMarcar, onEditar }: { g: GrupoPropuesto; eleccion: (l: LineaPropuesta) => Eleccion; divisa: string; onMarcar: (l: LineaPropuesta, si: boolean) => void; onEditar: (l: LineaPropuesta) => void }) {
  const [abierto, setAbierto] = useState(true);
  const id = useId();
  const elegidas = g.lineas.filter((l) => eleccion(l).si);
  return (
    <li className="flu-cat">
      <button type="button" className="flu-fila" aria-expanded={abierto} aria-controls={id} onClick={() => setAbierto(!abierto)}>
        <Disco de={g.categoria ?? { icono: null, color: null }} />
        <span className="flu-tx">
          <b>{g.categoria?.nombre || tr.sinCategoria}</b>
          <small>{conTexto(c.elegidas, elegidas.length, g.lineas.length)}</small>
        </span>
        <Monto importe={suma(elegidas.map((l) => montoDe(l, eleccion(l))))} divisa={divisa} className="amt-s" />
        <ChevronDown className="flu-ch" size={16} aria-hidden={true} focusable={false} />
      </button>
      {abierto ? (
        <ul id={id}>
          {g.lineas.map((l) => {
            const e = eleccion(l);
            return (
              <li key={l.clave} className="flu-pro">
                <label>
                  <input type="checkbox" checked={e.si} onChange={(x) => onMarcar(l, x.target.checked)} />
                  <span className="flu-tx">
                    <b>{l.nombre || tr.sinCategoria}</b>
                    <small>{e.metodo !== l.metodo ? tl.metodos[e.metodo] : l.clave.startsWith("p:") ? c.dePago : conTexto(c.fuente, l.meses)}</small>
                  </span>
                </label>
                <span>
                  {l.aproximado && e.metodo === "scheduled" ? "≈ " : ""}
                  <Monto importe={montoDe(l, e)} divisa={divisa} className="amt-s" />
                </span>
                <button type="button" className="fil-limpiar" aria-label={`${tp.calculo.cambiar}: ${l.nombre}`} onClick={() => onEditar(l)}>
                  {tp.calculo.cambiar}
                </button>
              </li>
            );
          })}
        </ul>
      ) : null}
    </li>
  );
}

export function CrearPlan({ refresco, onCreado }: { refresco: number; onCreado: () => void }) {
  const uid = useId();
  const [data, setData] = useState<Propuesta | null>(null);
  const [error, setError] = useState(false);
  const [pedir] = useState(ultimoPedido);
  const [cambios, setCambios] = useState<ReadonlyMap<string, Eleccion>>(new Map());
  const [recibe, setRecibe] = useState("");
  const [noSe, setNoSe] = useState(false);
  const [verCambian, setVerCambian] = useState(false);
  const envio = useEnvio({});
  const editando = capaDe(usePaso(), "flujo-metodo");
  const load = useCallback(() => {
    setError(false);
    return pedir(getJson<Propuesta>("/api/flujo-de-caja/propuesta"), setData, () => setError(true));
  }, [pedir]);
  useEffect(() => load(), [refresco, load]);

  if (!data) {
    return error ? (
      <NoCargo onRetry={load} />
    ) : (
      <div className="cd" aria-busy="true">
        <div className="skel" style={{ width: "40%" }} />
        <div className="skel" />
        <div className="skel" />
      </div>
    );
  }
  const { lineas, divisa } = data;
  const eleccion = (l: LineaPropuesta) => cambios.get(l.clave) ?? eleccionInicial(l);
  const poner = (l: LineaPropuesta, e: Eleccion) => setCambios((v) => new Map(v).set(l.clave, e));
  const elegidas = lineas.filter((l) => eleccion(l).si);
  const deLado = (ingreso: boolean) => suma(elegidas.filter((l) => l.ingreso === ingreso).map((l) => montoDe(l, eleccion(l))));
  const ingresos = lineas.filter((l) => l.ingreso);
  const gastos = agruparPropuesta(lineas.filter((l) => !l.ingreso));
  const cambian = gastos.filter((g) => !g.se_repite);
  const deCambian = cambian.flatMap((g) => g.lineas);
  // La primera semana el sueldo aún no está en los registros: se pregunta en vez de decir que falta dinero.
  const pregunta = lineas.length > 0 && ingresos.length === 0;
  const escrito = pregunta ? montoEscrito(recibe) || null : null;
  const espera = pregunta && escrito === null && !noSe;
  const final = resumenDelPlan(deLado(true), deLado(false), pregunta, escrito);
  const lineaEditada = editando && lineas.find((l) => l.clave === editando.id);
  const grupos = (gs: readonly GrupoPropuesto[]) => (
    <ul className="flu-rp">
      {gs.map((g) => (
        <Grupo key={g.id} g={g} eleccion={eleccion} divisa={divisa} onMarcar={(l, si) => poner(l, { ...eleccion(l), si })} onEditar={(l) => nav().abrir({ tipo: "flujo-metodo", id: l.clave })} />
      ))}
    </ul>
  );
  const crear = () =>
    void envio.enviar(async () => {
      await postJson("/api/flujo-de-caja/crear", {
        lineas: elegidas.map((l) => {
          const e = eleccion(l);
          return { clave: l.clave, metodo: e.metodo, ...(e.metodo === "manual" ? { monto: e.monto } : {}) };
        }),
        ...(escrito === null ? {} : { ingreso: escrito, nombre_ingreso: c.recibesLinea }),
      });
      onCreado();
    });

  return (
    <div className="flu-crear">
      <CifraPrincipal rotulo={c.tienesHoy} debajo={<p className="flu-sub">{data.cuentas === 0 ? c.pie.ninguna : data.cuentas === 1 ? c.pie.una : conTexto(c.pie.varias, data.cuentas)}</p>}>
        <Monto importe={data.saldo_hoy ?? 0} divisa={divisa} tam="hero" className="amt-s" />
      </CifraPrincipal>
      <p className="flu-aviso">
        <CircleHelp size={16} aria-hidden={true} focusable={false} />
        <span>
          <b>{c.aviso}</b> {c.avisoTexto}
        </span>
      </p>
      {lineas.length === 0 ? (
        <section className="cd">
          <Vacio estado="ayuda" titulo={c.vacio} texto={c.vacioTexto} />
        </section>
      ) : (
        <>
          {elegidas.length < lineas.length ? (
            <button type="button" className="fil-limpiar flu-todas" onClick={() => setCambios(new Map(lineas.map((l) => [l.clave, { ...eleccion(l), si: true }])))}>
              {c.todas}
            </button>
          ) : null}
          {ingresos.length ? (
            <section className="cd flu-cd">
              <header>
                <h2>{c.entra}</h2>
              </header>
              {grupos(agruparPropuesta(ingresos))}
            </section>
          ) : null}
          {pregunta ? (
            <section className="cd flu-cd">
              <header>
                <h2>{c.recibes}</h2>
              </header>
              <p className="flu-sub" id={`${uid}-rt`}>
                {c.recibesTexto}
              </p>
              <div className="flu-recibe">
                <span aria-hidden="true">{divisa}</span>
                <input inputMode="decimal" autoComplete="off" value={recibe} placeholder="0" aria-label={c.recibes} aria-describedby={`${uid}-rt`} aria-invalid={recibe !== "" && montoEscrito(recibe) === null} onChange={(x) => setRecibe(x.target.value)} />
                {escrito === null && !noSe ? (
                  <button type="button" className="fil-limpiar" onClick={() => setNoSe(true)}>
                    {c.noSe}
                  </button>
                ) : null}
              </div>
            </section>
          ) : null}
          {gastos.length ? (
            <section className="cd flu-cd">
              <header>
                <h2>{c.sale}</h2>
              </header>
              {grupos(gastos.filter((g) => g.se_repite))}
              {cambian.length ? (
                <div className="flu-cambian">
                  <button type="button" aria-expanded={verCambian} onClick={() => setVerCambian(!verCambian)}>
                    <span className="flu-tx">
                      <b>{conTexto(c.cambian, deCambian.length)}</b>
                      <small>{conTexto(c.cambianTexto, deCambian.slice(0, 3).map((l) => l.nombre).join(", "))}</small>
                    </span>
                    <span className="flu-ver">{verCambian ? c.ocultar : c.ver}</span>
                  </button>
                  {verCambian ? grupos(cambian) : null}
                </div>
              ) : null}
            </section>
          ) : null}
          {espera ? null : (
            <section className="cd flu-cd flu-final" aria-live="polite">
              {final.como === "sin_ingreso" ? null : (
                <p>
                  <span>{c.ingresos}</span>
                  <Monto importe={deLado(true) + (escrito ?? 0)} divisa={divisa} className="amt-s" />
                </p>
              )}
              <p>
                <span>{c.gastos}</span>
                <Monto importe={deLado(false)} divisa={divisa} className="amt-s" />
              </p>
              <p className="tot">
                {final.como === "sin_ingreso" ? (
                  <span>{c.faltaIngreso}</span>
                ) : (
                  <>
                    <span>{final.como === "queda" ? c.queda : c.falta}</span>
                    <Monto importe={final.importe} divisa={divisa} className="amt-s" />
                  </>
                )}
              </p>
              <p className="flu-sub">{tp.calculo.moviles}</p>
              <Fallo texto={envio.error} />
              <button className="btn-p" type="button" disabled={elegidas.length === 0 || envio.ocupado} aria-busy={envio.ocupado} onClick={crear}>
                <Plus aria-hidden={true} focusable={false} />
                {c.crear}
              </button>
            </section>
          )}
        </>
      )}
      {lineaEditada ? (
        <HojaDeMetodo
          key={editando.clave}
          l={lineaEditada}
          e={eleccion(lineaEditada)}
          divisa={divisa}
          onCerrar={() => nav().cerrar()}
          onListo={(e) => {
            poner(lineaEditada, e);
            nav().cerrar();
          }}
        />
      ) : null}
    </div>
  );
}

