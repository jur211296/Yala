/**
 * Cuotas, el tercer chip de Planificación: «Compras · pagas» y «Ventas · te pagan» (lote 5 de la auditoría del
 * 16-dic-2026). Las cifras las calcula el servidor (`worker/lecturas/cuotas.ts`) con las reglas del iPhone.
 *
 * En Compras, las de cada tarjeta, los préstamos del banco y lo terminado. En la app los préstamos son una fila de
 * Planificados; aquí van con lo demás que se paga en cuotas.
 *
 * Todo llega de una vez, con sus calendarios, así que abrir una no pide nada. El detalle va a la derecha en una ventana
 * ancha y en una hoja en el resto, como en Registros. La dirección dice cuál es (`/cuotas/<id>`) y de qué lado se mira.
 *
 * El nombre de quien te compró sale de Grupos, que es quien lo sabe leer. Si no llega, la venta sale sin él.
 */
import { useEffect, useId, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { Circle, CircleCheck, CircleDot, FastForward, Minus, Pencil, Plus, X } from "lucide-react";
import { locale, texts } from "../i18n";
import { avisosAlPie } from "../i18n/areas/comun";
import { tCuotas as tq, tCuotasAdelanto as ta, tCuotasEdicion as te } from "../i18n/areas/cuotas";
import { tNavegacion } from "../i18n/areas/navegacion";
import {
  baseGuardada,
  GRACIA_MAX,
  plan,
  primeraCuota,
  ventana,
  type Compra,
  type Compras,
  type CuotaDePrestamo,
  type DiasTarjeta,
  type Prestamo,
} from "../../worker/lecturas/cuotasCalculo";
import type { TarjetaDeCuotas } from "../../worker/lecturas/cuotas";
import type { CuotaDeVenta, Venta, Ventas } from "../../worker/lecturas/ventasCuotas";
import { adelantarCuotas, datosDeCuotas, getJson, guardarCuotas, quitarCuotas, type BorradorCuotas } from "./api";
import { CifraPrincipal } from "./Cifra";
import { money, moneyParts, named } from "./format";
import { Campo, Campos, Interruptor, textoDeFallo, useOpciones } from "./formulario";
import { Hoja } from "./Hoja";
import { Monto } from "./Monto";
import { escribirDireccion, nav, type Direccion } from "./navegacion";
import { Desactualizado, NoCargo, ultimoPedido } from "./Shell";
import "./cuotas.css";

const t = texts();

/** Lo que contesta `/api/cuotas`. Una parte en `null` no se pudo leer. */
interface Data {
  hoy: string;
  compras: Compras | null;
  prestamos: Prestamo[] | null;
  ventas: Ventas | null;
  /** Las tarjetas de crédito, para crear y editar compras. `null`: no se pudieron leer. */
  tarjetas?: TarjetaDeCuotas[] | null;
  avisos: string[];
  incompleto: boolean;
}

type Lado = "compras" | "ventas";
type Elegido = { tipo: "compra"; de: Compra } | { tipo: "prestamo"; de: Prestamo } | { tipo: "venta"; de: Venta };
/** Los nombres por grupo. `null`: aún no llegan, o no llegaron. */
type Personas = ReadonlyMap<string, string> | null;

// ─── Días y tasas ──────────────────────────────────────────────────────────────────────────────────────────────

const conFormato = (o: Intl.DateTimeFormatOptions) => {
  const f = new Intl.DateTimeFormat(locale(), o);
  return (d: string) => f.format(new Date(Number(d.slice(0, 4)), Number(d.slice(5, 7)) - 1, Number(d.slice(8, 10))));
};
/** «oct 2027», «15 mar 2027», «15 mar» y «octubre». */
const mes = conFormato({ month: "short", year: "numeric" });
const dia = conFormato({ day: "numeric", month: "short", year: "numeric" });
const diaCorto = conFormato({ day: "numeric", month: "short" });
const mesSuelto = conFormato({ month: "long" });
/** El español de Perú escribe el mes suelto con mayúscula; aquí va en medio de una frase. */
const nombreDelMes = (d: string) => (locale().startsWith("es") ? mesSuelto(d).toLocaleLowerCase(locale()) : mesSuelto(d));
const tasa = (v: number) => new Intl.NumberFormat(locale(), { style: "percent", maximumFractionDigits: 2 }).format(v);

/** «150.00 de 300.00»: lo cobrado de una cuota, sin la divisa, que ya está al lado. */
function sinDivisa(v: number, divisa: string): string {
  const p = moneyParts(v, divisa);
  return p ? p.entero + p.decimales : "—";
}

const mayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

// ─── Las piezas de la lista ────────────────────────────────────────────────────────────────────────────────────

/** Una compra, un préstamo o una venta: nombre, por dónde va, la cifra y la barra de lo avanzado. */
function FilaCuota({ titulo, detalle, cifra, pie, avance, entra, apagada, abierta, onOpen }: {
  titulo: string;
  detalle: ReactNode;
  cifra: ReactNode;
  pie?: ReactNode;
  /** De 0 a 1. */
  avance: number;
  /** Lo que se cobra va del color de los ingresos. */
  entra?: boolean;
  apagada?: boolean;
  abierta: boolean;
  onOpen: () => void;
}) {
  return (
    <button className="fila fila-btn cuo-fila" type="button" onClick={onOpen} aria-current={abierta ? "true" : undefined}>
      <span className="cuo-a">
        <span className="fila-t">
          <b>{titulo}</b>
          <span className="cuo-d">{detalle}</span>
        </span>
        <span className="fila-a">
          {cifra}
          {pie ? <span className="cuo-pie">{pie}</span> : null}
        </span>
      </span>
      <Barra avance={avance} entra={entra} apagada={apagada} />
    </button>
  );
}

function Barra({ avance, entra, apagada }: { avance: number; entra?: boolean; apagada?: boolean }) {
  const color = apagada ? "var(--ink2)" : entra ? "var(--in)" : "var(--fill)";
  return (
    <span className="bar cuo-bar" aria-hidden="true">
      <i style={{ width: `${Math.round(avance * 1000) / 10}%`, background: color }} />
    </span>
  );
}

function FilaCompra({ c, abierta, onOpen }: { c: Compra; abierta: boolean; onOpen: () => void }) {
  const e = c.estado;
  const comun = { titulo: c.titulo ?? tq.compra, abierta, onOpen };
  if (e.tipo === "terminada") {
    return <FilaCuota {...comun} detalle={tq.cuotaDe(c.cuotas, c.cuotas)} cifra={<span className="cuo-fin">{tq.pagada}</span>} avance={1} apagada />;
  }
  if (e.tipo === "por_empezar") {
    return <FilaCuota {...comun} detalle={tq.empieza(mes(e.fecha))} cifra={<b className="amt">{tq.alMes(money(c.calendario[0]?.cuota, c.divisa))}</b>} pie={tq.termina(mes(c.termina))} avance={0} />;
  }
  return (
    <FilaCuota
      {...comun}
      detalle={<span className="amt-s">{tq.cuotaDeMonto(e.numero, c.cuotas, money(e.cuota, c.divisa))}</span>}
      cifra={<Monto importe={e.quedan} divisa={c.divisa} className="amt" />}
      pie={tq.quedaTermina(mes(c.termina))}
      avance={e.numero / c.cuotas}
    />
  );
}

function FilaPrestamo({ p, abierta, onOpen }: { p: Prestamo; abierta: boolean; onOpen: () => void }) {
  const comun = { titulo: named(p.nombre), abierta, onOpen, avance: p.estado === "terminado" ? 1 : p.pagadas / p.cuotas };
  if (p.estado === "terminado" || !p.proxima) {
    return <FilaCuota {...comun} detalle={tq.pagadasDe(p.pagadas, p.cuotas)} cifra={<span className="cuo-fin">{tq.terminado}</span>} apagada />;
  }
  return (
    <FilaCuota
      {...comun}
      detalle={<span className="amt-s">{tq.cuotaDeMonto(p.proxima.numero, p.cuotas, money(p.cuota, p.divisa))}</span>}
      cifra={<b className="amt">{tq.debesMonto(money(p.debes, p.divisa))}</b>}
      pie={p.estado === "pausado" ? tq.pausado : tq.terminas(mes(p.termina))}
      apagada={p.estado === "pausado"}
    />
  );
}

/** «iPhone 13 · Diego», con su chip de por dónde va. */
function FilaVenta({ v, persona, abierta, onOpen }: { v: Venta; persona: string | null; abierta: boolean; onOpen: () => void }) {
  const a = v.actual;
  const atrasada = a?.estado === "atrasada";
  return (
    <FilaCuota
      titulo={[named(v.titulo), persona].filter(Boolean).join(" · ")}
      detalle={
        <>
          <span className={`cuo-chip${atrasada ? " tarde" : a ? " va" : ""}`}>{!a ? tq.cobrada : atrasada ? tq.atrasada(a.dias) : tq.kDeN(a.numero, v.cuotas)}</span>{" "}
          <span className="amt-s">{!a ? money(v.total, v.divisa) : atrasada ? tq.cuotaDeN(a.numero, v.cuotas) : tq.faltan(diaCorto(a.fecha), money(v.faltan, v.divisa))}</span>
        </>
      }
      cifra={v.este_mes > 0 ? <Monto importe={v.este_mes} divisa={v.divisa} signo className="amt in" /> : null}
      pie={v.este_mes > 0 ? tq.enEsteMes : null}
      avance={v.total > 0 ? Math.min(1, v.cobrado / v.total) : 0}
      entra
      abierta={abierta}
      onOpen={onOpen}
    />
  );
}

/** Varias cifras, una por divisa, con lo que se diga de cada una. */
function Cifras({ rotulo, lineas, debajo, entra }: { rotulo: string; lineas: { divisa: string; importe: number; nota?: string }[]; debajo?: ReactNode; entra?: boolean }) {
  return (
    <CifraPrincipal rotulo={rotulo} debajo={debajo}>
      {lineas.map((l) => (
        <span className="cuo-cifra" key={l.divisa}>
          <Monto importe={l.importe} divisa={l.divisa} tam="hero" className={entra ? "amt in" : undefined} />
          {l.nota ? <small className="amt-s">{l.nota}</small> : null}
        </span>
      ))}
    </CifraPrincipal>
  );
}

function Vacio({ titulo, texto }: { titulo: string; texto: string }) {
  return (
    <section className="cd">
      <h2>{titulo}</h2>
      <p className="empty">{texto}</p>
    </section>
  );
}

interface Abrir {
  abierta: string | null;
  abrir: (id: string) => void;
}

function ListaCompras({ compras, prestamos, reintentar, abierta, abrir, onNueva, sinTarjetas }: { compras: Compras | null; prestamos: Prestamo[] | null; reintentar: () => void; onNueva: (() => void) | null; sinTarjetas: boolean } & Abrir) {
  const de = (id: string) => ({ abierta: abierta === id, onOpen: () => abrir(id) });
  return (
    <>
      {onNueva || sinTarjetas ? (
        <div className="cuo-nueva">
          <button className="btn-p" type="button" onClick={onNueva ?? undefined} disabled={!onNueva} aria-describedby={sinTarjetas ? "cuo-sin-tarjetas" : undefined}>
            <Plus aria-hidden={true} focusable={false} />
            {te.nueva}
          </button>
          {sinTarjetas ? (
            <p className="fade small" id="cuo-sin-tarjetas">
              {te.sinTarjetas}
            </p>
          ) : null}
        </div>
      ) : null}
      {!compras ? <NoCargo onRetry={reintentar} /> : null}
      {compras && compras.grupos.length === 0 && compras.terminadas.length === 0 ? <Vacio titulo={tq.sinComprasTitulo} texto={te.sinComprasWeb} /> : null}
      {compras && compras.grupos.length > 0 ? (
        <Cifras rotulo={tq.esteMesPagas} lineas={compras.este_mes} debajo={<p className="fade small">{tq.cuantas(compras.cuantas)}</p>} />
      ) : null}
      {compras?.grupos.map((g) => (
        <section key={g.id} aria-label={named(g.tarjeta)}>
          <h2 className="cuo-h">
            <span>{named(g.tarjeta)}</span>
            <Monto importe={g.este_mes} divisa={g.divisa} className="amt" />
          </h2>
          <div className="filas">
            {g.compras.map((c) => (
              <FilaCompra key={c.id} c={c} {...de(c.id)} />
            ))}
          </div>
          <p className="fade small amt-s">{tq.porVenir(money(g.por_venir, g.divisa))}</p>
        </section>
      ))}
      {!prestamos ? compras ? <NoCargo onRetry={reintentar} /> : null : null}
      {prestamos && prestamos.length > 0 ? (
        <section aria-label={tq.prestamos}>
          <h2 className="cuo-h">{tq.prestamos}</h2>
          <div className="filas">
            {prestamos.map((p) => (
              <FilaPrestamo key={p.id} p={p} {...de(p.id)} />
            ))}
          </div>
        </section>
      ) : null}
      {compras && compras.terminadas.length > 0 ? (
        <section aria-label={tq.terminadas}>
          <h2 className="cuo-h">{tq.terminadas}</h2>
          <div className="filas">
            {compras.terminadas.map((c) => (
              <FilaCompra key={c.id} c={c} {...de(c.id)} />
            ))}
          </div>
        </section>
      ) : null}
    </>
  );
}

function ListaVentas({ ventas, hoy, personas, reintentar, abierta, abrir }: { ventas: Ventas | null; hoy: string; personas: Personas; reintentar: () => void } & Abrir) {
  if (!ventas) return <NoCargo onRetry={reintentar} />;
  const { por_cobrar, cobradas, resumen } = ventas;
  if (por_cobrar.length + cobradas.length === 0) return <Vacio titulo={tq.sinVentasTitulo} texto={tq.sinVentas} />;
  return (
    <>
      {resumen.length > 0 ? (
        <Cifras
          rotulo={tq.tePagan(nombreDelMes(hoy))}
          entra
          lineas={resumen.map((r) => ({
            divisa: r.divisa,
            importe: r.este_mes,
            nota: [r.atrasado > 0 ? tq.atrasados(money(r.atrasado, r.divisa)) : null, tq.faltaCobrar(money(r.falta, r.divisa))].filter(Boolean).join(" · "),
          }))}
        />
      ) : null}
      {([[tq.porCobrar, por_cobrar], [tq.cobradas, cobradas]] as const).map(([titulo, lista]) =>
        lista.length > 0 ? (
          <section key={titulo} aria-label={titulo}>
            <h2 className="cuo-h">{titulo}</h2>
            <div className="filas">
              {lista.map((v) => (
                <FilaVenta key={v.id} v={v} persona={(v.persona && personas?.get(v.persona)) || null} abierta={abierta === v.id} onOpen={() => abrir(v.id)} />
              ))}
            </div>
          </section>
        ) : null,
      )}
    </>
  );
}

// ─── El detalle ────────────────────────────────────────────────────────────────────────────────────────────────

function Datos({ filas }: { filas: (readonly [rotulo: string, valor: ReactNode, dinero?: boolean] | null)[] }) {
  return (
    <div className="det-list">
      {filas.map((f) =>
        f ? (
          <div className="det-row" key={f[0]}>
            <span>{f[0]}</span>
            <span className={f[2] ? "amt-s" : undefined}>{f[1]}</span>
          </div>
        ) : null,
      )}
    </div>
  );
}

function Calendario({ titulo, children, foco }: { titulo: string; children: ReactNode; foco?: React.Ref<HTMLOListElement> }) {
  return (
    <>
      <h3 className="cuo-h3">{titulo}</h3>
      <ol className="det-list cuo-cal" aria-label={titulo} ref={foco} tabIndex={foco ? -1 : undefined}>
        {children}
      </ol>
    </>
  );
}

function FilaCalendario({ titulo, detalle, importe, divisa, estado, toca, icono, adelantada }: {
  titulo: string;
  detalle: ReactNode;
  importe: number;
  divisa: string;
  /** Debajo del importe. */
  estado?: ReactNode;
  toca: boolean;
  icono?: ReactNode;
  /** Una cuota adelantada: ya no se paga en su mes. */
  adelantada?: boolean;
}) {
  return (
    <li className={toca ? "toca" : adelantada ? "cuo-adelantada" : undefined}>
      {icono}
      <span className="cuo-c">
        <b>{titulo}</b>
        <span>{detalle}</span>
      </span>
      <span className="cuo-m">
        <span className="amt">{money(importe, divisa)}</span>
        {estado}
      </span>
    </li>
  );
}

const ESTADO_COMPRA = { pagada: tq.cuotaPagada, este_mes: tq.esteMes, por_venir: tq.cuotaPorVenir, adelantada: ta.adelantada } as const;

/** Editar y quitar las cuotas de una compra, debajo de su detalle. Una parte del saldo inicial se cambia en el iPhone. */
function AccionesCompra({ c, acciones }: { c: Compra; acciones: AccionesDeCompra | null }) {
  if (!acciones) return null;
  if (!c.editable) return <p className="fade small">{te.parte}</p>;
  return (
    <div className="cuo-acc">
      {/* Como el iPhone: solo si queda alguna por adelantar. */}
      {c.adelanto.length > 0 ? (
        <button className="btn-s cuo-adelantar" type="button" onClick={() => acciones.adelantar(c)}>
          <FastForward aria-hidden={true} focusable={false} />
          {ta.boton}
        </button>
      ) : null}
      <button className="btn-s" type="button" onClick={() => acciones.editar(c)}>
        <Pencil aria-hidden={true} focusable={false} />
        {te.tituloEditar}
      </button>
      <button className="btn-s cuo-quitar" type="button" onClick={() => acciones.quitar(c)}>
        {te.quitar}
      </button>
    </div>
  );
}

export function DetalleCompra({ c, acciones }: { c: Compra; acciones: AccionesDeCompra | null }) {
  return (
    <>
      <div className="det-top">
        <b>{c.titulo ?? tq.compra}</b>
        <Monto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
        <span className="fade">{[named(c.tarjeta), dia(c.fecha), c.tea > 0 ? tq.tea(tasa(c.tea)) : tq.sinIntereses].join(" · ")}</span>
      </div>
      <Datos
        filas={[
          [tq.cuota, money(c.cuota, c.divisa), true],
          c.interes > 0 ? [tq.interesTotal, money(c.interes, c.divisa), true] : null,
          [tq.pagasEnTotal, money(c.total, c.divisa), true],
          c.adelantadas > 0 ? [ta.yaAdelantaste, money(c.monto_adelantado, c.divisa), true] : null,
        ]}
      />
      <Calendario titulo={tq.calendario}>
        {c.calendario.map((f) => (
          <FilaCalendario
            key={f.numero}
            titulo={tq.cuotaDe(f.numero, c.cuotas)}
            detalle={`${dia(f.fecha)} · ${ESTADO_COMPRA[f.estado]}`}
            importe={f.cuota}
            divisa={c.divisa}
            toca={f.estado === "este_mes"}
            adelantada={f.estado === "adelantada"}
          />
        ))}
      </Calendario>
      {c.tea > 0 ? <p className="fade small">{tq.notaInteres}</p> : null}
      <AccionesCompra c={c} acciones={acciones} />
    </>
  );
}

function FilaPrestamoCal({ f, p, completa }: { f: CuotaDePrestamo; p: Prestamo; completa: boolean }) {
  const estado = f.numero <= p.pagadas ? "pagada" : f.numero === p.pagadas + 1 ? "proxima" : "pendiente";
  const Icono = { pagada: CircleCheck, proxima: CircleDot, pendiente: Circle }[estado];
  return (
    <FilaCalendario
      titulo={tq.cuotaFecha(f.numero, dia(f.fecha))}
      detalle={
        <>
          {estado === "pendiente" ? null : <span className={completa ? "solo-lectores" : undefined}>{estado === "pagada" ? tq.cuotaPagada : tq.cuotaProxima}</span>}
          {completa ? (
            <span className="amt-s">
              {tq.capital} {money(f.capital, p.divisa)} · {tq.interes} {money(f.interes, p.divisa)}
            </span>
          ) : null}
        </>
      }
      importe={f.pago}
      divisa={p.divisa}
      toca={estado === "proxima"}
      icono={<Icono className={`cuo-i ${estado}`} aria-hidden={true} focusable={false} />}
    />
  );
}

function DetallePrestamo({ p }: { p: Prestamo }) {
  const [todas, setTodas] = useState(false);
  const cal = useRef<HTMLOListElement>(null);
  // El botón desaparece al pulsarlo: el foco pasa a lo que abrió.
  useEffect(() => {
    if (todas) cal.current?.focus({ preventScroll: true });
  }, [todas]);
  const fin = p.estado === "terminado";
  const [desde, hasta] = todas ? [0, p.cuotas] : ventana(p.cuotas, p.pagadas);
  return (
    <>
      <div className="det-top">
        <b>{named(p.nombre)}</b>
        {fin ? (
          <>
            <span className="cuo-fin">{tq.prestamoTerminado}</span>
            <span className="fade">{tq.loTerminaste(mes(p.terminado ?? p.termina))}</span>
          </>
        ) : (
          <>
            <span className="fade">{tq.debes}</span>
            <Monto importe={p.debes} divisa={p.divisa} className="amt det-amt" />
            <Barra avance={p.pagadas / p.cuotas} apagada={p.estado === "pausado"} />
            <span className="fade">
              {[p.estado === "pausado" ? tq.pausado : null, tq.pagadasDe(p.pagadas, p.cuotas), tq.terminas(mes(p.termina))].filter(Boolean).join(" · ")}
            </span>
          </>
        )}
      </div>
      {p.proxima ? (
        <div className="det-list cuo-prox">
          <span>{tq.proxima(p.proxima.numero, p.cuotas)}</span>
          <Monto importe={p.cuota} divisa={p.divisa} className="amt" />
          <span>{p.cuenta ? tq.desde(dia(p.proxima.fecha), p.cuenta) : dia(p.proxima.fecha)}</span>
        </div>
      ) : null}
      <Datos
        filas={
          fin
            ? [[tq.monto, money(p.monto, p.divisa), true], [tq.cuotas, String(p.cuotas)], [tq.teaRotulo, tasa(p.tea)]]
            : [[tq.pagado, money(p.pagado, p.divisa), true], [tq.interesFalta, money(p.interes_que_falta, p.divisa), true], [tq.teaRotulo, tasa(p.tea)]]
        }
      />
      {!fin && p.otros_cargos !== 0 ? (
        <p className="fade small">
          <span className="amt-s">{tq.otrosCargos(money(p.otros_cargos, p.divisa))}</span>
          {p.tcea !== null ? ` · ${tq.tcea(tasa(p.tcea))}` : ""}
        </p>
      ) : null}
      <Calendario titulo={tq.calendario} foco={cal}>
        {p.calendario.slice(desde, hasta).map((f) => (
          <FilaPrestamoCal key={f.numero} f={f} p={p} completa={todas} />
        ))}
      </Calendario>
      {!todas && hasta - desde < p.cuotas ? (
        <button className="btn-s cuo-todas" type="button" onClick={() => setTodas(true)}>
          {tq.verTodas(p.cuotas)}
        </button>
      ) : null}
    </>
  );
}

function EstadoDeVenta({ c, divisa }: { c: CuotaDeVenta; divisa: string }) {
  if (c.estado === "cobrada") return <small className="cuo-si">{tq.cuotaCobrada}</small>;
  const parte = c.cobrado > 0 ? <span className="amt-s">{tq.parcial(sinDivisa(c.cobrado, divisa), sinDivisa(c.monto, divisa))}</span> : null;
  return <small className={c.estado === "atrasada" ? "cuo-no" : undefined}>{parte ?? (c.estado === "atrasada" ? tq.cuotaAtrasada : tq.cuotaPorCobrar)}</small>;
}

function DetalleVenta({ v, personas }: { v: Venta; personas: Personas }) {
  const a = v.actual;
  const ingreso = v.modo === "ingreso";
  return (
    <>
      <div className="det-top">
        <b>{named(v.titulo)}</b>
        <span className="fade">{a ? tq.teFalta : tq.cobrasteTodo}</span>
        <Monto importe={a ? v.faltan : v.total} divisa={v.divisa} className="amt det-amt" />
        <Barra avance={v.total > 0 ? Math.min(1, v.cobrado / v.total) : 0} entra />
        {a ? <span className="amt-s">{tq.proximaCuota(a.numero, v.cuotas, money(a.falta, v.divisa), diaCorto(a.fecha))}</span> : null}
        <span className="fade amt-s">{tq.cobraste(money(v.cobrado, v.divisa), money(v.total, v.divisa), mes(v.termina))}</span>
      </div>
      <Datos
        filas={[
          // Con persona pero sin su nombre (aún no llega o no llegó), no se dice que no la tiene.
          [tq.comprador, v.persona ? (personas ? (personas.get(v.persona) ?? tq.sinPersona) : "—") : tq.sinPersona],
          v.vendida ? [tq.vendida, diaCorto(v.vendida)] : null,
          [tq.seCobraEn, v.cuenta ?? "—"],
          [tq.cuentaComo, ingreso ? tq.ingreso : tq.devolucion],
        ]}
      />
      <p className="fade small">{ingreso ? tq.notaIngreso : tq.notaDevolucion}</p>
      <Calendario titulo={tq.calendario}>
        {v.calendario.map((c) => (
          <FilaCalendario
            key={c.numero}
            titulo={mayuscula(tq.cuotaDeN(c.numero, v.cuotas))}
            detalle={dia(c.fecha)}
            importe={c.monto}
            divisa={v.divisa}
            estado={<EstadoDeVenta c={c} divisa={v.divisa} />}
            toca={c.numero === a?.numero}
          />
        ))}
      </Calendario>
    </>
  );
}

const tituloDe = (e: Elegido | null) => (!e ? tq.chip : e.tipo === "compra" ? tq.compra : e.tipo === "prestamo" ? tq.prestamo : tq.venta);

/** El detalle de lo que sea. Sin nada que enseñar (un enlace a algo que ya no está), lo dice. */
function Ficha({ e, personas, acciones, deCompra }: { e: Elegido | null; personas: Personas; acciones?: ReactNode; deCompra: AccionesDeCompra | null }) {
  return (
    <>
      <div className="det-h">
        <h2>{tituloDe(e)}</h2>
        {acciones}
      </div>
      {!e ? (
        <p className="empty" role="status">
          {tNavegacion.registroNoEsta}
        </p>
      ) : e.tipo === "compra" ? (
        <DetalleCompra c={e.de} acciones={deCompra} />
      ) : e.tipo === "prestamo" ? (
        <DetallePrestamo key={e.de.id} p={e.de} />
      ) : (
        <DetalleVenta v={e.de} personas={personas} />
      )}
    </>
  );
}

// ─── Crear, editar y quitar las cuotas (paridad 6/9) ────────────────────────────────────────────────────────────

export interface AccionesDeCompra {
  editar: (c: Compra) => void;
  quitar: (c: Compra) => void;
  adelantar: (c: Compra) => void;
}

type HojaAbierta = { tipo: "nueva" } | { tipo: "editar"; c: Compra } | { tipo: "quitar"; c: Compra } | { tipo: "adelantar"; c: Compra };

const SIN_DIAS: DiasTarjeta = { corte: null, pago: null };
const diasDe = (t: TarjetaDeCuotas | undefined): DiasTarjeta => (t ? { corte: t.corte, pago: t.pago } : SIN_DIAS);
/** La TEA guardada (fracción) como se escribe en el campo (%), sin ceros de más. */
const teaComoTexto = (tea: number) => (tea > 0 ? String(Math.round(tea * 1e6) / 1e4) : "");
const montoDe = (texto: string) => {
  const limpio = texto.trim().replace(/\s/g, "").replace(",", ".");
  return /^\d+(\.\d{0,2})?$/.test(limpio) ? Number(limpio) : 0;
};
const teaDe = (b: BorradorCuotas) => {
  if (!b.conIntereses) return 0;
  const pct = Number(b.tea.trim().replace(/\s|%/g, "").replace(",", "."));
  return Number.isFinite(pct) && pct > 0 ? pct / 100 : 0;
};

/**
 * La hoja de una compra en cuotas, como el formulario de la app (`CompraEnCuotasEditorView`): al crear, la compra
 * (descripción, monto, tarjeta, fecha y categoría) y sus cuotas; al editar, solo las cuotas, la TEA y la primera cuota.
 * La primera cuota se elige entre los pagos de la tarjeta que tocan con 0 a 3 meses de gracia, con su fecha; y abajo, lo
 * que se paga cada mes y en total.
 */
function HojaFormCuotas({ modo, tarjetas, hoy, onCerrar, onGuardado }: {
  modo: { tipo: "nueva" } | { tipo: "editar"; c: Compra };
  tarjetas: TarjetaDeCuotas[];
  hoy: string;
  onCerrar: () => void;
  onGuardado: (id: string, mensaje: string) => void;
}) {
  const uid = useId();
  const c = modo.tipo === "editar" ? modo.c : null;
  const visibles = tarjetas.filter((x) => !x.oculta);
  const tarjetaDe = (id: string) => tarjetas.find((x) => x.id === id);
  // Al editar, la base y la gracia de lo guardado: con la misma gracia la primera cuota no se mueve.
  const guardada = c ? baseGuardada(c.primer_pago, c.fecha, hoy, diasDe(tarjetaDe(c.tarjeta_id))) : null;
  const [b, setB] = useState<BorradorCuotas>(() => ({
    nota: "",
    monto: "",
    tarjeta: visibles[0]?.id ?? "",
    fecha: hoy,
    subcategoria: "",
    cuotas: c?.cuotas ?? 6,
    conIntereses: (c?.tea ?? 0) > 0,
    tea: teaComoTexto(c?.tea ?? 0),
    gracia: guardada?.gracia ?? 0,
  }));
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const inicial = useRef<HTMLInputElement | null>(null);
  const opciones = useOpciones();
  const poner = <K extends keyof BorradorCuotas>(k: K, v: BorradorCuotas[K]) => setB((x) => ({ ...x, [k]: v }));

  const tarjeta = tarjetaDe(c ? c.tarjeta_id : b.tarjeta);
  const dias = diasDe(tarjeta);
  const divisa = c?.divisa ?? tarjeta?.divisa ?? "";
  const maxGracia = Math.max(GRACIA_MAX, guardada?.gracia ?? 0);
  const fechaDeGracia = (g: number) =>
    c && guardada ? (g === guardada.gracia ? c.primer_pago : primeraCuota(c.fecha, dias, g, { hoy, base: guardada.base })) : primeraCuota(b.fecha || hoy, dias, g);
  const monto = c ? c.monto : montoDe(b.monto);
  const p = monto > 0 ? plan(monto, teaDe(b), b.cuotas) : null;
  const grupos = (opciones && opciones !== "error" ? opciones.categorias : []).filter((x) => !x.es_ingreso && !x.oculta);

  const enviar = async () => {
    if (ocupado) return;
    const datos = datosDeCuotas(b, !c, hoy);
    if (typeof datos === "string") {
      setError({ faltan: te.faltan, cuotas: te.errorCuotas, tea: te.errorTea, fecha: te.errorFecha }[datos]);
      return;
    }
    setOcupado(true);
    setError(null);
    try {
      const r = await guardarCuotas(c?.id ?? null, datos);
      onGuardado(r.id, r.creada ? te.creada : te.guardada);
    } catch (err) {
      setError(textoDeFallo(err, { monto: te.faltan, tarjeta: te.faltan, subcategoria: te.faltan, cuotas: te.errorCuotas, tea: te.errorTea, fecha: te.errorFecha, gracia: te.errorCuotas }));
    } finally {
      setOcupado(false);
    }
  };

  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void enviar()} inicial={inicial}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{c ? te.tituloEditar : te.tituloNueva}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        {c ? (
          <div className="det-top">
            <b>{c.titulo ?? tq.compra}</b>
            <Monto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
            <span className="fade">{[named(c.tarjeta), dia(c.fecha)].join(" · ")}</span>
          </div>
        ) : (
          <Campos titulo={te.compra}>
            <Campo etiqueta={te.descripcion} htmlFor={`${uid}-d`}>
              <input id={`${uid}-d`} ref={inicial} value={b.nota} maxLength={120} placeholder={te.descripcionEj} autoComplete="off" onChange={(e) => poner("nota", e.target.value)} />
            </Campo>
            <Campo etiqueta={te.monto} htmlFor={`${uid}-m`}>
              <input id={`${uid}-m`} inputMode="decimal" value={b.monto} placeholder="0.00" autoComplete="off" onChange={(e) => poner("monto", e.target.value)} />
            </Campo>
            <Campo etiqueta={te.tarjeta} htmlFor={`${uid}-c`}>
              <select id={`${uid}-c`} value={b.tarjeta} onChange={(e) => poner("tarjeta", e.target.value)}>
                {visibles.map((x) => (
                  <option key={x.id} value={x.id}>
                    {named(x.nombre)}
                  </option>
                ))}
              </select>
            </Campo>
            <Campo etiqueta={te.fecha} htmlFor={`${uid}-f`}>
              <input id={`${uid}-f`} type="date" value={b.fecha} max={hoy} onChange={(e) => poner("fecha", e.target.value)} />
            </Campo>
            <Campo etiqueta={te.categoria} htmlFor={`${uid}-s`}>
              <select id={`${uid}-s`} value={b.subcategoria} onChange={(e) => poner("subcategoria", e.target.value)}>
                <option value="">{opciones === null ? t.cargando : te.elegir}</option>
                {grupos.map((g) => (
                  <optgroup key={g.id} label={named(g.nombre)}>
                    {g.subcategorias
                      .filter((x) => !x.oculta)
                      .map((x) => (
                        <option key={x.id} value={x.id}>
                          {named(x.nombre)}
                        </option>
                      ))}
                  </optgroup>
                ))}
              </select>
            </Campo>
          </Campos>
        )}
        <Campos>
          <Campo etiqueta={te.numCuotas} htmlFor={`${uid}-n`}>
            <input
              id={`${uid}-n`}
              ref={c ? inicial : undefined}
              type="number"
              min={2}
              max={60}
              value={b.cuotas}
              onChange={(e) => poner("cuotas", Math.max(2, Math.min(60, Math.round(Number(e.target.value) || 2))))}
            />
          </Campo>
          <Interruptor etiqueta={te.conIntereses} valor={b.conIntereses} onChange={(v) => poner("conIntereses", v)} />
          {b.conIntereses ? (
            <Campo etiqueta={te.tea} htmlFor={`${uid}-tea`}>
              <input id={`${uid}-tea`} inputMode="decimal" value={b.tea} placeholder="0" autoComplete="off" aria-describedby={`${uid}-tean`} onChange={(e) => poner("tea", e.target.value)} />
            </Campo>
          ) : null}
          <Campo etiqueta={te.primeraCuota} htmlFor={`${uid}-g`}>
            <select id={`${uid}-g`} value={b.gracia} onChange={(e) => poner("gracia", Number(e.target.value))}>
              {Array.from({ length: maxGracia + 1 }, (_, g) => (
                <option key={g} value={g}>
                  {g > 0 ? `${dia(fechaDeGracia(g))} · ${te.gracia(g)}` : dia(fechaDeGracia(g))}
                </option>
              ))}
            </select>
          </Campo>
        </Campos>
        {b.conIntereses ? (
          <p className="fm-nota" id={`${uid}-tean`}>
            {te.teaNota}
          </p>
        ) : null}
        {p ? (
          <Datos
            filas={[
              [tq.cuota, money(p.cuota, divisa), true],
              p.interes > 0 ? [tq.interesTotal, money(p.interes, divisa), true] : null,
              [tq.pagasEnTotal, money(p.total, divisa), true],
            ]}
          />
        ) : null}
        <p className="fm-nota">{te.cuentaEntera}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado} aria-busy={ocupado}>
            {ocupado ? te.guardando : te.guardar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/** «¿Quitar las cuotas?»: lo que deja de repartirse antes de confirmar (`CompraEnCuotasDetailView`). */
function HojaQuitar({ c, onCerrar, onQuitada }: { c: Compra; onCerrar: () => void; onQuitada: (mensaje: string) => void }) {
  const uid = useId();
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  // Las adelantadas ya se pagaron: no dejan de repartirse.
  const pendientes = c.calendario.filter((f) => f.estado !== "pagada" && f.estado !== "adelantada");
  const falta = pendientes.reduce((s, f) => s + Math.round(f.cuota * 100), 0) / 100;
  const quitar = async () => {
    if (ocupado) return;
    setOcupado(true);
    setError(null);
    try {
      await quitarCuotas(c.id);
      onQuitada(te.quitada);
    } catch (err) {
      setError(textoDeFallo(err, {}));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{te.quitarTitulo}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        <div className="det-top">
          <b>{c.titulo ?? tq.compra}</b>
          <Monto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
          <span className="fade">{[named(c.tarjeta), tq.pagadasDe(c.cuotas - pendientes.length, c.cuotas)].join(" · ")}</span>
        </div>
        {pendientes.length > 0 ? <p className="cuo-impacto amt-s">{te.impacto(pendientes.length, money(falta, c.divisa))}</p> : null}
        <p className="fm-nota">{te.quitarMensaje}</p>
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p cuo-peligro" type="button" disabled={ocupado} aria-busy={ocupado} onClick={() => void quitar()}>
            {ocupado ? te.quitando : te.quitarConfirmar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

/**
 * «Adelantar cuotas» (YAL-606), como la hoja del iPhone (`AdelantarCuotasSheet`, YAL-598): elige cuántas de las que faltan
 * (1…pendientes), ve lo que paga hoy, el interés que se ahorra, las que quedan y la nueva última cuota, y confirma. Las
 * cifras de cada opción llegan calculadas del servidor (`adelanto` en `cuotasCalculo.ts`), que vuelve a validar al guardar.
 */
export function HojaAdelantar({ c, onCerrar, onAdelantada }: { c: Compra; onCerrar: () => void; onAdelantada: (mensaje: string) => void }) {
  const uid = useId();
  const [n, setN] = useState(1);
  const [error, setError] = useState<string | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const maximo = c.adelanto.length;
  const a = c.adelanto[Math.min(n, maximo) - 1];
  const confirmar = async () => {
    if (ocupado || !a) return;
    setOcupado(true);
    setError(null);
    try {
      await adelantarCuotas(c.id, a.cuotas);
      onAdelantada(ta.hecho(a.cuotas));
    } catch (err) {
      setError(textoDeFallo(err, { cuotas: ta.error }));
    } finally {
      setOcupado(false);
    }
  };
  return (
    <Hoja className="det-sheet fm-hoja" etiquetadaPor={`${uid}-t`} onClose={onCerrar} onSubmit={() => void confirmar()}>
      <div className="det-h">
        <h2 id={`${uid}-t`}>{ta.boton}</h2>
        <button className="ib cerrar" type="button" onClick={onCerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      </div>
      <div className="fm-form">
        <div className="det-top">
          <b>{c.titulo ?? tq.compra}</b>
          <Monto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
          <span className="fade">{[named(c.tarjeta), c.tea > 0 ? tq.tea(tasa(c.tea)) : tq.sinIntereses].join(" · ")}</span>
        </div>
        <p className="fm-nota">{ta.intro}</p>
        {a ? (
          <>
            <div className="cuo-paso" role="group" aria-labelledby={`${uid}-n`}>
              <span id={`${uid}-n`}>{ta.cuantas}</span>
              <span className="cuo-paso-c">
                <button className="ib" type="button" disabled={n <= 1} onClick={() => setN((x) => Math.max(1, x - 1))} aria-label={ta.menos}>
                  <Minus aria-hidden={true} focusable={false} />
                </button>
                <output className="amt-s" aria-live="polite">
                  {a.cuotas}
                </output>
                <button className="ib" type="button" disabled={n >= maximo} onClick={() => setN((x) => Math.min(maximo, x + 1))} aria-label={ta.mas}>
                  <Plus aria-hidden={true} focusable={false} />
                </button>
              </span>
            </div>
            <p className="fm-nota cuo-max">{ta.maximo(maximo)}</p>
            <Datos
              filas={[
                [ta.pagasAhora, <b key="p">{money(a.pagas_ahora, c.divisa)}</b>, true],
                a.interes_ahorrado > 0 ? [ta.interesAhorrado, money(a.interes_ahorrado, c.divisa), true] : null,
                [ta.quedan, String(a.quedan)],
                a.nueva_ultima ? [ta.nuevaUltima, dia(a.nueva_ultima)] : null,
              ]}
            />
            <p className="fm-nota">{a.nueva_ultima ? ta.facturado : `${ta.terminas} ${ta.facturado}`}</p>
          </>
        ) : null}
        {error ? (
          <p className="fm-error" role="alert">
            {error}
          </p>
        ) : null}
        <div className="fm-acciones">
          <button className="btn-s" type="button" onClick={onCerrar}>
            {te.cancelar}
          </button>
          <button className="btn-p" type="submit" disabled={ocupado || !a} aria-busy={ocupado}>
            {ocupado ? ta.adelantando : ta.confirmar}
          </button>
        </div>
      </div>
    </Hoja>
  );
}

// ─── La pantalla ───────────────────────────────────────────────────────────────────────────────────────────────

/** Desde qué ancho el detalle va a la derecha: el de Registros. */
const mq = () => window.matchMedia("(min-width: 1100px)");
const seguirAncho = (f: () => void) => {
  const m = mq();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

/** Todo lo de cada lado, en el orden en que se ve. */
function enOrden(d: Data, lado: Lado): Elegido[] {
  if (lado === "ventas") return [...(d.ventas?.por_cobrar ?? []), ...(d.ventas?.cobradas ?? [])].map((de) => ({ tipo: "venta", de }));
  const compra = (de: Compra): Elegido => ({ tipo: "compra", de });
  return [
    ...(d.compras?.grupos.flatMap((g) => g.compras) ?? []).map(compra),
    ...(d.prestamos ?? []).map((de): Elegido => ({ tipo: "prestamo", de })),
    ...(d.compras?.terminadas ?? []).map(compra),
  ];
}

const url = (lado: Lado, id?: string) => escribirDireccion({ sec: "cuotas", id, q: { pestana: lado === "ventas" ? lado : undefined } }, "panel");

export function Cuotas({ dir, refresco }: { dir: Direccion; refresco: number }) {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState(false);
  const [intento, setIntento] = useState(0);
  const [pedir] = useState(ultimoPedido);
  const [personas, setPersonas] = useState<Personas>(null);
  const [pedirPersonas] = useState(ultimoPedido);
  const ancho = useSyncExternalStore(seguirAncho, () => mq().matches);
  const reintentar = () => setIntento((n) => n + 1);
  const [hoja, setHoja] = useState<HojaAbierta | null>(null);
  const [aviso, setAviso] = useState<string | null>(null);

  useEffect(() => {
    setError(false);
    return pedir(getJson<Data>("/api/cuotas"), setData, () => setError(true));
  }, [pedir, intento, refresco]);

  // Un enlace a una venta abre el lado de las ventas aunque la dirección no lo diga.
  const enVentas = data !== null && dir.id !== null && enOrden(data, "ventas").some((e) => e.de.id === dir.id);
  const lado: Lado = dir.q.pestana === "ventas" || enVentas ? "ventas" : "compras";
  const conPersona = lado === "ventas" && data?.ventas !== null && data?.ventas !== undefined && [...data.ventas.por_cobrar, ...data.ventas.cobradas].some((v) => v.persona);
  useEffect(() => {
    if (!conPersona) return;
    // Como la app, los grupos archivados no dan nombre.
    return pedirPersonas(
      getJson<{ grupos: { id: string; nombre: string; archivado: boolean }[] }>("/api/grupos"),
      (r) => setPersonas(new Map(r.grupos.filter((g) => !g.archivado && g.nombre).map((g) => [g.id, g.nombre]))),
      () => undefined,
    );
  }, [conPersona, refresco, pedirPersonas]);

  if (error && !data) return <NoCargo onRetry={reintentar} />;
  if (!data) {
    return (
      <div className="cd" aria-busy="true">
        <div className="skel" style={{ width: "30%" }} />
        <div className="skel" style={{ width: "55%", height: 30 }} />
        <div className="skel" />
      </div>
    );
  }

  const todos = enOrden(data, lado);
  const pedido = dir.id === null ? null : (todos.find((e) => e.de.id === dir.id) ?? null);
  // Con sitio siempre hay una abierta a la derecha: la elegida o la primera.
  const alLado = dir.id === null ? (todos[0] ?? null) : pedido;
  const props: Abrir = {
    abierta: (ancho ? alLado : pedido)?.de.id ?? null,
    // Con una ya abierta al lado, la siguiente ocupa su paso: Atrás vuelve a la lista.
    abrir: (id) => nav().ir(url(lado, id), { reemplazar: dir.id !== null }),
  };
  const lineas = avisosAlPie(data.avisos, data.incompleto);
  // Crear y editar desde la web: solo con las tarjetas leídas (sus días dan la primera cuota).
  const tarjetas = data.tarjetas ?? null;
  const conTarjetas = tarjetas !== null && tarjetas.some((x) => !x.oculta);
  const deCompra: AccionesDeCompra | null = tarjetas
    ? {
        editar: (c) => (setAviso(null), setHoja({ tipo: "editar", c })),
        quitar: (c) => (setAviso(null), setHoja({ tipo: "quitar", c })),
        adelantar: (c) => (setAviso(null), setHoja({ tipo: "adelantar", c })),
      }
    : null;

  const lista = (
    <div className="cuo-lista">
      {lado === "compras" ? (
        <ListaCompras
          compras={data.compras}
          prestamos={data.prestamos}
          reintentar={reintentar}
          onNueva={conTarjetas ? () => (setAviso(null), setHoja({ tipo: "nueva" })) : null}
          sinTarjetas={tarjetas !== null && !conTarjetas}
          {...props}
        />
      ) : (
        <ListaVentas ventas={data.ventas} hoy={data.hoy} personas={personas} reintentar={reintentar} {...props} />
      )}
      {lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null}
      <p className="fade small">{tarjetas ? te.notaWeb : tq.nota}</p>
    </div>
  );

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      {aviso ? (
        <p className="note-y cuo-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      <div className="seg cuo-seg" role="group" aria-label={tq.lados}>
        {(["compras", "ventas"] as const).map((l) => (
          <button key={l} type="button" aria-pressed={lado === l} onClick={() => lado !== l && nav().ir(url(l), { reemplazar: true })}>
            {l === "compras" ? tq.compras : tq.ventas}
          </button>
        ))}
      </div>
      {ancho && (alLado || dir.id !== null) ? (
        <div className="reg-split">
          {lista}
          {/* Enfocable: no tiene nada dentro que lo sea, y con el teclado no se podría desplazar. */}
          <aside className="reg-det" aria-label={tituloDe(alLado)} tabIndex={0}>
            <Ficha e={alLado} personas={personas} deCompra={deCompra} />
          </aside>
        </div>
      ) : (
        lista
      )}
      {!ancho && dir.id !== null ? (
        <Hoja className="det-sheet" etiqueta={tituloDe(pedido)} onClose={() => nav().cerrar(url(lado))}>
          <Ficha
            e={pedido}
            personas={personas}
            deCompra={deCompra}
            acciones={
              <button className="ib cerrar" type="button" onClick={() => nav().cerrar(url(lado))} aria-label={t.app.cerrar}>
                <X aria-hidden={true} focusable={false} />
              </button>
            }
          />
        </Hoja>
      ) : null}
      {hoja && (hoja.tipo === "nueva" || hoja.tipo === "editar") && tarjetas ? (
        <HojaFormCuotas
          modo={hoja}
          tarjetas={tarjetas}
          hoy={data.hoy}
          onCerrar={() => setHoja(null)}
          onGuardado={(id, mensaje) => {
            setHoja(null);
            setAviso(mensaje);
            reintentar();
            nav().ir(url("compras", id), { reemplazar: dir.id !== null });
          }}
        />
      ) : null}
      {hoja?.tipo === "quitar" ? (
        <HojaQuitar
          c={hoja.c}
          onCerrar={() => setHoja(null)}
          onQuitada={(mensaje) => {
            setHoja(null);
            setAviso(mensaje);
            reintentar();
            // Ya no es una compra en cuotas: deja de estar en la lista.
            nav().ir(url("compras"), { reemplazar: true });
          }}
        />
      ) : null}
      {hoja?.tipo === "adelantar" ? (
        <HojaAdelantar
          c={hoja.c}
          onCerrar={() => setHoja(null)}
          onAdelantada={(mensaje) => {
            setHoja(null);
            setAviso(mensaje);
            reintentar();
          }}
        />
      ) : null}
    </>
  );
}
