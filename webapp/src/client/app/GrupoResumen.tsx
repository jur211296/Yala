/**
 * «Compartir resumen» de un grupo (lote 20 de la auditoría del 16-dic-2026): la `GroupShareableSummarySheet` de la app.
 * Una imagen con el total, quién pagó qué y los pagos para quedar a mano, por divisa y con todo el historial, y el mismo
 * contenido como texto para pegarlo en un chat.
 *
 * Todo se arma en el navegador: la imagen se dibuja en un `<canvas>` y no sale de la página hasta que la persona la
 * descarga o la comparte. Las cifras las calcula el servidor (`resumenDeGrupo`, el port de `GroupShareableSummaryLogic`).
 *
 * Habla del grupo en tercera persona: los nombres van tal cual, sin «Tú», porque se manda al chat del grupo y ahí «Tú»
 * no identifica a nadie.
 */
import { useEffect, useMemo, useState } from "react";
import { Copy, Download, Share2, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { tGrupoEst as te } from "../i18n/areas/grupo-estadisticas";
import { textoDelResumen, type ResumenDeGrupo } from "../../worker/lecturas/grupoEstadisticas";
import { moneyCompleto } from "./format";
import { Hoja } from "./Hoja";
import { archivoDelGrupo, descargarArchivo } from "./GrupoEstadisticas";
import "./grupo-estadisticas.css";

const t = texts();

function nombreDe(n: string): string {
  if (n === "__deleted_user__") return t.grp.usuarioEliminado;
  return n || te.sinNombre;
}

const dinero = (importe: number, divisa: string, aproximado: boolean) => `${aproximado ? "≈ " : ""}${moneyCompleto(importe, divisa)}`;

export function textoDeResumen(nombreGrupo: string, fecha: string, r: ResumenDeGrupo): string {
  return textoDelResumen(nombreGrupo, fecha, r, {
    totalGastado: te.resumenTotal,
    pago: te.pago,
    leTocaba: te.leTocaba,
    paraQuedarAMano: te.paraQuedarAMano,
    todoSaldado: te.todoSaldado,
    sinNombre: te.sinNombre,
    hechoCon: te.hechoCon,
    nombre: nombreDe,
    dinero,
  });
}

// ─── La imagen ─────────────────────────────────────────────────────────────────────────────────────────────────

const ANCHO = 1080;
const M = 64;
const FUENTE = `system-ui, -apple-system, "Segoe UI", Roboto, sans-serif`;
/** Los del tema claro (`styles.css`): la imagen sale igual en cualquier tema. */
const COLOR = { fondo: "#F4F4F6", tarjeta: "#FFFFFF", tinta: "#111114", gris: "#62626D", ok: "#0F7A80" };

/** Recorta un texto con «…» hasta que quepa. */
function cabe(ctx: CanvasRenderingContext2D, texto: string, ancho: number): string {
  if (ctx.measureText(texto).width <= ancho) return texto;
  let s = texto;
  while (s.length > 1 && ctx.measureText(`${s}…`).width > ancho) s = s.slice(0, -1);
  return `${s}…`;
}

/**
 * Dibuja la tarjeta y devuelve su alto. Con `ctx` nulo solo mide: la primera pasada da el alto del lienzo y la segunda
 * pinta, como el `ImageRenderer` de la app.
 */
function dibujar(ctx: CanvasRenderingContext2D | null, medir: CanvasRenderingContext2D, nombre: string, fecha: string, r: ResumenDeGrupo, acento: string): number {
  let y = M;
  const fuente = (peso: number, tam: number) => {
    const f = `${peso} ${tam}px ${FUENTE}`;
    medir.font = f;
    if (ctx) ctx.font = f;
  };
  const texto = (s: string, x: number, yy: number, color: string, alinear: CanvasTextAlign = "left") => {
    if (!ctx) return;
    ctx.fillStyle = color;
    ctx.textAlign = alinear;
    ctx.fillText(s, x, yy);
  };
  if (ctx) {
    ctx.fillStyle = COLOR.fondo;
    ctx.fillRect(0, 0, ANCHO, ctx.canvas.height);
    ctx.fillStyle = acento;
    ctx.fillRect(0, 0, ANCHO, 12);
  }
  fuente(800, 56);
  y += 56;
  texto(cabe(medir, nombre, ANCHO - 2 * M), M, y, COLOR.tinta);
  fuente(500, 30);
  y += 48;
  texto(fecha, M, y, COLOR.gris);
  y += 40;

  const interior = ANCHO - 2 * M - 2 * 40;
  for (const b of r.bloques) {
    const arriba = y;
    // Primero se mide el bloque para dibujar su tarjeta debajo. Cada sección: su etiqueta (40) y sus filas.
    const ETIQUETA = 44;
    const TOTAL = 72;
    const MIEMBRO = 84;
    const PAGO = 56;
    const SEP = 28;
    let alto = 40;
    if (b.conGasto) alto += ETIQUETA + TOTAL;
    if (b.miembros.length > 0) alto += (b.conGasto ? SEP : 0) + ETIQUETA + b.miembros.length * MIEMBRO;
    if (b.conPagos) alto += (b.conGasto || b.miembros.length > 0 ? SEP : 0) + ETIQUETA + Math.max(1, b.pagos.length) * PAGO;
    alto += 24;
    if (ctx) {
      ctx.fillStyle = COLOR.tarjeta;
      ctx.beginPath();
      ctx.roundRect(M, arriba, ANCHO - 2 * M, alto, 32);
      ctx.fill();
    }
    const x0 = M + 40;
    const x1 = ANCHO - M - 40;
    y = arriba + 40;
    let primera = true;
    const etiqueta = (s: string) => {
      if (!primera) y += SEP;
      primera = false;
      fuente(600, 24);
      texto(s.toLocaleUpperCase(locale()), x0, y + 26, COLOR.gris);
      y += ETIQUETA;
    };
    if (b.conGasto) {
      etiqueta(te.resumenTotal);
      fuente(800, 52);
      texto(dinero(b.total, b.divisa, false), x0, y + 52, COLOR.tinta);
      y += TOTAL;
    }
    if (b.miembros.length > 0) {
      etiqueta(te.quienPagoQue);
      for (const m of b.miembros) {
        fuente(700, 34);
        const pago = dinero(m.pago, b.divisa, false);
        const anchoPago = medir.measureText(pago).width;
        texto(cabe(medir, nombreDe(m.nombre ?? ""), interior - anchoPago - 24), x0, y + 34, COLOR.tinta);
        texto(pago, x1, y + 34, COLOR.tinta, "right");
        fuente(500, 26);
        texto(`${te.pago} ${pago} · ${te.leTocaba} ${dinero(m.leTocaba, b.divisa, false)}`, x0, y + 70, COLOR.gris);
        y += MIEMBRO;
      }
    }
    if (b.conPagos) {
      etiqueta(te.paraQuedarAMano);
      if (b.pagos.length === 0) {
        fuente(700, 34);
        texto(te.todoSaldado, x0, y + 38, COLOR.ok);
        y += PAGO;
      }
      for (const p of b.pagos) {
        fuente(700, 34);
        const importe = dinero(p.importe, b.divisa, b.convertidos);
        const anchoImporte = medir.measureText(importe).width;
        texto(cabe(medir, `${nombreDe(p.deNombre ?? "")} → ${nombreDe(p.aNombre ?? "")}`, interior - anchoImporte - 24), x0, y + 38, COLOR.tinta);
        texto(importe, x1, y + 38, COLOR.tinta, "right");
        y += PAGO;
      }
    }
    y = arriba + alto + 32;
  }
  fuente(600, 26);
  y += 26;
  texto(te.hechoCon, ANCHO / 2, y, COLOR.gris, "center");
  return y + M;
}

/** La imagen en PNG, o `null` si el navegador no deja dibujar. */
function armarImagen(nombre: string, fecha: string, r: ResumenDeGrupo, acento: string): Promise<Blob | null> {
  const lienzo = document.createElement("canvas");
  lienzo.width = ANCHO;
  lienzo.height = 10;
  const medir = lienzo.getContext("2d");
  if (!medir || typeof medir.roundRect !== "function") return Promise.resolve(null);
  const alto = Math.min(8_000, Math.ceil(dibujar(null, medir, nombre, fecha, r, acento)));
  lienzo.height = alto;
  const ctx = lienzo.getContext("2d");
  if (!ctx) return Promise.resolve(null);
  ctx.textBaseline = "alphabetic";
  dibujar(ctx, ctx, nombre, fecha, r, acento);
  return new Promise((ok) => lienzo.toBlob((b) => ok(b), "image/png"));
}

// ─── La hoja ───────────────────────────────────────────────────────────────────────────────────────────────────

export function ResumenHoja({ nombre, color, resumen, onClose }: { nombre: string; color: string | null; resumen: ResumenDeGrupo; onClose: () => void }) {
  const fecha = useMemo(() => new Intl.DateTimeFormat(locale(), { dateStyle: "long" }).format(new Date()), []);
  const texto = useMemo(() => textoDeResumen(nombre, fecha, resumen), [nombre, fecha, resumen]);
  const [imagen, setImagen] = useState<{ blob: Blob; url: string } | null>(null);
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  const [copiado, setCopiado] = useState(false);
  const acento = color && /^#[0-9a-f]{6}$/i.test(color) ? color : "#8B5CF6";

  useEffect(() => {
    let vivo = true;
    let url: string | null = null;
    setFallo(false);
    armarImagen(nombre, fecha, resumen, acento)
      .then((blob) => {
        if (!vivo) return;
        if (!blob) return setFallo(true);
        url = URL.createObjectURL(blob);
        setImagen({ blob, url });
      })
      .catch(() => vivo && setFallo(true));
    return () => {
      vivo = false;
      if (url) URL.revokeObjectURL(url);
    };
  }, [nombre, fecha, resumen, acento, intento]);

  const archivo = archivoDelGrupo(nombre, "png");
  const compartible = imagen && typeof navigator !== "undefined" && typeof navigator.canShare === "function" ? new File([imagen.blob], archivo, { type: "image/png" }) : null;
  const puedeCompartir = !!compartible && navigator.canShare({ files: [compartible] });

  const copiar = () => {
    navigator.clipboard?.writeText(texto).then(
      () => setCopiado(true),
      () => setCopiado(false),
    );
  };
  const compartir = () => {
    if (!compartible) return;
    navigator.share({ files: [compartible], title: nombre }).catch(() => undefined);
  };

  return (
    <Hoja className="det-sheet gres" etiqueta={te.resumenTitulo} onClose={onClose}>
      <div className="det-h">
        <h2>{te.resumenTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <p className="gest-nota">{te.resumenAyuda}</p>
      <div className="gres-img">
        {imagen ? (
          // Lo que dice la imagen está entero en el texto de abajo: los lectores de pantalla lo leen ahí.
          <img src={imagen.url} alt={te.resumenTitulo} />
        ) : fallo ? (
          <div className="gres-fallo" role="alert">
            <p>{te.noSeArmo}</p>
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
          <button className="btn-p" type="button" onClick={compartir}>
            <Share2 aria-hidden={true} focusable={false} />
            {te.compartir}
          </button>
        ) : null}
        <button className="btn-s" type="button" disabled={!imagen} onClick={() => imagen && descargarArchivo(archivo, imagen.blob, "image/png")}>
          <Download aria-hidden={true} focusable={false} />
          {te.descargarImagen}
        </button>
        <button className="btn-s" type="button" onClick={copiar}>
          <Copy aria-hidden={true} focusable={false} />
          {copiado ? t.grp.copiado : te.copiarTexto}
        </button>
      </div>
      <pre className="gres-texto">{texto}</pre>
    </Hoja>
  );
}
