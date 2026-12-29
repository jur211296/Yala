/**
 * Cuotas, el tercer chip de Planificación: lo que pagas y lo que te pagan por partes (lote 5 de la auditoría del
 * 16-dic-2026). Las cifras las calcula el servidor (`worker/lecturas/cuotas.ts`) con las reglas del iPhone.
 *
 * Rediseño del 28-dic-2026: los dos lados a la vez, en dos columnas. A la izquierda, lo que pagas (las compras de cada
 * tarjeta, los préstamos del banco y lo terminado); a la derecha, lo que te pagan. Cada una lleva un tramo por cuota.
 *
 * Todo llega de una vez, con sus calendarios, así que abrir una no pide nada. En una ventana ancha el detalle ocupa la
 * columna derecha hasta que se cierra; en el resto va en una hoja. La dirección dice cuál es (`/cuotas/<id>`).
 *
 * El nombre de quien te compró sale de Grupos, que es quien lo sabe leer. Si no llega, la venta sale sin él.
 */
import { useEffect, useId, useRef, useState, useSyncExternalStore, type ReactNode } from "react";
import { Circle, CircleCheck, CircleDot, FastForward, HandCoins, Landmark, Minus, Pencil, Plus, ShoppingBag, X } from "lucide-react";
import { locale, localeNumeros, texts } from "../i18n";
import { avisosAlPie } from "../i18n/areas/comun";
import { tCuotas as tq, tCuotasAdelanto as ta, tCuotasEdicion as te, tCuotasLista as tl } from "../i18n/areas/cuotas";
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
import { moneyCompleto, moneyParts, named } from "./format";
import { Campo, Campos, Interruptor, textoDeFallo, useOpciones } from "./formulario";
import { Hoja } from "./Hoja";
import { GotaDice } from "./mascota/GotaDice";
import { Vacio } from "./mascota/Vacio";
import { Monto, MontoCompleto } from "./Monto";
import { escribirDireccion, nav, type Direccion } from "./navegacion";
import { laQueTerminaAntes, tramosDeCompra, tramosDePrestamo, tramosDeVenta } from "./planes";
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
const mesLargo = conFormato({ month: "long", year: "numeric" });
/** El español de Perú escribe el mes suelto con mayúscula; aquí va en medio de una frase. */
const enFrase = (s: string) => (locale().startsWith("es") ? s.toLocaleLowerCase(locale()) : s);
const nombreDelMes = (d: string) => enFrase(mesSuelto(d));
/** El primer día del mes que sigue. */
const mesSiguiente = (d: string) => {
  const [a, m] = [Number(d.slice(0, 4)), Number(d.slice(5, 7))];
  return m === 12 ? `${a + 1}-01-01` : `${a}-${String(m + 1).padStart(2, "0")}-01`;
};
const tasa = (v: number) => new Intl.NumberFormat(localeNumeros(), { style: "percent", maximumFractionDigits: 2 }).format(v);

/** «150.00 de 300.00»: lo cobrado de una cuota, sin la divisa, que ya está al lado. */
function sinDivisa(v: number, divisa: string): string {
  const p = moneyParts(v, divisa, { completa: true });
  return p ? p.entero + p.decimales : "—";
}

const mayuscula = (s: string) => s.charAt(0).toLocaleUpperCase(locale()) + s.slice(1);

// ─── Las piezas de la lista ────────────────────────────────────────────────────────────────────────────────────

/** Con más cuotas, un tramo por cuota ya no se distingue: va una sola barra. */
const MAX_TRAMOS = 60;

/** Un tramo por cuota, de 0 (falta) a 1 (hecha). Lo que se cobra va del color de los ingresos. */
function Tramos({ llenos, entra, apagada }: { llenos: number[]; entra?: boolean; apagada?: boolean }) {
  const n = llenos.length;
  const tono = apagada ? " apagada" : entra ? " entra" : "";
  if (n > MAX_TRAMOS) {
    return (
      <span className={`cuo-tramos${tono}`} aria-hidden="true">
        <i>
          <b style={{ width: `${(llenos.reduce((s, x) => s + x, 0) / n) * 100}%` }} />
        </i>
      </span>
    );
  }
  return (
    <span className={`cuo-tramos${n > 24 ? " juntos" : ""}${tono}`} aria-hidden="true">
      {llenos.map((x, i) => (
        <i key={i}>{x > 0 ? <b style={{ width: `${Math.min(1, x) * 100}%` }} /> : null}</i>
      ))}
    </span>
  );
}

const ICONO = { compra: ShoppingBag, prestamo: Landmark, venta: HandCoins } as const;

/** Una compra, un préstamo o una venta: qué es, la cifra, sus tramos, por cuál va y cuánto queda. */
function FilaCuota({ tipo, titulo, nota, rotulo, cifra, tramos, va, queda, apagada, id, abierta, onOpen }: {
  tipo: keyof typeof ICONO;
  titulo: string;
  nota?: ReactNode;
  /** Encima de la cifra: «al mes». */
  rotulo?: string;
  cifra: ReactNode;
  tramos: number[];
  va: string;
  queda?: string;
  apagada?: boolean;
  /** Para devolverle el foco al cerrar. */
  id: string;
  abierta: boolean;
  onOpen: () => void;
}) {
  const Icono = ICONO[tipo];
  return (
    <button className="cuo-fila" type="button" data-id={id} onClick={onOpen} aria-current={abierta ? "true" : undefined}>
      <span className="cuo-a">
        <span className={`cuo-disco${apagada ? " apagada" : tipo === "venta" ? " entra" : ""}`} aria-hidden="true">
          <Icono focusable={false} />
        </span>
        <span className="cuo-t">
          <b>{titulo}</b>
          {nota ? <small className="amt-s">{nota}</small> : null}
        </span>
        <span className="cuo-q">
          {rotulo ? <small>{rotulo}</small> : null}
          {cifra}
        </span>
      </span>
      <Tramos llenos={tramos} entra={tipo === "venta"} apagada={apagada} />
      <span className="cuo-p">
        <b>{va}</b>
        {queda ? <span className="amt-s">{queda}</span> : null}
      </span>
    </button>
  );
}

const nota = (...partes: (string | null)[]) => partes.filter(Boolean).join(" · ");

function FilaCompra({ c, abierta, onOpen }: { c: Compra; abierta: boolean; onOpen: () => void }) {
  const e = c.estado;
  const comun = { tipo: "compra" as const, id: c.id, titulo: c.titulo ?? tq.compra, tramos: tramosDeCompra(c), abierta, onOpen };
  const interes = c.interes > 0 ? tl.conInteres(moneyCompleto(c.interes, c.divisa)) : tq.sinIntereses;
  if (e.tipo === "terminada") {
    return <FilaCuota {...comun} cifra={<span className="cuo-fin">{tq.pagada}</span>} va={tq.cuotaDe(c.cuotas, c.cuotas)} apagada />;
  }
  if (e.tipo === "por_empezar") {
    return (
      <FilaCuota
        {...comun}
        nota={nota(interes, tq.termina(mes(c.termina)))}
        rotulo={tl.alMes}
        cifra={<MontoCompleto importe={c.calendario[0]?.cuota} divisa={c.divisa} className="amt" />}
        va={tq.empieza(mes(e.fecha))}
        queda={tl.quedanDe(moneyCompleto(c.total, c.divisa), moneyCompleto(c.total, c.divisa))}
      />
    );
  }
  return (
    <FilaCuota
      {...comun}
      nota={nota(interes, tq.termina(mes(c.termina)))}
      rotulo={tl.alMes}
      cifra={<MontoCompleto importe={e.cuota} divisa={c.divisa} className="amt" />}
      va={tq.cuotaDe(e.numero, c.cuotas)}
      queda={tl.quedanDe(moneyCompleto(e.quedan, c.divisa), moneyCompleto(c.total, c.divisa))}
    />
  );
}

function FilaPrestamo({ p, abierta, onOpen }: { p: Prestamo; abierta: boolean; onOpen: () => void }) {
  const comun = { tipo: "prestamo" as const, id: p.id, titulo: named(p.nombre), tramos: tramosDePrestamo(p), va: tq.pagadasDe(p.pagadas, p.cuotas), abierta, onOpen };
  if (p.estado === "terminado" || !p.proxima) return <FilaCuota {...comun} cifra={<span className="cuo-fin">{tq.terminado}</span>} apagada />;
  return (
    <FilaCuota
      {...comun}
      nota={p.estado === "pausado" ? tq.pausado : nota(tl.proximaEl(diaCorto(p.proxima.fecha)), tq.terminas(mes(p.termina)))}
      rotulo={tl.alMes}
      cifra={<MontoCompleto importe={p.cuota} divisa={p.divisa} className="amt" />}
      queda={tq.debesMonto(moneyCompleto(p.debes, p.divisa))}
      apagada={p.estado === "pausado"}
    />
  );
}

/** «iPhone 13 · Diego». */
function FilaVenta({ v, persona, abierta, onOpen }: { v: Venta; persona: string | null; abierta: boolean; onOpen: () => void }) {
  const a = v.actual;
  const comun = { tipo: "venta" as const, id: v.id, titulo: nota(named(v.titulo), persona), tramos: tramosDeVenta(v), abierta, onOpen };
  if (!a) return <FilaCuota {...comun} cifra={<span className="cuo-fin">{tq.cobrada}</span>} va={tq.cuotaDe(v.cuotas, v.cuotas)} queda={moneyCompleto(v.total, v.divisa)} />;
  const esteMes = v.este_mes > 0;
  return (
    <FilaCuota
      {...comun}
      nota={a.estado === "atrasada" ? <span className="cuo-tarde">{tq.atrasada(a.dias)}</span> : tl.proximaEl(diaCorto(a.fecha))}
      rotulo={esteMes ? tq.enEsteMes : tl.alMes}
      cifra={<MontoCompleto importe={esteMes ? v.este_mes : a.monto} divisa={v.divisa} signo className="amt in" />}
      va={tq.cuotaDe(a.numero, v.cuotas)}
      queda={tl.quedanDe(moneyCompleto(v.faltan, v.divisa), moneyCompleto(v.total, v.divisa))}
    />
  );
}

interface Abrir {
  abierta: string | null;
  abrir: (id: string) => void;
}

/** El nombre de la tarjeta y lo que suma este mes; con una sola, ya lo dice la cabecera. */
function LoQuePagas({ compras, abierta, abrir }: { compras: Compras } & Abrir) {
  const una = compras.grupos.length === 1;
  return (
    <section className="cd cuo-cd" aria-label={tl.pagas}>
      <h2>{tl.pagas}</h2>
      {compras.grupos.length === 0 ? <p className="empty">{te.sinComprasWeb}</p> : null}
      {compras.grupos.map((g) => (
        <div className="cuo-grupo" key={g.id}>
          {una ? null : (
            <h3 className="cuo-h">
              <span>{named(g.tarjeta)}</span>
              <MontoCompleto importe={g.este_mes} divisa={g.divisa} className="amt" />
            </h3>
          )}
          <div className="cuo-filas">
            {g.compras.map((c) => (
              <FilaCompra key={c.id} c={c} abierta={abierta === c.id} onOpen={() => abrir(c.id)} />
            ))}
          </div>
          <p className="cuo-nota amt-s">{tq.porVenir(moneyCompleto(g.por_venir, g.divisa))}</p>
        </div>
      ))}
    </section>
  );
}

function LoQueTePagan({ ventas, hoy, personas, abierta, abrir }: { ventas: Ventas; hoy: string; personas: Personas } & Abrir) {
  const { por_cobrar, cobradas, resumen } = ventas;
  const filas = (lista: Venta[]) => (
    <div className="cuo-filas">
      {lista.map((v) => (
        <FilaVenta key={v.id} v={v} persona={(v.persona && personas?.get(v.persona)) || null} abierta={abierta === v.id} onOpen={() => abrir(v.id)} />
      ))}
    </div>
  );
  return (
    <section className="cd cuo-cd" aria-label={tl.tePagan}>
      <h2>{tl.tePagan}</h2>
      {por_cobrar.length + cobradas.length === 0 ? <p className="empty">{tq.sinVentas}</p> : null}
      {resumen.length > 0 ? (
        <div className="cuo-res">
          <span>{tq.tePagan(nombreDelMes(hoy))}</span>
          {resumen.map((r) => (
            <div key={r.divisa}>
              <MontoCompleto importe={r.este_mes} divisa={r.divisa} tam="media" className="amt in" />
              <small className="amt-s">
                {r.atrasado > 0 ? <span className="cuo-tarde">{tq.atrasados(moneyCompleto(r.atrasado, r.divisa))} · </span> : null}
                {tq.faltaCobrar(moneyCompleto(r.falta, r.divisa))}
              </small>
            </div>
          ))}
        </div>
      ) : null}
      {por_cobrar.length > 0 ? filas(por_cobrar) : null}
      {cobradas.length > 0 ? (
        <>
          <h3 className="cuo-h">{tq.cobradas}</h3>
          {filas(cobradas)}
        </>
      ) : null}
    </section>
  );
}

function Consejo({ c }: { c: Compra }) {
  return (
    <GotaDice>
      <b>{tl.termina(c.titulo ?? tq.compra, enFrase(mesLargo(c.termina)))}</b> <span className="amt-s">{tl.desde(nombreDelMes(mesSiguiente(c.termina)), moneyCompleto(c.cuota, c.divisa))}</span>
    </GotaDice>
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
        <span className="amt">{moneyCompleto(importe, divisa)}</span>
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
        <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
        <Tramos llenos={tramosDeCompra(c)} apagada={c.estado.tipo === "terminada"} />
        <span className="fade">{[named(c.tarjeta), dia(c.fecha), c.tea > 0 ? tq.tea(tasa(c.tea)) : tq.sinIntereses].join(" · ")}</span>
      </div>
      <Datos
        filas={[
          [tq.cuota, moneyCompleto(c.cuota, c.divisa), true],
          c.interes > 0 ? [tq.interesTotal, moneyCompleto(c.interes, c.divisa), true] : null,
          [tq.pagasEnTotal, moneyCompleto(c.total, c.divisa), true],
          c.adelantadas > 0 ? [ta.yaAdelantaste, moneyCompleto(c.monto_adelantado, c.divisa), true] : null,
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
              {tq.capital} {moneyCompleto(f.capital, p.divisa)} · {tq.interes} {moneyCompleto(f.interes, p.divisa)}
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
            <MontoCompleto importe={p.debes} divisa={p.divisa} className="amt det-amt" />
            <Tramos llenos={tramosDePrestamo(p)} apagada={p.estado === "pausado"} />
            <span className="fade">
              {[p.estado === "pausado" ? tq.pausado : null, tq.pagadasDe(p.pagadas, p.cuotas), tq.terminas(mes(p.termina))].filter(Boolean).join(" · ")}
            </span>
          </>
        )}
      </div>
      {p.proxima ? (
        <div className="det-list cuo-prox">
          <span>{tq.proxima(p.proxima.numero, p.cuotas)}</span>
          <MontoCompleto importe={p.cuota} divisa={p.divisa} className="amt" />
          <span>{p.cuenta ? tq.desde(dia(p.proxima.fecha), p.cuenta) : dia(p.proxima.fecha)}</span>
        </div>
      ) : null}
      <Datos
        filas={
          fin
            ? [[tq.monto, moneyCompleto(p.monto, p.divisa), true], [tq.cuotas, String(p.cuotas)], [tq.teaRotulo, tasa(p.tea)]]
            : [[tq.pagado, moneyCompleto(p.pagado, p.divisa), true], [tq.interesFalta, moneyCompleto(p.interes_que_falta, p.divisa), true], [tq.teaRotulo, tasa(p.tea)]]
        }
      />
      {!fin && p.otros_cargos !== 0 ? (
        <p className="fade small">
          <span className="amt-s">{tq.otrosCargos(moneyCompleto(p.otros_cargos, p.divisa))}</span>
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
        <MontoCompleto importe={a ? v.faltan : v.total} divisa={v.divisa} className="amt det-amt" />
        <Tramos llenos={tramosDeVenta(v)} entra />
        {a ? <span className="amt-s">{tq.proximaCuota(a.numero, v.cuotas, moneyCompleto(a.falta, v.divisa), diaCorto(a.fecha))}</span> : null}
        <span className="fade amt-s">{tq.cobraste(moneyCompleto(v.cobrado, v.divisa), moneyCompleto(v.total, v.divisa), mes(v.termina))}</span>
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
            <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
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
              [tq.cuota, moneyCompleto(p.cuota, divisa), true],
              p.interes > 0 ? [tq.interesTotal, moneyCompleto(p.interes, divisa), true] : null,
              [tq.pagasEnTotal, moneyCompleto(p.total, divisa), true],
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
          <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
          <span className="fade">{[named(c.tarjeta), tq.pagadasDe(c.cuotas - pendientes.length, c.cuotas)].join(" · ")}</span>
        </div>
        {pendientes.length > 0 ? <p className="cuo-impacto amt-s">{te.impacto(pendientes.length, moneyCompleto(falta, c.divisa))}</p> : null}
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
          <MontoCompleto importe={c.monto} divisa={c.divisa} className="amt det-amt" />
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
                [ta.pagasAhora, <b key="p">{moneyCompleto(a.pagas_ahora, c.divisa)}</b>, true],
                a.interes_ahorrado > 0 ? [ta.interesAhorrado, moneyCompleto(a.interes_ahorrado, c.divisa), true] : null,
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

/** Desde qué ancho el detalle va en la columna derecha: el de Registros y el Panel. */
const mq = () => window.matchMedia("(min-width: 1121px)");
const seguirAncho = (f: () => void) => {
  const m = mq();
  m.addEventListener("change", f);
  return () => m.removeEventListener("change", f);
};

/** Todo lo que se puede abrir. */
const todosDe = (d: Data): Elegido[] => [
  ...[...(d.compras?.grupos.flatMap((g) => g.compras) ?? []), ...(d.compras?.terminadas ?? [])].map((de): Elegido => ({ tipo: "compra", de })),
  ...(d.prestamos ?? []).map((de): Elegido => ({ tipo: "prestamo", de })),
  ...[...(d.ventas?.por_cobrar ?? []), ...(d.ventas?.cobradas ?? [])].map((de): Elegido => ({ tipo: "venta", de })),
];

const url = (id?: string) => escribirDireccion({ sec: "cuotas", id }, "panel");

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
  // Al abrir una venta su fila deja sitio al detalle: el foco va con él, y al cerrar vuelve a la fila.
  const costado = useRef<HTMLElement>(null);
  const par = useRef<HTMLDivElement>(null);
  const antes = useRef<string | null>(null);
  useEffect(() => {
    const previa = antes.current;
    antes.current = dir.id;
    if (!ancho || previa === dir.id) return;
    if (dir.id) costado.current?.focus({ preventScroll: true });
    else if (previa) par.current?.querySelector<HTMLElement>(`[data-id="${CSS.escape(previa)}"]`)?.focus({ preventScroll: true });
  }, [dir.id, ancho]);

  useEffect(() => {
    setError(false);
    return pedir(getJson<Data>("/api/cuotas"), setData, () => setError(true));
  }, [pedir, intento, refresco]);

  const conPersona = data?.ventas ? [...data.ventas.por_cobrar, ...data.ventas.cobradas].some((v) => v.persona) : false;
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

  const elegido = dir.id === null ? null : (todosDe(data).find((e) => e.de.id === dir.id) ?? null);
  const cerrar = () => nav().cerrar(url());
  const props: Abrir = {
    abierta: elegido?.de.id ?? null,
    // Con una ya abierta, la siguiente ocupa su paso: Atrás vuelve a la lista.
    abrir: (id) => nav().ir(url(id), { reemplazar: dir.id !== null }),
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

  const { compras, prestamos, ventas } = data;
  const sinNada = compras !== null && prestamos !== null && ventas !== null && todosDe(data).length === 0;
  const nueva =
    tarjetas !== null ? (
      <div className="cuo-nueva">
        <button className="btn-p" type="button" onClick={() => (setAviso(null), setHoja({ tipo: "nueva" }))} disabled={!conTarjetas} aria-describedby={conTarjetas ? undefined : "cuo-sin-tarjetas"}>
          <Plus aria-hidden={true} focusable={false} />
          {te.nueva}
        </button>
        {conTarjetas ? null : (
          <p className="fade small" id="cuo-sin-tarjetas">
            {te.sinTarjetas}
          </p>
        )}
      </div>
    ) : null;
  const unaTarjeta = compras?.grupos.length === 1 ? named(compras.grupos[0]!.tarjeta) : null;
  const termina = laQueTerminaAntes(compras);
  const ficha = (
    <Ficha
      e={elegido}
      personas={personas}
      deCompra={deCompra}
      acciones={
        <button className="ib cerrar" type="button" onClick={cerrar} aria-label={t.app.cerrar}>
          <X aria-hidden={true} focusable={false} />
        </button>
      }
    />
  );

  return (
    <>
      {error ? <Desactualizado onRetry={reintentar} /> : null}
      {aviso ? (
        <p className="note-y cuo-aviso" role="status">
          {aviso}
        </p>
      ) : null}
      {sinNada && !(ancho && dir.id !== null) ? (
        <section className="cd">
          <Vacio de="cuotas" accion={nueva} />
        </section>
      ) : (
        <div className="cuo-par" ref={par}>
          <div className="cuo-col">
            {compras && compras.grupos.length > 0 ? (
              <section className="cd cuo-cab" aria-label={tq.esteMesPagas}>
                <div>
                  <span className="cuo-rot">{tq.esteMesPagas}</span>
                  {compras.este_mes.map((l) => (
                    <Monto key={l.divisa} importe={l.importe} divisa={l.divisa} tam="grande" className="amt" />
                  ))}
                  <span className="cuo-rot">{nota(tq.cuantas(compras.cuantas), unaTarjeta)}</span>
                </div>
                {nueva}
              </section>
            ) : (
              nueva
            )}
            {compras ? <LoQuePagas compras={compras} {...props} /> : <NoCargo onRetry={reintentar} />}
            {!prestamos && compras ? <NoCargo onRetry={reintentar} /> : null}
            {prestamos && prestamos.length > 0 ? (
              <section className="cd cuo-cd" aria-label={tq.prestamos}>
                <h2>{tq.prestamos}</h2>
                <div className="cuo-filas">
                  {prestamos.map((p) => (
                    <FilaPrestamo key={p.id} p={p} abierta={props.abierta === p.id} onOpen={() => props.abrir(p.id)} />
                  ))}
                </div>
              </section>
            ) : null}
            {compras && compras.terminadas.length > 0 ? (
              <section className="cd cuo-cd" aria-label={tq.terminadas}>
                <h2>{tq.terminadas}</h2>
                <div className="cuo-filas">
                  {compras.terminadas.map((c) => (
                    <FilaCompra key={c.id} c={c} abierta={props.abierta === c.id} onOpen={() => props.abrir(c.id)} />
                  ))}
                </div>
              </section>
            ) : null}
          </div>
          {ancho && dir.id !== null ? (
            // Enfocable: un préstamo no tiene nada dentro que lo sea, y con el teclado no se podría desplazar.
            <aside className="reg-det" aria-label={tituloDe(elegido)} tabIndex={0} ref={costado}>
              {ficha}
            </aside>
          ) : (
            <div className="cuo-col">
              {ventas ? <LoQueTePagan ventas={ventas} hoy={data.hoy} personas={personas} {...props} /> : <NoCargo onRetry={reintentar} />}
              {termina ? <Consejo c={termina} /> : null}
            </div>
          )}
        </div>
      )}
      <div className="cuo-pies">
        {lineas.length > 0 ? <p className="note-y">{lineas.join(" ")}</p> : null}
        <p className="fade small">{tarjetas ? te.notaWeb : tq.nota}</p>
      </div>
      {!ancho && dir.id !== null ? (
        <Hoja className="det-sheet" etiqueta={tituloDe(elegido)} onClose={cerrar}>
          {ficha}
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
            nav().ir(url(id), { reemplazar: dir.id !== null });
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
            nav().ir(url(), { reemplazar: true });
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
