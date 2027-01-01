/**
 * Lo que el lote 17 de la auditoría del 16-dic-2026 suma a Ajustes, en lectura, como en `ProfileView` de la app:
 *
 * - «Organización»: Yala Pro (si la cuenta es Pro y hasta cuándo), Categorías y Etiquetas con su número, y «Exportar
 *   datos», que lleva a Registros con la hoja de exportar abierta. Categorías y Etiquetas abren una hoja con las activas y
 *   las ocultas (o inactivas); cada una lleva a sus registros de todo el tiempo.
 * - «¿Necesitas ayuda?» y «Legal»: preguntas frecuentes, novedades, contacto, privacidad y términos, en el idioma de la
 *   persona (`enlacesDeAyuda`, en `i18n/areas/ajustes.ts`).
 *
 * Escritura directa, parte 4: las categorías, sus subcategorías y las etiquetas se crean, se editan, se ocultan y se
 * ordenan (también las etiquetas, YAL-871) aquí, directo en la nube (`HojaCatalogo` y sus hojas de edición). El plan sigue en el iPhone. YAL-848: también se
 * eliminan (`EliminarCatalogo.tsx`), y las que Yala usa para los grupos van aparte, solo para ver.
 */
import { CandadoProIPhone } from "../CandadoProIPhone/CandadoProIPhone";
import { QueIncluyePro } from "../PlanGratis/TablaPro";
import { useCallback, useEffect, useId, useRef, useState, type ReactNode, type RefObject } from "react";
import { ArrowDown, ArrowUp, ArrowUpDown, BookOpen, Check, ChevronRight, CircleHelp, Download, ExternalLink, FileText, Hand, Hash, Mail, Megaphone, Pencil, Plus, Share, Sparkles, Tag, X } from "lucide-react";
import { lang, texts } from "../../i18n";
import { tPasos } from "../../i18n/areas/primeros-pasos";
import { APP_STORE, enlacesDeAyuda, GUIAS, lineaDelPlan, tAjustes as ta } from "../../i18n/areas/ajustes";
import { tApariencia as tx } from "../../i18n/areas/apariencia";
import { tPresupuestos as tp } from "../../i18n/areas/presupuestos";
import type { Catalogos, CategoriaDeCatalogo, EtiquetaDeCatalogo, SubcategoriaDeCatalogo } from "../../../worker/lecturas/catalogos";
import type { Plan } from "../../../worker/lecturas/plan";
import {
  empaquetar,
  getJson,
  guardarCategoria,
  guardarEtiqueta,
  guardarSubcategoria,
  mover,
  ordenarCategorias,
  ordenarEtiquetas,
  ordenarSubcategorias,
  poner,
  type DatosCategoria,
  type DatosEtiqueta,
  type DatosSubcategoria,
  type Filtros,
  type Guardado,
  type Necesidad,
} from "../api";
import { Campo, Campos, COLORES_ETIQUETA, Interruptor, SelectorColor, SelectorIcono, siguienteColorDeEtiqueta, textoDeFallo, Vista } from "../formulario";
import { useDescartar } from "../Descartar";
import { Hoja } from "../Hoja";
import { capaDe, nav, usePaso } from "../navegacion";
import { usePreferencias } from "../preferencias";
import { ETIQUETA_AVISO, ETIQUETA_MAX, letras, recortar } from "../letras";
import { urlRegistros } from "../Registros";
import { colorSeguro, COLOR_POR_DEFECTO, GRUPOS_DE_ICONOS, iconoLucide } from "../simbolos";
import { BotonEliminar, HojaEliminarCategoria, HojaEliminarEtiqueta, useEliminable, useEtiquetaEliminable } from "./EliminarCatalogo";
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
              <span className="aj-t">{tx.exportarRegistros}</span>
              <ChevronRight className="aj-chev" {...I} />
            </button>
          </>
        )}
      </div>
      <p className="aj-pie">{ta.proNota}</p>
      {!plan.d || plan.d === "error" ? null : plan.d.pro ? <QueIncluyePro /> : <CandadoProIPhone compacto abierta />}
      {hoja && !soloGrupos ? (
        <HojaCatalogo que={hoja.que === "etiquetas" ? "etiquetas" : "categorias"} datos={cat.d} reintentar={cat.reintentar} />
      ) : null}
    </section>
  );
}

/** Una fila de la hoja: el punto de color, el nombre y el enlace a sus registros; a la derecha, el lápiz o las flechas. */
function Enlace({ nombre, color, icono, ir, extra, sub, lado }: { nombre: string; color: string; icono: string | null | undefined; ir: { href: string; ir: () => void }; extra?: string; sub?: boolean; lado?: ReactNode }) {
  const Icono = iconoLucide(icono);
  return (
    <div className={`cat-par${sub ? " sub" : ""}`}>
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
        {lado ? null : <ChevronRight className="aj-chev" {...I} />}
      </a>
      {lado ? <span className="cat-lado">{lado}</span> : null}
    </div>
  );
}

const ed = ta.edicion;
/** Los íconos de la app, con los títulos de sus grupos. */
const ICONOS = GRUPOS_DE_ICONOS.map((g) => ({ titulo: ed.gruposDeIconos[g.grupo], iconos: g.iconos }));

/** El lápiz de una fila. */
function Lapiz({ nombre, onClick }: { nombre: string; onClick: () => void }) {
  return (
    <button className="ib cat-ed" type="button" onClick={onClick} aria-label={`${ed.editar}: ${nombre}`}>
      <Pencil {...I} />
    </button>
  );
}

/** Las flechas de una fila en modo «Ordenar». */
function Flechas({ nombre, i, total, onMover }: { nombre: string; i: number; total: number; onMover: (paso: -1 | 1) => void }) {
  return (
    <>
      <button className="ib cat-ed" type="button" disabled={i === 0} onClick={() => onMover(-1)} aria-label={`${ed.subir}: ${nombre}`}>
        <ArrowUp {...I} />
      </button>
      <button className="ib cat-ed" type="button" disabled={i === total - 1} onClick={() => onMover(1)} aria-label={`${ed.bajar}: ${nombre}`}>
        <ArrowDown {...I} />
      </button>
    </>
  );
}

/** Qué hoja de edición está abierta encima del catálogo. */
type Edicion =
  | { que: "categoria"; c: CategoriaDeCatalogo | null }
  | { que: "subcategoria"; c: CategoriaDeCatalogo; s: SubcategoriaDeCatalogo | null }
  | { que: "etiqueta"; e: EtiquetaDeCatalogo | null };

/** Una de sistema, y sus subcategorías: solo para ver, con el enlace a sus registros. */
function CategoriaDeSistema({ c }: { c: CategoriaDeCatalogo }) {
  const color = colorSeguro(c.color, COLOR_POR_DEFECTO);
  return (
    <li>
      <Enlace nombre={c.nombre} color={color} icono={c.icono} ir={aRegistros(poner({}, "categoria", [c.id]), c.id)} />
      {c.subcategorias.length > 0 ? (
        <ul className="cat-subs">
          {c.subcategorias.map((s) => (
            <li key={s.id}>
              <Enlace sub nombre={s.nombre} color={colorSeguro(s.color, color)} icono={s.icono ?? c.icono} ir={aRegistros(poner({}, "categoria", [s.id]), s.id)} />
            </li>
          ))}
        </ul>
      ) : null}
    </li>
  );
}

function Categoria({ c, ordenando, i, total, onMover, onMoverSub, onEditar }: {
  c: CategoriaDeCatalogo;
  ordenando: boolean;
  i: number;
  total: number;
  onMover: (paso: -1 | 1) => void;
  onMoverSub: (j: number, paso: -1 | 1) => void;
  onEditar: (e: Edicion) => void;
}) {
  const color = colorSeguro(c.color, COLOR_POR_DEFECTO);
  // En «Solo gastos» los ingresos no se ven en la web ni en la app: su categoría sale atenuada y con «(oculta)».
  const atenuada = usePreferencias().soloGastos && c.es_ingreso && !c.oculta;
  return (
    <li className={atenuada ? "cat-atenuada" : undefined}>
      <Enlace
        nombre={c.nombre}
        extra={atenuada ? ta.oculta : undefined}
        color={color}
        icono={c.icono}
        ir={aRegistros(poner({}, "categoria", [c.id]), c.id)}
        lado={ordenando ? <Flechas nombre={c.nombre} i={i} total={total} onMover={onMover} /> : <Lapiz nombre={c.nombre} onClick={() => onEditar({ que: "categoria", c })} />}
      />
      {c.subcategorias.length > 0 ? (
        <ul className="cat-subs">
          {c.subcategorias.map((s, j) => (
            <li key={s.id}>
              <Enlace
                sub
                nombre={s.nombre}
                color={colorSeguro(s.color, color)}
                icono={s.icono ?? c.icono}
                extra={s.oculta && !c.oculta ? ta.oculta : undefined}
                ir={aRegistros(poner({}, "categoria", [s.id]), s.id)}
                lado={
                  ordenando ? (
                    <Flechas nombre={s.nombre} i={j} total={c.subcategorias.length} onMover={(paso) => onMoverSub(j, paso)} />
                  ) : (
                    <Lapiz nombre={s.nombre} onClick={() => onEditar({ que: "subcategoria", c, s })} />
                  )
                }
              />
            </li>
          ))}
        </ul>
      ) : null}
    </li>
  );
}

function Etiqueta({ e, flechas, onEditar }: { e: EtiquetaDeCatalogo; /** Al ordenar, en vez del lápiz. */ flechas?: ReactNode; onEditar: (x: Edicion) => void }) {
  return (
    <li>
      <Enlace
        nombre={e.nombre}
        color={colorSeguro(e.color, "#AF52DE")}
        icono={e.icono ?? "number"}
        ir={aRegistros(poner({}, "etiqueta", [e.id]))}
        lado={flechas ?? <Lapiz nombre={e.nombre} onClick={() => onEditar({ que: "etiqueta", e })} />}
      />
    </li>
  );
}

function Bloque({ titulo, nota, children }: { titulo: string; nota?: string; children: ReactNode }) {
  return (
    <section className="cat-bloque">
      <h3 className="aj-h">{titulo}</h3>
      <ul className="aj-grupo cat-lista">{children}</ul>
      {nota ? <p className="aj-pie">{nota}</p> : null}
    </section>
  );
}

/** Las categorías con el orden que se acaba de dar, hasta que llegue la lectura nueva. */
function conOrden(cats: readonly CategoriaDeCatalogo[], orden: Readonly<Record<string, string[]>>): CategoriaDeCatalogo[] {
  const porId = new Map(cats.map((c) => [c.id, c]));
  const ids = orden[""]?.filter((id) => porId.has(id));
  const lista = ids && ids.length === cats.length ? ids.map((id) => porId.get(id)!) : [...cats];
  return lista.map((c) => {
    const subs = orden[c.id];
    if (!subs) return c;
    const porSub = new Map(c.subcategorias.map((s) => [s.id, s]));
    const ordenadas = subs.filter((id) => porSub.has(id)).map((id) => porSub.get(id)!);
    return ordenadas.length === c.subcategorias.length ? { ...c, subcategorias: ordenadas } : c;
  });
}

/**
 * La hoja de Categorías o Etiquetas. Escritura directa, parte 4: «Nueva…» arriba, el lápiz de cada fila abre su hoja de
 * edición encima y «Ordenar» cambia los lápices por flechas (las subcategorías se ordenan dentro de su categoría; de las
 * etiquetas, las activas, como en la app). El orden se pinta al momento y se guarda detrás; si falla, se vuelve a leer y se dice.
 */
export function HojaCatalogo({ que, datos, reintentar }: { que: "categorias" | "etiquetas"; datos: Catalogos | null | "error"; reintentar: () => void }) {
  const cerrar = () => nav().cerrar();
  const [edicion, setEdicion] = useState<Edicion | null>(null);
  const [ordenando, setOrdenando] = useState(false);
  const [orden, setOrden] = useState<Record<string, string[]>>({});
  const [aviso, setAviso] = useState<{ texto: string; error?: boolean } | null>(null);
  // Una lectura nueva ya trae el orden guardado.
  useEffect(() => setOrden({}), [datos]);

  const guardado = (mensaje: string) => {
    setEdicion(null);
    setAviso({ texto: mensaje });
    reintentar();
  };
  const fallo = (err: unknown) => {
    setAviso({ texto: textoDeFallo(err, {}), error: true });
    reintentar();
  };

  const cats = datos && datos !== "error" ? conOrden(datos.categorias, orden) : [];
  const deSistema = cats.filter((c) => c.de_sistema);
  const activas = cats.filter((c) => !c.oculta && !c.de_sistema);
  const ocultas = cats.filter((c) => c.oculta && !c.de_sistema);
  /** Mueve una categoría dentro de su bloque; se guarda el orden de todas (las activas y luego las ocultas). */
  const moverCategoria = (bloque: CategoriaDeCatalogo[], i: number, paso: -1 | 1) => {
    const movido = mover(bloque, i, paso);
    const todas = (bloque === activas ? [...movido, ...ocultas] : [...activas, ...movido]).map((c) => c.id);
    setOrden((o) => ({ ...o, "": [...todas, ...deSistema.map((c) => c.id)] }));
    ordenarCategorias(todas).then(() => setAviso({ texto: ed.ordenGuardado }), fallo);
  };
  const moverSub = (c: CategoriaDeCatalogo, j: number, paso: -1 | 1) => {
    const ids = mover(c.subcategorias, j, paso).map((s) => s.id);
    setOrden((o) => ({ ...o, [c.id]: ids }));
    ordenarSubcategorias(c.id, ids).then(() => setAviso({ texto: ed.ordenGuardado }), fallo);
  };
  /** Lo guardado de las etiquetas, con el orden que se acaba de dar hasta que llegue la lectura nueva. */
  const etiquetas = datos && datos !== "error" ? (datos.etiquetas ?? []) : [];
  const sueltas = etiquetas.filter((e) => e.activa);
  const puestas = orden.etiquetas?.flatMap((id) => sueltas.find((e) => e.id === id) ?? []) ?? [];
  const activasE = puestas.length === sueltas.length ? puestas : sueltas;
  const moverEtiqueta = (i: number, paso: -1 | 1) => {
    const ids = mover(activasE, i, paso).map((e) => e.id);
    setOrden((o) => ({ ...o, etiquetas: ids }));
    ordenarEtiquetas(ids).then(() => setAviso({ texto: ed.ordenGuardado }), fallo);
  };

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
    const fila = (bloque: CategoriaDeCatalogo[]) =>
      bloque.map((c, i) => (
        <Categoria
          key={c.id}
          c={c}
          ordenando={ordenando}
          i={i}
          total={bloque.length}
          onMover={(paso) => moverCategoria(bloque, i, paso)}
          onMoverSub={(j, paso) => moverSub(c, j, paso)}
          onEditar={setEdicion}
        />
      ));
    cuerpo =
      cats.length === 0 ? (
        <p className="empty">{ta.sinCategorias}</p>
      ) : (
        <>
          {activas.length > 0 ? <Bloque titulo={ta.activas}>{fila(activas)}</Bloque> : null}
          {ocultas.length > 0 ? <Bloque titulo={ta.ocultas}>{fila(ocultas)}</Bloque> : null}
          {deSistema.length > 0 ? (
            <Bloque titulo={ta.eliminar.sistema} nota={ta.eliminar.sistemaNota}>
              {deSistema.map((c) => (
                <CategoriaDeSistema key={c.id} c={c} />
              ))}
            </Bloque>
          ) : null}
        </>
      );
  } else {
    const inactivas = etiquetas.filter((e) => !e.activa);
    cuerpo =
      etiquetas.length === 0 ? (
        <p className="empty">{ta.sinEtiquetas}</p>
      ) : (
        <>
          {activasE.length > 0 ? <Bloque titulo={ta.activas}>{activasE.map((e, i) => <Etiqueta key={e.id} e={e} flechas={ordenando ? <Flechas nombre={e.nombre} i={i} total={activasE.length} onMover={(paso) => moverEtiqueta(i, paso)} /> : undefined} onEditar={setEdicion} />)}</Bloque> : null}
          {inactivas.length > 0 ? <Bloque titulo={ta.inactivas}>{inactivas.map((e) => <Etiqueta key={e.id} e={e} onEditar={setEdicion} />)}</Bloque> : null}
        </>
      );
  }
  const listo = datos !== null && datos !== "error";
  return (
    <Hoja className="cat-sheet" etiquetadaPor="cat-titulo" onClose={cerrar}>
      <div className="det-h">
        <h2 id="cat-titulo">{ta[que]}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="cat-barra">
        {(que === "categorias" ? cats.length - deSistema.length : activasE.length) > 1 ? (
          <button className="btn-s" type="button" aria-pressed={ordenando} onClick={() => setOrdenando((v) => !v)}>
            {ordenando ? <Check {...I} /> : <ArrowUpDown {...I} />}
            {ordenando ? ed.listo : ed.ordenar}
          </button>
        ) : null}
        {ordenando ? null : (
          <button
            className="btn-p"
            type="button"
            disabled={!listo}
            onClick={() => setEdicion(que === "categorias" ? { que: "categoria", c: null } : { que: "etiqueta", e: null })}
          >
            <Plus {...I} />
            {que === "categorias" ? ed.nuevaCategoria : ed.nuevaEtiqueta}
          </button>
        )}
      </div>
      <p className="aj-pie cat-nota">{ordenando ? (que === "etiquetas" ? ed.ordenNotaEtiquetas : ed.ordenNota) : ed.nota}</p>
      {aviso ? (
        <p className={aviso.error ? "fm-error cat-aviso" : "aj-pie cat-aviso"} role={aviso.error ? "alert" : "status"}>
          {aviso.texto}
        </p>
      ) : null}
      {cuerpo}
      {edicion?.que === "categoria" ? (
        <HojaFormCategoria
          c={edicion.c}
          onCerrar={() => setEdicion(null)}
          onGuardado={guardado}
          onNuevaSub={edicion.c ? () => setEdicion({ que: "subcategoria", c: edicion.c!, s: null }) : undefined}
        />
      ) : null}
      {edicion?.que === "subcategoria" ? <HojaFormSubcategoria c={edicion.c} s={edicion.s} onCerrar={() => setEdicion(null)} onGuardado={guardado} /> : null}
      {edicion?.que === "etiqueta" ? <HojaFormEtiqueta e={edicion.e} enUso={etiquetas.map((e) => e.color)} onCerrar={() => setEdicion(null)} onGuardado={guardado} /> : null}
    </Hoja>
  );
}

// ─── Las hojas de edición (escritura directa, parte 4) ─────────────────────────────────────────────────────────

const ERRORES_DE_NOMBRE = { nombre: ed.errores.nombre, nombre_repetido: ed.errores.nombre_repetido, subcategoria: ta.eliminar.faltaSub };

/** Lo común de las tres hojas: título, ✕, el formulario, el error y Cancelar / Guardar. */
function HojaDeEdicion({ titulo, nuevo, ocupado, error, hayCambios, onCerrar: salir, onEnviar, inicial, extra, eliminar, children }: {
  titulo: string;
  nuevo: boolean;
  ocupado: boolean;
  error: string | null;
  /** Lo escrito ya no es como llegó: antes de cerrar se pregunta (CTA-45). */
  hayCambios: boolean;
  onCerrar: () => void;
  onEnviar: () => void;
  inicial: RefObject<HTMLInputElement | null>;
  extra?: ReactNode;
  /** «Eliminar…», encima de Cancelar y Guardar. */
  eliminar?: ReactNode;
  children: ReactNode;
}) {
  const uid = useId();
  const { intentar: onCerrar, pregunta } = useDescartar(hayCambios, salir);
  return (
    <>
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={onEnviar} inicial={inicial}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{titulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X {...I} />
        </button>
      </div>
      <div className="fm-form">
        {children}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        {eliminar ? <div className="cta-quitar">{eliminar}</div> : null}
        <div className="fm-acciones">
          {extra ? <span className="fm-izq">{extra}</span> : null}
          <button className="btn-s" type="button" onClick={onCerrar}>
            {ed.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? ed.guardando : nuevo ? ed.crear : ed.guardar}
          </button>
        </div>
      </div>
    </Hoja>
    {pregunta}
    </>
  );
}

/** ¿Dice lo mismo el formulario que al abrirlo? */
const iguales = <T extends object>(a: T, b: T): boolean => (Object.keys(a) as (keyof T)[]).every((k) => a[k] === b[k]);

/** Guarda con `enviar`; si falla, el texto del motivo. */
function useEnvio(onGuardado: (mensaje: string) => void) {
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const correr = async (enviar: () => Promise<Guardado>) => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      const r = await enviar();
      onGuardado(r.creada ? ed.creado : ed.guardado);
    } catch (err) {
      setError(textoDeFallo(err, ERRORES_DE_NOMBRE));
    } finally {
      setOcupado(false);
    }
  };
  return { ocupado, error, setError, correr };
}

/** Solo lo que cambió (al editar). */
function cambios<T extends object>(antes: T | null, ahora: T): Partial<T> {
  if (!antes) return ahora;
  const out: Partial<T> = {};
  for (const k of Object.keys(ahora) as (keyof T)[]) if (ahora[k] !== antes[k]) out[k] = ahora[k];
  return out;
}

export function HojaFormCategoria({ c, inicial, onCerrar, onGuardado, onNuevaSub }: { c: CategoriaDeCatalogo | null; /** Al crear, lo que llega escrito. */ inicial?: { nombre?: string; primera?: string }; onCerrar: () => void; onGuardado: (m: string) => void; onNuevaSub?: () => void }) {
  const inicio = { nombre: c?.nombre ?? inicial?.nombre ?? "", color: colorSeguro(c?.color, COLOR_POR_DEFECTO).toUpperCase(), icono: c?.icono || "tag.fill", oculta: c?.oculta ?? false };
  const [v, setV] = useState(inicio);
  const [ingreso, setIngreso] = useState(c?.es_ingreso ?? false);
  const [primera, setPrimera] = useState(inicial?.primera ?? "");
  const [eliminando, setEliminando] = useState(false);
  const eliminable = useEliminable(c ? { tipo: "categoria", id: c.id } : null);
  const ref = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  const envio = useEnvio(onGuardado);
  const enviar = () => {
    if (!v.nombre.trim()) return envio.setError(ed.errores.nombre);
    if (!c && !primera.trim()) return envio.setError(ta.eliminar.faltaSub);
    const datos: DatosCategoria = cambios(c ? inicio : null, { ...v, nombre: v.nombre.trim() });
    if (!c) Object.assign(datos, { ingreso, subcategoria: { nombre: primera.trim() } } satisfies DatosCategoria);
    void envio.correr(() => guardarCategoria(c?.id ?? null, datos));
  };
  if (c && eliminando && eliminable) {
    return <HojaEliminarCategoria que={{ tipo: "categoria", id: c.id }} inicial={eliminable} oculta={c.oculta} onCerrar={() => setEliminando(false)} onHecho={onGuardado} />;
  }
  return (
    <HojaDeEdicion
      titulo={c ? ed.editarCategoria : ed.nuevaCategoria}
      hayCambios={!iguales(v, inicio) || ingreso !== (c?.es_ingreso ?? false) || primera !== (inicial?.primera ?? "")}
      nuevo={!c}
      ocupado={envio.ocupado}
      error={envio.error}
      onCerrar={onCerrar}
      onEnviar={enviar}
      inicial={ref}
      eliminar={eliminable ? <BotonEliminar texto={ta.eliminar.categoria.titulo} onClick={() => setEliminando(true)} /> : undefined}
      extra={
        onNuevaSub ? (
          <button className="btn-s" type="button" onClick={onNuevaSub}>
            <Plus {...I} />
            {ed.nuevaSubcategoria}
          </button>
        ) : undefined
      }
    >
      <div className="fm-cab">
        <Vista icono={v.icono} color={v.color} />
        <b>{v.nombre.trim() || ed.nuevaCategoria}</b>
      </div>
      <Campos>
        <Campo etiqueta={ed.nombre} htmlFor={`${uid}-n`}>
          <input id={`${uid}-n`} ref={ref} value={v.nombre} maxLength={80} autoComplete="off" onChange={(e) => setV({ ...v, nombre: e.target.value })} />
        </Campo>
        {c ? null : (
          <Campo etiqueta={ta.eliminar.primeraSub} htmlFor={`${uid}-s`}>
            <input id={`${uid}-s`} value={primera} placeholder={ed.nombre} maxLength={80} autoComplete="off" onChange={(e) => setPrimera(e.target.value)} />
          </Campo>
        )}
        <Campo etiqueta={ed.gasto + " / " + ed.ingreso}>
          <div className="seg" role="group" aria-label={`${ed.gasto} / ${ed.ingreso}`}>
            <button type="button" aria-pressed={!ingreso} disabled={!!c} onClick={() => setIngreso(false)}>
              {ed.gasto}
            </button>
            <button type="button" aria-pressed={ingreso} disabled={!!c} onClick={() => setIngreso(true)}>
              {ed.ingreso}
            </button>
          </div>
        </Campo>
      </Campos>
      <p className="fm-nota">{ed.ladoFijo}</p>
      <Campos>
        <SelectorColor etiqueta={ed.color} valor={v.color} onChange={(x) => setV({ ...v, color: x })} />
        <SelectorIcono etiqueta={ed.icono} valor={v.icono} grupos={ICONOS} color={v.color} onChange={(x) => setV({ ...v, icono: x })} />
      </Campos>
      <Campos>
        <Interruptor etiqueta={ed.usar} nota={ed.usarNota} valor={!v.oculta} onChange={(x) => setV({ ...v, oculta: !x })} />
      </Campos>
    </HojaDeEdicion>
  );
}

const NECESIDADES: readonly Necesidad[] = ["esencial", "prioritaria", "opcional", "sin_clasificacion"];
const NOMBRE_NECESIDAD: Record<Necesidad, string> = { esencial: tp.esencial, prioritaria: tp.prioritaria, opcional: tp.opcional, sin_clasificacion: tp.sinClasificacion };

export function HojaFormSubcategoria({ c, s, inicial = "", onCerrar, onGuardado }: { c: Pick<CategoriaDeCatalogo, "id" | "nombre" | "icono" | "color" | "es_ingreso">; s: SubcategoriaDeCatalogo | null; /** Al crear, el nombre que llega escrito. */ inicial?: string; onCerrar: () => void; onGuardado: (m: string) => void }) {
  const nat = (NECESIDADES as readonly string[]).includes(s?.naturaleza ?? "") ? (s!.naturaleza as Necesidad) : "sin_clasificacion";
  const inicio = { nombre: s?.nombre ?? inicial, icono: s?.icono || c.icono || "tag.fill", necesidad: nat, oculta: s?.oculta ?? false };
  const [v, setV] = useState(inicio);
  const [eliminando, setEliminando] = useState(false);
  const eliminable = useEliminable(s ? { tipo: "subcategoria", id: s.id } : null);
  const ref = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  const envio = useEnvio(onGuardado);
  const color = colorSeguro(c.color, COLOR_POR_DEFECTO);
  const enviar = () => {
    if (!v.nombre.trim()) return envio.setError(ed.errores.nombre);
    const datos: DatosSubcategoria = cambios(s ? inicio : null, { ...v, nombre: v.nombre.trim() });
    if (!s) datos.categoria = c.id;
    void envio.correr(() => guardarSubcategoria(s?.id ?? null, datos));
  };
  if (s && eliminando && eliminable) {
    return <HojaEliminarCategoria que={{ tipo: "subcategoria", id: s.id }} inicial={eliminable} oculta={s.oculta} onCerrar={() => setEliminando(false)} onHecho={onGuardado} />;
  }
  return (
    <HojaDeEdicion
      titulo={s ? ed.editarSubcategoria : ed.nuevaSubcategoria}
      hayCambios={!iguales(v, inicio)}
      nuevo={!s}
      ocupado={envio.ocupado}
      error={envio.error}
      onCerrar={onCerrar}
      onEnviar={enviar}
      inicial={ref}
      eliminar={eliminable ? <BotonEliminar texto={ta.eliminar.subcategoria.titulo} onClick={() => setEliminando(true)} /> : undefined}
    >
      <div className="fm-cab">
        <Vista icono={v.icono} color={color} />
        <span>
          <b>{v.nombre.trim() || ed.nuevaSubcategoria}</b>
          <small className="fm-nota"> {c.nombre}</small>
        </span>
      </div>
      <Campos>
        <Campo etiqueta={ed.nombre} htmlFor={`${uid}-n`}>
          <input id={`${uid}-n`} ref={ref} value={v.nombre} maxLength={80} autoComplete="off" onChange={(e) => setV({ ...v, nombre: e.target.value })} />
        </Campo>
        {c.es_ingreso ? null : (
          <Campo etiqueta={ed.necesidad} htmlFor={`${uid}-nec`}>
            <select id={`${uid}-nec`} aria-describedby={`${uid}-nd`} value={v.necesidad} onChange={(e) => setV({ ...v, necesidad: e.target.value as Necesidad })}>
              {NECESIDADES.map((n) => (
                <option key={n} value={n}>
                  {NOMBRE_NECESIDAD[n]}
                </option>
              ))}
            </select>
          </Campo>
        )}
      </Campos>
      {c.es_ingreso ? null : (
        <p className="fm-nota" id={`${uid}-nd`} aria-live="polite">
          <b>{ed.necesidadDe[v.necesidad]}</b> {ed.necesidadPara}
        </p>
      )}
      <Campos>
        <SelectorIcono etiqueta={ed.icono} valor={v.icono} grupos={ICONOS} color={color} onChange={(x) => setV({ ...v, icono: x })} />
      </Campos>
      <Campos>
        <Interruptor etiqueta={ed.usar} nota={ed.usarNota} valor={!v.oculta} onChange={(x) => setV({ ...v, oculta: !x })} />
      </Campos>
    </HojaDeEdicion>
  );
}

function HojaFormEtiqueta({ e, enUso, onCerrar, onGuardado }: { e: EtiquetaDeCatalogo | null; /** Los colores de las que ya hay: una nueva propone el siguiente libre. */ enUso: readonly (string | null)[]; onCerrar: () => void; onGuardado: (m: string) => void }) {
  const [inicio] = useState(() => ({ nombre: e?.nombre ?? "", color: e ? colorSeguro(e.color, "#AF52DE").toUpperCase() : siguienteColorDeEtiqueta(enUso), icono: e?.icono || "tag.fill", activa: e?.activa ?? true }));
  const [v, setV] = useState(inicio);
  const [eliminando, setEliminando] = useState(false);
  const registros = useEtiquetaEliminable(e?.id ?? null);
  // El contador, desde las 15 letras, como en la app. Un nombre largo de antes se deja como está mientras no se toque.
  const largo = letras(v.nombre);
  const ref = useRef<HTMLInputElement | null>(null);
  const uid = useId();
  const envio = useEnvio(onGuardado);
  const enviar = () => {
    if (!v.nombre.trim()) return envio.setError(ed.errores.nombre);
    const datos: DatosEtiqueta = cambios(e ? inicio : null, { ...v, nombre: v.nombre.trim() });
    void envio.correr(() => guardarEtiqueta(e?.id ?? null, datos));
  };
  if (e && eliminando && registros !== null) {
    return <HojaEliminarEtiqueta id={e.id} nombre={e.nombre} registros={registros} onCerrar={() => setEliminando(false)} onHecho={onGuardado} />;
  }
  return (
    <HojaDeEdicion
      titulo={e ? ed.editarEtiqueta : ed.nuevaEtiqueta}
      hayCambios={!iguales(v, inicio)}
      nuevo={!e}
      ocupado={envio.ocupado}
      error={envio.error}
      onCerrar={onCerrar}
      onEnviar={enviar}
      inicial={ref}
      eliminar={registros !== null ? <BotonEliminar texto={ta.eliminar.etiqueta.titulo} onClick={() => setEliminando(true)} /> : undefined}
    >
      <div className="fm-cab">
        <Vista icono={v.icono} color={v.color} />
        <b>{v.nombre.trim() || ed.nuevaEtiqueta}</b>
      </div>
      <Campos>
        <Campo etiqueta={ed.nombre} htmlFor={`${uid}-n`}>
          <input id={`${uid}-n`} ref={ref} value={v.nombre} autoComplete="off" aria-describedby={`${uid}-l`} onChange={(x) => setV({ ...v, nombre: recortar(x.target.value, ETIQUETA_MAX) })} />
        </Campo>
      </Campos>
      <p className="fm-nota" id={`${uid}-l`} aria-live="polite">
        {largo >= ETIQUETA_MAX ? ta.eliminar.letrasTope(largo, ETIQUETA_MAX) : largo >= ETIQUETA_AVISO ? ta.eliminar.letras(largo, ETIQUETA_MAX) : null}
      </p>
      <Campos>
        <SelectorColor etiqueta={ed.color} valor={v.color} colores={COLORES_ETIQUETA} onChange={(x) => setV({ ...v, color: x })} />
        <SelectorIcono etiqueta={ed.icono} valor={v.icono} grupos={ICONOS} color={v.color} onChange={(x) => setV({ ...v, icono: x })} />
      </Campos>
      <Campos>
        <Interruptor etiqueta={ed.activa} nota={ed.activaNota} valor={v.activa} onChange={(x) => setV({ ...v, activa: x })} />
      </Campos>
    </HojaDeEdicion>
  );
}

/** Una fila que abre una página de fuera, en otra pestaña. */
function Externo({ href, color, icono, titulo, nota }: { href: string; color: string; icono: ReactNode; titulo: string; nota?: string }) {
  const correo = href.startsWith("mailto:");
  return (
    <a className="aj-fila aj-ir" href={href} {...(correo ? {} : { target: "_blank", rel: "noopener noreferrer" })}>
      <Cuadro color={color}>{icono}</Cuadro>
      <span className="aj-t">
        {titulo}
        {nota ? <span>{nota}</span> : null}
      </span>
      {correo ? <ChevronRight className="aj-chev" {...I} /> : <ExternalLink className="aj-chev" {...I} />}
    </a>
  );
}

/** «Recomendar Yala»: en el celular, la hoja de compartir; en la computadora, copia el mensaje con el enlace. */
function Recomendar() {
  const [dicho, setDicho] = useState("");
  const texto = `${tx.recomendarTexto} ${APP_STORE}`;
  const copiar = () =>
    void navigator.clipboard.writeText(texto).then(
      () => setDicho(tx.enlaceCopiado),
      () => setDicho(texto),
    );
  const recomendar = () => {
    if (typeof navigator.share !== "function" || !window.matchMedia("(pointer: coarse)").matches) return copiar();
    // Cerrar la hoja de compartir no es un fallo.
    navigator.share({ text: tx.recomendarTexto, url: APP_STORE }).catch((e: unknown) => ((e as Error)?.name === "AbortError" ? undefined : copiar()));
  };
  return (
    <button className="aj-fila aj-ir" type="button" onClick={recomendar}>
      <Cuadro color="#34C759">
        <Share {...I} />
      </Cuadro>
      <span className="aj-t">
        {tx.recomendar}
        <span role="status">{dicho}</span>
      </span>
    </button>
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
          <Externo href={GUIAS} color="#5856D6" icono={<BookOpen {...I} />} titulo={tPasos.aprende} nota={tPasos.aprendeNota} />
          <Externo href={e.faq} color="#FF9500" icono={<CircleHelp {...I} />} titulo={ta.faq} />
          <Externo href={e.novedades} color="#FF2D55" icono={<Megaphone {...I} />} titulo={ta.novedades} />
          <Externo href={e.contacto} color="#30B0C7" icono={<Mail {...I} />} titulo={ta.contacto} />
          <Recomendar />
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
