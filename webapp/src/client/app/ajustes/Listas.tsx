/**
 * Lo que el lote 17 de la auditoría del 16-dic-2026 suma a Ajustes, en lectura, como en `ProfileView` de la app:
 *
 * - «Organización»: Yala Pro (si la cuenta es Pro y hasta cuándo), Categorías y Etiquetas con su número, y «Exportar
 *   datos», que lleva a Registros con la hoja de exportar abierta. Categorías y Etiquetas abren una hoja con las activas y
 *   las ocultas (o inactivas); cada una lleva a sus registros de todo el tiempo.
 * - «¿Necesitas ayuda?» y «Legal»: preguntas frecuentes, novedades, contacto, privacidad y términos, en el idioma de la
 *   persona (`enlacesDeAyuda`, en `i18n/areas/ajustes.ts`).
 *
 * Nada se edita aquí: el plan, las categorías y las etiquetas se cambian en el iPhone, y la pantalla lo dice.
 */
import { useCallback, useEffect, useState, type ReactNode } from "react";
import { ChevronRight, CircleHelp, Download, ExternalLink, FileText, Hand, Hash, Mail, Megaphone, Sparkles, Tag, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { enlacesDeAyuda, lineaDelPlan, tAjustes as ta } from "../../i18n/areas/ajustes";
import type { Catalogos, CategoriaDeCatalogo, EtiquetaDeCatalogo } from "../../../worker/lecturas/catalogos";
import type { Plan } from "../../../worker/lecturas/plan";
import { empaquetar, getJson, poner, type Filtros } from "../api";
import { Hoja } from "../Hoja";
import { capaDe, nav, usePaso } from "../navegacion";
import { urlRegistros } from "../Registros";
import { colorSeguro, COLOR_POR_DEFECTO, iconoLucide } from "../simbolos";
import "./ajustes.css";

const t = texts();
const I = { "aria-hidden": true, focusable: false } as const;

/** Ir a Registros de todo el tiempo con un filtro, por el historial (como el Panel), para que Atrás vuelva aquí. */
function aRegistros(filtros: Filtros, categoria?: string): { href: string; ir: () => void } {
  const href = urlRegistros({ periodo: "todo", categoria });
  return { href, ir: () => nav().ir(href, { texto: empaquetar({ texto: "", filtros }) }) };
}

function Cuadro({ color, children }: { color: string; children: ReactNode }) {
  return (
    <span className="aj-sq" style={{ background: color }} aria-hidden="true">
      {children}
    </span>
  );
}

/** Una lectura con su estado: `null` mientras carga, `"error"` si falló. */
function useLectura<T>(ruta: string | null, refresco: number): { d: T | null | "error"; reintentar: () => void } {
  const [d, setD] = useState<T | null | "error">(null);
  const leer = useCallback(() => {
    if (!ruta) return;
    setD(null);
    let vivo = true;
    getJson<T>(ruta).then(
      (r) => vivo && setD(r),
      () => vivo && setD("error"),
    );
    return () => {
      vivo = false;
    };
  }, [ruta]);
  useEffect(leer, [leer, refresco]);
  return { d, reintentar: () => void leer() };
}

function NoCargo({ onRetry }: { onRetry: () => void }) {
  return (
    <div className="aj-fila" role="alert">
      <span className="aj-t err">{t.app.noCargo}</span>
      <button className="btn-s" type="button" onClick={onRetry}>
        {t.app.reintentar}
      </button>
    </div>
  );
}

const cuantas = (c: Catalogos | null | "error", que: "categorias" | "etiquetas"): string =>
  c && c !== "error" && c[que] ? String(c[que]!.length) : "";

/** La sección «Organización». `soloGrupos`: solo Yala Pro (las categorías y los registros son de la nube completa). */
export function Organizacion({ soloGrupos, refresco }: { soloGrupos: boolean; refresco: number }) {
  const plan = useLectura<Plan>("/api/ajustes/plan", refresco);
  const cat = useLectura<Catalogos>(soloGrupos ? null : "/api/ajustes/catalogos", refresco);
  const hoja = capaDe(usePaso(), "catalogo");

  const fila = (que: "categorias" | "etiquetas", color: string, icono: ReactNode) => (
    <button className="aj-fila aj-ir" type="button" onClick={() => nav().abrir({ tipo: "catalogo", que })}>
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">{ta[que]}</span>
      <span className="aj-v">{cuantas(cat.d, que)}</span>
      <ChevronRight className="aj-chev" {...I} />
    </button>
  );

  return (
    <section aria-labelledby="aj-org" aria-busy={plan.d === null}>
      <h2 className="aj-h" id="aj-org">
        {ta.organizacion}
      </h2>
      <div className="aj-grupo">
        {plan.d === "error" ? (
          <NoCargo onRetry={plan.reintentar} />
        ) : (
          <div className="aj-fila">
            <Cuadro color="#FF9500">
              <Sparkles {...I} />
            </Cuadro>
            <span className="aj-t">
              <b>Yala Pro</b>
              {plan.d ? <span data-plan={plan.d.pro ? "pro" : "gratis"}>{lineaDelPlan(plan.d)}</span> : <span className="skel aj-skel" />}
            </span>
          </div>
        )}
        {soloGrupos ? null : (
          <>
            {cat.d === "error" ? <NoCargo onRetry={cat.reintentar} /> : null}
            {cat.d !== "error" ? fila("categorias", "#FF9500", <Tag {...I} />) : null}
            {cat.d !== "error" ? fila("etiquetas", "#AF52DE", <Hash {...I} />) : null}
            <button
              className="aj-fila aj-ir"
              type="button"
              onClick={() => nav().ir(urlRegistros({}), { capas: [{ tipo: "exportar" }] })}
            >
              <Cuadro color="#30B0C7">
                <Download {...I} />
              </Cuadro>
              <span className="aj-t">{ta.exportar}</span>
              <ChevronRight className="aj-chev" {...I} />
            </button>
          </>
        )}
      </div>
      <p className="aj-pie">{ta.proNota}</p>
      {hoja && !soloGrupos ? (
        <HojaCatalogo que={hoja.que === "etiquetas" ? "etiquetas" : "categorias"} datos={cat.d} reintentar={cat.reintentar} />
      ) : null}
    </section>
  );
}

/** Una fila de la hoja: el punto de color, el nombre y el enlace a sus registros. */
function Enlace({ nombre, color, icono, ir, extra, sub }: { nombre: string; color: string; icono: string | null | undefined; ir: { href: string; ir: () => void }; extra?: string; sub?: boolean }) {
  const Icono = iconoLucide(icono);
  return (
    <a
      className={`cat-fila${sub ? " sub" : ""}`}
      href={ir.href}
      title={ta.verEnRegistros}
      onClick={(e) => {
        if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return;
        e.preventDefault();
        ir.ir();
      }}
    >
      <span className="cat-ic" style={{ background: color }} aria-hidden="true">
        <Icono {...I} />
      </span>
      <span className="cat-n">
        {nombre}
        {extra ? <span className="cat-x"> {extra}</span> : null}
      </span>
      <ChevronRight className="aj-chev" {...I} />
    </a>
  );
}

function Categoria({ c }: { c: CategoriaDeCatalogo }) {
  const color = colorSeguro(c.color, COLOR_POR_DEFECTO);
  return (
    <li>
      <Enlace nombre={c.nombre} color={color} icono={c.icono} ir={aRegistros(poner({}, "categoria", [c.id]), c.id)} />
      {c.subcategorias.length > 0 ? (
        <ul className="cat-subs">
          {c.subcategorias.map((s) => (
            <li key={s.id}>
              <Enlace
                sub
                nombre={s.nombre}
                color={colorSeguro(s.color, color)}
                icono={s.icono ?? c.icono}
                extra={s.oculta && !c.oculta ? ta.oculta : undefined}
                ir={aRegistros(poner({}, "categoria", [s.id]), s.id)}
              />
            </li>
          ))}
        </ul>
      ) : null}
    </li>
  );
}

function Etiqueta({ e }: { e: EtiquetaDeCatalogo }) {
  return (
    <li>
      <Enlace nombre={e.nombre} color={colorSeguro(e.color, "#AF52DE")} icono={e.icono ?? "number"} ir={aRegistros(poner({}, "etiqueta", [e.id]))} />
    </li>
  );
}

function Bloque({ titulo, children }: { titulo: string; children: ReactNode }) {
  return (
    <section className="cat-bloque">
      <h3 className="aj-h">{titulo}</h3>
      <ul className="aj-grupo cat-lista">{children}</ul>
    </section>
  );
}

/** La hoja de Categorías o Etiquetas. */
export function HojaCatalogo({ que, datos, reintentar }: { que: "categorias" | "etiquetas"; datos: Catalogos | null | "error"; reintentar: () => void }) {
  const cerrar = () => nav().cerrar();
  let cuerpo: ReactNode;
  if (datos === "error" || (datos && que === "etiquetas" && datos.etiquetas === null)) {
    cuerpo = (
      <div className="aj-grupo">
        <NoCargo onRetry={reintentar} />
      </div>
    );
  } else if (datos === null) {
    cuerpo = (
      <div className="aj-grupo" aria-busy="true">
        <div className="aj-fila">
          <div className="skel" />
        </div>
      </div>
    );
  } else if (que === "categorias") {
    const activas = datos.categorias.filter((c) => !c.oculta);
    const ocultas = datos.categorias.filter((c) => c.oculta);
    cuerpo =
      datos.categorias.length === 0 ? (
        <p className="empty">{ta.sinCategorias}</p>
      ) : (
        <>
          {activas.length > 0 ? <Bloque titulo={ta.activas}>{activas.map((c) => <Categoria key={c.id} c={c} />)}</Bloque> : null}
          {ocultas.length > 0 ? <Bloque titulo={ta.ocultas}>{ocultas.map((c) => <Categoria key={c.id} c={c} />)}</Bloque> : null}
        </>
      );
  } else {
    const lista = datos.etiquetas ?? [];
    const activas = lista.filter((e) => e.activa);
    const inactivas = lista.filter((e) => !e.activa);
    cuerpo =
      lista.length === 0 ? (
        <p className="empty">{ta.sinEtiquetas}</p>
      ) : (
        <>
          {activas.length > 0 ? <Bloque titulo={ta.activas}>{activas.map((e) => <Etiqueta key={e.id} e={e} />)}</Bloque> : null}
          {inactivas.length > 0 ? <Bloque titulo={ta.inactivas}>{inactivas.map((e) => <Etiqueta key={e.id} e={e} />)}</Bloque> : null}
        </>
      );
  }
  return (
    <Hoja className="cat-sheet" etiquetadaPor="cat-titulo" onClose={cerrar}>
      <div className="det-h">
        <h2 id="cat-titulo">{ta[que]}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <p className="aj-pie cat-nota">{ta.catalogoNota}</p>
      {cuerpo}
    </Hoja>
  );
}

/** Una fila que abre una página de fuera, en otra pestaña. */
function Externo({ href, color, icono, titulo }: { href: string; color: string; icono: ReactNode; titulo: string }) {
  const correo = href.startsWith("mailto:");
  return (
    <a className="aj-fila aj-ir" href={href} {...(correo ? {} : { target: "_blank", rel: "noopener noreferrer" })}>
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">{titulo}</span>
      {correo ? <ChevronRight className="aj-chev" {...I} /> : <ExternalLink className="aj-chev" {...I} />}
    </a>
  );
}

/** «¿Necesitas ayuda?» y «Legal», como al final de Ajustes de la app. */
export function Ayuda() {
  const e = enlacesDeAyuda(lang());
  return (
    <>
      <section aria-labelledby="aj-ayuda">
        <h2 className="aj-h" id="aj-ayuda">
          {ta.ayuda}
        </h2>
        <div className="aj-grupo">
          <Externo href={e.faq} color="#FF9500" icono={<CircleHelp {...I} />} titulo={ta.faq} />
          <Externo href={e.novedades} color="#FF2D55" icono={<Megaphone {...I} />} titulo={ta.novedades} />
          <Externo href={e.contacto} color="#30B0C7" icono={<Mail {...I} />} titulo={ta.contacto} />
        </div>
      </section>
      <section aria-labelledby="aj-legal">
        <h2 className="aj-h" id="aj-legal">
          {ta.legal}
        </h2>
        <div className="aj-grupo">
          <Externo href={e.privacidad} color="#8E8E93" icono={<Hand {...I} />} titulo={ta.privacidad} />
          <Externo href={e.terminos} color="#8E8E93" icono={<FileText {...I} />} titulo={ta.terminos} />
        </div>
      </section>
    </>
  );
}
