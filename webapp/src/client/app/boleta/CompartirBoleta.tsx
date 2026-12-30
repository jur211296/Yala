/**
 * La imagen del reparto para compartir (paridad, NUEVO-55), como «Compartir resumen» de un grupo: se dibuja en un `<canvas>`
 * y no sale del navegador hasta que la persona la comparte o la descarga. Resumen o con el detalle de cada quien.
 */
import { useEffect, useMemo, useState } from "react";
import { Copy, Download, Share2, X } from "lucide-react";
import { texts } from "../../i18n";
import { tGrupoEst as te } from "../../i18n/areas/grupo-estadisticas";
import { tBoleta as tb } from "../../i18n/areas/grupos";
import { TONOS } from "../Avatar";
import { archivoDelGrupo, descargarArchivo } from "../GrupoEstadisticas";
import { Hoja } from "../Hoja";
import { textoDeBoleta, type ContenidoDeBoleta } from "./contenido";
import "../grupo-estadisticas.css";

const t = texts();

const ANCHO = 1080;
const M = 64;
const FUENTE = `system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`;
/** Los del tema claro (`styles.css`): la imagen sale igual en cualquier tema. */
const COLOR = { fondo: "#F4F4F6", tarjeta: "#FFFFFF", tinta: "#111114", gris: "#62626D", raya: "#E4E4EA", acento: "#6D28D9", acentoSuave: "#EFE8FD" };
const ALTO_MAX = 12_000;

function cabe(ctx: CanvasRenderingContext2D, texto: string, ancho: number): string {
  if (ctx.measureText(texto).width <= ancho) return texto;
  let s = [...texto];
  while (s.length > 1 && ctx.measureText(`${s.join("")}…`).width > ancho) s = s.slice(0, -1);
  return `${s.join("")}…`;
}

const iniciales = (nombre: string) =>
  nombre
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((w) => [...w][0]!)
    .join("")
    .toUpperCase() || "?";

/** Dibuja la tarjeta y devuelve su alto. Con `ctx` nulo solo mide, como la imagen de un grupo. */
function dibujar(ctx: CanvasRenderingContext2D | null, medir: CanvasRenderingContext2D, c: ContenidoDeBoleta, conDetalle: boolean): number {
  const x0 = M + 40;
  const x1 = ANCHO - M - 40;
  const fuente = (peso: number, tam: number) => {
    const f = `${peso} ${tam}px ${FUENTE}`;
    medir.font = f;
    if (ctx) ctx.font = f;
  };
  const texto = (s: string, x: number, y: number, color: string, alinear: CanvasTextAlign = "left") => {
    if (!ctx) return;
    ctx.fillStyle = color;
    ctx.textAlign = alinear;
    ctx.fillText(s, x, y);
  };
  const caja = (x: number, y: number, ancho: number, alto: number, radio: number, color: string) => {
    if (!ctx) return;
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.roundRect(x, y, ancho, alto, radio);
    ctx.fill();
  };
  if (ctx) {
    ctx.fillStyle = COLOR.fondo;
    ctx.fillRect(0, 0, ANCHO, ctx.canvas.height);
    ctx.fillStyle = COLOR.acento;
    ctx.fillRect(0, 0, ANCHO, 12);
  }
  let y = M;
  fuente(700, 40);
  y += 44;
  texto(cabe(medir, c.titulo, ANCHO - 2 * M), M, y, COLOR.tinta);
  fuente(500, 28);
  y += 42;
  texto(c.fecha, M, y, COLOR.gris);
  // La cifra que importa: cuánto le deben a quien pagó.
  fuente(600, 36);
  y += 78;
  texto(cabe(medir, c.titular, ANCHO - 2 * M), M, y, COLOR.tinta);
  fuente(800, 92);
  y += 100;
  texto(c.titularImporte, M, y, COLOR.tinta);
  fuente(500, 28);
  y += 50;
  texto(cabe(medir, c.pie, ANCHO - 2 * M), M, y, COLOR.gris);
  y += 44;

  const FILA = 104;
  const RENGLON = 42;
  const tarjetas = conDetalle ? c.personas.map((p) => [p]) : [c.personas];
  for (const grupo of tarjetas) {
    const renglones = conDetalle ? grupo[0]!.renglones.length : 0;
    const alto = 20 + grupo.length * FILA + (renglones ? renglones * RENGLON + 16 : 0);
    caja(M, y, ANCHO - 2 * M, alto, 32, COLOR.tarjeta);
    y += 10;
    grupo.forEach((p, i) => {
      const medio = y + FILA / 2;
      if (i > 0 && ctx) {
        ctx.fillStyle = COLOR.raya;
        ctx.fillRect(x0 + 84, y, x1 - x0 - 84, 2);
      }
      if (ctx) {
        ctx.fillStyle = TONOS[p.tono % TONOS.length]!;
        ctx.beginPath();
        ctx.arc(x0 + 30, medio, 30, 0, Math.PI * 2);
        ctx.fill();
      }
      fuente(700, 24);
      texto(iniciales(p.nombre), x0 + 30, medio + 9, "#FFFFFF", "center");
      fuente(700, 36);
      const ancho = medir.measureText(p.importe).width;
      texto(p.importe, x1, medio + 13, COLOR.tinta, "right");
      const libre = x1 - x0 - 84 - ancho - 24;
      texto(cabe(medir, p.nombre, libre), x0 + 84, medio + (p.pago ? -6 : 13), COLOR.tinta);
      if (p.pago) {
        fuente(600, 22);
        const marca = cabe(medir, tb.pagoSuParte, libre - 24);
        caja(x0 + 84, medio + 8, medir.measureText(marca).width + 24, 34, 17, COLOR.acentoSuave);
        texto(marca, x0 + 96, medio + 32, COLOR.acento);
      }
      y += FILA;
    });
    if (renglones) {
      for (const r of grupo[0]!.renglones) {
        fuente(600, 26);
        const ancho = medir.measureText(r.importe).width;
        texto(r.importe, x1, y + 28, COLOR.tinta, "right");
        fuente(500, 26);
        texto(cabe(medir, r.texto, x1 - x0 - 84 - ancho - 24), x0 + 84, y + 28, COLOR.gris);
        y += RENGLON;
      }
      y += 16;
    }
    y += 10 + 20;
  }
  y += 40;
  fuente(700, 28);
  texto(tb.hechoCon, ANCHO / 2, y, COLOR.tinta, "center");
  fuente(500, 24);
  y += 36;
  texto(tb.hechoConPie, ANCHO / 2, y, COLOR.gris, "center");
  return y + M;
}

function armarImagen(c: ContenidoDeBoleta, conDetalle: boolean): Promise<Blob | null> {
  const lienzo = document.createElement("canvas");
  lienzo.width = ANCHO;
  lienzo.height = 10;
  const medir = lienzo.getContext("2d");
  if (!medir || typeof medir.roundRect !== "function") return Promise.resolve(null);
  lienzo.height = Math.min(ALTO_MAX, Math.ceil(dibujar(null, medir, c, conDetalle)));
  const ctx = lienzo.getContext("2d");
  if (!ctx) return Promise.resolve(null);
  dibujar(ctx, ctx, c, conDetalle);
  return new Promise((ok) => lienzo.toBlob((b) => ok(b), "image/png"));
}

/**
 * `contenido` recibe el nombre con que sale quien la envía: si la cuenta no lo sabe (`miNombre` vacío), se escribe aquí
 * antes de armar nada.
 */
export function CompartirBoleta({ contenido, miNombre, onClose }: { contenido: (miNombre: string) => ContenidoDeBoleta | null; miNombre: string; onClose: () => void }) {
  const [nombre, setNombre] = useState(miNombre.trim().slice(0, 24));
  const [conDetalle, setConDetalle] = useState(false);
  const [imagen, setImagen] = useState<{ blob: Blob; url: string } | null>(null);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [copiado, setCopiado] = useState(false);
  const mio = nombre.replace(/\s+/g, " ").trim();
  const c = useMemo(() => (mio ? contenido(mio) : null), [mio, contenido]);
  const texto = useMemo(() => (c ? textoDeBoleta(c, conDetalle, tb) : ""), [c, conDetalle]);

  useEffect(() => {
    setImagen(null);
    setCopiado(false);
    if (!c) return;
    let vivo = true;
    let url: string | null = null;
    setFallo(false);
    // Se espera a que deje de escribir su nombre: cada letra armaría otra imagen.
    const cuando = window.setTimeout(() => {
      armarImagen(c, conDetalle)
        .then((blob) => {
          if (!vivo) return;
          if (!blob) return setFallo(true);
          url = URL.createObjectURL(blob);
          setImagen({ blob, url });
        })
        .catch(() => vivo && setFallo(true));
    }, 150);
    return () => {
      vivo = false;
      window.clearTimeout(cuando);
      if (url) URL.revokeObjectURL(url);
    };
  }, [c, conDetalle, intento]);

  const archivo = archivoDelGrupo(c?.titulo ?? tb.boleta, "png");
  const compartible = imagen && typeof navigator.canShare === "function" ? new File([imagen.blob], archivo, { type: "image/png" }) : null;
  const puedeCompartir = !!compartible && navigator.canShare({ files: [compartible] });

  return (
    <Hoja className="det-sheet gres" etiqueta={tb.imagen} onClose={onClose}>
      <div className="det-h">
        <h2>{tb.imagen}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <label className="fld">
        <span>{tb.tuNombre}</span>
        <input value={nombre} onChange={(e) => setNombre(e.target.value)} placeholder={tb.tuNombrePh} maxLength={24} autoComplete="name" />
      </label>
      <div className="psegs" role="group" aria-label={tb.imagenQue}>
        {[false, true].map((d) => (
          <button key={String(d)} type="button" className={`pseg${conDetalle === d ? " prim" : ""}`} aria-pressed={conDetalle === d} onClick={() => setConDetalle(d)}>
            {d ? tb.imagenDetalle : tb.imagenResumen}
          </button>
        ))}
      </div>
      {c ? (
        <>
          <div className="gres-img">
            {imagen ? (
              // Lo que dice la imagen está entero en el texto de abajo: los lectores de pantalla lo leen ahí.
              <img src={imagen.url} alt={tb.imagen} />
            ) : fallo ? (
              <div className="gres-fallo" role="alert">
                <p>{tb.noImagen}</p>
                <button className="btn-s" type="button" onClick={() => setIntento((n) => n + 1)}>
                  {t.app.reintentar}
                </button>
              </div>
            ) : (
              <div className="sk gres-sk" aria-busy="true" />
            )}
          </div>
          <div className="gres-acc">
            {puedeCompartir ? (
              <button className="btn-p" type="button" onClick={() => void navigator.share({ files: [compartible!], title: c.titulo }).catch(() => undefined)}>
                <Share2 aria-hidden={true} focusable={false} />
                {tb.compartirImagen}
              </button>
            ) : null}
            <button className="btn-s" type="button" disabled={!imagen} onClick={() => imagen && descargarArchivo(archivo, imagen.blob, "image/png")}>
              <Download aria-hidden={true} focusable={false} />
              {te.descargarImagen}
            </button>
            <button
              className="btn-s"
              type="button"
              onClick={() =>
                navigator.clipboard?.writeText(texto).then(
                  () => setCopiado(true),
                  () => setCopiado(false),
                )
              }
            >
              <Copy aria-hidden={true} focusable={false} />
              {copiado ? t.grp.copiado : te.copiarTexto}
            </button>
          </div>
          <pre className="gres-texto">{texto}</pre>
        </>
      ) : null}
    </Hoja>
  );
}
