/**
 * La fila de un registro como la de la app (`RecordRowView`), lote 4 de «Yala web como la app»: una tarjeta con el
 * círculo de 40 px del color de la categoría y su ícono, el título (la nota; si no hay, la subcategoría o la categoría),
 * «subcategoría • cuenta» (sin nota, solo la cuenta), las etiquetas en píldoras de su color y el grupo del que viene, y a la derecha
 * la cifra (`Monto`), sin «+» y en gris si no es gasto ni ingreso, y la píldora de necesidad.
 *
 * La píldora de necesidad sale como en la app: solo en un gasto con subcategoría (`showsNeedPill`). Un gasto de grupo que
 * aún no tiene subcategoría lleva el «!» rosa en el círculo (lote 2).
 *
 * Con `ancha` (Registros) la fila va en columnas: nombre, categoría, cuenta, necesidad e importe. En el celular esas
 * columnas no caben y vuelve la línea «subcategoría • cuenta» (`registros-filtros.css`).
 *
 * Eligiendo varios (YAL-849), la fila entera es la casilla (`eleccion`), y la cabecera del día marca los suyos.
 *
 * Con `onMenu` (Registros, YAL-850), el clic derecho y el «⋯» del final abren el menú del registro.
 *
 * También la cabecera de cada día (`DiaRegistros`), con lo gastado ese día, y el detalle (`DetalleRegistro`), que
 * Registros pinta a la derecha en escritorio y en una hoja en el celular y desde ⌘K.
 */
import type { ReactNode } from "react";
import { Check, Ellipsis, Undo2, Users } from "lucide-react";
import { locale, localeNumeros, texts } from "../i18n";
import { tRegistrosDetalle as td } from "../i18n/areas/registros-detalle";
import { tRegistros as tr0 } from "../i18n/areas/registros";
import { tAcciones as ta } from "../i18n/areas/registros-acciones";
import { tVarios as tv } from "../i18n/areas/registros-varios";
import { tDevolucion } from "../i18n/areas/devoluciones-e";
import { tMiParte } from "../i18n/areas/devoluciones-e-detalle";
import type { DetalleRegistro as Extra } from "../../worker/lecturas/registros";
import type { Movimiento } from "./api";
import { dayLabel, diaDeLista, moneyCompleto } from "./format";
import { Monto, MontoCompleto } from "./Monto";
import { categoriaDeFila, cuentaDeFila, etiquetasVisibles, formatoTasa, lineasDeFila, muestraNecesidad, tituloDe, tonoDeFila } from "./registro";
import "./calendario.css";
import { ConCifra } from "./registros/MiParteGasto";
import { COLOR_POR_DEFECTO, colorSeguro, iconoLucide } from "./simbolos";

const t = texts();

/** El rosa de marca con que la app marca un gasto de grupo que aún no tiene subcategoría (`Color.hotPink`). */
const ROSA_SIN_CLASIFICAR = "#FF0080";

/** Los colores de la píldora de necesidad (`SubcategoryNeed.color` de la app). */
export const COLOR_NECESIDAD: Record<string, string> = {
  esencial: "#F59E0B",
  prioritaria: "#8B5CF6",
  opcional: "#FB7185",
  sin_clasificacion: "#8E8E93",
};

export function Pildora({ color, children }: { color: string; children: ReactNode }) {
  return (
    <span className="pildora" style={{ ["--dot" as string]: color }}>
      {children}
    </span>
  );
}

/** El círculo de la fila: el ícono y el color de la categoría; el «!» rosa en un gasto de grupo sin subcategoría; «↩» en una devolución. */
export function CirculoRegistro({ m, grande }: { m: Movimiento; grande?: boolean }) {
  if (m.devolucion) {
    return (
      <span className={`circ circ-dev${grande ? " grande" : ""}`} aria-hidden="true">
        <Undo2 size={grande ? 30 : 20} strokeWidth={2.2} aria-hidden={true} focusable={false} />
      </span>
    );
  }
  const sinClasificar = m.gasto_de_grupo && !m.subcategoria_id;
  const Icono = iconoLucide(m.icono);
  return (
    <span className={`circ${grande ? " grande" : ""}`} style={{ background: sinClasificar ? ROSA_SIN_CLASIFICAR : colorSeguro(m.color, COLOR_POR_DEFECTO) }} aria-hidden="true">
      {sinClasificar ? "!" : <Icono size={grande ? 30 : 20} strokeWidth={2.2} aria-hidden={true} focusable={false} />}
    </span>
  );
}

function CifraRegistro({ m }: { m: Movimiento }) {
  return <MontoCompleto importe={m.importe} divisa={m.divisa} className={`amt${tonoDeFila(m)}`} />;
}

/** Hasta tres etiquetas y «+N», como la fila de la app; el lector de pantalla oye también las que no se ven. */
export function Etiquetas({ etiquetas, colores }: { etiquetas: readonly string[]; colores?: readonly (string | null)[] }) {
  const { vistas, mas } = etiquetasVisibles(etiquetas);
  return (
    <span className="fila-tags">
      {vistas.map((e, i) => (
        <Pildora key={`${i}-${e}`} color={colorSeguro(colores?.[i] ?? null, "var(--acc)")}>
          {e}
        </Pildora>
      ))}
      {mas > 0 ? (
        <span className="fila-mas">
          +{mas}
          <span className="solo-lectores">: {etiquetas.slice(3).join(", ")}</span>
        </span>
      ) : null}
    </span>
  );
}

/** La necesidad como la enseña la maqueta: un punto de su color y el nombre, sin cápsula. */
function Necesidad({ m }: { m: Movimiento }) {
  const color = COLOR_NECESIDAD[m.necesidad] ?? COLOR_NECESIDAD.sin_clasificacion!;
  return (
    <span className="fila-nec" style={{ ["--dot" as string]: color }}>
      {t.app.necesidades[m.necesidad] ?? m.necesidad}
    </span>
  );
}

/** «Mi parte S/ 15.00»: lo que te queda de un gasto con devoluciones, en el sitio de la necesidad. */
function PildoraMiParte({ m }: { m: Movimiento }) {
  const { importe, aprox } = m.mi_parte!;
  return (
    <span className="fila-mip">
      <ConCifra texto={tMiParte.monto} cifra={`${aprox ? "≈ " : ""}${moneyCompleto(importe, m.divisa)}`} />
    </span>
  );
}

/** La casilla de una fila o de un día. */
function Casilla({ marcada }: { marcada: boolean }) {
  return (
    <span className={`eleg-casilla${marcada ? " on" : ""}`} aria-hidden="true">
      {marcada ? <Check size={14} strokeWidth={3} aria-hidden={true} focusable={false} /> : null}
    </span>
  );
}

export function FilaRegistro({
  m,
  onOpen,
  abierta,
  ancha,
  eleccion,
  conFecha,
  grupo,
  onMenu,
}: {
  m: Movimiento;
  onOpen?: (m: Movimiento) => void;
  abierta?: boolean;
  /** En columnas. */
  ancha?: boolean;
  /** Eligiendo varios: si está marcada, y cómo marcarla o quitarla. */
  eleccion?: { marcada: boolean; alternar: (id: string) => void };
  /** La fecha en la propia fila: entre repetidos de días distintos, la cabecera no la dice. */
  conFecha?: boolean;
  /** El nombre del grupo del que viene, si se sabe. */
  grupo?: string | null;
  /** El menú del registro (YAL-850): clic derecho, o «⋯» al final de la fila. */
  onMenu?: (donde: { x: number; y: number; desde: HTMLElement | null }) => void;
}) {
  const { titulo, debajo } = lineasDeFila(m, grupo);
  // En la cuenta de Grupos el grupo ya se lee como cuenta; en la tuya, va en su cápsula.
  const capsula = grupo && !m.cuenta_de_sistema ? grupo : null;
  const inner = (
    <>
      {eleccion ? <Casilla marcada={eleccion.marcada} /> : null}
      <CirculoRegistro m={m} />
      <span className="fila-t">
        <b>{titulo}</b>
        {conFecha ? <small className="fila-f">{dayLabel(m.fecha)}</small> : null}
        <span>{debajo}</span>
        {m.etiquetas.length > 0 ? <Etiquetas etiquetas={m.etiquetas} colores={m.colores_de_etiquetas} /> : null}
        {capsula ? (
          <span className="fila-tags">
            <span className="fila-grupo">
              <Users size={13} aria-hidden={true} focusable={false} />
              {capsula}
            </span>
          </span>
        ) : null}
      </span>
      {ancha ? (
        <>
          {/* Sin nota, la categoría ya es el título. */}
          <span className={`fila-c${m.devolucion ? " fila-c2" : ""}`}>{m.nota ? categoriaDeFila(m) : m.devolucion ? cuentaDeFila(m, grupo) : null}</span>
          {m.devolucion ? null : <span className="fila-c">{cuentaDeFila(m, grupo)}</span>}
          <span className="fila-x">{m.mi_parte ? null : muestraNecesidad(m) ? <Necesidad m={m} /> : null}</span>
        </>
      ) : null}
      <span className="fila-a">
        <CifraRegistro m={m} />
        {m.mi_parte ? <PildoraMiParte m={m} /> : null}
        {!ancha && !m.mi_parte && muestraNecesidad(m) ? <Pildora color={COLOR_NECESIDAD[m.necesidad] ?? COLOR_NECESIDAD.sin_clasificacion!}>{t.app.necesidades[m.necesidad] ?? m.necesidad}</Pildora> : null}
      </span>
    </>
  );
  const cls = `fila${ancha ? " ancha" : ""}${m.devolucion ? " de-gasto" : m.mi_parte ? " con-mip" : ""}`;
  if (eleccion) {
    return (
      <button type="button" role="checkbox" aria-checked={eleccion.marcada} className={`${cls} fila-btn`} onClick={() => eleccion.alternar(m.id)}>
        {inner}
      </button>
    );
  }
  if (!onOpen) return <div className={cls}>{inner}</div>;
  const fila = (
    <button type="button" className={`${cls} fila-btn`} aria-current={abierta ? "true" : undefined} onClick={() => onOpen(m)}>
      {inner}
    </button>
  );
  if (!onMenu) return fila;
  return (
    <div
      className="fila-con"
      onContextMenu={(e) => {
        e.preventDefault();
        const desde = e.currentTarget.querySelector<HTMLElement>(".fila-btn");
        // Con el teclado (Mayús+F10) no hay punto: sale bajo la fila.
        const r = e.currentTarget.getBoundingClientRect();
        const conPunto = e.clientX > 0 || e.clientY > 0;
        onMenu({ x: conPunto ? e.clientX : r.left + 60, y: conPunto ? e.clientY : r.bottom, desde });
      }}
    >
      {fila}
      <button
        type="button"
        className="fila-menu"
        aria-haspopup="menu"
        aria-label={ta.opciones(tituloDe(m))}
        onClick={(e) => {
          const r = e.currentTarget.getBoundingClientRect();
          onMenu({ x: r.right - 230, y: r.bottom + 4, desde: e.currentTarget });
        }}
      >
        <Ellipsis size={20} aria-hidden={true} focusable={false} />
      </button>
    </div>
  );
}

export function DiaRegistros({ dia, hoy, gastado, divisa, eleccion }: { dia: string | null; hoy?: string; gastado: number | null; divisa: string | null; eleccion?: { marcado: boolean; alternar: () => void } }) {
  return (
    <div className="dia">
      <span>{diaDeLista(dia, hoy)}</span>
      {eleccion ? (
        <button type="button" className="eleg-dia" onClick={eleccion.alternar}>
          {eleccion.marcado ? tv.diaFuera : tv.dia}
        </button>
      ) : null}
      {gastado !== null && divisa ? <Monto importe={-gastado} divisa={divisa} className="amt" /> : null}
    </div>
  );
}

/** El mes de una cuota, «enero de 2027». */
function mesLargo(dia: string): string {
  const [y, m] = dia.split("-").map(Number) as [number, number];
  return new Intl.DateTimeFormat(locale(), { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(Date.UTC(y, m - 1, 1)));
}

/** La fila «Cuotas» de la app: «12 cuotas · Cuota 3 de 12», «· Empieza en enero de 2027» o «· Pagada». */
export function textoCuotas(c: NonNullable<Extra["cuotas"]>): string {
  const e = c.estado;
  const detalle = e.tipo === "en_curso" ? td.cuotaDe(e.numero, c.cuotas) : e.tipo === "por_empezar" ? td.empieza(mesLargo(e.fecha)) : td.pagada;
  return `${td.nCuotas(c.cuotas)} · ${detalle}`;
}

type Fila = { k: string; v: ReactNode; id?: string };

/**
 * Las filas del detalle, en el orden de la app (`TransactionDetailSheet.detailsCard`): tipo; origen y destino de una
 * transferencia o la cuenta y sus cuotas; categoría; necesidad; etiquetas; tipo de cambio; «Pagaste · Tu parte · Te
 * deben» o «Monto total»; pago planificado; grupo. Delante, la fecha con su hora; detrás, las metas y la nota.
 */
export function filasDelDetalle(m: Movimiento, extra: Extra | null, grupo?: ReactNode, aCuotas?: ReactNode): Fila[] {
  const rows: Fila[] = [];
  const fecha = dayLabel(m.fecha);
  rows.push({ k: t.app.fecha, v: extra?.hora ? `${fecha} · ${extra.hora.slice(0, 5)}` : fecha, id: "fecha" });
  rows.push({ k: t.app.tipo, v: m.devolucion ? tMiParte.tipo : (t.app.tipos[m.tipo] ?? m.tipo), id: "tipo" });
  const tr = extra?.transferencia;
  if (tr) {
    if (tr.origen) rows.push({ k: td.origen, v: tr.origen, id: "origen" });
    if (tr.destino) rows.push({ k: td.destino, v: tr.destino, id: "destino" });
    if (!tr.origen && !tr.destino) rows.push({ k: t.app.cuenta, v: m.cuenta ?? t.app.sinCuenta });
  } else {
    rows.push({ k: t.app.cuenta, v: m.cuenta ?? t.app.sinCuenta, id: "cuenta" });
    if (extra?.cuotas) rows.push({ k: td.cuotas, v: textoCuotas(extra.cuotas), id: "cuotas" });
    else if (aCuotas) rows.push({ k: td.cuotas, v: aCuotas, id: "cuotas" });
  }
  if (m.devolucion) {
    rows.push({ k: t.app.categoria, v: tDevolucion.nombre, id: "categoria" });
  } else if (!tr && (m.subcategoria || m.categoria)) {
    rows.push({ k: t.app.categoria, v: m.subcategoria && m.categoria ? `${m.subcategoria} · ${m.categoria}` : (m.subcategoria ?? m.categoria ?? ""), id: "categoria" });
  } else if (!tr) {
    rows.push({ k: t.app.categoria, v: t.app.sinCategoria, id: "categoria" });
  }
  if (muestraNecesidad(m)) rows.push({ k: tr0.necesidad, v: t.app.necesidades[m.necesidad] ?? m.necesidad, id: "necesidad" });
  if (m.etiquetas.length) rows.push({ k: t.app.etiquetas, v: <Etiquetas etiquetas={m.etiquetas} colores={m.colores_de_etiquetas} />, id: "etiquetas" });
  const c = extra?.conversion;
  if (c) {
    rows.push({
      k: td.tipoDeCambio,
      id: "conversion",
      v:
        "sin_tasa" in c ? (
          <small className="det-sub">{td.sinTasaDelDia}</small>
        ) : (
          <span className="det-doble">
            <b>≈ {moneyCompleto(c.importe, c.divisa)}</b>
            {c.tasa > 0 ? <small className="det-sub">{td.tc(formatoTasa(c.tasa, localeNumeros()))}</small> : null}
          </span>
        ),
    });
  }
  const r = extra?.reparto;
  if (r) {
    if (r.pagaste !== null) rows.push({ k: td.pagaste, v: moneyCompleto(r.pagaste, m.divisa), id: "pagaste" });
    rows.push({ k: td.tuParte, v: moneyCompleto(r.tu_parte, m.divisa), id: "tu-parte" });
    if (r.te_deben !== null) rows.push({ k: td.teDeben, v: moneyCompleto(r.te_deben, m.divisa), id: "te-deben" });
  } else if (extra?.monto_total != null) {
    rows.push({ k: td.montoTotal, v: moneyCompleto(extra.monto_total, m.divisa), id: "monto-total" });
  }
  if (extra?.pago_planificado) rows.push({ k: td.pagosPlanificados, v: extra.pago_planificado, id: "pago" });
  if (grupo) rows.push({ k: tv.grupo, v: grupo, id: "grupo" });
  if (extra?.metas.length) rows.push({ k: td.metas, v: extra.metas.join(", "), id: "metas" });
  if (m.nota) rows.push({ k: t.app.nota, v: m.nota, id: "nota" });
  return rows;
}

/**
 * El detalle de un registro: el círculo grande, el título, la cifra y sus datos. `extra` llega aparte
 * (`/api/registros?id=…&detalle=1`): mientras tanto se ven los datos de la fila, y si no llega, se quedan esos.
 */
export function DetalleRegistro({ m, acciones, extra = null, union, pie, grupo, aCuotas }: { m: Movimiento; /** La tarjeta de un gasto con devoluciones o de una devolución. */ union?: ReactNode; acciones?: ReactNode; extra?: Extra | null; pie?: ReactNode; /** El grupo del que viene, con su enlace. */ grupo?: ReactNode; /** «Pasar a cuotas», si se puede. */ aCuotas?: ReactNode }) {
  const rows = filasDelDetalle(m, extra, grupo, aCuotas);
  return (
    <>
      <div className="det-h">
        <h2>{t.app.detalle}</h2>
        {acciones}
      </div>
      <div className="det-top">
        <CirculoRegistro m={m} grande />
        <b>{tituloDe(m)}</b>
        <MontoCompleto importe={m.importe} divisa={m.divisa} className={`amt det-amt${tonoDeFila(m) === " in" ? " in" : ""}`} />
      </div>
      {union}
      <div className="det-list det-reg">
        {rows.map((r, i) => (
          <div className="det-row" key={r.id ?? i} data-fila={r.id}>
            <span>{r.k}</span>
            <span>{r.v}</span>
          </div>
        ))}
      </div>
      {m.gasto_de_grupo && !grupo ? <p className="note-y">{t.app.gastoDeGrupo}</p> : null}
      {/* `pie`: Editar y Eliminar (Registros, escritura directa parte 2). Sin él, el detalle solo se mira (la búsqueda ⌘K). */}
      {pie ?? <p className="note-y">{t.app.registrosNota}</p>}
    </>
  );
}
