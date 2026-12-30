/**
 * «Agregar línea» (EST-60, `CashFlowAddLineSheet` del iPhone): desde tus gastos o ingresos, desde un pago planificado o a mano. Lo que ya
 * tiene línea sale con «En tu plan» y no se puede repetir.
 */
import { useEffect, useId, useState } from "react";
import { CalendarClock, ChevronLeft, ChevronRight, PencilLine, TrendingUp, type LucideIcon } from "lucide-react";
import { texts } from "../../i18n";
import { tLinea as tl } from "../../i18n/areas/flujo-linea";
import { tPlan as tp } from "../../i18n/areas/flujo-plan";
import { tReportes as tr } from "../../i18n/areas/reportes";
import { METODOS_DE_HISTORIA, type CategoriaParaLinea, type MetodoDeHistoria, type OpcionDeLinea, type OpcionesParaLineas, type PagoParaLinea } from "../../../worker/lecturas/flujoPlanTipos";
import { getJson, postJson } from "../api";
import { Campo, Campos, Segmentos } from "../formulario";
import { Hoja } from "../Hoja";
import { Monto } from "../Monto";
import { NoCargo, ultimoPedido } from "../Shell";
import { Cabeza, Fallo, useEnvio } from "../Ventas";
import { Opcion } from "./Metodos";
import { conHuecos, Dinero, Disco } from "./piezas";
import { montoEscrito } from "./plan";
import "./plan.css";

const t = texts();
const a = tp.agregar;
type Paso = "inicio" | "historia" | "pago" | "propia";
type Lado = "gasto" | "ingreso";

function Nombre({ valor, onChange }: { valor: string; onChange: (v: string) => void }) {
  const id = useId();
  return (
    <Campo etiqueta={a.nombre} htmlFor={id}>
      <input id={id} value={valor} maxLength={120} autoComplete="off" placeholder={a.nombrePista} onChange={(e) => onChange(e.target.value)} />
    </Campo>
  );
}

function Guardar({ listo, ocupado, error, onVolver }: { listo: boolean; ocupado: boolean; error: string | null; onVolver: () => void }) {
  return (
    <>
      <Fallo texto={error} />
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onVolver}>
          <ChevronLeft aria-hidden={true} focusable={false} />
          {t.qr.volver}
        </button>
        <button className="btn-p" type="submit" disabled={!listo || ocupado} aria-busy={ocupado}>
          {tp.calculo.guardar}
        </button>
      </div>
    </>
  );
}

interface DeUnPaso {
  d: OpcionesParaLineas;
  lado: Lado;
  onGuardar: (cuerpo: object) => void;
  pie: (listo: boolean) => React.ReactNode;
}

function DesdeHistoria({ d, lado, onGuardar, pie }: DeUnPaso) {
  const grupo = useId();
  const [categoria, setCategoria] = useState<CategoriaParaLinea | null>(null);
  const [sub, setSub] = useState<OpcionDeLinea | null>(null);
  const [nombre, setNombre] = useState("");
  const [metodo, setMetodo] = useState<MetodoDeHistoria>("average6m");
  const lista = d.categorias.filter((c) => c.ingreso === (lado === "ingreso"));
  const elegida = categoria && (categoria.subcategorias.length ? sub : categoria);
  const listo = !!elegida && !elegida.en_plan && nombre.trim() !== "";
  if (!lista.length) return <p className="fm-nota">{a.sinCategorias}</p>;
  const enPlan = <small className="flu-enplan">{a.enTuPlan}</small>;
  return (
    <form
      className="fm-form"
      onSubmit={(e) => {
        e.preventDefault();
        if (listo) onGuardar({ ...(sub ? { subcategoria: sub.id } : { categoria: categoria!.id }), nombre: nombre.trim(), metodo });
      }}
    >
      <fieldset className="flu-ops">
        <legend>{lado === "ingreso" ? a.deIngresos : a.deGastos}</legend>
        {lista.map((c) => {
          const con = c.subcategorias.length > 0;
          const abierta = categoria?.id === c.id;
          return (
            <div key={c.id}>
              <label className={`flu-op${!con && c.en_plan ? " no" : ""}`}>
                <input
                  type="radio"
                  name={grupo}
                  checked={abierta}
                  disabled={!con && c.en_plan}
                  onChange={() => {
                    setCategoria(c);
                    setSub(null);
                    setNombre(con ? "" : (c.nombre ?? ""));
                  }}
                />
                <Disco de={c} chico />
                <span>
                  <b>{c.nombre || tr.sinCategoria}</b>
                  {c.seis_meses > 0 ? <small>{conHuecos(a.enSeisMeses, <Dinero importe={c.seis_meses} divisa={d.divisa} />)}</small> : null}
                </span>
                {!con && c.en_plan ? enPlan : null}
              </label>
              {abierta && con ? (
                <div className="flu-subs" role="radiogroup" aria-label={a.eligeSub}>
                  {c.subcategorias.map((s) => (
                    <label key={s.id} className={`flu-op${s.en_plan ? " no" : ""}`}>
                      <input
                        type="radio"
                        name={`${grupo}-s`}
                        checked={sub?.id === s.id}
                        disabled={s.en_plan}
                        onChange={() => {
                          setSub(s);
                          setNombre(s.nombre ?? "");
                        }}
                      />
                      <Disco de={s} chico />
                      <span>
                        <b>{s.nombre || tr.sinCategoria}</b>
                      </span>
                      {s.en_plan ? enPlan : null}
                    </label>
                  ))}
                </div>
              ) : null}
            </div>
          );
        })}
      </fieldset>
      {elegida ? (
        <>
          <Campos>
            <Nombre valor={nombre} onChange={setNombre} />
          </Campos>
          <fieldset className="flu-ops">
            <legend>{a.con}</legend>
            {METODOS_DE_HISTORIA.map((m) => (
              <Opcion key={m} grupo={`${grupo}-m`} elegida={m === metodo} titulo={tl.metodos[m]} derecha={<Monto importe={elegida.opciones[m]} divisa={d.divisa} className="amt-s" />} onElegir={() => setMetodo(m)} />
            ))}
          </fieldset>
          <p className="flu-limite">
            <span>{a.limite[lado]}</span>
            <Monto importe={elegida.opciones[metodo]} divisa={d.divisa} className="amt-s" />
          </p>
          <p className="fm-nota">{tp.calculo.moviles}</p>
        </>
      ) : categoria ? (
        <p className="fm-nota">{a.eligeSub}</p>
      ) : null}
      {pie(listo)}
    </form>
  );
}

/** Los que se pueden agregar: activos, de este lado y sin línea. */
export const pagosLibres = (d: OpcionesParaLineas, lado: Lado): PagoParaLinea[] => d.pagos.filter((p) => p.activo && !p.linea && p.ingreso === (lado === "ingreso"));

function DesdePago({ d, lado, onGuardar, pie }: DeUnPaso) {
  const grupo = useId();
  const [pago, setPago] = useState<PagoParaLinea | null>(null);
  const [nombre, setNombre] = useState("");
  const libres = pagosLibres(d, lado);
  const listo = pago !== null && nombre.trim() !== "";
  return (
    <form
      className="fm-form"
      onSubmit={(e) => {
        e.preventDefault();
        if (listo) onGuardar({ pago: pago.id, nombre: nombre.trim() });
      }}
    >
      {libres.length ? (
        <fieldset className="flu-ops">
          <legend>{a.dePago}</legend>
          {libres.map((p) => (
            <Opcion
              key={p.id}
              grupo={grupo}
              elegida={pago?.id === p.id}
              titulo={p.nombre || t.grp.sinNombre}
              detalle={t.pag.frecuencia[p.frecuencia]}
              derecha={
                <span>
                  {p.aproximado ? "≈ " : ""}
                  <Monto importe={p.monto} divisa={d.divisa} className="amt-s" />
                </span>
              }
              onElegir={() => {
                setPago(p);
                setNombre(p.nombre ?? "");
              }}
            />
          ))}
        </fieldset>
      ) : (
        <p className="fm-nota">{a.sinPagos}</p>
      )}
      {pago ? (
        <Campos>
          <Nombre valor={nombre} onChange={setNombre} />
        </Campos>
      ) : null}
      {pie(listo)}
    </form>
  );
}

function Propia({ lado, onGuardar, pie }: DeUnPaso) {
  const id = useId();
  const [nombre, setNombre] = useState("");
  const [texto, setTexto] = useState("");
  const monto = montoEscrito(texto);
  const listo = nombre.trim() !== "" && monto !== null;
  return (
    <form
      className="fm-form"
      onSubmit={(e) => {
        e.preventDefault();
        if (listo) onGuardar({ ingreso: lado === "ingreso", nombre: nombre.trim(), monto });
      }}
    >
      <Campos titulo={a.propia}>
        <Nombre valor={nombre} onChange={setNombre} />
        <Campo etiqueta={a.monto} htmlFor={id}>
          <input id={id} inputMode="decimal" autoComplete="off" placeholder="0" value={texto} aria-invalid={texto !== "" && monto === null} onChange={(e) => setTexto(e.target.value)} />
        </Campo>
      </Campos>
      <Fallo texto={texto && monto === null ? tp.calculo.invalido : null} />
      {pie(listo)}
    </form>
  );
}

export function HojaAgregarLinea({ ingreso, onListo, onCerrar }: { ingreso: boolean; onListo: () => void; onCerrar: () => void }) {
  const uid = useId();
  const [lado, setLado] = useState<Lado>(ingreso ? "ingreso" : "gasto");
  const [paso, setPaso] = useState<Paso>("inicio");
  const [d, setD] = useState<OpcionesParaLineas | null>(null);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const { error, setError, ocupado, enviar } = useEnvio({ monto: tp.calculo.invalido });
  useEffect(() => {
    setFallo(false);
    return pedir(getJson<OpcionesParaLineas>("/api/flujo-de-caja/opciones"), setD, () => setFallo(true));
  }, [intento, pedir]);
  const guardar = (cuerpo: object) =>
    void enviar(async () => {
      await postJson("/api/flujo-de-caja/linea/agregar", cuerpo);
      onListo();
    });
  const volver = () => {
    setError(null);
    setPaso("inicio");
  };
  const caminos: [Exclude<Paso, "inicio">, LucideIcon, string, string, number?][] = [
    ["historia", TrendingUp, lado === "ingreso" ? a.deIngresos : a.deGastos, lado === "ingreso" ? a.ejIngresos : a.ejGastos],
    ["pago", CalendarClock, a.dePago, lado === "ingreso" ? a.ejPagoIngreso : a.ejPagoGasto, d ? pagosLibres(d, lado).length : 0],
    ["propia", PencilLine, a.propia, a.ejPropia],
  ];
  const Formulario = paso === "historia" ? DesdeHistoria : paso === "pago" ? DesdePago : Propia;
  return (
    <Hoja className="fm-hoja" etiquetadaPor={uid} onClose={onCerrar}>
      <Cabeza id={uid} titulo={a.titulo} onCerrar={onCerrar} />
      {!d ? (
        fallo ? (
          <NoCargo onRetry={() => setIntento((n) => n + 1)} />
        ) : (
          <div aria-busy="true">
            <div className="skel" />
            <div className="skel" style={{ width: "70%" }} />
          </div>
        )
      ) : paso === "inicio" ? (
        <div className="fm-form">
          <div className="flu-lado">
            <Segmentos etiqueta={a.titulo} opciones={[{ v: "gasto", texto: tl.gastos }, { v: "ingreso", texto: tl.ingresos }]} valor={lado} onChange={setLado} />
          </div>
          <ul className="flu-caminos">
            {caminos.map(([p, Icono, titulo, ejemplo, cuantos]) => (
              <li key={p}>
                <button type="button" onClick={() => setPaso(p)}>
                  <Icono size={20} aria-hidden={true} focusable={false} />
                  <span className="flu-tx">
                    <b>{titulo}</b>
                    <small>{ejemplo}</small>
                  </span>
                  {cuantos ? <span className="flu-pil e">{cuantos}</span> : null}
                  <ChevronRight size={16} aria-hidden={true} focusable={false} />
                </button>
              </li>
            ))}
          </ul>
        </div>
      ) : (
        <Formulario key={paso} d={d} lado={lado} onGuardar={guardar} pie={(listo) => <Guardar listo={listo} ocupado={ocupado} error={error} onVolver={volver} />} />
      )}
    </Hoja>
  );
}
