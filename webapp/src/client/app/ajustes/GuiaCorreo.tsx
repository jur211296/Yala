/**
 * Cómo reenviar los correos, por proveedor (YAL-884, BAN-52): Gmail, Outlook o iCloud con los pasos del iPhone
 * (`IntegracionesGuias24`), el botón que abre cada uno donde se configura, la confirmación de Gmail, que se busca sola, y la guía de la
 * web. Los pasos hablan del remitente y no solo del banco: se repite por cada correo que se quiera leer, también el de otra persona.
 */
import { useEffect, useId, useState, type ReactNode } from "react";
import { Copy, ExternalLink, TriangleAlert } from "lucide-react";
import { tCorreo as tc } from "../../i18n/areas/correoAlertas";
import { tIntegraciones as ti } from "../../i18n/areas/integraciones";
import type { EstadoCorreo } from "../api";
import { Segmentos } from "../formulario";
import { enlaceDelProveedor, type Proveedor } from "./proveedorDeCorreo";
import { GuiaPublica } from "./TuIA";

const I = { "aria-hidden": true, focusable: false } as const;
const NOMBRE: Record<Proveedor, string> = { gmail: "Gmail", outlook: "Outlook", icloud: "iCloud Mail" };
/** Cada cuánto se busca la confirmación de Gmail y durante cuánto, como en la app. */
const CADA_MS = 8000;
const HASTA_MS = 120_000;

function Paso({ titulo, texto, children }: { titulo: string; texto?: string; children?: ReactNode }) {
  return (
    <li>
      <b>{titulo}</b>
      {texto ? <span>{texto}</span> : null}
      {children}
    </li>
  );
}

/** La confirmación de Gmail: el código, el enlace o, mientras no llega, la búsqueda. */
function ConfirmarGmail({ correo, recargar, onCopiar }: { correo: EstadoCorreo; recargar: () => Promise<boolean>; onCopiar: (texto: string) => void }) {
  const [vuelta, setVuelta] = useState(0);
  const [fase, setFase] = useState<"buscando" | "no-llego" | "sin-conexion">("buscando");
  const espera = !correo.gmailCodigo && !correo.gmailEnlace && !correo.ultimaRecepcionMs;
  useEffect(() => {
    if (!espera) return;
    setFase("buscando");
    const hasta = Date.now() + HASTA_MS;
    let fallo = false;
    const id = setInterval(() => {
      if (Date.now() >= hasta) {
        clearInterval(id);
        setFase(fallo ? "sin-conexion" : "no-llego");
      } else if (document.visibilityState === "visible") void recargar().then((ok) => (fallo = !ok));
    }, CADA_MS);
    return () => clearInterval(id);
  }, [espera, vuelta, recargar]);
  if (correo.gmailCodigo) {
    const { codigo } = correo.gmailCodigo;
    return (
      <>
        <span className="co-pre">{tc.correo.codigo(codigo)}</span>
        <button className="btn-s" type="button" onClick={() => onCopiar(codigo)}>
          <Copy {...I} />
          {tc.correo.copiarCodigo}
        </button>
      </>
    );
  }
  if (correo.gmailEnlace)
    return (
      <a className="btn-p" href={correo.gmailEnlace.url} target="_blank" rel="noopener noreferrer">
        <ExternalLink {...I} />
        {tc.correo.confirmarEnGoogle}
      </a>
    );
  if (!espera) return <span>{ti.gmailLlega}</span>;
  return (
    <>
      <span role="status">{fase === "buscando" ? ti.buscandoGmail : fase === "no-llego" ? ti.noLlego : ti.sinConexion}</span>
      {fase === "buscando" ? null : (
        <button
          className="btn-s"
          type="button"
          onClick={() => {
            setVuelta((v) => v + 1);
            void recargar();
          }}
        >
          {ti.buscarAhora}
        </button>
      )}
    </>
  );
}

export function GuiaCorreo({ correo, recargar, onCopiar }: { correo: EstadoCorreo; /** `false`: no se pudo mirar. */ recargar: () => Promise<boolean>; onCopiar: (texto: string) => void }) {
  const uid = useId();
  const [cual, setCual] = useState<Proveedor>("gmail");
  const [cuenta, setCuenta] = useState("");
  const abrir = (
    <a className="btn-s" href={enlaceDelProveedor(cual, cuenta)} target="_blank" rel="noopener noreferrer">
      <ExternalLink {...I} />
      {ti.abrir(NOMBRE[cual])}
    </a>
  );
  return (
    <>
      <section className="co-bloque" aria-labelledby={`${uid}-g`}>
        <h3 className="aj-h" id={`${uid}-g`}>
          {tc.correo.guias}
        </h3>
        <div className="aj-grupo co-guia">
          <Segmentos etiqueta={ti.queCorreo} opciones={(Object.keys(NOMBRE) as Proveedor[]).map((v) => ({ v, texto: NOMBRE[v] }))} valor={cual} onChange={setCual} />
          <ol className="in-guia-pasos">
            <Paso titulo={ti.remitentes} texto={ti.remitentesTexto} />
            <Paso titulo={ti.direccion} texto={ti.direccionTexto(NOMBRE[cual])}>
              <button className="btn-s" type="button" onClick={() => onCopiar(correo.direccion ?? "")}>
                <Copy {...I} />
                {tc.correo.copiar}
              </button>
            </Paso>
            {cual === "gmail" ? (
              <>
                <Paso titulo={ti.gmailReenvio} texto={ti.gmailReenvioTexto}>
                  <label className="in-gmail">
                    {ti.gmailCuenta}
                    <input type="email" value={cuenta} placeholder={ti.gmailEjemplo} autoComplete="email" spellCheck={false} onChange={(e) => setCuenta(e.target.value)} />
                  </label>
                  {abrir}
                  <span className="in-ojo">
                    <TriangleAlert {...I} />
                    <span>{ti.gmailOjo}</span>
                  </span>
                </Paso>
                <Paso titulo={ti.gmailConfirmar} texto={ti.gmailConfirmarTexto}>
                  <ConfirmarGmail correo={correo} recargar={recargar} onCopiar={onCopiar} />
                </Paso>
                <Paso titulo={ti.gmailFiltro} texto={ti.gmailFiltroTexto} />
              </>
            ) : cual === "outlook" ? (
              <>
                <Paso titulo={ti.outlookAbrir} texto={ti.outlookAbrirTexto}>
                  {abrir}
                </Paso>
                <Paso titulo={ti.outlookRegla} texto={ti.outlookReglaTexto} />
              </>
            ) : (
              <>
                <Paso titulo={ti.icloudAbrir} texto={ti.icloudAbrirTexto}>
                  {abrir}
                </Paso>
                <Paso titulo={ti.icloudRegla} texto={ti.icloudReglaTexto} />
              </>
            )}
            <Paso titulo={ti.espera} texto={ti.esperaTexto} />
          </ol>
          <p>{tc.correo.garantia}</p>
        </div>
        <p className="aj-pie">{tc.correo.privacidad}</p>
      </section>
      <GuiaPublica guia="correos" />
    </>
  );
}
