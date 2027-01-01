/**
 * «Mi parte» de un gasto con devoluciones en su detalle (YAL-931), como `MiParteGastoView` del iPhone: cuánto pagaste, cuánto te
 * devolvieron y cuánto te queda, la lista de lo que te devolvieron y, en una devolución, de qué gasto es y «Quitar de este gasto».
 * Aquí no se añade ninguna devolución: eso se hace desde el ingreso.
 *
 * También la pregunta al eliminar un gasto que las tiene (`DevolucionesAlEliminar`): su dinero sí llegó a la cuenta.
 */
import { useEffect, useState, type ReactNode } from "react";
import { ArrowLeft, ChevronRight, CircleAlert, Trash2, Undo2 } from "lucide-react";
import type { MiParteDelGasto } from "../../../worker/lecturas/uniones";
import { locale, texts } from "../../i18n";
import { tDevolucion } from "../../i18n/areas/devoluciones-e";
import { tMiParte as tm } from "../../i18n/areas/devoluciones-e-detalle";
import { tRegistrosDetalle as td } from "../../i18n/areas/registros-detalle";
import { tVarios as tv } from "../../i18n/areas/registros-varios";
import { editarMovimiento, motivoDeEscritura, verDevoluciones, type ConDevoluciones, type Movimiento } from "../api";
import { moneyCompleto } from "../format";
import "./mi-parte.css";

const t = texts();

/** Una frase con una cifra dentro, en su propia caja para que el ojo la tape. */
export function ConCifra({ texto, cifra }: { texto: (x: string) => string; cifra: string }) {
  const marca = "\u0001";
  const [antes, despues] = texto(marca).split(marca);
  return (
    <>
      {antes}
      <span className="amt-s">{cifra}</span>
      {despues}
    </>
  );
}

const monto = (importe: number, divisa: string | null, aprox = false) => `${aprox ? "≈ " : ""}${moneyCompleto(importe, divisa)}`;

/** «diciembre de 2026». */
function mesDe(dia: string): string {
  return new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(`${dia}T00:00:00Z`));
}

/** «1 ene 2027». */
const diaCorto = (dia: string): string => new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }).format(new Date(`${dia}T00:00:00Z`));

/** Qué parte de la barra es tuya, de 0 a 1. */
export const parteDeLaBarra = (u: Pick<MiParteDelGasto, "total" | "mi_parte">): number => (u.total > 0 ? Math.min(Math.max(u.mi_parte / u.total, 0), 1) : 0);

/** La tarjeta del gasto: lo que pagaste, lo que te devolvieron y lo que te queda. */
export function TarjetaMiParte({ m, u, onVer }: { m: Movimiento; u: MiParteDelGasto; onVer: () => void }) {
  const mia = parteDeLaBarra(u);
  const categoria = m.subcategoria ?? m.categoria;
  return (
    <section className="mip" aria-label={tm.titulo}>
      <p className="mip-t">
        <b>{tm.titulo}</b>
        <span className="amt mip-c">{monto(u.mi_parte, m.divisa, u.mi_parte_aprox)}</span>
      </p>
      {/* Las cifras van escritas al lado: el lector de pantalla no la lee. */}
      <div className="mip-barra" aria-hidden="true">
        {mia > 0 ? <span style={{ flexGrow: mia }} /> : null}
        {mia < 1 ? <span className="mip-dev" style={{ flexGrow: 1 - mia }} /> : null}
      </div>
      <p className="mip-l">
        <span>{m.cuenta ? tm.pagadoCon(m.cuenta) : tm.pagado}</span>
        <span className="amt">{monto(u.total, m.divisa)}</span>
      </p>
      <button className="mip-l mip-ver" type="button" onClick={onVer}>
        <span>
          {tm.devuelto}
          <small>{tm.cuantas(u.devoluciones.length)}</small>
        </span>
        <span className="amt in">{monto(u.devuelto, m.divisa, u.devuelto_aprox)}</span>
        <ChevronRight aria-hidden={true} focusable={false} />
      </button>
      {u.de_mas > 0 ? (
        <p className="mip-demas">
          <CircleAlert aria-hidden={true} focusable={false} />
          <span>
            <ConCifra texto={tm.deMas} cifra={monto(u.de_mas, m.divisa, u.de_mas_aprox)} />
          </span>
        </p>
      ) : null}
      {categoria && m.fecha ? <p className="mip-nota">{tm.cuentaEn(categoria, mesDe(m.fecha))}</p> : null}
    </section>
  );
}

/** «Te devolvieron»: cada devolución del gasto. Ocupa el sitio del detalle, con su camino de vuelta. */
export function ListaDeDevoluciones({ nombre, divisa, u, acciones, onAbrir, onVolver }: { nombre: string; divisa: string | null; u: MiParteDelGasto; acciones?: ReactNode; onAbrir: (id: string) => void; onVolver: () => void }) {
  return (
    <>
      <div className="det-h mip-h">
        <button className="ib" type="button" onClick={onVolver} aria-label={t.qr.volver} autoFocus>
          <ArrowLeft aria-hidden={true} focusable={false} />
        </button>
        <h2>{tm.devuelto}</h2>
        {acciones}
      </div>
      <div className="det-top">
        <span className="amt in det-amt">{monto(u.devuelto, divisa, u.devuelto_aprox)}</span>
        <span className="mip-de">{tm.de(nombre)}</span>
      </div>
      <ul className="mip-lista">
        {u.devoluciones.map((d) => (
          <li key={d.id}>
            <button type="button" onClick={() => onAbrir(d.id)}>
              <span className="circ circ-dev" aria-hidden="true">
                <Undo2 size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
              </span>
              <span className="mip-d">
                <b>{d.nombre ?? tm.tipo}</b>
                <small>
                  {[d.fecha ? diaCorto(d.fecha) : null, d.cuenta].filter(Boolean).join(" • ")}
                  {d.original ? (
                    <>
                      {" • "}
                      <span className="amt-s">{monto(d.original.importe, d.original.divisa)}</span>
                    </>
                  ) : null}
                </small>
              </span>
              <span className="amt in">{monto(d.importe, divisa, d.aprox)}</span>
              <ChevronRight aria-hidden={true} focusable={false} />
            </button>
          </li>
        ))}
      </ul>
      <p className="mip-nota mip-otra">{tm.otra}</p>
    </>
  );
}

/** En el detalle de una devolución: de qué gasto es, qué le hace y «Quitar de este gasto». */
export function TarjetaDelGasto({ m, fecha, onAbrir, onQuitada }: {
  m: Movimiento;
  /** El día del gasto; `null`: aún no llegó. */
  fecha: string | null;
  onAbrir?: (id: string) => void;
  /** Sin ella no se puede quitar: la web solo mira. */
  onQuitada?: () => void;
}) {
  /** `reembolsos`: dónde quedará el ingreso; `null`, sin categoría. */
  const [pregunta, setPregunta] = useState<"no" | "midiendo" | { reembolsos: string | null }>("no");
  const [quitando, setQuitando] = useState(false);
  const [fallo, setFallo] = useState(false);
  const d = m.devolucion!;
  const nombre = d.nombre ?? t.app.tipos.gasto;
  const preguntar = () => {
    setFallo(false);
    setPregunta("midiendo");
    verDevoluciones([m.id]).then(
      (r) => setPregunta({ reembolsos: r.reembolsos }),
      () => {
        setPregunta("no");
        setFallo(true);
      },
    );
  };
  const quitar = () => {
    if (quitando) return;
    setQuitando(true);
    setFallo(false);
    // Lo demás va como está: solo se quita la unión, y la nube la manda a «Reembolsos».
    editarMovimiento(m.id, { tipo: "ingreso", importe: Math.abs(m.importe ?? 0), cuenta: m.cuenta_id ?? "", fecha: m.fecha ?? "", devolucion_de: null }).then(
      () => onQuitada?.(),
      () => {
        setQuitando(false);
        setPregunta("no");
        setFallo(true);
      },
    );
  };
  return (
    <section className="mip" aria-label={tDevolucion.nombre}>
      {onAbrir ? (
        <button className="mip-l mip-ver" type="button" onClick={() => onAbrir(d.gasto)}>
          <span>{tm.delGasto}</span>
          <b>{nombre}</b>
          <ChevronRight aria-hidden={true} focusable={false} />
        </button>
      ) : (
        <p className="mip-l">
          <span>{tm.delGasto}</span>
          <b>{nombre}</b>
        </p>
      )}
      {fecha ? <p className="mip-nota">{tm.baja(mesDe(fecha))}</p> : null}
      {typeof pregunta === "object" ? (
        <div className="reg-borrar mip-quitar" role="group" aria-labelledby="mip-quitar-t">
          <p className="reg-borrar-t" id="mip-quitar-t">
            {tm.quitarPregunta}
          </p>
          <p className="reg-borrar-s">{tm.quitarMensaje(pregunta.reembolsos ?? t.app.sinCategoria)}</p>
          <div className="reg-acc">
            <button className="btn-s" type="button" onClick={() => setPregunta("no")} disabled={quitando} autoFocus>
              {t.app.cancelar}
            </button>
            <button className="btn-s reg-peligro" type="button" onClick={quitar} disabled={quitando} aria-busy={quitando}>
              {tm.quitarBoton}
            </button>
          </div>
        </div>
      ) : onQuitada ? (
        <button className="mip-boton" type="button" onClick={preguntar} disabled={pregunta === "midiendo"} aria-busy={pregunta === "midiendo"}>
          {tm.quitar}
        </button>
      ) : null}
      {fallo ? (
        <p className="err" role="alert">
          {tm.quitarFallo}
        </p>
      ) : null}
    </section>
  );
}

// ─── Al eliminar ───────────────────────────────────────────────────────────────────────────────────────────────

/** Las devoluciones que se quedarían sin su gasto. `null`: nada que preguntar. */
export type Sueltas = "midiendo" | "fallo" | null | { ids: string[]; reembolsos: string | null };

/** Mide qué devoluciones se quedarían sueltas al eliminar `ids`; con `null` no mira nada. */
export function useSueltas(ids: readonly string[] | null): Sueltas {
  const clave = ids?.join(",") ?? null;
  const [r, setR] = useState<{ clave: string; v: Sueltas } | null>(null);
  useEffect(() => {
    if (clave === null) return;
    let vigente = true;
    setR(null);
    verDevoluciones(clave.split(",")).then(
      (x) => vigente && setR({ clave, v: x.sueltas.length > 0 ? { ids: x.sueltas, reembolsos: x.reembolsos } : null }),
      // Una nube que aún no sabe de devoluciones: se elimina como siempre.
      (err: unknown) => vigente && setR({ clave, v: motivoDeEscritura(err) === "apagada" ? null : "fallo" }),
    );
    return () => {
      vigente = false;
    };
  }, [clave]);
  return clave === null ? null : r?.clave === clave ? r.v : "midiendo";
}

/** «Tiene 3 devoluciones. Ese dinero sí llegó a tu cuenta: …» (`DevolucionesEEdicionText.pregunta`). */
export function mensajeDeSueltas(s: { ids: readonly string[]; reembolsos: string | null }, enLote: boolean): string {
  const cuantas = (enLote ? tm.loteTiene : tm.tiene)(s.ids.length);
  const queda = s.reembolsos ? (enLote ? tm.loteQueda : tm.queda)(s.reembolsos) : enLote ? tm.loteQuedaSin : tm.quedaSin;
  return `${cuantas} ${queda}`;
}

/** Lo que dice la pregunta y sus botones: eliminar y, si hay devoluciones que quedarían sueltas, qué se hace con ellas. */
export function CuerpoDeBorrado({ mensaje, accion = td.borrar, sueltas, enLote, enfocar, onBorrar, onCerrar }: {
  mensaje: ReactNode;
  accion?: string;
  sueltas: Sueltas;
  enLote: boolean;
  /** En el propio detalle: el foco va a «Cancelar». Una hoja ya lleva el suyo. */
  enfocar?: boolean;
  /** Sin ella no hay nada que eliminar: solo se cierra. */
  onBorrar?: (d?: ConDevoluciones) => void;
  onCerrar: () => void;
}) {
  const conDevoluciones = onBorrar && sueltas !== null && typeof sueltas === "object" ? sueltas : null;
  const boton = (texto: string, hacer: () => void, apagado = false) => (
    <button className="btn-s reg-peligro" type="button" onClick={hacer} disabled={apagado} aria-busy={apagado}>
      <Trash2 aria-hidden={true} focusable={false} />
      {texto}
    </button>
  );
  return (
    <>
      {conDevoluciones ? <p className="reg-borrar-s mip-aviso">{mensajeDeSueltas(conDevoluciones, enLote)}</p> : null}
      {onBorrar && sueltas === "fallo" ? (
        <p className="err" role="alert">
          {t.app.noCargo}
        </p>
      ) : (
        <p className="reg-borrar-s">{mensaje}</p>
      )}
      <div className={`reg-acc${conDevoluciones ? " mip-tres" : ""}`}>
        {conDevoluciones ? (
          <>
            {boton(enLote ? tm.soloElegidos : tm.soloGasto, () => onBorrar!({ que: "soltar", ids: conDevoluciones.ids }))}
            {boton(tm.todo, () => onBorrar!({ que: "eliminar", ids: conDevoluciones.ids }))}
          </>
        ) : null}
        <button className="btn-s" type="button" onClick={onCerrar} autoFocus={enfocar}>
          {onBorrar && sueltas !== "fallo" ? t.app.cancelar : t.app.cerrar}
        </button>
        {onBorrar && !conDevoluciones && sueltas !== "fallo" ? boton(accion, () => onBorrar(), sueltas === "midiendo") : null}
      </div>
    </>
  );
}

/** El aviso de «Editar varios» al cambiar la categoría: las devoluciones sin su gasto elegido conservan la de él. */
export function AvisoDeConservan({ ids, visible }: { ids: readonly string[]; visible: boolean }) {
  const [n, setN] = useState(0);
  const clave = ids.join(",");
  useEffect(() => {
    let vigente = true;
    setN(0);
    // Sin saberlo no se avisa: la nube las respeta igual.
    verDevoluciones(clave.split(",")).then((r) => vigente && setN(r.siguen.length), () => undefined);
    return () => {
      vigente = false;
    };
  }, [clave]);
  return visible && n > 0 ? <p className="nr-pista">{tm.conservan(n)}</p> : null;
}

/** «Tendrás unos segundos para deshacerlo», y que una transferencia se va entera. */
export const avisoDeBorrado = (m: Movimiento): string => (m.tipo === "transferencia" ? `${td.borrarTransferencia} ${tv.tendrasUnosSegundos}` : tv.tendrasUnosSegundos);
