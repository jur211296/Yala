/**
 * Las piezas de YAL-868 en el resultado de conciliar: una tarjeta por compra en cuotas y la hoja para corregir una fila antes de
 * registrarla. Es `ConciliadorCuotasView` y `ConciliadorEditarFilaSheet` de la app: el avance con un tramo por cuota, lo que se cobra este
 * mes, su interés y la elección ahí mismo. Lo elegido vive en `Conciliador.tsx`.
 */
import { useId, useRef, useState, type ReactNode } from "react";
import { CircleAlert, CreditCard, Pencil, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { tConciliador as tz } from "../i18n/areas/conciliador";
import type { Categoria } from "./api";
import { SelectorCategoria } from "./apuntar/SelectorCategoria";
import { corregirCompra, type CompraPropuesta, type Convertible } from "./conciliadorCuotas";
import { mismoMonto, type FilaBanco } from "./conciliadorMotor";
import { money, moneyCompleto, todayKey } from "./format";
import { Hoja } from "./Hoja";

const t = texts();

/** «14 sep»; con el año si no es el de hoy. */
const fechaCorta = (d: string) =>
  new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(d.slice(0, 4) === todayKey().slice(0, 4) ? {} : { year: "numeric" }), timeZone: "UTC" }).format(new Date(`${d}T00:00:00Z`));

/** Un tramo por cuota (una barra seguida si son muchas), «Cuota 3 de 12» y lo que se cobra este mes. */
function Avance({ compra, divisa }: { compra: CompraPropuesta; divisa: string }) {
  return (
    <div className="con-avance">
      <div className={compra.cuotas > 24 ? "con-tramos seguidos" : "con-tramos"} aria-hidden="true">
        {Array.from({ length: compra.cuotas }, (_, i) => (
          <i key={i} className={i < compra.numero ? "si" : undefined} />
        ))}
      </div>
      <p>
        <span>{tz.cuotaDe(compra.numero, compra.cuotas)}</span>
        <small>{tz.esteMes(money(compra.cuotaDelMes, divisa))}</small>
      </p>
    </div>
  );
}

function Eleccion({ rotulo, opciones, onElegir }: { rotulo: string; opciones: { texto: string; elegida: boolean }[]; onElegir: (i: number) => void }) {
  return (
    <div className="seg con-elegir" role="group" aria-label={rotulo}>
      {opciones.map((o, i) => (
        <button key={o.texto} type="button" aria-pressed={o.elegida} onClick={() => onElegir(i)}>
          {o.texto}
        </button>
      ))}
    </div>
  );
}

const Aviso = ({ children }: { children: ReactNode }) => (
  <p className="con-ambar">
    <CircleAlert aria-hidden={true} focusable={false} />
    <span>{children}</span>
  </p>
);

function avisoDeCompra(c: CompraPropuesta, completa: boolean): string | null {
  if (c.aviso?.tipo === "sueltas") return tz.avisoSueltas(c.aviso.cuantas);
  if (c.aviso?.tipo === "antes_del_saldo") return tz.avisoAntes;
  if (c.aviso?.tipo === "parecido") return tz.avisoParecido;
  return completa && c.montoAproximado ? tz.avisoSinTotal : null;
}

/** Una compra que Yala no tiene: entra completa, con sus cuotas, o solo la de este mes. */
export function TarjetaQueFalta({
  fila, compra, nombre, divisa, marcada, completa, onMarcar, onEditar, onCompleta, children,
}: {
  fila: FilaBanco;
  compra: CompraPropuesta;
  nombre: string;
  divisa: string;
  marcada: boolean;
  completa: boolean;
  onMarcar: (si: boolean) => void;
  onEditar: () => void;
  onCompleta: (si: boolean) => void;
  /** Su categoría. */
  children?: ReactNode;
}) {
  const interes = compra.interesDelMes ? tz.conInteres(money(compra.interesDelMes, divisa)) : compra.montoAproximado || compra.tea > 0 ? null : tz.sinInteres;
  const aviso = avisoDeCompra(compra, completa);
  const cuando = !completa ? fechaCorta(fila.dia) : compra.fechaAproximada ? tz.compraHacia(fechaCorta(compra.fecha)) : tz.compraDel(fechaCorta(compra.fecha));
  const monto = completa ? -compra.monto : fila.monto;
  return (
    <li className="con-compra">
      <div className="con-fila">
        <input type="checkbox" checked={marcada} onChange={(e) => onMarcar(e.target.checked)} aria-label={tz.marcar(nombre)} />
        <BotonDeEditar nombre={nombre} detalle={cuando} onEditar={onEditar} />
        <span className="imp-f-m">
          {completa && compra.montoAproximado ? "≈ " : ""}
          {money(monto, divisa)}
        </span>
      </div>
      <div className="con-compra-d">
        <Avance compra={compra} divisa={divisa} />
        {interes ? <small className="con-nota">{interes}</small> : null}
        {aviso ? <Aviso>{aviso}</Aviso> : null}
        <Eleccion
          rotulo={nombre}
          opciones={[
            { texto: tz.compraCompleta, elegida: completa },
            { texto: tz.soloCuota, elegida: !completa },
          ]}
          onElegir={(i) => onCompleta(i === 0)}
        />
      </div>
      {children}
    </li>
  );
}

/** Una compra que ya está como un solo gasto: pasa a cuotas o se queda. Si el banco no dice el total, primero se pregunta. */
export function TarjetaDelGasto({
  par, categoria, divisa, pasa, pregunta, onPasar, onNoEs,
}: {
  par: Convertible;
  categoria: string | null;
  divisa: string;
  pasa: boolean;
  pregunta: boolean;
  onPasar: (si: boolean) => void;
  onNoEs: () => void;
}) {
  const nombre = par.yala.nombre || par.banco.nombre;
  const porque = pasa ? (par.compra.tea > 0 ? tz.mismoConInteres : tz.mismoEnCuotas) : tz.sigueIgual;
  return (
    <li className="con-compra">
      <div className="con-fila">
        <CreditCard className="con-compra-i" aria-hidden={true} focusable={false} />
        <span className="imp-f-t">
          <span>{nombre}</span>
          <small>{[tz.tuGastoDel(fechaCorta(par.yala.dia)), categoria && categoria !== nombre ? categoria : null].filter(Boolean).join(" · ")}</small>
        </span>
        <span className="imp-f-m">{money(par.yala.monto, divisa)}</span>
      </div>
      <div className="con-compra-d">
        <Avance compra={par.compra} divisa={divisa} />
        <div aria-live="polite">{pregunta ? <Aviso>{tz.esLaCompra}</Aviso> : <small className="con-nota">{porque}</small>}</div>
        <Eleccion
          rotulo={nombre}
          opciones={
            pregunta
              ? [
                  { texto: tz.siPasarla, elegida: false },
                  { texto: tz.noEsEsta, elegida: false },
                ]
              : [
                  { texto: tz.pasarla, elegida: pasa },
                  { texto: tz.dejarla, elegida: !pasa },
                ]
          }
          onElegir={(i) => (pregunta && i === 1 ? onNoEs() : onPasar(i === 0))}
        />
      </div>
    </li>
  );
}

/** El nombre de una fila que falta: se toca para corregirla. */
export function BotonDeEditar({ nombre, detalle, onEditar }: { nombre: string; detalle?: string; onEditar: () => void }) {
  return (
    <button className="imp-f-t con-editar" type="button" onClick={onEditar} aria-label={`${tz.editar} · ${nombre}`}>
      <span>
        {nombre}
        <Pencil aria-hidden={true} focusable={false} />
      </span>
      {detalle ? <small>{detalle}</small> : null}
    </button>
  );
}

const enNumero = (texto: string): number => {
  const limpio = texto.trim().replace(/\s/g, "").replace(",", ".");
  return /^\d+(\.\d{0,2})?$/.test(limpio) ? Number(limpio) : NaN;
};

export interface Edicion {
  nombre: string;
  subcategoria: string;
  compra?: CompraPropuesta;
}

/** El nombre y la categoría de una fila antes de registrarla; en una compra completa, también su total y su fecha. */
export function HojaEditarFila({
  fila, nombre, subcategoria, compra, divisa, grupos, cargando, hasta, onGuardar, onClose,
}: {
  fila: FilaBanco;
  nombre: string;
  subcategoria: string;
  /** Solo si se va a registrar completa. */
  compra: CompraPropuesta | undefined;
  divisa: string;
  grupos: readonly Categoria[];
  cargando: boolean;
  /** El último día que puede tener la compra. */
  hasta: string;
  onGuardar: (e: Edicion) => void;
  onClose: () => void;
}) {
  const uid = useId();
  const campo = useRef<HTMLInputElement | null>(null);
  const [escrito, setEscrito] = useState(nombre);
  const [sub, setSub] = useState(subcategoria);
  const [total, setTotal] = useState(compra ? compra.monto.toFixed(2) : "");
  const [fecha, setFecha] = useState(compra?.fecha ?? "");
  const guardar = () => {
    // Vacío o en cero, el total sigue siendo el que estaba; sin tocarlo, también, con todos sus decimales.
    const n = enNumero(total);
    const monto = compra && n > 0 && !mismoMonto(n, compra.monto) ? n : (compra?.monto ?? 0);
    const dia = compra && fecha && fecha <= hasta ? fecha : (compra?.fecha ?? "");
    const cambia = compra && (monto !== compra.monto || dia !== compra.fecha);
    onGuardar({ nombre: escrito.trim() || nombre, subcategoria: sub, ...(compra ? { compra: cambia ? corregirCompra(compra, monto, dia) : compra } : {}) });
  };
  return (
    <Hoja className="exp-sheet imp-sheet con-editor" etiquetadaPor={`${uid}-t`} onClose={onClose} inicial={campo}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{compra ? tz.editarCompra : tz.editar}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <form
        className="con-editor-f"
        onSubmit={(e) => {
          e.preventDefault();
          guardar();
        }}
      >
        <label className="fld">
          <span>{tz.nombre}</span>
          <input ref={campo} value={escrito} maxLength={120} onChange={(e) => setEscrito(e.target.value)} autoComplete="off" />
        </label>
        {compra ? (
          <>
            <label className="fld">
              <span>
                {tz.editarTotal} · {divisa}
              </span>
              <input value={total} inputMode="decimal" onChange={(e) => setTotal(e.target.value)} autoComplete="off" />
            </label>
            <label className="fld">
              <span>{tz.editarFecha}</span>
              <input type="date" value={fecha} max={hasta} onChange={(e) => setFecha(e.target.value)} />
            </label>
          </>
        ) : (
          <p className="con-editor-m">
            <b>{moneyCompleto(fila.monto, divisa, { sign: fila.monto > 0 })}</b>
            <small>
              {fechaCorta(fila.dia)} · {tz.comoElBanco}
            </small>
          </p>
        )}
        <div role="group" aria-label={tz.categoria}>
          <SelectorCategoria grupos={grupos} valor={sub} onCambio={setSub} deshabilitado={cargando} ninguna={tz.eligeCategoria} />
        </div>
        <button className="btn-p" type="submit">
          {tz.aplicar}
        </button>
      </form>
    </Hoja>
  );
}
