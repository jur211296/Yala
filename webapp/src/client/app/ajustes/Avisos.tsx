/**
 * Notificaciones, con los mismos grupos, nombres y orden que el iPhone (`NotificationsSettingsView`; YAL-884, AJU-12, AJU-13, BAN-37): el
 * general, lo que suena, los préstamos, las horas de silencio y, aparte, lo que llega a la Bandeja sin sonar, que se edita tocándolo.
 *
 * Tres dueños, como en la app: pagos, grupos y «Si hoy no anotaste nada» son alertas (`/api/alertas`); «Presupuesto superado» tiene su
 * ruta; lo demás son preferencias de la cuenta (`prefs().avisos`). Los avisos los manda el iPhone.
 *
 * Referencias de Mobbin: Pi (una línea que dice qué es cada aviso) y ClickUp (de qué hora a qué hora, una junto a la otra).
 */
import { useEffect, useRef, useState, type ReactNode } from "react";
import { locale } from "../../i18n";
import { tAvisos as ta } from "../../i18n/areas/avisos";
import { tCorreo as tc } from "../../i18n/areas/correoAlertas";
import type { Alerta, TipoDeAlerta } from "../api";
import { Interruptor, textoDeFallo } from "../formulario";
import { guardarYRecargar, textoDelAviso, usePreferencias, type AjustesDeAvisos } from "../preferencias";
import { useAlertasGenerales } from "../presupuestos/Alertas";
import "./integraciones.css";

/** Lo que suena y se enciende arriba: el resto va en «En la Bandeja, sin sonar» (`NotificationsSettingsViewModel.enLaBandeja`). */
export const SUENAN: readonly TipoDeAlerta[] = ["scheduledPayments", "groups", "endOfDay"];

const DOS = (n: number) => String(n).padStart(2, "0");
const aReloj = (minuto: number) => `${DOS(Math.floor(minuto / 60))}:${DOS(minuto % 60)}`;
const deReloj = (v: string): number | null => (/^\d{2}:\d{2}$/.test(v) ? Number(v.slice(0, 2)) * 60 + Number(v.slice(3)) : null);
/** «22:00» o «10:00 PM», según el idioma. */
export const horaEnTexto = (minuto: number): string => new Intl.DateTimeFormat(locale(), { timeStyle: "short" }).format(new Date(2026, 0, 1, Math.floor(minuto / 60), minuto % 60));

/** Los ajustes que son preferencias. Se ven al momento y se guardan en fila: uno tocado mientras otro se guarda no se pierde. */
function useAjustes() {
  const { avisos } = usePreferencias();
  const [local, setLocal] = useState<AjustesDeAvisos | null>(null);
  const [error, setError] = useState<string | null>(null);
  const cola = useRef<Promise<unknown>>(Promise.resolve());
  const enCola = useRef(0);
  const a = local ?? avisos;
  const guardar = (nuevo: AjustesDeAvisos, texto: Record<string, string>) => {
    setLocal(nuevo);
    setError(null);
    enCola.current += 1;
    cola.current = cola.current
      .then(() => guardarYRecargar(texto))
      .catch((err: unknown) => setError(textoDeFallo(err, {})))
      .finally(() => {
        enCola.current -= 1;
        // Con todo guardado manda la cuenta: un cambio que no entró vuelve a como estaba.
        if (enCola.current === 0) setLocal(null);
      });
  };
  return {
    a,
    error,
    poner: (cambio: Partial<Omit<AjustesDeAvisos, "silencio">>) => guardar({ ...a, ...cambio }, textoDelAviso(cambio)),
    silencio: (cambio: Partial<AjustesDeAvisos["silencio"]>) => guardar({ ...a, silencio: { ...a.silencio, ...cambio } }, textoDelAviso({ silencio: cambio }, a)),
  };
}

function Grupo({ id, titulo, pie, children }: { id: string; titulo?: string; pie?: string | null; children: ReactNode }) {
  return (
    <section className="co-bloque" aria-labelledby={titulo ? id : undefined}>
      {titulo ? (
        <h3 className="aj-h" id={id}>
          {titulo}
        </h3>
      ) : null}
      <div className="fm-campos">{children}</div>
      {pie ? <p className="aj-pie">{pie}</p> : null}
    </section>
  );
}

/** El selector de hora avisa en cada tecla: se guarda cuando la persona para, o al salir de la hoja. */
function Hora({ etiqueta, minuto, disabled, onChange }: { etiqueta: string; minuto: number; disabled: boolean; onChange: (minuto: number) => void }) {
  const [v, setV] = useState(aReloj(minuto));
  const pendiente = useRef<{ id: ReturnType<typeof setTimeout>; guardar: () => void } | null>(null);
  useEffect(() => {
    if (!pendiente.current) setV(aReloj(minuto));
  }, [minuto]);
  useEffect(
    () => () => {
      if (!pendiente.current) return;
      clearTimeout(pendiente.current.id);
      pendiente.current.guardar();
    },
    [],
  );
  return (
    <label>
      {etiqueta}
      <input
        type="time"
        value={v}
        disabled={disabled}
        required
        onChange={(e) => {
          setV(e.target.value);
          const m = deReloj(e.target.value);
          if (pendiente.current) clearTimeout(pendiente.current.id);
          pendiente.current = null;
          if (m === null || m === minuto) return;
          const guardar = () => {
            pendiente.current = null;
            onChange(m);
          };
          pendiente.current = { id: setTimeout(guardar, 700), guardar };
        }}
      />
    </label>
  );
}

/** Todo menos «En la Bandeja», que va en `children`: es una lista de alertas con su editor. `apagado` llega allí para sus interruptores. */
export function ListaDeAvisos({ lista, onEncender, children }: { lista: readonly Alerta[]; onEncender: (a: Alerta, activa: boolean) => void; children: (apagado: boolean) => ReactNode }) {
  const { a, error, poner, silencio } = useAjustes();
  const general = useAlertasGenerales();
  const apagado = !a.general;
  const de = (tipo: TipoDeAlerta) => lista.find((x) => x.tipo === tipo);
  const fila = (tipo: TipoDeAlerta, etiqueta: string, nota: (x: Alerta) => string) => {
    const x = de(tipo);
    return x ? <Interruptor etiqueta={etiqueta} nota={nota(x)} valor={x.activa} disabled={apagado} onChange={(v) => onEncender(x, v)} /> : null;
  };
  // Con el de Grupos apagado, el iPhone no avisa de ninguna deuda: no se deja encender y se dice por qué.
  const conGrupos = de("groups")?.activa === true;
  const { desde, hasta, encendido } = a.silencio;
  const fallo = error ?? general.error;
  return (
    <>
      {fallo ? (
        <p className="fm-error cat-aviso" role="alert">
          {fallo}
        </p>
      ) : null}
      <Grupo id="av-general" pie={apagado ? ta.generalPie : null}>
        <Interruptor etiqueta={ta.general} valor={a.general} onChange={(v) => poner({ general: v })} />
      </Grupo>
      <Grupo id="av-suenan" titulo={ta.suenan} pie={ta.suenanPie}>
        <Interruptor etiqueta={ta.gastosPorRevisar} nota={ta.gastosPorRevisarDetalle} valor={a.gastosPorRevisar} disabled={apagado} onChange={(v) => poner({ gastosPorRevisar: v })} />
        {fila("scheduledPayments", ta.pagos, () => ta.pagosDetalle)}
        <Interruptor etiqueta={ta.tarjeta} valor={a.tarjeta} disabled={apagado} onChange={(v) => poner({ tarjeta: v })} />
        {fila("groups", ta.grupos, () => ta.gruposDetalle)}
        <Interruptor etiqueta={ta.deudas} nota={conGrupos ? ta.deudasDetalle : ta.deudasSinGrupos} valor={a.deudas} disabled={apagado || !conGrupos} onChange={(v) => poner({ deudas: v })} />
        <Interruptor etiqueta={ta.presupuesto} nota={ta.presupuestoDetalle} valor={general.encendidas} disabled={apagado} onChange={(v) => (general.ocupado ? undefined : general.cambiar(v))} />
        <Interruptor etiqueta={ta.inteligentes} nota={ta.inteligentesDetalle} valor={a.inteligentes} disabled={apagado || !general.encendidas} onChange={(v) => poner({ inteligentes: v })} />
        {fila("endOfDay", ta.sinAnotar, (x) => ta.sinAnotarDetalle(horaEnTexto(x.hora * 60 + x.minuto)))}
      </Grupo>
      <Grupo id="av-prestamos">
        <Interruptor etiqueta={ta.prestamos} nota={ta.prestamosDetalle} valor={a.prestamos} disabled={apagado} onChange={(v) => poner({ prestamos: v })} />
      </Grupo>
      <Grupo id="av-silencio" titulo={ta.silencio} pie={encendido ? ta.silencioPie : null}>
        <Interruptor etiqueta={ta.silencioRango(horaEnTexto(desde), horaEnTexto(hasta))} nota={ta.silencioDetalle(horaEnTexto(hasta))} valor={encendido} disabled={apagado} onChange={(v) => silencio({ encendido: v })} />
        {encendido ? (
          <div className="fm-campo av-horas">
            <Hora etiqueta={ta.silencioDesde} minuto={desde} disabled={apagado} onChange={(v) => silencio({ desde: v })} />
            <Hora etiqueta={ta.silencioHasta} minuto={hasta} disabled={apagado} onChange={(v) => silencio({ hasta: v })} />
          </div>
        ) : null}
      </Grupo>
      {children(apagado)}
      <p className="aj-pie cat-nota">{tc.alertas.nota}</p>
    </>
  );
}
