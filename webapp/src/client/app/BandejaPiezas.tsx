/**
 * Lo que acompaña a la lista de la Bandeja: el aviso con su acción («Deshacer», «Ver registro»), la franja «Por vencer», el nombre
 * de los pagos de grupo y la carga de más al llegar al final (YAL-877).
 */
import { useEffect, useRef, useState } from "react";
import { CalendarClock } from "lucide-react";
import { texts } from "../i18n";
import { deArea } from "../i18n/areas/comun";
import { TEXTOS } from "../i18n/areas/bandeja";
import { tFechas } from "../i18n/areas/pagos-fechas";
import { tPagos } from "../i18n/areas/pagos";
import type { Borrador } from "../../worker/lecturas/bandeja";
import type { FechaDePago, MesDePagos } from "../../worker/lecturas/pagos";
import { getJson, opcionesDeGrupo } from "./api";
import { porVencer } from "./bandejaMotor";
import { MontoCompleto } from "./Monto";
import { nav } from "./navegacion";

const t = texts();
const tb = deArea(TEXTOS);

// ─── El aviso ──────────────────────────────────────────────────────────────────────────────────────────────────

export interface Aviso {
  texto: string;
  accion?: { texto: string; hacer: () => void };
}
const PLAZO_MS = 8000;

/** Se queda mientras el puntero o el foco estén encima: «Deshacer» no se va a mitad de camino. */
export function AvisoConAccion({ aviso, onCerrar }: { aviso: Aviso | null; onCerrar: () => void }) {
  const [encima, setEncima] = useState(false);
  const cerrar = useRef(onCerrar);
  cerrar.current = onCerrar;
  useEffect(() => {
    if (!aviso || encima) return;
    const reloj = window.setTimeout(() => cerrar.current(), PLAZO_MS);
    return () => window.clearTimeout(reloj);
  }, [aviso, encima]);
  useEffect(() => {
    if (!aviso) setEncima(false);
  }, [aviso]);
  if (!aviso) return null;
  const { texto, accion } = aviso;
  return (
    <div
      className="toast toast-acc band-aviso"
      role="status"
      onPointerEnter={() => setEncima(true)}
      onPointerLeave={() => setEncima(false)}
      onFocus={() => setEncima(true)}
      onBlur={() => setEncima(false)}
    >
      <span className="amt-s">{texto}</span>
      {accion ? (
        <button
          className="btn-s"
          type="button"
          onClick={() => {
            onCerrar();
            accion.hacer();
          }}
        >
          {accion.texto}
        </button>
      ) : null}
    </div>
  );
}

// ─── Por vencer ────────────────────────────────────────────────────────────────────────────────────────────────

/** Los pagos planificados que vencieron o están por vencer. Es una ayuda: si no se puede leer, no sale. */
export function PorVencer({ pendientes }: { pendientes: readonly Borrador[] }) {
  const [mes, setMes] = useState<MesDePagos | null>(null);
  useEffect(() => {
    let vigente = true;
    getJson<MesDePagos>("/api/pagos/mes").then((m) => vigente && setMes(m), () => undefined);
    return () => {
      vigente = false;
    };
  }, [pendientes]);
  const lista = mes ? porVencer([...mes.fechas, ...mes.siguientes], pendientes) : [];
  if (!lista.length) return null;
  const VISTOS = 3;
  return (
    <section className="cd band-vence" aria-labelledby="band-vence-h">
      <header>
        <h2 id="band-vence-h">{tb.porVencer}</h2>
        <button className="btn-s" type="button" onClick={() => nav().ir("/pagos")}>
          {lista.length > VISTOS ? `${tb.verPagos} · ${lista.length}` : tb.verPagos}
        </button>
      </header>
      <ul>
        {lista.slice(0, VISTOS).map((f) => (
          <li key={`${f.id}-${f.dia}`}>
            <button type="button" className="band-b" onClick={() => nav().ir(`/pagos/${encodeURIComponent(f.id)}`)}>
              <CalendarClock aria-hidden={true} focusable={false} />
              <span className="fila-t">
                <b>{f.nombre}</b>
                <span className={f.estado === "vencido" ? "band-falta" : undefined}>{cuandoVence(f)}</span>
              </span>
              <span className="amt">
                {f.estimado ? "≈ " : null}
                <MontoCompleto importe={Math.abs(f.importe)} divisa={f.divisa} />
              </span>
            </button>
          </li>
        ))}
      </ul>
    </section>
  );
}

export function cuandoVence(f: Pick<FechaDePago, "estado" | "en_dias">): string {
  if (f.estado === "vencido") return tPagos.vencido;
  if (f.en_dias <= 0) return tPagos.venceHoy;
  return f.en_dias === 1 ? tFechas.venceManana : tFechas.venceEn(f.en_dias);
}

// ─── El nombre de un pago de grupo ─────────────────────────────────────────────────────────────────────────────

const nombres = new Map<string, string>();
/** Cada nombre pide su grupo: los de arriba. El resto lo dice al abrirlo. */
const MAX_NOMBRES = 12;

/** «Pago a Ana · Viaje a Cusco» si lo hiciste tú, «Pago de Ana · …» si lo recibiste (`GroupSettlementDraftNameLogic`). */
export function nombreDePago(importe: number | null, persona: string, grupo: string): string | null {
  if (!persona || !grupo) return null;
  return (importe ?? 0) < 0 ? tb.pagoA(persona, grupo) : tb.pagoDe(persona, grupo);
}

/** Los nombres de los pagos de grupo que llegaron sin nota. Quién es la persona solo lo sabe el grupo. */
export function useNombresDePago(pendientes: readonly Borrador[]): ReadonlyMap<string, string> {
  const [, repintar] = useState(0);
  const faltan = pendientes
    .filter((b) => b.source_type_raw === "groupSettlement" && !b.note?.trim() && b.completar && !nombres.has(b.sync_id))
    .slice(0, MAX_NOMBRES)
    .map((b) => b.sync_id)
    .join(",");
  useEffect(() => {
    if (!faltan) return;
    let vigente = true;
    void Promise.all(
      faltan.split(",").map((id) =>
        opcionesDeGrupo(id).then(
          (o) => nombres.set(id, nombreDePago(o.importe, o.persona, o.grupo) ?? ""),
          // Sin grupo a mano se queda como estaba, y no se vuelve a pedir en esta visita.
          () => nombres.set(id, ""),
        ),
      ),
    ).then(() => vigente && repintar((n) => n + 1));
    return () => {
      vigente = false;
    };
  }, [faltan]);
  return nombres;
}

/** El título de un pendiente: su nota, el nombre del pago de grupo, su categoría o «Sin descripción». */
export function tituloDe(b: Borrador, nota = b.note?.trim() ?? ""): string {
  return nota || nombres.get(b.sync_id) || b.categoria || tb.sinDescripcion;
}

// ─── Más al llegar al final ────────────────────────────────────────────────────────────────────────────────────

/** Al asomar pide la tanda siguiente. El botón es para el teclado y para quien no tenga el observador. */
export function CargarMas({ clave, onMas }: { clave: number; onMas: () => void }) {
  const ref = useRef<HTMLDivElement | null>(null);
  const [pidiendo, setPidiendo] = useState<number | null>(null);
  const ocupado = pidiendo === clave;
  const pedir = useRef(() => undefined as void);
  pedir.current = () => {
    if (ocupado) return;
    setPidiendo(clave);
    onMas();
  };
  useEffect(() => {
    const el = ref.current;
    if (!el || typeof IntersectionObserver === "undefined") return;
    const o = new IntersectionObserver((xs) => xs.some((x) => x.isIntersecting) && pedir.current(), { rootMargin: "400px" });
    o.observe(el);
    return () => o.disconnect();
  }, [clave]);
  return (
    <div className="band-mas" ref={ref} aria-busy={ocupado}>
      {ocupado ? <div className="skel" /> : (
        <button className="btn-s" type="button" onClick={() => pedir.current()}>
          {t.app.cargarMas}
        </button>
      )}
    </div>
  );
}
