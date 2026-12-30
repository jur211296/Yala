/**
 * El logo de un pago (PAGO-25), como en el iPhone: tu foto, el que elegiste o el que casa con su nombre. Sin ninguno, `children`: el
 * ícono de su subcategoría. El catálogo es el de la app (`MerchantCatalog.json`) y llega aparte, la primera vez que hace falta.
 */
import { useEffect, useState, type ReactNode } from "react";
import { armarBanco, logoDePago, type Banco, type Comercio, type Logo } from "./comercios";
import "./logos.css";

declare const __LOGOS_DE_COMERCIO__: string | undefined;
const CARPETA = typeof __LOGOS_DE_COMERCIO__ === "string" ? __LOGOS_DE_COMERCIO__ : "/";

let banco: Banco | null = null;
let carga: Promise<Banco> | null = null;
export function cargarBanco(): Promise<Banco> {
  carga ??= import("../../../../../Yala/App/Logic/MerchantLogos/MerchantCatalog.json").then(
    (m) => (banco = armarBanco(m.default as readonly Comercio[])),
    (err: unknown) => {
      carga = null;
      throw err;
    },
  );
  return carga;
}

/** El catálogo, o `null` mientras llega (o si no llegó: el pago sale con su ícono). */
export function useBanco(): Banco | null {
  const [b, setB] = useState(banco);
  useEffect(() => {
    if (b) return;
    let vivo = true;
    cargarBanco().then(
      (x) => vivo && setB(x),
      () => undefined,
    );
    return () => {
      vivo = false;
    };
  }, [b]);
  return b;
}

const urlDeFoto = (ref: string) => `/api/pagos/foto?ref=${encodeURIComponent(ref)}`;

/** El círculo de un comercio: su imagen y, si no tiene o no cargó, sus iniciales en su color. */
export function CirculoDeLogo({ logo, clase = "" }: { logo: Logo; clase?: string }) {
  const [rota, setRota] = useState(false);
  useEffect(() => setRota(false), [logo.id]);
  if (logo.imagen && !rota)
    return (
      <span className={`circ logo-c ${clase}`} aria-hidden="true">
        <img src={`${CARPETA}${logo.imagen}.png`} alt="" width={120} height={120} loading="lazy" decoding="async" onError={() => setRota(true)} />
      </span>
    );
  return (
    <span className={`circ logo-i ${clase}`} style={{ background: logo.color }} aria-hidden="true">
      {logo.iniciales}
    </span>
  );
}

export function CirculoDeFoto({ src, clase = "", children = null }: { src: string; clase?: string; children?: ReactNode }) {
  const [rota, setRota] = useState(false);
  useEffect(() => setRota(false), [src]);
  if (rota) return children;
  return (
    <span className={`circ logo-c ${clase}`} aria-hidden="true">
      <img src={src} alt="" width={256} height={256} decoding="async" onError={() => setRota(true)} />
    </span>
  );
}

export function LogoDePago({ nombre, logo, foto, clase, children }: { nombre: string; logo?: string | null; foto?: string | null; clase?: string; children: ReactNode }) {
  const b = useBanco();
  if (foto) return <CirculoDeFoto src={urlDeFoto(foto)} clase={clase}>{children}</CirculoDeFoto>;
  const l = b ? logoDePago(b, logo, nombre) : null;
  return l ? <CirculoDeLogo logo={l} clase={clase} /> : children;
}

export { urlDeFoto };
