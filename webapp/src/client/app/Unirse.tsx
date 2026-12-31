/**
 * Entrar a un grupo con una invitación desde la web (GRU-39, YAL-934). El enlace llega como `/?invitacion=<código>&n=<grupo>&u=<quién>`
 * desde `yala-app.pe/invite`, o pegado en «Tengo un enlace de invitación».
 *
 * El código se guarda en la pestaña y se quita de la dirección antes de entrar: así aguanta el inicio de sesión y no se queda en el
 * historial. Lo demás del enlace es solo texto que se enseña: quién invita y a qué lo decide el servidor con el código.
 */
import { useEffect, useRef, useState } from "react";
import { Hourglass, UserPlus, X } from "lucide-react";
import { texts } from "../i18n";
import { tAdmin as tx } from "../i18n/areas/grupos-administrar";
import { tGestion } from "../i18n/areas/grupos";
import { ApiError, postJson, type GrupoEnEspera } from "./api";
import { ocultarRechazada, rechazadasOcultas, useAlmacenDeGrupos } from "./almacenDeGrupos";
import { Fallo } from "./GrupoAdministrar";
import { textoDeError } from "./GrupoGestion";
import { Sheet } from "./Grupos";
import { nav } from "./navegacion";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "./simbolos";
import "./grupos-detalle.css";

const t = texts();
const CLAVE = "yala.invitacion";
const CODIGO = /^[0-9a-f]{32}$/;

export interface Invitacion {
  codigo: string;
  /** Lo que dice el enlace, sin comprobar. */
  grupo: string | null;
  quien: string | null;
  /** Ya se abrió su hoja: al recargar no vuelve a salir sola. */
  vista?: boolean;
}

/** Un nombre del enlace: sin caracteres de control ni de dirección del texto, y corto. */
const nombre = (v: string | null): string | null => {
  const limpio = (v ?? "").replace(/[\p{Cc}\p{Cf}]/gu, "").trim();
  return limpio ? Array.from(limpio).slice(0, 80).join("") : null;
};

/** `s`: el enlace entero dentro de otro, en base64 para direcciones. */
function deBase64(v: string | null): URLSearchParams | null {
  if (!v) return null;
  try {
    return new URL(atob(v.replace(/-/g, "+").replace(/_/g, "/"))).searchParams;
  } catch {
    return null;
  }
}

/** La invitación de un enlace de Yala, del de la web o del código a secas. `null` si ahí no hay ninguna. */
export function leerInvitacion(texto: string): Invitacion | null {
  const crudo = texto.trim();
  if (CODIGO.test(crudo.toLowerCase())) return { codigo: crudo.toLowerCase(), grupo: null, quien: null };
  // Se puede pegar el mensaje entero: vale la primera dirección que traiga un código.
  for (const trozo of crudo.match(/https?:\/\/\S+/g) ?? []) {
    let q: URLSearchParams;
    try {
      q = new URL(trozo).searchParams;
    } catch {
      continue;
    }
    const codigo = (q.get("invitacion") ?? q.get("t") ?? deBase64(q.get("s"))?.get("t") ?? "").toLowerCase();
    if (CODIGO.test(codigo)) return { codigo, grupo: nombre(q.get("n")), quien: nombre(q.get("u")) };
  }
  return null;
}

type Pestana = Pick<Storage, "getItem" | "setItem" | "removeItem">;
const pestana = (): Pestana | null => {
  try {
    return window.sessionStorage;
  } catch {
    return null;
  }
};

export function guardada(a: Pestana | null = pestana()): Invitacion | null {
  try {
    const o = JSON.parse(a?.getItem(CLAVE) ?? "null") as Partial<Invitacion> | null;
    if (!o || typeof o.codigo !== "string" || !CODIGO.test(o.codigo)) return null;
    return { codigo: o.codigo, grupo: typeof o.grupo === "string" ? o.grupo : null, quien: typeof o.quien === "string" ? o.quien : null, vista: o.vista === true };
  } catch {
    return null;
  }
}

export function guardar(i: Invitacion | null, a: Pestana | null = pestana()): void {
  try {
    if (i) a?.setItem(CLAVE, JSON.stringify(i));
    else a?.removeItem(CLAVE);
  } catch {
    // Sin almacén, la persona puede pegar el enlace en Grupos.
  }
}

/** Si la dirección trae una invitación, la guarda y devuelve la dirección sin ella; `null` si no la trae. */
export function tomarInvitacion(href: string, a: Pestana | null = pestana()): string | null {
  const url = new URL(href);
  if (!url.searchParams.has("invitacion")) return null;
  const i = leerInvitacion(href);
  if (i) guardar(i, a);
  for (const k of ["invitacion", "n", "u"]) url.searchParams.delete(k);
  return url.pathname + url.search;
}

// Cerrar la sesión la suelta. Entrar sin sesión no: es justo cuando tiene que aguantar.
if (typeof document !== "undefined") {
  document.addEventListener("submit", (e) => {
    if (e.target instanceof HTMLFormElement && e.target.action.endsWith("/auth/logout")) guardar(null);
  });
}

/** En la entrada, sin sesión: a qué se va a entrar. */
export function AvisoDeInvitacion() {
  const [i] = useState(() => guardada());
  if (!i) return null;
  return (
    <p className="e-aviso ok" role="status">
      <b>{i.grupo ? tx.teInvitaron(i.grupo) : tx.teInvitaronSinNombre}</b> {tx.entrasOCrea}
    </p>
  );
}

/** Con la sesión abierta, lleva a Grupos con la hoja de la invitación. Una vez: cerrarla no la vuelve a abrir al recargar. */
export function AbrirInvitacion() {
  useEffect(() => {
    const i = guardada();
    if (!i || i.vista) return;
    guardar({ ...i, vista: true });
    nav().ir("/grupos");
    nav().abrir({ tipo: "unirse" });
  }, []);
  return null;
}

type Fin = { estado: "espera" | "dentro"; grupo: string };

/** `pegar`: se abrió desde «Tengo un enlace»; si no, con la invitación con la que se llegó. */
export function UnirseHoja({ pegar, miNombre, onClose, onHecho, onVer }: { pegar: boolean; miNombre: string | null; onClose: () => void; /** Cambió la lista de grupos. */ onHecho: () => void; onVer: (grupo: string) => void }) {
  const [i, setI] = useState<Invitacion | null>(() => (pegar ? null : guardada()));
  // Una invitación con la que se llegó y que se cerró sin aceptar vuelve a salir aquí.
  const [enlace, setEnlace] = useState(() => guardada()?.codigo ?? "");
  const [yo, setYo] = useState(miNombre ?? "");
  const [acepta, setAcepta] = useState(false);
  const [fin, setFin] = useState<Fin | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const campo = useRef<HTMLInputElement>(null);
  const casilla = useRef<HTMLInputElement>(null);

  if (fin) {
    return (
      <Sheet title={fin.estado === "espera" ? tx.enviada : i?.grupo ? tx.yaEstas(i.grupo) : tx.yaEstasSinNombre} onClose={onClose}>
        {fin.estado === "espera" ? (
          <>
            <p className="gad-pregunta" role="status">
              {tx.espera}
            </p>
            <p className="gru-nota">{tx.esperaNota}</p>
            <button className="btn-p" type="button" onClick={onClose}>
              {tx.listo}
            </button>
          </>
        ) : (
          <button className="btn-p" type="button" onClick={() => onVer(fin.grupo)}>
            {tx.verGrupo}
          </button>
        )}
      </Sheet>
    );
  }

  if (!i) {
    const seguir = () => {
      const leida = leerInvitacion(enlace);
      if (!leida) return setError(tx.enlaceIlegible);
      setError(null);
      const llegada = guardada();
      setI(llegada?.codigo === leida.codigo ? llegada : leida);
    };
    return (
      <Sheet key="pegar" title={tx.pegaTitulo} onClose={onClose} onSubmit={seguir} inicial={campo}>
        <p className="gru-nota">{tx.pegaCuerpo}</p>
        <input ref={campo} className="link-in" value={enlace} onChange={(e) => (setEnlace(e.target.value), setError(null))} aria-label={tx.pegaTitulo} placeholder="https://yala-app.pe/invite…" inputMode="url" autoComplete="off" autoCapitalize="off" spellCheck={false} />
        <Fallo texto={error} />
        <button className="btn-p" type="submit">
          {tx.continuar}
        </button>
      </Sheet>
    );
  }

  const unirme = async () => {
    if (!yo.trim()) return setError(tGestion.errores.miNombre!);
    if (!acepta) return casilla.current?.focus();
    setSending(true);
    setError(null);
    try {
      const r = await postJson<Fin>("/api/grupos/unirse", { enlace: i.codigo, miNombre: yo.trim(), acepto: 1 });
      guardar(null);
      // Si antes le dijeron que no y lo había quitado de su lista, la solicitud nueva tiene que verse.
      ocultarRechazada(r.grupo, false);
      setFin(r);
      onHecho();
    } catch (err) {
      setError(err instanceof ApiError && (err.body.error === "no_existe" || err.body.campo === "enlace") ? tx.enlaceMalo : textoDeError(err));
    } finally {
      setSending(false);
    }
  };

  return (
    <Sheet key="unirme" title={i.grupo ? tx.teInvitaron(i.grupo) : tx.teInvitaronSinNombre} onClose={onClose} onSubmit={() => void unirme()}>
      {i.quien ? <p className="gad-pregunta">{tx.teInvita(i.quien)}</p> : null}
      <label className="fld">
        <span>{tGestion.tuNombre}</span>
        <input value={yo} onChange={(e) => (setYo(e.target.value), setError(null))} maxLength={80} required autoComplete="nickname" />
      </label>
      <p className="note-y">{tGestion.tuNombreNota}</p>
      <h3 className="fm-h">{tx.puntosTitulo}</h3>
      <ul className="gad-puntos">
        {[tx.punto1, tx.punto2, tx.punto3, tx.punto4].map((x) => (
          <li key={x}>{x}</li>
        ))}
      </ul>
      <label className="who gad-acepto">
        <input ref={casilla} type="checkbox" checked={acepta} required onChange={(e) => setAcepta(e.target.checked)} />
        <span className="t">{tx.acepto}</span>
      </label>
      <Fallo texto={error} />
      <button className="btn-p" type="submit" disabled={sending}>
        {sending ? t.grp.guardando : tx.unirme}
      </button>
    </Sheet>
  );
}

// ─── En la lista ────────────────────────────────────────────────────────────────────────────────────────────────

/** Los grupos a los que pediste entrar. Una solicitud rechazada se quita solo de este navegador. */
export function EnEspera({ lista }: { lista: readonly GrupoEnEspera[] }) {
  useAlmacenDeGrupos();
  const ocultas = rechazadasOcultas();
  const vistas = lista.filter((g) => g.estado === "espera" || !ocultas.includes(g.id));
  if (vistas.length === 0) return null;
  return (
    <div className="cd gru-filas">
      {vistas.map((g) => {
        const Icono = iconoLucide(g.icono, "person.2.fill");
        const rechazada = g.estado === "rechazada";
        return (
          <div key={g.id} className="gru-fila gad-espera">
            <span className="circ" style={{ background: colorSeguro(g.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
              <Icono size={20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
            </span>
            <span className="fila-t">
              <b>{g.nombre || t.grp.sinNombre}</b>
              <span className={rechazada ? "gad-no" : "gru-pend"}>{rechazada ? tx.rechazada : tx.espera}</span>
              <span>{rechazada ? tx.rechazadaCuerpo : tx.esperaNota}</span>
            </span>
            {rechazada ? (
              <button className="ib" type="button" aria-label={`${tx.quitarDeLista}: ${g.nombre || t.grp.sinNombre}`} title={tx.quitarDeLista} onClick={() => ocultarRechazada(g.id, true)}>
                <X size={18} aria-hidden={true} focusable={false} />
              </button>
            ) : (
              <Hourglass className="gad-reloj" size={18} aria-hidden={true} focusable={false} />
            )}
          </div>
        );
      })}
    </div>
  );
}

export function BotonTengoEnlace() {
  return (
    <div className="gru-bajar">
      <button className="btn-s btn-xs" type="button" aria-haspopup="dialog" onClick={() => nav().abrir({ tipo: "unirse", pegar: "1" })}>
        <UserPlus aria-hidden={true} focusable={false} />
        {tx.tengoEnlace}
      </button>
    </div>
  );
}
