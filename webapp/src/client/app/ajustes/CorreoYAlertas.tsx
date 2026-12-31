/**
 * Paridad 8/9 (YAL-589): dos hojas de Ajustes, como en la app.
 *
 * - «Correo del banco» (`HojaCorreo`): la dirección `auto+…@yalainbox.com` para copiarla (o crearla), la confirmación
 *   de Gmail, cómo reenviar y las reglas de captura de cada cuenta. Lo que Yala lee del correo llega a la Bandeja del
 *   iPhone: aquí no hay bandeja, y la hoja lo dice.
 * - «Notificaciones» (`HojaAlertas`): los recordatorios, reportes y avisos de la app, para encenderlos, cambiar la hora
 *   y lo demás que cada tipo deja, y crear o borrar recordatorios propios. Los avisos los programa el iPhone.
 *
 * Referencia de diseño: Ajustes → Correo del banco y Ajustes → Notificaciones de la app, con las piezas de la web
 * (`Hoja`, `aj-grupo`, `fm-*`). Las reglas de captura son las de Editar cuenta en la app.
 */
import { useCallback, useEffect, useId, useRef, useState, type ReactNode } from "react";
import { Bell, ChevronRight, Copy, ExternalLink, Pencil, Plus, RefreshCw, Trash2, X } from "lucide-react";
import { locale, texts } from "../../i18n";
import { tCorreo } from "../../i18n/areas/correoAlertas";
import { tAjustes } from "../../i18n/areas/ajustes";
import { tPres } from "../../i18n/areas/presupuestos-paridad";
import { tApuntar } from "../../i18n/areas/apuntar";
import {
  activarCorreo,
  borrarAlerta,
  estadoCorreo,
  guardarAlerta,
  guardarReglas,
  listarAlertas,
  motivoDeEscritura,
  type Alerta,
  type CuentaConReglas,
  type DatosAlerta,
  type DatosRegla,
  type ModoDeRegla,
  type PantallaCorreo,
  type Regla,
  type TipoDeAlerta,
  type TipoDeRegla,
} from "../api";
import { BotonBorrar, Campo, Campos, Interruptor, Segmentos, SelectorColor, SelectorIcono, textoDeFallo } from "../formulario";
import { useAlertasGenerales } from "../presupuestos/Alertas";
import { Hoja } from "../Hoja";
import { ago } from "../format";
import { DATOS_DE_REPORTE, diasDeReporte, NOMBRE_MAX, PUEDE, TEXTO_MAX } from "../../../worker/lecturas/alertas";
import { mismaCondicion, REGLAS_MAX, valorLimpio, VALOR_MAX } from "../../../worker/lecturas/reglasCaptura";
import { cambiosDeAlerta } from "./cambiosDeAlerta";
import { fraseDelEnvio } from "./proximoEnvio";
import "./ajustes.css";
import "./correo.css";

const t = texts();
const tc = tCorreo;
const ed = tAjustes.edicion;
const I = { "aria-hidden": true, focusable: false } as const;

/** Copia al portapapeles; `false` si el navegador no deja. */
async function copiar(texto: string): Promise<boolean> {
  try {
    await navigator.clipboard.writeText(texto);
    return true;
  } catch {
    return false;
  }
}

function Cabecera({ id, titulo, onClose }: { id: string; titulo: string; onClose: () => void }) {
  return (
    <div className="det-h">
      <h2 id={id}>{titulo}</h2>
      <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
        <X {...I} />
      </button>
    </div>
  );
}

function FalloDeCarga({ motivo, onReintentar }: { motivo: string; onReintentar: () => void }) {
  return (
    <div className="aj-grupo">
      <div className="aj-fila" role="alert">
        <span className="aj-t err">{motivo === "apagada" ? tApuntar.noGuardado.apagada : t.app.noCargo}</span>
        <button className="btn-s" type="button" onClick={onReintentar}>
          {t.app.reintentar}
        </button>
      </div>
    </div>
  );
}

function Cargando() {
  return (
    <div className="aj-grupo" aria-busy="true">
      <div className="aj-fila">
        <div className="skel" />
      </div>
    </div>
  );
}

// ─── Correo del banco ──────────────────────────────────────────────────────────────────────────────────────────

/** La pantalla del correo, con su recarga. */
function useCorreo(): { datos: PantallaCorreo | null; motivo: string | null; recargar: () => void; poner: (d: PantallaCorreo) => void } {
  const [datos, setDatos] = useState<PantallaCorreo | null>(null);
  const [motivo, setMotivo] = useState<string | null>(null);
  const [vuelta, setVuelta] = useState(0);
  useEffect(() => {
    let vivo = true;
    setMotivo(null);
    estadoCorreo().then(
      (r) => vivo && setDatos(r),
      (err: unknown) => {
        if (!vivo) return;
        setMotivo(motivoDeEscritura(err));
      },
    );
    return () => {
      vivo = false;
    };
  }, [vuelta]);
  return { datos, motivo, recargar: useCallback(() => setVuelta((v) => v + 1), []), poner: setDatos };
}

export function HojaCorreo({ onClose }: { onClose: () => void }) {
  const { datos, motivo, recargar, poner } = useCorreo();
  const [cuenta, setCuenta] = useState<string | null>(null);
  const [aviso, setAviso] = useState<{ texto: string; error?: boolean } | null>(null);
  const [creando, setCreando] = useState(false);

  const activar = async () => {
    if (creando || !datos) return;
    setCreando(true);
    setAviso(null);
    try {
      const r = await activarCorreo();
      poner({ ...datos, correo: r.correo, motivo: undefined });
    } catch {
      setAviso({ texto: tc.correo.error, error: true });
    } finally {
      setCreando(false);
    }
  };

  const copiarDe = async (texto: string, hecho: string) => {
    const ok = await copiar(texto);
    // Sin permiso del navegador, el texto queda a la vista para copiarlo a mano.
    setAviso({ texto: ok ? hecho : texto });
  };

  let cuerpo: ReactNode;
  if (motivo) cuerpo = <FalloDeCarga motivo={motivo} onReintentar={recargar} />;
  else if (!datos) cuerpo = <Cargando />;
  else {
    const c = datos.correo;
    cuerpo = (
      <>
        <p className="aj-pie cat-nota">{tc.correo.intro}</p>
        <section className="co-bloque" aria-labelledby="co-dir">
          <h3 className="aj-h" id="co-dir">
            {tc.correo.tuDireccion}
          </h3>
          <div className="aj-grupo">
            {!c ? (
              <div className="aj-fila">
                <span className="aj-t co-nota">{tc.correo.noDisponible}</span>
              </div>
            ) : c.direccion ? (
              <div className="aj-fila co-fila-dir">
                <code className="co-dir">{c.direccion}</code>
                <button className="btn-s" type="button" onClick={() => void copiarDe(c.direccion ?? "", tc.correo.copiada)}>
                  <Copy {...I} />
                  {tc.correo.copiar}
                </button>
              </div>
            ) : (
              <div className="aj-fila co-fila-dir">
                <span className="aj-t co-nota">{tc.correo.activarNota}</span>
                <button className="btn-p" type="button" disabled={creando} aria-busy={creando} onClick={() => void activar()}>
                  {creando ? tc.correo.cargando : tc.correo.activar}
                </button>
              </div>
            )}
          </div>
          {c?.direccion ? (
            <>
              <p className="aj-pie">{c.ultimaRecepcionMs ? tc.correo.ultimo(ago(c.ultimaRecepcionMs / 1000)) : tc.correo.sinCorreos}</p>
              <p className="aj-pie">{tc.correo.bandeja}</p>
            </>
          ) : null}
        </section>

        {c?.direccion ? (
          <section className="co-bloque" aria-labelledby="co-gmail">
            <h3 className="aj-h" id="co-gmail">
              {tc.correo.gmailTitulo}
            </h3>
            <div className="aj-grupo">
              {c.gmailCodigo ? (
                <div className="aj-fila co-col">
                  <p className="co-pre">{tc.correo.codigo(c.gmailCodigo.codigo)}</p>
                  <button className="btn-s" type="button" onClick={() => void copiarDe(c.gmailCodigo?.codigo ?? "", tc.correo.copiada)}>
                    <Copy {...I} />
                    {tc.correo.copiarCodigo}
                  </button>
                </div>
              ) : null}
              {c.gmailEnlace ? (
                <div className="aj-fila">
                  <a className="btn-p" href={c.gmailEnlace.url} target="_blank" rel="noopener noreferrer">
                    <ExternalLink {...I} />
                    {tc.correo.confirmarEnGoogle}
                  </a>
                </div>
              ) : null}
              {!c.gmailCodigo && !c.gmailEnlace ? (
                <div className="aj-fila">
                  <span className="aj-t co-nota">{tc.correo.gmailEspera}</span>
                  <button className="ib" type="button" onClick={recargar} aria-label={t.app.reintentar} title={t.app.reintentar}>
                    <RefreshCw {...I} />
                  </button>
                </div>
              ) : null}
            </div>
          </section>
        ) : null}

        <section className="co-bloque" aria-labelledby="co-guia">
          <h3 className="aj-h" id="co-guia">
            {tc.correo.guias}
          </h3>
          <div className="aj-grupo co-guia">
            <p>{tc.correo.buscarBanco}</p>
            <ol>
              <li>{tc.correo.pasoCopiar}</li>
              <li>{tc.correo.pasoRegla}</li>
              <li>{tc.correo.pasoEsperar}</li>
            </ol>
            <p>{tc.correo.garantia}</p>
          </div>
          <p className="aj-pie">{tc.correo.privacidad}</p>
        </section>

        <section className="co-bloque" aria-labelledby="co-reglas">
          <h3 className="aj-h" id="co-reglas">
            {tc.reglas.cuentas}
          </h3>
          <ul className="aj-grupo cat-lista">
            {datos.cuentas.map((a) => (
              <li key={a.id}>
                <button className="aj-fila aj-ir" type="button" onClick={() => setCuenta(a.id)}>
                  <span className="aj-t co-n">
                    {a.nombre}
                    {a.archivada ? <small className="co-arch">{tc.reglas.archivada}</small> : null}
                  </span>
                  <span className="aj-v">{a.reglas.length ? tc.reglas.cuantas(a.reglas.length) : tc.reglas.sinReglas}</span>
                  <ChevronRight className="aj-chev" {...I} />
                </button>
              </li>
            ))}
          </ul>
          <p className="aj-pie">{tc.reglas.nota}</p>
        </section>
      </>
    );
  }

  const laCuenta = datos?.cuentas.find((a) => a.id === cuenta) ?? null;
  return (
    <Hoja className="cat-sheet co-sheet" etiquetadaPor="co-titulo" onClose={onClose}>
      <Cabecera id="co-titulo" titulo={tc.correo.titulo} onClose={onClose} />
      {aviso ? (
        <p className={aviso.error ? "fm-error cat-aviso" : "aj-pie cat-aviso"} role={aviso.error ? "alert" : "status"}>
          {aviso.texto}
        </p>
      ) : null}
      {cuerpo}
      {laCuenta && datos ? (
        <HojaReglas
          cuenta={laCuenta}
          onCerrar={() => setCuenta(null)}
          onGuardadas={(reglas) => poner({ ...datos, cuentas: datos.cuentas.map((a) => (a.id === laCuenta.id ? { ...a, reglas } : a)) })}
        />
      ) : null}
    </Hoja>
  );
}

// ─── Reglas de captura de una cuenta ───────────────────────────────────────────────────────────────────────────

const TIPOS_REGLA: readonly TipoDeRegla[] = ["text", "merchant", "applePay"];
const ERRORES_REGLA = { valor: tc.errores.valor, reglas: tc.errores.limite, no_existe: t.app.noCargo };

function filaDeRegla(r: Regla): string {
  if (r.tipo === "applePay") return tc.reglas.fila.applePay(r.valor);
  if (r.tipo === "merchant") return tc.reglas.fila.merchant(r.valor);
  return r.modo === "together" && r.valor.split(" ").length >= 2 ? tc.reglas.fila.textJuntas(r.valor) : tc.reglas.fila.text(r.valor);
}

const aDatos = (r: Regla): DatosRegla => ({ id: r.id, tipo: r.tipo, valor: r.valor, modo: r.modo });

/** También la abre «Editar cuenta» (`CuentaDetalle.tsx`). */
export function HojaReglas({ cuenta, onCerrar, onGuardadas }: { cuenta: CuentaConReglas; onCerrar: () => void; onGuardadas: (r: Regla[]) => void }) {
  const [editando, setEditando] = useState<Regla | "nueva" | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const uid = useId();

  const guardar = async (lista: DatosRegla[]): Promise<boolean> => {
    setOcupado(true);
    setError(null);
    try {
      const r = await guardarReglas(cuenta.id, lista);
      onGuardadas(r.reglas);
      return true;
    } catch (err) {
      setError(textoDeFallo(err, ERRORES_REGLA));
      return false;
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="cat-sheet co-sheet" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <Cabecera id={`${uid}-t`} titulo={`${tc.reglas.titulo} · ${cuenta.nombre}`} onClose={onCerrar} />
      <div className="cat-barra">
        <button className="btn-p" type="button" disabled={ocupado || cuenta.reglas.length >= REGLAS_MAX} onClick={() => setEditando("nueva")}>
          <Plus {...I} />
          {tc.reglas.anadir}
        </button>
      </div>
      <p className="aj-pie cat-nota">{tc.reglas.nota}</p>
      {error ? (
        <p className="fm-error cat-aviso" role="alert">
          {error}
        </p>
      ) : null}
      {cuenta.reglas.length === 0 ? (
        <div className="aj-grupo">
          <div className="aj-fila">
            <span className="aj-t co-nota">{tc.reglas.sinReglas}</span>
          </div>
        </div>
      ) : (
        <ul className="aj-grupo cat-lista">
          {cuenta.reglas.map((r) => (
            <li key={r.id} className="cat-par">
              <button className="cat-fila co-btn" type="button" onClick={() => setEditando(r)} aria-label={`${tc.reglas.editar}: ${filaDeRegla(r)}`}>
                <span className="cat-n">{filaDeRegla(r)}</span>
              </button>
              <span className="cat-lado">
                <button className="ib cat-ed" type="button" onClick={() => setEditando(r)} aria-label={`${tc.reglas.editar}: ${filaDeRegla(r)}`}>
                  <Pencil {...I} />
                </button>
                <button
                  className="ib cat-ed"
                  type="button"
                  disabled={ocupado}
                  onClick={() => void guardar(cuenta.reglas.filter((x) => x.id !== r.id).map(aDatos))}
                  aria-label={`${tc.reglas.borrar}: ${filaDeRegla(r)}`}
                >
                  <Trash2 {...I} />
                </button>
              </span>
            </li>
          ))}
        </ul>
      )}
      {editando ? (
        <EditorRegla
          regla={editando === "nueva" ? null : editando}
          cuenta={cuenta}
          ocupado={ocupado}
          onCerrar={() => {
            setEditando(null);
            setError(null);
          }}
          onGuardar={async (nueva) => {
            const otras = cuenta.reglas.filter((x) => editando === "nueva" || x.id !== editando.id);
            if (otras.some((x) => mismaCondicion(x, { ...nueva, valor: nueva.valor }))) return tc.errores.repetida;
            const lista = editando === "nueva" ? [...otras.map(aDatos), nueva] : cuenta.reglas.map((x) => (x.id === editando.id ? { ...nueva, id: x.id } : aDatos(x)));
            if (await guardar(lista)) setEditando(null);
            return null;
          }}
          onBorrar={async () => {
            if (editando === "nueva") return;
            if (await guardar(cuenta.reglas.filter((x) => x.id !== editando.id).map(aDatos))) setEditando(null);
          }}
        />
      ) : null}
    </Hoja>
  );
}

function EditorRegla({
  regla,
  cuenta,
  ocupado,
  onCerrar,
  onGuardar,
  onBorrar,
}: {
  regla: Regla | null;
  cuenta: CuentaConReglas;
  ocupado: boolean;
  onCerrar: () => void;
  /** Devuelve un error de la hoja (repetida) o `null`. */
  onGuardar: (r: DatosRegla & { modo: ModoDeRegla }) => Promise<string | null>;
  onBorrar: () => Promise<void>;
}) {
  const [tipo, setTipo] = useState<TipoDeRegla>(regla?.tipo ?? "text");
  const [valor, setValor] = useState(regla?.valor ?? "");
  const [modo, setModo] = useState<ModoDeRegla>(regla?.modo ?? "allWords");
  const [error, setError] = useState<string | null>(null);
  const ref = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  const limpio = valorLimpio(valor);

  const enviar = async () => {
    if (ocupado) return;
    if (!limpio || [...limpio].length > VALOR_MAX) {
      setError(tc.errores.valor);
      ref.current?.focus();
      return;
    }
    setError(await onGuardar({ tipo, valor: limpio, modo }));
  };

  const ejemplo = limpio ? tc.reglas.ej[tipo](limpio, cuenta.nombre) : tc.reglas.ejVacio;
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={ref}>
      <Cabecera id={`${uid}-t`} titulo={regla ? tc.reglas.editar : tc.reglas.nueva} onClose={onCerrar} />
      <div className="fm-form">
        <Campos>
          <Segmentos etiqueta={tc.reglas.cuando} opciones={TIPOS_REGLA.map((v) => ({ v, texto: tc.reglas.tipo[v] }))} valor={tipo} onChange={setTipo} />
          <Campo etiqueta={tc.reglas.tipo[tipo]} htmlFor={`${uid}-v`}>
            <input
              id={`${uid}-v`}
              ref={ref}
              value={valor}
              onChange={(e) => setValor(e.target.value)}
              placeholder={tc.reglas.ph[tipo]}
              maxLength={VALOR_MAX}
              autoComplete="off"
              required
            />
          </Campo>
          {tipo === "text" ? (
            <Segmentos
              etiqueta={tc.reglas.palabras}
              opciones={[
                { v: "allWords" as const, texto: tc.reglas.modo.allWords },
                { v: "together" as const, texto: tc.reglas.modo.together },
              ]}
              valor={modo}
              onChange={setModo}
            />
          ) : null}
          {tipo === "applePay" ? <p className="aj-pie">{tc.reglas.applePayNota}</p> : null}
          <Campo etiqueta={tc.reglas.vaA}>
            <span className="aj-v">{cuenta.nombre}</span>
          </Campo>
        </Campos>
        <p className="aj-pie">
          <b>{tc.reglas.ejemplo}.</b> {ejemplo}
        </p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          {regla ? (
            <span className="fm-izq">
              <BotonBorrar texto={tc.reglas.borrar} seguro={tc.reglas.borrar} ocupado={ocupado} onBorrar={() => void onBorrar()} />
            </span>
          ) : null}
          <button className="btn-s" type="button" onClick={onCerrar}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : tc.reglas.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── Notificaciones ────────────────────────────────────────────────────────────────────────────────────────────

const SECCIONES: readonly { clave: "reminders" | "reports" | "system" | "custom"; tipos: readonly TipoDeAlerta[] }[] = [
  { clave: "reminders", tipos: ["endOfDay", "lunchTime"] },
  { clave: "reports", tipos: ["dailyReport", "weeklyReport", "monthlyReport"] },
  { clave: "system", tipos: ["scheduledPayments", "groups"] },
  { clave: "custom", tipos: ["custom"] },
];

/** Los íconos que ofrece la web para un recordatorio propio (símbolos de la app; `bell.fill` es el de por defecto). */
const ICONOS_ALERTA = ["bell.fill", "star.fill", "cart.fill", "creditcard.fill", "banknote.fill", "calendar", "clock.fill", "heart.fill", "house.fill", "briefcase.fill"] as const;
const COLOR_ALERTA = "#64D2FF";

const nombreDe = (a: Alerta): string => (a.tipo === "custom" ? a.nombre : tc.alertas.tipo[a.tipo]);
const hhmm = (h: number, m: number): string => `${String(h).padStart(2, "0")}:${String(m).padStart(2, "0")}`;
const mayuscula = (s: string): string => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

/** Los nombres cortos de los días, 1 = domingo … 7 = sábado, en el idioma de la página. */
function nombresDeDias(): string[] {
  const f = new Intl.DateTimeFormat(locale(), { weekday: "short", timeZone: "UTC" });
  // El 1 de noviembre de 2026 es domingo.
  return Array.from({ length: 7 }, (_, i) => f.format(new Date(Date.UTC(2026, 10, 1 + i))));
}

function lineaDe(a: Alerta, dias: string[]): string {
  if (a.tipo === "groups") return tc.alertas.pista.groups;
  const partes = [hhmm(a.hora, a.minuto)];
  if (a.reporte && a.tipo !== "dailyReport") partes.push(tc.alertas.dia[a.reporte.dia]);
  if (PUEDE.dias(a.tipo)) partes.push(a.dias ? a.dias.map((d) => dias[d - 1]).join(", ") : tc.alertas.todosLosDias);
  if (a.reporte) partes.push(mayuscula(tc.alertas.dato[a.reporte.dato]));
  return partes.join(" · ");
}

function useAlertas(): { lista: Alerta[] | null; motivo: string | null; recargar: () => void; poner: (l: Alerta[]) => void } {
  const [lista, setLista] = useState<Alerta[] | null>(null);
  const [motivo, setMotivo] = useState<string | null>(null);
  const [vuelta, setVuelta] = useState(0);
  useEffect(() => {
    let vivo = true;
    setMotivo(null);
    listarAlertas().then(
      (r) => vivo && setLista(r.alertas),
      (err: unknown) => {
        if (!vivo) return;
        setLista(null);
        setMotivo(motivoDeEscritura(err));
      },
    );
    return () => {
      vivo = false;
    };
  }, [vuelta]);
  return { lista, motivo, recargar: useCallback(() => setVuelta((v) => v + 1), []), poner: setLista };
}

/** Las alertas de los presupuestos: el general, que se cambia aquí, y los avisos inteligentes, que viven en el iPhone. */
function DePresupuestos() {
  const { encendidas, ocupado, error, cambiar } = useAlertasGenerales();
  return (
    <section className="co-bloque" aria-labelledby="al-presupuestos">
      <h3 className="aj-h" id="al-presupuestos">
        {texts().bus.presupuestos}
      </h3>
      <div className="fm-campos" aria-busy={ocupado}>
        <Interruptor etiqueta={tPres.alertas.general} nota={tPres.alertas.generalDetalle} valor={encendidas} onChange={(v) => (ocupado ? undefined : cambiar(v))} />
        <div className="fm-campo fm-sw">
          <label>
            {tPres.inteligentes.titulo}
            <small>{tPres.inteligentes.detalle}</small>
            <small>{tPres.inteligentes.enElIphone}</small>
          </label>
        </div>
      </div>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </section>
  );
}

export function HojaAlertas({ onClose }: { onClose: () => void }) {
  const { lista, motivo, recargar, poner } = useAlertas();
  const [edicion, setEdicion] = useState<Alerta | "nueva" | null>(null);
  const [aviso, setAviso] = useState<{ texto: string; error?: boolean } | null>(null);
  const [cambiando, setCambiando] = useState<string | null>(null);
  const dias = nombresDeDias();

  const encender = async (a: Alerta, activa: boolean) => {
    if (!lista || cambiando) return;
    setCambiando(a.id);
    setAviso(null);
    poner(lista.map((x) => (x.id === a.id ? { ...x, activa } : x)));
    try {
      await guardarAlerta({ id: a.id, activa });
    } catch (err) {
      setAviso({ texto: textoDeFallo(err, {}), error: true });
      recargar();
    } finally {
      setCambiando(null);
    }
  };

  let cuerpo: ReactNode;
  if (motivo) cuerpo = <FalloDeCarga motivo={motivo} onReintentar={recargar} />;
  else if (!lista) cuerpo = <Cargando />;
  else {
    cuerpo = SECCIONES.map(({ clave, tipos }) => {
      const de = lista.filter((a) => tipos.includes(a.tipo));
      if (de.length === 0) return null;
      return (
        <section key={clave} className="co-bloque" aria-labelledby={`al-${clave}`}>
          <h3 className="aj-h" id={`al-${clave}`}>
            {tc.alertas.seccion[clave]}
          </h3>
          <ul className="aj-grupo cat-lista">
            {de.map((a) => (
              <li key={a.id} className="cat-par al-par">
                <button
                  className="cat-fila co-btn"
                  type="button"
                  disabled={a.tipo === "groups"}
                  onClick={() => setEdicion(a)}
                  aria-label={`${tc.alertas.editar}: ${nombreDe(a)}`}
                >
                  {a.tipo === "custom" ? <span className="al-ic" style={{ background: a.color }} aria-hidden="true"><Bell {...I} /></span> : null}
                  <span className="cat-n co-n">
                    <b>{nombreDe(a)}</b>
                    <span className="co-l">{lineaDe(a, dias)}</span>
                  </span>
                </button>
                <span className="cat-lado fm-sw al-sw">
                  <input
                    type="checkbox"
                    role="switch"
                                        checked={a.activa}
                    disabled={cambiando !== null}
                    aria-label={`${tc.alertas.activa}: ${nombreDe(a)}`}
                    onChange={(e) => void encender(a, e.target.checked)}
                  />
                </span>
              </li>
            ))}
          </ul>
        </section>
      );
    });
  }

  return (
    <Hoja className="cat-sheet co-sheet" etiquetadaPor="al-titulo" onClose={onClose}>
      <Cabecera id="al-titulo" titulo={tc.alertas.titulo} onClose={onClose} />
      <div className="cat-barra">
        <button className="btn-p" type="button" disabled={!lista} onClick={() => setEdicion("nueva")}>
          <Plus {...I} />
          {tc.alertas.nueva}
        </button>
      </div>
      <p className="aj-pie cat-nota">{tc.alertas.nota}</p>
      {aviso ? (
        <p className={aviso.error ? "fm-error cat-aviso" : "aj-pie cat-aviso"} role={aviso.error ? "alert" : "status"}>
          {aviso.texto}
        </p>
      ) : null}
      {cuerpo}
      <DePresupuestos />
      {edicion ? (
        <EditorAlerta
          alerta={edicion === "nueva" ? null : edicion}
          dias={dias}
          onCerrar={() => setEdicion(null)}
          onGuardado={() => {
            setEdicion(null);
            setAviso({ texto: tAjustes.edicion.guardado });
            recargar();
          }}
        />
      ) : null}
    </Hoja>
  );
}

const ERRORES_ALERTA = { nombre: tc.errores.nombre, texto: tc.errores.texto, dias: tc.errores.dias, no_existe: t.app.noCargo };

/** Lo que cambió respecto a la alerta (o todo, si es nueva). */
function EditorAlerta({ alerta, dias, onCerrar, onGuardado }: { alerta: Alerta | null; dias: string[]; onCerrar: () => void; onGuardado: () => void }) {
  const tipo: TipoDeAlerta = alerta?.tipo ?? "custom";
  const [nombre, setNombre] = useState(alerta?.nombre ?? "");
  const [texto, setTexto] = useState(alerta?.texto ?? "");
  const [hora, setHora] = useState(hhmm(alerta?.hora ?? 20, alerta?.minuto ?? 0));
  const [activa, setActiva] = useState(alerta?.activa ?? true);
  const [icono, setIcono] = useState(alerta?.icono ?? "bell.fill");
  const [color, setColor] = useState(alerta?.color ?? COLOR_ALERTA);
  const [elegidos, setElegidos] = useState<number[]>(alerta?.dias ?? [1, 2, 3, 4, 5, 6, 7]);
  const [dato, setDato] = useState(alerta?.reporte?.dato ?? "expenses");
  const [dia, setDia] = useState(alerta?.reporte?.dia ?? diasDeReporte(tipo)[0] ?? "monday");
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const ref = useRef<HTMLInputElement | null>(null);
  const uid = useId();

  const alternarDia = (d: number) => setElegidos((l) => (l.includes(d) ? l.filter((x) => x !== d) : [...l, d].sort((a, b) => a - b)));

  const enviar = async () => {
    if (ocupado) return;
    if (PUEDE.nombre(tipo) && (!nombre.trim() || [...nombre.trim()].length > NOMBRE_MAX)) {
      setError(tc.errores.nombre);
      ref.current?.focus();
      return;
    }
    if (PUEDE.texto(tipo) && (!texto.trim() || [...texto.trim()].length > TEXTO_MAX)) {
      setError(tc.errores.texto);
      return;
    }
    if (PUEDE.dias(tipo) && elegidos.length === 0) {
      setError(tc.errores.dias);
      return;
    }
    const [h, m] = hora.split(":").map(Number);
    const datos = cambiosDeAlerta(alerta, {
      nombre: nombre.trim(),
      texto: texto.trim(),
      hora: Number.isInteger(h) ? h! : 20,
      minuto: Number.isInteger(m) ? m! : 0,
      activa,
      icono,
      color,
      dias: elegidos.length === 7 ? null : elegidos,
      reporte: { dato, dia },
    });
    setOcupado(true);
    setError(null);
    try {
      if (!alerta || Object.keys(datos).length > 1) await guardarAlerta(datos);
      onGuardado();
    } catch (err) {
      setError(textoDeFallo(err, ERRORES_ALERTA));
    } finally {
      setOcupado(false);
    }
  };

  const borrar = async () => {
    if (!alerta || ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await borrarAlerta(alerta.id);
      onGuardado();
    } catch (err) {
      setError(textoDeFallo(err, ERRORES_ALERTA));
    } finally {
      setOcupado(false);
    }
  };

  const [h, m] = hora.split(":").map(Number);
  const proximo = PUEDE.reporte(tipo) && Number.isInteger(h) && Number.isInteger(m) ? fraseDelEnvio(tipo, { dato, dia }, h!, m!) : null;
  const titulo = alerta ? nombreDe(alerta) : tc.alertas.nueva;
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={ref}>
      <Cabecera id={`${uid}-t`} titulo={titulo} onClose={onCerrar} />
      <div className="fm-form">
        <Campos>
          {PUEDE.nombre(tipo) ? (
            <Campo etiqueta={tc.alertas.nombre} htmlFor={`${uid}-n`}>
              <input
                id={`${uid}-n`}
                ref={ref}
                value={nombre}
                onChange={(e) => setNombre(e.target.value)}
                placeholder={tc.alertas.nombrePh}
                maxLength={NOMBRE_MAX}
                autoComplete="off"
                required
              />
            </Campo>
          ) : null}
          {PUEDE.texto(tipo) ? (
            <Campo etiqueta={tc.alertas.texto} htmlFor={`${uid}-x`} columna>
              <textarea className="al-texto" id={`${uid}-x`} value={texto} onChange={(e) => setTexto(e.target.value)} placeholder={tc.alertas.textoPh} maxLength={TEXTO_MAX} rows={2} />
            </Campo>
          ) : null}
          {PUEDE.hora(tipo) ? (
            <Campo etiqueta={tc.alertas.hora} htmlFor={`${uid}-h`}>
              <input id={`${uid}-h`} type="time" value={hora} onChange={(e) => setHora(e.target.value)} required />
            </Campo>
          ) : null}
          {alerta ? <Interruptor etiqueta={tc.alertas.activa} valor={activa} onChange={setActiva} /> : null}
        </Campos>
        {PUEDE.reporte(tipo) ? (
          <Campos>
            <Campo etiqueta={tc.alertas.queVer} htmlFor={`${uid}-d`}>
              <select id={`${uid}-d`} value={dato} onChange={(e) => setDato(e.target.value as typeof dato)}>
                {DATOS_DE_REPORTE.map((v) => (
                  <option key={v} value={v}>
                    {mayuscula(tc.alertas.dato[v])}
                  </option>
                ))}
              </select>
            </Campo>
            {tipo !== "dailyReport" ? (
              <Campo etiqueta={tc.alertas.cuando} htmlFor={`${uid}-w`}>
                <select id={`${uid}-w`} value={dia} onChange={(e) => setDia(e.target.value as typeof dia)}>
                  {diasDeReporte(tipo).map((v) => (
                    <option key={v} value={v}>
                      {mayuscula(tc.alertas.dia[v])}
                    </option>
                  ))}
                </select>
              </Campo>
            ) : null}
          </Campos>
        ) : null}
        {proximo ? (
          <p className="aj-pie" aria-live="polite">
            {proximo}
          </p>
        ) : null}
        {PUEDE.dias(tipo) ? (
          <Campos>
            <div className="fm-campo fm-col">
              <span>{tc.alertas.queDias}</span>
              <div className="fm-seg al-dias" role="group" aria-label={tc.alertas.queDias}>
                {dias.map((n, i) => (
                  <button key={n} type="button" role="checkbox" aria-checked={elegidos.includes(i + 1)} onClick={() => alternarDia(i + 1)}>
                    {n}
                  </button>
                ))}
              </div>
              {elegidos.length === 7 ? <small className="aj-pie">{tc.alertas.todosLosDias}</small> : null}
            </div>
          </Campos>
        ) : null}
        {PUEDE.icono(tipo) ? (
          <Campos>
            <SelectorIcono etiqueta={ed.icono} valor={icono} opciones={ICONOS_ALERTA} color={color} onChange={setIcono} />
            <SelectorColor etiqueta={ed.color} valor={color} onChange={setColor} />
          </Campos>
        ) : null}
        {tipo === "scheduledPayments" ? <p className="aj-pie">{tc.alertas.pista.scheduledPayments}</p> : null}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          {alerta && PUEDE.borrar(tipo) ? (
            <span className="fm-izq" title={tc.alertas.borrarSeguro}>
              <BotonBorrar texto={tc.alertas.borrar} seguro={tc.alertas.borrarSeguro} ocupado={ocupado} onBorrar={() => void borrar()} />
            </span>
          ) : null}
          <button className="btn-s" type="button" onClick={onCerrar}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : alerta ? ed.guardar : ed.crear}
          </button>
        </div>
      </div>
    </Hoja>
  );
}
