/**
 * «Nueva cuenta» paso a paso (CTA-32), como `AsistenteCuentaView` de la app: el tipo, la moneda, el nombre, cuánto tiene y, en una tarjeta,
 * cuándo cierra, cuándo se paga y cuándo avisar. Al final, un resumen donde cada respuesta se cambia con un toque. «Usar formulario» se
 * lleva lo respondido. Es el mismo armazón que «Nuevo presupuesto» (`presupuestos/Asistente.tsx`).
 */
import { useId, useState, type ReactNode } from "react";
import { ChevronLeft, ChevronRight, X } from "lucide-react";
import { texts } from "../../i18n";
import { tCuentas } from "../../i18n/areas/cuentas";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { tTarjetas } from "../../i18n/areas/tarjetas";
import { nombreDivisa } from "../alta";
import { guardarCuenta } from "../api";
import { textoDelAviso, textoDelCiclo, type Borrador } from "../cuentaBorrador";
import { money, todayKey } from "../format";
import { Campo, Campos, textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { limiteAlGuardar, LimiteDelPlan, useLimite } from "../PlanGratis/LimiteDelPlan";
import { LIMITE_CUENTAS } from "../planGratis";
import { usePreferencias } from "../preferencias";
import { alFormulario, avisosDe, avisoSugerido, datosDe, estaUsado, nombreDe, pasosDe, respuestasIniciales, saldoDe, TARJETA, TIPOS_DEL_ASISTENTE, type Paso, type Respuestas } from "./pasosDeCuenta";
import { sugerirSecundaria } from "./monedas";
import { OpcionesDeMoneda } from "./SelectorMoneda";
import { TrasGuardar, type Guardada } from "./TrasGuardar";
import "../presupuestos.css";

const t = texts();
const f = tCuentas.form;
const tp = tTarjetas.pasos;
/** Los botones del armazón, los de «Nuevo presupuesto». */
const ta = tPres.asistente;
const DIAS = Array.from({ length: 28 }, (_, i) => i + 1);

function Opcion({ grupo, elegida, titulo, nota, onElegir }: { grupo: string; elegida: boolean; titulo: string; nota?: string | null; onElegir: () => void }) {
  return (
    <label className="fm-campo pre-op">
      <input type="radio" name={grupo} checked={elegida} onChange={onElegir} />
      <span>
        <b>{titulo}</b>
        {nota ? <small>{nota}</small> : null}
      </span>
    </label>
  );
}

const textoDiasAntes = (d: number) => (d === 0 ? f.mismoDia : f.diasAntes(d));

export function AsistenteDeCuenta({ divisa, usados, onCerrar, onFormulario, onGuardado }: {
  divisa: string;
  /** Los nombres de tus cuentas. */
  usados: readonly string[];
  onCerrar: () => void;
  onFormulario: (inicial: Partial<Borrador>) => void;
  onGuardado: (id: string, mensaje: string) => void;
}) {
  const uid = useId();
  const { soloGastos, divisa: principal, divisasSecundarias } = usePreferencias();
  const [inicial] = useState(() => respuestasIniciales(divisa));
  const [r, setR] = useState<Respuestas>(inicial);
  const [paso, setPaso] = useState<Paso>("tipo");
  /** Se cambia una respuesta desde el resumen: al continuar, se vuelve a él. */
  const [corrige, setCorrige] = useState(false);
  const [saliendo, setSaliendo] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [frenada, setFrenada] = useState(false);
  const [tras, setTras] = useState<{ g: Guardada; mensaje: string } | null>(null);
  const alCrear = useLimite("cuentas", true);
  const limite = frenada ? LIMITE_CUENTAS : alCrear;
  const poner = (c: Partial<Respuestas>) => {
    setR((x) => ({ ...x, ...c }));
    setError(null);
  };

  const esTarjeta = r.tipo === TARJETA;
  const nombre = nombreDe(r, usados);
  const pasos = pasosDe(r, soloGastos);
  const i = pasos.indexOf(paso);
  const tocado = JSON.stringify(r) !== JSON.stringify(inicial);
  const cerrar = () => (tocado && !saliendo ? setSaliendo(true) : onCerrar());
  const ir = (a: Paso) => {
    setError(null);
    setPaso(a);
  };
  const atras = () => {
    if (corrige) {
      setCorrige(false);
      return ir("resumen");
    }
    ir(pasos[i - 1]!);
  };
  const falta = (p: Paso): string | null => {
    if (p === "nombre" && !nombre.trim()) return f.errores.nombre;
    if (p === "nombre" && estaUsado(nombre, usados)) return f.errores.nombre_repetido;
    if (p === "saldo" && saldoDe(r) === null) return f.saldoMalo;
    return null;
  };
  const crear = async () => {
    setOcupado(true);
    setError(null);
    try {
      const g = await guardarCuenta(null, datosDe(r, usados, soloGastos));
      const mensaje = g.saldo === "no_guardado" ? f.creadaSinSaldo : f.creada;
      const secundaria = sugerirSecundaria(r.divisa, principal, divisasSecundarias);
      if (esTarjeta || secundaria) setTras({ g: { id: g.id, nombre: nombre.trim(), divisa: r.divisa, linea: esTarjeta, secundaria }, mensaje });
      else onGuardado(g.id, mensaje);
    } catch (err) {
      if (limiteAlGuardar(err)) setFrenada(true);
      setError(textoDeFallo(err, { nombre: f.errores.nombre, nombre_repetido: f.errores.nombre_repetido, saldo: f.saldoMalo }));
      setOcupado(false);
    }
  };
  const seguir = () => {
    const que = falta(paso);
    if (que) return setError(que);
    if (paso === "resumen") {
      const pendiente = pasos.find((p) => falta(p));
      if (!pendiente) return void crear();
      setCorrige(true);
      setPaso(pendiente);
      return setError(falta(pendiente));
    }
    const siguiente = pasos[i + 1]!;
    // Al saber cuándo se paga, falta decir si avisar.
    if (paso === "pago" && r.pago !== null && r.aviso === null) poner({ aviso: avisoSugerido(r.corte) });
    if (corrige && siguiente !== "aviso") {
      setCorrige(false);
      return ir("resumen");
    }
    ir(siguiente);
  };
  const cambiar = (p: Paso) => {
    setCorrige(true);
    ir(p);
  };

  if (tras) return <TrasGuardar g={tras.g} onListo={() => onGuardado(tras.g.id, tras.mensaje)} />;

  const textos: Record<Paso, { titulo: string; detalle?: string }> = {
    tipo: { titulo: tp.tipo, detalle: tp.tipoNota },
    moneda: { titulo: esTarjeta ? tp.monedaTarjeta : tp.moneda, detalle: soloGastos ? tp.monedaNotaSoloGastos : esTarjeta ? tp.monedaNotaTarjeta : tp.monedaNota },
    nombre: { titulo: tp.nombre, detalle: tp.nombreNota },
    saldo: { titulo: esTarjeta ? tp.saldoTarjeta : tp.saldo, detalle: esTarjeta ? tp.saldoNotaTarjeta : tp.saldoNota },
    corte: { titulo: tp.corte, detalle: tp.corteNota },
    pago: { titulo: tp.pago, detalle: tp.pagoNota },
    aviso: { titulo: tp.aviso, detalle: r.corte === null ? tp.avisoNotaSinCorte : tp.avisoNota },
    resumen: { titulo: tp.resumen, detalle: tp.resumenNota },
  };

  const dia = (cual: "corte" | "pago") => (
    <Campos>
      <Campo etiqueta={cual === "corte" ? f.corte : f.pago} htmlFor={`${uid}-${cual}`}>
        <select id={`${uid}-${cual}`} value={r[cual] ?? ""} onChange={(e) => poner({ [cual]: e.target.value === "" ? null : Number(e.target.value) })}>
          <option value="">{tp.noLoSe}</option>
          {DIAS.map((d) => (
            <option key={d} value={d}>
              {d}
            </option>
          ))}
        </select>
      </Campo>
    </Campos>
  );

  let cuerpo: ReactNode;
  if (paso === "tipo") {
    cuerpo = (
      <Campos>
        {TIPOS_DEL_ASISTENTE.map((x) => (
          <Opcion key={x.valor} grupo={`${uid}-t`} elegida={r.tipo === x.valor} titulo={x.nombre} nota={x.nota} onElegir={() => poner({ tipo: x.valor })} />
        ))}
      </Campos>
    );
  } else if (paso === "moneda") {
    cuerpo = (
      <Campos>
        <Campo etiqueta={f.moneda} htmlFor={`${uid}-m`}>
          <select id={`${uid}-m`} value={r.divisa} onChange={(e) => poner({ divisa: e.target.value })}>
            <OpcionesDeMoneda elegida={r.divisa} principal={divisa} />
          </select>
        </Campo>
      </Campos>
    );
  } else if (paso === "nombre") {
    cuerpo = (
      <Campos>
        <Campo etiqueta={f.nombre} htmlFor={`${uid}-n`}>
          <input id={`${uid}-n`} value={nombre} maxLength={120} autoComplete="off" placeholder={f.nombreEj} onChange={(e) => poner({ nombre: e.target.value })} />
        </Campo>
      </Campos>
    );
  } else if (paso === "saldo") {
    cuerpo = (
      <Campos>
        <Campo etiqueta={`${esTarjeta ? tp.rDebes : tp.rSaldo} · ${r.divisa}`} htmlFor={`${uid}-s`}>
          <input id={`${uid}-s`} inputMode="decimal" value={r.saldo} placeholder="0" autoComplete="off" aria-invalid={saldoDe(r) === null} onChange={(e) => poner({ saldo: e.target.value })} />
        </Campo>
      </Campos>
    );
  } else if (paso === "corte") {
    cuerpo = dia("corte");
  } else if (paso === "pago") {
    cuerpo = (
      <>
        {dia("pago")}
        {r.pago !== null && r.corte !== null ? <p className="fm-nota">{textoDelCiclo(r.corte, r.pago)}</p> : null}
      </>
    );
  } else if (paso === "aviso") {
    cuerpo = (
      <>
        <Campos>
          {avisosDe(r.corte).map((d) => (
            <Opcion key={d} grupo={`${uid}-a`} elegida={r.aviso === d} titulo={textoDiasAntes(d)} onElegir={() => poner({ aviso: d })} />
          ))}
          <Opcion grupo={`${uid}-a`} elegida={r.aviso === null} titulo={tp.sinAviso} onElegir={() => poner({ aviso: null })} />
        </Campos>
        {r.aviso !== null && r.corte !== null ? <p className="fm-nota">{textoDelAviso(r.corte, r.pago!, r.aviso, todayKey())}</p> : null}
      </>
    );
  } else {
    const saldo = saldoDe(r) ?? 0;
    const elDia = (d: number | null) => (d === null ? tp.noLoSe : conTexto(tp.dia, d));
    const filas: { p: Paso; k: string; v: ReactNode }[] = [
      { p: "tipo", k: tp.rTipo, v: TIPOS_DEL_ASISTENTE.find((x) => x.valor === r.tipo)!.nombre },
      { p: "moneda", k: tp.rMoneda, v: `${nombreDivisa(r.divisa)} · ${r.divisa}` },
      { p: "nombre", k: tp.rNombre, v: nombre },
      ...(soloGastos ? [] : [{ p: "saldo" as const, k: esTarjeta ? tp.rDebes : tp.rSaldo, v: money(esTarjeta ? 0 - saldo : saldo, r.divisa) }]),
      ...(esTarjeta ? [{ p: "corte" as const, k: tp.rCorte, v: elDia(r.corte) }, { p: "pago" as const, k: tp.rPago, v: elDia(r.pago) }] : []),
      ...(esTarjeta && r.pago !== null ? [{ p: "aviso" as const, k: tp.rAviso, v: r.aviso === null ? tp.sinAviso : textoDiasAntes(r.corte === null ? 0 : r.aviso) }] : []),
    ];
    cuerpo = (
      <div className="fm-campos">
        {filas.map((x) => (
          <button key={x.p} type="button" className="fm-campo pre-as-r" title={ta.cambiar} onClick={() => cambiar(x.p)}>
            <span>{x.k}</span>
            <b>{x.v}</b>
            <ChevronRight aria-hidden={true} focusable={false} />
          </button>
        ))}
      </div>
    );
  }

  const libre = limite === "cabe" && !saliendo;
  return (
    <Hoja className="det-sheet fm-hoja pre-as" etiquetadaPor={`${uid}-t`} onClose={cerrar} onSubmit={libre ? seguir : undefined}>
      <div className="det-h">
        <span className="pre-as-n">{libre ? conTexto(ta.paso, i + 1, pasos.length) : f.tituloNueva}</span>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      {limite !== "cabe" ? (
        <>
          <h2 id={`${uid}-t`} className="solo-lectores">
            {f.tituloNueva}
          </h2>
          {typeof limite === "number" ? (
            <LimiteDelPlan que="cuentas" hay={limite} onCerrar={onCerrar} />
          ) : (
            <div aria-busy="true">
              <div className="skel" />
              <div className="skel" style={{ width: "60%" }} />
            </div>
          )}
        </>
      ) : saliendo ? (
        <div className="fm-form">
          <h2 id={`${uid}-t`}>{tp.descartar}</h2>
          <p className="pre-as-d">{ta.pierdes}</p>
          <div className="fm-acciones">
            <button className="btn-s danger" type="button" onClick={onCerrar}>
              {ta.descartar}
            </button>
            <button className="btn-p" type="button" onClick={() => setSaliendo(false)}>
              {ta.seguir}
            </button>
          </div>
        </div>
      ) : (
        <div className="fm-form">
          <progress className="pre-as-b" value={i + 1} max={pasos.length} aria-hidden="true" />
          <div aria-live="polite">
            <h2 id={`${uid}-t`}>{textos[paso].titulo}</h2>
            {textos[paso].detalle ? <p className="pre-as-d">{textos[paso].detalle}</p> : null}
          </div>
          {cuerpo}
          {error ? (
            <p className="fm-error" role="alert">
              {error}
            </p>
          ) : null}
          <div className="fm-acciones">
            {i > 0 ? (
              <button className="btn-s fm-izq" type="button" onClick={atras} disabled={ocupado}>
                <ChevronLeft aria-hidden={true} focusable={false} />
                {ta.atras}
              </button>
            ) : null}
            <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
              {paso === "resumen" ? (ocupado ? f.guardando : f.crear) : ta.continuar}
            </button>
          </div>
          <button className="pre-as-f" type="button" onClick={() => onFormulario(alFormulario(r, usados, i > pasos.indexOf("nombre")))} disabled={ocupado}>
            {ta.formulario}
          </button>
        </div>
      )}
    </Hoja>
  );
}
