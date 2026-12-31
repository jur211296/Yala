/**
 * Los filtros de Registros, como los de la app (lote 3 de la auditoría del 16-dic-2026): el período con sus flechas, la hoja
 * «Filtros» (`RecordsFiltersView`) y los chips de lo aplicado. Aquí solo se pintan: las reglas de marcar y quitar están en
 * `api.ts`, los períodos en `periodos.ts` y los filtros los aplica el servidor (`lecturas/registros.ts`).
 *
 * En la hoja se elige en borrador y «Aplicar» lo pone todo de una vez; cerrarla lo deja como estaba y, si había cambios, pregunta
 * antes. Es también la hoja de Estadísticas. «Limpiar filtros» los quita, aplica y cierra. Cada valor puede estar en «Mostrar solo» o en «Ocultar», nunca en los dos,
 * y los dos modos conviven. El pie y la pregunta (`PieDeFiltros`, `useCierre`) son también los de la
 * hoja del Panel.
 */
import { useEffect, useId, useRef, useState, type ReactNode } from "react";
import { Calendar, ChevronDown, ChevronLeft, ChevronRight, Search, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { tEstadisticas as te } from "../i18n/areas/estadisticas";
import { tMiMes as tm } from "../i18n/areas/mi-mes";
import { tPagos } from "../i18n/areas/pagos";
import { tRegistros as tr } from "../i18n/areas/registros";
import { tFiltros as tf } from "../i18n/areas/registros-filtros";
import { cicloEntero, formaDelRango, limites, mover, PERIODOS, type Calendario, type Periodo, type TipoPeriodo } from "../../worker/lecturas/periodos";
import {
  CON_LADOS,
  marcar,
  marcarSubcategoria,
  mismosFiltros,
  monedaDelMonto,
  montoDe,
  plano,
  poner,
  sinMontoSuelto,
  unicoHormiga,
  valores,
  type Categoria,
  type ConLados,
  type Cuenta,
  type Filtros,
  type OpcionesRegistros,
} from "./api";
import { money, moneyParts } from "./format";
import { Hoja } from "./Hoja";
import { fechasDelCiclo, HojaDiaDeCobro } from "./MiMes";
import { usePreferencias } from "./preferencias";
import { tipoALaVista } from "./registro";
import { NoCargo } from "./Shell";
import { COLOR_POR_DEFECTO, colorSeguro } from "./simbolos";
import "./registros-filtros.css";
import "./registros/elegir.css";

const t = texts();

// ─── El período ────────────────────────────────────────────────────────────────────────────────────────────────

const NOMBRES: Record<TipoPeriodo, string> = {
  semana: tr.semana, "7dias": tr.d7, "30dias": tr.d30, mes: tr.mes, pasado: tr.pasado, cobro: tm.nombre, cobro_pasado: tm.pasado, anio: tr.anio, anio_pasado: tr.anioPasado, todo: tr.todo, rango: tr.rango,
};

const fecha = (day: string) => {
  const [y, m, d] = day.split("-").map(Number);
  return new Date(y!, m! - 1, d!);
};

/** «1–15 oct»; el año solo si no es el actual. */
function textoDias(desde: string, hasta: string, hoy: string): string {
  const conAnio = desde.slice(0, 4) !== hoy.slice(0, 4) || hasta.slice(0, 4) !== hoy.slice(0, 4);
  return new Intl.DateTimeFormat(locale(), { day: "numeric", month: "short", ...(conAnio ? { year: "numeric" } : {}) }).formatRange(fecha(desde), fecha(hasta));
}

/** El nombre de un período: el suyo, «Mi mes · 25 dic – 24 ene» o, en un rango, «agosto de 2026», «2024» o sus días. */
export function nombrePeriodo(p: Periodo, cal: Calendario): string {
  const ciclo = cal.diaDeCobro ? cicloEntero(p, cal) : null;
  if (ciclo) return `${NOMBRES[p.tipo]} · ${fechasDelCiclo(ciclo)}`;
  if (p.tipo !== "rango") return NOMBRES[p.tipo];
  const { desde, hasta } = limites(p, cal);
  const forma = formaDelRango(p, cal);
  if (forma === "anio") return desde.slice(0, 4);
  return forma === "mes" ? new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric" }).format(fecha(desde)) : textoDias(desde, hasta, cal.hoy);
}

const DIA = /^(19[7-9]|2\d\d)\d-\d\d-\d\d$/;

/**
 * «Mi mes» nunca va a secas: sin día elegido dice qué es, y elegirlo pregunta «¿Qué día te pagan?»; con día, sus fechas van al
 * lado. El día se cambia en el mismo menú.
 */
export function SelectorPeriodo({ periodo, cal: calDeLaPagina, onChange }: { periodo: Periodo; cal: Calendario; onChange: (p: Periodo) => void }) {
  // El día recién guardado, sin esperar a que la página vuelva a leer.
  const { diaDeCobro } = usePreferencias();
  const cal = { ...calDeLaPagina, diaDeCobro };
  const [eligiendoDia, setEligiendoDia] = useState(false);
  const lim = limites(periodo, cal);
  const [aMano, setAMano] = useState(false);
  // Lo que se está escribiendo: una fecha a medias («0002-…») no se pide.
  const [fechas, setFechas] = useState(lim);
  useEffect(() => setFechas(lim), [lim.desde, lim.hasta]);
  const ciclo = cicloEntero(periodo, cal);
  const [antes, despues] = [mover(periodo, -1, cal), mover(periodo, 1, cal)];

  const elegir = (p: Periodo) => {
    setAMano(false);
    onChange(p);
  };
  const escribir = (cual: "desde" | "hasta", v: string) => {
    const f = { ...fechas, [cual]: v };
    setFechas(f);
    if (!DIA.test(f.desde) || !DIA.test(f.hasta)) return;
    // Si se cruzan, manda la que se acaba de escribir.
    onChange({ tipo: "rango", ...(f.desde <= f.hasta ? f : { desde: v, hasta: v }) });
  };

  /** La elegida, con su nombre: sus fechas ya están al lado del menú. */
  const textoDe = (x: TipoPeriodo) => (x === periodo.tipo || (x !== "cobro" && x !== "cobro_pasado") ? NOMBRES[x] : diaDeCobro === null ? `${NOMBRES[x]} · ${tm.queEs}` : nombrePeriodo({ tipo: x }, cal));

  return (
    <div className="per" role="group" aria-label={t.app.fecha}>
      <button className="per-f" type="button" aria-label={tr.anterior} disabled={!antes} onClick={() => antes && elegir(antes)}>
        <ChevronLeft aria-hidden={true} focusable={false} />
      </button>
      <label className="cap-sel on">
        <Calendar aria-hidden={true} focusable={false} />
        <select
          aria-label={t.app.fecha}
          value={periodo.tipo}
          onChange={(e) => {
            if (e.target.value === "dia_de_cobro" || (e.target.value === "cobro" && diaDeCobro === null)) return setEligiendoDia(true);
            if (e.target.value !== "a_mano") return elegir({ tipo: e.target.value as TipoPeriodo });
            setAMano(true);
            // De «Todo el tiempo» salen diez años: se empieza por este mes.
            onChange({ tipo: "rango", ...limites(periodo.tipo === "todo" ? { tipo: "mes" } : periodo, cal) });
          }}
        >
          {periodo.tipo === "rango" ? <option value="rango">{nombrePeriodo(periodo, cal)}</option> : null}
          {PERIODOS.filter((x) => x !== "rango" && (x !== "cobro_pasado" || diaDeCobro !== null || periodo.tipo === x)).map((x) => (
            <option key={x} value={x}>
              {textoDe(x)}
            </option>
          ))}
          {diaDeCobro === null ? null : <option value="dia_de_cobro">{tm.fila(diaDeCobro)}</option>}
          <option value="a_mano">{tr.rango}</option>
        </select>
        <ChevronDown aria-hidden={true} focusable={false} />
      </label>
      <button className="per-f" type="button" aria-label={tr.siguiente} disabled={!despues} onClick={() => despues && elegir(despues)}>
        <ChevronRight aria-hidden={true} focusable={false} />
      </button>
      {aMano && periodo.tipo === "rango" ? (
        <span className="per-fechas">
          <input type="date" aria-label={tr.desde} value={fechas.desde} onChange={(e) => escribir("desde", e.target.value)} />
          <span aria-hidden="true">–</span>
          <input type="date" aria-label={tr.hasta} value={fechas.hasta} onChange={(e) => escribir("hasta", e.target.value)} />
        </span>
      ) : periodo.tipo !== "todo" && !(periodo.tipo === "rango" && formaDelRango(periodo, cal) === "dias") ? (
        <span className="per-dias">{ciclo ? fechasDelCiclo(ciclo) : textoDias(lim.desde, lim.hasta, cal.hoy)}</span>
      ) : null}
      {eligiendoDia ? (
        <HojaDiaDeCobro
          hoy={cal.hoy}
          onClose={() => setEligiendoDia(false)}
          onGuardado={() => {
            setEligiendoDia(false);
            elegir({ tipo: "cobro" });
          }}
        />
      ) : null}
    </div>
  );
}

// ─── Los chips de lo aplicado ──────────────────────────────────────────────────────────────────────────────────

const TIPOS: Record<string, string> = { gasto: tr.gastos, ingreso: tr.ingresos, transferencia: tr.transferencia };

function simbolo(divisa: string | null): string {
  return moneyParts(0, divisa)?.antes.trim() ?? "";
}

/** El nombre de una cuenta; si otra se llama igual, con su divisa. */
function nombreCuenta(c: { nombre: string; divisa: string | null }, todas: readonly { nombre: string }[]): string {
  return todas.filter((x) => x.nombre === c.nombre).length > 1 && c.divisa ? `${c.nombre} · ${c.divisa}` : c.nombre;
}

function nombreDe(clave: ConLados, v: string, o: OpcionesRegistros | null, cuentas: readonly Cuenta[]): string {
  if (clave === "divisa") return v;
  if (clave === "necesidad") return t.app.necesidades[v] ?? v;
  if (clave === "cuenta") {
    const todas = o?.cuentas ?? cuentas;
    const c = todas.find((x) => x.id === v);
    return c ? nombreCuenta(c, todas) : "…";
  }
  const lista = clave === "etiqueta" ? o?.etiquetas : o?.categorias.flatMap((c) => [c, ...c.subcategorias]);
  return lista?.find((x) => x.id === v)?.nombre ?? "…";
}

/** Cada filtro puesto, con su nombre y los filtros sin él. */
function chipsDe(filtros: Filtros, opciones: OpcionesRegistros | null, cuentas: readonly Cuenta[], sinTipo?: boolean): { key: string; texto: string; sin: Filtros; oculto?: boolean }[] {
  const chips: { key: string; texto: string; sin: Filtros; oculto?: boolean }[] = [];
  for (const clave of CON_LADOS) {
    for (const oculto of [false, true]) {
      for (const v of valores(filtros, oculto ? `no_${clave}` : clave)) {
        const nombre = nombreDe(clave, v, opciones, cuentas);
        chips.push({ key: `${clave}-${v}`, texto: oculto ? tr.sin(nombre) : tr.solo(nombre), sin: marcar(filtros, clave, oculto, [v], false), oculto });
      }
    }
  }
  if (!sinTipo) for (const v of valores(filtros, "tipo")) chips.push({ key: v, texto: TIPOS[v] ?? v, sin: poner(filtros, "tipo", valores(filtros, "tipo").filter((x) => x !== v)) });
  if (filtros.monto) {
    const [op, a, b] = filtros.monto.split(":");
    const divisa = opciones ? monedaDelMonto(filtros, opciones.divisas) : null;
    const texto = op === "entre" ? `${money(Number(a), divisa)} – ${money(Number(b), divisa)}` : `${op === "mayor" ? ">" : "<"} ${money(Number(a), divisa)}`;
    chips.push({ key: "monto", texto, sin: poner(filtros, "monto", "") });
  }
  if (filtros.nota) chips.push({ key: "nota", texto: `“${filtros.nota}”`, sin: poner(filtros, "nota", "") });
  if (filtros.hormiga) chips.push({ key: "hormiga", texto: unicoHormiga(filtros.hormiga) ?? te.hormiga, sin: poner(filtros, "hormiga", "") });
  return chips;
}

/** Los nombres de los filtros puestos, para decir en «Exportar» qué se aplica. */
export const nombresDeFiltros = (filtros: Filtros, opciones: OpcionesRegistros | null, cuentas: readonly Cuenta[]): string[] => chipsDe(filtros, opciones, cuentas).map((c) => c.texto);

export function ChipsFiltros({
  filtros,
  opciones,
  cuentas,
  sinTipo,
  onChange,
  onLimpiar,
}: {
  filtros: Filtros;
  opciones: OpcionesRegistros | null;
  /** Las del Panel: dan el nombre mientras llegan las opciones. */
  cuentas: readonly Cuenta[];
  /** El tipo ya se ve elegido en otro sitio (`SelectorTipo`): no se repite en un chip. */
  sinTipo?: boolean;
  onChange: (f: Filtros) => void;
  onLimpiar: () => void;
}) {
  const chips = chipsDe(filtros, opciones, cuentas, sinTipo);
  if (chips.length === 0) return null;
  return (
    <div className="fil-chips" role="group" aria-label={tr.filtros}>
      {chips.map((c) => (
        <button key={c.key} type="button" className={`fil-chip${c.oculto ? " no" : ""}`} aria-label={`${c.texto}. ${tr.quitar}`} title={tr.quitar} onClick={() => onChange(c.sin)}>
          <span>{c.texto}</span>
          <X aria-hidden={true} focusable={false} />
        </button>
      ))}
      <button type="button" className="fil-limpiar" onClick={onLimpiar}>
        {tr.limpiar}
      </button>
    </div>
  );
}

// ─── Todos, Gastos o Ingresos ─────────────────────────────────────────────────────────────────────────────────

export function SelectorTipo({ filtros, onChange }: { filtros: Filtros; onChange: (f: Filtros) => void }) {
  const puesto = tipoALaVista(filtros);
  return (
    <div className="reg-tipo" role="group" aria-label={tr.tipo}>
      {([["", tPagos.todos], ["gasto", tr.gastos], ["ingreso", tr.ingresos]] as const).map(([v, nombre]) => (
        <button key={v} type="button" aria-pressed={puesto === v} onClick={() => onChange(poner(filtros, "tipo", v))}>
          {nombre}
        </button>
      ))}
    </div>
  );
}

// ─── La hoja ───────────────────────────────────────────────────────────────────────────────────────────────────

/** Una opción que se marca. `otro`: está en el otro modo, y se dice con su palabra («Sin Uber»). */
function Opcion({ nombre, nota, marcada, otro, color, onClick }: { nombre: string; nota?: string; marcada: boolean | "mixed"; otro?: string | false; color?: string | null; onClick: () => void }) {
  return (
    <button type="button" className={`fil-op${otro ? " otro" : ""}`} aria-pressed={marcada} onClick={onClick}>
      {color !== undefined ? <i style={{ background: colorSeguro(color, COLOR_POR_DEFECTO) }} aria-hidden="true" /> : null}
      <span>
        {otro || nombre}
        {nota ? <small> · {nota}</small> : null}
      </span>
    </button>
  );
}

function Seccion({ titulo, children }: { titulo: string; children: ReactNode }) {
  const id = useId();
  return (
    <section className="fil-s" role="group" aria-labelledby={id}>
      <h3 id={id}>{titulo}</h3>
      {children}
    </section>
  );
}

/** Marca o quita la categoría entera; las suyas que ya estaban sueltas dejan de hacer falta. */
function alternarCategoria(filtros: Filtros, ocultar: boolean, c: Categoria): Filtros {
  const entera = valores(filtros, ocultar ? "no_categoria" : "categoria").includes(c.id);
  return marcar(marcar(filtros, "categoria", ocultar, c.subcategorias.map((s) => s.id), false), "categoria", ocultar, [c.id], !entera);
}

/** Lo que casa con lo escrito: primero las categorías enteras y después las subcategorías, como en la app (`categorySearchResults`). */
export function categoriasQueCasan(categorias: readonly Categoria[], texto: string): { categoria: Categoria; sub: Categoria["subcategorias"][number] | null }[] {
  const buscado = plano(texto.trim());
  if (!buscado) return [];
  const casa = (nombre: string) => plano(nombre).includes(buscado);
  return [
    ...categorias.filter((c) => casa(c.nombre)).map((categoria) => ({ categoria, sub: null })),
    ...categorias.flatMap((categoria) => categoria.subcategorias.filter((s) => casa(s.nombre)).map((sub) => ({ categoria, sub }))),
  ];
}

/** Las categorías con su buscador: con algo escrito, solo lo que casa, en una lista para tocar. */
function Categorias({ categorias, filtros, ocultar, onChange }: { categorias: readonly Categoria[]; filtros: Filtros; ocultar: boolean; onChange: (f: Filtros) => void }) {
  const [texto, setTexto] = useState("");
  const puestas = valores(filtros, ocultar ? "no_categoria" : "categoria");
  const enElOtro = valores(filtros, ocultar ? "categoria" : "no_categoria");
  const casan = categoriasQueCasan(categorias, texto);
  return (
    <>
      <label className="cap-buscar fil-buscar">
        <Search aria-hidden={true} focusable={false} />
        <input
          type="search"
          aria-label={tf.buscaCategoria}
          placeholder={tf.buscaCategoria}
          value={texto}
          maxLength={60}
          onChange={(e) => setTexto(e.target.value)}
          // Intro aquí no aplica los filtros: se está buscando.
          onKeyDown={(e) => e.key === "Enter" && e.preventDefault()}
        />
      </label>
      {!texto.trim() ? (
        categorias.map((c) => <CategoriaConHijas key={c.id} c={c} filtros={filtros} ocultar={ocultar} onChange={onChange} />)
      ) : casan.length === 0 ? (
        <p className="fil-nota" role="status">
          {tf.ningunaCategoria(texto.trim())}
        </p>
      ) : (
        <div className="fil-ops">
          {casan.map(({ categoria: c, sub }) => {
            const { id, nombre } = sub ?? c;
            return (
              <Opcion
                key={id}
                nombre={nombre}
                nota={sub ? c.nombre : tf.todaLaCategoria}
                color={c.color}
                marcada={puestas.includes(c.id) || puestas.includes(id)}
                otro={enElOtro.includes(id) && (ocultar ? tr.solo(nombre) : tr.sin(nombre))}
                onClick={() => onChange(sub ? marcarSubcategoria(filtros, ocultar, c.id, c.subcategorias.map((s) => s.id), sub.id) : alternarCategoria(filtros, ocultar, c))}
              />
            );
          })}
        </div>
      )}
    </>
  );
}

function CategoriaConHijas({ c, filtros, ocultar, onChange }: { c: Categoria; filtros: Filtros; ocultar: boolean; onChange: (f: Filtros) => void }) {
  const puestas = valores(filtros, ocultar ? "no_categoria" : "categoria");
  const enElOtro = valores(filtros, ocultar ? "categoria" : "no_categoria");
  const hijas = c.subcategorias.map((s) => s.id);
  const entera = puestas.includes(c.id);
  const algunas = hijas.some((h) => puestas.includes(h));
  const [abierta, setAbierta] = useState(algunas || hijas.some((h) => enElOtro.includes(h)));
  const id = useId();
  const otro = (v: string, nombre: string) => enElOtro.includes(v) && (ocultar ? tr.solo(nombre) : tr.sin(nombre));
  return (
    <div className="fil-cat">
      <div className="fil-cat-h">
        <Opcion
          nombre={c.nombre}
          color={c.color}
          marcada={entera || (algunas && "mixed")}
          otro={otro(c.id, c.nombre)}
          onClick={() => onChange(alternarCategoria(filtros, ocultar, c))}
        />
        {hijas.length > 0 ? (
          <button type="button" className="fil-abrir" aria-expanded={abierta} aria-controls={id} aria-label={`${c.nombre}: ${tr.subcategorias}`} onClick={() => setAbierta(!abierta)}>
            <ChevronDown aria-hidden={true} focusable={false} />
          </button>
        ) : null}
      </div>
      {abierta ? (
        <div className="fil-ops fil-hijas" id={id}>
          {c.subcategorias.map((s) => (
            <Opcion key={s.id} nombre={s.nombre} marcada={entera || puestas.includes(s.id)} otro={otro(s.id, s.nombre)} onClick={() => onChange(marcarSubcategoria(filtros, ocultar, c.id, hijas, s.id))} />
          ))}
        </div>
      ) : null}
    </div>
  );
}

/**
 * Cerrar una hoja de filtros. Con cambios sin aplicar pregunta «¿Descartar los filtros?», como la app (REG-30); sin ellos, cierra.
 * `pregunta` se pinta al lado de la hoja, no dentro.
 */
export function useCierre(cambio: boolean, onClose: () => void): { cerrar: () => void; pregunta: ReactNode } {
  const [preguntando, setPreguntando] = useState(false);
  const titulo = useId();
  const seguir = () => setPreguntando(false);
  return {
    cerrar: () => (cambio ? setPreguntando(true) : onClose()),
    pregunta: preguntando ? (
      <Hoja className="eleg-pregunta" etiquetadaPor={titulo} onClose={seguir}>
        <h2 id={titulo}>{tf.descartarTitulo}</h2>
        <p>{tf.descartarTexto}</p>
        <div className="reg-acc">
          <button className="btn-s" type="button" onClick={seguir}>
            {tf.seguirEligiendo}
          </button>
          <button className="btn-s reg-peligro" type="button" onClick={onClose}>
            {tf.descartar}
          </button>
        </div>
      </Hoja>
    ) : null,
  };
}

/** El pie de una hoja de filtros. «Limpiar filtros» los quita, aplica y cierra de una vez, como en la app (REG-29). */
export function PieDeFiltros({ hayQueLimpiar, listo, onLimpiar }: { hayQueLimpiar: boolean; listo: boolean; onLimpiar: () => void }) {
  return (
    <div className="fil-pie">
      <button className="btn-s" type="button" disabled={!hayQueLimpiar} onClick={onLimpiar}>
        {tf.limpiarFiltros}
      </button>
      <button className="btn-p" type="submit" disabled={!listo}>
        {tr.aplicar}
      </button>
    </div>
  );
}

/** Con qué sección a la vista se abre la hoja: la del botón que la abrió. */
export type SeccionFiltros = "cuenta" | "categoria";

export function HojaFiltros({
  filtros,
  opciones,
  fallo,
  seccion,
  sinTransferencias,
  onRetry,
  onAplicar,
  onClose,
}: {
  filtros: Filtros;
  opciones: OpcionesRegistros | null;
  fallo: boolean;
  seccion?: SeccionFiltros;
  /** En Estadísticas las transferencias no cuentan: ese tipo no se ofrece. */
  sinTransferencias?: boolean;
  onRetry: () => void;
  onAplicar: (f: Filtros) => void;
  onClose: () => void;
}) {
  const [f, setF] = useState(filtros);
  const [ocultar, setOcultar] = useState(false);
  const [op0 = "", a0 = "", b0 = ""] = (filtros.monto ?? "").split(":");
  const [monto, setMonto] = useState({ op: op0, a: a0, b: b0 });
  const titulo = useId();
  const donde = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (seccion && opciones) donde.current?.querySelector(`[data-seccion="${seccion}"]`)?.scrollIntoView({ block: "start" });
  }, [seccion, opciones]);

  const opcionesDe = (clave: ConLados, lista: { id: string; nombre: string; nota?: string; color?: string | null }[]) => {
    const puestas = valores(f, ocultar ? `no_${clave}` : clave);
    const enElOtro = valores(f, ocultar ? clave : `no_${clave}`);
    return (
      <div className="fil-ops">
        {lista.map((x) => (
          <Opcion
            key={x.id}
            nombre={x.nota ? `${x.nombre} · ${x.nota}` : x.nombre}
            color={x.color}
            marcada={puestas.includes(x.id)}
            otro={enElOtro.includes(x.id) && (ocultar ? tr.solo(x.nombre) : tr.sin(x.nombre))}
            onClick={() => setF(marcar(f, clave, ocultar, [x.id], !puestas.includes(x.id)))}
          />
        ))}
      </div>
    );
  };

  const moneda = opciones ? monedaDelMonto(f, opciones.divisas) : null;
  const elMonto = monto.op ? montoDe(monto.op, monto.a, monto.b) : "";
  // Un importe a medias no se aplica en silencio: se enseña qué falta.
  const montoMal = monto.op !== "" && moneda !== null && elMonto === null;
  const aplicar = () => {
    if (!opciones || montoMal) return;
    onAplicar(sinMontoSuelto(poner(poner(f, "monto", elMonto ?? ""), "nota", (f.nota ?? "").trim()), opciones.divisas));
  };
  const cambio = !mismosFiltros(poner(f, "nota", (f.nota ?? "").trim()), filtros) || monto.op !== op0 || (monto.op !== "" && (monto.a !== a0 || monto.b !== b0));
  const { cerrar, pregunta } = useCierre(cambio, onClose);
  const casilla = (cual: "a" | "b", etiqueta: string) => (
    <label className="fil-num">
      <span aria-hidden="true">{simbolo(moneda)}</span>
      <input inputMode="decimal" autoComplete="off" aria-label={etiqueta} aria-invalid={montoMal && montoDe("mayor", monto[cual], "") === null} placeholder="0" value={monto[cual]} maxLength={15} onChange={(e) => setMonto({ ...monto, [cual]: e.target.value })} />
    </label>
  );

  return (
    <>
    <Hoja className="fil" etiquetadaPor={titulo} onClose={cerrar} onSubmit={aplicar}>
      <div className="det-h">
        <h2 id={titulo}>{tr.filtros}</h2>
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="seg" role="group" aria-label={tr.filtros}>
        <button type="button" aria-pressed={!ocultar} onClick={() => setOcultar(false)}>
          {tr.mostrarSolo}
        </button>
        <button type="button" aria-pressed={ocultar} onClick={() => setOcultar(true)}>
          {tr.ocultar}
        </button>
      </div>
      <p className="fil-nota" aria-live="polite">
        {ocultar ? tr.ocultarExplica : tr.soloExplica} {tr.combinan}
      </p>

      {!opciones ? (
        fallo ? (
          <NoCargo onRetry={onRetry} />
        ) : (
          <div aria-busy="true">
            <div className="skel" style={{ width: "40%" }} />
            <div className="skel" />
            <div className="skel" style={{ width: "70%" }} />
          </div>
        )
      ) : (
        <div className="fil-cuerpo" ref={donde}>
          <div data-seccion="cuenta">
            <Seccion titulo={tr.cuentas}>
              {opcionesDe("cuenta", opciones.cuentas.map((c) => ({ ...c, nombre: nombreCuenta(c, opciones.cuentas), nota: c.archivada ? tr.archivada : undefined })))}
            </Seccion>
          </div>
          <Seccion titulo={tr.tipo}>
            {ocultar ? (
              <p className="fil-nota">{tr.tipoEnSolo}</p>
            ) : (
              <div className="fil-ops">
                {Object.entries(TIPOS).filter(([v]) => !sinTransferencias || v !== "transferencia").map(([v, nombre]) => {
                  const puestos = valores(f, "tipo");
                  const marcado = puestos.includes(v);
                  return <Opcion key={v} nombre={nombre} marcada={marcado} onClick={() => setF(poner(f, "tipo", marcado ? puestos.filter((x) => x !== v) : [...puestos, v]))} />;
                })}
              </div>
            )}
          </Seccion>
          <div data-seccion="categoria">
            <Seccion titulo={tr.categorias}>
              <Categorias categorias={opciones.categorias} filtros={f} ocultar={ocultar} onChange={setF} />
            </Seccion>
          </div>
          {opciones.etiquetas.length > 0 ? <Seccion titulo={tr.etiquetas}>{opcionesDe("etiqueta", opciones.etiquetas)}</Seccion> : null}
          <Seccion titulo={tr.necesidad}>{opcionesDe("necesidad", Object.entries(t.app.necesidades).map(([id, nombre]) => ({ id, nombre })))}</Seccion>
          {opciones.divisas.length > 1 ? <Seccion titulo={tr.moneda}>{opcionesDe("divisa", opciones.divisas.map((d) => ({ id: d, nombre: d })))}</Seccion> : null}
          <Seccion titulo={tr.monto}>
            {moneda === null ? (
              <p className="fil-nota">{ocultar ? tr.unaVisible : tr.unaMoneda}</p>
            ) : (
              <div className="fil-monto">
                <label className="cap-sel">
                  <select aria-label={tr.monto} value={monto.op} onChange={(e) => setMonto({ ...monto, op: e.target.value })}>
                    <option value="">{tr.cualquiera}</option>
                    <option value="mayor">{tr.mayor}</option>
                    <option value="menor">{tr.menor}</option>
                    <option value="entre">{tr.entre}</option>
                  </select>
                  <ChevronDown aria-hidden={true} focusable={false} />
                </label>
                {monto.op ? casilla("a", monto.op === "entre" ? tr.mayor : tr.monto) : null}
                {monto.op === "entre" ? casilla("b", tr.menor) : null}
              </div>
            )}
          </Seccion>
          <input className="fil-texto" type="text" aria-label={tr.nota} placeholder={tr.nota} value={f.nota ?? ""} maxLength={60} onChange={(e) => setF(poner(f, "nota", e.target.value))} />
        </div>
      )}

      <PieDeFiltros hayQueLimpiar={cambio || Object.keys(filtros).length > 0} listo={opciones !== null && !montoMal} onLimpiar={() => onAplicar({})} />
    </Hoja>
    {pregunta}
    </>
  );
}
