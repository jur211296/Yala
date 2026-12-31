/**
 * «Salir de todos mis grupos» (GRU-63, YAL-934), en Ajustes y también para una cuenta solo de Grupos. Como en la app
 * (`GroupsGlobalSettingsView`, `GroupBatchLeaveLogic`): se ofrece con algún grupo y ninguna deuda tuya, los nombra antes de empezar y
 * va uno a uno. De un grupo ajeno se sale; el que creaste se elimina si estás solo o se le deja a su heredero. El que necesita que
 * decidas se queda como está.
 */
import { useEffect, useState } from "react";
import { Check, CircleAlert, DoorOpen } from "lucide-react";
import { locale, texts } from "../i18n";
import { tAdmin as tx } from "../i18n/areas/grupos-administrar";
import { ApiError, getJson, postJson, type GruposLista, type GrupoTarjeta } from "./api";
import { textoDeError } from "./GrupoGestion";
import { Sheet } from "./Grupos";
import { capaDe, nav, usePaso } from "./navegacion";
import "./grupos-detalle.css";

const t = texts();
const enLista = (l: readonly string[]) => new Intl.ListFormat(locale(), { type: "conjunction" }).format(l);
const nombreDe = (g: Pick<GrupoTarjeta, "nombre">) => g.nombre || t.grp.sinNombre;

export type PasoDeSalida = { id: string; nombre: string; ruta: string; cuerpo: Record<string, string> };
export interface Lote {
  pasos: PasoDeSalida[];
  /** Los que creaste tú y no tienen a quién quedarse. */
  decidir: string[];
}

/** Qué se haría con cada grupo; `null` si no se ofrece: sin grupos, con deudas o con una lista que no lo dice. */
export function loteDeSalida(grupos: readonly GrupoTarjeta[]): Lote | null {
  if (grupos.length === 0 || grupos.some((g) => !g.salida || g.salida === "deuda")) return null;
  const lote: Lote = { pasos: [], decidir: [] };
  for (const g of grupos) {
    if (g.salida === "decidir" || (g.salida === "ceder" && !g.heredero)) lote.decidir.push(nombreDe(g));
    else lote.pasos.push({ id: g.id, nombre: nombreDe(g), ruta: `/api/grupos/${g.salida}`, cuerpo: { grupo: g.id, ...(g.salida === "ceder" ? { clave: g.heredero!.clave } : {}) } });
  }
  return lote;
}

export type Resultado = { nombre: string; fallo: string | null };

/** Uno a uno y sin parar en el que falle. Uno que ya no existe cuenta como salido. */
export async function salirDeTodos(pasos: readonly PasoDeSalida[], enviar: (ruta: string, cuerpo: Record<string, string>) => Promise<unknown> = postJson): Promise<Resultado[]> {
  const out: Resultado[] = [];
  for (const p of pasos) {
    try {
      await enviar(p.ruta, p.cuerpo);
      out.push({ nombre: p.nombre, fallo: null });
    } catch (err) {
      const cuerpo = err instanceof ApiError ? err.body : {};
      if (cuerpo.error === "no_existe") out.push({ nombre: p.nombre, fallo: null });
      else out.push({ nombre: p.nombre, fallo: cuerpo.motivo === "deudas" ? tx.salidaDeuda : cuerpo.error ? textoDeError(err) : tx.salidaFallo });
    }
  }
  return out;
}

export function titularDe(r: readonly Resultado[], decidir: number): string {
  const bien = r.filter((x) => x.fallo === null).length;
  return bien === 0 ? tx.salidaNinguno : bien === r.length && decidir === 0 ? tx.salidaTodos : tx.salidaAlgunos;
}

export function SalirDeTodos({ refresco, onCambio }: { refresco: number; onCambio: () => void }) {
  const capa = capaDe(usePaso(), "salir-de-todos");
  const [lote, setLote] = useState<Lote | null>(null);
  /** Lo que se está haciendo o se hizo. Vive aquí y no en la hoja: cerrarla no lo para ni lo pierde. */
  const [marcha, setMarcha] = useState<{ lote: Lote; resultado: Resultado[] | null } | null>(null);
  const [vuelta, setVuelta] = useState(0);
  useEffect(() => {
    let vivo = true;
    getJson<GruposLista>("/api/grupos").then(
      (r) => vivo && setLote(loteDeSalida(r.grupos)),
      // Sin la lista no se sabe qué se haría: no se ofrece.
      () => vivo && setLote(null),
    );
    return () => {
      vivo = false;
    };
  }, [refresco, vuelta]);

  const empezar = async (l: Lote) => {
    setMarcha({ lote: l, resultado: null });
    const resultado = await salirDeTodos(l.pasos);
    setMarcha({ lote: l, resultado });
    setVuelta((v) => v + 1);
    onCambio();
  };
  const cerrar = () => {
    if (marcha?.resultado) setMarcha(null);
    nav().cerrar();
  };

  const visible = marcha?.lote ?? lote;
  if (!visible) return null;
  return (
    <section aria-labelledby="aj-tus-grupos">
      <h2 className="aj-h" id="aj-tus-grupos">
        {tx.tusGrupos}
      </h2>
      <div className="aj-grupo">
        <button className="aj-fila aj-salir" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "salir-de-todos" })}>
          <span className="aj-sq" style={{ background: "#FF453A" }} aria-hidden="true">
            <DoorOpen aria-hidden={true} focusable={false} />
          </span>
          <span className="aj-t">{tx.salirDeTodos}</span>
        </button>
      </div>
      {capa ? <HojaSalirDeTodos lote={visible} saliendo={marcha !== null && marcha.resultado === null} resultado={marcha?.resultado ?? null} onSalir={() => void empezar(visible)} onClose={cerrar} /> : null}
    </section>
  );
}

export function HojaSalirDeTodos({ lote, saliendo, resultado, onSalir, onClose }: { lote: Lote; saliendo: boolean; resultado: Resultado[] | null; onSalir: () => void; onClose: () => void }) {
  const decidir =
    lote.decidir.length > 0 ? (
      <p className="note-y">
        <b>{tx.necesitanDecision}: </b>
        {enLista(lote.decidir)}. {tx.sinHeredero}
      </p>
    ) : null;
  if (resultado) {
    return (
      <Sheet title={titularDe(resultado, lote.decidir.length)} onClose={onClose}>
        <ul className="gad-resultado" role="status">
          {resultado.map((r, i) => (
            <li key={i}>
              {r.fallo === null ? <Check className="gru-ok" size={18} aria-hidden={true} focusable={false} /> : <CircleAlert className="gad-no" size={18} aria-hidden={true} focusable={false} />}
              <span>
                <b>{r.nombre}</b>
                {r.fallo === null ? null : <small>{r.fallo}</small>}
              </span>
            </li>
          ))}
        </ul>
        {decidir}
        <button className="btn-p" type="button" onClick={onClose}>
          {tx.listo}
        </button>
      </Sheet>
    );
  }
  return (
    <Sheet title={tx.salirDeTodosTitulo} onClose={onClose}>
      {lote.pasos.length > 0 ? <p className="gad-pregunta">{tx.salirDeTodosCuales(enLista(lote.pasos.map((p) => p.nombre)))}</p> : null}
      {decidir}
      {lote.pasos.length > 0 ? (
        <>
          <p className="gru-nota">{tx.salirDeTodosNota}</p>
          <button className="btn-s danger gad-todos" type="button" disabled={saliendo} aria-busy={saliendo} onClick={onSalir}>
            {saliendo ? tx.saliendo : tx.salirDeTodosAccion}
          </button>
        </>
      ) : null}
    </Sheet>
  );
}
