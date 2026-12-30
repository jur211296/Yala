/**
 * «Otras divisas» de una tarjeta (CTA-22), como `AccountLinesSection` y `AccountLineSheets` de la app: añadir una línea, vincular una
 * cuenta que ya existe o desvincularla. Cada acción se guarda sola, sin esperar al «Guardar» de la hoja: es lo que hace la app, y
 * ninguna cambia un registro. Eliminar una línea sigue abajo, en «Eliminar la línea en USD».
 */
import { useId, useState, type ReactNode } from "react";
import { Link2, Plus, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tCuentas } from "../../i18n/areas/cuentas";
import { conTexto } from "../../i18n/areas/flujo-linea";
import { tTarjetas } from "../../i18n/areas/tarjetas";
import { nombreDeLinea } from "../../../worker/lecturas/lineasDeTarjeta";
import { leerSaldo } from "../alta";
import { anadirLinea, separarLinea, vincularLinea, type CuentaEditable } from "../api";
import { leerDeuda } from "../cuentaLogica";
import { named } from "../format";
import { Campo, Campos, textoDeFallo } from "../formulario";
import { Hoja } from "../Hoja";
import { usePreferencias } from "../preferencias";
import { OpcionesDeMoneda } from "./SelectorMoneda";
import "./tarjeta.css";

const t = texts();
const tl = tTarjetas.lineas;
const f = tCuentas.form;

const motivoDe = (m: string | null, divisa: string): string | null =>
  m === null ? null : m === "misma_divisa" ? tl.mismaDivisa : m === "tiene_lineas" ? tl.tieneLineas : m === "divisa_ocupada" ? conTexto(tl.ocupada, divisa) : tl.otro;

function HojaCorta({ titulo, onCerrar, onEnviar, children }: { titulo: string; onCerrar: () => void; onEnviar?: () => void; children: ReactNode }) {
  const uid = useId();
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={uid} onClose={onCerrar} onSubmit={onEnviar}>
      <div className="det-h">
        <h2 id={uid}>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">{children}</div>
    </Hoja>
  );
}

/** «Nueva línea»: la divisa y, si se sabe, lo que se debe o se tiene en ella. Con «Solo gastos» no se pregunta: nace en 0. */
export function HojaNuevaLinea({ tarjeta, ocupadas, usados, onCerrar, onHecho }: { tarjeta: { id: string; nombre: string; esTarjeta: boolean }; ocupadas: readonly string[]; usados: readonly string[]; onCerrar: () => void; onHecho: (saldoGuardado: boolean) => void }) {
  const uid = useId();
  const { soloGastos, divisasSecundarias, divisa: principal } = usePreferencias();
  const suyas = [...(principal ? [principal] : []), ...divisasSecundarias, "USD", "EUR"].filter((d) => !ocupadas.includes(d));
  const [divisa, setDivisa] = useState(suyas[0] ?? "USD");
  const [saldo, setSaldo] = useState("");
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const leido = (tarjeta.esTarjeta ? leerDeuda : leerSaldo)(saldo);
  const anadir = async () => {
    if (ocupado) return;
    if (leido === null) return setError(f.saldoMalo);
    setOcupado(true);
    setError(null);
    try {
      const r = await anadirLinea(tarjeta.id, divisa, soloGastos ? 0 : leido, lang());
      onHecho(r.saldo !== "no_guardado");
    } catch (err) {
      setError(textoDeFallo(err, { divisa_ocupada: conTexto(tl.ocupada, divisa), saldo: f.saldoMalo, nombre: f.errores.nombre }));
      setOcupado(false);
    }
  };
  return (
    <HojaCorta titulo={tl.nueva} onCerrar={onCerrar} onEnviar={() => void anadir()}>
      <Campos>
        <Campo etiqueta={f.moneda} htmlFor={`${uid}-d`}>
          <select id={`${uid}-d`} value={divisa} onChange={(e) => setDivisa(e.target.value)}>
            <OpcionesDeMoneda apagadas={ocupadas} />
          </select>
        </Campo>
        {soloGastos ? null : (
          <Campo etiqueta={tarjeta.esTarjeta ? f.debesHoy : tl.saldo} htmlFor={`${uid}-s`} columna={tarjeta.esTarjeta}>
            <input id={`${uid}-s`} inputMode="decimal" value={saldo} placeholder="0" autoComplete="off" aria-invalid={leido === null} onChange={(e) => setSaldo(e.target.value)} />
          </Campo>
        )}
      </Campos>
      <p className="fm-nota">{conTexto(tl.nuevaNota, nombreDeLinea(tarjeta.nombre.trim(), divisa, usados))}</p>
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={onCerrar}>
          {f.cancelar}
        </button>
        <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
          {ocupado ? f.guardando : tl.anadir}
        </button>
      </div>
    </HojaCorta>
  );
}

function HojaVincular({ tarjeta, candidatas, onCerrar, onHecho }: { tarjeta: { id: string; nombre: string }; candidatas: CuentaEditable["divisas"]["candidatas"]; onCerrar: () => void; onHecho: () => void }) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const vincular = async (c: (typeof candidatas)[number]) => {
    setOcupado(true);
    setError(null);
    try {
      await vincularLinea(tarjeta.id, c.id);
      onHecho();
    } catch (err) {
      setError(textoDeFallo(err, { misma_divisa: tl.mismaDivisa, tiene_lineas: tl.tieneLineas, divisa_ocupada: conTexto(tl.ocupada, c.divisa), otro: tl.otro }));
      setOcupado(false);
    }
  };
  return (
    <HojaCorta titulo={tl.vincularTitulo} onCerrar={onCerrar}>
      {candidatas.length === 0 ? (
        <p className="empty">{tl.sinCandidatas}</p>
      ) : (
        <>
          <p className="tj-nota">{conTexto(tl.vincularNota, tarjeta.nombre)}</p>
          <div className="cta-formas">
            {candidatas.map((c) => (
              <button key={c.id} className="cta-forma" type="button" disabled={ocupado || c.motivo !== null} onClick={() => void vincular(c)}>
                <Link2 aria-hidden={true} focusable={false} />
                <span>
                  <b>{named(c.nombre)}</b>
                  <small>{motivoDe(c.motivo, c.divisa) ?? c.divisa}</small>
                </span>
              </button>
            ))}
          </div>
        </>
      )}
      {error ? (
        <p className="fm-error" role="alert">
          {error}
        </p>
      ) : null}
    </HojaCorta>
  );
}

/** El bloque dentro de «Editar cuenta». `onCambio`: algo se guardó y la cuenta se vuelve a leer. */
export function OtrasDivisas({ cuenta, esTarjeta, onCambio }: { cuenta: CuentaEditable; esTarjeta: boolean; onCambio: (mensaje?: string) => void }) {
  const { divisas: d } = cuenta;
  const [hoja, setHoja] = useState<"anadir" | "vincular" | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const separar = async (id: string) => {
    setOcupado(true);
    setError(null);
    try {
      await separarLinea(id);
      onCambio();
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  const fallo = error ? (
    <p className="fm-error" role="alert">
      {error}
    </p>
  ) : null;
  if (d.linea_de || d.rota) {
    return (
      <Campos titulo={tl.titulo}>
        <div className="fm-campo fm-col">
          <p className="tj-nota">{d.linea_de ? conTexto(tl.esLinea, cuenta.divisa, d.linea_de.nombre) : tl.rota}</p>
          <button className="tj-enlace" type="button" disabled={ocupado} onClick={() => void separar(cuenta.id)}>
            {tl.separar}
          </button>
          <p className="tj-nota">{tl.separarNota}</p>
          {fallo}
        </div>
      </Campos>
    );
  }
  // Una cuenta que no es tarjeta solo lo enseña si ya tiene líneas (`AccountFormView.showsLinesSection`).
  if (!d.puede || (!esTarjeta && d.lineas.length === 0)) return null;
  const usados = [cuenta.nombre, ...d.lineas.map((l) => l.nombre), ...d.candidatas.map((l) => l.nombre)];
  return (
    <>
      <Campos titulo={tl.titulo}>
        {d.lineas.length > 0 ? (
          <ul className="tj-divisas">
            {d.lineas.map((l) => (
              <li key={l.id}>
                <span>
                  {l.divisa}
                  <small>{named(l.nombre)}</small>
                </span>
                <button className="tj-enlace" type="button" disabled={ocupado} aria-label={`${tl.separar}: ${l.divisa}`} onClick={() => void separar(l.id)}>
                  {tl.separar}
                </button>
              </li>
            ))}
          </ul>
        ) : null}
        <div className="fm-campo fm-col">
          <div className="tj-botones">
            <button className="btn-s" type="button" onClick={() => setHoja("anadir")}>
              <Plus aria-hidden={true} focusable={false} />
              {tl.anadir}
            </button>
            <button className="btn-s" type="button" onClick={() => setHoja("vincular")}>
              <Link2 aria-hidden={true} focusable={false} />
              {tl.vincular}
            </button>
          </div>
          {fallo}
        </div>
      </Campos>
      <p className="fm-nota">{tl.nota}</p>
      {hoja === "anadir" ? (
        <HojaNuevaLinea
          tarjeta={{ id: cuenta.id, nombre: cuenta.nombre, esTarjeta }}
          ocupadas={d.ocupadas}
          usados={usados}
          onCerrar={() => setHoja(null)}
          onHecho={(bien) => {
            setHoja(null);
            onCambio(bien ? undefined : f.creadaSinSaldo);
          }}
        />
      ) : null}
      {hoja === "vincular" ? (
        <HojaVincular
          tarjeta={cuenta}
          candidatas={d.candidatas}
          onCerrar={() => setHoja(null)}
          onHecho={() => {
            setHoja(null);
            onCambio();
          }}
        />
      ) : null}
    </>
  );
}

/** Al crear una tarjeta: «Tu cuenta puede tener más de una divisa» (`AccountLineOfferSheet`). */
export function OfrecerLinea({ tarjeta, onListo }: { tarjeta: { id: string; nombre: string; divisa: string }; onListo: (cambio: boolean) => void }) {
  const [anadiendo, setAnadiendo] = useState(false);
  if (anadiendo) return <HojaNuevaLinea tarjeta={{ ...tarjeta, esTarjeta: true }} ocupadas={[tarjeta.divisa]} usados={[tarjeta.nombre]} onCerrar={() => onListo(false)} onHecho={() => onListo(true)} />;
  return (
    <HojaCorta titulo={tl.ofrecer} onCerrar={() => onListo(false)}>
      <p className="tj-nota">{conTexto(tl.ofrecerNota, tarjeta.nombre)}</p>
      <div className="fm-acciones">
        <button className="btn-s" type="button" onClick={() => onListo(false)}>
          {tl.ahoraNo}
        </button>
        <button className="btn-p" type="button" onClick={() => setAnadiendo(true)}>
          {tl.anadir}
        </button>
      </div>
    </HojaCorta>
  );
}
