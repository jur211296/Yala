/**
 * El candado de Yala Pro lleva al iPhone (YAL-638). La web no vende Pro: se activa en la app. Este bloque da el camino.
 *
 * - En una computadora, un código QR con el enlace universal de Pro: la cámara del iPhone lo lee y abre la página de
 *   Pro en la app (o, sin la app, la página `yala-app.pe/pro`, que manda a la App Store).
 * - En un celular, un botón con ese mismo enlace.
 *
 * Se pintan los dos y el CSS elige (`candado-pro.css`): QR con puntero fino y pantalla ancha; botón en pantallas táctiles
 * o estrechas. Así no se lee el user agent y una ventana estrecha en la computadora no enseña un QR que no cabe.
 *
 * Antes del camino va lo que se compra (YAL-860): la oferta de hoy con su último día, si te toca una, y la tabla «Qué incluye
 * Yala Pro», plegada para no empujar el botón fuera de la pantalla; `abierta` la enseña desplegada (Ajustes).
 *
 * `onCerrar` añade «Ahora no» (donde antes había «Entendido»). `compacto` es para una línea dentro de una hoja (Salud
 * financiera, Ajustes): QR más pequeño y al lado del texto.
 */
import { useMemo } from "react";
import qrcode from "qrcode-generator";
import { OfertaDePro, QueIncluyePro } from "../PlanGratis/TablaPro";
import { tCandadoPro } from "./textos";
import "./candado-pro.css";

/** El enlace universal de Yala Pro: lo declara el AASA del sitio (`/pro`) y lo reconoce la app. */
export const ENLACE_PRO_IPHONE = "https://yala-app.pe/pro";

/** El QR como SVG, un `path` por módulo oscuro, sobre su cuadro blanco (se lee igual en claro y en oscuro). */
function QrPro({ texto }: { texto: string }) {
  const { lado, d } = useMemo(() => {
    const qr = qrcode(0, "M");
    qr.addData(texto);
    qr.make();
    const n = qr.getModuleCount();
    let path = "";
    for (let r = 0; r < n; r++) for (let c = 0; c < n; c++) if (qr.isDark(r, c)) path += `M${c + 2} ${r + 2}h1v1h-1z`;
    return { lado: n + 4, d: path };
  }, [texto]);
  return (
    <svg className="cpi-codigo" viewBox={`0 0 ${lado} ${lado}`} role="img" aria-label={tCandadoPro.qrAlt} shapeRendering="crispEdges">
      <rect width={lado} height={lado} fill="#fff" />
      <path d={d} fill="#111" />
    </svg>
  );
}

export function CandadoProIPhone({ onCerrar, compacto = false, abierta = false }: { onCerrar?: () => void; compacto?: boolean; abierta?: boolean }) {
  return (
    <div className={`cpi${compacto ? " cpi-compacto" : ""}`}>
      <OfertaDePro />
      <QueIncluyePro abierta={abierta} />
      <div className="cpi-qr">
        <QrPro texto={ENLACE_PRO_IPHONE} />
        <div className="cpi-qr-txt">
          <b>{tCandadoPro.qrTitulo}</b>
          <span>{tCandadoPro.qrTexto}</span>
        </div>
      </div>
      <a className="btn-p cpi-boton" href={ENLACE_PRO_IPHONE}>
        {tCandadoPro.boton}
      </a>
      {onCerrar ? (
        <button className="btn-s cpi-cerrar" type="button" onClick={onCerrar}>
          {tCandadoPro.ahoraNo}
        </button>
      ) : null}
    </div>
  );
}
