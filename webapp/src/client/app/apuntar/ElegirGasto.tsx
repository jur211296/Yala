/**
 * «Devolución de un gasto registrado» (YAL-930), como en el iPhone: el botón grande bajo la categoría de un ingreso, el buscador del
 * gasto con sus filtros, y la tarjeta con el gasto elegido y cómo queda tu parte.
 *
 * Nada de aquí guarda: el ingreso y su unión se guardan con el botón de siempre. `useDevolucion` lo junta para quien lo monta
 * (`Apuntar.tsx` y `BandejaDetalle.tsx`).
 */
import { Fragment, useDeferredValue, useEffect, useId, useMemo, useRef, useState, type ReactNode } from "react";
import { ChevronDown, ChevronRight, Search, SlidersHorizontal, Undo2, X } from "lucide-react";
import type { GastoElegido, GastoParaElegir, NombresParaElegir, TandaDeGastos } from "../../../worker/lecturas/elegirGasto";
import { locale, localeNumeros, texts } from "../../i18n";
import { tDevolucion as td } from "../../i18n/areas/devoluciones-e";
import { tRegistros as tr } from "../../i18n/areas/registros";
import { getJson, type Categoria } from "../api";
import { simboloDeDivisa } from "../divisa";
import { CirculoRegistro, COLOR_NECESIDAD, DiaRegistros, FilaRegistro } from "../FilaRegistro";
import { moneyCompleto } from "../format";
import { Hoja } from "../Hoja";
import { tituloDe } from "../registro";
import { NoCargo } from "../Shell";
import { colorSeguro, COLOR_POR_DEFECTO } from "../simbolos";
import {
  activos,
  alternar,
  alternarCategoria,
  alternarSubcategoria,
  buscar,
  masRecientePrimero,
  mesesConGastos,
  MESES_A_LA_VISTA,
  opcionesDe,
  porMeses,
  previaDe,
  quitar,
  SIN_FILTROS,
  sugerencias,
  topeDe,
  tramoDe,
  type Criterio,
  type Filtros,
  type Opciones,
  type Previa,
  type TipoDeFiltro,
  type TipoDeMonto,
} from "./gastosParaElegir";
import { useTasa } from "./tasa";
import "../registros-filtros.css";
import "./elegir-gasto.css";

const t = texts();
const SEPARADOR = new Intl.NumberFormat(localeNumeros()).formatToParts(1.5).find((p) => p.type === "decimal")?.value ?? ".";
const TRAMO = 60;
/** En el celular, enfocar el buscador al abrir taparía los gastos con el teclado. */
const CON_TECLADO = typeof matchMedia === "function" && matchMedia("(hover: hover)").matches;

// ─── El botón y la tarjeta ─────────────────────────────────────────────────────────────────────────────────────

/**
 * El botón grande bajo las subcategorías de un ingreso. Pulsarlo no se lleva el foco: el panel de categorías, que se cierra al perderlo,
 * movería el botón antes de soltar el clic.
 */
export function BotonDevolucion({ onClick, deshabilitado }: { onClick: () => void; deshabilitado?: boolean }) {
  return (
    <button type="button" className="dev-boton" onClick={onClick} onMouseDown={(e) => e.preventDefault()} disabled={deshabilitado} aria-haspopup="dialog">
      <span className="dev-boton-ic" aria-hidden="true">
        <Undo2 size={20} strokeWidth={2.4} aria-hidden={true} focusable={false} />
      </span>
      <span className="dev-boton-t">
        <b>{td.botonTitulo}</b>
        <span>{td.botonTexto}</span>
      </span>
      <ChevronRight size={20} aria-hidden={true} focusable={false} />
    </button>
  );
}

const diaCorto = (dia: string, conAnio: boolean): string => {
  const [y, m, d] = dia.split("-").map(Number) as [number, number, number];
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", timeZone: "UTC", ...(conAnio ? { year: "numeric" } : {}) }).format(Date.UTC(y, m - 1, d));
};
const aprox = (si: boolean, texto: string) => (si ? `≈ ${texto}` : texto);

/** «Devolución de gasto • Cena con amigos» y el gasto: tocarlo lo cambia y la X lo quita. */
export function TarjetaDevolucion({ gasto, previa, onCambiar, onQuitar, deshabilitado }: { gasto: GastoParaElegir | null; previa: Previa | null; onCambiar: () => void; onQuitar: () => void; deshabilitado?: boolean }) {
  const nombre = gasto ? tituloDe(gasto) : null;
  const monto = (n: number) => moneyCompleto(n, gasto!.divisa);
  return (
    <div className="dev-elegido">
      <p className="dev-nombre">
        <Undo2 size={16} strokeWidth={2.4} aria-hidden={true} focusable={false} />
        <span>{nombre ? `${td.nombre} • ${nombre}` : td.nombre}</span>
      </p>
      <div className="dev-tarjeta">
        {gasto && nombre ? (
          <button type="button" className="dev-gasto" onClick={onCambiar} disabled={deshabilitado} aria-label={td.cambiar(nombre)}>
            <CirculoRegistro m={gasto} />
            <span>
              <b>{nombre}</b>
              <small>{[gasto.fecha ? diaCorto(gasto.fecha, true) : "", gasto.cuenta ?? "", moneyCompleto(Math.abs(gasto.importe), gasto.divisa)].filter(Boolean).join(" • ")}</small>
            </span>
          </button>
        ) : (
          <span className="dev-gasto" aria-busy="true">
            <span className="skel" />
          </span>
        )}
        <button type="button" className="ib" onClick={onQuitar} disabled={deshabilitado} aria-label={td.quitar(nombre ?? td.nombre)}>
          <X aria-hidden={true} focusable={false} />
        </button>
        {gasto && previa ? (
          <div className="dev-parte" aria-live="polite">
            <p>{td.parte(aprox(previa.antesAprox, monto(previa.antes)), aprox(previa.despuesAprox, monto(previa.despues)))}</p>
            {previa.deMas > 0 ? <p className="dev-demas">{td.deMas(aprox(previa.deMasAprox, monto(previa.deMas)))}</p> : null}
          </div>
        ) : null}
      </div>
      <p className="dev-nota">{td.noCuenta}</p>
    </div>
  );
}

// ─── Los filtros ───────────────────────────────────────────────────────────────────────────────────────────────

const mesEnTexto = (mes: string, hoy: string): string => {
  if (mes === hoy.slice(0, 7)) return tr.mes;
  const [y, m] = mes.split("-").map(Number) as [number, number];
  const s = new Intl.DateTimeFormat(locale(), { month: "long", timeZone: "UTC", ...(mes.slice(0, 4) === hoy.slice(0, 4) ? {} : { year: "numeric" }) }).format(Date.UTC(y, m - 1, 1));
  return s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);
};
const ROTULO: Record<TipoDeFiltro, string> = { periodo: td.periodo, cuenta: t.app.cuenta, categoria: t.app.categoria, necesidad: tr.necesidad, monto: tr.monto, moneda: tr.moneda, etiqueta: tr.etiquetas };
const resumen = (nombres: string[]): string => (nombres.length > 2 ? `${nombres[0]} +${nombres.length - 1}` : nombres.join(", "));

/** Lo que dice la ficha de un filtro puesto. */
function valorDe(tipo: TipoDeFiltro, f: Filtros, o: Opciones, hoy: string): string {
  const nombres = (ids: readonly string[], de: readonly { id: string; nombre: string }[]) => resumen(de.flatMap((x) => (ids.includes(x.id) ? [x.nombre] : [])));
  switch (tipo) {
    case "periodo": {
      const p = f.periodo;
      if (p.tipo === "mes") return mesEnTexto(p.mes, hoy);
      if (p.tipo !== "rango") return { todo: tr.todo, hoy: td.hoy, d7: tr.d7, d30: tr.d30, anio: tr.anio }[p.tipo];
      const { desde, hasta } = tramoDe(p, hoy);
      const dia = (d: string) => diaCorto(d, d.slice(0, 4) !== hoy.slice(0, 4));
      if (desde && hasta) return desde === hasta ? dia(desde) : `${dia(desde)} – ${dia(hasta)}`;
      return desde ? td.desdeX(dia(desde)) : td.hastaX(dia(hasta!));
    }
    case "cuenta":
      return nombres(f.cuentas, o.cuentas);
    case "categoria":
      return resumen(o.categorias.flatMap((c) => (!f.categorias[c.id] ? [] : f.categorias[c.id]!.length === 0 ? [c.nombre] : c.subcategorias.filter((s) => f.categorias[c.id]!.includes(s.id)).map((s) => s.nombre))));
    case "necesidad":
      return resumen(f.necesidades.map((n) => t.app.necesidades[n] ?? n));
    case "etiqueta":
      return nombres(f.etiquetas, o.etiquetas);
    case "moneda":
      return f.divisa!;
    case "monto": {
      const simbolo = simboloDeDivisa(f.divisa ?? o.divisaBase);
      const [a, b] = [f.monto.a.trim(), f.monto.b.trim()].map((x) => (x ? `${simbolo}\u00a0${x}` : ""));
      if (f.monto.tipo === "cerca") return td.cercaX(a!);
      if (f.monto.tipo === "mayor") return td.mayorX(a!);
      if (f.monto.tipo === "menor") return td.menorX(a!);
      return a && b ? `${a} – ${b}` : a ? td.desdeX(a) : td.hastaX(b!);
    }
  }
}

function Ficha({ puesta, color, onClick, children }: { puesta: boolean; color?: string; onClick: () => void; children: ReactNode }) {
  return (
    <button type="button" className="fil-op" aria-pressed={puesta} onClick={onClick}>
      {color ? <i style={{ background: color }} aria-hidden="true" /> : null}
      <span>{children}</span>
    </button>
  );
}

type Poner = (f: Filtros) => void;

function SeccionPeriodo({ f, poner, hoy, meses }: { f: Filtros; poner: Poner; hoy: string; meses: readonly string[] }) {
  const p = f.periodo;
  const rango = p.tipo === "rango" ? p : { desde: null, hasta: null };
  const mes = p.tipo === "mes" ? p.mes : null;
  const otros = meses.slice(MESES_A_LA_VISTA);
  const anios = [...new Set(otros.map((m) => m.slice(0, 4)))];
  const fecha = (cual: "desde" | "hasta") => (
    <label className="elg-fecha">
      <span>{cual === "desde" ? td.desde : td.hasta}</span>
      <input
        type="date"
        className="fil-texto"
        value={rango[cual] ?? ""}
        min="1970-01-01"
        max="9999-12-31"
        onChange={(e) => poner({ ...f, periodo: { tipo: "rango", desde: rango.desde, hasta: rango.hasta, [cual]: e.target.value || null } })}
      />
    </label>
  );
  return (
    <>
      <div className="fil-ops">
        {(["todo", "hoy", "d7", "d30", "anio"] as const).map((tipo) => (
          <Ficha key={tipo} puesta={p.tipo === tipo || (tipo === "todo" && p.tipo === "rango" && !p.desde && !p.hasta)} onClick={() => poner({ ...f, periodo: { tipo } })}>
            {{ todo: tr.todo, hoy: td.hoy, d7: tr.d7, d30: tr.d30, anio: tr.anio }[tipo]}
          </Ficha>
        ))}
      </div>
      <h4>{td.unMes}</h4>
      <div className="fil-ops">
        {meses.slice(0, MESES_A_LA_VISTA).map((m) => (
          <Ficha key={m} puesta={mes === m} onClick={() => poner({ ...f, periodo: mes === m ? { tipo: "todo" } : { tipo: "mes", mes: m } })}>
            {mesEnTexto(m, hoy)}
          </Ficha>
        ))}
        {otros.length > 0 ? (
          <select className="fil-texto elg-mes" aria-label={td.otroMes} value={mes && otros.includes(mes) ? mes : ""} onChange={(e) => poner({ ...f, periodo: e.target.value ? { tipo: "mes", mes: e.target.value } : { tipo: "todo" } })}>
            <option value="">{td.otroMes}</option>
            {anios.map((a) => (
              <optgroup key={a} label={a}>
                {otros.filter((m) => m.startsWith(a)).map((m) => (
                  <option key={m} value={m}>
                    {mesEnTexto(m, hoy)}
                  </option>
                ))}
              </optgroup>
            ))}
          </select>
        ) : null}
      </div>
      <h4>{td.fechas}</h4>
      <div className="elg-fechas">
        {fecha("desde")}
        {fecha("hasta")}
      </div>
    </>
  );
}

function SeccionMonto({ f, poner, o }: { f: Filtros; poner: Poner; o: Opciones }) {
  const { monto } = f;
  const divisa = f.divisa ?? o.divisaBase;
  const tope = topeDe(monto, SEPARADOR);
  const campo = (cual: "a" | "b", etiqueta: string) => (
    <label className="fil-num">
      <span>{simboloDeDivisa(divisa)}</span>
      <input inputMode="decimal" autoComplete="off" aria-label={etiqueta} placeholder="0" maxLength={15} value={monto[cual]} onChange={(e) => poner({ ...f, monto: { ...monto, [cual]: e.target.value } })} />
    </label>
  );
  const nombres: Record<TipoDeMonto, string> = { cualquiera: tr.cualquiera, cerca: td.cerca, mayor: tr.mayor, menor: tr.menor, entre: tr.entre };
  const nota = monto.tipo === "cualquiera" ? td.montoCualquiera : !tope ? td.montoFalta : monto.tipo === "cerca" ? td.cercaNota(moneyCompleto(tope.min!, divisa), moneyCompleto(tope.max!, divisa)) : null;
  return (
    <>
      <div className="fil-ops">
        {(Object.keys(nombres) as TipoDeMonto[]).map((tipo) => (
          <Ficha key={tipo} puesta={monto.tipo === tipo} onClick={() => poner({ ...f, monto: { ...monto, tipo } })}>
            {nombres[tipo]}
          </Ficha>
        ))}
      </div>
      {monto.tipo !== "cualquiera" ? (
        <div className="fil-monto">
          {campo("a", monto.tipo === "entre" ? td.desde : nombres[monto.tipo])}
          {monto.tipo === "entre" ? (
            <>
              <span aria-hidden="true">–</span>
              {campo("b", td.hasta)}
            </>
          ) : null}
        </div>
      ) : null}
      {nota ? <p className="fil-nota">{nota}</p> : null}
    </>
  );
}

/** Un filtro entero. `suelta`: es el único de su hoja, y la hoja ya dice su nombre. */
function SeccionDe({ tipo, f, poner, o, hoy, meses, suelta }: { tipo: TipoDeFiltro; f: Filtros; poner: Poner; o: Opciones; hoy: string; meses: readonly string[]; suelta?: boolean }) {
  const cuerpo = (() => {
    switch (tipo) {
      case "periodo":
        return <SeccionPeriodo f={f} poner={poner} hoy={hoy} meses={meses} />;
      case "monto":
        return <SeccionMonto f={f} poner={poner} o={o} />;
      case "cuenta":
        return (
          <div className="fil-ops">
            <Ficha puesta={f.cuentas.length === 0} onClick={() => poner(quitar(f, tipo))}>{td.todasCuentas}</Ficha>
            {o.cuentas.map((c) => (
              <Ficha key={c.id} puesta={f.cuentas.includes(c.id)} onClick={() => poner({ ...f, cuentas: alternar(f.cuentas, c.id) })}>{c.nombre}</Ficha>
            ))}
          </div>
        );
      case "necesidad":
        return (
          <div className="fil-ops">
            <Ficha puesta={f.necesidades.length === 0} onClick={() => poner(quitar(f, tipo))}>{td.todasNecesidades}</Ficha>
            {Object.keys(COLOR_NECESIDAD).map((n) => (
              <Ficha key={n} color={COLOR_NECESIDAD[n]!} puesta={f.necesidades.includes(n)} onClick={() => poner({ ...f, necesidades: alternar(f.necesidades, n) })}>{t.app.necesidades[n] ?? n}</Ficha>
            ))}
          </div>
        );
      case "moneda":
        return (
          <div className="fil-ops">
            <Ficha puesta={f.divisa === null} onClick={() => poner(quitar(f, tipo))}>{td.todasMonedas}</Ficha>
            {o.divisas.map((d) => (
              <Ficha key={d} puesta={f.divisa === d} onClick={() => poner({ ...f, divisa: f.divisa === d ? null : d })}>{d}</Ficha>
            ))}
          </div>
        );
      case "etiqueta":
        return (
          <div className="fil-ops">
            <Ficha puesta={f.etiquetas.length === 0} onClick={() => poner(quitar(f, tipo))}>{td.todasEtiquetas}</Ficha>
            {o.etiquetas.map((e) => (
              <Ficha key={e.id} color={colorSeguro(e.color, "var(--acc)")} puesta={f.etiquetas.includes(e.id)} onClick={() => poner({ ...f, etiquetas: alternar(f.etiquetas, e.id) })}>{e.nombre}</Ficha>
            ))}
          </div>
        );
      case "categoria":
        return (
          <>
            <div className="fil-ops">
              <Ficha puesta={Object.keys(f.categorias).length === 0} onClick={() => poner(quitar(f, tipo))}>{td.todasCategorias}</Ficha>
              {o.categorias.map((c) => (
                <Ficha key={c.id} color={colorSeguro(c.color, COLOR_POR_DEFECTO)} puesta={!!f.categorias[c.id]} onClick={() => poner(alternarCategoria(f, c.id))}>{c.nombre}</Ficha>
              ))}
            </div>
            {o.categorias.filter((c) => f.categorias[c.id] && c.subcategorias.length > 0).map((c) => (
              <div key={c.id} className="elg-subs">
                <h4>{td.subcategoriasDe(c.nombre)}</h4>
                <p className="fil-nota">{td.subcategoriasNota}</p>
                <div className="fil-ops">
                  {c.subcategorias.map((s) => (
                    <Ficha key={s.id} puesta={f.categorias[c.id]!.includes(s.id)} onClick={() => poner(alternarSubcategoria(f, c.id, s.id))}>{s.nombre}</Ficha>
                  ))}
                </div>
              </div>
            ))}
          </>
        );
    }
  })();
  return (
    <section className="fil-s" role="group" aria-label={ROTULO[tipo]}>
      {suelta ? null : <h3>{ROTULO[tipo]}</h3>}
      {cuerpo}
    </section>
  );
}

const ORDEN: readonly TipoDeFiltro[] = ["periodo", "cuenta", "categoria", "necesidad", "monto", "moneda", "etiqueta"];
const seOfrece = (tipo: TipoDeFiltro, o: Opciones, f: Filtros): boolean => (tipo === "moneda" ? o.divisas.length > 1 || f.divisa !== null : tipo === "etiqueta" ? o.etiquetas.length > 0 : true);

// ─── El buscador ───────────────────────────────────────────────────────────────────────────────────────────────

export interface ParaElegir {
  nombre: string;
  importe: number | null;
  divisa: string;
  /** El importe en la divisa de la persona, si se sabe. */
  enPreferida: number | null;
}

/** Todo el historial, por tandas: se busca en lo que ya llegó y se sigue leyendo lo demás. */
function useGastos(): { gastos: readonly GastoParaElegir[]; primera: (TandaDeGastos & { nombres: NombresParaElegir }) | null; completo: boolean; fallo: boolean; reintentar: () => void } {
  const [gastos, setGastos] = useState<readonly GastoParaElegir[]>([]);
  const [primera, setPrimera] = useState<(TandaDeGastos & { nombres: NombresParaElegir }) | null>(null);
  const [siguiente, setSiguiente] = useState<string | null>("");
  const [fallo, setFallo] = useState(false);
  const [intento, setIntento] = useState(0);
  useEffect(() => {
    if (siguiente === null) return;
    let vigente = true;
    setFallo(false);
    getJson<TandaDeGastos>(`/api/registros?${new URLSearchParams({ para: "devolucion", ...(siguiente ? { tanda: siguiente } : {}) }).toString()}`).then(
      (r) => {
        if (!vigente) return;
        if (r.nombres) setPrimera({ ...r, nombres: r.nombres });
        setGastos((ya) => (r.gastos.length === 0 ? ya : [...(siguiente ? ya : []), ...r.gastos.filter((g) => g.fecha)].sort(masRecientePrimero)));
        setSiguiente(r.siguiente);
      },
      () => vigente && setFallo(true),
    );
    return () => {
      vigente = false;
    };
  }, [siguiente, intento]);
  return { gastos, primera, completo: siguiente === null, fallo, reintentar: () => setIntento((n) => n + 1) };
}

export function ElegirGasto({ para, elegido, onElegir, onClose }: { para: ParaElegir; elegido: string | null; onElegir: (g: GastoParaElegir) => void; onClose: () => void }) {
  const titulo = useId();
  const campo = useRef<HTMLInputElement>(null);
  const final = useRef<HTMLDivElement>(null);
  const resultados = useRef<HTMLDivElement>(null);
  const { gastos, primera, completo, fallo, reintentar } = useGastos();
  const [criterio, setCriterio] = useState<Criterio>({ texto: "", filtros: SIN_FILTROS });
  const [limite, setLimite] = useState(TRAMO);
  const [hoja, setHoja] = useState<TipoDeFiltro | "todos" | null>(null);
  // Con miles de gastos, escribir va delante de la lista.
  const visto = useDeferredValue(criterio);

  const hoy = primera?.hoy ?? "";
  const opciones = useMemo(() => (primera ? opcionesDe(gastos, primera.nombres, { ingreso: para.divisa, preferida: primera.divisa }) : null), [gastos, primera, para.divisa]);
  const meses = useMemo(() => (primera ? mesesConGastos(gastos, primera.hoy) : []), [gastos, primera]);
  const encontrados = useMemo(() => (opciones ? buscar(gastos, visto, { hoy, opciones, separador: SEPARADOR, necesidades: t.app.necesidades }) : []), [gastos, visto, hoy, opciones]);
  const pegados = useMemo(() => porMeses(encontrados, limite), [encontrados, limite]);

  const { filtros: f, texto } = criterio;
  const puestos = activos(f, SEPARADOR);
  const buscado = texto.trim();
  const vacio = buscado === "" && puestos.length === 0;
  const monto = para.importe && para.importe > 0 ? moneyCompleto(para.importe, para.divisa) : null;
  const pueden = useMemo(
    () => (vacio && para.importe && primera ? sugerencias(gastos, { importe: para.importe, divisa: para.divisa, enPreferida: para.divisa === primera.divisa ? para.importe : para.enPreferida }, primera.hoy) : []),
    [vacio, gastos, para.importe, para.divisa, para.enPreferida, primera],
  );

  const arriba = () => {
    setLimite(TRAMO);
    resultados.current?.scrollTo?.({ top: 0 });
  };
  const poner: Poner = (filtros) => {
    setCriterio((c) => ({ ...c, filtros }));
    arriba();
  };
  const escribir = (x: string) => {
    setCriterio((c) => ({ ...c, texto: x }));
    arriba();
  };
  const limpiarTodo = () => {
    setCriterio({ texto: "", filtros: SIN_FILTROS });
    arriba();
  };

  // La lista crece al llegar a su final.
  const quedan = encontrados.length > limite;
  useEffect(() => {
    const el = final.current;
    if (!quedan || !el || typeof IntersectionObserver === "undefined") return;
    const ojo = new IntersectionObserver((e) => e.some((x) => x.isIntersecting) && setLimite((n) => n + TRAMO), { rootMargin: "600px" });
    ojo.observe(el);
    return () => ojo.disconnect();
  }, [quedan, limite]);

  const fichas = ORDEN.filter((x) => puestos.includes(x) || x === "periodo" || x === "cuenta" || x === "categoria" || x === "monto");
  const secciones = (tipos: readonly TipoDeFiltro[], suelta = false) =>
    opciones ? tipos.filter((x) => seOfrece(x, opciones, f)).map((x) => <SeccionDe key={x} tipo={x} f={f} poner={poner} o={opciones} hoy={hoy} meses={meses} suelta={suelta && x !== "moneda"} />) : null;
  const nVer = encontrados.length === 0 ? td.verNada : encontrados.length === 1 ? td.verUno : td.verVarios(encontrados.length);

  const sinGastos = completo && gastos.length === 0;
  const cargando = !primera || (encontrados.length === 0 && !completo);
  return (
    <>
      <Hoja className="elg" etiquetadaPor={titulo} onClose={onClose} inicial={CON_TECLADO ? campo : undefined}>
        <div className="det-h elg-cab">
          <div>
            <h2 id={titulo}>{td.titulo}</h2>
            {monto ? <p>{para.nombre.trim() ? td.paraNombre(para.nombre.trim(), monto) : td.paraMonto(monto)}</p> : null}
          </div>
          <button className="ib cerrar" type="button" onClick={onClose} aria-label={t.app.cerrar}>
            <X aria-hidden={true} focusable={false} />
          </button>
        </div>
        <div className="elg-cols">
          <aside className="elg-filtros" aria-label={tr.filtros}>
            {secciones(ORDEN)}
          </aside>
          <div className="elg-lado">
            <div className="elg-arriba">
              <div className="elg-busca">
                <label className="cap-buscar">
                  <Search aria-hidden={true} focusable={false} />
                  <input ref={campo} type="search" aria-label={td.campo} placeholder={td.campo} autoComplete="off" enterKeyHint="search" maxLength={100} value={texto} onChange={(e) => escribir(e.target.value)} />
                </label>
                <button type="button" className="ib elg-todos" onClick={() => setHoja("todos")} disabled={!opciones} aria-label={puestos.length > 0 ? `${td.todosLosFiltros}. ${td.activos(puestos.length)}` : td.todosLosFiltros}>
                  <SlidersHorizontal aria-hidden={true} focusable={false} />
                  {puestos.length > 0 ? <b aria-hidden="true">{puestos.length}</b> : null}
                </button>
              </div>
              {opciones ? (
                <div className="fil-chips elg-fichas">
                  {fichas.map((x) =>
                    puestos.includes(x) ? (
                      <span key={x} className="elg-puesta">
                        <button type="button" onClick={() => setHoja(x)} aria-haspopup="dialog" aria-label={`${ROTULO[x]}: ${valorDe(x, f, opciones, hoy)}`}>
                          <span>{valorDe(x, f, opciones, hoy)}</span>
                        </button>
                        <button type="button" onClick={() => poner(quitar(f, x))} aria-label={td.quitar(valorDe(x, f, opciones, hoy))}>
                          <X aria-hidden={true} focusable={false} />
                        </button>
                      </span>
                    ) : (
                      <button key={x} type="button" className="fil-chip no elg-sin" aria-haspopup="dialog" onClick={() => setHoja(x)}>
                        <span>{ROTULO[x]}</span>
                        <ChevronDown aria-hidden={true} focusable={false} />
                      </button>
                    ),
                  )}
                  {puestos.length > 0 ? (
                    <button type="button" className="fil-limpiar" onClick={limpiarTodo}>
                      {td.limpiarTodo}
                    </button>
                  ) : null}
                </div>
              ) : null}
            </div>
            <div className="elg-lista" ref={resultados}>
              {pueden.length > 0 ? (
                <section className="elg-pueden">
                  <h3>{td.sugeridosTitulo}</h3>
                  <p>{td.sugeridosTexto(monto!)}</p>
                  {pueden.map((g) => (
                    <FilaRegistro key={g.id} m={g} conFecha abierta={g.id === elegido} onOpen={() => onElegir(g)} />
                  ))}
                </section>
              ) : null}
              {sinGastos ? (
                <div className="elg-nada">
                  <h3>{td.vacioTitulo}</h3>
                  <p>{td.vacioTexto}</p>
                </div>
              ) : (
                <>
                  {encontrados.length > 0 ? (
                    <h3 className="elg-cuantos" role="status">
                      {vacio ? td.todosTusGastos : td.resultados(encontrados.length)}
                    </h3>
                  ) : null}
                  {pegados.map((m) => (
                    <Fragment key={m.mes}>
                      <h4 className="elg-m">
                        <span>{mesEnTexto(m.mes, hoy)}</span>
                        <span aria-label={td.resultados(m.total)}>{m.total}</span>
                      </h4>
                      {m.dias.map((d) => (
                        <div key={d.dia}>
                          <DiaRegistros dia={d.dia} hoy={hoy} gastado={null} divisa={null} />
                          {d.gastos.map((g) => (
                            <FilaRegistro key={g.id} m={g} abierta={g.id === elegido} onOpen={() => onElegir(g)} />
                          ))}
                        </div>
                      ))}
                    </Fragment>
                  ))}
                  <div ref={final} />
                  {fallo ? (
                    <NoCargo onRetry={reintentar} />
                  ) : cargando ? (
                    <div aria-busy="true">
                      <div className="skel" />
                      <div className="skel" style={{ width: "80%" }} />
                      <div className="skel" style={{ width: "60%" }} />
                    </div>
                  ) : encontrados.length === 0 ? (
                    <div className="elg-nada" role="status">
                      <h3>{td.nadaTitulo}</h3>
                      <p>{!buscado ? td.menosFiltros : puestos.length === 0 ? td.nadaTexto(buscado) : puestos.length === 1 ? td.nadaConUno(buscado) : td.nadaConVarios(buscado, puestos.length)}</p>
                      <div>
                        {puestos.length > 0 ? (
                          <button type="button" className="btn-s" onClick={() => poner(SIN_FILTROS)}>
                            {puestos.length === 1 ? td.quitarFiltro : td.quitarFiltros}
                          </button>
                        ) : null}
                        {buscado ? (
                          <button type="button" className="btn-s" onClick={() => escribir("")}>
                            {td.borrarTexto}
                          </button>
                        ) : null}
                      </div>
                    </div>
                  ) : null}
                </>
              )}
            </div>
          </div>
        </div>
      </Hoja>
      {hoja && opciones ? (
        <Hoja className="fil" etiqueta={hoja === "todos" ? td.todosLosFiltros : ROTULO[hoja]} onClose={() => setHoja(null)}>
          <div className="det-h">
            <h2>{hoja === "todos" ? td.todosLosFiltros : ROTULO[hoja]}</h2>
            <button className="ib cerrar" type="button" onClick={() => setHoja(null)} aria-label={t.app.cerrar}>
              <X aria-hidden={true} focusable={false} />
            </button>
          </div>
          <div className="fil-cuerpo elg-hoja">{hoja === "todos" ? secciones(ORDEN) : secciones(hoja === "monto" ? ["monto", "moneda"] : [hoja], true)}</div>
          <div className="fil-pie">
            <button type="button" className="btn-s" disabled={hoja === "todos" ? puestos.length === 0 : !puestos.includes(hoja)} onClick={() => poner(hoja === "todos" ? SIN_FILTROS : quitar(f, hoja))}>
              {hoja === "todos" ? td.limpiarTodo : td.limpiar}
            </button>
            <button type="button" className="btn-p" onClick={() => setHoja(null)}>
              {nVer}
            </button>
          </div>
        </Hoja>
      ) : null}
    </>
  );
}

/** «Reembolsos» con su nombre en los idiomas de la app, como la busca la base (web9_35). `null`: la borró o le puso otro nombre. */
const REEMBOLSOS = new Set(["Reembolsos", "Refunds", "Rückerstattungen", "Remboursements", "Rimborsi", "Terugbetalingen", "Zwroty", "返金", "退款"]);
export function subDeReembolsos(grupos: readonly Categoria[]): string | null {
  return grupos.filter((c) => c.es_ingreso).flatMap((c) => c.subcategorias).find((s) => !s.oculta && REEMBOLSOS.has(s.nombre))?.id ?? null;
}

// ─── Todo junto, para quien lo monta ───────────────────────────────────────────────────────────────────────────

export interface Devolucion {
  /** El botón grande o, con un gasto elegido, su tarjeta. Va bajo la categoría. */
  campo: ReactNode;
  /** El buscador, si está abierto. Va fuera de la hoja de quien lo monta, que es un formulario. */
  buscador: ReactNode;
}

/**
 * El gasto al que devuelve un ingreso. `gasto` es su id y lo guarda quien lo monta, con lo demás de su formulario. `sin`: el ingreso
 * que se está editando, que no cuenta entre lo ya devuelto.
 */
export function useDevolucion({ gasto, onGasto, sin = null, para, dia, tasa: escrita = null, deshabilitado }: { gasto: string | null; onGasto: (id: string | null) => void; sin?: string | null; para: ParaElegir; dia: string; /** Una tasa puesta a mano, si es a la moneda del gasto. */ tasa?: { a: string; vale: number } | null; deshabilitado?: boolean }): Devolucion {
  const [buscando, setBuscando] = useState(false);
  const [fila, setFila] = useState<GastoParaElegir | null>(null);
  const [leido, setLeido] = useState<{ id: string; r: GastoElegido } | null>(null);
  const [intento, setIntento] = useState(0);
  const [fallo, setFallo] = useState<"no_vale" | "red" | null>(null);
  const quitarlo = useRef(onGasto);
  quitarlo.current = onGasto;

  useEffect(() => {
    if (!gasto) return;
    let vigente = true;
    setFallo(null);
    getJson<GastoElegido>(`/api/registros?${new URLSearchParams({ para: "devolucion", gasto, ...(sin ? { sin } : {}) }).toString()}`).then(
      (r) => {
        if (!vigente) return;
        if (r.gasto) return setLeido({ id: gasto, r });
        // Se borró o pasó a un grupo con la hoja abierta.
        setFallo("no_vale");
        quitarlo.current(null);
      },
      () => vigente && setFallo("red"),
    );
    return () => {
      vigente = false;
    };
  }, [gasto, sin, intento]);

  const suyo = gasto && leido?.id === gasto ? leido.r : null;
  const elGasto = suyo?.gasto ?? (fila?.id === gasto ? fila : null);
  const otra = elGasto !== null && elGasto.divisa !== para.divisa;
  const aMano = otra && escrita?.a === elGasto.divisa ? escrita.vale : null;
  const delDia = useTasa(para.divisa, elGasto?.divisa ?? para.divisa, dia, otra && aMano === null);
  const tasa = aMano ?? delDia;
  const esta = !para.importe || para.importe <= 0 ? null : !otra ? para.importe : tasa === null ? null : para.importe * tasa;
  const previa = suyo && esta !== null ? previaDe(suyo.mi_parte, suyo.duda, esta) : null;

  const cambiar = (id: string | null) => {
    setFallo(null);
    onGasto(id);
  };
  return {
    campo: (
      <>
        {gasto ? (
          <TarjetaDevolucion gasto={elGasto} previa={previa} onCambiar={() => setBuscando(true)} onQuitar={() => cambiar(null)} deshabilitado={deshabilitado} />
        ) : (
          <BotonDevolucion onClick={() => setBuscando(true)} deshabilitado={deshabilitado} />
        )}
        {fallo === "red" ? <NoCargo onRetry={() => setIntento((n) => n + 1)} /> : null}
        {fallo === "no_vale" ? (
          <p className="err-line" role="alert">
            {td.fallo}
          </p>
        ) : null}
      </>
    ),
    buscador: buscando ? (
      <ElegirGasto
        para={para}
        elegido={gasto}
        onClose={() => setBuscando(false)}
        onElegir={(g) => {
          setFila(g);
          setBuscando(false);
          cambiar(g.id);
        }}
      />
    ) : null,
  };
}
